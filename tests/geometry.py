#!/usr/bin/env python3
"""Is the depth of two boxes in each other exact? 400 seeded pairs against another way to work it out.  python3 tests/geometry.py"""
import itertools, json, math, os, pathlib, random, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parent)); import studcheck; bad = 0
def want(what, ok, more=""):
    global bad; bad += not ok; print(("ok    " if ok else "WRONG ") + what + ("" if ok else f"   {more}"))

R = random.Random(45); pairs = [] # each box: size x y z, place x y z, turn x y z in degrees
box = lambda far, turn: [R.uniform(0.1, 6) for _ in range(3)] + [R.uniform(-far, far) for _ in range(3)] + [turn() for _ in range(3)]
for turn in (lambda: R.uniform(-180, 180), lambda: R.choice((0, 90, 180)), lambda: R.choice((0, 1e-5, 0.01)), lambda: R.choice((0, 45, 30))): pairs += [[box(3, turn), box(3, turn)] for _ in range(100)]
# two long bars that cross on edge: their sides say they touch, only the edges tell the truth
bars = lambda h: [[8, h, h, 0, 0, 0, 45, 0, 0], [h, h, 8, 0, 0.9, 0, 0, 0, 45]]
code = """local V, rad, G, L = Vector3.new, math.rad, require("./geometry"), { {} }
local function part(b) local p = Instance.new("Part") p.Size = V(b[1], b[2], b[3]) p.CFrame = CFrame.new(b[4], b[5], b[6]) * CFrame.Angles(rad(b[7]), rad(b[8]), rad(b[9])) return p end
for _, two in game:GetService("HttpService"):JSONDecode(require("./pairs")) do
	local a, b = part(two[1]), part(two[2])
	local sa, sb = G.snapshot(a), G.snapshot(b)
	local how, deep, _, x, y, z = G.test(sa, sb)
	local cut = {} for i, c in { -1, 0, 0.15, 1 } do cut[i] = G.test(sa, sb, c) end
	local back = select(2, G.test(sb, sa))
	if #L[#L] == 50 then table.insert(L, {}) end
	table.insert(L[#L], game:GetService("HttpService"):JSONEncode({ how = how, deep = deep, way = { x, y, z }, cut = cut, back = back, a = { { a.CFrame:GetComponents() }, { a.Size.X, a.Size.Y, a.Size.Z } }, b = { { b.CFrame:GetComponents() }, { b.Size.X, b.Size.Y, b.Size.Z } } }))
end
local bad = G.snapshot(part({ 1, 1, 1, 0, 0, 0, 0, 0, 0 })) bad.c[1] = 0 / 0
table.insert(L[#L], G.test(bad, bad) .. " " .. G.test(nil, bad))
return L"""
with tempfile.TemporaryDirectory() as d:
    room = studcheck.Session(str(HERE.parent / "bin/rbx-headless"), HERE / "tiny/1.rbxl", d, dict(os.environ))
    room.give("geometry", (HERE.parent / "geometry.luau").read_text()); room.give("pairs", f"return {json.dumps(json.dumps(pairs + [bars(0.1), bars(1.2)]))}"); room.give("test", code)
    *got, odd = room.answer("test"); room.close()
got = [json.loads(l) for l in got]; *many, thin, thick = got

def corners(b):
    c, s = b; return [[c[i] + sum(c[3 + 3 * i + j] * k[j] * s[j] / 2 for j in range(3)) for i in range(3)] for k in itertools.product((-1, 1), repeat=3)]
def reference(a, b, edges=True): # projects the eight corners of each; no centres, no half sizes
    A, B = corners(a), corners(b); ax = lambda c: [[c[3 + j], c[6 + j], c[9 + j]] for j in range(3)]
    cross = lambda p, q: [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]]
    best = math.inf
    for v in ax(a[0]) + ax(b[0]) + [cross(p, q) for p in ax(a[0]) for q in ax(b[0]) if edges]:
        n = math.hypot(*v)
        if n < 1e-4: continue # two edges that run the same way: the sides already say it
        pa, pb = ([sum(x * y for x, y in zip(p, v)) / n for p in P] for P in (A, B)); best = min(best, max(pa) - min(pb), max(pb) - min(pa))
    return best
full = [g for g in many if g["how"] == "full"]; ref = [reference(g["a"], g["b"]) for g in full]
off = max(abs(g["deep"] - r) for g, r in zip(full, ref) if r > 0 or g["deep"] > 0) # how far apart two others are does not matter
want(f"{len(full)} of {len(many)} pairs measured, {sum(r > 0 for r in ref)} of them in each other; the furthest off is {off:.6f} studs", len(full) > 380 and off < 1e-3 and 100 < sum(r > 0 for r in ref) < 380)
want("the rest are called uncertain, never clear", all(g["how"] == "uncertain" for g in many if g not in full))
want("the same from the other side", all(abs(g["deep"] - g["back"]) < 1e-4 for g in full))
def moved(g): c, s = g["a"]; return [[c[i] + g["way"][i] * (g["deep"] + 2e-3) for i in range(3)] + c[3:], s]
want("moved that far that way, the two are apart; moved half as far, they are not", all(reference(moved(g), g["b"]) <= 0 for g, r in zip(full, ref) if r > 0) and all(reference(moved(dict(g, deep=g["deep"] / 2)), g["b"]) > 0 for g, r in zip(full, ref) if r > 0.1))
want("a limit only leaves out what is not deeper than it", all((g["cut"][i] == "reject") == (g["deep"] <= c) for g in full for i, c in enumerate((-1, 0, 0.15, 1)) if abs(g["deep"] - c) > 1e-6))
want(f"thin bars that cross on edge are apart ({thin['deep']:.2f}), thick ones are not ({thick['deep']:.2f})", thin["deep"] < 0 < thick["deep"])
want("(control) with six sides only, some pairs that are apart look as if they are in each other", any(reference(g["a"], g["b"], False) > 0.05 and r < 0 for g, r in zip(full, ref)))
want("a box with a broken place is uncertain", odd == "uncertain uncertain", odd)
sys.exit(bad > 0)
