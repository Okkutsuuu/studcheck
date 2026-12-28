#!/usr/bin/env python3
"""studcheck: finds things that are placed wrong in a Roblox map, without opening Studio.

  studcheck.py PLACE            a .rbxl/.rbxlx file, or a Rojo project (.project.json or its folder)
  options: --out DIR             where the report and pictures go (default: studcheck-out next to the place)
           --all                 look at everything again, not only at what changed since the last run
           --accept              everything it reports now is on purpose: do not report it again
           --no-pictures         only measure: a quick look, that also tries no repairs
           --about NAME          where things with this name stand and what is round them, from the last run (at once, nothing is measured)
           --try MOVES.json      what if? Moves, turns, takes away or adds things on a copy, and says what that solves and breaks:
                                 [{"thing": "Table", "at": [4, 1, 4], "move": [6, 0, 0], "turn": 90}, {"thing": "Bench", "take": true},
                                  {"add": {"name": "Lamp", "size": [1, 2, 1], "at": [10, 1, 10]}}]   ("at" says which one, when several have that name)
           --pictures N          at most N pictures (default 36)
           --models A.glb ...    your model files, for real pictures and a sharpness check
           --textures A.png ...  their textures, in the same order, when they are not inside the .glb
           --judge [MODEL]       also let fresh AIs read the map as numbers and look at the pictures (needs the claude command; default sonnet, about $0.30 to $0.85 the first time, cents after a change)
           --plan FILE           what you meant to build (default: studcheck.plan.json next to the place, if there is one)
           --wait N              game seconds the map may take to build itself (default 20)

Exit code: 0 nothing wrong, 1 something to fix or look at, 2 the check itself could not be done."""
import argparse, base64, collections, concurrent.futures, hashlib, itertools, json, math, os, pathlib, re, shutil, sqlite3, struct, subprocess, sys, tempfile
import world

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

class Broken(Exception): pass

class Session:
    """one run of the map inside the simulator. It stays open, so the map is built and measured once however long the answer is"""
    def __init__(self, engine, place, assets, env):
        self.said, self.n = tempfile.TemporaryFile("w+"), 0
        self.p = subprocess.Popen([engine, "mcp", "--project", str(place), "--assets", str(assets), "--heap-mib", "2048", "--timeout", "300"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.said, text=True, encoding="utf-8", env=env)
        try:
            self.ask("initialize", protocolVersion="2025-06-18", capabilities={}, clientInfo=dict(name="studcheck", version="4.5"))
            self.send(dict(method="notifications/initialized"))
            self.call("start_server", players=0, seed=1)
            self.run("_G.files, _G.made = {}, {} return 0")
        except Broken: self.close(); raise
    def send(self, what):
        try: self.p.stdin.write(json.dumps(dict(jsonrpc="2.0", **what)) + "\n"); self.p.stdin.flush()
        except OSError: pass # it is gone: the answer that does not come tells why
    def ask(self, method, **more):
        self.n += 1; self.send(dict(id=self.n, method=method, params=more))
        for l in self.p.stdout:
            x = json.loads(l)
            if x.get("id") == self.n:
                if "error" in x: raise Broken(x["error"].get("message"))
                return x["result"]
        self.said.seek(0); raise Broken(self.said.read()[-1500:] or "the simulator stopped")
    def call(self, tool, **more):
        r = self.ask("tools/call", name=tool, arguments=more)
        if r.get("isError"): raise Broken("\n".join(c.get("text", "") for c in r["content"]))
        return r["structuredContent"]
    def run(self, code): # every piece of code we send gives something back, so nothing back means that it broke
        r = self.call("execute_luau", session="server-1", code=code)
        if "value" not in r: raise Broken(r.get("log", "")[-1500:])
        return r["value"]
    def give(self, name, text): # a file of ours; one message may hold 64 KB
        for k in range(0, len(text), 40000):
            piece, q = text[k:k + 40000], "="
            while f"]{q}]" in piece + "]": q += "="
            self.run(f"_G.files.{name} = (_G.files.{name} or '') .. [{q}[\n{piece}]{q}] return 0")
    def start(self, name): # runs one of our files; they find each other with require
        return self.run(f"""local function get(name)
	if _G.made[name] == nil then
		local m = Instance.new("ModuleScript")
		m.Name, m.Source = name, "return function(require, headless) " .. _G.files[name] .. "\\nend"
		_G.made[name] = require(m)(function(n) return get(string.sub(n, 3)) end, headless)
	end
	return _G.made[name]
end
local pages = get("{name}")
return #pages""")
    def answer(self, name): # what it gave back, piece by piece
        L = []
        for k in range(1, self.start(name) + 1): L += self.run(f'return table.concat(_G.made.{name}[{k}], "\\n")').split("\n")
        return L
    def close(self):
        self.p.stdin.close()
        try: self.p.wait(10)
        except subprocess.TimeoutExpired: self.p.kill(); self.p.wait()
        self.p.stdout.close(); self.said.close()

def rehearse(wrong_after, known, choices):
    """finds a move for each finding that solves it and breaks nothing, all of them together on one copy of the map.
    wrong_after(moves): what is wrong then. known: what is wrong now. choices: what may solve each finding, best first"""
    def failed(moves): # which of these do not solve their finding or break something, and why
        now = {x["key"]: x for x in wrong_after(list(moves.values()))}
        why = {k: "the problem stays" for k in moves if k in now}
        for x in (x for k, x in now.items() if k not in known):
            of = {int(n) for n in x["key"].split()[-2:]}
            far = lambda k: math.dist(x["at"], [min(max(c, a), b) for c, a, b in zip(x["at"], moves[k]["lo"], moves[k]["hi"])]) # to the place that was changed
            for k in [k for k, m in moves.items() if of & set(m["parts"])] or [min(moves, key=far)]: why.setdefault(k, f"then {x['name']} is {x['kind']}: {x['text']}")
        return why, now
    rounds = [] # moves of different things are tried on the same copy
    for i in range(4):
        for k, L in choices.items():
            if i < len(L):
                free = next((r for r in rounds if k not in r and not any(set(m["parts"]) & set(L[i]["parts"]) for m in r.values())), None)
                if free is None: rounds.append(free := {})
                free[k] = L[i]
    rounds = rounds[:6]
    with concurrent.futures.ThreadPoolExecutor(min(8, max(1, (os.cpu_count() or 4) // 2))) as pool: tried = list(pool.map(lambda r: failed(r)[0], rounds))
    good, why = {}, {}
    for k, L in choices.items():
        for m in L:
            r = next((i for i, r in enumerate(rounds) if r.get(k) is m), None)
            if r is None: continue
            if k in tried[r]: why.setdefault(k, tried[r][k])
            elif not any(set(m["parts"]) & set(o["parts"]) for o in good.values()): good[k] = m; break
    while good: # alone they work: now all of them together
        bad, now = failed(good)
        if not bad: return good, {k: v for k, v in why.items() if k in now}, {k for k in choices if k not in now and k not in good}
        for k in bad: why[k] = bad[k]; del good[k]
    return {}, why, set()

bills = [] # what every answer cost, also one that could not be used; None when it did not say
def spent(): return sum(b or 0 for b in bills)

def claude(rules, content, model, opens, good, *more):
    """asks a fresh AI that knows nothing of this project; its answer ends with JSON"""
    for _ in range(2): # an answer that cannot be read is asked for once more
        r = subprocess.run(["claude", "-p", "--model", model, "--system-prompt", (HERE / rules).read_text(), "--tools", "", "--strict-mcp-config", "--setting-sources", "",
            "--disable-slash-commands", "--no-session-persistence", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", *more],
            input=json.dumps({"type": "user", "message": {"role": "user", "content": content}}) + "\n", capture_output=True, text=True, cwd=tempfile.gettempdir(), env=dict(os.environ, DISABLE_PROMPT_CACHING="1")) # nothing is asked twice, and storing the question for reuse costs extra
        x = {}
        for l in r.stdout.splitlines():
            try: y = json.loads(l)
            except ValueError: continue
            if isinstance(y, dict) and y.get("type") == "result": x = y
        bills.append(x.get("total_cost_usd"))
        said = (x.get("result") or "").strip().strip("`").strip()
        for m in re.finditer(re.escape(opens), said): # the JSON is the last thing it says
            try: answer = json.loads(said[m.start():])
            except ValueError: continue
            if good(answer): return answer
    raise RuntimeError((r.stdout + r.stderr)[-300:].strip())

def split(line): # "path at x,y,z size x,y,z foot h" -> its pieces
    path, rest = line.split(" ", 1)[1].rsplit(" size ", 1); path, at = path.rsplit(" at ", 1)
    return path, [float(x) for x in at.split(",")], [float(x) for x in rest.split(" ")[0].split(",")]

def read(lines, areas, found, claims, fresh, model):
    """fresh AIs read the map as text, a part of it each: they find what the pictures hide, say which hints are real, and which earlier claims still hold"""
    marks = {int(l.split(" ", 2)[0]): l.split(" ", 2)[1] for l in lines}; lines = [f"{l.split(' ', 2)[0]} {l.split(' ', 2)[2]}" for l in lines]
    lines = sorted(lines, key=lambda l: l.split(" ", 1)[1]); T = {int(l.split(" ", 1)[0]): l.split(" | ")[0] for l in lines} # neighbours in the tree stay together
    n = max(1, math.ceil(sum(map(len, lines)) / 24000)); full = sum(map(len, lines)) / n
    parts, size = [[]], 0
    for l in lines:
        if size >= full and len(parts) < n: parts.append([]); size = 0
        parts[-1].append(l); size += len(l)
    whole = {l.split(" ", 1)[0]: l for l in lines}
    for p in parts: # "made as 12" says nothing to an AI that does not get 12, so it is told in full there
        mine = {l.split(" ", 1)[0] for l in p}
        p[:] = [re.sub(r"(?<= \| )made and turned exactly as (\d+)", lambda m: m[0] if m[1] in mine else whole[m[1]].split(" | ")[1], l) for l in p]
    hint = lambda i, f: f"hint {i}: thing {f['id']} {f['name']} at {f['at']}: {f['kind']}, {f['text']}"
    asked = [i for i, f in enumerate(found) if f.get("id") in T and f["kind"] != "PLAN"] # a broken plan is a fact, not a hint
    old = {len(found) + k: f for k, f in enumerate(claims)}
    def ask(part):
        mine = {int(l.split(" ", 1)[0]) for l in part}
        hints = [hint(i, found[i]) for i in asked if found[i]["id"] in mine] + [hint(i, f) + " (an earlier check said this, things have moved since: does it still hold?)" for i, f in old.items() if f["id"] in mine]
        sure = [f"{f['name']} at {f['at']}: {f['text']}" for f in found if f["kind"] == "PLAN" and f.get("id") in mine]
        c = "The areas of the whole map:\n" + "\n".join(areas) + "\n\nHints:\n" + ("\n".join(hints) or "none") + ("\n\nAlready certain, do not repeat:\n" + "\n".join(sure) if sure else "")
        if fresh is not None: c += "\n\nThe builder just changed or added: " + ", ".join(str(i) for i in sorted(mine) if marks[i] in fresh) + ". The other things stand near a change, or near a place that something left. What did the change break or leave behind? Look at every change together with its neighbours."
        return claude("reader.md", [{"type": "text", "text": c + "\n\nThe things to check:\n" + "\n".join(part)}], model, "{", lambda x: isinstance(x, dict) and isinstance(x.get("claims"), list) and isinstance(x.get("right_hints"), list))
    with concurrent.futures.ThreadPoolExecutor(8) as pool: answers = list(pool.map(ask, parts))
    L = []
    for a in answers:
        for f in a["claims"]:
            if f.get("thing") not in T: continue
            path, at, size = split(T[f["thing"]]); name = path.split(".")[-1]
            L.append(dict(kind="SEEN", by="numbers", sure=False, id=f["thing"], name=f"{f['part']} of {name}" if f.get("part") and f["part"] != name else name, at=at, size=size, path="Workspace." + path, hash=marks[f["thing"]], bet=f.get("bet") or 0,
                text=f"{f.get('problem')} Fix: {f.get('fix')} (from the numbers, {f.get('bet', 0)}% sure)"))
    right = {i for a in answers for i in a["right_hints"]}
    return L, set(asked) - right, [f for i, f in old.items() if i in right], [f for i, f in old.items() if i not in right]

def judge(out, views, names, known, signs, model):
    """fresh AIs that did not build the map look at the pictures, about a dozen each, all at the same time"""
    def ask(some):
        c = [{"type": "text", "text": "Already reported, do not repeat: " + "; ".join(known)}] if known else []
        if signs: c.append({"type": "text", "text": "Signs on this map: " + "; ".join(f"{n} says {w!r} at {at}" + (f" facing {compass(d[0], d[2])}" if abs(d[0]) + abs(d[2]) > .5 else "") for _, n, w, at, d in signs)})
        for v in views[:1] + some:
            c += [{"type": "text", "text": f"view {v['n']}, " + ("the map from above, north is up: " if v is views[0] else f"looking {compass(v['look'][0] - v['eye'][0], v['look'][2] - v['eye'][2])}: ") + ", ".join(f"{i} {names[i][1]} ({x},{y})" for i, x, y in v["shows"])},
                  {"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": base64.b64encode((out / f"view{v['n']:02d}.png").read_bytes()).decode()}}]
        c.append({"type": "text", "text": "Now go through them and answer with the JSON list only."})
        return claude("judge.md", c, model, "[", lambda x: isinstance(x, list) and all(isinstance(f, dict) for f in x), "--effort", "low") # more thinking found nothing more in pictures
    rest = views[1:]; n = max(1, -(-len(rest) // 18)); size = -(-len(rest) // n)
    with concurrent.futures.ThreadPoolExecutor(6) as pool: answers = list(pool.map(ask, [rest[i:i + size] for i in range(0, len(rest), size)]))
    seen, L = set(), []
    for f in sorted((f for a in answers for f in a if f.get("thing") in names), key=lambda f: -f.get("bet", 0)):
        if f["thing"] in seen: continue
        seen.add(f["thing"]); t = names[f["thing"]]
        L.append(dict(kind="SEEN", by="pictures", sure=False, name=t[1], at=t[2], size=t[3], path=t[4], hash=t[5], id=t[0], bet=f.get("bet") or 0, text=f"{f['problem']} Fix: {f['fix']} (view{f['view']:02d}.png, {f['bet']}% sure)"))
    return L

WITH = dict(near=["within"], faces=["front", "back"], clear=["front", "back"], step=["rise"]) # what else decides about a demand
def demand(rule, word): # one demand of one rule, the same as long as the plan asks the same
    return json.dumps({k: rule[k] for k in ("thing", word, *WITH.get(word, [])) if k in rule}, sort_keys=True)

def fix(f):
    r = f.get("repair", {})
    if r.get("works"): return f" -> {r['say']} [tried: " + (f"it is no longer {f['kind']}, but the plan wants it {f['unsure']}, which is not in the map]" if f.get("unsure") else "solves it]")
    if r: return plain(f) + f" [tried, but {r['why'][:150]}]"
    return plain(f)

def made_by(chains): # the script lines that made these things: the ones they share, or else the first of each
    chains = [c for c in chains if c]; first = list(dict.fromkeys(c[0] for c in chains))
    L, by = ([s[0] for s in itertools.takewhile(lambda s: len(set(s)) == 1, zip(*chains))], " < ") if len(first) == 1 else (first[:6], ", ")
    return by.join(x if i == 0 or x.split(":")[0] != L[i - 1].split(":")[0] else x.split(":")[1] for i, x in enumerate(L)) + (f" and {len(first) - 6} more" if len(first) > 6 else "")

def plain(f): # the first idea, not tried
    d, o = f.get("drop"), f.get("out")
    if f["kind"] in ("FLOATING", "RAISED") and d: return f" -> {'lower' if d > 0 else 'raise'} it by {abs(d):.1f}"
    if f["kind"] == "SUNK" and d: return f" -> raise it by {-d:.1f}"
    if f["kind"] == "CLASH" and o: return f" -> move it by about ({', '.join(map(str, o))}), or {f['into']} the other way"
    return " -> set Anchored = true" if f["kind"] == "FALLS" else ""

def main():
    ap = argparse.ArgumentParser(usage=__doc__)
    ap.add_argument("place"); ap.add_argument("--plan"); ap.add_argument("--out"); ap.add_argument("--all", action="store_true"); ap.add_argument("--accept", action="store_true"); ap.add_argument("--try", dest="try_"); ap.add_argument("--about"); ap.add_argument("--no-pictures", action="store_true")
    ap.add_argument("--pictures", type=int, default=36); ap.add_argument("--models", nargs="*", default=[]); ap.add_argument("--textures", nargs="*", default=[])
    ap.add_argument("--judge", nargs="?", const="sonnet"); ap.add_argument("--wait", type=int, default=20); ap.add_argument("--shadows", action="store_true"); ap.add_argument("--width", type=int, default=1000)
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
    placed = hashlib.sha256(place.read_bytes()).hexdigest() if place.suffix != ".json" else None
    if a.about:
        try: print(world.about(out / "world.db", a.about, placed))
        except (sqlite3.DatabaseError, OSError) as exc: stop(f"Cannot read map memory: {exc}")
        sys.exit()
    memory = out / "seen.json" # what stood in the map last time, and what was wrong
    past = json.loads(memory.read_text()) if memory.exists() else {}
    if past.get("version") != 5: past = dict(accepted=past.get("accepted", []))
    before = past if past.get("things") and not a.all else None
    sha = lambda *x: hashlib.sha256(b"\0".join(x)).hexdigest()[:16]
    rules_of = {f: sha((HERE / f).read_bytes(), str(a.judge).encode()) for f in ("judge.md", "reader.md")} # an answer only counts for the questions and the model that gave it
    measurer = sha(json.dumps([a.wait, len(a.models)]).encode(), *[f.read_bytes() for f in sorted(HERE.glob("*.luau"))], *[pathlib.Path(m).read_bytes() for m in a.models])
    sig = None
    if place.suffix != ".json":
        sig = sha(place.read_bytes(), json.dumps([rules, a.judge, a.no_pictures, a.pictures, a.wait, a.shadows, a.width]).encode(), *[f.read_bytes() for f in sorted(HERE.glob("*.luau")) + [HERE / "studcheck.py", HERE / "world.py", HERE / "judge.md", HERE / "reader.md"]], *[pathlib.Path(m).read_bytes() for m in a.models + a.textures])
        if before and sig == past.get("sig") and not a.accept and not a.try_ and (out / "report.txt").exists():
            print("Nothing changed since the last run, so this is the same report ($0).\n" + (out / "report.txt").read_text()); sys.exit(past["code"])
    with tempfile.TemporaryDirectory(prefix="studcheck-") as tmp:
        tmp = pathlib.Path(tmp); (tmp / "shots").mkdir(); (tmp / "assets").mkdir()
        for f in ("boot.luau", "shoot.luau"): shutil.copy(HERE / f, tmp)
        models, pictures = {}, {}
        for i, m in enumerate(a.models):
            L, inside = read_glb(pathlib.Path(m)); pic = pathlib.Path(a.textures[i]).read_bytes() if i < len(a.textures) else inside
            models |= L; pictures |= {n: pic for n in L if pic}
        seen_by = lambda who: past.get(who, []) if before and (not a.judge or past.get("rules", {}).get(who) == rules_of[who]) else None
        quote = lambda name, L: "" if L is None else name + "={" + ",".join(f'"{h}"' for h in L) + "},"
        looked_at = seen_by("judge.md") if a.judge else before and before["things"]
        old = quote("looked", looked_at) + quote("wasread", seen_by("reader.md") if a.judge else None)
        if before: old += f"was={json.dumps(json.dumps(sorted({x[0][1] for x in before['wrong']})))},"
        said = f"plan={json.dumps(json.dumps(rules))}," if rules is not None else "" # plain ASCII, so Lua reads the string as it is
        config = f'return {{{old}{said}read={str(bool(a.judge)).lower()},shadows={str(a.shadows).lower()},wait={a.wait},pictures={0 if a.no_pictures else a.pictures},width={a.width}}}'
        (tmp / "config.luau").write_text(config)
        def run(script, at=place):
            return subprocess.run([engine, "--project", str(at), "--players", "0", "--duration", "0", "--timeout", "300", "--heap-mib", "2048",
                "--assets", str(tmp / "assets"), "--screenshots", str(tmp / "shots"), str(tmp / script)], capture_output=True, text=True, env=env)
        def measure(config):
            room = Session(engine, place, tmp / "assets", env)
            try:
                for name in ("boot", "check", "plan", "relations", "geometry", "repair", "read"): room.give(name, (HERE / f"{name}.luau").read_text())
                room.give("config", config); room.give("samples", lua_samples(models))
                return room.answer("check")
            finally: room.close()
        def trial(moves): return measure(f"return {{{said}moves={json.dumps(json.dumps(moves))},read=false,wait={a.wait},pictures=0}}") # on a copy: the place itself is never changed
        def wrong_in(told): return [json.loads(l[4:]) for l in told if l[:4] in ("@@B ", "@@F ")]
        def wrong_after(moves): return wrong_in(trial(moves))
        try:
            if a.try_:
                with concurrent.futures.ThreadPoolExecutor(2) as pool: was, then = pool.map(trial, ([], json.loads(pathlib.Path(a.try_).read_text())))
                old, new = ({f["key"]: f for f in wrong_in(L)} for L in (was, then))
                taken = {n for l in then if l.startswith("@@G ") for n in l[4:].split()}; gone = {k for k, f in old.items() if k not in new and k.split()[-2] in taken and f["kind"] != "DOUBLE"} # taking one of two copies away does repair it
                blind = sorted({l[4:] for l in then if l.startswith("@@N ")} - {l[4:] for l in was if l.startswith("@@N ")})
                print("TRIED ON A COPY. Your map is not changed, and this is not remembered.")
                for word, L in ("SOLVED", [f for k, f in old.items() if k not in new and k not in gone]), ("NEW", [f for k, f in new.items() if k not in old]):
                    print(f"{word}: {len(L) or 'nothing'}"); [print(f"  {f['kind']:10} {f['name']} at ({', '.join(map(str, f['at']))}): {f['text']}") for f in L]
                if gone: print("NOT SOLVED, the thing itself is gone: " + ", ".join(sorted({f"{old[k]['name']} ({old[k]['kind']})" for k in gone})))
                if blind: print(f"CANNOT BE CHECKED ANY MORE, the plan names what is no longer in the map: {', '.join(blind)}")
                sys.exit(1 if set(new) - set(old) or blind else 0)
            told = measure(config)
        except (Broken, OSError, ValueError) as e: stop(f"the map could not be measured to the end:\n{e}")
        got = lambda k: [json.loads(l[4:]) for l in told if l.startswith("@@" + k + " ")]
        S, found, views, errors = got("S")[0], got("F"), got("V"), got("E")
        names = {t[0]: t for t in got("T")}
        unsure = dict(got("U"))
        for f in found:
            if f.get("path") in unsure: f["unsure"] = unsure[f["path"]]
        for f in found: f["rule"] = demand(rules[f["rule"][0] - 1], f["rule"][1]) if f.get("rule") else ""
        about = {int(i) for l in told if l.startswith("@@Q ") for i in l[4:].split()}
        choices = {f["key"]: [] for f in found if f["sure"] and f.get("key")}
        for y in got("Y"): choices.get(y["key"], []).append(y)
        choices = {k: L for k, L in choices.items() if L}
        minds = concurrent.futures.ThreadPoolExecutor(3)
        trying = minds.submit(rehearse, wrong_after, set(got("B")[0]), choices) if choices and not errors and not a.no_pictures and S["parts"] <= 5000 else None # it takes as long as the pictures, so it is done meanwhile; a bigger map would take minutes
        things = [h for l in told if l.startswith("@@H") for h in l[4:].split()]; now = {h.split(":")[0] for h in things}
        if S["things"] == 0: stop("the map is empty: nothing visible was built. Does a script build it after a button or a menu?")
        lines, areas = [l[4:] for l in told if l.startswith("@@L ")], [l[4:] for l in told if l.startswith("@@G ")]
        # what the AIs said before: it stands while nothing near it moved; what moved is asked again
        claims, ask_again, unproven = [], [], [] # unproven: no longer told, but nobody checked that it was repaired
        T = [(int(l.split(" ", 2)[0]), l.split(" ", 2)[1], *split(l.split(" ", 1)[1].split(" | ")[0])) for l in lines]
        reread = {h for _, h, *_ in T}
        for f in (past.get("claims", []) if before and not a.accept else []):
            if f["hash"] in now and f["hash"] not in reread: claims.append(f); continue
            same = [x for x in T if "Workspace." + x[2] == f["path"]]
            if same:
                x = min(same, key=lambda x: math.dist(x[3], f["at"])); ask_again.append(dict(f, id=x[0], hash=x[1], at=x[3], size=x[4]))
            elif a.judge: unproven.append((f"{f['name']} (SEEN)", "it is not on the map any more"))
            else: claims.append(dict(f, text=f["text"].split(" (changed since")[0] + " (changed since then: run with --judge to check it again)"))
        fresh = {h for _, h, *_ in T} - {h.split(":")[0] for h in past.get("reader.md", [])} if before and a.judge and past.get("rules", {}).get("reader.md") == rules_of["reader.md"] else None
        reading = minds.submit(read, lines, areas, found, ask_again, fresh, a.judge) if a.judge and lines else None # it needs no pictures, so it starts now
        for p in out.glob("view*.png"): p.unlink()
        if views:
            (tmp / "models.luau").write_text(lua_models(models)); (tmp / "turned.luau").write_text("return {" + ",".join(f"[{json.dumps(m[0])}]=true" for m in got("M") if m[3]) + "}")
            for name, num in got("I"): # the engine looks a texture up by its Roblox number
                if name in pictures: (tmp / "assets" / f"{num}.png").write_bytes(pictures[name])
            n = min(max(1, (os.cpu_count() or 4) // 3 if models else 4), 1 + len(views) // 5) # real models are drawn on one core each
            jobs = []
            for k in range(n):
                (tmp / f"job{k}").mkdir()
                for f in ("boot", "shoot", "config", "models", "turned"): shutil.copy(tmp / f"{f}.luau", tmp / f"job{k}")
                (tmp / f"job{k}" / "share.luau").write_text("return {" + ",".join("{" + ",".join(map(str, [v["n"], *v["eye"], *v["look"]])) + "}" for v in views[k::n]) + "}")
            with concurrent.futures.ThreadPoolExecutor(n) as pool: jobs = list(pool.map(lambda k: run(f"job{k}/shoot.luau"), range(n)))
            for j in jobs:
                if "@@DONE" not in j.stdout: minds.shutdown(); stop("the pictures could not be taken" + (f" (the AI had already read the numbers for ${spent():.2f})" if bills else "") + ":\n" + (j.stdout + j.stderr)[-1500:])
            for v in views: shutil.move(tmp / "shots" / f"view{v['n']:02d}.png", out)
        untried = ""
        if trying:
            try:
                good, why, along = trying.result()
                for f in found:
                    if f.get("key") in good: f["repair"] = dict(works=True, **{k: good[f["key"]].get(k) for k in ("say", "by")})
                    elif f.get("key") in along: f["repair"] = dict(works=True, say="it goes away with the other repairs")
                    elif f.get("key") in why: f["repair"] = dict(works=False, why=why[f["key"]])
            except Exception as e: untried = f"The repairs could not be tried: {e}"
    key = lambda f: f'{f["kind"]} {f["name"]} {[round(x) for x in f["at"]]}'
    accepted, looked = set(past["accepted"]), set(past["looked"]) if before else set()
    if a.accept: accepted |= {key(f) for f in found}
    hidden = [f for f in found if key(f) in accepted]
    ids = {x[0] for x in T}; fine = {k for k in (past.get("fine", []) if before else [])} - {key(f) for f in found if f.get("id") in ids} # an AI found these fine, and nothing near them moved
    again = [f for f in found if key(f) not in accepted and (key(f) in fine or not f["sure"] and key(f) in looked)]
    new = [f for f in found if key(f) not in accepted and f not in again] # what must be fixed is told every time, until it is
    blurry = sorted((q, m[0]) for m in got("M") if m[0] in pictures and (q := sharpness(models[m[0]], pictures[m[0]], m[1])) and q < 40)
    seen, failed, doubt, solved, settled = [], [], [], [], []
    if not a.judge: rules_of = past.get("rules", {}) # a run without AI forgets nothing of what the AIs know
    saw = {who: past.get(who, []) if not a.judge or past.get("rules", {}).get(who) == rules_of[who] else [] for who in ("judge.md", "reader.md")}
    eyes = minds.submit(judge, out, views, names, [f"{f['name']} at {f['at']}: {f['text']}" for f in found if f["sure"]] + [f["text"] for f in ask_again if f.get("by") == "numbers"], got("W"), a.judge) if a.judge and views else None
    if a.judge: # each AI is remembered on its own: what one of them could not finish is asked again next time
        try:
            if reading:
                seen, no, still, settled = reading.result(); claims += still
                for i in no:
                    fine.add(key(found[i]))
                    if found[i]["sure"]: found[i].update(sure=False, text=found[i]["text"] + " (but the AI that read the numbers thinks it is fine)")
                    elif found[i] in new: doubt.append(found[i])
                new = [f for f in new if f not in doubt]
            saw["reader.md"] = things
        except RuntimeError as e: failed.append(f"reading the numbers: {e}"); claims += ask_again
        try:
            if eyes: # a picture is judged by what the pictures had to show again, not by what the other AI had to read again
                for f in eyes.result():
                    if f["bet"] >= 50 and f["id"] not in about: doubt.append(f)
                    else: seen.append(f)
                again_seen = {f["path"] for f in seen if f["by"] == "pictures" and f["bet"] >= 50} # told anew, so the older news about it can go
                claims = [f for f in claims if f.get("by") == "numbers" or f["path"] not in again_seen]
            if not a.no_pictures: saw["judge.md"] = things
        except RuntimeError as e: failed.append(f"looking at the pictures: {e}")
        doubt += [f for f in seen if f["bet"] < 50]; seen = [f for f in seen if f["bet"] >= 50]
    else: claims += ask_again
    # what a repair solved and what it broke. REPAIRED needs proof: the same check ran again on the same thing, and it is right now
    for f in settled:
        if f["path"] in {x["path"] for x in seen}: continue # told anew
        if f.get("by") == "numbers" and fresh is not None and not errors: solved.append(f"{f['name']} (SEEN)")
        else: unproven.append((f"{f['name']} (SEEN)", "the numbers no longer show it, but it was seen in a picture" if f.get("by") != "numbers" else "scripts failed this time" if errors else "the AI was asked in another way than before"))
    here, there, full = collections.Counter(), {p: n for p, n in got("K")}, [] not in got("C")
    for x in [([f["kind"], f["path"], f["name"], f["rule"], bool(f.get("pair"))], 1) for f in found] + [([*x[0][:3], demand(rules[x[0][3][0] - 1], x[0][3][1]) if x[0][3] else "", x[0][4]], x[1]) for x in got("C") if x]:
        k = x[0]
        if '"count"' in k[3]: k[1:3] = "", json.loads(k[3])["thing"] # how many there are is about all of them, not about the first one
        here[tuple(k)] += x[1]
    then = collections.Counter({tuple(x): n for x, n in past.get("wrong", [])}) if before else here
    paths = lambda L: collections.Counter(h.split(":")[2] for h in L)
    fewer = bool(before) and bool(paths(before["things"]) - paths(things))
    repaired = []; lost = sorted({l[4:] for l in told if l.startswith("@@N ")}); asks = {demand(r, w) for r in rules or [] for w in r if w != "thing"}
    for k, n in (then - here).items():
        kind, path, name, rule, pair = k; r = json.loads(rule) if rule else {}
        missing = [r[w] for w in ("on", "above", "in", "against", "near", "faces") if r.get(w) in lost]
        why = "scripts failed this time" if errors else "StudCheck or its settings changed" if past.get("measurer") != measurer else "the list was too long this time" if not full else \
            "the plan does not ask for it any more" if rule and rule not in asks else f"there is no {missing[0]} to check it with" if missing else "other things were taken away, and it was compared with them" if pair and fewer else ""
        off = n if why else min(n, max(0, past["there"].get(path, 0) - there.get(path, 0))) if path else 0
        if n > off: repaired.append(k)
        solved += [f"{name} ({kind})"] * (n - off); unproven += [(f"{name} ({kind})", why or "it is not on the map any more")] * off
    again_wrong, memory_error = [], None
    if not errors:
        try:
            again_wrong = world.remember(out / "world.db", placed, [l[4:] for l in told if l.startswith("@@A ")], here, repaired, there)
        except (sqlite3.DatabaseError, OSError) as exc:
            memory_error = str(exc)
    broke = [f"{k[2]} ({k[0]})" for k in (here - then).elements()] + ([f"{f['name']} (SEEN)" for f in seen] if before else [])
    cost = spent() if a.judge else None; unpriced = bills.count(None)
    old_seen = [] if a.accept else claims
    L = []
    if memory_error: L += [f"WARNING: Could not update map history. {memory_error}", ""]
    if failed: L += [f"JUDGE NOT DONE, so not everything was checked. It said: {'; '.join(failed)}", ""]
    if errors: L += [f"WARNING: {S['errors']} script errors while the map was built, so parts of it may be missing. First: {errors[0][0]}", ""]
    def tell(title, some): # one line for each thing; the same news about several of a kind is told once
        L.extend(["", title]); things, group = {}, {}
        for f in some: things.setdefault((f["path"], tuple(f["at"])), []).append(f)
        for fs in things.values(): group.setdefault((fs[0]["kind"], re.sub(r"[\s_.-]*\d+$", "", fs[0]["name"])), []).append(fs)
        for g in group.values():
            told = {}
            for fs in g: told.setdefault("; also: ".join(f["text"] + fix(f) for f in fs), []).append(fs[0])
            for text, same in list(told.items())[:4]:
                L.append(f'  {same[0]["kind"]:10} {same[0]["name"]} at ' + " ".join(f"({', '.join(map(str, f['at']))})" for f in same[:8] if f["at"]) + (f" and {len(same) - 8} more" if len(same) > 8 else "") + f": {text}" + "".join(f" {{{w}{x}}}" for w, x in (("", made_by([f.get("made") for f in same])), ("other: ", made_by([f.get("made2") for f in same]))) if x))
            if len(told) > 4: L.append(f"  {'':10} ... and {len(told) - 4} more {g[0][0]['name']} like this, all in report.json")
    sure, maybe = [f for f in new if f["sure"]], [f for f in new if not f["sure"]]
    if before:
        was = {h.split(":")[0] for h in before["things"]}
        L.append(f"Since the last run: {len(now - was)} things new or changed, {len(was - now)} gone or changed." + (f" {len(again)} things to look at were told before and are unchanged (--all lists them)." if again else ""))
        if solved: L.append("REPAIRED, checked again and gone: " + ", ".join(solved[:20]) + (f" and {len(solved) - 20} more" if len(solved) > 20 else ""))
        if unproven:
            why = {}
            for name, w in unproven: why.setdefault(w, []).append(name)
            L.append("NOT ON THE LIST ANY MORE, but not proven repaired: " + "; ".join(f"{', '.join(n[:10])}{f' and {len(n) - 10} more' if len(n) > 10 else ''}: {w}" for w, n in why.items()))
        if again_wrong: L.append("WRONG AGAIN, so something done since then undid the repair: " + ", ".join(again_wrong[:20]))
        if broke: L.append("NEW since the last run: " + ", ".join(broke[:20]) + (f" and {len(broke) - 20} more" if len(broke) > 20 else ""))
    if rules is not None: L.append(f"PLAN: {len(rules)} rules checked." + (f" NOT IN THE MAP, so not checked: {', '.join(lost)}." if lost else ""))
    if hidden: L.append(f"{len(hidden)} accepted as on purpose are not listed.")
    L.append(f"{S['things']} things checked: {len(sure)} to fix, {len(maybe)} to look at" + (f", {len(seen)} seen by the judge (${cost:.2f}{f' or more: {unpriced} of {len(bills)} AI answers did not say what they cost' if unpriced else ''})" if cost is not None else "") + ".")
    if any(f.get("made") for f in new): L += ["", "{Build:12 < 40} = the script lines that made it: line 12 of the script Build, called from line 40. One line often makes the same mistake many times, so repair the line, not each thing."]
    if sure: tell("FIX (measured, almost always a mistake" + ("; [tried: solves it] = one way that was done on a copy of the map: the problem is gone and nothing new is wrong. Where you meant the thing to be goes first)" if any(f.get("repair", {}).get("works") for f in sure) else ")"), sure)
    if untried: L += [untried]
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
    (out / "report.txt").write_text("\n".join(L)); (out / "report.json").write_text(json.dumps(dict(summary=S, found=new + seen, doubt=doubt, repaired=solved, unproven=unproven, broke=broke, not_in_map=lost, cost=cost, ai_calls=len(bills), unpriced_calls=unpriced, memory_error=memory_error, views=views, things=list(names.values()), errors=errors)))
    print("\n".join(L))
    code = 2 if failed else 1 if new or seen or errors else 0
    memory.write_text(json.dumps(dict(version=5, measurer=measurer, there=there, things=things, claims=[] if a.accept else seen[:len(seen) - len(old_seen)] + old_seen if old_seen else seen, rules=rules_of, looked=[key(f) for f in found if not f["sure"]], fine=sorted(fine), accepted=sorted(accepted),
        wrong=list(here.items()), sig=None if failed or errors or memory_error else sig, code=code, **saw)))
    sys.exit(code)

if __name__ == "__main__": main()
