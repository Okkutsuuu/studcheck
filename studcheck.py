#!/usr/bin/env python3
"""studcheck: finds things that are placed wrong in a Roblox map, without opening Studio.

  studcheck.py PLACE            a .rbxl/.rbxlx file, or a Rojo project (.project.json or its folder)
  options: --out DIR             where the report and pictures go (default: studcheck-out next to the place)
           --all                 look at everything again, not only at what changed since the last run
           --accept              everything it reports now is on purpose: do not report it again
           --no-pictures         only measure
           --pictures N          at most N pictures (default 60)
           --models A.glb ...    your model files, for real pictures and a sharpness check
           --textures A.png ...  their textures, in the same order, when they are not inside the .glb
           --judge [MODEL]       also let fresh AIs read the map as numbers and look at the pictures (needs the claude command; default sonnet, $0.80 to $1.60 for 300 to 650 things)
           --plan FILE           what you meant to build (default: studcheck.plan.json next to the place, if there is one)
           --wait N              game seconds the map may take to build itself (default 20)

Exit code: 0 nothing wrong, 1 something to fix or look at, 2 the check itself could not be done."""
import argparse, base64, concurrent.futures, json, math, os, pathlib, re, shutil, struct, subprocess, sys, tempfile

HERE = pathlib.Path(__file__).resolve().parent

def stop(why):
    print("CHECK NOT DONE: " + why)
    sys.exit(2)

def read_glb(path):
    """name -> (corners, triangles, places on the picture), and the picture inside the file if there is one"""
    b = path.read_bytes()
    if b[:4] != b"glTF": stop(f"{path} is not a .glb file")
    n = struct.unpack_from("<I", b, 12)[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]
    def rows(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        f = f'<{ {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]] }{ {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[a["componentType"]] }'
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0); s = v.get("byteStride") or struct.calcsize(f)
        return [struct.unpack_from(f, d, o + k * s) for k in range(a["count"])]
    models, picture = {}, None
    for node in j.get("nodes", []):
        if "mesh" not in node: continue
        V, F, U = [], [], []
        for p in j["meshes"][node["mesh"]]["primitives"]:
            o = len(V); V += rows(p["attributes"]["POSITION"])
            U += rows(p["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in p["attributes"] else [(0, 0)] * (len(V) - o)
            I = [x[0] + o for x in rows(p["indices"])] if "indices" in p else range(o, len(V))
            F += [tuple(I[k:k + 3]) for k in range(0, len(I) - 2, 3)]
        models[node["name"]] = (V, F, U)
    for image in j.get("images", [])[:1]:
        if "bufferView" in image and image.get("mimeType") == "image/png":
            v = j["bufferViews"][image["bufferView"]]; picture = d[v.get("byteOffset", 0):][:v["byteLength"]]
    return models, picture

def png_size(b): return struct.unpack(">II", b[16:24])

def sharpness(model, picture, size):
    """middle value of picture dots per stud over the model's surface, when it is as big as in the map"""
    V, F, U = model
    lo, hi = [min(v[k] for v in V) for k in range(3)], [max(v[k] for v in V) for k in range(3)]
    s = [size[k] / max(1e-6, hi[k] - lo[k]) for k in range(3)]
    w, h = png_size(picture); L = []
    for a, b, c in F:
        p = [[(V[i][k] - V[a][k]) * s[k] for k in range(3)] for i in (b, c)]
        n = (p[0][1] * p[1][2] - p[0][2] * p[1][1], p[0][2] * p[1][0] - p[0][0] * p[1][2], p[0][0] * p[1][1] - p[0][1] * p[1][0])
        area = (n[0] ** 2 + n[1] ** 2 + n[2] ** 2) ** .5
        dots = abs((U[b][0] - U[a][0]) * (U[c][1] - U[a][1]) - (U[c][0] - U[a][0]) * (U[b][1] - U[a][1])) * w * h
        if area > 1e-6 and dots > 0: L.append(((dots / area) ** .5, area))
    L.sort(); half, t = sum(x[1] for x in L) / 2, 0
    for q, a in L:
        t += a
        if t >= half: return q

def lua_models(models):
    f = lambda x: format(x, ".5g"); out = ["return {"]
    for name, (V, F, U) in models.items():
        seen, vs, us, idx = {}, [], [], []
        for i, v in enumerate(V):
            k = (v, U[i])
            if k not in seen: seen[k] = len(vs) + 1; vs.append(v); us.append(U[i])
            idx.append(seen[k])
        out.append(f'[{json.dumps(name)}]={{V={{{",".join(f(c) for v in vs for c in v)}}},U={{{",".join(f(c) for v in us for c in v)}}},F={{{",".join(str(idx[i]) for t in F for i in t)}}}}},')
    return "\n".join(out + ["}"])

def lua_samples(models): # some corners of each model, -1 to 1 across its box
    out = []
    for name, (V, _, _) in models.items():
        lo, hi = [min(v[k] for v in V) for k in range(3)], [max(v[k] for v in V) for k in range(3)]
        P = [",".join(f"{2 * (v[k] - lo[k]) / max(1e-6, hi[k] - lo[k]) - 1:.3f}" for k in range(3)) for v in V[::max(1, len(V) // 120)]]
        out.append(f"[{json.dumps(name)}]={{{','.join('{' + q + '}' for q in P)}}}")
    return "return {" + ",".join(out) + "}"

def compass(x, z): return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][round(math.atan2(z, x) / math.pi * 4) % 8]

def claude(rules, content, model, opens, good):
    """asks a fresh AI that knows nothing of this project; its answer ends with JSON"""
    for _ in range(2): # an answer that cannot be read is asked for once more
        r = subprocess.run(["claude", "-p", "--model", model, "--system-prompt", (HERE / rules).read_text(), "--tools", "", "--strict-mcp-config", "--setting-sources", "",
            "--disable-slash-commands", "--no-session-persistence", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose"],
            input=json.dumps({"type": "user", "message": {"role": "user", "content": content}}) + "\n", capture_output=True, text=True, cwd=tempfile.gettempdir())
        for l in r.stdout.splitlines():
            if l.startswith("{") and (x := json.loads(l)).get("type") == "result":
                said = (x.get("result") or "").strip().strip("`").strip()
                for m in re.finditer(re.escape(opens), said): # the JSON is the last thing it says
                    try: answer = json.loads(said[m.start():])
                    except ValueError: continue
                    if good(answer): return answer, x.get("total_cost_usd") or 0
    raise RuntimeError((r.stdout + r.stderr)[-300:].strip())

def read(lines, found, model):
    """fresh AIs read the map as text, a part of it each: they find what the pictures hide, and say which hints are real"""
    marks = {int(l.split(" ", 2)[0]): l.split(" ", 2)[1] for l in lines}; lines = [f"{l.split(' ', 2)[0]} {l.split(' ', 2)[2]}" for l in lines]
    lines = sorted(lines, key=lambda l: l.split(" ", 1)[1]); T = {int(l.split(" ", 1)[0]): l.split(" | ")[0] for l in lines} # neighbours in the tree stay together
    parts, size = [[]], 0
    for l in lines:
        if size + len(l) > 32000 and parts[-1]: parts.append([]); size = 0
        parts[-1].append(l); size += len(l)
    span = lambda head: max(float(x) for x in head.rsplit(" size ", 1)[1].split(" ")[0].split(","))
    big = [h for h in T.values() if span(h) > 25][:60]
    def ask(part):
        mine = {int(l.split(" ", 1)[0]) for l in part}
        hints = [f"hint {i}: thing {f['id']} {f['name']} at {f['at']}: {f['kind']}, {f['text']}" for i, f in enumerate(found) if f["id"] in mine]
        c = "The big things of the whole map:\n" + "\n".join(big) + "\n\nHints:\n" + ("\n".join(hints) or "none") + "\n\nThe things to check:\n" + "\n".join(part)
        return claude("reader.md", [{"type": "text", "text": c}], model, "{", lambda x: isinstance(x, dict) and isinstance(x.get("claims"), list) and isinstance(x.get("right_hints"), list))
    with concurrent.futures.ThreadPoolExecutor(6) as pool: answers = list(pool.map(ask, parts))
    L = []
    for a, _ in answers:
        for f in a["claims"]:
            if f.get("thing") not in T: continue
            path, rest = T[f["thing"]].split(" ", 1)[1].rsplit(" size ", 1); path, at = path.rsplit(" at ", 1)
            name = path.split(".")[-1]
            L.append(dict(kind="SEEN", sure=False, name=f"{f['part']} of {name}" if f.get("part") and f["part"] != name else name, at=[float(x) for x in at.split(",")], size=[float(x) for x in rest.split(" ")[0].split(",")], path="Workspace." + path, hash=marks[f["thing"]], bet=f.get("bet") or 0,
                text=f"{f.get('problem')} Fix: {f.get('fix')} (from the numbers, {f.get('bet', 0)}% sure)"))
    asked = {int(l.split(" ", 1)[0]) for l in lines}
    return L, sum(c for _, c in answers), {i for a, _ in answers for i in a["right_hints"]}, {i for i, f in enumerate(found) if f["id"] in asked}

def judge(out, views, names, known, signs, model):
    """fresh AIs that did not build the map look at the pictures, about a dozen each, all at the same time"""
    def ask(some):
        c = [{"type": "text", "text": "Already reported, do not repeat: " + "; ".join(known)}] if known else []
        if signs: c.append({"type": "text", "text": "Signs on this map: " + "; ".join(f"{n} says {w!r} at {at}" + (f" facing {compass(d[0], d[2])}" if abs(d[0]) + abs(d[2]) > .5 else "") for _, n, w, at, d in signs)})
        for v in views[:1] + some:
            c += [{"type": "text", "text": f"view {v['n']}, " + ("the map from above, north is up: " if v is views[0] else f"looking {compass(v['look'][0] - v['eye'][0], v['look'][2] - v['eye'][2])}: ") + ", ".join(f"{i} {names[i][1]} ({x},{y})" for i, x, y in v["shows"])},
                  {"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": base64.b64encode((out / f"view{v['n']:02d}.png").read_bytes()).decode()}}]
        c.append({"type": "text", "text": "Now go through them and answer with the JSON list only."})
        return claude("judge.md", c, model, "[", lambda x: isinstance(x, list) and all(isinstance(f, dict) for f in x))
    rest = views[1:]; n = max(1, -(-len(rest) // 13)); size = -(-len(rest) // n)
    with concurrent.futures.ThreadPoolExecutor(6) as pool: answers = list(pool.map(ask, [rest[i:i + size] for i in range(0, len(rest), size)]))
    seen, L = set(), []
    for f in sorted((f for a, _ in answers for f in a if f.get("thing") in names), key=lambda f: -f.get("bet", 0)):
        if f["thing"] in seen: continue
        seen.add(f["thing"]); t = names[f["thing"]]
        L.append(dict(kind="SEEN", sure=False, name=t[1], at=t[2], size=t[3], path=t[4], hash=t[5], bet=f.get("bet") or 0, text=f"{f['problem']} Fix: {f['fix']} (view{f['view']:02d}.png, {f['bet']}% sure)"))
    return L, sum(c for _, c in answers)

def fix(f):
    d, o = f.get("drop"), f.get("out")
    if f["kind"] in ("FLOATING", "RAISED") and d: return f" -> {'lower' if d > 0 else 'raise'} it by {abs(d):.1f}"
    if f["kind"] == "SUNK" and d: return f" -> raise it by {-d:.1f}"
    if f["kind"] == "CLASH" and o: return f" -> move it by about ({', '.join(map(str, o))})"
    return " -> set Anchored = true" if f["kind"] == "FALLS" else ""

def main():
    ap = argparse.ArgumentParser(usage=__doc__)
    ap.add_argument("place"); ap.add_argument("--plan"); ap.add_argument("--out"); ap.add_argument("--all", action="store_true"); ap.add_argument("--accept", action="store_true"); ap.add_argument("--no-pictures", action="store_true")
    ap.add_argument("--pictures", type=int, default=60); ap.add_argument("--models", nargs="*", default=[]); ap.add_argument("--textures", nargs="*", default=[])
    ap.add_argument("--judge", nargs="?", const="sonnet"); ap.add_argument("--wait", type=int, default=20); ap.add_argument("--shadows", action="store_true"); ap.add_argument("--width", type=int, default=1344)
    a = ap.parse_args()
    env = dict(os.environ, PATH=f"{HERE / 'bin'}{os.pathsep}{os.environ['PATH']}")
    engine = shutil.which("rbx-headless", path=env["PATH"]) or stop("rbx-headless is missing: put it in the bin folder next to studcheck.py (github.com/Intelfy-Co/rbx-headless)")
    if str(a.place).endswith(".json") and not shutil.which("rojo", path=env["PATH"]): stop("a .project.json needs Rojo (rojo.space). Without it, save the place as .rbxl and give that")
    if a.judge and not shutil.which("claude"): stop("--judge needs the claude command (Claude Code). Without it, look at the pictures yourself")
    place = pathlib.Path(a.place).resolve()
    if not place.exists(): stop(f"{place} does not exist")
    if place.is_dir(): place = place / "default.project.json"
    out = pathlib.Path(a.out).resolve() if a.out else place.parent / "studcheck-out"
    plan = pathlib.Path(a.plan) if a.plan else place.parent / "studcheck.plan.json"
    if a.plan and not plan.exists(): stop(f"{plan} does not exist")
    try: rules = json.loads(plan.read_text()) if plan.exists() else None
    except ValueError as e: stop(f"{plan} is not good JSON: {e}")
    if rules is not None and not (isinstance(rules, list) and all(isinstance(x, dict) for x in rules)): stop(f"{plan} must be a list of rules like {{\"thing\": \"Hood\", \"above\": \"Stove\"}}")
    out.mkdir(parents=True, exist_ok=True)
    memory = out / "seen.json" # what stood in the map last time, and what was wrong
    past = json.loads(memory.read_text()) if memory.exists() else dict(hashes=[], looked=[], accepted=[])
    before = past if past["hashes"] and not a.all else None
    with tempfile.TemporaryDirectory(prefix="studcheck-") as tmp:
        tmp = pathlib.Path(tmp); (tmp / "shots").mkdir(); (tmp / "assets").mkdir()
        for f in ("boot.luau", "check.luau", "plan.luau", "relations.luau", "read.luau", "shoot.luau"): shutil.copy(HERE / f, tmp)
        models, pictures = {}, {}
        for i, m in enumerate(a.models):
            L, inside = read_glb(pathlib.Path(m)); pic = pathlib.Path(a.textures[i]).read_bytes() if i < len(a.textures) else inside
            models |= L; pictures |= {n: pic for n in L if pic}
        known = past.get("judged", []) if a.judge else past["hashes"] # the judge skips only what a judge has seen
        old = "old={" + ",".join(f'"{h}"' for h in known) + "}," if before and known else ""
        said = f"plan={json.dumps(json.dumps(rules))}," if rules is not None else "" # plain ASCII, so Lua reads the string as it is
        def config(where, page=1):
            where.mkdir(exist_ok=True)
            (where / "config.luau").write_text(f'return {{{old}{said}page={page},room=60000,read={str(bool(a.judge)).lower()},shadows={str(a.shadows).lower()},wait={a.wait},pictures={0 if a.no_pictures else a.pictures},width={a.width}}}')
        config(tmp)
        (tmp / "samples.luau").write_text(lua_samples(models))
        def run(script, at=place):
            return subprocess.run([engine, "--project", str(at), "--players", "0", "--duration", "0", "--timeout", "300", "--heap-mib", "2048",
                "--assets", str(tmp / "assets"), "--screenshots", str(tmp / "shots"), str(tmp / script)], capture_output=True, text=True, env=env)
        def measure(page=1): # one page of the answer: its lines, how many pages there are, and a sum that is the same for each
            at = tmp / f"page{page}"; config(at, page)
            for f in ("boot.luau", "check.luau", "plan.luau", "relations.luau", "read.luau", "samples.luau"): shutil.copy(tmp / f, at)
            r = run(f"{at.name}/check.luau"); L = [l for l in r.stdout.splitlines() if l.startswith("@@")]
            end = L[-1].split() if L and L[-1].startswith("@@DONE ") else None
            return L[:-1], end and (int(end[2]), end[3]) if end and int(end[1]) == len(L) - 1 else None, r.stdout + r.stderr
        told, end, log = measure()
        if end and end[0] > 1:
            with concurrent.futures.ThreadPoolExecutor(4) as pool: rest = list(pool.map(measure, range(2, end[0] + 1)))
            if any(e != end for _, e, _ in rest): stop("the map is built differently every time, so its results could not be put together. Give Random.new a fixed number while you check it")
            for L, _, _ in rest: told += L
        got = lambda k: [json.loads(l[4:]) for l in told if l.startswith("@@" + k + " ")]
        if not end and "[output truncated]" in log: stop("the answer was cut off, most likely because the map's own scripts print a lot. Take their print lines out while you check it")
        if not end or not got("S"): stop("the map could not be measured to the end:\n" + "\n".join(l for l in log.splitlines() if not l.startswith("@@"))[-1500:])
        S, found, views, errors = got("S")[0], got("F"), got("V"), got("E")
        names = {t[0]: t for t in got("T")}
        hashes = [h for l in told if l.startswith("@@H") for h in l[4:].split()]
        for p in out.glob("view*.png"): p.unlink()
        if views:
            (tmp / "models.luau").write_text(lua_models(models)); (tmp / "turned.luau").write_text("return {" + ",".join(f"[{json.dumps(m[0])}]=true" for m in got("M") if m[3]) + "}")
            for name, num in got("I"): # the engine looks a texture up by its Roblox number
                if name in pictures: (tmp / "assets" / f"{num}.png").write_bytes(pictures[name])
            n = min(max(1, (os.cpu_count() or 4) // 3), 1 + len(views) // 5) if models else 1 # real models are drawn on one core each
            jobs = []
            for k in range(n):
                (tmp / f"job{k}").mkdir()
                for f in ("boot", "shoot", "config", "models", "turned"): shutil.copy(tmp / f"{f}.luau", tmp / f"job{k}")
                (tmp / f"job{k}" / "share.luau").write_text("return {" + ",".join("{" + ",".join(map(str, [v["n"], *v["eye"], *v["look"]])) + "}" for v in views[k::n]) + "}")
            with concurrent.futures.ThreadPoolExecutor(n) as pool: jobs = list(pool.map(lambda k: run(f"job{k}/shoot.luau"), range(n)))
            for j in jobs:
                if "@@DONE" not in j.stdout: stop("the pictures could not be taken:\n" + (j.stdout + j.stderr)[-1500:])
            for v in views: shutil.move(tmp / "shots" / f"view{v['n']:02d}.png", out)
    if S["things"] == 0: stop("the map is empty: nothing visible was built. Does a script build it after a button or a menu?")
    key = lambda f: f'{f["kind"]} {f["name"]} {[round(x) for x in f["at"]]}'
    accepted, looked = set(past["accepted"]), set(past["looked"]) if before else set()
    if a.accept: accepted |= {key(f) for f in found}
    hidden = [f for f in found if key(f) in accepted]
    again = [f for f in found if key(f) not in accepted and not f["sure"] and key(f) in looked]
    new = [f for f in found if key(f) not in accepted and f not in again] # what must be fixed is told every time, until it is
    blurry = sorted((q, m[0]) for m in got("M") if m[0] in pictures and (q := sharpness(models[m[0]], pictures[m[0]], m[1])) and q < 40)
    seen, cost, failed = [], None, None
    lines, doubt = [l[4:] for l in told if l.startswith("@@L ")], []
    if a.judge and (views or lines): # one AI looks at the pictures, another reads the numbers
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            eyes = pool.submit(judge, out, views, names, [f"{f['name']} at {f['at']}: {f['text']}" for f in found if f["sure"]], got("W"), a.judge) if views else None
            text = pool.submit(read, lines, found, a.judge) if lines else None
            try:
                seen, cost = eyes.result() if eyes else ([], 0)
                if text:
                    more, price, right, asked = text.result(); seen = more + seen; cost += price
                    for i in asked - right:
                        if found[i]["sure"]: found[i].update(sure=False, text=found[i]["text"] + " (but the AI that read the numbers thinks it is fine)")
                        elif found[i] in new: doubt.append(found[i])
                    new = [f for f in new if f not in doubt]
            except RuntimeError as e: failed = str(e)
            doubt += [f for f in seen if f["bet"] < 50]; seen = [f for f in seen if f["bet"] >= 50]
    now = set(hashes) # what the AIs saw is told again until the thing is changed or accepted
    old_seen = [] if a.accept or not before or a.judge and a.all else [f for f in past.get("claims", []) if f["hash"] in now and f["text"] not in {s["text"] for s in seen}]
    memory.write_text(json.dumps(dict(hashes=hashes, claims=[] if a.accept else seen + old_seen, judged=hashes if a.judge and failed is None else past.get("judged", []), looked=[key(f) for f in found if not f["sure"]], accepted=sorted(accepted))))
    L = []
    if failed is not None: L += [f"JUDGE NOT DONE, only what can be measured is below. It said: {failed}", ""]
    if errors: L += [f"WARNING: {S['errors']} script errors while the map was built, so parts of it may be missing. First: {errors[0][0]}", ""]
    def tell(title, some): # one line for each thing; the same news about several of a kind is told once
        L.extend(["", title]); things, group = {}, {}
        for f in some: things.setdefault((f["path"], tuple(f["at"])), []).append(f)
        for fs in things.values(): group.setdefault((fs[0]["kind"], re.sub(r"[\s_.-]*\d+$", "", fs[0]["name"])), []).append(fs)
        for g in group.values():
            told = {}
            for fs in g: told.setdefault("; also: ".join(f["text"] + fix(f) for f in fs), []).append(fs[0])
            for text, same in list(told.items())[:4]:
                L.append(f'  {same[0]["kind"]:10} {same[0]["name"]} at ' + " ".join(f"({', '.join(map(str, f['at']))})" for f in same[:8]) + (f" and {len(same) - 8} more" if len(same) > 8 else "") + f": {text}")
            if len(told) > 4: L.append(f"  {'':10} ... and {len(told) - 4} more {g[0][0]['name']} like this, all in report.json")
    sure, maybe = [f for f in new if f["sure"]], [f for f in new if not f["sure"]]
    if before:
        now, then = set(hashes), set(before["hashes"])
        L.append(f"Since the last run: {len(now - then)} things new or changed, {len(then - now)} gone or changed." + (f" {len(again)} things to look at were told before and are unchanged (--all lists them)." if again else ""))
    lost = sorted({l[4:] for l in told if l.startswith("@@N ")})
    if rules is not None: L.append(f"PLAN: {len(rules)} rules checked." + (f" NOT IN THE MAP, so not checked: {', '.join(lost)}." if lost else ""))
    if hidden: L.append(f"{len(hidden)} accepted as on purpose are not listed.")
    L.append(f"{S['things']} things checked: {len(sure)} to fix, {len(maybe)} to look at" + (f", {len(seen)} seen by the judge (${cost:.2f})" if cost is not None else "") + ".")
    if sure: tell("FIX (measured, almost always a mistake)", sure)
    if maybe: tell("LOOK (may be on purpose: check it against what you meant)", maybe)
    seen += old_seen
    if seen: tell("SEEN (fresh AIs looked at the pictures and read the numbers; they can be wrong)", seen)
    if doubt: L += ["", f"{len(doubt)} left out, because the AIs think they are probably fine: " + ", ".join(f"{f['name']} ({f['kind'].lower()})" for f in doubt[:30])]
    if S["found"] > len(found): L += [f"... and {S['found'] - len(found)} more. Fix these first and run again."]
    if blurry: L += ["", f"BLURRY up close (under 40 picture dots per stud), {len(blurry)} models: " + ", ".join(f"{n} {q:.0f}" for q, n in blurry[:12])]
    if S["meshes"] and not models: L += ["", f"{S['meshes']} uploaded models are drawn as plain rough shapes. Give your .glb files with --models to see them as they are."]
    if views:
        L += ["", f"PICTURES in {out} ({len(views)}{'' if not S['unseen'] else '; no good view of ' + str(S['unseen']) + ' things'}). In each: name (across %, down %)"]
        for v in views: L += [f"  view{v['n']:02d}.png  " + ", ".join(f"{names[i][1]} ({x},{y})" for i, x, y in v["shows"])]
    (out / "report.txt").write_text("\n".join(L)); (out / "report.json").write_text(json.dumps(dict(summary=S, found=new + seen, doubt=doubt, views=views, things=list(names.values()), errors=errors)))
    print("\n".join(L))
    sys.exit(2 if failed is not None else 1 if new or seen or errors else 0)

if __name__ == "__main__": main()
