-- smoke_hc_pets1.lua: held-calls lane hc-pets1 (the owner's words 68 and 69; .superpowers/held-calls/WAVE_hc-pets1.md).
-- Client world, the real PetController / BattleController; the gap is measured here by itself: from every corner of every
-- drawn part of a pet to the player's body (a box 4 wide with the arms, 1.2 deep).
--   hc_p1_wait_gap      raid, duel, ring and dungeon: the two waiting pets keep a clear gap (small, evolved, biggest pets) while
--                       the player stands, runs, turns, backs up and is teleported; not inside each other; no jumps
--   hc_p1_fighter_gap   the fighter waiting at the player's side (no enemy) keeps it too, and another player's fighter beside
--                       that player; a fighting one the player stands on is at most FightShift off its real spot
--   hc_p1_wing_tips     the waiting fighter and the two helpers keep out of each other over every beat of their wings, also after a run
--                       sideways (the real distance between their parts)
--   hc_p1_down_stays    a pet that is knocked out lies where it fell: dungeon, duel, raid; me on it, beside it, walking away; fighting
--                       or not; my last one or one that is replaced; another player's; up again and in the next room: at its place
--   hc_p1_won_stays     a won room, raid or duel: until its floor goes my pets stay beside me, no jump
--   hc_p1_follow_gap    the followers (own and another player's) through the same moves; one sitting, one downed owner
--   hc_p1_walls         a player with the back / side to a wall and in a corner: no pet inside the wall, gap kept; back again
--   hc_p1_run_size      the Dungeon: every pet of a player drawn small (walking and fighting, my friend's too), enemies, the
--                       sim's numbers and other modes unchanged; card, shield and wings fit the smaller body
--   hc_p1_next_round    the next Champion Ring round / dungeon room (the models are carried over): the same gap as in the first
--   hc_p1_camera        the camera keeps its own direction while the player faces and runs any way (Roblox's camera does not turn
--                       with the character): no pet between it and the player; whips and small looks of the camera
--   hc_p1_door          the game's real corridors and closed doors (DungeonBuilder, straight and with a bend): walking in, standing at the
--                       door, in the middle, the camera all round, walking out: nothing of the player hidden, a small share of the screen, not in walls, bounded rays; every pet is seen in every frame, also while the
--                       camera turns, sways and drifts and the player steps about; full size again in the hall
--   hc_p1_door_back     out of a bend into the hall from five moments: all three at full size within 2 s
--   hc_p1_hall_rest     standing in the hall, a wall beside the outer pet's place: it does not run from one place to the next
--   hc_p1_bend          the first corner of a corridor's bend: walked in or back and stopped there, looking to the hall, the camera all
--                       round, leaning on a wall: as at the door, and the pets rest where they stand
--   hc_p1_bend_side     that corner reached any other way (waited near the mouth, along the hall's wall, teleported): a tight place, too
--   hc_p1_door_party    a party of four at the door: standing, the others stepping about, my camera going round
--   hc_p1_end_once      the end of a raid or duel (won, lost, left early; I stand, run off, go home, fight again; my rival's pets, a duel I watch):
--                       one team of each player on the screen in every frame, the followers start where the fight's pets stood
--   hc_p1_run_leave     the size goes back without a jump on leaving, after a death, a quit, a restart, for a friend who leaves
--   hc_p1_cost          no instances and few rays per second
-- Plain Lua 5.1 syntax only; deterministic (fixed teams and seeds, the mock clock).

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local S = {}
if game:GetService("RunService"):IsServer() then
	return S
end
local KC = _G.KC
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local fmt, max, min, abs, sqrt = string.format, math.max, math.min, math.abs, math.sqrt
local FPS = 30

local function mod(top, rest)
	local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
	local ok, r = pcall(require, inst)
	return ok and type(r) == "table" and r or nil
end
local Config = mod("shared", "Config")
local SMALL = { { "maple_fox", 0 }, { "puddle_frog", 0 }, { "sleepy_owl", 0 } }
local MID = { { "maple_fox", 1 }, { "twilight_dragon", 1 }, { "ember_phoenix", 1 } }
local BIG = { { "twilight_dragon", 2 }, { "sunbeam_bear", 2 }, { "candy_unicorn", 2 } }
local LEVEL = { [0] = 12, 40, 80 }

----------------------------------------------------------------------------------------------------
-- measuring
----------------------------------------------------------------------------------------------------
local function corners(m)
	local out = {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.98 and p.Name ~= "ShieldCube" and p.Name ~= "Crystal" then
			local c, h = p.CFrame, p.Size / 2
			for sx = -1, 1, 2 do
				for sy = -1, 1, 2 do
					for sz = -1, 1, 2 do
						out[#out + 1] = c * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
					end
				end
			end
		end
	end
	return out
end
local function gapOf(pts, cf)
	local best = 1e9
	for _, q in ipairs(pts) do
		local l = cf:PointToObjectSpace(q)
		local dx, dz = max(abs(l.X) - 2, 0), max(abs(l.Z) - 0.6, 0)
		best = min(best, sqrt(dx * dx + dz * dz))
	end
	return best
end
-- the biggest extent of a model in its own frame
local function sizeOf(m)
	local inv = m:GetPivot():Inverse()
	local lo, hi = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }
	for _, q in ipairs(corners(m)) do
		local l = inv * q
		for i, v in ipairs({ l.X, l.Y, l.Z }) do
			lo[i], hi[i] = min(lo[i], v), max(hi[i], v)
		end
	end
	return max(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]), hi[2] - lo[2]
end
-- the drawn size x scale 1 (the invisible root is 1.1 tall at scale 1): no wing beat in it
local function scaleOf(m)
	return m.PrimaryPart.Size.Y / 1.1
end
-- the drawn longest side of catalog pet `id` at stage `evo` drawn as model m: a fresh one's box x the scales
local function longOf(id, evo, m)
	local PB, PCat = mod("shared", "PetBuilder"), mod("shared", "PetCatalog")
	local fresh = PB.Build(PCat.Get(id), { Detail = "Low", Evolved = evo > 0 and evo or nil })
	local s, k = fresh:GetExtentsSize(), scaleOf(m) / scaleOf(fresh)
	fresh:Destroy()
	return max(s.X, s.Y, s.Z) * k
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

----------------------------------------------------------------------------------------------------
-- a real fight sent the way BattleService sends it
----------------------------------------------------------------------------------------------------
local F = {}
F.__index = F
local function team(list)
	local out = {}
	for i, p in ipairs(list) do
		out[i] = { Key = p[1], PetId = p[1], Level = LEVEL[p[2]], Evo = p[2], Tier = "Normal", Slot = i }
	end
	return out
end
-- opts: Mode, Pets, Watch = another player's fight (his id), I only watch it, Zone CFrame, At (zone-local x, z), Friend = pets of player 77, NoEnemy, Fight = false (retreated)
local function fight(opts)
	local Sim, BC = mod("shared", "BattleSim"), mod("client", "Controllers/BattleController")
	local id = "p1_" .. opts.Mode .. tostring(math.random(1e6))
	local setup = { Mode = opts.Mode, Seed = 5, Id = id, TimeLimit = 300, Teams = { { Owner = opts.Watch or LocalPlayer.UserId, Side = 1, Pets = team(opts.Pets) } } }
	if opts.Mode == "Raid" then
		setup.Boss = "storm_titan"
	else
		setup.Zone = { X = 44, Z = 44 }
	end
	if opts.Friend then
		setup.Teams[2] = { Owner = 77, Side = 1, Pets = team(opts.Friend) }
	end
	if opts.Mode == "Duel" then
		setup.Teams[2] = { Owner = 78, Side = 2, Pets = team(SMALL) }
	elseif opts.Mode == "Ring" then
		setup.Teams[2] = { Owner = "npc", Side = 2, Npc = true, Auto = true, Name = "Champion", Pets = team({ SMALL[1] }) }
	end
	local sim, why = Sim.new(setup)
	if not T.check(sim ~= nil, "p1: a " .. opts.Mode .. " fight", tostring(why)) then
		return nil
	end
	if opts.Mode == "Dungeon" and not opts.NoEnemy then
		sim:SpawnEnemies({ { Key = "maple_fox", PetId = "maple_fox", Level = 14, Slot = 1, Wild = true } }, { Wave = 1, Anchor = { 0, 16 } })
	end
	for _, u in ipairs(sim.units) do
		u.maxHp = u.maxHp * 200
		u.hp = u.maxHp
		u.meterRate = 0
	end
	local self = setmetatable({ sim = sim, BC = BC, id = id, last = {}, acc = 0, cf = opts.CF or CFrame.new(0, 200, 0), eng = {}, yaw = math.pi }, F)
	self.pos = self.cf:PointToWorldSpace(Vector3.new((opts.At or { 0, -14 })[1], 3, (opts.At or { 0, -14 })[2]))
	self:put()
	local d = sim:Describe()
	d.BattleId, d.Side, d.Spectator, d.T = id, 1, false, sim:Time()
	d.Zone = { CFrame = self.cf, Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
	d.Names = { [tostring(LocalPlayer.UserId)] = "Me", ["77"] = "Buddy", ["78"] = "Rival" }
	if opts.Mode == "Dungeon" then
		d.Dungeon = { Floor = 3, Room = 1, Wave = 1, Waves = 3, Name = "Hall" }
	end
	if opts.Watch then
		d.Side, d.Spectator = 0, true
		KC.toClient("BattleState", "Start", d, id)
		return self
	end
	local tm = sim:TeamOf(LocalPlayer.UserId)
	d.Team = { Fighter = tm.Fighter, Bench = tm.Bench, Lives = tm.Lives, Speed = tm.Speed, Cooldowns = { Element = 0, Dash = 0, Swap = 0, Buff = {} } }
	LocalPlayer:SetAttribute("InBattle", opts.Mode == "Dungeon" and "D9" or id)
	if opts.Mode == "Dungeon" then
		LocalPlayer:SetAttribute("InFight", true)
	end
	KC.toClient("BattleState", "Start", d, id)
	return self
end
function F:put()
	Mock.GetRoot(LocalPlayer).CFrame = CFrame.new(self.pos) * CFrame.Angles(0, self.yaw, 0)
	if self.buddy then
		Mock.GetRoot(self.buddy).CFrame = CFrame.new(self.buddyPos) * CFrame.Angles(0, self.yaw, 0)
	end
end
function F:frame()
	self.acc = self.acc + 1 / FPS
	if self.acc >= 0.1 - 1e-6 then
		self.acc = self.acc - 0.1
		local l = self.cf:PointToObjectSpace(self.pos)
		self.sim:SetAnchor(LocalPlayer.UserId, l.X, l.Z)
		self.sim:Command(LocalPlayer.UserId, "Move", l.X, l.Z)
		if self.buddy then
			local q = self.cf:PointToObjectSpace(self.buddyPos)
			self.sim:SetAnchor(77, q.X, q.Z)
			self.sim:Command(77, "Move", q.X, q.Z)
		end
		local evs = self.sim:Step(0.1)
		for _, e in ipairs(evs) do
			if e.type == "Engage" then
				self.eng[e.unit] = e.on == true
			end
		end
		if #evs > 0 then
			KC.toClient("BattleState", "Events", evs, self.id)
		end
		local s = self.sim:SnapshotDelta(self.last)
		s.BattleId = self.id
		KC.toClient("BattleState", "Snapshot", s, self.id)
		if self.ends and self.sim:IsFinished() then
			-- (BattleService: the End goes out with the KO that ends the fight)
			self.ends = nil
			KC.toClient("BattleState", "End", { BattleId = self.id, Mode = self.sim.mode, Outcome = "Loss", Won = false, Spectator = false, Reason = "Wipe",
				Rewards = { Tokens = 0, Gems = 0, Xp = 0, Trophies = 0, LevelUps = 0 } }, self.id)
		end
	end
	self:put()
	Mock.Step(1 / FPS)
	self:put()
end
function F:run(secs, each)
	for i = 1, math.floor(secs * FPS + 0.5) do
		self:frame()
		if each then
			each(i)
		end
	end
end
-- my pets' wing beats start at `x` (0..1 of a beat, the next pet a third later) whatever ran before: their phase is random and counts from the
-- clock, and a wing tip's nearest moment hangs on it (six starts looked at, the worst of them are in the checks)
function F:beat(x)
	for i, p in ipairs(self:mine()) do
		self.BC._Unit(p.Id).phase = 20 + (x + i / 3) * 0.5 - os.clock()
	end
end
function F:mine()
	local out, tm = {}, self.sim:TeamOf(LocalPlayer.UserId)
	for _, u in ipairs(self.sim.units) do
		if u.owner == LocalPlayer.UserId then
			local i = self.BC.GetUnit(u.id)
			if i and i.Model and i.Model.Parent then
				out[#out + 1] = { Id = u.id, Model = i.Model, Fighter = u.id == tm.Fighter, Unit = u, Info = i }
			end
		end
	end
	return out
end
function F:done()
	KC.toClient("BattleState", "End", { BattleId = self.id, Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left" }, self.id)
	LocalPlayer:SetAttribute("InBattle", nil)
	LocalPlayer:SetAttribute("InFight", nil)
	KC.advance(6)
	local BC = self.BC
	if BC.HideResult then
		pcall(BC.HideResult)
	end
	KC.advance(0.2)
end

-- my camera: `zoom` studs from the player, looking the way `yaw`, 16 degrees down, over the dungeon's shoulder
local PITCH = math.rad(16)
local function aim(yaw, zoom)
	local root = Mock.GetRoot(LocalPlayer)
	local turn = CFrame.new(root.Position + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-PITCH, 0, 0)
	workspace.CurrentCamera.CFrame = turn * CFrame.new(1.4, 0, zoom or 12.5)
	return workspace.CurrentCamera.CFrame.Position
end

-- the moves of the owner's complaint; each(phase) once per frame; mover = { pos, yaw } fields of `o`
local function moves(o, frame, each)
	local function leg(name, secs, vel, turn)
		for i = 1, math.floor(secs * FPS + 0.5) do
			o.pos = o.pos + (vel or Vector3.new()) / FPS
			o.yaw = o.yaw + (turn or 0) / FPS
			o.cam = o.cam + (turn or 0) / FPS
			aim(o.cam)
			frame()
			each(name, i)
		end
	end
	local function look()
		return CFrame.Angles(0, o.yaw, 0).LookVector
	end
	local home = o.pos
	o.cam = o.yaw -- (the camera starts behind the player; it only turns where a move says so)
	leg("stand", 0.7)
	leg("run", 0.8, look() * 20)
	leg("stop", 0.7)
	leg("turn", 1, nil, 5)
	leg("back up", 0.8, look() * -16)
	leg("stop", 0.7)
	o.yaw = o.yaw + math.pi
	leg("turn round", 0.6, look() * 20)
	leg("settle", 1.6)
	-- across the picture, into the pet that stands there: the character looks the way it runs, the camera does not turn
	for _, side in ipairs({ -1, 1 }) do
		local way = CFrame.Angles(0, o.cam - side * math.pi / 2, 0).LookVector
		o.yaw = o.cam - side * math.pi / 2
		leg(side < 0 and "left" or "right", 1, way * 20)
		leg("stop", 0.5)
	end
	o.cam = o.cam + math.pi -- a quick look back
	leg("look back", 0.8)
	o.pos = home
	leg("teleport", 1.2)
end

----------------------------------------------------------------------------------------------------
S.hc_p1_wait_gap = guarded("hc_p1_wait_gap", function()
	for _, c in ipairs({ { "Raid", "small", SMALL }, { "Raid", "evolved", MID, 2 / 3 }, { "Raid", "biggest", BIG }, { "Raid", "biggest", BIG, 2 / 3 }, { "Duel", "evolved", MID }, { "Ring", "small", SMALL }, { "Dungeon", "biggest", BIG } }) do
		local f = fight({ Mode = c[1], Pets = c[3] })
		if not f then
			return
		end
		f:beat(c[4] or 0)
		f:run(1.5)
		local worst, worstAt, rest, restMax, step, pairs_, n, stepAt = 1e9, "", 1e9, 0, 0, 1e9, 0, ""
		local sum, count = 0, 0
		local prev, stood, fall = {}, {}, 0
		moves(f, function()
			f:frame()
		end, function(phase, i)
			local cf = Mock.GetRoot(LocalPlayer).CFrame
			local pts = {}
			for _, p in ipairs(f:mine()) do
				if not p.Fighter then
					local rel = flat(p.Model:GetPivot().Position - cf.Position)
					if prev[p.Id] and phase ~= "teleport" and (rel - prev[p.Id]).Magnitude > step then
						step, stepAt = (rel - prev[p.Id]).Magnitude, phase
					end
					prev[p.Id] = rel
					if phase == "stand" then
						stood[p.Id] = rel
					elseif phase == "run" and i > 0.5 * FPS then
						fall = max(fall, (rel - stood[p.Id]).Magnitude)
					end
					if i % 3 == 0 then
						local list = corners(p.Model)
						local g = gapOf(list, cf)
						n = n + 1
						if g < worst then
							worst, worstAt = g, phase
						end
						if (phase == "stand" and i > 5) or (phase == "settle" and i > 40) then
							rest, restMax = min(rest, g), max(restMax, g)
							sum, count = sum + g, count + 1
						end
						pts[#pts + 1] = p
					end
				end
			end
			if #pts == 2 and phase ~= "teleport" then
				local a, b = pts[1].Model:GetPivot().Position, pts[2].Model:GetPivot().Position
				pairs_ = min(pairs_, flat(a - b).Magnitude - (pts[1].Model:GetExtentsSize().X + pts[2].Model:GetExtentsSize().X) / 4)
			end
		end)
		local name = "p1 " .. c[1] .. ", " .. c[2] .. " pets: "
		T.check(n > 40, name .. "the two waiting pets are drawn", tostring(n))
		T.check(rest >= 1.4 and sum / max(1, count) >= 2 and sum / max(1, count) <= 4.5, name .. "at rest the waiting pets stand 2 to 4.5 studs clear of the player's body, a wing tip at its widest never under 1.4", fmt("%.2f .. %.2f, mean %.2f", rest, restMax, sum / max(1, count)))
		T.check(worst >= 1.2, name .. "never under 1.2 studs while the player runs, turns, backs up or is teleported", fmt("%.2f (%s)", worst, worstAt))
		T.check(fall <= 0.9, name .. "while the player runs they keep beside them, they do not fall back", fmt("%.2f", fall))
		T.check(pairs_ > 0, name .. "the two are not inside each other", fmt("%.2f", pairs_))
		T.check(step <= 2.6, name .. "no jump: at most 2.6 studs a frame against the player", fmt("%.2f (%s)", step, stepAt))
		T.info(name .. fmt("rest %.2f .. %.2f (mean %.2f), moving %.2f (%s), step %.2f (%s)", rest, restMax, sum / max(1, count), worst, worstAt, step, stepAt))
		-- a far teleport (a respawn, the pocket's entrance): they are there at once, no flight across the map
		f.pos = f.pos + Vector3.new(0, 0, -90)
		f:run(0.2)
		local away = 0
		for _, p in ipairs(f:mine()) do
			if not p.Fighter then
				away = max(away, flat(p.Model:GetPivot().Position - Mock.GetRoot(LocalPlayer).Position).Magnitude)
			end
		end
		T.check(away > 0 and away <= 14, name .. "0.2 s after a far teleport they stand at the player's side", fmt("%.1f", away))
		f:done()
	end
	KC.flushErrors("p1 wait gap")
end)

----------------------------------------------------------------------------------------------------
-- the next round of a Champion Ring run and the next dungeon room take the models over (Ring.TakeModels / GiveModels)
S.hc_p1_next_round = guarded("hc_p1_next_round", function()
	local function rest(f)
		local lo, sum, n = 1e9, 0, 0
		f:run(1.2, function()
			local cf = Mock.GetRoot(LocalPlayer).CFrame
			for _, p in ipairs(f:mine()) do
				if not p.Fighter then
					local g = gapOf(corners(p.Model), cf)
					lo, sum, n = min(lo, g), sum + g, n + 1
				end
			end
		end)
		return lo, sum / max(1, n)
	end
	for _, c in ipairs({ { "Ring", "evolved", MID }, { "Ring", "biggest", BIG }, { "Dungeon", "biggest", BIG } }) do
		local f = fight({ Mode = c[1], Pets = c[3] })
		f:run(2)
		local lo1, mean1 = rest(f)
		local models = {}
		for _, p in ipairs(f:mine()) do
			models[p.Model] = scaleOf(p.Model)
		end
		for round = 2, 3 do
			local rewards = c[1] == "Ring" and { Won = true, Round = round - 1, Next = round, Cash = 5, Xp = 5 } or { Dungeon = true }
			KC.toClient("BattleState", "End", { BattleId = f.id, Mode = c[1], Outcome = "Win", Won = true, Reason = "Cleared", Rewards = rewards }, f.id)
			KC.advance(0.5)
			f = fight({ Mode = c[1], Pets = c[3] })
			f:run(2)
			local lo, mean = rest(f)
			local carried, same = 0, true
			for _, p in ipairs(f:mine()) do
				if models[p.Model] then
					carried = carried + 1
					same = same and abs(models[p.Model] - scaleOf(p.Model)) < 0.01
				end
			end
			local name = "p1 next " .. (c[1] == "Ring" and "round" or "room") .. " " .. round .. ", " .. c[2] .. ": "
			T.check(carried == 3 and same, name .. "the three models are carried over at their size", tostring(carried))
			T.check(lo >= 1.2 and abs(mean - mean1) < 0.6, name .. "the waiting pets keep the first one's gap", fmt("%.2f (mean %.2f), first %.2f (mean %.2f)", lo, mean, lo1, mean1))
		end
		f:done()
	end
	KC.flushErrors("p1 next round")
end)

----------------------------------------------------------------------------------------------------
-- the drawn parts of a pet as turned boxes, and the free studs between the nearest parts of two pets (< 0: that deep in each other): the
-- best of the 15 axes that part two boxes (only looked for when nearer than `best`)
local function boxes(m)
	local out = {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.98 and p.Name ~= "ShieldCube" and p.Name ~= "Crystal" then
			local x, y, z, a, b, c, d, e, f, g, h, i = p.CFrame:GetComponents()
			out[#out + 1] = { C = { x, y, z }, H = { p.Size.X / 2, p.Size.Y / 2, p.Size.Z / 2 }, A = { { a, d, g }, { b, e, h }, { c, f, i } }, R = p.Size.Magnitude / 2 }
		end
	end
	return out
end
local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
-- a pet's parts that reach nearer than `best` to the ball round all of the other's
local function toward(as, bs, best)
	local x, y, z, r, out = 0, 0, 0, 0, {}
	for _, b in ipairs(bs) do
		x, y, z = x + b.C[1] / #bs, y + b.C[2] / #bs, z + b.C[3] / #bs
	end
	for _, b in ipairs(bs) do
		r = max(r, sqrt((b.C[1] - x) ^ 2 + (b.C[2] - y) ^ 2 + (b.C[3] - z) ^ 2) + b.R)
	end
	for _, a in ipairs(as) do
		if sqrt((a.C[1] - x) ^ 2 + (a.C[2] - y) ^ 2 + (a.C[3] - z) ^ 2) - a.R - r < best then
			out[#out + 1] = a
		end
	end
	return out
end
local function apart(as, bs, best)
	as = toward(as, bs, best)
	bs = toward(bs, as, best)
	for _, a in ipairs(as) do
		for _, b in ipairs(bs) do
			local v = { b.C[1] - a.C[1], b.C[2] - a.C[2], b.C[3] - a.C[3] }
			if sqrt(dot(v, v)) - a.R - b.R < best then
				local far = -1e9
				local function along(x, y, z)
					local n = { x, y, z }
					local l = sqrt(dot(n, n))
					if l > 1e-4 then
						local r = 0
						for i = 1, 3 do
							r = r + abs(dot(a.A[i], n)) * a.H[i] + abs(dot(b.A[i], n)) * b.H[i]
						end
						far = max(far, (abs(dot(v, n)) - r) / l)
					end
				end
				for i = 1, 3 do
					local p = a.A[i]
					along(p[1], p[2], p[3])
					along(b.A[i][1], b.A[i][2], b.A[i][3])
					for j = 1, 3 do
						local q = b.A[j]
						along(p[2] * q[3] - p[3] * q[2], p[3] * q[1] - p[1] * q[3], p[1] * q[2] - p[2] * q[1])
					end
				end
				best = min(best, far)
			end
		end
	end
	return best
end

S.hc_p1_fighter_gap = guarded("hc_p1_fighter_gap", function()
	for _, c in ipairs({ { "small", SMALL, 0 }, { "evolved", MID, 2 / 3 }, { "biggest", BIG, 0 }, { "biggest", BIG, 1 / 2 } }) do
		-- a dungeon room between two waves: nobody to fight, the fighter waits at my side
		local f = fight({ Mode = "Dungeon", Pets = c[2], NoEnemy = true })
		f:beat(c[3])
		f:run(2)
		local worst, worstAt, n, stood, fall, step, stepAt, last = 1e9, "", 0, nil, 0, 0, "", nil
		-- (every frame: a pet that cuts past my shoulder is there for three or four)
		local function look(phase, i)
			local cf = Mock.GetRoot(LocalPlayer).CFrame
			for _, p in ipairs(f:mine()) do
				if p.Fighter then
					local rel = flat(p.Model:GetPivot().Position - f.pos)
					if phase == "stand" then
						stood = rel
					elseif phase == "run" and i > 0.5 * FPS then
						fall = max(fall, (rel - stood).Magnitude)
					end
					if phase ~= "teleport" then
						local g = gapOf(corners(p.Model), cf)
						n = n + 1
						if g < worst then
							worst, worstAt = g, phase
						end
						if last and (rel - last).Magnitude > step then
							step, stepAt = (rel - last).Magnitude, phase
						end
					end
					last = rel
				end
			end
		end
		moves(f, function()
			f:frame()
		end, look)
		f:run(1.5)
		for _, p in ipairs(f:mine()) do
			if p.Fighter then
				local g = gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame)
				T.check(g >= 1.9 and g <= 4.5, "p1 fighter, " .. c[1] .. ": with no enemy it waits 2 to 4.5 studs clear of me at rest", fmt("%.2f", g))
			end
		end
		-- my camera is turned at once (a flick of the mouse): it changes sides round me, not past my shoulder
		last = nil
		for _, deg in ipairs({ 60, 90, 120, 150, 180, 210, 240, 270, 300, 180, 135, 225 }) do
			f.cam = f.cam + math.rad(deg)
			for i = 1, 0.8 * FPS do
				aim(f.cam)
				f:frame()
				look("camera turned " .. deg, i)
			end
		end
		T.check(n > 100 and worst >= 1.4, "p1 fighter, " .. c[1] .. ": with no enemy it waits clear of me too (>= 1.4 while I move or turn my camera)", fmt("%.2f (%s)", worst, worstAt))
		T.check(step <= 2, "p1 fighter, " .. c[1] .. ": ... and never jumps: at most 2 studs a frame against me (60 a second)", fmt("%.2f (%s)", step, stepAt))
		T.check(fall <= 1.2, "p1 fighter, " .. c[1] .. ": ... and keeps its side while I run, it does not trail behind me", fmt("%.2f", fall))
		T.info("p1 fighter, " .. c[1] .. fmt(": nearest %.2f (%s), biggest step %.2f (%s), falls back %.2f", worst, worstAt, step, stepAt, fall))
		f:done()
	end
	-- a fight: my pet stays where the server has it, at most FightShift (3) off when I stand on it
	local f = fight({ Mode = "Dungeon", Pets = SMALL })
	f:run(2)
	local off, far = 0, 0
	f:run(3, function()
		for _, p in ipairs(f:mine()) do
			if p.Fighter then
				local w = f.cf:PointToWorldSpace(Vector3.new(p.Unit.x, 0, p.Unit.z))
				f.pos = Vector3.new(w.X, f.pos.Y, w.Z)
				off = max(off, flat(f.BC.GetUnit(p.Id).World - f.cf:PointToWorldSpace(Vector3.new(p.Info.X, 0, p.Info.Z))).Magnitude)
			end
		end
	end)
	f.pos = f.pos + Vector3.new(0, 0, -20)
	f:run(1.5)
	for _, p in ipairs(f:mine()) do
		if p.Fighter then
			local w = f.cf:PointToWorldSpace(Vector3.new(p.Info.X, 0, p.Info.Z))
			far = flat(p.Info.World - w).Magnitude
		end
	end
	T.check(off > 1 and off <= 5, "p1 fighter: a fighting pet I stand on is drawn about FightShift (4) studs off its real spot, not more", fmt("%.2f", off))
	T.check(far <= 0.3, "p1 fighter: ... and on it when I am away", fmt("%.2f", far))
	f:done()
	-- another player's fighter in FOLLOW stands on its owner in the sim: it is drawn beside them
	local buddy = Players:GetPlayerByUserId(77) or Mock.AddPlayer("Buddy", 77)
	local r = fight({ Mode = "Dungeon", Pets = SMALL, Friend = MID, NoEnemy = true })
	r.buddy, r.buddyPos = buddy, r.cf:PointToWorldSpace(Vector3.new(12, 3, 8))
	r:run(2.5)
	local g = nil
	for _, u in ipairs(r.sim.units) do
		local i = r.BC.GetUnit(u.id)
		if u.owner == 77 and i and i.Model and i.Model.Parent then
			g = gapOf(corners(i.Model), Mock.GetRoot(buddy).CFrame)
		end
	end
	T.check(g ~= nil and g >= 1.9 and g <= 4.5, "p1 fighter: another player's waiting fighter stands 2 to 4.5 studs clear of them", tostring(g))
	-- (its effects, bars and hits aim at the drawn pet, not at the server's spot inside its player)
	for _, u in ipairs(r.sim.units) do
		local i = r.BC.GetUnit(u.id)
		if u.owner == 77 and i and i.Model and i.Model.Parent then
			T.check(flat(i.World - i.Model:GetPivot().Position).Magnitude < 1, "p1 fighter: ... and effects go to where it is drawn", fmt("%.2f studs off", flat(i.World - i.Model:GetPivot().Position).Magnitude))
		end
	end
	r.buddy = nil
	r:done()
	-- a friend's biggest pet: the gap goes by its smaller body
	local b = fight({ Mode = "Dungeon", Pets = SMALL, Friend = BIG, NoEnemy = true })
	b.buddy, b.buddyPos = buddy, b.cf:PointToWorldSpace(Vector3.new(12, 3, 8))
	b:run(2)
	local far2, lo2 = 0, 1e9
	b:run(1, function()
		for _, u in ipairs(b.sim.units) do
			local i = b.BC.GetUnit(u.id)
			if u.owner == 77 and i and i.Model and i.Model.Parent then
				local q = gapOf(corners(i.Model), Mock.GetRoot(buddy).CFrame)
				far2, lo2 = max(far2, q), min(lo2, q)
			end
		end
	end)
	T.check(lo2 >= 1.2 and lo2 <= 3, "p1 fighter: a friend's biggest pet in the Dungeon stands as near as its smaller body allows (its nearest moment 1.2 to 3)", fmt("%.2f .. %.2f", lo2, far2))
	b.buddy = nil
	b:done()
	KC.flushErrors("p1 fighter gap")
end)

----------------------------------------------------------------------------------------------------
-- the fighter and the helpers do not stand in each other: no part of one is inside a part of another. (Was: the share of the 1 stud floor
-- tiles two of them touch, at most 7 %. Wing tips 0.2 studs apart touch none, one or two of the same tiles as the grid happens to lie: 0 to
-- 11 % for one and the same picture; and which moment of the beat it saw hung on the pets' random phases, so on what ran before it.)
-- How far the pets' beats are apart is what decides, and in the game it is any: for the biggest pets the helpers' wings are held back one
-- pose at the start of each beat (about 24 degrees of it), fifteen beats, and that four times with their hovering up and down a quarter
-- further from the fighter's where they come nearest (after a run to the left), so nearly every way they can meet is seen, whatever ran
-- before. Five starts each, the nearest: the fighter at 36 degrees -0.15 to 0.05 studs, at 33 -0.05 to 0.26, at 30 0.26 to 0.41
S.hc_p1_wing_tips = guarded("hc_p1_wing_tips", function()
	for _, c in ipairs({ { "small", SMALL }, { "evolved", MID }, { "biggest", BIG, true } }) do
		local g = fight({ Mode = "Dungeon", Pets = c[2], NoEnemy = true })
		local cam, least, at = g.yaw, 1e9, ""
		local beats, skip = c[3] and 15 or 3, c[3] and 3 or 0
		local per = FPS / 2 + skip
		for _, side in ipairs({ 0, 1, -1 }) do
			local way = CFrame.Angles(0, cam, 0).RightVector * side
			if side ~= 0 then
				g.yaw = math.atan2(-way.X, -way.Z)
			end
			-- 1.5 s of running, 1 s to come to rest, then the beats
			for i = 1, 2.5 * FPS + beats * per * (skip > 0 and side == -1 and 4 or 1) do
				g.pos = i <= 1.5 * FPS and g.pos + way * 16 / FPS or g.pos
				aim(cam, 10)
				local rest = i - 2.5 * FPS
				local inBeat = rest > 0 and (rest - 1) % per or -1
				if skip > 0 and (inBeat == 0 or inBeat == 2) then
					-- (a wing goes on by the time since its last pose, never back)
					local base = 0
					for _, p in ipairs(g:mine()) do
						base = p.Fighter and g.BC._Unit(p.Id).phase or base
					end
					for _, p in ipairs(g:mine()) do
						if not p.Fighter then
							g.BC._Unit(p.Id).phase = base + math.floor((rest - 1) / (beats * per)) * math.pi / 2 - (inBeat == 0 and 1 or 0)
						end
					end
				end
				g:frame()
				if rest > 0 and inBeat >= skip then
					local list, bs = g:mine(), {}
					for j = 1, #list do
						bs[j] = boxes(list[j].Model)
						for k = 1, j - 1 do
							local free = apart(bs[k], bs[j], least)
							if free < least then
								least, at = free, fmt("side %d, %s", side, (list[j].Fighter or list[k].Fighter) and "fighter and helper" or "helpers")
							end
						end
					end
				end
			end
		end
		-- (0.1: what is left of the start, their breathing and glances, is worth about 0.2 studs)
		T.check(least >= 0.1 and least < 1e9, "p1 wing tips, " .. c[1] .. ": the fighter and the helpers do not touch, also after a run sideways", fmt("%.2f studs apart (%s)", least, at))
		T.info("p1 wing tips, " .. c[1], fmt("%.2f studs apart (%s)", least, at))
		g:done()
	end
	KC.flushErrors("p1 wing tips")
end)

----------------------------------------------------------------------------------------------------
-- a won fight: until its floor goes my pets stay beside me (both helpers jumped 9 to 15 studs in one frame, to the server's bench spots)
S.hc_p1_won_stays = guarded("hc_p1_won_stays", function()
	for _, c in ipairs({ { "Dungeon", 2, 2 }, { "Dungeon", -4, 3 }, { "Dungeon", 0, 8 }, { "Raid", 3, 2 }, { "Duel", 3, 2 } }) do
		local k = fight({ Mode = c[1], Pets = SMALL })
		k:run(3)
		local me = nil
		for _, u in ipairs(k.sim.units) do
			if u.owner == LocalPlayer.UserId and not u.benched then
				me = u
			end
			u.moveSpeed, u.nextAttack = 0, 1e9
		end
		local w = k.cf:PointToWorldSpace(Vector3.new(me.x, 0, me.z))
		k.pos = Vector3.new(w.X + c[2], k.pos.Y, w.Z + c[3])
		aim(k.yaw)
		k:run(1.5)
		local last, step, who, near, seen = {}, 0, "", 1e9, 0
		KC.toClient("BattleState", "End", { BattleId = k.id, Mode = c[1], Outcome = "Win", Won = true, Reason = "Cleared", Rewards = c[1] == "Dungeon" and { Dungeon = true } or { Tokens = 0, Gems = 0, Xp = 0, Trophies = 0, LevelUps = 0 } }, k.id)
		for _ = 0, 1.5 * FPS do
			for _, p in ipairs(k:mine()) do
				local at = k.BC._Unit(p.Id).root.Position
				local by = last[p.Id] and flat(at - last[p.Id]).Magnitude or 0
				if by > step then
					step, who = by, p.Fighter and "fighter" or "helper"
				end
				last[p.Id], seen = at, seen + 1
				if not p.Fighter then
					near = min(near, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
				end
			end
			Mock.Step(1 / FPS)
		end
		T.check(seen > 45 and step <= 1.7 and near >= 1.2, "p1 won, " .. c[1] .. fmt(", me %d / %d from my fighter: when the fight is won no pet of mine jumps (at most 1.7 studs a frame), my helpers stay clear of me", c[2], c[3]), fmt("%.2f (%s), nearest %.2f, %d looks", step, who, near, seen))
		k:done()
	end
	KC.flushErrors("p1 won stays")
end)

----------------------------------------------------------------------------------------------------
S.hc_p1_down_stays = guarded("hc_p1_down_stays", function()
	-- my fighter and one enemy stand still; I stand `by` (x, z) from my pet; then the enemy knocks it out
	local buddy = Players:GetPlayerByUserId(77) or Mock.AddPlayer("Buddy", 77)
	local function stage(mode, pets, by, waits, friend)
		local k = fight({ Mode = mode, Pets = pets, Friend = friend })
		k.ends = true -- (with a friend's pet still up the fight goes on)
		if friend then
			k.buddy, k.buddyPos = buddy, k.cf:PointToWorldSpace(Vector3.new(-14, 3, -14))
		end
		k:run(3)
		local me = nil
		for _, u in ipairs(k.sim.units) do
			if u.owner == LocalPlayer.UserId and not u.benched then
				me = u
			end
			u.moveSpeed, u.nextAttack = 0, 1e9
		end
		me.team.noEngage = waits or nil
		local w = k.cf:PointToWorldSpace(Vector3.new(me.x, 0, me.z))
		k.pos = Vector3.new(w.X + by[1], k.pos.Y, w.Z + by[2])
		aim(k.yaw)
		k:run(1.5)
		return k, me
	end
	local function hurt(k, me)
		me.hp = 1
		for _, u in ipairs(k.sim.units) do
			if u.side ~= me.side then
				u.nextAttack = 0
				if k.buddy then
					u.x, u.z = me.x + 3, me.z -- (it goes for the nearest: this one, the other player's is out of the way)
				end
			elseif u.owner ~= me.owner then
				u.x, u.z = 20, -20
			end
		end
	end
	-- it is knocked out (by the enemy's next attack), `secs` go by; walk: my way in studs, half a second after it, within a second
	-- -> how far its body went over the floor from where it stood at the server's word, the biggest step, its height over its place at the
	-- end, the frames it was drawn
	local function fall(k, me, secs, walk)
		hurt(k, me)
		local rec, ref, slid, step, high, last, t, seen, body = k.BC._Unit(me.id), nil, 0, 0, 99, nil, 0, 0, 0
		for _ = 1, 20 * FPS do
			k:frame()
			if me.alive then
				ref = rec.drawn
			else
				t = t + 1
				if walk and t > 15 and t <= 45 then
					k.pos = k.pos + walk / 30
				end
				if not rec.parked then
					slid = max(slid, flat(rec.drawn - ref).Magnitude)
					-- (and its body is there: after the End the fight's pets are drawn another way)
					body = max(body, flat(rec.root.Position - ref).Magnitude)
					step = max(step, last and flat(rec.drawn - last).Magnitude or 0)
					high = rec.drawn.Y - k.cf.Y - rec.centerY
					seen = seen + 1
				end
				last = rec.drawn
				if t >= secs * FPS then
					break
				end
			end
		end
		return slid, step, high, seen, body
	end
	local ONE = { SMALL[1] }
	for _, mode in ipairs({ "Dungeon", "Duel", "Raid" }) do
		for _, by in ipairs(mode == "Raid" and { { 2, 2 } } or { { 0, 0 }, { 2, 2 }, { -4, 3 } }) do
			for _, walk in ipairs({ false, true }) do
				local k, me = stage(mode, ONE, by)
				local slid, step, high, seen, body = fall(k, me, 3, walk and Vector3.new(10, 0, 0) or nil)
				T.check(k.sim:IsFinished() and not k.ends, "p1 down, " .. mode .. ": (setup) the End came with it")
				T.info("p1 down, " .. mode .. fmt(" (me %d, %d from it): its body at most %.2f studs from the spot", by[1], by[2], body))
				T.check(not me.alive and seen > 20 and slid <= 0.3 and body <= 1 and abs(high) <= 0.3, fmt("p1 down, %s: my last pet lies where it was knocked out, on the floor (me %d, %d from it%s)", mode, by[1], by[2], walk and ", then I walk 10 studs away" or ""),
					fmt("down %s, drawn %d frames, went %.2f studs (its body %.2f), %.2f in one frame, %.2f over its place", tostring(not me.alive), seen, slid, body, step, high))
				k:done()
			end
		end
	end
	-- it was not fighting (my team holds back): it waits beside me, and lies there when I leave
	for _, by in ipairs({ { 2, 2 }, { 0, 0 } }) do
		local k, me = stage("Dungeon", ONE, by, true, ONE)
		local slid, step, high, seen = fall(k, me, 3, Vector3.new(10, 0, 0))
		T.check(not me.alive and seen > 20 and slid <= 0.3 and abs(high) <= 0.3, fmt("p1 down: a last pet that was not fighting lies where it was knocked out, too (me %d, %d from it)", by[1], by[2]),
			fmt("down %s, drawn %d frames, went %.2f studs, %.2f in one frame, %.2f over the floor", tostring(not me.alive), seen, slid, step, high))
		-- up again (no rule of the game does it today): it goes back to its place beside me, no jump, not through me
		me.alive, me.hp, me.state = true, me.maxHp, 0
		for _, u in ipairs(k.sim.units) do
			u.nextAttack = 1e9
		end
		local rec, big = k.BC._Unit(me.id), 0
		local last = rec.drawn
		k:run(1.5, function()
			big = max(big, flat(rec.drawn - last).Magnitude)
			last = rec.drawn
		end)
		local g = rec.model and rec.model.Parent and gapOf(corners(rec.model), Mock.GetRoot(LocalPlayer).CFrame) or -1
		T.check(not rec.parked and g >= 1.4 and g <= 5 and big <= 2, "p1 down: ... and up again it comes back to its place beside me", fmt("gap %.2f, %.2f in one frame", g, big))
		k.buddy = nil
		k:done()
	end
	-- one with helpers left: it lies where it fell, the next one comes from its place at my side and takes the fight, the helper stays
	for _, by in ipairs({ { 2, 2 }, { -4, 3 }, { 0, 8 } }) do
		local k, me = stage("Dungeon", SMALL, by)
		hurt(k, me)
		local rec, ref, slid, last, step, stepOf, near, next_, seen, over = k.BC._Unit(me.id), nil, 0, {}, 0, "", 1e9, nil, 0, 0
		k:run(5, function()
			if me.alive then
				ref = rec.drawn
				return
			end
			for _, u in ipairs(k.sim.units) do
				u.nextAttack = 1e9
			end
			next_ = me.team.fighter
			local lying = not rec.parked and rec.model and rec.model.Parent
			if lying then
				slid, seen = max(slid, flat(rec.drawn - ref).Magnitude), seen + 1
			end
			for _, p in ipairs(k:mine()) do
				if p.Id ~= me.id then
					local at = k.BC._Unit(p.Id).drawn
					local by_ = last[p.Id] and flat(at - last[p.Id]).Magnitude or 0
					if by_ > step then
						step, stepOf = by_, p.Fighter and "fighter" or "helper"
					end
					last[p.Id] = at
					if not p.Fighter then
						near = min(near, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
					elseif lying and flat(at - rec.drawn).Magnitude < 2 then
						over = over + 1
					end
				end
			end
		end)
		local at = next_ and k.BC._Unit(next_.id)
		local w = next_ and k.cf:PointToWorldSpace(Vector3.new(next_.x, 0, next_.z)) or Vector3.new()
		local off = at and flat(at.drawn - w).Magnitude or 1e9
		T.check(not me.alive and seen > 20 and slid <= 0.3, fmt("p1 down: a fighter with helpers left lies where it was knocked out (me %d, %d from it)", by[1], by[2]), fmt("down %s, drawn %d frames, went %.2f studs", tostring(not me.alive), seen, slid))
		T.check(next_ and next_ ~= me and not at.parked and off <= 5 and near >= 1.2 and step <= 2.6, "p1 down: ... the next one takes its place in the fight, the helper keeps its gap, no jump",
			fmt("%.2f from its real spot, helper's gap %.2f, %.2f in one frame (%s)", off, near, step, stepOf))
		T.info(fmt("p1 down, replaced (me %d, %d from it): went %.2f; the next one %.2f from its spot, on the lying one %d of %d frames; helper's gap %.2f; step %.2f (%s)", by[1], by[2], slid, off, over, seen, near, step, stepOf))
		k:done()
	end
	-- another player's last pet: it lies where it fell when its player walks away
	do
		local k = fight({ Mode = "Dungeon", Pets = ONE, Friend = ONE })
		k.buddy, k.buddyPos = buddy, k.cf:PointToWorldSpace(Vector3.new(6, 3, 0))
		k:run(3)
		local his = nil
		for _, u in ipairs(k.sim.units) do
			his = u.owner == 77 and u or his
			u.moveSpeed, u.nextAttack = 0, 1e9
		end
		k.buddyPos = k.cf:PointToWorldSpace(Vector3.new(his.x + 1, 3, his.z + 1))
		k:run(1.5)
		hurt(k, his)
		local rec, ref, slid, t, seen = k.BC._Unit(his.id), nil, 0, 0, 0
		for _ = 1, 12 * FPS do
			k:frame()
			local at = k.BC.GetUnit(his.id)
			if his.alive then
				ref = at and at.World or ref
			else
				t = t + 1
				if t > 15 and t <= 45 then
					k.buddyPos = k.buddyPos + Vector3.new(10 / 30, 0, 0)
				end
				if not rec.parked and at then
					slid, seen = max(slid, flat(at.World - ref).Magnitude), seen + 1
				end
				if t > 3 * FPS then
					break
				end
			end
		end
		T.check(not his.alive and seen > 20 and slid <= 0.3, "p1 down: another player's last pet lies where it was knocked out, also when they walk away", fmt("down %s, drawn %d frames, went %.2f studs", tostring(not his.alive), seen, slid))
		k.buddy = nil
		k:done()
	end
	-- the next room after one was knocked out: every pet at its place again
	do
		local k, me = stage("Dungeon", SMALL, { 2, 2 })
		fall(k, me, 0.7)
		KC.toClient("BattleState", "End", { BattleId = k.id, Mode = "Dungeon", Outcome = "Win", Won = true, Reason = "Cleared", Rewards = { Dungeon = true } }, k.id)
		KC.advance(0.5)
		k = fight({ Mode = "Dungeon", Pets = SMALL, NoEnemy = true, At = { 8, 6 } })
		k:run(2)
		local lo, hi, n = 1e9, 0, 0
		for _, p in ipairs(k:mine()) do
			local g = gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame)
			lo, hi, n = min(lo, g), max(hi, g), n + 1
		end
		T.check(n == 3 and lo >= 1.4 and hi <= 4.5, "p1 down: in the next room all three stand at their places again", fmt("%d pets, gaps %.2f to %.2f", n, lo, hi))
		k:done()
	end
	KC.flushErrors("p1 down stays")
end)

----------------------------------------------------------------------------------------------------
-- followers
----------------------------------------------------------------------------------------------------
local PCt = mod("client", "Controllers/PetController")
local function snapshot(list)
	local owned, lv, gr = {}, {}, {}
	for _, p in ipairs(list) do
		owned[p[1]] = 1
		lv[p[1]] = LEVEL[p[2]]
		gr[p[1]] = p[2] > 0 and { Evo = p[2] } or nil
	end
	return { Tokens = 600, Pets = owned, Equipped = {}, Items = {}, Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
		SpotIndex = 1, Perks = {}, Discovered = owned, IndexClaimed = {}, Tutorial = { Step = 99, Done = true, Gifted = true }, PetLevels = lv, PetGrowth = gr }
end
local function equip(player, list, pos)
	local ids, info = {}, {}
	for i, p in ipairs(list) do
		ids[i], info[i] = p[1], LEVEL[p[2]] .. ":" .. p[2]
	end
	if player == LocalPlayer then
		KC.toClient("ProfileSync", snapshot(list))
	end
	player:SetAttribute("EquippedPets", "")
	KC.advance(0.2)
	Mock.Teleport(player, pos)
	player:SetAttribute("EquippedInfo", table.concat(info, ","))
	player:SetAttribute("EquippedPets", table.concat(ids, ","))
	KC.advance(3)
end
local function mover(player, pos, yaw)
	local o = { pos = pos, yaw = yaw or 0 }
	function o.frame()
		Mock.GetRoot(player).CFrame = CFrame.new(o.pos) * CFrame.Angles(0, o.yaw, 0)
		Mock.Step(1 / FPS)
	end
	return o
end

S.hc_p1_follow_gap = guarded("hc_p1_follow_gap", function()
	local walker = Mock.AddPlayer("Walker", 7711)
	KC.advance(0.3)
	for _, c in ipairs({ { "my small pets", SMALL, LocalPlayer }, { "my evolved pets", MID, LocalPlayer }, { "my biggest pets", BIG, LocalPlayer }, { "another player's evolved pets", MID, walker } }) do
		local who = c[3]
		local at = Vector3.new(400, 60, 400)
		if who ~= LocalPlayer then
			LocalPlayer:SetAttribute("EquippedPets", "")
			Mock.Teleport(LocalPlayer, at + Vector3.new(24, 0, 24))
		end
		equip(who, c[2], at)
		local o = mover(who, at)
		local worst, worstAt, rest, near, step, stepAt, prev = 1e9, "", 1e9, 1e9, 0, "", {}
		moves(o, o.frame, function(phase, i)
			local cf = Mock.GetRoot(who).CFrame
			for j, p in ipairs(PCt.GetFollowerInfo(who)) do
				if p.Model then
					local rel = flat(p.Model:GetPivot().Position - cf.Position)
					if prev[j] and phase ~= "teleport" then -- (after the short teleport home they catch up: not a jump)
						if (rel - prev[j]).Magnitude > step then
							step, stepAt = (rel - prev[j]).Magnitude, phase .. " " .. i .. " pet " .. j
						end
					end
					prev[j] = rel
					if i % 3 == 0 then
						local g = gapOf(corners(p.Model), cf)
						if g < worst then
							worst, worstAt = g, phase
						end
						if phase == "settle" and i > 40 then
							rest, near = min(rest, g), min(near, g)
						end
					end
				end
			end
		end)
		T.check(#PCt.GetFollowerInfo(who) == 3 and worst >= 1.3, "p1 followers, " .. c[1] .. ": never under 1.3 studs from their owner in any move", fmt("%.2f (%s)", worst, worstAt))
		T.check(rest >= 1.9 and near <= 5, "p1 followers, " .. c[1] .. ": about 2 studs and more at rest, the nearest still at the owner's side (<= 5)", fmt("%.2f", rest))
		-- (3: the owner turns half round and runs in one frame, a long pet is put out of the way; else at most 2.4)
		T.check(step <= 3, "p1 followers, " .. c[1] .. ": no jump (<= 3 studs a frame against the owner)", fmt("%.2f (%s)", step, stepAt))
		T.info("p1 followers, " .. c[1] .. ": " .. fmt("rest %.2f, worst %.2f (%s), step %.2f (%s)", rest, worst, worstAt, step, stepAt))
	end
	-- a downed owner: they come closer, never onto them
	LocalPlayer:SetAttribute("Downed", true)
	equip(LocalPlayer, BIG, Vector3.new(400, 60, 400))
	KC.advance(2)
	local g = 1e9
	for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		g = min(g, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
	end
	T.check(g >= 1.4, "p1 followers: a downed owner's pets stay clear too", fmt("%.2f", g))
	LocalPlayer:SetAttribute("Downed", nil)
	-- a sitting owner: the row lies in front of the knees, not at them
	local floorPart = Instance.new("Part")
	floorPart.Anchored, floorPart.Size, floorPart.CFrame = true, Vector3.new(80, 2, 80), CFrame.new(400, 56, 400)
	floorPart.Parent = workspace
	equip(LocalPlayer, SMALL, Vector3.new(400, 60, 400))
	local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	hum.Sit = true
	KC.advance(3)
	local knees, lying = 1e9, 0
	for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		lying = lying + (p.Sitting and 1 or 0)
		for _, q in ipairs(corners(p.Model)) do
			knees = min(knees, -Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(q).Z - 1.5) -- (the knees reach 1.5 studs ahead)
		end
	end
	T.check(lying == 3 and knees >= 1.2, "p1 followers: a sitting owner's pets lie clear of the knees (>= 1.2)", fmt("%d lie, %.2f", lying, knees))
	hum.Sit = false
	KC.advance(1)
	floorPart:Destroy()
	walker:SetAttribute("EquippedPets", "")
	KC.advance(0.5)
	KC.flushErrors("p1 follow gap")
end)

----------------------------------------------------------------------------------------------------
-- the end of a raid or duel: its floor stays up to 3.5 s with my pets on it, and my followers came back at once: six pets of mine in each other.
-- The followers wait until the fight's pets go and start where those stood: every frame has one team, no step, no pet in me
S.hc_p1_end_once = guarded("hc_p1_end_once", function()
	local ZONE = CFrame.new(400, 57, 400)
	local BC = mod("client", "Controllers/BattleController")
	local rival = Players:GetPlayerByUserId(78) or Mock.AddPlayer("Rival", 78)
	local other = Players:GetPlayerByUserId(79) or Mock.AddPlayer("Other", 79)
	local at = ZONE:PointToWorldSpace(Vector3.new(0, 3, -14))
	KC.advance(0.3)
	-- the fight's pets of `uid` on the screen: { [key] = model }
	local fought = nil
	local function floor(uid)
		local out, n = {}, 0
		for _, s in ipairs(fought.sim.units) do
			local u = BC.GetBattle() and BC._Unit(s.id)
			if u and u.owner == uid and u.model and u.model.Parent then
				out[u.info.key], n = u.model, n + 1
			end
		end
		return out, n
	end
	local function behind(player)
		local out, n = {}, 0
		for _, p in ipairs(PCt.GetFollowerInfo(player)) do
			if p.Model and p.Model:IsDescendantOf(workspace) then
				out[p.Key], n = p.Model, n + 1
			end
		end
		return out, n
	end
	-- looks at a player's two teams for `secs`; r = { both, none = frames, step, by, size, turn, gap, back = the second the followers came }
	local function watch(player, secs, each)
		local r = { both = 0, none = 0, step = 0, by = "", size = 0, turn = 0, gap = 1e9 }
		local last = {}
		for i = 1, math.floor(secs * FPS + 0.5) do
			if each then
				each(i)
			end
			Mock.Step(1 / FPS)
			local a, na = floor(player.UserId)
			local b, nb = behind(player)
			local cf = Mock.GetRoot(player).CFrame
			r.both = r.both + ((na > 0 and nb > 0) and 1 or 0)
			r.none = r.none + ((na == 0 and nb == 0) and 1 or 0)
			if nb > 0 and not r.back then
				r.back = i / FPS
			end
			for key, m in pairs(nb > 0 and b or a) do
				local pv = m:GetPivot()
				local now = { rel = flat(pv.Position - cf.Position), look = flat(pv.LookVector).Unit, size = scaleOf(m) }
				local was = last[key]
				if was then
					local d = (now.rel - was.rel).Magnitude
					if nb > 0 then -- (from the frame the followers take over on)
						if d > r.step then
							r.step, r.by = d, fmt("%s, %.2f s", key, i / FPS)
						end
						r.size = max(r.size, abs(now.size / was.size - 1))
						r.turn = max(r.turn, math.deg(math.acos(max(-1, min(1, now.look:Dot(was.look))))))
					end
				end
				last[key] = now
				if nb > 0 then
					r.gap = min(r.gap, gapOf(corners(m), cf))
				end
			end
		end
		r.now = select(2, behind(player))
		r.text = fmt("both %d, none %d frames, followers at %.2f s (%d), step %.2f (%s), size %.0f %%, turn %.0f, gap %.2f", r.both, r.none, r.back or -1, r.now, r.step, r.by, r.size * 100, r.turn, r.gap)
		return r
	end
	local function start(mode, pets)
		equip(LocalPlayer, pets, at)
		local k = fight({ Mode = mode, Pets = pets, CF = ZONE })
		fought = k
		k:run(3)
		aim(k.yaw)
		k:run(0.5)
		for _, u in ipairs(k.sim.units) do
			u.moveSpeed, u.nextAttack = 0, 1e9
		end
		return k
	end
	local function send(k, mode, outcome, reason)
		KC.toClient("BattleState", "End", { BattleId = k.id, Mode = mode, Outcome = outcome, Won = outcome == "Win", Spectator = false, Reason = reason, Rewards = { Tokens = 0, Gems = 0, Xp = 0, Trophies = 0, LevelUps = 0 } }, k.id)
	end
	local function free()
		LocalPlayer:SetAttribute("InBattle", nil)
	end
	local function over()
		KC.advance(6)
		pcall(BC.HideResult)
		KC.advance(0.2)
	end
	-- won / left early, me standing; the attribute after the End, or two frames before it
	for _, c in ipairs({ { "Raid", "Win", "BossDown", SMALL }, { "Raid", "Win", "BossDown", BIG }, { "Duel", "Win", "Wipe", MID, true }, { "Raid", "Left", "Left", MID } }) do
		local name = "p1 end, " .. c[1] .. " " .. c[2] .. ": "
		local k = start(c[1], c[4])
		if c[4] == BIG then
			k.yaw = k.yaw + math.pi / 2 -- (I look away, my fighter still at the boss: a follower starts as it looks)
			k:run(1)
		end
		if c[5] then
			free()
			Mock.Step(1 / FPS)
			local _, n = behind(LocalPlayer)
			T.check(n == 0, name .. "the fight's end not here yet, the followers still wait", tostring(n))
			Mock.Step(1 / FPS)
			send(k, c[1], c[2], c[3])
		else
			send(k, c[1], c[2], c[3])
			free()
		end
		local r = watch(LocalPlayer, 6)
		T.info(name .. r.text)
		T.check(r.both == 0 and r.none == 0, name .. "in every frame one team of mine is on the screen, never two, never none", r.text)
		T.check(r.now == 3 and r.back and r.back >= 3.4 and r.back <= 3.7, name .. "the three followers come when the fight's pets go (3.5 s)", r.text)
		T.check(r.step <= 1.7 and r.size <= 0.12 and r.turn <= 30, name .. "nobody jumps, changes its size or turns in one frame", r.text)
		T.check(r.gap >= 1.2, name .. "no follower comes up in me", r.text)
		over()
	end
	-- lost: the knocked-out pets lie a moment and go, then the followers come; not two teams
	do
		local k = start("Duel", SMALL)
		k.ends = true
		for _ = 1, 40 * FPS do
			for _, u in ipairs(k.sim.units) do
				if u.owner == LocalPlayer.UserId then
					u.hp = min(u.hp, 1)
				else
					u.nextAttack = min(u.nextAttack, k.sim:Time() + 0.3)
				end
			end
			k:frame()
			if not k.ends then
				break
			end
		end
		T.check(not k.ends, "p1 end, lost: (setup) my three pets are knocked out")
		free()
		local r = watch(LocalPlayer, 6)
		T.info("p1 end, Duel lost: " .. r.text)
		T.check(r.both == 0 and r.none <= 1 and r.now == 3 and r.back and r.back <= 3.7, "p1 end, Duel lost: my knocked-out pets go first, then the three followers are there at once", r.text)
		T.check(r.gap >= 1.2, "p1 end, Duel lost: no follower comes up in me", r.text)
		over()
	end
	-- I run off / go home at once: pets of mine are with me in every frame, at the end the three followers
	for _, c in ipairs({ { "I run off", function(k, i)
		k.pos = k.pos + Vector3.new(0, 0, -20 / FPS)
	end }, { "I go home", function(k, i)
		if i == 20 then
			k.pos = k.pos + Vector3.new(300, 0, 0)
		end
	end } }) do
		local k = start("Raid", SMALL)
		send(k, "Raid", "Win", "BossDown")
		free()
		local alone, two = 0, 0
		local r = watch(LocalPlayer, 6, function(i)
			c[2](k, i)
			k:put()
			local a, _ = floor(LocalPlayer.UserId)
			local b, nb = behind(LocalPlayer)
			local n = 0
			for _, m in pairs(nb > 0 and b or a) do
				n = n + ((flat(m:GetPivot().Position - k.pos).Magnitude <= 20) and 1 or 0)
			end
			alone = (n == 0 and i ~= 20 and i ~= 21) and alone + 1 or alone
			two = max(two, nb > 0 and next(a) and 1 or 0)
		end)
		local far = 0
		for _, m in pairs(behind(LocalPlayer)) do
			far = max(far, flat(m:GetPivot().Position - k.pos).Magnitude)
		end
		T.info("p1 end, " .. c[1] .. ": " .. r.text .. fmt(", alone %d", alone))
		T.check(alone == 0 and two == 0 and r.now == 3 and far <= 14, "p1 end, " .. c[1] .. " right after the win: never without a pet near me, never two teams, then all three at my side", r.text .. fmt(", alone %d, farthest %.1f", alone, far))
		over()
	end
	-- a new fight inside the 3.5 s: no follower between the two, and after it they are back the same way
	do
		local k = start("Raid", SMALL)
		send(k, "Raid", "Win", "BossDown")
		free()
		local r = watch(LocalPlayer, 1)
		local k2 = fight({ Mode = "Duel", Pets = SMALL, CF = ZONE })
		fought = k2
		local seen = 0
		k2:run(5, function()
			seen = max(seen, (select(2, behind(LocalPlayer))))
		end)
		T.check(r.both == 0 and (r.back == nil) and seen == 0 and #k2:mine() == 3, "p1 end, a new fight a second later: no follower before it nor in it, its own three pets are there", fmt("%s; in the fight %d", r.text, seen))
		send(k2, "Duel", "Win", "Wipe")
		free()
		r = watch(LocalPlayer, 5)
		T.check(r.both == 0 and r.none == 0 and r.now == 3, "p1 end, ... and after it the followers come as after any fight", r.text)
		over()
	end
	-- other players: my rival after our duel; two others whose duel I watch (mine stay behind me all the time)
	do
		equip(rival, SMALL, ZONE:PointToWorldSpace(Vector3.new(0, 3, 14)))
		local k = start("Duel", SMALL)
		rival:SetAttribute("InBattle", k.id)
		k:run(0.5)
		send(k, "Duel", "Win", "Wipe")
		free()
		rival:SetAttribute("InBattle", nil)
		local away = Mock.GetRoot(rival).CFrame
		local r = watch(rival, 5)
		T.info("p1 end, my rival: " .. r.text)
		T.check(r.both == 0 and r.none == 0 and r.now == 3 and r.step <= 1.7, "p1 end, my rival's pets: one team of theirs in every frame, too", r.text)
		over()
		-- the rival runs off: his followers go with him as soon as he is 20 studs from the floor's pets
		k = start("Duel", SMALL)
		Mock.GetRoot(rival).CFrame = away
		rival:SetAttribute("InBattle", k.id)
		k:run(0.5)
		send(k, "Duel", "Win", "Wipe")
		free()
		rival:SetAttribute("InBattle", nil)
		r = watch(rival, 3, function(i)
			Mock.GetRoot(rival).CFrame = away + Vector3.new(0, 0, 20 * i / FPS)
		end)
		T.check(r.back and r.back <= 2.2 and r.now == 3, "p1 end, my rival runs off: he does not run without pets for long", r.text)
		over()
		Mock.GetRoot(rival).CFrame = away
		KC.advance(1)
		-- a watched duel
		equip(other, SMALL, ZONE:PointToWorldSpace(Vector3.new(0, 3, -14)))
		equip(LocalPlayer, MID, ZONE:PointToWorldSpace(Vector3.new(36, 3, 0)))
		local w = fight({ Mode = "Duel", Pets = SMALL, CF = ZONE, Watch = 79, At = { 36, 0 } })
		fought = w
		rival:SetAttribute("InBattle", w.id)
		other:SetAttribute("InBattle", w.id)
		local mine = 3
		w:run(2, function()
			mine = min(mine, (select(2, behind(LocalPlayer))))
		end)
		KC.toClient("BattleState", "End", { BattleId = w.id, Mode = "Duel", Spectator = true, Reason = "Wipe" }, w.id)
		rival:SetAttribute("InBattle", nil)
		other:SetAttribute("InBattle", nil)
		r = watch(other, 3, function()
			mine = min(mine, (select(2, behind(LocalPlayer))))
		end)
		T.info("p1 end, a watched duel: " .. r.text)
		T.check(r.both == 0 and r.none == 0 and r.now == 3 and (select(2, behind(rival))) == 3, "p1 end, a duel I watch: one team of each fighter in every frame, their followers after the floor", r.text)
		T.check(mine == 3, "p1 end, ... and my own three followers stay behind me all the time", tostring(mine))
		over()
	end
	for _, p in ipairs({ LocalPlayer, rival, other }) do
		p:SetAttribute("EquippedPets", "")
	end
	KC.advance(0.5)
	if Mock.RemovePlayer then
		Mock.RemovePlayer(rival)
		Mock.RemovePlayer(other)
		KC.advance(0.5)
	end
	KC.flushErrors("p1 end once")
end)

----------------------------------------------------------------------------------------------------
local function wall(pos, size)
	local w = Instance.new("Part")
	w.Name, w.Anchored, w.Size, w.CFrame = "P1Wall", true, size, CFrame.new(pos)
	w.Parent = workspace
	return w
end
-- how deep (studs) a pet's drawn parts reach into the solid half space behind a wall face
local function deep(m, axis, face, sign)
	local d = -1e9
	for _, q in ipairs(corners(m)) do
		d = max(d, (q[axis] - face) * sign)
	end
	return d
end
S.hc_p1_walls = guarded("hc_p1_walls", function()
	local at = Vector3.new(700, 60, 700)
	-- a corner: a wall 3 studs behind the player (+Z) and one 60 studs long 4 studs to the left (-X)
	local back, left = wall(at + Vector3.new(0, 0, 4), Vector3.new(80, 40, 2)), wall(at + Vector3.new(-5, 0, 0), Vector3.new(2, 40, 80))
	for _, c in ipairs({ { "small", SMALL }, { "evolved", MID } }) do
		equip(LocalPlayer, c[2], at)
		local o = mover(LocalPlayer, at)
		for _ = 1, 3 * FPS do
			o.frame()
		end
		local inBack, inLeft, g = -1e9, -1e9, 1e9
		for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
			inBack = max(inBack, deep(p.Model, "Z", at.Z + 3, 1))
			inLeft = max(inLeft, deep(p.Model, "X", at.X - 4, -1))
			g = min(g, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
		end
		T.check(inBack <= 1 and inLeft <= 1, "p1 walls, " .. c[1] .. " followers: in a tight corner no pet stands in a wall (a wing tip up to 1 stud)", fmt("back %.2f, left %.2f", inBack, inLeft))
		T.check(g >= 1.4, "p1 walls, " .. c[1] .. " followers: ... and the gap holds", fmt("%.2f", g))
	end
	-- the waiting pets of a fight, back to the wall
	local f = fight({ Mode = "Raid", Pets = MID, CF = CFrame.new(at + Vector3.new(0, -3, 30)), At = { 0, -30 } })
	for i, name in ipairs({ "out of the corner", "along the left wall", "into the corner", "along the back wall" }) do
		aim((i - 1) * math.pi / 2)
		f:run(2.5)
		local inBack, inLeft, g, pts = -1e9, -1e9, 1e9, {}
		for _, p in ipairs(f:mine()) do
			if not p.Fighter then
				inBack = max(inBack, deep(p.Model, "Z", at.Z + 3, 1))
				inLeft = max(inLeft, deep(p.Model, "X", at.X - 4, -1))
				g = min(g, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
				pts[#pts + 1] = flat(p.Model:GetPivot().Position)
			end
		end
		T.check(inBack <= 1 and inLeft <= 1 and g >= 1.4 and (pts[1] - pts[2]).Magnitude > 4, "p1 walls: the waiting pets of a raid too, the camera looking " .. name, fmt("back %.2f, left %.2f, gap %.2f, %.1f studs between the two", inBack, inLeft, g, (pts[1] - pts[2]).Magnitude))
	end
	f:done()
	-- the walls go: back to the own places
	back:Destroy()
	left:Destroy()
	equip(LocalPlayer, SMALL, at)
	local ok = true
	for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		local rel = Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(p.Model:GetPivot().Position)
		ok = ok and abs(rel.X - p.Side) < 1 and abs(rel.Z - p.Back) < 1
	end
	T.check(ok, "p1 walls: in the open every follower stands in its own slot")
	KC.flushErrors("p1 walls")
end)

----------------------------------------------------------------------------------------------------
S.hc_p1_run_size = guarded("hc_p1_run_size", function()
	local set = Config.Pets.Dungeon and Config.Pets.Dungeon.Sizes[Config.Pets.Dungeon.Use]
	if not T.check(set ~= nil and Config.Pets.Dungeon.Sizes.Little ~= nil and Config.Pets.Dungeon.Sizes.Small ~= nil, "p1 size: Config.Pets.Dungeon has the choice and its rows") then
		return
	end
	-- only a run (an id "D<n>") makes a player's pets small, not another fight
	local Space, PB, PCat = mod("client", "PetSpace"), mod("shared", "PetBuilder"), mod("shared", "PetCatalog")
	local was = LocalPlayer:GetAttribute("InBattle")
	local is = {}
	for i, v in ipairs({ "D12", "b12", "" }) do
		LocalPlayer:SetAttribute("InBattle", v)
		is[i] = Space.InRun(LocalPlayer)
	end
	LocalPlayer:SetAttribute("InBattle", was)
	T.check(is[1] and not is[2] and not is[3], "p1 size: a dungeon run makes the pets small, a raid or a duel does not")
	-- a pet drawn smaller in place = one built that small, at every moment of its wing beat
	local off = 0
	for _, id in ipairs({ "twilight_dragon", "puddle_frog", "candy_unicorn", "ember_phoenix" }) do
		for _, evo in ipairs({ 0, 2 }) do
			local a = PB.Build(PCat.Get(id), { Scale = 1, Detail = "Low", Evolved = evo > 0 and evo or nil })
			local b = PB.Build(PCat.Get(id), { Scale = 0.6, Detail = "Low", Evolved = evo > 0 and evo or nil })
			a:PivotTo(CFrame.new(0, 300, 0))
			b:PivotTo(CFrame.new(0, 300, 0))
			PB.Resize(a, 0.6)
			for t = 1, 4 do
				PB.Animate(a, 7 + t * 0.13)
				PB.Animate(b, 7 + t * 0.13)
				local pa, pb = a:GetDescendants(), b:GetDescendants()
				for i, p in ipairs(pa) do
					if p:IsA("BasePart") and pb[i] and pb[i].Name == p.Name then
						off = max(off, (p.Position - pb[i].Position).Magnitude)
					end
				end
			end
			a:Destroy()
			b:Destroy()
		end
	end
	T.check(off < 0.03, "p1 size: a pet drawn smaller in place moves its wings and extras like one built that small", fmt("%.3f studs", off))
	local function drawn(mode, pets, friend)
		local f = fight({ Mode = mode, Pets = pets, Friend = friend })
		f:run(1.5)
		local out = { mine = {}, h = {}, stats = {} }
		for _, u in ipairs(f.sim.units) do
			local i = f.BC.GetUnit(u.id)
			if i and i.Model and i.Model.Parent then
				local s = longOf(u.petId, u.evo or 0, i.Model)
				local _, h = sizeOf(i.Model)
				if u.owner == LocalPlayer.UserId then
					out.mine[#out.mine + 1], out.h[#out.h + 1] = s, h
					out.card = i.Card and i.Card.Gui.StudsOffset.Y or nil
					out.cardH = h
				elseif u.owner == 77 then
					out.friend = s
				elseif u.boss == nil then
					out.enemy = s
				end
			end
			if u.owner == LocalPlayer.UserId and i and i.Model then
				out.scale = out.scale or scaleOf(i.Model)
			end
			if u.owner == LocalPlayer.UserId then
				out.stats[#out.stats + 1] = fmt("%.4f %.4f %.4f %.4f", u.radius, u.range, u.moveSpeed, u.hit)
			end
		end
		-- frozen: the crystals stand round the drawn body
		local lead = f.sim:TeamOf(LocalPlayer.UserId).Fighter
		for _, u in ipairs(f.sim.units) do
			if u.id == lead then
				u.stunUntil = f.sim:Time() + 5
			end
		end
		f:run(0.5)
		local i = f.BC.GetUnit(lead)
		local ice = i and i.Model and i.Model:FindFirstChild("Ice")
		for _, c in ipairs(ice and ice:GetChildren() or {}) do
			for _, d in ipairs(ice:GetChildren()) do
				out.ice = max(out.ice or 0, (c.Position - d.Position).Magnitude) -- (the ring's width)
			end
		end
		f:done()
		return out
	end
	local ringS, ringB = drawn("Ring", SMALL), drawn("Ring", BIG)
	local small, big = drawn("Dungeon", SMALL), drawn("Dungeon", BIG, MID)
	for i = 1, 3 do
		T.check((small.mine[i] or 99) < 0.95 * ringS.mine[i] and (small.mine[i] or 0) >= 0.5 * ringS.mine[i], "p1 size: a small pet is a bit smaller in a dungeon fight, still readable", fmt("%.2f, elsewhere %.2f", small.mine[i] or -1, ringS.mine[i]))
		T.check((big.mine[i] or 99) <= set.Biggest * 1.05 and big.mine[i] / ringB.mine[i] < small.mine[i] / ringS.mine[i], "p1 size: a big pet shrinks more, under the cap", fmt("%.2f, elsewhere %.2f, cap %.1f", big.mine[i] or -1, ringB.mine[i], set.Biggest))
		T.check((big.mine[i] or 0) > (small.mine[i] or 99), "p1 size: ... and is still the bigger one", fmt("%.2f / %.2f", big.mine[i] or -1, small.mine[i] or -1))
	end
	T.check(big.friend ~= nil and big.friend <= set.Biggest * 1.05, "p1 size: my friend's pet too", tostring(big.friend))
	T.check(small.enemy ~= nil and abs(small.enemy - ringS.enemy) < 0.05, "p1 size: an enemy keeps its size", fmt("%.2f / %.2f", small.enemy or -1, ringS.enemy or -1))
	T.check(table.concat(small.stats, "|") == table.concat(ringS.stats, "|"), "p1 size: the sim's radius, range, speed and hit are the same")
	T.check(big.ice ~= nil and ringB.ice ~= nil and abs(big.ice / ringB.ice - big.scale / ringB.scale) < 0.06, "p1 size: the ice of a frozen pet stands round the smaller body", fmt("%.2f, elsewhere %.2f; the body x %.2f", big.ice or -1, ringB.ice or -1, big.scale / ringB.scale))
	T.check(big.card ~= nil and big.card > 0 and big.card <= big.cardH / 2 + 2.5, "p1 size: the name card sits over the smaller body", tostring(big.card))
	-- walking: the followers are the same size as in the fight (no jump at a fight's start and end)
	equip(LocalPlayer, BIG, Vector3.new(400, 60, 400))
	-- per follower over 1.5 s: the widest box of a whole beat, the root's scale, the name card's height
	local function looks()
		local out = {}
		for _ = 1, 1.5 * FPS do
			Mock.Step(1 / FPS)
			for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				local o = out[i] or { box = 0, k = scaleOf(p.Model), card = p.Card and p.Card.StudsOffset.Y }
				out[i], o.box = o, max(o.box, (sizeOf(p.Model)))
			end
		end
		return out
	end
	local free, whole = {}, looks()
	for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		free[i] = longOf(BIG[i][1], 2, p.Model)
	end
	aim(0)
	LocalPlayer:SetAttribute("InBattle", "D9")
	KC.advance(2)
	local inRun = looks()
	for i = 1, 3 do
		local a, b = whole[i], inRun[i]
		T.check(abs(b.box / a.box / (b.k / a.k) - 1) < 0.08, "p1 size: a follower's wings and tail shrink with its body, also while they beat", fmt("box x %.2f, body x %.2f", b.box / a.box, b.k / a.k))
		T.check(a.card ~= nil and b.card ~= nil and a.card - b.card > 0.4, "p1 size: a follower's name card comes down to the smaller body", fmt("%.2f -> %.2f", a.card or -1, b.card or -1))
	end
	local same = true
	for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		local s = longOf(BIG[i][1], 2, p.Model)
		same = same and s < free[i] and abs(s - big.mine[i]) < 0.05
	end
	T.check(same, "p1 size: a follower in the run is drawn the size its fighter has")
	-- beside the player, not between the camera and them: no pet's middle within 25 degrees of straight behind
	local behind = 0
	for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		local rel = Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(p.Model:GetPivot().Position)
		behind = max(behind, rel.Z / max(0.01, abs(rel.X)))
	end
	-- (the two beside the player) their middle from the player less their widest reach toward them = Space.Gap off the body circle
	for _, i in ipairs({ 1, 2, 3 }) do
		local mid, reach, n, z0 = 0, 0, 0, 0
		for _ = 1, 2 * FPS do
			Mock.Step(1 / FPS)
			local p = PCt.GetFollowerInfo(LocalPlayer)[i]
			local root = Mock.GetRoot(LocalPlayer).CFrame
			local rel = flat(p.Model:GetPivot().Position - root.Position)
			local d = rel.Magnitude
			for _, q in ipairs(corners(p.Model)) do
				reach = max(reach, d - flat(q - root.Position):Dot(rel / d))
			end
			mid, n, z0 = mid + d, n + 1, z0 + root:PointToObjectSpace(p.Model:GetPivot().Position).Z
		end
		local clear = mid / n - reach - Config.Pets.Space.Body
		T.check(clear >= 2.1, "p1 size: in a run a follower at rest stands Space.Gap (2.5) clear, not only Space.Min", fmt("%.2f", clear))
		whole[i].z = z0 / n
		T.info("p1 size: follower " .. i .. " at rest in a run", fmt("clear %.2f, middle %.1f out, %.1f back", clear, mid / n, z0 / n))
	end
	-- running: they keep at the sides, they do not fall back toward the camera
	local o = mover(LocalPlayer, Mock.GetRoot(LocalPlayer).Position)
	for _ = 1, 1.5 * FPS do
		o.pos = o.pos + Vector3.new(0, 0, -16 / FPS)
		o.frame()
	end
	local fall = 0
	for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		fall = max(fall, Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(p.Model:GetPivot().Position).Z - whole[i].z)
	end
	T.check(fall <= 1, "p1 size: ... and while the player runs they fall back at most 1 stud", fmt("%.2f", fall))
	T.check(behind < 1.4, "p1 size: in a run the followers walk at the player's sides, not in front of the camera", fmt("%.2f", behind))
	LocalPlayer:SetAttribute("InBattle", nil)
	KC.advance(3)
	KC.flushErrors("p1 run size")
end)

----------------------------------------------------------------------------------------------------
-- the share (0..1) of the player's body with a drawn pet part between it and `eye`; the nearest part's studs from `eye`
local function hidden(models, eye)
	local root = Mock.GetRoot(LocalPlayer).CFrame
	local pts = {}
	for x = -1.75, 1.76, 0.5 do
		for y = -2.75, 1.8, 0.65 do
			if abs(x) < 0.8 or abs(y) < 1 then
				pts[#pts + 1] = root * Vector3.new(x, y, 0)
			end
		end
	end
	local blocked, near, n = {}, 1e9, 0
	for _, m in ipairs(models) do
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.98 and p.Name ~= "ShieldCube" and p.Name ~= "Crystal" then
				local cf, h = p.CFrame, p.Size / 2
				local o = cf:PointToObjectSpace(eye)
				near = min(near, Vector3.new(max(abs(o.X) - h.X, 0), max(abs(o.Y) - h.Y, 0), max(abs(o.Z) - h.Z, 0)).Magnitude)
				for i, q in ipairs(pts) do
					if not blocked[i] then
						local d = cf:PointToObjectSpace(q) - o
						local t0, t1 = 0, 1
						for _, ax in ipairs({ "X", "Y", "Z" }) do
							local a, b = (-h[ax] - o[ax]) / (d[ax] + 1e-9), (h[ax] - o[ax]) / (d[ax] + 1e-9)
							t0, t1 = max(t0, min(a, b)), min(t1, max(a, b))
						end
						if t0 <= t1 then
							blocked[i], n = true, n + 1
						end
					end
				end
			end
		end
	end
	return n / #pts, near
end
S.hc_p1_camera = guarded("hc_p1_camera", function()
	local FACE = { { "away", 0 }, { "right", -math.pi / 2 }, { "left", math.pi / 2 }, { "toward the camera", math.pi } }
	local function views(name, zoom, o, frame, models)
		local cam = o.yaw
		local function step()
			aim(cam, zoom)
			frame()
			return hidden(models(), aim(cam, zoom))
		end
		-- standing, facing any way
		local worst, at, near = 0, "", 1e9
		for _, face in ipairs(FACE) do
			o.yaw = cam + face[2]
			for i = 1, 2 * FPS do
				if i > 1.5 * FPS and i % 4 == 0 then
					local h, d = step()
					near = min(near, d)
					if h > worst then
						worst, at = h, face[1]
					end
				else
					aim(cam, zoom)
					frame()
				end
			end
		end
		T.check(worst <= 0.1 and near >= 3, name .. "whichever way the player looks, no pet stands between the camera and them (at most 10 % of the body hidden, no part within 3 studs of the camera)", fmt("%.0f %% (%s), nearest part %.1f", worst * 100, at, near))
		-- running about: 1 s each way, the character looks where it runs
		local sum, n, half, top, topAt, close = 0, 0, 0, 0, "", 1e9
		for _, k in ipairs({ 2, 3, 4, 1, 3, 2, 1, 4 }) do
			o.yaw = cam + FACE[k][2]
			local way = CFrame.Angles(0, o.yaw, 0).LookVector
			for i = 1, FPS do
				o.pos = o.pos + way * 16 / FPS
				if i % 4 == 0 then
					local h, d = step()
					sum, n, half, close = sum + h, n + 1, half + (h >= 0.5 and 1 or 0), min(close, d)
					if h > top then
						top, topAt = h, FACE[k][1]
					end
				else
					aim(cam, zoom)
					frame()
				end
			end
		end
		T.check(half == 0 and sum / n <= 0.05 and close >= 2, name .. "... nor while they run about (never half the body, 5 % on average, no part within 2 studs of the camera)", fmt("mean %.1f %%, worst %.0f %% (%s), nearest part %.1f", sum / n * 100, top * 100, topAt, close))
		-- small looks: the pets stay where they are; a quick look back: they do not swing round the player
		for _ = 1, FPS do
			aim(cam, zoom)
			frame()
		end
		local function spots()
			local out = {}
			for i, m in ipairs(models()) do
				out[i] = flat(m:GetPivot().Position)
			end
			return out
		end
		local function moved(a, b)
			local d = 0
			for i = 1, #a do
				d = max(d, (a[i] - b[i]).Magnitude)
			end
			return d
		end
		local home, small = spots(), 0
		for i = 1, 2 * FPS do
			aim(cam + 0.12 * math.sin(i / FPS * 9), zoom)
			frame()
			small = max(small, moved(home, spots()))
		end
		cam = cam + math.pi
		local swing = 0
		for _ = 1, 1.5 * FPS do
			aim(cam, zoom)
			frame()
			swing = max(swing, moved(home, spots()))
		end
		T.check(small <= 0.6, name .. "small looks of the camera do not move the pets", fmt("%.2f studs", small))
		T.check(swing <= 7, name .. "a quick look back does not send them round the player", fmt("%.2f studs", swing))
		local h = hidden(models(), aim(cam, zoom))
		T.check(h <= 0.1, name .. "... and they are out of that picture's middle too", fmt("%.0f %%", h * 100))
		-- the camera goes a quarter round the player, who keeps looking where they looked: the pets go along
		local quarter, orbit = 0, 0
		for i = 1, 3 * FPS do
			cam = i <= FPS and cam + math.pi / 2 / FPS or cam
			aim(cam, zoom)
			frame()
			if i % 4 == 0 then
				local q = hidden(models(), aim(cam, zoom))
				orbit = max(orbit, q)
				quarter = i > 2 * FPS and max(quarter, q) or quarter
			end
		end
		T.check(orbit <= 0.3 and quarter <= 0.05, name .. "the camera goes a quarter round: the pets keep out of the way", fmt("%.0f %% on the way, %.0f %% after it", orbit * 100, quarter * 100))
		T.info(name .. fmt("standing %.0f %%, nearest %.1f; running mean %.1f %%, worst %.0f %% (%s), nearest %.1f; small looks %.2f, look back %.2f studs", worst * 100, near, sum / n * 100, top * 100, topAt, close, small, swing))
	end
	for _, c in ipairs({ { "small", SMALL }, { "evolved", MID }, { "biggest", BIG } }) do
		for _, m in ipairs({ { "Raid", 12.5 }, { "Dungeon", 10 } }) do
			local f = fight({ Mode = m[1], Pets = c[2] })
			f:run(1.5)
			views("p1 camera, " .. m[1] .. ", " .. c[1] .. ": ", m[2], f, function()
				f:frame()
			end, function()
				local out = {}
				for _, p in ipairs(f:mine()) do
					if not p.Fighter then
						out[#out + 1] = p.Model
					end
				end
				return out
			end)
			f:done()
		end
		equip(LocalPlayer, c[2], Vector3.new(400, 60, 400))
		LocalPlayer:SetAttribute("InBattle", "D9")
		KC.advance(2)
		local o = mover(LocalPlayer, Vector3.new(400, 60, 400))
		views("p1 camera, walking in a run, " .. c[1] .. ": ", 10, o, o.frame, function()
			local out = {}
			for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				out[#out + 1] = p.Model
			end
			return out
		end)
		LocalPlayer:SetAttribute("InBattle", nil)
		LocalPlayer:SetAttribute("EquippedPets", "")
		KC.advance(1)
	end
	-- a dungeon corridor (10 studs wide): no room at the sides, so the pets line up along it; the camera looks along it
	local at = Vector3.new(1200, 60, 1200)
	local l, r = wall(at + Vector3.new(-6, 0, -60), Vector3.new(2, 40, 240)), wall(at + Vector3.new(6, 0, -60), Vector3.new(2, 40, 240))
	for run = 1, 9 do
		-- (three starts each: what the pets' random hovering is at the start decides when two that are in each other's way slip past)
		local c = ({ { "small", SMALL }, { "evolved", MID }, { "biggest", BIG } })[(run - 1) % 3 + 1]
		KC.advance(0.173 * run)
		aim(0, 10)
		equip(LocalPlayer, c[2], at)
		LocalPlayer:SetAttribute("InBattle", "D9")
		local o = mover(LocalPlayer, at)
		local top, sum, n, into, gap, lens, step, prev = 0, 0, 0, -1e9, 1e9, 1e9, 0, {}
		for i = 1, 6 * FPS do
			if i > 3 * FPS then
				o.pos = o.pos + Vector3.new(0, 0, -16 / FPS)
			end
			aim(0, 10)
			o.frame()
			for j, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				local rel = flat(p.Model:GetPivot().Position - o.pos)
				-- (from 1.2 s on: by then each is at its place. It was 2.5 s: the hop of two that had stood in each other's way came sooner or later)
				step = i > 1.2 * FPS and max(step, (rel - prev[j]).Magnitude) or 0
				prev[j] = rel
			end
			if i > 2 * FPS and i % 5 == 0 then
				local ms = {}
				for _, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
					ms[#ms + 1] = p.Model
					into = max(into, deep(p.Model, "X", at.X - 5, -1), deep(p.Model, "X", at.X + 5, 1))
					gap = min(gap, gapOf(corners(p.Model), Mock.GetRoot(LocalPlayer).CFrame))
				end
				local h, near = hidden(ms, aim(0, 10))
				lens = min(lens, near)
				top, sum, n = max(top, h), sum + h, n + 1
			end
		end
		T.check(top <= 0.3 and sum / n <= 0.1 and into <= 1.2 and gap >= 0.9 and lens >= 3 and step <= 0.6, "p1 camera, a corridor, " .. c[1] .. ": the pets stand along it, not in its walls, not between the camera and the player, and keep their places", fmt("hidden %.0f %% on average, %.0f %% at worst; %.2f into a wall; gap %.2f; %.1f from the camera; step %.2f", sum / n * 100, top * 100, into, gap, lens, step))
		local where = {}
		for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
			local q = Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(p.Model:GetPivot().Position)
			where[i] = fmt("%.1f right %.1f back", q.X, q.Z)
		end
		T.info("p1 camera, a corridor, " .. c[1] .. fmt(": hidden mean %.0f %%, worst %.0f %%; into a wall %.2f; gap %.2f; %.1f from the camera; step %.2f; ", sum / n * 100, top * 100, into, gap, lens, step) .. table.concat(where, ", "))
		LocalPlayer:SetAttribute("InBattle", nil)
		LocalPlayer:SetAttribute("EquippedPets", "")
		KC.advance(1)
	end
	l:Destroy()
	r:Destroy()
	KC.flushErrors("p1 camera")
end)

----------------------------------------------------------------------------------------------------
-- the game's own corridors and doors (server/DungeonBuilder builds the run here: hall, corridor to room 1, room 1)
----------------------------------------------------------------------------------------------------
-- kind = "Straight" | "Left" | "Right" -> { door = the closed door's spot on the floor, mouth = the hall's exit, mid, hall, free }
local function realRun(kind, index)
	local DB = mod("server", "Services/DungeonBuilder")
	local seed = 1
	while DB.Plan(1, seed).Pieces[2].Name ~= "Corridor_" .. kind do
		seed = seed + 1
	end
	local pocket = DB.BuildRun(index, 1, seed)
	if not pocket.Rooms[1] then
		DB.PlaceRoom(pocket, 1)
	end
	DB.SetDoor(pocket.Hall, "Exit", true)
	DB.SetDoor(pocket.Rooms[1], "Entrance", false)
	local rects, floorY = {}, nil
	local function rect(cf, w, d)
		rects[#rects + 1] = { cf.Position.X - w / 2, cf.Position.X + w / 2, cf.Position.Z - d / 2, cf.Position.Z + d / 2 }
	end
	local base = CFrame.new(pocket.Origin)
	local hall, way = pocket.Layout.Pieces[1], pocket.Layout.Pieces[2]
	rect(base * hall.CFrame, hall.W, hall.D)
	for _, d in ipairs(pocket.Model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Floor" and d:IsDescendantOf(pocket.Rooms[1].Corridor) then
			rect(d.CFrame, d.Size.X, d.Size.Z)
		end
	end
	for _, d in ipairs(pocket.Model:GetDescendants()) do
		if d:IsA("BasePart") and not d.CanCollide and #d:GetChildren() == 0 then
			d:Destroy() -- (looks only: the mock's rays go faster without)
		end
	end
	local g = DB.Geo[way.Name]
	local at = base * way.CFrame
	local up = Vector3.new(0, 3, 0)
	local r = { pocket = pocket, hall = (base * hall.CFrame).Position + up, mouth = at * g.Entrance + up, door = at * g.Exit + up, jog = g.Exit.X - g.Entrance.X, corridor = way.Name }
	-- how far (studs) a pet's drawn parts reach out of the floor one can walk on: into a wall, or through the door
	function r.out(m)
		local worst = 0
		for _, q in ipairs(corners(m)) do
			local best = 1e9
			for _, b in ipairs(rects) do
				local dx, dz = max(b[1] - q.X, q.X - b[2], 0), max(b[3] - q.Z, q.Z - b[4], 0)
				best = min(best, sqrt(dx * dx + dz * dz))
			end
			worst = max(worst, best)
		end
		return worst
	end
	function r.free()
		DB.FreeRun(index)
	end
	return r
end
-- the run's camera: over the shoulder, `zoom` back, cut where the way back meets a wall
local camParams = RaycastParams.new()
camParams.RespectCanCollide = true
local function runCam(yaw, zoom, pitch)
	local root = Mock.GetRoot(LocalPlayer)
	local turn = CFrame.new(root.Position + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-(pitch or PITCH), 0, 0)
	local focus = (turn * CFrame.new(1.4, 0, 0)).Position
	local back = turn:VectorToWorldSpace(Vector3.new(0, 0, zoom))
	camParams.FilterDescendantsInstances = { workspace:FindFirstChild("ClientPets") }
	local hit = workspace:Raycast(focus, back, camParams)
	while hit and hit.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") do
		hit = nil
	end
	workspace.CurrentCamera.CFrame = turn * CFrame.new(1.4, 0, hit and max(0.5, hit.Distance - 0.5) or zoom)
	return workspace.CurrentCamera.CFrame.Position
end
-- the share (0..1) of a w x h screen (70 degrees high) the models' drawn parts cover
local function covers(models, w, h)
	local W = 96
	local H = math.floor(W * h / w + 0.5)
	local cam, th = workspace.CurrentCamera.CFrame, math.tan(math.rad(35))
	local tw, seen, n = th * w / h, {}, 0
	for _, m in ipairs(models) do
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.98 and p.Name ~= "ShieldCube" and p.Name ~= "Crystal" then
				local cf, s = cam:Inverse() * p.CFrame, p.Size / 2
				local x0, x1, y0, y1, behind = 1e9, -1e9, 1e9, -1e9, 0
				for sx = -1, 1, 2 do
					for sy = -1, 1, 2 do
						for sz = -1, 1, 2 do
							local c = cf * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
							if c.Z > -0.1 then
								behind = behind + 1
							else
								x0, x1 = min(x0, c.X / -c.Z), max(x1, c.X / -c.Z)
								y0, y1 = min(y0, c.Y / -c.Z), max(y1, c.Y / -c.Z)
							end
						end
					end
				end
				if behind < 8 then
					if behind > 0 then
						x0, x1, y0, y1 = -9, 9, -9, 9
					end
					local o = cf:PointToObjectSpace(Vector3.new())
					local rx, ry, rz = cf:VectorToObjectSpace(Vector3.new(1, 0, 0)), cf:VectorToObjectSpace(Vector3.new(0, 1, 0)), cf:VectorToObjectSpace(Vector3.new(0, 0, -1))
					local ax = { { o.X, s.X, rx.X, ry.X, rz.X }, { o.Y, s.Y, rx.Y, ry.Y, rz.Y }, { o.Z, s.Z, rx.Z, ry.Z, rz.Z } }
					for j = max(0, math.floor((1 - y1 / th) / 2 * H)), min(H - 1, math.floor((1 - y0 / th) / 2 * H)) do
						for i = max(0, math.floor((x0 / tw + 1) / 2 * W)), min(W - 1, math.floor((x1 / tw + 1) / 2 * W)) do
							if not seen[j * W + i] then
								local dx, dy = ((i + 0.5) / W * 2 - 1) * tw, (1 - (j + 0.5) / H * 2) * th
								local t0, t1 = 0.1, 1e9
								for k = 1, 3 do
									local a = ax[k]
									local d = a[3] * dx + a[4] * dy + a[5] + 1e-9
									local u, v = (-a[2] - a[1]) / d, (a[2] - a[1]) / d
									t0, t1 = max(t0, min(u, v)), min(t1, max(u, v))
								end
								if t0 <= t1 then
									seen[j * W + i], n = true, n + 1
								end
							end
						end
					end
				end
			end
		end
	end
	return n / (W * H)
end
local function followers(player)
	local out = {}
	for _, p in ipairs(PCt.GetFollowerInfo(player or LocalPlayer)) do
		if p.Model and scaleOf(p.Model) > 0.1 then
			out[#out + 1] = p.Model -- (one drawn smaller than that is as good as gone)
		end
	end
	return out
end
-- how many of the player's three pets are as good as gone now, and the smallest one's share of a tight place's size
local function missing(ids)
	local gone, least = 3, 1
	for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
		local s = p.Model and scaleOf(p.Model) or 0
		gone = gone - (s > 0.1 and 1 or 0)
		least = min(least, s * mod("client", "PetSpace").Known(ids[i][1] .. "|" .. ids[i][2]).Big / Config.Pets.Dungeon.Tight.Biggest)
	end
	return gone, least
end

-- the legs of a team's way through a run (o = mover's, v = { cam = its yaw, zoom }, ids = the team): leg walks from -> to or stands
-- (the last second is looked at, walking all of it; each(t) = every frame first, all of it too), stands holds its numbers to
-- the owner's words
local function tour(run, name, ids, o, v)
	local Space = mod("client", "PetSpace")
	local function leg(tag, secs, from, to, each)
		local r = { hid = 0, sum = 0, n = 0, near = 1e9, into = 0, deep = 0, gap = 1e9, far = 0, pc = 0, phone = 0, gone = 0, size = 1, moves = 0, path = 0, steps = 0, tag = tag }
		local rays, prev, was = Space.Rays, {}, {}
		local frames = math.floor(secs * FPS + 0.5)
		for i = 1, frames do
			if to then
				o.pos = from:Lerp(to, i / frames)
				local d = to - from
				o.yaw = math.atan2(-d.X, -d.Z)
			end
			if each then
				each(i / FPS)
			end
			runCam(v.cam, v.zoom)
			o.frame()
			local eye = runCam(v.cam, v.zoom)
			local gone, size = missing(ids)
			r.gone = r.gone + gone
			if each then -- (how far the pet that goes farthest goes round me, the size changes of the one that changes most)
				for j, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
					local at, q = flat(p.Model:GetPivot().Position - o.pos), was[j] or { path = 0, steps = 0 }
					q.path, q.steps = q.path + (q.at and (at - q.at).Magnitude or 0), q.steps + (q.s and q.s ~= p.Scale and 1 or 0)
					q.at, q.s, was[j] = at, p.Scale, q
					r.path, r.steps = max(r.path, q.path), max(r.steps, q.steps)
				end
			end
			if i > frames - FPS then
				r.size = min(r.size, size)
				for j, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
					r.moves = r.moves + (prev[j] and prev[j] ~= p.Scale and 1 or 0)
					prev[j] = p.Scale
				end
			end
			if (to or each or i > frames - FPS) and i % 3 == 0 then
				local ms = followers()
				local h, near = hidden(ms, eye)
				r.hid, r.sum, r.n, r.near = max(r.hid, h), r.sum + h, r.n + 1, min(r.near, near)
				local into = 0
				for _, m in ipairs(ms) do
					into = max(into, run.out(m))
					r.gap = min(r.gap, gapOf(corners(m), Mock.GetRoot(LocalPlayer).CFrame))
					r.far = max(r.far, flat(m:GetPivot().Position - o.pos).Magnitude)
				end
				r.into, r.deep = max(r.into, into), r.deep + (into > 1 and 1 or 0)
				if i % 6 == 0 then
					r.pc, r.phone = max(r.pc, covers(ms, 16, 9)), max(r.phone, covers(ms, 844, 390))
				end
			end
		end
		r.rays, r.secs = (Space.Rays - rays) / secs, secs
		local where = {}
		for i, m in ipairs(followers()) do
			local q = Mock.GetRoot(LocalPlayer).CFrame:PointToObjectSpace(m:GetPivot().Position)
			where[i] = fmt("%.1f/%.1f x%.2f", q.X, -q.Z, scaleOf(m))
		end
		r.text = fmt("hidden %.0f %% (mean %.0f), screen %.1f / %.1f %%, camera %.1f, wall %.2f (> 1 in %.0f %%), gap %.2f, farthest %.1f, gone %d, least x%.2f, %d size steps, %.0f rays/s; ", r.hid * 100, r.sum / r.n * 100, r.pc * 100, r.phone * 100, r.near, r.into, r.deep / r.n * 100, r.gap, r.far, r.gone, r.size, r.moves, r.rays) .. table.concat(where, " ")
		T.info(name .. tag .. ": " .. r.text)
		return r
	end
	local function stands(tag, r)
		T.check(r.hid <= 0.02 and r.pc <= 0.15 and r.phone <= 0.15 and r.near >= 3.7, name .. tag .. ": nothing of the player hidden, the team at most 15 % of a PC's and a phone's screen, no part within about 4 studs (3.7) of the camera", r.text)
		T.check(r.into <= 0.6 and r.gap >= 0.8 and r.far <= 9, name .. tag .. ": ... not in a wall or the door, a small distance from the player, at their side", r.text)
		T.check(r.gone == 0 and r.size >= 0.35 and r.moves <= 9, name .. tag .. ": ... all three pets are there in every frame, none tiny, their size at rest", r.text)
		T.check(r.rays <= 65, name .. tag .. ": ... at most 65 rays a second", r.text)
	end
	return leg, stands
end

-- the door place every run passes before every room (owner word 69; review round 3's major)
S.hc_p1_door = guarded("hc_p1_door", function()
	local Space = mod("client", "PetSpace")
	-- (the full table, every team in every corridor, ran green once: evidence/pets1/r4/full_head.log; here the ones that differ)
	local TEAMS = {
		Straight = { { "small", SMALL }, { "evolved", MID }, { "biggest", BIG } },
		Left = { { "evolved", MID } },
		Right = { { "small", SMALL }, { "biggest", BIG } },
	}
	for k, kind in ipairs({ "Straight", "Left", "Right" }) do
		local run = realRun(kind, k)
		local side = run.jog > 0 and 1 or -1
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		local function tight(at)
			return Space.Tight({}, 0, at, 0, 0, params, {})
		end
		T.check(tight(run.door - Vector3.new(0, 0, 3)) and not tight(run.hall) and not tight(run.hall + Vector3.new(8, 0, -9)), "p1 door, " .. kind .. ": the door place is a tight one, the hall and its corner are not")
		-- the way from the hall to the door (heading +Z; a jog goes sideways in the middle)
		local mid = run.mouth + Vector3.new(0, 0, 7.5)
		local path = { run.hall, mid, mid + Vector3.new(run.jog, 0, 0), run.door - Vector3.new(0, 0, 3) }
		for _, c in ipairs(TEAMS[kind]) do
			LocalPlayer:SetAttribute("InBattle", "D9")
			equip(LocalPlayer, c[2], run.hall)
			local o = mover(LocalPlayer, run.hall, math.pi)
			local name = "p1 door, " .. kind .. ", " .. c[1] .. ": "
			local v = { cam = math.pi, zoom = 10 }
			local leg, stands = tour(run, name, c[2], o, v)
			-- a walk through the place, all its parts together (in a bend my camera is a step behind my head for a second)
			local function walk(tag, from, to)
				local w = { hid = 0, pc = 0, phone = 0, near = 1e9, into = 0, deep = 0, n = 0, gap = 1e9, rays = 0, secs = 0, gone = 0 }
				for i = from, to, from < to and 1 or -1 do
					local a = path[from < to and i - 1 or i + 1]
					local d = (path[i] - a).Magnitude
					if d > 0.1 then
						local r = leg(tag .. " " .. i, d / 16, a, path[i])
						w.hid, w.pc, w.phone, w.into = max(w.hid, r.hid), max(w.pc, r.pc), max(w.phone, r.phone), max(w.into, r.into)
						w.near, w.gap, w.gone = min(w.near, r.near), min(w.gap, r.gap), w.gone + r.gone
						w.deep, w.n, w.rays, w.secs = w.deep + r.deep, w.n + r.n, w.rays + r.rays * r.secs, w.secs + r.secs
					end
				end
				local text = fmt("hidden %.0f %%, screen %.1f / %.1f %%, camera %.1f, wall %.2f (> 1 in %.0f %%), gap %.2f, gone %d, %.0f rays/s", w.hid * 100, w.pc * 100, w.phone * 100, w.near, w.into, w.deep / w.n * 100, w.gap, w.gone, w.rays / w.secs)
				T.check(w.hid <= 0.2 and w.pc <= 0.16 and w.phone <= 0.16 and w.near >= (run.jog ~= 0 and 1.5 or 3), name .. tag .. ": the player is seen all the way, the team at most 16 % of the screen", text)
				T.check(w.deep / w.n <= 0.25 and w.into <= 3 and w.gap >= 0.5, name .. tag .. ": ... the pets do not walk through the walls and the door (more than a stud deep in at most a quarter of the looks)", text)
				T.check(w.gone == 0, name .. tag .. ": ... no pet goes away on the way", text)
				T.check(w.rays / w.secs <= 180, name .. tag .. ": ... at most 180 rays a second", text)
				T.info("" .. name .. tag, text)
			end
			leg("standing in the hall", 2)
			walk("walking in", 2, #path)
			o.yaw = v.cam
			stands("3 studs before the closed door", leg("3 studs before the closed door", 3))
			v.zoom = 14
			stands("... zoom 14", leg("... zoom 14", 1.5))
			v.zoom = 10
			o.pos = path[4] - Vector3.new(1.5 * side, 0, -0.8)
			stands("nearer to the door and a wall", leg("nearer to the door and a wall", 3))
			o.pos = path[3] + Vector3.new(0, 0, 1)
			stands("in the corridor's middle", leg("in the corridor's middle", 2.5))
			-- the camera goes all round, slowly and fast, drifts and sways; the player takes small steps: the pets glide out of its
			-- way, none goes away
			local door, home = path[4], v.cam
			local ways = {
				{ "the camera goes round at 1 rad/s", 2 * math.pi, function() v.cam = v.cam + 1 / FPS end },
				{ "the camera goes round at 3 rad/s", 2 * math.pi / 3, function() v.cam = v.cam + 3 / FPS end },
				{ "at the door, the camera drifts at 0.15 rad/s", 5, function(t) o.pos, v.cam = door, home + 0.15 * t end },
				{ "at the door, the camera sways", 4, function(t) v.cam = home + 0.3 * math.sin(t * math.pi / 2) end },
				{ "at the door, small steps left and back", 3, function(t)
					t = t % 1
					o.pos = door + Vector3.new(side * max(0, 4 - abs(t - 0.25) * 16), 0, 0)
				end },
			}
			for _, w in ipairs(ways) do
				local hid, near, sum, n, away = 0, 1e9, 0, 0, 0
				for i = 1, math.floor(w[2] * FPS) do
					w[3](i / FPS)
					runCam(v.cam, v.zoom)
					o.frame()
					away = away + missing(c[2])
					if i % 6 == 0 then
						local h, d = hidden(followers(), runCam(v.cam, v.zoom))
						hid, near, sum, n = max(hid, h), min(near, d), sum + h, n + 1
					end
				end
				local text = fmt("hidden %.0f %% (mean %.1f), camera %.1f, gone %d", hid * 100, sum / n * 100, near, away)
				T.check(hid <= 0.2 and sum / n <= 0.02 and near >= (w[1]:find("3 rad") and 1 or 1.5), name .. w[1] .. ": the pets keep out of its way", text)
				T.check(away == 0, name .. w[1] .. ": ... and none goes away", text)
				T.info("" .. name .. w[1], text)
			end
			v.cam, o.pos = home, path[3] + Vector3.new(0, 0, 1)
			leg("back in the middle", 0.5)
			v.cam = v.cam + math.pi
			o.yaw = v.cam
			stands("... looking back", leg("... looking back", 2.5))
			walk("walking out", #path - 1, 1)
			local back = leg("back in the hall", 3.5)
			local full = true
			for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				full = full and abs(p.Scale - Space.RunScale(Space.Known(c[2][i][1] .. "|" .. c[2][i][2]).Big)) < 0.02
			end
			T.check(full and back.gone == 0 and back.hid <= 0.02 and back.near >= 3, name .. "back in the hall: all three at the run's own size again", back.text)
			LocalPlayer:SetAttribute("InBattle", nil)
			LocalPlayer:SetAttribute("EquippedPets", "")
			KC.advance(1)
		end
		run.free()
	end
	KC.flushErrors("p1 door")
end)

-- out of a bend back into the hall, five times from another moment: the pets keep their order round me in the corridor, so none has to pass
-- another on the way to its side (when two had traded their places there, they kept each other from it for 1.5 s in the hall, and then one
-- went through between my camera and me and was at half its size for as long again: 3 of 6 starts)
S.hc_p1_door_back = guarded("hc_p1_door_back", function()
	local Space = mod("client", "PetSpace")
	local run = realRun("Left", 9)
	local mid = run.mouth + Vector3.new(0, 0, 7.5)
	local path = { run.hall, mid, mid + Vector3.new(run.jog, 0, 0), run.door - Vector3.new(0, 0, 3) }
	local late, line = 0, {}
	for start = 1, 5 do
		KC.advance(0.137 * start)
		for _ = 1, 7 * start do
			math.random()
		end
		LocalPlayer:SetAttribute("InBattle", "D9")
		equip(LocalPlayer, MID, run.hall)
		local o = mover(LocalPlayer, run.hall, math.pi)
		local cam, small, frames = math.pi, 0, 0
		local function step()
			runCam(cam, 10)
			o.frame()
			frames = frames + 1
			for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				if abs(p.Scale - Space.RunScale(Space.Known(MID[i][1] .. "|" .. MID[i][2]).Big)) >= 0.02 then
					small = frames
				end
			end
		end
		local function stand(secs)
			for _ = 1, math.floor(secs * FPS) do
				step()
			end
		end
		local function walk(from, to)
			for i = from, to, from < to and 1 or -1 do
				local a, b = path[from < to and i - 1 or i + 1], path[i]
				local n = math.floor((b - a).Magnitude / 16 * FPS + 0.5)
				o.yaw = math.atan2(a.X - b.X, a.Z - b.Z)
				for k = 1, n do
					o.pos = a:Lerp(b, k / n)
					step()
				end
			end
		end
		stand(1.5)
		walk(2, 4)
		stand(2)
		o.pos = path[4] - Vector3.new(1.5 * (run.jog > 0 and 1 or -1), 0, -0.8)
		stand(2)
		o.pos = path[3] + Vector3.new(0, 0, 1)
		stand(1)
		for _ = 1, 2 * math.pi / 3 * FPS do -- (a look all round)
			cam = cam + 3 / FPS
			step()
		end
		o.pos, cam = path[4], math.pi
		stand(3)
		o.pos = path[3] + Vector3.new(0, 0, 1)
		stand(0.5)
		cam = 0
		o.yaw = cam
		stand(2.5)
		walk(3, 1)
		frames, small = 0, 0
		stand(3.5)
		late, line[start] = max(late, small / FPS), fmt("%.1f", small / FPS)
		LocalPlayer:SetAttribute("InBattle", nil)
		LocalPlayer:SetAttribute("EquippedPets", "")
		KC.advance(1)
	end
	run.free()
	T.check(late <= 2, "p1 door back: in the hall again all three pets are at the run's own size within 2 s, whatever moment they came", table.concat(line, ", ") .. " s")
	T.info("p1 door back", table.concat(line, ", ") .. " s until all three are at the run's own size")
	KC.flushErrors("p1 door back")
end)

-- standing in that hall, a wall beside the outer pet's place: it finds one and stays there (its places just fitted: it ran 53 to 77 studs in 3 s
-- round me, on and on; the cameras are the ones where it did)
S.hc_p1_hall_rest = guarded("hc_p1_hall_rest", function()
	local run = realRun("Left", 9)
	for _, c in ipairs({ { "biggest", BIG, 6, 1 }, { "biggest", BIG, 14, 1 }, { "biggest", BIG, 2, -1 }, { "evolved", MID, 1, 1 }, { "evolved", MID, 15, -1 } }) do
		local cam = c[3] * math.pi / 8
		LocalPlayer:SetAttribute("InBattle", "D9")
		runCam(cam, 10)
		equip(LocalPlayer, c[2], run.hall)
		local o = mover(LocalPlayer, run.hall, cam)
		local prev, path, most, small = {}, {}, 0, 0
		for i = 1, 7 * FPS do
			runCam(cam + (c[4] < 0 and i <= 5 and math.pi or 0), 10) -- (a quick look back mirrors the places: side -1)
			o.frame()
			for j, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				local at = flat(p.Model:GetPivot().Position - o.pos)
				path[j] = (path[j] or 0) + (prev[j] and i > 4 * FPS and (at - prev[j]).Magnitude or 0)
				prev[j], most = at, max(most, path[j])
				small = small + ((i == 7 * FPS and scaleOf(p.Model) < 0.4) and 1 or 0)
			end
		end
		T.check(most <= 8 and small == 0, "p1 hall rest, " .. c[1] .. fmt(", camera %d, side %d: a pet with a wall at its place finds another and stays there, none of them tiny before my camera", c[3], c[4]), fmt("the one that goes farthest %.1f studs in 3 s, %d tiny", most, small))
		LocalPlayer:SetAttribute("InBattle", nil)
		LocalPlayer:SetAttribute("EquippedPets", "")
		KC.advance(1)
	end
	run.free()
	KC.flushErrors("p1 hall rest")
end)

-- the first corner of a bend (review d2's major): no two walls face each other there, and it is no open place either
S.hc_p1_bend = guarded("hc_p1_bend", function()
	local Space = mod("client", "PetSpace")
	for k, kind in ipairs({ "Left", "Right" }) do
		local run = realRun(kind, 5 + k)
		local side = run.jog > 0 and 1 or -1
		local mid = run.mouth + Vector3.new(0, 0, 7.5)
		local along = mid + Vector3.new(run.jog, 0, 0)
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		for _, at in ipairs({ mid, mid + Vector3.new(-2 * side, 0, 1), mid + Vector3.new(2 * side, 0, 1) }) do
			T.check(Space.Tight({}, 0, at, 0, 0, params, {}), "p1 bend, " .. kind .. ": a player first seen standing in the bend's first corner stands in a tight place", tostring(at - mid))
		end
		-- (half a stud from a wall the looks along it start in it: the wall is there all the same)
		local lean, fan, most = mid + Vector3.new(run.jog / 2, 0, 2), {}, 0
		Space.Fan(fan, 0, lean, params)
		for x = -6, 6 do
			most = max(most, Space.Free(fan, lean.X + x, lean.Z))
		end
		T.check(most <= 0.65, "p1 bend, " .. kind .. ": a player half a stud from a wall: a pet beside them has half a stud to it, too", fmt("%.2f", most))
		for _, c in ipairs(kind == "Left" and { { "evolved", MID }, { "small", SMALL } } or { { "biggest", BIG } }) do
			LocalPlayer:SetAttribute("InBattle", "D9")
			runCam(math.pi, 10)
			equip(LocalPlayer, c[2], run.hall)
			local o = mover(LocalPlayer, run.hall, math.pi)
			local name = "p1 bend, " .. kind .. ", " .. c[1] .. ": "
			local v = { cam = math.pi, zoom = 10 }
			local leg, stands = tour(run, name, c[2], o, v)
			-- (the camera comes round behind the player as they walk)
			local function follow()
				v.cam = v.cam + ((o.yaw - v.cam + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-4 / FPS))
			end
			-- standing there: as at the door, and the pets rest (review d2: they ran 80 studs in 6 s round me)
			local function rests(tag)
				leg("(" .. tag .. ", the first seconds)", 2.5)
				local r = leg(tag, 2, nil, nil, function() end)
				stands(tag, r)
				T.check(r.path <= 1.5 and r.steps <= 4, name .. tag .. ": ... they stay where they are, at one size", fmt("%.1f studs, %d size steps in 2 s; ", r.path, r.steps) .. r.text)
			end
			leg("(the hall)", 1.5)
			leg("walking in", (mid - run.hall).Magnitude / 16, run.hall, mid)
			o.yaw = math.pi
			rests("walked in and stopped")
			if c[1] ~= "small" then
				o.pos = mid + Vector3.new(0, 0, 1)
				rests("a stud before the far wall")
				o.pos = mid + Vector3.new(run.jog / 2, 0, 2)
				rests("between the bends, leaning on the far wall")
				o.pos = mid
				leg("walking on", 20 / 16, mid, along, follow)
				leg("(there)", 1)
				leg("walking back", 20 / 16, along, mid, follow)
				rests("walked back and stopped")
				o.yaw = 0
				leg("turning to the hall", 1.5, nil, nil, follow)
				rests("looking to the hall")
				-- the camera all round, slowly: they keep out of its way, in the corridor
				local r = leg("the camera goes round at 0.8 rad/s", 2.5 * math.pi, nil, nil, function()
					v.cam = v.cam + side * 0.8 / FPS
				end)
				T.check(r.hid <= 0.2 and r.sum / r.n <= 0.02 and r.pc <= 0.15 and r.phone <= 0.15 and r.near >= 1.5 and r.gone == 0, name .. "the camera goes round: the pets keep out of its way, the team at most 15 % of the screen", r.text)
				T.check(r.deep / r.n <= 0.15 and r.into <= 2.5, name .. "the camera goes round: ... and do not go through the walls (gliding past the near wall a pet dips into it)", r.text)
			end
			o.yaw = 0
			leg("walking out", (mid - run.hall).Magnitude / 16, mid, run.hall, follow)
			local back = leg("back in the hall", 3.5)
			local full = true
			for i, p in ipairs(PCt.GetFollowerInfo(LocalPlayer)) do
				full = full and abs(p.Scale - Space.RunScale(Space.Known(c[2][i][1] .. "|" .. c[2][i][2]).Big)) < 0.02
			end
			T.check(full and back.gone == 0, name .. "back in the hall: all three at the run's own size again", back.text)
			LocalPlayer:SetAttribute("InBattle", nil)
			LocalPlayer:SetAttribute("EquippedPets", "")
			KC.advance(1)
		end
		run.free()
	end
	KC.flushErrors("p1 bend")
end)

-- the same corner reached any other way than head-on from the hall's middle (review d3's major): waited near the mouth, along the
-- hall's wall, teleported; at every moment of the looks' cycle
S.hc_p1_bend_side = guarded("hc_p1_bend_side", function()
	local Space = mod("client", "PetSpace")
	for k, kind in ipairs({ "Left", "Right" }) do
		local run = realRun(kind, 5 + k)
		local side = run.jog > 0 and 1 or -1
		local m = run.mouth
		local mid = m + Vector3.new(0, 0, 7.5)
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		-- a player who stands at a spot, not first seen there (I = the look's moment): tight in the end?, the changes, rays a second
		local function stood(at, I, secs)
			local q, fan, on, turns, from = { At = 0, I = I }, {}, false, 0, Space.Rays
			for i = 1, secs * FPS do
				local now = i / FPS
				local is = Space.Tight(q, now, at, 0, 0, params, fan)
				if is and Space.Old(fan, now, at) then
					Space.Fan(fan, now, at, params) -- (as PetController does)
				end
				on, turns = is, turns + (is ~= on and 1 or 0)
			end
			return on, turns, (Space.Rays - from) / secs
		end
		local bad, flips, open, most = {}, 0, 0, 0
		for I = 0, 7 do
			for _, off in ipairs({ { 0, 0 }, { 2 * side, 1 }, { -2 * side, 1 }, { 0, -2 }, { 1.5 * side, -1.5 }, { -2.5 * side, 2.5 } }) do
				local on, turns = stood(mid + Vector3.new(off[1], 0, off[2]), I, 3)
				flips = max(flips, turns)
				if not on then
					bad[#bad + 1] = I .. ": " .. off[1] .. "/" .. off[2]
				end
			end
		end
		T.check(#bad == 0, "p1 bend side, " .. kind .. ": a player who stops anywhere in the bend's first corner is in a tight place, whatever they did before", #bad .. " of 48 not: " .. table.concat(bad, ", "))
		for z = -20, 5 do -- (from deep in the hall to the corner)
			local _, turns = stood(m + Vector3.new(0, 0, z), z % 8, 6)
			flips = max(flips, turns)
		end
		T.check(flips <= 1, "p1 bend side, " .. kind .. ": ... it never goes on and off while they stand", tostring(flips))
		for _, at in ipairs({ run.hall, run.hall + Vector3.new(8, 0, -9), run.hall + Vector3.new(-9, 0, 3), m - Vector3.new(0, 0, 6) }) do
			local on, _, rays = stood(at, 2, 6)
			open, most = open + (on and 1 or 0), max(most, rays)
		end
		T.check(open == 0 and most <= 30, "p1 bend side, " .. kind .. ": ... standing in the open hall, by its wall or in its corner is no tight place, and the look for one costs at most 30 rays a second", fmt("%d tight, %.0f rays/s", open, most))
		local c = kind == "Left" and { "evolved", MID } or { "biggest", BIG }
		LocalPlayer:SetAttribute("InBattle", "D9")
		runCam(math.pi, 10)
		equip(LocalPlayer, c[2], run.hall)
		local o = mover(LocalPlayer, run.hall, math.pi)
		local name = "p1 bend side, " .. kind .. ", " .. c[1] .. ": "
		local v = { cam = math.pi, zoom = 10 }
		local leg, stands = tour(run, name, c[2], o, v)
		local WAYS = {
			{ "waited 3 before the mouth", m - Vector3.new(0, 0, 3) },
			{ "waited 5 before it, a little aside", m - Vector3.new(2.5, 0, 5) },
			{ "along the hall's wall", m + Vector3.new(11 * side, 0, -2.5), m - Vector3.new(0, 0, 2.5) },
			{ "teleported a step before it", run.hall, tp = mid - Vector3.new(0, 0, 4) },
			{ "teleported there", run.hall + Vector3.new(4, 0, 0), tp = mid },
		}
		for i, w in ipairs(WAYS) do
			for turn = 1, 4 do
				o.pos, o.yaw, v.cam = w[2], math.pi, math.pi
				for _ = 1, math.floor((2 + turn * 0.25) * FPS) do
					runCam(v.cam, v.zoom)
					o.frame()
				end
				local at = w.tp or w[2]
				for _, to in ipairs({ w[3] or mid, w[3] and mid }) do
					local d = to - at
					for j = 1, math.floor(d.Magnitude / 16 * FPS + 0.5) do
						o.pos, o.yaw = at:Lerp(to, j / math.floor(d.Magnitude / 16 * FPS + 0.5)), math.atan2(-d.X, -d.Z)
						runCam(v.cam, v.zoom)
						o.frame()
					end
					at = to
				end
				o.pos, o.yaw = mid, math.pi
				for _ = 1, FPS / 2 do -- (they get there; from here on the rays count, too)
					runCam(v.cam, v.zoom)
					o.frame()
				end
				local tag = w[1] .. ", moment " .. turn
				stands(tag, leg(tag, 2.5))
				if turn == 1 then
					v.cam = math.pi - side * math.pi / 2
					stands(tag .. ", looking along the cross row", leg(tag .. ", looking along the cross row", 3))
				end
			end
		end
		LocalPlayer:SetAttribute("InBattle", nil)
		LocalPlayer:SetAttribute("EquippedPets", "")
		KC.advance(1)
		run.free()
	end
	KC.flushErrors("p1 bend side")
end)

-- a party of four at the door, three pets each
S.hc_p1_door_party = guarded("hc_p1_door_party", function()
	local Space = mod("client", "PetSpace")
	local run = realRun("Straight", 4)
	local at = run.door - Vector3.new(0, 0, 3)
	local mates = {}
	for i, off in ipairs({ Vector3.new(-3, 0, 0.4), Vector3.new(2.6, 0, -3), Vector3.new(-2, 0, -4) }) do
		mates[i] = { p = Mock.AddPlayer("Mate" .. i, 7720 + i), off = off }
	end
	-- (who takes which place there hangs on the moment they come: three of them, the last one with everybody moving too)
	for turn = 1, 3 do
		local c = { "evolved " .. turn, MID }
		KC.advance(0.37)
		local function put(t)
			for i, m in ipairs(mates) do
				local by = t and Vector3.new(math.sin(t * 1.3 + i * 2) * 1, 0, math.cos(t * 0.9 + i) * 0.7) or Vector3.new()
				Mock.GetRoot(m.p).CFrame = CFrame.new(at + m.off + by) * CFrame.Angles(0, math.pi, 0)
			end
		end
		runCam(math.pi, 10)
		LocalPlayer:SetAttribute("InBattle", "D9")
		equip(LocalPlayer, c[2], at)
		for _, m in ipairs(mates) do
			m.p:SetAttribute("InBattle", "D9")
			equip(m.p, c[2], at + m.off)
		end
		local o = mover(LocalPlayer, at, math.pi)
		local function part(tag, secs, cam, step, still)
			local worst, near, pc, phone, into, seen, rays = 0, 1e9, 0, 0, 0, 1e9, 0
			for i = 1, (secs + 1) * FPS do
				put(step and i / FPS)
				local yaw = math.pi + (i > FPS and cam * (i / FPS - 1) or 0)
				runCam(yaw, 10)
				if i == FPS + 1 then
					rays = Space.Rays
				end
				o.frame()
				if i > FPS and i % 5 == 0 then
					local all = {}
					for _, p in ipairs({ LocalPlayer, mates[1].p, mates[2].p, mates[3].p }) do
						for _, m in ipairs(followers(p)) do
							all[#all + 1] = m
							into = max(into, run.out(m))
						end
					end
					local h, d = hidden(all, runCam(yaw, 10))
					worst, near, seen = max(worst, h), min(near, d), min(seen, #all)
					pc, phone = max(pc, covers(all, 16, 9)), max(phone, covers(all, 844, 390))
				end
			end
			rays = (Space.Rays - rays) / secs
			local name = "p1 door, a party of four, " .. c[1] .. ", " .. tag
			local text = fmt("hidden %.0f %%, screen %.1f / %.1f %%, camera %.1f, wall %.2f, %d of 12 pets drawn, %.0f rays/s", worst * 100, pc * 100, phone * 100, near, into, seen, rays)
			T.check(worst <= (still and 0.02 or 0.2) and max(pc, phone) <= (still and 0.15 or 0.18) and near >= (still and 3.7 or 1.5) and into <= (still and 0.6 or 1.5), name .. ": nobody's pet hides me, all pets together at most 15 % (moving: 18) of the screen", text)
			T.check(seen == 12, name .. ": ... all twelve pets are there", text)
			T.check(rays <= 280, name .. ": ... at most 70 rays a second and player", text)
			T.info(name, text)
		end
		part("(coming together)", 3, 0, false)
		part("standing", 1, 0, false, true)
		if turn == 3 then
			part("the mates step about", 4, 0, true)
			part("my camera goes round at 1 rad/s", 6, 1, false)
		end
		for _, p in ipairs({ LocalPlayer, mates[1].p, mates[2].p, mates[3].p }) do
			p:SetAttribute("InBattle", nil)
			p:SetAttribute("EquippedPets", "")
		end
		KC.advance(1)
	end
	for _, m in ipairs(mates) do
		Mock.RemovePlayer(m.p)
	end
	run.free()
	KC.flushErrors("p1 door party")
end)

----------------------------------------------------------------------------------------------------
S.hc_p1_run_leave = guarded("hc_p1_run_leave", function()
	local walker = Players:GetPlayerByUserId(7711) or Mock.AddPlayer("Walker", 7711)
	local at = Vector3.new(400, 60, 400)
	equip(LocalPlayer, MID, at)
	equip(walker, MID, at + Vector3.new(20, 0, 0))
	local function sizes(player)
		local out = {}
		for i, p in ipairs(PCt.GetFollowerInfo(player)) do
			out[i] = p.Model and scaleOf(p.Model) or 0
		end
		return out
	end
	-- (from high above: a pet near the camera or on its way before the player gets smaller too, hc_p1_door)
	workspace.CurrentCamera.CFrame = CFrame.new(at + Vector3.new(0, 60, 0)) * CFrame.Angles(-math.pi / 2, 0, 0)
	KC.advance(1)
	local free = sizes(LocalPlayer)
	-- frame by frame: the biggest change of a pet's size in one frame, and the last sizes
	local function watch(secs)
		local prev, jump, writes = sizes(LocalPlayer), 0, 0
		for _ = 1, math.floor(secs * FPS) do
			Mock.Step(1 / FPS)
			local s = sizes(LocalPlayer)
			for i = 1, 3 do
				if prev[i] > 0 and s[i] > 0 then
					jump = max(jump, abs(s[i] / prev[i] - 1))
					writes = writes + (s[i] ~= prev[i] and 1 or 0)
				end
			end
			prev = s
		end
		return prev, jump, writes
	end
	local function is(s, want)
		return abs(s[1] - want[1]) < 0.01 and abs(s[2] - want[2]) < 0.01 and abs(s[3] - want[3]) < 0.01
	end
	LocalPlayer:SetAttribute("InBattle", "D9")
	local inRun, j1, writes = watch(2)
	T.check(writes > 6 and writes <= 45, "p1 leave: the size changes in small steps, not every frame (three pets, at most 15 each)", tostring(writes))
	T.check(inRun[1] < free[1] * 0.95 and j1 < 0.12, "p1 leave: in a run the followers shrink without a jump", fmt("%.2f -> %.2f, biggest frame %.0f %%", free[1], inRun[1], j1 * 100))
	-- a restart (Again / Next floor): the run id goes and a new one comes at once
	LocalPlayer:SetAttribute("InBattle", nil)
	local between, j0 = watch(0.5)
	LocalPlayer:SetAttribute("InBattle", "D10")
	local again, j2 = watch(1)
	T.check(is(between, inRun) and is(again, inRun) and max(j0, j2) < 0.02, "p1 leave: Again / Next floor: they stay small, no pumping", fmt("%.2f, biggest frame %.1f %%", again[1], j2 * 100))
	-- a death: a new character, still in the run, then out of it
	Mock.LoadCharacter(LocalPlayer)
	Mock.Teleport(LocalPlayer, at)
	KC.advance(3)
	T.check(is(sizes(LocalPlayer), inRun), "p1 leave: after a death inside the run they are small again", fmt("%.2f", sizes(LocalPlayer)[1]))
	LocalPlayer:SetAttribute("InBattle", nil)
	local out, j3 = watch(3)
	T.check(is(out, free) and j3 < 0.12, "p1 leave: leaving (a win, a loss, Quit) brings their size back without a jump", fmt("%.2f, biggest frame %.0f %%", out[1], j3 * 100))
	-- a friend in the run who leaves it / the game
	local wf = sizes(walker)
	walker:SetAttribute("InBattle", "D9")
	KC.advance(2)
	local ws = sizes(walker)
	T.check(ws[1] < wf[1] * 0.95, "p1 leave: a friend's followers are small in the run on my screen too", fmt("%.2f -> %.2f", wf[1], ws[1]))
	-- a friend's pets keep their places when I turn my camera
	local function there()
		local out = {}
		for i, p in ipairs(PCt.GetFollowerInfo(walker)) do
			out[i] = flat(p.Model:GetPivot().Position)
		end
		return out
	end
	aim(0, 6)
	KC.advance(1.5)
	local from, by = there(), 0
	aim(math.pi / 2, 6)
	KC.advance(1.5)
	for i, v in ipairs(there()) do
		by = max(by, (v - from[i]).Magnitude)
	end
	aim(0)
	T.check(by <= 1, "p1 leave: ... and do not go round them when I turn my camera", fmt("%.2f", by))
	walker:SetAttribute("InBattle", nil)
	KC.advance(3)
	T.check(is(sizes(walker), wf), "p1 leave: ... and big again when the friend leaves it", fmt("%.2f", sizes(walker)[1]))
	walker:SetAttribute("InBattle", "D9")
	KC.advance(0.3)
	if Mock.RemovePlayer then
		Mock.RemovePlayer(walker)
		KC.advance(1)
	end
	-- a fight of another kind right after: the normal battle size
	local f = fight({ Mode = "Ring", Pets = SMALL })
	f:run(1)
	local s = f:mine()[1] and scaleOf(f:mine()[1].Model) or 0
	T.check(abs(s - 1.3) < 0.01, "p1 leave: a Ring fight after the run draws the normal battle size", fmt("%.2f", s))
	f:done()
	KC.flushErrors("p1 run leave")
end)

----------------------------------------------------------------------------------------------------
S.hc_p1_cost = guarded("hc_p1_cost", function()
	equip(LocalPlayer, MID, Vector3.new(400, 60, 400))
	local Space = mod("client", "PetSpace")
	local from = Space.Rays
	local before = #workspace:GetDescendants()
	for _ = 1, 2 * FPS do
		Mock.Step(1 / FPS)
	end
	local walk = Space.Rays - from
	local same = #workspace:GetDescendants() == before
	local f = fight({ Mode = "Raid", Pets = MID })
	f:run(1.5)
	from = Space.Rays
	f:run(2)
	local inFight = Space.Rays - from
	f:done()
	T.check(walk <= 70, "p1 cost: 3 followers in the open: at most 35 rays a second", tostring(walk / 2))
	T.check(inFight <= 70, "p1 cost: a raid's three pets: at most 35 rays a second", tostring(inFight / 2))
	T.check(same, "p1 cost: following makes no instances")
	KC.flushErrors("p1 cost")
end)

return S
