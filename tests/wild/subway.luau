-- Underground subway station builder (place in ServerScriptService)

local ServerStorage = game:GetService("ServerStorage")

local old = workspace:FindFirstChild("SubwayStation")
if old then old:Destroy() end

local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate then baseplate.Parent = ServerStorage end

local station = Instance.new("Model")
station.Name = "SubwayStation"
station.Parent = workspace

local C = {
	concrete = Color3.fromRGB(150, 150, 145),
	darkConcrete = Color3.fromRGB(70, 70, 72),
	tile = Color3.fromRGB(225, 222, 210),
	floor = Color3.fromRGB(130, 125, 118),
	green = Color3.fromRGB(20, 105, 70),
	yellow = Color3.fromRGB(245, 200, 30),
	metal = Color3.fromRGB(170, 175, 180),
	black = Color3.fromRGB(20, 20, 22),
	red = Color3.fromRGB(190, 45, 40),
	blue = Color3.fromRGB(35, 80, 165),
	wood = Color3.fromRGB(135, 90, 55),
	white = Color3.fromRGB(245, 245, 240),
	glass = Color3.fromRGB(170, 215, 235),
}

local M = Enum.Material

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or station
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

-- box defined by its min/max corners
local function box(parent, name, x1, x2, y1, y2, z1, z2, color, material)
	return part(parent, name,
		Vector3.new(x2 - x1, y2 - y1, z2 - z1),
		CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2),
		color, material)
end

local function glass(parent, name, x1, x2, y1, y2, z1, z2)
	local p = box(parent, name, x1, x2, y1, y2, z1, z2, C.glass, M.Glass)
	p.Transparency = 0.6
	return p
end

local function vCylinder(parent, name, x, y1, y2, z, d, color, material)
	local p = part(parent, name, Vector3.new(y2 - y1, d, d),
		CFrame.new(x, (y1 + y2) / 2, z) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function rod(parent, name, a, b, thickness, color)
	return part(parent, name, Vector3.new(thickness, thickness, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b), color, M.Metal)
end

local function label(p, face, text, textColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = textColor or C.white
	t.Text = text
	t.Parent = gui
end

local function lamp(parent, x, ceilingY, z)
	local p = box(parent, "CeilingLight", x - 4, x + 4, ceilingY - 0.3, ceilingY, z - 1, z + 1, C.white, M.Neon)
	local l = Instance.new("PointLight")
	l.Range = 34
	l.Brightness = 0.9
	l.Color = Color3.fromRGB(255, 244, 225)
	l.Parent = p
end

---------------- STREET ----------------
local street = model("Street")
box(street, "GroundWest", -120, -6, -1, 0, -60, 200, C.darkConcrete, M.Concrete)
box(street, "GroundEast", 6, 120, -1, 0, -60, 200, C.darkConcrete, M.Concrete)
box(street, "GroundSouth", -6, 6, -1, 0, -60, 0, C.darkConcrete, M.Concrete)
box(street, "GroundNorth", -6, 6, -1, 0, 36, 200, C.darkConcrete, M.Concrete)

local spawnPad = part(street, "StreetSpawn", Vector3.new(8, 0.4, 8),
	CFrame.lookAt(Vector3.new(0, 0.2, -22), Vector3.new(0, 0.2, 0)), C.metal, M.Metal, "SpawnLocation")
spawnPad.Neutral = true

local entrance = model("StreetEntrance")
for _, s in ipairs({ -1, 1 }) do
	local a, b = math.min(s * 6, s * 7), math.max(s * 6, s * 7)
	box(entrance, "Parapet", a, b, 0, 4, 0, 37, C.green, M.Brick)
	box(entrance, "ParapetCap", a - 0.2, b + 0.2, 4, 4.4, 0, 37, C.metal, M.Metal)
	for _, z in ipairs({ 0.5, 18, 36.5 }) do
		vCylinder(entrance, "CanopyPost", s * 6.5, 4.4, 12, z, 0.6, C.green, M.Metal)
	end
	vCylinder(entrance, "GlobePost", s * 8.5, 0, 8, -1, 0.5, C.black, M.Metal)
	local globe = part(entrance, "Globe", Vector3.new(2, 2, 2), CFrame.new(s * 8.5, 9, -1), Color3.fromRGB(80, 255, 130), M.Neon)
	globe.Shape = Enum.PartType.Ball
	local l = Instance.new("PointLight")
	l.Range = 14
	l.Color = globe.Color
	l.Parent = globe
end
box(entrance, "BackParapet", -6, 6, 0, 4, 36, 37, C.green, M.Brick)
box(entrance, "Canopy", -8, 8, 12, 12.6, -1, 38, C.green, M.Metal)
local entSign = box(entrance, "EntranceSign", -7, 7, 9.5, 12, -1.4, -1, C.black)
label(entSign, Enum.NormalId.Front, "Ⓜ SUBWAY · CENTRAL ST")

---------------- STAIRS ----------------
local function stairs(name, startZ, topY, bottomY)
	local m = model(name)
	for i = 1, 24 do
		local z = startZ + (i - 1) * 1.5
		box(m, "Step" .. i, -6, 6, bottomY, topY - i, z, z + 1.5, C.concrete, M.Concrete)
		box(m, "Nosing" .. i, -6, 6, topY - i, topY - i + 0.05, z, z + 0.25, C.yellow)
	end
	for _, x in ipairs({ -5.4, 0, 5.4 }) do
		local a = Vector3.new(x, topY + 2.5, startZ)
		local b = Vector3.new(x, topY - 24 + 3.5, startZ + 36)
		rod(m, "Handrail", a, b, 0.35, C.metal)
		for i = 2, 23, 7 do
			local z = startZ + (i - 0.5) * 1.5
			local railY = a.Y + (b.Y - a.Y) * (z - startZ) / 36
			vCylinder(m, "RailPost", x, topY - i, railY, z, 0.25, C.metal, M.Metal)
		end
	end
	return m
end

stairs("EntranceStairs", 0, 0, -25)
stairs("PlatformStairs", 80, -24, -49)

local shaft1 = model("EntranceStairwell")
box(shaft1, "WestWall", -7, -6, -25, -1, 0, 36, C.tile, M.Brick)
box(shaft1, "EastWall", 6, 7, -25, -1, 0, 36, C.tile, M.Brick)
box(shaft1, "UpperEndWall", -7, 7, -8, -1, 36, 37, C.tile, M.Brick)

local shaft2 = model("PlatformStairwell")
box(shaft2, "WestWall", -7, -6, -49, -8, 81, 115, C.tile, M.Brick)
box(shaft2, "EastWall", 6, 7, -49, -8, 81, 115, C.tile, M.Brick)
box(shaft2, "UpperEndWall", -7, 7, -30, -8, 115, 116, C.tile, M.Brick)
box(shaft2, "Ceiling", -7, 7, -8, -7, 81, 116, C.concrete, M.Concrete)
for _, z in ipairs({ 90, 106 }) do lamp(shaft2, 0, -8, z) end

---------------- TICKET HALL ----------------
local hall = model("TicketHall")
box(hall, "Floor", -30, 30, -25, -24, 36, 80, C.floor, M.Marble)
box(hall, "Ceiling", -31, 31, -8, -7, 35, 81, C.concrete, M.Concrete)
box(hall, "WestWall", -31, -30, -25, -8, 36, 80, C.tile, M.Brick)
box(hall, "EastWall", 30, 31, -25, -8, 36, 80, C.tile, M.Brick)
for _, z in ipairs({ 35, 80 }) do
	box(hall, "EndWallWest", -31, -6, -25, -8, z, z + 1, C.tile, M.Brick)
	box(hall, "EndWallEast", 6, 31, -25, -8, z, z + 1, C.tile, M.Brick)
end
box(hall, "StripeWest", -30, -29.9, -14, -13, 36, 80, C.green)
box(hall, "StripeEast", 29.9, 30, -14, -13, 36, 80, C.green)
for _, x in ipairs({ -18, 0, 18 }) do
	for _, z in ipairs({ 44, 58, 73 }) do lamp(hall, x, -8, z) end
end
local toTrains = box(hall, "ToTrainsSign", -6, 6, -13, -10.5, 79.6, 80, C.black)
label(toTrains, Enum.NormalId.Front, "TRAINS ↓")
local exitSign = box(hall, "ExitSign", -6, 6, -13, -10.5, 36, 36.4, C.green)
label(exitSign, Enum.NormalId.Back, "EXIT ↑ STREET")

local gates = model("FareGates")
for i, x in ipairs({ -14, -7, 0, 7, 14 }) do
	box(gates, "Cabinet" .. i, x - 1, x + 1, -24, -20.5, 60, 66, C.metal, M.Metal)
	box(gates, "CardReader" .. i, x - 0.6, x + 0.6, -20.5, -20.3, 60.3, 61.8, C.blue, M.Neon)
end
for i, x in ipairs({ -10.5, -3.5, 3.5, 10.5 }) do
	-- retracted flaps; walk straight through
	for _, s in ipairs({ -1, 1 }) do
		local flap = glass(gates, "Flap", x + s * 2.5 - 0.5, x + s * 2.5 + 0.5, -23, -20.8, 62.8, 63.2)
		flap.Color = C.red
		flap.CanCollide = false
	end
	local light = box(gates, "LaneSign" .. i, x - 1.5, x + 1.5, -16, -14.5, 62.8, 63.2, C.black)
	label(light, Enum.NormalId.Front, "ENTER ↓", Color3.fromRGB(80, 255, 120))
	vCylinder(gates, "SignHanger", x, -14.5, -8, 63, 0.2, C.metal, M.Metal)
end
for _, r in ipairs({ { -30, -15 }, { 15, 30 } }) do
	box(gates, "FenceTopRail", r[1], r[2], -19.5, -19, 62.75, 63.25, C.metal, M.Metal)
	box(gates, "FenceBottomRail", r[1], r[2], -23, -22.6, 62.75, 63.25, C.metal, M.Metal)
	for x = r[1] + 0.5, r[2], 1.5 do
		vCylinder(gates, "FenceBar", x, -24, -19, 63, 0.3, C.metal, M.Metal)
	end
end

for i = 1, 3 do
	local m = model("TicketMachine" .. i)
	local z = 40 + i * 5.5
	box(m, "Body", -30, -27.5, -24, -16.5, z - 2, z + 2, C.blue, M.Metal)
	local screen = box(m, "Screen", -27.5, -27.3, -20.5, -18, z - 1.4, z + 1.4, Color3.fromRGB(30, 60, 80))
	label(screen, Enum.NormalId.Right, "TOUCH TO START")
	local header = box(m, "Header", -27.5, -27.3, -17.8, -16.8, z - 1.8, z + 1.8, C.black)
	label(header, Enum.NormalId.Right, "TICKETS")
	box(m, "Keypad", -27.5, -27.2, -22, -21, z - 1.2, z + 0.1, C.metal, M.Metal)
	box(m, "CardSlot", -27.5, -27.3, -21.6, -21.3, z + 0.5, z + 1.3, C.black)
	box(m, "Tray", -27.5, -27, -23, -22.5, z - 1, z + 1, C.black)
end

local booth = model("TicketBooth")
box(booth, "Counter", 18, 19, -24, -20.5, 44, 56, C.green, M.WoodPlanks)
box(booth, "CounterTop", 17.3, 19.4, -20.5, -20.2, 44, 56, C.wood, M.Wood)
glass(booth, "FrontWindow", 18.4, 18.7, -20.2, -15, 44, 56)
box(booth, "SouthWall", 19, 29, -24, -15, 44, 44.5, C.green, M.Metal)
box(booth, "NorthWall", 24, 29, -24, -15, 55.5, 56, C.green, M.Metal) -- door gap left open
box(booth, "BackWall", 29, 30, -24, -15, 44, 56, C.green, M.Metal)
box(booth, "Roof", 17.5, 30, -15, -13.5, 43.5, 56.5, C.green, M.Metal)
local boothSign = box(booth, "BoothSign", 17.3, 17.5, -15, -13.5, 45, 55, C.black)
label(boothSign, Enum.NormalId.Left, "INFORMATION · TICKETS")
part(booth, "AttendantSeat", Vector3.new(2, 0.5, 2),
	CFrame.lookAt(Vector3.new(22, -22, 50), Vector3.new(18, -22, 50)), C.black, M.Fabric, "Seat")
vCylinder(booth, "SeatStem", 22, -24, -22.2, 50, 0.5, C.metal, M.Metal)
box(booth, "Register", 19.1, 20.3, -21.5, -20.5, 46, 48, C.black)
box(booth, "RegisterStand", 19, 20.3, -24, -21.5, 46, 48, C.wood, M.Wood)

---------------- PLATFORM ----------------
local platform = model("Platform")
box(platform, "Floor", -70, 70, -53, -48, 116, 146, C.floor, M.Concrete)
box(platform, "SafetyLine", -70, 70, -48, -47.95, 143.5, 145.5, C.yellow, M.DiamondPlate)
box(platform, "EdgeTrim", -70, 70, -48, -47.95, 145.5, 146, C.white)
box(platform, "Ceiling", -71, 71, -30, -29, 115, 163, C.concrete, M.Concrete)
box(platform, "FrontWallWest", -71, -6, -53, -30, 115, 116, C.tile, M.Brick)
box(platform, "FrontWallEast", 6, 71, -53, -30, 115, 116, C.tile, M.Brick)
box(platform, "FrontStripeWest", -70, -6, -37, -36, 116, 116.1, C.green)
box(platform, "FrontStripeEast", 6, 70, -37, -36, 116, 116.1, C.green)
box(platform, "BackWall", -71, 71, -53, -30, 162, 163, C.tile, M.Brick)
box(platform, "BackStripe", -70, 70, -37, -36, 161.9, 162, C.green)
for _, s in ipairs({ -1, 1 }) do
	local a, b = math.min(s * 70, s * 71), math.max(s * 70, s * 71)
	box(platform, "EndWall", a, b, -53, -30, 116, 146, C.tile, M.Brick)
	box(platform, "TunnelHeader", a, b, -35, -30, 146, 162, C.darkConcrete, M.Concrete)
end
for x = -60, 60, 20 do
	lamp(platform, x, -30, 126)
	lamp(platform, x, -30, 141)
end

for i, x in ipairs({ -54, -36, -18, 18, 36, 54 }) do
	local m = model("Pillar" .. i)
	box(m, "Column", x - 1.25, x + 1.25, -48, -30, 132.75, 135.25, C.tile, M.Marble)
	box(m, "Base", x - 1.6, x + 1.6, -48, -46.5, 132.4, 135.6, C.green, M.Metal)
	box(m, "Capital", x - 1.6, x + 1.6, -31, -30, 132.4, 135.6, C.green, M.Metal)
	local plate = box(m, "NamePlate", x - 1.25, x + 1.25, -42, -40.8, 132.6, 132.75, C.black)
	label(plate, Enum.NormalId.Front, "CENTRAL ST")
end

for i, x in ipairs({ -40, -22, 22, 40 }) do
	local m = model("Bench" .. i)
	for n = -1, 1 do
		local seat = part(m, "Seat", Vector3.new(2.8, 0.5, 2.2),
			CFrame.new(x + n * 3, -46, 118.5) * CFrame.Angles(0, math.pi, 0), C.wood, M.Wood, "Seat")
		seat.Disabled = false
	end
	box(m, "Backrest", x - 4.5, x + 4.5, -45.5, -43, 116.9, 117.4, C.wood, M.Wood)
	for _, dx in ipairs({ -4, 4 }) do
		box(m, "Leg", x + dx - 0.25, x + dx + 0.25, -48, -46.25, 117, 119.4, C.black, M.Metal)
	end
end

for i, x in ipairs({ -62, -55, 55, 62 }) do
	local m = model("VendingMachine" .. i)
	local color = (i % 2 == 0) and C.blue or C.red
	box(m, "Body", x - 2.5, x + 2.5, -48, -39, 116, 119, color, M.Metal)
	box(m, "Display", x - 2, x + 0.8, -45, -40.5, 119, 119.05, C.black)
	for row = 0, 3 do
		box(m, "Shelf", x - 2, x + 0.8, -44.8 + row, -44.65 + row, 119.05, 119.4, C.metal, M.Metal)
		for col = 0, 3 do
			local cx = x - 1.65 + col * 0.7
			vCylinder(m, "Drink", cx, -44.65 + row, -43.95 + row, 119.25, 0.4,
				Color3.fromHSV((row * 4 + col) / 16, 0.75, 0.95))
		end
	end
	glass(m, "Front", x - 2, x + 0.8, -45, -40.5, 119.45, 119.55)
	box(m, "CoinPanel", x + 1.2, x + 2.1, -44, -41.5, 119, 119.2, C.metal, M.Metal)
	box(m, "Dispenser", x - 1.5, x + 0.5, -47, -46, 119, 119.2, C.black)
	local top = box(m, "Header", x - 2, x + 2, -40.3, -39.3, 119, 119.2, C.white, M.Neon)
	label(top, Enum.NormalId.Back, i % 2 == 0 and "SNACKS" or "DRINKS", color)
end

local signs = model("Signs")
for i, x in ipairs({ -45, 0, 45 }) do
	local s = box(signs, "StationName" .. i, x - 10, x + 10, -35, -31.5, 161.6, 162, C.black)
	label(s, Enum.NormalId.Front, "CENTRAL STREET")
end
for i, x in ipairs({ -27, 27 }) do
	local s = box(signs, "DirectionSign" .. i, x - 6, x + 6, -36, -33.5, 139.8, 140.2, C.black)
	local text = "PLATFORM 1 · DOWNTOWN →"
	label(s, Enum.NormalId.Front, text)
	label(s, Enum.NormalId.Back, "← EXIT")
	for _, dx in ipairs({ -5, 5 }) do
		vCylinder(signs, "Hanger", x + dx, -33.5, -30, 140, 0.2, C.metal, M.Metal)
	end
end
local way = box(signs, "WayOutSign", -5, 5, -34, -31.5, 116, 116.4, C.green)
label(way, Enum.NormalId.Back, "EXIT ↑")

---------------- TRACKS AND TUNNELS ----------------
local tracks = model("Tracks")
box(tracks, "TrackBed", -100, 100, -53, -52, 146, 162, C.darkConcrete, M.Slate)
for x = -98, 98, 4 do
	box(tracks, "Sleeper", x - 0.7, x + 0.7, -52, -51.6, 147.5, 156.7, C.wood, M.Wood)
end
for _, z in ipairs({ 149.1, 155.1 }) do
	box(tracks, "Rail", -100, 100, -51.6, -51, z - 0.25, z + 0.25, C.metal, M.Metal)
end
box(tracks, "ThirdRail", -100, 100, -51.6, -51.1, 159, 159.6, C.red, M.Metal)

for _, s in ipairs({ -1, 1 }) do
	local m = model(s < 0 and "WestTunnel" or "EastTunnel")
	local a, b = math.min(s * 71, s * 100), math.max(s * 71, s * 100)
	box(m, "PlatformSideWall", a, b, -53, -35, 145, 146, C.darkConcrete, M.Concrete)
	box(m, "FarWall", a, b, -53, -35, 162, 163, C.darkConcrete, M.Concrete)
	box(m, "Roof", a, b, -35, -34, 145, 163, C.darkConcrete, M.Concrete)
	box(m, "DarkEnd", math.min(s * 100, s * 101), math.max(s * 100, s * 101), -53, -34, 145, 163, C.black)
end

---------------- TRAIN ----------------
local train = model("Train")

local function car(number, cx)
	local m = model("Car" .. number, train)
	local function b(name, x1, x2, y1, y2, z1, z2, color, material)
		return box(m, name, cx + x1, cx + x2, y1, y2, z1, z2, color, material)
	end

	b("Floor", -28, 28, -49, -48, 146.6, 157.6, C.darkConcrete, M.DiamondPlate)
	b("Roof", -28, 28, -38, -37, 146.6, 157.6, C.metal, M.Metal)

	local function side(x1, x2, z1, z2)
		b("LowerPanel", x1, x2, -48, -45, z1, z2, C.metal, M.Metal)
		glass(m, "Window", cx + x1, cx + x2, -45, -41, z1 + 0.15, z2 - 0.15)
		b("UpperPanel", x1, x2, -41, -38, z1, z2, C.metal, M.Metal)
		b("WindowPost", x1, x1 + 0.4, -45, -41, z1, z2, C.metal, M.Metal)
		b("WindowPost", x2 - 0.4, x2, -45, -41, z1, z2, C.metal, M.Metal)
	end

	-- platform side, with three open doorways
	for _, seg in ipairs({ { -28, -20.5 }, { -13.5, -3.5 }, { 3.5, 13.5 }, { 20.5, 28 } }) do
		side(seg[1], seg[2], 146.6, 147.1)
	end
	for _, dx in ipairs({ -17, 0, 17 }) do
		b("DoorHeader", dx - 3.5, dx + 3.5, -40, -38, 146.6, 147.1, C.metal, M.Metal)
		b("DoorSill", dx - 3.5, dx + 3.5, -48, -47.95, 146.6, 147.1, C.yellow, M.Metal)
		for _, s in ipairs({ -1, 1 }) do
			local mid = dx + s * 5.25
			b("DoorLower", mid - 1.75, mid + 1.75, -48, -45, 146.35, 146.6, C.red, M.Metal)
			glass(m, "DoorWindow", cx + mid - 1.75, cx + mid + 1.75, -45, -41, 146.4, 146.55)
			b("DoorUpper", mid - 1.75, mid + 1.75, -41, -40, 146.35, 146.6, C.red, M.Metal)
		end
	end
	-- far side
	for x = -28, 14, 14 do
		side(x, x + 14, 157.1, 157.6)
	end
	b("OuterStripe", -28, 28, -46.5, -45.5, 157.6, 157.7, C.red)

	-- ends with walk-through openings
	for _, x in ipairs({ -28, 27.5 }) do
		b("EndWallFront", x, x + 0.5, -48, -38, 147.1, 150, C.metal, M.Metal)
		b("EndWallBack", x, x + 0.5, -48, -38, 154.2, 157.1, C.metal, M.Metal)
		b("EndHeader", x, x + 0.5, -40, -38, 150, 154.2, C.metal, M.Metal)
	end

	-- seats face the aisle
	for _, seg in ipairs({ { -27, -21 }, { -13, -4 }, { 4, 13 }, { 21, 27 } }) do
		local count = math.floor((seg[2] - seg[1]) / 3)
		local w = (seg[2] - seg[1]) / count
		for i = 1, count do
			local x = cx + seg[1] + (i - 0.5) * w
			for _, row in ipairs({ { z = 148.2, dir = 1, back = 147.1 }, { z = 156, dir = -1, back = 156.6 } }) do
				local pos = Vector3.new(x, -46.25, row.z)
				part(m, "Seat", Vector3.new(w - 0.2, 0.5, 1.8),
					CFrame.lookAt(pos, pos + Vector3.new(0, 0, row.dir)), C.blue, M.Fabric, "Seat")
				box(m, "SeatBack", x - w / 2 + 0.1, x + w / 2 - 0.1, -46, -43.8, row.back, row.back + 0.5, C.blue, M.Fabric)
				box(m, "SeatBase", x - w / 2 + 0.3, x + w / 2 - 0.3, -48, -46.5, row.z - 0.5, row.z + 0.5, C.darkConcrete, M.Metal)
			end
		end
	end

	for _, x in ipairs({ -22, -9, 9, 22 }) do
		vCylinder(m, "GrabPole", cx + x, -48, -38, 152.1, 0.35, C.yellow, M.Metal)
	end
	for _, z in ipairs({ 149.6, 154.6 }) do
		rod(m, "OverheadRail", Vector3.new(cx - 27.5, -40, z), Vector3.new(cx + 27.5, -40, z), 0.25, C.metal)
		for x = -24, 24, 12 do
			vCylinder(m, "RailHanger", cx + x, -40, -38, z, 0.2, C.metal, M.Metal)
		end
	end
	for _, x in ipairs({ -16, 0, 16 }) do
		lamp(m, cx + x, -38, 152.1)
	end

	for _, x in ipairs({ -20, 20 }) do
		b("Bogie", x - 5, x + 5, -50.2, -49, 149.6, 154.6, C.black, M.Metal)
		for _, dx in ipairs({ -3, 3 }) do
			for _, z in ipairs({ 149.1, 155.1 }) do
				local wheel = part(m, "Wheel", Vector3.new(0.6, 2.4, 2.4),
					CFrame.new(cx + x + dx, -49.8, z) * CFrame.Angles(0, math.rad(90), 0), C.black, M.Metal)
				wheel.Shape = Enum.PartType.Cylinder
			end
		end
	end

	local dest = b("DestinationSign", -5, 5, -39.8, -38.2, 146.4, 146.6, C.black)
	label(dest, Enum.NormalId.Front, "A · DOWNTOWN", Color3.fromRGB(255, 180, 40))
	return m
end

local car1 = car(1, -30)
local car2 = car(2, 30)

local gangway = model("Gangway", train)
box(gangway, "Floor", -2, 2, -49, -48, 149.8, 154.4, C.black, M.DiamondPlate)
box(gangway, "FrontBellows", -2, 2, -48, -40, 149.6, 150, C.black, M.Fabric)
box(gangway, "BackBellows", -2, 2, -48, -40, 154.2, 154.6, C.black, M.Fabric)
box(gangway, "Roof", -2, 2, -40, -39.6, 149.6, 154.6, C.black, M.Fabric)

for _, info in ipairs({ { car1, -58.2, -1 }, { car2, 58.2, 1 } }) do
	local carModel, x, s = info[1], info[2], info[3]
	for _, z in ipairs({ 148.4, 155.8 }) do
		local light = box(carModel, s < 0 and "TailLight" or "HeadLight", x - 0.2, x + 0.2, -47, -46, z - 0.6, z + 0.6,
			s < 0 and C.red or C.white, M.Neon)
		light.CanCollide = false
	end
end
