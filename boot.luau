-- Starts the game with one player and waits until its scripts have built the map. Used by check.luau and shoot.luau.
-- With `made` (a table) it also keeps which lines of which scripts made each part.
return function(wait, made)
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
	if made then -- the scripts call these two instead, only in this copy; every line keeps its number
		local names = {}
		local function lines() -- who asked for it: the line itself first, then who called that
			local L = {}
			for l = 3, 12 do
				local s, n = debug.info(l, "sl")
				if not s or not names[s] then break end
				table.insert(L, `{names[s]}:{n}`)
			end
			return L
		end
		function _G.__studnew(...) local i = Instance.new(...) made[i] = lines() return i end
		function _G.__studcopy(from, ...)
			local i = from:Clone(...)
			if typeof(i) == "Instance" then local L = lines() made[i] = L for _, d in i:GetDescendants() do made[d] = L end end
			return i
		end
		for _, d in game:GetDescendants() do if d:IsA("LuaSourceContainer") then
			local s = string.gsub(d.Source, "%f[%w_]Instance%.new%f[^%w_]", "_G.__studnew")
			s = string.gsub(s, "([^%w_%.:%)%]\"'])([%a_][%w_%.]*):Clone%(%)", "%1_G.__studcopy(%2)")
			names[d:GetFullName()] = d.Name
			d.Source = "if false then getfenv() end " .. s -- the name getfenv keeps the compiler from melting functions together, which would hide who called
		end end
	end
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
