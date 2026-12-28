local b = Instance.new("Part") b.Name = "Ground" b.Anchored = true b.Size = Vector3.new(60, 1, 60) b.Position = Vector3.new(0, -0.5, 0) b.Color = Color3.new(0.4, 0.6, 0.4) b.Parent = workspace
local w = Instance.new("WedgePart") w.Name = "Ramp" w.Anchored = true w.Size = Vector3.new(6, 6, 12) w.Position = Vector3.new(0, 3, 0) w.Color = Color3.new(1, 0.5, 0) w.Parent = workspace
local n = Instance.new("Part") n.Name = "NorthBall" n.Shape = "Ball" n.Anchored = true n.Size = Vector3.new(2, 2, 2) n.Position = Vector3.new(0, 1, -10) n.Color = Color3.new(0, 0, 1) n.Parent = workspace
local c = Instance.new("Model") c.Name = "Cupboard" c.Parent = workspace -- its door sits far right on its front
local body = Instance.new("Part") body.Name = "Body" body.Anchored = true body.Size = Vector3.new(8, 6, 2) body.Position = Vector3.new(20, 3, 0) body.Parent = c
local door = Instance.new("Part") door.Name = "Door" door.Anchored = true door.Size = Vector3.new(1.5, 5, 0.2) door.Position = Vector3.new(23, 3, 1.1) door.Color = Color3.new(1, 0, 0) door.Parent = c
local t = Instance.new("Part") t.Name = "Table" t.Anchored = true t.Size = Vector3.new(4, 3, 4) t.Position = Vector3.new(20, 1.5, 12) t.Parent = workspace
