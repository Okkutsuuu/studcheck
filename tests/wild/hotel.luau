-- Two-storey walk-through hotel. Runs once from ServerScriptService.
local old = workspace:FindFirstChild("HotelBuilding")
if old then old:Destroy() end

local hotel = Instance.new("Model")
hotel.Name = "HotelBuilding"

local rgb = Color3.fromRGB
local M = Enum.Material

local WALL = rgb(232, 222, 200)
local INNER = rgb(240, 236, 226)
local WOOD = rgb(125, 84, 52)
local DARKWOOD = rgb(80, 52, 36)
local WHITE = rgb(245, 245, 245)
local METAL = rgb(175, 180, 185)
local GOLD = rgb(212, 175, 85)
local RED = rgb(150, 40, 48)
local BLUE = rgb(55, 85, 130)
local GREEN = rgb(60, 120, 60)
local BLACK = rgb(30, 30, 32)

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or hotel
	return m
end

-- A box defined by its bounds (order of each pair does not matter)
local function box(parent, name, x1, x2, y1, y2, z1, z2, color, material, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1))
	p.Position = Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2)
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A wall running along X (axis "X") or Z (axis "Z") with openings.
-- Opening: {c = centre, w = width, b = bottom, t = top, glass = bool}
local function wall(parent, name, axis, fixed, a1, a2, y, h, color, openings)
	local m = model(name, parent)
	local function seg(s1, s2, y1, y2, c, mat, tr, th, n)
		if s2 - s1 <= 0.01 or y2 - y1 <= 0.01 then return end
		if axis == "X" then
			box(m, n, s1, s2, y1, y2, fixed - th / 2, fixed + th / 2, c, mat, tr)
		else
			box(m, n, fixed - th / 2, fixed + th / 2, y1, y2, s1, s2, c, mat, tr)
		end
	end
	openings = openings or {}
	table.sort(openings, function(p, q) return p.c < q.c end)
	local cursor = a1
	for _, o in ipairs(openings) do
		local s1, s2 = o.c - o.w / 2, o.c + o.w / 2
		local b, t = o.b or 0, o.t or 10
		seg(cursor, s1, y, y + h, color, M.SmoothPlastic, 0, 1, "Wall")
		seg(s1, s2, y, y + b, color, M.SmoothPlastic, 0, 1, "Sill")
		seg(s1, s2, y + t, y + h, color, M.SmoothPlastic, 0, 1, "Lintel")
		if o.glass then
			seg(s1, s2, y + b, y + t, rgb(170, 215, 240), M.Glass, 0.6, 0.3, "Glass")
			seg(s1, s2, y + b - 0.2, y + b + 0.2, WHITE, M.SmoothPlastic, 0, 1.4, "WindowLedge")
			seg(o.c - 0.15, o.c + 0.15, y + b, y + t, WHITE, M.SmoothPlastic, 0, 0.5, "Mullion")
		end
		cursor = s2
	end
	seg(cursor, a2, y, y + h, color, M.SmoothPlastic, 0, 1, "Wall")
	return m
end

local function window(c, w)
	return {c = c, w = w or 8, b = 4, t = 10, glass = true}
end

local function sign(part, face, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Garamond
	label.TextColor3 = color or GOLD
	label.Parent = gui
end

local function lamp(parent, x, ceiling, z, range)
	local p = box(parent, "CeilingLight", x - 1.5, x + 1.5, ceiling - 0.3, ceiling, z - 1.5, z + 1.5, rgb(255, 240, 205), M.Neon)
	p.CanCollide = false
	local l = Instance.new("PointLight")
	l.Range = range or 28
	l.Brightness = 0.9
	l.Color = rgb(255, 232, 195)
	l.Parent = p
end

-- (bx, bz) points from the chair towards its backrest
local function chair(parent, x, y, z, bx, bz, cushion)
	local m = model("Chair", parent)
	for _, dx in ipairs({-0.9, 0.9}) do
		for _, dz in ipairs({-0.9, 0.9}) do
			box(m, "Leg", x + dx - 0.2, x + dx + 0.2, y, y + 1.6, z + dz - 0.2, z + dz + 0.2, DARKWOOD, M.Wood)
		end
	end
	box(m, "Seat", x - 1.2, x + 1.2, y + 1.6, y + 2, z - 1.2, z + 1.2, cushion or RED, M.Fabric)
	local cx, cz = x + bx, z + bz
	local hx = bx ~= 0 and 0.2 or 1.2
	local hz = bz ~= 0 and 0.2 or 1.2
	box(m, "Backrest", cx - hx, cx + hx, y + 2, y + 4.8, cz - hz, cz + hz, DARKWOOD, M.Wood)
end

local function table4(parent, x, y, z, hw, hd, height, color)
	for _, dx in ipairs({-hw + 0.4, hw - 0.4}) do
		for _, dz in ipairs({-hd + 0.4, hd - 0.4}) do
			box(parent, "Leg", x + dx - 0.25, x + dx + 0.25, y, y + height - 0.3, z + dz - 0.25, z + dz + 0.25, DARKWOOD, M.Wood)
		end
	end
	box(parent, "Top", x - hw, x + hw, y + height - 0.3, y + height, z - hd, z + hd, color or WOOD, M.Wood)
end

local function plant(parent, x, y, z)
	local m = model("PottedPlant", parent)
	box(m, "Pot", x - 1, x + 1, y, y + 2, z - 1, z + 1, rgb(165, 90, 60), M.Slate)
	local leaves = box(m, "Leaves", x - 1.5, x + 1.5, y + 2, y + 5, z - 1.5, z + 1.5, GREEN, M.Grass)
	leaves.Shape = Enum.PartType.Ball
end

-- A sofa whose back is on the (bz) side along Z
local function sofa(parent, x, y, z, width, bz, color)
	local m = model("Sofa", parent)
	local h = width / 2
	box(m, "Base", x - h, x + h, y, y + 1.6, z - 1.6, z + 1.6, color, M.Fabric)
	box(m, "Back", x - h, x + h, y + 1.6, y + 4, z + bz * 0.8, z + bz * 1.6, color, M.Fabric)
	box(m, "ArmLeft", x - h, x - h + 0.8, y + 1.6, y + 2.8, z - 1.6, z + 1.6, color, M.Fabric)
	box(m, "ArmRight", x + h - 0.8, x + h, y + 1.6, y + 2.8, z - 1.6, z + 1.6, color, M.Fabric)
end

---------------------------------------------------------------- Structure
local shell = model("Structure")
box(shell, "GroundFloor", -50, 50, 0, 1, -35, 35, rgb(190, 180, 165), M.Marble)
box(shell, "EntranceStep", -30, -14, 0, 0.5, 35, 41, rgb(150, 150, 150), M.Concrete)

-- Upper floor slab, with a stairwell hole at x[-49,-39], z[-4.5,18]
local upperFloor = model("UpperFloor", shell)
local function slab(x1, x2, z1, z2)
	box(upperFloor, "Slab", x1, x2, 15, 16, z1, z2, rgb(155, 115, 80), M.WoodPlanks)
end
slab(-50, -49, -35, 35)
slab(-49, -39, -35, -4.5)
slab(-49, -39, 18, 35)
slab(-39, 50, -35, 35)

-- Ground floor outer walls
wall(shell, "FrontWallGround", "X", 34.5, -50, 50, 1, 14, WALL, {
	{c = -22, w = 12, b = 0, t = 11},
	window(-40), window(-6), window(12, 10), window(26, 10), window(40, 10),
})
wall(shell, "BackWallGround", "X", -34.5, -50, 50, 1, 14, WALL, {window(-38), window(-6), window(20), window(36)})
wall(shell, "LeftWallGround", "Z", -49.5, -34, 34, 1, 14, WALL, {window(-20), window(26)})
wall(shell, "RightWallGround", "Z", 49.5, -34, 34, 1, 14, WALL, {window(-22), window(3), window(22)})

-- Upper floor outer walls
wall(shell, "FrontWallUpper", "X", 34.5, -50, 50, 16, 14, WALL, {window(-38), window(-28), window(-8), window(5), window(26), window(40)})
wall(shell, "BackWallUpper", "X", -34.5, -50, 50, 16, 14, WALL, {window(-38), window(-28), window(-8), window(5), window(26), window(40)})
wall(shell, "LeftWallUpper", "Z", -49.5, -34, 34, 16, 14, WALL, {window(-20), window(26)})
wall(shell, "RightWallUpper", "Z", 49.5, -34, 34, 16, 14, WALL, {window(-20), window(0, 6), window(20)})

box(shell, "Roof", -51, 51, 30, 31, -36, 36, rgb(110, 60, 55), M.Slate)
box(shell, "ParapetFront", -51, 51, 31, 33, 35, 36, WALL)
box(shell, "ParapetBack", -51, 51, 31, 33, -36, -35, WALL)
box(shell, "ParapetLeft", -51, -50, 31, 33, -35, 35, WALL)
box(shell, "ParapetRight", 50, 51, 31, 33, -35, 35, WALL)

box(shell, "Canopy", -30, -14, 12.5, 13.2, 35, 41, RED, M.Fabric)
local hotelSign = box(shell, "HotelSign", -34, -10, 17, 21, 35, 35.4, BLACK)
hotelSign.CFrame = CFrame.new(-22, 28, 35.3)
hotelSign.Size = Vector3.new(24, 3.5, 0.4)
sign(hotelSign, Enum.NormalId.Back, "GRAND HOTEL")

-- Ground floor partitions
wall(shell, "LobbyWall", "Z", 0, -34, 34, 1, 14, INNER, {{c = 12, w = 10, t = 11}})
wall(shell, "KitchenWall", "X", -10, 0.5, 49, 1, 14, INNER, {
	{c = 8, w = 6, t = 10},
	{c = 28, w = 12, b = 4, t = 8},
})

---------------------------------------------------------------- Staircase
local stairs = model("Staircase")
for i = 1, 15 do
	local zFar = 18 - 1.5 * i
	box(stairs, "Step" .. i, -49, -39, 1, 1 + i, zFar, zFar + 1.5, WOOD, M.Wood)
	box(stairs, "Runner" .. i, -47, -41, 1 + i, 1.05 + i, zFar, zFar + 1.5, RED, M.Fabric)
	box(stairs, "Baluster" .. i, -39.4, -39.1, 1 + i, 4.5 + i, zFar + 0.6, zFar + 0.9, DARKWOOD, M.Wood)
end
local a = Vector3.new(-39.25, 5.5, 17.25)
local b = Vector3.new(-39.25, 19.5, -3.75)
local rail = box(stairs, "Handrail", 0, 0.4, 0, 0.4, 0, 1, DARKWOOD, M.Wood)
rail.Size = Vector3.new(0.4, 0.4, (b - a).Magnitude)
rail.CFrame = CFrame.lookAt((a + b) / 2, b)

local guard = model("StairwellRailing", stairs)
box(guard, "TopRailSide", -39, -38.6, 19.2, 19.6, -3, 18.4, DARKWOOD, M.Wood)
box(guard, "TopRailEnd", -49, -39, 19.2, 19.6, 18, 18.4, DARKWOOD, M.Wood)
for z = -3, 18, 1.5 do
	box(guard, "Post", -38.95, -38.65, 16, 19.2, z, z + 0.3, DARKWOOD, M.Wood)
end
for x = -49, -40, 1.5 do
	box(guard, "Post", x, x + 0.3, 16, 19.2, 18.05, 18.35, DARKWOOD, M.Wood)
end

---------------------------------------------------------------- Lobby
local reception = model("Reception")
box(reception, "DeskFront", -30, -12, 1, 4.6, -20, -19, DARKWOOD, M.Wood)
box(reception, "DeskTop", -30.5, -11.5, 4.6, 5, -21.5, -18.5, rgb(225, 220, 210), M.Marble)
box(reception, "DeskSideLeft", -30, -29, 1, 4.6, -23, -20, DARKWOOD, M.Wood)
box(reception, "DeskSideRight", -13, -12, 1, 4.6, -23, -20, DARKWOOD, M.Wood)
box(reception, "Monitor", -25, -22.5, 5.3, 7, -21, -20.7, BLACK)
box(reception, "MonitorStand", -24, -23.5, 5, 5.3, -21, -20.5, BLACK)
box(reception, "Bell", -18, -17, 5, 5.6, -20, -19, GOLD, M.Metal)
box(reception, "GuestBook", -16, -14, 5, 5.2, -20.5, -19, RED)
local deskSign = box(reception, "DeskSign", -25, -17, 2, 3.8, -19, -18.8, BLACK)
sign(deskSign, Enum.NormalId.Back, "RECEPTION")
box(reception, "KeyBoard", -28, -14, 5, 10, -34, -33.6, WOOD, M.Wood)
for col = 0, 5 do
	for row = 0, 1 do
		box(reception, "Key", -26.5 + col * 2.2, -26 + col * 2.2, 6 + row * 2, 7 + row * 2, -33.6, -33.4, GOLD, M.Metal)
	end
end
chair(reception, -21, 1, -26, 0, -1, BLUE)

local seating = model("LobbySeating")
box(seating, "Rug", -16, -3, 1, 1.1, 16, 30, BLUE, M.Fabric)
sofa(seating, -9.5, 1, 29, 10, 1, RED)
sofa(seating, -9.5, 1, 17, 10, -1, RED)
table4(model("CoffeeTable", seating), -9.5, 1, 23, 3, 1.8, 2)
box(seating, "Magazine", -10.5, -9, 3, 3.1, 22.5, 23.8, WHITE)
chair(seating, -16, 1, 23, -1, 0, BLUE)
plant(seating, -3, 1, 32)
plant(seating, -32, 1, 31.5)
plant(seating, -3, 1, -31)
box(seating, "EntranceMat", -27, -17, 1, 1.1, 27, 33, RED, M.Fabric)
for _, pos in ipairs({{-30, -18}, {-12, -18}, {-30, 18}, {-12, 18}}) do
	lamp(seating, pos[1], 15, pos[2])
end

---------------------------------------------------------------- Restaurant
local restaurant = model("Restaurant")
local count = 0
for _, z in ipairs({3, 22}) do
	for _, x in ipairs({12, 26, 40}) do
		count += 1
		local t = model("DiningTable" .. count, restaurant)
		table4(t, x, 1, z, 3, 3, 3.2)
		box(t, "Tablecloth", x - 3.1, x + 3.1, 4.2, 4.3, z - 3.1, z + 3.1, WHITE, M.Fabric)
		box(t, "Candle", x - 0.2, x + 0.2, 4.3, 5.3, z - 0.2, z + 0.2, rgb(250, 235, 200))
		local flame = box(t, "Flame", x - 0.12, x + 0.12, 5.3, 5.7, z - 0.12, z + 0.12, rgb(255, 160, 40), M.Neon)
		flame.CanCollide = false
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			local dx, dz = d[1], d[2]
			local px, pz = x + dx * 2, z + dz * 2
			-- side vector, used to lay cutlery beside each plate
			local sx, sz = -dz, dx
			box(t, "Plate", px - 0.7, px + 0.7, 4.3, 4.42, pz - 0.7, pz + 0.7, rgb(215, 225, 240))
			for _, s in ipairs({{-1, "Fork"}, {1, "Knife"}}) do
				local cx, cz = px + sx * s[1], pz + sz * s[1]
				local hx = dx ~= 0 and 0.5 or 0.08
				local hz = dz ~= 0 and 0.5 or 0.08
				box(t, s[2], cx - hx, cx + hx, 4.3, 4.38, cz - hz, cz + hz, METAL, M.Metal)
			end
			local gx, gz = px + sx * 0.9 - dx * 0.8, pz + sz * 0.9 - dz * 0.8
			box(t, "Glass", gx - 0.2, gx + 0.2, 4.3, 5, gz - 0.2, gz + 0.2, rgb(190, 225, 245), M.Glass, 0.4)
			chair(t, x + dx * 4.3, 1, z + dz * 4.3, dx, dz)
		end
		lamp(t, x, 15, z, 20)
	end
end
plant(restaurant, 47, 1, 32)
plant(restaurant, 2.5, 1, 32)
plant(restaurant, 47, 1, -7.5)

---------------------------------------------------------------- Kitchen
local kitchen = model("Kitchen")
box(kitchen, "TiledFloor", 0.5, 49, 1, 1.05, -34, -10.5, rgb(205, 210, 215), M.CeramicTiles)
box(kitchen, "BackCounter", 12, 40, 1, 4.2, -34, -30.5, WHITE)
box(kitchen, "Worktop", 12, 40, 4.2, 4.6, -34, -30.3, rgb(70, 70, 75), M.Granite)
box(kitchen, "Stove", 18, 26, 4.6, 4.8, -33.6, -30.6, BLACK, M.Metal)
for _, x in ipairs({20, 24}) do
	for _, z in ipairs({-32.9, -31.3}) do
		box(kitchen, "Burner", x - 0.6, x + 0.6, 4.8, 4.9, z - 0.6, z + 0.6, rgb(200, 80, 40), M.Metal)
	end
end
box(kitchen, "CookingPot", 19, 21, 4.9, 6.4, -33.8, -32, METAL, M.Metal)
box(kitchen, "ExtractorHood", 17, 27, 9, 11, -34, -30, METAL, M.Metal)
box(kitchen, "SinkBasin", 31, 36, 4.6, 4.7, -33.2, -31, METAL, M.Metal)
box(kitchen, "Tap", 33.3, 33.7, 4.7, 6.2, -33.6, -33.2, METAL, M.Metal)
box(kitchen, "Fridge", 43, 48.5, 1, 10, -34, -29.5, METAL, M.Metal)
box(kitchen, "FridgeHandle", 43.6, 43.9, 4, 8, -29.5, -29.2, BLACK)
box(kitchen, "IslandBase", 18, 34, 1, 4.2, -23, -19, WOOD, M.Wood)
box(kitchen, "IslandTop", 17.5, 34.5, 4.2, 4.6, -23.5, -18.5, METAL, M.Metal)
box(kitchen, "ChoppingBoard", 21, 25, 4.6, 4.9, -22, -20, rgb(200, 160, 110), M.Wood)
for i = 0, 3 do
	box(kitchen, "PlateStack", 28 + i * 1.6, 29.2 + i * 1.6, 4.6, 5.3, -21.6, -20.4, WHITE)
end
box(kitchen, "ServingCounter", 22, 34, 4.8, 5.1, -11.5, -8.8, WOOD, M.Wood)
for _, y in ipairs({5, 8}) do
	box(kitchen, "Shelf", 47, 49, y, y + 0.3, -26, -15, WOOD, M.Wood)
	for z = -24, -17, 3.5 do
		box(kitchen, "Jar", 47.4, 48.6, y + 0.3, y + 1.8, z - 0.6, z + 0.6, GOLD)
	end
end
lamp(kitchen, 14, 15, -22)
lamp(kitchen, 36, 15, -22)

---------------------------------------------------------------- Upstairs corridor and landing
local Y = 16
local corridor = model("Corridor")
wall(corridor, "LandingWall", "Z", -20, -34, 34, Y, 14, INNER, {{c = 0, w = 9, t = 11}})
for _, s in ipairs({1, -1}) do
	wall(corridor, "CorridorWall", "X", s * 5, -19.5, 49, Y, 14, INNER, {
		{c = 3.5, w = 5.5, t = 10},
		{c = 38.5, w = 5.5, t = 10},
	})
	wall(corridor, "RoomDivider", "Z", 15, math.min(s * 5.5, s * 34), math.max(s * 5.5, s * 34), Y, 14, INNER)
end
box(corridor, "Carpet", -36, 48, Y, Y + 0.1, -2.5, 2.5, RED, M.Fabric)
for _, x in ipairs({-10, 14, 38}) do
	lamp(corridor, x, 30, 0, 24)
end

local landing = model("Landing")
sofa(landing, -29, Y, -31, 9, -1, BLUE)
table4(model("SideTable", landing), -29, Y, -26, 2, 1.2, 2)
plant(landing, -22.5, Y, -31)
plant(landing, -22.5, Y, 31)
plant(landing, -46, Y, 31)
lamp(landing, -30, 30, -18)
lamp(landing, -30, 30, 18)

---------------------------------------------------------------- Guest rooms
local function guestRoom(number, x0, x1, s, color)
	local room = model("GuestRoom" .. number)
	local function Z(d) return s * d end
	local function b_(parent, name, xa, xb, ya, yb, d1, d2, c, mat, tr)
		return box(parent, name, xa, xb, Y + ya, Y + yb, Z(d1), Z(d2), c, mat, tr)
	end

	-- Bathroom
	local bath = model("Bathroom", room)
	wall(bath, "BathroomSideWall", "Z", x0 + 13.5, math.min(Z(5.5), Z(19)), math.max(Z(5.5), Z(19)), Y, 14, INNER, {{c = Z(12), w = 5, t = 10}})
	wall(bath, "BathroomEndWall", "X", Z(18.5), x0, x0 + 13, Y, 14, INNER)
	b_(bath, "Tiles", x0, x0 + 13, 0, 0.08, 5.5, 18, rgb(180, 205, 215), M.CeramicTiles)
	-- toilet
	b_(bath, "Cistern", x0, x0 + 1, 0, 3.6, 7, 9.6, WHITE)
	b_(bath, "ToiletBowl", x0 + 1, x0 + 3, 0, 1.6, 7.4, 9.2, WHITE)
	-- basin and mirror
	b_(bath, "Vanity", x0 + 6, x0 + 10, 0, 3, 5.5, 7.8, WOOD, M.Wood)
	b_(bath, "Basin", x0 + 6.8, x0 + 9.2, 3, 3.3, 5.8, 7.5, WHITE)
	b_(bath, "Tap", x0 + 7.8, x0 + 8.2, 3.3, 4.2, 5.6, 6, METAL, M.Metal)
	b_(bath, "Mirror", x0 + 6.5, x0 + 9.5, 4.8, 8.5, 5.5, 5.7, rgb(200, 230, 245), M.Glass, 0.1).Reflectance = 0.4
	-- bathtub
	b_(bath, "TubBase", x0, x0 + 9, 0, 0.5, 14, 18, WHITE)
	b_(bath, "TubFront", x0, x0 + 9, 0.5, 2.2, 14, 14.4, WHITE)
	b_(bath, "TubBack", x0, x0 + 9, 0.5, 2.2, 17.6, 18, WHITE)
	b_(bath, "TubEndA", x0, x0 + 0.4, 0.5, 2.2, 14.4, 17.6, WHITE)
	b_(bath, "TubEndB", x0 + 8.6, x0 + 9, 0.5, 2.2, 14.4, 17.6, WHITE)
	b_(bath, "Water", x0 + 0.4, x0 + 8.6, 0.5, 1.4, 14.4, 17.6, rgb(120, 190, 230), M.Glass, 0.4).CanCollide = false
	b_(bath, "Towel", x0 + 11, x0 + 12.5, 3, 5.5, 17.7, 18, color, M.Fabric)
	lamp(bath, x0 + 6.5, 30, Z(12), 16)

	-- Bed
	local bed = model("Bed", room)
	b_(bed, "Frame", x1 - 11, x1 - 0.5, 0, 1.4, 20, 28, DARKWOOD, M.Wood)
	b_(bed, "Mattress", x1 - 10.8, x1 - 0.8, 1.4, 2.4, 20.3, 27.7, WHITE, M.Fabric)
	b_(bed, "Blanket", x1 - 11, x1 - 4, 2.4, 2.65, 20.1, 27.9, color, M.Fabric)
	b_(bed, "PillowA", x1 - 3, x1 - 1, 2.4, 3, 20.8, 23.6, WHITE, M.Fabric)
	b_(bed, "PillowB", x1 - 3, x1 - 1, 2.4, 3, 24.4, 27.2, WHITE, M.Fabric)
	b_(bed, "Headboard", x1 - 0.5, x1, 0, 5.5, 20, 28, DARKWOOD, M.Wood)

	for _, d in ipairs({18.3, 29.7}) do
		local stand = model("Nightstand", room)
		b_(stand, "Cabinet", x1 - 2.5, x1, 0, 2.4, d - 1.2, d + 1.2, WOOD, M.Wood)
		b_(stand, "LampBase", x1 - 1.5, x1 - 1, 2.4, 3.6, d - 0.25, d + 0.25, GOLD, M.Metal)
		local shade = b_(stand, "LampShade", x1 - 2, x1 - 0.5, 3.6, 4.8, d - 0.75, d + 0.75, rgb(255, 225, 170), M.Neon, 0.2)
		local l = Instance.new("PointLight")
		l.Range = 10
		l.Brightness = 0.6
		l.Color = shade.Color
		l.Parent = shade
	end

	local wardrobe = model("Wardrobe", room)
	b_(wardrobe, "Body", x1 - 3, x1, 0, 9, 7, 14, DARKWOOD, M.Wood)
	b_(wardrobe, "DoorGap", x1 - 3.05, x1 - 3, 0.3, 8.7, 10.45, 10.55, BLACK)
	b_(wardrobe, "HandleA", x1 - 3.3, x1 - 3, 4, 5.5, 9.8, 10.1, GOLD, M.Metal)
	b_(wardrobe, "HandleB", x1 - 3.3, x1 - 3, 4, 5.5, 10.9, 11.2, GOLD, M.Metal)

	local desk = model("Desk", room)
	table4(desk, x0 + 2, Y, Z(26), 1.8, 3, 3)
	b_(desk, "Notepad", x0 + 1.5, x0 + 2.8, 3, 3.1, 25.3, 26.7, WHITE)
	chair(desk, x0 + 5.2, Y, Z(26), 1, 0, color)

	local tv = model("Television", room)
	b_(tv, "Stand", x0 + 3, x0 + 11, 0, 2, 19, 21, WOOD, M.Wood)
	b_(tv, "Screen", x0 + 3.5, x0 + 10.5, 3, 7, 19, 19.4, BLACK)

	local lounge = model("ReadingCorner", room)
	chair(lounge, x0 + 14, Y, Z(30.5), 0, s, color)
	table4(model("SideTable", lounge), x0 + 18, Y, Z(30.5), 1.2, 1.2, 2.2)
	plant(lounge, x0 + 2, Y, Z(32))

	b_(room, "Rug", x0 + 14, x1 - 12, 0, 0.08, 18, 28, color, M.Fabric)
	lamp(room, x0 + 22, 30, Z(21), 26)

	-- Room number beside the door, facing the corridor
	local doorX = (x0 < 0) and 3.5 or 38.5
	local plate = box(room, "RoomNumber", doorX + 3.2, doorX + 5.2, Y + 6, Y + 7.4, s * 4.3, s * 4.5, BLACK)
	sign(plate, s == 1 and Enum.NormalId.Front or Enum.NormalId.Back, tostring(number))
end

guestRoom(101, -19.5, 14.5, 1, BLUE)
guestRoom(102, 15.5, 49, 1, GREEN)
guestRoom(103, -19.5, 14.5, -1, rgb(125, 70, 130))
guestRoom(104, 15.5, 49, -1, rgb(185, 110, 45))

hotel.Parent = workspace
print("Grand Hotel built!")
