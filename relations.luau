-- How things stand to each other: fronts, ways, rows, what fits on what, and what belongs together.
-- Everything here is a hint (LOOK): it says what was measured, the builder knows what was meant.
return function(things, thingOf, near, box, shape, stand, report, wallLike)
	local V3, up, FLAT = Vector3.new, Vector3.yAxis, Vector3.new(1, 0, 1)
	local function n1(x) return string.format("%.1f", x) end
	local function mid(L) local s = table.clone(L) table.sort(s) return s[math.ceil(#s / 2)] end
	local split = {}
	local function words(name) -- "BusStop_2" is bus and stop
		if not split[name] then
			local s = {}
			for w in string.gmatch(string.gsub(string.gsub(name, "(%l)(%u)", "%1 %2"), "(%u)(%u%l)", "%1 %2"), "%a+") do
				w = string.lower(w)
				s[w] = true
				if #w > 3 and string.sub(w, -1) == "s" and string.sub(w, -2) ~= "ss" then s[string.sub(w, 1, -2)] = true end
			end
			split[name] = s
		end
		return split[name]
	end
	local function set(list) local s = {} for w in string.gmatch(list, "%a+") do s[w] = true end return s end
	local function is(name, group) for w in words(name) do if group[w] then return w end end return nil end
	local last = {} local function lastWord(name) -- a "BedLamp" is a lamp, not a bed
		if not last[name] then local l = "" for w in string.gmatch(string.gsub(name, "(%l)(%u)", "%1 %2"), "%a+") do l = string.lower(w) end last[name] = l end
		return last[name]
	end
	local function kindOf(t, group) local w = lastWord(t.name) return group[w] or #w > 3 and group[string.gsub(w, "s$", "")] end
	local told = {}
	local function look(what, t, text, part)
		local key = what .. t.id
		if told[key] then return end
		told[key] = true
		report(what, false, t, text, { part = part, pair = true }) -- pair: it was compared with other things
	end
	local function air(a, b, axes) -- studs between two boxes
		local d = V3(math.max(0, a.lo.X - b.hi.X, b.lo.X - a.hi.X), math.max(0, a.lo.Y - b.hi.Y, b.lo.Y - a.hi.Y), math.max(0, a.lo.Z - b.hi.Z, b.lo.Z - a.hi.Z))
		return (d * (axes or V3(1, 1, 1))).Magnitude
	end
	local bucket, CELL = {}, 16 -- things by place, so that big maps stay fast
	for _, t in things do
		if math.max(t.size.X, t.size.Z) < 80 then
			for x = math.floor(t.lo.X / CELL), math.floor(t.hi.X / CELL) do for z = math.floor(t.lo.Z / CELL), math.floor(t.hi.Z / CELL) do
				local k = x * 65536 + z
				bucket[k] = bucket[k] or {} table.insert(bucket[k], t)
			end end
		end
	end
	local function around(at, r) -- things whose box comes within r studs of a place
		local L, been = {}, {}
		for x = math.floor((at.X - r) / CELL), math.floor((at.X + r) / CELL) do for z = math.floor((at.Z - r) / CELL), math.floor((at.Z + r) / CELL) do
			for _, t in bucket[x * 65536 + z] or {} do
				if not been[t] then
					been[t] = true
					if math.max(t.lo.X - at.X, at.X - t.hi.X, t.lo.Z - at.Z, at.Z - t.hi.Z) <= r then table.insert(L, t) end
				end
			end
		end end
		return L
	end
	local function family(t) return t.family or t.inst.Parent end

	----- fronts
	local FRONT = set("screen display drawer drawers keys keyboard counter dial oven firedoor faucet door doors monitor books book shelf shelves mouth opening nozzle windshield")
	local BACK = set("back backrest backboard backpanel rear headboard")
	local SEAT = set("chair bench seat sofa couch stool armchair pew throne")
	local TABLE = set("table desk counter bar")
	local USE = set("stove oven fridge cabinet cupboard wardrobe closet locker shelf bookshelf bookcase chair bench sofa couch armchair throne piano computer monitor console terminal machine kiosk stall booth forge fireplace furnace toilet sink dresser atm arcade vending tv television stand rack")
	local function frontOf(t) -- where its front is, seen from its middle; and why we think so
		local function off(p) -- which side of the thing this part is on
			local d = (p.Position - t.mid) * FLAT
			local s = V3(d.X / math.max(0.5, t.size.X), 0, d.Z / math.max(0.5, t.size.Z))
			if math.max(math.abs(s.X), math.abs(s.Z)) < 0.12 then return nil end
			return if math.abs(s.X) > math.abs(s.Z) then V3(math.sign(d.X), 0, 0) else V3(0, 0, math.sign(d.Z))
		end
		if #t.parts < 2 then return nil end
		for _, p in t.parts do if BACK[lastWord(p.Name)] then local d = off(p) if d then return -d, `its {p.Name}` end end end
		for _, p in t.parts do if p ~= t.main and FRONT[lastWord(p.Name)] and p.Size.Magnitude < t.size.Magnitude * 0.95 then local d = off(p) if d then return d, `its {p.Name}` end end end
		if kindOf(t, SEAT) or not is(t.name, USE) then -- a seat with one upright plate: the plate is the back
			local seat, back = nil, nil
			for _, p in t.parts do
				local a, b = box(p) local s = b - a
				if s.Y < 1 and s.X > 1.2 and s.Z > 1.2 and a.Y > t.lo.Y + 0.6 and b.Y < t.lo.Y + 3.2 then seat = p end
				if s.Y > 1 and math.min(s.X, s.Z) < 0.6 and math.max(s.X, s.Z) > 1.2 and b.Y > t.hi.Y - 0.2 then back = if back then false else p end
			end
			if seat and back and back.Position.Y > seat.Position.Y + 0.6 then local d = off(back) if d then return -d, `its {back.Name}`, true end end
		end
		if is(t.name, USE) and t.main.Size.Y > t.size.Y * 0.5 then local d = off(t.main) if d then return -d, "the side its smaller parts are on" end end
		return nil
	end
	local rp = RaycastParams.new() rp.IgnoreWater = true
	local function free(t, dir, h, far) -- how far you can go from this side of the thing, and what stops you
		rp.FilterDescendantsInstances = t.parts
		local side, half = dir:Cross(up), math.abs(t.size:Dot(dir)) / 2
		local best, what = {}, nil
		for _, o in { -0.3, 0, 0.3 } do
			local from = V3(t.mid.X, h, t.mid.Z) + dir * (half - 0.1) + side * o * math.abs(t.size:Dot(side))
			local hit = workspace:Raycast(from, dir * far, rp)
			table.insert(best, if hit then hit.Distance - 0.1 else far)
			if hit then what = hit.Instance end
		end
		return mid(best), what
	end
	local fronts = {}
	for _, t in things do
		if t.size.Y < 14 and math.max(t.size.X, t.size.Z) < 16 and not t.told then
			local f, why, seat = frontOf(t)
			if f then fronts[t] = f end
			seat = seat or kindOf(t, SEAT)
			if f and (seat or kindOf(t, USE)) then
				local h = t.lo.Y + math.min(3, t.size.Y * 0.6)
				local ahead, wall = free(t, f, h, 20)
				local behind = free(t, -f, h, 20)
				if wall and wallLike(wall) and ahead < 2.2 and behind > ahead * 2 + 1.5 then
					look("TURNED", t, `its front ({why}) is {n1(ahead)} studs from {wall.Name}, behind it is {n1(behind)} studs of room: it is probably the wrong way round`)
				elseif seat then -- a chair turned away from the only table beside it
					local best, d = nil, 4
					for _, o in around(t.mid, 5) do
						if o ~= t and math.abs(o.lo.Y - t.lo.Y) < 0.6 and o.size.Y > 2 and o.size.Y < 5 and (kindOf(o, TABLE) or o.size.X * o.size.Z > 6 and o.size.Y < 4) and not kindOf(o, SEAT) then
							local a = air(t, o, FLAT) if a < d then best, d = o, a end
						end
					end
					if best then
						local to = V3(math.clamp(t.mid.X, best.lo.X, best.hi.X), 0, math.clamp(t.mid.Z, best.lo.Z, best.hi.Z)) - t.mid * FLAT
						if d < 2 and to.Magnitude > 0.4 and to.Unit:Dot(f) < -0.8 and ahead > 1.5 then look("TURNED", t, `it stands with its back to {best.name}, {n1(d)} studs away`) end
					end
				end
			end
			if (is(t.name, set("computer monitor piano keyboard organ laptop screen")) and #t.parts > 1) and f then -- somebody sits before it
				local best, d = nil, 5
				for _, o in around(t.mid, 6) do if kindOf(o, SEAT) then local a = (o.mid - t.mid).Magnitude if a < d then best, d = o, a end end end
				if best and ((best.mid - t.mid) * FLAT).Magnitude > 0.8 and ((best.mid - t.mid) * FLAT).Unit:Dot(f) < -0.7 then look("TURNED", t, `its front ({why}) looks away from {best.name}`) end
			end
		end
	end
	local rings = {}
	for t, f in fronts do local w = lastWord(t.name) .. t.inst.Parent:GetFullName() rings[w] = rings[w] or {} table.insert(rings[w], t) end
	for _, L in rings do -- stalls round a square, benches round a fire: one looks out, all others in
		if #L >= 4 then
			local c = V3() for _, t in L do c += t.mid / #L end
			local out, inward = {}, 0
			for _, t in L do
				local d = (c - t.mid) * FLAT
				local x = if d.Magnitude > 2 then d.Unit:Dot(fronts[t]) else 0
				if x > 0.35 then inward += 1 elseif x < -0.5 then table.insert(out, t) end
			end
			if #out == 1 and inward >= #L - 1 then look("TURNED", out[1], `it looks away from the middle, the other {inward} look towards it`) end
		end
	end

	----- signs and arrows
	local plates = {} -- every text with the way it looks
	for _, t in things do for _, p in t.parts do for _, g in p:GetChildren() do
		if g:IsA("SurfaceGui") then
			local text = "" for _, d in g:GetDescendants() do if d:IsA("TextLabel") then text ..= " " .. d.Text end end
			table.insert(plates, { t = t, p = p, text = text, n = p.CFrame:VectorToWorldSpace(Vector3.fromNormalId(g.Face)) })
		end
	end end end
	local DULL = set("the to and of a an in at for go this way sign north south east west up down left right open closed welcome exit entrance")
	local function targets(from, text) -- the things a sign names
		local want, n = {}, 0
		for w in words(string.gsub(text, "%u%u+", string.lower)) do if #w > 2 and not DULL[w] then want[w] = true n += 1 end end
		if n == 0 then return {} end
		local L = {}
		for _, o in things do
			if o ~= from.t and o.inst.Parent ~= from.t.inst.Parent or o.inst.Parent == workspace and o ~= from.t then
				local at, seen = o.inst, 0
				local has = {}
				while at and at ~= workspace do for w in words(at.Name) do if want[w] or want[w .. "s"] then has[w] = true end end at = at.Parent end
				for _ in has do seen += 1 end
				if seen >= math.min(n, 2) and not is(o.name, set("sign arrow post board label")) then table.insert(L, o) end
			end
		end
		return L
	end
	for _, s in plates do
		local way = nil
		if math.abs(s.n.Y) < 0.5 then
			local right = up:Cross(s.n) -- to the reader's right
			if string.find(s.text, "→") or string.find(s.text, "%->") or string.find(s.text, "►") then way = right
			elseif string.find(s.text, "←") or string.find(s.text, "<%-") or string.find(s.text, "◄") then way = -right end
		end
		if not way then
			local tip, tips = nil, 0
			for _, p in s.t.parts do
				local w = words(p.Name)
				if p ~= s.p and (w.tip or w.arrowhead or w.arrow and w.head or w.point) and math.abs(p.Position.Y - s.p.Position.Y) < 0.5 then
					local d = ((p.Position - s.p.Position) * FLAT).Magnitude if d > 0.3 and d < 8 then tip = p tips += 1 end
				end
			end
			if tips == 1 then way = (tip.Position - s.p.Position) * FLAT end
		end
		if way and way.Magnitude > 0.1 then
			local best, name = -2, nil
			for _, o in targets(s, s.text) do
				local d = (o.mid - s.p.Position) * FLAT
				if d.Magnitude > 6 then local x = d.Unit:Dot(way.Unit) if x > best then best, name = x, o.name end end
			end
			if name and best < -0.35 then look("TURNED", s.t, `the arrow of "{string.sub(string.gsub(s.text, "^%s+", ""), 1, 40)}" points away from {name}`, s.p) end
		end
	end
	local sided = {} for _, s in plates do sided[s.t] = sided[s.t] or {} table.insert(sided[s.t], s) end
	for t, L in sided do -- a board that can only be read from where nobody comes
		local n = L[1].n local one = math.abs(n.Y) < 0.5
		for _, s in L do if s.n:Dot(n) < 0.9 then one = false end end
		if one and t.size.Magnitude > 5 then
			local front, behind, p = 0, 0, L[1].p
			rp.FilterDescendantsInstances = t.parts
			for _, at in stand do
				local d = at + up * 4.5 - p.Position
				local far = (d * FLAT).Magnitude
				if far > 4 and far < 40 and math.abs(d.Y) < 25 then
					local x = (d * FLAT).Unit:Dot(n)
					if math.abs(x) > 0.35 and (math.round(at.X) + math.round(at.Z)) % 3 == 0 and not workspace:Raycast(p.Position + n * math.sign(x) * (p.Size.Magnitude * 0.02 + 0.6), d * 0.95, rp) then
						if x > 0 then front += 1 else behind += 1 end
					end
				end
			end
			if behind > 40 and front < behind * 0.12 then look("TURNED", t, `almost nobody can read it: players can stand at {front} spots before it and {behind} behind it`, p) end
		end
	end

	----- what stands in the way
	local WAY = set("path walkway road street bridge footbridge pier dock jetty corridor hallway aisle trail lane gangway ramp boardwalk track catwalk")
	local RIDES = set("car truck bus van bike cart wagon boat canoe train sedan taxi scooter motorbike player spawn rug carpet mat line stripe marking crosswalk crossing arch gate tunnel sign rail railing lamp light lantern torch lamppost streetlight cone barrier puddle rail tie sleeper")
	local function low(t, floor) return t.lo.Y - floor > -1 and t.lo.Y - floor < 1.2 and t.size.Y > 1.2 end
	local function stander(t) return math.max(t.size.X, t.size.Z) < 14 and #t.parts < 60 and not wallLike(t.main) end
	local onWay = {}
	for _, w in things do
		for _, p in w.parts do
			if is(p.Name, WAY) or #w.parts == 1 and is(w.name, WAY) then
				local lo, hi = box(p) local s = hi - lo
				local long, wide = math.max(s.X, s.Z), math.min(s.X, s.Z)
				if s.Y < 2.5 and long > wide * 1.8 and wide > 2 and wide < 40 then
					local across = if s.X < s.Z then V3(1, 0, 0) else V3(0, 0, 1)
					local c = (lo + hi) / 2
					for _, t in around(c, long / 2) do
						if t ~= w and thingOf[p] ~= t and stander(t) and low(t, hi.Y) and not is(t.name, RIDES) and t.mid.X > lo.X and t.mid.X < hi.X and t.mid.Z > lo.Z and t.mid.Z < hi.Z then
							local tw, d = math.abs(t.size:Dot(across)), math.abs((t.mid - c):Dot(across))
							-- what is left to walk past it, on the better side
							local left = wide / 2 + d - tw / 2
							if d < wide * 0.2 and (left < 3.5 or d < wide * 0.12) then onWay[t] = onWay[t] or { p, left } end
						end
					end
				end
			end
		end
	end
	for t, o in onWay do
		local same = 0 for _, k in t.kin do if onWay[k] then same += 1 end end
		if same < 3 then look("BLOCKED", t, `it stands in the middle of {o[1].Name}, {n1(math.max(0, o[2]))} studs are left beside it`) end
	end
	local function inWay(lo, hi, floor, text, skip) -- anything loose in this box?
		for _, t in around((lo + hi) / 2, math.max(hi.X - lo.X, hi.Z - lo.Z) / 2) do
			if not skip[t] and stander(t) and t.size.Y > 1.4 and t.lo.Y < floor + 1.3 and #t.kin < 3 and t.hi.Y > floor + 1.4 and not is(t.name, set("door gate portcullis curtain step stair stairs window pane glass wall rail railing pillar column frame post wall mat rug barrier")) then
				local x, z = math.min(hi.X, t.hi.X) - math.max(lo.X, t.lo.X), math.min(hi.Z, t.hi.Z) - math.max(lo.Z, t.lo.Z)
				if x > 0 and z > 0 and x * z > 0.3 * math.min((hi.X - lo.X) * (hi.Z - lo.Z), t.size.X * t.size.Z) then look("BLOCKED", t, text) end
			end
		end
	end
	for _, h in things do -- a doorway: a beam or a bit of wall over a gap, with something standing at both ends
		if #h.parts < 400 then
			for _, p in h.parts do
				local lo, hi = box(p) local s = hi - lo
				local long, thin = math.max(s.X, s.Z), math.min(s.X, s.Z)
				if long >= 3 and long <= 16 and thin < 3 and s.Y < 12 and shape[p] == "Block" then
					local axis = if s.X > s.Z then V3(1, 0, 0) else V3(0, 0, 1)
					local c = (lo + hi) / 2
					rp.FilterDescendantsInstances = { p }
					local down = workspace:Raycast(V3(c.X, lo.Y - 0.05, c.Z) + V3(axis.Z, 0, axis.X) * (thin / 2 + 1.5), -up * 15, rp) or workspace:Raycast(V3(c.X, lo.Y - 0.05, c.Z) - V3(axis.Z, 0, axis.X) * (thin / 2 + 1.5), -up * 15, rp)
					local floor = down and down.Position.Y
					if floor and lo.Y - floor > 5 and lo.Y - floor < 14 then
						local ends = { false, false }
						for _, q in near[p] do
							local a, b = box(q)
							if a.Y < floor + 1.5 and b.Y > lo.Y - 0.6 then
								local m = ((a + b) / 2 - c):Dot(axis)
								if m < -long * 0.3 then ends[1] = true elseif m > long * 0.3 then ends[2] = true end
							end
						end
						if ends[1] and ends[2] then
							local deep = V3(axis.Z, 0, axis.X) * (thin / 2 + 1.6) + axis * (long * 0.32)
							inWay(c - deep, c + deep, floor, `it stands in the opening under {p.Name}`, { [h] = true })
						end
					end
				end
			end
		end
	end
	for _, s in plates do -- under an EXIT sign there should be a way out
		local text = string.lower(string.gsub(s.text, "%s", ""))
		if (text == "exit" or text == "entrance" or text == "emergencyexit") and math.abs(s.n.Y) < 0.3 then
			rp.FilterDescendantsInstances = s.t.parts
			local at = s.p.Position + s.n * 1.5
			local down = workspace:Raycast(at + s.n * 2.5, -up * 16, rp)
			if down then local r = s.n:Cross(up) local half = V3(math.abs(s.n.X), 0, math.abs(s.n.Z)) * 1.5 + V3(math.abs(r.X), 0, math.abs(r.Z)) * 1.8 inWay(at - half, at + half, down.Position.Y, `it stands under the sign "{string.gsub(s.text, "^%s+", "")}"`, { [s.t] = true }) end
		end
	end
	local flights = {} -- stairs: parts called step or stair that rise one after the other
	for _, t in things do for _, p in t.parts do if is(p.Name, set("step stair tread")) and not is(p.Name, set("door")) then local k = p.Parent flights[k] = flights[k] or {} table.insert(flights[k], p) end end end
	for _, L in flights do
		if #L >= 3 then
			local top = {} for _, p in L do local _, b = box(p) top[p] = b.Y end
			table.sort(L, function(a, b) return top[a] < top[b] end)
			local a, b = L[1], L[2]
			local d = (a.Position - b.Position) * FLAT
			if d.Magnitude > 0.4 and d.Magnitude < 5 and top[b] - top[a] > 0.15 and top[b] - top[a] < 2.5 then
				d = if math.abs(d.X) > math.abs(d.Z) then V3(math.sign(d.X), 0, 0) else V3(0, 0, math.sign(d.Z))
				local lo, hi = box(a) local s = hi - lo local r = V3(math.abs(d.Z), 0, math.abs(d.X))
				local c = (lo + hi) / 2 + d * (math.abs(s:Dot(d)) / 2 + 1.5)
				local half = V3(math.abs(d.X), 0, math.abs(d.Z)) * 1.4 + r * (s:Dot(r) * 0.35)
				inWay(c - half, c + half, lo.Y, "it stands right before the lowest step of the stairs", { [thingOf[a]] = true })
			end
		end
	end

	----- rows
	local rows = {}
	for _, t in things do local b, n = string.match(t.name, "^(.-)[%s_%-%.]*(%d+)$") if b and b ~= "" then local k = b .. t.inst.Parent:GetFullName() rows[k] = rows[k] or {} table.insert(rows[k], { t, tonumber(n) }) end end
	for _, L in rows do
		if #L >= 4 then
			table.sort(L, function(a, b) return a[2] < b[2] end)
			local gaps, ok = {}, true
			for i = 2, #L do if L[i][2] ~= L[i - 1][2] + 1 then ok = false end gaps[i - 1] = air(L[i - 1][1], L[i][1], FLAT) end
			if ok then
				local usual = mid(gaps)
				for i = 1, #gaps - 1 do
					local a, b, t = gaps[i], gaps[i + 1], L[i + 1][1]
					local straight = air(L[i][1], L[i + 2][1], FLAT)
					if math.min(a, b) > math.max(usual * 1.5, 7) and usual < 9 and math.min(a, b) > 0 and straight < a + b then look("ROW", t, `it is {n1(a)} and {n1(b)} studs from its neighbours in the row, the others are about {n1(usual)} apart: it seems to stand beside the row`) end
				end
				local e = gaps[#gaps] if #gaps >= 3 and e > math.max(usual * 2, 10) and e >= 12 and usual < 9 then look("ROW", L[#L][1], `the last step of the row is {n1(e)} studs, the others are about {n1(usual)}`) end
			end
		end
	end
	local lines = {}
	for _, t in things do if #t.kin >= 4 and #t.kin <= 80 then lines[t.kin] = true end end
	for K in lines do -- fence posts, lamps, pews: one out of step in a straight, even row
		for _, ax in { V3(1, 0, 0), V3(0, 0, 1) } do
			local other, by = V3(ax.Z, 0, ax.X), {}
			for _, t in K do local k = `{math.round(t.mid:Dot(other) * 2)},{math.round(t.lo.Y)}` by[k] = by[k] or {} table.insert(by[k], t) end
			for _, L in by do
				if #L >= 5 then
					table.sort(L, function(a, b) return a.mid:Dot(ax) < b.mid:Dot(ax) end)
					local d = {} for i = 2, #L do d[i - 1] = (L[i].mid - L[i - 1].mid):Dot(ax) end
					local usual, even = mid(d), 0
					for _, x in d do if math.abs(x - usual) < usual * 0.08 then even += 1 end end
					for i = 1, #d - 1 do
						if even >= #d - 2 and math.abs(d[i] + d[i + 1] - 2 * usual) < usual * 0.12 and math.abs(d[i] - usual) > math.max(0.6, usual * 0.15) then look("ROW", L[i + 1], `it is {n1(math.abs(d[i] - usual))} studs out of step: {n1(d[i])} and {n1(d[i + 1])} to its neighbours, the others stand {n1(usual)} apart`) end
					end
				end
			end
		end
	end
	local folders = {}
	for _, t in things do local f = family(t) folders[f] = folders[f] or {} table.insert(folders[f], t) end
	for f, L in folders do -- one of a small group stands far away from all the others
		if #L >= 5 and f ~= workspace then
			local X, Z = {}, {} for i, t in L do X[i], Z[i] = t.mid.X, t.mid.Z end
			local c, R, far = V3(mid(X), 0, mid(Z)), {}, {}
			for i, t in L do R[i] = (t.mid * FLAT - c).Magnitude end
			local usual = math.max(4, mid(R))
			for i, t in L do if R[i] > usual * 3 then table.insert(far, i) end end
			if usual < 25 and #far == 1 and R[far[1]] > math.max(30, usual * 4) then look("AWAY", L[far[1]], `it is {math.round(R[far[1]])} studs from the rest of {f.Name}, which lies within about {math.round(usual)}`) end
		end
	end

	----- does it fit together?
	for _, t in things do
		local rods = {}
		for _, p in t.parts do local a, b = box(p) if b.Y - a.Y > 1.2 and math.max(b.X - a.X, b.Z - a.Z) < 0.9 then table.insert(rods, p) end end
		local thin, long = math.min(t.size.X, t.size.Z), math.max(t.size.X, t.size.Z)
		rp.FilterDescendantsInstances = t.parts
		if #rods >= 3 and thin < 1.3 and long > 4 then -- a railing or fence: do its posts stand on something?
			local empty = 0
			for _, p in rods do local a = box(p) local hit = workspace:Raycast(V3(p.Position.X, a.Y + 0.1, p.Position.Z), -up * 3.5, rp) if hit and hit.Distance > 0.5 then empty += 1 end end
			if empty >= #rods * 0.75 then look("RAISED", t, `{empty} of its {#rods} posts stand on nothing`) end
			local ax = if t.size.X > t.size.Z then V3(1, 0, 0) else V3(0, 0, 1)
			local top = nil for _, p in t.parts do local a, b = box(p) if (b - a):Dot(ax) > 3 and b.Y - a.Y < 1 and (not top or b.Y > top[2].Y) then top = { a, b, p } end end
			if top then local bare = 0 for _, p in rods do local x = p.Position:Dot(ax) if x < top[1]:Dot(ax) - 0.3 or x > top[2]:Dot(ax) + 0.3 then bare += 1 end end
				if bare > 0 and bare < #rods then look("OFF", t, `its top rail does not reach {bare} of its {#rods} posts`, top[3]) end end
		end
		if #t.parts >= 2 and #t.parts <= 60 then
			local up_ = {} for _, p in t.parts do local a, b = box(p) if b.X - a.X > 0.4 and b.Z - a.Z > 0.4 then table.insert(up_, { p, a, b }) end end
			table.sort(up_, function(a, b) return a[2].Y < b[2].Y end)
			for i = 1, #up_ - 2 do -- a stack with one shared middle, and one piece beside it
				local a, b, c = up_[i], up_[i + 1], up_[i + 2]
				local m = function(x) return (x[2] + x[3]) / 2 * FLAT end
				if math.abs(a[3].Y - b[2].Y) < 0.25 and math.abs(b[3].Y - c[2].Y) < 0.25 and (m(a) - m(b)).Magnitude < 0.12 then
					local d, w = (m(b) - m(c)).Magnitude, math.min(c[3].X - c[2].X, c[3].Z - c[2].Z)
					local alone = true for j, x in up_ do if j ~= i + 2 and math.abs(x[2].Y - c[2].Y) < 0.3 then alone = false end end
					if alone and d > math.max(0.4, w * 0.1) and w > math.min(b[3].X - b[2].X, b[3].Z - b[2].Z) * 0.5 then look("OFF", t, `its {c[1].Name} is {n1(d)} studs beside the middle of what it stands on`, c[1]) end
				end
			end
			for _, r in t.parts do -- a bucket that does not reach its rope
				local a, b = box(r)
				if is(r.Name, set("rope chain cable cord string line")) and b.Y - a.Y > 2 * math.max(b.X - a.X, b.Z - a.Z) then
					local best, load = 4, nil
					for _, q in t.parts do if q ~= r then local c, d = box(q) if d.Y < a.Y + 0.05 and r.Position.X > c.X and r.Position.X < d.X and r.Position.Z > c.Z and r.Position.Z < d.Z and a.Y - d.Y < best and is(q.Name, set("bucket hook lamp bulb shade load crate basket anchor bell weight cage lantern sign")) then best, load = a.Y - d.Y, q end end end
					if load and best > 0.25 then look("OFF", t, `{load.Name} hangs {n1(best)} studs under the end of its {r.Name}`, load) end
				end
			end
		end
	end
	local houses = {} -- a roof should cover its walls, and lie on them
	for _, t in things do for _, p in t.parts do
		local w = lastWord(p.Name)
		local f = family(t)
		if f and f ~= workspace and (w == "roof" or w == "canopy" or w == "awning" or w == "wall" or w == "post" or w == "pillar" or is(p.Name, set("wall"))) then
			houses[f] = houses[f] or { roof = {}, wall = {} }
			table.insert(houses[f][if w == "roof" or w == "canopy" or w == "awning" then "roof" else "wall"], p)
		end
	end end
	for _, H in houses do
		if #H.roof >= 1 and #H.wall >= 2 and #H.wall < 60 then
			local rlo, rhi, wlo, whi = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9, V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9
			for _, p in H.roof do local a, b = box(p) rlo, rhi = rlo:Min(a), rhi:Max(b) end
			for _, p in H.wall do local a, b = box(p) if b.Y < rhi.Y + 0.5 then wlo, whi = wlo:Min(a), whi:Max(b) end end
			local miss = { rlo.X - wlo.X, whi.X - rhi.X, rlo.Z - wlo.Z, whi.Z - rhi.Z }
			local s, n = 0, 0 for _, m in miss do if m > 0.8 then n += 1 s = math.max(s, m) end end
			if n >= 1 and n <= 2 and s < 14 and (rhi.X - rlo.X) * (rhi.Z - rlo.Z) > 0.5 * (whi.X - wlo.X) * (whi.Z - wlo.Z) then look("OFF", thingOf[H.roof[1]], `the roof ends {n1(s)} studs before the wall it should cover`, H.roof[1]) end
			rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = H.roof
			local a, b = 1e9, -1e9
			for _, p in H.wall do local _, top = box(p) if top.Y > rlo.Y - 4 then
				local hit = workspace:Raycast(V3(p.Position.X, top.Y - 3, p.Position.Z), up * 7, rp)
				if hit then local g = hit.Position.Y - top.Y a, b = math.min(a, g), math.max(b, g) end
			end end
			rp.FilterType = Enum.RaycastFilterType.Exclude
			if a < -0.6 and b > 0.45 then look("TURNED", thingOf[H.roof[1]], `the roof cuts {n1(-a)} studs into one support and misses another by {n1(b)}: it probably slopes the wrong way`, H.roof[math.ceil(#H.roof / 2)]) end
		end
	end

	----- what everybody knows
	local TALL = { -- how high these are, next to a player of 5 studs
		bucket = { 0.6, 2.6 }, mug = { 0.2, 1.1 }, cup = { 0.2, 1.3 }, bottle = { 0.4, 2 }, book = { 0.1, 1.8 }, plate = { 0.05, 0.6 }, chair = { 2, 7 }, stool = { 1, 4 }, table = { 1.2, 5 }, desk = { 1.8, 5.5 }, bed = { 1, 6.5 }, toilet = { 1.5, 5 },
		bin = { 1, 5.5 }, trashcan = { 1, 5.5 }, barrel = { 1.5, 6 }, crate = { 0.8, 7 }, lantern = { 0.4, 4 }, candle = { 0.2, 2.5 }, door = { 5, 16 }, fridge = { 4, 11 }, stove = { 2, 6 }, sink = { 0.5, 6 }, bench = { 1, 5.5 }, mailbox = { 2, 6.5 }, hydrant = { 1.5, 4.5 }, backpack = { 0.7, 3 },
		laptop = { 0.1, 2 }, keyboard = { 0.05, 0.6 }, pillow = { 0.1, 1.5 }, hammer = { 0.2, 3 }, axe = { 0.2, 5 }, shovel = { 0.2, 7 }, pumpkin = { 0.6, 4 }, chicken = { 0.6, 3 }, cat = { 0.6, 3 }, dog = { 1, 4.5 }, apple = { 0.1, 0.9 }, cone = { 1, 4 }, paddle = { 0.1, 7 }, pizza = { 0.05, 0.8 }, box = { 0.3, 8 },
	}
	local HEAT = set("forge campfire fireplace brazier furnace bonfire firepit fire")
	local BURNS = set("hay haybale straw firewood woodpile logs curtain tent paper books haystack")
	local FLOORED = set("bin trashcan wastebasket chair stool toilet bed bench mop broom wardrobe fridge")
	local INSIDE = set("bed toilet stove fridge wardrobe bathtub sofa couch oven bookshelf bookcase desk dresser")
	local OVER, HOB = set("hood extractor vent"), set("stove cooktop range hob oven grill cooker")
	local bare = {}
	for _, t in things do
		local w = lastWord(t.name)
		local h = TALL[w] or TALL[string.gsub(w, "s$", "")]
		local twin = false if h and #t.kin < 4 then for _, k in t.kin do if k ~= t and math.abs(k.size.Y / t.size.Y - 1) < 0.1 then twin = true end end end -- only asked below, for a known kind with few of them
		if h and not twin and not t.told and (t.size.Y > h[2] * 1.35 or t.size.Y < h[1] * 0.65) and #t.kin < 4 and (#t.parts > 1 or t.size.Y > h[2] * 1.35) and t.lean ~= nil and t.lean < 20 then look("SIZE", t, `it is {n1(t.size.Y)} studs high; a player is 5 studs high, and a {w} is usually {n1(h[1])} to {n1(h[2])}`) end
		if is(t.name, BURNS) then for _, o in around(t.mid, math.max(t.size.X, t.size.Z) / 2 + 2) do if o ~= t and (kindOf(o, HEAT)) and air(t, o) < 1 then look("ODD", t, `it can catch fire: it is {n1(air(t, o))} studs from {o.name}`) end end end
		if kindOf(t, FLOORED) then
			for _, o in around(t.mid, 0.5) do
				if o ~= t and kindOf(o, TABLE) and math.abs(t.lo.Y - o.hi.Y) < 0.25 and t.mid.X > o.lo.X and t.mid.X < o.hi.X and t.mid.Z > o.lo.Z and t.mid.Z < o.hi.Z then look("ODD", t, `it stands on top of {o.name}; a {w} normally stands on the floor`) end
			end
		end
		if kindOf(t, INSIDE) and not is(t.name, set("garden vegetable flower river truck")) then
			rp.FilterDescendantsInstances = t.parts
			if not workspace:Raycast(t.main.Position, up * 120, rp) then bare[w] = bare[w] or {} table.insert(bare[w], t) end
		end
		if kindOf(t, OVER) then
			local best, d = nil, 25
			for _, o in around(t.mid, 25) do if o ~= t and kindOf(o, HOB) and o.lo.Y < t.lo.Y and t.lo.Y - o.lo.Y < 14 then local a = ((o.mid - t.mid) * FLAT).Magnitude if a < d then best, d = o, a end end end
			if best and air(t, best, FLAT) > 0.3 then look("ODD", t, `it hangs {n1(d)} studs beside {best.name}, not above it`) end
		end
		local rank = {}
		for _, s in sided[t] or {} do local n = tonumber((string.gsub(s.text, "%s", ""))) if n and n >= 1 and n <= 3 then local _, b = box(s.p) rank[n] = b.Y end end
		if rank[1] and rank[2] and rank[3] and rank[1] < math.max(rank[2], rank[3]) - 0.1 then look("ODD", t, "the step of number 1 is not the highest") end
	end
	for w, L in bare do if #L <= 2 then for _, t in L do look("ODD", t, `a {w} under the open sky`) end end end
	local STOP, BIG = set("stop station shelter"), set("bus tram shuttle")
	for _, t in things do -- a bus with its doors on the far side
		if kindOf(t, BIG) then
			local out, n = V3(), 0
			for _, o in around(t.mid, 20) do if o == t or o.inst:IsDescendantOf(t.inst) or family(o) == family(t) then for _, p in o.parts do if lastWord(p.Name) == "door" then out += (p.Position - t.mid) * FLAT n += 1 end end end end
			for _, o in around(t.mid, 25) do
				if n > 0 and is(o.name, STOP) and family(o) ~= family(t) then
					local ax = if t.size.X < t.size.Z then V3(1, 0, 0) else V3(0, 0, 1)
					if math.abs(out:Dot(ax) / n) > 0.5 and out:Dot(ax) * (o.mid - t.mid):Dot(ax) < 0 then look("TURNED", t, `its doors are on the other side, away from {o.name}`) end
				end
			end
		end
	end
	local crossings = {}
	for _, t in things do if is(t.inst.Parent.Name, set("crosswalk crossing zebra")) and t.size.Y < 1 then local k = t.inst.Parent crossings[k] = crossings[k] or {} table.insert(crossings[k], t) end end
	for f, L in crossings do -- the stripes of a crossing lie side by side across the road
		if #L >= 3 then
			local lo, hi = L[1].mid, L[1].mid for _, t in L do lo, hi = lo:Min(t.mid), hi:Max(t.mid) end
			local d = hi - lo
			for _, r in things do
				if r.size.Y < 2 and is(r.name, set("road street avenue lane")) and math.max(r.size.X, r.size.Z) > 2 * math.min(r.size.X, r.size.Z) and (lo.X + hi.X) / 2 > r.lo.X and (lo.X + hi.X) / 2 < r.hi.X and (lo.Z + hi.Z) / 2 > r.lo.Z and (lo.Z + hi.Z) / 2 < r.hi.Z then
					if (d.X > d.Z) == (r.size.X > r.size.Z) then look("TURNED", L[1], `the stripes of {f.Name} follow {r.name} along its length; a crossing goes from side to side`) end
				end
			end
		end
	end
	for _, t in things do -- the nose of a car inside a wheel stop
		if is(t.name, set("stop stopper curb block")) and is(t.name, set("wheel parking car")) and t.size.Y < 2 then
			for _, o in around(t.mid, 3) do if o ~= t then for _, p in o.parts do if lastWord(p.Name) == "wheel" then local a, b = box(p) if a.X < t.hi.X - 0.1 and b.X > t.lo.X + 0.1 and a.Z < t.hi.Z - 0.1 and b.Z > t.lo.Z + 0.1 and a.Y < t.hi.Y then look("CLASH", o, `its {p.Name} is inside {t.name}`) break end end end end end
		end
	end
end
