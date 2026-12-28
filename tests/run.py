#!/usr/bin/env python3
"""Does studcheck still find what it should? Run this after every change to its rules.

  python3 tests/run.py            measuring only, free, under a minute
  python3 tests/run.py --judge    also the judge on every broken map, costs about $0.50 a map

tiny/ holds twelve maps of a few parts with one right answer each. maps/ holds bigger maps; in every broken one somebody else
hid 14 mistakes and wrote them down in the .json next to it. Found a new kind of mistake? Add a map here first, then a rule."""
import concurrent.futures, json, math, pathlib, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp())
TINY = {1: "FLOATING Crate", 2: "FLOATING Crate", 3: "FLOATING Crate", 4: "", 5: "RAISED Crate", 6: "", 7: "", 8: "FLOATING Platform", 9: "script error",
        10: "BLOCKED Cabinet", 11: "", 12: "DOUBLE Lamp, FALLS Crate, FLICKER Rug, UNREADABLE Sign"}

def check(place, *more):
    out = tmp / place.relative_to(HERE).with_suffix("")
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", place, "--out", out, *more], capture_output=True, text=True)
    if r.returncode == 2: sys.exit(f"{place}: {r.stdout}{r.stderr}")
    return json.loads((out / "report.json").read_text())

def hit(f, k): # the right thing, in the right place
    d = math.dist(f["at"], k["position"])
    return d <= 1 or d <= max(2.5, min(8, max(f["size"]) / 2)) and (k["name"] in f["path"] or f["name"] in k["name"])

def tiny(i):
    r = check(HERE / "tiny" / f"{i}.rbxl", "--no-pictures")
    got = "script error" if r["errors"] else ", ".join(sorted(f"{f['kind']} {f['name']}" for f in r["found"]))
    return got == TINY[i], f"tiny {i:2}: {got or 'nothing wrong'}" + ("" if got == TINY[i] else f"   <-- should be: {TINY[i] or 'nothing wrong'}")

def big(place):
    r = check(place, *(["--judge"] if "--judge" in sys.argv else ["--no-pictures"]))["found"]
    if place.stem == "clean": return 0, 0, f"{place.parent.name:8} clean    {sum(f['sure'] for f in r)} called sure, {sum(not f['sure'] for f in r)} to look at"
    K = json.loads(place.with_suffix(".json").read_text()); found = [k for k in K if any(hit(f, k) for f in r)]
    return len(found), len(K), f"{place.parent.name:8} {place.stem:8} {len(found)} of {len(K)} found, missed: " + ", ".join(k["name"] for k in K if k not in found)

with concurrent.futures.ThreadPoolExecutor(4 if "--judge" in sys.argv else 8) as pool:
    T = list(pool.map(tiny, TINY)); B = list(pool.map(big, sorted((HERE / "maps").glob("*/*.rbxl"))))
print("\n".join(t for _, t in T)); print("\n".join(t for *_, t in B))
print(f"\n{sum(ok for ok, _ in T)} of {len(T)} tiny maps right, {sum(a for a, *_ in B)} of {sum(b for _, b, _ in B)} hidden mistakes found")
sys.exit(not all(ok for ok, _ in T))
