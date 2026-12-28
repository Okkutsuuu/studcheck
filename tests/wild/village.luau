-- Medieval Village Builder (place in ServerScriptService)
local old = workspace:FindFirstChild("MedievalVillage")
if old then old:Destroy() end

local village = Instance.new("Model")
village.Name = "MedievalVillage"
village.Parent = workspace

local BASE = CFrame.new(0, 0.2, 0) -- village ground level (just above a default Baseplate)
local FLOOR = 0.6
local rad = math.rad
local rng = Random.new(7)
local M = Enum.Material
local rgb = Color3.fromRGB

local WOOD = rgb(110, 74, 45)
local DARKWOOD = rgb(70, 46, 30)
local LIGHTWOOD = rgb(163, 122, 80)
local STONE = rgb(135, 132, 126)
local DARKSTONE = rgb(90, 88, 86)
local PLASTER = rgb(226, 212, 180)
local IRON = rgb(55, 57, 62)
local GOLD = rgb(214, 170, 60)
local CLOTH = rgb(150, 40, 40)
local LINEN = rgb(232, 228, 215)

---------------------------------------------------------------- helpers
local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or village
	return m
end

local function part(parent, name, size, cf, color, material, class)
	local p = Instance.new(class or "Part")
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

-- box placed relative to an origin CFrame
local function box(m, o, name, sx, sy, sz, x, y, z, color, material, rot)
	local cf = o * CFrame.new(x, y, z)
	if rot then cf = cf * rot end
	return part(m, name, Vector3.new(sx, sy, sz), cf, color, material)
end

-- upright cylinder
local function cyl(m, o, name, dia, height, x, y, z, color, material)
	local p = box(m, o, name, height, dia, dia, x, y, z, color, material, CFrame.Angles(0, 0, rad(90)))
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(m, o, name, dia, x, y, z, color, material)
	local p = box(m, o, name, dia, dia, dia, x, y, z, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function light(p, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 185, 105)
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
end

local function fire(p, size)
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = 4
	f.Parent = p
	light(p, 18, 1.5)
end

local function at(x, z, yaw)
	return BASE * CFrame.new(x, 0, z) * CFrame.Angles(0, rad(yaw or 0), 0)
end

---------------------------------------------------------------- architecture
-- wall running along "x" (at z = fixed) or along "z" (at x = fixed), with openings
local function wall(m, o, axis, fixed, a, b, h, color, material, openings)
	local function seg(name, s, e, y0, y1, col, mat, thick)
		if e - s <= 0.01 or y1 - y0 <= 0.01 then return nil end
		local c, len = (s + e) / 2, e - s
		if axis == "x" then
			return box(m, o, name, len, y1 - y0, thick, c, (y0 + y1) / 2, fixed, col, mat)
		end
		return box(m, o, name, thick, y1 - y0, len, fixed, (y0 + y1) / 2, c, col, mat)
	end
	table.sort(openings, function(p, q) return p.c < q.c end)
	local cursor = a
	for _, op in ipairs(openings) do
		local s, e = op.c - op.w / 2, op.c + op.w / 2
		seg("Wall", cursor, s, 0, h, color, material, 1)
		seg("WallBelow", s, e, 0, op.y0, color, material, 1)
		seg("WallAbove", s, e, op.y1, h, color, material, 1)
		if op.glass then
			local g = seg("Window", s, e, op.y0, op.y1, op.glass, M.Glass, 0.2)
			g.Transparency = 0.45
			seg("Sill", s - 0.3, e + 0.3, op.y0 - 0.3, op.y0, DARKWOOD, M.Wood, 1.6)
			seg("Lintel", s - 0.3, e + 0.3, op.y1, op.y1 + 0.3, DARKWOOD, M.Wood, 1.4)
			seg("Mullion", op.c - 0.15, op.c + 0.15, op.y0, op.y1, DARKWOOD, M.Wood, 0.4)
		end
		cursor = e
	end
	seg("Wall", cursor, b, 0, h, color, material, 1)
end

-- gable roof with ridge along local X; gable ends at x = +-w/2
local function roof(m, o, w, d, h, rise, color, gableColor, gableMat)
	local half, ov, t = d / 2, 1.8, 0.8
	local theta = math.atan(rise / half)
	local eaveZ, eaveY = half + ov, h - ov * math.tan(theta)
	local ridgeY = h + rise
	local len = math.sqrt(eaveZ ^ 2 + (ridgeY - eaveY) ^ 2)
	for _, s in ipairs({1, -1}) do
		local cy = (ridgeY + eaveY) / 2 + math.cos(theta) * t / 2
		local cz = s * (eaveZ / 2 + math.sin(theta) * t / 2)
		box(m, o, "RoofSlope", w + 2.4, t, len, 0, cy, cz, color, M.Slate, CFrame.Angles(s * theta, 0, 0))
	end
	box(m, o, "RidgeBeam", w + 2.8, 0.9, 1.2, 0, ridgeY + 0.8, 0, DARKWOOD, M.Wood)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			local cf = o * CFrame.new(sx * (w / 2 - 0.5), h + rise / 2, sz * half / 2)
			if sz == 1 then cf = cf * CFrame.Angles(0, math.pi, 0) end
			part(m, "Gable", Vector3.new(1, rise, half), cf, gableColor, gableMat, "WedgePart")
		end
	end
end

local function doorLeaf(m, o, hingeX, frontZ, width, height, dir)
	-- door standing open, swung inward
	local x = hingeX + dir * 0.25
	local z = frontZ - 1 - width / 2
	box(m, o, "Door", 0.4, height - 0.2, width, x, FLOOR + (height - FLOOR) / 2, z, WOOD, M.WoodPlanks)
	box(m, o, "DoorHandle", 0.4, 0.4, 0.4, x + dir * 0.4, 4, z - width / 2 + 0.6, IRON, M.Metal)
end

local function shell(m, o, cfg)
	local w, d, h = cfg.w, cfg.d, cfg.h
	local dw, dh = cfg.doorW, cfg.doorH
	box(m, o, "Floor", w, FLOOR, d, 0, FLOOR / 2, 0, cfg.floorColor or LIGHTWOOD, cfg.floorMat or M.WoodPlanks)
	local glass = cfg.glass or rgb(170, 210, 230)
	local front = {{c = 0, w = dw, y0 = 0, y1 = dh}}
	for _, x in ipairs(cfg.frontWindows or {}) do
		table.insert(front, {c = x, w = 4, y0 = 4, y1 = 8, glass = glass})
	end
	local sideL, sideR, back = {}, {}, {}
	for _, z in ipairs(cfg.sideWindows or {0}) do
		table.insert(sideL, {c = z, w = 4, y0 = 4, y1 = cfg.winTop or 8, glass = glass})
		table.insert(sideR, {c = z, w = 4, y0 = 4, y1 = cfg.winTop or 8, glass = glass})
	end
	wall(m, o, "x", d / 2 - 0.5, -w / 2, w / 2, h, cfg.color, cfg.mat, front)
	wall(m, o, "x", -d / 2 + 0.5, -w / 2, w / 2, h, cfg.color, cfg.mat, back)
	wall(m, o, "z", -w / 2 + 0.5, -d / 2 + 1, d / 2 - 1, h, cfg.color, cfg.mat, sideL)
	wall(m, o, "z", w / 2 - 0.5, -d / 2 + 1, d / 2 - 1, h, cfg.color, cfg.mat, sideR)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			box(m, o, "CornerPost", 1.4, h, 1.4, sx * (w / 2 - 0.4), h / 2, sz * (d / 2 - 0.4), DARKWOOD, M.Wood)
		end
		box(m, o, "DoorFrame", 0.5, dh, 1.4, sx * (dw / 2 + 0.25), dh / 2, d / 2 - 0.5, DARKWOOD, M.Wood)
		box(m, o, "EaveBeam", w, 0.6, 1.3, 0, h - 0.3, sx * (d / 2 - 0.5), DARKWOOD, M.Wood)
	end
	box(m, o, "DoorLintel", dw + 1, 0.6, 1.4, 0, dh + 0.3, d / 2 - 0.5, DARKWOOD, M.Wood)
	doorLeaf(m, o, -dw / 2, d / 2, dw - 0.4, dh, 1)
	-- hanging lantern
	box(m, o, "RoofBeam", w - 2, 0.6, 0.6, 0, h - 0.3, 0, DARKWOOD, M.Wood)
	box(m, o, "LanternChain", 0.2, 1.8, 0.2, 0, h - 1.5, 0, IRON, M.Metal)
	local lamp = box(m, o, "CeilingLantern", 1, 1.2, 1, 0, h - 3, 0, rgb(255, 200, 110), M.Neon)
	light(lamp, math.max(w, d), 1)
end

---------------------------------------------------------------- furniture
local function tableSet(m, o, x, z, w, d)
	box(m, o, "TableTop", w, 0.4, d, x, FLOOR + 3, z, WOOD, M.WoodPlanks)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			box(m, o, "TableLeg", 0.4, 2.8, 0.4, x + sx * (w / 2 - 0.4), FLOOR + 1.4, z + sz * (d / 2 - 0.4), DARKWOOD, M.Wood)
		end
	end
	cyl(m, o, "Candle", 0.3, 0.9, x, FLOOR + 3.65, z, LINEN)
	local flame = ball(m, o, "Flame", 0.35, x, FLOOR + 4.25, z, rgb(255, 180, 60), M.Neon)
	light(flame, 8, 0.7)
	cyl(m, o, "Mug", 0.6, 0.8, x + w / 4, FLOOR + 3.6, z, LIGHTWOOD, M.Wood)
	cyl(m, o, "Plate", 1.2, 0.15, x - w / 4, FLOOR + 3.28, z, LINEN)
end

local function chair(m, o, x, z, yaw, back)
	local c = o * CFrame.new(x, FLOOR, z) * CFrame.Angles(0, rad(yaw), 0)
	local s = Instance.new("Seat")
	s.Name, s.Anchored, s.Size = "Seat", true, Vector3.new(1.8, 0.4, 1.8)
	s.CFrame = c * CFrame.new(0, 1.8, 0)
	s.Color, s.Material, s.Parent = WOOD, M.Wood, m
	box(m, c, "ChairBase", 1.4, 1.6, 1.4, 0, 0.8, 0, DARKWOOD, M.Wood)
	if back ~= false then
		box(m, c, "ChairBack", 1.8, 2.4, 0.3, 0, 3.2, 0.9, DARKWOOD, M.Wood)
	end
end

local function bed(m, o, x, z, blanket)
	box(m, o, "BedFrame", 5, 1.2, 8, x, FLOOR + 0.6, z, DARKWOOD, M.Wood)
	box(m, o, "Mattress", 4.6, 0.6, 7.6, x, FLOOR + 1.5, z, LINEN, M.Fabric)
	box(m, o, "Blanket", 4.8, 0.3, 5, x, FLOOR + 1.95, z + 1.3, blanket, M.Fabric)
	box(m, o, "Pillow", 3, 0.6, 1.4, x, FLOOR + 2.1, z - 2.8, rgb(250, 248, 240), M.Fabric)
	box(m, o, "Headboard", 5, 3.4, 0.4, x, FLOOR + 1.7, z - 4, WOOD, M.WoodPlanks)
end

local function barrel(m, o, x, y, z)
	cyl(m, o, "Barrel", 2.6, 3.4, x, y + 1.7, z, WOOD, M.WoodPlanks)
	for _, dy in ipairs({0.5, 2.9}) do
		cyl(m, o, "BarrelHoop", 2.75, 0.25, x, y + dy, z, IRON, M.Metal)
	end
end

local function chest(m, o, x, z)
	box(m, o, "Chest", 2.2, 1.6, 3.4, x, FLOOR + 0.8, z, WOOD, M.WoodPlanks)
	box(m, o, "ChestLid", 2.4, 0.5, 3.6, x, FLOOR + 1.85, z, DARKWOOD, M.Wood)
	box(m, o, "ChestLock", 0.2, 0.6, 0.6, x + 1.2, FLOOR + 1.4, z, GOLD, M.Metal)
end

-- shelf against a side wall
local function shelf(m, o, x, z, len)
	for _, dz in ipairs({-len / 2, len / 2}) do
		box(m, o, "ShelfSide", 1.2, 6, 0.3, x, FLOOR + 3, z + dz, DARKWOOD, M.Wood)
	end
	for _, y in ipairs({1.5, 3.5, 5.5}) do
		box(m, o, "Shelf", 1.2, 0.25, len, x, FLOOR + y, z, WOOD, M.Wood)
		for i = -len / 2 + 0.8, len / 2 - 0.8, 1.1 do
			cyl(m, o, "Jar", 0.7, rng:NextNumber(0.6, 1.2), x, FLOOR + y + 0.6, z + i,
				Color3.fromHSV(rng:NextNumber(), 0.45, 0.65))
		end
	end
end

-- fireplace on the inner back wall, chimney outside
local function fireplace(m, o, x, d, h, rise)
	local z = -d / 2 + 2
	box(m, o, "Hearth", 6, 0.3, 2.6, x, FLOOR + 0.15, z + 0.2, DARKSTONE, M.Slate)
	box(m, o, "FireBack", 4, 3.5, 0.2, x, FLOOR + 1.75, -d / 2 + 1.1, rgb(30, 26, 24), M.Slate)
	for _, s in ipairs({-1, 1}) do
		box(m, o, "FireJamb", 1, 3.5, 2, x + s * 2.5, FLOOR + 1.75, z, STONE, M.Brick)
	end
	box(m, o, "Mantel", 6.8, 0.7, 2.4, x, FLOOR + 3.85, z + 0.2, STONE, M.Cobblestone)
	box(m, o, "Flue", 3.5, h - 4.8, 1, x, (h + 4.8) / 2, -d / 2 + 1.5, STONE, M.Brick)
	local log = box(m, o, "Logs", 2.6, 0.5, 0.8, x, FLOOR + 0.55, z, DARKWOOD, M.Wood)
	fire(log, 3)
	local top = h + rise + 2
	box(m, o, "Chimney", 3.5, top, 2, x, top / 2, -d / 2 - 1, STONE, M.Brick)
	box(m, o, "ChimneyCap", 4.2, 0.6, 2.7, x, top + 0.3, -d / 2 - 1, DARKSTONE, M.Slate)
end

---------------------------------------------------------------- outdoor pieces
local outdoors = model("Outdoors")

local function fence(a, b)
	local m = model("Fence", outdoors)
	local delta = b - a
	local len = delta.Magnitude
	local n = math.max(1, math.ceil(len / 4))
	for i = 0, n do
		local p = a + delta * (i / n)
		box(m, BASE, "Post", 0.6, 3.6, 0.6, p.X, 1.8, p.Z, DARKWOOD, M.Wood)
	end
	local mid = (a + b) / 2
	for _, y in ipairs({1.4, 2.8}) do
		part(m, "Rail", Vector3.new(0.3, 0.45, len), BASE * CFrame.lookAt(mid + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), WOOD, M.Wood)
	end
end

local function lamp(x, z)
	local m = model("StreetLamp", outdoors)
	local o = at(x, z)
	box(m, o, "LampBase", 1.6, 0.8, 1.6, 0, 0.4, 0, DARKSTONE, M.Cobblestone)
	box(m, o, "LampPost", 0.5, 8, 0.5, 0, 4.8, 0, IRON, M.Metal)
	local glow = box(m, o, "Lantern", 1.2, 1.4, 1.2, 0, 9.5, 0, rgb(255, 196, 100), M.Neon)
	light(glow, 24, 1.2)
	box(m, o, "LanternCap", 1.8, 0.4, 1.8, 0, 10.4, 0, IRON, M.Metal)
end

local function tree(x, z)
	local m = model("Tree", outdoors)
	local o = at(x, z)
	local th = rng:NextNumber(7, 10)
	cyl(m, o, "Trunk", 2, th, 0, th / 2, 0, DARKWOOD, M.Wood)
	local green = rgb(rng:NextInteger(55, 85), rng:NextInteger(110, 145), 50)
	ball(m, o, "Leaves", 9, 0, th + 2, 0, green, M.Grass)
	ball(m, o, "Leaves", 6, 2.8, th + 0.5, 1, green, M.Grass)
	ball(m, o, "Leaves", 6, -2.5, th + 1, -1.5, green, M.Grass)
	ball(m, o, "Leaves", 5.5, 0, th + 5.5, 0, green, M.Grass)
end

---------------------------------------------------------------- ground and paths
local ground = model("Ground")
box(ground, BASE, "Grass", 280, 1, 280, 0, -0.5, 0, rgb(92, 140, 66), M.Grass)
box(ground, BASE, "MarketSquare", 64, 0.3, 64, 0, 0.05, 0, STONE, M.Cobblestone)

local function path(x1, z1, x2, z2, width, top)
	local sx = math.abs(x2 - x1)
	local sz = math.abs(z2 - z1)
	if sx < 0.01 then sx = width end
	if sz < 0.01 then sz = width end
	box(ground, BASE, "Path", sx, 0.2, sz, (x1 + x2) / 2, (top or 0.14) - 0.1, (z1 + z2) / 2, rgb(150, 128, 100), M.Pebble)
end
path(0, 32, 0, 136, 12, 0.16)     -- main road through the gate
path(0, -56, 0, -32, 9)           -- chapel
path(-54, 0, -32, 0, 8)           -- tavern
path(32, 0, 55, 0, 10)            -- blacksmith
path(-64, 46, 64, 46, 7, 0.12)    -- south lane
path(-60, 49, -60, 59, 6)
path(60, 49, 60, 59, 6)
path(4, -44, 70, -44, 7, 0.12)    -- north-east lane
path(66, -57, 66, -47, 6)

---------------------------------------------------------------- well
do
	local m = model("Well")
	local o = at(0, 0)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		box(m, o, "WellStone", 2.1, 3, 1.2, math.sin(a) * 4.6, 1.5, math.cos(a) * 4.6, STONE, M.Cobblestone, CFrame.Angles(0, a, 0))
	end
	local water = cyl(m, o, "Water", 8.4, 0.4, 0, 1.4, 0, rgb(50, 110, 160), M.Glass)
	water.Transparency = 0.25
	for _, s in ipairs({-1, 1}) do
		box(m, o, "WellPost", 0.8, 10, 0.8, s * 4.6, 5, 0, DARKWOOD, M.Wood)
	end
	box(m, o, "Winch", 9, 0.5, 0.5, 0, 7.5, 0, WOOD, M.Wood)
	box(m, o, "Rope", 0.15, 3, 0.15, 0, 5.8, 0, rgb(190, 165, 110), M.Fabric)
	cyl(m, o, "Bucket", 1.5, 1.4, 0, 3.6, 0, WOOD, M.WoodPlanks)
	for _, s in ipairs({-1, 1}) do
		box(m, o, "WellRoof", 11.5, 0.5, 4.6, 0, 10.8, s * 1.9, rgb(130, 60, 45), M.Slate, CFrame.Angles(s * rad(32), 0, 0))
	end
	box(m, o, "WellRidge", 11.8, 0.6, 0.8, 0, 12.1, 0, DARKWOOD, M.Wood)
end

---------------------------------------------------------------- market stalls
local function stall(name, x, z, stripe, goods)
	local m = model(name)
	local o = at(x, z, math.deg(math.atan2(-x, -z)))
	box(m, o, "Counter", 10, 3, 3, 0, 1.7, 1.5, WOOD, M.WoodPlanks)
	box(m, o, "CounterTop", 10.6, 0.4, 3.6, 0, 3.4, 1.5, LIGHTWOOD, M.Wood)
	for _, sx in ipairs({-5.2, 5.2}) do
		box(m, o, "PostFront", 0.6, 8, 0.6, sx, 4, 3.4, DARKWOOD, M.Wood)
		box(m, o, "PostBack", 0.6, 9.5, 0.6, sx, 4.75, -3.4, DARKWOOD, M.Wood)
	end
	for i = 0, 5 do
		box(m, o, "Canopy", 2, 0.3, 8.4, -5 + i * 2, 8.9, 0, i % 2 == 0 and stripe or LINEN, M.Fabric, CFrame.Angles(rad(12.5), 0, 0))
	end
	for i = -4, 4, 1.6 do
		for j = 0, 1 do
			ball(m, o, "Goods", 1, i, 4.1, 0.9 + j * 1.2, goods, M.SmoothPlastic)
		end
	end
	box(m, o, "Crate", 2.4, 2.4, 2.4, -3, 1.4, -2.4, LIGHTWOOD, M.WoodPlanks)
	barrel(m, o, 3.2, 0.2, -2.3)
end
stall("AppleStall", -19, -19, rgb(170, 45, 40), rgb(190, 40, 35))
stall("BreadStall", 19, -19, rgb(45, 85, 150), rgb(200, 145, 80))
stall("CabbageStall", -19, 19, rgb(55, 120, 65), rgb(125, 175, 90))
stall("PumpkinStall", 19, 19, rgb(190, 130, 40), rgb(225, 120, 30))

---------------------------------------------------------------- tavern
do
	local m = model("Tavern")
	local o = at(-68, 0, 90)
	local w, d, h, rise = 38, 28, 13, 9
	shell(m, o, {w = w, d = d, h = h, doorW = 7, doorH = 9, color = PLASTER, mat = M.Sand,
		frontWindows = {-13, -7.5, 7.5, 13}, sideWindows = {-6, 6}})
	roof(m, o, w, d, h, rise, rgb(125, 58, 42), PLASTER, M.Sand)
	fireplace(m, o, 9, d, h, rise)

	box(m, o, "BarCounter", 13, 3.4, 2, -10.5, FLOOR + 1.7, -7, DARKWOOD, M.WoodPlanks)
	box(m, o, "BarTop", 13.6, 0.4, 2.6, -10.5, FLOOR + 3.6, -7, LIGHTWOOD, M.Wood)
	for x = -15, -6, 3 do
		cyl(m, o, "Tankard", 0.7, 0.9, x, FLOOR + 4.25, -7, IRON, M.Metal)
		chair(m, o, x, -4.5, 0, false)
	end
	for x = -16, -7, 3 do
		barrel(m, o, x, FLOOR, -11.6)
	end
	box(m, o, "BottleShelf", 12, 0.3, 1.2, -11, FLOOR + 6, -12.4, WOOD, M.Wood)
	for x = -16, -6, 1.2 do
		cyl(m, o, "Bottle", 0.5, 1.3, x, FLOOR + 6.8, -12.4, Color3.fromHSV(rng:NextNumber(0.05, 0.45), 0.7, 0.45), M.Glass)
	end
	for _, t in ipairs({{-11, 5}, {11, 5}, {11, -4}}) do
		tableSet(m, o, t[1], t[2], 5, 4)
		chair(m, o, t[1] - 3.7, t[2], -90)
		chair(m, o, t[1] + 3.7, t[2], 90)
		chair(m, o, t[1], t[2] - 3, 180)
		chair(m, o, t[1], t[2] + 3, 0)
	end
	box(m, o, "Rug", 7, 0.1, 14, 0, FLOOR + 0.05, 2, CLOTH, M.Fabric)

	local sign = box(m, o, "TavernSign", 9, 2.2, 0.3, 0, 10.9, d / 2 + 0.3, DARKWOOD, M.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "The Golden Stag"
	label.TextScaled = true
	label.Font = Enum.Font.Antique
	label.TextColor3 = GOLD
	label.Parent = gui
	barrel(m, o, 17, 0, 16)
	barrel(m, o, 14, 0, 15.6)
end

---------------------------------------------------------------- blacksmith
do
	local m = model("Blacksmith")
	local o = at(66, 0, -90)
	local w, d, h, rise = 30, 22, 12, 7
	shell(m, o, {w = w, d = d, h = h, doorW = 10, doorH = 9, color = STONE, mat = M.Cobblestone,
		floorColor = DARKSTONE, floorMat = M.Slate, frontWindows = {-10, 10}})
	roof(m, o, w, d, h, rise, rgb(70, 62, 58), WOOD, M.WoodPlanks)

	-- forge and chimney
	box(m, o, "ForgeBase", 7, 2.6, 4, 8, FLOOR + 1.3, -8, DARKSTONE, M.Brick)
	local coals = box(m, o, "Coals", 4.5, 0.4, 2.4, 8, FLOOR + 2.8, -8, rgb(255, 90, 30), M.Neon)
	fire(coals, 4)
	box(m, o, "ForgeHood", 7, 2, 4, 8, FLOOR + 7.4, -8, IRON, M.Metal)
	box(m, o, "ForgeFlue", 3, h + rise - 8, 2.4, 8, (h + rise + 9) / 2, -8.5, DARKSTONE, M.Brick)
	box(m, o, "Bellows", 2.6, 1.2, 3, 2.8, FLOOR + 2, -8, rgb(100, 60, 40), M.Fabric)
	box(m, o, "BellowsStand", 1.6, 1.4, 2, 2.8, FLOOR + 0.7, -8, DARKWOOD, M.Wood)

	cyl(m, o, "AnvilStump", 2.4, 1.8, 5, FLOOR + 0.9, -2, DARKWOOD, M.Wood)
	box(m, o, "AnvilWaist", 1.4, 0.8, 1, 5, FLOOR + 2.2, -2, IRON, M.Metal)
	box(m, o, "AnvilFace", 3.2, 0.7, 1.3, 5, FLOOR + 2.95, -2, IRON, M.Metal)
	box(m, o, "HammerHandle", 1.6, 0.2, 0.2, 5, FLOOR + 3.45, -2, WOOD, M.Wood)
	box(m, o, "HammerHead", 0.5, 0.5, 0.9, 5.9, FLOOR + 3.55, -2, DARKSTONE, M.Metal)

	box(m, o, "QuenchTrough", 2.4, 1.8, 5, 12, FLOOR + 0.9, -1, WOOD, M.WoodPlanks)
	box(m, o, "TroughWater", 1.8, 0.1, 4.4, 12, FLOOR + 1.83, -1, rgb(50, 100, 140), M.Glass)

	tableSet(m, o, -9, -7.5, 8, 3.4)
	box(m, o, "ToolBoard", 9, 3, 0.3, -9, FLOOR + 6, -9.85, WOOD, M.WoodPlanks)
	for x = -12.5, -5.5, 1.75 do
		box(m, o, "ToolHandle", 0.25, 2.2, 0.25, x, FLOOR + 5.8, -9.55, DARKWOOD, M.Wood)
		box(m, o, "ToolHead", 1, 0.5, 0.4, x, FLOOR + 6.9, -9.5, IRON, M.Metal)
	end
	box(m, o, "WeaponRack", 0.6, 0.4, 8, -13.3, FLOOR + 4, 1, DARKWOOD, M.Wood)
	for z = -2, 4, 2 do
		box(m, o, "SwordBlade", 0.15, 4, 0.5, -12.9, FLOOR + 2.2, z, rgb(190, 195, 205), M.Metal)
		box(m, o, "SwordGuard", 0.3, 0.25, 1.4, -12.9, FLOOR + 4.3, z, GOLD, M.Metal)
		box(m, o, "SwordGrip", 0.25, 1, 0.3, -12.9, FLOOR + 4.9, z, DARKWOOD, M.Wood)
	end
	for i = 1, 14 do
		ball(m, o, "Coal", rng:NextNumber(0.8, 1.5), 12 + rng:NextNumber(-1, 1), FLOOR + 0.5, -8 + rng:NextNumber(-1.5, 1.5), rgb(30, 30, 32), M.Slate)
	end
	chair(m, o, -9, -4.5, 0, false)
	barrel(m, o, -11.5, FLOOR, 7.5)
	barrel(m, o, 11.5, FLOOR, 7.5)
end

---------------------------------------------------------------- chapel
do
	local m = model("Chapel")
	local o = at(0, -78)
	local w, d, h, rise = 28, 44, 17, 11
	local stone = rgb(185, 178, 165)
	shell(m, o, {w = w, d = d, h = h, doorW = 8, doorH = 11, color = stone, mat = M.Limestone,
		floorColor = DARKSTONE, floorMat = M.Slate, sideWindows = {-13, -3, 7, 16}, winTop = 12,
		glass = rgb(110, 80, 200)})
	roof(m, o * CFrame.Angles(0, rad(90), 0), d, w, h, rise, rgb(65, 75, 95), stone, M.Limestone)

	box(m, o, "Carpet", 5, 0.1, 34, 0, FLOOR + 0.05, 2, CLOTH, M.Fabric)
	for z = -7, 13, 5 do
		for _, s in ipairs({-1, 1}) do
			local x = s * 7.5
			box(m, o, "PewBase", 8, 1.6, 0.6, x, FLOOR + 0.8, z, DARKWOOD, M.Wood)
			box(m, o, "PewBack", 8.4, 2.6, 0.3, x, FLOOR + 3.3, z + 0.95, WOOD, M.Wood)
			for _, dx in ipairs({-2, 2}) do
				local seat = Instance.new("Seat")
				seat.Name, seat.Anchored, seat.Size = "PewSeat", true, Vector3.new(4, 0.4, 1.8)
				seat.CFrame = o * CFrame.new(x + dx, FLOOR + 1.8, z)
				seat.Color, seat.Material, seat.Parent = WOOD, M.Wood, m
			end
		end
	end
	box(m, o, "Dais", 18, 0.8, 7, 0, FLOOR + 0.4, -17.5, stone, M.Marble)
	box(m, o, "Altar", 8, 3, 3, 0, FLOOR + 2.3, -18.5, stone, M.Marble)
	box(m, o, "AltarCloth", 8.4, 0.3, 3.4, 0, FLOOR + 3.95, -18.5, LINEN, M.Fabric)
	for _, x in ipairs({-3, 3}) do
		cyl(m, o, "Candlestick", 0.4, 1.8, x, FLOOR + 5, -18.5, GOLD, M.Metal)
		local f = ball(m, o, "Flame", 0.5, x, FLOOR + 6.15, -18.5, rgb(255, 185, 70), M.Neon)
		light(f, 14, 1)
	end
	box(m, o, "CrossUpright", 0.8, 8, 0.4, 0, 10, -20.8, GOLD, M.Metal)
	box(m, o, "CrossArm", 4.4, 0.8, 0.4, 0, 11.8, -20.8, GOLD, M.Metal)
	box(m, o, "Lectern", 1, 3.4, 1, 7, FLOOR + 2.5, -15.5, DARKWOOD, M.Wood)
	box(m, o, "Book", 2.2, 0.4, 1.6, 7, FLOOR + 4.4, -15.5, CLOTH, M.Fabric, CFrame.Angles(rad(20), 0, 0))

	-- bell tower on the front of the roof
	local tz, base = 17, h + rise - 2
	box(m, o, "TowerBase", 8, 5, 8, 0, base + 2.5, tz, stone, M.Limestone)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			box(m, o, "TowerPillar", 1.2, 6, 1.2, sx * 3.4, base + 8, tz + sz * 3.4, stone, M.Limestone)
		end
	end
	cyl(m, o, "Bell", 3, 2.6, 0, base + 8, tz, GOLD, M.Metal)
	box(m, o, "BellBeam", 8, 0.5, 0.5, 0, base + 9.6, tz, DARKWOOD, M.Wood)
	for i = 0, 6 do
		local s = 9 - i * 1.25
		box(m, o, "Spire", s, 1.6, s, 0, base + 11.8 + i * 1.6, tz, rgb(65, 75, 95), M.Slate)
	end
	box(m, o, "SpireCross", 0.5, 4, 0.5, 0, base + 24, tz, GOLD, M.Metal)
	box(m, o, "SpireCrossArm", 2.4, 0.5, 0.5, 0, base + 24.8, tz, GOLD, M.Metal)
end

---------------------------------------------------------------- homes
local function home(name, x, z, yaw, wallColor, roofColor, blanket)
	local m = model(name)
	local o = at(x, z, yaw)
	local w, d, h, rise = 22, 18, 11, 7
	shell(m, o, {w = w, d = d, h = h, doorW = 6, doorH = 8.5, color = wallColor, mat = M.Sand, frontWindows = {-7, 7}})
	roof(m, o, w, d, h, rise, roofColor, wallColor, M.Sand)
	fireplace(m, o, 2, d, h, rise)
	bed(m, o, -7.2, -3.8, blanket)
	chest(m, o, -8.6, 4.5)
	tableSet(m, o, 6, 2, 4.4, 3.2)
	chair(m, o, 6, -0.8, 180)
	chair(m, o, 6, 4.8, 0)
	shelf(m, o, 9.3, -4.8, 4.6)
	box(m, o, "Rug", 6, 0.1, 5, 0, FLOOR + 0.05, 0, blanket, M.Fabric)
	for _, sx in ipairs({-7, 7}) do
		box(m, o, "FlowerBox", 4.4, 0.8, 1, sx, 3.2, d / 2 + 0.5, WOOD, M.Wood)
		for i = -1.5, 1.5, 1 do
			ball(m, o, "Flower", 0.7, sx + i, 3.9, d / 2 + 0.5, Color3.fromHSV(rng:NextNumber(), 0.6, 0.9))
		end
	end
	local function p(lx, lz)
		local v = o * Vector3.new(lx, 0, lz)
		return Vector3.new(v.X, 0, v.Z)
	end
	fence(p(-16, 15), p(-4, 15))
	fence(p(4, 15), p(16, 15))
	fence(p(-16, 15), p(-16, -14))
	fence(p(16, 15), p(16, -14))
	fence(p(-16, -14), p(16, -14))
end
home("HomeSouthWest", -60, 68, 180, PLASTER, rgb(150, 115, 60), rgb(60, 95, 145))
home("HomeSouthEast", 60, 68, 180, rgb(214, 185, 150), rgb(110, 55, 45), rgb(70, 125, 75))
home("HomeNorthEast", 66, -66, 0, rgb(215, 215, 200), rgb(80, 70, 65), rgb(150, 60, 60))

---------------------------------------------------------------- garden (north-west)
do
	local m = model("Garden")
	for row = 0, 4 do
		local z = -80 + row * 6
		box(m, BASE, "SoilBed", 30, 0.4, 3, -66, 0.2, z, rgb(95, 65, 42), M.Ground)
		for x = -79, -53, 3 do
			ball(m, BASE, "Crop", 1.4, x, 0.9, z, row % 2 == 0 and rgb(90, 155, 65) or rgb(215, 125, 40), M.Grass)
		end
	end
	local function v(x, z) return Vector3.new(x, 0, z) end
	fence(v(-84, -85), v(-48, -85))
	fence(v(-84, -85), v(-84, -51))
	fence(v(-48, -85), v(-48, -51))
	fence(v(-84, -51), v(-70, -51))
	fence(v(-62, -51), v(-48, -51))
end

---------------------------------------------------------------- town wall and gate
do
	local m = model("TownWall")
	local function stretch(x1, z1, x2, z2)
		local alongX = z1 == z2
		local len = alongX and math.abs(x2 - x1) or math.abs(z2 - z1)
		local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
		box(m, BASE, "Wall", alongX and len or 4, 14, alongX and 4 or len, cx, 7, cz, STONE, M.Cobblestone)
		for i = 2, len - 2, 6 do
			local off = -len / 2 + i
			box(m, BASE, "Merlon", alongX and 3 or 4, 2.4, alongX and 4 or 3,
				cx + (alongX and off or 0), 15.2, cz + (alongX and 0 or off), STONE, M.Cobblestone)
		end
	end
	stretch(-118, -120, 118, -120)
	stretch(-120, -118, -120, 118)
	stretch(120, -118, 120, 118)
	stretch(-118, 120, -17, 120)
	stretch(17, 120, 118, 120)

	local function tower(x, z, size, height)
		box(m, BASE, "Tower", size, height, size, x, height / 2, z, STONE, M.Brick)
		box(m, BASE, "TowerCrown", size + 1.6, 1.2, size + 1.6, x, height + 0.6, z, DARKSTONE, M.Cobblestone)
		for i = 0, 5 do
			local s = (size + 2) * (1 - i / 6)
			box(m, BASE, "TowerRoof", s, 1.5, s, x, height + 1.95 + i * 1.5, z, rgb(125, 55, 42), M.Slate)
		end
	end
	for _, x in ipairs({-120, 120}) do
		for _, z in ipairs({-120, 120}) do
			tower(x, z, 10, 20)
		end
	end

	local gate = model("Gate")
	tower(-13, 120, 8, 23)
	tower(13, 120, 8, 23)
	box(gate, BASE, "GateArch", 18, 6, 5, 0, 17, 120, STONE, M.Brick)
	for x = -7.5, 7.5, 3 do
		box(gate, BASE, "PortcullisBar", 0.4, 3, 0.4, x, 12.6, 120, IRON, M.Metal)
	end
	for _, s in ipairs({-1, 1}) do
		-- doors opened inward
		box(gate, BASE, "GateDoor", 0.8, 13, 8.6, s * 8.6, 6.6, 113, WOOD, M.WoodPlanks)
		for _, y in ipairs({3, 10}) do
			box(gate, BASE, "GateBand", 1, 0.6, 8.6, s * 8.6, y, 113, IRON, M.Metal)
		end
	end
end

---------------------------------------------------------------- lamps and trees
for _, p in ipairs({
	{-29, -29}, {29, -29}, {-29, 29}, {29, 29},
	{-8, 62}, {8, 84}, {-8, 106}, {8, 128},
	{-7, -44}, {-43, 7}, {43, -8},
	{-30, 51}, {30, 51}, {34, -49},
}) do
	lamp(p[1], p[2])
end

for _, p in ipairs({
	{-105, -105}, {-75, -103}, {-40, -103}, {40, -104}, {75, -100}, {105, -105},
	{-104, -65}, {-102, -30}, {-103, 8}, {-105, 45}, {-100, 85}, {-105, 108},
	{103, -68}, {100, -30}, {104, 10}, {98, 42}, {105, 80}, {102, 106},
	{-30, 75}, {-25, 100}, {28, 72}, {32, 102}, {-72, 103}, {68, 102},
	{-34, -68}, {34, -76}, {88, 30}, {-42, 30}, {42, 28},
}) do
	tree(p[1], p[2])
end

---------------------------------------------------------------- spawn point just inside the gate
local spawnPad = workspace:FindFirstChildWhichIsA("SpawnLocation")
if not spawnPad then
	spawnPad = Instance.new("SpawnLocation")
	spawnPad.Parent = village
end
spawnPad.Name = "VillageSpawn"
spawnPad.Anchored = true
spawnPad.Size = Vector3.new(8, 0.4, 8)
spawnPad.CFrame = BASE * CFrame.new(0, 0.3, 100)
spawnPad.Transparency = 1
spawnPad.CanCollide = false
for _, child in ipairs(spawnPad:GetChildren()) do
	if child:IsA("Decal") then child:Destroy() end
end

print("Medieval village built!")
