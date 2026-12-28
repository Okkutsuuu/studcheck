-- Farm builder: place in ServerScriptService. Builds everything into Workspace.Farm
local old = workspace:FindFirstChild("Farm")
if old then old:Destroy() end

local farm = Instance.new("Model")
farm.Name = "Farm"
farm.Parent = workspace

local rng = Random.new(7)
local V, CF, rad = Vector3.new, CFrame.new, math.rad
local RGB = Color3.fromRGB
local M = Enum.Material

local C = {
	grass = RGB(92, 140, 62), dirt = RGB(125, 92, 60), soil = RGB(95, 66, 42),
	wood = RGB(150, 108, 68), darkWood = RGB(96, 66, 42), white = RGB(236, 232, 220),
	red = RGB(160, 52, 42), roof = RGB(90, 50, 40), greyRoof = RGB(75, 78, 86),
	stone = RGB(140, 138, 132), hay = RGB(215, 180, 75), metal = RGB(80, 84, 90),
	black = RGB(30, 30, 32), yellow = RGB(235, 190, 40), green = RGB(55, 120, 50),
	leaf = RGB(75, 145, 55), orange = RGB(230, 120, 35), water = RGB(60, 130, 190),
	cream = RGB(240, 222, 180), blue = RGB(75, 110, 165), glass = RGB(175, 215, 235),
}

---------------------------------------------------------------- helpers
local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or farm
	return m
end

local function setup(p, parent, name, size, cf, color, material)
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function part(parent, name, size, pos, color, material)
	local cf = typeof(pos) == "CFrame" and pos or CF(pos)
	return setup(Instance.new("Part"), parent, name, size, cf, color, material)
end

local function wedge(parent, name, size, cf, color, material)
	return setup(Instance.new("WedgePart"), parent, name, size, cf, color, material)
end

-- cylinder with its axis pointing up
local function post(parent, name, pos, height, diameter, color, material)
	local p = part(parent, name, V(height, diameter, diameter), CF(pos) * CFrame.Angles(0, 0, rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- cylinder with its axis along X
local function disc(parent, name, cf, width, diameter, color, material)
	local p = part(parent, name, V(width, diameter, diameter), cf, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, pos, diameter, color, material)
	local p = part(parent, name, V(diameter, diameter, diameter), pos, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function beam(parent, name, a, b, thickness, color, material)
	return part(parent, name, V(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
end

local function light(p, range, brightness)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = RGB(255, 220, 170)
	l.Parent = p
end

local function signText(p, text, face)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = C.darkWood
	t.Parent = gui
end

-- wall from a to b with openings {at = centre distance from a, w, bottom, top, window = bool}
local function wall(parent, name, a, b, height, thick, color, material, openings)
	openings = openings or {}
	local m = model(name, parent)
	local length = (b - a).Magnitude
	local dir = (b - a).Unit
	local function seg(n, s, e, y0, y1, th, col, mat)
		if e - s < 0.05 or y1 - y0 < 0.05 then return end
		local pos = a + dir * ((s + e) / 2) + V(0, (y0 + y1) / 2, 0)
		return part(m, n, V(e - s, y1 - y0, th), CFrame.fromMatrix(pos, dir, Vector3.yAxis), col, mat)
	end
	table.sort(openings, function(p, q) return p.at < q.at end)
	local cursor = 0
	for _, o in openings do
		local s, e = o.at - o.w / 2, o.at + o.w / 2
		seg("Wall", cursor, s, 0, height, thick, color, material)
		seg("WallBelow", s, e, 0, o.bottom, thick, color, material)
		seg("WallAbove", s, e, o.top, height, thick, color, material)
		if o.window then
			local glass = seg("Glass", s, e, o.bottom, o.top, 0.2, C.glass, M.Glass)
			glass.Transparency = 0.55
			seg("FrameBottom", s - 0.3, e + 0.3, o.bottom - 0.3, o.bottom, thick + 0.4, C.white, M.Wood)
			seg("FrameTop", s - 0.3, e + 0.3, o.top, o.top + 0.3, thick + 0.4, C.white, M.Wood)
			seg("FrameLeft", s - 0.3, s, o.bottom, o.top, thick + 0.4, C.white, M.Wood)
			seg("FrameRight", e, e + 0.3, o.bottom, o.top, thick + 0.4, C.white, M.Wood)
			seg("Mullion", o.at - 0.1, o.at + 0.1, o.bottom, o.top, 0.4, C.white, M.Wood)
		end
		cursor = e
	end
	seg("Wall", cursor, length, 0, height, thick, color, material)
	return m
end

-- gable roof with ridge running along Z
local function gableRoof(parent, cx, cz, w, d, top, rise, over, roofColor, gableColor, gableMat)
	local m = model("Roof", parent)
	local angle = math.atan(rise / (w / 2))
	local run = w / 2 + over
	local len = run / math.cos(angle)
	for _, side in { -1, 1 } do
		local y = top + rise - (run / 2) * math.tan(angle) + 0.4 / math.cos(angle)
		part(m, "RoofSlope", V(len, 0.8, d + over * 2),
			CF(cx + side * run / 2, y, cz) * CFrame.Angles(0, 0, -side * angle), roofColor, M.WoodPlanks)
	end
	part(m, "Ridge", V(1.2, 0.8, d + over * 2 + 0.2), V(cx, top + rise + 0.8, cz), C.darkWood, M.Wood)
	if gableColor then
		for _, z in { cz - d / 2, cz + d / 2 } do
			for _, side in { -1, 1 } do
				wedge(m, "Gable", V(1, rise, w / 2),
					CF(cx + side * w / 4, top + rise / 2, z) * CFrame.Angles(0, rad(-90 * side), 0), gableColor, gableMat)
			end
		end
	end
	return m
end

local function fence(parent, a, b, height, color)
	local m = model("FenceSection", parent)
	local n = math.max(1, math.ceil((b - a).Magnitude / 6))
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		part(m, "Post", V(0.8, height, 0.8), p + V(0, height / 2, 0), color, M.Wood)
	end
	for _, f in { 0.45, 0.8 } do
		beam(m, "Rail", a + V(0, height * f, 0), b + V(0, height * f, 0), 0.4, color, M.Wood)
	end
end

local function hayBale(parent, cf)
	local m = model("HayBale", parent)
	part(m, "Hay", V(5, 3, 3), cf, C.hay, M.Grass)
	for _, x in { -1.4, 1.4 } do
		part(m, "Twine", V(0.25, 3.1, 3.1), cf * CF(x, 0, 0), C.darkWood, M.Fabric)
	end
end

local function crate(parent, pos, produceColor)
	local m = model("ProduceCrate", parent)
	part(m, "Bottom", V(3, 0.3, 2.4), pos + V(0, 0.15, 0), C.wood, M.WoodPlanks)
	for _, z in { -1.1, 1.1 } do
		part(m, "Side", V(3, 1.1, 0.2), pos + V(0, 0.85, z), C.wood, M.WoodPlanks)
	end
	for _, x in { -1.4, 1.4 } do
		part(m, "End", V(0.2, 1.1, 2), pos + V(x, 0.85, 0), C.wood, M.WoodPlanks)
	end
	for i = -1, 1 do
		for _, z in { -0.5, 0.5 } do
			ball(m, "Produce", pos + V(i * 0.85, 1.2, z), 0.9, produceColor)
		end
	end
end

---------------------------------------------------------------- ground and paths
local ground = model("Ground")
part(ground, "Grass", V(370, 4, 370), V(-20, -2, 25), C.grass, M.Grass)
part(ground, "MainPath", V(12, 0.2, 196), V(0, 0.1, 62), C.dirt, M.Ground)
part(ground, "YardPath", V(150, 0.18, 10), V(-18, 0.09, -26), C.dirt, M.Ground)
part(ground, "Road", V(370, 0.22, 18), V(-20, 0.11, 169), C.stone, M.Pebble)

---------------------------------------------------------------- farmhouse
do
	local house = model("Farmhouse")
	local x0, x1, z0, z1, H = -100, -60, -68, -38, 13
	local fy = 0.6
	part(house, "Floor", V(40, fy, 30), V(-80, fy / 2, -53), C.wood, M.WoodPlanks)

	local function win(at) return { at = at, w = 6, bottom = 4, top = 9, window = true } end
	wall(house, "FrontWall", V(x0, 0, z1), V(x1, 0, z1), H, 1, C.cream, M.WoodPlanks,
		{ win(5), { at = 14, w = 6, bottom = 0, top = 10 }, win(31) })
	wall(house, "BackWall", V(x0, 0, z0), V(x1, 0, z0), H, 1, C.cream, M.WoodPlanks, { win(11), win(31) })
	wall(house, "LeftWall", V(x0, 0, z0), V(x0, 0, z1), H, 1, C.cream, M.WoodPlanks, { win(19) })
	wall(house, "RightWall", V(x1, 0, z0), V(x1, 0, z1), H, 1, C.cream, M.WoodPlanks, { win(15) })
	wall(house, "Partition", V(-77, 0, z0), V(-77, 0, z1), H, 0.6, C.white, M.SmoothPlastic,
		{ { at = 22, w = 6, bottom = 0, top = 10 } })
	gableRoof(house, -80, -53, 40, 30, H, 10, 2, C.roof, C.cream, M.WoodPlanks)

	-- front door, standing open inwards (hinged on the left side of the doorway)
	local door = model("FrontDoor", house)
	part(door, "Door", V(0.4, 9.2, 5.6), V(-88.6, fy + 4.6, z1 - 3.3), C.red, M.Wood)
	ball(door, "Knob", V(-88.2, 5, z1 - 5.4), 0.5, C.yellow, M.Metal)

	local porch = model("Porch", house)
	part(porch, "Deck", V(16, 0.4, 6), V(-86, 0.2, -34.5), C.darkWood, M.WoodPlanks)
	for _, x in { -93, -79 } do
		part(porch, "PorchPost", V(0.8, 11, 0.8), V(x, 5.9, -32.2), C.white, M.Wood)
	end
	part(porch, "Awning", V(17, 0.5, 7), CF(-86, 11.8, -34.5) * CFrame.Angles(rad(10), 0, 0), C.roof, M.WoodPlanks)

	local chimney = model("Chimney", house)
	part(chimney, "Stack", V(4, 16, 4), V(-93, 20, -61), C.red, M.Brick)
	part(chimney, "Cap", V(5, 0.8, 5), V(-93, 28.4, -61), C.stone, M.Concrete)

	-- kitchen
	local kitchen = model("Kitchen", house)
	local counter = model("Counter", kitchen)
	part(counter, "Cabinets", V(12, 3.4, 3), V(-90, fy + 1.7, -66), C.blue, M.Wood)
	part(counter, "Worktop", V(12.2, 0.4, 3.3), V(-90, fy + 3.6, -65.9), C.white, M.Marble)
	for x = -94.5, -85.5, 3 do
		part(counter, "Handle", V(1, 0.2, 0.2), V(x, fy + 2.7, -64.4), C.metal, M.Metal)
	end
	part(counter, "SinkBasin", V(3, 0.1, 2), V(-89, fy + 3.85, -65.8), C.metal, M.Metal)
	post(counter, "Tap", V(-89, fy + 4.5, -67), 1.4, 0.3, C.metal, M.Metal)
	part(counter, "Spout", V(0.3, 0.3, 1.2), V(-89, fy + 5.2, -66.5), C.metal, M.Metal)

	local stove = model("Stove", kitchen)
	part(stove, "Body", V(4, 3.8, 3), V(-81.8, fy + 1.9, -66), C.black, M.Metal)
	part(stove, "OvenWindow", V(2.8, 1.8, 0.1), V(-81.8, fy + 1.8, -64.45), C.glass, M.Glass)
	for _, x in { -82.8, -80.8 } do
		for _, z in { -66.7, -65.3 } do
			post(stove, "Burner", V(x, fy + 3.85, z), 0.15, 1.1, C.metal, M.Metal)
		end
	end
	post(stove, "Pot", V(-82.8, fy + 4.55, -66.7), 1.3, 1.6, C.red, M.Metal)

	local fridge = model("Fridge", kitchen)
	part(fridge, "Body", V(3, 8, 3.5), V(-97.8, fy + 4, -65.6), C.white)
	part(fridge, "Divider", V(0.1, 0.15, 3.5), V(-96.25, fy + 5.2, -65.6), C.metal)
	part(fridge, "Handle", V(0.3, 2, 0.3), V(-96.15, fy + 3.8, -64.4), C.metal, M.Metal)

	local shelf = model("Shelf", kitchen)
	part(shelf, "Board", V(8, 0.3, 1.4), V(-81.5 - 10, fy + 9.6, -66.8), C.darkWood, M.Wood)
	for i = 0, 4 do
		post(shelf, "Jar", V(-94.5 + i * 1.5, fy + 10.35, -66.8), 1.2, 0.9, i % 2 == 0 and C.orange or C.green, M.Glass)
	end

	part(kitchen, "Rug", V(11, 0.1, 9), V(-89, fy + 0.05, -52), C.red, M.Fabric)
	local tbl = model("DiningTable", kitchen)
	part(tbl, "Top", V(8, 0.4, 5), V(-90, fy + 3, -52), C.darkWood, M.Wood)
	for _, x in { -93.5, -86.5 } do
		for _, z in { -54, -50 } do
			part(tbl, "Leg", V(0.5, 2.8, 0.5), V(x, fy + 1.4, z), C.darkWood, M.Wood)
		end
	end
	for _, x in { -92, -88 } do
		post(tbl, "Plate", V(x, fy + 3.3, -52), 0.15, 1.6, C.white)
	end
	ball(tbl, "Apple", V(-90, fy + 3.6, -52), 0.8, C.red)
	for _, x in { -92, -88 } do
		for _, side in { -1, 1 } do
			local chair = model("Chair", kitchen)
			local z = -52 + side * 3.8
			local s = Instance.new("Seat")
			setup(s, chair, "Seat", V(2.2, 0.4, 2.2), CF(x, fy + 1.9, z) * CFrame.Angles(0, side == 1 and 0 or math.pi, 0), C.wood, M.Wood)
			part(chair, "Back", V(2.2, 2.6, 0.3), V(x, fy + 3.3, z + side * 1.1), C.wood, M.Wood)
			for _, dx in { -0.9, 0.9 } do
				for _, dz in { -0.9, 0.9 } do
					part(chair, "Leg", V(0.3, 1.7, 0.3), V(x + dx, fy + 0.85, z + dz), C.wood, M.Wood)
				end
			end
		end
	end

	-- bedroom
	local bedroom = model("Bedroom", house)
	local bed = model("Bed", bedroom)
	part(bed, "Frame", V(8, 1.4, 11), V(-66, fy + 0.7, -61.8), C.darkWood, M.Wood)
	part(bed, "Mattress", V(7.4, 0.9, 10.4), V(-66, fy + 1.85, -61.8), C.white, M.Fabric)
	part(bed, "Blanket", V(7.6, 0.4, 7), V(-66, fy + 2.45, -60), C.blue, M.Fabric)
	for _, x in { -67.8, -64.2 } do
		part(bed, "Pillow", V(3, 0.7, 2), V(x, fy + 2.6, -65.6), C.cream, M.Fabric)
	end
	part(bed, "Headboard", V(8, 4.5, 0.5), V(-66, fy + 2.25, -67.2), C.darkWood, M.Wood)

	local stand = model("Nightstand", bedroom)
	part(stand, "Cabinet", V(2.5, 2.4, 2.5), V(-72, fy + 1.2, -66), C.wood, M.Wood)
	post(stand, "LampBase", V(-72, fy + 3.1, -66), 1.4, 0.4, C.metal, M.Metal)
	light(post(stand, "LampShade", V(-72, fy + 4.3, -66), 1.2, 1.8, C.yellow, M.Neon), 14, 1)

	local wardrobe = model("Wardrobe", bedroom)
	part(wardrobe, "Body", V(7, 9, 3), V(-72.5, fy + 4.5, -40), C.darkWood, M.Wood)
	part(wardrobe, "Seam", V(0.15, 8.4, 0.1), V(-72.5, fy + 4.5, -41.55), C.black)
	for _, x in { -73, -72 } do
		ball(wardrobe, "Knob", V(x, fy + 4.5, -41.7), 0.4, C.yellow, M.Metal)
	end

	local dresser = model("Dresser", bedroom)
	part(dresser, "Body", V(2.5, 3.6, 6), V(-61.8, fy + 1.8, -47), C.wood, M.Wood)
	for y = 0.8, 2.8, 1 do
		part(dresser, "DrawerHandle", V(0.2, 0.2, 1.6), V(-63.15, fy + y, -47), C.metal, M.Metal)
	end
	part(dresser, "Mirror", V(0.2, 3.5, 3.5), V(-60.7, fy + 5.6, -47), C.glass, M.Glass).Reflectance = 0.5

	part(bedroom, "Rug", V(9, 0.1, 7), V(-68, fy + 0.05, -50), C.cream, M.Fabric)
	part(bedroom, "ToyChest", V(5, 2, 2.5), V(-66, fy + 1, -54.8), C.red, M.Wood)

	for _, x in { -89, -68.5 } do
		local lamp = model("CeilingLamp", house)
		part(lamp, "Cord", V(0.15, 4, 0.15), V(x, H + 1, -53), C.black)
		light(ball(lamp, "Bulb", V(x, H - 1.5, -53), 1.2, C.cream, M.Neon), 28, 1.2)
	end
	part(house, "CeilingBeam", V(40, 0.6, 0.8), V(-80, H, -53), C.darkWood, M.Wood)
end

---------------------------------------------------------------- barn
do
	local barn = model("Barn")
	local x0, x1, z0, z1, H = 12, 60, -96, -40, 19
	part(barn, "Floor", V(48, 0.3, 56), V(36, 0.15, -68), C.dirt, M.Ground)
	local function win(at, b) return { at = at, w = 5, bottom = b, top = b + 4, window = true } end
	wall(barn, "FrontWall", V(x0, 0, z1), V(x1, 0, z1), H, 1, C.red, M.WoodPlanks,
		{ { at = 24, w = 18, bottom = 0, top = 15 } })
	wall(barn, "BackWall", V(x0, 0, z0), V(x1, 0, z0), H, 1, C.red, M.WoodPlanks, { win(12, 13), win(36, 13) })
	wall(barn, "LeftWall", V(x0, 0, z0), V(x0, 0, z1), H, 1, C.red, M.WoodPlanks, { win(8, 5), win(25, 5), win(42, 5) })
	wall(barn, "RightWall", V(x1, 0, z0), V(x1, 0, z1), H, 1, C.red, M.WoodPlanks, { win(14, 5), win(42, 5) })
	gableRoof(barn, 36, -68, 48, 56, H, 14, 2, C.greyRoof, C.red, M.WoodPlanks)

	-- big doors swung open
	for _, side in { -1, 1 } do
		local d = model("BarnDoor", barn)
		local x = 36 + side * 13.6
		local z = z1 + 0.9
		part(d, "Panel", V(9, 15, 0.5), V(x, 7.7, z), C.darkWood, M.WoodPlanks)
		for _, s in { -1, 1 } do
			beam(d, "Brace", V(x - 4.2, 7.7 - 7 * s, z + 0.35), V(x + 4.2, 7.7 + 7 * s, z + 0.35), 0.4, C.white, M.Wood)
		end
		for _, y in { 0.6, 14.8 } do
			part(d, "Trim", V(9, 0.6, 0.3), V(x, y, z + 0.35), C.white, M.Wood)
		end
	end

	-- stables along the left wall
	local stables = model("Stables", barn)
	for i = 0, 2 do
		local stall = model("Stall" .. (i + 1), stables)
		local za = z0 + 0.5 + i * 14
		local zb = za + 14
		for _, y in { 1.5, 3, 4.5 } do
			part(stall, "SideBoard", V(14, 1, 0.5), V(19.5, y, zb), C.wood, M.WoodPlanks)
			part(stall, "FrontBoard", V(0.5, 1, 4), V(26.5, y, za + 2), C.wood, M.WoodPlanks)
			part(stall, "FrontBoard", V(0.5, 1, 4), V(26.5, y, zb - 2), C.wood, M.WoodPlanks)
		end
		for _, z in { za + 4, zb - 4, zb } do
			part(stall, "Post", V(0.9, 5.6, 0.9), V(26.5, 2.8, z), C.darkWood, M.Wood)
		end
		part(stall, "Straw", V(13, 0.2, 13), V(19.5, 0.4, za + 7), C.hay, M.Grass)
		part(stall, "Trough", V(2, 1.6, 6), V(13.6, 1.1, za + 7), C.darkWood, M.Wood)
		part(stall, "Feed", V(1.6, 0.3, 5.6), V(13.6, 2, za + 7), C.hay, M.Grass)
	end

	local horse = model("Horse", stables)
	local hc, hz = RGB(120, 76, 45), -75
	part(horse, "Body", V(6, 3, 2.8), V(20, 4.3, hz), hc)
	for _, dx in { -2.4, 2.4 } do
		for _, dz in { -0.9, 0.9 } do
			part(horse, "Leg", V(0.8, 2.6, 0.8), V(20 + dx, 1.6, hz + dz), hc)
			part(horse, "Hoof", V(0.9, 0.5, 0.9), V(20 + dx, 0.55, hz + dz), C.black)
		end
	end
	part(horse, "Neck", V(1.6, 3.6, 1.6), CF(23, 6.3, hz) * CFrame.Angles(0, 0, rad(-30)), hc)
	part(horse, "Head", V(3, 1.6, 1.6), V(24.6, 8, hz), hc)
	part(horse, "Mane", V(0.5, 3.6, 0.5), CF(22.3, 6.8, hz) * CFrame.Angles(0, 0, rad(-30)), C.black)
	for _, dz in { -0.5, 0.5 } do
		part(horse, "Ear", V(0.4, 0.9, 0.4), V(23.7, 9.2, hz + dz), hc)
		ball(horse, "Eye", V(25, 8.3, hz + dz * 1.6), 0.35, C.black)
	end
	part(horse, "Tail", V(0.6, 3, 0.8), CF(16.6, 3.8, hz) * CFrame.Angles(0, 0, rad(-20)), C.black)

	-- hay loft over the back of the barn (top surface at y = 11.5)
	local loft = model("Loft", barn)
	part(loft, "LoftFloor", V(47, 0.8, 20), V(36, 11.1, -85.5), C.wood, M.WoodPlanks)
	for _, x in { 26.5, 36, 50 } do
		part(loft, "Support", V(1, 10.7, 1), V(x, 5.35, -76), C.darkWood, M.Wood)
	end
	-- railing with a gap for the ladder (x 40 to 46)
	for _, r in { { 12.5, 40 }, { 46, 59.5 } } do
		fence(loft, V(r[1], 11.5, -75.8), V(r[2], 11.5, -75.8), 3, C.darkWood)
	end

	local ladder = model("Ladder", barn)
	local truss = Instance.new("TrussPart")
	setup(truss, ladder, "ClimbableLadder", V(2, 14, 2), CF(43, 7.3, -74.5), C.darkWood, M.Wood)

	for i = 0, 3 do
		hayBale(loft, CF(16 + i * 5.4, 13, -93))
	end
	for i = 0, 2 do
		hayBale(loft, CF(19 + i * 5.4, 16, -93))
		hayBale(loft, CF(42 + i * 5.4, 13, -92))
	end
	for i = 0, 2 do
		hayBale(barn, CF(56, 1.8, -88 + i * 5.4) * CFrame.Angles(0, rad(90), 0))
	end
	hayBale(barn, CF(56, 4.8, -85) * CFrame.Angles(0, rad(90), 0))
	hayBale(barn, CF(52, 1.8, -52) * CFrame.Angles(0, rad(25), 0))

	for _, z in { -54, -82 } do
		local lamp = model("Lantern", barn)
		local y = z < -75 and 9.6 or 17
		part(lamp, "Chain", V(0.15, (z < -75 and 1.4 or 8), 0.15), V(36, y + (z < -75 and 0.7 or 4), z), C.black, M.Metal)
		light(part(lamp, "Lamp", V(1, 1.4, 1), V(36, y - 0.5, z), C.yellow, M.Neon), 30, 1.3)
	end
end

---------------------------------------------------------------- chicken coop
do
	local coop = model("ChickenCoop")
	local house = model("CoopHouse", coop)
	part(house, "Floor", V(14, 0.6, 10), V(96, 2.7, -70), C.wood, M.WoodPlanks)
	for _, x in { 89.8, 102.2 } do
		for _, z in { -74.2, -65.8 } do
			part(house, "Stilt", V(0.8, 2.4, 0.8), V(x, 1.2, z), C.darkWood, M.Wood)
		end
	end
	wall(house, "Front", V(89, 3, -65), V(103, 3, -65), 6, 0.5, C.white, M.WoodPlanks,
		{ { at = 4, w = 3, bottom = 0, top = 3.5 }, { at = 10, w = 3, bottom = 2, top = 4, window = true } })
	wall(house, "Back", V(89, 3, -75), V(103, 3, -75), 6, 0.5, C.white, M.WoodPlanks)
	wall(house, "Left", V(89, 3, -75), V(89, 3, -65), 6, 0.5, C.white, M.WoodPlanks)
	wall(house, "Right", V(103, 3, -75), V(103, 3, -65), 6, 0.5, C.white, M.WoodPlanks)
	gableRoof(house, 96, -70, 14, 10, 9, 4, 1, C.red, C.white, M.WoodPlanks)
	beam(house, "Ramp", V(93, 2.8, -65), V(93, 0.1, -60), 0.4, C.darkWood, M.Wood).Size = V(2.8, 0.3, 5.8)
	for i = 0, 2 do
		local x = 92 + i * 4
		part(house, "NestBox", V(3, 1.2, 2.5), V(x, 3.6, -73.4), C.darkWood, M.Wood)
		part(house, "NestStraw", V(2.6, 0.3, 2.1), V(x, 4.3, -73.4), C.hay, M.Grass)
		ball(house, "Egg", V(x, 4.7, -73.4), 0.7, C.cream)
	end

	local run = model("Run", coop)
	fence(run, V(82, 0, -78), V(114, 0, -78), 4, C.wood)
	fence(run, V(82, 0, -78), V(82, 0, -44), 4, C.wood)
	fence(run, V(114, 0, -78), V(114, 0, -44), 4, C.wood)
	fence(run, V(82, 0, -44), V(94, 0, -44), 4, C.wood)
	fence(run, V(102, 0, -44), V(114, 0, -44), 4, C.wood)
	part(run, "Feeder", V(5, 0.7, 1.4), V(108, 0.35, -55), C.metal, M.Metal)

	for i, p in { V(87, 0, -52), V(95, 0, -50), V(104, 0, -57), V(109, 0, -68), V(100, 0, -47), V(86, 0, -64) } do
		local hen = model("Chicken" .. i, coop)
		local cf = CF(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		local col = i % 3 == 0 and RGB(160, 95, 50) or C.white
		part(hen, "Body", V(1.2, 1.1, 1.7), cf * CF(0, 1.2, 0), col)
		part(hen, "Head", V(0.8, 0.9, 0.7), cf * CF(0, 2.1, -0.8), col)
		part(hen, "Beak", V(0.3, 0.25, 0.4), cf * CF(0, 2.05, -1.3), C.orange)
		part(hen, "Comb", V(0.2, 0.35, 0.5), cf * CF(0, 2.7, -0.8), C.red)
		part(hen, "Tail", V(0.8, 0.8, 0.5), cf * CF(0, 1.7, 0.95), col)
		for _, x in { -0.3, 0.3 } do
			part(hen, "Leg", V(0.15, 0.7, 0.15), cf * CF(x, 0.35, 0), C.orange)
		end
	end
end

---------------------------------------------------------------- fields
local function field(name, x0, x1, z0, z1, gateX, crop)
	local f = model(name)
	part(f, "TilledEarth", V(x1 - x0 - 4, 0.2, z1 - z0 - 4), V((x0 + x1) / 2, 0.1, (z0 + z1) / 2), C.dirt, M.Ground)
	local fm = model("Fence", f)
	fence(fm, V(x0, 0, z0), V(gateX - 5, 0, z0), 4, C.white)
	fence(fm, V(gateX + 5, 0, z0), V(x1, 0, z0), 4, C.white)
	fence(fm, V(x0, 0, z1), V(x1, 0, z1), 4, C.white)
	fence(fm, V(x0, 0, z0), V(x0, 0, z1), 4, C.white)
	fence(fm, V(x1, 0, z0), V(x1, 0, z1), 4, C.white)

	local row = 0
	for x = x0 + 6, x1 - 6, 7 do
		row += 1
		local r = model("CropRow" .. row, f)
		part(r, "Ridge", V(3, 0.6, z1 - z0 - 10), V(x, 0.3, (z0 + z1) / 2), C.soil, M.Ground)
		for z = z0 + 7, z1 - 7, 3.5 do
			crop(r, V(x + rng:NextNumber(-0.3, 0.3), 0.6, z), row)
		end
	end
end

field("WheatField", -105, -14, 4, 95, -55, function(r, p)
	for _, o in { V(-0.6, 0, -0.4), V(0.5, 0, 0.1), V(-0.1, 0, 0.7) } do
		local h = rng:NextNumber(2.2, 3)
		part(r, "Stalk", V(0.2, h, 0.2), p + o + V(0, h / 2, 0), C.hay, M.Grass).CanCollide = false
		part(r, "Ear", V(0.45, 0.9, 0.45), p + o + V(0, h + 0.3, 0), C.yellow, M.Grass).CanCollide = false
	end
end)

field("VegetableField", 14, 98, 14, 95, 55, function(r, p, row)
	local kind = row % 3
	if kind == 0 then -- carrots
		ball(r, "CarrotTop", p + V(0, 0.1, 0), 0.8, C.orange)
		for _, a in { -25, 0, 25 } do
			part(r, "CarrotLeaf", V(0.2, 1.4, 0.2), CF(p + V(0, 0.9, 0)) * CFrame.Angles(0, 0, rad(a)), C.leaf, M.Grass).CanCollide = false
		end
	elseif kind == 1 then -- cabbages
		ball(r, "Cabbage", p + V(0, 0.6, 0), 1.6, RGB(140, 190, 100), M.Grass)
		part(r, "OuterLeaves", V(2.2, 0.3, 2.2), CF(p + V(0, 0.2, 0)) * CFrame.Angles(0, rad(45), 0), C.leaf, M.Grass)
	else -- pumpkins
		ball(r, "Pumpkin", p + V(0, 0.8, 0), rng:NextNumber(1.4, 2.1), C.orange)
		part(r, "PumpkinStem", V(0.3, 0.7, 0.3), p + V(0, 1.8, 0), C.green, M.Wood)
	end
end)

---------------------------------------------------------------- windmill
do
	local mill = model("Windmill")
	local bx, bz = -145, -45
	for i = 0, 5 do
		post(mill, "TowerSection" .. (i + 1), V(bx, 4 + i * 8, bz), 8, 22 - i * 2,
			i % 2 == 0 and C.white or C.cream, M.Brick)
	end
	part(mill, "Door", V(5, 8, 0.6), V(bx, 4, bz + 11), C.darkWood, M.WoodPlanks)
	for _, y in { 20, 34 } do
		part(mill, "Window", V(2.5, 3, 0.6), V(bx, y, bz + (y == 20 and 9.1 or 7.1)), C.glass, M.Glass)
	end
	post(mill, "CapBase", V(bx, 49, bz), 2, 15, C.darkWood, M.Wood)
	for i = 0, 3 do
		post(mill, "Cap", V(bx, 51 + i * 2, bz), 2, 13 - i * 3, C.red, M.WoodPlanks)
	end
	local hub = V(bx, 48, bz + 10)
	part(mill, "Axle", V(2, 2, 5), V(bx, 48, bz + 7.5), C.metal, M.Metal)

	local rotor = model("Rotor", mill)
	local core = disc(rotor, "Hub", CF(hub) * CFrame.Angles(0, rad(90), 0), 2, 4, C.darkWood, M.Wood)
	rotor.PrimaryPart = core
	for i = 0, 3 do
		local cf = CF(hub) * CFrame.Angles(0, 0, rad(i * 90 + 45))
		part(rotor, "Spar", V(0.8, 28, 0.6), cf * CF(0, 14, 0.8), C.darkWood, M.Wood)
		part(rotor, "Sail", V(5, 20, 0.2), cf * CF(2.9, 17, 0.8), C.white, M.Fabric)
		for y = 7, 27, 4 do
			part(rotor, "Slat", V(5.6, 0.35, 0.4), cf * CF(2.8, y, 1), C.wood, M.Wood)
		end
	end
	task.spawn(function()
		local base = rotor:GetPivot()
		local angle = 0
		while rotor.Parent do
			angle = (angle + task.wait() * 0.5) % (math.pi * 2)
			rotor:PivotTo(CF(base.Position) * CFrame.Angles(0, 0, angle) * base.Rotation)
		end
	end)
end

---------------------------------------------------------------- tractor
do
	local t = model("Tractor")
	local o = CF(30, 0, -14) * CFrame.Angles(0, rad(-70), 0) -- front is local +Z
	local function p(name, size, offset, color, mat)
		return part(t, name, size, o * offset, color, mat)
	end
	p("Chassis", V(3.6, 1.4, 10), CF(0, 2.8, 0.5), C.metal, M.Metal)
	p("Hood", V(3.4, 2.4, 5), CF(0, 4.7, 3), C.green)
	p("Grille", V(2.8, 1.8, 0.2), CF(0, 4.6, 5.6), C.black, M.DiamondPlate)
	for _, x in { -1.1, 1.1 } do
		p("Headlight", V(0.6, 0.6, 0.2), CF(x, 5.4, 5.65), C.cream, M.Neon)
	end
	p("Exhaust", V(0.5, 3.4, 0.5), CF(1.1, 7.5, 2.5), C.black, M.Metal)
	p("CabFloor", V(4.6, 0.5, 4.6), CF(0, 3.8, -2), C.green)
	setup(Instance.new("Seat"), t, "DriverSeat", V(2, 0.5, 2), o * CF(0, 4.9, -2.8), C.black, M.Fabric)
	p("SeatBase", V(1.4, 0.6, 1.4), CF(0, 4.35, -2.8), C.metal, M.Metal)
	p("SeatBack", V(2, 2.2, 0.4), CF(0, 6, -4), C.black, M.Fabric)
	p("Dashboard", V(3, 1.8, 0.6), CF(0, 5, 0.2), C.green)
	beam(t, "SteeringColumn", (o * CF(0, 5.4, 0)).Position, (o * CF(0, 6.4, -0.9)).Position, 0.25, C.black, M.Metal)
	disc(t, "SteeringWheel", o * CF(0, 6.5, -1) * CFrame.Angles(0, rad(90), 0) * CFrame.Angles(0, 0, rad(-40)), 0.25, 1.6, C.black)
	for _, x in { -2.1, 2.1 } do
		for _, z in { -4, 0 } do
			p("CabPost", V(0.3, 6, 0.3), CF(x, 7, z), C.black, M.Metal)
		end
		p("Fender", V(2, 0.4, 5.4), CF(x * 1.55, 6.8, -2.5), C.green)
	end
	p("CabRoof", V(5, 0.5, 5), CF(0, 10.2, -2), C.yellow)
	for _, w in { { x = 3.4, z = -2.5, d = 6.4, wd = 1.8 }, { x = 2.8, z = 4, d = 3.6, wd = 1.2 } } do
		for _, s in { -1, 1 } do
			disc(t, "Tire", o * CF(s * w.x, w.d / 2, w.z), w.wd, w.d, C.black, M.Rubber)
			disc(t, "Rim", o * CF(s * w.x, w.d / 2, w.z), w.wd + 0.2, w.d * 0.5, C.yellow, M.Metal)
		end
		p("Axle", V(w.x * 2, 0.6, 0.6), CF(0, w.d / 2, w.z), C.metal, M.Metal)
	end
end

---------------------------------------------------------------- well
do
	local well = model("Well")
	local c = V(-35, 0, -10)
	for layer = 0, 2 do
		for i = 0, 11 do
			local a = rad(i * 30 + layer * 15)
			local cf = CF(c) * CFrame.Angles(0, a, 0) * CF(0, 0.6 + layer * 1.2, -3.6)
			part(well, "Stone", V(2, 1.18, 1.1), cf, C.stone, M.Cobblestone)
		end
	end
	post(well, "Water", c + V(0, 1.4, 0), 0.2, 6.4, C.water, M.Glass)
	for _, x in { -3.8, 3.8 } do
		part(well, "RoofPost", V(0.7, 9, 0.7), c + V(x, 4.5, 0), C.darkWood, M.Wood)
	end
	disc(well, "Winch", CF(c + V(0, 7, 0)), 8.6, 0.8, C.wood, M.Wood)
	part(well, "CrankArm", V(0.3, 1.6, 0.3), c + V(4.45, 6.4, 0), C.metal, M.Metal)
	part(well, "CrankHandle", V(1, 0.3, 0.3), c + V(4.95, 5.7, 0), C.metal, M.Metal)
	part(well, "Rope", V(0.15, 2.6, 0.15), c + V(0, 5.5, 0), C.cream, M.Fabric)
	post(well, "Bucket", c + V(0, 3.6, 0), 1.3, 1.6, C.wood, M.WoodPlanks)
	gableRoof(well, c.X, c.Z, 9, 6, 9, 2.6, 0.8, C.roof, C.wood, M.WoodPlanks)
end

---------------------------------------------------------------- farm shop stand
do
	local shop = model("FarmShopStand")
	local cx, cz = -24, 148
	part(shop, "Deck", V(20, 0.4, 10), V(cx, 0.2, cz), C.wood, M.WoodPlanks)
	part(shop, "Counter", V(18, 3, 2), V(cx, 1.9, cz + 3), C.wood, M.WoodPlanks)
	part(shop, "CounterTop", V(18.6, 0.4, 3), V(cx, 3.6, cz + 3), C.darkWood, M.Wood)
	part(shop, "BackShelf", V(18, 0.4, 2), V(cx, 3, cz - 3.5), C.darkWood, M.Wood)
	for _, x in { -9.5, 9.5 } do
		part(shop, "Post", V(0.6, 9.5, 0.6), V(cx + x, 4.75, cz + 4.5), C.white, M.Wood)
		part(shop, "Post", V(0.6, 11, 0.6), V(cx + x, 5.5, cz - 4.5), C.white, M.Wood)
		part(shop, "ShelfLeg", V(0.5, 2.8, 1.8), V(cx + x * 0.9, 1.8, cz - 3.5), C.darkWood, M.Wood)
	end
	for i = 0, 9 do
		part(shop, "AwningStripe", V(2, 0.4, 11), CF(cx - 9 + i * 2, 10.4, cz) * CFrame.Angles(rad(9.5), 0, 0),
			i % 2 == 0 and C.red or C.white, M.Fabric)
	end
	local sign = part(shop, "Sign", V(12, 2.4, 0.4), V(cx, 11.2, cz + 5.7), C.cream, M.Wood)
	signText(sign, "FARM SHOP")
	for i, col in { C.red, C.orange, C.green, C.yellow } do
		crate(shop, V(cx - 10 + i * 4, 3.8, cz + 3), col)
		crate(shop, V(cx - 10 + i * 4, 3.2, cz - 3.5), col)
	end
	part(shop, "CashBox", V(1.6, 1, 1.2), V(cx + 8.2, 4.3, cz + 3), C.metal, M.Metal)
end

---------------------------------------------------------------- trees
local trees = model("Trees")
for i, p in {
	V(-170, 0, 40), V(-150, 0, 95), V(-175, 0, 130), V(-120, 0, 135), V(130, 0, 30), V(140, 0, 90),
	V(120, 0, 135), V(135, 0, -110), V(80, 0, -120), V(-40, 0, -115), V(-120, 0, -110), V(-175, 0, -100),
} do
	local t = model("Tree" .. i, trees)
	post(t, "Trunk", p + V(0, 5, 0), 10, 2.4, C.darkWood, M.Wood)
	ball(t, "Leaves", p + V(0, 12, 0), 11, C.leaf, M.Grass)
	ball(t, "Leaves", p + V(3, 10, 1), 7, C.green, M.Grass)
	ball(t, "Leaves", p + V(-2.5, 11, -2), 8, C.leaf, M.Grass)
end

print("Farm built!")
