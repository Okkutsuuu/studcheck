-- Starts the game with one player and waits until its scripts have built the map. Used by check.luau and shoot.luau.
return function(wait)
	local function person(d)
		local m = d:FindFirstAncestorWhichIsA("Model")
		while m do if m:FindFirstChildOfClass("Humanoid") then return true end m = m:FindFirstAncestorWhichIsA("Model") end
		return false
	end
	local errors = {}
	game:GetService("LogService").MessageOut:Connect(function(text, kind)
		if kind == Enum.MessageType.MessageError and #errors < 200 then table.insert(errors, text) end
	end)
	headless.allowScriptErrors = true -- they are reported instead
	for _, d in game:GetDescendants() do if d:IsA("LocalScript") then d.Enabled = false end end
	headless.play(1, false)
	local born, count, still = {}, -1, 0 -- where each loose part was first seen, to tell which fall
	for _ = 1, wait * 4 do
		local all = workspace:GetDescendants()
		for _, d in all do if d:IsA("BasePart") and not born[d] and not d.Anchored and not person(d) then born[d] = d.Position end end
		still = if #all == count then still + 1 else 0
		count = #all
		if still >= 12 then break end -- nothing new for three seconds: the map is built
		task.wait(0.25)
	end
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then p.Character:Destroy() end end
	return errors, born, person
end
