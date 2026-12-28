-- smoke_hc_melee_fix.lua: held-calls lane hc-melee-fix (owner decision 70; .superpowers/held-calls/PLAN_melee1.md sections 2, 3.1 and
-- the gates of section 5, WAVE_hc-melee-fix.md). Client world, the real BattleController / AttackFx / PetPoses / PetBuilder fed by
-- a real BattleSim (10 steps a second, its messages 80 ms late), MESH pets from the committed manifests, moving targets, 60 and
-- 30 frames a second. Nothing of the game is asked how far a bite was: every distance is measured here, on the voxel twin of the
-- drawn mesh (the part build the mesh was made from) laid on the drawn root, and on a boss's own voxels.
--   hc_mf_box       F11: Model:GetBoundingBox / GetExtentsSize turn with the PrimaryPart, as the engine's do
--   hc_mf_bodies    client/PetBodies.lua is what a bake of today's sculpts gives (tools/bake_bodies.py)
--   hc_mf_bite      G1: the mouth meets the target's body (0.5 short .. 0.25 inside on 95 % of the bites on a standing target, 85 %
--                   on a moving one, never worse than 1.5, never through)
--   hc_mf_height    G2: every melee pet at rest 0.55 over the floor, on its paws in the melee move
--   hc_mf_jumps     G3: no frame moves a pet faster than 1.25 x its pose, no unplanned jump over 0.6 stud
--   hc_mf_tempo     G7: a slow pet stands at home at least 0.25 s each beat; the old Strike leap nowhere
--   hc_mf_time      G8: the bite's time is the server's: Melee.In after a fighter's Hit, on the Hit of a computer pet's Windup
--   hc_mf_grown     a Rally's bigger pet (x 1.28, evolved forms) stands on the floor and bites the skin too, grown and back at its size
--   hc_mf_cost      G10: no Instance made while pets dash; a mesh body is never measured from its parts
--   hc_mf_fx_bite   G4 (F4, F5)  the burst at the mouth on the bite, nothing on the enemy before the pet
--   hc_mf_fx_looks  G4 for every element x rarity (the owner, about the ice spikes: "fix it"), small enemy and boss, my bites and the
--                   enemy's: every DRAWN piece is watched on every frame: none away from the pet before the bite, the claws / spikes
--                   there on it, none born in the biter or behind its nose, what stands on the floor never slides, the trail is on the pet
--   hc_mf_fx_twist  F5           a Double strike's and a Thorns' sparks at the teeth
--   hc_mf_fx_hp     G5 (F6)      the enemy's HP falls on the bite, a boss's in a crowd too
--   hc_mf_fx_fall   F6           a pet knocked out by a bite falls on the bite, not before; its number with it
--   hc_mf_fx_raid   G9 (F7)      eight pets on a boss, and a crowd with ranged pets and a double strike in it: every bite on its own time
--   hc_mf_fx_crowd  G6 (F10)     eight pets on a boss: whole-body flashes, floor marks, pieces of my bite; alone 10 pieces at most too
-- lane hc-melee-swoop (owner decision 79, WAVE_hc-melee-swoop.md): Swoop, the one melee look. The gates above are its gates too
--   hc_ms_curve     a small pet dives in a curve, a big heavy one low and flat; one rule by body size; no part of it in the floor
--   hc_ms_hit       the snap into the bite, the dead stop on the body, the enemy's jolt (by who bites whom), never before the teeth
--   hc_ms_view      a dive never covers the trainer, fills the picture or leaves a 10-stud corridor
--   hc_ms_rooms     a dungeon room with two or three enemies: no judder
--   hc_ms_walkin    the walk to the first enemy: never thrown about, also past or through its trainer
--   hc_ms_cast      a bite during the pet's own special draws nothing on an enemy the pet is far from
--   hc_ms_cover     eight pets, Double strike, Thorns, fast biting, 30 fps, 200 ms, Graphics Low: the same rules
-- Plain Lua 5.1 syntax only; deterministic (fixed teams and seeds, the mock clock).

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local S = {}
if game:GetService("RunService"):IsServer() then
	return S
end
local KC = _G.KC
local LP = game:GetService("Players").LocalPlayer
local ME = LP.UserId
local V3 = Vector3.new
local fmt, abs, max, min, floor, sqrt, huge = string.format, math.abs, math.max, math.min, math.floor, math.sqrt, math.huge
local FLOOR = 200

local function mod(top, rest)
	local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
	local ok, r = pcall(require, inst)
	return ok and type(r) == "table" and r or nil
end
local PB, PC, BB, BS, Config = mod("shared", "PetBuilder"), mod("shared", "PetCatalog"), mod("shared", "BossBuilder"), mod("shared", "BattleSim"), mod("shared", "Config")
local BCat, PP = mod("shared", "BattleCatalog"), mod("shared", "PetPoses")
local M = Config.Battle.Feel.Melee

-- the melee pets of the catalog (a new one is covered by itself)
local function meleePets()
	local out = {}
	for _, d in ipairs(PC.Pets) do
		local st = BCat.UnitStats(d, 20, "Normal", { Evo = 0 })
		if st and not st.Ranged then
			out[#out + 1] = d.Id
		end
	end
	return out
end

local function flat(v)
	return V3(v.X, 0, v.Z)
end

----------------------------------------------------------------------------------------------------
-- the mesh pets (the committed manifests as templates, like tools/film_dump.lua)
----------------------------------------------------------------------------------------------------
local function installMeshes(list)
	local ML = mod("shared", "MeshLibrary")
	ML._Reset()
	PB.ClearCache()
	local root = Instance.new("Folder")
	root.Name = "MeleeFixMeshes"
	root.Parent = game:GetService("ReplicatedStorage")
	local ids, keys = {}, {}
	for _, e in ipairs(list) do
		for _, detail in ipairs({ "High", "Low" }) do
			for _, k in ipairs(PB.MeshKeys(PC.Get(e[1]), { Detail = detail, Evolved = e[2] > 0 and e[2] or nil }) or {}) do
				if not ids[k] then
					keys[#keys + 1] = k
					ids[k] = 7300000 + #keys
				end
			end
		end
	end
	-- (the effects' own meshes, the claws and spikes: without them an effect plays with its textures alone and no check sees a spike)
	local folder = Mock.GetPath(ROOTS.shared .. "/MeshManifests")
	for _, m in ipairs(folder:GetChildren()) do
		if m.Name:match("^vfx_") and not ids[m.Name] then
			keys[#keys + 1] = m.Name
			ids[m.Name] = 7300000 + #keys
		end
	end
	ML._Configure({ Root = root, Ids = ids, RetryDelays = { 0.05 } })
	for _, k in ipairs(keys) do
		local m = folder:FindFirstChild(k)
		local man = m and require(m)
		if man then
			local w = Instance.new("Model")
			for _, p in ipairs(man.Parts) do
				local part = Instance.new("MeshPart")
				part.Name = p.Name
				part.Size = V3(p.Size[1], p.Size[2], p.Size[3])
				part.CFrame = CFrame.new(p.Center[1], p.Center[2], p.Center[3])
				part.Parent = w
			end
			local tpl = ML._Fit(k, w)
			if tpl then
				tpl:SetAttribute("ML_Status", "ready")
				tpl.Parent = root
			end
		end
	end
	ML.Start()
	Mock.Advance(3)
	local n = 0
	for _, k in ipairs(keys) do
		n = n + (ML.IsReady(k) and 1 or 0)
	end
	return function()
		ML._Reset()
		PB.ClearCache()
		root:Destroy()
	end, n, #keys
end

----------------------------------------------------------------------------------------------------
-- measuring: boxes { r, u, l, p, hx, hy, hz } in a frame
----------------------------------------------------------------------------------------------------
local LIMBS = { ArmL = true, ArmR = true, WingL = true, WingR = true, TierCrown = true }
local function boxesOf(model, inv, k)
	local out = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("PB_G") == nil and d.Name ~= "ShieldCube" and not LIMBS[d.Parent.Name] then
			local c, s = inv * d.CFrame, d.Size
			out[#out + 1] = { r = c.RightVector, u = c.UpVector, l = c.LookVector, p = c.Position * k, hx = s.X / 2 * k, hy = s.Y / 2 * k, hz = s.Z / 2 * k }
		end
	end
	return out
end
-- the voxel twin of a pet's body mesh: no wings, no accessory (meshes of their own; an evolved form is one mesh)
local function twinModel(def, evo, detail)
	local bare, look = {}, {}
	for k, v in pairs(def.Look or {}) do
		look[k] = v
	end
	if evo == 0 then
		look.Accessory, look.Wings = nil, nil
	end
	for k, v in pairs(def) do
		bare[k] = v
	end
	bare.Look = look
	return PB.Build(bare, { Parts = true, NoFx = true, Detail = detail, Scale = 1, Evolved = evo > 0 and evo or nil })
end
-- its boxes at PB_Scale 1
local twins = {}
local function twin(key, evo, detail)
	local id = key .. "|" .. evo .. "|" .. detail
	if not twins[id] then
		local m = twinModel(PC.Get(key), evo, detail)
		twins[id] = boxesOf(m, m:GetPivot():Inverse(), 1 / (m:GetAttribute("PB_Scale") or 1))
		m:Destroy()
	end
	return twins[id]
end
-- the world boxes of a twin on the root frame `cf` at PB_Scale k
local function placed(list, cf, k)
	local out = {}
	for i, b in ipairs(list) do
		out[i] = { r = cf:VectorToWorldSpace(b.r), u = cf:VectorToWorldSpace(b.u), l = cf:VectorToWorldSpace(b.l), p = cf * (b.p * k), hx = b.hx * k, hy = b.hy * k, hz = b.hz * k }
	end
	return out
end
local function lowest(list)
	local lo, hi = huge, -huge
	for _, b in ipairs(list) do
		local h = abs(b.r.Y) * b.hx + abs(b.u.Y) * b.hy + abs(b.l.Y) * b.hz
		lo, hi = min(lo, b.p.Y - h), max(hi, b.p.Y + h)
	end
	return lo, hi
end
-- the front-most point of the boxes along `dir`
local function mouthOf(list, dir)
	local best, at = -huge, nil
	for _, b in ipairs(list) do
		local a, c, e = b.r:Dot(dir), b.u:Dot(dir), b.l:Dot(dir)
		local d = b.p:Dot(dir) + abs(a) * b.hx + abs(c) * b.hy + abs(e) * b.hz
		if d > best then
			best = d
			local function s(v)
				return abs(v) < 0.02 and 0 or (v > 0 and 1 or -1)
			end
			at = b.p + b.r * (s(a) * b.hx) + b.u * (s(c) * b.hy) + b.l * (s(e) * b.hz)
		end
	end
	return at
end
-- from point `m` along `dir` to the first surface of the boxes inside a 1.2-stud square round it (minus = the point is past
-- it); nil = nothing there
local function gapTo(list, m, dir)
	local lat = V3(-dir.Z, 0, dir.X)
	local best = nil
	for _, b in ipairs(list) do
		local reach = b.hx + b.hy + b.hz + 1
		local rel = b.p - m
		if abs(rel:Dot(lat)) < reach and abs(rel.Y) < reach then
			for i = -2, 2 do
				for j = -2, 2 do
					local o = m + lat * (0.3 * i) + V3(0, 0.3 * j, 0) - b.p
					local t0, t1 = -huge, huge
					for ax = 1, 3 do
						local v = (ax == 1 and b.r) or (ax == 2 and b.u) or b.l
						local h = (ax == 1 and b.hx) or (ax == 2 and b.hy) or b.hz
						local a, d = o:Dot(v), dir:Dot(v)
						if abs(d) < 1e-6 then
							if abs(a) > h then
								t0, t1 = 1, 0
							end
						else
							local p, q = (-h - a) / d, (h - a) / d
							t0, t1 = max(t0, min(p, q)), min(t1, max(p, q))
						end
					end
					if t1 >= t0 and (not best or t0 < best) then
						best = t0
					end
				end
			end
		end
	end
	return best
end

-- the first contact of two bodies along `dir`: over a grid of lines 0.3 stud apart, 0.6 to either side of `m`, from the biter's own
-- front surface to the target's first one, the least of them (minus = that deep in it); nil = they pass each other. For a big
-- pet whose brow passes over a small one's head while its nose meets it
local function contact(mine, his, m, dir)
	local lat = V3(-dir.Z, 0, dir.X)
	local back = m - dir * 60
	local lo0, hi0 = lowest(mine)
	local lo1, hi1 = lowest(his)
	local function first(list, o, way)
		local best = nil
		for _, b in ipairs(list) do
			local q = o - b.p
			local t0, t1 = -huge, huge
			for ax = 1, 3 do
				local v = (ax == 1 and b.r) or (ax == 2 and b.u) or b.l
				local h = (ax == 1 and b.hx) or (ax == 2 and b.hy) or b.hz
				local a, d = q:Dot(v), way:Dot(v)
				if abs(d) < 1e-6 then
					if abs(a) > h then
						t0, t1 = 1, 0
					end
				else
					local p, r = (-h - a) / d, (h - a) / d
					t0, t1 = max(t0, min(p, r)), min(t1, max(p, r))
				end
			end
			if t1 >= t0 and (not best or t0 < best) then
				best = t0
			end
		end
		return best
	end
	local best = nil
	local y = max(lo0, lo1) + 0.15
	while y < min(hi0, hi1) do
		for i = -2, 2 do
			local o = V3(back.X, y, back.Z) + lat * (0.3 * i)
			local t = first(his, o, dir)
			local s = t and first(mine, o + dir * 120, -dir)
			if s then
				local g = t - (120 - s)
				best = best and min(best, g) or g
			end
		end
		y = y + 0.3
	end
	return best
end

-- how far point `m` is from the nearest of the boxes, whichever way (0 = in one)
local function nearest(list, m)
	local best = huge
	for _, b in ipairs(list) do
		local q = m - b.p
		local x, y, z = max(0, abs(q:Dot(b.r)) - b.hx), max(0, abs(q:Dot(b.u)) - b.hy), max(0, abs(q:Dot(b.l)) - b.hz)
		best = min(best, sqrt(x * x + y * y + z * z))
	end
	return best
end

----------------------------------------------------------------------------------------------------
-- one fight. o = { tag, mode, my, myEvo, foe, foeEvo, foeLevel, foes, boss, allies, speed, start, foeZ, trainer, fps, secs,
-- delay, still (the enemy does not walk or strike), angle (where round the enemy my pet starts), grow (my pet is that much bigger from
-- second 2 to second 5, as AttackFx's setAuraScale does it), deaf (no Windup ever comes: a player who joined in mid-fight),
-- twist ("Double": my pet has the unicorn's special, "Thorns": the enemy raises its shield), castAt (my pet's special is pressed from this second
-- on, every 1.7 s), half (a corridor: its walls stand that far to each side), looks (each unit's melee effects go through this list of { Element, Rarity, Stage }, one a bite), watch (its drawn pieces are written
-- down), mortal (the enemy can be knocked out), low (Graphics Low), zoom / pitch (the player's camera, studs behind the trainer / deg down on
-- them: the game's own camera stands there in the fight; without it it is out of the picture) }
-- -> { units = { [id] = { key, evo, side, mine, k, frames = { { t, cf, base, name, p, state, hp } } } }, dashes, plays, flash .. }
----------------------------------------------------------------------------------------------------
local kept = {}
-- where the player's camera stands (a run: DungeonController's shoulder camera), looking down the attack line
local function cameraOf(o, tr)
	local dungeon, pitch = o.mode == "Dungeon", math.rad(o.pitch or 14)
	local back = V3(0, math.sin(pitch), math.cos(pitch))
	local eye = V3(dungeon and 1.4 or 0, 1.5 + (dungeon and 0.35 or 0), 0) + back * (o.zoom or (dungeon and 10 or 12.5))
	local cf = CFrame.lookAt(eye, eye - back)
	return CFrame.new(tr) * CFrame.Angles(0, o.front and math.pi or 0, 0) * cf -- (front: the player looks at their own front)
end
local function fight(o)
	if kept[o.tag] then
		return kept[o.tag]
	end
	local BC, AF = mod("client", "Controllers/BattleController"), mod("client", "Controllers/AttackFx")
	local list = { { o.my, o.myEvo or 0 } }
	for _, a in ipairs(o.allies or {}) do
		list[#list + 1] = a
	end
	if o.foe then
		list[#list + 1] = { o.foe, o.foeEvo or 0 }
	end
	local undo, ready, total = installMeshes(list)
	T.check(ready == total and total > 0, "mf " .. o.tag .. ": (setup) every pet is a mesh pet", fmt("%d of %d meshes", ready, total))
	AF.SetQuality(o.low and "Low" or "High")
	math.randomseed(13)
	local id = "mf_" .. o.tag
	local function pets(key, evo, train)
		return { { Key = key, PetId = key, Level = o.level or 60, Evo = evo or 0, Tier = "Normal", Slot = 1, Train = train } }
	end
	local teams = { { Owner = ME, Side = 1, Pets = pets(o.my, o.myEvo, o.speed and { Speed = o.speed, Physique = 0, Ability = 0, Defense = 0 } or nil), Auto = false } }
	for i, a in ipairs(o.allies or {}) do
		teams[#teams + 1] = { Owner = 100 + i, Side = 1, Name = "Friend " .. i, Auto = false, Pets = pets(a[1], a[2]) }
	end
	if o.mode == "Duel" then
		local fp = pets(o.foe, o.foeEvo)
		fp[1].NoSpecial, fp[1].Level = o.twist ~= "Thorns", o.foeLevel or fp[1].Level
		teams[#teams + 1] = { Owner = "npc", Side = 2, Npc = true, Specials = o.twist == "Thorns", Pets = fp }
	end
	local sim = assert(BS.new({ Mode = o.mode, Seed = o.seed or 13, Id = id, TimeLimit = 300, Teams = teams, Boss = o.boss, RaidTier = o.boss and "Mid" or nil }))
	if o.mode == "Dungeon" then
		local spawn = {}
		for i = 1, o.foes or 1 do
			spawn[i] = { Key = o.foe, PetId = o.foe, Level = o.foeLevel or 20, Evo = o.foeEvo or 0, Wild = true, NoSpecial = true, Slot = i }
		end
		sim:SpawnEnemies(spawn, { Wave = 1, Anchor = { 0, 0 } })
	end
	local foeZ = o.foeZ or 0
	for i, tm in ipairs(sim.teams) do
		local f = tm.fighter
		if f and type(tm.owner) == "number" then
			local k = (i == 1) and 0 or ((i % 2 == 0) and 1 or -1) * floor(i / 2)
			local a = k * 0.42 * (o.wide or 1) + (o.angle or 0)
			f.x, f.z = math.sin(a) * (o.start or 34), foeZ + math.cos(a) * (o.start or 34)
			f.px, f.pz = f.x, f.z
			tm.wantX, tm.wantZ = f.x, f.z
		end
	end
	for _, u in ipairs(sim.units) do
		if o.twist == "Double" and u.side == 1 then
			-- what a fused pet has: this body and bite, the other parent's special (as tools/film_dump.lua)
			local special = PC.Get("candy_unicorn").Special
			u.special, u.specialKind, u.formName = special, special.Kind, nil
		end
	end
	local n2 = 0
	for _, u in ipairs(sim.units) do
		if u.side == 2 then
			n2 = n2 + 1
			u.x, u.z = floor(n2 / 2) * 4 * (n2 % 2 == 0 and 1 or -1), foeZ
			u.px, u.pz = u.x, u.z
		end
	end
	local function hold()
		for _, u in ipairs(sim.units) do
			-- (nobody falls: the bites are the subject; the damage itself is the sim's)
			if not (o.mortal and u.side == 2) then
				u.maxHp, u.hp = max(u.maxHp, 1e6), max(u.hp, 9e5)
			end
			-- (a special only where it is the subject: the Double strike's, the Thorns shield's, a pressed one of my pet)
			u.meter = (((o.twist == "Double" or o.castAt) and u.side == 1) or (o.twist == "Thorns" and u.side == 2)) and 100 or 0
			if u.side == 2 and u.attacks then
				for _, e in ipairs(u.attacks) do
					e.nextAt = huge -- (no area attack of a boss)
				end
			end
			if u.wavesDone then
				for i = 1, 12 do
					u.wavesDone[i] = true
				end
			end
			if o.still and u.side == 2 then
				u.nextAttack, u.moveSpeed = huge, 0
			end
		end
		for _, tm in ipairs(sim.teams) do
			tm.elementReadyAt = huge
		end
	end
	hold()
	local p = sim:Describe()
	p.BattleId = id
	p.Zone = { CFrame = CFrame.new(0, FLOOR, 0), Size = V3(p.Zone.X, 30, p.Zone.Z), X = p.Zone.X, Z = p.Zone.Z }
	p.Names = { [tostring(ME)] = LP.Name }
	for i = 1, #(o.allies or {}) do
		p.Names[tostring(100 + i)] = "Friend " .. i
	end
	p.Side, p.Spectator, p.T = 1, false, sim:Time()
	if o.mode == "Raid" then
		p.Raid = { Tier = "Mid", Pocket = false, BossId = o.boss }
	elseif o.mode == "Dungeon" then
		p.Dungeon = { Floor = 2, Room = 1, Wave = 1, Waves = 3, Name = "Ember Hall", Element = "Flame" }
	end
	local team = sim:TeamOf(ME)
	p.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed, Cooldowns = { Element = 0, Dash = 0, Swap = 0, Buff = {} } }
	local ground = Instance.new("Part")
	ground.Name, ground.Anchored, ground.Size, ground.CFrame = "MeleeFixFloor", true, V3(400, 2, 400), CFrame.new(0, FLOOR - 1, 0)
	ground.Parent = workspace
	local walls = {}
	for _, x in ipairs(o.half and { -o.half - 1, o.half + 1 } or {}) do -- (a corridor's walls: the pets' places keep out of them, client/PetSpace)
		local w = Instance.new("Part")
		w.Name, w.Anchored, w.Size, w.CFrame = "MeleeFixWall", true, V3(2, 30, 120), CFrame.new(x, FLOOR + 15, 0)
		w.Parent = workspace
		walls[#walls + 1] = w
	end
	local root = Mock.GetRoot(LP)
	local at = o.trainer or { 18, 9 }
	local trainer = V3(at[2], FLOOR + 3, foeZ + at[1])
	local cam = workspace.CurrentCamera
	local camWas = cam.CFrame
	local function seat()
		root.CFrame = CFrame.lookAt(trainer, V3(trainer.X, trainer.Y, trainer.Z - 10))
		cam.CFrame = cameraOf(o, trainer) -- (always its own: without a zoom it was the one the last scenario had left, and the pets' places go by it)
	end
	seat()
	LP:SetAttribute("InBattle", id)
	KC.toClient("BattleState", "Start", p, id)

	local log = { o = o, units = {}, dashes = {}, plays = {}, flash = {}, pops = {}, emits = {}, fps = o.fps or 60, bossTint = 0, bossFrames = 0, marks = 0, marksPlanned = 0, discs = {}, turn = {}, seenEmits = 0 }
	local bases, posed = {}, {}
	-- spies: they only write down what the client does
	local rDash, rPlay, rPose = AF.Dash, AF.Play, AF.Pose
	AF.Dash = function(unit, src, tgt, landAt, now, opts)
		local st = AF.DashState(unit)
		local r = rDash(unit, src, tgt, landAt, now, opts)
		log.dashes[#log.dashes + 1] = { unit = unit, to = tgt and tgt.Unit, land = landAt, now = now, ok = r, state = st, mine = opts and opts.Mine }
		return r
	end
	AF.Play = function(c)
		local from = type(c.From) == "table" and c.From.Unit
		local look = nil
		if o.looks and c.Attack == "Melee" and not c.Twist and from then
			local n = (log.turn[from] or 0) + 1
			log.turn[from] = n
			look = o.looks[(n - 1) % #o.looks + 1]
			c.Element, c.Rarity, c.Stage = look[1], look[2], look[3]
		end
		local r = rPlay(c)
		local e = { t = os.clock(), unit = type(c.From) == "table" and c.From.Unit, attack = c.Attack, twist = c.Twist, due = c.DueAt, dashed = c.Dashed == true, ok = r, look = look, crowd = c.Crowd }
		local live = AF._Live()
		local eff = r and live[#live] or nil
		e.t0 = eff and eff.Start or e.t
		e.items = {} -- (copied: a finished effect gives its pieces back)
		for i, it in ipairs(eff and eff.Items or {}) do
			local x = { kind = it.Kind, t0 = eff.Start + (it.T0 or 0), t1 = eff.Start + (it.T1 or 0), em = it.Kit and it.Kit.Em, d = it.D or 0, it = it, id = it.Layer and it.Layer.Id or (it.Kind == "Solid" and "Core") or it.Kind,
				floor = it.TR ~= nil or it.Flat == true or it.Kind == "Disc" }
			e.items[i] = x
			if x.kind == "Disc" and x.d >= 3 then
				log.discs[#log.discs + 1] = x
			end
		end
		log.plays[#log.plays + 1] = e
		return r
	end
	AF.Pose = function(unit, base, ...)
		bases[unit], posed[unit] = base, os.clock()
		return rPose(unit, base, ...)
	end
	local Fx = BC._Fx
	local rFlash, rPop = Fx.Flash, Fx.Pop
	-- (watch) one drawn piece of a bite in this frame: where it is, how near the biter's body, in it or not
	local frameBoxes, frameAt = {}, -1
	local function biterBoxes(u, now)
		if frameAt ~= now then
			frameBoxes, frameAt = {}, now
		end
		if not frameBoxes[u.id] then
			frameBoxes[u.id] = placed(twin(u.key, u.evo, u.detail), u.last.cf, u.k * u.last.grown)
		end
		return frameBoxes[u.id]
	end
	local function see(e, x, at, now, u)
		-- (hc-melee-swoop, owner decision 79 task 3: nothing on the enemy before the bite; it was L - 0.08 s. On the pet, its streak and the glow at
		-- its mouth, or within 1.5 studs of it, is no piece on the enemy)
		local early = now < e.due - 1e-3
		if not x.first or early or x.rides then
			local boxes = biterBoxes(u, now)
			local off = nearest(boxes, at)
			if not x.first then
				local inside = false
				for _, b in ipairs(boxes) do
					local q = at - b.p
					if abs(q:Dot(b.r)) < b.hx - 0.05 and abs(q:Dot(b.u)) < b.hy - 0.05 and abs(q:Dot(b.l)) < b.hz - 0.05 then
						inside = true
						break
					end
				end
				x.first = { t = now, at = at, off = off, inside = inside }
			end
			if early and not x.rides and (off > 1.5 or x.kind == "Solid" or x.kind == "Beam") then
				x.early = x.early or { lead = e.due - now, off = off }
			end
			x.far = max(x.far or 0, now <= e.due and off or 0)
		end
		if x.floor and x.last and now - x.lastT < 0.1 and not (x.it.Axis and x.it.Spot) then
			x.slide = max(x.slide or 0, flat(at - x.last).Magnitude)
		end
		x.last, x.lastT = at, now
		if x.floor and now >= e.due + 0.02 and not x.at then
			x.at = at
		end
		if now >= e.due - 1e-6 and not x.onL then
			x.onL = now
		end
	end
	local function watch(now)
		for i = #log.plays, 1, -1 do
			local e = log.plays[i]
			local u = e.unit and log.units[e.unit]
			if now - e.t > 1.9 then
				break
			end
			if e.attack == "Melee" and not e.twist and e.ok and e.due and u and u.last and u.last.t == now and now <= e.due + 1.4 then
				for _, x in ipairs(e.items) do
					local it, kit = x.it, x.it.Kit
					x.rides = x.kind == "Trail" or (x.kind == "Emitter" and x.id == "Trail")
					if kit then
						if x.kind == "Solid" and kit.Root.Transparency < 0.97 then
							see(e, x, kit.Root.CFrame.Position, now, u)
						elseif x.kind == "Beam" and kit.Beam.Enabled then
							see(e, x, kit.Root.CFrame.Position:Lerp(kit.H1.CFrame.Position, 0.5), now, u)
						elseif x.kind == "Trail" and kit.Trail.Enabled then
							see(e, x, kit.Root.CFrame.Position, now, u)
						elseif x.kind == "Light" and kit.Light.Enabled and kit.Light.Brightness > 0.05 then
							see(e, x, kit.Root.CFrame.Position, now, u)
						elseif x.kind == "Disc" and ((it.Soft and kit.Img.ImageTransparency or kit.Root.Transparency) < 0.97) then
							see(e, x, kit.Root.CFrame.Position, now, u)
						end
						if x.kind == "Emitter" then
							for q = log.seenEmits + 1, #log.emits do
								local m = log.emits[q]
								if m.em == kit.Em then
									local was = x.first
									see(e, x, m.at, now, u)
									x.fired = x.fired or m.t
									if not was then
										x.first.t = m.t
									end
								end
							end
						end
					end
				end
			end
		end
		log.seenEmits = #log.emits
	end
	Fx.Flash = function(u, ...)
		log.flash[#log.flash + 1] = { t = os.clock(), unit = u and u.id }
		return rFlash(u, ...)
	end
	Fx.Pop = function(u, ...)
		log.pops[#log.pops + 1] = { t = os.clock(), unit = u and u.id, dmg = select(6, ...) or 0 }
		return rPop(u, ...)
	end
	Mock.OnEmit = function(em, count)
		local h = em.Parent
		if h and (count or 1) > 0 then
			log.emits[#log.emits + 1] = { t = os.clock(), em = em, at = h:IsA("Attachment") and h.WorldPosition or h.Position }
		end
	end

	-- a bite in the frame it lands: measured now (a boss moves its body on)
	local function measure(d, now)
		local a, v = log.units[d.unit], log.units[d.to]
		if not (a and v and a.last and v.last and a.last.t == now and v.last.t == now) then
			return
		end
		if a.last.name == "Cast" or v.last.down then
			d.other = a.last.name == "Cast" and "cast" or "down" -- (hc-melee-swoop: its pet casts its special just then (hc_ms_cast), or the enemy is falling already)
			return
		end
		local mine = placed(twin(a.key, a.evo, a.detail), a.last.cf, a.k * a.last.grown)
		local his = v.boss and boxesOf(v.model, CFrame.new(), 1) or placed(twin(v.key, v.evo, v.detail), v.last.cf, v.k * v.last.grown)
		local way = flat(v.last.cf.Position - (a.last.base or a.last.cf.Position))
		local dir = way.Magnitude > 0.05 and way.Unit or a.last.cf.LookVector
		local m = mouthOf(mine, dir)
		local _, hi = lowest(his)
		d.mouth, d.gap, d.over, d.feet, d.off = m, gapTo(his, m, dir), m.Y - hi, lowest(mine) - FLOOR, nearest(his, m)
		-- the front-most point is short of what it looks at, passes over it, or stands beside something ahead of it: the first touch of
		-- the two bodies tells (a brow at an overhanging belly, the nose under a passing brow, two muzzles side by side)
		if not d.gap or d.gap > 0.5 or d.gap < -0.25 then
			local c = contact(mine, his, m, dir)
			if not d.gap or (c and c <= 0.5 and c >= -0.25) then
				d.gap, d.brow = c, true
			end
		end
		d.through = (v.last.cf.Position - a.last.cf.Position):Dot(dir) < 0
		d.rest, d.boxes, d.dir, d.his = way.Magnitude, mine, dir, his
		-- a moving target: it walks, or it is on a run of its own
		local n = #v.frames
		local speed = n > 8 and flat(V3(v.frames[n].x, 0, v.frames[n].z) - V3(v.frames[n - 8].x, 0, v.frames[n - 8].z)).Magnitude * log.fps / 8 or 0
		d.moving = speed > 1 or v.last.state ~= "out"
	end

	local ok, err = pcall(function()
		local fps = log.fps
		local queue, last, nextStep = {}, {}, 0
		for i = 1, floor((o.secs or 8) * fps + 0.5) do
			local el = (i - 1) / fps
			if el >= nextStep - 1e-6 then
				nextStep = nextStep + 0.1
				hold()
				if o.castAt and el >= (log.castNext or o.castAt) and sim:Command(ME, "Special") == true then
					log.casts, log.castNext = (log.casts or 0) + 1, el + 1.7
				end
				sim:Command(ME, "Move", trainer.X, trainer.Z)
				local evs = sim:Step(0.1)
				local snap = sim:SnapshotDelta(last)
				snap.BattleId = id
				queue[#queue + 1] = { el + (o.delay or 0.08), evs, snap }
			end
			while queue[1] and queue[1][1] <= el + 1e-6 do
				local q = table.remove(queue, 1)
				for n = o.deaf and #q[2] or 0, 1, -1 do
					if q[2][n].type == "Windup" then
						table.remove(q[2], n)
					end
				end
				if #q[2] > 0 then
					KC.toClient("BattleState", "Events", q[2], id)
				end
				KC.toClient("BattleState", "Snapshot", q[3], id)
			end
			seat()
			local k = o.grow and ((el >= 2 and el < 5) and o.grow or 1)
			if k and k ~= (log.k or 1) then
				log.k = k
				local id = sim.teams[1].fighter.id
				BC._Unit(id).model:SetAttribute("AuraScale", k)
				AF.Hooks.AuraScale(id, k)
			end
			Mock.Step(1 / fps)
			local now = os.clock()
			local marks, planned = 0, 0
			for _, x in ipairs(log.discs) do
				local kit = x.it.Kit
				planned = planned + ((now >= x.t0 and now < x.t1) and 1 or 0)
				-- (what is on the screen: a mark that made room for a newer one is gone)
				marks = marks + ((kit and now >= x.t0 and now < x.t1 and (x.it.Soft and kit.Img.ImageTransparency or kit.Root.Transparency) < 0.99) and 1 or 0)
			end
			log.marks, log.marksPlanned = max(log.marks, marks), max(log.marksPlanned, planned)
			for _, su in ipairs(sim.units) do
				local u = BC._Unit(su.id)
				if u and u.model and u.root and not u.parked and not u.hidden then
					local e = log.units[su.id]
					if not e then
						e = { id = su.id, key = u.info and u.info.key, evo = u.evo or 0, mine = u.mine, boss = u.isBoss, k = u.pbScale or 1, model = u.model, detail = u.detail or "Low",
							interval = su.interval, frames = {} }
						e.feet = not u.isBoss and AF.FeetOf(u.model) or nil
						e.size0 = u.model:GetScale()
						log.units[su.id] = e
					end
					if u.isBoss then
						log.bossFrames = log.bossFrames + 1
						if u.flash and u.flash.hl.Enabled and u.flash.hl.FillTransparency < 0.97 then
							log.bossTint = log.bossTint + 1
						end
					end
					local gu = BC.GetUnit(su.id)
					e.last = { t = now, cf = u.isBoss and u.model:GetPivot() or u.root.CFrame,
						base = posed[su.id] == now and bases[su.id] or nil, -- (an idle pet is posed every other frame)
						grown = u.model:GetScale() / e.size0, name = gu and gu.Pose, p = gu and gu.PoseP, state = AF.DashState(su.id), dash = select(2, AF.DashState(su.id)), hp = u.hp, down = u.state == BS.States.Down or u.koAt ~= nil and now >= u.koAt, x = u.x, z = u.z }
					e.frames[#e.frames + 1] = e.last
				end
			end
			if o.watch then
				watch(now)
			end
			for _, d in ipairs(log.dashes) do
				if d.ok and not d.at and now >= d.land - 1e-6 then
					d.at = now
					measure(d, now)
				end
			end
		end
	end)
	log.t1 = os.clock()
	AF.Dash, AF.Play, AF.Pose = rDash, rPlay, rPose
	Fx.Flash, Fx.Pop = rFlash, rPop
	Mock.OnEmit = nil
	KC.toClient("BattleState", "End", { BattleId = id, Mode = o.mode, Outcome = "Left", Won = false, Spectator = false, Reason = "Left" }, id)
	LP:SetAttribute("InBattle", nil)
	KC.advance(6)
	if BC.HideResult then
		pcall(BC.HideResult)
	end
	KC.advance(0.2)
	AF.SetQuality("High")
	cam.CFrame = camWas
	ground:Destroy()
	for _, w in ipairs(walls) do
		w:Destroy()
	end
	undo()
	T.check(ok, "mf " .. o.tag .. ": the fight runs", tostring(err))
	log.trainer = trainer
	kept[o.tag] = log
	return log
end

----------------------------------------------------------------------------------------------------
-- the fights (PLAN_melee1.md 4.2): the owner's ice pet first; small on small, big on small, big on big, the bosses from the front
-- and the side, the dungeon with its smaller pets, a flurry
----------------------------------------------------------------------------------------------------
local FIGHTS = {
	{ tag = "ice_duel", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17 },
	{ tag = "ice_still", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, still = true, fps = 30 },
	{ tag = "ice_titan", mode = "Raid", my = "aurora_fox", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 } },
	{ tag = "storm_titan30", mode = "Raid", my = "stormfang", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, fps = 30 },
	{ tag = "kitten_golem45", mode = "Raid", my = "mallow_kitten", myEvo = 1, boss = "lava_golem", start = 41, trainer = { 20, 20 }, angle = 0.8 },
	{ tag = "bear_wyrm", mode = "Raid", my = "sunbeam_bear", myEvo = 2, boss = "frost_wyrm", start = 41, trainer = { 27, 5 }, secs = 10 },
	{ tag = "fox_hydra", mode = "Raid", my = "maple_fox", boss = "shadow_hydra", start = 41, angle = math.pi, trainer = { -27, 5 } },
	-- (a known limit, told apart: a boss first stands with its back to the pets, and the Hydra's tail, 13 studs long and one wide, swings
	-- half a stud aside: a bite there can miss its tip. Never through, never 1.5 studs off, as everywhere)
	{ tag = "hydra_tail", mode = "Raid", my = "maple_fox", boss = "shadow_hydra", start = 41, trainer = { 27, 5 }, limit = true },
	{ tag = "storm_small", mode = "Duel", my = "stormfang", myEvo = 2, foe = "biscuit_bear", foeZ = -17 },
	{ tag = "big_big", mode = "Duel", my = "sunbeam_bear", myEvo = 2, foe = "stormfang", foeEvo = 2, foeZ = -17 },
	{ tag = "small_big", mode = "Duel", my = "storm_tabby", foe = "sunbeam_bear", foeEvo = 2, foeZ = -17, fps = 30 },
	{ tag = "dungeon_big", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 1, foeZ = -10, start = 24, trainer = { 14, 5 } },
	{ tag = "dungeon_crowd", mode = "Dungeon", my = "biscuit_bear", myEvo = 1, foe = "maple_fox", foes = 3, foeZ = -10, start = 24, trainer = { 14, 5 }, fps = 30 },
	{ tag = "flurry", mode = "Raid", my = "stormfang", myEvo = 2, speed = 10, boss = "storm_titan", start = 41, trainer = { 24, 9 }, secs = 7 },
}
local CROWD = { tag = "crowd", mode = "Raid", my = "stormfang", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 30, 5 }, secs = 7,
	allies = { { "maple_fox", 1 }, { "sunbeam_bear", 2 }, { "mallow_kitten", 1 }, { "aurora_fox", 2 }, { "biscuit_bear", 1 }, { "magma_cub", 2 }, { "storm_tabby", 1 } } }
-- every look a melee bite can have, one after the other in one fight: each element x rarity, the stages going round
local LOOKS = {}
for _, r in ipairs({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }) do
	for _, e in ipairs({ "Frost", "Nature", "Earth", "Water", "Flame", "Storm", "Celestial", "Shadow" }) do
		LOOKS[#LOOKS + 1] = { e, r, #LOOKS % 3 }
	end
end
local LOOK_FIGHTS = {
	{ tag = "looks_duel", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, looks = LOOKS, watch = true, secs = 55 },
	{ tag = "looks_boss", mode = "Raid", my = "stormfang", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, looks = LOOKS, watch = true, secs = 53 },
	-- (the owner's ice pet, evolved, on a boss: wide wings and a tail between the player and the bite)
	{ tag = "looks_ice_boss", mode = "Raid", my = "aurora_fox", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, looks = { { "Frost", "Epic", 2 }, { "Nature", "Epic", 2 }, { "Earth", "Epic", 2 } }, watch = true, secs = 6 },
	-- a Legendary's rock spikes (5.4 studs) round a frog of the Dungeon
	{ tag = "looks_frog", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 1, foeZ = -10, start = 24, trainer = { 14, 5 }, looks = { { "Earth", "Legendary", 2 }, { "Frost", "Secret", 2 }, { "Nature", "Secret", 2 } }, watch = true, secs = 8 },
	-- Graphics Low: the same rules (fewer pieces: the core, the burst and one more)
	{ tag = "looks_low", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, looks = LOOKS, watch = true, secs = 16, low = true },
}
-- a crowd as it is in the game: ranged pets shoot at the boss between the bites
local MIXED = { tag = "mixed", mode = "Raid", my = "aurora_fox", myEvo = 1, boss = "frost_wyrm", start = 41, trainer = { 30, 5 }, secs = 7,
	allies = { { "twilight_dragon", 1 }, { "puddle_frog", 0 }, { "maple_fox", 1 }, { "pip_penguin", 1 }, { "storm_tabby", 1 }, { "ember_phoenix", 1 } } }
-- (MF_FIGHTS=tag,tag: only these fights, to work on one)
local only = type(Mock.Env) == "table" and Mock.Env.MF_FIGHTS or nil
if type(only) == "string" and only ~= "" then
	for i = #FIGHTS, 1, -1 do
		if not ("," .. only .. ","):find("," .. FIGHTS[i].tag .. ",", 1, true) then
			table.remove(FIGHTS, i)
		end
	end
end

-- a bite's frames of its pet: from t0 to t1 s round the landing
local function around(log, d, id, t0, t1)
	local out = {}
	for _, f in ipairs(log.units[id] and log.units[id].frames or {}) do
		if f.t >= d.land + t0 - 1e-4 and f.t <= d.land + t1 + 1e-4 then
			out[#out + 1] = f
		end
	end
	return out
end
local function bites(log)
	local out = {}
	for _, d in ipairs(log.dashes) do
		if d.mouth then
			out[#out + 1] = d
		end
	end
	return out
end
local function words(d)
	return d.through and "THROUGH" or (d.gap and fmt("%+.2f", d.gap) .. (d.brow and "'" or "") or fmt("over by %.1f", d.over))
end

----------------------------------------------------------------------------------------------------
S.hc_mf_box = guarded("hc_mf_box", function()
	local m = Instance.new("Model")
	local a = Instance.new("Part")
	a.Size, a.CFrame = V3(2, 1, 6), CFrame.new(10, 5, -3) * CFrame.Angles(0, math.rad(45), 0)
	a.Parent = m
	local b = Instance.new("Part")
	b.Size, b.CFrame = V3(1, 1, 1), a.CFrame * CFrame.new(0, 2, -4)
	b.Parent = m
	m.PrimaryPart = a
	local cf, size = m:GetBoundingBox()
	T.check((size - V3(2, 3, 7.5)).Magnitude < 1e-4, "mf box: a model turned 45 degrees measures its own 2 x 3 x 7.5 (not its shadow on the world's axes)", tostring(size))
	T.check((cf.Position - (a.CFrame * V3(0, 1, -0.75))).Magnitude < 1e-4 and cf.LookVector:Dot(a.CFrame.LookVector) > 0.9999, "mf box: ... its frame looks where the PrimaryPart looks, on the box's centre")
	T.check((m:GetExtentsSize() - size).Magnitude < 1e-6, "mf box: GetExtentsSize is the same box", tostring(m:GetExtentsSize()))
	a:Destroy()
	b.CFrame = CFrame.Angles(0, math.rad(45), 0)
	local c2, s2 = m:GetBoundingBox()
	T.check(abs(s2.X - sqrt(2)) < 1e-4 and c2.LookVector:Dot(V3(0, 0, -1)) > 0.9999, "mf box: with no PrimaryPart the box is the world's", tostring(s2))
	m:Destroy()
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_bodies = guarded("hc_mf_bodies", function()
	local Body, rows = mod("client", "PetBody"), mod("client", "PetBodies")
	if not T.check(Body ~= nil and rows ~= nil, "mf bodies: client/PetBody and client/PetBodies load") then
		return
	end
	local missing, n, worst, worstAt, seen = {}, 0, 0, "", {}
	local function off(e, what)
		if e > worst then
			worst, worstAt = e, what
		end
	end
	local function same(key, model)
		local row = rows[key]
		n = n + 1
		if not row then
			missing[#missing + 1] = key
			return
		end
		local rec = Body.Measure(model)
		for _, f in ipairs({ "Down", "Front", "Hind", "Top", "X", "Y0", "DY" }) do
			off(abs(rec[f] - row[f]), key .. "." .. f)
		end
		off(max(abs(rec.Nose[1] - row.Nose[1]), abs(rec.Nose[2] - row.Nose[2])), key .. " nose")
		-- a few of its surfaces (all of them: py -3.12 tools/bake_bodies.py --check)
		local baked = { N = row.N, Row = row.Shell, Unit = row.Unit, Dirs = row.Dirs, Cells = {} }
		for q = 1, 9 do
			local k, i = (q * 5) % rec.N, (q * 7) % Body.DIRS
			local want = Body._Cell(rec, k, i)
			if row.Dirs < Body.DIRS then
				want = max(want, Body._Cell(rec, k, (Body.DIRS - i) % Body.DIRS)) -- (a pet's row is one side for both)
			end
			off(abs(want - Body._Cell(baked, k, i)) - row.Unit / 2, key .. " surface")
		end
	end
	for _, def in ipairs(PC.Pets) do
		for evo = 0, PB.MaxEvolution(def) do
			for _, detail in ipairs({ "High", "Low" }) do
				local key = nil
				for _, k in ipairs(PB.MeshKeys(def, { Detail = detail, Evolved = evo > 0 and evo or nil }) or {}) do
					if not key and (k:match("^pet_") or k:match("^evo%d_")) then
						key = k
					end
				end
				if key and not seen[key] then
					seen[key] = true
					local m = twinModel(def, evo, detail)
					same(key, m)
					m:Destroy()
				end
			end
		end
	end
	for _, id in ipairs(BB.Ids()) do
		local m = BB.Build(id, { Detail = "High", Scale = 1, NoAura = true })
		same("boss_" .. id, m)
		m:Destroy()
	end
	T.check(n >= 100 and #missing == 0, fmt("mf bodies: every pet body mesh (all stages, High and Low) and boss has a row (%d looks)", n), table.concat(missing, ", "))
	T.check(worst < 0.003, "mf bodies: the rows are what a bake of today's sculpts gives (else: py -3.12 tools/bake_bodies.py)", fmt("%.3f at %s", worst, worstAt))
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_bite = guarded("hc_mf_bite", function()
	local still, stillOk, moving, movingOk, through, worst, worstAt, refused, brow = 0, 0, 0, 0, 0, 0, "", 0, 0
	local tail, tailOk = 0, 0
	for _, o in ipairs(FIGHTS) do
		local log = fight(o)
		local line = {}
		for _, d in ipairs(bites(log)) do
			local good = d.gap ~= nil and d.gap <= 0.5 and d.gap >= -0.25 and not d.through
			if o.limit then
				tail, tailOk = tail + 1, tailOk + (good and 1 or 0)
			elseif d.moving then
				moving, movingOk = moving + 1, movingOk + (good and 1 or 0)
			else
				still, stillOk = still + 1, stillOk + (good and 1 or 0)
			end
			through = through + (d.through and 1 or 0)
			brow = brow + (d.brow and d.gap and 1 or 0)
			-- how far off: that deep in the body, or that far from it whichever way (a chest over the nose is near, not two studs ahead)
			local far = d.through and 99 or (d.gap and (d.brow or d.gap < 0) and abs(d.gap) or d.off)
			if far > worst then
				worst, worstAt = far, o.tag .. " unit " .. d.unit
			end
			line[#line + 1] = (log.units[d.unit].mine and "" or "e") .. words(d) .. (d.moving and "~" or "")
		end
		for _, d in ipairs(log.dashes) do
			refused = refused + (d.ok and 0 or 1)
		end
		T.info("mf bite " .. o.tag, table.concat(line, " "))
		T.check(#line >= 4, "mf bite " .. o.tag .. ": (setup) the pets bite", tostring(#line))
	end
	local function pct(a, b)
		return b > 0 and 100 * a / b or 0
	end
	T.info("mf bite", fmt("standing target %d of %d (%.0f %%), moving %d of %d (%.0f %%), through %d, worst %.2f (%s), refused %d; %d met by another part of the face ('); behind the Hydra %d of %d", stillOk, still, pct(stillOk, still), movingOk, moving, pct(movingOk, moving), through, worst, worstAt, refused, brow, tailOk, tail))
	T.check(still >= 60 and pct(stillOk, still) >= 95, "mf bite: G1 on a standing target the mouth is 0.5 stud short to 0.25 inside of its body on 95 % of the bites", fmt("%d of %d", stillOk, still))
	T.check(moving >= 15 and pct(movingOk, moving) >= 85, "mf bite: G1 ... on a moving one on 85 %", fmt("%d of %d", movingOk, moving))
	T.check(through == 0, "mf bite: G1 no pet ever runs through its target", tostring(through))
	T.check(worst <= 1.5, "mf bite: G1 no mouth is more than 1.5 studs off", fmt("%.2f (%s)", worst, worstAt))
	KC.flushErrors("mf bite")
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_height = guarded("hc_mf_height", function()
	-- every melee pet of the catalog at every stage in a fight: eight at a time on a boss that stands still
	local all = {}
	for _, id in ipairs(meleePets()) do
		for evo = 0, PB.MaxEvolution(PC.Get(id)) do
			all[#all + 1] = { id, evo }
		end
	end
	T.check(#all >= 24, "mf height: (setup) the melee pets at every stage", tostring(#all))
	local bad, worst, n, seen = {}, 0, 0, {}
	local paws, pawsWorst, pawsAt = 0, 0, ""
	local function look(log)
		for _, u in pairs(log.units) do
			if not u.boss then
				-- the place it belongs to in the fight, from its first bite on (before its pose: a quick pet is never without one, it bites
				-- again before it has settled): the middle one of all its frames; the hover's bob (+-0.18) swings evenly round the height
				local ys = {}
				local list = twin(u.key, u.evo, u.detail)
				local from = huge
				for _, d in ipairs(log.dashes) do
					from = d.unit == u.id and min(from, d.now) or from
				end
				for _, f in ipairs(u.frames) do
					if f.base and f.t >= from then
						ys[#ys + 1] = lowest(placed(list, CFrame.new(f.base), u.k)) - FLOOR
					end
				end
				table.sort(ys)
				if #ys >= 10 then
					local mid = ys[floor(#ys / 2) + 1]
					local slack = 0.05 + ((ys[#ys] - ys[1]) < 0.3 and 0.18 or 0.05) -- (a part of a swing only; an uneven number of swings)
					local id = u.key .. " " .. u.evo
					n = n + (seen[id] and 0 or 1)
					seen[id] = true
					worst = max(worst, abs(mid - 0.55))
					if abs(mid - 0.55) > slack then
						bad[#bad + 1] = fmt("%s %.2f", id, mid)
					end
				end
			end
		end
		for _, d in ipairs(bites(log)) do
			-- (hc-melee-swoop: the pet flies its bite, it stood on its paws, +-0.06) never in the floor; a body no taller than 1.6 x its own that has
			-- not risen itself is bitten from the hover or lower, never from over it
			paws = paws + 1
			local a, v = log.units[d.unit], log.units[d.to]
			local lo, hi = lowest(d.his)
			local mlo, mhi = lowest(d.boxes)
			local over = (v and not v.boss and not d.moving and hi - lo <= 1.6 * (mhi - mlo) and lo - FLOOR < 0.8) and d.feet - 0.55 or 0
			local off = max(-d.feet, over)
			if off > pawsWorst then
				pawsWorst, pawsAt = off, a.key .. " " .. a.evo .. fmt(" %.2f", d.feet)
			end
		end
	end
	for i = 1, #all, 8 do
		local allies = {}
		for j = i + 1, min(i + 7, #all) do
			allies[#allies + 1] = all[j]
		end
		look(fight({ tag = "height" .. i, mode = "Raid", my = all[i][1], myEvo = all[i][2], allies = allies, boss = "storm_titan", start = 24, trainer = { 44, 0 }, secs = 4, fps = 30, still = true }))
	end
	for _, o in ipairs(FIGHTS) do
		if o.tag == "ice_duel" or o.tag == "dungeon_big" then
			look(fight(o))
		end
	end
	T.info("mf height", fmt("%d looks seen in a fight, worst %.2f off 0.55; %d bites, paws at most %.2f in the floor or over the hover (%s)", n, worst, paws, pawsWorst, pawsAt))
	local unseen = {} -- (a look the fights never showed)
	for _, e in ipairs(all) do
		if not seen[e[1] .. " " .. e[2]] then
			unseen[#unseen + 1] = e[1] .. " " .. e[2]
		end
	end
	T.check(#unseen == 0, "mf height: (setup) every melee pet at every stage was seen in a fight", table.concat(unseen, ", "))
	T.check(#bad == 0, fmt("mf height: G2 the place of every melee pet is 0.55 over the floor, from its lowest body point (%d looks)", n), table.concat(bad, ", "))
	T.check(paws >= 20 and pawsWorst <= 0.06, "mf height: G2 at the bite no paw is in the floor, nor is the pet higher than its hover at an enemy its own size", fmt("%.2f (%s)", pawsWorst, pawsAt))
	KC.flushErrors("mf height")
end)

----------------------------------------------------------------------------------------------------
-- the top speed of the root in a pose of a pet (its feet as the dash has them, drawn at k) over `way` studs: its way, and the sway of a
-- body that turns. (hc-melee-swoop) at the seconds this very pose takes (the way home of a quick pet is shorter than a slow one's)
local SECS = { DashIn = 0.28, DashBack = M.Back, DashBite = 0.28, DashThorns = PP.THORN_DUR, DashDouble = PP.DOUBLE_DUR, Hurt = PP.HURT_SECS, Windup = 0.12, DashSettle = 0.42, DashLoad = 0.1, DashRelax = 0.22, IdleBattle = 1 }
local tops = {}
local function secsOf(name, d)
	if d and (name == "DashIn" or name == "DashBite") then
		local sg = name == "DashIn" and d.In or d.Bite
		return sg and sg.Knee and sg.Knee / PP.DASH_RUN or SECS[name]
	elseif d and name == "DashBack" then
		return d.BackDur
	end
	for _, sg in ipairs(d and d.After or {}) do
		if sg.Name == name then
			return sg.Dur
		end
	end
	return SECS[name]
end
local function topSpeed(u, name, way, d)
	local secs = secsOf(name, d)
	if not secs then
		return 0
	end
	local feet = d and d.Feet or u.feet
	way = floor(way * 4 + 0.999) / 4
	secs = floor(secs * 200 + 0.5) / 200
	local id = u.key .. u.evo .. u.detail .. fmt("%.2f %.3f %.1f %d", u.k, secs, feet and feet.Lift or 0, feet and feet.Quick or 0) .. name .. way
	if not tops[id] then
		local best, prev = 0, nil
		for i = 0, 120 do
			local q = PP.Sample(name, i / 120, false, 1, name == "Windup" and 0.12 or (name == "DashBite" and 0) or (name ~= "Hurt" and way / u.k) or nil, feet).Body.Position * u.k
			best = prev and max(best, flat(q - prev).Magnitude * 120 / secs) or 0
			prev = q
		end
		if name == "DashBite" then
			best = best + 2.6 * way / 0.112 -- (a flurry's bite carries what its target moved: the lunge is 0.4 of the run)
		end
		tops[id] = best
	end
	return tops[id]
end

-- one fight's frames -> { n, fast, jumps, worst, worstAt, list }, added to `r`
local function jumpsOf(log, r)
	local tag = log.o.tag
	local span = floor(0.35 * log.fps)
	for _, u in pairs(log.units) do
		local fr = u.boss and {} or u.frames
		-- the way out from the spot the pet belongs to (its base walks by itself)
		for _, f in ipairs(fr) do
			f.out = f.base and flat(f.cf.Position - f.base)
		end
		for i = 2, #fr do
			local f, prev = fr[i], fr[i - 1]
			if prev.dash and prev.dash.Dropped and prev.dash ~= u.dropped then
				u.dropped, u.glide = prev.dash, f.t + 0.5
			elseif f.name == "Cast" and tostring(prev.name):sub(1, 4) == "Dash" then
				u.glide = f.t + 0.5
			end
			if f.out and prev.out and f.t - prev.t < 0.05 then
				local dt = f.t - prev.t
				local moved = (f.out - prev.out).Magnitude
				local lift = abs((f.cf.Y - f.base.Y) - (prev.cf.Y - prev.base.Y))
				local way = 0
				for j = max(1, i - span), min(#fr, i + span) do
					way = max(way, fr[j].out and fr[j].out.Magnitude or 0)
				end
				local top = max(topSpeed(u, f.name, way, f.dash), topSpeed(u, prev.name, way, prev.dash), r.least or 7) -- (7: two small poses fading into each other)
				if f.dash and f.t >= f.dash.RunAt and f.t <= f.dash.RunAt + 0.12 then
					top = max(top, topSpeed(u, "DashIn", way, f.dash)) -- (the dive has begun, under the name of the load it fades out of)
				end
				if f.name == "Shoot" or prev.name == "Shoot" or (f.name == "Windup" and not f.dash) then
					-- (hc-melee-swoop: bitten in the middle of its own shot, it is knocked back on top of it: as fast as its Hurt and its shot together)
					for _, d in ipairs(log.dashes) do
						if d.to == u.id and f.t > d.land and f.t < d.land + PP.HURT_SECS + 0.07 then
							top = top + topSpeed(u, "Hurt", way, nil)
							break
						end
					end
				end
				if u.glide and f.t < u.glide then
					top = max(top, 24) -- (its special took it off its dive: it glides home into it at 22 studs a second, AttackFx K.GLIDE)
				end
				r.n = r.n + 1
				if moved > 1.25 * top * dt + 0.02 then
					r.fast = r.fast + 1
					if #r.list < 12 then
						r.list[#r.list + 1] = fmt("%s u%d %.2f s %s>%s %.2f (may %.2f)", tag, u.id, f.t - fr[1].t, tostring(prev.name), tostring(f.name), moved, 1.25 * top * dt)
					end
				end
				local over = max(moved - top * dt, lift - 40 * dt)
				r.jumps = r.jumps + (over > 0.6 and 1 or 0)
				if over > r.worst then
					r.worst, r.worstAt = over, fmt("%s u%d %.2f s %s>%s", tag, u.id, f.t - fr[1].t, tostring(prev.name), tostring(f.name))
				end
			end
		end
	end
	return r
end
local function noJumps(least) -- (least: studs a second any two poses may move as they fade into each other)
	return { least = least, n = 0, fast = 0, jumps = 0, worst = 0, worstAt = "", list = {} }
end

S.hc_mf_jumps = guarded("hc_mf_jumps", function()
	local r = noJumps()
	for _, o in ipairs(FIGHTS) do
		jumpsOf(fight(o), r)
	end
	T.info("mf jumps", fmt("%d frames, %d too fast, %d jumps over 0.6, worst %.2f past its pose (%s)", r.n, r.fast, r.jumps, r.worst, r.worstAt))
	T.check(r.n > 3000 and r.jumps == 0, "mf jumps: G3 no unplanned jump over 0.6 stud", fmt("%d, worst %.2f (%s)", r.jumps, r.worst, r.worstAt))
	T.check(r.fast == 0, "mf jumps: G3 no frame moves a pet more than 1.25 x its pose's own top speed", fmt("%d of %d: %s", r.fast, r.n, table.concat(r.list, "; ")))
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_tempo = guarded("hc_mf_tempo", function()
	local strikes, refused, melee, slow, slowBad = 0, 0, 0, 0, {}
	for _, o in ipairs(FIGHTS) do
		local log = fight(o)
		for _, p in ipairs(log.plays) do
			if p.attack == "Melee" and not p.twist then
				melee = melee + 1
				refused = refused + ((p.dashed or not p.ok) and 0 or 1)
			end
		end
		for _, u in pairs(log.units) do
			for _, f in ipairs(u.frames) do
				strikes = strikes + (f.name == "Strike" and 1 or 0)
			end
			-- a slow pet (1.15 s and more between bites) rests between two bites
			if not u.boss and (u.interval or 0) >= 1.15 then
				local lands = {}
				for _, d in ipairs(log.dashes) do
					if d.unit == u.id and d.ok then
						lands[#lands + 1] = d.land
					end
				end
				for i = 2, #lands do
					if lands[i] - lands[i - 1] < u.interval + 0.3 and lands[i] < log.t1 then
						local home, c = 0, 0
						for _, f in ipairs(u.frames) do
							if f.t > lands[i - 1] and f.t < lands[i] and f.base then
								-- (hc-melee-swoop: a bite of the enemy knocks it back where it stands: it rests all the same)
							c = (flat(f.cf.Position - f.base).Magnitude < 0.45 or f.name == "Hurt") and c + 1 or 0
								home = max(home, c / log.fps)
							end
						end
						slow = slow + 1
						if home < 0.25 then
							slowBad[#slowBad + 1] = fmt("%s u%d %.2f", o.tag, u.id, home)
						end
					end
				end
			end
		end
	end
	T.info("mf tempo", fmt("%d melee bites, %d with the old move, %d frames of the old leap; %d beats of slow pets, %d without 0.25 s at home", melee, refused, strikes, slow, #slowBad))
	T.check(melee >= 60 and strikes == 0 and refused == 0, "mf tempo: G7 no old Strike leap anywhere", fmt("%d of %d bites, %d frames", refused, melee, strikes))
	-- a computer pet's hit whose Windup never came (the player joined in mid-fight): its bite on the spot, on the Hit's time
	local deaf = fight({ tag = "deaf", mode = "Duel", my = "biscuit_bear", foe = "maple_fox", foeZ = -17, secs = 6, deaf = true })
	local n, old, leapt, went, sawIn = 0, 0, 0, 0, 0
	for _, p in ipairs(deaf.plays) do
		local u = deaf.units[p.unit]
		if p.attack == "Melee" and not p.twist and u and not u.mine then
			n, old = n + 1, old + (p.dashed and 0 or 1)
		end
	end
	for _, u in pairs(deaf.units) do
		for _, f in ipairs(u.mine and {} or u.frames) do
			leapt = leapt + (f.name == "Strike" and 1 or 0)
			if f.name == "DashIn" and f.base then
				sawIn, went = sawIn + 1, max(went, flat(f.cf.Position - f.base).Magnitude)
			end
		end
	end
	T.check(n >= 3 and old == 0 and leapt == 0 and sawIn > 0 and went < 1.2, "mf tempo: a hit whose wind-up never came is a bite on the spot, not the old leap",
		fmt("%d hits, %d with the old move, %d frames of the leap, %d of the bite, at most %.2f studs from its place", n, old, leapt, sawIn, went))
	T.check(slow >= 4 and #slowBad == 0, "mf tempo: G7 a slow pet stands at home at least 0.25 s each beat", table.concat(slowBad, ", "))
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_time = guarded("hc_mf_time", function()
	-- a fighter's bite lands Melee.In after its Hit plays (the Hit message + the render delay); a computer pet's with its Hit
	local mine, bad, foes, foeBad, lo, hi = 0, 0, 0, 0, huge, 0
	for _, o in ipairs(FIGHTS) do
		if o.mode == "Duel" then
			local log = fight(o)
			for _, d in ipairs(log.dashes) do
				local u = log.units[d.unit]
				if u and d.ok and u.mine then
					local v = d.land - d.now
					mine = mine + 1
					lo, hi = min(lo, v), max(hi, v)
					bad = bad + ((v < M.In + 0.05 or v > M.In + 0.25) and 1 or 0)
				elseif u and d.ok and d.land < log.t1 - 0.3 then
					local best = huge
					for _, p in ipairs(log.pops) do
						best = p.unit == d.to and min(best, abs(p.t - d.land)) or best
					end
					foes = foes + 1
					foeBad = foeBad + (best > 1.5 / log.fps + 0.03 and 1 or 0)
				end
			end
		end
	end
	T.info("mf time", fmt("%d bites of my pet %.3f to %.3f s after the Hit message came, %d off; %d of the enemy, %d off", mine, lo, hi, bad, foes, foeBad))
	T.check(mine >= 15 and bad == 0, "mf time: G8 my pet's bite lands Melee.In after its Hit plays", fmt("%d of %d off (%.3f .. %.3f)", bad, mine, lo, hi))
	T.check(foes >= 5 and foeBad == 0, "mf time: G8 a computer pet's bite lands with its Hit's number", fmt("%d of %d off", foeBad, foes))
	T.check(M.In == 0.30 and M.Bite == 0.08 and M.Hold == 0.12 and M.Back == 0.40 and M.FlurryBelow == 0.75 and M.Out == 0.5 and M.Standoff == 8,
		"mf time: G8 the numbers the server shares are untouched")
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_grown = guarded("hc_mf_grown", function()
	local log = fight({ tag = "grown", mode = "Duel", my = "stormfang", myEvo = 2, foe = "sunbeam_bear", foeEvo = 2, foeZ = -17, grow = 1.28, still = true })
	local lo, hi, n, bad, line = huge, -huge, 0, 0, {}
	for _, u in pairs(log.units) do
		if u.mine then
			local ys = {}
			for _, f in ipairs(u.frames) do
				if f.base and f.grown > 1.2 then
					ys[#ys + 1] = lowest(placed(twin(u.key, u.evo, u.detail), CFrame.new(f.base), u.k * f.grown)) - FLOOR
				end
			end
			table.sort(ys)
			lo, hi = ys[1] or huge, ys[#ys] or -huge
		end
	end
	for _, d in ipairs(bites(log)) do
		n = n + 1
		local good = d.gap and d.gap <= 0.5 and d.gap >= -0.25 and d.feet >= -0.06 and d.feet <= 0.61 and not d.through
		bad = bad + (good and 0 or 1)
		line[#line + 1] = words(d) .. fmt(" (paws %.2f)", d.feet)
	end
	T.info("mf grown", fmt("feet %.2f .. %.2f over the floor while bigger; bites %s", lo, hi, table.concat(line, " ")))
	T.check(lo >= 0.3 and hi <= 0.8, "mf grown: a Rally's bigger pet stands 0.55 over the floor too (+-0.18 bob), not in it", fmt("%.2f .. %.2f", lo, hi))
	T.check(n >= 6 and bad <= 1, "mf grown: ... and its bites meet the body, over the floor and no higher than its hover, before, while and after", fmt("%d of %d off: %s", bad, n, table.concat(line, " ")))
	KC.flushErrors("mf grown")
end)

----------------------------------------------------------------------------------------------------
S.hc_mf_cost = guarded("hc_mf_cost", function()
	local AF, Body = mod("client", "Controllers/AttackFx"), mod("client", "PetBody")
	local undo = installMeshes({ { "stormfang", 2 }, { "aurora_fox", 0 }, { "biscuit_bear", 0 } })
	local measured, real = 0, Body and Body.Measure
	if Body then
		Body.Measure = function(...)
			measured = measured + 1
			return real(...)
		end
	end
	local holder = Instance.new("Folder")
	holder.Parent = workspace
	local ok, err = pcall(function()
		AF.ClearAll()
		AF.SetQuality("High")
		local clock = 5000
		AF.Update(clock)
		local sides = {}
		local function build(k, evo, pos, look)
			local m = PB.Build(PC.Get(k), { Scale = 1.3, Detail = "Low", Evolved = evo > 0 and evo or nil })
			m:PivotTo(CFrame.lookAt(pos, look))
			m.Parent = holder
			return m
		end
		for i = 1, 8 do
			local a, b = V3(i * 20, 203, 0), V3(i * 20, 203, -14)
			local storm = i % 2 == 0
			sides[i] = { { Unit = i, Model = build(storm and "stormfang" or "aurora_fox", storm and 2 or 0, a, b), Pos = a }, { Unit = 100 + i, Model = build("biscuit_bear", 0, b, a), Pos = b } }
		end
		-- (the first round fills the pools, the streaks' and the landing dust's kits, when nothing has played before; the second is counted)
		local n0 = nil
		for round = 1, 2 do
			for i = 1, 8 do
				T.check(AF.Dash(i, sides[i][1], sides[i][2], clock + 0.45, clock, { Mine = i == 1 }) == true, "mf cost: (setup) dash " .. i .. " of round " .. round)
			end
			for f = 1, 90 do
				clock = clock + 1 / 60
				AF.Update(clock)
				for i = 1, 8 do
					AF.Pose(i, sides[i][1].Pos, CFrame.lookAt(sides[i][1].Pos, sides[i][2].Pos))
				end
				n0 = n0 or (round == 2 and f == 5 and #workspace:GetDescendants()) or nil
			end
		end
		T.check(#workspace:GetDescendants() == n0, "mf cost: G10 no Instance made while eight pets dash", fmt("%s then %d", tostring(n0), #workspace:GetDescendants()))
		T.check(Body ~= nil and measured == 0, "mf cost: G10 a mesh body comes from the baked table, never from its parts", tostring(measured))
	end)
	if Body then
		Body.Measure = real
	end
	AF.ClearAll()
	AF.SetQuality(nil)
	holder:Destroy()
	undo()
	T.check(ok, "mf cost: no error", tostring(err))
	-- the effects of a crowd: eight Secret bites at once, again and again: the pools do not grow, the emitter cap holds, and a crowd's bites
	-- make fewer new Instances than eight full ones (the pools keep 24 emitters; what is over them is made and destroyed, as before)
	local undo2 = installMeshes({ { "stormfang", 2 }, { "biscuit_bear", 0 } })
	local pit = Instance.new("Folder")
	pit.Parent = workspace
	local ok2, err2 = pcall(function()
		AF.ClearAll()
		AF.SetQuality("High")
		local clock, most, made, each, new = 9000, 0, {}, 0, { [0] = 0, 0 }
		local thin, count = 1, false
		local folder = AF.Folder()
		local con = folder.DescendantAdded:Connect(function()
			new[thin] = new[thin] + (count and 1 or 0)
		end)
		local function build(k, evo, pos, look)
			local m = PB.Build(PC.Get(k), { Scale = 1.3, Detail = "Low", Evolved = evo > 0 and evo or nil })
			m:PivotTo(CFrame.lookAt(pos, look))
			m.Parent = pit
			return m
		end
		local foe = build("biscuit_bear", 0, V3(0, 203, 0), V3(0, 203, 9))
		local mine = {}
		for i = 1, 8 do
			local a = i / 8 * 6.28
			local p = V3(math.sin(a) * 12, 203, math.cos(a) * 12)
			mine[i] = { Unit = i, Model = build("stormfang", 2, p, V3(0, 203, 0)), Pos = p }
		end
		local tgt = { Unit = 100, Model = foe, Pos = V3(0, 203, 0) }
		local els = { "Frost", "Nature", "Earth", "Water", "Flame", "Storm", "Celestial", "Shadow" }
		for round = 1, 8 do
			thin, count = round <= 4 and 1 or 0, round % 4 == 3 or round % 4 == 0
			for i = 1, 8 do
				T.check(AF.Dash(i, mine[i], tgt, clock + 0.42, clock, { Mine = i == 1, Pace = 0.9 }) == true, "mf cost: (setup) round " .. round .. " bite " .. i)
				AF.Play({ Attack = "Melee", Element = els[i], Rarity = "Secret", Stage = 2, From = mine[i], To = tgt, Mine = i == 1, DueAt = clock + 0.42, Now = clock, Dashed = true, Crowd = thin == 1 and 8 or 1, Ground = 200 })
			end
			for _ = 1, 54 do
				clock = clock + 1 / 60
				AF.Update(clock)
				for i = 1, 8 do
					AF.Pose(i, mine[i].Pos, CFrame.lookAt(mine[i].Pos, V3(0, 203, 0)))
				end
				local st = AF.Stats()
				most = max(most, st.Emitters)
				for _, e in ipairs(AF._Live()) do
					each = max(each, e.Emitters)
				end
			end
			made[round] = #AF.Folder():GetDescendants()
		end
		con:Disconnect()
		T.info("mf cost", fmt("eight Secret bites at once: %d emitters at most in one, %d in all with the tails; %d Instances in the pools after round 2, %d after round 4; made new in two rounds: %d by a crowd's bites, %d by eight full ones", each, most, made[2], made[4], new[1], new[0]))
		T.check(each > 0 and each <= 6, "mf cost: G10 a bite takes at most 6 emitters", tostring(each))
		T.check(made[4] <= made[2], "mf cost: G10 the pools do not grow from round to round", table.concat(made, " "))
		T.check(new[1] < new[0], "mf cost: G10 a crowd's bites make fewer new Instances than eight full ones", fmt("%d, %d", new[1], new[0]))
	end)
	AF.ClearAll()
	AF.SetQuality(nil)
	pit:Destroy()
	undo2()
	T.check(ok2, "mf cost: no error in the crowd's effects", tostring(err2))
end)

----------------------------------------------------------------------------------------------------
-- the effects builder's gates (F4 to F7, F10)
----------------------------------------------------------------------------------------------------
S.hc_mf_fx_bite = guarded("hc_mf_fx_bite", function()
	local n, off, late, early, dead, inside, worst, worstEarly = 0, 0, 0, 0, 0, 0, 0, 0
	for _, o in ipairs(FIGHTS) do
		local log = (o.tag == "ice_duel" or o.tag == "ice_titan" or o.tag == "storm_small") and fight(o) or { plays = {} }
		for _, p in ipairs(log.plays) do
			local d = nil
			if p.attack == "Melee" and not p.twist and p.ok and log.units[p.unit] and log.units[p.unit].mine then
				for _, q in ipairs(log.dashes) do
					if q.unit == p.unit and q.mouth and abs(q.land - p.due) < 0.02 then
						d = q
					end
				end
			end
			if d then
				n = n + 1
				local ems = {}
				for _, it in ipairs(p.items) do
					if it.em and it.id ~= "Trail" then -- (the element's streak rides at the pet's rump: hc_mf_fx_looks watches it)
						ems[it.em] = true
					end
					if it.kind == "Solid" or it.kind == "Beam" or it.kind == "Light" then
						if it.t0 < d.land - 1e-3 then
							early = early + 1
							worstEarly = max(worstEarly, d.land - it.t0)
						end
						dead = dead + (it.t1 < d.land and 1 or 0)
					end
				end
				local near, at = huge, nil
				for _, e in ipairs(log.emits) do
					if ems[e.em] and abs(e.t - d.land) <= 0.1 then
						-- (the burst = what flies on the bite; the slash arc is born up to 0.12 s before it)
						local r = (e.at - d.mouth).Magnitude
						if r < near and abs(e.t - d.land) <= 0.03 + 1 / log.fps then
							near, at = r, e
						end
						for _, b in ipairs(d.boxes) do
							local q = e.at - b.p
							if abs(q:Dot(b.r)) < b.hx - 0.05 and abs(q:Dot(b.u)) < b.hy - 0.05 and abs(q:Dot(b.l)) < b.hz - 0.05 then
								inside = inside + 1
								break
							end
						end
					end
				end
				off = off + (near > 1 and 1 or 0)
				worst = max(worst, near < huge and near or 0)
				late = late + (at and 0 or 1)
			end
		end
	end
	T.info("mf fx bite", fmt("%d bites: burst over 1 stud from the mouth %d (worst %.1f), off the bite's time %d, solid pieces before the bite: %d (up to %.2f s early), over before the bite %d, bursts inside the biter %d", n, off, worst, late, early, worstEarly, dead, inside))
	T.check(n >= 12 and off == 0, "mf fx bite: G4 the burst is born within 1 stud of the mouth", fmt("%d of %d, worst %.1f", off, n, worst))
	T.check(late == 0, "mf fx bite: G4 ... within 0.03 s of the bite", tostring(late))
	T.check(early == 0 and dead == 0, "mf fx bite: G4 no claw piece shows before the bite (hc-melee-swoop; it was L - 0.12 s) and none is over before the bite", fmt("%d early (up to %.2f s), %d over", early, worstEarly, dead))
	T.check(inside == 0, "mf fx bite: G4 no burst is born inside the biter's body", tostring(inside))
end)

-- one melee bite's watched pieces -> what is wrong with them
local function faults(e, d, fps)
	local out = { early = {}, late = {}, inside = {}, behind = {}, slide = {}, off = {}, hidden = {}, big = {} }
	local frame = 1 / fps
	local core, near, burst, seen, best = 0, huge, nil, 0, -huge
	for _, x in ipairs(e.items) do
		local f = x.first
		if f then
			local name = x.id .. (x.kind == "Solid" and "" or ":" .. x.kind)
			if x.early then
				out.early[#out.early + 1] = fmt("%s %.2f s, %.1f studs off", name, x.early.lead, x.early.off)
			end
			if x.rides then
				if (x.far or 0) > 1.6 then
					out.off[#out.off + 1] = fmt("%s %.1f", name, x.far)
				end
			elseif f.t >= e.due - 0.12 - 1e-3 and f.t <= e.due + 0.16 then
				-- (born while the biter is at it)
				if f.inside then
					out.inside[#out.inside + 1] = name
				end
				local ahead = (f.at - d.mouth):Dot(d.dir)
				if ahead < -0.6 then
					out.behind[#out.behind + 1] = fmt("%s %.1f", name, -ahead)
				end
			end
			if x.kind == "Solid" and x.id == "Core" and x.onL and x.onL <= e.due + 0.06 + frame then
				core = core + 1
				-- (seen past the pet from behind, where the player stands: a spike / root of which a good part, 0.7 studs, is outside the biter's
				-- outline, wings and tail with it, up to two thirds of its height; a claw is four studs and more wide)
				if x.it.TR then
					local lo, hi = lowest(d.his)
					local tall = x.it.Base.Y * x.it.S
					if hi - lo < 9 and tall > 0.82 * (hi - lo) then
						out.big[1] = fmt("%.1f studs tall round an enemy of %.1f", tall, hi - lo)
					end
					local lat = V3(-d.dir.Z, 0, d.dir.X)
					local side = ((x.at or f.at) - d.mouth):Dot(lat)
					local way = side < 0 and -1 or 1
					local width = 0
					for _, b in ipairs(d.boxes) do
						if b.p.Y - b.hy < FLOOR + 0.67 * x.it.Base.Y * x.it.S then
							width = max(width, way * (b.p - d.mouth):Dot(lat) + abs(b.r:Dot(lat)) * b.hx + abs(b.u:Dot(lat)) * b.hy + abs(b.l:Dot(lat)) * b.hz)
						end
					end
					-- (the pet stands nearer to the player's camera than its bite, 25 studs away: it covers a fifth more)
					local clear = way * side + 0.4 * x.it.Base.X * x.it.S - 1.2 * width
					seen, best = seen + (clear > 0.7 and 1 or 0), max(best, clear)
				else
					seen = seen + 1
				end
			end
			if x.kind == "Emitter" and x.fired and abs(x.fired - e.due) <= 0.03 + frame then
				near = min(near, (f.at - d.mouth).Magnitude)
				if x.id == "Burst" and x.it.Layer.At == "Ground" and (f.at - d.mouth):Dot(d.dir) >= -0.6 and flat(f.at - d.mouth).Magnitude <= 2.6 then
					near = min(near, 1) -- (Water's burst is a geyser out of the floor under the enemy: at its feet is its place)
				end
				if x.id == "Burst" then
					burst = x
				end
			end
			if (x.slide or 0) > 0.05 then
				out.slide[#out.slide + 1] = fmt("%s %.2f", name, x.slide)
			end
		end
	end
	if core == 0 then
		out.late[1] = "no claw or spike on the bite"
	elseif seen == 0 then
		out.hidden = { fmt("%d pieces, all behind the pet (the best %.1f studs past it)", core, best) }
	end
	if not burst then
		out.late[#out.late + 1] = "no burst on the bite"
	end
	out.near, out.clear = near, best
	return out
end

S.hc_mf_fx_looks = guarded("hc_mf_fx_looks", function()
	local sum, first = { n = 0, foe = 0, early = 0, late = 0, inside = 0, behind = 0, slide = 0, off = 0, far = 0, stale = 0, hidden = 0, big = 0 }, {}
	local stale, beats, least = 0, 0, huge
	local seen, worst, lead = {}, 0, 0
	for _, o in ipairs(LOOK_FIGHTS) do
		local log = fight(o)
		-- a pet's bite, and its next one: when it sets out again the last one's claws, spikes, roots and shards are gone (the owner sees
		-- ice on the enemy with the fox still at home, whichever bite it came from)
		local prev = {}
		for _, e in ipairs(log.plays) do
			local p = e.look and e.ok and e.due and e.unit and prev[e.unit] or nil
			if p and e.due < log.t1 - 0.1 then
				beats = beats + 1
				local left, name = 0, ""
				for _, x in ipairs(p.items) do
					if (x.kind == "Solid" or x.kind == "Beam") and x.lastT and x.lastT > e.due - 0.22 then
						left = max(left, x.lastT - (e.due - 0.22))
						name = name .. " " .. x.id
					end
				end
				if left > 0 then
					sum.stale, stale = sum.stale + 1, max(stale, left)
					first.stale = first.stale or fmt("%s %s %s:%s, %.2f s into the next run", o.tag, p.look[1], p.look[2], name, left)
				end
			end
			if e.look and e.ok and e.due then
				prev[e.unit] = e
			end
		end
		for _, e in ipairs(log.plays) do
			local d = nil
			if e.look and e.ok and e.due and e.due < log.t1 - 0.7 then
				for _, q in ipairs(log.dashes) do
					if q.unit == e.unit and q.mouth and abs(q.land - e.due) < 0.02 then
						d = q
					end
				end
			end
			if d then
				local mine = log.units[e.unit].mine
				local look = e.look[1] .. " " .. e.look[2] .. " " .. e.look[3]
				local r = faults(e, d, log.fps)
				sum.n, sum.foe = sum.n + 1, sum.foe + (mine and 0 or 1)
				if mine then
					seen[o.tag .. look] = (o.looks == LOOKS and not o.low) or nil
				end
				for _, k in ipairs({ "early", "late", "inside", "behind", "slide", "off", "hidden", "big" }) do
					if #r[k] > 0 then
						sum[k] = sum[k] + 1
						first[k] = first[k] or fmt("%s %s%s: %s", o.tag, look, mine and "" or " (the enemy's)", table.concat(r[k], ", "))
					end
				end
				for _, x in ipairs(e.items) do
					lead = max(lead, x.early and x.early.lead or 0)
				end
				if r.near > 1 then
					sum.far = sum.far + 1
					first.far = first.far or fmt("%s %s: %.1f", o.tag, look, r.near)
				end
				worst = max(worst, r.near < huge and r.near or 0)
				least = r.clear > -huge and min(least, r.clear) or least
			end
		end
	end
	local n = 0
	for _ in pairs(seen) do
		n = n + 1
	end
	T.info("mf fx looks", fmt("%d bites watched (%d the enemy's), %d of %d looks of mine; with a piece away from the pet before the bite: %d (up to %.2f s); nothing on the bite: %d; the burst over 1 stud from the mouth: %d (worst %.1f); a piece born in the biter: %d, behind its nose: %d; sliding on the floor: %d; a trail off the pet: %d; the last bite's pieces still up on the next run: %d of %d (up to %.2f s); every spike hidden behind the pet: %d (the least seen: %.1f studs past it)",
		sum.n, sum.foe, n, 2 * #LOOKS, sum.early, lead, sum.late, sum.far, worst, sum.inside, sum.behind, sum.slide, sum.off, sum.stale, beats, stale, sum.hidden, least))
	T.check(n == 2 * #LOOKS, "mf fx looks: (setup) every element x rarity bit the small enemy and the boss", fmt("%d of %d", n, 2 * #LOOKS))
	T.check(sum.early == 0, "mf fx looks: G4 no look shows a piece on the enemy or on the way before the bite (hc-melee-swoop; it was L - 0.08 s)", fmt("%d bites; %s", sum.early, tostring(first.early)))
	T.check(beats > 100 and sum.stale == 0, "mf fx looks: G4 ... nor one left of the bite before it once the pet runs again", fmt("%d of %d; %s", sum.stale, beats, tostring(first.stale)))
	T.check(sum.late == 0, "mf fx looks: G4 ... its claws / spikes and its burst are there on the bite", fmt("%d bites; %s", sum.late, tostring(first.late)))
	T.check(sum.big == 0, "mf fx looks: ... no spike or root buries a small enemy (0.8 x its height at most; hc-melee-swoop, it was 1.45)", fmt("%d bites; %s", sum.big, tostring(first.big)))
	T.check(sum.hidden == 0, "mf fx looks: F5 ... and one of them at least is seen past the pet from behind", fmt("%d bites; %s", sum.hidden, tostring(first.hidden)))
	T.check(sum.far == 0, "mf fx looks: G4 ... within 1 stud of the mouth", fmt("%d bites; %s", sum.far, tostring(first.far)))
	T.check(sum.inside == 0, "mf fx looks: G4 ... no piece is born inside the biter", fmt("%d bites; %s", sum.inside, tostring(first.inside)))
	T.check(sum.behind == 0, "mf fx looks: F5 ... nor behind its nose", fmt("%d bites; %s", sum.behind, tostring(first.behind)))
	T.check(sum.slide == 0, "mf fx looks: F5 what stands on the floor stays where it came up", fmt("%d bites; %s", sum.slide, tostring(first.slide)))
	T.check(sum.off == 0, "mf fx looks: F4 the trail and the afterimages ride on the pet", fmt("%d bites; %s", sum.off, tostring(first.off)))
	KC.flushErrors("mf fx looks")
end)

-- how far (s) the nearest bite on unit `id` landed from time t (+ = the bite was before)
local function fromBite(log, id, t)
	local best = huge
	for _, d in ipairs(log.dashes) do
		if d.ok and d.to == id and abs(t - d.land) < abs(best) then
			best = t - d.land
		end
	end
	return best
end

S.hc_mf_fx_hp = guarded("hc_mf_fx_hp", function()
	local list = {}
	for _, o in ipairs(FIGHTS) do
		if o.mode == "Duel" then
			list[#list + 1] = o
		end
	end
	list[#list + 1] = CROWD
	local n, bad, worst, crowd, up, line = 0, 0, 0, 0, 0, {}
	for _, o in ipairs(list) do
		local log = fight(o)
		for _, u in pairs(log.units) do
			local prev = nil
			for _, f in ipairs(u.frames) do
				-- (not the harness's own first value, 1 000 000 to 900 000)
				if prev and f.hp < prev - 1e-6 and f.t - u.frames[1].t > 0.3 then
					local best = fromBite(log, u.id, f.t)
					if best < huge then
						n, crowd = n + 1, crowd + (o == CROWD and 1 or 0)
						bad = bad + (abs(best) > 0.05 + 1 / log.fps and 1 or 0)
						worst = abs(best) > abs(worst) and best or worst
						if abs(best) > 0.05 + 1 / log.fps and #line < 12 then
							line[#line + 1] = fmt("%s u%d%s %.0f>%.0f at %.2f (%+.2f)", o.tag, u.id, u.mine and " mine" or "", prev, f.hp, f.t - u.frames[1].t, best)
						end
					end
				elseif prev and f.hp > prev + 1e-6 then
					-- (nothing heals in these fights but the harness, which keeps everybody over 900 000: a bar that waits never jumps up)
					up = up + (f.hp > 1e6 + 1 and 1 or 0)
				end
				prev = f.hp
			end
		end
	end
	T.info("mf fx hp", fmt("%d falls of a drawn HP (%d of a boss under eight pets), %d not on a bite, worst %+.2f s", n, crowd, bad, worst))
	T.check(n >= 10 and crowd >= 10 and bad == 0, "mf fx hp: G5 a drawn HP falls within 0.05 s of the bite", fmt("%d of %d, worst %+.2f s: %s", bad, n, worst, table.concat(line, "; ")))
	T.check(up == 0, "mf fx hp: ... and never stands over its full HP while it waits", tostring(up))
end)

S.hc_mf_fx_fall = guarded("hc_mf_fx_fall", function()
	local n, early, worst, line = 0, 0, 0, {}
	for i, foe in ipairs({ "biscuit_bear", "maple_fox", "honey_bunny" }) do
		local log = fight({ tag = "fall" .. i, mode = "Duel", my = "aurora_fox", foe = foe, foeLevel = 30, foeZ = -17, mortal = true, secs = 9 })
		for _, u in pairs(log.units) do
			local last = 0 -- (its last bite)
			for _, d in ipairs(log.dashes) do
				last = (d.to == u.id and d.ok) and max(last, d.land) or last
			end
			for _, f in ipairs(u.mine and {} or u.frames) do
				if f.down or f.hp <= 0 then
					n = n + 1
					local by = f.t - last
					worst = min(worst, by)
					early = early + (by < -1 / log.fps - 1e-3 and 1 or 0)
					line[#line + 1] = fmt("%s %+.3f s", foe, by)
					break
				end
			end
		end
	end
	T.info("mf fx fall", fmt("%d knocked out: %s after their last bite", n, table.concat(line, ", ")))
	T.check(n == 3, "mf fx fall: (setup) the three enemies are knocked out", tostring(n))
	T.check(early == 0, "mf fx fall: F6 nobody falls or stands at 0 HP before the bite that does it", fmt("%d of %d, %.2f s early", early, n, -worst))
	KC.flushErrors("mf fx fall")
end)

S.hc_mf_fx_raid = guarded("hc_mf_fx_raid", function()
	for _, o in ipairs({ CROWD, MIXED }) do
		local log = fight(o)
		local lead = huge
		for _, d in ipairs(log.dashes) do
			lead = min(lead, d.land - d.now)
		end
		local n, late, worst, mine, mineLate, dumb = 0, 0, 0, 0, 0, 0
		for _, d in ipairs(log.dashes) do
			local over = d.land - d.now - lead
			local isLate = over > 1 / log.fps + 0.02
			n, late, worst = n + 1, late + (isLate and 1 or 0), max(worst, over)
			if d.mine then
				mine, mineLate = mine + 1, mineLate + (isLate and 1 or 0)
			end
			if d.land < log.t1 - 0.1 then -- (its number pops as it lands)
				local best = huge
				for _, p in ipairs(log.pops) do
					best = p.unit == d.to and min(best, abs(p.t - d.land)) or best
				end
				dumb = dumb + (best > 1.5 / log.fps + 0.01 and 1 or 0)
			end
		end
		T.info("mf fx raid " .. o.tag, fmt("%d bites, %d late (worst %.2f s); mine %d, late %d; %d without their number", n, late, worst, mine, mineLate, dumb))
		T.check(n >= (o == CROWD and 25 or 12) and late == 0, "mf fx raid " .. o.tag .. ": G9 nothing in flight at the same boss ever delays a bite", fmt("%d of %d late, worst %.2f s; mine %d of %d", late, n, worst, mineLate, mine))
		T.check(dumb == 0, "mf fx raid " .. o.tag .. ": ... and each bite's number pops as it lands", tostring(dumb))
	end
	KC.flushErrors("mf fx raid")
end)

S.hc_mf_fx_twist = guarded("hc_mf_fx_twist", function()
	-- a Double strike's sparks and a Thorns' prick are where the teeth are, not in the middle of a body
	local AF = mod("client", "Controllers/AttackFx")
	local undo = installMeshes({ { "aurora_fox", 0 }, { "sunbeam_bear", 1 } })
	local pit = Instance.new("Folder")
	pit.Parent = workspace
	local ok, err = pcall(function()
		AF.ClearAll()
		AF.SetQuality("High")
		local clock = 12000
		local function build(k, evo, pos, look)
			local m = PB.Build(PC.Get(k), { Scale = 1.3, Detail = "Low", Evolved = evo > 0 and evo or nil })
			m:PivotTo(CFrame.lookAt(pos, look))
			m.Parent = pit
			return m
		end
		local a, b = V3(0, 202, 0), V3(0, 203, -13)
		local fox, bear = { Unit = 1, Model = build("aurora_fox", 0, a, b), Pos = a }, { Unit = 2, Model = build("sunbeam_bear", 1, b, a), Pos = b }
		local function frame()
			clock = clock + 1 / 60
			AF.Update(clock)
			AF.Pose(1, a, CFrame.lookAt(a, V3(b.X, a.Y, b.Z)))
		end
		AF.Update(clock)
		T.check(AF.Dash(1, fox, bear, clock + 0.42, clock, { Mine = true }) == true, "mf fx twist: (setup) the dash")
		for _ = 1, 20 do
			frame()
		end
		local at, land = AF.BiteAt(1)
		T.check(at ~= nil and (at - b).Magnitude > 1.2, "mf fx twist: (setup) the teeth meet the bear away from its middle", at and fmt("%.1f studs", (at - b).Magnitude) or "nil")
		local function hit(ctx)
			T.check(AF.Play(ctx) == true, "mf fx twist: (setup) " .. ctx.Twist .. " plays")
			frame()
			local live = AF._Live()
			return live[#live]
		end
		local e = hit({ Attack = "Special", Kind = "Haste", Twist = "DoubleHit", Element = "Frost", Rarity = "Epic", From = bear, Biter = 1, Mine = true, DueAt = land + 0.14, Now = clock, Ground = 200 })
		T.check((e.Hit - at).Magnitude < 0.4, "mf fx twist: F5 a Double strike's sparks fly from the teeth", fmt("%.1f studs off", (e.Hit - at).Magnitude))
		e = hit({ Attack = "Special", Kind = "Shield", Twist = "Thorns", Element = "Celestial", Rarity = "Rare", From = bear, To = fox, Biter = 1, DueAt = land, Now = clock, Ground = 200 })
		T.check((e.Hit - at).Magnitude < 0.4, "mf fx twist: F5 a Thorns' prick is at the biter's nose", fmt("%.1f studs off", (e.Hit - at).Magnitude))
	end)
	AF.ClearAll()
	AF.SetQuality(nil)
	pit:Destroy()
	undo()
	T.check(ok, "mf fx twist: no error", tostring(err))
end)

S.hc_mf_fx_crowd = guarded("hc_mf_fx_crowd", function()
	local log = fight(CROWD)
	local boss = nil
	for _, u in pairs(log.units) do
		boss = u.boss and u or boss
	end
	local flashes, first, last = 0, nil, nil
	for _, f in ipairs(log.flash) do
		if boss and f.unit == boss.id then
			flashes = flashes + 1
			first, last = first or f.t, f.t
		end
	end
	local rate = (last and last > first) and flashes / (last - first) or 0
	local tint = log.bossTint / max(1, log.bossFrames)
	local most = 0
	for _, p in ipairs(log.plays) do
		if p.attack == "Melee" and p.ok and log.units[p.unit] and log.units[p.unit].mine then
			most = max(most, #p.items)
		end
	end
	T.info("mf fx crowd", fmt("whole-boss flashes %.1f a second, tinted %.0f %% of the time, %d large floor marks at once (%d planned), my bite %d pieces", rate, 100 * tint, log.marks, log.marksPlanned, most))
	T.check(boss ~= nil and flashes > 0 and rate <= 2.05, "mf fx crowd: G6 the whole boss flashes at most twice a second", fmt("%.1f", rate))
	T.check(tint < 0.25, "mf fx crowd: G6 ... and is tinted under 25 % of the time", fmt("%.0f %%", 100 * tint))
	T.check(log.marks <= 3, "mf fx crowd: G6 at most 3 large floor marks live", tostring(log.marks))
	T.check(most > 0 and most <= 10, "mf fx crowd: G6 my bite is at most 10 pieces", tostring(most))
	-- the thinning is the crowd's: alone at an enemy every look keeps all the pieces its rarity gives it (more, the rarer)
	local alone, solo = fight(LOOK_FIGHTS[2]), {}
	for _, p in ipairs(alone.plays) do
		if p.look and p.ok then
			local r = solo[p.look[2]] or { 0, 0 }
			r[1], r[2] = r[1] + #p.items, r[2] + 1
			solo[p.look[2]] = r
		end
	end
	for k, r in pairs(solo) do
		solo[k] = r[1] / r[2]
	end
	T.check((solo.Common or 0) >= 6.5 and (solo.Rare or 0) > (solo.Common or 0) + 1 and (solo.Secret or 0) > (solo.Rare or 0) + 0.4 and (solo.Secret or 0) <= 10, "mf fx crowd: ... alone at a boss too a bite is 10 pieces at most (PLAN 3.2; it kept up to 17, and the pet was lost in them), more the rarer",
		fmt("Common %.1f, Rare %.1f, Secret %.1f, the eight elements' mean", solo.Common or 0, solo.Rare or 0, solo.Secret or 0))
end)

----------------------------------------------------------------------------------------------------
-- (hc-melee-swoop, owner decision 79) the gates of the one melee look, Swoop
----------------------------------------------------------------------------------------------------
local function named(tag, list)
	for _, o in ipairs(list or FIGHTS) do
		if o.tag == tag then
			return fight(o)
		end
	end
	return nil
end
local function med(t)
	table.sort(t)
	return t[floor(#t / 2) + 1] or 0
end
local function good(d)
	return d.gap ~= nil and d.gap <= 0.5 and d.gap >= -0.25 and not d.through
end

-- the curve the owner picked (decision 79): the ice fox of the pitch film side_ice_duel (build 561ffde9), measured on that film as here
local PITCH = { drop = 2.03, bank = 15.7, swing = 1.24, way = 12.2 } -- (swing: on a way of `way` studs, 0.6 of them drawn back; on a shorter one less, in the pitch too: 0.11 x its reach)
local PLAYED = { -- (the same fox at the film's camera, and at the camera of a duel as it is played; the other ordinary pets there)
	{ tag = "curve_film", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, trainer = { 18, 9 }, zoom = 12.5, pitch = 18, secs = 6 },
	{ tag = "curve_play", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, trainer = { 12, 3 }, zoom = 12.5, pitch = 18, secs = 6 },
	{ tag = "curve_cat", mode = "Duel", my = "storm_tabby", foe = "biscuit_bear", foeZ = -17, trainer = { 12, 3 }, zoom = 12.5, pitch = 18, secs = 6 },
	{ tag = "curve_storm", mode = "Duel", my = "stormfang", foe = "biscuit_bear", foeZ = -17, trainer = { 12, 3 }, zoom = 12.5, pitch = 18, secs = 6 },
	{ tag = "curve_bear", mode = "Duel", my = "biscuit_bear", foe = "maple_fox", foeZ = -17, trainer = { 12, 3 }, zoom = 12.5, pitch = 18, secs = 8 },
	{ tag = "curve_room", mode = "Dungeon", my = "aurora_fox", foe = "pebble_pup", foes = 2, foeZ = -10, start = 24, trainer = { 12, 4 }, zoom = 10, secs = 7 },
	-- (the player looks at their own front: the pets' places go by the camera, so the bear stands behind them and dives past them)
	{ tag = "curve_front", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 1, foeZ = -10, start = 24, trainer = { 14, 5 }, front = true },
}
S.hc_ms_curve = guarded("hc_ms_curve", function()
	-- how a dive looks, by the size of the body: how high over its hover it rises, how far it leans, how far it swings out, how near the
	-- floor it passes, whether any part of it goes into the floor
	local rows, sunk, sunkAt = {}, 0, ""
	for _, tag in ipairs({ "ice_duel", "small_big", "storm_small", "big_big", "dungeon_big", "bear_wyrm", "curve_film", "curve_play", "curve_cat", "curve_storm", "curve_bear", "curve_room", "curve_front" }) do
		local log = named(tag) or named(tag, PLAYED)
		local up, bank, swing, pass, drop, ways, round, heft, who, tall = {}, {}, {}, {}, {}, {}, {}, nil, nil, 0
		for _, d in ipairs(log and bites(log) or {}) do
			local u = log.units[d.unit]
			local fr = u.mine and around(log, d, d.unit, -0.34, 0) or {}
			local a, b = fr[1], fr[#fr]
			if #fr > 6 and a.base and b.dash and not b.dash.Spot then
				local way = flat(b.cf.Position - a.cf.Position)
				local dir = way.Magnitude > 0.1 and way.Unit or V3(0, 0, -1)
				local r, k, s, lo, y0, y1 = 0, 0, 0, huge, huge, -huge
				for _, f in ipairs(fr) do
					y0, y1 = min(y0, f.cf.Y), max(y1, f.cf.Y)
					r = max(r, f.cf.Y - FLOOR - 0.55 - u.k * u.feet.Down)
					k = max(k, math.deg(math.asin(min(1, abs(f.cf.RightVector.Y)))))
					s = max(s, abs(flat(f.cf.Position - a.cf.Position):Dot(V3(-dir.Z, 0, dir.X))))
					lo = min(lo, (lowest(placed(twin(u.key, u.evo, u.detail), f.cf, u.k * f.grown))) - FLOOR)
				end
				up[#up + 1], bank[#bank + 1], swing[#swing + 1], pass[#pass + 1], drop[#drop + 1], ways[#ways + 1] = r, k, s, lo, y1 - y0, way.Magnitude
				round[#round + 1] = b.dash.Feet.Round -- (what it swings out more to pass clear of its player)
				heft, who, tall = b.dash.Feet.Heft, u.key .. " " .. u.evo, b.dash.Feet.Tall
				if -lo > sunk then
					sunk, sunkAt = -lo, tag .. " " .. who
				end
			end
		end
		local row = { who = who, heft = heft or -1, n = #up, up = med(up), bank = med(bank), swing = med(swing), pass = med(pass), drop = med(drop), way = med(ways), round = med(round), tall = tall or 0 }
		rows[tag] = row
		T.info("ms curve " .. tag, fmt("%s (%.1f tall, heft %.2f), %d dives: rises %.2f over its hover, leans %.0f deg, swings out %.2f, passes %.2f over the floor, drops %.2f on a way of %.1f, %.2f of it round its player", tostring(who), tall or 0, row.heft, row.n, row.up, row.bank, row.swing, row.pass, row.drop, row.way, row.round))
	end
	local fox, bear = rows.ice_duel, rows.big_big
	T.check(fox.n >= 4 and fox.up >= 1.1 and fox.bank >= 13 and fox.swing >= 0.5, "ms curve: a small pet dives in a curve: down from a stud and more over its hover, leaning, swinging out", fmt("%.2f studs, %.0f deg, %.2f", fox.up, fox.bank, fox.swing))
	for _, e in ipairs({ { "curve_film", "at the camera of the film the owner picked it from" }, { "curve_play", "with the camera where a duel is played" }, { "curve_room", "in a dungeon room it does not fill" } }) do
		local r = rows[e[1]]
		T.check(r.n >= 3 and r.drop >= 0.9 * PITCH.drop and r.bank >= 0.9 * PITCH.bank and r.swing >= 0.9 * PITCH.swing * min(1, (r.way - 0.6) / (PITCH.way - 0.6)), "ms curve: the owner's curve, " .. e[2],
			fmt("drops %.2f (%.2f), leans %.1f deg (%.1f), swings out %.2f on %.1f studs (%.2f on %.1f)", r.drop, PITCH.drop, r.bank, PITCH.bank, r.swing, r.way, PITCH.swing, PITCH.way))
	end
	for _, tag in ipairs({ "curve_cat", "curve_storm", "curve_bear" }) do
		local r = rows[tag]
		-- (its rise goes by its height, as the pitch's did: 0.9 + 0.17 x its height)
		local rise = 0.9 + 0.17 * r.tall
		T.check(r.n >= 2 and r.up >= 0.9 * rise and r.bank >= 0.9 * PITCH.bank and r.swing >= 0.9 * PITCH.swing * min(1, (r.way - 0.6) / (PITCH.way - 0.6)), "ms curve: every ordinary pet has it: " .. tostring(r.who),
			fmt("rises %.2f (%.2f), leans %.1f deg, swings out %.2f on %.1f studs", r.up, rise, r.bank, r.swing, r.way))
	end
	local run = rows.dungeon_big
	T.check(run.n >= 3 and run.up <= 0.85 and run.bank <= 9 and run.swing <= 0.5, "ms curve: a twice evolved bear flies low and flat in the Dungeon too, where it is drawn small", fmt("%.2f studs, %.0f deg, %.2f", run.up, run.bank, run.swing))
	local past = rows.curve_front
	T.check(past.n >= 3 and past.up <= 0.85 and past.bank <= 9 and past.swing - past.round <= 0.5 and past.round <= 0.5, "ms curve: ... and when its way goes close past me (I look at my own front) it swings out only that much more", fmt("%.2f studs, %.0f deg, %.2f, %.2f of it to pass me", past.up, past.bank, past.swing, past.round))
	T.check(bear.n >= 3 and bear.up <= 0.85 and bear.bank <= 7 and bear.swing <= 0.5, "ms curve: a big heavy pet comes in low and flat, with little bank", fmt("%.2f studs, %.0f deg, %.2f", bear.up, bear.bank, bear.swing))
	T.check(bear.pass <= 0.35 and bear.pass < fox.pass + 0.05, "ms curve: ... close over the floor", fmt("%.2f, the fox %.2f", bear.pass, fox.pass))
	T.check(sunk <= 0.06, "ms curve: no part of a diving pet goes into the floor", fmt("%.2f (%s)", sunk, sunkAt))
	-- one rule by body size for every melee pet of the game
	local AF = mod("client", "Controllers/AttackFx")
	local by, list = {}, {}
	for _, id in ipairs(meleePets()) do
		for evo = 0, PB.MaxEvolution(PC.Get(id)) do
			local m = twinModel(PC.Get(id), evo, "Low")
			local st = BCat.UnitStats(PC.Get(id), 20, "Normal", { Evo = evo })
			by[id .. evo] = type(AF._Heft) == "function" and AF._Heft(m, 1.3, st and st.Interval) or -1
			list[#list + 1] = fmt("%s %d %.2f", id, evo, by[id .. evo])
			m:Destroy()
		end
	end
	T.info("ms curve heft", table.concat(list, ", "))
	local wrong = {}
	for evo = 0, 2 do
		for _, h in ipairs({ "biscuit_bear", "sunbeam_bear", "bamboo_panda", "cherry_panda" }) do
			for _, l in ipairs({ "maple_fox", "aurora_fox", "storm_tabby", "mallow_kitten", "honey_bunny" }) do
				local a, b = by[h .. evo], by[l .. evo]
				if a and b and a < b then
					wrong[#wrong + 1] = fmt("%s %d lighter than %s", h, evo, l)
				end
			end
		end
	end
	for _, id in ipairs(meleePets()) do
		for evo = 1, 2 do
			if by[id .. evo] and by[id .. evo] < by[id .. (evo - 1)] - 1e-6 then
				wrong[#wrong + 1] = id .. " gets lighter evolving"
			end
		end
		if by[id .. "2"] and by[id .. "2"] < 0.6 then
			wrong[#wrong + 1] = id .. " evolved twice is light"
		end
	end
	T.check(#wrong == 0 and (by.maple_fox0 or -1) >= 0 and by.maple_fox0 <= 0.25, "ms curve: bears and pandas are the heavier at every stage, evolved pets heavier than they were, twice evolved ones heavy", table.concat(wrong, ", "))
end)

----------------------------------------------------------------------------------------------------
S.hc_ms_hit = guarded("hc_ms_hit", function()
	-- the weight of the bite: it comes in quicker and quicker, stops dead on the body, the enemy is knocked away, only then
	local n, slow, slipped, worstSlip, ratios = 0, 0, 0, 0, {}
	local jolts, weak, first, least, small, big = 0, 0, 0, huge, {}, {}
	for _, tag in ipairs({ "ice_duel", "storm_small", "big_big", "small_big", "dungeon_big", "ice_titan", "ice_still", "jolt_quick", "jolt_storm" }) do
		local log = named(tag) or named(tag, {
			{ tag = "jolt_quick", mode = "Duel", my = "biscuit_bear", foe = "maple_fox", foeZ = -17, secs = 12 }, { tag = "jolt_storm", mode = "Duel", my = "maple_fox", foe = "stormfang", foeZ = -17, secs = 9 } })
		for _, d in ipairs(log and bites(log) or {}) do
			local u, v = log.units[d.unit], log.units[d.to]
			local at = around(log, d, d.unit, -1 / log.fps, 1 / log.fps)
			local rec = at[#at] and at[#at].dash
			if rec and not rec.Spot and rec.LandAt - rec.RunAt > 0.2 and d.land < log.t1 - 0.4 then
				local run, stop = around(log, d, d.unit, rec.RunAt - d.land, 0.5 / log.fps), around(log, d, d.unit, -0.5 / log.fps, 0.05)
				local len, late, lateT = 0, 0, 0
				for i = 2, #run do
					local s = (run[i].cf.Position - run[i - 1].cf.Position).Magnitude
					len = len + s
					if run[i].t > d.land - 0.07 then
						late, lateT = late + s, lateT + run[i].t - run[i - 1].t
					end
				end
				if #run > 4 and lateT > 0 and len > 4 then
					local k = (late / lateT) / (len / (run[#run].t - run[1].t))
					n, ratios[#ratios + 1] = n + 1, k
					slow = slow + (k < 1.25 and 1 or 0)
				end
				local a = nil
				for _, f in ipairs(stop) do
					if f.t >= d.land - 1e-4 then
						a = a or f
						local s = (f.cf.Position - a.cf.Position).Magnitude
						worstSlip = max(worstSlip, s)
						slipped = slipped + (s > 0.12 and 1 or 0)
					end
				end
			end
			-- the victim: at home (not on a run of its own) and drawn there through the jolt
			local fr = v and not v.boss and around(log, d, d.to, -0.02, 0.24) or {}
			local still = #fr > 4
			for _, f in ipairs(fr) do
				still = still and f.state == "out" and f.base ~= nil and f.name ~= "Shoot" and f.name ~= "Cast" -- (nor in the middle of an attack of its own)
			end
			if still then
				local zero = flat(fr[1].cf.Position - fr[1].base):Dot(d.dir)
				local most, early = 0, 0
				for _, f in ipairs(fr) do
					local o = flat(f.cf.Position - f.base):Dot(d.dir) - zero
					most = max(most, o)
					early = f.t < d.land + 0.03 and max(early, o) or early
				end
				if most < 0.3 then
					local s = {}
					for i = 1, #fr, 3 do
						s[#s + 1] = fmt("%.2f %s %.2f", fr[i].t - d.land, tostring(fr[i].name), tostring(fr[i].p or 0))
					end
					T.info("ms hit weak " .. tag, fmt("unit %d at %.2f s: %s", d.to, d.land - fr[1].t, table.concat(s, " | ")))
				end
				jolts, weak, first, least = jolts + 1, weak + (most < 0.3 and 1 or 0), first + (early > 0.12 and 1 or 0), min(least, most)
				if tag == "storm_small" and u.mine then
					big[#big + 1] = most
				elseif tag == "small_big" and u.mine then
					small[#small + 1] = most
				end
			end
		end
	end
	-- an enemy in the middle of its own shot is knocked back too (its shot has the body: the knock comes on top)
	local shot, shotWeak, shotLeast = 0, 0, huge
	for _, o in ipairs({
		{ tag = "jolt_frogs", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 3, foeZ = -10, start = 22, trainer = { 11, -3 }, secs = 12 },
		{ tag = "jolt_frog", mode = "Duel", my = "maple_fox", foe = "puddle_frog", foeZ = -17, secs = 12 },
		{ tag = "jolt_penguin", mode = "Duel", my = "biscuit_bear", foe = "pip_penguin", foeZ = -17, secs = 12 },
	}) do
		local log = fight(o)
		for _, d in ipairs(bites(log)) do
			local v = log.units[d.to]
			local fr = v and not v.boss and log.units[d.unit].mine and around(log, d, d.to, -0.02, 0.24) or {}
			local ok, shoots = #fr > 4, false
			for _, f in ipairs(fr) do
				ok, shoots = ok and f.base ~= nil and f.name ~= "Cast", shoots or f.name == "Shoot" or (f.name == "Windup" and f.t > d.land)
			end
			if ok and shoots then
				-- (against its own way without the bite: a shot kicks it back 0.45 by itself, along its own look)
				local most, zero = 0, flat(fr[1].cf.Position - fr[1].base)
				for _, f in ipairs(fr) do
					local own = PP.Sample(f.name == "Shoot" and "Shoot" or "Windup", f.p or 0, true, 1, nil, v.feet).Body.Position * v.k
					own = (f.name == "Shoot" or f.name == "Windup") and flat(CFrame.new(V3(), f.cf.LookVector * V3(1, 0, 1)):VectorToWorldSpace(own)) or V3()
					most = max(most, (flat(f.cf.Position - f.base) - own):Dot(d.dir))
				end
				shot, shotWeak, shotLeast = shot + 1, shotWeak + (most < 0.3 and 1 or 0), min(shotLeast, most)
			end
		end
	end
	T.info("ms hit shooting", fmt("%d bites on an enemy that shoots: knocked back %.2f studs at least, %d under 0.3", shot, shotLeast, shotWeak))
	T.check(shot >= 6 and shotWeak == 0, "ms hit: an enemy that is shooting is knocked back too", fmt("%d of %d weaker, the least %.2f", shotWeak, shot, shotLeast))
	local far, near = med(big), med(small)
	T.info("ms hit", fmt("%d runs: the last 0.07 s at %.2f x the run's mean speed (%d under 1.25); after the landing it slips %.2f at most; %d jolts of an enemy at home: the least %.2f studs, %d under 0.3, %d before the bite; a big pet knocks a small one %.2f (%d), a small one a big one %.2f (%d)",
		n, med(ratios), slow, worstSlip, jolts, least, weak, first, far, #big, near, #small))
	T.check(n >= 25 and slow <= 0.1 * n, "ms hit: a dive snaps into its bite: its end is 1.25 x as quick as its mean and more", fmt("%d of %d slower", slow, n))
	T.check(slipped == 0, "ms hit: on the body it stops dead for the hit stop", fmt("%.2f studs", worstSlip))
	T.check(jolts >= 10 and weak == 0, "ms hit: the bitten pet is knocked back 0.3 studs and more, a quick one too", fmt("%d of %d weaker, the least %.2f", weak, jolts, least))
	T.check(first == 0, "ms hit: ... and not before the teeth are there", tostring(first))
	T.check(#big > 0 and #small > 0 and far > near + 0.1, "ms hit: ... a big pet knocks a small one farther than a small one a big one", fmt("%.2f, %.2f", far, near))
end)

----------------------------------------------------------------------------------------------------
-- the trainer's camera: behind and over them, looking down the attack line (a run: DungeonController's shoulder camera). -> the share of
-- the trainer's body behind the pet, the share of a 16:9 picture its body covers
local TAN = math.tan(math.rad(35))
local function seen(log, u, f)
	local tr = log.trainer
	local cam = cameraOf(log.o, tr)
	local eye = cam.Position
	local boxes = placed(twin(u.key, u.evo, u.detail), f.cf, u.k * f.grown)
	-- (the picture in 48 x 27 cells: those a box of the body covers the middle of)
	local cells, share = {}, 0
	for _, b in ipairs(boxes) do
		local q = cam:PointToObjectSpace(b.p)
		if q.Z < -0.5 then
			local r = max(b.hx, b.hy, b.hz) / -q.Z / TAN
			local x, y = q.X / -q.Z / TAN / 16 * 9, q.Y / -q.Z / TAN
			for i = max(0, floor((x - r / 16 * 9 + 1) * 24 + 0.5)), min(47, floor((x + r / 16 * 9 + 1) * 24 - 0.5)) do
				for j = max(0, floor((y - r + 1) * 13.5 + 0.5)), min(26, floor((y + r + 1) * 13.5 - 0.5)) do
					local c = i * 100 + j
					share = share + (cells[c] and 0 or 1 / (48 * 27))
					cells[c] = true
				end
			end
		end
	end
	local hit, n = 0, 0
	for x = -1.8, 1.81, 0.4 do -- (81 points of its body, 19 were too few to tell a tenth of it)
		for y = -2.75, 1.76, 0.5 do
			if abs(x) < 1.01 or (y > -1.3 and y < 1.1) then
				n = n + 1
				local way = tr + V3(x, y, 0) - eye
				local full = way.Magnitude
				way = way.Unit
				for _, b in ipairs(boxes) do
					local o = eye - b.p
					local t0, t1 = 0, full
					for ax = 1, 3 do
						local e = (ax == 1 and b.r) or (ax == 2 and b.u) or b.l
						local h = (ax == 1 and b.hx) or (ax == 2 and b.hy) or b.hz
						local a, dd = o:Dot(e), way:Dot(e)
						if abs(dd) < 1e-6 then
							if abs(a) > h then
								t0, t1 = 1, 0
							end
						else
							local p0, p1 = (-h - a) / dd, (h - a) / dd
							t0, t1 = max(t0, min(p0, p1)), min(t1, max(p0, p1))
						end
					end
					if t1 >= t0 then
						hit = hit + 1
						break
					end
				end
			end
		end
	end
	return hit / n, share
end
local VIEWS = {
	{ tag = "view_duel", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, trainer = { 10, 4 }, secs = 5, zoom = 12.5 },
	{ tag = "view_duel_big", mode = "Duel", my = "stormfang", myEvo = 2, foe = "biscuit_bear", foeZ = -17, trainer = { 12, 5 }, secs = 5, zoom = 12.5 },
	-- (as it is played: the trainer in the lane, the pet beside them, five to eight studs from the camera)
	{ tag = "view_play", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, trainer = { 12, 3 }, secs = 6, zoom = 12.5, pitch = 18 },
	{ tag = "view_play_left", mode = "Duel", my = "maple_fox", foe = "biscuit_bear", foeZ = -17, trainer = { 12, -2 }, secs = 6, zoom = 12.5, pitch = 18 },
	{ tag = "view_play_big", mode = "Duel", my = "stormfang", myEvo = 2, foe = "biscuit_bear", foeZ = -17, trainer = { 12, 3 }, secs = 6, zoom = 12.5, pitch = 18 },
	{ tag = "view_raid", mode = "Raid", my = "sunbeam_bear", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 22, 5 }, secs = 6, zoom = 16 },
	-- the small rooms of a run (16 studs and more, the camera at 10 to 14 in them), and its corridor: 10 x 15, the trainer close behind the pet
	{ tag = "view_room", mode = "Dungeon", my = "stormfang", myEvo = 2, foe = "puddle_frog", foes = 2, foeZ = -6, start = 16, trainer = { 9, 3 }, secs = 6, zoom = 10 },
	{ tag = "view_room_fox", mode = "Dungeon", my = "maple_fox", foe = "puddle_frog", foes = 2, foeZ = -6, start = 16, trainer = { 9, -3 }, secs = 6, zoom = 10 },
	{ tag = "view_corridor", mode = "Dungeon", my = "stormfang", myEvo = 2, foe = "maple_fox", foes = 1, foeZ = -6, start = 14, trainer = { 10, 1.5 }, secs = 6, zoom = 8, half = 5 },
	{ tag = "view_corridor_bear", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 1, foeZ = -6, start = 14, trainer = { 10, -1.5 }, secs = 6, zoom = 8, half = 5 },
}
local DIVES = { DashIn = true, DashBack = true, Windup = true, DashLoad = true, DashBite = true }
S.hc_ms_view = guarded("hc_ms_view", function()
	local bad, full, out, line = 0, 0, 0, {}
	for _, o in ipairs(VIEWS) do
		local log = fight(o)
		local rest, most, more, hid, wide, stand, n, dives = 0, 0, 0, 0, 0, 0, 0, 0
		local mostAt, hidAt = "", ""
		for _, u in pairs(log.units) do
			local began = false
			for i, f in ipairs(u.mine and u.frames or {}) do
				began = began or (f.dash ~= nil and f.t >= f.dash.RunAt)
				if began and i % 2 == 0 and DIVES[f.name] and f.base then
					local h, s = seen(log, u, f)
					-- (the same pet at the same moment standing at its place: what is not the dive's doing)
					local place = CFrame.new(f.base) * (f.cf - f.cf.Position)
					local h0, s0 = seen(log, u, { cf = place, grown = f.grown })
					local at = fmt("%s %.2f at %.2f s", f.name, f.p or 0, f.t - u.frames[1].t)
					mostAt, hidAt = s > most and at or mostAt, h > h0 and h > hid and at .. fmt(", standing there %.0f %%; it %.1f %.1f %.1f, its place %.1f %.1f, the trainer %.1f %.1f, side %s", 100 * h0, f.cf.X, f.cf.Y - FLOOR, f.cf.Z, f.base.X, f.base.Z, log.trainer.X, log.trainer.Z, tostring(f.dash and f.dash.Feet.Side)) or hidAt
					n, most, hid, rest, more = n + 1, max(most, s), max(hid, h > h0 and h or 0), max(rest, s0), max(more, s - max(0.25, 1.2 * s0))
					for k, cf in ipairs(o.half and { f.cf, place } or {}) do
						local w = 0
						for _, b in ipairs(placed(twin(u.key, u.evo, u.detail), cf, u.k * f.grown)) do
							w = max(w, abs(b.p.X) + abs(b.r.X) * b.hx + abs(b.u.X) * b.hy + abs(b.l.X) * b.hz)
						end
						wide, stand = k == 1 and max(wide, w) or wide, k == 2 and max(stand, w) or stand
					end
				end
			end
		end
		for _, d in ipairs(bites(log)) do
			dives = dives + (log.units[d.unit].mine and 1 or 0)
		end
		T.info("ms view " .. o.tag, fmt("%d dives, %d frames: hides %.0f %% of the trainer at most, fills %.0f %% of the picture at most (standing at its place %.0f %%)%s", dives, n, 100 * hid, 100 * most, 100 * rest, (o.half and fmt("; %.2f to a side, standing %.2f", wide, stand) or "") .. "; fullest " .. mostAt .. (hidAt ~= "" and "; hides it " .. hidAt or "")))
		T.check(dives >= 3, "ms view " .. o.tag .. ": (setup) my pet dives", tostring(dives))
		bad, full, out = bad + (hid > 0.1 and 1 or 0), full + (more > 0 and 1 or 0), out + (o.half and wide > max(o.half, stand + 0.2) and 1 or 0)
		line[#line + 1] = fmt("%s %.0f %% / %.0f %% (%.0f)", o.tag, 100 * hid, 100 * most, 100 * rest)
	end
	T.check(bad == 0, "ms view: a dive never covers the trainer (a tenth of the body at most), in a duel, at a boss, in a small room and in the corridor", table.concat(line, ", "))
	T.check(full == 0, "ms view: ... nor fills the picture: a quarter of it at most, or, where it stands nearer to the camera than that, a fifth more than it does standing there", table.concat(line, ", "))
	T.check(out == 0, "ms view: ... and in a 10-stud corridor it stays between the walls, no farther to a side than it stands", tostring(out))
end)

----------------------------------------------------------------------------------------------------
local ROOMS = {
	{ tag = "room_pups", mode = "Dungeon", my = "stormfang", myEvo = 2, foe = "pebble_pup", foes = 3, foeZ = -10, start = 24, trainer = { 14, 5 }, secs = 11 },
	{ tag = "room_slimes", mode = "Dungeon", my = "stormfang", myEvo = 2, foe = "mochi_slime", foes = 2, foeZ = -10, start = 24, trainer = { 14, 5 }, secs = 9, seed = 21 },
	{ tag = "room_foxes", mode = "Dungeon", my = "aurora_fox", myEvo = 1, foe = "maple_fox", foes = 2, foeZ = -10, start = 24, trainer = { 14, 5 }, secs = 9, mortal = true, level = 25, foeLevel = 24 },
	{ tag = "room_bear", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 3, foeZ = -10, start = 24, trainer = { 14, 5 }, secs = 9 },
	{ tag = "room_real", mode = "Dungeon", my = "stormfang", myEvo = 2, foe = "pebble_pup", foes = 3, foeZ = -10, start = 24, trainer = { 14, 5 }, secs = 11, mortal = true, level = 40, foeLevel = 36 },
}
S.hc_ms_rooms = guarded("hc_ms_rooms", function()
	-- a dungeon room with two or three enemies: no judder (a new bite caught on the way back, its target on a run of its own)
	local r, n, ok, through = noJumps(12), 0, 0, 0 -- (12: a fifth of a stud in a frame, falls and flinches in the middle of a dive)
	for _, o in ipairs(ROOMS) do
		local log = fight(o)
		jumpsOf(log, r)
		local line = {}
		for _, d in ipairs(bites(log)) do
			n, through, ok = n + 1, through + (d.through and 1 or 0), ok + (good(d) and 1 or 0)
			line[#line + 1] = (log.units[d.unit].mine and "" or "e") .. words(d)
		end
		T.info("ms rooms " .. o.tag, table.concat(line, " "))
	end
	T.info("ms rooms", fmt("%d frames, %d too fast, %d jumps, worst %.2f past its pose (%s); %d of %d bites meet the body, %d through", r.n, r.fast, r.jumps, r.worst, r.worstAt, ok, n, through))
	T.check(r.n > 1500 and r.jumps == 0 and r.fast == 0, "ms rooms: no judder and no jump in a room with two or three enemies", fmt("%d jumps, %d too fast: %s", r.jumps, r.fast, table.concat(r.list, "; ")))
	T.check(n >= 40 and ok >= 0.85 * n and through == 0, "ms rooms: ... and 85 % of the bites meet the body, none goes through", fmt("%d of %d, %d through", ok, n, through))
	-- the same rooms while I look at my own front: my pet stands on their other side, so everybody bites from somewhere else
	local f, all, met, thru = noJumps(12), 0, 0, 0
	for _, o in ipairs(ROOMS) do
		local q = {}
		for k, v in pairs(o) do
			q[k] = v
		end
		q.tag, q.front = o.tag .. "_front", true
		local log = fight(q)
		jumpsOf(log, f)
		for _, d in ipairs(bites(log)) do
			all, thru, met = all + 1, thru + (d.through and 1 or 0), met + (good(d) and 1 or 0)
		end
	end
	-- (told, not held: an enemy that falls or turns round in the middle of its dive is a tenth of a stud too fast for a frame or two)
	T.info("ms rooms, from the front", fmt("%d frames, %d too fast (%s), %d jumps, worst %.2f past its pose; %d of %d bites meet the body, %d through", f.n, f.fast, table.concat(f.list, "; "), f.jumps, f.worst, met, all, thru))
	T.check(f.n > 1500 and f.jumps == 0 and f.fast <= 0.001 * f.n, "ms rooms: ... no jump either while I look at my own front, at most one frame in a thousand a little too fast", fmt("%d jumps, %d of %d too fast: %s", f.jumps, f.fast, f.n, table.concat(f.list, "; ")))
	T.check(all >= 40 and met >= 0.85 * all and thru == 0, "ms rooms: ... and the bites meet the body there, too", fmt("%d of %d, %d through", met, all, thru))
end)

----------------------------------------------------------------------------------------------------
S.hc_ms_walkin = guarded("hc_ms_walkin", function()
	-- the walk to the enemy goes straight into the first bite: the place it is drawn at never shoots about (the server walked it right
	-- through its trainer, and it was thrown round them, ten studs in a tenth of a second: "hops back two studs, hovers, drops")
	local line, bad = {}, 0
	for _, o in ipairs({ { "dungeon_big" }, { "room_bear" }, { "bear_wyrm" }, { "room_slimes" }, { "walk_through", { tag = "walk_through", mode = "Dungeon", my = "sunbeam_bear", myEvo = 2, foe = "puddle_frog", foes = 1, foeZ = -17, start = 34, trainer = { 15, 18 }, secs = 4 } },
		{ "walk_past", { tag = "walk_past", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, start = 34, trainer = { 14, 1 }, secs = 4 } } }) do
		local log = o[2] and fight(o[2]) or named(o[1]) or named(o[1], ROOMS)
		local d = nil
		for _, b in ipairs(log and bites(log) or {}) do
			d = d or (log.units[b.unit].mine and b or nil)
		end
		if d then
			local fr, most = log.units[d.unit].frames, 0
			for i = 2, #fr do
				-- (not its first third of a second: the harness sets it down 20 studs from its trainer)
				if fr[i].t > fr[1].t + 0.35 and fr[i].t <= d.land + 1 and fr[i].base and fr[i - 1].base and fr[i].t - fr[i - 1].t < 0.05 then
					most = max(most, flat(fr[i].base - fr[i - 1].base).Magnitude / (fr[i].t - fr[i - 1].t))
				end
			end
			line[#line + 1] = fmt("%s %.0f", o[1], most)
			bad = bad + (most > 55 and 1 or 0)
		end
	end
	T.info("ms walk-in", "the fastest the place of a pet moves up to its first bite, studs a second: " .. table.concat(line, ", "))
	T.check(#line >= 6 and bad == 0, "ms walk-in: no hop before the first bite: its place moves 55 studs a second at most, also past its trainer", table.concat(line, ", "))
end)

----------------------------------------------------------------------------------------------------
S.hc_ms_cast = guarded("hc_ms_cast", function()
	-- a bite that lands while its pet casts its special: the pet is far away, so nothing of a bite is drawn on the enemy
	local far, n, casts, line = 0, 0, 0, {}
	for _, o in ipairs({
		{ tag = "cast_fox", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, castAt = 2, secs = 11, watch = true },
		{ tag = "cast_storm", mode = "Raid", my = "stormfang", myEvo = 1, boss = "storm_titan", start = 41, trainer = { 27, 5 }, castAt = 2.5, secs = 11, watch = true },
		-- (a short special that is over when the bite would land, with the pet still at home in it: the dash was refused, the claws came)
		{ tag = "cast_haste1", mode = "Duel", my = "phantom_kitsune", myEvo = 1, twist = "Double", foe = "bamboo_panda", foeEvo = 1, foeZ = -17, trainer = { 20, 9 }, castAt = 2.35, secs = 6, watch = true },
		{ tag = "cast_haste2", mode = "Duel", my = "phantom_kitsune", myEvo = 1, twist = "Double", foe = "bamboo_panda", foeEvo = 1, foeZ = -17, trainer = { 20, 9 }, castAt = 1.55, secs = 6, watch = true },
		{ tag = "cast_haste3", mode = "Duel", my = "phantom_kitsune", myEvo = 1, twist = "Double", foe = "bamboo_panda", foeEvo = 1, foeZ = -17, trainer = { 20, 9 }, castAt = 2.05, secs = 6, watch = true },
		{ tag = "cast_haste4", mode = "Duel", my = "phantom_kitsune", myEvo = 1, twist = "Double", foe = "bamboo_panda", foeEvo = 1, foeZ = -17, trainer = { 20, 9 }, castAt = 2.75, secs = 6, watch = true },
	}) do
		local log = fight(o)
		casts = casts + (log.casts or 0)
		for _, e in ipairs(log.plays) do
			local u = e.unit and log.units[e.unit]
			if e.attack == "Melee" and not e.twist and e.ok and u and e.due and e.due < log.t1 - 0.2 then
				local at = around(log, { land = e.due }, e.unit, -0.5 / log.fps, 1 / log.fps)[1]
				local pieces, away = 0, 0
				for _, x in ipairs(e.items) do
					if x.first and not x.rides then
						pieces = pieces + 1
						away = max(away, at and nearest(placed(twin(u.key, u.evo, u.detail), at.cf, u.k * at.grown), x.first.at) or 0)
					end
				end
				n = n + 1
				if pieces > 0 and away > 5.5 then
					far = far + 1
					local near = {}
					for _, q in ipairs(log.dashes) do
						near[#near + 1] = (q.unit == e.unit and abs(q.now - e.t) < 0.6) and fmt("dash %s now %+.2f land %+.2f state %s", tostring(q.ok), q.now - e.t, q.land - e.t, tostring(q.state)) or nil
					end
					line[#line + 1] = fmt("%s %.2f s: %d pieces up to %.1f studs from the pet (%s, dashed %s; %s)", o.tag, e.due - u.frames[1].t, pieces, away, tostring(at and at.name), tostring(e.dashed), table.concat(near, ", "))
				end
			end
		end
	end
	T.info("ms cast", fmt("%d specials pressed, %d bites played, %d drawn far from their pet", casts, n, far))
	T.check(casts >= 4 and n >= 10, "ms cast: (setup) specials between the bites", fmt("%d, %d", casts, n))
	T.check(far == 0, "ms cast: a bite during the pet's own special draws no claws and no ice on an enemy the pet is far from", table.concat(line, "; "))
	KC.flushErrors("ms cast")
end)

----------------------------------------------------------------------------------------------------
-- what the lane before had not looked at: eight pets, Double strike, Thorns, fast biting, 30 frames a second, a 200 ms delay, Graphics Low
local COVER = {
	{ tag = "cov_double", mode = "Duel", my = "aurora_fox", myEvo = 2, foe = "sunbeam_bear", foeEvo = 1, foeZ = -17, trainer = { 22, 9 }, twist = "Double", castAt = 1.5, secs = 10, watch = true },
	{ tag = "cov_thorns", mode = "Duel", my = "maple_fox", foe = "biscuit_bear", foeEvo = 1, foeZ = -17, trainer = { 20, 9 }, twist = "Thorns", secs = 9, watch = true },
	{ tag = "cov_fast", mode = "Duel", my = "maple_fox", speed = 10, foe = "sunbeam_bear", foeEvo = 1, foeZ = -17, secs = 7, watch = true },
	{ tag = "cov_fast_boss", mode = "Raid", my = "stormfang", myEvo = 2, speed = 10, boss = "frost_wyrm", start = 41, trainer = { 24, 9 }, secs = 7, watch = true },
	{ tag = "cov_30", mode = "Duel", my = "aurora_fox", foe = "sunbeam_bear", foeEvo = 2, foeZ = -17, fps = 30, secs = 8, watch = true },
	{ tag = "cov_30_boss", mode = "Raid", my = "sunbeam_bear", myEvo = 2, boss = "lava_golem", start = 41, trainer = { 27, 5 }, fps = 30, secs = 9, watch = true },
	{ tag = "cov_200", mode = "Duel", my = "aurora_fox", foe = "biscuit_bear", foeZ = -17, delay = 0.2, secs = 8, watch = true },
	{ tag = "cov_200_boss", mode = "Raid", my = "aurora_fox", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, delay = 0.2, secs = 7, watch = true },
	{ tag = "cov_low", mode = "Duel", my = "sunbeam_bear", myEvo = 2, foe = "biscuit_bear", foeZ = -17, low = true, secs = 8, watch = true },
	{ tag = "cov_titan", mode = "Raid", my = "aurora_fox", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, secs = 8, watch = true, wide = 2.86,
		allies = { { "maple_fox", 1 }, { "biscuit_bear", 1 }, { "stormfang", 2 }, { "honey_bunny", 0 } } },
	{ tag = "cov_low_boss", mode = "Raid", my = "stormfang", myEvo = 2, boss = "storm_titan", start = 41, trainer = { 27, 5 }, low = true, fps = 30, secs = 7, watch = true },
}
S.hc_ms_cover = guarded("hc_ms_cover", function()
	local r, all, ok, through, worst, worstAt, early, earlyAt, off, sparks = noJumps(12), 0, 0, 0, 0, "", 0, nil, 0, {}
	local list = { CROWD }
	for _, o in ipairs(COVER) do
		list[#list + 1] = o
	end
	for _, o in ipairs(list) do
		local log = fight(o)
		jumpsOf(log, r)
		local n, fine, line = 0, 0, {}
		for _, d in ipairs(bites(log)) do
			n, fine, through = n + 1, fine + (good(d) and 1 or 0), through + (d.through and 1 or 0)
			local far = d.through and 99 or (d.gap and (d.brow or d.gap < 0) and abs(d.gap) or d.off)
			if far > worst then
				worst, worstAt = far, o.tag .. " unit " .. d.unit
			end
			line[#line + 1] = (log.units[d.unit].mine and "" or "e") .. words(d)
		end
		all, ok = all + n, ok + fine
		if o.tag == "cov_titan" then
			-- (the Titan's body turns under its cloud: the bites stopped up to 0.9 short of it, half of them over 0.5)
			local short, sum = 0, 0
			for _, d in ipairs(bites(log)) do
				short, sum = short + ((not d.gap or d.gap > 0.35) and 1 or 0), sum + (d.gap or 1)
			end
			T.info("ms cover titan", fmt("%d of %d bites over 0.35 short, %.2f in the middle", short, n, sum / max(1, n)))
			T.check(n >= 20 and short <= 0.2 * n, "ms cover: from every side the bites at the Storm Titan reach its body", fmt("%d of %d over 0.35 short", short, n))
		end
		for _, d in ipairs(log.dashes) do
			local v = d.land - d.now
			off = off + ((d.mine and d.ok and (v < M.In + 0.05 or v > M.In + 0.25)) and 1 or 0)
		end
		local twists = 0
		for _, e in ipairs(log.plays) do
			twists = twists + ((e.twist == "DoubleHit" or e.twist == "Thorns") and 1 or 0)
			for _, x in ipairs(o.watch and e.items or {}) do
				if x.early and e.dashed then
					early, earlyAt = early + 1, earlyAt or fmt("%s %s %.2f s", o.tag, x.id, x.early.lead)
				end
			end
		end
		if o.twist then
			sparks[#sparks + 1] = fmt("%s %d", o.twist, twists)
			T.check(twists >= 2, "ms cover " .. o.tag .. ": (setup) the " .. o.twist .. " plays", tostring(twists))
		end
		T.info("ms cover " .. o.tag, fmt("%d of %d meet the body: %s", fine, n, table.concat(line, " ")))
		T.check(n >= 4, "ms cover " .. o.tag .. ": (setup) the pets bite", tostring(n))
	end
	T.info("ms cover", fmt("%d of %d bites meet the body, %d through, worst %.2f (%s); %d frames: %d too fast, %d jumps, worst %.2f (%s); %d pieces before their bite; %s", ok, all, through, worst, worstAt, r.n, r.fast, r.jumps, r.worst, r.worstAt, early, table.concat(sparks, ", ")))
	T.check(all >= 90 and ok >= 0.9 * all, "ms cover: eight pets, Double strike, Thorns, fast biting, 30 fps, 200 ms, Graphics Low: 90 % of the bites meet the body", fmt("%d of %d", ok, all))
	T.check(through == 0 and worst <= 1.5, "ms cover: ... none goes through, none is more than 1.5 studs off", fmt("%d, %.2f (%s)", through, worst, worstAt))
	T.check(r.jumps == 0 and r.fast == 0, "ms cover: ... no jump, no frame too fast", fmt("%d, %d: %s", r.jumps, r.fast, table.concat(r.list, "; ")))
	T.check(early == 0, "ms cover: ... no piece on the enemy before its bite", fmt("%d; %s", early, tostring(earlyAt)))
	T.check(off == 0, "ms cover: ... my bites land Melee.In after their Hit plays", tostring(off))
	KC.flushErrors("ms cover")
end)

return S
