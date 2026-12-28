-- a small house for tests/edits.py; EDIT is replaced by the name of one change
local EDIT = "none"
local function part(parent, name, size, at, color)
	local p = Instance.new("Part") p.Name = name p.Anchored = true p.Size = size p.CFrame = if typeof(at) == "CFrame" then at else CFrame.new(at) p.Color = color or Color3.new(0.7, 0.7, 0.7) p.Parent = parent return p
end
local function model(name) local m = Instance.new("Model") m.Name = name m.Parent = workspace return m end
local wood, steel = Color3.new(0.5, 0.3, 0.2), Color3.new(0.6, 0.6, 0.65)
part(workspace, "Ground", Vector3.new(160, 1, 80), Vector3.new(30, -0.5, 0), Color3.new(0.4, 0.6, 0.4))
part(workspace, "NorthWall", Vector3.new(24, 12, 1), Vector3.new(0, 6, -12))
part(workspace, "WestWall", Vector3.new(1, 12, 23), Vector3.new(-12, 6, 0))
local s = model("Stove") local x = if EDIT == "stove" then 6 else 0
part(s, "Body", Vector3.new(4, 4, 3), Vector3.new(x, 2, -10), steel) part(s, "OvenDoor", Vector3.new(3, 2, 0.2), Vector3.new(x, 2, -8.4), Color3.new(0.1, 0.1, 0.1))
part(workspace, "ExtractorHood", Vector3.new(4, 1.5, 3), Vector3.new(0, 9, -10), steel)
if EDIT ~= "support" and EDIT ~= "cleared" then
	local t = model("Table") part(t, "Top", Vector3.new(6, 0.5, 4), Vector3.new(-4, 3, 4), wood)
	for _, d in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do part(t, "Leg", Vector3.new(0.5, 2.75, 0.5), Vector3.new(-4 + d[1] * 2.6, 1.375, 4 + d[2] * 1.6), wood) end
end
if EDIT ~= "cleared" then part(workspace, "FruitBowl", Vector3.new(1.5, 0.6, 1.5), Vector3.new(-4, 3.55, 4), Color3.new(0.9, 0.7, 0.2)) end
local sign = part(workspace, "ShopSign", Vector3.new(6, 3, 0.4), CFrame.new(40, 5, 0) * CFrame.Angles(0, if EDIT == "turn" then math.pi / 2 else 0, 0), wood)
part(workspace, "SignPost", Vector3.new(0.6, 3.5, 0.6), Vector3.new(40, 1.75, 0), wood)
local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.Parent = sign
local l = Instance.new("TextLabel") l.Size = UDim2.fromScale(1, 1) l.TextScaled = true l.Text = if EDIT == "text" then "BANK" else "SHOP" l.Parent = g
if EDIT == "wall" then part(workspace, "NewWall", Vector3.new(1, 10, 20), Vector3.new(36, 5, 0)) end
local b = model("Bench") part(b, "Seat", Vector3.new(6, 0.5, 2), Vector3.new(90, 1.75, if EDIT == "far" then 14 else 10), wood)
for _, d in { -2, 2 } do part(b, "Leg", Vector3.new(0.5, 1.5, 1.8), Vector3.new(90 + d, 0.75, if EDIT == "far" then 14 else 10), wood) end
