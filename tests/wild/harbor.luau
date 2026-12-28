-- Fishing Harbor builder. Runs once from ServerScriptService.
-- Sea level is raised so the harbor sits on top of a default Baseplate.

local OFFSET = Vector3.new(0, 14.2, 0)

local old = workspace:FindFirstChild("FishingHarbor")
if old then
	old:Destroy()
end

local harbor = Instance.new("Model")
harbor.Name = "FishingHarbor"

local V, CF, ANG, RAD = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local rgb = Color3.fromRGB
local M = Enum.Material

local STONE, STONE_DARK = rgb(130, 128, 122), rgb(95, 94, 90)
local WOOD, WOOD_DARK, WOOD_LIGHT = rgb(140, 100, 62), rgb(90, 62, 40), rgb(178, 138, 92)
local WHITE, RED, BLUE = rgb(236, 234, 226), rgb(178, 50, 42), rgb(40, 88, 140)
local IRON, ROPE = rgb(45, 47, 50), rgb(196, 170, 120)
local GLASS = rgb(170, 215, 235)

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or harbor
	return m
end

local function make(parent, name, size, cf, color, material, className)
	local p = Instance.new(className or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf + OFFSET
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function wedge(parent, name, size, cf, color, material)
	return make(parent, name, size, cf, color, material, "WedgePart")
end

-- vertical cylinder; cf is its centre
local function cyl(parent, name, height, diameter, cf, color, material)
	local p = make(parent, name, V(height, diameter, diameter), cf * ANG(0, 0, RAD(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, diameter, cf, color, material)
	local p = make(parent, name, V(diameter, diameter, diameter), cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function beam(parent, name, a, b, thickness, color, material)
	local p = make(parent, name, V(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
	p.CanCollide = false
	return p
end

local function glass(parent, name, size, cf)
	local p = make(parent, name, size, cf, GLASS, M.Glass)
	p.Transparency = 0.55
	return p
end

local function light(part, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 214, 150)
	l.Range = range
	l.Brightness = brightness
	l.Parent = part
end

-- the text faces the part's local -Z
local function label(part, text, textColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = textColor or WHITE
	t.Text = text
	t.Parent = gui
end

---------------------------------------------------------------- Sea
do
	local sea = model("Sea")
	make(sea, "Seabed", V(340, 2, 170), CF(0, -13, -85), rgb(160, 145, 110), M.Sand)
	local water = make(sea, "Water", V(340, 12, 170), CF(0, -6, -85), rgb(36, 108, 140), M.Glass)
	water.Transparency = 0.45
	water.CanCollide = false
	water.CastShadow = false
end

---------------------------------------------------------------- Quay
do
	local quay = model("StoneQuay")
	make(quay, "Foundation", V(220, 17.6, 110), CF(0, -5.2, 55), STONE_DARK, M.Cobblestone)
	make(quay, "Paving", V(220, 0.4, 107), CF(0, 3.8, 56.5), STONE, M.Cobblestone)
	for i = 0, 43 do
		local x = -107.5 + i * 5
		make(quay, "CopingStone", V(4.9, 0.4, 3), CF(x, 3.8, 1.5), rgb(165, 162, 152), M.Slate)
	end
	for _, x in ipairs({-95, -75, -55, -35, -15, 15, 35, 55, 95}) do
		local b = model("QuayBollard", quay)
		cyl(b, "Post", 1.8, 1.2, CF(x, 4.9, 1.8), IRON, M.Metal)
		cyl(b, "Cap", 0.4, 1.7, CF(x, 6, 1.8), IRON, M.Metal)
	end
	local spawnPad = make(quay, "SpawnPoint", V(8, 0.4, 8), CF(0, 4.2, 22), rgb(110, 120, 130), M.Slate, "SpawnLocation")
	spawnPad.Neutral = true
end

---------------------------------------------------------------- Pier
do
	local pier = model("WoodenPier")
	for i = 0, 39 do
		make(pier, "Plank", V(14, 0.6, 1.9), CF(0, 3.7, -1 - i * 2), (i % 3 == 0) and WOOD_LIGHT or WOOD, M.WoodPlanks)
	end
	for _, x in ipairs({-5.5, 5.5}) do
		make(pier, "Stringer", V(1, 1, 80), CF(x, 2.9, -40), WOOD_DARK, M.Wood)
	end
	for z = -5, -75, -10 do
		for _, x in ipairs({-6.2, 6.2}) do
			cyl(pier, "PierPost", 15.4, 1.6, CF(x, -4.3, z), WOOD_DARK, M.Wood)
		end
		make(pier, "CrossBeam", V(14, 0.8, 1), CF(0, 2, z), WOOD_DARK, M.Wood)
	end
	for _, x in ipairs({-6, 6}) do
		for _, z in ipairs({-35, -55}) do
			cyl(pier, "MooringPost", 2, 1, CF(x, 5, z), WOOD_DARK, M.Wood)
			cyl(pier, "RopeCoil", 0.5, 1.4, CF(x, 4.8, z), ROPE, M.Fabric)
		end
	end
end

---------------------------------------------------------------- Boats
local function boat(name, x, z, hullColor, title, pierSide)
	local m = model(name)
	local o = CF(x, 0, z)
	local function P(n, size, cf, color, material)
		return make(m, n, size, o * cf, color, material)
	end
	P("Keel", V(10, 1, 18), CF(0, -1.2, 1), hullColor, M.Wood)
	for _, s in ipairs({-1, 1}) do
		P("Side", V(0.8, 3.8, 18), CF(s * 4.6, 1.2, 1), hullColor, M.WoodPlanks)
		P("Gunwale", V(1.2, 0.4, 18), CF(s * 4.6, 3.3, 1), WHITE, M.Wood)
		-- pointed bow: two triangles lying flat
		wedge(m, "Bow", V(4.8, 5, 8), o * CF(s * 2.5, 0.7, -12) * ANG(0, 0, -s * RAD(90)), hullColor, M.Wood)
		wedge(m, "BowTrim", V(0.4, 5, 8), o * CF(s * 2.5, 3.3, -12) * ANG(0, 0, -s * RAD(90)), WHITE, M.Wood)
		for _, fz in ipairs({-4, 6}) do
			cyl(m, "Fender", 2.4, 1.1, o * CF(s * 5.5, 1.4, fz), IRON, M.Rubber)
		end
	end
	P("Stern", V(10, 4.6, 1), CF(0, 1.2, 10.5), hullColor, M.WoodPlanks)
	P("Deck", V(8.4, 0.5, 18), CF(0, 1.25, 1), WOOD_LIGHT, M.WoodPlanks)

	-- wheelhouse
	P("CabinBase", V(6, 2.5, 5), CF(0, 2.75, 6), WHITE, M.Wood)
	for _, sx in ipairs({-2.75, 2.75}) do
		for _, sz in ipairs({3.75, 8.25}) do
			P("CabinPost", V(0.5, 3, 0.5), CF(sx, 5.5, sz), WHITE, M.Wood)
		end
		glass(m, "CabinSideGlass", V(0.2, 3, 4), o * CF(sx, 5.5, 6))
	end
	glass(m, "CabinFrontGlass", V(5, 3, 0.2), o * CF(0, 5.5, 3.75))
	glass(m, "CabinRearGlass", V(5, 3, 0.2), o * CF(0, 5.5, 8.25))
	P("CabinRoof", V(7, 0.5, 6), CF(0, 7.25, 6), RED, M.Metal)

	cyl(m, "Mast", 15, 0.6, o * CF(0, 9, -3), WOOD_DARK, M.Wood)
	beam(m, "Boom", (o * CF(0, 7, -3)).Position, (o * CF(0, 6, 3)).Position, 0.4, WOOD_DARK, M.Wood)
	beam(m, "Forestay", (o * CF(0, 16.3, -3)).Position, (o * CF(0, 3.5, -15.5)).Position, 0.15, IRON, M.Metal)
	P("Flag", V(0.15, 1.5, 2.5), CF(0, 15.5, -1.5), RED, M.Fabric)

	P("FishBox", V(3, 1.4, 2), CF(-2, 2.2, -6), BLUE, M.Plastic)
	P("FishCatch", V(2.6, 0.3, 1.6), CF(-2, 3, -6), rgb(170, 184, 192), M.Foil)
	P("NetPile", V(3, 1, 3), CF(1.8, 2, -1), rgb(70, 110, 90), M.Fabric)
	ball(m, "NetFloat", 0.9, o * CF(2.4, 2.8, -0.5), rgb(230, 120, 40))
	local ring = cyl(m, "LifeBuoy", 0.5, 2.2, o * CF(0, 2.8, 11.2), rgb(230, 100, 40))
	ring.CFrame = o * CF(3, 2.6, 11.2) * ANG(0, RAD(90), 0) + OFFSET

	-- name plate on the outer side of the hull
	local plate = P("NamePlate", V(7, 1.4, 0.2), CF(-pierSide * 5.1, 1.8, 0) * ANG(0, pierSide * RAD(90), 0), WHITE, M.Wood)
	label(plate, title, BLUE)

	-- mooring lines
	for _, mz in ipairs({-35, -55}) do
		local boatZ = (mz > z) and 8 or -7
		beam(m, "MooringRope", V(x + pierSide * 4.6, 3.5, z + boatZ), V(-pierSide * 6, 5.5, mz), 0.25, ROPE, M.Fabric)
	end
end

-- pierSide is the direction from the boat towards the pier
boat("FishingBoatMarlin", -15.5, -45, BLUE, "MARLIN", 1)
boat("FishingBoatSeagull", 15.5, -45, RED, "SEAGULL", -1)

---------------------------------------------------------------- Lighthouse
do
	local lh = model("Lighthouse")
	local cx, cz = 75, -35
	local function radial(deg, r, y)
		return CF(cx, y, cz) * ANG(0, -RAD(deg), 0) * CF(r, 0, 0)
	end

	local base = model("Breakwater")
	cyl(base, "RockPlatform", 16, 38, CF(cx, -4, cz), STONE_DARK, M.Slate)
	make(base, "Causeway", V(12, 16, 19), CF(cx, -4, -8.5), STONE_DARK, M.Slate)

	-- hollow tower, 24 sides
	for band = 0, 5 do
		local h = (band == 5) and 7 or 8
		local y = 4 + band * 8 + h / 2
		local color = (band % 2 == 0) and WHITE or RED
		for j = 0, 23 do
			local isDoor = band == 0 and j >= 5 and j <= 7
			local isWindow = band > 0 and j == (band * 7) % 24
			if isWindow then
				make(lh, "WindowSill", V(1.5, 2.5, 3.1), radial(j * 15, 10.75, y - h / 2 + 1.25), color, M.Concrete)
				glass(lh, "Window", V(0.4, 3, 3.1), radial(j * 15, 10.75, y - h / 2 + 4))
				make(lh, "WindowHead", V(1.5, h - 5.5, 3.1), radial(j * 15, 10.75, y - h / 2 + 5.5 + (h - 5.5) / 2), color, M.Concrete)
			elseif not isDoor then
				make(lh, "TowerWall", V(1.5, h, 3.1), radial(j * 15, 10.75, y), color, M.Concrete)
			end
		end
	end
	make(lh, "DoorLintel", V(2, 1, 10), radial(90, 11, 12.5), STONE_DARK, M.Slate)
	local sign = make(lh, "LighthouseSign", V(7, 1.8, 0.3), CF(cx, 14.2, cz + 11.7) * ANG(0, RAD(180), 0), BLUE, M.Wood)
	label(sign, "LIGHTHOUSE")

	-- spiral stairs: 48 steps of 1 stud, three turns
	cyl(lh, "CentreColumn", 47.9, 4, CF(cx, 27.95, cz), STONE, M.Concrete)
	for i = 1, 48 do
		local deg = 135 + (i - 1) * 22.5
		make(lh, "SpiralStep", V(8.2, 1, 3.8), radial(deg, 5.9, 4 + i - 0.5), WOOD, M.WoodPlanks)
		make(lh, "StairBaluster", V(0.25, 3, 0.25), radial(deg, 2.3, 4 + i + 1.5), IRON, M.Metal)
		if i % 12 == 6 then
			local lamp = ball(lh, "StairLamp", 0.8, radial(deg, 9.5, 4 + i + 6), rgb(255, 220, 150), M.Neon)
			light(lamp, 22, 1.2)
		end
	end

	-- lantern floor, with an opening above the last eight steps
	for k = 0, 7 do
		make(lh, "LanternFloor", V(8.2, 0.96, 3.98), radial(135 + k * 22.5, 5.9, 51.5), WOOD_DARK, M.WoodPlanks)
	end
	cyl(lh, "FloorHub", 0.98, 4.2, CF(cx, 51.5, cz), WOOD_DARK, M.WoodPlanks)
	local edge = 135 + 7.5 * 22.5
	make(lh, "OpeningRail", V(7.6, 0.3, 0.3), radial(edge, 6, 55), IRON, M.Metal)
	for _, r in ipairs({2.5, 6, 9.6}) do
		make(lh, "OpeningRailPost", V(0.3, 3, 0.3), radial(edge, r, 53.5), IRON, M.Metal)
	end

	-- gallery, railing and glass lantern room
	for j = 0, 23 do
		local deg = j * 15
		make(lh, "GalleryDeck", V(5, 1, 3.95), radial(deg, 12.5, 51.5), IRON, M.DiamondPlate)
		make(lh, "RailPost", V(0.3, 3.5, 0.3), radial(deg + 7.5, 14.6, 53.75), IRON, M.Metal)
		make(lh, "TopRail", V(0.3, 0.3, 3.85), radial(deg, 14.5, 55.5), IRON, M.Metal)
		make(lh, "MidRail", V(0.2, 0.2, 3.85), radial(deg, 14.5, 53.8), IRON, M.Metal)
		make(lh, "LanternMullion", V(0.4, 9, 0.4), radial(deg + 7.5, 10.8, 56.5), IRON, M.Metal)
		if j ~= 13 and j ~= 14 then
			glass(lh, "LanternGlass", V(0.3, 9, 2.85), radial(deg, 10.7, 56.5))
		end
	end
	cyl(lh, "LampPedestal", 3, 3, CF(cx, 53.5, cz), IRON, M.Metal)
	local beacon = ball(lh, "Beacon", 4, CF(cx, 57, cz), rgb(255, 232, 150), M.Neon)
	light(beacon, 60, 3)

	cyl(lh, "RoofEave", 1, 25, CF(cx, 61.5, cz), RED, M.Metal)
	for i = 1, 6 do
		cyl(lh, "RoofTier", 1, 23 - i * 3.2, CF(cx, 61.5 + i, cz), RED, M.Metal)
	end
	cyl(lh, "Spire", 4, 0.5, CF(cx, 69.5, cz), IRON, M.Metal)
	ball(lh, "SpireKnob", 1.2, CF(cx, 71.8, cz), IRON, M.Metal)
end

---------------------------------------------------------------- Fish market hall
local function fish(parent, cf, color)
	make(parent, "FishBody", V(1.6, 0.4, 0.6), cf, color, M.Foil)
	wedge(parent, "FishTail", V(0.2, 0.6, 0.6), cf * CF(1.05, 0, 0) * ANG(0, RAD(-90), 0), color, M.Foil)
	make(parent, "FishEye", V(0.15, 0.1, 0.15), cf * CF(-0.55, 0.22, 0.1), IRON)
end

do
	local hall = model("FishMarketHall")
	local cx, cz = -58, 52
	make(hall, "Floor", V(52, 0.3, 32), CF(cx, 4.15, cz), rgb(180, 176, 168), M.Concrete)
	for _, dx in ipairs({-25, -12.5, 0, 12.5, 25}) do
		for _, dz in ipairs({-15, 15}) do
			make(hall, "Pillar", V(1.4, 12, 1.4), CF(cx + dx, 10, cz + dz), WOOD_DARK, M.Wood)
		end
	end
	make(hall, "BackWall", V(50, 12, 0.8), CF(cx, 10, cz + 15), rgb(164, 82, 62), M.Brick)
	for _, s in ipairs({-1, 1}) do
		make(hall, "SideWall", V(0.8, 4, 30), CF(cx + s * 25, 6, cz), rgb(164, 82, 62), M.Brick)
		make(hall, "SideBeam", V(1.2, 1.2, 30), CF(cx + s * 25, 15.4, cz), WOOD_DARK, M.Wood)
		-- gable triangles
		for _, d in ipairs({-1, 1}) do
			wedge(hall, "Gable", V(0.8, 8, 15), CF(cx + s * 25, 20, cz + d * 7.5) * ANG(0, d > 0 and RAD(180) or 0, 0), WHITE, M.WoodPlanks)
		end
	end
	make(hall, "FrontBeam", V(51.4, 1.2, 1.2), CF(cx, 15.4, cz - 15), WOOD_DARK, M.Wood)
	make(hall, "BackBeam", V(51.4, 1.2, 1.2), CF(cx, 15.4, cz + 15), WOOD_DARK, M.Wood)
	wedge(hall, "RoofFront", V(54, 9, 18), CF(cx, 20.5, cz - 9), rgb(70, 82, 96), M.Slate)
	wedge(hall, "RoofBack", V(54, 9, 18), CF(cx, 20.5, cz + 9) * ANG(0, RAD(180), 0), rgb(70, 82, 96), M.Slate)

	local sign = make(hall, "MarketSign", V(20, 3, 0.4), CF(cx, 16, cz - 18.3), BLUE, M.Wood)
	label(sign, "FISH MARKET")

	for _, dx in ipairs({-10, 10}) do
		local lamp = ball(hall, "HangingLamp", 1.4, CF(cx + dx, 13, cz), rgb(255, 220, 150), M.Neon)
		light(lamp, 30, 1.3)
		make(hall, "LampCord", V(0.15, 2.4, 0.15), CF(cx + dx, 14.8, cz), IRON)
		make(hall, "TieBeam", V(1, 1, 30), CF(cx + dx, 16.3, cz), WOOD_DARK, M.Wood)
	end

	local names = {"COD", "HERRING", "MACKEREL", "SALMON"}
	local colors = {rgb(150, 150, 120), rgb(170, 190, 205), rgb(70, 130, 140), rgb(235, 130, 110)}
	for i = 1, 4 do
		local stall = model("Stall" .. names[i], hall)
		local x = cx - 18.75 + (i - 1) * 12.5
		local z = cz + 4
		make(stall, "Counter", V(9, 3, 4), CF(x, 5.8, z), WOOD, M.WoodPlanks)
		make(stall, "IceBed", V(8.6, 0.4, 3.6), CF(x, 7.5, z), rgb(220, 240, 250), M.Ice)
		for row = -1, 1, 2 do
			for col = -1, 1 do
				fish(stall, CF(x + col * 2.6, 7.9, z + row * 0.9) * ANG(0, RAD(col * 8), 0), colors[i])
			end
		end
		for _, s in ipairs({-4.3, 4.3}) do
			make(stall, "AwningPole", V(0.3, 7, 0.3), CF(x + s, 7.8, z + 2.2), WOOD_DARK, M.Wood)
		end
		for s = 0, 5 do
			make(stall, "AwningStripe", V(1.6, 0.25, 4), CF(x - 4 + s * 1.6, 11, z + 0.6) * ANG(RAD(-14), 0, 0), (s % 2 == 0) and WHITE or ((i % 2 == 0) and BLUE or RED), M.Fabric)
		end
		local price = make(stall, "StallSign", V(5, 1.2, 0.2), CF(x, 6, z - 2.15), IRON, M.Wood)
		label(price, names[i])
		make(stall, "ScaleBase", V(1.2, 0.5, 1.2), CF(x + 3.6, 7.95, z + 1), IRON, M.Metal)
		cyl(stall, "ScalePan", 0.2, 1.6, CF(x + 3.6, 8.4, z + 1), rgb(190, 190, 195), M.Metal)
	end
end

---------------------------------------------------------------- Harbor office
do
	local office = model("HarborOffice")
	local cx, cz = 48, 56
	local W, D, H = 28, 22, 12
	local wallColor = rgb(220, 200, 160)

	-- wall runs along local X; holes are {x0, x1, y0, y1, isWindow} sorted by x
	local function wall(name, cf, length, holes)
		local function piece(x0, x1, y0, y1)
			if x1 - x0 > 0.01 and y1 - y0 > 0.01 then
				make(office, name, V(x1 - x0, y1 - y0, 1), cf * CF((x0 + x1) / 2, (y0 + y1) / 2, 0), wallColor, M.WoodPlanks)
			end
		end
		local cursor = -length / 2
		for _, h in ipairs(holes) do
			piece(cursor, h[1], 0, H)
			piece(h[1], h[2], 0, h[3])
			piece(h[1], h[2], h[4], H)
			if h[5] then
				local mid = cf * CF((h[1] + h[2]) / 2, (h[3] + h[4]) / 2, 0)
				glass(office, "Window", V(h[2] - h[1], h[4] - h[3], 0.2), mid)
				make(office, "WindowBar", V(0.3, h[4] - h[3], 0.4), mid, WHITE, M.Wood)
				make(office, "WindowSill", V(h[2] - h[1] + 0.6, 0.3, 1.6), cf * CF((h[1] + h[2]) / 2, h[3], 0), WHITE, M.Wood)
			end
			cursor = h[2]
		end
		piece(cursor, length / 2, 0, H)
	end

	make(office, "Floor", V(W, 0.3, D), CF(cx, 4.15, cz), WOOD_DARK, M.WoodPlanks)
	wall("FrontWall", CF(cx, 4, cz - D / 2 + 0.5), W, {{-11, -6, 3.5, 8.5, true}, {-3, 3, 0, 9}, {6, 11, 3.5, 8.5, true}})
	wall("BackWall", CF(cx, 4, cz + D / 2 - 0.5), W, {})
	wall("LeftWall", CF(cx - W / 2 + 0.5, 4, cz) * ANG(0, RAD(90), 0), D - 2, {{-3, 3, 3.5, 8.5, true}})
	wall("RightWall", CF(cx + W / 2 - 0.5, 4, cz) * ANG(0, RAD(90), 0), D - 2, {{-3, 3, 3.5, 8.5, true}})

	make(office, "Ceiling", V(W, 0.6, D), CF(cx, 16.3, cz), WHITE, M.WoodPlanks)
	wedge(office, "RoofFront", V(W + 3, 6, D / 2 + 1.5), CF(cx, 19.6, cz - (D / 2 + 1.5) / 2), RED, M.Slate)
	wedge(office, "RoofBack", V(W + 3, 6, D / 2 + 1.5), CF(cx, 19.6, cz + (D / 2 + 1.5) / 2) * ANG(0, RAD(180), 0), RED, M.Slate)
	make(office, "Chimney", V(2.5, 7, 2.5), CF(cx + 9, 21, cz + 4), rgb(150, 75, 58), M.Brick)

	-- open door swung inwards
	make(office, "Door", V(0.4, 8.8, 5.8), CF(cx - 3.2, 8.7, cz - D / 2 + 3.9), BLUE, M.Wood)
	ball(office, "DoorKnob", 0.5, CF(cx - 2.8, 8.4, cz - D / 2 + 5.8), rgb(210, 175, 80), M.Metal)
	local sign = make(office, "OfficeSign", V(12, 2, 0.3), CF(cx, 14.5, cz - D / 2 - 0.15), BLUE, M.Wood)
	label(sign, "HARBOR OFFICE")

	-- desk and chair
	local desk = model("Desk", office)
	make(desk, "DeskTop", V(9, 0.4, 4), CF(cx, 7.5, cz + 4), WOOD, M.Wood)
	for _, sx in ipairs({-4, 4}) do
		make(desk, "DeskSide", V(0.5, 3, 3.6), CF(cx + sx, 5.8, cz + 4), WOOD_DARK, M.Wood)
	end
	make(desk, "DeskFront", V(7.5, 2.4, 0.3), CF(cx, 6.1, cz + 2.5), WOOD_DARK, M.Wood)
	make(desk, "Logbook", V(1.8, 0.3, 1.3), CF(cx - 1, 7.85, cz + 4) * ANG(0, RAD(12), 0), RED)
	make(desk, "Papers", V(1.4, 0.1, 1.8), CF(cx + 1.4, 7.76, cz + 4), WHITE)
	cyl(desk, "Mug", 0.7, 0.6, CF(cx + 2.6, 8.05, cz + 3.4), BLUE)
	cyl(desk, "LampStem", 1.4, 0.2, CF(cx - 3.3, 8.4, cz + 4.5), IRON, M.Metal)
	local shade = ball(desk, "DeskLamp", 1, CF(cx - 3.3, 9.4, cz + 4.5), rgb(255, 220, 150), M.Neon)
	light(shade, 14, 1)

	local chair = model("Chair", office)
	make(chair, "Seat", V(2.6, 0.4, 2.6), CF(cx, 6.2, cz + 7), WOOD, M.Wood)
	make(chair, "Back", V(2.6, 3, 0.4), CF(cx, 7.9, cz + 8.1), WOOD, M.Wood)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			make(chair, "Leg", V(0.3, 1.7, 0.3), CF(cx + sx, 5.15, cz + 7 + sz), WOOD_DARK, M.Wood)
		end
	end

	-- shelves along both sides of the back wall
	local bookColors = {RED, BLUE, rgb(60, 110, 70), rgb(200, 160, 60), WHITE}
	for _, sx in ipairs({-9.5, 9.5}) do
		local shelves = model("Shelves", office)
		for _, s in ipairs({-3, 3}) do
			make(shelves, "ShelfSide", V(0.4, 9, 2), CF(cx + sx + s, 8.8, cz + 9), WOOD_DARK, M.Wood)
		end
		for level = 0, 3 do
			local y = 4.8 + level * 2.5
			make(shelves, "Shelf", V(6, 0.3, 2), CF(cx + sx, y, cz + 9), WOOD, M.Wood)
			if level < 3 then
				for b = 0, 7 do
					local h = 1.4 + ((b + level) % 3) * 0.25
					make(shelves, "Book", V(0.55, h, 1.4), CF(cx + sx - 2.4 + b * 0.62, y + 0.15 + h / 2, cz + 9), bookColors[(b + level) % #bookColors + 1])
				end
			end
		end
	end

	local chart = make(office, "SeaChart", V(8, 5, 0.2), CF(cx, 11, cz + D / 2 - 1.1), rgb(160, 205, 220))
	label(chart, "HARBOR CHART\nDepth 6 fathoms", rgb(30, 50, 80))
	local lamp = make(office, "CeilingLight", V(4, 0.3, 4), CF(cx, 15.85, cz), rgb(255, 235, 190), M.Neon)
	light(lamp, 26, 1.2)
end

---------------------------------------------------------------- Props
local function crate(x, y, z, size, turn)
	local m = model("Crate")
	local o = CF(x, y + size / 2, z) * ANG(0, RAD(turn or 0), 0)
	make(m, "Box", V(size, size, size), o, WOOD_LIGHT, M.WoodPlanks)
	for _, s in ipairs({-1, 1}) do
		make(m, "BandTop", V(size + 0.15, 0.3, 0.3), o * CF(0, size / 2 - 0.15, s * (size / 2 - 0.1)), WOOD_DARK, M.Wood)
		make(m, "BandBottom", V(size + 0.15, 0.3, 0.3), o * CF(0, -size / 2 + 0.2, s * (size / 2 - 0.1)), WOOD_DARK, M.Wood)
	end
end

local function barrel(x, y, z)
	local m = model("Barrel")
	cyl(m, "Body", 3.4, 2.4, CF(x, y + 1.7, z), WOOD, M.Wood)
	for _, h in ipairs({0.6, 2.8}) do
		cyl(m, "Hoop", 0.3, 2.55, CF(x, y + h, z), IRON, M.Metal)
	end
	cyl(m, "Lid", 0.1, 2, CF(x, y + 3.45, z), WOOD_DARK, M.Wood)
end

crate(-22, 4, 12, 3, 8)
crate(-18.6, 4, 12.5, 3, -5)
crate(-20.4, 7, 12.2, 2.6, 20)
crate(-88, 4, 36, 3.5, 0)
crate(-88, 4, 40, 3, 15)
crate(22, 4, 10, 3, 30)
crate(-3.8, 4, -18, 2.4, 10)
crate(-4, 4, -21, 2, -15)

barrel(20, 4, 14)
barrel(23, 4, 14.5)
barrel(-30, 4, 33)
barrel(-27.5, 4, 34.5)
barrel(65, 4, 48)
barrel(65, 4, 51)
barrel(4.5, 4, -24)
barrel(4.5, 4, -73)

local function lampPost(x, z)
	local m = model("LampPost")
	cyl(m, "Base", 1, 1.6, CF(x, 4.5, z), IRON, M.Metal)
	cyl(m, "Pole", 11, 0.5, CF(x, 10, z), IRON, M.Metal)
	local lamp = make(m, "Lantern", V(1.4, 1.6, 1.4), CF(x, 16.3, z), rgb(255, 220, 150), M.Neon)
	light(lamp, 24, 1.3)
	make(m, "Hood", V(2, 0.4, 2), CF(x, 17.3, z), IRON, M.Metal)
end

for _, x in ipairs({-90, -50, -12, 12, 50, 92}) do
	lampPost(x, 6)
end
lampPost(-24, 45)
lampPost(24, 45)
lampPost(-6, -79)
lampPost(6, -79)
lampPost(70, -13)

local function bench(x, z, turn)
	local m = model("Bench")
	local o = CF(x, 4, z) * ANG(0, RAD(turn), 0) -- sitter faces local -Z
	for i = -1, 1 do
		make(m, "SeatSlat", V(7, 0.3, 0.7), o * CF(0, 1.8, i * 0.8), WOOD, M.WoodPlanks)
	end
	for i = 0, 1 do
		make(m, "BackSlat", V(7, 0.7, 0.3), o * CF(0, 2.8 + i, 1.35), WOOD, M.WoodPlanks)
	end
	for _, s in ipairs({-3, 3}) do
		make(m, "Leg", V(0.4, 1.7, 2.3), o * CF(s, 0.85, 0), IRON, M.Metal)
		make(m, "BackSupport", V(0.4, 2.8, 0.3), o * CF(s, 2.9, 1.6), IRON, M.Metal)
	end
	local seat = make(m, "Seat", V(6, 0.2, 2), o * CF(0, 2.05, 0), WOOD, M.WoodPlanks, "Seat")
	seat.Transparency = 1
end

bench(-40, 10, 0)
bench(32, 10, 0)
bench(58, 10, 0)
bench(10, 40, -90)

local function signPost(name, text, x, z, turn)
	local m = model(name)
	local o = CF(x, 4, z) * ANG(0, RAD(turn), 0)
	for _, s in ipairs({-3.5, 3.5}) do
		make(m, "Post", V(0.5, 6, 0.5), o * CF(s, 3, 0), WOOD_DARK, M.Wood)
	end
	local board = make(m, "Board", V(8, 2.6, 0.4), o * CF(0, 5, -0.4), BLUE, M.Wood)
	label(board, text)
end

signPost("WelcomeSign", "WELCOME TO THE HARBOR", 0, 34, 0)
signPost("PierSign", "PIER - MOORINGS 1 & 2", 13, 9, 180)
signPost("LighthouseDirection", "LIGHTHOUSE >", 86, 10, 180)

harbor.Parent = workspace
