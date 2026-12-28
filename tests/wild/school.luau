-- School builder: put this Script in ServerScriptService.
-- Layout: hallway in the middle, classrooms and library to the north,
-- cafeteria, toilets and entrance lobby to the south, yard to the east.

local ADD_ROOF = false -- set to true to close the building

local old = workspace:FindFirstChild("School")
if old then old:Destroy() end

local OFFSET = Vector3.new(0, 1, 0) -- keeps floors above a default Baseplate
local WALL_H = 14
local V = Vector3.new
local RGB = Color3.fromRGB
local Mat = Enum.Material

local WALL = RGB(232, 220, 196)
local TRIM = RGB(70, 90, 130)
local WOOD = RGB(170, 122, 76)
local DARKWOOD = RGB(110, 75, 48)
local METAL = RGB(150, 155, 162)
local WHITE = RGB(240, 240, 240)
local BLACK = RGB(35, 35, 40)

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local school = model("School", workspace)

local function part(parent, name, size, cf, color, material, className)
	local p = Instance.new(className or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = (typeof(cf) == "Vector3" and CFrame.new(cf) or cf) + OFFSET
	p.Color = color
	p.Material = material or Mat.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A frame on the floor at (x, z) whose front (-Z) points toward (dx, dz)
local function face(x, z, dx, dz)
	return CFrame.lookAt(V(x, 0, z), V(x + dx, 0, z + dz))
end

-- Part placed relative to a furniture frame
local function rel(parent, name, size, base, x, y, z, color, material, className)
	return part(parent, name, size, base * CFrame.new(x, y, z), color, material, className)
end

-- Vertical cylinder
local function post(parent, name, height, diameter, pos, color, material)
	local p = part(parent, name, V(height, diameter, diameter),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function text(p, str, textColor, side)
	local gui = Instance.new("SurfaceGui")
	gui.Face = side or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = textColor or WHITE
	label.Text = str
	label.Parent = gui
end

---------------------------------------------------------------- shell
local grounds = model("Grounds", school)
part(grounds, "Grass", V(300, 0.8, 170), V(50, -0.6, 0), RGB(90, 150, 70), Mat.Grass)

local shell = model("Building", school)

local function floor(name, x1, x2, z1, z2, color, material)
	part(shell, name, V(x2 - x1, 1, z2 - z1), V((x1 + x2) / 2, -0.5, (z1 + z2) / 2), color, material)
end

floor("HallwayFloor", -80.5, 80.5, -8, 8, RGB(185, 180, 170), Mat.Marble)
floor("ClassroomAFloor", -80.5, -35, 8, 48.5, WOOD, Mat.WoodPlanks)
floor("ClassroomBFloor", -35, 10, 8, 48.5, WOOD, Mat.WoodPlanks)
floor("LibraryFloor", 10, 80.5, 8, 48.5, RGB(120, 60, 60), Mat.Fabric)
floor("CafeteriaFloor", -80.5, 10, -48.5, -8, RGB(215, 205, 180), Mat.Marble)
floor("ToiletFloor", 10, 40, -48.5, -8, RGB(180, 205, 215), Mat.Slate)
floor("LobbyFloor", 40, 80.5, -48.5, -8, RGB(160, 155, 150), Mat.Marble)

-- axis "x": wall runs along X at z = fixed; axis "z": runs along Z at x = fixed
local function wall(name, axis, fixed, a, b, openings)
	local m = model(name, shell)
	local function seg(s, e, y1, y2, thick, color, material, pname)
		if e - s <= 0 or y2 - y1 <= 0 then return nil end
		local mid, len = (s + e) / 2, e - s
		if axis == "x" then
			return part(m, pname, V(len, y2 - y1, thick), V(mid, (y1 + y2) / 2, fixed), color, material)
		end
		return part(m, pname, V(thick, y2 - y1, len), V(fixed, (y1 + y2) / 2, mid), color, material)
	end
	openings = openings or {}
	table.sort(openings, function(p, q) return p.at < q.at end)
	local cursor = a
	for _, o in openings do
		local s, e = o.at - o.w / 2, o.at + o.w / 2
		seg(cursor, s, 0, WALL_H, 1, WALL, Mat.Concrete, "Wall")
		seg(s, e, 0, o.bottom, 1, WALL, Mat.Concrete, "Sill")
		seg(s, e, o.top, WALL_H, 1, WALL, Mat.Concrete, "Lintel")
		seg(s, e, o.top, o.top + 0.4, 1.3, TRIM, nil, "TopTrim")
		if o.glass then
			local g = seg(s, e, o.bottom, o.top, 0.2, RGB(160, 210, 240), Mat.Glass, "Window")
			g.Transparency = 0.6
			seg(o.at - 0.15, o.at + 0.15, o.bottom, o.top, 0.4, WHITE, nil, "Mullion")
			seg(s, e, o.bottom - 0.3, o.bottom, 1.6, WHITE, nil, "Ledge")
		end
		cursor = e
	end
	seg(cursor, b, 0, WALL_H, 1, WALL, Mat.Concrete, "Wall")
end

local function door(at, w) return { at = at, w = w or 6, bottom = 0, top = 10 } end
local function window(at, w, y1, y2) return { at = at, w = w, bottom = y1 or 4, top = y2 or 10, glass = true } end

wall("NorthWall", "x", 48, -80.5, 80.5, {
	window(-68, 10), window(-51, 10), window(-23, 10), window(-5, 10),
	window(22, 8), window(40, 8), window(58, 8), window(72, 8),
})
wall("SouthWall", "x", -48, -80.5, 80.5, {
	window(-66, 8, 7, 11), window(-48, 10), window(-28, 10), window(-6, 10),
	window(17.5, 6, 9, 12), window(32.5, 6, 9, 12),
	window(47, 6), door(60, 10), window(73, 6),
})
wall("WestWall", "z", -80, -47.5, 47.5, { door(0, 8) })
wall("EastWall", "z", 80, -47.5, 47.5, { door(0, 8), window(20, 8), window(36, 8) })
wall("HallNorthWall", "x", 8, -79.5, 79.5, { door(-42), door(3), door(16) })
wall("HallSouthWall", "x", -8, -79.5, 79.5, { door(-60), door(-10), door(17.5, 5), door(32.5, 5), door(60, 24) })
wall("ClassroomDivider", "z", -35, 8.5, 47.5)
wall("LibraryDivider", "z", 10, 8.5, 47.5)
wall("CafeteriaDivider", "z", 10, -47.5, -8.5)
wall("ToiletDivider", "z", 25, -47.5, -8.5)
wall("LobbyDivider", "z", 40, -47.5, -8.5)

-- open door leaves, swung into the rooms
local function leaf(name, doorX, wallZ, dir, w)
	local m = model(name, shell)
	local x = doorX - w / 2 + 0.2
	local z = wallZ + dir * (0.5 + w / 2)
	part(m, "Door", V(0.4, 9.8, w), V(x, 4.9, z), DARKWOOD, Mat.Wood)
	part(m, "Handle", V(0.9, 0.3, 0.8), V(x, 4.5, z + dir * (w / 2 - 0.8)), METAL, Mat.Metal)
end
leaf("ClassroomADoor", -42, 8, 1, 6)
leaf("ClassroomBDoor", 3, 8, 1, 6)
leaf("LibraryDoor", 16, 8, 1, 6)
leaf("CafeteriaDoorA", -60, -8, -1, 6)
leaf("CafeteriaDoorB", -10, -8, -1, 6)
leaf("BoysDoor", 17.5, -8, -1, 5)
leaf("GirlsDoor", 32.5, -8, -1, 5)

local signs = model("RoomSigns", school)
local function sign(label, x, wallZ, dir)
	local p = part(signs, label .. " Sign", V(7, 1.6, 0.2),
		face(x, wallZ + dir * 0.65, 0, dir) + V(0, 11.6, 0), TRIM)
	text(p, label)
end
sign("CLASSROOM A", -42, 8, -1)
sign("CLASSROOM B", 3, 8, -1)
sign("LIBRARY", 16, 8, -1)
sign("CAFETERIA", -60, -8, 1)
sign("CAFETERIA", -10, -8, 1)
sign("BOYS", 17.5, -8, 1)
sign("GIRLS", 32.5, -8, 1)

---------------------------------------------------------------- hallway lockers
local lockers = model("HallwayLockers", school)
local lockerColors = { RGB(50, 100, 170), RGB(60, 115, 185) }
local number = 0

local function clear(x, doors)
	for _, d in doors do
		if math.abs(x - d[1]) < d[2] / 2 + 1.5 then return false end
	end
	return true
end

local function lockerRow(z, dir, doors)
	for i = 0, 61 do
		local x = -76 + i * 2.5
		if x <= 76 and clear(x, doors) then
			number += 1
			local m = model("Locker" .. number, lockers)
			local f = face(x, z, 0, dir)
			rel(m, "Body", V(2.4, 8, 1.6), f, 0, 4, 0, lockerColors[number % 2 + 1], Mat.Metal)
			local d = rel(m, "Door", V(2.1, 7.6, 0.1), f, 0, 4, -0.85, lockerColors[number % 2 + 1], Mat.Metal)
			for v = 0, 2 do
				rel(m, "Vent", V(1.2, 0.12, 0.05), f, 0, 7 - v * 0.35, -0.92, BLACK)
			end
			rel(m, "Handle", V(0.2, 0.8, 0.2), f, 0.7, 4, -1, METAL, Mat.Metal)
			local plate = rel(m, "NumberPlate", V(0.9, 0.5, 0.05), f, 0, 5.6, -0.93, WHITE)
			text(plate, tostring(number), BLACK)
			d.Reflectance = 0.05
		end
	end
end
lockerRow(6.65, -1, { { -42, 6 }, { 3, 6 }, { 16, 6 } })
lockerRow(-6.65, 1, { { -60, 6 }, { -10, 6 }, { 17.5, 5 }, { 32.5, 5 }, { 60, 24 } })

---------------------------------------------------------------- furniture
local function chair(parent, f, color)
	local m = model("Chair", parent)
	rel(m, "Seat", V(2, 0.4, 2), f, 0, 2, 0, color, nil, "Seat")
	rel(m, "Back", V(2, 2.4, 0.3), f, 0, 3.4, 0.85, color)
	for _, sx in { -0.8, 0.8 } do
		for _, sz in { -0.8, 0.8 } do
			rel(m, "Leg", V(0.2, 1.8, 0.2), f, sx, 0.9, sz, METAL, Mat.Metal)
		end
	end
end

local function desk(parent, name, f, w, d, color)
	local m = model(name, parent)
	rel(m, "Top", V(w, 0.3, d), f, 0, 3.1, 0, color or WOOD, Mat.Wood)
	for _, sx in { -w / 2 + 0.25, w / 2 - 0.25 } do
		for _, sz in { -d / 2 + 0.25, d / 2 - 0.25 } do
			rel(m, "Leg", V(0.25, 2.95, 0.25), f, sx, 1.475, sz, METAL, Mat.Metal)
		end
	end
	return m
end

---------------------------------------------------------------- classrooms
local function classroom(name, x0, lesson)
	local room = model(name, school)
	-- x0 is the inner face of the board wall; students face -X
	local board = model("Whiteboard", room)
	local bf = face(x0 + 0.2, 28, 1, 0)
	rel(board, "Frame", V(18, 7, 0.2), bf, 0, 6.5, 0, METAL, Mat.Metal)
	local surface = rel(board, "Board", V(17.4, 6.4, 0.1), bf, 0, 6.5, -0.15, WHITE)
	text(surface, lesson, RGB(30, 60, 150))
	rel(board, "MarkerTray", V(12, 0.2, 0.6), bf, 0, 3, -0.3, METAL, Mat.Metal)
	for i, c in { RGB(200, 40, 40), RGB(40, 80, 200), RGB(30, 30, 30) } do
		rel(board, "Marker", V(0.8, 0.2, 0.2), bf, i * 1.2 - 2.4, 3.2, -0.4, c)
	end

	local teacher = desk(room, "TeacherDesk", face(x0 + 7, 20, 1, 0), 7, 3, DARKWOOD)
	local tf = face(x0 + 7, 20, 1, 0)
	rel(teacher, "Monitor", V(2.2, 1.5, 0.2), tf, -1.5, 4.25, 0, BLACK)
	rel(teacher, "Apple", V(0.5, 0.5, 0.5), tf, 2, 3.5, 0, RGB(210, 40, 40)).Shape = Enum.PartType.Ball
	chair(room, face(x0 + 4, 20, 1, 0), BLACK)

	for col = 0, 3 do
		for row = 0, 3 do
			local x, z = x0 + 14 + col * 7, 19 + row * 7
			local d = desk(room, "StudentDesk", face(x, z, -1, 0), 3.6, 2.4)
			rel(d, "Book", V(1, 0.2, 1.3), face(x, z, -1, 0), 0.6, 3.35, 0,
				Color3.fromHSV((col * 4 + row) / 16, 0.6, 0.8))
			chair(room, face(x + 2.4, z, -1, 0), RGB(40, 110, 150))
		end
	end
	local clock = model("Clock", room)
	local c = part(clock, "Face", V(0.3, 2.4, 2.4), V(x0 + 0.2, 11.8, 28), WHITE)
	c.Shape = Enum.PartType.Cylinder
	part(clock, "HourHand", V(0.1, 0.7, 0.15), V(x0 + 0.4, 12.1, 28), BLACK)
	part(clock, "MinuteHand", V(0.1, 0.12, 1), V(x0 + 0.4, 11.8, 28.45), BLACK)
end
classroom("ClassroomA", -79.5, "MATH\n3x + 5 = 20\nx = ?")
classroom("ClassroomB", -34.5, "SCIENCE\nThe Water Cycle")

---------------------------------------------------------------- cafeteria
local cafe = model("Cafeteria", school)

local line = model("ServingLine", cafe)
part(line, "Counter", V(3, 3.4, 28), V(-68, 1.7, -30), RGB(120, 130, 145), Mat.Metal)
part(line, "CounterTop", V(3.4, 0.3, 28.4), V(-68, 3.55, -30), METAL, Mat.Metal)
part(line, "TrayRail", V(1.2, 0.2, 28), V(-65.7, 3.2, -30), METAL, Mat.Metal)
local guard = part(line, "SneezeGuard", V(0.2, 1.6, 24), V(-67, 5.3, -30), RGB(190, 230, 255), Mat.Glass)
guard.Transparency = 0.6
for _, z in { -42, -30, -18 } do
	part(line, "GuardPost", V(0.2, 2.4, 0.2), V(-67, 4.9, z), METAL, Mat.Metal)
end
local foods = {
	RGB(220, 170, 60), RGB(80, 150, 60), RGB(190, 70, 40), RGB(240, 230, 190), RGB(150, 90, 50),
}
for i, c in foods do
	local z = -41 + i * 4
	part(line, "FoodPan", V(2.2, 0.3, 3), V(-68.2, 3.8, z), BLACK, Mat.Metal)
	part(line, "Food", V(1.8, 0.3, 2.6), V(-68.2, 4.05, z), c, Mat.Sand)
end
for i = 0, 5 do
	part(line, "Tray", V(2, 0.15, 2.6), V(-68, 3.8 + i * 0.17, -17.8), RGB(200, 80, 60))
end

local kitchen = model("Kitchen", cafe)
part(kitchen, "Fridge", V(3, 9, 5), V(-77.8, 4.5, -44), WHITE, Mat.Metal)
part(kitchen, "Stove", V(3, 3.5, 6), V(-77.8, 1.75, -36), BLACK, Mat.Metal)
for _, z in { -37.5, -34.5 } do
	post(kitchen, "Burner", 0.2, 1.6, V(-77.8, 3.6, z), RGB(200, 70, 30), Mat.Neon)
end
part(kitchen, "PrepTable", V(3, 3.5, 10), V(-77.8, 1.75, -24), METAL, Mat.Metal)

local menu = part(cafe, "MenuBoard", V(14, 5, 0.3), face(-79.3, -30, 1, 0) + V(0, 9, 0), BLACK)
text(menu, "TODAY'S MENU\nPasta - Salad - Soup\nFruit - Juice")

for _, x in { -52, -36, -20, -3 } do
	for _, z in { -21, -36 } do
		local t = desk(cafe, "LunchTable", face(x, z, 0, 1), 10, 3.6, RGB(220, 220, 225))
		for _, side in { -1, 1 } do
			local bz = z + side * 3
			for _, sx in { -3, 0, 3 } do
				part(t, "BenchSeat", V(2.9, 0.4, 1.5), face(x + sx, bz, 0, -side) + V(0, 2, 0),
					TRIM, nil, "Seat")
			end
			for _, sx in { -4, 4 } do
				part(t, "BenchLeg", V(0.3, 1.8, 1.2), V(x + sx, 0.9, bz), METAL, Mat.Metal)
			end
		end
		part(t, "Tray", V(2, 0.15, 1.5), V(x - 2, 3.35, z), RGB(200, 80, 60))
		post(t, "Cup", 0.7, 0.5, V(x - 1.4, 3.75, z), WHITE)
	end
end

---------------------------------------------------------------- library
local library = model("Library", school)

local function bookshelf(x)
	local m = model("Bookshelf", library)
	local zc = 34
	part(m, "Spine", V(0.3, 10, 18), V(x, 5, zc), DARKWOOD, Mat.Wood)
	for _, z in { zc - 9, zc + 9 } do
		part(m, "End", V(3, 10, 0.4), V(x, 5, z), DARKWOOD, Mat.Wood)
	end
	for level = 0, 4 do
		local y = 0.3 + level * 2.4
		part(m, "Shelf", V(3, 0.3, 17.6), V(x, y, zc), DARKWOOD, Mat.Wood)
		if level < 4 then
			for _, side in { -0.8, 0.8 } do
				local z = zc - 8.6
				local rng = Random.new(math.floor(x * 100 + level * 10 + side * 5))
				while z < zc + 8 do
					local w, h = rng:NextNumber(0.3, 0.7), rng:NextNumber(1.3, 2)
					part(m, "Book", V(1.1, h, w), V(x + side, y + 0.15 + h / 2, z + w / 2),
						Color3.fromHSV(rng:NextNumber(), 0.65, 0.65))
					z += w + 0.05
				end
			end
		end
	end
end
for _, x in { 17, 26, 35, 44 } do
	bookshelf(x)
end

local circ = desk(library, "LibrarianDesk", face(31, 15, -1, 0), 7, 3, DARKWOOD)
rel(circ, "Computer", V(2, 1.4, 0.2), face(31, 15, -1, 0), 0, 4.2, -0.5, BLACK)
chair(library, face(33.8, 15, -1, 0), BLACK)

part(library, "ReadingRug", V(24, 0.1, 34), V(65, 0.05, 28), RGB(60, 90, 80), Mat.Fabric)
for _, pos in { V(60, 0, 20), V(72, 0, 20), V(60, 0, 34), V(72, 0, 34) } do
	local t = model("ReadingTable", library)
	post(t, "Top", 0.3, 5, pos + V(0, 3, 0), WOOD, Mat.Wood)
	post(t, "Stem", 2.9, 0.6, pos + V(0, 1.45, 0), METAL, Mat.Metal)
	post(t, "LampStem", 1.2, 0.2, pos + V(0, 3.7, 0), BLACK)
	local shade = post(t, "LampShade", 0.6, 1.2, pos + V(0, 4.5, 0), RGB(255, 225, 150), Mat.Neon)
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Color = shade.Color
	light.Parent = shade
	part(t, "OpenBook", V(1.5, 0.15, 1), pos + V(1.2, 3.25, 0.5), WHITE)
	for _, d in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) } do
		chair(t, face(pos.X + d.X * 3.4, pos.Z + d.Z * 3.4, -d.X, -d.Z), RGB(150, 80, 60))
	end
end

local function sofa(parent, f, color)
	local m = model("Sofa", parent)
	rel(m, "Base", V(7, 1.4, 3), f, 0, 0.7, 0, color, Mat.Fabric)
	for _, x in { -1.5, 1.5 } do
		rel(m, "Cushion", V(3, 0.6, 2.4), f, x, 1.7, -0.3, color, Mat.Fabric, "Seat")
	end
	rel(m, "Back", V(7, 3, 0.8), f, 0, 2.9, 1.3, color, Mat.Fabric)
	for _, x in { -3.4, 3.4 } do
		rel(m, "Arm", V(0.8, 1.4, 3), f, x, 2.1, 0, color, Mat.Fabric)
	end
end
sofa(library, face(58, 44, 0, -1), RGB(70, 110, 160))
sofa(library, face(72, 44, 0, -1), RGB(170, 100, 60))

---------------------------------------------------------------- toilets
local function toilets(name, x0, urinals)
	-- x0 is the left inner face of a 14-stud-wide room
	local room = model(name, school)
	local STALL = RGB(100, 140, 160)
	for i = 0, 2 do
		local m = model("Stall" .. (i + 1), room)
		local z = -44.5 + i * 6
		part(m, "Partition", V(7, 7, 0.3), V(x0 + 3.5, 4, z + 3), STALL)
		part(m, "FrontPostA", V(0.3, 7, 0.8), V(x0 + 7, 4, z - 2.6), STALL)
		part(m, "FrontPostB", V(0.3, 7, 1.2), V(x0 + 7, 4, z + 2.4), STALL)
		part(m, "Door", V(3.6, 6.6, 0.2), V(x0 + 5.1, 4, z - 2.1), STALL)
		post(m, "Base", 1.2, 1.2, V(x0 + 2.2, 0.6, z), WHITE)
		post(m, "Bowl", 0.7, 2, V(x0 + 2.4, 1.55, z), WHITE)
		post(m, "Water", 0.1, 1.3, V(x0 + 2.4, 1.91, z), RGB(120, 190, 230))
		part(m, "Tank", V(0.9, 2.2, 2.2), V(x0 + 0.6, 2.7, z), WHITE)
		part(m, "PaperRoll", V(0.8, 0.6, 0.6), V(x0 + 3, 3, z + 2.55), WHITE).Shape = Enum.PartType.Cylinder
	end
	local right = x0 + 14
	for i = 0, 2 do
		local m = model("Sink" .. (i + 1), room)
		local z = -27 + i * 4.5
		part(m, "Basin", V(2, 0.8, 2.6), V(right - 1, 3, z), WHITE)
		part(m, "Bowl", V(1.3, 0.1, 1.8), V(right - 1.2, 3.42, z), RGB(150, 200, 225))
		part(m, "Tap", V(0.8, 0.2, 0.2), V(right - 0.5, 4, z), METAL, Mat.Metal)
		post(m, "Pipe", 2.6, 0.4, V(right - 0.6, 1.3, z), METAL, Mat.Metal)
		local mirror = part(m, "Mirror", V(0.2, 3.4, 3), V(right - 0.15, 6.5, z), RGB(200, 225, 235), Mat.Glass)
		mirror.Reflectance = 0.4
	end
	for i = 0, 2 do
		local z = -43 + i * 4.5
		if urinals then
			local m = model("Urinal" .. (i + 1), room)
			part(m, "Back", V(0.4, 3.4, 2), V(right - 0.2, 3, z), WHITE)
			part(m, "Bowl", V(1.2, 0.8, 1.8), V(right - 0.9, 1.7, z), WHITE)
			part(m, "Screen", V(2, 4, 0.2), V(right - 1, 3.5, z + 2.2), STALL)
		else
			part(room, "Bin", V(1.6, 2.4, 1.6), V(right - 0.9, 1.2, z), METAL, Mat.Metal)
		end
	end
end
toilets("BoysToilets", 10.5, true)
toilets("GirlsToilets", 25.5, false)

---------------------------------------------------------------- lobby
local lobby = model("Lobby", school)
local reception = model("ReceptionDesk", lobby)
part(reception, "Front", V(1, 3.6, 12), V(48, 1.8, -28), DARKWOOD, Mat.Wood)
part(reception, "Top", V(3, 0.3, 12.4), V(47.2, 3.75, -28), WOOD, Mat.Wood)
text(part(reception, "Label", V(8, 1.4, 0.1), face(48.6, -28, 1, 0) + V(0, 2.2, 0), TRIM), "OFFICE")
chair(lobby, face(44, -28, 1, 0), BLACK)
sofa(lobby, face(77.5, -22, -1, 0), RGB(60, 120, 90))
sofa(lobby, face(77.5, -35, -1, 0), RGB(60, 120, 90))

local trophies = model("TrophyCase", lobby)
part(trophies, "Cabinet", V(2, 3, 10), V(41.6, 1.5, -15), DARKWOOD, Mat.Wood)
for _, z in { -18, -15, -12 } do
	post(trophies, "TrophyStem", 1, 0.3, V(41.6, 3.5, z), RGB(240, 190, 50), Mat.Metal)
	post(trophies, "TrophyCup", 0.9, 1.1, V(41.6, 4.4, z), RGB(240, 190, 50), Mat.Metal)
end

local spawnPoint = part(lobby, "SpawnPoint", V(6, 0.4, 6), V(60, 0.2, -30),
	RGB(90, 130, 180), nil, "SpawnLocation")
spawnPoint.Duration = 0

local banner = part(shell, "SchoolSign", V(22, 2.8, 0.3), face(60, -48.7, 0, -1) + V(0, 12.2, 0), TRIM)
text(banner, "SUNNYSIDE SCHOOL")
part(grounds, "FrontPath", V(12, 0.2, 30), V(60, -0.1, -63.5), METAL, Mat.Concrete)
part(grounds, "BackPath", V(18, 0.2, 10), V(-89.5, -0.1, 0), METAL, Mat.Concrete)

---------------------------------------------------------------- yard
local yard = model("Yard", school)
part(yard, "Pavement", V(105, 1, 97), V(133, -0.5, 0), RGB(130, 130, 130), Mat.Concrete)

local court = model("BasketballCourt", yard)
local CX, LEN, WID = 134, 84, 48
part(court, "Surface", V(LEN, 0.1, WID), V(CX, 0.05, 0), RGB(190, 100, 60), Mat.Concrete)

local function line2(x1, z1, x2, z2)
	local a, b = V(x1, 0.13, z1), V(x2, 0.13, z2)
	local p = part(court, "Line", V(0.4, 0.06, (b - a).Magnitude + 0.3), CFrame.lookAt((a + b) / 2, b), WHITE)
	p.CanCollide = false
end

local function arc(x, z, r, from, to, steps)
	local px, pz
	for i = 0, steps do
		local t = math.rad(from + (to - from) * i / steps)
		local nx, nz = x + r * math.cos(t), z + r * math.sin(t)
		if px then line2(px, pz, nx, nz) end
		px, pz = nx, nz
	end
end

local L, R, H = CX - LEN / 2, CX + LEN / 2, WID / 2
line2(L, -H, R, -H)
line2(L, H, R, H)
line2(L, -H, L, H)
line2(R, -H, R, H)
line2(CX, -H, CX, H)
arc(CX, 0, 7, 0, 360, 32)

for index, s in { 1, -1 } do
	local base = s == 1 and L or R -- s points from this end toward the middle
	line2(base, -8, base + s * 17, -8)
	line2(base, 8, base + s * 17, 8)
	line2(base + s * 17, -8, base + s * 17, 8)
	arc(base + s * 17, 0, 6, 0, 360, 28)
	local rimX = base + s * 5
	line2(base, -21, rimX, -21)
	line2(base, 21, rimX, 21)
	if s == 1 then
		arc(rimX, 0, 21, -90, 90, 24)
	else
		arc(rimX, 0, 21, 90, 270, 24)
	end

	local hoop = model("Hoop" .. index, court)
	post(hoop, "Pole", 11, 0.8, V(base - s * 1.5, 5.5, 0), BLACK, Mat.Metal)
	part(hoop, "Arm", V(4.6, 0.5, 0.5), V(base + s * 0.8, 10.8, 0), BLACK, Mat.Metal)
	local bb = part(hoop, "Backboard", V(0.3, 4.5, 7), V(base + s * 3.2, 11.8, 0), WHITE, Mat.Glass)
	bb.Transparency = 0.3
	part(hoop, "TargetBox", V(0.35, 0.2, 2.4), V(base + s * 3.2, 12.4, 0), RGB(220, 60, 40))
	local rx = base + s * 4.8
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		local pos = V(rx + 1.3 * math.cos(a), 10.6, 1.3 * math.sin(a))
		part(hoop, "Rim", V(0.2, 0.2, 0.56), CFrame.new(pos) * CFrame.Angles(0, -a, 0),
			RGB(230, 100, 30), Mat.Metal)
		if i % 2 == 0 then
			local net = part(hoop, "Net", V(0.08, 1.6, 0.08), pos - V(0, 0.9, 0), WHITE)
			net.CanCollide = false
		end
	end
end

local ball = part(court, "Basketball", V(1.6, 1.6, 1.6), V(CX + 3, 0.9, 2), RGB(220, 110, 40), Mat.Leather)
ball.Shape = Enum.PartType.Ball

local fence = model("Fence", yard)
local function fenceRun(x1, z1, x2, z2)
	local a, b = V(x1, 0, z1), V(x2, 0, z2)
	local length = (b - a).Magnitude
	for _, y in { 1.5, 4, 6 } do
		part(fence, "Rail", V(0.2, 0.3, length), CFrame.lookAt((a + b) / 2, b) + V(0, y, 0), METAL, Mat.Metal)
	end
	local n = math.ceil(length / 4)
	for i = 0, n do
		post(fence, "Post", 6.5, 0.4, a:Lerp(b, i / n) + V(0, 3.25, 0), BLACK, Mat.Metal)
	end
end
fenceRun(80.5, 48, 185, 48)
fenceRun(185, 48, 185, -48)
fenceRun(185, -48, 80.5, -48)

for _, x in { 110, 134, 158 } do
	for _, side in { -1, 1 } do
		local m = model("YardBench", yard)
		local f = face(x, side * 34, 0, -side)
		for _, sx in { -2, 0, 2 } do
			rel(m, "Seat", V(1.95, 0.4, 1.8), f, sx, 1.8, 0, WOOD, Mat.Wood, "Seat")
		end
		rel(m, "Back", V(6, 1.6, 0.3), f, 0, 3.2, 1, WOOD, Mat.Wood)
		for _, sx in { -2.5, 2.5 } do
			rel(m, "Leg", V(0.3, 1.6, 1.6), f, sx, 0.8, 0, BLACK, Mat.Metal)
			rel(m, "BackPost", V(0.3, 2.4, 0.3), f, sx, 2.6, 1, BLACK, Mat.Metal)
		end
	end
end

for _, pos in { V(90, 0, 41), V(122, 0, 42), V(146, 0, 42), V(178, 0, 41),
	V(90, 0, -41), V(122, 0, -42), V(146, 0, -42), V(178, 0, -41) } do
	local t = model("Tree", yard)
	post(t, "Trunk", 7, 1.6, pos + V(0, 3.5, 0), DARKWOOD, Mat.Wood)
	part(t, "Leaves", V(8, 8, 8), pos + V(0, 9, 0), RGB(60, 130, 55), Mat.Grass).Shape = Enum.PartType.Ball
end

---------------------------------------------------------------- optional roof
if ADD_ROOF then
	local roof = model("Roof", school)
	part(roof, "RoofSlab", V(162, 1, 98), V(0, WALL_H + 0.5, 0), RGB(150, 80, 70), Mat.Slate)
	for x = -68, 68, 17 do
		for _, z in { -28, 0, 28 } do
			local lamp = part(roof, "CeilingLamp", V(5, 0.3, 2), V(x, WALL_H - 0.15, z), WHITE, Mat.Neon)
			local light = Instance.new("PointLight")
			light.Range = 30
			light.Brightness = 0.8
			light.Parent = lamp
		end
	end
end

print("School built!")
