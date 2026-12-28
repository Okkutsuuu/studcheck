-- Space Station Obby Lobby
-- Place as a Script in ServerScriptService. Best in an empty place: a default SpawnLocation would compete with the hub spawn.

local Players = game:GetService("Players")

local H = 100 -- height of the hub floor surface
local HUB_RADIUS = 60
local CENTER = Vector3.new(0, H, 0)

local C = {
	hull = Color3.fromRGB(70, 76, 92),
	floor = Color3.fromRGB(105, 112, 130),
	dark = Color3.fromRGB(32, 36, 48),
	white = Color3.fromRGB(225, 230, 240),
	cyan = Color3.fromRGB(0, 220, 255),
	magenta = Color3.fromRGB(230, 60, 220),
	green = Color3.fromRGB(60, 230, 130),
	orange = Color3.fromRGB(255, 150, 40),
	gold = Color3.fromRGB(255, 200, 40),
	red = Color3.fromRGB(230, 70, 70),
}

local old = workspace:FindFirstChild("SpaceStation")
if old then old:Destroy() end

local station = Instance.new("Folder")
station.Name = "SpaceStation"
station.Parent = workspace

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
	p.CFrame = typeof(cf) == "Vector3" and CFrame.new(cf) or cf
	p.Color = color or C.hull
	p.Material = material or Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- upright disc or column; pos is its centre
local function cylinder(parent, name, diameter, height, pos, color, material)
	local p = part(parent, name, Vector3.new(height, diameter, diameter), pos, color, material)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end

local function label(p, text, textColor, face)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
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
	return t
end

local function light(p, color, range)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 16
	l.Parent = p
end

-- railing between two points that sit at floor level
local function railing(parent, a, b)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local up = Vector3.new(0, 3.5, 0)
	part(parent, "Handrail", Vector3.new(0.4, 0.4, length), CFrame.lookAt(mid + up, b + up), C.cyan, Enum.Material.Neon)
	local glass = part(parent, "RailGlass", Vector3.new(0.2, 3.2, length), CFrame.lookAt(mid + up / 2, b + up / 2), C.cyan, Enum.Material.Glass)
	glass.Transparency = 0.75
	local count = math.max(1, math.floor(length / 8))
	for i = 0, count do
		part(parent, "RailPost", Vector3.new(0.5, 3.5, 0.5), a:Lerp(b, i / count) + up / 2, C.white)
	end
end

---------------------------------------------------------------- HUB
local hub = model("Hub")
hub.PrimaryPart = cylinder(hub, "HubFloor", HUB_RADIUS * 2, 4, Vector3.new(0, H - 2, 0), C.floor)
cylinder(hub, "FloorRing", 46, 0.2, Vector3.new(0, H, 0), C.cyan, Enum.Material.Neon)
cylinder(hub, "FloorInner", 44, 0.2, Vector3.new(0, H + 0.05, 0), C.dark)
cylinder(hub, "UnderHull", 90, 6, Vector3.new(0, H - 7, 0), C.hull)
cylinder(hub, "Reactor", 30, 8, Vector3.new(0, H - 14, 0), C.dark)
cylinder(hub, "ReactorCore", 18, 2, Vector3.new(0, H - 19, 0), C.cyan, Enum.Material.Neon)

local SEGMENTS = 72
local segmentWidth = 2 * math.pi * (HUB_RADIUS - 1) / SEGMENTS + 0.3
for i = 0, SEGMENTS - 1 do
	local deg = i * 360 / SEGMENTS
	if deg > 180 then deg -= 360 end
	local obbyGap = math.abs(deg) <= 10
	local balconyGap = deg >= -40 and deg <= -20
	if not obbyGap and not balconyGap then
		local a = math.rad(deg)
		local pos = Vector3.new(math.cos(a), 0, math.sin(a)) * (HUB_RADIUS - 1)
		local base = CFrame.lookAt(pos + CENTER, CENTER)
		part(hub, "Wall", Vector3.new(segmentWidth, 4, 1), base * CFrame.new(0, 2, 0), C.hull)
		local window = part(hub, "Window", Vector3.new(segmentWidth, 8, 0.4), base * CFrame.new(0, 8, 0), C.cyan, Enum.Material.Glass)
		window.Transparency = 0.8
		part(hub, "WallTrim", Vector3.new(segmentWidth, 0.6, 1.4), base * CFrame.new(0, 12.3, 0), C.white)
		if i % 6 == 3 then
			light(part(hub, "Pillar", Vector3.new(2, 14, 2), base * CFrame.new(0, 7, 0.2), C.white), C.cyan, 20)
		end
	end
end

local spawnPad = part(hub, "HubSpawn", Vector3.new(10, 0.6, 10), Vector3.new(0, H + 0.4, 0), C.cyan, Enum.Material.Neon, "SpawnLocation")
spawnPad.Neutral = true
spawnPad.Duration = 0

local arch = model("StartArch")
for _, z in {-9, 9} do
	part(arch, "ArchPost", Vector3.new(2, 14, 2), Vector3.new(57, H + 7, z), C.white)
end
local startSign = part(arch, "StartSign", Vector3.new(20, 4, 1), CFrame.lookAt(Vector3.new(57, H + 16, 0), Vector3.new(0, H + 16, 0)), C.dark)
label(startSign, "OBBY START", C.green)

---------------------------------------------------------------- SHOP
local shop = model("Shop")
local shopBase = CFrame.lookAt(Vector3.new(-44, H, 0), CENTER)
local function shopPart(name, size, offset, color, material)
	return part(shop, name, size, shopBase * CFrame.new(offset), color, material)
end
shopPart("ShopRug", Vector3.new(26, 0.2, 16), Vector3.new(0, 0.1, -1), C.dark, Enum.Material.Fabric)
shopPart("Counter", Vector3.new(20, 3.5, 3), Vector3.new(0, 1.75, -3), C.hull)
shopPart("CounterTop", Vector3.new(21, 0.5, 4), Vector3.new(0, 3.75, -3), C.white)
shopPart("CounterGlow", Vector3.new(20, 0.4, 0.2), Vector3.new(0, 2, -4.6), C.orange, Enum.Material.Neon)
shopPart("BackWall", Vector3.new(26, 12, 1), Vector3.new(0, 6, 7), C.dark)
for _, x in {-12.5, 12.5} do
	shopPart("Post", Vector3.new(1, 12, 1), Vector3.new(x, 6, -6), C.white)
end
shopPart("Canopy", Vector3.new(28, 1, 16), Vector3.new(0, 12.5, 0.5), C.orange, Enum.Material.SmoothPlastic)
label(shopPart("ShopSign", Vector3.new(18, 3.5, 0.6), Vector3.new(0, 15, -7), C.dark), "STAR SHOP", C.orange)
local itemColors = {C.cyan, C.magenta, C.green, C.gold, C.red}
for row, y in {5, 8.5} do
	shopPart("Shelf", Vector3.new(22, 0.4, 2), Vector3.new(0, y, 5.5), C.white)
	for i = 1, 5 do
		local item = shopPart("ShopItem", Vector3.new(1.8, 1.8, 1.8), Vector3.new((i - 3) * 4.2, y + 1.1, 5.5), itemColors[(i + row) % 5 + 1], Enum.Material.Neon)
		if row == 2 then item.Shape = Enum.PartType.Ball end
	end
end
local keeperHead = shopPart("RobotHead", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 6.2, 0), C.white)
shopPart("RobotBody", Vector3.new(3, 5, 2), Vector3.new(0, 2.5, 0), C.hull)
shopPart("RobotVisor", Vector3.new(1.8, 0.6, 0.2), Vector3.new(0, 6.4, -1.15), C.cyan, Enum.Material.Neon)
light(keeperHead, C.orange, 20)

---------------------------------------------------------------- LEADERBOARD WALL
local board = model("LeaderboardWall")
local boardBase = CFrame.lookAt(Vector3.new(0, H, -47), Vector3.new(0, H, 0))
part(board, "Backing", Vector3.new(36, 22, 1.5), boardBase * CFrame.new(0, 11, 0), C.dark)
for _, x in {-18.5, 18.5} do
	part(board, "SideGlow", Vector3.new(1, 22, 2), boardBase * CFrame.new(x, 11, 0), C.magenta, Enum.Material.Neon)
end
local title = part(board, "Title", Vector3.new(32, 4, 0.4), boardBase * CFrame.new(0, 19, -1), C.hull)
label(title, "TOP ASTRONAUTS - WINS", C.gold)
local rows = {}
for i = 1, 8 do
	local row = part(board, "Row" .. i, Vector3.new(32, 1.7, 0.3), boardBase * CFrame.new(0, 16 - i * 1.85, -0.9), C.hull)
	rows[i] = label(row, i .. ".  ---", C.white)
end

---------------------------------------------------------------- PORTAL ROOM
local room = model("PortalRoom")
local roomBase = CFrame.lookAt(Vector3.new(0, H, 41), Vector3.new(0, H, 0))
local function roomPart(name, size, offset, color, material)
	return part(room, name, size, roomBase * CFrame.new(offset), color, material)
end
roomPart("RoomFloor", Vector3.new(40, 0.2, 18), Vector3.new(0, 0.1, 0), C.dark)
roomPart("BackWall", Vector3.new(40, 14, 1), Vector3.new(0, 7, 9), C.hull)
for _, x in {-19.5, 19.5} do
	roomPart("SideWall", Vector3.new(1, 14, 18), Vector3.new(x, 7, 0), C.hull)
end
roomPart("Roof", Vector3.new(40, 1, 19), Vector3.new(0, 14.5, 0), C.dark)
label(roomPart("RoomSign", Vector3.new(22, 3, 0.6), Vector3.new(0, 16.5, -9), C.dark), "PORTAL ROOM", C.magenta)

local function makePortal(x, name, text, color)
	local portal = model(name, room)
	local function piece(pieceName, size, offset, pieceColor, material)
		return part(portal, pieceName, size, roomBase * CFrame.new(offset), pieceColor, material)
	end
	for _, side in {-4, 4} do
		piece("Frame", Vector3.new(1, 10, 1.5), Vector3.new(x + side, 5, 7), color, Enum.Material.Neon)
	end
	piece("FrameTop", Vector3.new(9, 1, 1.5), Vector3.new(x, 10.5, 7), color, Enum.Material.Neon)
	local field = piece("Field", Vector3.new(7, 10, 0.5), Vector3.new(x, 5, 7.5), color, Enum.Material.ForceField)
	field.CanCollide = false
	light(field, color)
	label(piece("PortalSign", Vector3.new(9, 1.8, 0.3), Vector3.new(x, 12.5, 7), C.dark), text, color)
	return field
end
local startPortal = makePortal(-12, "StartPortal", "COURSE START", C.green)
local balconyPortal = makePortal(0, "BalconyPortal", "BALCONY", C.cyan)
local lockedPortal = makePortal(12, "LockedPortal", "COMING SOON", C.red)
lockedPortal.CanCollide = true

---------------------------------------------------------------- OBSTACLE COURSE
local course = model("ObstacleCourse")
local platformColors = {C.green, C.cyan, C.magenta, C.orange}
-- 9 stud platforms, 6 stud gaps, 3 stud rise: all reachable with default jumping
for i = 1, 12 do
	local platform = model("Platform" .. i, course)
	local pos = Vector3.new(70.5 + (i - 1) * 15, H + i * 3, (i % 2 == 0) and 4 or -4)
	local color = platformColors[(i - 1) % #platformColors + 1]
	platform.PrimaryPart = part(platform, "Deck", Vector3.new(9, 1, 9), pos - Vector3.new(0, 0.5, 0), C.floor)
	part(platform, "Glow", Vector3.new(9.4, 0.4, 9.4), pos - Vector3.new(0, 1.2, 0), color, Enum.Material.Neon)
	part(platform, "Thruster", Vector3.new(3, 2, 3), pos - Vector3.new(0, 2.4, 0), C.dark)
	local number = part(platform, "Number", Vector3.new(3, 0.1, 3), CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, -math.pi / 2, 0), C.dark)
	number.CanCollide = false
	label(number, tostring(i), color, Enum.NormalId.Top)
end

---------------------------------------------------------------- FINISH AND TROPHY
local finishTop = H + 39
local finishCentre = Vector3.new(261, finishTop, 0)
local finish = model("FinishPlatform", course)
finish.PrimaryPart = part(finish, "FinishDeck", Vector3.new(30, 2, 30), finishCentre - Vector3.new(0, 1, 0), C.floor)
part(finish, "FinishGlow", Vector3.new(31, 0.5, 31), finishCentre - Vector3.new(0, 2.2, 0), C.gold, Enum.Material.Neon)
railing(finish, finishCentre + Vector3.new(15, 0, -15), finishCentre + Vector3.new(15, 0, 15))
railing(finish, finishCentre + Vector3.new(-15, 0, -15), finishCentre + Vector3.new(15, 0, -15))
railing(finish, finishCentre + Vector3.new(-15, 0, 15), finishCentre + Vector3.new(15, 0, 15))
local winPad = part(finish, "WinPad", Vector3.new(10, 0.4, 10), finishCentre + Vector3.new(0, 0.2, 0), C.green, Enum.Material.Neon)
local finishSign = part(finish, "FinishSign", Vector3.new(20, 4, 1), CFrame.lookAt(finishCentre + Vector3.new(14, 11, 0), finishCentre + Vector3.new(0, 11, 0)), C.dark)
label(finishSign, "FINISH!", C.gold)

local trophy = model("Trophy", finish)
local t = finishCentre + Vector3.new(9, 0, 0)
cylinder(trophy, "Pedestal", 6, 3, t + Vector3.new(0, 1.5, 0), C.white, Enum.Material.Marble)
cylinder(trophy, "Base", 3.5, 0.8, t + Vector3.new(0, 3.4, 0), C.gold)
cylinder(trophy, "Stem", 1, 2, t + Vector3.new(0, 4.8, 0), C.gold)
cylinder(trophy, "CupBottom", 2.6, 0.8, t + Vector3.new(0, 6.2, 0), C.gold)
trophy.PrimaryPart = cylinder(trophy, "Cup", 4, 2.6, t + Vector3.new(0, 7.9, 0), C.gold)
cylinder(trophy, "CupRim", 4.5, 0.4, t + Vector3.new(0, 9.4, 0), C.gold)
for _, side in {-1, 1} do
	part(trophy, "HandleTop", Vector3.new(0.4, 0.4, 1.4), t + Vector3.new(0, 8.8, side * 2.5), C.gold)
	part(trophy, "HandleSide", Vector3.new(0.4, 2, 0.4), t + Vector3.new(0, 7.8, side * 3), C.gold)
	part(trophy, "HandleBottom", Vector3.new(0.4, 0.4, 1.4), t + Vector3.new(0, 6.8, side * 2.5), C.gold)
end
local star = part(trophy, "Star", Vector3.new(1.6, 1.6, 1.6), t + Vector3.new(0, 11, 0), C.gold, Enum.Material.Neon)
star.Shape = Enum.PartType.Ball
light(star, C.gold, 24)

---------------------------------------------------------------- SPECTATORS' BALCONY
local balcony = model("SpectatorBalcony")
local deckTop = H + 18

-- walkway from the hub to the foot of the stairs (slightly low to avoid flicker)
part(balcony, "Walkway", Vector3.new(32, 1, 12), Vector3.new(64, H - 0.55, -30), C.floor)
railing(balcony, Vector3.new(55, H, -24), Vector3.new(80, H, -24))
railing(balcony, Vector3.new(50, H, -36), Vector3.new(80, H, -36))

local stairs = model("Stairs", balcony)
for i = 1, 18 do
	part(stairs, "Step" .. i, Vector3.new(2, 1, 12), Vector3.new(79 + i * 2, H + i - 0.5, -30), i % 2 == 0 and C.floor or C.white)
end
for _, z in {-36, -24} do
	local a, b = Vector3.new(80, H + 3.5, z), Vector3.new(116, deckTop + 3.5, z)
	part(stairs, "StairRail", Vector3.new(0.4, 0.4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), C.cyan, Enum.Material.Neon)
	for i = 1, 18 do
		part(stairs, "StairPost", Vector3.new(0.3, 3.5, 0.3), Vector3.new(79 + i * 2, H + i + 1.75, z), C.white)
	end
end

part(balcony, "Deck", Vector3.new(84, 1, 24), Vector3.new(158, deckTop - 0.5, -32), C.floor)
part(balcony, "DeckTrim", Vector3.new(84, 0.5, 0.5), Vector3.new(158, deckTop - 0.6, -19.8), C.magenta, Enum.Material.Neon)
for _, x in {120, 158, 196} do
	part(balcony, "Support", Vector3.new(3, 30, 3), Vector3.new(x, deckTop - 16, -32), C.hull)
end
railing(balcony, Vector3.new(116, deckTop, -20), Vector3.new(200, deckTop, -20))
railing(balcony, Vector3.new(116, deckTop, -44), Vector3.new(200, deckTop, -44))
railing(balcony, Vector3.new(200, deckTop, -44), Vector3.new(200, deckTop, -20))
railing(balcony, Vector3.new(116, deckTop, -44), Vector3.new(116, deckTop, -36))
railing(balcony, Vector3.new(116, deckTop, -24), Vector3.new(116, deckTop, -20))

part(balcony, "BackRiser", Vector3.new(70, 1.5, 8), Vector3.new(163, deckTop + 0.75, -38), C.hull)
local function seat(x, floorY, z)
	local chair = model("SpectatorSeat", balcony)
	local facing = CFrame.new(x, floorY, z) * CFrame.Angles(0, math.pi, 0) -- look toward the course
	chair.PrimaryPart = part(chair, "Seat", Vector3.new(3, 0.6, 3), facing * CFrame.new(0, 1.3, 0), C.cyan, Enum.Material.Fabric, "Seat")
	part(chair, "Leg", Vector3.new(1, 1, 1), facing * CFrame.new(0, 0.5, 0), C.dark)
	part(chair, "Backrest", Vector3.new(3, 3, 0.6), facing * CFrame.new(0, 3.1, 1.8), C.dark, Enum.Material.Fabric)
end
for i = 0, 10 do
	seat(132 + i * 6, deckTop, -26)
	seat(132 + i * 6, deckTop + 1.5, -37)
end

---------------------------------------------------------------- GAMEPLAY
local function getPlayer(hit)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if player and humanoid and humanoid.Health > 0 then
		return player, character, humanoid
	end
	return nil
end

local function teleporter(trigger, destination)
	local busy = {}
	trigger.Touched:Connect(function(hit)
		local player, character = getPlayer(hit)
		if not player or busy[player] then return end
		busy[player] = true
		character:PivotTo(CFrame.lookAt(destination, destination + Vector3.xAxis))
		task.wait(1)
		busy[player] = nil
	end)
end
teleporter(startPortal, Vector3.new(50, H + 4, 0))
teleporter(balconyPortal, Vector3.new(121, deckTop + 4, -30))

local void = part(station, "VoidCatcher", Vector3.new(2000, 2, 1000), Vector3.new(100, H - 45, 0), C.dark)
void.Transparency = 1
void.CanCollide = false
void.Touched:Connect(function(hit)
	local player, _, humanoid = getPlayer(hit)
	if player then humanoid.Health = 0 end
end)

local function refreshBoard()
	local list = Players:GetPlayers()
	local function wins(p)
		local stats = p:FindFirstChild("leaderstats")
		local value = stats and stats:FindFirstChild("Wins")
		return value and value.Value or 0
	end
	table.sort(list, function(a, b) return wins(a) > wins(b) end)
	for i, row in rows do
		local p = list[i]
		row.Text = p and `{i}.  {p.DisplayName}  -  {wins(p)}` or `{i}.  ---`
	end
end

local function setupPlayer(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	if not stats:FindFirstChild("Wins") then
		local value = Instance.new("IntValue")
		value.Name = "Wins"
		value.Parent = stats
	end
	refreshBoard()
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do
	setupPlayer(player)
end
Players.PlayerRemoving:Connect(function()
	task.defer(refreshBoard)
end)

local winners = {}
winPad.Touched:Connect(function(hit)
	local player, character = getPlayer(hit)
	if not player or winners[player] then return end
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Wins")
	if not value then return end
	winners[player] = true
	value.Value += 1
	refreshBoard()
	task.wait(5)
	if player.Character == character and character.Parent then
		character:PivotTo(CFrame.new(0, H + 5, 0))
	end
	winners[player] = nil
end)

print("Space station obby lobby built")
