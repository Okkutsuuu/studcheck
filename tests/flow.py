#!/usr/bin/env python3
"""Does studcheck remember the right things from run to run, and follow a plan? Free: a pretend AI answers.  python3 tests/flow.py"""
import concurrent.futures, json, os, pathlib, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp()); CITY = HERE / "maps/city"; bad = 0
def run(place, *more, pretend=""):
    env = dict(os.environ, PATH=f"{HERE / 'pretend'}{os.pathsep}{os.environ['PATH']}", PRETEND=pretend)
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", place, *more], capture_output=True, text=True, env=env)
    return r.stdout + r.stderr
def want(what, ok):
    global bad; bad += not ok; print(("ok    " if ok else "WRONG ") + what)

def memory():
    out = ("--out", tmp / "a", "--no-pictures")
    want("measuring alone asks no AI", "PRETEND" not in run(B, *out))
    want("the first judge after that still reads the whole map", "PRETEND" in run(B, *out, "--judge"))
    t = run(B, *out, "--judge"); want("a second judge has nothing new to read, but what it said is told again", "PRETEND" in t and "$0.01" not in t and "$0.02" not in t)
    want("when the thing moves, it says that this must be checked again", "changed since then" in run(CITY / "clean.rbxl", *out))
    t = run(CITY / "clean.rbxl", *out, "--judge"); want("the AI is asked again and says it again: told once, and not called repaired", "REPAIRED" not in t and "NOT ON THE LIST" not in t and t.count("PRETEND") == 1)
def trouble():
    out = ("--out", tmp / "b", "--no-pictures"); t = run(B, *out, "--judge", pretend="broken")
    want("a judge that fails is said, and the measured part still comes", "JUDGE NOT DONE" in t and "FIX" in t); want("and it is asked again next time", "PRETEND" in run(B, *out, "--judge"))
    run(B, *out, "--accept"); t = run(B, *out); want("what is accepted is not told again", "PRETEND" not in t and "FIX" not in t)
def pictures(): want("with pictures, both AIs answer", "PRETEND" in run(B, "--out", tmp / "c", "--pictures", "3", "--judge"))
def slope(): want("the low side of a ramp is told right (north)", "slope low to N" in run(HERE / "slope/ramp.rbxl", "--out", tmp / "s", "--no-pictures", "--judge"))
def plan(what, rules, place, names, say=""): # which rules are broken?
    at = pathlib.Path(tempfile.mkdtemp(dir=tmp)); (at / "p.json").write_text(json.dumps(rules)); t = run(place, "--no-pictures", "--plan", at / "p.json", "--out", at / "out")
    want("plan: " + what, [f["name"] for f in json.loads((at / "out/report.json").read_text())["found"] if f["kind"] == "PLAN"] == names and say in t)

B, OK, H = CITY / "broken1.rbxl", CITY / "clean.rbxl", HERE / "maps/hub"
HOOD, JUMP = [{"thing": "ExtractorHood", "above": "Stove"}], [{"thing": "JumpPlatform*", "step": 12}]
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    jobs = [pool.submit(f) for f in (memory, trouble, pictures, slope)] + [pool.submit(plan, *x) for x in (
        ("the hood is not above the stove", HOOD, B, ["ExtractorHood"]), ("on the correct map it is", HOOD, OK, []),
        ("a wrong size is seen", [{"thing": "Stove", "size": [1, 1, 1]}], B, ["Stove"]), ("a wrong count is seen", [{"thing": "Stove", "count": 2}], B, ["Stove"]),
        ("a thing that is not there is named", [{"thing": "Unicorn", "on": "Stove"}], B, [], "NOT IN THE MAP, so not checked: Unicorn"),
        ("the platform that breaks the jump is named", JUMP, H / "broken2.rbxl", ["JumpPlatform4"]), ("a door far right on the front still shows the front", [{"thing": "Cupboard", "faces": "Table", "front": "Door"}], HERE / "slope/ramp.rbxl", []),
        ("the good course is fine", JUMP, H / "clean.rbxl", []))]
for j in jobs: j.result()
sys.exit(bad > 0)
