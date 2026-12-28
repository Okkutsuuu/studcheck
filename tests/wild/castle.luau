-- Castle builder: put in ServerScriptService as a Script.
-- +Z is south (the front gate). G is the height of the castle ground above the baseplate.

local G = 8

local old = workspace:FindFirstChild("Castle")
if old then old:Destroy() end

local castle = Instance.new("Model")
castle.Name = "Castle"
castle.Parent = workspace

local STONE = Color3.fromRGB(145, 142, 136)
local DARKSTONE = Color3.fromRGB(100, 98, 96)
local WOOD = Color3.fromRGB(116, 78, 46)
local DARKWOOD = Color3.fromRGB(80, 52, 32)
local IRON = Color3.fromRGB(55, 56, 60)
local STEEL = Color3.fromRGB(185, 190, 196)
local RED = Color3.fromRGB(150, 28, 34)
local GOLD = Color3.fromRGB(225, 180, 55)
local GRASS = Color3.fromRGB(82, 130, 62)
local STRAW = Color3.fromRGB(205, 170, 95)
local ROOF = Color3.fromRGB(62, 68, 92)

local Mat = Enum.Material

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or castle
	return m
end

local function part(parent, name, size, cf, color, material, className)
	local p = Instance.new(className or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = typeof(cf) == "Vector3" and CFrame.new(cf) or cf
	p.Color = color
	p.Material = material or Mat.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- box from bounds; y values are measured from castle ground level
local function box(parent, name, x1, x2, y1, y2, z1, z2, color, material)
	return part(parent, name,
		Vector3.new(x2 - x1, y2 - y1, z2 - z1),
		Vector3.new((x1 + x2) / 2, G + (y1 + y2) / 2, (z1 + z2) / 2),
		color, material)
end

local function at(x, y, z)
	return Vector3.new(x, G + y, z)
end

-- upright cylinder
local function cylinder(parent, name, x, y1, y2, z, diameter, color, material)
	local p = part(parent, name, Vector3.new(1, 1, 1), CFrame.new(), color, material)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(y2 - y1, diameter, diameter)
	p.CFrame = CFrame.new(at(x, (y1 + y2) / 2, z)) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end

local function ball(parent, name, position, diameter, color, material)
	local p = part(parent, name, Vector3.new(diameter, diameter, diameter), position, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function beam(parent, name, a, b, thickness, color, material)
	return part(parent, name, Vector3.new(thickness, thickness, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b), color, material)
end

local function light(p, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 180, 100)
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
end

local function torch(parent, position)
	local t = model("Torch", parent)
	part(t, "Handle", Vector3.new(0.4, 2, 0.4), position, DARKWOOD, Mat.Wood)
	local flame = ball(t, "Flame", position + Vector3.new(0, 1.4, 0), 1, Color3.fromRGB(255, 140, 30), Mat.Neon)
	flame.CanCollide = false
	light(flame, 20, 1.5)
end

local function flag(parent, x, y, z)
	local f = model("Flag", parent)
	cylinder(f, "Pole", x, y, y + 14, z, 0.6, DARKWOOD, Mat.Wood)
	box(f, "Cloth", x + 0.3, x + 8, y + 9, y + 13.5, z - 0.15, z + 0.15, RED, Mat.Fabric)
	box(f, "Emblem", x + 2.8, x + 5.2, y + 10.2, y + 12.3, z - 0.2, z + 0.2, GOLD)
	ball(f, "Finial", at(x, y + 14.4, z), 1, GOLD, Mat.Metal)
end

local function merlons(parent, alongX, from, to, fixed, y)
	local count = math.floor((to - from) / 6)
	local spacing = (to - from) / count
	for i = 0, count - 1 do
		local c = from + spacing * (i + 0.5)
		if alongX then
			box(parent, "Merlon", c - 1.6, c + 1.6, y, y + 4, fixed - 1, fixed + 1, STONE, Mat.Cobblestone)
		else
			box(parent, "Merlon", fixed - 1, fixed + 1, y, y + 4, c - 1.6, c + 1.6, STONE, Mat.Cobblestone)
		end
	end
end

---------------- Grounds and moat ----------------
local grounds = model("Grounds")

local function ring(name, inner, outer, y1, y2, color, material)
	local m = model(name, grounds)
	box(m, "North", -outer, outer, y1, y2, -outer, -inner, color, material)
	box(m, "South", -outer, outer, y1, y2, inner, outer, color, material)
	box(m, "West", -outer, -inner, y1, y2, -inner, inner, color, material)
	box(m, "East", inner, outer, y1, y2, -inner, inner, color, material)
	return m
end

box(grounds, "Island", -90, 90, -G, 0, -90, 90, GRASS, Mat.Grass)
ring("OuterBank", 112, 140, -G, 0, GRASS, Mat.Grass)
ring("MoatBed", 90, 112, -G, -7, Color3.fromRGB(90, 75, 55), Mat.Ground)
local water = ring("MoatWater", 90, 112, -7, -2, Color3.fromRGB(40, 110, 150), Mat.Glass)
for _, w in water:GetChildren() do
	w.Transparency = 0.4
	w.CanCollide = false
end

local moatSteps = model("MoatSteps", grounds)
for i = 1, 6 do
	local z = 112 - (7 - i) * 1.5 + 0.75
	box(moatSteps, "Step" .. i, 18, 26, -7, -7 + i, z - 0.75, z + 0.75, DARKSTONE, Mat.Cobblestone)
end

part(grounds, "EntranceRamp", Vector3.new(24, G, 24),
	CFrame.new(0, G / 2, 152) * CFrame.Angles(0, math.pi, 0), GRASS, Mat.Grass, "WedgePart")

box(grounds, "Road", -9, 9, 0, 0.15, 112, 140, Color3.fromRGB(150, 125, 95), Mat.Ground)
box(grounds, "GateRoad", -10, 10, 0, 0.2, 80, 90, DARKSTONE, Mat.Cobblestone)
box(grounds, "Courtyard", -66, 66, 0, 0.2, -66, 66, Color3.fromRGB(130, 122, 110), Mat.Cobblestone)
box(grounds, "GatePassageFloor", -10, 10, 0, 0.2, 66, 80, DARKSTONE, Mat.Cobblestone)

---------------- Drawbridge ----------------
local bridge = model("Drawbridge")
for i = 0, 10 do
	box(bridge, "Plank", -9, 9, -0.8, 0.3, 90 + i * 2, 91.9 + i * 2, WOOD, Mat.WoodPlanks)
end
for _, x in {-8.5, 8.5} do
	box(bridge, "SideBeam", x - 0.7, x + 0.7, -1.4, -0.8, 89, 113, DARKWOOD, Mat.Wood)
	beam(bridge, "Chain", at(x, 24, 80), at(x, 0.5, 111), 0.6, IRON, Mat.Metal)
end

---------------- Gatehouse ----------------
local gate = model("Gatehouse")
for _, side in {-1, 1} do
	local x = side * 17
	box(gate, "GateTower", x - 7, x + 7, 0, 38, 60, 80, STONE, Mat.Cobblestone)
	box(gate, "Trim", x - 7.5, x + 7.5, 34, 35, 59.5, 80.5, DARKSTONE, Mat.Slate)
	merlons(gate, true, x - 7, x + 7, 79, 38)
	merlons(gate, true, x - 7, x + 7, 61, 38)
	merlons(gate, false, 62, 78, x + side * 6, 38)
	for _, y in {16, 27} do
		box(gate, "ArrowSlit", x - 0.5, x + 0.5, y, y + 5, 79.9, 80.2, Color3.new(0, 0, 0))
	end
	flag(gate, x, 38, 70)
	torch(gate, at(side * 12, 8, 80.6))
	box(gate, "OpenDoor", side * 9.4 - 0.5, side * 9.4 + 0.5, 0.2, 17, 60.5, 70, DARKWOOD, Mat.WoodPlanks)
end
box(gate, "Arch", -10, 10, 18, 34, 60, 80, STONE, Mat.Cobblestone)
merlons(gate, true, -10, 10, 79, 34)
merlons(gate, true, -10, 10, 61, 34)
box(gate, "Crest", -4, 4, 22, 30, 80, 80.4, RED, Mat.Fabric)
box(gate, "CrestEmblem", -1.5, 1.5, 24, 28, 80.4, 80.6, GOLD, Mat.Metal)

local portcullis = model("Portcullis", gate)
for x = -8, 8, 4 do
	box(portcullis, "Bar", x - 0.3, x + 0.3, 13, 18, 75.7, 76.3, IRON, Mat.Metal)
	box(portcullis, "Spike", x - 0.15, x + 0.15, 12, 13, 75.85, 76.15, IRON, Mat.Metal)
end
for _, y in {14.5, 17} do
	box(portcullis, "Crossbar", -10, 10, y, y + 0.5, 75.8, 76.2, IRON, Mat.Metal)
end

---------------- Walls ----------------
local walls = model("Walls")

local function wall(name, x1, x2, z1, z2, alongX, outer)
	local m = model(name, walls)
	box(m, "Body", x1, x2, 0, 24, z1, z2, STONE, Mat.Cobblestone)
	if alongX then
		merlons(m, true, x1, x2, outer, 24)
	else
		merlons(m, false, z1, z2, outer, 24)
	end
end

wall("NorthWall", -60, 60, -74, -66, true, -73)
wall("SouthWestWall", -60, -24, 66, 74, true, 73)
wall("SouthEastWall", 24, 60, 66, 74, true, 73)
wall("WestWall", -74, -66, -60, 60, false, -73)
wall("EastWall", 66, 74, -60, 60, false, 73)

local stairs = model("WallStairs", walls)
for i = 1, 24 do
	local z = 46 - 1.5 * i
	box(stairs, "Step" .. i, -66, -60, 0, i, z, z + 1.5, DARKSTONE, Mat.Cobblestone)
end

---------------- Corner towers ----------------
local towerSpots = {
	{"NorthWestTower", -70, -70}, {"NorthEastTower", 70, -70},
	{"SouthWestTower", -70, 70}, {"SouthEastTower", 70, 70},
}
for _, spot in towerSpots do
	local name, x, z = spot[1], spot[2], spot[3]
	local t = model(name)
	cylinder(t, "Base", x, 0, 3, z, 26, DARKSTONE, Mat.Slate)
	cylinder(t, "Body", x, 0, 38, z, 24, STONE, Mat.Cobblestone)
	cylinder(t, "Crown", x, 36, 40, z, 27, DARKSTONE, Mat.Slate)
	for i = 0, 13 do
		local cf = CFrame.new(at(x, 42, z)) * CFrame.Angles(0, i / 14 * math.pi * 2, 0) * CFrame.new(0, 0, 12.3)
		part(t, "Merlon", Vector3.new(3.2, 4, 2), cf, STONE, Mat.Cobblestone)
	end
	for i = 0, 3 do
		local turn = CFrame.new(at(x, 30, z)) * CFrame.Angles(0, math.pi / 4 + i * math.pi / 2, 0)
		part(t, "ArrowSlit", Vector3.new(1, 5, 0.5), turn * CFrame.new(0, 0, 11.95), Color3.new(0, 0, 0))
	end
	flag(t, x, 40, z)
end

---------------- Well ----------------
local well = model("Well")
local wx, wz = 0, 24
for i = 0, 11 do
	local cf = CFrame.new(at(wx, 1.7, wz)) * CFrame.Angles(0, i / 12 * math.pi * 2, 0) * CFrame.new(0, 0, 4.5)
	part(well, "RimStone", Vector3.new(2.5, 3.4, 1.2), cf, STONE, Mat.Cobblestone)
end
cylinder(well, "Water", wx, 0.2, 1.2, wz, 8.4, Color3.fromRGB(35, 90, 135), Mat.Glass)
for _, side in {-1, 1} do
	box(well, "Post", wx + side * 4.5 - 0.4, wx + side * 4.5 + 0.4, 0, 10, wz - 0.4, wz + 0.4, DARKWOOD, Mat.Wood)
end
box(well, "Crank", wx - 5.5, wx + 5.5, 7.8, 8.3, wz - 0.25, wz + 0.25, WOOD, Mat.Wood)
box(well, "Rope", wx - 0.1, wx + 0.1, 4.5, 7.8, wz - 0.1, wz + 0.1, STRAW, Mat.Fabric)
cylinder(well, "Bucket", wx, 3, 4.5, wz, 1.8, WOOD, Mat.WoodPlanks)
for _, side in {-1, 1} do
	part(well, "Roof", Vector3.new(12, 0.5, 4.8),
		CFrame.new(at(wx, 11, wz + side * 2)) * CFrame.Angles(side * math.rad(28), 0, 0), RED, Mat.WoodPlanks)
end

---------------- Training dummies ----------------
for i, z in {6, 20, 34} do
	local d = model("TrainingDummy" .. i)
	local x = -40
	box(d, "Base", x - 2, x + 2, 0.2, 0.8, z - 2, z + 2, DARKWOOD, Mat.Wood)
	box(d, "Post", x - 0.4, x + 0.4, 0.8, 3.5, z - 0.4, z + 0.4, WOOD, Mat.Wood)
	box(d, "Torso", x - 1, x + 1, 3.5, 7, z - 1.4, z + 1.4, STRAW, Mat.Fabric)
	box(d, "Arms", x - 0.35, x + 0.35, 5.8, 6.5, z - 3.2, z + 3.2, WOOD, Mat.Wood)
	ball(d, "Head", at(x, 8.1, z), 2.3, STRAW, Mat.Fabric)
	box(d, "TargetOuter", x + 1, x + 1.15, 4.4, 6.2, z - 0.9, z + 0.9, RED)
	box(d, "TargetCenter", x + 1.15, x + 1.25, 5, 5.6, z - 0.3, z + 0.3, GOLD)
end

---------------- Great hall ----------------
local hall = model("GreatHall")
local shell = model("Structure", hall)

box(shell, "Floor", -26, 26, 0.2, 0.4, -64, -8, DARKWOOD, Mat.WoodPlanks)
box(shell, "NorthWall", -26, 26, 0, 22, -64, -62, STONE, Mat.Brick)
box(shell, "WestWall", -26, -24, 0, 22, -62, -10, STONE, Mat.Brick)
box(shell, "EastWall", 24, 26, 0, 22, -62, -10, STONE, Mat.Brick)
box(shell, "SouthWallLeft", -26, -7, 0, 22, -10, -8, STONE, Mat.Brick)
box(shell, "SouthWallRight", 7, 26, 0, 22, -10, -8, STONE, Mat.Brick)
box(shell, "DoorLintel", -7, 7, 15, 22, -10, -8, STONE, Mat.Brick)
for _, side in {-1, 1} do
	-- wedges rise toward the ridge in the middle
	part(shell, "Roof", Vector3.new(58, 14, 27),
		CFrame.new(at(side * 13.5, 29, -36)) * CFrame.Angles(0, -side * math.pi / 2, 0),
		ROOF, Mat.Slate, "WedgePart")
	box(shell, "DoorFrame", side * 7.5 - 0.5, side * 7.5 + 0.5, 0, 15.5, -8.2, -7.5, DARKWOOD, Mat.Wood)
	torch(hall, at(side * 10, 8, -7.4))
	for _, z in {-52, -36, -20} do
		local glass = Color3.fromRGB(255, 205, 120)
		box(shell, "Window", side * 26 - 0.15, side * 26 + 0.15, 9, 17, z - 2, z + 2, glass, Mat.Neon)
		box(shell, "Window", side * 24 - 0.15, side * 24 + 0.15, 9, 17, z - 2, z + 2, glass, Mat.Neon)
	end
end

box(hall, "Carpet", -3.5, 3.5, 0.4, 0.55, -50, -8, RED, Mat.Fabric)

for i, x in {-12, 12} do
	local t = model("LongTable" .. i, hall)
	box(t, "Top", x - 3, x + 3, 3.2, 3.8, -44, -16, WOOD, Mat.WoodPlanks)
	for _, z in {-42, -30, -18} do
		box(t, "Leg", x - 2, x + 2, 0.4, 3.2, z - 0.5, z + 0.5, DARKWOOD, Mat.Wood)
	end
	for z = -41, -19, 5.5 do
		cylinder(t, "Plate", x - 1.6, 3.8, 3.95, z, 1.6, STEEL, Mat.Metal)
		cylinder(t, "Goblet", x + 1.2, 3.8, 4.8, z, 0.6, GOLD, Mat.Metal)
	end
	for _, side in {-1, 1} do
		local b = model("Bench", hall)
		local bx = x + side * 5
		box(b, "Seat", bx - 1, bx + 1, 1.8, 2.3, -44, -16, WOOD, Mat.WoodPlanks)
		for _, z in {-42, -30, -18} do
			box(b, "Leg", bx - 0.8, bx + 0.8, 0.4, 1.8, z - 0.4, z + 0.4, DARKWOOD, Mat.Wood)
		end
	end
end

local dais = model("Dais", hall)
box(dais, "LowerStep", -13, 13, 0.4, 1.4, -62, -49, DARKSTONE, Mat.Marble)
box(dais, "UpperStep", -10, 10, 1.4, 2.4, -62, -52, STONE, Mat.Marble)
box(dais, "Carpet", -3.5, 3.5, 2.4, 2.5, -58, -52, RED, Mat.Fabric)

local throne = model("Throne", hall)
box(throne, "Base", -3, 3, 2.4, 3.9, -61, -56.5, GOLD, Mat.Metal)
local seat = part(throne, "Seat", Vector3.new(4, 0.6, 3.6), CFrame.new(at(0, 4.2, -58.5)) * CFrame.Angles(0, math.pi, 0), RED, Mat.Fabric, "Seat")
seat.Disabled = false
box(throne, "Back", -3, 3, 3.9, 13, -61.5, -60.3, GOLD, Mat.Metal)
box(throne, "BackCushion", -2, 2, 4.8, 11, -60.3, -60.1, RED, Mat.Fabric)
for _, side in {-1, 1} do
	box(throne, "Armrest", side * 2.6 - 0.5, side * 2.6 + 0.5, 3.9, 5.8, -60.3, -56.5, GOLD, Mat.Metal)
	ball(throne, "Finial", at(side * 2.5, 13.5, -60.9), 1.3, GOLD, Mat.Metal)
	torch(hall, at(side * 8, 6, -61))
end

local function banner(x1, x2, z1, z2)
	local b = model("Banner", hall)
	box(b, "Cloth", x1, x2, 7, 18, z1, z2, RED, Mat.Fabric)
	box(b, "Rod", x1 - 0.2, x2 + 0.2, 18, 18.5, z1 - 0.2, z2 + 0.2, GOLD, Mat.Metal)
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local dx = math.min(x2 - x1, 2.5) / 2 + 0.05
	local dz = math.min(z2 - z1, 2.5) / 2 + 0.05
	box(b, "Emblem", cx - dx, cx + dx, 12, 14.5, cz - dz, cz + dz, GOLD)
end
banner(-9, -5, -62, -61.8)
banner(5, 9, -62, -61.8)
for _, z in {-44, -28} do
	banner(-24, -23.8, z - 2, z + 2)
	banner(23.8, 24, z - 2, z + 2)
end

for i, z in {-48, -34, -20} do
	local c = model("Chandelier" .. i, hall)
	box(c, "Chain", -0.15, 0.15, 17, 22, z - 0.15, z + 0.15, IRON, Mat.Metal)
	cylinder(c, "Wheel", 0, 16.5, 17, z, 7, DARKWOOD, Mat.Wood)
	for _, o in {Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)} do
		local flame = ball(c, "Candle", at(0, 17.5, z) + o, 0.8, Color3.fromRGB(255, 190, 80), Mat.Neon)
		light(flame, 24, 0.7)
	end
end

---------------- Armory ----------------
local armory = model("Armory")
box(armory, "Floor", 34, 64, 0.2, 0.4, -2, 30, DARKSTONE, Mat.Slate)
box(armory, "NorthWall", 34, 64, 0, 14, -2, 0, STONE, Mat.Brick)
box(armory, "SouthWall", 34, 64, 0, 14, 28, 30, STONE, Mat.Brick)
box(armory, "EastWall", 62, 64, 0, 14, 0, 28, STONE, Mat.Brick)
box(armory, "WestWallNorth", 34, 36, 0, 14, 0, 9, STONE, Mat.Brick)
box(armory, "WestWallSouth", 34, 36, 0, 14, 19, 28, STONE, Mat.Brick)
box(armory, "DoorLintel", 34, 36, 11, 14, 9, 19, DARKWOOD, Mat.Wood)
box(armory, "Roof", 33, 65, 14, 15, -3, 31, ROOF, Mat.Slate)
local lamp = box(armory, "Lantern", 48, 50, 12.5, 14, 13, 15, Color3.fromRGB(255, 190, 90), Mat.Neon)
light(lamp, 30, 1.5)
torch(armory, at(33.4, 7, 7))
torch(armory, at(33.4, 7, 21))

-- sword rack on the north wall
local swords = model("SwordRack", armory)
box(swords, "LowerRail", 39, 57, 2, 2.5, 0, 1.2, WOOD, Mat.Wood)
box(swords, "UpperRail", 39, 57, 5, 5.5, 0, 0.6, WOOD, Mat.Wood)
for x = 41, 55, 3.5 do
	box(swords, "Blade", x - 0.25, x + 0.25, 2.5, 6.5, 0.7, 0.9, STEEL, Mat.Metal)
	box(swords, "Guard", x - 0.9, x + 0.9, 6.5, 6.9, 0.6, 1, GOLD, Mat.Metal)
	box(swords, "Grip", x - 0.2, x + 0.2, 6.9, 8.2, 0.6, 1, DARKWOOD, Mat.Wood)
end

-- spear rack on the south wall
local spears = model("SpearRack", armory)
box(spears, "Base", 39, 57, 0.4, 1.2, 26.4, 28, DARKWOOD, Mat.Wood)
box(spears, "Rail", 39, 57, 6, 6.5, 27.2, 28, WOOD, Mat.Wood)
for x = 40.5, 55.5, 3 do
	box(spears, "Shaft", x - 0.15, x + 0.15, 1.2, 10, 26.9, 27.2, WOOD, Mat.Wood)
	box(spears, "Tip", x - 0.35, x + 0.35, 10, 11.4, 26.95, 27.15, STEEL, Mat.Metal)
end

for i, z in {5, 14, 23} do
	local s = model("Shield" .. i, armory)
	box(s, "Face", 61.6, 62, 5, 10, z - 2, z + 2, RED, Mat.Metal)
	box(s, "Boss", 61.3, 61.6, 6.5, 8.5, z - 0.8, z + 0.8, GOLD, Mat.Metal)

	local a = model("ArmorStand" .. i, armory)
	box(a, "Base", 55, 58, 0.4, 0.8, z - 1.5, z + 1.5, DARKWOOD, Mat.Wood)
	for _, side in {-0.6, 0.6} do
		box(a, "Leg", 56, 57, 0.8, 3.6, z + side - 0.45, z + side + 0.45, STEEL, Mat.Metal)
	end
	box(a, "Chestplate", 55.6, 57.4, 3.6, 6.6, z - 1.3, z + 1.3, STEEL, Mat.Metal)
	ball(a, "Helmet", at(56.5, 7.6, z), 2.1, STEEL, Mat.Metal)
	box(a, "Plume", 56.2, 56.8, 8.4, 9.6, z - 0.2, z + 0.2, RED, Mat.Fabric)
end

local anvil = model("Anvil", armory)
box(anvil, "Stump", 40, 43, 0.4, 2.2, 21, 24, DARKWOOD, Mat.Wood)
box(anvil, "Waist", 40.8, 42.2, 2.2, 3, 21.8, 23.2, IRON, Mat.Metal)
box(anvil, "Top", 39.5, 43.5, 3, 3.9, 21.5, 23.5, IRON, Mat.Metal)

for i, spot in {{38, 3}, {41, 3}, {38, 6}} do
	local b = model("Barrel" .. i, armory)
	cylinder(b, "Body", spot[1], 0.4, 4, spot[2], 2.6, WOOD, Mat.WoodPlanks)
	cylinder(b, "LowerBand", spot[1], 1, 1.3, spot[2], 2.75, IRON, Mat.Metal)
	cylinder(b, "UpperBand", spot[1], 3.1, 3.4, spot[2], 2.75, IRON, Mat.Metal)
end

---------------- Spawn ----------------
for _, s in workspace:GetDescendants() do
	if s:IsA("SpawnLocation") then
		s.Enabled = false
		s.CanCollide = false
		s.Transparency = 1
	end
end
local spawnPad = part(castle, "CastleSpawn", Vector3.new(8, 1, 8), at(0, 0.5, 128), DARKSTONE, Mat.Slate, "SpawnLocation")
spawnPad.Neutral = true
spawnPad.Duration = 0

-- move anyone who joined before the castle was built
for _, player in game:GetService("Players"):GetPlayers() do
	if player.Character then
		player.Character:PivotTo(CFrame.new(at(0, 5, 128)))
	end
end
