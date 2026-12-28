-- Small Hospital Builder (run once from ServerScriptService)
-- Layout: front (+Z) is the entrance. An east-west corridor splits the building.
-- Front: toilets | reception | pharmacy.  Back: patient room 1 | patient room 2 | operating room.

local ADD_ROOF = false -- set to true to close the building

local FY = 1 -- height of the finished floor
local H = 12 -- wall height

local old = workspace:FindFirstChild("Hospital")
if old then old:Destroy() end

local hospital = Instance.new("Model")
hospital.Name = "Hospital"
hospital.Parent = workspace

local rgb = Color3.fromRGB
local C = {
	wall = rgb(232, 236, 238), trim = rgb(70, 140, 170), white = rgb(245, 245, 245),
	metal = rgb(170, 175, 180), dark = rgb(45, 48, 52), black = rgb(20, 20, 22),
	blue = rgb(70, 120, 190), teal = rgb(90, 175, 165), green = rgb(60, 170, 90),
	red = rgb(205, 45, 45), wood = rgb(165, 120, 80), glass = rgb(170, 215, 235),
	sheet = rgb(225, 238, 250), yellow = rgb(240, 200, 60),
}
local SM = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or hospital
	return m
end

local function at(x, z, yaw, y)
	return CFrame.new(x, y or FY, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local WORLD = at(0, 0)

-- y is the BOTTOM of the part, relative to the origin
local function box(parent, name, origin, x, y, z, sx, sy, sz, color, material, className)
	local p = Instance.new(className or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = origin * CFrame.new(x, y + sy / 2, z)
	p.Color = color
	p.Material = material or SM
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- upright cylinder
local function post(parent, name, origin, x, y, z, diameter, height, color, material)
	local p = box(parent, name, origin, x, y, z, diameter, height, diameter, color, material)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = origin * CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

local function glass(p, transparency)
	p.Material = Enum.Material.Glass
	p.Transparency = transparency or 0.5
	return p
end

local function text(part, face, message, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or C.white
	label.Text = message
	label.Parent = gui
	gui.Parent = part
end

local function light(part, range, brightness)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Parent = part
end

-- Wall along "X" (fixed z) or "Z" (fixed x) with door and window openings
local function wall(parent, name, axis, fixed, from, to, openings)
	local m = model(name, parent)
	local function seg(partName, a, b, y0, y1, color, thick)
		if b - a <= 0 or y1 - y0 <= 0 then return nil end
		local mid, len = (a + b) / 2, b - a
		if axis == "X" then
			return box(m, partName, WORLD, mid, y0, fixed, len, y1 - y0, thick or 1, color)
		end
		return box(m, partName, WORLD, fixed, y0, mid, thick or 1, y1 - y0, len, color)
	end
	openings = openings or {}
	table.sort(openings, function(a, b) return a.c < b.c end)
	local cursor = from
	for _, o in ipairs(openings) do
		local a, b = o.c - o.w / 2, o.c + o.w / 2
		seg("Wall", cursor, a, 0, H, C.wall)
		seg("BelowOpening", a, b, 0, o.b or 0, C.wall)
		seg("AboveOpening", a, b, o.t or 9, H, C.wall)
		if o.window then
			local pane = seg("Window", a, b, o.b, o.t, C.glass, 0.3)
			glass(pane)
			seg("Sill", a - 0.3, b + 0.3, o.b - 0.3, o.b, C.trim, 1.4)
		end
		cursor = b
	end
	seg("Wall", cursor, to, 0, H, C.wall)
	return m
end

local function door(x, width, z, dir, name)
	local m = model(name)
	local hinge = x - width / 2 + 0.2
	local reach = z + dir * (0.5 + (width - 0.4) / 2)
	box(m, "Leaf", WORLD, hinge, 0, reach, 0.3, 8.8, width - 0.4, C.teal)
	box(m, "Handle", WORLD, hinge + 0.3, 4, reach + dir * (width / 2 - 1), 0.3, 0.3, 0.9, C.metal, METAL)
end

local function sign(name, x, z, faceDir, message, width, color)
	local p = box(hospital, name, WORLD, x, 9.4, z, width or 9, 1.6, 0.2, color or C.trim)
	text(p, faceDir > 0 and Enum.NormalId.Back or Enum.NormalId.Front, message)
end

-- Grounds and floors ---------------------------------------------------------
local grounds = model("Grounds")
box(grounds, "Lawn", CFrame.new(), 0, -1, 10, 150, 1, 160, rgb(95, 145, 75), Enum.Material.Grass)

local floors = model("Floors")
local function floor(name, x0, x1, z0, z1, color, material)
	box(floors, name, CFrame.new(), (x0 + x1) / 2, 0, (z0 + z1) / 2, x1 - x0, FY, z1 - z0, color, material)
end
floor("CorridorFloor", -50.5, 50.5, -4, 6, rgb(190, 200, 205))
floor("ToiletFloor", -50.5, -22, 6, 36.5, rgb(160, 180, 190), Enum.Material.Marble)
floor("ReceptionFloor", -22, 22, 6, 36.5, rgb(215, 205, 185), Enum.Material.Marble)
floor("PharmacyFloor", 22, 50.5, 6, 36.5, rgb(200, 215, 200))
floor("PatientRoom1Floor", -50.5, -20, -36.5, -4, rgb(205, 190, 165))
floor("PatientRoom2Floor", -20, 10, -36.5, -4, rgb(205, 190, 165))
floor("OperatingRoomFloor", 10, 50.5, -36.5, -4, rgb(130, 180, 170))
box(floors, "CorridorStripe", WORLD, 0, 0, 1, 99, 0.05, 0.8, C.trim)

-- Walls ----------------------------------------------------------------------
local walls = model("Walls")
local function win(c, w, b, t) return { c = c, w = w, b = b or 3.5, t = t or 9, window = true } end

wall(walls, "FrontWall", "X", 36, -50.5, 50.5, {
	win(-43, 6, 8, 10.5), win(-29, 6, 8, 10.5), win(-14, 9), { c = 0, w = 10, t = 9 }, win(14, 9),
})
wall(walls, "BackWall", "X", -36, -50.5, 50.5, {
	win(-42, 6, 5, 9), win(-28, 6, 5, 9), win(-12, 6, 5, 9), win(2, 6, 5, 9),
})
wall(walls, "WestWall", "Z", -50, -35.5, 35.5, { win(1, 6) })
wall(walls, "EastWall", "Z", 50, -35.5, 35.5, { win(1, 6) })
wall(walls, "CorridorFrontWall", "X", 6, -49.5, 49.5, {
	{ c = -43, w = 5 }, { c = -29, w = 5 }, { c = 0, w = 14 },
	{ c = 28, w = 6 }, { c = 40, w = 8, b = 3.5, t = 8 },
})
wall(walls, "CorridorBackWall", "X", -4, -49.5, 49.5, {
	{ c = -35, w = 6 }, { c = -5, w = 6 }, { c = 30, w = 9 },
})
wall(walls, "PatientDivider", "Z", -20, -35.5, -4.5)
wall(walls, "OperatingDivider", "Z", 10, -35.5, -4.5)
wall(walls, "ToiletDivider", "Z", -36, 6.5, 35.5)
wall(walls, "ToiletReceptionWall", "Z", -22, 6.5, 35.5)
wall(walls, "PharmacyWall", "Z", 22, 6.5, 35.5)

door(-43, 5, 6, 1, "ToiletDoorWomen")
door(-29, 5, 6, 1, "ToiletDoorMen")
door(28, 6, 6, 1, "PharmacyDoor")
door(-35, 6, -4, -1, "PatientRoom1Door")
door(-5, 6, -4, -1, "PatientRoom2Door")
door(25.8, 0.6 + 4, -4, -1, "OperatingDoorLeft")

sign("SignWomen", -43, 5.4, -1, "WC  WOMEN", 7)
sign("SignMen", -29, 5.4, -1, "WC  MEN", 7)
sign("SignPharmacy", 34, 5.4, -1, "PHARMACY", 14, C.green)
sign("SignRoom1", -35, -3.4, 1, "PATIENT ROOM 1")
sign("SignRoom2", -5, -3.4, 1, "PATIENT ROOM 2")
sign("SignOperating", 30, -3.4, 1, "OPERATING ROOM", 11, C.red)

-- Reusable furniture ---------------------------------------------------------
local function chair(parent, x, z, yaw, color)
	local m = model("Chair", parent)
	local o = at(x, z, yaw)
	for _, dx in ipairs({ -0.9, 0.9 }) do
		for _, dz in ipairs({ -0.9, 0.9 }) do
			box(m, "Leg", o, dx, 0, dz, 0.2, 1.5, 0.2, C.metal, METAL)
		end
	end
	box(m, "Seat", o, 0, 1.5, 0, 2.2, 0.4, 2.2, color or C.blue, SM, "Seat")
	box(m, "Backrest", o, 0, 1.9, 1, 2.2, 2.2, 0.3, color or C.blue)
end

local function plant(x, z)
	local m = model("PottedPlant")
	post(m, "Pot", WORLD, x, 0, z, 2, 1.8, rgb(150, 85, 60))
	for i, v in ipairs({ { 0, 1.6, 0, 2.4 }, { 0.6, 2.8, 0.2, 1.8 }, { -0.4, 3.4, -0.3, 1.6 } }) do
		local leaf = box(m, "Leaves" .. i, WORLD, x + v[1], v[2], z + v[3], v[4], v[4], v[4], C.green, Enum.Material.Grass)
		leaf.Shape = Enum.PartType.Ball
	end
end

local function computer(parent, o, x, y, z)
	box(parent, "MonitorStand", o, x, y, z, 0.8, 0.5, 0.4, C.dark)
	box(parent, "Screen", o, x, y + 0.5, z, 2.2, 1.4, 0.2, C.black)
	box(parent, "Keyboard", o, x, y, z + 1, 1.8, 0.15, 0.7, C.dark)
end

local function ivStand(parent, x, z)
	local m = model("IVStand", parent)
	box(m, "Base", WORLD, x, 0, z, 1.6, 0.2, 1.6, C.metal, METAL)
	post(m, "Pole", WORLD, x, 0.2, z, 0.2, 6.6, C.metal, METAL)
	box(m, "Hook", WORLD, x, 6.8, z, 1.2, 0.15, 0.15, C.metal, METAL)
	glass(box(m, "FluidBag", WORLD, x + 0.5, 5.6, z, 0.7, 1.2, 0.35, C.sheet), 0.3)
end

local function vitalsMonitor(parent, x, z)
	local m = model("VitalsMonitor", parent)
	local o = at(x, z)
	box(m, "Base", o, 0, 0, 0, 1.8, 0.3, 1.8, C.dark)
	post(m, "Pole", o, 0, 0.3, 0, 0.3, 3.7, C.metal, METAL)
	box(m, "Casing", o, 0, 4, 0, 2.8, 2.2, 0.6, C.white)
	box(m, "Screen", o, 0, 4.2, 0.33, 2.4, 1.8, 0.06, C.black)
	local heights = { 0, 0, 0.25, -0.2, 0.55, -0.35, 0, 0, 0.15, 0 }
	for i, h in ipairs(heights) do
		box(m, "Heartbeat", o, -1.15 + (i - 1) * 0.2, 5.2 + h, 0.38, 0.2, 0.08, 0.04, C.green, Enum.Material.Neon)
	end
	local readout = box(m, "Readout", o, 0, 4.3, 0.38, 2.2, 0.55, 0.04, C.black)
	text(readout, Enum.NormalId.Back, "HR 72   SpO2 98", rgb(80, 230, 255))
end

-- Reception ------------------------------------------------------------------
local reception = model("Reception")
local desk = model("ReceptionDesk", reception)
local d = at(-12, 17)
box(desk, "Front", d, 0, 0, 1.5, 12, 3.6, 0.5, C.wood, Enum.Material.WoodPlanks)
box(desk, "CounterTop", d, 0, 3.6, 1.4, 12.6, 0.3, 1.4, C.white, Enum.Material.Marble)
box(desk, "WorkTop", d, 0, 2.7, 0, 12, 0.25, 2.5, C.wood, Enum.Material.Wood)
box(desk, "LeftSide", d, -5.75, 0, 0, 0.5, 2.7, 2.5, C.wood, Enum.Material.WoodPlanks)
box(desk, "RightSide", d, 5.75, 0, 0, 0.5, 2.7, 2.5, C.wood, Enum.Material.WoodPlanks)
local plate = box(desk, "DeskSign", d, 0, 1.3, 1.8, 7, 1.4, 0.1, C.trim)
text(plate, Enum.NormalId.Back, "RECEPTION")
computer(desk, d, -2, 2.95, 0.3)
box(desk, "Phone", d, 3, 2.95, 0, 0.9, 0.35, 0.7, C.dark)
chair(reception, -13, 13, 180, C.dark)

local waiting = model("WaitingArea", reception)
for i = 0, 3 do
	chair(waiting, 9 + i * 3, 30, 0)
	chair(waiting, 9 + i * 3, 18, 180)
	chair(waiting, -19.5, 23 + i * 3, -90, C.teal)
end
local table1 = model("CoffeeTable", waiting)
box(table1, "Top", WORLD, 13.5, 1.5, 24, 6, 0.3, 3, C.wood, Enum.Material.Wood)
box(table1, "Base", WORLD, 13.5, 0, 24, 1.5, 1.5, 1.5, C.dark)
box(table1, "Magazine", WORLD, 12.5, 1.8, 24, 1.2, 0.1, 1.6, C.red)
plant(19.5, 33.5)
plant(-19.5, 33.5)
plant(19.5, 9)

-- Patient rooms --------------------------------------------------------------
local function bed(parent, x)
	local m = model("HospitalBed", parent)
	local o = at(x, -30.5)
	for _, dx in ipairs({ -2, 2 }) do
		for _, dz in ipairs({ -4, 4 }) do
			post(m, "Leg", o, dx, 0, dz, 0.4, 1.6, C.metal, METAL)
		end
		box(m, "SideRail", o, dx * 1.2, 3, -1, 0.2, 0.2, 4, C.metal, METAL)
		box(m, "RailPost", o, dx * 1.2, 2.1, -2.8, 0.2, 0.9, 0.2, C.metal, METAL)
		box(m, "RailPost", o, dx * 1.2, 2.1, 0.8, 0.2, 0.9, 0.2, C.metal, METAL)
	end
	box(m, "Frame", o, 0, 1.6, 0, 4.8, 0.5, 9, C.metal, METAL)
	box(m, "Mattress", o, 0, 2.1, 0, 4.4, 0.7, 8.8, C.white, Enum.Material.Fabric)
	box(m, "Pillow", o, 0, 2.8, -3.3, 3, 0.5, 1.5, C.white, Enum.Material.Fabric)
	box(m, "Blanket", o, 0, 2.8, 1.3, 4.5, 0.2, 6, C.blue, Enum.Material.Fabric)
	box(m, "Headboard", o, 0, 1.6, -4.7, 4.8, 2.8, 0.4, C.trim)
	box(m, "Footboard", o, 0, 1.6, 4.7, 4.8, 1.8, 0.4, C.trim)
end

local function curtain(parent, x0, x1, z0, z1)
	local m = model("PrivacyCurtain", parent)
	local alongX = (x1 - x0) > (z1 - z0)
	local len = alongX and (x1 - x0) or (z1 - z0)
	local n = math.ceil(len)
	local step = len / n
	for i = 1, n do
		local offset = (i % 2 == 0) and 0.2 or -0.2
		local t = (i - 0.5) * step
		if alongX then
			box(m, "Fold", WORLD, x0 + t, 1, z0 + offset, step, 7.8, 0.2, C.teal, Enum.Material.Fabric)
		else
			box(m, "Fold", WORLD, x0 + offset, 1, z0 + t, 0.2, 7.8, step, C.teal, Enum.Material.Fabric)
		end
	end
	box(m, "Rail", WORLD, (x0 + x1) / 2, 8.8, (z0 + z1) / 2, alongX and len or 0.2, 0.2, alongX and 0.2 or len, C.metal, METAL)
end

local function patientRoom(name, cx)
	local room = model(name)
	for _, side in ipairs({ -1, 1 }) do
		local bx = cx + side * 7
		bed(room, bx)
		vitalsMonitor(room, bx + side * 4.2, -33.5)
		local cab = model("BedsideCabinet", room)
		box(cab, "Body", WORLD, bx - side * 3.8, 0, -34, 2, 2.6, 2, C.wood, Enum.Material.Wood)
		box(cab, "Handle", WORLD, bx - side * 3.8, 1.8, -32.9, 0.8, 0.2, 0.2, C.metal, METAL)
		post(cab, "Cup", WORLD, bx - side * 3.8, 2.6, -34, 0.5, 0.7, C.blue)
		ivStand(room, bx + side * 3.6, -29)
		chair(room, cx + side * 12.5, -18, side * 90, C.teal)
		-- curtain gathered back at the foot of each bed
		curtain(room, cx + (side < 0 and -3.5 or 0.5), cx + (side < 0 and -0.5 or 3.5), -24, -24)
	end
	curtain(room, cx, cx, -35.5, -24)
	local lamp = box(room, "WallLight", WORLD, cx, 9.8, -35.3, 4, 0.5, 0.4, C.white, Enum.Material.Neon)
	light(lamp, 22, 0.7)
end
patientRoom("PatientRoom1", -35)
patientRoom("PatientRoom2", -5)

-- Operating room -------------------------------------------------------------
local surgery = model("OperatingRoom")

local tableM = model("OperatingTable", surgery)
box(tableM, "Base", WORLD, 30, 0, -21, 3, 0.4, 5, C.dark, METAL)
post(tableM, "Column", WORLD, 30, 0.4, -21, 1.4, 2.4, C.metal, METAL)
box(tableM, "Frame", WORLD, 30, 2.8, -21, 3.4, 0.3, 8.4, C.metal, METAL)
box(tableM, "Pad", WORLD, 30, 3.1, -21, 3.2, 0.4, 8.2, rgb(40, 90, 80), Enum.Material.Fabric)
box(tableM, "HeadRest", WORLD, 30, 3.5, -24.3, 1.8, 0.4, 1.3, C.dark)
box(tableM, "ArmBoard", WORLD, 27.4, 2.9, -22, 2, 0.3, 1, C.dark)
box(tableM, "ArmBoard", WORLD, 32.6, 2.9, -22, 2, 0.3, 1, C.dark)

local lampM = model("SurgicalLamp", surgery)
box(lampM, "CeilingBeam", WORLD, 30, H - 0.5, -21, 39, 0.5, 0.8, C.metal, METAL)
post(lampM, "DropArm", WORLD, 30, 8.9, -21, 0.5, H - 9.4, C.metal, METAL)
post(lampM, "LampHead", WORLD, 30, 8.2, -21, 4.5, 0.7, C.white)
for i = 0, 5 do
	local a = math.rad(i * 60)
	post(lampM, "Bulb", WORLD, 30 + math.cos(a) * 1.4, 8.05, -21 + math.sin(a) * 1.4, 0.9, 0.15, rgb(255, 250, 225), Enum.Material.Neon)
end
local centre = post(lampM, "CentreBulb", WORLD, 30, 8.05, -21, 1.1, 0.15, rgb(255, 250, 225), Enum.Material.Neon)
local spot = Instance.new("SpotLight")
spot.Face = Enum.NormalId.Left -- points down on the rotated cylinder
spot.Angle = 70
spot.Range = 16
spot.Brightness = 3
spot.Parent = centre

local trolley = model("InstrumentTrolley", surgery)
local t = at(35.5, -20)
for _, dx in ipairs({ -1.1, 1.1 }) do
	for _, dz in ipairs({ -1.8, 1.8 }) do
		post(trolley, "Wheel", t, dx, 0, dz, 0.5, 0.3, C.black)
		post(trolley, "Leg", t, dx, 0.3, dz, 0.2, 2.7, C.metal, METAL)
	end
end
box(trolley, "LowerShelf", t, 0, 1.2, 0, 2.6, 0.15, 4, C.metal, METAL)
box(trolley, "TopTray", t, 0, 3, 0, 2.6, 0.2, 4, C.metal, METAL)
box(trolley, "SterileCloth", t, 0, 3.2, 0, 2.3, 0.05, 3.7, C.teal, Enum.Material.Fabric)
for i = 1, 5 do
	box(trolley, "Scalpel" .. i, t, -0.2, 3.25, -1.6 + i * 0.4, 1.2, 0.08, 0.12, C.white, METAL)
	box(trolley, "Grip" .. i, t, 0.6, 3.25, -1.6 + i * 0.4, 0.5, 0.1, 0.18, C.dark, METAL)
end
post(trolley, "Bowl", t, 0, 3.25, 1.2, 1, 0.4, C.metal, METAL)
box(trolley, "GauzeBox", t, 0, 1.35, 0.8, 1.4, 0.8, 1.4, C.white)

local anaesthesia = model("AnaesthesiaMachine", surgery)
box(anaesthesia, "Cabinet", WORLD, 25, 0, -28, 3, 4, 2.4, C.white)
computer(anaesthesia, at(25, -28), 0, 4, -0.4)
post(anaesthesia, "OxygenTank", WORLD, 22.8, 0, -28, 1.2, 4, C.green, METAL)
post(anaesthesia, "GasTank", WORLD, 21.4, 0, -28, 1.2, 4, C.blue, METAL)
vitalsMonitor(surgery, 35, -27)
ivStand(surgery, 26, -23)

local sink = model("ScrubSink", surgery)
box(sink, "Trough", WORLD, 48.2, 2.4, -12, 2.6, 1, 7, C.metal, METAL)
box(sink, "Water", WORLD, 48.2, 3.4, -12, 2, 0.05, 6.4, C.glass, Enum.Material.Glass)
for _, z in ipairs({ -14, -10 }) do
	box(sink, "Tap", WORLD, 49, 4.4, z, 1, 0.25, 0.25, C.metal, METAL)
end
local cupboard = model("SupplyCabinet", surgery)
box(cupboard, "Body", WORLD, 42, 0, -34.5, 10, 7, 2, C.white)
glass(box(cupboard, "GlassDoors", WORLD, 42, 3.5, -33.4, 9.4, 3, 0.2, C.glass), 0.5)
box(cupboard, "DoorSplit", WORLD, 42, 0.3, -33.4, 0.15, 3, 0.2, C.metal, METAL)
post(surgery, "WasteBin", WORLD, 46, 0, -7, 2, 2.6, C.yellow)

-- Pharmacy -------------------------------------------------------------------
local pharmacy = model("Pharmacy")
local rng = Random.new(7)
local medicineColors = { C.red, C.blue, C.green, C.yellow, C.white, rgb(180, 100, 190), rgb(230, 140, 60) }

local function shelf(x, z, yaw)
	local m = model("MedicineShelf", pharmacy)
	local o = at(x, z, yaw)
	box(m, "LeftSide", o, -3, 0, 0, 0.3, 7.5, 1.8, C.metal, METAL)
	box(m, "RightSide", o, 3, 0, 0, 0.3, 7.5, 1.8, C.metal, METAL)
	box(m, "Back", o, 0, 0, 0.8, 5.7, 7.5, 0.2, C.white)
	for level = 0, 3 do
		local y = 0.4 + level * 1.8
		box(m, "Board", o, 0, y, -0.1, 5.7, 0.2, 1.6, C.wood, Enum.Material.Wood)
		for i = 0, 5 do
			local color = medicineColors[rng:NextInteger(1, #medicineColors)]
			local h = rng:NextNumber(0.6, 1.3)
			if rng:NextNumber() < 0.5 then
				post(m, "Bottle", o, -2.3 + i * 0.92, y + 0.2, -0.2, 0.6, h, color)
			else
				box(m, "MedicineBox", o, -2.3 + i * 0.92, y + 0.2, -0.2, 0.7, h, 0.8, color)
			end
		end
	end
end
for _, z in ipairs({ 13, 21, 29 }) do
	shelf(48.4, z, 90)
end
shelf(30, 34.5, 0)
shelf(38, 34.5, 0)
shelf(33, 22, 90)
shelf(35, 22, -90)

local counter = model("PharmacyCounter", pharmacy)
box(counter, "HatchLedge", WORLD, 40, 3.5, 6, 8, 0.3, 2.2, C.wood, Enum.Material.Wood)
box(counter, "Counter", WORLD, 40, 0, 8, 8, 3.5, 1.6, C.white)
computer(counter, at(40, 8, 180), 2, 3.5, 0)
box(counter, "PrescriptionBag", WORLD, 38, 3.5, 8, 1, 1.2, 0.8, rgb(220, 200, 160))
local cross = model("PharmacyCross", pharmacy)
box(cross, "Vertical", WORLD, 22.6, 7, 18, 0.2, 3, 1, C.green, Enum.Material.Neon)
box(cross, "Horizontal", WORLD, 22.6, 8, 18, 0.22, 1, 3, C.green, Enum.Material.Neon)

-- Toilets --------------------------------------------------------------------
local function toiletRoom(name, x0, x1, sinkX, sinkYaw)
	local room = model(name)
	local mid = (x0 + x1) / 2
	local stallW = (x1 - x0) / 2
	box(room, "StallDivider", WORLD, mid, 0.6, 31, 0.3, 7, 9, C.trim)
	for i = 0, 1 do
		local a = x0 + i * stallW
		local cx = a + stallW / 2
		box(room, "StallFrontLeft", WORLD, a + 0.9, 0.6, 26.5, 1.8, 7, 0.3, C.trim)
		box(room, "StallFrontRight", WORLD, a + stallW - 0.6, 0.6, 26.5, 1.2, 7, 0.3, C.trim)
		local doorWidth = stallW - 3
		local hingeCF = at(a + 1.8, 26.5, 35)
		box(room, "StallDoor", hingeCF, doorWidth / 2, 0.8, 0, doorWidth, 6.6, 0.2, C.teal)

		local wc = model("Toilet", room)
		local o = at(cx, 33.5, 0)
		box(wc, "Base", o, 0, 0, 0.2, 1.2, 1.2, 1.6, C.white)
		post(wc, "Bowl", o, 0, 1.2, -0.2, 2, 0.6, C.white)
		post(wc, "Water", o, 0, 1.81, -0.2, 1.3, 0.04, C.glass)
		box(wc, "Tank", o, 0, 1.2, 1.4, 2.2, 2.2, 0.9, C.white)
		box(wc, "FlushButton", o, 0, 3.4, 1.4, 0.5, 0.15, 0.4, C.metal, METAL)
	end
	for _, z in ipairs({ 14, 19 }) do
		local s = model("Washbasin", room)
		local o = at(sinkX, z, sinkYaw)
		box(s, "Pedestal", o, 0, 0, 0.3, 0.8, 2.5, 0.8, C.white)
		box(s, "Basin", o, 0, 2.5, 0, 2.6, 0.7, 1.8, C.white)
		box(s, "Water", o, 0, 3.2, -0.1, 1.9, 0.04, 1.1, C.glass)
		box(s, "Tap", o, 0, 3.2, 0.7, 0.2, 0.7, 0.2, C.metal, METAL)
		local mirror = box(s, "Mirror", o, 0, 4.6, 0.85, 2.4, 3, 0.1, C.glass, METAL)
		mirror.Reflectance = 0.5
	end
end
toiletRoom("ToiletsWomen", -49.5, -36.5, -48.6, -90)
toiletRoom("ToiletsMen", -35.5, -22.5, -23.4, 90)

-- Corridor and ceiling lights ------------------------------------------------
local corridor = model("Corridor")
for _, x in ipairs({ -18, 14 }) do
	for i = 0, 2 do
		chair(corridor, x + i * 2.4, -2.2, 180, C.teal)
	end
end
plant(-47.5, 3.5)
plant(47.5, 3.5)
local lights = model("Lights")
for _, v in ipairs({
	{ -36, 1 }, { -12, 1 }, { 12, 1 }, { 36, 1 }, { -43, 20 }, { -29, 20 }, { -10, 22 },
	{ 10, 22 }, { 36, 16 }, { -35, -17 }, { -5, -17 }, { 20, -14 }, { 40, -14 },
}) do
	local p = box(lights, "CeilingLight", WORLD, v[1], H - 0.3, v[2], 4, 0.25, 1.2, C.white, Enum.Material.Neon)
	light(p, 20, 0.6)
end

-- Entrance -------------------------------------------------------------------
local entrance = model("Entrance")
box(entrance, "Step", CFrame.new(), 0, 0, 38, 14, 0.5, 3, C.metal, Enum.Material.Concrete)
box(entrance, "Path", CFrame.new(), 0, 0, 55, 12, 0.2, 31, rgb(180, 180, 175), Enum.Material.Concrete)
for _, x in ipairs({ -7.5, 7.5 }) do
	glass(box(entrance, "SlidingDoor", WORLD, x, 0, 36.8, 5, 9, 0.2, C.glass), 0.55)
	post(entrance, "CanopyPost", CFrame.new(), x, 0, 42, 0.6, 11, C.metal, METAL)
end
box(entrance, "Canopy", WORLD, 0, 10, 39.5, 18, 0.5, 6, C.trim)
local title = box(entrance, "HospitalSign", WORLD, 0, H, 36, 30, 3.5, 1, C.white)
text(title, Enum.NormalId.Back, "CITY HOSPITAL", C.red)
box(entrance, "RedCrossVertical", WORLD, -18, H, 36, 1.2, 3.6, 0.8, C.red)
box(entrance, "RedCrossHorizontal", WORLD, -18, H + 1.2, 36, 3.6, 1.2, 0.82, C.red)

-- Ambulance bay --------------------------------------------------------------
local bay = model("AmbulanceBay")
box(bay, "Asphalt", CFrame.new(), 34, 0, 56, 30, 0.2, 38, rgb(60, 62, 66), Enum.Material.Asphalt)
local ground = CFrame.new(0, 0.2, 0)
for _, x in ipairs({ 25, 41 }) do
	box(bay, "BayLine", ground, x, 0, 54, 0.6, 0.05, 28, C.yellow)
end
box(bay, "BayStopLine", ground, 33, 0, 40, 16.6, 0.05, 0.6, C.yellow)
local marking = box(bay, "GroundText", ground, 33, 0, 70, 15, 0.05, 4, rgb(60, 62, 66))
text(marking, Enum.NormalId.Top, "AMBULANCE ONLY", C.yellow)
for _, x in ipairs({ 22, 27, 33, 39, 45 }) do
	post(bay, "Bollard", ground, x, 0, 38.2, 0.8, 2.6, C.yellow, METAL)
end
post(bay, "SignPost", ground, 46.5, 0, 66, 0.5, 7, C.metal, METAL)
local baySign = box(bay, "BaySign", ground, 46.5, 7, 66, 6, 2.4, 0.3, C.red)
text(baySign, Enum.NormalId.Back, "AMBULANCE BAY")
text(baySign, Enum.NormalId.Front, "AMBULANCE BAY")

-- Ambulance (local front is -Z; turned so the rear doors face the hospital)
local amb = model("Ambulance")
local a = at(33, 53, 180, 0.2)
box(amb, "Chassis", a, 0, 1.3, 0, 7.6, 0.8, 18, C.dark, METAL)
for _, x in ipairs({ -3.9, 3.9 }) do
	for _, z in ipairs({ -5.8, 5.8 }) do
		local wheel = box(amb, "Tyre", a, x, 0, z, 1.2, 3, 3, C.black)
		wheel.Shape = Enum.PartType.Cylinder
		local hub = box(amb, "Hubcap", a, x * 1.02, 0.8, z, 1.3, 1.4, 1.4, C.metal, METAL)
		hub.Shape = Enum.PartType.Cylinder
	end
end
box(amb, "PatientCompartment", a, 0, 3.1, 3, 8.4, 6.4, 12, C.white)
box(amb, "CabLower", a, 0, 3.1, -6, 8, 2.6, 6, C.white)
box(amb, "CabRoof", a, 0, 8, -5.25, 8, 0.6, 4.5, C.white)
glass(box(amb, "Windscreen", a, 0, 5.7, -7.4, 7.6, 2.3, 0.2, C.glass), 0.4)
for _, x in ipairs({ -3.85, 3.85 }) do
	glass(box(amb, "CabWindow", a, x, 5.7, -5.2, 0.2, 2.3, 4.2, C.glass), 0.4)
	box(amb, "CabPillar", a, x, 5.7, -3.05, 0.3, 2.3, 0.3, C.white)
	box(amb, "Mirror", a, x * 1.18, 5.4, -7.2, 0.4, 1.2, 0.8, C.dark)
end
for _, side in ipairs({ -1, 1 }) do
	local x = side * 4.25
	local face = side < 0 and Enum.NormalId.Left or Enum.NormalId.Right
	box(amb, "Stripe", a, x, 4.2, 3, 0.1, 1, 12, C.red)
	box(amb, "CabStripe", a, side * 4.05, 4.2, -6, 0.1, 1, 6, C.red)
	local lettering = box(amb, "Lettering", a, x, 7.4, 3, 0.1, 1.6, 10, C.white)
	text(lettering, face, "AMBULANCE", C.red)
	box(amb, "CrossVertical", a, x, 5.3, 3, 0.1, 2, 0.6, C.red)
	box(amb, "CrossHorizontal", a, x, 6, 3, 0.12, 0.6, 2, C.red)
	box(amb, "Headlight", a, side * 2.8, 3.8, -9.05, 1.4, 0.8, 0.2, rgb(255, 250, 215), Enum.Material.Neon)
	box(amb, "TailLight", a, side * 3.5, 3.4, 9.05, 0.8, 1.2, 0.2, C.red, Enum.Material.Neon)
	box(amb, "RearDoor", a, side * 1.6, 3.4, 9.05, 3, 5.6, 0.15, C.wall)
	glass(box(amb, "RearWindow", a, side * 1.6, 6.6, 9.16, 2, 1.6, 0.1, C.glass), 0.3)
	box(amb, "RearHandle", a, side * 0.45, 5.4, 9.2, 0.2, 0.9, 0.2, C.dark, METAL)
end
box(amb, "Grille", a, 0, 3.4, -9.05, 3.4, 1.4, 0.15, C.dark, METAL)
box(amb, "FrontBumper", a, 0, 2.1, -9.1, 8.2, 1, 0.6, C.metal, METAL)
box(amb, "RearBumper", a, 0, 1.5, 9.3, 8.2, 0.6, 0.8, C.metal, METAL)
local redLamp = box(amb, "BeaconRed", a, -2, 8.6, -5.25, 3, 0.7, 1.2, C.red, Enum.Material.Neon)
local blueLamp = box(amb, "BeaconBlue", a, 2, 8.6, -5.25, 3, 0.7, 1.2, rgb(40, 100, 255), Enum.Material.Neon)
light(redLamp, 10, 1)
light(blueLamp, 10, 1)

-- Optional roof ---------------------------------------------------------------
if ADD_ROOF then
	box(model("Roof"), "RoofSlab", WORLD, 0, H, -0.25, 101, 0.5, 71.5, C.metal, Enum.Material.Concrete)
end

print("Hospital built.")
