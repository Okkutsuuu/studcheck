-- Checks the map against studcheck.plan.json: what the builder said it meant, before it placed anything.
-- Each rule names things ("Stove", "Chair*", "Kitchen/Stove") and says how they should stand. Every thing that matches must obey.
return function(plan, visible, box, thingOf, report, print)
	local V3, up, FLAT = Vector3.new, Vector3.yAxis, Vector3.new(1, 0, 1)
	local function n1(x) return string.format("%.1f", x) end
	local function like(name, pattern)
		return string.match(string.lower(name), "^" .. string.gsub(string.gsub(string.lower(pattern), "[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0"), "%*", ".*") .. "$") ~= nil
	end
	local all = workspace:GetDescendants()
	local made = {}
	local function item(inst) -- an instance as one box, or nil when nothing of it can be seen
		if made[inst] == nil then
			local lo, hi, list = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9, {}
			local from = inst:GetDescendants() table.insert(from, inst)
			for _, p in from do if visible[p] then local a, b = box(p) lo, hi = lo:Min(a), hi:Max(b) table.insert(list, p) end end
			made[inst] = #list > 0 and { inst = inst, name = inst.Name, parts = list, lo = lo, hi = hi, mid = (lo + hi) / 2, size = hi - lo, id = thingOf[list[1]] and thingOf[list[1]].id }
		end
		return made[inst] or nil
	end
	local cache = {}
	local function find(pattern)
		if cache[pattern] then return cache[pattern] end
		local L, steps = {}, string.split(pattern, "/")
		for _, d in all do
			if (d:IsA("BasePart") or d:IsA("Model") or d:IsA("Folder")) and like(d.Name, steps[#steps]) then
				local at, k = d.Parent, #steps - 1 -- the names before the slash are somewhere above it
				while k > 0 and at and at ~= workspace do if like(at.Name, steps[k]) then k -= 1 end at = at.Parent end
				local x = k == 0 and item(d)
				if x then table.insert(L, x) end
			end
		end
		local inside = {} for _, x in L do inside[x.inst] = true end -- a Stove model with a part called Stove is one stove
		local out = {}
		for _, x in L do
			local at, own = x.inst.Parent, true
			while at and at ~= workspace do if inside[at] then own = false end at = at.Parent end
			if own then table.insert(out, x) end
		end
		cache[pattern] = out
		return out
	end
	local function apart(a, b, axes) -- studs of air between two boxes
		local d = V3(math.max(0, a.lo.X - b.hi.X, b.lo.X - a.hi.X), math.max(0, a.lo.Y - b.hi.Y, b.lo.Y - a.hi.Y), math.max(0, a.lo.Z - b.hi.Z, b.lo.Z - a.hi.Z))
		return (d * (axes or V3(1, 1, 1))).Magnitude
	end
	local function named(x, name) for _, p in x.parts do if like(p.Name, name) then return p end end return nil end
	local function side(x, p) -- the side of the thing that a part is on; a door may sit left or right on it
		local big = x.parts[1] for _, q in x.parts do if q.Size.X * q.Size.Y * q.Size.Z > big.Size.X * big.Size.Y * big.Size.Z then big = q end end
		local best, most = (p.Position - x.mid) * FLAT, 0
		for _, a in { big.CFrame.RightVector, big.CFrame.UpVector, big.CFrame.LookVector } do
			if math.abs(a.Y) > 0.3 then continue end
			local reach = 0.01
			for _, q in x.parts do
				local c, s = q.CFrame, q.Size
				reach = math.max(reach, math.abs((q.Position - x.mid):Dot(a)) + (math.abs(c.RightVector:Dot(a)) * s.X + math.abs(c.UpVector:Dot(a)) * s.Y + math.abs(c.LookVector:Dot(a)) * s.Z) / 2)
			end
			local far = (p.Position - x.mid):Dot(a)
			if math.abs(far) / reach > most and math.abs(far) > 0.03 then most = math.abs(far) / reach best = a * math.sign(far) * FLAT end
		end
		return best
	end
	local function front(x, rule) -- which way it looks: a named part, its text, or the way it was turned
		local p = rule.front and named(x, rule.front)
		if p then return side(x, p) end
		p = rule.back and named(x, rule.back)
		if p then return -side(x, p) end
		for _, q in x.parts do for _, g in q:GetChildren() do
			if g:IsA("SurfaceGui") then return q.CFrame:VectorToWorldSpace(Vector3.fromNormalId(g.Face)) * FLAT end
		end end
		if x.inst:IsA("BasePart") then return x.inst.CFrame.LookVector * FLAT end
		return if x.inst:IsA("Model") and x.inst.PrimaryPart then x.inst.PrimaryPart.CFrame.LookVector * FLAT else nil
	end
	-- each test gives nil when it is right, or what is wrong; the smallest number is the target that comes closest
	local TEST = {
		on = function(x, y)
			local side = apart(x, y, FLAT)
			if side > 0 then return side, `is {n1(side)} studs beside {y.name}, not on it` end
			for _, p in y.parts do local a, b = box(p) if x.mid.X > a.X - 0.5 and x.mid.X < b.X + 0.5 and x.mid.Z > a.Z - 0.5 and x.mid.Z < b.Z + 0.5 and math.abs(x.lo.Y - b.Y) <= 0.35 then return nil end end
			return math.abs(x.lo.Y - y.hi.Y), `does not stand on {y.name}: its foot is at height {n1(x.lo.Y)}, the top of {y.name} at {n1(y.hi.Y)}`
		end,
		above = function(x, y)
			local d = (x.mid - y.mid) * FLAT
			if x.mid.Y > y.mid.Y and math.abs(d.X) <= y.size.X / 2 + 0.3 and math.abs(d.Z) <= y.size.Z / 2 + 0.3 then return nil end
			return d.Magnitude + 0.01, if x.mid.Y > y.mid.Y then `is {n1(d.Magnitude)} studs beside {y.name}, not above it` else `is lower than {y.name}, not above it`
		end,
		["in"] = function(x, y)
			local m = x.mid
			if m.X >= y.lo.X and m.X <= y.hi.X and m.Z >= y.lo.Z and m.Z <= y.hi.Z and m.Y >= y.lo.Y - 0.5 and m.Y <= y.hi.Y + 0.5 then return nil end
			return apart(x, y) + 0.01, `is not in {y.name}`
		end,
		against = function(x, y) local d = apart(x, y) if d <= 0.5 then return nil end return d, `is {n1(d)} studs away from {y.name}, not against it` end,
		near = function(x, y, rule) local d = apart(x, y) if d <= (rule.within or 8) then return nil end return d, `is {n1(d)} studs away from {y.name}` end,
		faces = function(x, y, rule)
			local f = front(x, rule)
			if not f or f.Magnitude < 0.03 then return 0, "has no front that can be measured: name a part of it in the plan with \"front\" or \"back\"" end
			local to = V3(math.clamp(x.mid.X, y.lo.X, y.hi.X), 0, math.clamp(x.mid.Z, y.lo.Z, y.hi.Z)) - x.mid * FLAT
			if to.Magnitude < 0.5 then to = (y.mid - x.mid) * FLAT end
			if to.Magnitude < 0.5 then return nil end
			local turn = math.deg(math.acos(math.clamp(f.Unit:Dot(to.Unit), -1, 1)))
			if turn <= 50 then return nil end
			return turn, `looks {math.round(turn)} degrees away from {y.name}`
		end,
	}
	local solid = Instance.new("Part") solid.Name, solid.Anchored, solid.CanQuery, solid.Transparency = "_clear", true, false, 1 solid.Parent = workspace
	local function blocked(x, rule) -- room to walk: before its front, or on both sides of a door
		local p = x.parts[1] for _, q in x.parts do if q.Size.X * q.Size.Y * q.Size.Z > p.Size.X * p.Size.Y * p.Size.Z then p = q end end
		local deep = if type(rule.clear) == "number" then rule.clear else 3
		local f = if rule.front or rule.back then front(x, rule) else nil
		local axis = if x.size.X < x.size.Z then V3(1, 0, 0) else V3(0, 0, 1)
		if f and f.Magnitude > 0.03 then axis = if math.abs(f.X) > math.abs(f.Z) then V3(math.sign(f.X), 0, 0) else V3(0, 0, math.sign(f.Z)) end
		local half, wide = math.abs(x.size:Dot(axis)) / 2, math.abs((x.size * FLAT):Dot(V3(axis.Z, 0, axis.X)))
		local own, seen = {}, OverlapParams.new() for _, q in x.parts do own[q] = true end
		seen.FilterDescendantsInstances = x.parts
		for _, s in if f then { 1 } else { 1, -1 } do
			local foot = V3(x.mid.X, x.lo.Y, x.mid.Z) + axis * s * (half + 0.2 + deep / 2)
			local w = math.max(1.5, math.min(wide * 0.6, 6))
			solid.Size = if math.abs(axis.X) > 0.5 then V3(deep, 2.5, w) else V3(w, 2.5, deep)
			solid.Position = foot + up * 2.75
			for _, q in workspace:GetPartsInPart(solid, seen) do
				if visible[q] and not own[q] then return `has {thingOf[q] and thingOf[q].name or q.Name} standing in the way, within {n1(deep)} studs` end
			end
		end
		return nil
	end
	local function tell(x, text, nr, word, y) report("PLAN", true, x, `{text}. The plan says otherwise`, { rule = { nr, word }, goal = y and { word = word, y = y, within = plan[nr].within or 8 } }) end -- which demand of which rule
	local rules = 0
	for nr, rule in plan do
		local L = find(rule.thing or "?")
		if #L == 0 then
			print("@@N " .. (rule.thing or "a rule without \"thing\""))
			if rule.count and rule.count > 0 then print("@@F " .. game:GetService("HttpService"):JSONEncode({ kind = "PLAN", key = `PLAN{nr}count 0 0`, sure = true, name = rule.thing, path = "", at = {}, size = {}, text = `there is no {rule.thing} on the map, the plan says {rule.count}`, rule = { nr, "count" } })) end
			continue
		end
		rules += 1
		if rule.count and rule.count ~= #L then tell(L[1], `there are {#L} of {rule.thing}, not {rule.count}`, nr, "count") end
		for _, x in L do
			for word, test in TEST do
				if rule[word] then
					local best, text, any, to = nil, nil, false, nil
					for _, y in find(rule[word]) do
						if y.inst ~= x.inst and not x.inst:IsAncestorOf(y.inst) then
							local d, said = test(x, y, rule)
							any = true
							if not d then best = nil break end
							if not best or d < best then best, text, to = d, said, y end
						end
					end
					if not any then print("@@N " .. rule[word]) print("@@U " .. game:GetService("HttpService"):JSONEncode({ x.inst:GetFullName(), `{word} {rule[word]}` })) elseif best then tell(x, text, nr, word, to) end
				end
			end
			if rule.size then
				local a, b = x.size, rule.size
				local w, d = math.max(b[1], b[3]), math.min(b[1], b[3])
				local function off(have, want) return math.abs(have - want) > math.max(0.4, want * 0.2) end
				if off(a.Y, b[2]) or off(math.max(a.X, a.Z), w) or off(math.min(a.X, a.Z), d) then
					tell(x, `measures {n1(a.X)} x {n1(a.Y)} x {n1(a.Z)}, not {n1(b[1])} x {n1(b[2])} x {n1(b[3])}`, nr, "size")
				end
			end
			if rule.clear then local text = blocked(x, rule) if text then tell(x, text, nr, "clear") end end
		end
		if rule.step then -- a row to jump or walk along, in the order of the numbers in the names
			local row = table.clone(L)
			table.sort(row, function(a, b) return (tonumber(string.match(a.name, "%d+$")) or 0) < (tonumber(string.match(b.name, "%d+$")) or 0) end)
			local bad = {}
			for i = 2, #row do bad[i] = apart(row[i - 1], row[i], FLAT) > rule.step or row[i].hi.Y - row[i - 1].hi.Y > (rule.rise or 7) end
			for i = 2, #row do
				if bad[i] and not bad[i - 1] then -- two bad steps in a row have one cause: the thing between them
					local x = row[i]
					tell(x, `is {n1(apart(row[i - 1], x, FLAT))} studs beside and {n1(x.hi.Y - row[i - 1].hi.Y)} above {row[i - 1].name}: too far for the step of {rule.step}`, nr, "step")
				end
			end
		end
	end
	solid:Destroy()
	print("@@P " .. rules)
end
