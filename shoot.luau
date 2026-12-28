-- Runs inside rbx-headless: builds the map again and takes the pictures check.luau chose (its share of them, when several run at once).
local cfg, share, models, turned = require("./config"), require("./share"), require("./models"), require("./turned")
require("./boot")(cfg.wait)
for _, d in workspace:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
local V3, made = Vector3.new, {}
headless.meshes = headless.meshes or {}
for _, p in workspace:GetDescendants() do -- the engine draws an uploaded model by its collision shape, unless it gets the real one
	local m = p:IsA("MeshPart") and p.Transparency < 0.95 and models[p.Name]
	if m then
		local id = p.MeshId
		if not made[id] then
			local V, U, F, s = {}, {}, {}, if turned[p.Name] then -1 else 1
			local lo, hi = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9
			for i = 1, #m.V, 3 do local v = V3(m.V[i] * s, m.V[i + 1], m.V[i + 2] * s) table.insert(V, v) lo, hi = lo:Min(v), hi:Max(v) end
			for i = 1, #m.U, 2 do table.insert(U, Vector2.new(m.U[i], m.U[i + 1])) end
			for i = 1, #m.F, 3 do table.insert(F, { m.F[i], m.F[i + 1], m.F[i + 2] }) end
			headless.meshes[id] = { MeshSize = hi - lo, Vertices = V, Faces = F, UVs = U }
			made[id] = game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(id))
		end
		local q = made[id]:Clone()
		q.Size, q.CFrame, q.Color, q.TextureID, q.Material, q.Anchored, q.Transparency, q.DoubleSided = p.Size, p.CFrame, p.Color, p.TextureID, p.Material, true, p.Transparency, p.DoubleSided
		for _, k in p:GetChildren() do if k:IsA("SurfaceAppearance") then k:Clone().Parent = q end end
		q.Parent, p.Transparency = workspace, 1
	end
end
headless.viewport = Vector2.new(cfg.width, math.round(cfg.width * 9 / 16))
game:GetService("Lighting").GlobalShadows = cfg.shadows
local player = game:GetService("Players"):GetPlayers()[1]
local camera = headless.clientGame(player).Workspace.CurrentCamera
for _, v in share do
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, 60
	camera.CFrame = CFrame.lookAt(V3(v[2], v[3], v[4]), V3(v[5], v[6], v[7]))
	task.wait(0.1)
	headless.screenshot(player, { Path = string.format("view%02d", v[1]), Interface = false })
end
print("@@DONE")
