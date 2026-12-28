#!/usr/bin/env python3
"""Does the report tell the truth: about pictures, about repairs and about money? Free: a pretend AI answers.  python3 tests/release.py"""
import concurrent.futures, json, os, pathlib, shutil, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp()); bad = 0
STUB = r'''#!/usr/bin/env python3
import json, os, pathlib, re, sys
C = json.load(sys.stdin)["message"]["content"]; text = " ".join(c.get("text", "") for c in C); image = any(c["type"] == "image" for c in C)
E = lambda k: os.environ.get(k, ""); log = pathlib.Path(E("LOG")); kind = "image" if image else "text"
first = kind not in log.read_text(); fee = 0.02 if image else 0.01
with log.open("a") as f: f.write(f"{kind} {fee}\n")
if image: # it names one thing as soon as a picture shows it
    m = E("IMAGE_SAYS") and re.search(r"view (\d+), [^\n]*?\b(\d+) " + E("IMAGE_SAYS") + r" \(", text)
    answer = [dict(view=int(m[1]), thing=int(m[2]), bet=99, problem="VISUAL", fix="none")] if m else []
else:
    m = E("TEXT_SAYS") and re.search(r"\n(\d+) " + E("TEXT_SAYS") + " ", text)
    answer = dict(claims=[dict(thing=int(m[1]), part="", bet=99, problem="NUMBERS", fix="none")] if m else [], right_hints=[])
wrong = E("BAD") == kind or E("BAD_ONCE") == kind and first
r = {"type": "result", "result": "no answer" if wrong else json.dumps(answer)}
if E("NO_PRICE") != kind: r["total_cost_usd"] = fee
print(json.dumps(r))
'''
(tmp / "bin").mkdir(); (tmp / "bin/claude").write_text(STUB); (tmp / "bin/claude").chmod(0o700)
def want(what, ok, more=""):
    global bad; bad += not ok; print(("ok    " if ok else "WRONG ") + what + ("" if ok else f"   {more}"), flush=True)
class Run: # one check of one version of the small house
    def __init__(s, out, house, *more, plan=None, judge=True, pictures=False, **say):
        out = tmp / out; out.mkdir(exist_ok=True); log = out / "calls"; log.write_text("")
        if plan is not None: (out / "p.json").write_text(json.dumps(plan)); more += ("--plan", out / "p.json")
        r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", HERE / f"edits/{house}.rbxl", "--out", out, *(["--judge"] if judge else []), *(["--pictures", "6"] if pictures else ["--no-pictures"]), *more],
            capture_output=True, text=True, env=dict(os.environ, PATH=f"{tmp / 'bin'}{os.pathsep}{os.environ['PATH']}", LOG=str(log), **say))
        s.said, s.code, s.calls = r.stdout + r.stderr, r.returncode, [l.split()[0] for l in log.read_text().splitlines()]
        s.paid = sum(float(l.split()[1]) for l in log.read_text().splitlines()); R = s.R = json.loads((out / "report.json").read_text())
        s.repaired, s.unproven, s.seen, s.doubt = R["repaired"], dict(R["unproven"]), [f["name"] for f in R["found"] if f["kind"] == "SEEN"], [f["name"] for f in R["doubt"]]

def pictures():
    SAYS = dict(pictures=True, IMAGE_SAYS="ShopSign")
    r = Run("p1", "none", **SAYS); want("a first look with both AIs tells what the picture showed", r.seen == ["ShopSign"], r.said)
    r = Run("p2", "none"); r = Run("p2", "none", **SAYS); want("so does a first look after a run with the numbers only", r.seen == ["ShopSign"] and r.calls == ["image"], (r.calls, r.said))
    r = Run("p3", "none"); r = Run("p3", "far", **SAYS); want("also when something far away changed in between", r.seen == ["ShopSign"], r.said)
    r = Run("p4", "none", BAD="image", **SAYS); want("pictures that fail are said", r.code == 2 and "looking at the pictures" in r.said and not r.seen, r.said)
    r = Run("p4", "none", **SAYS); want("and looked at again next time, without reading the numbers again", r.seen == ["ShopSign"] and r.calls == ["image"], (r.calls, r.said))
def edits():
    Run("e", "none", pictures=True)
    for x in "123": shutil.copytree(tmp / "e", tmp / f"e{x}")
    SAYS = dict(pictures=True, IMAGE_SAYS="ShopSign")
    r = Run("e1", "far", **SAYS); want("after an edit, news about something far from it is left out", not r.seen and r.doubt == ["ShopSign"], r.said)
    r = Run("e2", "turn", **SAYS); want("news about the thing that changed is told", r.seen == ["ShopSign"], r.said)
    r = Run("e3", "turn", BAD="image", **SAYS); r = Run("e3", "turn", **SAYS); want("also when the pictures failed the first time", r.seen == ["ShopSign"] and r.calls == ["image"], (r.calls, r.said))
    r = Run("e3", "none", **SAYS); want("a picture shows it again: it stays, and is not called repaired", r.seen == ["ShopSign"] and not r.repaired and not r.unproven, r.said)
    r = Run("e3", "text", pictures=True); want("the pictures say nothing of it: that alone is no proof of a repair", not r.repaired and "ShopSign (SEEN)" in r.unproven, r.said)
def plans():
    def two(what, a, before, b, after, repaired=[], unproven={}, **more):
        n = "plan " + what[:40]; Run(n, a, plan=before, judge=False); r = Run(n, b, plan=after, judge=False)
        want("plan: " + what, sorted(r.repaired) == repaired and r.unproven.keys() == unproven.keys() and all(w in r.unproven[k] for k, w in unproven.items()), (r.repaired, r.unproven))
    HOOD, TWO = {"thing": "ExtractorHood", "above": "Stove"}, {"thing": "Stove", "count": 2}; ASK = "the plan does not ask"
    two("putting the stove back under the hood is a repair", "stove", [HOOD], "none", [HOOD], REPAIRS)
    two("also when the plan was put in another order and got longer", "stove", [HOOD], "none", [{"thing": "Table", "count": 1}, dict(HOOD, count=1)], REPAIRS)
    two("the table is back, so the count is right", "support", [{"thing": "Table", "count": 1}], "none", [{"thing": "Table", "count": 1}], ["FruitBowl (FLOATING)", "Table (PLAN)"])
    two("the one too many is gone, so the count is right", "none", [{"thing": "Table", "count": 0}], "cleared", [{"thing": "Table", "count": 0}], ["Table (PLAN)"])
    two("taking a rule out repairs nothing", "none", [TWO], "none", [], [], {"Stove (PLAN)": ASK})
    two("neither does changing what it asks", "none", [TWO], "none", [dict(TWO, count=1)], [], {"Stove (PLAN)": ASK})
    NEAR = {"thing": "Table", "near": "Stove", "within": 1}
    two("neither does allowing more room", "none", [NEAR], "none", [dict(NEAR, within=50)], [], {"Table (PLAN)": ASK})
    two("deleting the thing is not repairing it", "none", [NEAR], "cleared", [NEAR], [], {"Table (PLAN)": "not on the map any more"})
    BACK = {"thing": "Stove", "near": "Table", "within": 1}
    two("deleting what it should stand near is no repair either", "none", [BACK], "cleared", [BACK], [], {"Stove (PLAN)": "no Table to check it with"})
REPAIRS = ["ExtractorHood (ODD)", "ExtractorHood (PLAN)", "Stove (ODD)"]
def measured():
    Run("m", "support", judge=False); shutil.copytree(tmp / "m", tmp / "m2"); shutil.copytree(tmp / "m", tmp / "m3")
    r = Run("m", "none", judge=False); want("the bowl stands on its table again: repaired", r.repaired == ["FruitBowl (FLOATING)"] and not r.unproven, r.said)
    r = Run("m2", "cleared", judge=False); want("the bowl was deleted: gone, not repaired", not r.repaired and "not on the map" in r.unproven.get("FruitBowl (FLOATING)", ""), r.said)
    r = Run("m3", "none", "--wait", "19", judge=False); want("checked with other settings: not proven", not r.repaired and "settings changed" in r.unproven.get("FruitBowl (FLOATING)", ""), r.said)
    Run("m4", "turn", TEXT_SAYS="ShopSign"); shutil.copytree(tmp / "m4", tmp / "m5")
    r = Run("m4", "none"); want("the AI that read it in the numbers finds it right now: repaired", r.repaired == ["ShopSign (SEEN)"], r.said)
    r = Run("m5", "none", TEXT_SAYS="ShopSign", BAD="text"); want("that AI gave no answer: nothing is called repaired", not r.repaired and r.seen == ["ShopSign"], r.said)
def money():
    same = lambda r: abs(r.R["cost"] - r.paid) < 1e-9 and r.R["ai_calls"] == len(r.calls)
    r = Run("c1", "none", BAD_ONCE="text"); want("an answer that could not be used is paid too", r.calls == ["text"] * 2 and same(r), (r.paid, r.R["cost"]))
    r = Run("c2", "none", pictures=True, BAD="image"); want("so is an AI that failed twice, next to one that worked", sorted(r.calls) == ["image"] * 2 + ["text"] and same(r) and "$0.05" in r.said, (r.paid, r.R["cost"]))
    r = Run("c3", "none", pictures=True, BAD="text", IMAGE_SAYS="ShopSign"); want("the other way round, and the picture is still told", same(r) and r.seen == ["ShopSign"], (r.paid, r.R["cost"]))
    r = Run("c4", "none", pictures=True, NO_PRICE="image"); want("an answer without a price is said", r.R["cost"] == 0.01 and r.R["unpriced_calls"] == 1 and "or more: 1 of 2 AI answers did not say what they cost" in r.said, r.said)
    Run("c6", "none", pictures=True); Run("c6", "none", judge=False, pictures=True); r = Run("c6", "none", pictures=True); want("a free run in between does not make the AIs look at everything again", not r.calls, r.calls)
    r = Run("c5", "none"); want("nothing wrong with the answers: one call, one price", r.calls == ["text"] and same(r))
with concurrent.futures.ThreadPoolExecutor(5) as pool: jobs = [pool.submit(f) for f in (pictures, edits, plans, measured, money)]
for j in jobs: j.result()
sys.exit(bad > 0)
