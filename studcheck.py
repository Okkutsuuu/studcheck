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
           --judge [MODEL]       also let a fresh AI look at the pictures (needs the claude command; default sonnet, about $0.50; opus finds the same for twice the price)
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

def judge(out, views, names, known, signs, model):
    """fresh AIs that did not build the map look at the pictures, about a dozen each, all at the same time"""
    def ask(some):
        c = [{"type": "text", "text": "Already reported, do not repeat: " + "; ".join(known)}] if known else []
        if signs: c.append({"type": "text", "text": "Signs on this map: " + "; ".join(f"{n} says {w!r} at {at}" + (f" facing {compass(d[0], d[2])}" if abs(d[0]) + abs(d[2]) > .5 else "") for _, n, w, at, d in signs)})
        for v in views[:1] + some:
            c += [{"type": "text", "text": f"view {v['n']}, " + ("the map from above, north is up: " if v is views[0] else f"looking {compass(v['look'][0] - v['eye'][0], v['look'][2] - v['eye'][2])}: ") + ", ".join(f"{i} {names[i][1]} ({x},{y})" for i, x, y in v["shows"])},
                  {"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": base64.b64encode((out / f"view{v['n']:02d}.png").read_bytes()).decode()}}]
        c.append({"type": "text", "text": "Now go through them and answer with the JSON list only."})
        for _ in range(2): # an answer that cannot be read is asked for once more
            r = subprocess.run(["claude", "-p", "--model", model, "--system-prompt", (HERE / "judge.md").read_text(), "--tools", "", "--strict-mcp-config", "--setting-sources", "",
                "--disable-slash-commands", "--no-session-persistence", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose"],
                input=json.dumps({"type": "user", "message": {"role": "user", "content": c}}) + "\n", capture_output=True, text=True, cwd=tempfile.gettempdir())
            for l in r.stdout.splitlines():
                if l.startswith("{") and (x := json.loads(l)).get("type") == "result":
                    said = (x.get("result") or "").strip().strip("`").strip()
                    for m in re.finditer(r"\[", said): # the list is the last thing it says
                        try: claims = json.loads(said[m.start():])
                        except ValueError: continue
                        if all(isinstance(f, dict) for f in claims): return claims, x.get("total_cost_usd") or 0
        raise RuntimeError((r.stdout + r.stderr)[-300:].strip())
    rest = views[1:]; n = max(1, -(-len(rest) // 13)); size = -(-len(rest) // n)
    with concurrent.futures.ThreadPoolExecutor(6) as pool: answers = list(pool.map(ask, [rest[i:i + size] for i in range(0, len(rest), size)]))
    seen, L = set(), []
    for f in sorted((f for a, _ in answers for f in a if f.get("thing") in names), key=lambda f: -f.get("bet", 0)):
        if f["thing"] in seen: continue
        seen.add(f["thing"]); t = names[f["thing"]]
        L.append(dict(kind="SEEN", sure=False, name=t[1], at=t[2], size=t[3], path=t[4], text=f"{f['problem']} Fix: {f['fix']} (view{f['view']:02d}.png, {f['bet']}% sure)"))
    return L, sum(c for _, c in answers)

def fix(f):
    d, o = f.get("drop"), f.get("out")
    if f["kind"] in ("FLOATING", "RAISED") and d: return f" -> lower it by {d:.1f}"
    if f["kind"] == "SUNK" and d: return f" -> raise it by {-d:.1f}"
    if f["kind"] == "CLASH" and o: return f" -> move it by about ({', '.join(map(str, o))})"
    return " -> set Anchored = true" if f["kind"] == "FALLS" else ""

def main():
    ap = argparse.ArgumentParser(usage=__doc__)
    ap.add_argument("place"); ap.add_argument("--out"); ap.add_argument("--all", action="store_true"); ap.add_argument("--accept", action="store_true"); ap.add_argument("--no-pictures", action="store_true")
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
    out.mkdir(parents=True, exist_ok=True)
    memory = out / "seen.json" # what stood in the map last time, and what was wrong
    past = json.loads(memory.read_text()) if memory.exists() else dict(hashes=[], looked=[], accepted=[])
    before = past if past["hashes"] and not a.all else None
    with tempfile.TemporaryDirectory(prefix="studcheck-") as tmp:
        tmp = pathlib.Path(tmp); (tmp / "shots").mkdir(); (tmp / "assets").mkdir()
        for f in ("boot.luau", "check.luau", "shoot.luau"): shutil.copy(HERE / f, tmp)
        models, pictures = {}, {}
        for i, m in enumerate(a.models):
            L, inside = read_glb(pathlib.Path(m)); pic = pathlib.Path(a.textures[i]).read_bytes() if i < len(a.textures) else inside
            models |= L; pictures |= {n: pic for n in L if pic}
        old = "old={" + ",".join(f'"{h}"' for h in before["hashes"]) + "}," if before else ""
        (tmp / "config.luau").write_text(f'return {{{old}shadows={str(a.shadows).lower()},wait={a.wait},pictures={0 if a.no_pictures else a.pictures},width={a.width}}}')
        (tmp / "samples.luau").write_text(lua_samples(models))
        def run(script, at=place):
            return subprocess.run([engine, "--project", str(at), "--players", "0", "--duration", "0", "--timeout", "300", "--heap-mib", "2048",
                "--assets", str(tmp / "assets"), "--screenshots", str(tmp / "shots"), str(tmp / script)], capture_output=True, text=True, env=env)
        r = run("check.luau")
        log = r.stdout + r.stderr
        got = lambda k: [json.loads(l[4:]) for l in r.stdout.splitlines() if l.startswith("@@" + k + " ")]
        if not got("S") or "@@DONE" not in r.stdout: stop("the map could not be measured to the end:\n" + "\n".join(l for l in log.splitlines() if not l.startswith("@@"))[-1500:])
        S, found, views, errors = got("S")[0], got("F"), got("V"), got("E")
        names = {t[0]: t for t in got("T")}
        hashes = [h for l in r.stdout.splitlines() if l.startswith("@@H") for h in l[4:].split()]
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
    if views and a.judge:
        try: seen, cost = judge(out, views, names, [f"{f['name']} at {f['at']}: {f['text']}" for f in found if f["sure"]], got("W"), a.judge)
        except RuntimeError as e: failed = str(e)
    memory.write_text(json.dumps(dict(hashes=hashes, looked=[key(f) for f in found if not f["sure"]], accepted=sorted(accepted))))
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
    if hidden: L.append(f"{len(hidden)} accepted as on purpose are not listed.")
    L.append(f"{S['things']} things checked: {len(sure)} to fix, {len(maybe)} to look at" + (f", {len(seen)} seen by the judge (${cost:.2f})" if cost is not None else "") + ".")
    if sure: tell("FIX (measured, almost always a mistake)", sure)
    if maybe: tell("LOOK (may be on purpose: check it against what you meant)", maybe)
    if seen: tell("SEEN (a fresh AI looked at the pictures; it can be wrong)", seen)
    if S["found"] > len(found): L += [f"... and {S['found'] - len(found)} more. Fix these first and run again."]
    if blurry: L += ["", f"BLURRY up close (under 40 picture dots per stud), {len(blurry)} models: " + ", ".join(f"{n} {q:.0f}" for q, n in blurry[:12])]
    if S["meshes"] and not models: L += ["", f"{S['meshes']} uploaded models are drawn as plain rough shapes. Give your .glb files with --models to see them as they are."]
    if views:
        L += ["", f"PICTURES in {out} ({len(views)}{'' if not S['unseen'] else '; no good view of ' + str(S['unseen']) + ' things'}). In each: name (across %, down %)"]
        for v in views: L += [f"  view{v['n']:02d}.png  " + ", ".join(f"{names[i][1]} ({x},{y})" for i, x, y in v["shows"])]
    (out / "report.txt").write_text("\n".join(L)); (out / "report.json").write_text(json.dumps(dict(summary=S, found=new + seen, views=views, things=list(names.values()), errors=errors)))
    print("\n".join(L))
    sys.exit(2 if failed is not None else 1 if new or seen or errors else 0)

if __name__ == "__main__": main()
