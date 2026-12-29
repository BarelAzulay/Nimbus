-- smoke_hc_petwall.lua (hc-petwall): my followers, evolved and the biggest ones, NEAR A WALL WHILE THEY MOVE (hc_r12_pets and hc_p1_walls
-- look at them once they rest). Measured on every drawn part (its middle and four corners), every second frame of 30 a second:
--   hc_pw_house   (client) homes 3 and 12, finished: through the gate, to the house's door, along its front; at each end I turn about and to
--                 both sides. A pet is over 25 % in a wall for at most 0.15 s of a walk or a turn, and rests clear
--   hc_pw_wall    (client) one long wall, my back, side and face to it at several distances, the camera behind me: the same, and no pet
--                 jumps, comes near my body, or falls behind
--   hc_pw_open    (client) the same walks and turns far from any wall: every pet's way is the plain slot's (PetSpace.Turn answers 0), the
--                 rays stay as few as before
-- (Before the fix 59 of these 170 walks and turns were over it, by up to 1.33 s. On random walks about the house, not part of this file,
-- about 1 turn in 100 still is, before the fix 1 in 5: a pet squeezed between others and a corner, a place just beside a tower)
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"
local fmt = string.format
if CONTEXT ~= "client" then
	return {}
end

local S = {}
local KC = _G.KC
local me = game:GetService("Players").LocalPlayer
local FPS = 30
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt
local FLAT = Vector3.new(1, 0, 1)
local LONGEST = 0.15 -- s a pet may be over 25 % in a wall, in one walk or one turn

local function mod(top, rest)
	local ok, m = pcall(require, Mock.GetPath(ROOTS[top] .. "/" .. rest))
	return ok and type(m) == "table" and m or nil
end
local PCt, Space = mod("client", "Controllers/PetController"), mod("client", "PetSpace")

local LEVEL = { [0] = 12, 40, 80 }
local TEAMS = {
	{ "evolved", { { "maple_fox", 1 }, { "twilight_dragon", 1 }, { "ember_phoenix", 1 } } },
	{ "biggest", { { "twilight_dragon", 2 }, { "eclipse_dragon", 2 }, { "stormfang", 2 } } },
}
-- (seeded: the pets sway and look about by chance, and a scenario before this one must not change what is measured)
local function equip(list, at)
	math.randomseed(1)
	local owned, gr, lv, ids, infos = {}, {}, {}, {}, {}
	for i, p in ipairs(list) do
		owned[p[1]], gr[p[1]], lv[p[1]] = 1, { Evo = p[2] }, { Level = LEVEL[p[2]], Xp = 0 }
		ids[i], infos[i] = p[1], LEVEL[p[2]] .. ":" .. p[2]
	end
	KC.toClient("ProfileSync", { Tokens = 600, Pets = owned, Equipped = {}, Items = {}, Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
		SpotIndex = 1, Perks = {}, Discovered = owned, IndexClaimed = {}, Tutorial = { Step = 99, Done = true, Gifted = true }, PetLevels = lv, PetGrowth = gr })
	me:SetAttribute("EquippedPets", "")
	KC.advance(0.2)
	Mock.Teleport(me, at)
	me:SetAttribute("EquippedInfo", table.concat(infos, ","))
	me:SetAttribute("EquippedPets", table.concat(ids, ","))
	KC.advance(3)
	T.eq(#PCt.GetFollowerInfo(me), 3, "petwall: (setup) three pets follow")
end

-- everything solid under `root`, in a grid of 16 studs
local function gridOf(root)
	local grid = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			local r = d.Size.Magnitude / 2
			local p, up, rt, lk = d.Position, d.CFrame.UpVector, d.CFrame.RightVector, d.CFrame.LookVector
			local e = { d, p.X, p.Y, p.Z, r * r, p.Y + (abs(up.Y) * d.Size.Y + abs(rt.Y) * d.Size.X + abs(lk.Y) * d.Size.Z) / 2 }
			for gx = floor((p.X - r) / 16), floor((p.X + r) / 16) do
				for gz = floor((p.Z - r) / 16), floor((p.Z + r) / 16) do
					local k = gx * 4096 + gz
					grid[k] = grid[k] or {}
					table.insert(grid[k], e)
				end
			end
		end
	end
	return grid
end
local grid, feetY, pos = {}, 0, nil
-- how deep the point lies in something solid that stands over my feet (floors and low steps do not count)
local function inside(p)
	local best, what = 0, nil
	for _, e in ipairs(grid[floor(p.X / 16) * 4096 + floor(p.Z / 16)] or {}) do
		local dx, dy, dz = p.X - e[2], p.Y - e[3], p.Z - e[4]
		if e[6] > feetY + 1.2 and dx * dx + dy * dy + dz * dz < e[5] then
			local d = e[1]
			local q = d.CFrame:PointToObjectSpace(p)
			local deep = min(d.Size.X / 2 - abs(q.X), d.Size.Y / 2 - abs(q.Y), d.Size.Z / 2 - abs(q.Z))
			if deep > best then
				best, what = deep, d
			end
		end
	end
	return best, what
end
local CORNERS = { { 0, 0, 0 }, { 0.45, 0.45, 0.45 }, { -0.45, -0.45, 0.45 }, { -0.45, 0.45, -0.45 }, { 0.45, -0.45, -0.45 } }
-- a pet: the share of its points in a wall, the deepest of them, that wall, and how near one comes to my middle (on the floor plane)
local function look(m)
	local n, bad, deepest, what, near = 0, 0, 0, nil, 1e9
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			for _, c in ipairs(CORNERS) do
				n = n + 1
				local p = d.CFrame:PointToWorldSpace(Vector3.new(c[1] * d.Size.X, c[2] * d.Size.Y, c[3] * d.Size.Z))
				near = min(near, sqrt((p.X - pos.X) ^ 2 + (p.Z - pos.Z) ^ 2))
				local deep, w = inside(p)
				if deep > 0.2 then
					bad = bad + 1
					if deep > deepest then
						deepest, what = deep, w
					end
				end
			end
		end
	end
	return bad / max(n, 1), deepest, what, near
end

local function root()
	return me.Character:FindFirstChild("HumanoidRootPart")
end
local follow = nil -- the camera behind the way I last walked (nil: left where it is)
local was = {} -- [pet] = where it stood the frame before
local function newTally()
	return { most = 0, deep = 0, bad = 0, what = nil, near = 1e9, far = 0, speed = 0, brush = 0, rays = Space.Rays, frames = 0 }
end
local function place(at, dir, tally)
	local step = pos and (at - pos) * FLAT or Vector3.new()
	pos, feetY = at, at.Y - 3
	root().CFrame = CFrame.lookAt(at, at + dir)
	if follow then
		workspace.CurrentCamera.CFrame = CFrame.lookAt(at - follow * 12 + Vector3.new(0, 6, 0), at + Vector3.new(0, 1.5, 0))
	end
	Mock.Step(1 / FPS)
	local infos = PCt.GetFollowerInfo(me)
	if tally then
		tally.frames = tally.frames + 1
	end
	local any = false
	for i, p in ipairs(infos) do
		local q = p.Model:GetPivot().Position
		local o = was[i]
		-- (its own way beside mine: a pet that walks along with me stands still)
		local v = o and ((q - o.q) * FLAT - step) * FPS or Vector3.new()
		if tally then
			tally.speed = max(tally.speed, v.Magnitude)
			tally.far = max(tally.far, ((q - at) * FLAT).Magnitude)
			if tally.frames % 2 == 0 then
				local share, deep, what, near = look(p.Model)
				if share > tally.most then
					tally.most, tally.what = share, what
				end
				tally.deep, tally.near, any = max(tally.deep, deep), min(tally.near, near), any or share > 0.25
			end
		end
		was[i] = { q = q }
	end
	-- (two pets brush past each other: nearer than 0.7 of what both are wide)
	for i = 1, tally and #infos or 0 do
		for j = i + 1, #infos do
			if ((was[i].q - was[j].q) * FLAT).Magnitude < 0.7 * (infos[i].Width + infos[j].Width) / 2 then
				tally.brush = tally.brush + 1 / FPS
			end
		end
	end
	if any then
		tally.bad = tally.bad + 2 / FPS
	end
end
local function ground(at)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { me.Character, workspace:FindFirstChild("ClientPets") }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	return Vector3.new(at.X, (hit and hit.Position.Y or at.Y - 3) + 3, at.Z)
end
local function report(name, t, rest)
	local where = t.what and t.what:GetFullName():gsub("^Workspace%.NimbusLobby%.Spots%.", "") or "-"
	T.info(fmt("*petwall, %s: %.2f s over 25 %% in a wall (most %.0f %%, %.2f studs deep, %s)%s; %.1f studs from my middle, at most %.1f away, %.0f studs/s past me, %.0f rays/s, there after %.1f s, two brush for %.2f s",
		name, t.bad, t.most * 100, t.deep, where, rest and fmt(", at rest %.0f %%", rest * 100) or "", t.near, t.far, t.speed, (Space.Rays - t.rays) / t.frames * FPS, t.settled or 0, t.brush))
	T.check(t.bad <= LONGEST + 1e-6, "petwall, " .. name .. ": no pet goes through a wall", fmt("%.2f s over 25 %%, most %.0f %% in %s", t.bad, t.most * 100, where))
end
local TURNS = { { "standing", 0 }, { "turning about", math.pi }, { "turning to a side", math.pi / 2 }, { "to the other side", -math.pi / 2 } }
-- walks `points`, then stands at the last one and turns there
local function walk(name, points, speed, turns)
	was, pos = {}, nil
	local dir = ((points[2] - points[1]) * FLAT).Unit
	follow = follow and dir
	for _ = 1, FPS do
		place(ground(points[1]), dir)
	end
	local worst = newTally()
	local t = newTally()
	for i = 2, #points do
		while true do
			local flat = (points[i] - pos) * FLAT
			if flat.Magnitude < 0.7 then
				break
			end
			dir = flat.Unit
			follow = follow and dir
			place(ground(pos + dir * min(speed / FPS, flat.Magnitude)), dir, t)
		end
	end
	local all = { t }
	report(name .. ", walking", t)
	for _, turn in ipairs(turns or TURNS) do
		t = newTally()
		local face = CFrame.Angles(0, turn[2], 0) * dir
		local ways = {}
		for f = 1, 3.5 * FPS do
			place(pos, face, t)
			ways[f] = {}
			for i, q in ipairs(was) do
				ways[f][i] = q.q
			end
		end
		-- (how long until every pet is within 3 studs of where it ends up)
		t.settled = 0
		for f = 1, #ways do
			for i, q in ipairs(ways[f]) do
				if ((q - ways[#ways][i]) * FLAT).Magnitude > 3 then
					t.settled = f / FPS
				end
			end
		end
		local rest, what = 0, nil
		for _, p in ipairs(PCt.GetFollowerInfo(me)) do
			local share, _, w = look(p.Model)
			if share > rest then
				rest, what = share, w
			end
		end
		report(name .. ", " .. turn[1], t, rest)
		T.check(rest <= 0.1, "petwall, " .. name .. ", " .. turn[1] .. ": at rest no pet stands in a wall", fmt("%.0f %% in %s", rest * 100, what and what:GetFullName() or "?"))
		all[#all + 1] = t
	end
	for _, q in ipairs(all) do
		worst.near, worst.far, worst.speed, worst.brush = min(worst.near, q.near), max(worst.far, q.far), max(worst.speed, q.speed), max(worst.brush, q.brush)
	end
	return worst
end
local function clearUp(before)
	me:SetAttribute("EquippedPets", "")
	KC.advance(0.5)
	for _, c in ipairs(workspace:GetChildren()) do
		if not before[c] and not c:IsA("Camera") and not c:IsA("Terrain") and c.Name ~= "ClientPets" and c.Name ~= "ClientFx" then
			c:Destroy()
		end
	end
end
local function children()
	local out = {}
	for _, c in ipairs(workspace:GetChildren()) do
		out[c] = true
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- the real house
----------------------------------------------------------------------------------------------------
local HOMES = { 3, 12 }
S.hc_pw_house = guarded("hc_pw_house", function()
	local aside = workspace:FindFirstChild("NimbusLobby")
	if aside then
		aside.Parent = nil
	end
	local before, info = children(), nil
	local context = Mock.Context
	Mock.Context = "server"
	local ok, err = pcall(function()
		info = mod("server", "Services/LobbyBuilder").Build()
		local HB, TC = mod("server", "Services/HomeBuilder"), mod("shared", "TycoonCatalog")
		for _, i in ipairs(HOMES) do
			local home = { Stations = {}, Prestige = 0 }
			for _, def in ipairs(TC.Stations) do
				home.Stations[def.Id] = def.MaxLevel
			end
			HB.PreparePlot(info.Spots[i])
			HB.SetOwner(info.Spots[i], me)
			HB.BuildHome(info.Spots[i], home)
		end
	end)
	Mock.Context = context
	KC.advance(0.5)
	T.check(ok, "petwall: (setup) the lobby and two homes build", tostring(err))
	if ok then
		-- (what is far from both homes goes: no look reaches it, and every one of the mock's rays walks through all parts)
		for _, d in ipairs(info.Folder:GetDescendants()) do
			if d:IsA("BasePart") then
				local near = 1e9
				for _, i in ipairs(HOMES) do
					near = min(near, ((d.Position - info.Spots[i].PlotCFrame.Position) * FLAT).Magnitude - d.Size.Magnitude / 2)
				end
				if near > 75 then
					d:Destroy()
				end
			end
		end
		grid = gridOf(info.Folder)
		for _, team in ipairs(TEAMS) do
			equip(team[2], (info.Spots[HOMES[1]].PlotCFrame * CFrame.new(0, 3, -28)).Position)
			for _, i in ipairs(HOMES) do
				local s = info.Spots[i]
				local function at(x, z)
					return (s.PlotCFrame * CFrame.new(x, 3, z)).Position
				end
				local function gate(x, z)
					return (s.GateCFrame * CFrame.new(x, 3, z)).Position
				end
				walk(fmt("home %d, %s, in at the gate", i, team[1]), { gate(10, -9), gate(0, -5), at(1, -30) }, 20)
				walk(fmt("home %d, %s, to the door", i, team[1]), { at(0, -28), at(9, -19), at(9, 12), at(0, 13) }, 20)
				walk(fmt("home %d, %s, along the front", i, team[1]), { at(-14, 12), at(14, 12) }, 20)
				walk(fmt("home %d, %s, back along the front", i, team[1]), { at(14, 12), at(-14, 12) }, 20)
			end
		end
	end
	clearUp(before)
	if aside then
		aside.Parent = workspace
	end
	KC.flushErrors("hc_pw_house")
end)

----------------------------------------------------------------------------------------------------
-- one long wall
----------------------------------------------------------------------------------------------------
S.hc_pw_wall = guarded("hc_pw_wall", function()
	local before = children()
	local mid = Vector3.new(700, 60, 700)
	local folder = Instance.new("Folder")
	folder.Name = "PetWallTest"
	folder.Parent = workspace
	local function solid(at, size)
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.CFrame = true, size, CFrame.new(at)
		p.Parent = folder
	end
	solid(mid + Vector3.new(0, -4, 0), Vector3.new(200, 2, 200))
	solid(mid + Vector3.new(0, 16, 7), Vector3.new(120, 40, 14)) -- (its face: mid.Z)
	grid = gridOf(folder)
	local home = workspace.CurrentCamera.CFrame
	for _, team in ipairs(TEAMS) do
		equip(team[2], mid + Vector3.new(0, 0, -40))
		for _, off in ipairs({ 2, 5, 9 }) do
			for _, way in ipairs({ { "up to it", { 0, -40 }, { 0, -off } }, { "along it", { -30, -off }, { 10, -off } }, { "slanting along it", { -30, -off - 12 }, { 6, -off } } }) do
				follow = Vector3.new(0, 0, 1)
				local w = walk(fmt("%s, %d studs from a wall, %s", team[1], off, way[1]), { mid + Vector3.new(way[2][1], 0, way[2][2]), mid + Vector3.new(way[3][1], 0, way[3][2]) }, 24)
				T.check(w.near >= 2.5 and w.far <= 26 and w.speed <= 90 and w.brush <= 0.6, fmt("petwall, %s, %d studs from a wall, %s: no pet comes to my body, stays behind, jumps or stands in another", team[1], off, way[1]),
					fmt("%.1f studs from my middle, at most %.1f away, %.0f studs/s past me, two brush for %.2f s", w.near, w.far, w.speed, w.brush))
			end
		end
	end
	follow = nil
	workspace.CurrentCamera.CFrame = home
	clearUp(before)
	KC.flushErrors("hc_pw_wall")
end)

----------------------------------------------------------------------------------------------------
-- far from any wall
----------------------------------------------------------------------------------------------------
S.hc_pw_open = guarded("hc_pw_open", function()
	grid = {}
	local mid = Vector3.new(700, 160, 700)
	local real, turned, most = Space.Round, 0, 0
	Space.Round = function(...)
		local turn = real(...)
		turned = max(turned, abs(turn))
		return turn
	end
	for _, team in ipairs(TEAMS) do
		equip(team[2], mid)
		was, pos = {}, nil
		local from, frames = Space.Rays, 0
		local function go(at, dir)
			place(at, dir)
			frames = frames + 1
		end
		local at = mid
		for k, a in ipairs({ 0, math.pi, math.pi / 2, -math.pi / 2, 0.8, 3.9 }) do
			local dir = Vector3.new(math.sin(a), 0, math.cos(a))
			for _ = 1, 2 * FPS do
				at = k % 2 == 0 and at or at + dir * (24 / FPS)
				go(at, dir)
			end
		end
		local walked = (Space.Rays - from) / frames * FPS
		from, frames = Space.Rays, 0
		for _ = 1, 2 * FPS do
			go(at, Vector3.new(0, 0, 1))
		end
		local stood = (Space.Rays - from) / frames * FPS
		T.info(fmt("*petwall, open, %s: %.1f rays/s while I walk and turn, %.1f/s while I stand", team[1], walked, stood))
		most = max(most, walked)
	end
	Space.Round = real
	T.eq(turned, 0, "petwall, open: far from walls no pet's place is turned")
	T.check(most <= 60, "petwall, open: walking and turning about sends few rays", fmt("%.1f a second", most))
	me:SetAttribute("EquippedPets", "")
	KC.advance(0.5)
	KC.flushErrors("hc_pw_open")
end)

return S
