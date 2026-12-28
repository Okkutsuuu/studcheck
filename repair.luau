-- For each finding: moves that may solve it. Nothing is moved here: studcheck.py tries them in other runs of the map, and only tells what worked there.
return function(found, behind, thingOf, touching, nearTo, order, box, print)
	local V3, up, http = Vector3.new, Vector3.yAxis, game:GetService("HttpService")
	local function n1(x) local s = string.format("%.1f", x) return if s == "-0.0" then "0.0" else s end
	local function load(t) -- the parts of a thing and of all that rests on it
		local parts, own, has, i = table.clone(t.parts), {}, { [t] = true }, 1
		for _, p in parts do own[p] = true has[thingOf[p]] = true end
		while parts[i] do
			for _, q in touching[parts[i]] do
				local o = thingOf[q]
				if not has[o] and o.on and o.on == thingOf[parts[i]] then
					has[o] = true
					for _, p in o.parts do if not own[p] then own[p] = true table.insert(parts, p) end end
				end
			end
			i += 1
		end
		return parts, has
	end
	local function bounds(parts)
		local lo, hi = V3(1, 1, 1) * 1e9, V3(1, 1, 1) * -1e9
		for _, p in parts do local a, b = box(p) lo, hi = lo:Min(a), hi:Max(b) end
		return lo, hi
	end
	for _, f in found do
		local b = behind[f] or {} -- what falls is no thing of ours: it only needs an anchor
		local t, n = b.t, 0
		local function try(parts, by, say)
			if #parts > 300 or n >= 4 then return end -- of 129 repairs that worked, 127 were among the first four ideas
			n += 1
			local L = {} for i, p in parts do L[i] = order[p] end
			local lo, hi = bounds(parts)
			print("@@Y " .. http:JSONEncode({ key = f.key, say = say, parts = L, by = if by then { by:GetComponents() } else nil, lo = { lo.X, lo.Y, lo.Z }, hi = { hi.X, hi.Y, hi.Z } }))
		end
		local function push(parts, d, who) -- a move, told in the words of the report
			if d.Magnitude < 0.03 then return end
			local say = if math.abs(d.X) + math.abs(d.Z) < 0.05 then `{if d.Y > 0 then "raise" else "lower"} {who} by {n1(math.abs(d.Y))}` else `move {who} by ({n1(d.X)}, {n1(d.Y)}, {n1(d.Z)})`
			try(parts, CFrame.new(d), say)
		end
		local function turn(parts, mid)
			for _, a in { 180, 90, -90 } do try(parts, CFrame.new(mid) * CFrame.Angles(0, math.rad(a), 0) * CFrame.new(-mid), `turn it by {a} degrees`) end
		end
		local function air(alo, ahi, lo, hi) -- the way over to the other box
			return (lo - ahi):Max(V3()) - (alo - hi):Max(V3())
		end
		if t and f.drop then -- down, up, or back to what it slipped off: most mistakes are small, so the shortest way comes first
			local L = b.comp or load(t)
			local own, lo, hi = {}, bounds(L)
			for _, p in L do own[p] = true end
			local ways = { -up * f.drop }
			if f.kind ~= "SUNK" then
				local near = workspace:GetPartBoundsInBox(CFrame.new((lo + hi) / 2), hi - lo + V3(8, 1, 8))
				table.sort(near, function(p, q) return (order[p] or 0) < (order[q] or 0) end)
				for _, q in near do if order[q] and not own[q] then
					local qlo, qhi = box(q)
					local d = air(lo, hi, qlo, qhi)
					if d.Magnitude > 0.02 then table.insert(ways, d * (1 + 0.02 / d.Magnitude)) end
					if math.abs(qhi.Y - lo.Y) < 0.6 then
						local function over(k) local h = (hi[k] - lo[k]) / 2 return if h * 2 <= qhi[k] - qlo[k] then math.clamp(lo[k] + h, qlo[k] + h, qhi[k] - h) - lo[k] - h else (qlo[k] + qhi[k]) / 2 - lo[k] - h end
						table.insert(ways, V3(over("X"), qhi.Y - lo.Y, over("Z")))
					end
				end end
			end
			local rank = {} for i, d in ways do rank[d] = d.Magnitude * 1000 + i end
			table.sort(ways, function(d, e) return rank[d] < rank[e] end)
			local last
			for _, d in ways do if not last or (d - last).Magnitude > 0.1 then push(L, d, "it") last = d end end
		elseif b.shift then push(b.comp or load(t), b.shift, b.who or "it")
		elseif b.goal then -- the plan says where it belongs
			local g, y, L = b.goal, b.goal.y, load(t)
			local function into(k) -- the shortest way that brings it over, or in
				local h = t.size[k] / 2
				return if t.size[k] <= y.size[k] then math.clamp(t.mid[k], y.lo[k] + h, y.hi[k] - h) - t.mid[k] else y.mid[k] - t.mid[k]
			end
			local mid, way = y.mid - t.mid, air(t.lo, t.hi, y.lo, y.hi)
			if g.word == "on" then
				push(L, V3(into("X"), y.hi.Y - t.lo.Y, into("Z")), "it") push(L, V3(mid.X, y.hi.Y - t.lo.Y, mid.Z), "it")
			elseif g.word == "above" then
				local rise = math.max(0, y.hi.Y - t.lo.Y)
				push(L, V3(mid.X, 0, mid.Z), "it") push(L, V3(mid.X, rise, mid.Z), "it")
			elseif g.word == "in" then
				push(L, V3(into("X"), way.Y, into("Z")), "it") push(L, V3(mid.X, way.Y, mid.Z), "it") push(L, V3(into("X"), into("Y"), into("Z")), "it")
			elseif g.word == "against" then
				push(L, V3(way.X, 0, way.Z), "it") push(L, way, "it")
			elseif g.word == "near" then
				push(L, way * (1 - g.within / way.Magnitude * 0.95), "it") push(L, V3(way.X, 0, way.Z), "it")
			elseif g.word == "faces" then turn(L, t.mid) end
		elseif t and f.kind == "DOUBLE" then try(t.parts, nil, "take one of the two away")
		elseif t and f.kind == "TURNED" then
			local parts = if b.part then { b.part } else load(t)
			local mid = if b.part then b.part.Position else t.mid
			turn(parts, mid)
		elseif f.kind == "OVERHANG" and t and t.on and not b.part then -- back onto what it stands on
			local o, h = t.on, t.size / 2
			local function back(k) return if o.size[k] > t.size[k] then math.clamp(t.mid[k], o.lo[k] + h[k], o.hi[k] - h[k]) - t.mid[k] else o.mid[k] - t.mid[k] end
			push(load(t), V3(back("X"), 0, back("Z")), "it")
		elseif b.comp then -- loose from the rest of its thing: back to the part of it that is nearest
			local own, best = {}, nil
			for _, p in b.comp do own[p] = true end
			for _, p in b.comp do for _, q in t.parts do if not own[q] then
				local alo, ahi = box(p) local lo, hi = box(q) local d = air(alo, ahi, lo, hi)
				if not best or d.Magnitude < best.Magnitude then best = d end
			end end end
			if best then push(b.comp, best * (1 + 0.02 / math.max(0.02, best.Magnitude)), "the loose part") end
		elseif t and b.other then -- two things in each other: the shortest way out for either
			local o, hit, ours = b.other, {}, {}
			for _, p in t.parts do for _, q in nearTo[p] do if thingOf[q] == o then hit[q] = true ours[p] = true end end end
			local function list(s) local L = {} for p in s do table.insert(L, p) end return L end
			local alo, ahi = bounds(list(ours)) local blo, bhi = bounds(list(hit))
			local mine, on = load(t) local theirs, off = load(o)
			local ways = {}
			local function way(parts, who, far, d) if far > 0.02 and far <= 8 then table.insert(ways, { parts, d * (far + 0.02), who, far }) end end
			for _, k in { "X", "Z" } do
				local d = if k == "X" then V3(1, 0, 0) else V3(0, 0, 1)
				if not on[o] then way(mine, "it", bhi[k] - alo[k], d) way(mine, "it", ahi[k] - blo[k], -d) end
				if not off[t] and math.max(o.size.X, o.size.Z) < 40 then way(theirs, o.name, ahi[k] - blo[k], d) way(theirs, o.name, bhi[k] - alo[k], -d) end
			end
			if not on[o] then way(mine, "it", bhi.Y - alo.Y, up) end
			table.sort(ways, function(x, y) return if x[4] ~= y[4] then x[4] < y[4] else tostring(x[2]) .. x[3] < tostring(y[2]) .. y[3] end)
			if b.out and not on[o] then push(mine, b.out * (1 + 0.02 / b.out.Magnitude), "it") end
			for _, w in ways do push(w[1], w[2], w[3]) end
		end
	end
end
