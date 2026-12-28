#!/usr/bin/env python3
"""After one small change, does the AI get that change AND what it affects, and nothing else? Free: a pretend AI answers.  python3 tests/edits.py"""
import concurrent.futures, os, pathlib, re, shutil, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp()); bad = 0
def run(edit, out, *more):
    heard = out.with_suffix(".heard"); heard.write_text("")
    env = dict(os.environ, PATH=f"{HERE / 'pretend'}{os.pathsep}{os.environ['PATH']}", HEARD=str(heard))
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", HERE / f"edits/{edit}.rbxl", "--out", out, "--judge", "--no-pictures", *more], capture_output=True, text=True, env=env)
    return r.stdout + r.stderr, set(re.findall(r"^\d+ (\w+)[. ]", heard.read_text().split("The things to check:")[-1], re.M)) if heard.read_text() else set(), heard.read_text()
def want(what, ok, more=""):
    global bad; bad += not ok; print(("ok    " if ok else "WRONG ") + what + ("" if ok else f"   {more}"))

run("none", tmp / "base")
def edit(name, must, never, says=""):
    out = tmp / name; shutil.copytree(tmp / "base", out); t, got, heard = run(name, out)
    want(f"{name}: the AI gets {', '.join(sorted(must)) or 'nothing'}" + (f", not {', '.join(sorted(never))}" if never else "") + (f"; the report says {says!r}" if says else ""), must <= got and not never & got and says in t, f"got {got} {t[-600:]}")
    t, got, heard = run(name, out); want(f"{name}: a second time costs nothing", not heard and "Nothing changed" in t, t[-300:])
FAR = {"Bench"}
with concurrent.futures.ThreadPoolExecutor(6) as pool: jobs = [pool.submit(edit, *x) for x in (
    ("none", set(), {"Stove", "Bench"}),
    ("stove", {"Stove", "ExtractorHood"}, FAR | {"ShopSign"}),
    ("support", {"FruitBowl"}, FAR | {"ShopSign"}, "FruitBowl (FLOATING)"),
    ("turn", {"ShopSign", "SignPost"}, FAR | {"Stove"}),
    ("text", {"ShopSign"}, FAR | {"Stove"}),
    ("wall", {"NewWall", "ShopSign"}, FAR | {"Stove"}),
    ("far", {"Bench"}, {"Stove", "Table", "ShopSign"}))]
for j in jobs: j.result()
out = tmp / "undo"; shutil.copytree(tmp / "base", out); run("support", out); t, _, _ = run("none", out)
want("putting the table back: the floating bowl is told as repaired", "REPAIRED" in t and "FruitBowl (FLOATING)" in t.split("REPAIRED")[1].split("\n")[0], t[-500:])
sys.exit(bad > 0)
