-- Writes the map down as text: every thing with its parts, what it touches and how much room is on each side.
return function(want, things, thingOf, touch, box, shape, print)
	local V3, up = Vector3.new, Vector3.yAxis
	local SIDE = { { "E", V3(1, 0, 0) }, { "S", V3(0, 0, 1) }, { "W", V3(-1, 0, 0) }, { "N", V3(0, 0, -1) } }
	local function n1(x) local s = string.format("%.1f", x) return (string.gsub(string.gsub(s, "%.0$", ""), "^%-0$", "0")) end
	local function v(a) return `{n1(a.X)},{n1(a.Y)},{n1(a.Z)}` end
	local function look(d) -- a compass word for a direction
		if d.Y > 0.7 then return "up" elseif d.Y < -0.7 then return "down" end
		local a = math.round(math.deg(math.atan2(d.Z, d.X)) / 45) % 8
		return ({ "E", "SE", "S", "SW", "W", "NW", "N", "NE" })[a + 1]
	end
	local function turned(p) -- only when it does not lie along the axes
		local r = p.CFrame - p.Position
		local lean, flat = math.deg(math.acos(math.clamp(math.max(math.abs(r.UpVector.Y), math.abs(r.RightVector.Y), math.abs(r.LookVector.Y)), -1, 1))), nil
		local h = if math.abs(r.RightVector.Y) < 0.7 then r.RightVector else r.LookVector
		flat = math.deg(math.atan2(h.Z, h.X)) % 90
		local s = ""
		if lean > 2 then s ..= ` leans {math.round(lean)}` end
		if flat > 2 and flat < 88 then s ..= ` turned {math.round(flat)}` end
		return s
	end
	local rp = RaycastParams.new() rp.IgnoreWater = true
	local layouts = {}
	for _, t in want do
		local L = { `@@L {t.id} {t.hash} {string.gsub(t.inst:GetFullName(), "^Workspace%.", "")} at {v(t.mid)} size {v(t.size)} foot {n1(t.lo.Y)}` }
		-- parts, seen from the middle of the thing
		local list, line = {}, {}
		for _, p in t.parts do table.insert(list, p) end
		table.sort(list, function(a, b) return a.Name .. string.format("%09.2f%09.2f%09.2f", a.Position.X + 5000, a.Position.Y + 5000, a.Position.Z + 5000) < b.Name .. string.format("%09.2f%09.2f%09.2f", b.Position.X + 5000, b.Position.Y + 5000, b.Position.Z + 5000) end)
		for i, p in list do
			if i > 24 then table.insert(line, `{#list - 24} more`) break end
			local a, b = box(p)
			local s = if #list == 1 then "" else `{p.Name} {v(p.Position - t.mid)} [{v(b - a)}]`
			if shape[p] == "Wedge" then s ..= ` slope low to {look(p.CFrame.LookVector)}` elseif shape[p] ~= "Block" and shape[p] ~= "Other" then s ..= " " .. string.lower(shape[p]) end
			s ..= turned(p)
			for _, g in p:GetChildren() do if g:IsA("SurfaceGui") then
				local text = "" for _, d in g:GetDescendants() do if d:IsA("TextLabel") or d:IsA("TextButton") then text ..= " " .. d.Text end end
				s ..= ` text"{string.sub(string.gsub(text, "%s+", " "), 2, 50)}" faces {look(p.CFrame:VectorToWorldSpace(Vector3.fromNormalId(g.Face)))}`
			end end
			if s ~= "" then table.insert(line, s) end
		end
		local made = table.concat(line, "; ")
		if #made > 60 and layouts[made] then made = `made and turned exactly as {layouts[made]}` else layouts[made] = t.id end
		if made ~= "" then table.insert(L, made) end
		-- what it touches, and the room around it
		local by, names = {}, {}
		for _, p in t.parts do for q in touch[p] do local o = thingOf[q] if o ~= t and not by[o] then by[o] = true table.insert(names, `{o.name}#{o.id}`) end end end
		table.sort(names)
		if #names > 0 then table.insert(L, "touches " .. table.concat(names, " ", 1, math.min(6, #names)) .. (if #names > 6 then ` +{#names - 6}` else "")) else table.insert(L, "touches nothing") end
		rp.FilterDescendantsInstances = t.parts
		if math.max(t.size.X, t.size.Z) < 30 then
			local room = {}
			for _, s in SIDE do
				local from = V3(t.mid.X, t.lo.Y + math.min(3, t.size.Y / 2), t.mid.Z) + s[2] * (math.abs(t.size:Dot(s[2])) / 2 - 0.05)
				local hit = workspace:Raycast(from, s[2] * 12, rp)
				if hit then table.insert(room, `{s[1]} {n1(hit.Distance)} {thingOf[hit.Instance] and thingOf[hit.Instance].name or hit.Instance.Name}`) end
			end
			local down = workspace:Raycast(V3(t.mid.X, t.lo.Y + 0.1, t.mid.Z), -up * 30, rp)
			if down then table.insert(room, `under {n1(math.max(0, down.Distance - 0.1))} {thingOf[down.Instance] and thingOf[down.Instance].name or down.Instance.Name}`) end
			local over = workspace:Raycast(V3(t.mid.X, t.hi.Y - 0.05, t.mid.Z), up * 30, rp)
			if over then table.insert(room, `over {n1(math.max(0, over.Distance - 0.05))} {thingOf[over.Instance] and thingOf[over.Instance].name or over.Instance.Name}`) end
			table.insert(L, "room: " .. table.concat(room, ", "))
		end
		print((string.gsub(table.concat(L, " | "), "\n", " ")))
	end
end
