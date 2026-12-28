-- Runs inside rbx-headless. Starts the game, lets it build its map, then measures every visible thing in it.
-- studcheck.py gives it config.luau and gets the lines that start with @@ back, in pieces.
local cfg = require("./config")
local V3, up = Vector3.new, Vector3.yAxis
local lines = {} -- the answer; the engine cuts off what is printed, so it is handed over at the end
local function print(line) table.insert(lines, line) end
local function answer() -- the engine hands over a limited piece at a time
	local pages, size = { {} }, 0
	for _, l in lines do
		if size + #l > 50000 then table.insert(pages, {}) size = 0 end
		size += #l + 1 table.insert(pages[#pages], l)
	end
	return pages
end
local HOUSE, SMALL, TOUCH = 60, 16, 0.1 -- wider than HOUSE is a map, not an object; a model up to SMALL is one thing; a gap below TOUCH is contact

local made = {} -- which script lines made each part
local errors, born, person = require("./boot")(cfg.wait, not cfg.moves and made)

----- the parts you can see
local fell, parts, solidBefore = {}, {}, {}
for d, at in born do
	if not d.Parent or at.Y - d.Position.Y > 2 then table.insert(fell, { d, at }) end
end
local unknown = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
		solidBefore[d] = d.CanCollide
		local seen = d.Transparency < 0.95 and not person(d)
		d.Anchored, d.CanCollide, d.CanQuery = true, seen, seen
		if seen then table.insert(parts, d) end
	end
end
local order = {} for i, p in parts do order[p] = i end -- the same number for the same part in every run
if cfg.moves and #errors > 0 then error(`Cannot try a move after a map script failed: {string.sub(errors[1], 1, 240)}`) end
if cfg.moves then -- a rehearsal: is a repair any good? Only this run of the map is changed
	for _, m in game:GetService("HttpService"):JSONDecode(cfg.moves) do
		if m.thing then -- the builder asks: what if?
			local best, far, all = nil, math.huge, 0
			for _, d in workspace:GetDescendants() do if d.Name == m.thing or d:GetFullName() == m.thing then
				local L, mid = {}, V3() for i, p in parts do if p == d or p:IsDescendantOf(d) then table.insert(L, i) mid += p.Position end end
				if #L == 0 then continue end
				all += 1
				local off = if m.at then (mid / #L - V3(table.unpack(m.at))).Magnitude else 0
				if off < far then best, far = { L, mid / #L }, off end
			end end
			if not best then error(`there is no {m.thing} on the map`) end
			if all > 1 and not m.at then error(`there are {all} times {m.thing} on the map: say which one with "at"`) end
			m.parts = best[1]
			if not m.take then m.by = { (CFrame.new(best[2] + V3(table.unpack(m.move or { 0, 0, 0 }))) * CFrame.Angles(0, math.rad(m.turn or 0), 0) * CFrame.new(-best[2])):GetComponents() } end
		end
		local to = {}
		if m.take then print("@@G " .. table.concat(m.parts, " ")) end -- what is gone is not repaired
		for _, i in m.parts or {} do if m.by then to[parts[i]] = CFrame.new(table.unpack(m.by)) * parts[i].CFrame else parts[i].Parent = nil end end
		for p, c in to do p.CFrame = c end
		if m.add then
			local p = Instance.new("Part")
			p.Name, p.Size, p.Anchored = m.add.name, V3(table.unpack(m.add.size)), true
			p.CFrame = CFrame.new(table.unpack(m.add.at)) * CFrame.Angles(0, math.rad(m.add.turn or 0), 0)
			p.Parent = workspace table.insert(parts, p) order[p] = #parts solidBefore[p] = true
		end
	end
	local L = {} for _, p in parts do if p.Parent then table.insert(L, p) end end parts = L
end
local terrain = workspace.Terrain
local hasTerrain = terrain:CountCells() > 0

----- shapes
local function kind(p)
	if p:IsA("WedgePart") then return "Wedge" elseif p:IsA("Part") then return p.Shape.Name end
	return if p:IsA("Part") or p:IsA("Seat") or p:IsA("SpawnLocation") or p:IsA("VehicleSeat") then "Block" else "Other"
end
local shape = {}
for _, p in parts do shape[p] = if p:IsA("FormFactorPart") and not p:IsA("WedgePart") and not p:IsA("Part") then "Block" else kind(p) end
local probe = Instance.new("Part")
probe.Shape, probe.Size, probe.Anchored, probe.CanQuery, probe.Name = Enum.PartType.Ball, V3(0.06, 0.06, 0.06), true, false, "_probe"
probe.Parent = workspace
local only = OverlapParams.new() only.FilterType = Enum.RaycastFilterType.Include
local function within(p, at) -- is this point inside the solid of this part?
	local q, h, k = p.CFrame:PointToObjectSpace(at), p.Size / 2, shape[p]
	if math.abs(q.X) > h.X or math.abs(q.Y) > h.Y or math.abs(q.Z) > h.Z then return false end
	if k == "Block" then return true end
	if k == "Ball" then return q.Magnitude <= math.min(h.X, h.Y, h.Z) end
	if k == "Cylinder" then return q.Y * q.Y + q.Z * q.Z <= math.min(h.Y, h.Z) ^ 2 end
	if k == "Wedge" then return q.Y <= q.Z * h.Y / h.Z end
	only.FilterDescendantsInstances = { p } probe.Position = at
	return #workspace:GetPartsInPart(probe, only) > 0
end
local ring = {} for i = 0, 7 do ring[i + 1] = { math.cos(i * math.pi / 4), math.sin(i * math.pi / 4) } end
local rayOnly = RaycastParams.new() rayOnly.FilterType = Enum.RaycastFilterType.Include
local skins = {}
local function skin(p) -- points on the surface, in the world
	if skins[p] then return skins[p] end
	local L, h, k = {}, p.Size / 2, shape[p]
	local function add(x, y, z) table.insert(L, p.CFrame * V3(x * h.X, y * h.Y, z * h.Z)) end
	if k == "Cylinder" then
		for _, r in ring do add(-1, r[1], r[2]) add(1, r[1], r[2]) add(0, r[1], r[2]) end add(1, 0, 0) add(-1, 0, 0)
	elseif k == "Other" then
		rayOnly.FilterDescendantsInstances = { p }
		for axis = 1, 3 do for side = -1, 1, 2 do for i = -2, 2 do for j = -2, 2 do
			local a, b = i * 0.45, j * 0.45
			local from = if axis == 1 then V3(side * 1.2, a, b) elseif axis == 2 then V3(a, side * 1.2, b) else V3(a, b, side * 1.2)
			local o = p.CFrame * (from * h)
			local hit = workspace:Raycast(o, (p.CFrame * (from * h * V3(if axis == 1 then -1 else 1, if axis == 2 then -1 else 1, if axis == 3 then -1 else 1)) - o), rayOnly)
			if hit then table.insert(L, hit.Position) end
		end end end end
	else
		for x = -1, 1 do for y = -1, 1 do for z = -1, 1 do
			if k == "Ball" then
				if x ~= 0 or y ~= 0 or z ~= 0 then local u = V3(x, y, z).Unit add(u.X, u.Y, u.Z) end
			elseif (x ~= 0 or y ~= 0 or z ~= 0) and (k == "Block" or y <= z) then add(x, y, z) end
		end end end
	end
	if #L == 0 then for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do add(x, y, z) end end end end
	skins[p] = L
	return L
end
local fills = {}
local function fill(p) -- points spread through the inside
	if fills[p] then return fills[p] end
	local L, h = {}, p.Size / 2
	for x = -2, 2 do for y = -2, 2 do for z = -2, 2 do
		local at = p.CFrame * V3(x * 0.4 * h.X, y * 0.4 * h.Y, z * 0.4 * h.Z)
		if shape[p] == "Block" or within(p, at) then table.insert(L, at) end
	end end end
	fills[p] = L
	return L
end
local function box(p) -- lowest and highest corner in the world
	local c, h = p.CFrame, p.Size / 2
	local r, u, b = c.RightVector * h.X, c.UpVector * h.Y, c.LookVector * h.Z
	local e = V3(math.abs(r.X) + math.abs(u.X) + math.abs(b.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(b.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(b.Z))
	return p.Position - e, p.Position + e
end

----- what touches what
local near, touch = {}, {}
for _, p in parts do near[p], touch[p] = {}, {} end
for _, p in parts do
	local exact
	for _, q in workspace:GetPartBoundsInBox(p.CFrame, p.Size + V3(1, 1, 1) * TOUCH * 2) do
		if q ~= p and near[q] then
			near[p][q], near[q][p] = true, true
			if shape[p] == "Block" and shape[q] == "Block" then touch[p][q], touch[q][p] = true, true
			elseif not touch[p][q] then
				if not exact then
					exact = {}
					local s = p.Size p.Size += V3(1, 1, 1) * TOUCH * 2
					for _, r in workspace:GetPartsInPart(p) do exact[r] = true end
					p.Size = s
				end
				if exact[q] then touch[p][q], touch[q][p] = true, true end
			end
		end
	end
end
local nearTo, touching = {}, {} -- the neighbours again, in the order of the parts: the engine hands tables out in another order every time
for _, p in parts do nearTo[p], touching[p] = {}, {} end
for _, p in parts do for q in near[p] do table.insert(nearTo[q], p) end for q in touch[p] do table.insert(touching[q], p) end end
local onlyTerrain = RaycastParams.new() onlyTerrain.FilterType, onlyTerrain.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
onlyTerrain.IgnoreWater = true
local withWater = RaycastParams.new() withWater.FilterType, withWater.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
withWater.IgnoreWater = false
local function depth(at, water) -- how far below the ground (or water) a point is; negative above it, nil where there is none
	if not hasTerrain then return nil end
	local hit = workspace:Raycast(at + up * 60, -up * 160, if water then withWater else onlyTerrain)
	if not hit then return nil end
	local d = hit.Position.Y - at.Y
	if d > 6 and workspace:Raycast(at, up * 60, onlyTerrain) then return nil end -- a cave
	return d
end

----- things: a small model is one, a big one is its walls plus the small things lying loose in it
local GENERIC = {} for w in string.gmatch("part model meshpart union unionoperation block wedge wedgepart cornerwedgepart cube cylinder ball sphere folder group object mesh trusspart seat p", "%a+") do GENERIC[w] = true end
local function base(name) return (string.gsub(name, "[%s_%-%.]*%d+$", "")) end
local function generic(name) return GENERIC[string.lower(base(name))] or false end
local function word(name) return string.match(name, "^%u?%l+") or name end
local things, thingOf = {}, {}
local function thing(name, inst, list, family)
	local lo, hi, vol, main = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9, 0, list[1]
	local t = { name = name, inst = inst, parts = list, family = family, id = #things + 1 }
	for _, p in list do
		local a, b = box(p)
		lo, hi = lo:Min(a), hi:Max(b)
		vol += p.Size.X * p.Size.Y * p.Size.Z
		local more = p.Size.X * p.Size.Y * p.Size.Z - main.Size.X * main.Size.Y * main.Size.Z
		if more > 0 or more == 0 and (p.Position.X - main.Position.X) * 1e4 + (p.Position.Y - main.Position.Y) * 1e2 + p.Position.Z - main.Position.Z < 0 then main = p end -- always the same one
		thingOf[p] = t
	end
	t.lo, t.hi, t.vol, t.main, t.mid, t.size = lo, hi, vol, main, (lo + hi) / 2, hi - lo
	table.insert(things, t)
end
local function long(p) return math.max(p.Size.X, p.Size.Y, p.Size.Z) end
local function walk(c, family)
	local loose, wide = {}, HOUSE + 1
	if c:IsA("Model") and c ~= workspace then
		local e = c:GetExtentsSize() wide = math.max(e.X, e.Z)
		if wide <= HOUSE and not family then family = c end
	end
	for _, k in c:GetChildren() do
		if near[k] then table.insert(loose, k) end
		if k:IsA("PVInstance") or k:IsA("Folder") then walk(k, family) end
	end
	if #loose == 0 then return end
	if c:IsA("BasePart") then for _, p in loose do thing(p.Name, p, { p }, family) end return end
	if wide <= SMALL then thing(c.Name, c, loose, family) return end
	local body, rest = {}, {}
	for _, p in loose do table.insert(if long(p) > 12 then body else rest, p) end
	if wide <= HOUSE then if #body > 0 then thing(c.Name, c, body, family) end
	else
		local lists = {}
		for _, p in body do -- Wall_Trim that touches Wall belongs to it
			local own = p
			for _, q in nearTo[p] do if q.Parent == c and #q.Name < #own.Name and string.match(p.Name, "^(.+)[_%s%-]%a+$") == q.Name then own = q end end
			lists[own] = lists[own] or {} table.insert(lists[own], p)
		end
		for own, list in lists do thing(own.Name, own, list, family) end
	end
	local done = {}
	for _, p in rest do
		if not done[p] then
			local list, i = { p }, 1
			done[p] = true
			while list[i] do
				local a = list[i]
				for _, b in touching[a] do
					if not done[b] and b.Parent == c and long(b) <= 12 and not (a.Name == b.Name and a.Size == b.Size)
						and (generic(a.Name) and generic(b.Name) or word(a.Name) == word(b.Name) and not generic(a.Name)) then
						done[b] = true table.insert(list, b)
					end
				end
				i += 1
			end
			local top = p
			for _, q in list do if q.Size.Magnitude > top.Size.Magnitude then top = q end end
			thing(top.Name, top, list, family)
		end
	end
end
walk(workspace, nil)
local sorted = {} for _, t in things do sorted[t] = string.format("%s %.2f %.2f %.2f %.2f", t.name, t.mid.X, t.mid.Y, t.mid.Z, t.size.Magnitude) end
table.sort(things, function(a, b) return if sorted[a] ~= sorted[b] then sorted[a] < sorted[b] else order[a.parts[1]] < order[b.parts[1]] end) -- the same order every time, so the same numbers
for i, t in things do t.id = i end
local kin = {} -- things of one kind: the same name, or for unnamed parts the same make
for _, t in things do
	local key = base(t.name)
	if generic(t.name) then
		local s = {}
		for _, p in t.parts do local v = { p.Size.X, p.Size.Y, p.Size.Z } table.sort(v) table.insert(s, string.format("%.1f,%.1f,%.1f", v[1], v[2], v[3])) end
		table.sort(s) key = "~" .. table.concat(s, ";")
	end
	kin[key] = kin[key] or {} table.insert(kin[key], t) t.kin = kin[key]
end
local last = {} -- a FishStall is one of a kind, but it can be compared with the BreadStall and the FruitStall
for _, t in things do
	local w = #t.kin == 1 and not generic(t.name) and string.match(base(t.name), "%l(%u%l+)$")
	if w then last[w] = last[w] or {} table.insert(last[w], t) end
end
for _, L in last do for _, t in L do
	local like = {}
	for _, k in L do
		local a, b = t.size, k.size
		if math.max(a.X / b.X, b.X / a.X, a.Y / b.Y, b.Y / a.Y, a.Z / b.Z, b.Z / a.Z) < 1.35 or math.max(a.X / b.Z, b.Z / a.X, a.Y / b.Y, b.Y / a.Y, a.Z / b.X, b.X / a.Z) < 1.35 then table.insert(like, k) end
	end
	if #like >= 3 then t.kin = like end
end end

----- findings
local found, behind = {}, {} -- behind: what a repair has to move
local function where(v) return { math.round(v.X * 10) / 10, math.round(v.Y * 10) / 10, math.round(v.Z * 10) / 10 } end
local built, all = {}, 0 -- how many parts each script line made
for _, p in parts do all += 1 for _, l in made[p] or {} do built[l] = (built[l] or 0) + 1 end end
local function blame(p) -- the lines that made this part, without the helpers that make everything
	local L = made[p]
	if not L or #L == 0 then return nil end
	local i = 1 while i < #L and built[L[i]] > math.max(20, all / 10) do i += 1 end
	return table.move(L, i, math.min(#L, i + 3), 1, {})
end
local function report(what, sure, t, text, more)
	local f = more or {}
	behind[f] = { t = t, part = f.part, other = f.other, out = f.way, shift = f.shift, comp = f.comp, goal = f.goal }
	f.other, f.way, f.shift, f.comp, f.goal = nil, nil, nil, nil, nil
	f.key = `{what}{if f.rule then table.concat(f.rule) else ""} {order[behind[f].part or t.main or t.parts[1]]} {if behind[f].other then order[behind[f].other.main] else 0}`
	f.made, f.made2 = f.made or blame(behind[f].part or t.main or t.parts[1]), f.made2 or behind[f].other and blame(behind[f].other.main)
	f.kind, f.sure, f.name, f.path, f.at, f.size, f.text, f.id = what, sure, t.name, t.inst:GetFullName(), where(t.mid), where(t.size), text, t.id
	if f.part then -- it is about one part of the thing
		if #t.parts > 1 then f.name, f.path = `{f.part.Name} of {t.name}`, f.part:GetFullName() end
		f.at, f.size, f.part = where(f.part.Position), where(f.part.Size), nil
	end
	table.insert(found, f)
	t.told = true
end
local function median(L) local s = table.clone(L) table.sort(s) return s[math.ceil(#s / 2)] end
local function n1(x) return string.format("%.1f", x) end

----- does it hang in the air? follow contact from the ground up
local reached, comps = {}, {}
local function spread(from)
	local list, i = { from }, 1
	reached[from] = list
	while list[i] do
		for _, q in touching[list[i]] do if not reached[q] then reached[q] = list table.insert(list, q) end end
		i += 1
	end
	return list
end
for _, p in parts do if not reached[p] then table.insert(comps, spread(p)) end end
local function area(list) local a = 0 for _, p in list do local lo, hi = box(p) a += (hi.X - lo.X) * (hi.Z - lo.Z) end return a end
local grounded, biggest, widest = {}, nil, 0
for _, c in comps do
	local a = area(c)
	if a > widest then biggest, widest = c, a end
	for _, p in c do
		if grounded[c] then break end
		for _, at in skin(p) do
			local d = depth(at, true)
			if d and d > -0.25 then grounded[c] = true break end
		end
	end
end
if biggest and not (hasTerrain and next(grounded)) then grounded[biggest] = true end
local function notSelf(t, wet) -- rays that go through the thing itself; wet: water stops them
	local key = if wet then "raysWet" else "rays"
	if not t[key] then
		t[key] = RaycastParams.new()
		t[key].FilterDescendantsInstances, t[key].IgnoreWater = t.parts, not wet
	end
	return t[key]
end
local function below(t, from) return workspace:Raycast(from, -up * 500, notSelf(t, true)) end
local function clearance(t) -- how far t could drop before its lowest side lands, on what, how much of that side rests on something, how much hangs over a drop, and the box around what rests
	local best, on, n, rests, over = nil, nil, 0, 0, 0
	local lo, hi = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9
	for _, p in t.parts do
		for _, at in skin(p) do
			if at.Y < t.lo.Y + 0.6 then
				n += 1
				local hit = below(t, at + up * 0.05)
				if hit and hit.Distance < 0.35 then rests += 1 lo, hi = lo:Min(at), hi:Max(at)
				elseif not hit or hit.Distance > 1.5 then over += 1 end
				if hit and (not best or hit.Distance < best) then best, on = hit.Distance, hit.Instance end
			end
		end
	end
	return best and math.max(0, best - 0.05), on, rests / math.max(1, n), over / math.max(1, n), lo, hi
end
local function sides(t) -- does it touch other things: on two opposite sides, or anywhere above its foot?
	local at, high, piled = {}, false, false
	for _, p in t.parts do for _, q in touching[p] do
		if thingOf[q] ~= t then
			if base(thingOf[q].name) == base(t.name) then piled = true end
			local lo, hi = box(q)
			if hi.Y > t.lo.Y + 1 then high = true end
			if hi.X < t.lo.X + 0.3 then at[1] = true end if lo.X > t.hi.X - 0.3 then at[2] = true end
			if hi.Z < t.lo.Z + 0.3 then at[3] = true end if lo.Z > t.hi.Z - 0.3 then at[4] = true end
		end
	end end
	return at[1] and at[2] or at[3] and at[4] or false, high, piled
end
local floating = {}
for _, c in comps do
	if not grounded[c] then
		local set, main, n = {}, nil, 0
		for _, p in c do
			local t = thingOf[p]
			if not set[t] then set[t] = true n += 1 if not main or t.vol > main.vol then main = t end end
		end
		for t in set do t.floats = true end
		-- a thing that also has parts on the ground did not float away as a whole
		local whole = true
		for _, p in main.parts do if reached[p] ~= c then whole = false end end
		table.insert(floating, { t = main, n = n, whole = whole, comp = c })
	end
end
local function loose(comp) local big = comp[1] for _, p in comp do if p.Size.Magnitude > big.Size.Magnitude then big = p end end return big end
local habits, hang = {}, {}
for _, f in floating do hang[f.t.kin] = (hang[f.t.kin] or 0) + 1 end
for _, f in floating do
	local t, same = f.t, hang[f.t.kin]
	local gap, on
	if f.whole then gap, on = clearance(t) end
	local rise, roof -- a lamp just under the ceiling belongs up there, not on the floor
	if f.whole then
		for _, p in t.parts do for _, at in skin(p) do
			local hit = at.Y > t.hi.Y - 0.3 and workspace:Raycast(at - up * 0.05, up * 4, notSelf(t))
			if hit and (not rise or hit.Distance - 0.05 < rise) then rise, roof = hit.Distance - 0.05, hit.Instance end
		end end
		if rise and (rise < 0.05 or gap and rise > gap * 0.6) then rise = nil end
	end
	local habit = same >= 3 and same * 2 >= #t.kin
	local text = if gap and gap < 0.05 then `it is not attached to the ground, nor is {on.Name} under it` elseif gap then `nothing holds it up: {n1(gap)} studs of air down to {on.Name}` else "nothing holds it up, and nothing is below it"
	if rise then text = `it hangs {n1(rise)} studs below {roof.Name}, attached to nothing` end
	if not f.whole then text = `{#f.comp} of its {#t.parts} parts are not attached to the rest` end
	if f.n > 1 then text ..= `; {f.n - 1} more things rest on it` end
	if habit then
		if not habits[t.kin] then habits[t.kin] = true report("FLOATING", false, t, `{same} of the {#t.kin} things of this kind hang in the air, so probably on purpose`) end
	else report("FLOATING", not habit and (not gap or gap < math.max(6, t.size.Y * 1.5)) and t.size.X < 20, t, text, { drop = if rise then -rise elseif gap and gap > 0.05 and gap < 25 then gap else nil, part = if f.whole then nil else loose(f.comp), comp = f.comp }) end
end

----- how things stand, compared with others of their kind
local function floorUnder(t) -- height of its foot above what it stands on, negative when sunk in; and how uneven that floor is
	local rp = notSelf(t)
	local L, lift = {}, math.min(3, t.size.Y)
	for x = -1, 1 do for z = -1, 1 do
		local foot = V3(t.mid.X + x * t.size.X * 0.25, t.lo.Y, t.mid.Z + z * t.size.Z * 0.25)
		local hit = workspace:Raycast(foot + up * lift, -up * 60, rp)
		local over, deep = if hit then t.lo.Y - hit.Position.Y else nil, depth(foot)
		if deep and deep > lift then over = -deep end -- sunk deeper than the ray looked
		if over then table.insert(L, over) end
	end end
	if #L < 3 then return nil, 0 end
	table.sort(L)
	return median(L), L[#L] - L[1]
end
local function lean(t) -- most of its parts tilt, not just one slanted plank
	local L = {}
	for _, p in t.parts do
		local c = p.CFrame
		table.insert(L, math.deg(math.acos(math.clamp(math.max(math.abs(c.UpVector.Y), math.abs(c.RightVector.Y), math.abs(c.LookVector.Y)), -1, 1))))
	end
	return median(L)
end
for _, t in things do
	t.off, t.rough = floorUnder(t)
	t.lean = lean(t)
	local gap, on, rests, over, lo, hi = clearance(t)
	t.on = if rests > 0 then thingOf[on] else nil
	local sum, vol = V3(), 0
	for _, p in t.parts do local v = p.Size.X * p.Size.Y * p.Size.Z sum += p.Position * v vol += v end
	t.mass, t.over, t.rests = sum / vol, over, rests
	t.between, t.held, t.piled = sides(t)
	if rests > 0 and over > 0.3 and not t.held then
		local m = t.mass
		t.tips = m.X < lo.X - 0.05 or m.X > hi.X + 0.05 or m.Z < lo.Z - 0.05 or m.Z > hi.Z + 0.05
	end
	t.gap = if gap and gap > 0.3 then gap else t.off
	t.stands = rests > 0.2 or t.off ~= nil and t.off < 0.3
end
local function step(t, way) -- the next one of its kind up (1) or down (-1) a stair
	for _, k in t.kin do
		local d = k.mid - t.mid
		if d.Y * way > 0.05 and d.Y * way < 2.5 and (d * V3(1, 0, 1)).Magnitude < math.max(t.size.X, t.size.Z) * 1.5 then return k end
	end
	return nil
end
local function endOfStair(t) -- its first step stands on the floor and its last one meets the next floor, the others do not: so it should be
	for _, way in { 1, -1 } do
		local k = step(t, way)
		if k and not step(t, -way) and step(k, way) then return true end
	end
	return false
end
local function peers(t) -- up to forty others of its kind, enough to know what is usual
	local L, step = {}, math.max(1, #t.kin // 40)
	for i = 1, #t.kin, step do if t.kin[i] ~= t then table.insert(L, t.kin[i]) end end
	return L
end
local function others(t, key)
	local L = {}
	for _, k in peers(t) do if k[key] ~= nil then table.insert(L, k[key]) end end
	return L
end
for _, t in things do
	local offs, stood, like = others(t, "off"), 0, peers(t)
	local kinN = #like
	for _, k in like do if k.stands then stood += 1 end end
	if t.off and #offs >= 2 and not t.floats and stood >= kinN * 0.7 then -- its kind stands on the floor
		local m, dev = median(offs), {}
		for _, o in offs do table.insert(dev, math.abs(o - m)) end
		local d, slack = t.off - m, math.max(0.35, 3 * median(dev), t.rough)
		if not t.stands and t.gap and t.gap < 25 and not t.between then
			report("RAISED", kinN >= 3 or t.gap < t.size.Y * 2, t, `it touches something beside it, but stands on nothing: {n1(t.gap)} studs of air under it; the other {kinN} of its kind stand on the floor`, { drop = t.gap })
		elseif d < -slack and m < 1 then -- only if the others do stand on a floor
			local alike = 0
			for _, k in like do if k.off and math.abs(k.off - t.off) < 0.15 then alike += 1 end end
			report("SUNK", median(dev) < 0.15 and t.rough < 0.3 and alike < 2, t, `{n1(-d)} studs lower in its floor than the other {#offs} of its kind`, { drop = d })
		end
	end
	local hung, overs = 0, others(t, "over")
	for _, k in like do if not k.stands and k.gap and k.gap > 3 then hung += 1 end end
	if kinN >= 2 and hung > kinN * 0.7 and t.rests > 0.5 and #t.parts < 12 and not endOfStair(t) then
		report("FALLEN", kinN >= 3, t, `it stands on the floor, the other {kinN} of its kind hang above it`, { drop = (t.gap or 0) - median(others(t, "gap")) })
	elseif t.tips and long(t.main) < HOUSE and not t.floats then
		report("OVERHANG", #overs == 0 or median(overs) < 0.1, t, `it would tip over: most of it hangs over an edge, only {math.round(t.rests * 100)}% of its foot rests on something`)
	elseif t.over > 0.3 and t.rests > 0 and t.size.Y > 1 and not t.held and not t.piled and #overs >= 2 and median(overs) < 0.1 then
		report("OVERHANG", false, t, `{math.round(t.over * 100)}% of its foot hangs over an edge, the other {#overs} of its kind stand well`)
	elseif #offs < 2 and #t.parts >= 3 and t.off and t.off < math.min(-0.7, -t.size.Y * 0.1) and t.off > -t.size.Y * 0.7 and t.rough < 0.3 and t.size.Y < 12 and math.max(t.size.X, t.size.Z) < SMALL then
		report("SUNK", false, t, `its lowest {n1(-t.off)} studs are inside the floor`, { drop = t.off })
	end
	local leans = others(t, "lean")
	if t.lean > 3 and #leans >= 2 and median(leans) < 1 then
		report("LEANING", #leans >= 3 and not t.floats, t, `tilted {n1(t.lean)} degrees, the other {#leans} of its kind stand straight`)
	elseif t.lean > 0.4 and t.size.Y > 1 and not t.floats then
		if t.lean < 8 and #leans < 2 then report("LEANING", false, t, `tilted {n1(t.lean)} degrees`)
		elseif not t.held and t.lean > 5 and t.lean < 45 and long(t.main) > 4 and long(t.main) > 4 * math.min(t.size.X, t.size.Z) - t.size.Y and (#leans == 0 or median(leans) < 1) then report("LEANING", false, t, `tilted {n1(t.lean)} degrees, but it leans on nothing`) end
	end
	if #t.kin >= 3 and not generic(t.name) then
		local function dims(k) local d = { k.main.Size.X, k.main.Size.Y, k.main.Size.Z } table.sort(d) return d end
		local mine, L = dims(t), {}
		for _, k in like do
			local d = dims(k)
			local a, b, c = mine[1] / d[1], mine[2] / d[2], mine[3] / d[3]
			if #k.parts == #t.parts and math.max(a, b, c) < 1.6 * math.min(a, b, c) then table.insert(L, k.size.Magnitude) end
		end
		if #L >= 2 then
			table.sort(L)
			local r = t.size.Magnitude / median(L)
			if (r > 1.7 and t.size.Magnitude > L[#L] * 1.4) or (r < 0.6 and t.size.Magnitude < L[1] * 0.7) then
				report("SIZE", r > 2.5 or r < 0.4 or #L >= 3 and L[#L] / L[1] < 1.35 and (r > 1.9 or r < 0.55), t, `{string.format("%.1f", r)} times the size of the other {#L} of its kind`)
			end
		end
	end
end

----- wheels that do not touch the ground
for _, t in things do
	if t.stands and not t.floats and t.lean < 3 then
		local up_, n, low = 0, 0, 1e9
		for _, p in t.parts do
			local w = string.lower(p.Name)
			if string.find(w, "wheel") or string.find(w, "tire") or string.find(w, "tyre") then
				local lo = box(p)
				local hit = workspace:Raycast(V3(p.Position.X, lo.Y + 0.3, p.Position.Z), -up * 30, notSelf(t))
				local gap = if hit then lo.Y - hit.Position.Y else 0
				n += 1
				if gap > 0.25 then up_ += 1 low = math.min(low, gap) end
			end
		end
		if n >= 1 and up_ == n and n <= 8 and string.find(string.lower(t.name), "wheel") == nil then report("RAISED", false, t, `its wheels hang {n1(low)} studs above the ground`) end
	end
end

----- a loose part in a pile of unnamed parts that would tip over
for _, t in things do
	if #t.parts >= 2 and not t.told and long(t.main) < SMALL then
		for _, p in t.parts do
			local s, foot, held = p.Size, box(p).Y, false
			local lo, hi, n = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9, 0
			local below_ = 0
			for _, q in touching[p] do below_ += 1 if box(q).Y > foot - 0.05 or select(2, box(q)).Y > foot + 0.2 then held = true end end
			if not held and shape[p] == "Block" and s.Magnitude > 1.2 and s.Magnitude < 8 and math.min(s.X, s.Y, s.Z) > 0.5 and p.CFrame.UpVector.Y > 0.99 then
				local c = p.CFrame
				for x = -5, 5 do for z = -5, 5 do
					local at = c * V3(x / 5 * s.X * 0.49, -s.Y / 2 + 0.1, z / 5 * s.Z * 0.49)
					only.FilterDescendantsInstances = { p }
					local self = RaycastParams.new() self.FilterDescendantsInstances = { p }
					local hit = workspace:Raycast(at, -up * 0.3, self)
					if hit then n += 1 lo, hi = lo:Min(at), hi:Max(at) end
				end end
				local m = p.Position
				if below_ > 0 and n < 50 and (n == 0 or m.X < lo.X - 0.05 or m.X > hi.X + 0.05 or m.Z < lo.Z - 0.05 or m.Z > hi.Z + 0.05) then
					report("OVERHANG", false, t, `its part of {n1(s.X)} x {n1(s.Y)} x {n1(s.Z)} studs would tip over: only {math.round(n / 1.21)}% of its foot rests on something`, { part = p })
				end
			end
		end
	end
end

----- buried in the ground
for _, t in things do
	if hasTerrain and not t.floats then
		local n, under, deep = 0, 0, 0
		for _, p in t.parts do for _, at in fill(p) do
			n += 1
			local d = depth(at)
			if d and d > 0.1 then under += 1 deep = math.max(deep, d) end
		end end
		t.under = under / math.max(1, n)
	end
end
for _, t in things do
	if t.under and t.under > 0.35 and not (t.size.Y < 3 and math.min(t.size.X, t.size.Z) > 6 and t.under < 0.95) then -- a floor or path lies in the ground
		local L = others(t, "under")
		local usual = #L >= 2 and median(L) or nil
		if t.under > 0.95 then report("BURIED", true, t, "completely under the ground: nobody can see it")
		elseif not usual or t.under > usual + 0.2 then report("BURIED", usual ~= nil, t, `{math.round(t.under * 100)}% of it is under the ground{if usual then `, others of its kind {math.round(usual * 100)}%` else ""}`) end
	end
end

----- two things on the same spot
local seenAt = {}
for _, t in things do
	local key = string.format("%s %.1f %.1f %.1f %.1f %.1f %.1f", t.name, t.mid.X, t.mid.Y, t.mid.Z, t.size.X, t.size.Y, t.size.Z)
	if seenAt[key] and #seenAt[key].parts == #t.parts then t.double = true report("DOUBLE", true, t, "an exact copy stands on the same spot") end
	seenAt[key] = t
end

----- one thing inside another
local function evidence(b) return b.pair and { a = b.pair[1]:GetFullName(), b = b.pair[2]:GetFullName(), exact = b.pair[3], deep = math.round(b.deep * 100) / 100 } or nil end -- for report.json: which two parts, and whether the depth is exact or the box around an odd shape
local function isDoor(t) local n = string.lower(t.name) return string.find(n, "door") or string.find(n, "gate") or string.find(n, "portal") end
local HAIR = 1e-3 -- what was built 0.4 deep is not more than 0.4 deep, whatever its last digit says
local Geometry, rows = require("./geometry"), {}
local function row(p) if rows[p] == nil then rows[p] = Geometry.snapshot(p) or false end return rows[p] end
local function overlap(a, b, least) -- how deep two boxes are in each other, the shortest way out, and whether that is exact; nil when it is not more than least
	if shape[a] == "Block" and shape[b] == "Block" then
		local said, deep, _, x, y, z = Geometry.test(row(a), row(b), least)
		if said == "reject" then return nil end
		if said == "full" then return deep, V3(x, y, z), true end
	end
	local best, way = 1e9, nil -- the boxes round two other shapes, by their six sides: never too small
	local d = a.Position - b.Position
	local ha, hb = a.Size / 2, b.Size / 2
	local A, B = { a.CFrame.RightVector, a.CFrame.UpVector, a.CFrame.LookVector }, { b.CFrame.RightVector, b.CFrame.UpVector, b.CFrame.LookVector }
	for _, axes in { A, B } do for _, x in axes do
		local reach = math.abs(A[1]:Dot(x)) * ha.X + math.abs(A[2]:Dot(x)) * ha.Y + math.abs(A[3]:Dot(x)) * ha.Z
			+ math.abs(B[1]:Dot(x)) * hb.X + math.abs(B[2]:Dot(x)) * hb.Y + math.abs(B[3]:Dot(x)) * hb.Z
		local o = reach - math.abs(d:Dot(x))
		if o < best then best, way = o, if d:Dot(x) < 0 then -x else x end
	end end
	if best <= least then return nil end
	return best, way, false
end
local function wet(name) local n = string.lower(name) for _, w in { "water", "lake", "river", "pond", "ocean", "pool", "sea" } do if string.match(n, `%f[%a]{w}%f[%A]`) or string.match(n, w .. "$") or string.match(name, `^{string.upper(string.sub(w, 1, 1))}{string.sub(w, 2)}%u`) then return true end end return false end
for _, t in things do
	local hosts = {}
	for _, p in t.parts do for _, q in nearTo[p] do
		local o = thingOf[q]
		if o ~= t and not wet(o.name) and not (solidBefore[q] == false and wet(o.inst.Parent.Name)) and (o.vol > t.vol or o.vol == t.vol and o.id > t.id) then
			local deep, way, exact = overlap(p, q, 0.15 + HAIR)
			if deep then
				local h = hosts[o] or { deep = 0, parts = {}, n = 0 }
				hosts[o] = h if not table.find(h.parts, q) then table.insert(h.parts, q) end
				if deep > h.deep then h.deep, h.way, h.pair = deep, way, { p, q, exact } end
			end
		end
	end end
	local total, best = 0, nil
	for _, p in t.parts do total += p.Size.X * p.Size.Y * p.Size.Z end
	for o, h in hosts do
		for _, p in t.parts do
			local F, n = fill(p), 0
			for _, at in F do for _, q in h.parts do if within(q, at) then n += 1 break end end end
			if #F > 0 then h.n += n / #F * p.Size.X * p.Size.Y * p.Size.Z end
		end
		h.share, h.o = h.n / total, o
		if h.share > 0.004 and (not best or h.share > best.share or h.share == best.share and (h.deep > best.deep or h.deep == best.deep and o.id < best.o.id)) then best = h end
	end
	t.clash, t.inside = best, if best then best.share else 0
end
for _, t in things do
	local b = t.clash
	local layer = t.size.Y < 3 and math.min(t.size.X, t.size.Z) > 8 or t.size.Magnitude > HOUSE * 1.5 -- ground runs on under what stands on it
	if b and (b.share > 0.03 or b.deep > 0.5 + HAIR and #t.kin >= 4) and not layer and not t.double and not b.o.double then
		local L = others(t, "inside")
		local usual = if #L >= 2 then median(L) else nil
		local kinOf = t.family and t.family == b.o.family
		local flat = math.min(t.size.X, t.size.Y, t.size.Z) < 0.6
		if flat and #t.parts <= 3 and b.share > 0.1 and not usual then -- a flat thing may sink into a wall face on, not edge on
			local function face(p) local s = p.Size return if s.X <= s.Y and s.X <= s.Z then p.CFrame.RightVector elseif s.Y <= s.Z then p.CFrame.UpVector else p.CFrame.LookVector end
			local wall = nil
			for _, q in b.parts do if long(q) > 6 and math.min(q.Size.X, q.Size.Y, q.Size.Z) < 3 then wall = q end end
			if wall and math.abs(face(t.main).Y) < 0.1 and math.abs(face(wall).Y) < 0.1 and math.abs(face(t.main):Dot(face(wall))) < 0.2 then flat = false b.share = math.max(b.share, 0.26) end
		end
		local odd = usual and b.share > usual + 0.12
		local rough = not odd and shape[b.o.main] == "Other" -- an uploaded model is known only by its rough collision shape
		local fits = kinOf and (isDoor(t) or string.find(string.lower(t.name), "window") or string.find(string.lower(t.name), "frame")) -- built into its wall
		local pin = string.match(string.lower(t.name), "axle$") or string.match(string.lower(t.name), "shaft$") or string.match(string.lower(t.name), "hinge$") -- made to sit in something
		local text = `{math.round(b.share * 100)}% of it is inside {b.o.name}, {n1(b.deep)} studs deep`
		if fits or usual and not odd then -- all of its kind are like this: built so
		elseif b.share > 0.97 and not kinOf then report("HIDDEN", not rough, t, `completely inside {b.o.name}: nobody can see it`, { into = b.o.name, measured = evidence(b), other = b.o })
		elseif b.share > 0.97 then report("HIDDEN", false, t, `completely inside {b.o.name}`, { into = b.o.name, measured = evidence(b), other = b.o })
		elseif not kinOf and not flat and (b.share > 0.25 or odd) and b.deep > 0.4 + HAIR then
			report("CLASH", not rough and not endOfStair(t) and not pin, t, text .. (if usual then `; others of its kind {math.round(usual * 100)}%` else ""), { into = b.o.name, measured = evidence(b), out = where(b.way * b.deep), way = b.way * b.deep, other = b.o })
		elseif b.share > 0.25 or odd or usual and #L >= 3 and usual < 0.01 and b.deep > 0.3 + HAIR then report("CLASH", false, t, text, { into = b.o.name, measured = evidence(b), out = where(b.way * b.deep), way = b.way * b.deep, other = b.o }) end
	end
end

----- a thin wall or panel that goes right through a thing
local function through(t)
	if math.max(t.size.X, t.size.Y, t.size.Z) > SMALL or #t.parts < 2 then return nil end
	for _, p in t.parts do for _, q in nearTo[p] do
		local o = thingOf[q]
		if o ~= t and shape[q] == "Block" and o.family ~= t.inst then
			local s = q.Size
			local thin = math.min(s.X, s.Y, s.Z)
			local axis = if thin == s.X then V3(1, 0, 0) elseif thin == s.Z then V3(0, 0, 1) else nil
			if axis and thin < 1.6 and s.Magnitude > 5 and math.abs(q.CFrame.UpVector.Y) > 0.95 then
				local n, lo, hi, lowest = q.CFrame:VectorToWorldSpace(axis), 1e9, -1e9, false
				for _, at in skin(p) do local d = (at - q.Position):Dot(n) lo, hi = math.min(lo, d), math.max(hi, d) end
				if lo < -thin / 2 - 0.35 and hi > thin / 2 + 0.35 then
					local inside, F = 0, fill(p)
					for _, at in F do if within(q, at) then inside += 1 end end
					if inside / math.max(1, #F) > 0.04 or thin < 0.5 and overlap(p, q, thin * 0.9 + HAIR) and within(q, q.CFrame * (q.CFrame:PointToObjectSpace(p.Position) * (V3(1, 1, 1) - axis))) then return o end
				end
			end
		end
	end end
	return nil
end
local function speared(t) -- a post or pole runs through it and comes out on both sides
	if t.size.Magnitude < 4 or math.max(t.size.X, t.size.Y, t.size.Z) > SMALL * 1.5 or #t.parts < 2 then return nil end
	for _, p in t.parts do for _, q in nearTo[p] do
		local o, s = thingOf[q], q.Size
		local L = long(q)
		if o ~= t and o.family ~= t.inst and s.X + s.Y + s.Z - L < 4 and L > 4 and (shape[q] == "Block" or shape[q] == "Cylinder") then
			local axis = q.CFrame:VectorToWorldSpace(if L == s.X then V3(1, 0, 0) elseif L == s.Y then V3(0, 1, 0) else V3(0, 0, 1))
			local first, last = nil, nil
			for i = -40, 40 do
				local at = q.Position + axis * L / 2 * i / 40
				for _, m in t.parts do if within(m, at) then first = first or i last = i break end end
			end
			if first and first > -38 and last < 38 then return o end
		end
	end end
	return nil
end
for _, t in things do t.through = through(t) or speared(t) or false end
for _, t in things do
	if t.through and not t.told and not isDoor(t) and t.stands then
		local L, same = peers(t), 0
		for _, k in L do if k.through then same += 1 end end
		if same * 2 <= #L then report("CLASH", #L >= 3 and same == 0, t, `{t.through.name} goes right through it`, { into = t.through.name, other = t.through }) end
	end
end

----- turned the wrong way
for _, t in things do -- which side is against a wall: its heavy side or its light side?
	if #t.parts >= 3 and math.max(t.size.X, t.size.Z) < SMALL and #t.kin >= 3 then
		local c, off = t.main.CFrame, t.mass - t.mid
		local best = nil
		for _, a in { c.RightVector, c.LookVector, c.UpVector } do
			if math.abs(a.Y) < 0.1 then for _, d in { a, -a } do
				local half = math.abs(d.X) * t.size.X / 2 + math.abs(d.Z) * t.size.Z / 2
				local hit = workspace:Raycast(t.mid, d * (half + 1), notSelf(t))
				local o = hit and thingOf[hit.Instance]
				if hit and hit.Instance.Size.Y > t.size.Y * 0.9 and (not o or o.kin ~= t.kin) then
					local h = off:Dot(d) / half
					if math.abs(h) > 0.04 and (not best or math.abs(h) > math.abs(best)) then best = h end
				end
			end end
		end
		t.back = best
	end
end
for _, t in things do
	if t.back then
		local L = others(t, "back")
		local same = 0
		for _, h in L do if h * t.back > 0 then same += 1 end end
		if #L >= 2 and same == 0 then report("TURNED", #L >= 4, t, `it stands with its front to the wall, the other {#L} of its kind with their back`) end
	end
end
local slopes = {}
for _, p in parts do
	local c, s, n = p.CFrame, p.Size, nil
	if shape[p] == "Wedge" then n = c:VectorToWorldSpace(V3(0, s.Z, -s.Y).Unit)
	elseif shape[p] == "Block" then
		local thin = math.min(s.X, s.Y, s.Z)
		n = if thin == s.Y then c.UpVector elseif thin == s.X then c.RightVector else c.LookVector
	end
	if n and n.Y < 0 then n = -n end
	if n and n.Y > 0.3 and n.Y < 0.985 and s.Magnitude > 3 then
		local lo, hi = box(p)
		table.insert(slopes, { p = p, t = thingOf[p], n = n, down = (n * V3(1, 0, 1)).Unit, lo = lo, hi = hi })
	end
end
for i, a in slopes do
	local ext = math.abs(a.down.X) * (a.hi.X - a.lo.X) + math.abs(a.down.Z) * (a.hi.Z - a.lo.Z)
	for j = i + 1, #slopes do -- two halves of a roof that fall the same way
		local b = slopes[j]
		if a.down:Dot(b.down) > 0.98 and math.abs(a.n.Y - b.n.Y) < 0.02 and (a.p.Size - b.p.Size).Magnitude < 0.1 and math.abs(a.p.Position.Y - b.p.Position.Y) < 0.3 then
			local d = b.p.Position - a.p.Position
			local along = math.abs(d:Dot(a.down))
			if along > ext * 0.75 and along < ext * 1.15 and (d - a.down * d:Dot(a.down)).Magnitude < 0.5 then
				report("TURNED", false, b.t, `two equal slopes side by side ({a.p.Name} and {b.p.Name}) fall the same way, like a saw tooth; one half of a roof is probably turned round`, { part = b.p })
				break
			end
		end
	end
	local t = a.t
	local rise = a.hi.Y - a.lo.Y
	local s = a.p.Size
	if a.n.Y > 0.6 and rise > 0.7 and s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z) > 1.5 and #t.parts <= 4 and not t.told then -- a ramp whose high end is at the low floor
		local rp = notSelf(t)
		local function floorAt(side) local hit = workspace:Raycast(V3(a.p.Position.X, a.hi.Y + 1.5, a.p.Position.Z) + a.down * side * (ext / 2 + 0.8), -up * 60, rp) return hit and hit.Position.Y or -1e9 end
		local below, above = floorAt(1), floorAt(-1)
		if math.abs(below - a.hi.Y) < 0.6 and above < a.hi.Y - 0.7 then
			report("TURNED", true, t, `this ramp is the wrong way round: its low end is at the high floor and its high end ends in a step of {n1(math.min(99, a.hi.Y - above))} studs`)
		end
	end
end

----- a row of numbered platforms: can a player jump from each to the next? (a jump is 7.2 studs high and about 9 far)
do
	local rows = {}
	for _, t in things do
		local n = tonumber(string.match(t.name, "(%d+)$"))
		if n and #t.kin >= 4 and t.size.Y < 6 and not rows[t.kin] then rows[t.kin] = true end
	end
	for row in rows do
		local L, last = {}, nil
		for _, t in row do local n = tonumber(string.match(t.name, "(%d+)$")) if n then table.insert(L, { n = n, t = t }) end end
		table.sort(L, function(a, b) return if a.n ~= b.n then a.n < b.n else a.t.id < b.t.id end)
		local steps, bad = 0, {}
		for i = 2, #L do
			local a, b = L[i - 1].t, L[i].t
			local gx = math.max(0, a.lo.X - b.hi.X, b.lo.X - a.hi.X)
			local gz = math.max(0, a.lo.Z - b.hi.Z, b.lo.Z - a.hi.Z)
			local rise, far = b.hi.Y - a.hi.Y, math.sqrt(gx * gx + gz * gz)
			if math.abs(rise) > 1 and rise < 7.2 and far < 12 or far > 1 and far < 12 and rise < 7.2 then steps += 1
			elseif rise >= 7.2 or far >= 12 then table.insert(bad, { b, rise, far }) end
		end
		if steps >= 2 and #bad <= steps / 2 then
			for _, x in bad do if not x[1].told then report("JUMP", false, x[1], if x[2] >= 7.2 then `{n1(x[2])} studs higher than the one before: a player jumps 7.2 high` else `{n1(x[3])} studs away from the one before, the others are closer`) end end
		end
	end
end

----- faces that flicker, pictures turned to the wall, parts that fall
local AX = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local flicker = {}
local function covered(at, a, b)
	for _, q in nearTo[a] do if q ~= b and within(q, at) then return true end end
	for _, q in nearTo[b] do if q ~= a and within(q, at) then return true end end
	return false
end
for _, a in parts do
	if shape[a] == "Block" then
		for _, b in nearTo[a] do
			if shape[b] == "Block" and (a.Size.Magnitude < b.Size.Magnitude or a.Size.Magnitude == b.Size.Magnitude and order[a] < order[b]) and (a.Color ~= b.Color or a.Material ~= b.Material) and a.Transparency < 0.5 and b.Transparency < 0.5 then
				local ca, cb, ha, hb = a.CFrame, b.CFrame, a.Size / 2, b.Size / 2
				for i = 1, 3 do for s = -1, 1, 2 do
					local n = ca:VectorToWorldSpace(AX[i]) * s
					local m = cb:VectorToObjectSpace(n)
					local big = math.max(math.abs(m.X), math.abs(m.Y), math.abs(m.Z))
					if big > 0.9999 and n.Y > -0.9 then
						local faceA = (a.Position + n * ha:Dot(AX[i])):Dot(n)
						local faceB = (b.Position + n * (math.abs(m.X) * hb.X + math.abs(m.Y) * hb.Y + math.abs(m.Z) * hb.Z)):Dot(n)
						if math.abs(faceA - faceB) < 0.012 then
							local u, v = AX[i % 3 + 1], AX[(i + 1) % 3 + 1]
							local hu, hv, hits, open = ha:Dot(u), ha:Dot(v), 0, nil
							for x = -7, 7, 2 do for y = -7, 7, 2 do
								local at = ca * (AX[i] * s * (ha:Dot(AX[i]) - 0.02) + u * hu * x / 8 + v * hv * y / 8)
								if within(b, at) then hits += 1 if not open and not covered(at + n * 0.1, a, b) then open = at end end
							end end
							local size = hits / 64 * hu * hv * 4
							if open and size > 1.5 then table.insert(flicker, { a, b, size, open, n }) end
						end
					end
				end end
			end
		end
	end
end
local toldPair = {}
table.sort(flicker, function(x, y) return if x[3] ~= y[3] then x[3] > y[3] elseif x[1] ~= y[1] then order[x[1]] < order[y[1]] else order[x[2]] < order[y[2]] end)
for _, f in flicker do
	local a, b = f[1], f[2]
	local key = base(a.Name) .. "|" .. base(b.Name)
	toldPair[key] = toldPair[key] or { n = 0 }
	local k = toldPair[key]
	k.n += 1
	if k.n == 1 then
		local t = thingOf[if a.Size.Magnitude < b.Size.Magnitude then a else b]
		report("FLICKER", true, t, `{a.Name} and {b.Name} have a side in exactly the same place ({n1(f[3])} square studs): the two colours will flicker`, { made = blame(a), made2 = blame(b) })
		k.f = found[#found] k.f.at = where(f[4])
		k.back = behind[k.f] k.back.who, k.back.comp, k.back.shift = a.Name, {}, f[5] * 0.1
	end
	if k.back.shift and k.back.shift:Dot(f[5]) > 0.09 then table.insert(k.back.comp, a) else k.back.comp, k.back.shift = nil, nil end -- one move only helps when all of them face the same way
end
for _, k in toldPair do if k.n > 1 then k.f.text ..= `; {k.n - 1} more places like this` end end
for _, d in workspace:GetDescendants() do
	local p, face = d.Parent, nil
	if d:IsA("SurfaceGui") then p, face = d.Adornee or d.Parent, d.Face elseif d:IsA("Decal") then face = d.Face end
	if face and p and near[p] and shape[p] == "Block" then
		local n = Vector3.FromNormalId(face)
		local w = p.CFrame:VectorToWorldSpace(n)
		local rp = RaycastParams.new() rp.FilterDescendantsInstances = { p }
		local shut, wall = 0, nil
		for a = -1, 1 do for b = -1, 1 do -- nine places on it; a pole in front of the middle does not hide it
			local side = if n.X ~= 0 then V3(0, a, b) elseif n.Y ~= 0 then V3(a, 0, b) else V3(a, b, 0)
			local at = p.CFrame * ((n * 0.5 + side * 0.35) * p.Size)
			local hit = workspace:Raycast(at, w * 0.5, rp)
			local by = hit and hit.Instance
			for _, q in nearTo[p] do if within(q, at + w * 0.05) then by = q end end
			if by then shut += 1 wall = by end
		end end
		if shut >= 6 and thingOf[p] then report("UNREADABLE", true, thingOf[p], `its {if d:IsA("SurfaceGui") then "text" else "picture"} ({d.Name}, {face.Name} side) is pressed against {wall.Name}`) end
	end
end
for _, f in fell do
	table.insert(found, { kind = "FALLS", sure = true, name = f[1].Name, path = f[1]:GetFullName(), at = where(f[2]), size = where(f[1].Size), text = "not anchored: it falls as soon as the game starts", key = `FALLS {order[f[1]] or 0} 0`, id = thingOf[f[1]] and thingOf[f[1]].id })
end

----- walk the map as a player does, with and without the small things: what opens up only without them is blocked
local CELL, stand
for p, solid in solidBefore do if p.Parent then p.CanCollide = solid p.CanQuery = solid or near[p] ~= nil end end
local props, doors, owner = {}, {}, {}
for _, t in things do
	local small = math.max(t.size.X, t.size.Z) < 14 and t.size.Y < 14 and not t.floats
	for _, p in t.parts do
		if isDoor(t) or string.find(string.lower(p.Name), "door") then table.insert(doors, p) elseif small and t.main.Size.Y < 12 then table.insert(props, p) owner[p] = t end
	end
end
local starts = {}
for _, d in workspace:GetDescendants() do if d:IsA("SpawnLocation") then table.insert(starts, d.Position + up * (d.Size.Y / 2)) end end
if #starts == 0 and biggest then
	local wide = biggest[1] for _, p in biggest do local a, b = box(wide) local c, d = box(p) if (d - c).X * (d - c).Z > (b - a).X * (b - a).Z then wide = p end end
	for _, o in { V3(), V3(0.3, 0, 0.3), V3(-0.3, 0, -0.3), V3(0.3, 0, -0.3), V3(-0.3, 0, 0.3) } do table.insert(starts, wide.Position + o * wide.Size + up * 50) end
end
if hasTerrain and #starts == 0 then for _, t in things do if #starts < 20 then table.insert(starts, t.mid + V3(t.size.X, 30, 0)) end end end
local mapLo, mapHi = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9
for _, t in things do if t.size.Magnitude < 300 then mapLo, mapHi = mapLo:Min(t.lo), mapHi:Max(t.hi) end end
local LIMIT = 40000
CELL = math.max(1.5, math.sqrt((mapHi.X - mapLo.X + 24) * (mapHi.Z - mapLo.Z + 24) / LIMIT)) -- big maps get bigger steps
local WAYS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function squeeze(t, group) -- the steps above are coarse: look again closely whether a player fits past t
	local fine, lo, hi, op, rp = 0.5, t.lo - V3(6, 0, 6), t.hi + V3(6, 0, 6), OverlapParams.new(), RaycastParams.new()
	op.FilterDescendantsInstances, rp.FilterDescendantsInstances = doors, doors
	op.RespectCanCollide, rp.RespectCanCollide, rp.IgnoreWater = true, true, true
	local goal, been, list = {}, {}, {}
	for _, g in group do goal[`{math.round(g[1] * CELL / 2)},{math.round(g[2] * CELL / 2)}`] = g[3] end
	for _, at in stand do
		if at.X > lo.X and at.X < hi.X and at.Z > lo.Z and at.Z < hi.Z and at.Y < t.hi.Y + 1 and at.Y > t.lo.Y - 3 then table.insert(list, { math.round(at.X / fine), math.round(at.Z / fine), at.Y }) end
	end
	local i = 1
	while list[i] and i < 6000 do
		local c = list[i]
		for _, d in WAYS do
			local x, z = c[1] + d[1], c[2] + d[2]
			local at = V3(x * fine, c[3] + 2.3, z * fine)
			if not been[`{x},{z}`] and at.X > lo.X and at.X < hi.X and at.Z > lo.Z and at.Z < hi.Z then
				been[`{x},{z}`] = true
				local hit = workspace:Raycast(at, -up * 6, rp)
				if hit and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + up * 3.1), V3(1.5, 3, 1.5), op) == 0 then
					local y = goal[`{math.round(at.X / 2)},{math.round(at.Z / 2)}`]
					if y and math.abs(y - hit.Position.Y) < 2.5 then return hit.Position end
					table.insert(list, { x, z, hit.Position.Y })
				end
			end
		end
		i += 1
	end
	return nil
end
local function nearby(skip) -- the engine compares every hit with the whole list of what to skip; this gives the part of the list that lies near a place
	if #skip <= 32 then return function() return skip end end
	local bins, NONE = {}, {}
	local function add(p)
		local lo, hi = box(p)
		for i = (lo.X - 1) // 16, (hi.X + 1) // 16 do
			bins[i] = bins[i] or {}
			for j = (lo.Z - 1) // 16, (hi.Z + 1) // 16 do bins[i][j] = bins[i][j] or {} table.insert(bins[i][j], p) end
		end
	end
	for _, p in skip do add(p) for _, d in p:GetDescendants() do if d:IsA("BasePart") then add(d) end end end
	return function(x, z) local b = bins[x // 16] return b and b[z // 16] or NONE end
end
local function ground(skip) -- what a player meets who steps to (x, z), when these parts are not there. The map stands still, so each question is asked once
	local rp, op = RaycastParams.new(), OverlapParams.new()
	rp.RespectCanCollide, op.RespectCanCollide, rp.IgnoreWater = true, true, true
	local skipAt, now, asked = nearby(skip), nil, {}
	local function skipHere(x, z)
		local L = skipAt(x * CELL, z * CELL)
		if L ~= now then now = L rp.FilterDescendantsInstances, op.FilterDescendantsInstances = L, L end
	end
	local function floor(x, z, from, drop) -- false where there is none to stand on
		local column, k = x * 65536 + z, drop * 1e6 + from
		asked[column] = asked[column] or {}
		if asked[column][k] == nil then
			skipHere(x, z)
			local hit = workspace:Raycast(V3(x * CELL, from, z * CELL), -up * drop, rp)
			asked[column][k] = if hit and hit.Normal.Y >= 0.6 then { at = hit.Position } else false
		end
		return asked[column][k]
	end
	local function blocker(x, z, f) -- the part that leaves no room to stand on this floor
		if f.by == nil then
			skipHere(x, z)
			f.by = false
			for _, q in workspace:GetPartBoundsInBox(CFrame.new(f.at + up * 3.1), V3(1.6, 3, 1.6), op) do
				if shape[q] ~= "Other" and shape[q] ~= "Wedge" and shape[q] ~= "Ball" or within(q, f.at + up * 2) or within(q, f.at + up * 4) then f.by = q break end
			end
		end
		return f.by
	end
	return floor, blocker
end
local cells, way, first = {}, {}, {} -- cells: floors a player can walk to; way: the prop that stands on a floor
local function roam(floor, blocker, limit, known)
	local list, been = {}, {}
	local function try(x, z, from, drop)
		if x * CELL < mapLo.X - 12 or x * CELL > mapHi.X + 12 or z * CELL < mapLo.Z - 12 or z * CELL > mapHi.Z + 12 then return end
		local column = x * 65536 + z
		for _, y in been[column] or {} do if y <= from and y > from - 4.6 then return end end
		local f = floor(x, z, from, drop)
		if not f then return end
		local y = f.at.Y
		been[column] = been[column] or {} table.insert(been[column], y)
		local level = math.floor(y / 3 + 0.5)
		if known then -- only what could not be reached before
			for dy = -1, 1 do local k = cells[`{x},{z},{level + dy}`] if k and math.abs(k.Y - y) < 2.6 then return end end
		end
		local q = blocker(x, z, f)
		if q then
			if owner[q] then table.insert(first, { x, z, y, owner[q] }) way[column] = owner[q] end
			return
		end
		if not known then cells[`{x},{z},{level}`] = f.at end
		table.insert(list, { x, z, y })
	end
	if known then for _, f in table.clone(first) do try(f[1], f[2], f[3] + 1, 4) end
	else for _, s in starts do try(math.round(s.X / CELL), math.round(s.Z / CELL), s.Y + 3, 120) end end
	local i = 1
	while list[i] and i < limit do
		local c = list[i]
		for _, d in WAYS do try(c[1] + d[1], c[2] + d[2], c[3] + 2.3, 12) end
		i += 1
	end
	return list
end
local blocks, narrow = {}, {}
local without = table.clone(doors) table.move(props, 1, #props, #without + 1, without)
local floor, blocker = ground(doors)
local bareFloor, bareBlocker = ground(without)
for _ = 1, 4 do -- again when a narrow gap was found, from behind it
	local more = false
	cells, way, first, blocks = {}, {}, {}, {}
	local walked = roam(floor, blocker, LIMIT)
	stand = cells
	local free = if #walked < LIMIT then roam(bareFloor, bareBlocker, 15000, true) else {}
	local byXZ, done = {}, {}
	for _, c in free do local k = c[1] * 65536 + c[2] byXZ[k] = byXZ[k] or {} table.insert(byXZ[k], c) end
	for _, c in free do
		if not done[c] then
			local group, i, room, by = { c }, 1, 0, {}
			done[c] = true
			while group[i] do
				local g = group[i]
				local who = nil
				for _, q in workspace:GetPartBoundsInBox(CFrame.new(V3(g[1] * CELL, g[3] + 2.6, g[2] * CELL)), V3(1.6, 4.6, 1.6)) do if owner[q] then who = owner[q] end end
				if who then by[who] = (by[who] or 0) + (if way[g[1] * 65536 + g[2]] == who then 1 else 0.1) else room += 1 end
				for _, d in WAYS do
					for _, n in byXZ[(g[1] + d[1]) * 65536 + g[2] + d[2]] or {} do
						if not done[n] and math.abs(n[3] - g[3]) < 2.4 then done[n] = true table.insert(group, n) end
					end
				end
				i += 1
			end
			local worst = nil
			for t, n in by do if not worst or n > by[worst] or n == by[worst] and t.id < worst.id then worst = t end end
			local m2 = room * CELL * CELL
			if worst and m2 > 24 then
				local gap = squeeze(worst, group)
				if gap then more = true table.insert(starts, gap) narrow[worst] = m2 else table.insert(blocks, { worst, m2 }) end
			end
		end
	end
	if not more then break end
end
for _, b in blocks do
	local t, m2 = b[1], b[2]
	narrow[t] = nil
	report("BLOCKED", m2 > 60 and math.max(t.size.X, t.size.Z) < 7, t, `it stands in the way: {math.round(m2)} square studs behind it cannot be reached on foot`)
end
for t, m2 in narrow do if m2 > 60 and math.max(t.size.X, t.size.Z) < 7 then report("BLOCKED", false, t, `it stands in the way: only a narrow gap (about 2 studs) is left to the {math.round(m2)} square studs behind it`) end end

for _, t in things do -- something right in front of a door
	if string.find(string.lower(t.name), "door") and t.size.Y > 4 and math.max(t.size.X, t.size.Z) < 12 and #t.parts < 12 then
		local p, thin = t.main, nil
		thin = if p.Size.X < p.Size.Z then V3(1, 0, 0) else V3(0, 0, 1)
		local n = p.CFrame:VectorToWorldSpace(thin)
		local side = n:Cross(up)
		local wide = math.min(4, math.max(p.Size.X, p.Size.Z)) / 2
		for _, s in { 1, -1 } do
			local count, all = {}, 0
			for a = 1, 3.4, 0.6 do for b = -0.8, 0.8, 0.4 do for h = 1.2, 3, 0.9 do
				all += 1
				local at = V3(t.mid.X, t.lo.Y + h, t.mid.Z) + n * s * a + side * b * wide
				for _, q in workspace:GetPartBoundsInRadius(at, 0.05) do
					if owner[q] and owner[q] ~= t and within(q, at) then count[owner[q]] = (count[owner[q]] or 0) + 1 break end
				end
			end end end
			for o, c in count do if c / all > 0.25 and not o.told then report("BLOCKED", false, o, `it stands right in front of {t.name}`) end end
		end
	end
end

----- how things stand to each other
if not cfg.plain then require("./relations")(things, thingOf, nearTo, box, shape, stand, report, function(p) return p.Size.Y > 5 and long(p) > 5 and thingOf[p] and math.max(thingOf[p].size.X, thingOf[p].size.Z) > 5 end) end

----- does it stand as the builder said it would, before it was built?
if cfg.plan then
	local n = #found
	require("./plan")(game:GetService("HttpService"):JSONDecode(cfg.plan), shape, box, thingOf, report, print)
	local first = table.move(found, n + 1, #found, 1, {})
	found = table.move(found, 1, n, #first + 1, first)
end

if cfg.moves then -- a rehearsal only has to say what is wrong now
	for _, f in found do print("@@B " .. game:GetService("HttpService"):JSONEncode({ key = f.key, kind = f.kind, name = f.name, text = f.text, at = f.at })) end
	return answer()
end

----- where to look from: as few views as show everything well, from places a player can stand
local FOV, WIDE = 60, 1.02 -- up and down in degrees; half the width of the picture, as a tangent
local HIGH = math.tan(math.rad(FOV / 2))
local function code(key) local h = 7 for k = 1, #key do h = (h * 31 + string.byte(key, k)) % 4294967291 end return h end
local function hash(t) -- changes when the thing moves, turns or grows
	local sum = 0
	for _, p in t.parts do -- in any order, so the parts are added up
		local c = p.CFrame
		local key = string.format("%s %s %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f", t.name, p.Name, p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z,
			c.LookVector.X, c.LookVector.Y, c.LookVector.Z, c.UpVector.X, c.UpVector.Y, c.UpVector.Z)
		key = string.gsub(key, "%-0%.0", "0.0")
		for _, d in p:GetDescendants() do if d:IsA("TextLabel") or d:IsA("TextButton") then key ..= d.Text end end
		local h = code(key)
		sum = (sum + h) % 4294967291
	end
	return string.format("%x", sum)
end
local hashes, present = {}, {}
for _, t in things do t.hash = hash(t) present[t.hash] = true table.insert(hashes, `{t.hash}:{math.round(t.mid.X)},{math.round(t.mid.Y)},{math.round(t.mid.Z)},{math.ceil(t.size.X / 2)},{math.ceil(t.size.Y / 2)},{math.ceil(t.size.Z / 2)}:{string.format("%x", code(t.inst:GetFullName()))}`) end
local function choose(old, reach) -- what an AI must see (again): what is new or changed, and what stands near it or near the place it left
	local pick = {}
	if not old then for _, t in things do pick[t] = true end return pick end
	local then_, spots = {}, {}
	for _, l in old do
		local h, x, y, z, a, b, c = string.match(l, "^(%x+):(.-),(.-),(.-),(.-),(.-),(%d+)")
		then_[h] = true
		if not present[h] then table.insert(spots, { V3(tonumber(x), tonumber(y), tonumber(z)), V3(tonumber(a), tonumber(b), tonumber(c)) }) end
	end
	for _, t in things do if not then_[t.hash] then pick[t] = true table.insert(spots, { t.mid, t.size / 2 }) end end
	for _, s in spots do
		local L = {}
		for _, t in things do
			local d = V3(math.max(0, math.abs(t.mid.X - s[1].X) - t.size.X / 2 - s[2].X), math.max(0, math.abs(t.mid.Y - s[1].Y) - t.size.Y / 2 - s[2].Y), math.max(0, math.abs(t.mid.Z - s[1].Z) - t.size.Z / 2 - s[2].Z)).Magnitude
			if d <= reach then table.insert(L, { t, d }) end
		end
		table.sort(L, function(x, y) return if x[2] ~= y[2] then x[2] < y[2] else x[1].id < y[1].id end)
		for k = 1, math.min(#L, 30) do pick[L[k][1]] = true end
	end
	return pick
end
local function some(pick) local L = {} for _, t in things do if pick[t] and t.size.Magnitude > 0.7 and math.max(t.size.X, t.size.Z) < 60 then table.insert(L, t) end end return L end
local about = {} for t in choose(cfg.looked, 8) do table.insert(about, t.id) end table.sort(about) -- what a picture may be about this time
for i = 1, #about, 5000 do print("@@Q " .. table.concat(about, " ", i, math.min(#about, i + 4999))) end
local want, toread = some(choose(cfg.looked, 2)), cfg.read and some(choose(cfg.wasread, 8)) or {}
local shoot = cfg.pictures > 0 and #want > 0 -- without pictures nobody needs a place to look from
if shoot then
	for _, t in things do
		local pts = { t.mid }
		for k = 1, 8 do local L = skin(t.parts[(k * 7) % #t.parts + 1]) table.insert(pts, L[(k * 11) % #L + 1]) end
		t.pts = pts
	end
end
local function clear(eye, t, rp, least) -- share of the thing that can be seen from here; 0 as soon as it cannot be the least share asked for
	local n, need = 0, (least or 0) * #t.pts
	for i, at in t.pts do
		if n + #t.pts - i + 1 < need then return 0 end
		local hit = workspace:Raycast(eye, (at - eye) * 1.02, rp)
		if not hit or thingOf[hit.Instance] == t or (hit.Position - at).Magnitude < 0.4 then n += 1 end
	end
	return n / #t.pts
end
local function frame(from, at) -- place in the picture, 0 to 1 across and down
	local q = from:PointToObjectSpace(at)
	if q.Z > -0.5 then return nil end
	local x, y = q.X / -q.Z / WIDE, q.Y / -q.Z / HIGH
	return if math.abs(x) < 0.94 and math.abs(y) < 0.94 then { x = (x + 1) / 2, y = (1 - y) / 2 } else nil
end
local seeAll = RaycastParams.new() seeAll.FilterDescendantsInstances = { probe }
for p in solidBefore do if p.Parent and not near[p] then p.CanCollide = false p.CanQuery = false end end
local eyes, step = {}, 4
if shoot then repeat
	eyes = {}
	for key, at in stand do local x, z = string.match(key, "^(%-?%d+),(%-?%d+)") if tonumber(x) % step == 0 and tonumber(z) % step == 0 then table.insert(eyes, at + up * 4.7) end end
	step += 2
until #eyes < 700 end
table.sort(eyes, function(a, b) return if a.X ~= b.X then a.X < b.X elseif a.Z ~= b.Z then a.Z < b.Z else a.Y < b.Y end)
local function reach(t) return math.clamp(t.size.Magnitude * 4, 12, 70) end
local cellsOf = {}
for _, t in want do local k = `{t.mid.X // 60},{t.mid.Z // 60}` cellsOf[k] = cellsOf[k] or {} table.insert(cellsOf[k], t) end
local cand = {}
for _, eye in eyes do
	local sees, stuck = {}, false
	for _, q in workspace:GetPartBoundsInRadius(eye, 0.6) do if near[q] and (shape[q] ~= "Other" or within(q, eye)) then stuck = true end end
	if not stuck then for dx = -1, 1 do for dz = -1, 1 do for _, t in cellsOf[`{eye.X // 60 + dx},{eye.Z // 60 + dz}`] or {} do
		local d = (t.mid - eye).Magnitude
		if d < reach(t) and d > t.size.Magnitude * 0.55 then
			local c = clear(eye, t, seeAll, 0.5)
			if c >= 0.5 then table.insert(sees, { t, c * c * math.min(1, t.size.Magnitude / d / 0.5) }) end
		end
	end end end end
	for _, target in sees do
		local v = { eye = eye, look = V3(target[1].mid.X, target[1].mid.Y * 0.7 + (eye.Y - 1) * 0.3, target[1].mid.Z), shows = {}, list = {} }
		local from = CFrame.lookAt(eye, v.look)
		for _, e in sees do
			local at = frame(from, e[1].mid)
			if at then
				local edge = math.max(math.abs(at.x - 0.5), math.abs(at.y - 0.5)) * 2
				local q = e[2] * (1 - 0.8 * edge ^ 3)
				if q > 0.12 then v.shows[e[1]] = math.min(q, 0.8) table.insert(v.list, e[1]) end
			end
		end
		if next(v.shows) then table.insert(cand, v) end
	end
end
local weight = {}
for _, t in want do weight[t] = if long(t.main) > 12 then 0.3 else 1 end -- props first, walls come along
local best, views = {}, {} -- best: how well each thing is shown so far
while #views < cfg.pictures do
	local top, gain = nil, 0.25
	for _, v in cand do
		if v.gain and v.gain <= gain then continue end -- what a view adds only gets less with each picture
		local g = 0
		for _, t in v.list do g += math.max(0, v.shows[t] - (best[t] or 0)) * weight[t] end
		v.gain = g
		if g > gain then top, gain = v, g end
	end
	if not top then break end
	for t, q in top.shows do best[t] = math.max(best[t] or 0, q) end
	table.insert(views, top)
end
local function closeup(t) -- the best free spot round a thing that cannot be seen on foot
	local top, most = nil, 0.2
	for _, far in { 1.5, 1, 2.2 } do for _, high in { 0.35, 0.9, 0 } do for k = 0, 7 do
		local dir = V3(math.cos(k * math.pi / 4), high, math.sin(k * math.pi / 4)).Unit
		local eye = t.mid + dir * math.max(5, t.size.Magnitude * far)
		local c = clear(eye, t, seeAll)
		local inside = #workspace:GetPartBoundsInRadius(eye, 0.4) > 0
		if c > most + 0.05 and not inside then top, most = { eye = eye, look = t.mid, shows = { [t] = 1 } }, c end
	end end end
	return top
end
table.sort(want, function(a, b) return if weight[a] ~= weight[b] then weight[a] > weight[b] else a.id < b.id end)
for _, t in want do
	if not best[t] and #views < cfg.pictures then
		local v = closeup(t)
		if v then
			local from = CFrame.lookAt(v.eye, v.look)
			for _, o in want do if o ~= t and (o.mid - v.eye).Magnitude < reach(o) and frame(from, o.mid) and clear(v.eye, o, seeAll, 0.5) >= 0.5 then v.shows[o] = 0.5 best[o] = math.max(best[o] or 0, 0.5) end end
			table.insert(views, v) best[t] = 1
		end
	end
end
local unseen = {}
for _, t in want do if not best[t] then table.insert(unseen, t.name) end end

----- answer
local http = game:GetService("HttpService")
for _, e in errors do unknown += 1 if unknown <= 5 then print("@@E " .. http:JSONEncode({ string.sub(e, 1, 300) })) end end
local boxes, meshes = 0, 0
for _, p in parts do if p:IsA("MeshPart") then meshes += 1 end end
print("@@S " .. http:JSONEncode({ parts = #parts, things = #things, found = #found, errors = #errors, terrain = hasTerrain, meshes = meshes, comps = #comps, wanted = #want, unseen = #unseen, stand = (function() local n = 0 for _ in stand do n += 1 end return n end)() }))
local line = {}
for _, h in hashes do table.insert(line, h) if #line == 500 then print("@@H " .. table.concat(line, " ")) line = {} end end
print("@@H " .. table.concat(line, " "))
local listed = {}
if #views > 0 and #views < cfg.pictures + 1 then -- and one from above, north up, to see what lies where
	local xs, zs = {}, {}
	for _, t in things do if t.size.Magnitude < 80 then table.insert(xs, t.mid.X) table.insert(zs, t.mid.Z) end end
	table.sort(xs) table.sort(zs)
	local a, b = 1 + #xs // 40, #xs - #xs // 40
	local mid = V3((xs[a] + xs[b]) / 2, 0, (zs[a] + zs[b]) / 2)
	local high = math.max((xs[b] - xs[a] + 20) / 2 / WIDE, (zs[b] - zs[a] + 20) / 2 / HIGH)
	local top = { eye = mid + V3(0, high + 10, high * 0.01), look = mid, shows = {} }
	local big = {}
	for _, t in things do local w = math.max(t.size.X, t.size.Z) if w > high * 0.03 and w < high and #t.kin < 12 then table.insert(big, t) end end
	table.sort(big, function(p, q) return p.size.Magnitude > q.size.Magnitude end)
	for i = 1, math.min(45, #big) do top.shows[big[i]] = 1 end
	table.insert(views, 1, top)
end
for i, v in views do
	local shows, from = {}, CFrame.lookAt(v.eye, v.look)
	for t in v.shows do
		local at = frame(from, t.mid)
		if at then table.insert(shows, { t.id, math.round(at.x * 100), math.round(at.y * 100) }) listed[t] = true end
	end
	table.sort(shows, function(a, b) return if a[2] ~= b[2] then a[2] < b[2] else a[1] < b[1] end)
	print("@@V " .. http:JSONEncode({ n = i, eye = { v.eye.X, v.eye.Y, v.eye.Z }, look = { v.look.X, v.look.Y, v.look.Z }, shows = shows }))
end
for _, t in things do if listed[t] then print("@@T " .. http:JSONEncode({ t.id, t.name, where(t.mid), where(t.size), t.inst:GetFullName(), t.hash })) end end

local told, samples = {}, require("./samples")
for _, p in parts do -- the biggest of each uploaded model, and which way round Roblox turned it when it was uploaded
	if p:IsA("MeshPart") and (not told[p.Name] or p.Size.Magnitude > told[p.Name].Size.Magnitude) then told[p.Name] = p end
end
for name, p in told do
	local plain, turned = 0, 0
	for _, v in samples[name] or {} do -- places on the model, -1 to 1 across its box
		local q = V3(v[1], v[2], v[3]) * p.Size * 0.46
		if within(p, p.CFrame * q) then plain += 1 end
		if within(p, p.CFrame * V3(-q.X, q.Y, -q.Z)) then turned += 1 end
	end
	print("@@M " .. http:JSONEncode({ name, { p.Size.X, p.Size.Y, p.Size.Z }, where(p.Position), turned > plain }))
end
for _, p in parts do
	local num = p:IsA("MeshPart") and string.match(p.TextureID, "%d+")
	if num and told[p.Name] == p then print("@@I " .. http:JSONEncode({ p.Name, num })) end
end
local texts = 0
for _, d in workspace:GetDescendants() do -- what signs say, where they are and which way they face
	if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.Visible and texts < 80 then
		local g = d:FindFirstAncestorWhichIsA("SurfaceGui") or d:FindFirstAncestorWhichIsA("BillboardGui")
		local p = g and (g.Adornee or g.Parent)
		if p and thingOf[p] then
			texts += 1
			local n = if g:IsA("SurfaceGui") then p.CFrame:VectorToWorldSpace(Vector3.fromNormalId(g.Face)) else V3()
			print("@@W " .. http:JSONEncode({ thingOf[p].id, p.Name, string.sub(d.Text, 1, 60), where(p.Position), where(n) }))
		end
	end
end
local alike = {}
for _, f in found do if f.kind == "CLASH" and f.sure then local k = base(f.name) .. ">" .. string.gsub(f.into or "", "[%d_%s].*$", "") alike[k] = alike[k] or {} table.insert(alike[k], f) end end
for _, L in alike do if #L >= 3 then for _, f in L do f.sure = false f.text ..= `; {#L} of this kind are like that, so perhaps on purpose` end end end

local paths, count, walked = {}, {}, {} -- how many of each thing that is (or was) wrong stand on the map: what was deleted is not repaired
for _, f in found do f.pair = f.pair or string.find(f.text, "of its kind") ~= nil or nil paths[f.path] = true end
for _, w in http:JSONDecode(cfg.was or "[]") do paths[w] = true end
for _, p in parts do
	local at = p
	while at and at ~= workspace and not walked[at] do
		walked[at] = true
		local w = at:GetFullName() if paths[w] then count[w] = (count[w] or 0) + 1 end
		at = at.Parent
	end
end
for w, c in count do print("@@K " .. http:JSONEncode({ w, c })) end

local rank, kinds, key = {}, 0, {} -- kind by kind, and in the order of the things
for _, f in found do
	if not rank[f.kind] then kinds += 1 rank[f.kind] = kinds end
	key[f] = string.format("%03d %06d %s %s %s %s", rank[f.kind], f.id or 0, f.name, f.path, table.concat(f.at, " "), f.text)
end
table.sort(found, function(a, b) return key[a] < key[b] end)
local all = {} for i, f in found do all[i] = f.key end print("@@B " .. http:JSONEncode(all)) -- the list below leaves out some
require("./repair")(found, behind, thingOf, touching, nearTo, order, box, print)
local told, last, n = {}, {}, 0 -- a fence of 100 posts must not hide the rest
for _, sure in { true, false } do for _, f in found do
	if f.sure ~= sure then continue end
	local k = `{f.kind} {base(f.name)} {sure}`
	told[k] = (told[k] or 0) + 1
	if told[k] <= 8 and n < 120 then n += 1 f.same = k last[k] = f end
end end
local cut, order = {}, {} -- what is left out of the list is still wrong, so it must not look repaired
for _, f in found do if not f.same then
	local k = http:JSONEncode({ f.kind, f.path, f.name, f.rule or false, f.pair or false })
	if not cut[k] then table.insert(order, k) end
	cut[k] = (cut[k] or 0) + 1
end end
for i, k in order do if i <= 300 then print(`@@C [{k},{cut[k]}]`) elseif i == 301 then print("@@C []") end end
for k, f in last do if told[k] > 8 then f.text ..= ` (and {told[k] - 8} more of its kind)` end end
for _, sure in { true, false } do for _, f in found do if f.same and f.sure == sure then f.same = nil print("@@F " .. http:JSONEncode(f)) end end end
if cfg.read then require("./read")(toread, things, thingOf, touching, box, shape, print) end
if #things <= 5000 then require("./read")(some(choose(nil)), things, thingOf, touching, box, shape, function(l) if string.sub(l, 1, 4) == "@@L " then print("@@A " .. string.sub(l, 5)) end end) end -- for the memory: all of them
return answer()
