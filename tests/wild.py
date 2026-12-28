#!/usr/bin/env python3
"""Ten whole maps that an AI wrote in one go (tests/wild/*.luau), with the mistakes it really makes. Nothing in them was planted.
   python3 tests/wild.py                    free: real mistakes are found and named with their script line, known false alarms stay away
   python3 tests/wild.py --repair [MODEL]   costs money (about $0.45 a map): the AI repairs its script without and with StudCheck; how many wrong places are left?"""
import collections, concurrent.futures, html, json, pathlib, re, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; tmp = pathlib.Path(tempfile.mkdtemp()); MAPS = sorted((HERE / "wild").glob("*.luau"))
REAL = {"village": "DOUBLE Post Build:272", "school": "FLOATING TrayRail of ServingLine Build:283", "harbor": "FLICKER CopingStone Build:116", "castle": "FLOATING Roof of Well Build:255", "farm": "DOUBLE Post Build:163", "spaceport": "FLOATING ShopSign of Shop Build:154"}
FALSE = {"hotel": ["TURNED Staircase", "SUNK Slab"], "harbor": ["FALLEN SpiralStep", "CLASH SpiralStep"], "castle": ["CLASH MoatSteps"], "farm": ["CLASH Axle"]}
ASK = """You are an expert Roblox developer. You get a Luau script that builds a map, with line numbers. Repair the placement mistakes in the map by changing the script: things that float, go through each other, are doubled, hidden, flicker, stand the wrong way or block the way. Change nothing else: keep every thing that is there and the look of the map.
Think first as long as you need. Then end with one ```json block: a list of edits {"old": text from the script, "new": what replaces it}. "old" is copied exactly, without line numbers, and long enough to occur only once in the script."""

def check(name, source):
    place = tmp / f"{name}.rbxlx"; out = tmp / name
    place.write_text('<roblox version="4"><Item class="ServerScriptService" referent="S"><Properties><string name="Name">ServerScriptService</string></Properties><Item class="Script" referent="B"><Properties><string name="Name">Build</string>'
        f'<ProtectedString name="Source">{html.escape(source, quote=False)}</ProtectedString></Properties></Item></Item></roblox>')
    r = subprocess.run([sys.executable, HERE.parent / "studcheck.py", place, "--no-pictures", "--all", "--out", out], capture_output=True, text=True)
    if r.returncode == 2: sys.exit(f"{name}: {r.stdout}{r.stderr}")
    return json.loads((out / "report.json").read_text()), r.stdout

def wrong(report): # every wrong place, also the ones that are told together
    return sum(1 + int((re.search(r"(\d+) more places", f["text"]) or [0, 0])[1]) for f in report["found"] if f["sure"])

def free(m):
    sure = [f for f in check(m.stem, m.read_text())[0]["found"] if f["sure"]]; told = [f"{f['kind']} {f['name']}" for f in sure]
    bad = [f"no longer finds {REAL[m.stem]}"] if m.stem in REAL and REAL[m.stem] not in [f"{t} {l}" for t, f in zip(told, sure) for l in f.get("made") or []] else []
    bad += [f"false alarm again: {x}" for x in FALSE.get(m.stem, []) if x in told] + [f"no script line for {t}" for t, f in zip(told, sure) if not f.get("made")]
    print(f"{m.stem:10} {len(sure):3} to fix " + ("; ".join(bad) or "ok"), flush=True); return not bad

def repair(m, model, helped):
    source = m.read_text(); before, report = check(m.stem + str(helped), source)
    text = "The script:\n" + "\n".join(f"{i}\t{l}" for i, l in enumerate(source.split("\n"), 1)) + "\n\n" + ("StudCheck measured the finished map:\n" + report if helped else "Look for the placement mistakes yourself.")
    r = subprocess.run(["claude", "-p", "--model", model, "--system-prompt", ASK, "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--disable-slash-commands", "--no-session-persistence", "--output-format", "json"], input=text, capture_output=True, text=True, cwd=tempfile.gettempdir())
    x = json.loads(r.stdout); x = x[-1] if isinstance(x, list) else x; edits = re.findall(r"```(?:json)?\s*(\[.*\])\s*```", x["result"], re.S)
    try: edits = json.loads(edits[-1], strict=False) # with real tabs in it
    except (IndexError, ValueError): edits = []
    (tmp / f"{m.stem}{helped}.answer.txt").write_text(x["result"]); used = 0
    for e in edits:
        if source.count(e["old"]) == 1: source = source.replace(e["old"], e["new"]); used += 1
    after, _ = check(m.stem + str(helped) + "after", source)
    n = collections.Counter(before=wrong(before), after=wrong(after), things=before["summary"]["things"], kept=after["summary"]["things"], broken=bool(after["errors"]), tokens=x["usage"]["output_tokens"], cents=round(100 * x["total_cost_usd"]))
    print(f"{m.stem:10} {'with StudCheck' if helped else 'alone':15} {n['before']:4} -> {n['after']:3} wrong places, {n['things']} -> {n['kept']} things{', SCRIPT ERROR' if n['broken'] else ''}, {used} of {len(edits)} edits used{'' if edits else ' (ITS ANSWER COULD NOT BE READ)'}, {n['tokens']} tokens, ${n['cents'] / 100:.2f}", flush=True); return helped, n

if __name__ == "__main__":
    if "--repair" not in sys.argv:
        with concurrent.futures.ThreadPoolExecutor(5) as pool: good = list(pool.map(free, MAPS))
        print(f"{sum(good)} of {len(good)} maps ok"); sys.exit(not all(good))
    model = (sys.argv[sys.argv.index("--repair") + 1:] or ["sonnet"])[0]
    with concurrent.futures.ThreadPoolExecutor(5) as pool: done = list(pool.map(lambda j: repair(j[0], model, j[1]), [(m, h) for m in MAPS for h in (False, True)]))
    for h in (False, True): n = sum((c for w, c in done if w == h), collections.Counter()); print(f"{'with StudCheck' if h else 'alone':15} {n['before']} -> {n['after']} wrong places, {n['things']} -> {n['kept']} things, {n['tokens']} tokens, ${n['cents'] / 100:.2f}")
