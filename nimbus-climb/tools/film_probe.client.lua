-- film_probe.client.lua: evidence/melee1/engine/studio_probe.client.lua with two times added to each line (t = the bite's
-- frame, hit = when the client was told of the hit: AttackFx.Dash is called then), so tools/film_compare.py can check the
-- run time too, and the paws told to 0.01 stud (the plan allows 0.2). tools/film_melee.py --probe runs this very file in the mock: its lines must equal the film's own.
-- STUDIO PROOF for the melee attack (throwaway copy ONLY: put it in StarterPlayer.StarterPlayerScripts as a LocalScript,
-- press Play, start a raid with a melee stage-2 pet). It changes nothing: it reads the drawn pets after BattleController's
-- frame and prints one line per bite. Keys: P = a red pole from each fighting pet's paws to the floor.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer
local function find(root, name)
	local x = root:FindFirstChild(name, true)
	while not x do
		task.wait(0.5)
		x = root:FindFirstChild(name, true)
	end
	return x
end
local BC = require(find(lp:WaitForChild("PlayerScripts"), "BattleController"))
local AF = require(find(lp.PlayerScripts, "AttackFx"))
-- (reads only: the call goes through unchanged)
local told, realDash = {}, AF.Dash
AF.Dash = function(unit, ...)
	told[unit] = os.clock()
	return realDash(unit, ...)
end
local poles, polesOn, last, frames, t0 = {}, false, {}, 0, os.clock()
UIS.InputBegan:Connect(function(i, gp)
	if not gp and i.KeyCode == Enum.KeyCode.P then
		polesOn = not polesOn
	end
end)
-- the half-length of `part` along `ax` and its centre from `from`
local function span(part, from, ax)
	local c, s = part.CFrame, part.Size
	local h = 0.5 * (math.abs(ax:Dot(c.RightVector)) * s.X + math.abs(ax:Dot(c.UpVector)) * s.Y + math.abs(ax:Dot(c.LookVector)) * s.Z)
	return (c.Position - from):Dot(ax), h
end
local function bodyParts(m)
	local out = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("PB_G") == nil and d.Name ~= "ShieldCube" then
			out[#out + 1] = d
		end
	end
	return out
end
local function measure(me, foe, origin)
	local pv = me:GetPivot()
	-- (the axis runs from the REST spot, so a pet that ran through its target still reads as past it)
	local d = foe:GetPivot().Position - (origin or pv.Position)
	local dir = Vector3.new(d.X, 0, d.Z).Unit
	local lat, up = Vector3.new(-dir.Z, 0, dir.X), Vector3.new(0, 1, 0)
	local best, y, low = -math.huge, 0, math.huge
	for _, p in ipairs(bodyParts(me)) do
		local c, h = span(p, pv.Position, dir)
		local cy, hy = span(p, pv.Position, up)
		low = math.min(low, pv.Position.Y + cy - hy)
		if c + h > best then
			best, y = c + h, cy
		end
	end
	local near = math.huge
	for _, p in ipairs(bodyParts(foe)) do
		local cl, hl = span(p, pv.Position, lat)
		local cy, hy = span(p, pv.Position, up)
		if math.abs(cl) - hl <= 1 and math.abs(cy - y) - hy <= 1 then
			local c, h = span(p, pv.Position, dir)
			near = math.min(near, c - h)
		end
	end
	local through = (foe:GetPivot().Position - pv.Position):Dot(dir) < 0
	return near - best, low, through
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
RunService.RenderStepped:Connect(function()
	frames = frames + 1
	local fps = frames / math.max(0.001, os.clock() - t0)
	if os.clock() - t0 > 2 then
		frames, t0 = 0, os.clock()
	end
	local folder = workspace:FindFirstChild("ClientBattle")
	if not folder then
		return
	end
	for _, m in ipairs(folder:GetDescendants()) do
		local id = m:IsA("Model") and string.match(m.Name, "^Unit_(%d+)$")
		local u = id and BC.GetUnit(tonumber(id))
		if u and u.Model == m then
			rp.FilterDescendantsInstances = { folder, lp.Character }
			local hit = workspace:Raycast(m:GetPivot().Position, Vector3.new(0, -40, 0), rp)
			local feet = AF.FeetOf(m)
			local s = m:GetAttribute("PB_Scale") or 1
			local paws = m:GetPivot().Position.Y - ((feet and feet.Down or 0) * s)
			local pole = poles[id]
			if polesOn and hit and not pole then
				pole = Instance.new("Part")
				pole.Anchored, pole.CanCollide, pole.CanQuery, pole.CanTouch = true, false, false, false
				pole.Material, pole.Color = Enum.Material.Neon, Color3.new(1, 0, 0)
				pole.Parent = workspace
				poles[id] = pole
			end
			if pole then
				local h = hit and math.max(0.05, paws - hit.Position.Y) or 0.05
				pole.Transparency = polesOn and 0 or 1
				pole.Size = Vector3.new(0.3, h, 0.3)
				pole.CFrame = CFrame.new(m:GetPivot().Position.X, paws - h / 2, m:GetPivot().Position.Z)
			end
			-- the bite lands at p 5/7 of DashIn / DashBite
			local biting = (u.Pose == "DashIn" or u.Pose == "DashBite") and (u.PoseP or 0) >= 5 / 7 - 1e-3
			if biting and last[id] ~= u.Pose then
				local foe, bd = nil, math.huge
				for _, o in ipairs(folder:GetDescendants()) do
					local oid = o:IsA("Model") and string.match(o.Name, "^Unit_(%d+)$")
					local ou = oid and BC.GetUnit(tonumber(oid))
					local pp = o:IsA("Model") and o.PrimaryPart
					if (ou and ou.Side ~= u.Side and ou.Model == o or string.match(o.Name, "^Boss_") and u.Side == 1) and pp then
						local d = (pp.Position - m:GetPivot().Position).Magnitude
						if d < bd then
							foe, bd = o, d
						end
					end
				end
				if foe then
					local _, rec = AF.DashState(tonumber(id))
					local gap, _, through = measure(m, foe, rec and rec.Origin)
					print(string.format("[melee] unit %s %s: mouth %+.1f studs from the enemy (minus = inside it), run %.1f studs, paws %.2f over the floor, %.0f fps, mesh=%s%s | t=%.3f hit=%.3f",
						id, u.Pose, gap, (rec and rec.Reach or 0) * s, hit and (paws - hit.Position.Y) or -1, fps, tostring(m:GetAttribute("ML_Mesh")), through and "  RAN RIGHT THROUGH IT" or "", os.clock(), told[tonumber(id)] or -1))
				end
			end
			last[id] = biting and u.Pose or nil
		end
	end
end)
