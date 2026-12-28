#!/usr/bin/env python3
"""The memory of a map, repairs that are tried on a copy, and "what if". Free: no AI.  python3 tests/world.py"""
import concurrent.futures, hashlib, json, pathlib, re, shutil, sqlite3, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp()); bad = 0
def want(what, ok, more=""):
    global bad; bad += not ok; print(("ok    " if ok else "WRONG ") + what + ("" if ok else f"   {more}"))
def run(place, out, *more):
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", place, "--out", out, *more], capture_output=True, text=True); return r.stdout + r.stderr
line = lambda t, word: next((l for l in t.split("\n") if l.startswith(word)), "")
edit = lambda name: HERE / f"edits/{name}.rbxl"

def life(): # one map that is changed again and again
    d = tmp / "life"; d.mkdir(); p, o = d / "p.rbxl", d / "out"
    def step(name): shutil.copy(edit(name), p); return run(p, o, "--no-pictures")
    step("none"); a = step("support"); b = step("none"); c = step("support")
    want("a mistake that comes back after its repair is told as such", "WRONG AGAIN" in c and "FruitBowl (FLOATING, repaired in run 3)" in line(c, "WRONG AGAIN"), c[-600:])
    want("(control) not the first time, and not when it is repaired", "WRONG AGAIN" not in a + b)
    t = run(p, o, "--about", "FruitBowl"); want("--about: where it stands, what is round it, and its mistakes", "FruitBowl at" in t and "under 3.2 Ground" in t and "came back 1x" in t, t)
    step("none"); t = run(p, o, "--about", "FruitBowl"); want("after the next run it knows the new place", "touches Table" in t and "under 0 Table" in t and "HAS CHANGED" not in t, t)
    shutil.copy(edit("stove"), p); want("a map that changed since is said", "HAS CHANGED" in run(p, o, "--about", "Stove"))
    (o / "world.db").write_text("this is no database"); t = step("support"); want("a damaged memory does not stop the check", "FruitBowl at" in t and "Traceback" not in t, t[-500:])
    db = sqlite3.connect(o / "world.db"); want("and a new one is made", db.execute("select count(*) from things").fetchone()[0] > 5); db.close()

def same(): # after each edit, what is remembered and told is what a fresh run finds
    d = tmp / "same"; d.mkdir(); p, o, wrong = d / "p.rbxl", d / "out", []
    seq = ["none", "stove", "support", "wall", "turn", "none", "far", "text", "support", "none"]
    look = lambda o: (sorted((f["kind"], f["path"], f["text"]) for f in json.loads((o / "report.json").read_text())["found"] if f["sure"]), sqlite3.connect(o / "world.db").execute("select * from things order by id").fetchall())
    for name in seq:
        shutil.copy(edit(name), p); run(p, o, "--no-pictures"); run(p, d / f"fresh-{name}", "--no-pictures")
        if look(o) != look(d / f"fresh-{name}"): wrong.append(name)
    want(f"after each of {len(seq)} edits it knows exactly what a fresh run finds", not wrong, wrong)
    want("(control) the edits do differ", look(d / "fresh-none") != look(d / "fresh-support") and look(d / "fresh-none") != look(d / "fresh-stove"))

def whatif():
    def t(moves, place=edit("none")): f = tmp / f"try{abs(hash(str(moves)))}.json"; f.write_text(json.dumps(moves)); return run(place, tmp / "whatif", "--try", f)
    was = hashlib.md5(edit("none").read_bytes()).hexdigest()
    a = t([{"thing": "Table", "move": [6, 0, 0]}]); want("what if the table moves: the bowl would float", "NEW: 1" in a and "FruitBowl" in a, a)
    a = t([{"add": {"name": "Lamp", "size": [1, 2, 1], "at": [10, 6, 10]}}]); want("what if a lamp comes there: it would float", "NEW: 1" in a and "Lamp" in a, a)
    a = t([{"add": {"name": "Lamp", "size": [1, 2, 1], "at": [10, 1, 10]}}]); want("(control) and lower down it would not", "NEW: nothing" in a, a)
    a = t([{"thing": "FruitBowl", "move": [0, -3.2, 0]}], edit("support")); want("what if the bowl goes down: solved", "SOLVED: 1" in a and "NEW: nothing" in a, a)
    a = t([{"thing": "Nope", "move": [1, 0, 0]}]); want("a thing that is not there is said", "there is no Nope" in a and "CHECK NOT DONE" in a, a)
    want("the map itself and its memory are untouched", hashlib.md5(edit("none").read_bytes()).hexdigest() == was and not list((tmp / "whatif").iterdir()))

    # An unchanged map can still have a new proposed move.
    saved, proposal = tmp / "already-scanned", tmp / "proposed.json"
    run(edit("none"), saved, "--no-pictures")
    prior = {p.name: p.read_bytes() for p in saved.iterdir() if p.is_file()}
    proposal.write_text(json.dumps([{"thing": "Table", "move": [6, 0, 0]}]))
    trial = run(edit("none"), saved, "--no-pictures", "--try", proposal)
    want("a saved report cannot hide the result of a proposed move",
         "TRIED ON A COPY" in trial and "NEW: 1" in trial and "FruitBowl" in trial, trial)
    want("trying a move preserves all saved reports and memory",
         prior == {p.name: p.read_bytes() for p in saved.iterdir() if p.is_file()})
    want("unchanged normal scans still reuse the saved report",
         "Nothing changed" in run(edit("none"), saved, "--no-pictures"))

def gone(): # taking a thing away is not repairing it
    o = tmp / "gone"; o.mkdir(); hood, bowl, away, floor = (o / f"{n}.json" for n in ("hood", "bowl", "away", "floor"))
    hood.write_text('[{"thing": "ExtractorHood", "above": "Stove"}]'); away.write_text('[{"thing": "ExtractorHood", "take": true}]')
    bowl.write_text('[{"thing": "FruitBowl", "on": "Table"}]'); floor.write_text('[{"thing": "Table", "take": true}, {"thing": "FruitBowl", "move": [0, -3.2, 0]}]')
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        a, b, c = pool.map(lambda x: run(*x), [(edit("stove"), o / "a", "--plan", hood, "--try", away), (edit("none"), o / "b", "--plan", bowl, "--try", floor), (edit("support"), o / "c", "--plan", bowl, "--pictures", "1")])
    want("a thing that was taken away is not solved", "SOLVED: nothing" in a and "ExtractorHood (PLAN)" in line(a, "NOT SOLVED"), a)
    want("a plan rule that lost its target is told", "Table" in line(b, "CANNOT BE CHECKED ANY MORE"), b)
    want("a repair does not promise the right place when the plan's target is missing", "the plan wants it on Table, which is not in the map]" in c and "solves it]" not in line(c, "  FLOATING"), c)

def script(kind, name, source): return f'<Item class="{kind}" referent="{name}"><Properties><string name="Name">{name}</string><ProtectedString name="Source">{source}</ProtectedString></Properties></Item>'
def lines(): # which script line made it: through a helper in a module, a copy, and another name for Instance.new
    p = tmp / "lines.rbxlx"; service = lambda n, x: f'<Item class="{n}" referent="{n}S"><Properties><string name="Name">{n}</string></Properties>{x}</Item>'
    p.write_text('<roblox version="4">' + service("ReplicatedStorage", script("ModuleScript", "Kit", """--!strict
return function(name: string, size: Vector3, at: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Anchored, p.Parent = name, size, at, true, workspace
	return p
end""")) + service("ServerScriptService", script("Script", "Main", """local block = require(game.ReplicatedStorage.Kit)
block("Ground", Vector3.new(80, 1, 80), Vector3.new(0, -0.5, 0))
local crate = block("Crate", Vector3.new(3, 3, 3), Vector3.new(0, 1.5, 0))
local copy = crate:Clone()
copy.Position = Vector3.new(16, 4, 0) copy.Parent = workspace
local new = Instance.new
local s = new("Part") s.Name, s.Size, s.Position, s.Anchored, s.Parent = "Plank", Vector3.new(4, 1, 1), Vector3.new(-20, 6, 0), true, workspace
block("Lamp", Vector3.new(1, 1, 1), Vector3.new(0, 9, 20))""")) + "</roblox>")
    t = run(p, tmp / "lines", "--no-pictures"); at = {f["name"]: f.get("made") for f in json.loads((tmp / "lines/report.json").read_text())["found"]}
    want("every mistake names the script line that made it", at.get("Crate") == ["Main:4"] and at.get("Plank") == ["Main:7"] and at.get("Lamp") == ["Kit:3", "Main:8"] and "{Kit:3 < Main:8}" in t, f"{at} {t}")

def repairs(): # what it says that works is done here by hand, and checked by a fresh run
    place, o = HERE / "maps/city/broken1.rbxl", tmp / "city"; t = run(place, o, "--pictures", "1")
    F = [f for f in json.loads((o / "report.json").read_text())["found"] if f["sure"]]
    works = [f for f in F if f.get("repair", {}).get("works")]; want(f"{len(works)} of {len(F)} sure mistakes come with a repair that was tried", len(works) >= 3, t[:900])
    lamp = next(f for f in works if f["name"] == "PendantLamp"); a = tmp / "lamp.json"; a.write_text(json.dumps([{"thing": lamp["path"], "at": lamp["at"], "move": lamp["repair"]["by"][:3]}]))
    r = run(place, tmp / "city2", "--try", a); want("done by hand, the lamp is right and nothing else breaks", "PendantLamp" in r.split("NEW")[0] and "NEW: nothing" in r, r)
    a.write_text(json.dumps([{"thing": lamp["path"], "at": lamp["at"], "move": [0, 0.4, 0]}])); r = run(place, tmp / "city3", "--try", a); want("(control) a smaller move does not solve it", "PendantLamp" not in r.split("NEW")[0], r)
    sedan = next(f for f in F if f["name"] == "WheelStop"); want("a stop under a parked car: the car moves, the stop is not pushed into the ground", "WhiteSedan" in sedan["repair"].get("say", ""), sedan)

def incomplete():
    moves = tmp / "trial.json"
    moves.write_text("[]")
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", HERE / "tiny/9.rbxl",
                        "--out", tmp / "incomplete", "--try", moves], capture_output=True, text=True)
    want("a script failure prevents a successful trial on a partial map",
         r.returncode == 2 and "script failed" in r.stdout and "NEW: nothing" not in r.stdout, r.stdout)

def locked():
    out = tmp / "locked"
    run(edit("none"), out, "--no-pictures")
    db = sqlite3.connect(out / "world.db")
    try:
        before = db.execute("select * from runs").fetchall()
        db.execute("begin exclusive")
        r = run(edit("none"), out, "--about", "Stove")
    finally:
        db.rollback()
        db.close()
    db = sqlite3.connect(out / "world.db")
    after = db.execute("select * from runs").fetchall()
    db.close()
    want("a busy database keeps its history", bool(before) and before == after and "CHECK NOT DONE" in r, r)

def steady():
    a, b = (run(HERE / "maps/hub/broken2.rbxl", tmp / f"hub{i}", "--no-pictures") for i in "ab"); want("the same map gives the same report, letter for letter", a == b and "FIX" in a)

with concurrent.futures.ThreadPoolExecutor(5) as pool: jobs = [pool.submit(f) for f in (life, same, whatif, gone, lines, repairs, steady, incomplete, locked)]
for j in jobs: j.result()
sys.exit(bad > 0)
