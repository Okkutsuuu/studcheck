-- Museum builder: put in ServerScriptService. The entrance faces +Z.

local old = workspace:FindFirstChild("Museum")
if old then
	old:Destroy()
end

local FLOOR = 1   -- top of the ground floor
local UPPER = 17  -- top of the upper floor, and the roof line of single-storey rooms
local TALL = 33   -- roof line of the two-storey halls

local Material = Enum.Material
local rgb = Color3.fromRGB
local V = Vector3.new

local WALL = rgb(228, 220, 204)
local TRIM = rgb(120, 92, 66)
local WOOD = rgb(122, 80, 48)
local DARKWOOD = rgb(78, 50, 32)
local GOLD = rgb(212, 170, 70)
local BRASS = rgb(190, 155, 85)
local RED = rgb(150, 30, 40)
local BONE = rgb(226, 214, 180)
local STONE = rgb(190, 186, 178)
local GLASS = rgb(190, 225, 240)
local BLACK = rgb(30, 30, 30)
local WHITE = rgb(245, 245, 240)

local museum = Instance.new("Model")
museum.Name = "Museum"

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or museum
	return m
end

local function part(parent, name, size, place, color, material, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = typeof(place) == "CFrame" and place or CFrame.new(place)
	p.Color = color
	p.Material = material or Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function box(parent, name, x1, x2, y1, y2, z1, z2, color, material, transparency)
	return part(parent, name, V(x2 - x1, y2 - y1, z2 - z1),
		V((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2), color, material, transparency)
end

-- Upright cylinder whose base sits at the given position
local function cylinder(parent, name, base, height, diameter, color, material, transparency)
	local p = part(parent, name, V(height, diameter, diameter),
		CFrame.new(base + V(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color, material, transparency)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, position, diameter, color, material)
	local p = part(parent, name, V(diameter, diameter, diameter), position, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function beam(parent, name, a, b, thickness, color, material)
	return part(parent, name, V(thickness, thickness, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b), color, material)
end

local function sign(parent, name, position, facing, width, height, text, background, textColor)
	local p = part(parent, name, V(width, height, 0.3),
		CFrame.lookAt(position, position + facing), background or DARKWOOD, Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Garamond
	label.TextScaled = true
	label.TextColor3 = textColor or GOLD
	label.Text = text
	label.Parent = gui
	return p
end

---------------------------------------------------------------- Structure
local structure = model("Structure")
local floors = model("Floors", structure)
local walls = model("Walls", structure)
local roofs = model("Roofs", structure)

box(floors, "EntranceFloor", -24, 24, 0, FLOOR, 20, 60, rgb(205, 195, 180), Material.Marble)
box(floors, "DinosaurHallFloor", -24, 24, 0, FLOOR, -60, 20, rgb(120, 112, 104), Material.Slate)
box(floors, "GalleryFloor", -60, -24, 0, FLOOR, -10, 60, rgb(140, 96, 62), Material.WoodPlanks)
box(floors, "CaseRoomFloor", -60, -24, 0, FLOOR, -60, -10, rgb(70, 74, 92), Material.Fabric)
box(floors, "GiftShopFloor", 24, 60, 0, FLOOR, 20, 60, rgb(170, 130, 90), Material.WoodPlanks)
box(floors, "StairHallFloor", 24, 60, 0, FLOOR, -60, 20, rgb(190, 180, 165), Material.Marble)

-- Upper gallery floor, leaving a stairwell at x 48..60, z -18..14
box(floors, "UpperFloorWest", 24.5, 48, UPPER - 1, UPPER, -59.5, 19.5, WOOD, Material.WoodPlanks)
box(floors, "UpperFloorNorth", 48, 59.5, UPPER - 1, UPPER, -59.5, -18, WOOD, Material.WoodPlanks)
box(floors, "UpperFloorSouth", 48, 59.5, UPPER - 1, UPPER, 14, 19.5, WOOD, Material.WoodPlanks)

-- A wall along the X or Z axis. Openings are {from, to, bottom, top, glass}.
local function wall(name, axis, fixed, from, to, top, openings)
	openings = openings or {}
	local group = model(name, walls)
	local function piece(pieceName, a, b, y1, y2, thickness, color, material, transparency)
		if axis == "X" then
			box(group, pieceName, a, b, y1, y2, fixed - thickness / 2, fixed + thickness / 2, color, material, transparency)
		else
			box(group, pieceName, fixed - thickness / 2, fixed + thickness / 2, y1, y2, a, b, color, material, transparency)
		end
	end
	local cuts = { from, to }
	for _, o in openings do
		table.insert(cuts, o[1])
		table.insert(cuts, o[2])
	end
	table.sort(cuts)
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		if b - a > 0.01 then
			local holes = {}
			for _, o in openings do
				if o[1] <= a and o[2] >= b then
					table.insert(holes, o)
				end
			end
			table.sort(holes, function(p, q)
				return p[3] < q[3]
			end)
			local y = FLOOR
			for _, h in holes do
				if h[3] > y then
					piece("Wall", a, b, y, h[3], 1, WALL)
				end
				y = h[4]
			end
			if top > y then
				piece("Wall", a, b, y, top, 1, WALL)
			end
		end
	end
	for _, o in openings do
		if o[5] then
			piece("Window", o[1], o[2], o[3], o[4], 0.2, GLASS, Material.Glass, 0.6)
		end
		piece("Lintel", o[1], o[2], o[4], o[4] + 0.5, 1.3, TRIM, Material.Wood)
	end
end

local function door(a, b)
	return { a, b, FLOOR, 13 }
end

wall("SouthWallGallery", "X", 60, -60.5, -24, UPPER)
wall("SouthWallEntrance", "X", 60, -24, 24, UPPER, {
	door(-8, 8), { -20, -12, 5, 12, true }, { 12, 20, 5, 12, true },
})
wall("SouthWallShop", "X", 60, 24, 60.5, UPPER, { { 29, 39, 5, 12, true }, { 45, 55, 5, 12, true } })
wall("EntranceDinoWall", "X", 20, -23.5, 23.5, TALL, { door(-8, 8) })
wall("EntranceGalleryWall", "Z", -24, 20.5, 59.5, UPPER, { door(32, 44) })
wall("EntranceShopWall", "Z", 24, 20.5, 59.5, UPPER, { door(32, 44) })
wall("DinoWestWall", "Z", -24, -59.5, 20.5, TALL, { door(-36, -24), door(2, 14) })
wall("GalleryCaseWall", "X", -10, -59.5, -24.5, UPPER, { door(-48, -36) })
wall("DinoEastWall", "Z", 24, -59.5, 20.5, TALL, {
	door(-4, 8), { -54, -30, UPPER, 28 }, { -20, 12, UPPER, 28 },
})
wall("ShopStairWall", "X", 20, 24.5, 59.5, TALL)
wall("WestOuterWall", "Z", -60, -59.5, 59.5, UPPER)
wall("NorthWallCases", "X", -60, -60.5, -24, UPPER)
wall("NorthWallTall", "X", -60, -24, 60.5, TALL, { { -18, -6, 21, 29, true }, { 6, 18, 21, 29, true } })
wall("EastWallTall", "Z", 60, -59.5, 20.5, TALL, { { -12, -2, 22, 29, true }, { 2, 12, 22, 29, true } })
wall("EastWallShop", "Z", 60, 20.5, 59.5, UPPER)

local ROOF = rgb(96, 90, 88)
box(roofs, "WestWingRoof", -61, -24.5, UPPER, UPPER + 1, -61, 61, ROOF, Material.Concrete)
box(roofs, "EntranceRoof", -24.5, 24.5, UPPER, UPPER + 1, 20.5, 61, ROOF, Material.Concrete)
box(roofs, "ShopRoof", 24.5, 61, UPPER, UPPER + 1, 20.5, 61, ROOF, Material.Concrete)
box(roofs, "TallHallRoof", -24.5, 61, TALL, TALL + 1, -61, 20.5, ROOF, Material.Concrete)

---------------------------------------------------------------- Furniture helpers
local lights = model("Lights")
local function lamp(x, ceiling, z, range)
	local m = model("CeilingLamp", lights)
	local p = box(m, "Panel", x - 2, x + 2, ceiling - 0.4, ceiling, z - 2, z + 2, rgb(255, 244, 214), Material.Neon)
	local light = Instance.new("PointLight")
	light.Range = range or 30
	light.Brightness = 0.8
	light.Color = rgb(255, 236, 205)
	light.Parent = p
end

for _, x in { -12, 12 } do
	for _, z in { 30, 50 } do lamp(x, UPPER, z) end
	for _, z in { -48, -22, 6 } do lamp(x, TALL, z, 45) end
end
for _, z in { -48, -28, 4, 26, 48 } do
	lamp(-42, UPPER, z)
end
for _, z in { 30, 50 } do lamp(42, UPPER, z) end
for _, z in { -48, -28, -6, 12 } do
	lamp(36, UPPER - 1, z, 24) -- under the upper floor
	lamp(40, TALL, z)
end

local function bench(x, floorY, z, alongX, parent)
	local m = model("Bench", parent)
	local base = CFrame.new(x, floorY, z) * CFrame.Angles(0, alongX and 0 or math.rad(90), 0)
	part(m, "Seat", V(8, 0.5, 2.6), base * CFrame.new(0, 1.75, 0), WOOD, Material.Wood)
	for _, dx in { -3.3, 3.3 } do
		part(m, "Leg", V(0.5, 1.5, 2.2), base * CFrame.new(dx, 0.75, 0), BLACK, Material.Metal)
	end
end

local function ropeBarrier(name, floorY, from, to, parent)
	local m = model(name, parent)
	local count = math.max(1, math.ceil((to - from).Magnitude / 6))
	local previous
	for i = 0, count do
		local at = from:Lerp(to, i / count)
		local base = V(at.X, floorY, at.Z)
		cylinder(m, "PostBase", base, 0.3, 1.4, BRASS, Material.Metal)
		cylinder(m, "Post", base, 3.2, 0.4, BRASS, Material.Metal)
		ball(m, "PostCap", base + V(0, 3.3, 0), 0.7, GOLD, Material.Metal)
		local top = base + V(0, 3, 0)
		if previous then
			local middle = (previous + top) / 2 - V(0, 0.6, 0)
			beam(m, "Rope", previous, middle, 0.3, RED, Material.Fabric)
			beam(m, "Rope", middle, top, 0.3, RED, Material.Fabric)
		end
		previous = top
	end
end

local function railing(name, floorY, from, to, parent)
	local m = model(name, parent)
	local count = math.max(1, math.ceil((to - from).Magnitude / 2.5))
	for i = 0, count do
		local at = from:Lerp(to, i / count)
		cylinder(m, "Baluster", V(at.X, floorY, at.Z), 3.5, 0.35, BLACK, Material.Metal)
	end
	beam(m, "Handrail", V(from.X, floorY + 3.7, from.Z), V(to.X, floorY + 3.7, to.Z), 0.5, DARKWOOD, Material.Wood)
end

---------------------------------------------------------------- Exterior
local exterior = model("Exterior")
box(exterior, "FrontStep", -14, 14, 0, 0.5, 60.5, 70, STONE, Material.Concrete)
for _, x in { -10.5, 10.5, -22, 22 } do
	local column = model("Column", exterior)
	box(column, "Base", x - 1.75, x + 1.75, 0, 1.5, 62.5, 66, STONE, Material.Marble)
	cylinder(column, "Shaft", V(x, 1.5, 64.25), 14.5, 2.5, WHITE, Material.Marble)
	box(column, "Capital", x - 1.75, x + 1.75, 16, UPPER, 62.5, 66, STONE, Material.Marble)
end
box(exterior, "PorticoRoof", -25, 25, UPPER, UPPER + 1.5, 61, 67, STONE, Material.Marble)
sign(exterior, "MuseumSign", V(0, 15.2, 60.7), V(0, 0, 1), 16, 2.8, "MUSEUM")

---------------------------------------------------------------- Entrance hall
local entrance = model("EntranceHall")
box(entrance, "Carpet", -5, 5, FLOOR, FLOOR + 0.1, 20.5, 59.5, RED, Material.Fabric)

local desk = model("TicketDesk", entrance)
box(desk, "Counter", -20, -10, FLOOR, 4.5, 49, 51, DARKWOOD, Material.Wood)
box(desk, "CounterSide", -12, -10, FLOOR, 4.5, 51, 56, DARKWOOD, Material.Wood)
box(desk, "CounterTop", -20.3, -9.7, 4.5, 4.9, 48.7, 51.3, WHITE, Material.Marble)
box(desk, "SideTop", -12.3, -9.7, 4.5, 4.9, 51.3, 56.3, WHITE, Material.Marble)
box(desk, "Register", -17, -15, 4.9, 6, 49.5, 50.7, BLACK, Material.Metal)
box(desk, "Screen", -16.8, -15.2, 6, 7, 49.6, 49.9, rgb(80, 190, 220), Material.Neon)
box(desk, "TicketStack", -13.5, -12.3, 4.9, 5.4, 49.5, 50.3, rgb(240, 200, 90))
box(desk, "StoolSeat", -17, -15, 3, 3.5, 53, 55, RED, Material.Fabric)
cylinder(desk, "StoolLeg", V(-16, FLOOR, 54), 2, 0.6, BLACK, Material.Metal)
sign(desk, "TicketSign", V(-15, 3, 48.8), V(0, 0, -1), 7, 1.8, "TICKETS")

ropeBarrier("QueueRope", FLOOR, V(-20, 0, 45.5), V(-9, 0, 45.5), entrance)
bench(15, FLOOR, 26, true, entrance)
bench(15, FLOOR, 52, true, entrance)
bench(-15, FLOOR, 26, true, entrance)

for _, x in { -21, 21 } do
	for _, z in { 23, 57 } do
		local plant = model("PottedPlant", entrance)
		cylinder(plant, "Pot", V(x, FLOOR, z), 2.2, 2.4, rgb(160, 90, 60), Material.Brick)
		ball(plant, "Leaves", V(x, FLOOR + 4, z), 4, rgb(60, 125, 60), Material.Grass)
	end
end
sign(entrance, "DinosaurSign", V(0, 15, 20.7), V(0, 0, 1), 12, 2, "DINOSAUR HALL")
sign(entrance, "GallerySign", V(-23.3, 15, 38), V(1, 0, 0), 10, 2, "GALLERY")
sign(entrance, "ShopSign", V(23.3, 15, 38), V(-1, 0, 0), 10, 2, "GIFT SHOP")

---------------------------------------------------------------- Dinosaur hall
local dinoHall = model("DinosaurHall")
local plinth = model("Plinth", dinoHall)
box(plinth, "Base", -10, 10, FLOOR, 2.5, -43, 1, rgb(80, 76, 72), Material.Granite)
box(plinth, "Top", -9.5, 9.5, 2.5, 3, -42.5, 0.5, rgb(196, 170, 120), Material.Sand)

local rex = model("TRexSkeleton", dinoHall)
local function bone(name, a, b, thickness)
	beam(rex, name, a, b, thickness, BONE)
	ball(rex, name .. "Joint", b, thickness * 1.25, BONE)
end

local spine = {
	V(0, 7, -41), V(0, 8, -38), V(0, 9.5, -35), V(0, 11, -32), V(0, 12.5, -29), V(0, 14, -26),
	V(0, 15, -22), V(0, 15.5, -19), V(0, 16, -16), V(0, 16.5, -13), V(0, 18, -10),
	V(0, 20.5, -8.5), V(0, 21.5, -6),
}
for i = 1, #spine - 1 do
	local thickness = math.min(0.4 + i * 0.2, 1.5)
	bone("Vertebra", spine[i], spine[i + 1], thickness)
	local middle = (spine[i] + spine[i + 1]) / 2
	part(rex, "VertebraSpike", V(0.3, 1.4, 0.6), middle + V(0, thickness / 2 + 0.5, 0), BONE)
end

-- Ribs
for i, z in { -20.5, -18.5, -16.5, -14.5, -12.5 } do
	local y = 15.2 + (i - 1) * 0.35
	local size = 1 - math.abs(i - 3) * 0.12
	for _, s in { -1, 1 } do
		local shoulder = V(s * 3.2 * size, y - 2, z)
		local low = V(s * 3 * size, y - 5 * size, z + 0.4)
		local tip = V(s * 1, y - 7 * size, z + 0.8)
		bone("Rib", V(0, y, z), shoulder, 0.45)
		bone("Rib", shoulder, low, 0.4)
		bone("Rib", low, tip, 0.3)
	end
end

-- Hips, legs and arms
bone("Pelvis", V(-2.5, 14.5, -22), V(2.5, 14.5, -22), 1.6)
for _, s in { -1, 1 } do
	local hip = V(s * 2.8, 14.3, -22)
	local knee = V(s * 3.8, 9.5, -18)
	local ankle = V(s * 3.8, 5, -23)
	local foot = V(s * 3.8, 3.5, -20.5)
	bone("Thigh", hip, knee, 1.4)
	bone("Shin", knee, ankle, 1.1)
	bone("Ankle", ankle, foot, 0.9)
	for _, dx in { -1.2, 0, 1.2 } do
		bone("Toe", foot, foot + V(dx, -0.2, 2.8), 0.5)
	end
	local shoulder = V(s * 2.4, 13.5, -13)
	local elbow = V(s * 3, 11, -11.5)
	local hand = V(s * 2.8, 11.3, -9)
	bone("ShoulderBlade", V(0, 16, -15), shoulder, 0.6)
	bone("UpperArm", shoulder, elbow, 0.6)
	bone("Forearm", elbow, hand, 0.45)
	bone("Claw", hand, hand + V(s * 0.4, -0.8, 0.8), 0.25)
	bone("Claw", hand, hand + V(-s * 0.3, -0.8, 0.8), 0.25)
end

-- Skull with an open jaw, facing the entrance
part(rex, "Cranium", V(4, 3.4, 3.4), V(0, 22, -5), BONE)
part(rex, "Snout", V(2.8, 2, 4.6), V(0, 21.6, -1.2), BONE)
part(rex, "BrowRidge", V(4.4, 0.7, 1.4), V(0, 23.9, -4.2), BONE)
for _, s in { -1, 1 } do
	part(rex, "EyeSocket", V(0.2, 1.3, 1.3), V(s * 2.05, 22.5, -4.4), BLACK)
	part(rex, "Nostril", V(0.2, 0.6, 0.8), V(s * 1.45, 22, 0), BLACK)
	for z = -2.8, 0.8, 0.9 do
		part(rex, "UpperTooth", V(0.3, 0.9, 0.35), V(s * 1.2, 20.15, z), WHITE)
	end
end
local jaw = CFrame.new(0, 20.3, -5.5) * CFrame.Angles(math.rad(18), 0, 0)
part(rex, "LowerJaw", V(2.6, 0.9, 6.6), jaw * CFrame.new(0, -0.6, 3.3), BONE)
for _, s in { -1, 1 } do
	for z = 3, 6.2, 0.8 do
		part(rex, "LowerTooth", V(0.3, 0.8, 0.3), jaw * CFrame.new(s * 1.1, 0.25, z), WHITE)
	end
end

for _, top in { spine[4], spine[7], spine[10] } do
	beam(rex, "SupportRod", V(top.X, 3, top.Z), top, 0.3, BLACK, Material.Metal)
end

sign(dinoHall, "DinosaurLabel", V(0, 2, 1.2), V(0, 0, 1), 10, 1.4, "Tyrannosaurus rex")
ropeBarrier("FrontRope", FLOOR, V(-12, 0, 3), V(12, 0, 3), dinoHall)
ropeBarrier("BackRope", FLOOR, V(-12, 0, -45), V(12, 0, -45), dinoHall)
ropeBarrier("WestRope", FLOOR, V(-12, 0, -45), V(-12, 0, 3), dinoHall)
ropeBarrier("EastRope", FLOOR, V(12, 0, -45), V(12, 0, 3), dinoHall)
bench(-19, FLOOR, -12, false, dinoHall)
bench(19, FLOOR, -18, false, dinoHall)
bench(0, FLOOR, -52, true, dinoHall)
sign(dinoHall, "StairsSign", V(23.3, 15, 2), V(-1, 0, 0), 10, 2, "UPPER GALLERY")
sign(dinoHall, "CasesSign", V(-23.3, 15, -30), V(1, 0, 0), 10, 2, "TREASURES")

---------------------------------------------------------------- Paintings
local paintings = model("Paintings")

-- position is on the wall surface; facing points into the room
local function painting(title, position, facing, width, height, style)
	local m = model(title, paintings)
	local base = CFrame.lookAt(position, position + facing)
	local function layer(name, w, h, x, y, depth, color, material, angle)
		return part(m, name, V(w, h, 0.1),
			base * CFrame.new(x, y, -depth) * CFrame.Angles(0, 0, math.rad(angle or 0)), color, material)
	end
	local w, h = width, height
	layer("Canvas", w, h, 0, 0, 0.1, rgb(236, 228, 205), Material.Fabric)
	if style == 1 then -- landscape
		layer("Sky", w, h * 0.6, 0, h * 0.2, 0.18, rgb(135, 190, 230))
		layer("Meadow", w, h * 0.4, 0, -h * 0.3, 0.18, rgb(90, 140, 70))
		layer("Mountain", h * 0.32, h * 0.32, -w * 0.15, -h * 0.1, 0.24, rgb(110, 115, 140), nil, 45)
		layer("Foreground", w, h * 0.22, 0, -h * 0.39, 0.3, rgb(120, 160, 70))
		layer("Sun", h * 0.16, h * 0.16, w * 0.28, h * 0.28, 0.3, rgb(255, 220, 90))
	elseif style == 2 then -- abstract
		layer("RedBlock", w * 0.4, h * 0.55, -w * 0.25, h * 0.15, 0.18, rgb(200, 50, 45))
		layer("BlueBlock", w * 0.3, h * 0.4, w * 0.25, -h * 0.2, 0.18, rgb(40, 80, 170))
		layer("YellowBlock", w * 0.25, h * 0.25, w * 0.2, h * 0.28, 0.24, rgb(240, 200, 50))
		layer("Stripe", w * 0.9, h * 0.05, 0, -h * 0.08, 0.3, BLACK, nil, 12)
	elseif style == 3 then -- sunset at sea
		layer("Sky", w, h * 0.55, 0, h * 0.225, 0.18, rgb(235, 135, 80))
		layer("Sea", w, h * 0.45, 0, -h * 0.275, 0.18, rgb(40, 70, 120))
		layer("Sun", h * 0.25, h * 0.25, 0, h * 0.1, 0.24, rgb(255, 215, 110), nil, 45)
		layer("Reflection", w * 0.25, h * 0.04, 0, -h * 0.15, 0.24, rgb(245, 170, 90))
		layer("Sail", w * 0.08, h * 0.22, -w * 0.25, 0, 0.3, WHITE)
		layer("Boat", w * 0.18, h * 0.07, -w * 0.25, -h * 0.14, 0.3, DARKWOOD)
	else -- portrait
		layer("Backdrop", w, h, 0, 0, 0.18, rgb(60, 55, 45))
		layer("Coat", w * 0.55, h * 0.4, 0, -h * 0.3, 0.24, rgb(100, 30, 40))
		layer("Face", w * 0.26, h * 0.3, 0, h * 0.07, 0.24, rgb(225, 180, 140))
		layer("Hair", w * 0.32, h * 0.12, 0, h * 0.26, 0.3, rgb(70, 40, 25))
		layer("Collar", w * 0.18, h * 0.08, 0, -h * 0.12, 0.3, WHITE)
	end
	for _, s in { -1, 1 } do
		part(m, "FrameSide", V(0.6, h + 1.2, 0.5), base * CFrame.new(s * (w / 2 + 0.3), 0, -0.25), GOLD, Material.Metal)
		part(m, "FrameEdge", V(w, 0.6, 0.5), base * CFrame.new(0, s * (h / 2 + 0.3), -0.25), GOLD, Material.Metal)
	end
	sign(m, "Plaque", (base * CFrame.new(0, -h / 2 - 1.4, -0.15)).Position, facing, math.min(w, 5), 0.8, title, BRASS, BLACK)
end

local gallery = model("Gallery")
painting("Green Valley", V(-59.5, 8, 2), V(1, 0, 0), 9, 6, 1)
painting("Composition No. 7", V(-59.5, 8, 17), V(1, 0, 0), 7, 7, 2)
painting("Evening Tide", V(-59.5, 8, 32), V(1, 0, 0), 10, 6, 3)
painting("The Collector", V(-59.5, 8, 47), V(1, 0, 0), 6, 8, 4)
painting("Harbour Light", V(-50, 8, 59.5), V(0, 0, -1), 9, 6, 3)
painting("Blue Study", V(-34, 8, 59.5), V(0, 0, -1), 7, 7, 2)
painting("Lady in Red", V(-54, 8, -9.5), V(0, 0, 1), 6, 8, 4)
painting("Summer Hills", V(-30, 8, -9.5), V(0, 0, 1), 8, 6, 1)
ropeBarrier("WestPaintingRope", FLOOR, V(-55, 0, -5), V(-55, 0, 54), gallery)
ropeBarrier("SouthPaintingRope", FLOOR, V(-51, 0, 55), V(-29, 0, 55), gallery)
bench(-42, FLOOR, 10, false, gallery)
bench(-42, FLOOR, 30, false, gallery)

---------------------------------------------------------------- Glass case room
local caseRoom = model("GlassCaseRoom")

local function displayCase(name, x, z, exhibit, parent)
	local m = model(name .. " Case", parent)
	box(m, "Stand", x - 2, x + 2, FLOOR, 4, z - 2, z + 2, DARKWOOD, Material.Wood)
	box(m, "Velvet", x - 1.9, x + 1.9, 4, 4.2, z - 1.9, z + 1.9, rgb(90, 20, 45), Material.Fabric)
	box(m, "Glass", x - 1.8, x + 1.8, 4.2, 7.8, z - 1.8, z + 1.8, GLASS, Material.Glass, 0.75)
	box(m, "Lid", x - 2, x + 2, 7.8, 8.1, z - 2, z + 2, BRASS, Material.Metal)
	sign(m, "Label", V(x, 3, z + 2.15), V(0, 0, 1), 3, 0.9, name, BRASS, BLACK)
	local y = 4.2
	if exhibit == "vase" then
		cylinder(m, "VaseBody", V(x, y, z), 1.6, 1.6, rgb(180, 95, 55))
		cylinder(m, "VaseNeck", V(x, y + 1.6, z), 0.8, 0.8, rgb(180, 95, 55))
		cylinder(m, "VaseRim", V(x, y + 2.4, z), 0.2, 1.2, BLACK)
	elseif exhibit == "crystal" then
		part(m, "Crystal", V(1, 2.6, 1), CFrame.new(x, y + 1.4, z) * CFrame.Angles(0, 0.7, 0.15), rgb(160, 90, 230), Material.Neon)
		part(m, "Shard", V(0.6, 1.6, 0.6), CFrame.new(x + 0.8, y + 0.8, z) * CFrame.Angles(0, 0, -0.5), rgb(190, 130, 240), Material.Glass)
	elseif exhibit == "crown" then
		cylinder(m, "Band", V(x, y + 0.4, z), 0.8, 2, GOLD, Material.Metal)
		for i = 0, 5 do
			local a = i * math.pi / 3
			local at = V(x + math.cos(a) * 0.8, y + 1.6, z + math.sin(a) * 0.8)
			part(m, "Point", V(0.3, 0.9, 0.3), at, GOLD, Material.Metal)
			ball(m, "Jewel", at + V(0, 0.6, 0), 0.4, RED, Material.Neon)
		end
	elseif exhibit == "idol" then
		box(m, "Body", x - 0.6, x + 0.6, y, y + 1.6, z - 0.4, z + 0.4, GOLD, Material.Metal)
		ball(m, "Head", V(x, y + 2.2, z), 1.2, GOLD, Material.Metal)
		box(m, "Arms", x - 1.2, x + 1.2, y + 1, y + 1.3, z - 0.25, z + 0.25, GOLD, Material.Metal)
	elseif exhibit == "egg" then
		cylinder(m, "Nest", V(x, y, z), 0.5, 2.4, rgb(140, 110, 60), Material.Grass)
		ball(m, "Egg", V(x, y + 1.4, z), 1.9, BONE, Material.Sand)
	else -- ammonite fossil
		box(m, "Slab", x - 1.3, x + 1.3, y, y + 2.6, z - 0.5, z, STONE, Material.Slate)
		for i = 0, 14 do
			local a, r = i * 0.6, 1 - i * 0.06
			ball(m, "Shell", V(x + math.cos(a) * r, y + 1.3 + math.sin(a) * r, z + 0.1), 0.6 - i * 0.02, TRIM, Material.Slate)
		end
	end
end

displayCase("Ancient Vase", -52, -50, "vase", caseRoom)
displayCase("Royal Crown", -42, -41, "crown", caseRoom)
displayCase("Amethyst", -32, -50, "crystal", caseRoom)
displayCase("Golden Idol", -52, -31, "idol", caseRoom)
displayCase("Dinosaur Egg", -52, -18, "egg", caseRoom)
displayCase("Ammonite", -31, -18, "fossil", caseRoom)

---------------------------------------------------------------- Gift shop
local shop = model("GiftShop")
local counter = model("ShopCounter", shop)
box(counter, "Counter", 29, 38, FLOOR, 4.3, 50, 52.5, WOOD, Material.Wood)
box(counter, "Top", 28.7, 38.3, 4.3, 4.7, 49.7, 52.8, WHITE, Material.Marble)
box(counter, "Register", 31, 33, 4.7, 5.9, 50.5, 52, BLACK, Material.Metal)
sign(counter, "PayHere", V(33.5, 2.8, 49.8), V(0, 0, -1), 6, 1.4, "PAY HERE")

local toyColors = {
	rgb(80, 160, 80), rgb(220, 90, 60), rgb(70, 120, 200),
	rgb(230, 190, 60), rgb(150, 90, 180),
}

local function souvenir(parent, kind, at, color)
	local m = model("Souvenir", parent)
	if kind == 1 then -- toy dinosaur facing west
		part(m, "Body", V(1.4, 0.8, 0.8), at + V(0, 0.8, 0), color)
		part(m, "Head", V(0.7, 0.6, 0.6), at + V(-0.8, 1.5, 0), color)
		part(m, "Tail", V(0.9, 0.3, 0.3), at + V(1, 0.9, 0), color)
		part(m, "Legs", V(0.9, 0.4, 0.6), at + V(0, 0.2, 0), color)
	elseif kind == 2 then -- books
		for i = 0, 3 do
			part(m, "Book", V(1.2, 1.6 - (i % 2) * 0.2, 0.35), at + V(0, 0.8 - (i % 2) * 0.1, i * 0.4 - 0.6), toyColors[i + 1])
		end
	else -- globe
		cylinder(m, "Foot", at, 0.3, 1, DARKWOOD)
		ball(m, "Globe", at + V(0, 0.95, 0), 1.3, color)
	end
end

for i, z in { 27, 38, 49 } do
	local shelf = model("Shelf", shop)
	box(shelf, "Back", 59, 59.5, FLOOR, 10, z - 4.5, z + 4.5, DARKWOOD, Material.Wood)
	for level, y in { 2, 5, 8 } do
		box(shelf, "Board", 56.5, 59, y, y + 0.3, z - 4.5, z + 4.5, WOOD, Material.Wood)
		for j, dz in { -3, 0, 3 } do
			souvenir(shelf, (i + level + j) % 3 + 1, V(57.7, y + 0.3, z + dz), toyColors[(i + level * 2 + j) % 5 + 1])
		end
	end
end

for _, x in { 34, 46 } do
	local tableModel = model("DisplayTable", shop)
	box(tableModel, "Top", x - 3.5, x + 3.5, 3.5, 4, 27, 33, WOOD, Material.Wood)
	box(tableModel, "Base", x - 2.5, x + 2.5, FLOOR, 3.5, 28, 32, DARKWOOD, Material.Wood)
	for i, dx in { -2, 0, 2 } do
		souvenir(tableModel, i, V(x + dx, 4, 30), toyColors[i + (x > 40 and 2 or 0)])
	end
end
sign(shop, "ShopBanner", V(42, 13, 20.7), V(0, 0, 1), 16, 3, "GIFT SHOP")

---------------------------------------------------------------- Staircase
local stairs = model("Staircase")
for i = 1, 16 do
	local z = 14 - (i - 1) * 2
	box(stairs, "Step" .. i, 48, 59.5, FLOOR, FLOOR + i, z - 2, z, STONE, Material.Marble)
	box(stairs, "Runner" .. i, 51, 56.5, FLOOR + i, FLOOR + i + 0.05, z - 2, z, RED, Material.Fabric)
	if i % 2 == 1 then
		cylinder(stairs, "Baluster", V(48.4, FLOOR + i, z - 1), 3.5, 0.35, BLACK, Material.Metal)
	end
end
beam(stairs, "Handrail", V(48.4, FLOOR + 4, 14), V(48.4, UPPER + 4, -18), 0.5, DARKWOOD, Material.Wood)
sign(stairs, "UpstairsSign", V(42, 11, 19.3), V(0, 0, -1), 10, 2, "UPSTAIRS →")

local stairHall = model("StairHall")
displayCase("Meteorite Crystal", 34, -48, "crystal", stairHall)
displayCase("Temple Vase", 34, -30, "vase", stairHall)
bench(40, FLOOR, -12, false, stairHall)

---------------------------------------------------------------- Upper gallery
local upper = model("UpperGallery")
railing("StairwellRailing", UPPER, V(47.7, 0, -18), V(47.7, 0, 14.3), upper)
railing("StairwellEndRailing", UPPER, V(47.7, 0, 14.3), V(59.3, 0, 14.3), upper)
railing("NorthBalcony", UPPER, V(24.3, 0, -54), V(24.3, 0, -30), upper)
railing("SouthBalcony", UPPER, V(24.3, 0, -20), V(24.3, 0, 12), upper)

painting("Mountain Morning", V(36, 24, -59.5), V(0, 0, 1), 9, 6, 1)
painting("The Explorer", V(50, 24, -59.5), V(0, 0, 1), 6, 8, 4)
painting("Red Geometry", V(59.5, 24, -46), V(-1, 0, 0), 7, 7, 2)
painting("Golden Sea", V(59.5, 24, -29), V(-1, 0, 0), 10, 6, 3)
painting("The Founder", V(36, 24, 19.5), V(0, 0, -1), 6, 8, 4)

local function sculpture(name, x, z, kind)
	local m = model(name, upper)
	box(m, "Pedestal", x - 1.5, x + 1.5, UPPER, UPPER + 3, z - 1.5, z + 1.5, WHITE, Material.Marble)
	local y = UPPER + 3
	if kind == 1 then
		cylinder(m, "Neck", V(x, y, z), 1.5, 1, STONE, Material.Marble)
		ball(m, "Head", V(x, y + 2.3, z), 2.2, STONE, Material.Marble)
	else
		for i = 0, 4 do
			part(m, "Twist", V(2.4 - i * 0.3, 0.8, 1), CFrame.new(x, y + 0.4 + i * 0.8, z) * CFrame.Angles(0, i * 0.5, 0), BRASS, Material.Metal)
		end
	end
end

sculpture("MarbleBust", 36, -40, 1)
sculpture("BronzeSpiral", 36, -4, 2)
ropeBarrier("UpperPaintingRope", UPPER, V(30, 0, -55), V(54, 0, -55), upper)
bench(44, UPPER, -38, false, upper)

museum.Parent = workspace
