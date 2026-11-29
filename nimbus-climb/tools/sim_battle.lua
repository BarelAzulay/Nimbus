-- sim_battle.lua: the battle balance harness (ARCHITECTURE_V3.md "Phase 5 build contract" 12.3, battlecore).
-- Runs the REAL shared modules (BattleCatalog + BattleSim on top of PetCatalog / PetKeys / TycoonCatalog / Config)
-- inside the Roblox mock under lupa, like tools/smoke.py, and prints a balance report with TARGET ok / MISS lines:
--   fighter   the played kit vs a passive NPC of k x its power (kit factor 1.3-1.7); mirror fights 8-45 s, none at 90 s
--   support   Support (Economy) pets: DPS ratio 0.65-0.75 of Combat pets; a Support fighter can fight, best as a helper
--   levels    level beats rarity (battles only): a L30 Common beats a L1 Secret (>= 93%), a L100 evolved Common an unevolved L50 Secret (>= 80%),
--             a Secret stays the stronger pet at equal level and stage
--   duels     mirror duels per stage (scripted players both sides): 40-60%, no draws; the pace (feel-balance review): at most 5%
--             timeouts and an average under 100 s at every stage and in the evolved mirror (SIM.Targets.Duel)
--             + the element counter (balance-5: Water vs Flame, the wheel on vs off): it decides an even fight (>= 90%)
--             and is worth x1.15-1.45 TeamPower
--   raids     per boss and fight tier (spec 2026-11-01, SIM.RaidTeams, SIM.Targets.Raid), a team near the top of the tier with
--             the default trainer (48 seeds a solo / 3-team cell in full): solo <= 15% a cell and 2-8% on average, 3 teams
--             25-55%, 8 teams >= 70%; group fights, won and lost, last 100-240 s and none
--             times out; a dare is harder; the lethal attack spares a dodging fighter and kills a standing one; joins / leaves; idle alts
--   ring      the owner's wall (spec 2026-10-31 s.4, run XP + loss XP, HP carried, fainted pets out; SIM.Targets.Ring): 3 L1 Commons
--             win 2-4 rounds, Ring 5 in <= 10% of seeds; Legendaries, the owner's Secrets, L50, maxed by band; round 1 is an easy
--             Common; shown level and power never drop; the champions on the player formula (no Boss / Handicap / Boost)
--   dungeon   3 L1 Commons: room 1 >= 90%, room 2 40-60%, floor 1 < 15%; L7 Commons clear it; the team ladder (SIM.Targets.Dungeon);
--             the tutorial's eased room; a 4-party +1 floor
--   progress  a new player's real pace (3 L1 Commons, run XP): minutes to Ring 5, floor 1 and Ring 10 (SIM.Targets.Progress)
--   training  trained / evolved TeamPower ratios; trained mirror duels fair; eight trained teams win their tier's raids in 100-240 s
--   forms     what each evolved form adds against a lone boss (its damage against the same pet at the same stage with no form): the specials, the element attacks
--   move      the B1 character patterns (random targets + an r 14 circle) at the legal run speed with a 200 ms feed delay:
--             the server fighter keeps up (gap <= 0.5 after the catch-up, zero leashes); a run-off past the zone is leashed;
--             wave 6: an engaged pet ignores the walking character (zero Engage off), a wandering trainer's raid plays
--             like a standing one's
--   perf      a 16-fighter raid with waves steps in well under 1 ms;  progression: XP / Cash behind each stage, Validate
--
-- Run it (lupa, from the repo root; see tools/README.md):
--   python3 -c "import lupa.luajit21 as L; L.LuaRuntime().execute(open('tools/sim_battle.lua').read())"
--   SIM_BATTLE="quick only=duels,raids" python3 -c "..."     options: quick | full | seeds=N | only=a,b | xpmult=N | verbose
--   (xpmult=N [store]: the x2 Pet XP pass / potion; every XP the progression pays through addXp is multiplied)
--   SIM_BATTLE="ladder out=DIR" python3 -c "..."               the opt-in C16 ladder (recommended power per fight tier): NOT a
--   section and never part of the report; see "The C16 ladder" above SIM.main. `ladder cost` = its expected length only
-- The smoke scenario p5battle_balance loads this file as a library (global SIM_BATTLE_LIBRARY = true before the load)
-- and runs a short subset; p5dgn_balance (team balance) uses SIM.Teams / SIM.Targets / SIM.floorSummary / SIM.ladder.
-- Plain Lua 5.1 syntax only.

local SIM = {}

----------------------------------------------------------------------
-- Boot: outside smoke.py there is no mock yet -> load tools/robloxmock.lua and mount the modules
----------------------------------------------------------------------
local function readFile(path)
	local fh = io.open(path, "r")
	if not fh then
		return nil
	end
	local src = fh:read("*a")
	fh:close()
	return src
end

local function findRoot()
	for _, root in ipairs({ ".", "..", "../..", "nimbus-climb" }) do
		if readFile(root .. "/tools/robloxmock.lua") and readFile(root .. "/src/shared/BattleSim.lua") then
			return root
		end
	end
	return nil
end

if not Mock then
	local root = findRoot()
	if not root then
		error("sim_battle.lua: run from the repo root (tools/robloxmock.lua and src/shared/BattleSim.lua not found)", 0)
	end
	local load_ = loadstring or load
	local chunk, err = load_(readFile(root .. "/tools/robloxmock.lua"), "=tools/robloxmock.lua")
	if not chunk then
		error(err, 0)
	end
	local M = chunk()
	M.Configure({ options = { StrictMembers = false, Echo = false, Watchdog = false, StepSize = 1 / 30, SliceLimit = 3600 } })
	M.Boot("server", { localName = "Sim", localUserId = 1 })
	local shared = M.GetPath("ReplicatedStorage/Shared", "Folder")
	-- (Pitch 2 F0) Theme: TycoonCatalog.FormatCash prints through Theme.Short
	for _, name in ipairs({ "MeshIds", "AudioIds", "Config", "Util", "Theme", "PetCatalog", "PetKeys", "TycoonCatalog", "BattleCatalog", "BattleSim" }) do
		local src = readFile(root .. "/src/shared/" .. name .. ".lua")
		if src then
			M.Mount(shared, { name = name, class = "ModuleScript", source = src, path = "src/shared/" .. name .. ".lua" })
		end
	end
	_G.Mock = M
	_G.ROOTS = { shared = "ReplicatedStorage/Shared" }
end

local Shared = Mock.GetPath(ROOTS.shared)
local BC = require(Shared.BattleCatalog)
-- the sim's own form-off marker (formEntry): a def with SimNoForm reads stage 0 forms; BattleSim's catalog() is this same module table
local realFormStageOf = BC.FormStageOf
BC.FormStageOf = function(def, stage)
	if type(def) == "table" and def.SimNoForm then
		return 0
	end
	return realFormStageOf(def, stage)
end
local BS = require(Shared.BattleSim)
local PC = require(Shared.PetCatalog)
local TC = require(Shared.TycoonCatalog)
local Config = require(Shared.Config)
local clock = Mock.RealClock or os.clock

local floor, sqrt, max, min, abs, huge = math.floor, math.sqrt, math.max, math.min, math.abs, math.huge
local cos, sin, atan2, pi = math.cos, math.sin, math.atan2, math.pi
local fmt = string.format
local DT = 0.1

local function dist(ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	return sqrt(dx * dx + dz * dz)
end

----------------------------------------------------------------------
-- Options
----------------------------------------------------------------------
local function parseArgs(str)
	local opts = { quick = false, seeds = nil, only = nil, verbose = false, xpmult = 1 }
	for raw in tostring(str or ""):gmatch("%S+") do
		local word = (raw:gsub("^%-%-", ""))
		if word == "quick" then
			opts.quick = true
		elseif word == "full" then
			opts.quick = false
		elseif word == "verbose" or word == "v" then
			opts.verbose = true
		elseif word == "ladder" then -- the opt-in C16 ladder mode (SIM.raidLadder): never a section, never on by default
			opts.ladder = true
		elseif word == "cost" then
			opts.cost = true
		else
			local key, value = word:match("^(%w+)=(.+)$")
			if key == "seeds" then
				opts.seeds = tonumber(value)
			elseif key == "xpmult" then
				opts.xpmult = tonumber(value) or 1
			elseif key == "only" then
				opts.only = {}
				for name in value:gmatch("[^,]+") do
					opts.only[name] = true
				end
			elseif key == "tiers" or key == "bosses" then -- the ladder mode's knobs (read only when the word `ladder` is there)
				opts[key] = {}
				for name in value:gmatch("[^,]+") do
					opts[key][#opts[key] + 1] = name
				end
			elseif key == "step" or key == "seeds1" or key == "seeds3" or key == "seeds8" or key == "confirm" then
				opts[key] = tonumber(value)
			elseif key == "out" or key == "fixture" then
				opts[key] = value
			end
		end
	end
	return opts
end

----------------------------------------------------------------------
-- Output
----------------------------------------------------------------------
local lines = {}
SIM.print = function(s)
	io.stdout:write(s .. "\n")
	io.stdout:flush()
end
local function out(s)
	lines[#lines + 1] = s
	SIM.print(s)
end

local targets = {}
local function target(name, ok, detail)
	targets[#targets + 1] = { name = name, ok = ok and true or false, detail = detail or "" }
	out(fmt("  %s %s%s", ok and "TARGET ok  " or "TARGET MISS", name, detail and (" (" .. detail .. ")") or ""))
end

local function pct(n, total)
	if total == 0 then
		return 0
	end
	return floor(100 * n / total + 0.5)
end

----------------------------------------------------------------------
-- Team specs
----------------------------------------------------------------------
local function pet(key, level, tier, extra)
	local p = { Key = key, Level = level or 1, Tier = tier }
	for k, v in pairs(extra or {}) do
		p[k] = v
	end
	return p
end

local ENTRY_FIELDS = { "Key", "PetId", "Def", "Level", "Tier", "Evo", "Train", "Boost", "Boss", "Handicap", "Crowned", "Xp", "XpNext", "Wild", "NoSpecial", "HpFraction" }
local function copyEntry(p)
	local e = {}
	for _, k in ipairs(ENTRY_FIELDS) do
		e[k] = p[k]
	end
	return e
end

-- a team spec: pets[1] is the fighter, 2-3 the helpers (a player team); flags { Npc = true } puts every pet on the floor
local function team(owner, side, pets, flags)
	local list = {}
	for i, p in ipairs(pets) do
		list[i] = copyEntry(p)
		list[i].Slot = i
	end
	local spec = { Owner = owner, Side = side, Pets = list }
	for k, v in pairs(flags or {}) do
		spec[k] = v
	end
	return spec
end

local function powerOf(pets)
	local list = {}
	for i, p in ipairs(pets) do
		list[i] = copyEntry(p)
	end
	return BC.TeamPower(list)
end

-- an NPC team of `petId` solved to `goal` UnitPower (the catalog solver: handicap / level / mini-boss / Boost)
local function npcOf(owner, petId, goal, opts)
	local e = BC.SolveEnemy(petId, goal, opts)
	return { Owner = owner, Side = 2, Npc = true, Name = owner, Pets = { { PetId = e.PetId, Key = e.PetId, Level = e.Level, Tier = e.Tier, Slot = 1, Boss = e.Boss, Boost = e.Boost, Handicap = e.Handicap } } }
end

-- Typical teams along the tycoon progression (teams of 3: fighter first)
SIM.Stages = {
	{ Id = "S1", Name = "Day 1", Pets = { pet("mallow_kitten", 1), pet("puddle_frog", 1), pet("pebble_pup", 1) } },
	{ Id = "S2", Name = "First week", Pets = { pet("mallow_kitten", 4), pet("biscuit_bear", 3), pet("maple_fox", 3) } },
	{ Id = "S3", Name = "Early", Pets = { pet("maple_fox", 6), pet("bubble_axolotl", 5), pet("storm_tabby", 4) } },
	{ Id = "S4", Name = "Early+", Pets = { pet("storm_tabby", 8), pet("frostling_penguin", 7), pet("bamboo_panda", 8) } },
	{ Id = "S5", Name = "Mid", Pets = { pet("aurora_fox", 12), pet("storm_tabby", 14), pet("frostling_penguin", 12) } },
	{ Id = "S6", Name = "Mid+", Pets = { pet("aurora_fox", 18), pet("moonlit_owl", 16), pet("ember_phoenix", 12) } },
	{ Id = "S7", Name = "Prestige 1", Pets = { pet("ember_phoenix", 24), pet("twilight_dragon", 22), pet("aurora_fox", 20, "Golden") } },
	{ Id = "S8", Name = "Prestige 2", Pets = { pet("cloudy_dragon", 25), pet("twilight_dragon", 28), pet("ember_phoenix", 26, "Golden") } },
	{ Id = "S9", Name = "Endgame", Pets = { pet("cloudy_dragon", 40, "Golden"), pet("stormfang", 35), pet("eclipse_dragon", 35) } },
	{ Id = "S10", Name = "Maxed", Pets = { pet("stormfang", 50, "Rainbow"), pet("cloudy_dragon", 45, "Rainbow"), pet("eclipse_dragon", 50, "Rainbow") } },
}
-- level beats rarity: the pairs of section levels
SIM.Commons = { "mallow_kitten", "puddle_frog", "biscuit_bear", "pebble_pup", "pip_penguin", "honey_bunny" }
SIM.Secrets = { "stormfang", "eclipse_dragon", "obsidian_phoenix", "phantom_kitsune" }
-- the top of the game: three L100 Rainbow pets, fully evolved and trained (the ring's top rounds must stay hard)
local MAX_TRAIN = { Speed = 10, Physique = 10, Ability = 10, Defense = 10 }
SIM.Maxed = { pet("stormfang", 100, "Rainbow", { Evo = 2, Train = MAX_TRAIN }), pet("eclipse_dragon", 100, "Rainbow", { Evo = 2, Train = MAX_TRAIN }), pet("cloudy_dragon", 100, "Rainbow", { Evo = 2, Train = MAX_TRAIN }) }
-- the Idle trainer: stands, presses nothing (the Default trainer = SIM.Player's defaults: dodge 0.7, mistime 0.5, every button)
SIM.Idle = { dodge = 0, element = false, specials = false, buffs = false, swap = false, attack = false, cheer = false }
-- the teams of the balance targets (spec 2026-10-31 s.4)
local function commonTrio(level)
	return { pet("mallow_kitten", level), pet("puddle_frog", level), pet("pebble_pup", level) }
end
SIM.Teams = {
	S1 = commonTrio(1),
	One = { pet("mallow_kitten", 1) },
	L7 = commonTrio(7),
	Leg = { pet("ember_phoenix", 1), pet("twilight_dragon", 1), pet("sunbeam_bear", 1) },
	Owner = { pet("stormfang", 10), pet("obsidian_phoenix", 11), pet("phantom_kitsune", 11) },
	L50 = { pet("ember_phoenix", 50, nil, { Evo = 2 }), pet("twilight_dragon", 50, nil, { Evo = 2 }), pet("sunbeam_bear", 50, nil, { Evo = 2 }) },
	Max = SIM.Maxed,
}
-- the spec's table as bands (every band is inclusive); Progress in minutes (medians over 24 players)
SIM.Targets = {
	Ring = {
		S1 = { Default = { 2, 4 }, Idle = { 1, 2 }, Reach5 = 10, Win1 = 95 },
		One = { Default = { 1, 2 }, Idle = { 1, 1 } },
		Leg = { Default = { 6, 10 }, Idle = { 3, 5 } },
		Owner = { Default = { 16, 22 }, Idle = { 9, 13 } },
		L50 = { Default = { 35, 43 }, Idle = { 27, 35 } },
		Max = { Default = { 60, 95 } },
	},
	Dungeon = {
		S1 = { Room1 = 90, Room2 = { 40, 60 }, Clear = 15 },
		L7 = { Clear = 80 },
		Leg = { Floor = { 1, 3 } },
		Owner = { Floor = { 3, 5 } },
		L50 = { Floor = { 6, 8 } },
		Max = { Floor = { 12, 12 } },
	},
	Progress = { Ring5 = { 4, 9 }, F1 = { 4, 10 }, Ring10 = { 20, 45 } },
	Raid = { Solo = 15, SoloAverage = { 2, 8 }, Three = { 25, 55 }, Eight = 70, Group = { 100, 240 }, Warning = 2.5 },
	Duel = { Timeouts = 5, AvgSeconds = 100 }, -- (feel-balance review) the mirror duels' pace
}
local function inBand(value, band)
	return value >= band[1] and value <= band[2]
end
-- the fight tiers' reference teams (spec 2026-11-01): RaidTeams near the top of the tier, RaidBottom at its bottom edge
SIM.RaidTeams = {
	Starter = { pet("aurora_fox", 18), pet("moonlit_owl", 17), pet("ember_phoenix", 16) },
	Mid = { pet("ember_phoenix", 47, nil, { Evo = 1 }), pet("twilight_dragon", 46, nil, { Evo = 1 }), pet("aurora_fox", 45, "Golden", { Evo = 1 }) },
	High = { pet("cloudy_dragon", 77, "Golden", { Evo = 2 }), pet("stormfang", 76, nil, { Evo = 2 }), pet("eclipse_dragon", 75, nil, { Evo = 2 }) },
	Max = SIM.Maxed,
}
SIM.RaidBottom = {
	Starter = SIM.Teams.S1,
	Mid = { pet("mallow_kitten", 20, nil, { Evo = 1 }), pet("puddle_frog", 20, nil, { Evo = 1 }), pet("pebble_pup", 20, nil, { Evo = 1 }) },
	High = { pet("ember_phoenix", 50, nil, { Evo = 2 }), pet("twilight_dragon", 50, nil, { Evo = 2 }), pet("sunbeam_bear", 50, nil, { Evo = 2 }) },
	Max = { pet("stormfang", 80, nil, { Evo = 2 }), pet("eclipse_dragon", 80, nil, { Evo = 2 }), pet("obsidian_phoenix", 80, nil, { Evo = 2 }) },
}

----------------------------------------------------------------------
-- A scripted player (the trainer + the kit). Wave 6: the trainer STANDS (opts.move "stand", default; "wander" = a slow
-- random walk inside the zone) and the pet fights by itself (the engage rule); the skill is the timed Dash: for each
-- wind-up aimed at my fighter and each telegraph covering it, with probability opts.dodge (the skill rate, default 0.7)
-- Dash inside ParryWindow (0.05-0.2 s before it lands), else with probability opts.mistime (default 0.5) too early (0.45-
-- 0.8 s before), else not at all; never sooner than a human reaction (0.1-0.3 s); the 2.5 s cooldown is real (the earliest
-- pending press wins). It directs the pet (ATTACK on a new target in reach), ELEMENT / SPECIAL when ready, helper BUFFs,
-- SWAPs a dying fighter and presses Cheer up! whenever it is ready in a raid / dungeon (opts.cheer, default true).
----------------------------------------------------------------------
local Player = {}
Player.__index = Player

local function lcg(seed)
	local s = (seed * 7919 + 17) % 2147483647
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

local function inShape(ev, x, z, radius)
	if ev.shape == "Line" then
		local dx, dz = x - ev.x, z - ev.z
		local dirX, dirZ = cos(ev.angle), sin(ev.angle)
		local along = dx * dirX + dz * dirZ
		if along < -radius or along > ev.length + radius then
			return false
		end
		return abs(dx * dirZ - dz * dirX) <= ev.width / 2 + radius
	end
	local dx, dz = x - ev.x, z - ev.z
	return dx * dx + dz * dz <= (ev.r + radius) * (ev.r + radius)
end

-- (feel-balance) my fighter as a person sees it: at its rest spot, and at its bite point while the snapshot carries one
-- (BattleSim's body point: a melee pet drawn dashing in). A shape over either is a shape over my pet
local function covers(ev, me, radius)
	if inShape(ev, me.x, me.z, radius) then
		return true
	end
	return me.bx ~= nil and inShape(ev, me.bx, me.bz, radius)
end

function Player.new(battle, owner, seed, opts)
	local self = setmetatable({}, Player)
	self.battle = battle
	self.owner = owner
	self.rand = lcg(seed)
	self.opts = opts or {}
	self.info = {}
	self.side = nil
	for _, info in ipairs(battle:StaticUnits()) do
		self.info[info.id] = info
		if info.owner == owner then
			self.side = info.side
		end
	end
	local tinfo = battle:TeamOf(owner)
	local snap = battle:Snapshot()
	local me = tinfo and tinfo.Fighter and snap.Units[tinfo.Fighter]
	self.cx, self.cz = me and me.x or 0, me and me.z or 0
	self.dashAt = nil
	self.lethals = {}
	self.wanderX, self.wanderZ = nil, nil
	self.wanderRand = lcg(seed + 101) -- its own stream: wandering never changes the Dash rolls
	self.castAt = nil
	self.dodges = 0
	self.parries = 0
	self.mode = battle.mode
	self.lastHp = nil
	self.delay = self.opts.delay or 0 -- the feed delay in steps (the move section: 200 ms = 2)
	self.history = {}
	self.zoneX = battle.zone.HalfX
	self.zoneZ = battle.zone.HalfZ
	return self
end

function Player:reaction()
	local lo, hi = 0.1, 0.3
	if type(self.opts.reaction) == "table" then
		lo, hi = self.opts.reaction[1], self.opts.reaction[2]
	end
	return lo + (hi - lo) * self.rand()
end

-- (battle-feel review fix) does an enemy's Cast (BattleSim's real cast, Damage.SpecialCast) aim at my fighter? Its target,
-- or its fixed spot (tx / tz) with my fighter inside the kind's area (BattleCatalog.Specials Radius; the Beam's line from
-- the caster through the spot). Support casts (Heal / Shield / Rally / Haste) and my own side's never do
local SUPPORT = {}
for _, k in ipairs(BC.SupportKinds or {}) do
	SUPPORT[k] = true
end

function Player:castCovers(ev, fid, me, myInfo, units)
	local info = self.info[ev.unit]
	if not info or info.side == self.side or SUPPORT[ev.kind] then
		return false
	end
	if ev.target == fid then
		return true
	end
	if type(ev.tx) ~= "number" or type(ev.tz) ~= "number" then
		return false
	end
	local spec = BC.Specials[ev.kind] or {}
	local r = myInfo.radius or 2
	if ev.kind == "Beam" then
		local c = units[ev.unit]
		if not c then
			return false
		end
		local dx, dz = ev.tx - c.x, ev.tz - c.z
		local len = sqrt(dx * dx + dz * dz)
		if len < 0.01 then
			return false
		end
		return covers({ shape = "Line", x = c.x, z = c.z, angle = math.atan2(dz, dx), length = spec.Length or 26, width = spec.Width or 4 }, me, r)
	end
	if type(spec.Radius) == "number" then
		return covers({ x = ev.tx, z = ev.tz, r = spec.Radius }, me, r)
	end
	return false
end

function Player:step(events, snapshot)
	local b = self.battle
	local t = b:Time()
	local units = snapshot.Units
	local tinfo = b:TeamOf(self.owner)
	if not tinfo or not tinfo.Fighter then
		return
	end
	local fid = tinfo.Fighter
	local me = units[fid]
	local myInfo = self.info[fid]
	for _, ev in ipairs(events) do
		if ev.type == "Spawn" or ev.type == "Wave" then
			for _, info in ipairs(ev.units) do
				self.info[info.id] = info
			end
		end
	end
	if not me or me.hp <= 0 or not myInfo then
		return
	end
	local dodge = self.opts.dodge
	if dodge == nil then
		dodge = 0.7
	end
	local mistime = self.opts.mistime
	if mistime == nil then
		mistime = 0.5
	end
	-- the timed Dash: a wind-up aimed at my fighter, a telegraph covering it (a lethal one, wherever it is: the player watches
	-- it the whole warning, its press is kept below and fires if the fighter is in or near the shape by then)
	for _, ev in ipairs(events) do
		local at = nil
		local lethal = false
		if ev.type == "Windup" and ev.target == fid then
			at = ev.at
		elseif ev.type == "Telegraph" and ev.lethal then
			at = ev.at
			lethal = true
		elseif ev.type == "Telegraph" and covers(ev, me, myInfo.radius or 2) then
			at = ev.at
		elseif ev.type == "Cast" and type(ev.at) == "number" and self:castCovers(ev, fid, me, myInfo, units) then
			-- (battle-feel review fix) the real cast's charge is a tell like a wind-up: dodged the same way
			at = ev.at
		elseif ev.type == "Parry" and ev.unit == fid then
			self.parries = self.parries + 1
		end
		if at and dodge > 0 then
			local press = nil
			local roll = self.rand()
			if roll < dodge then
				press = at - (0.05 + 0.15 * self.rand())
			elseif self.rand() < mistime then
				press = at - (0.45 + 0.35 * self.rand())
			end
			if press then
				press = max(press, t + self:reaction())
				if lethal then
					self.lethals[#self.lethals + 1] = { ev = ev, press = press }
				elseif not self.dashAt or press < self.dashAt then
					self.dashAt = press
				end
			end
		end
	end
	-- the target: the lock when alive, else the nearest living enemy on the floor
	local target, bestD2 = nil, huge
	for id, u in pairs(units) do
		local info = self.info[id]
		if info and info.side ~= self.side and u.hp > 0 and u.state ~= 3 then
			local dx, dz = u.x - me.x, u.z - me.z
			local d2 = dx * dx + dz * dz
			if d2 < bestD2 then
				target, bestD2 = id, d2
			end
		end
	end
	-- the trainer stands (the podium / the fight area's edge); "wander" = a slow random walk inside the zone
	if self.opts.move == "wander" then
		if not self.wanderX or dist(self.cx, self.cz, self.wanderX, self.wanderZ) < 1 then
			self.wanderX = (self.wanderRand() * 2 - 1) * (self.zoneX - 3)
			self.wanderZ = (self.wanderRand() * 2 - 1) * (self.zoneZ - 3)
		end
		local speeds = tinfo.Speed or { Walk = 12 }
		local gx, gz = self.wanderX - self.cx, self.wanderZ - self.cz
		local gd = sqrt(gx * gx + gz * gz)
		if gd > 0.05 then
			local step = min(gd, (speeds.Walk or 12) * 0.5 * DT)
			self.cx, self.cz = self.cx + gx / gd * step, self.cz + gz / gd * step
		end
		self.cx = max(-self.zoneX + 1, min(self.zoneX - 1, self.cx))
		self.cz = max(-self.zoneZ + 1, min(self.zoneZ - 1, self.cz))
	end
	-- the Move feed (with an optional delay of `delay` steps: what a 200 ms old position looks like)
	self.history[#self.history + 1] = { self.cx, self.cz }
	local idx = max(1, #self.history - self.delay)
	local fed = self.history[idx]
	b:Command(self.owner, "Move", fed[1], fed[2])
	if #self.history > 64 then
		table.remove(self.history, 1)
	end
	-- Cheer up! (raids / dungeons) whenever it is ready
	local cdNow = tinfo.Cooldowns or {}
	if self.opts.cheer ~= false and (self.mode == "Raid" or self.mode == "Dungeon") and (cdNow.Cheer or 0) <= 0 and target then
		b:Command(self.owner, "Cheer")
	end
	-- dash (a player saves it for a lethal attack: no press that would leave it on cooldown when the lethal lands)
	local lethalDue, lethalNext = false, nil
	for i = #self.lethals, 1, -1 do
		local pending = self.lethals[i]
		local close = covers(pending.ev, me, (myInfo.radius or 2) + 3)
		if t >= pending.press or t + DT >= pending.ev.at then -- (a press between the last step and the hit goes in on the last step, as a real command would)
			lethalDue = lethalDue or close
			table.remove(self.lethals, i)
		elseif close and (not lethalNext or pending.press < lethalNext) then
			lethalNext = pending.press
		end
	end
	if lethalDue then
		self.dashAt = nil
		if b:Command(self.owner, "Dash") then
			self.dodges = self.dodges + 1
		end
	elseif self.dashAt and t >= self.dashAt then
		self.dashAt = nil
		if (not lethalNext or t + BC.Fighter.DashCooldown <= lethalNext) and b:Command(self.owner, "Dash") then
			self.dodges = self.dodges + 1
		end
	end
	if not target then
		return
	end
	local tu = units[target]
	local tinfo2 = self.info[target]
	-- (battle-feel T2) a melee pet fights from BattleCatalog.Damage.Standoff farther out (BattleSim grows its attack test
	-- alike): the scripted player's "in reach" (its buffs, its ATTACK press, its ELEMENT press) counts it too (0 = as before)
	local so = (not myInfo.ranged) and (tonumber(BC.Damage.Standoff) or 0) or 0
	local reach = (myInfo.range or 4) + (tinfo2 and tinfo2.radius or 2) + so + 1.0
	local dx, dz = tu.x - me.x, tu.z - me.z
	local d = sqrt(dx * dx + dz * dz)
	-- dungeon fixes (4): the pet auto-attacks; the player only DIRECTS it (one ATTACK press when the wanted target changes)
	if self.opts.attack ~= false and d <= reach and target ~= self.directed then
		if b:Command(self.owner, "Attack", target) then
			self.directed = target
		end
	end
	local cd = tinfo.Cooldowns or {}
	if self.opts.element ~= false and (cd.Element or 0) <= 0 and d <= max(13, myInfo.range or 4) + so + (tinfo2 and tinfo2.radius or 2) then
		b:Command(self.owner, "Element", target)
	end
	if self.opts.specials ~= false and me.meter >= 100 then
		if not self.castAt then
			self.castAt = t + 0.3 + 0.5 * self.rand()
		elseif t >= self.castAt then
			if b:Command(self.owner, "Special") then
				self.castAt = nil
			else
				self.castAt = t + 0.5
			end
		end
	else
		self.castAt = nil
	end
	-- helper buffs: heals when hurt, everything else when fighting
	if self.opts.buffs ~= false then
		local hpFrac = me.hp / max(1, myInfo.maxHp)
		for _, hid in ipairs(tinfo.Bench or {}) do
			local hinfo = self.info[hid]
			local hu = units[hid]
			if hinfo and hu and hu.hp > 0 and hinfo.bench and (cd.Buff[hinfo.bench] or 0) <= 0 then
				local kind = hinfo.buff and hinfo.buff.Kind
				local healing = kind == "Heal" or kind == "Water" or kind == "Nature"
				if (healing and hpFrac < 0.6) or (not healing and d <= reach + 6) then
					b:Command(self.owner, "Buff", hinfo.bench)
				end
			end
		end
		-- swap a dying fighter for the healthiest helper
		if self.opts.swap ~= false and hpFrac < 0.2 and (cd.Swap or 0) <= 0 then
			local best, bestHp = nil, 0.4
			for _, hid in ipairs(tinfo.Bench or {}) do
				local hinfo = self.info[hid]
				local hu = units[hid]
				if hinfo and hu and hu.hp > 0 and hinfo.bench then
					local frac = hu.hp / max(1, hinfo.maxHp)
					if frac > bestHp then
						best, bestHp = hinfo.bench, frac
					end
				end
			end
			if best then
				b:Command(self.owner, "Swap", best)
			end
		end
	end
end

----------------------------------------------------------------------
-- Running battles
----------------------------------------------------------------------
-- policies: { [owner] = "auto" | "player" | "idle" }; "auto" teams must carry Auto = true in their spec (the AI plays
-- the kit, no dodging), "player" teams get a scripted Player, "idle" teams never command
function SIM.run(setup, policies, playerOpts)
	local b, err = BS.new(setup)
	if not b then
		return nil, err
	end
	local players = {}
	for owner, policy in pairs(policies or {}) do
		if policy == "player" then
			players[#players + 1] = Player.new(b, owner, (setup.Seed or 1) * 31 + (tonumber(owner) or 7), playerOpts)
		end
	end
	table.sort(players, function(a, c)
		return tostring(a.owner) < tostring(c.owner)
	end)
	local stats = { steps = 0, events = 0, hits = 0, misses = 0, kos = 0, specials = 0, telegraphs = 0, maxPetHit = 0, maxBossHit = 0, bossHits = 0, dodges = 0, parries = 0, teleHits = 0, swaps = 0, buffs = 0, elements = 0, lethalHits = 0 }
	local hpOf = {}
	local kindOf = {}
	for _, info in ipairs(b:StaticUnits()) do
		hpOf[info.id] = info.maxHp
		kindOf[info.id] = info.kind
	end
	local maxSteps = floor((b.timeLimit + 5) / DT) + 10
	local t0 = clock()
	while not b:IsFinished() and stats.steps < maxSteps do
		local events = b:Step(DT)
		stats.steps = stats.steps + 1
		stats.events = stats.events + #events
		for _, ev in ipairs(events) do
			if ev.type == "Hit" then
				if ev.miss then
					stats.misses = stats.misses + 1
				else
					stats.hits = stats.hits + 1
					local maxHp = hpOf[ev.to]
					if maxHp and not ev.zone then
						local frac = ev.dmg / maxHp
						if ev.from and kindOf[ev.from] == "Boss" then
							stats.bossHits = stats.bossHits + 1
							if ev.tele then
								stats.teleHits = stats.teleHits + 1
							end
							if ev.lethal then
								stats.lethalHits = stats.lethalHits + 1
							elseif frac > stats.maxBossHit then
								stats.maxBossHit = frac
							end
						elseif frac > stats.maxPetHit then
							stats.maxPetHit = frac
						end
					end
				end
			elseif ev.type == "KO" then
				stats.kos = stats.kos + 1
			elseif ev.type == "Special" then
				stats.specials = stats.specials + 1
			elseif ev.type == "Element" then
				stats.elements = stats.elements + 1
			elseif ev.type == "Swap" then
				stats.swaps = stats.swaps + 1
			elseif ev.type == "Buff" then
				stats.buffs = stats.buffs + 1
			elseif ev.type == "Telegraph" then
				stats.telegraphs = stats.telegraphs + 1
			elseif ev.type == "Spawn" or ev.type == "Wave" then
				for _, info in ipairs(ev.units) do
					hpOf[info.id] = info.maxHp
					kindOf[info.id] = info.kind
				end
			end
		end
		if #players > 0 then
			-- the players act in a rotating order (no side gains from sending its commands first)
			local snap = b:Snapshot()
			local np = #players
			local first = stats.steps % np
			for k = 0, np - 1 do
				players[1 + (first + k) % np]:step(events, snap)
			end
		end
	end
	stats.seconds = clock() - t0
	for _, p in ipairs(players) do
		stats.dodges = stats.dodges + p.dodges
		stats.parries = stats.parries + p.parries
	end
	local result = b:Result()
	if not result then
		result = { Reason = "Unfinished", Duration = b:Time(), Winners = {}, Losers = {}, Damage = {}, Shares = {}, Survivors = {} }
	end
	return result, stats, b
end

local function series(makeSetup, policies, seeds, playerOpts)
	local agg = { n = 0, wins = { [1] = 0, [2] = 0 }, draws = 0, timeouts = 0, dur = 0, wonDur = 0, maxDur = 0, maxPetHit = 0, maxBossHit = 0, kos = 0, specials = 0, seconds = 0, dodges = 0, parries = 0, telegraphs = 0, teleHits = 0, bossHits = 0, misses = 0, lethalHits = 0, durations = {} }
	for seed = 1, seeds do
		local result, stats = SIM.run(makeSetup(seed), policies, playerOpts)
		if result then
			agg.n = agg.n + 1
			if result.WinnerSide == 1 or result.WinnerSide == 2 then
				agg.wins[result.WinnerSide] = agg.wins[result.WinnerSide] + 1
			else
				agg.draws = agg.draws + 1
			end
			if result.WinnerSide == 1 then
				agg.wonDur = agg.wonDur + result.Duration
			end
			if result.Reason == "Timeout" then
				agg.timeouts = agg.timeouts + 1
			end
			agg.dur = agg.dur + result.Duration
			agg.maxDur = max(agg.maxDur, result.Duration)
			agg.durations[#agg.durations + 1] = result.Duration
			agg.maxPetHit = max(agg.maxPetHit, stats.maxPetHit)
			agg.maxBossHit = max(agg.maxBossHit, stats.maxBossHit)
			agg.kos = agg.kos + stats.kos
			agg.specials = agg.specials + stats.specials
			agg.seconds = agg.seconds + stats.seconds
			agg.dodges = agg.dodges + stats.dodges
			agg.parries = agg.parries + stats.parries
			agg.telegraphs = agg.telegraphs + stats.telegraphs
			agg.teleHits = agg.teleHits + stats.teleHits
			agg.bossHits = agg.bossHits + stats.bossHits
			agg.misses = agg.misses + stats.misses
			agg.lethalHits = agg.lethalHits + stats.lethalHits
		end
	end
	agg.winPct = pct(agg.wins[1], agg.n)
	agg.avgDur = agg.n > 0 and agg.dur / agg.n or 0
	agg.avgWonDur = agg.wins[1] > 0 and agg.wonDur / agg.wins[1] or 0
	return agg
end

local function median(list)
	if #list == 0 then
		return 0
	end
	local copy = {}
	for i, v in ipairs(list) do
		copy[i] = v
	end
	table.sort(copy)
	return copy[floor(#copy / 2) + 1]
end

local function mean(list)
	local s = 0
	for _, v in ipairs(list) do
		s = s + v
	end
	return #list > 0 and s / #list or 0
end

-- the level-1 Commons / Uncommons a new player can roll
local function starters()
	local list = {}
	for _, def in ipairs(PC.Pets) do
		local rollable = (PC.IsRollable and PC.IsRollable(def.Id)) or (not PC.IsRollable and def.EventOnly ~= true)
		if rollable and (def.Rarity == "Common" or def.Rarity == "Uncommon") then
			list[#list + 1] = def.Id
		end
	end
	return list
end

----------------------------------------------------------------------
-- The dungeon: one room = a fresh BattleSim (Mode Dungeon, full HP, the room's time limit) whose waves are spawned
-- one after the other (the next wave when EnemiesDown fires; the boss room: the boss, then the escort at EscortAt)
----------------------------------------------------------------------
-- returns cleared (bool), seconds; teams = player team specs, policies as in SIM.run; waveOpts = DungeonWave's opts (Eased)
function SIM.dungeonRoom(f, r, teams, policies, seed, playerOpts, waveOpts)
	local D = BC.Dungeon
	local n = #teams
	local isBoss = (r == 4)
	local zone = isBoss and D.Zones.Boss or D.Zones.Room
	local limit = (f == 1) and D.Floor1RoomTime or D.RoomTime
	local b = BS.new({ Mode = "Dungeon", Seed = seed * 7 + r, Zone = zone, TimeLimit = limit, Teams = teams })
	if not b then
		return false, 0
	end
	local players = {}
	for owner, policy in pairs(policies or {}) do
		if policy == "player" then
			players[#players + 1] = Player.new(b, owner, seed * 31 + (tonumber(owner) or 7), playerOpts)
		end
	end
	table.sort(players, function(a, c)
		return tostring(a.owner) < tostring(c.owner)
	end)
	local nWaves = isBoss and 2 or ((f == 1) and D.Floor1Waves[r] or D.Waves[r])
	local wave = 1
	local escortDue = false
	-- the Throne's enemies spawn at the foot of the dais stairs (DungeonBuilder's SpawnAnchor, zone-local z 15)
	local anchor = isBoss and { 0, 15 } or nil
	b:SpawnEnemies(BC.DungeonWave(f, r, 1, n, seed, waveOpts).Pets, { Wave = 1, Anchor = anchor })
	local steps, maxSteps = 0, floor((limit + 5) / DT) + 10
	local cleared = false
	while not b:IsFinished() and steps < maxSteps do
		local events = b:Step(DT)
		steps = steps + 1
		local down = false
		for _, ev in ipairs(events) do
			if ev.type == "EnemiesDown" then
				down = true
			end
		end
		if isBoss and wave == 1 and not escortDue then
			local hp = b:BossHp()
			if hp and hp <= D.EscortAt then
				escortDue = true
				b:SpawnEnemies(BC.DungeonWave(f, r, 2, n, seed).Pets, { Wave = 2, Anchor = anchor })
				wave = 2
			end
		end
		if down then
			if b:LivingEnemies() == 0 then
				if wave >= nWaves then
					cleared = true
					b:Finish("Cleared")
				else
					wave = wave + 1
					b:SpawnEnemies(BC.DungeonWave(f, r, wave, n, seed, waveOpts).Pets, { Wave = wave })
				end
			end
		end
		if not b:IsFinished() and #players > 0 then
			local snap = b:Snapshot()
			local np = #players
			local first = steps % np
			for k = 0, np - 1 do
				players[1 + (first + k) % np]:step(events, snap)
			end
		end
	end
	return cleared, b:Time()
end

-- rooms cleared (0..4) and the minutes of a floor for a party of stage teams
function SIM.dungeonFloor(f, stagePets, party, seed, playerOpts)
	local teams, policies = {}, {}
	for i = 1, party do
		teams[i] = team(300 + i, 1, stagePets)
		policies[300 + i] = "player"
	end
	local seconds = 0
	for r = 1, 4 do
		local ok, s = SIM.dungeonRoom(f, r, teams, policies, seed, playerOpts)
		seconds = seconds + s
		if not ok then
			return r - 1, seconds / 60
		end
	end
	return 4, seconds / 60
end

----------------------------------------------------------------------
-- Sections
----------------------------------------------------------------------
local sections = {}
local order = {}
local function section(name, fn)
	sections[name] = fn
	order[#order + 1] = name
end

local function header(title)
	out("")
	out("== " .. title .. " ==")
end

-- 1. roster: every pet's battle numbers
section("roster", function()
	header("Roster: level-1 battle numbers (Support = Economy pets x2.6 power / x1.5 HP; walk / run = the character's battle speed)")
	out(fmt("  %-18s %-9s %-7s %-9s %6s %6s %5s %6s %5s %5s %5s %s", "pet", "rarity", "role", "species", "hp", "hit", "int", "dps", "power", "walk", "run", "helper buff"))
	for _, def in ipairs(PC.Pets) do
		local us = BC.UnitStats(def, 1)
		local kind = BC.BuffOf(def)
		out(fmt("  %-18s %-9s %-7s %-9s %6.0f %6.2f %5.2f %6.2f %5d %5.1f %5.1f %s", def.Id, def.Rarity, us.Role, us.Species, us.MaxHp, us.Hit, us.Interval, us.Dps, BC.UnitPower(def, 1), us.Walk, us.Run, tostring(kind)))
	end
	local okV, problems = BC.Validate()
	target("BattleCatalog.Validate() passes", okV, table.concat(problems, "; "))
end)

-- 2. fighter: the played kit vs a passive NPC of k x its power
section("fighter", function(opts)
	header("Fighter: one played pet (no helpers, a kid dodging 40% of the wind-ups) vs a passive NPC of the same species at k x its UnitPower")
	local seeds = max(8, floor(opts.seeds / 3))
	local cases = { { "mallow_kitten", 1 }, { "maple_fox", 6 }, { "aurora_fox", 12 }, { "ember_phoenix", 24 }, { "stormfang", 50, "Rainbow" } }
	local ks = { 1.0, 1.2, 1.4, 1.6, 1.8, 2.0 }
	local kSum, kN = 0, 0
	local durLo, durHi, longest = huge, 0, 0
	for _, c in ipairs(cases) do
		local p = pet(c[1], c[2], c[3])
		local up = BC.UnitPower(copyEntry(p))
		local row = {}
		local wins = {}
		for _, k in ipairs(ks) do
			local agg = series(function(seed)
				return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, { p }), npcOf("npc", c[1], up * k, { MaxLevel = 100 }) } }
			end, { [1] = "player" }, seeds, { dodge = 0.4 })
			row[#row + 1] = fmt("k%.1f %3d%%/%2.0fs", k, agg.winPct, agg.avgDur)
			wins[#wins + 1] = agg.winPct
			if k == 1.0 then
				durLo, durHi = min(durLo, agg.avgDur), max(durHi, agg.avgDur)
				longest = max(longest, agg.maxDur)
			end
		end
		-- the break-even k (the 50% crossing, interpolated between the grid points)
		local k50 = ks[#ks]
		for i = 1, #ks - 1 do
			if wins[i] >= 50 and wins[i + 1] < 50 then
				local span = wins[i] - wins[i + 1]
				k50 = ks[i] + (ks[i + 1] - ks[i]) * ((wins[i] - 50) / max(1, span))
				break
			end
		end
		if wins[1] < 50 then
			k50 = ks[1]
		end
		out(fmt("  %-18s power %5d  %s  break-even k %.2f", c[1] .. " L" .. c[2], up, table.concat(row, "  "), k50))
		kSum, kN = kSum + k50, kN + 1
	end
	local kitLo, kitHi = kSum / max(1, kN), kSum / max(1, kN)
	target("kit factor: a played fighter breaks even against a passive NPC of 1.25-1.7 x its power (the mean break-even k over the cases)", kitLo >= 1.25 and kitHi <= 1.7, fmt("mean k %.2f", kitLo))
	target("mirror fights (k 1.0) last 6-45 s on average and none reaches the Ring's 90 s", durLo >= 6 and durHi <= 45 and longest < 90, fmt("%.0f-%.0f s, longest %.0f s", durLo, durHi, longest))
end)

-- 3. support
section("support", function(opts)
	header("Support: Economy pets fight as Supports (x2.6 power / x1.5 HP): DPS ratio vs Combat pets, Commons + Uncommons")
	local cd, cn, sd, sn, ch, sh = 0, 0, 0, 0, 0, 0
	for _, def in ipairs(PC.Pets) do
		if def.Rarity == "Common" or def.Rarity == "Uncommon" then
			local us = BC.UnitStats(def, 1)
			if us.Role == "Support" then
				sd, sn, sh = sd + us.Dps, sn + 1, sh + us.MaxHp
			else
				cd, cn, ch = cd + us.Dps, cn + 1, ch + us.MaxHp
			end
		end
	end
	local ratio = (sd / sn) / (cd / cn)
	local hpRatio = (sh / sn) / (ch / cn)
	out(fmt("  average DPS combat %.2f vs support %.2f = %.2f; HP %.0f vs %.0f = %.2f", cd / cn, sd / sn, ratio, ch / cn, sh / sn, hpRatio))
	target("Support DPS ratio 0.65-0.75 of a Combat pet", ratio >= 0.65 and ratio <= 0.75, fmt("%.2f", ratio))
	target("Support HP ratio 0.6-0.9 of a Combat pet", hpRatio >= 0.6 and hpRatio <= 0.9, fmt("%.2f", hpRatio))
	header("Support: a Support fighter alone (L8, dodge 25%) vs two puddle_frog L8 (can fight, best as a helper)")
	local seeds = max(4, floor(opts.seeds / 4))
	local total, n = 0, 0
	for _, id in ipairs({ "pebble_pup", "pip_penguin", "honey_bunny", "mochi_slime" }) do
		local agg = series(function(seed)
			return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, { pet(id, 8) }), team("frogs", 2, { pet("puddle_frog", 8), pet("puddle_frog", 8) }, { Npc = true }) } }
		end, { [1] = "player" }, seeds, { dodge = 0.25 })
		out(fmt("  %-15s wins %3d%%  dur %4.1f s", id, agg.winPct, agg.avgDur))
		total, n = total + agg.winPct, n + 1
	end
	local kitten = series(function(seed)
		return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, { pet("mallow_kitten", 8) }), team("frogs", 2, { pet("puddle_frog", 8), pet("puddle_frog", 8) }, { Npc = true }) } }
	end, { [1] = "player" }, seeds, { dodge = 0.25 })
	out(fmt("  %-15s wins %3d%%  dur %4.1f s (the Combat reference)", "mallow_kitten", kitten.winPct, kitten.avgDur))
	target("a Support fighter beats two puddle_frog L8 in 10-60% of the seeds (average of the four)", total / n >= 10 and total / n <= 60, fmt("%.0f%%", total / n))
end)

-- 3b. levels: the battle-only stat path (spec 2026-10-31 s.5)
section("levels", function(opts)
	header("Levels: level beats rarity, single pets, scripted players both sides (Common win % against each Secret)")
	local seeds = opts.quick and 8 or 24
	local function meanOver(cLevel, cExtra, sLevel)
		local total, n = 0, 0
		for _, c in ipairs(SIM.Commons) do
			local row = {}
			for _, s in ipairs(SIM.Secrets) do
				local agg = series(function(seed)
					return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, { pet(c, cLevel, nil, cExtra) }), team(2, 2, { pet(s, sLevel) }) } }
				end, { [1] = "player", [2] = "player" }, seeds)
				row[#row + 1] = fmt("%3d%%", agg.winPct)
				total, n = total + agg.winPct, n + 1
			end
			out(fmt("  %-14s L%-3d vs Secrets L%-3d %s", c, cLevel, sLevel, table.concat(row, " ")))
		end
		return total / max(1, n)
	end
	local mean30 = meanOver(30, nil, 1)
	local mean100 = meanOver(100, { Evo = 1 }, 50)
	local allPairs = true
	local cases = { { 1, 0 }, { 20, 1 }, { 50, 2 }, { 100, 2 } }
	for _, case in ipairs(cases) do
		for _, c in ipairs(SIM.Commons) do
			for _, s in ipairs(SIM.Secrets) do
				if BC.UnitPower(pet(s, case[1], nil, { Evo = case[2] })) <= BC.UnitPower(pet(c, case[1], nil, { Evo = case[2] })) then
					allPairs = false
					out(fmt("  %s does not out-power %s at L%d stage %d", s, c, case[1], case[2]))
				end
			end
		end
	end
	-- the spec's about 95% and about 84%, a small margin under the measured numbers
	target("level beats rarity: a L30 Common beats a L1 Secret (mean win rate >= 93% over the 24 pairs)", mean30 >= 93, fmt("%.0f%%", mean30))
	target("a L100 evolved (stage 1) Common beats an unevolved L50 Secret (mean >= 80%)", mean100 >= 80, fmt("%.0f%%", mean100))
	target("a Secret stays the stronger pet at equal level and stage (UnitPower, L1 / L20 e1 / L50 e2 / L100 e2, every pair)", allPairs)
end)

-- 4. duels
section("duels", function(opts)
	header("Duels: mirror teams per stage (scripted players both sides): fair, no draws; a 120 s timeout goes to the side with more damage")
	local seeds = max(32, opts.seeds)
	local worst, longest, draws, timeouts, wins1, n = 50, 0, 0, 0, 0, 0
	local stageOk = true
	-- (feel-balance review) the duel's pace: the worst stage's timeout share and average length (the evolved mirror below)
	local paceOk, worstOut, worstDur = true, 0, 0
	local DT_ = SIM.Targets.Duel
	for _, st in ipairs(SIM.Stages) do
		local agg = series(function(seed)
			return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, st.Pets), team(2, 2, st.Pets) } }
		end, { [1] = "player", [2] = "player" }, seeds)
		out(fmt("  %-4s %-11s power %6d  side1 %3d%%  draws %d  timeouts %2d  dur %5.1f s (max %5.1f)  maxHit %.2f", st.Id, st.Name, powerOf(st.Pets), agg.winPct, agg.draws, agg.timeouts, agg.avgDur, agg.maxDur, agg.maxPetHit))
		if abs(agg.winPct - 50) > abs(worst - 50) then
			worst = agg.winPct
		end
		if agg.winPct < 30 or agg.winPct > 70 then
			stageOk = false
		end
		longest = max(longest, agg.maxDur)
		worstOut, worstDur = max(worstOut, pct(agg.timeouts, agg.n)), max(worstDur, agg.avgDur)
		draws = draws + agg.draws
		timeouts = timeouts + agg.timeouts
		wins1 = wins1 + agg.wins[1]
		n = n + agg.n
	end
	local overall = pct(wins1, n)
	target("mirror duels are fair: 40-60% over every stage together and 30-70% at each stage", overall >= 40 and overall <= 60 and stageOk, fmt("overall %d%%, worst stage %d%%", overall, worst))
	target("no draws: a double knock-out or a timeout goes to the side that dealt more damage", draws == 0, fmt("draws %d, timeouts %d of %d (tanky mirrors reach the 120 s limit)", draws, timeouts, n))
	-- (attack effects, 2026-11-01) reach on both sides: an evolved pet's abilities reach x1.3, a mirror stays fair. 128 seeds: most of
	-- these tanky mirrors end on a coin-flip timeout, and at 16 seeds one sigma is 12 points, past the 40-60 band by itself
	local evolved = series(function(seed)
		return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, SIM.Teams.L50), team(2, 2, SIM.Teams.L50) } }
	end, { [1] = "player", [2] = "player" }, max(128, opts.seeds))
	out(fmt("  %-4s %-11s power %6d  side1 %3d%%  draws %d  timeouts %2d  dur %5.1f s (max %5.1f)  maxHit %.2f", "L50", "Evolved II", powerOf(SIM.Teams.L50), evolved.winPct, evolved.draws, evolved.timeouts, evolved.avgDur, evolved.maxDur, evolved.maxPetHit))
	target("an evolved mirror duel (3 L50 Legendaries, Evo 2, both sides scripted) is fair: 40-60%, no draws", evolved.winPct >= 40 and evolved.winPct <= 60 and evolved.draws == 0, fmt("side1 %d%%, draws %d", evolved.winPct, evolved.draws))
	-- (feel-balance review) a duel ends by knock-out, not on the 120 s clock: the fairness rows cannot see it (a timeout goes
	-- to the damage leader), so its share and the average length are a target of their own (163a2f4: 0 timeouts, the
	-- longest stage 98.6 s, the evolved mirror 92.7 s)
	worstOut, worstDur = max(worstOut, pct(evolved.timeouts, evolved.n)), max(worstDur, evolved.avgDur)
	paceOk = worstOut <= DT_.Timeouts and worstDur <= DT_.AvgSeconds
	target(fmt("mirror duels end by knock-out: at most %d%% timeouts and an average under %d s at every stage and in the evolved mirror", DT_.Timeouts, DT_.AvgSeconds), paceOk, fmt("worst %d%% timeouts, longest average %.1f s", worstOut, worstDur))
	SIM.elementCounter(opts.seeds)
end)

-- The element counter (balance-5). The old check paired a Flame maple_fox with a Nature bamboo_panda: NEUTRAL on the
-- wheel (Water > Flame > Frost > Nature, Config.Elements) and at unequal power (71 vs 61), so it measured no element at
-- all. Now: a Water bubble_axolotl (it counters Flame) against a Flame maple_fox L10, the same neutral helpers on both
-- sides (Earth waffle_corgi + Celestial mallow_kitten L8: neutral to Water, Flame and each other). The Water fighter's
-- level is scanned twice, with the wheel and with it switched off (Strong / Weak multipliers 1), and each scan's 50 %
-- crossing gives a TeamPower; their ratio = what the counter is worth in power. Each point plays both seatings.
-- Measured on 9f381c4 (128 fights a point): the wheel crosses at L10 (power 46 vs 61), the switched-off wheel at
-- ~L17 (58): a counter is worth ~+28 % TeamPower, and at the switched-off even point (L17) the counter wins 100 %.
function SIM.elementCounter(seeds, quiet)
	local say = quiet and function() end or out
	local E = Config.Elements
	local strong0, weak0 = E.StrongMultiplier, E.WeakMultiplier
	local helpers = { pet("waffle_corgi", 8), pet("mallow_kitten", 8) }
	local function side(id, level)
		return { pet(id, level), helpers[1], helpers[2] }
	end
	local flame = side("maple_fox", 10)
	local flamePower = powerOf(flame)
	local function winPct(level)
		local water = side("bubble_axolotl", level)
		local a = series(function(seed)
			return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, water), team(2, 2, flame) } }
		end, { [1] = "player", [2] = "player" }, seeds)
		local b = series(function(seed)
			return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, flame), team(2, 2, water) } }
		end, { [1] = "player", [2] = "player" }, seeds)
		return 100 * (a.wins[1] + b.wins[2]) / max(1, a.n + b.n), powerOf(water)
	end
	-- the first level whose win share reaches 50 %, and the TeamPower there (interpolated from the level below)
	local function crossing(fromLevel, toLevel, row)
		local lastPct, lastPower = nil, nil
		for level = fromLevel, toLevel do
			local p, power = winPct(level)
			row[#row + 1] = fmt("L%d %d%%", level, floor(p + 0.5))
			if p >= 50 then
				if lastPct and p > lastPct then
					return level, lastPower + (power - lastPower) * (50 - lastPct) / (p - lastPct)
				end
				return level, power
			end
			lastPct, lastPower = p, power
		end
		return nil, nil
	end
	local ok, res = pcall(function()
		local r = {}
		E.StrongMultiplier, E.WeakMultiplier = 1, 1
		local flatRow = {}
		r.flatLevel, r.flatPower = crossing(12, 30, flatRow)
		E.StrongMultiplier, E.WeakMultiplier = strong0, weak0
		local realRow = {}
		r.realLevel, r.realPower = crossing(4, 20, realRow)
		r.atEven = r.flatLevel and winPct(r.flatLevel) or 0
		r.flatRow, r.realRow = flatRow, realRow
		return r
	end)
	E.StrongMultiplier, E.WeakMultiplier = strong0, weak0
	if not ok then
		error(res, 0)
	end
	local worth = (res.flatPower and res.realPower) and res.flatPower / res.realPower or 0
	say(fmt("  Water bubble_axolotl vs Flame maple_fox L10 (power %d), helpers waffle_corgi + mallow_kitten L8, %d seeds a seating", flamePower, seeds))
	say(fmt("  wheel switched off: %s  -> even at %s (power %.1f)", table.concat(res.flatRow, ", "), res.flatLevel and ("L" .. res.flatLevel) or "none", res.flatPower or 0))
	say(fmt("  with the wheel:     %s  -> even at %s (power %.1f)", table.concat(res.realRow, ", "), res.realLevel and ("L" .. res.realLevel) or "none", res.realPower or 0))
	say(fmt("  the counter is worth x%.2f TeamPower; at the switched-off even point (L%s) the counter wins %.0f%%", worth, tostring(res.flatLevel), res.atEven))
	if not quiet then
		target("the element counter decides an even fight: at the level that splits ~50% with the wheel off, Water beats Flame in >= 90%", res.atEven >= 90, fmt("%.0f%%", res.atEven))
		target("the element counter is worth about a quarter to a third more TeamPower, not everything (x1.15-1.45)", worth >= 1.15 and worth <= 1.45, fmt("x%.2f", worth))
	end
	res.worth = worth
	return res
end

-- `players` dodging teams of one stage's pets (default M5 = SIM.Stages[5]) against one boss: the series aggregate
function SIM.midGroup(boss, players, seeds, pets)
	pets = pets or SIM.Stages[5].Pets
	local policies = {}
	for i = 1, players do
		policies[100 + i] = "player"
	end
	return series(function(seed)
		local teams = {}
		for i = 1, players do
			teams[i] = team(100 + i, 1, pets)
		end
		return { Mode = "Raid", Boss = boss, Seed = seed, Teams = teams }
	end, policies, seeds)
end

-- `players` default-trainer teams of a fight tier's reference team (or `pets`) against one boss at that tier: the series aggregate
function SIM.raidCell(boss, tierId, players, seeds, pets)
	pets = pets or SIM.RaidTeams[tierId]
	local policies = {}
	for i = 1, players do
		policies[100 + i] = "player"
	end
	return series(function(seed)
		local teams = {}
		for i = 1, players do
			teams[i] = team(100 + i, 1, pets)
		end
		return { Mode = "Raid", Boss = boss, RaidTier = tierId, Seed = seed, Teams = teams }
	end, policies, seeds)
end

-- 5. raids
-- the lethal attack, one boss x tier: `casts` lethal telegraphs land on a fighter nothing else can hurt -> times covered, KOs
local function lethalRun(boss, tierId, seed, casts, playerOpts)
	local b = BS.new({ Mode = "Raid", Boss = boss, RaidTier = tierId, Seed = seed, TimeLimit = 900, Specials = false, Teams = { team(1, 1, SIM.RaidTeams[tierId]) } })
	local player = Player.new(b, 1, seed * 31 + 1, playerOpts)
	local landed, kos, seen = 0, 0, 0
	local mine = {}
	for _, u in ipairs(b.teamByOwner[1].units) do
		mine[u.id] = true
	end
	for _ = 1, 8000 do
		b.boss.hp = 0.29 * b.boss.maxHp
		local f = b.teamByOwner[1].fighter
		if f and f.alive then
			f.maxHp, f.hp = 1e7, 1e7
		end
		local events = b:Step(DT)
		for _, ev in ipairs(events) do
			if ev.type == "Telegraph" and ev.lethal then
				seen = seen + 1
			elseif ev.type == "Hit" and ev.lethal then
				landed = landed + 1
			elseif ev.type == "KO" and mine[ev.unit] then
				kos = kos + 1
			end
		end
		player:step(events, b:Snapshot())
		if b:IsFinished() or seen > casts or kos > 0 then
			break
		end
	end
	return seen, landed, kos
end

-- the lethal falling due on the step after a Freeze landed on a fighter who stands still: the seconds between its thaw and the hit
local function frozenWarning(boss, tierId, seed)
	local b = BS.new({ Mode = "Raid", Boss = boss, RaidTier = tierId, Seed = seed, TimeLimit = 900, Specials = false, Teams = { team(1, 1, SIM.RaidTeams[tierId]) } })
	local frozen = false
	for _ = 1, 4000 do
		b.boss.hp = 0.29 * b.boss.maxHp
		local f = b.teamByOwner[1].fighter
		f.maxHp, f.hp = 1e7, 1e7
		local events = b:Step(DT)
		if not frozen then
			b.boss.lethal.nextAt = huge
			if f.stunUntil > b:Time() then
				frozen = true
				b.boss.lethal.nextAt = b:Time()
			end
		end
		for _, ev in ipairs(events) do
			if ev.type == "Telegraph" and ev.lethal then
				return ev.at - max(f.stunUntil, b:Time())
			end
		end
	end
	return nil
end

section("raids", function(opts)
	local T = SIM.Targets.Raid
	-- (feel-balance review 2026-11-11) full: 48 seeds a solo and a 3-team cell (was 12: one seed was 8 points, a 45% cell read
	-- 58% on its 12-seed draw and a 5% solo cell read 17% on 2 wins; at about 5% a 16-cell board had ~85% odds of one such
	-- false miss). About +2 minutes a full run. Quick keeps 4 / 12
	local seeds = opts.quick and 4 or 48
	local seeds8 = opts.quick and 2 or 6
	local soloSeeds = opts.quick and 12 or 48 -- (quick: at 4 seeds one win reads 25%, a cell could not be about 5% and under the 15% ceiling)
	header(fmt("Raids per boss and tier (default trainer, a team near the top of the tier): %d seeds a cell, %d solo, %d for 8 teams", seeds, soloSeeds, seeds8))
	local soloOk, threeOk, eightOk, groupDurOk, wonDurOk = true, true, true, true, true
	local worstSolo, worstThreeLo, worstThreeHi, worstEight, longest, shortest = 0, 100, 0, 100, 0, huge
	local longestWon, shortestWon, longestFight, timeouts = 0, huge, 0, 0
	local soloSum, soloCells = 0, 0
	for _, boss in ipairs(BC.BossOrder) do
		for _, tierId in ipairs(BC.RaidTierOrder) do
			local solo = SIM.raidCell(boss, tierId, 1, soloSeeds)
			local three = SIM.raidCell(boss, tierId, 3, seeds)
			local eight = SIM.raidCell(boss, tierId, 8, seeds8)
			local bottom = SIM.raidCell(boss, tierId, 1, max(2, floor(seeds / 2)), SIM.RaidBottom[tierId])
			out(fmt("  %-13s %-7s solo %3d%% %3.0f s | 3p %3d%% won %3.0f s all %3.0f s %d/%d out | 8p %3d%% won %3.0f s all %3.0f s %d/%d out | bottom solo %3d%%", boss, tierId, solo.winPct, solo.avgDur, three.winPct, three.avgWonDur, three.avgDur, three.timeouts, three.n, eight.winPct, eight.avgWonDur, eight.avgDur, eight.timeouts, eight.n, bottom.winPct))
			soloOk = soloOk and solo.winPct <= T.Solo
			soloSum, soloCells = soloSum + solo.winPct, soloCells + 1
			threeOk = threeOk and inBand(three.winPct, T.Three)
			eightOk = eightOk and eight.winPct >= T.Eight
			worstSolo = max(worstSolo, solo.winPct)
			worstThreeLo, worstThreeHi = min(worstThreeLo, three.winPct), max(worstThreeHi, three.winPct)
			worstEight = min(worstEight, eight.winPct)
			for _, cell in ipairs({ three, eight }) do
				groupDurOk = groupDurOk and inBand(cell.avgDur, T.Group)
				longest, shortest = max(longest, cell.avgDur), min(shortest, cell.avgDur)
				longestFight, timeouts = max(longestFight, cell.maxDur), timeouts + cell.timeouts
				if cell.wins[1] > 0 then
					wonDurOk = wonDurOk and inBand(cell.avgWonDur, T.Group)
					longestWon, shortestWon = max(longestWon, cell.avgWonDur), min(shortestWon, cell.avgWonDur)
				end
			end
		end
	end
	target("solo: a team near the top of its tier wins at most 15% in every boss x tier cell (about 5%)", soloOk, fmt("worst %d%%, average %.1f%%", worstSolo, soloSum / max(1, soloCells)))
	-- (feel-balance review) the floor: "solo barely possible" (the owner's) is not "solo impossible"; the ceiling above cannot
	-- see a board that falls to 0% (the 2026-11-11 refit read 0.5% here before SoloHit was refitted)
	local soloAvg = soloSum / max(1, soloCells)
	target(fmt("solo stays barely possible: the cells average %d-%d%%", T.SoloAverage[1], T.SoloAverage[2]), inBand(soloAvg, T.SoloAverage), fmt("average %.1f%%", soloAvg))
	target("3 teams: 25-55% in every cell", threeOk, fmt("%d%%-%d%%", worstThreeLo, worstThreeHi))
	target("8 teams: at least 70% in every cell", eightOk, fmt("worst %d%%", worstEight))
	target("group fights (3 and 8 teams, won and lost) average 100-240 s in every cell, Lava Golem included", groupDurOk, fmt("%.0f-%.0f s", shortest, longest))
	target("the won group fights alone average 100-240 s in every cell", wonDurOk, fmt("%.0f-%.0f s", shortestWon, longestWon))
	target("no group fight runs out the time limit (a loss is a wipe, not a wait)", timeouts == 0, fmt("%d timeouts, the longest fight %.0f s", timeouts, longestFight))

	header("Raids: a dare is harder (SIM.RaidTeams.Mid solo against a High boss)")
	local dareWins, dareN = 0, 0
	for _, boss in ipairs(BC.BossOrder) do
		local agg = SIM.raidCell(boss, "High", 1, seeds, SIM.RaidTeams.Mid)
		out(fmt("  %-13s Mid team, High boss: win %3d%% in %3.0f s", boss, agg.winPct, agg.avgDur))
		dareWins, dareN = dareWins + agg.wins[1], dareN + agg.n
	end
	target("a dare is harder: SIM.RaidTeams.Mid loses >= 95% solo against a High boss", dareWins <= dareN * 0.05, fmt("%d of %d won", dareWins, dareN))

	header("Raids: joining late and leaving (boss HP shares)")
	local b = BS.new({ Mode = "Raid", Boss = "frost_wyrm", RaidTier = "High", Seed = 2, Teams = { team(1, 1, SIM.RaidTeams.High, { Auto = true }) } })
	local hp0 = b:BossStatus().MaxHp
	for _ = 1, 50 do
		b:Step(DT)
	end
	b:AddTeam(team(2, 1, SIM.RaidTeams.High, { Auto = true }))
	local hp1 = b:BossStatus().MaxHp
	for _ = 1, 50 do
		b:Step(DT)
	end
	b:RemoveTeam(2)
	local hp2 = b:BossStatus().MaxHp
	out(fmt("  boss max HP: 1 player %d -> a second joins %d -> leaves %d", hp0, hp1, hp2))
	target("boss HP grows when a player joins and shrinks back when they leave", hp1 > hp0 * 1.8 and abs(hp2 - hp0) <= hp0 * 0.05)

	header("Raids: joiners who bring nothing (idle alts with level-1 Commons) do not inflate the boss for the real player")
	local withAlts = { team(400, 1, SIM.RaidTeams.High) }
	for i = 1, 7 do
		withAlts[#withAlts + 1] = team(400 + i, 1, SIM.Stages[1].Pets, { Auto = true })
	end
	local soloB = BS.new({ Mode = "Raid", Boss = "storm_titan", RaidTier = "High", Seed = 5, Teams = { team(400, 1, SIM.RaidTeams.High) } })
	local crowded = BS.new({ Mode = "Raid", Boss = "storm_titan", RaidTier = "High", Seed = 5, Teams = withAlts })
	local soloHp, crowdedHp = soloB:BossStatus().MaxHp, crowded:BossStatus().MaxHp
	out(fmt("  Storm Titan HP for one High team %d, with 7 idle alt teams %d (x%.2f); weighted head count %.2f", soloHp, crowdedHp, crowdedHp / soloHp, crowded.playerTeamCount or 0))
	target("seven alt teams with level-1 Commons add less than 15% to the boss's HP", crowdedHp <= soloHp * 1.15, fmt("x%.2f", crowdedHp / soloHp))

	header("Raids: the lethal attack (a fighter nothing else can hurt; the boss held under 30%)")
	local dodgedOk, standOk, castsSeen = true, true, 0
	for _, boss in ipairs(BC.BossOrder) do
		local dodgeSeen, dodgeLanded, dodgeKos = 0, 0, 0
		for seed = 1, opts.quick and 2 or 4 do
			local seen, landed, kos = lethalRun(boss, "Mid", seed, 6, { dodge = 1, element = false, specials = false, buffs = false, swap = false })
			dodgeSeen, dodgeLanded, dodgeKos = dodgeSeen + seen, dodgeLanded + landed, dodgeKos + kos
		end
		local standSeen, _, standKos = lethalRun(boss, "Mid", 1, 1, { dodge = 0, mistime = 0, element = false, specials = false, buffs = false, swap = false })
		out(fmt("  %-13s dodge 1: %d casts, %d landed, %d KOs | stands still: %d casts, %d KOs", boss, dodgeSeen, dodgeLanded, dodgeKos, standSeen, standKos))
		castsSeen = castsSeen + dodgeSeen
		dodgedOk = dodgedOk and dodgeSeen > 0 and dodgeLanded == 0 and dodgeKos == 0
		standOk = standOk and standKos > 0
	end
	target("the lethal: a dodging fighter (dodge 1) is never knocked out by it; a standing one (dodge 0, mistime 0) always is", dodgedOk and standOk, fmt("%d casts dodged", castsSeen))

	header("Raids: the lethal right after a Freeze (the warning a frozen fighter can act on)")
	local worstWarning, frozenCasts = huge, 0
	for _, boss in ipairs(BC.BossOrder) do
		local freezes = false
		for _, a in ipairs(BC.Bosses[boss].Attacks) do
			freezes = freezes or a.Freeze ~= nil
		end
		if freezes then
			for _, tierId in ipairs(BC.RaidTierOrder) do
				local least = huge
				for seed = 1, opts.quick and 1 or 3 do
					local warning = frozenWarning(boss, tierId, seed)
					if warning then
						least, frozenCasts = min(least, warning), frozenCasts + 1
					end
				end
				out(fmt("  %-13s %-7s at least %.1f s between the thaw and the hit", boss, tierId, least))
				worstWarning = min(worstWarning, least)
			end
		end
	end
	target("a fighter frozen by the attack before still has at least 2.5 s of the lethal's warning to act on", frozenCasts > 0 and worstWarning >= T.Warning - 0.06, fmt("%d casts, the least %.1f s", frozenCasts, worstWarning))
end)

-- 6. the Champion Ring
local function ringFight(pets, round, runSeed, battleSeed, playerOpts)
	return SIM.run({ Mode = "Ring", Seed = battleSeed, Round = round, Teams = { team(77, 1, pets), BC.ChampionTeam(round, runSeed) } }, { [77] = "player" }, playerOpts)
end

-- XP like DataService.GrantXp (the level-up loop) + the player who evolves a pet as soon as it can (stage 1 at level 20,
-- stage 2 at level 50 when PetCatalog.EvolveTwice names its rarity). XP_MULT [store]: the xpmult=N option (the x2 Pet XP
-- pass / potion), set by SIM.main before the sections run; every Ring and Dungeon XP gain passes through here.
local XP_MULT = 1
local function addXp(p, gain)
	p.Xp = (p.Xp or 0) + gain * XP_MULT
	while p.Level < PC.MaxPetLevel() and p.Xp >= TC.XpToNext(p.Level) do
		p.Xp = p.Xp - TC.XpToNext(p.Level)
		p.Level = p.Level + 1
	end
	local def = PC.Get(p.Key)
	local stage = p.Evo or 0
	if p.Level >= PC.EvolutionLevels[1] then
		stage = max(stage, 1)
	end
	if p.Level >= PC.EvolutionLevels[2] and def and PC.EvolveTwice[def.Rarity] then
		stage = max(stage, 2)
	end
	p.Evo = stage > 0 and stage or p.Evo
end

local function clonePets(pets)
	local list = {}
	for i, p in ipairs(pets) do
		local c = {}
		for k, v in pairs(p) do
			c[k] = v
		end
		list[i] = c
	end
	return list
end

-- one run with the NO-HEAL rule (BattleService RingRun): every pet keeps the HP share it ended the round with
-- (Result().Units -> HpFraction), a fainted pet sits out; the run ends on a lost round or when nobody is left.
-- opts = { Xp = bool, Player = playerOpts, Start = round }: Xp pays Ring.XpBase + XpPerRound x the round per fielded pet
-- after a won round and BattleCatalog.LossXp on the losing round (the pets passed in are mutated: Level / Xp / Evo, so a
-- progression loop can chain runs). -> record (the last round won), durations (the won fights), total seconds, the last
-- fight's duration (the loss; nil when the run ended on a win with nobody left or at maxRound), levels (the pets' levels)
local function ringRun(pets, runSeed, maxRound, opts)
	opts = opts or {}
	local lost = nil
	local r, total = opts.Start or 1, 0
	local durations = {}
	local intermission = BC.Ring.Intermission or 3
	local share = {} -- key -> the HP share after the last won round (0 = fainted)
	local function pay(fielded, gain)
		if opts.Xp and gain > 0 then
			for _, p in ipairs(fielded) do
				addXp(p, gain)
			end
		end
	end
	while r <= (maxRound or 150) do
		local live, fielded = {}, {}
		for _, p in ipairs(pets) do
			local f = share[p.Key]
			if f == nil or f > 0 then
				local e = copyEntry(p)
				e.HpFraction = (f and f < 1) and f or nil
				live[#live + 1] = e
				fielded[#fielded + 1] = p
			end
		end
		if #live == 0 then
			break
		end
		local res = ringFight(live, r, runSeed, runSeed * 13 + r, opts.Player)
		local d = res and res.Duration or 0
		local winXp = BC.Ring.XpBase + BC.Ring.XpPerRound * r
		total = total + d
		if not res or res.WinnerSide ~= 1 then
			lost = d
			if res then
				local left = type(res.Hp) == "table" and tonumber(res.Hp[2]) or 1
				pay(fielded, BC.LossXp(winXp, d, max(0, min(1, 1 - left))))
			end
			break
		end
		for _, row in ipairs(res.Units and res.Units[77] or {}) do
			share[row.Key] = (row.Alive and row.MaxHp > 0) and row.Hp / row.MaxHp or 0
		end
		pay(fielded, winXp)
		durations[#durations + 1] = d
		total = total + intermission
		r = r + 1
	end
	local levels = {}
	for i, p in ipairs(pets) do
		levels[i] = p.Level
	end
	return r - 1, durations, total, lost, levels
end
SIM.ringRun = ringRun

-- `seeds` runs of a copy of `pets` with run XP: { med, lo, hi, reach5 (% with record >= 4), win1 (% with record >= 1), sec }
local function ringSummary(pets, playerOpts, seeds)
	local records = {}
	local reach5, win1, seconds = 0, 0, 0
	for seed = 1, seeds do
		local rec, _, total = ringRun(clonePets(pets), 1000 + seed, nil, { Xp = true, Player = playerOpts })
		records[#records + 1] = rec
		seconds = seconds + total
		if rec >= 4 then
			reach5 = reach5 + 1
		end
		if rec >= 1 then
			win1 = win1 + 1
		end
	end
	local med = median(records)
	table.sort(records)
	return { med = med, lo = records[1], hi = records[#records], reach5 = 100 * reach5 / seeds, win1 = 100 * win1 / seeds, sec = seconds / seeds }
end
SIM.ringSummary = ringSummary

-- a fresh-HP fight series of `pets` against the champions of `round` (seed = the run seed): wins of n
local function ringSeries(pets, round, n)
	local wins = 0
	for seed = 1, n do
		local res = ringFight(pets, round, seed, seed * 17 + round)
		if res and res.WinnerSide == 1 then
			wins = wins + 1
		end
	end
	return wins
end

local function lowestLevel(pets)
	local lo = huge
	for _, p in ipairs(pets) do
		lo = min(lo, p.Level or 1)
	end
	return lo
end

local function bandText(band)
	return band[1] == band[2] and tostring(band[1]) or (band[1] .. "-" .. band[2])
end

section("ring", function(opts)
	local T = SIM.Targets.Ring
	local fewSeeds, seeds = opts.quick and 16 or 64, opts.quick and 8 or 24
	header(fmt("Champion Ring: rounds won per team (run XP + loss XP, NO HEAL between rounds, fainted pets sit out; S1 / One %d seeds, the others %d)", fewSeeds, seeds))
	local function row(id, name, n)
		local d = ringSummary(SIM.Teams[id], nil, n)
		local i = ringSummary(SIM.Teams[id], SIM.Idle, n)
		out(fmt("  %-24s power %6d | Default med %3d (%d-%d) reach 5 %3.0f%% win 1 %3.0f%% run %3.0f s | Idle med %3d (%d-%d)", name, powerOf(SIM.Teams[id]), d.med, d.lo, d.hi, d.reach5, d.win1, d.sec, i.med, i.lo, i.hi))
		return { d = d, i = i }
	end
	local S1 = row("S1", "3 L1 Commons", fewSeeds)
	local One = row("One", "1 L1 Common", fewSeeds)
	local Leg = row("Leg", "3 L1 Legendaries", seeds)
	local Owner = row("Owner", "the owner's L10/11/11", seeds)
	local L50 = row("L50", "3 L50 Legendaries evo 2", seeds)
	local Max = row("Max", "3 L100 maxed", seeds)
	local function detail(x)
		return fmt("Default %d, Idle %d", x.d.med, x.i.med)
	end
	target("3 L1 Commons: Default median 2-4, Idle 1-2 (the owner's wall)", inBand(S1.d.med, T.S1.Default) and inBand(S1.i.med, T.S1.Idle), detail(S1))
	target("3 L1 Commons reach round 5 in <= 10% of seeds and win round 1 in >= 95%", S1.d.reach5 <= T.S1.Reach5 and S1.d.win1 >= T.S1.Win1, fmt("reach 5 %.0f%%, win 1 %.0f%%", S1.d.reach5, S1.d.win1))
	target("1 L1 Common: Default 1-2, Idle 1", inBand(One.d.med, T.One.Default) and inBand(One.i.med, T.One.Idle), detail(One))
	target(fmt("3 L1 Legendaries: Default %s, Idle %s", bandText(T.Leg.Default), bandText(T.Leg.Idle)), inBand(Leg.d.med, T.Leg.Default) and inBand(Leg.i.med, T.Leg.Idle), detail(Leg))
	target(fmt("the owner's L10/11/11 Secrets: Default %s, Idle %s", bandText(T.Owner.Default), bandText(T.Owner.Idle)), inBand(Owner.d.med, T.Owner.Default) and inBand(Owner.i.med, T.Owner.Idle), detail(Owner))
	target(fmt("3 L50 Legendaries evo 2: Default %s, Idle %s", bandText(T.L50.Default), bandText(T.L50.Idle)), inBand(L50.d.med, T.L50.Default) and inBand(L50.i.med, T.L50.Idle), detail(L50))
	target(fmt("3 L100 maxed: Default %s", bandText(T.Max.Default)), inBand(Max.d.med, T.Max.Default), fmt("Default %d", Max.d.med))
	target("the record never falls with the team (S1 <= Leg <= Owner <= L50 <= Max, Default)", S1.d.med <= Leg.d.med and Leg.d.med <= Owner.d.med and Owner.d.med <= L50.d.med and L50.d.med <= Max.d.med)

	header("Champion Ring: round 1 for every single level-1 rollable Common / Uncommon (a first win always exists)")
	local worst1, worstId = 100, "-"
	local list = starters()
	for _, id in ipairs(list) do
		local p = pct(ringSeries({ pet(id, 1) }, 1, fewSeeds), fewSeeds)
		if p < worst1 then
			worst1, worstId = p, id
		end
	end
	target("round 1 is an easy Common: every single L1 rollable Common / Uncommon wins it >= 95% (a first win always exists)", worst1 >= 95, fmt("worst %s %d%%, %d pets", worstId, worst1, #list))

	header("Champion Ring: the record per progression stage (no XP: the team as it stands)")
	local stages = {}
	for _, st in ipairs(SIM.Stages) do
		stages[#stages + 1] = st
	end
	stages[#stages + 1] = { Id = "Max", Name = "L100 maxed", Pets = SIM.Maxed }
	local fightOk, stageMono, lastMedian = true, true, -1
	local stageSeeds = opts.quick and 6 or 12
	for _, st in ipairs(stages) do
		local records, durs, totals, near = {}, {}, {}, {}
		for seed = 1, stageSeeds do
			local rec, d, total, lost = ringRun(st.Pets, 1000 + seed)
			records[#records + 1] = rec
			for _, x in ipairs(d) do
				durs[#durs + 1] = x
			end
			-- the climb's real fights: the last 10 of the run (the loss included). A player starts a new run at the last
			-- boss round they beat (the checkpoint), so the early rounds a strong team clears in 0.5 s are a one-time warm-up.
			local last = {}
			for _, x in ipairs(d) do
				last[#last + 1] = x
			end
			if lost then
				last[#last + 1] = lost
			end
			for i = max(1, #last - 9), #last do
				near[#near + 1] = last[i]
			end
			totals[#totals + 1] = total
		end
		local med = median(records)
		local nearFight = mean(near)
		table.sort(records)
		out(fmt("  %-4s %-11s power %6d  record median %3d (min %d, max %d)  avg fight %4.1f s (last 10: %4.1f s)  run %4.1f min", st.Id, st.Name, powerOf(st.Pets), med, records[1], records[#records], mean(durs), nearFight, mean(totals) / 60))
		if nearFight < 4 or nearFight > 40 then
			fightOk = false
		end
		if med < lastMedian then
			stageMono = false
		end
		lastMedian = max(lastMedian, med)
	end
	target("the record never falls with the stage", stageMono)
	target("the last 10 fights of a run (from the checkpoint on) last 4-40 s on average at every stage", fightOk)

	header("Champion Ring: the ladder (player formula: no Boss / Handicap / Boost; shown level and power never drop)")
	local levelMono, powerMono, plain, levels, sizes, full = true, true, true, true, true, true
	local monoBad = nil
	for seed = 1, 40 do
		local lastPower, lastLevel = 0, 0
		for r = 1, 120 do
			local spec = BC.ChampionTeam(r, seed)
			if r > 1 and spec.Power < lastPower then
				powerMono = false
				monoBad = monoBad or fmt("seed %d round %d: power %d -> %d", seed, r, lastPower, spec.Power)
			end
			if r > 1 and spec.Champion.Level < lastLevel then
				levelMono = false
				monoBad = monoBad or fmt("seed %d round %d: level %d -> %d", seed, r, lastLevel, spec.Champion.Level)
			end
			lastPower, lastLevel = spec.Power, spec.Champion.Level
			if #spec.Pets < 1 or #spec.Pets > 3 then
				sizes = false
			end
			for _, e in ipairs(spec.Pets) do
				if e.Boss or e.Handicap or e.Boost then
					plain = false
				end
				if e.Level < 1 or e.Level > PC.MaxPetLevel() then
					levels = false
				end
			end
		end
		if #BC.ChampionTeam(100, seed).Pets ~= 3 then
			full = false
		end
	end
	target("shown level and shown power never drop from one round to the next (rounds 1-120, 40 seeds)", levelMono and powerMono, monoBad)
	target("no champion pet carries Boss / Handicap / Boost (the player formula)", plain)
	target("every champion level is 1..100, every team 1..3 pets, round 100 fields three", levels and sizes and full)
	-- a team beats champions 10+ levels below it: the last round whose curve level is at least 10 under the team's lowest pet
	for _, idx in ipairs({ 7, 9, 10 }) do
		local st = SIM.Stages[idx]
		local lo = lowestLevel(st.Pets)
		local round = 1
		while round < 120 and BC.ChampionLevel(round + 1) <= lo - 10 do
			round = round + 1
		end
		local spec = BC.ChampionTeam(round, 1)
		local n = 24
		local wins = ringSeries(st.Pets, round, n)
		target(fmt("%s (lowest L%d) beats round %d's champions (L%d, curve L%d) in >= 90%% of %d fresh-HP fights", st.Id, lo, round, spec.Pets[1].Level, BC.ChampionLevel(round), n), pct(wins, n) >= 90, fmt("%d of %d", wins, n))
	end
	local topWins = 0
	local nTop = 24
	for seed = 1, nTop do
		local res = SIM.run({ Mode = "Ring", Seed = seed * 17 + 100, Round = 100, Teams = { team(77, 1, SIM.Maxed), BC.ChampionTeam(100, seed) } }, { [77] = "player" })
		if res and res.WinnerSide == 2 then
			topWins = topWins + 1
		end
	end
	target(fmt("round 100's champions (three L100 Rainbow) beat the maxed team in >= 60%% of %d fresh-HP fights", nTop), pct(topWins, nTop) >= 60, fmt("%d of %d", topWins, nTop))
	-- (info) a veteran's view: records are kept, so a boss start stays unlocked under the harder champions
	local vets = {}
	for _, start in ipairs({ 10, 20 }) do
		local won = {}
		for seed = 1, seeds do
			local rec = ringRun(clonePets(SIM.Teams.Owner), 1000 + seed, nil, { Xp = true, Start = start })
			won[#won + 1] = rec - start + 1
		end
		vets[#vets + 1] = fmt("from round %d: %d rounds won", start, median(won))
	end
	out("  (info) the owner's team from an unlocked boss start: " .. table.concat(vets, ", "))
	out(fmt("  %5s %5s %-7s %5s %-40s %8s", "round", "level", "tier", "count", "species", "power"))
	for _, r in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 25, 30, 36, 40, 50, 52, 56, 60, 66, 70, 80, 100, 120 }) do
		local spec = BC.ChampionTeam(r, 1)
		local names = {}
		for _, e in ipairs(spec.Pets) do
			names[#names + 1] = fmt("%s L%d e%d", e.PetId, e.Level, e.Evo or 0)
		end
		out(fmt("  %5d %5d %-7s %5d %-40s %8d", r, BC.ChampionLevel(r), BC.ChampionTier(r), #spec.Pets, table.concat(names, ", "), spec.Power))
	end
end)

-- 7. the Dungeon
-- roomPct[1..4]: the % of `seeds` that cleared that room of floor f with a copy of `pets`, like DungeonService: a fresh
-- full-HP battle per room, the team re-read per room, the room's XP paid on the clear (levels rise inside a floor)
local function floorSummary(pets, f, playerOpts, seeds)
	local D = BC.Dungeon
	local roomPct = { 0, 0, 0, 0 }
	for seed = 1, seeds do
		local list = clonePets(pets)
		for r = 1, 4 do
			if not SIM.dungeonRoom(f, r, { team(301, 1, list) }, { [301] = "player" }, seed, playerOpts) then
				break
			end
			roomPct[r] = roomPct[r] + 100 / seeds
			local waves = (r == 4) and 2 or ((f == 1) and D.Floor1Waves[r] or D.Waves[r])
			local gain = BC.DungeonRewards(f, r, waves, 0, false).Xp
			for _, p in ipairs(list) do
				addXp(p, gain)
			end
		end
	end
	return roomPct
end
SIM.floorSummary = floorSummary

-- the highest floor cleared in >= 50% of the seeds (climbing from floor 1, stopping at the first floor it fails)
local function ladder(pets, playerOpts, seeds)
	local best = 0
	for f = 1, BC.Dungeon.Floors do
		if floorSummary(pets, f, playerOpts, seeds)[4] >= 50 then
			best = f
		else
			break
		end
	end
	return best
end
SIM.ladder = ladder

section("dungeon", function(opts)
	local D = BC.Dungeon
	local T = SIM.Targets.Dungeon
	local fewSeeds, seeds = opts.quick and 16 or 64, opts.quick and 8 or 24
	header(fmt("Dungeon: floor 1 (target %.1f per player, waves %d / %d / %d) with room XP (%d seeds)", D.Floor1Power, D.Floor1Waves[1], D.Floor1Waves[2], D.Floor1Waves[3], fewSeeds))
	local function rooms(pc)
		return fmt("%3.0f %3.0f %3.0f %3.0f", pc[1], pc[2], pc[3], pc[4])
	end
	local s1 = floorSummary(SIM.Teams.S1, 1, nil, fewSeeds)
	local one = floorSummary(SIM.Teams.One, 1, nil, fewSeeds)
	local l7 = floorSummary(SIM.Teams.L7, 1, nil, fewSeeds)
	out("  3 L1 Commons Default rooms " .. rooms(s1) .. " | Idle " .. rooms(floorSummary(SIM.Teams.S1, 1, SIM.Idle, fewSeeds)))
	out("  1 L1 Common  Default rooms " .. rooms(one))
	out("  3 L7 Commons Default rooms " .. rooms(l7))
	target("3 L1 Commons: room 1 >= 90%, room 2 40-60%, floor 1 full clear < 15% (Default)", s1[1] >= T.S1.Room1 and inBand(s1[2], T.S1.Room2) and s1[4] < T.S1.Clear, fmt("%.0f / %.0f / clear %.0f", s1[1], s1[2], s1[4]))
	target("3 L6-7 Commons clear floor 1 >= 80%", l7[4] >= T.L7.Clear, fmt("%.0f%%", l7[4]))

	header(fmt("Dungeon: the eased room (floor 1 room 1 at EasedRoomMult %.2f, %d seeds per pet, the tutorial)", D.EasedRoomMult, fewSeeds))
	local worstEased, worstId = 100, "-"
	for _, id in ipairs(starters()) do
		local wins = 0
		for seed = 1, fewSeeds do
			if SIM.dungeonRoom(1, 1, { team(301, 1, { pet(id, 1) }) }, { [301] = "player" }, seed, nil, { Eased = true }) then
				wins = wins + 1
			end
		end
		local p = pct(wins, fewSeeds)
		if p < worstEased then
			worstEased, worstId = p, id
		end
	end
	target("the eased room: floor 1 room 1 with EasedRoomMult is won >= 95% by EVERY single L1 rollable Common / Uncommon (the tutorial)", worstEased >= 95, fmt("worst %s %d%%", worstId, worstEased))

	header(fmt("Dungeon: the team ladder (solo, %d seeds): the highest floor cleared in >= half of the seeds; FirstPower %.1f Growth %.2f RoomMult %.2f/%.2f/%.2f", seeds, D.FirstPower, D.Growth, D.RoomMult[1], D.RoomMult[2], D.RoomMult[3]))
	local best = {}
	local monotonic, lastFloor = true, 0
	for _, id in ipairs({ "S1", "L7", "Leg", "Owner", "L50", "Max" }) do
		best[id] = ladder(SIM.Teams[id], nil, seeds)
		out(fmt("  %-6s power %6d  clears to F%d", id, powerOf(SIM.Teams[id]), best[id]))
		if best[id] < lastFloor then
			monotonic = false
		end
		lastFloor = max(lastFloor, best[id])
	end
	target("best floor (>= 50% of seeds): Legendaries L1 1-3, the owner's Secrets 3-5, L50 Legendaries 6-8, maxed 12", inBand(best.Leg, T.Leg.Floor) and inBand(best.Owner, T.Owner.Floor) and inBand(best.L50, T.L50.Floor) and inBand(best.Max, T.Max.Floor), fmt("Leg F%d, Owner F%d, L50 F%d, Max F%d", best.Leg, best.Owner, best.L50, best.Max))
	target("the ladder never falls with the team", monotonic)
	-- (info) the progression stages
	local parts = {}
	for _, st in ipairs(SIM.Stages) do
		parts[#parts + 1] = fmt("%s F%d", st.Id, ladder(st.Pets, nil, max(4, floor(seeds / 2))))
	end
	out("  (info) the stages: " .. table.concat(parts, ", "))

	header("Dungeon: a party of 4 (copies of S3) gains about one floor over the solo S3")
	local partySeeds = opts.quick and 3 or 6
	local function floorsOf(party)
		local top = 0
		for f = 1, D.Floors do
			local clears = 0
			for seed = 1, partySeeds do
				if SIM.dungeonFloor(f, SIM.Stages[3].Pets, party, seed) == 4 then
					clears = clears + 1
				end
			end
			if clears * 2 >= partySeeds then
				top = f
			else
				break
			end
		end
		return top
	end
	local solo3, party4 = floorsOf(1), floorsOf(4)
	out(fmt("  S3 solo clears to F%d, a party of 4 x S3 to F%d", solo3, party4))
	target("a 4-party clears one or two floors more than the solo team", party4 - solo3 >= 1 and party4 - solo3 <= 2, fmt("+%d", party4 - solo3))
end)

-- 7b. progress: a new player's pace (spec 2026-10-31 s.4), real run XP + loss XP, levels kept between runs
section("progress", function(opts)
	local T = SIM.Targets.Progress
	local players = opts.quick and 12 or 24
	local RETURN_DELAY, WALK = 4, 10 -- BattleService's return delay + an assumed walk back to the portal
	local MAX_RUNS = 200
	header(fmt("Progress: %d new players, Default trainer, 3 L1 Commons, Ring runs only (run XP + loss XP, overhead %d s per run)", players, RETURN_DELAY + WALK))
	local f1cache = {}
	local function f1clear(list)
		local key = list[1].Level .. "/" .. list[2].Level .. "/" .. list[3].Level
		if f1cache[key] == nil then
			local pets = {}
			for i, p in ipairs(list) do
				pets[i] = pet(p.Key, p.Level, nil, { Evo = p.Evo })
			end
			f1cache[key] = floorSummary(pets, 1, nil, 12)[4]
		end
		return f1cache[key]
	end
	local goals = { { "Ring5", 4 }, { "Ring10", 9 } }
	local res = { Ring5 = { mins = {}, runs = {}, lv = {} }, Ring10 = { mins = {}, runs = {}, lv = {} }, F1 = { mins = {}, runs = {}, lv = {} } }
	local runSeconds, runCount = 0, 0
	local function note(name, minutes, run, level)
		local rr = res[name]
		rr.mins[#rr.mins + 1], rr.runs[#rr.runs + 1], rr.lv[#rr.lv + 1] = minutes, run, level
	end
	for player = 1, players do
		local list = clonePets(SIM.Teams.S1)
		local secs = 0
		local done = {}
		for run = 1, MAX_RUNS do
			local rec, _, total = ringRun(list, 5000 + player * 100 + run, nil, { Xp = true })
			secs = secs + total + RETURN_DELAY + WALK
			if run <= 5 then
				runSeconds, runCount = runSeconds + total + RETURN_DELAY + WALK, runCount + 1
			end
			for _, g in ipairs(goals) do
				if not done[g[1]] and rec >= g[2] then
					done[g[1]] = true
					note(g[1], secs / 60, run, list[1].Level)
				end
			end
			if not done.F1 and f1clear(list) >= 80 then
				done.F1 = true
				note("F1", secs / 60, run, list[1].Level)
			end
			if done.Ring10 and done.F1 then
				break
			end
		end
	end
	local function row(name)
		local rr = res[name]
		local m = #rr.mins > 0 and median(rr.mins) or huge
		out(fmt("  %-7s reached by %d of %d: median %.1f min, run %s, lead level %s", name, #rr.mins, players, m, tostring(median(rr.runs)), tostring(median(rr.lv))))
		return (#rr.mins * 2 >= players) and m or huge
	end
	local r5, f1, r10 = row("Ring5"), row("F1"), row("Ring10")
	out(fmt("  (info) seconds per run in the first five runs (fight + intermissions + overhead): %.0f s (spec s.7 wants the retry loop under 2 minutes)", runSeconds / max(1, runCount)))
	target("a new player reaches Ring 5 in 4-9 minutes (median)", inBand(r5, T.Ring5), fmt("%.1f min", r5))
	target("...clears floor 1 in 4-10 minutes", inBand(f1, T.F1), fmt("%.1f min", f1))
	target("...reaches Ring 10 in 20-45 minutes (target 30)", inBand(r10, T.Ring10), fmt("%.1f min", r10))
end)

-- 8. training + evolution
local function ranks(r)
	return { Speed = r, Physique = r, Ability = r, Defense = r }
end

local function trained(pets, rk, evo, level)
	local list = {}
	for i, p in ipairs(pets) do
		local e = copyEntry(p)
		e.Train = rk
		e.Evo = evo
		if level then
			e.Level = level
		end
		list[i] = e
	end
	return list
end

section("training", function(opts)
	header("Training + evolution: TeamPower of each stage with all four skills trained / evolved (LevelFactor x the evolution bonus)")
	out(fmt("  %-4s %-11s %6s | %-15s | %-15s | %-15s | %-15s", "", "", "power", "all ranks 5", "all ranks 10", "Evolved I", "Evolved II"))
	local r5lo, r5hi, r10lo, r10hi = huge, 0, huge, 0
	local e1lo, e1hi, e2lo, e2hi = huge, 0, huge, 0
	for _, st in ipairs(SIM.Stages) do
		local base = powerOf(st.Pets)
		local r5 = powerOf(trained(st.Pets, ranks(5)))
		local r10 = powerOf(trained(st.Pets, ranks(10)))
		local e1 = powerOf(trained(st.Pets, nil, 1))
		local e2 = powerOf(trained(st.Pets, nil, 2))
		out(fmt("  %-4s %-11s %6d | %6d (x%.2f) | %6d (x%.2f) | %6d (x%.2f) | %6d (x%.2f)", st.Id, st.Name, base, r5, r5 / base, r10, r10 / base, e1, e1 / base, e2, e2 / base))
		r5lo, r5hi = min(r5lo, r5 / base), max(r5hi, r5 / base)
		r10lo, r10hi = min(r10lo, r10 / base), max(r10hi, r10 / base)
		if st.Pets[1].Level >= 20 then
			e1lo, e1hi = min(e1lo, e1 / base), max(e1hi, e1 / base)
			if st.Pets[1].Level >= 50 then
				e2lo, e2hi = min(e2lo, e2 / base), max(e2hi, e2 / base)
			end
		end
	end
	target("all four skills at rank 5: x1.25-1.4 TeamPower at every stage", r5lo >= 1.25 and r5hi <= 1.4, fmt("x%.2f .. x%.2f", r5lo, r5hi))
	target("all four skills at rank 10: x1.6-1.85 TeamPower at every stage", r10lo >= 1.6 and r10hi <= 1.85, fmt("x%.2f .. x%.2f", r10lo, r10hi))
	target("Evolved I x1.3-1.5 (stages at level >= 20) and Evolved II x1.6-1.9 (level 50)", e1lo >= 1.3 and e1hi <= 1.5 and e2lo >= 1.6 and e2hi <= 1.9, fmt("I x%.2f .. x%.2f, II x%.2f .. x%.2f", e1lo, e1hi, e2lo, e2hi))

	header("Training: trained mirror duels (scripted players both sides): fair, no draws (timeouts go to the damage leader)")
	local wins1, n, draws = 0, 0, 0
	for _, idx in ipairs({ 3, 5, 7, 9 }) do
		local st = SIM.Stages[idx]
		for _, case in ipairs({ { "rank 5 + Evolved I", ranks(5), 1 }, { "rank 10 + Evolved II", ranks(10), 2 } }) do
			local pets = trained(st.Pets, case[2], case[3])
			local agg = series(function(seed)
				return { Mode = "Duel", Seed = seed, Teams = { team(1, 1, pets), team(2, 2, pets) } }
			end, { [1] = "player", [2] = "player" }, max(8, floor(opts.seeds / 2)))
			out(fmt("  %-4s %-22s side1 %3d%%  draws %d  timeouts %2d  dur %5.1f s  maxHit %.2f", st.Id, case[1], agg.winPct, agg.draws, agg.timeouts, agg.avgDur, agg.maxPetHit))
			wins1, n, draws = wins1 + agg.wins[1], n + agg.n, draws + agg.draws
		end
	end
	target("trained mirror duels are fair (40-60% over every case together) with no draws", pct(wins1, n) >= 40 and pct(wins1, n) <= 60 and draws == 0, fmt("side 1 %d%%, draws %d", pct(wins1, n), draws))
	header("Training: a trained + evolved team (S7, rank 10, Evolved II) vs every boss at its own tier, 8 dodging fighters")
	local seeds = max(1, floor(opts.seeds / 8))
	local pets7 = trained(SIM.Stages[7].Pets, ranks(10), 2)
	local won, combos, durOk, bossHit = 0, 0, true, 0
	local tier7 = BC.RaidTierOfTeam(pets7).Id
	for _, boss in ipairs(BC.BossOrder) do
		for _, players in ipairs({ 8 }) do
			local policies = {}
			for i = 1, players do
				policies[500 + i] = "player"
			end
			local agg = series(function(seed)
				local teams = {}
				for i = 1, players do
					teams[i] = team(500 + i, 1, pets7)
				end
				return { Mode = "Raid", Boss = boss, RaidTier = tier7, Seed = seed, Teams = teams }
			end, policies, seeds)
			out(fmt("  %-13s %dp: win %3d%% dur %5.1f s (dodges %4.1f, KOs %4.1f, maxBossHit %.2f)", boss, players, agg.winPct, agg.avgDur, agg.dodges / max(1, agg.n), agg.kos / max(1, agg.n), agg.maxBossHit))
			combos = combos + 1
			bossHit = max(bossHit, agg.maxBossHit)
			if agg.winPct >= 50 then
				won = won + 1
				if agg.avgDur < 100 or agg.avgDur > 240 then
					durOk = false
				end
			end
		end
	end
	target("eight trained teams still win their tier's raids (>= 90% of the combos) in 100-240 s", won >= combos * 0.9 and durOk, fmt("%d of %d won", won, combos))
	target("no boss hit takes more than 80% of a trained fighter", bossHit <= 0.8, fmt("max %.2f", bossHit))
end)

-- 9. forms: what each evolved form adds against a lone boss (spec 2026-11-01-evolved-forms: before and after, against a lone boss)
-- one pet alone against a Storm Titan (High), the boss's HP pinned at its max (no waves, no enrage), the Default trainer -> damage, seconds lived
local function loneBoss(entry, seed, playerOpts)
	local b = BS.new({ Mode = "Raid", Boss = "storm_titan", RaidTier = "High", Seed = seed, TimeLimit = 90, Teams = { team(601, 1, { entry }) } })
	local player = Player.new(b, 601, seed * 31 + 601, playerOpts)
	for _ = 1, floor(60 / DT) do
		if b:IsFinished() then
			break
		end
		b.boss.hp = b.boss.maxHp
		player:step(b:Step(DT), b:Snapshot())
	end
	return b.teams[1].damage, b:Time()
end

-- the same pet at `evo`, with or without its form: SimNoForm keeps its stats and reach and takes the form away
local function formEntry(def, evo, form, noSpecial)
	local d = {}
	for k, v in pairs(def) do
		d[k] = v
	end
	d.SimNoForm = (not form) or nil
	return pet(def.Key, 50, nil, { Def = d, Evo = evo, NoSpecial = noSpecial })
end

-- a row: FORM_SEEDS of each case -> the stage-0 damage, each stage's raw ratio (with the evolution's stats) and form ratio (the form alone, same stats)
local FORM_SEEDS = 192 -- (a fight's small changes scatter it: 8 or 96 seeds read a real +0.5% as x0.98 or x0.999)
local function formRow(def, noSpecial, playerOpts)
	local function total(evo, form)
		local sum, lived = 0, 0
		for seed = 1, FORM_SEEDS do
			local dmg, secs = loneBoss(formEntry(def, evo, form, noSpecial), seed, playerOpts)
			sum, lived = sum + dmg, lived + secs
		end
		return sum / FORM_SEEDS, lived / FORM_SEEDS
	end
	local d0, lived0 = total(0, true)
	local row = { d0 = d0, lived0 = lived0 }
	for stage = 1, 2 do
		local plain = total(stage, false)
		local with, lived = total(stage, true)
		row[stage] = { raw = with / max(1, d0), form = with / max(1, plain), lived = lived }
	end
	return row
end

section("forms", function()
	header("Forms: one pet alone against a Storm Titan (High) for 60 s, the boss's HP pinned, the Default trainer, " .. FORM_SEEDS .. " seeds; x = the form alone against the same pet at the same stage with no form; raw = with the evolution's stats, against stage 0")
	local function line(name, row)
		out(fmt("  %-16s stage0 %7d (%2.0f s) | stage1 x%.2f raw x%.2f (%2.0f s) | stage2 x%.2f raw x%.2f (%2.0f s)", name, row.d0, row.lived0, row[1].form, row[1].raw, row[1].lived, row[2].form, row[2].raw, row[2].lived))
	end
	local function band(rows, lo1, hi1, lo2, hi2)
		local worst1, top1, worst2, top2 = huge, 0, huge, 0
		for _, row in ipairs(rows) do
			worst1, top1 = min(worst1, row[1].form), max(top1, row[1].form)
			worst2, top2 = min(worst2, row[2].form), max(top2, row[2].form)
		end
		return worst1 >= lo1 and top1 <= hi1 and worst2 >= lo2 and top2 <= hi2, fmt("stage 1 x%.2f-%.2f, stage 2 x%.2f-%.2f", worst1, top1, worst2, top2)
	end
	-- a special kind on a Legendary, the trainer leaves the element attack alone (the element's forms would blur the row)
	local base = PC.Get("ember_phoenix")
	local function kindDef(kind)
		local def = {}
		for k, v in pairs(base) do
			def[k] = v
		end
		def.Id = "forms_" .. kind
		def.Key = "ember_phoenix"
		def.Special = { Id = "forms_" .. kind, Name = kind, Kind = kind, Power = 40, Color = base.Special.Color }
		return def
	end
	local attacks, supports = {}, {}
	for _, kind in ipairs({ "Pounce", "Blast", "Storm", "Beam", "Freeze" }) do
		local row = formRow(kindDef(kind), nil, { element = false })
		attacks[#attacks + 1] = row
		line(kind, row)
	end
	for _, kind in ipairs({ "Heal", "Shield", "Rally", "Haste" }) do
		local row = formRow(kindDef(kind), nil, { element = false })
		supports[#supports + 1] = row
		line(kind, row)
	end
	-- an element's Combat pet, made a Legendary so it reaches stage 2, with no special (a special's form would blur the row)
	local elements = {}
	for _, case in ipairs({ { "Water", "bubble_axolotl" }, { "Flame", "maple_fox" }, { "Frost", "aurora_fox" }, { "Nature", "bamboo_panda" }, { "Earth", "biscuit_bear" }, { "Storm", "storm_tabby" }, { "Celestial", "mallow_kitten" }, { "Shadow", "twilight_dragon" } }) do
		local def = {}
		for k, v in pairs(PC.Get(case[2])) do
			def[k] = v
		end
		def.Id = "forms_" .. case[1]
		def.Key = case[2]
		def.Rarity = "Legendary"
		local row = formRow(def, true, { specials = false })
		elements[#elements + 1] = row
		line(case[1] .. " " .. case[2], row)
	end
	local ok, detail = band(attacks, 1.0, 1.6, 1.05, 1.9)
	target("every offensive special form (Pounce, Blast, Storm, Beam, Freeze) adds x1.0-1.6 against a lone boss at stage 1 and x1.05-1.9 at stage 2 (the form alone, same stats)", ok, detail)
	ok, detail = band(supports, 1.0, 1.3, 1.0, 1.3)
	target("every support special form (Heal, Shield, Rally, Haste) stays within x1.0-1.3", ok, detail)
	ok, detail = band(elements, 1.0, 1.5, 1.05, 1.75)
	target("every element form adds x1.0-1.5 at stage 1 and x1.05-1.75 at stage 2 (the form alone, same stats)", ok, detail)
end)

-- 10. move: the B1 character patterns at the legal speed through a 200 ms old feed
section("move", function()
	header("Move: the character runs the B1 patterns at its legal run speed; the server fighter sees a 200 ms old position (cap = run x MoveSlack)")
	local F = BC.Fighter
	local allOk = true
	for _, c in ipairs({ { "mochi_slime", 1 }, { "sunbeam_bear", 20 }, { "stormfang", 50 } }) do
		local b = BS.new({ Mode = "Duel", Seed = 9, Teams = { team(1, 1, { pet(c[1], c[2]) }), team("npc", 2, { pet("honey_bunny", 1, nil, { Handicap = 0.3 }) }, { Npc = true, Specials = false }) }, Specials = false })
		-- the fighter auto-attacks (dungeon fixes 4): the dummy may neither fall nor hit, the battle must outlast the patterns;
		-- wave 6: it is untargetable (still arriving) so the pet FOLLOWs and the patterns measure the follow, not the engage rule
		for _, u in ipairs(b.units) do
			if u.side == 2 then
				u.maxHp, u.hp, u.hit = 1e9, 1e9, 0
				u.arriveUntil = huge
			end
		end
		local sp = b:SpeedOf(1)
		local tid = b:TeamOf(1).Fighter
		local rng = lcg(5)
		local cx, cz = b.units[tid].x, b.units[tid].z
		local tx, tz = cx, cz
		local history = {}
		local maxGap, maxGapLate, leashFor, leashes = 0, 0, 0, 0
		local h = b.zone.HalfX - 2
		-- 60 s of random targets
		for step = 1, 600 do
			if dist(cx, cz, tx, tz) < 2 then
				tx, tz = (rng() * 2 - 1) * h, (rng() * 2 - 1) * h
			end
			local d = dist(cx, cz, tx, tz)
			local s = min(d, sp.Run * DT)
			cx, cz = cx + (tx - cx) / d * s, cz + (tz - cz) / d * s
			history[#history + 1] = { cx, cz }
			local fed = history[max(1, #history - 2)]
			b:Command(1, "Move", fed[1], fed[2])
			b:Step(DT)
			local u = b.units[tid]
			local gap = dist(fed[1], fed[2], u.x, u.z)
			maxGap = max(maxGap, gap)
			if step > 10 then
				maxGapLate = max(maxGapLate, gap)
			end
			leashFor = (gap > F.Leash) and (leashFor + DT) or 0
			if leashFor >= F.LeashSeconds then
				leashes = leashes + 1
				leashFor = 0
			end
		end
		-- a 10 s circle of radius 14 at the run speed
		local w = sp.Run / 14
		local circleGap = 0
		for step = 1, 100 do
			local tt = step * DT
			cx, cz = 14 * cos(w * tt), 14 * sin(w * tt)
			history[#history + 1] = { cx, cz }
			local fed = history[max(1, #history - 2)]
			b:Command(1, "Move", fed[1], fed[2])
			b:Step(DT)
			local u = b.units[tid]
			if step > 20 then -- the circle starts away from the last random target: 2 s to join it
				circleGap = max(circleGap, dist(fed[1], fed[2], u.x, u.z))
			end
		end
		-- a straight run-off: the character leaves the zone at the obby run speed; the fighter stops at the edge
		local offLeashed = false
		local far = 0
		cx, cz = 0, 0
		for step = 1, 80 do
			cz = cz + 27 * DT
			b:Command(1, "Move", cx, cz)
			b:Step(DT)
			local u = b.units[tid]
			local gap = dist(cx, cz, u.x, u.z)
			far = (gap > F.Leash) and (far + DT) or 0
			if far >= F.LeashSeconds then
				offLeashed = true
			end
		end
		local ok = maxGapLate <= 0.5 and leashes == 0 and circleGap <= 0.5 and offLeashed
		allOk = allOk and ok
		out(fmt("  %-13s L%-2d walk %4.1f run %4.1f cap %4.1f: random targets max gap %.2f (after catch-up %.2f), leashes %d; circle gap %.2f; run-off leashed after 3 s: %s", c[1], c[2], sp.Walk, sp.Run, sp.Run * F.MoveSlack, maxGap, maxGapLate, leashes, circleGap, tostring(offLeashed)))
	end
	target("the server fighter keeps within 0.5 stud of the fed position after the catch-up, zero leashes; a run-off past the zone is leashed", allOk)
	-- wave 6: an engaged pet ignores the walking character (the random pattern next to a TARGETABLE dummy)
	do
		local b = BS.new({ Mode = "Duel", Seed = 9, Teams = { team(1, 1, { pet("sunbeam_bear", 20) }), team("npc", 2, { pet("honey_bunny", 1, nil, { Handicap = 0.3 }) }, { Npc = true, Specials = false }) }, Specials = false })
		for _, u in ipairs(b.units) do
			if u.side == 2 then
				u.maxHp, u.hp, u.hit, u.moveSpeed = 1e9, 1e9, 0, 0
				u.arriveUntil = nil
			end
		end
		local sp = b:SpeedOf(1)
		local rng = lcg(7)
		local tid = b:TeamOf(1).Fighter
		local cx, cz = b.units[tid].x, b.units[tid].z
		local tx, tz = cx, cz
		local h = b.zone.HalfX - 2
		local offs, ons, engagedSteps = 0, 0, 0
		for _ = 1, 400 do
			if dist(cx, cz, tx, tz) < 2 then
				tx, tz = (rng() * 2 - 1) * h, (rng() * 2 - 1) * h
			end
			local d = dist(cx, cz, tx, tz)
			local s = min(d, sp.Run * DT)
			cx, cz = cx + (tx - cx) / d * s, cz + (tz - cz) / d * s
			b:Command(1, "Move", cx, cz)
			for _, ev in ipairs(b:Step(DT)) do
				if ev.type == "Engage" and ev.on == false then
					offs = offs + 1
				elseif ev.type == "Engage" and ev.on == true then
					ons = ons + 1
				end
			end
			if b:TeamOf(1).Engaged then
				engagedSteps = engagedSteps + 1
			end
		end
		out(fmt("  engaged pet + a trainer running random targets for 40 s: Engage on %d, off %d, engaged %d of 400 steps", ons, offs, engagedSteps))
		target("an engaged pet ignores the walking character: zero Engage off while the character runs the random pattern next to a targetable dummy", ons == 1 and offs == 0 and engagedSteps >= 399)
	end
	-- wave 6: a wandering trainer's raid plays like a standing one's (movement changes nothing; one settled cell, four
	-- seeds, compared seed by seed). A movement regression guard, not a balance target: the cell is 8 x SIM.RaidTeams.Starter
	-- against Shadow Hydra at Starter, which wins every seed in a steady ~205-217 s (12 seeds probed 2026-11-10: per-seed
	-- wander / stand x0.96-1.03). It was 8 S5 teams against Frost Wyrm Starter, a stochastic cell since that boss's
	-- 2026-11-10 HpTier change (they win 8 % of 48 seeds), so the outcome pairing was a coin toss there.
	do
		local SEEDS = 4
		local function raid(seed)
			local teams = {}
			local policies = {}
			for i = 1, 8 do
				teams[i] = team(400 + i, 1, SIM.RaidTeams.Starter)
				policies[400 + i] = "player"
			end
			return { Mode = "Raid", Boss = "shadow_hydra", RaidTier = "Starter", Seed = seed, Teams = teams }, policies
		end
		local stand, wander = 0, 0
		local okAll = true
		local worst = 1
		for seed = 1, SEEDS do
			local setup, policies = raid(seed)
			local r1 = SIM.run(setup, policies, { move = "stand" })
			setup, policies = raid(seed)
			local r2 = SIM.run(setup, policies, { move = "wander" })
			local d1, d2 = r1 and r1.Duration or 0, r2 and r2.Duration or 0
			stand = stand + d1
			wander = wander + d2
			local ratio = d2 / max(1, d1)
			if abs(ratio - 1) > abs(worst - 1) then
				worst = ratio
			end
			okAll = okAll and r1 and r2 and r1.WinnerSide == r2.WinnerSide and abs(ratio - 1) <= 0.15
		end
		out(fmt("  shadow_hydra Starter, 8 x RaidTeams.Starter, %d seeds: standing trainers %.1f s, wandering trainers %.1f s (x%.2f; worst seed x%.3f)", SEEDS, stand / SEEDS, wander / SEEDS, wander / max(1, stand), worst))
		target("a wandering trainer's raid plays like a standing one's (per seed: same outcome, duration within 15%)", okAll, fmt("worst seed x%.3f", worst))
	end
end)

-- 10. perf
section("perf", function()
	header("Performance: a 16-fighter raid (Storm Titan + minion waves) stepped at 10 Hz")
	local teams, policies = {}, {}
	for i = 1, 16 do
		teams[i] = team(600 + i, 1, SIM.Stages[6].Pets, { Auto = true })
		policies[600 + i] = "auto"
	end
	local result, stats = SIM.run({ Mode = "Raid", Boss = "storm_titan", RaidTier = "Max", Seed = 4, Teams = teams }, policies)
	local perStep = stats.seconds / max(1, stats.steps) * 1000
	out(fmt("  result %s in %.1f s: %d steps in %.2f s = %.3f ms per step, %d events", result.Reason, result.Duration, stats.steps, stats.seconds, perStep, stats.events))
	target("a 16-fighter raid step costs under 1 ms", perStep < 1, fmt("%.3f ms", perStep))
	local b = BS.new({ Mode = "Raid", Boss = "storm_titan", RaidTier = "Max", Seed = 4, Teams = teams })
	for _ = 1, 20 do
		b:Step(DT)
	end
	local payload = b:SnapshotDelta({})
	local bytes = #payload.U * 6
	out(fmt("  a full wire snapshot of %d units: %d numbers (~%d bytes)", #b:StaticUnits(), #payload.U, bytes))
	target("a full snapshot costs at most 6 numbers per unit (the delta form sends far less)", #payload.U <= 6 * #b:StaticUnits(), fmt("%d numbers for %d units", #payload.U, #b:StaticUnits()))
end)

-- 11. progression reference
section("progression", function()
	local feedShare = (type(TC.FeedShare) == "table" and TC.FeedShare[1]) or 0.25
	header(fmt("Progression reference: pet XP behind each stage (TycoonCatalog.XpToNext) and its Food Machine price (machine level 1: %d%% of a bar per feed)", floor(feedShare * 100 + 0.5)))
	local Config = require(Shared.Config)
	local function feedPrice(key, level)
		if TC.FeedPrice then
			local ok, price = pcall(TC.FeedPrice, key, level)
			if ok and type(price) == "number" then
				return price
			end
		end
		local def = PC.Get(key)
		local scales = type(Config.PetStats) == "table" and Config.PetStats.RarityScale or {}
		local scale = (def and scales[def.Rarity]) or 1
		local need = TC.XpToNext(level)
		if need == huge then
			return 0
		end
		return floor(need * scale * (TC.FeedBase or 2.0) + 0.5)
	end
	local function cashFor(key, from, to)
		local cash = 0
		for l = from, to - 1 do
			local need = TC.XpToNext(l)
			if need ~= huge then
				cash = cash + feedPrice(key, l) / feedShare
			end
		end
		return cash
	end
	local function fmtCash(n)
		local s = TC.FormatCash and TC.FormatCash(n) or tostring(floor(n))
		if s:sub(1, 1) ~= "$" then
			s = "$" .. s
		end
		return s
	end
	for _, stage in ipairs(SIM.Stages) do
		local xp, cash = 0, 0
		local ids = {}
		for _, p in ipairs(stage.Pets) do
			xp = xp + TC.XpForLevel(p.Level)
			cash = cash + cashFor(p.Key, 1, p.Level)
			ids[#ids + 1] = p.Key .. " L" .. p.Level .. (p.Tier and ("@" .. p.Tier) or "")
		end
		out(fmt("  %-4s %-11s power %5d  team XP %8d  Food Machine %9s  %s", stage.Id, stage.Name, powerOf(stage.Pets), xp, fmtCash(cash), table.concat(ids, ", ")))
	end
	local parts = {}
	for f = 1, BC.Dungeon.Floors do
		local w = BC.DungeonWave(f, 1, 1, 1, 1)
		parts[#parts + 1] = fmt("F%d:%d(%s L%d%s)", f, floor(BC.DungeonPower(f, 1) + 0.5), w.Pets[1].PetId, w.Pets[1].Level, w.Pets[1].Tier ~= "Normal" and (" " .. w.Pets[1].Tier) or "")
	end
	out("  dungeon ladder (per player): " .. table.concat(parts, " "))
	local ok, problems = BC.Validate()
	target("BattleCatalog.Validate() passes", ok, table.concat(problems, "; "))
end)

----------------------------------------------------------------------
-- The C16 ladder (held-calls PLAN.md section 4, C16 step 1): "Recommended power" per fight tier.
-- AN OPT-IN MODE, NEVER A SECTION: SIM_BATTLE="ladder ..." runs SIM.raidLadder(opts) and nothing else; it is not
-- registered with section(...), so the report (quick / full / only= / xpmult=) prints what it printed before
-- (tools/sim_battle_same.py diffs it against a base ref, byte for byte).
--   rungs   per tier the reference team SIM.RaidTeams[tier]: the same three species, Tier, Evo and Train; ONLY Level
--           moves, all three pets by the same number of levels, each held inside the tier's own Level range (so the
--           highest pet never leaves the tier and an evolved pet never drops under the level its stage needs). By the
--           highest pet's level: the tier's top, the reference, then every `step` levels down, then the tier's bottom
--   cells   for each rung and boss SIM.raidCell(boss, tier, players, seeds, team) alone, in three and in eight
--           (seeds 1..N: 24 / 24 / 12); every finished cell is appended to the cells log, so a killed run resumes
--   goals   A = eight teams (BattleCatalog.Raid.MaxRaiders) win at least SIM.Targets.Raid.Eight % on EVERY boss of the
--           tier; B = three teams win at least half on every boss. Per goal: the levels between the lowest sweep rung
--           that meets it and the rung under it are run one level at a time; then the picked rung and the rung under it
--           are run with 48 seeds in the goal's group size on every boss. A pick that fails with 48 seeds moves up one
--           level at a time, a pick whose lower neighbour passes with 48 moves down; a goal no rung meets is "none"
--           (after 48 seeds at the tier's top rung and at the sweep's best rung, both named; when a rung met the goal
--           with the sweep's seeds only, after 48 seeds at EVERY level from that rung to the tier's top). A sweep rung ABOVE the pick
--           that fails is run with 48 seeds too and named (NOT MONOTONE), never hidden. A pick at the tier's bottom whose
--           every sweep rung meets the goal is the tier's FLOOR for the reference species, not a threshold (the table
--           and the fixture say so). "Every sweep rung meets" is never said on the sweep's seeds alone (12 in eight
--           cannot tell 70% from a failing rate): a sweep rung at or above the pick that is under a full score with the
--           sweep's seeds is run with 48 first (SweepChecked; one that then fails is a hole, NOT MONOTONE). "None" is
--           "at no rung of the ladder": the levels that were run with 48 seeds are named (Confirmed), the others were
--           not fought with 48
--   N       the picked rung's BattleCatalog.TeamPower rounded UP to two significant digits
--   teams   THE RUNGS HOLD THE SPECIES FIXED, so N is a number for the reference species. The game's own teams are
--           fought beside them (SIM.ladderGameTeams: every SIM.Stages team in the fight tier of its highest pet, and
--           the tier's SIM.RaidBottom team): 48 seeds a boss in each goal's group size. A pick is FLAGGED when a game
--           team at or above N fails its goal (GameTeamsHold = false, the teams named: N DOES NOT HOLD for the game's
--           teams); a "none" is flagged the other way when a game team meets the goal. SIM.ladderNHolds(fixture, tier,
--           goal) is the one question C16's step 3 asks before it takes an N (held-calls review 2, the major)
-- Knobs (SIM_BATTLE words): ladder | cost | tiers=a,b | bosses=a,b | step=N | seeds1=N seeds3=N seeds8=N | confirm=N |
--   out=DIR (the cells log C16_recommended_cells.txt and the table C16_recommended_table.txt; a path without spaces,
--   relative to the working directory) | fixture=PATH (default tools/fixtures/c16_recommended.lua).
-- The fixture is written only by an OFFICIAL run: every tier, every boss, at least the plan's seeds (24 / 24 / 12),
-- at least 48 at the picked rungs, and the game's own teams. Anything less is a TRIAL run: its table says so and no
-- fixture is written.
-- `ladder cost` times one fight alone, in three and in eight a tier, prints the run's expected length, writes nothing.
-- A REFUSED run (no out=, an unknown tier or boss) is an error from the command line (SIM.cli): a non-zero exit.
-- A logged cell is reused only for the same tier numbers, levels, TeamPower AND the same boss numbers and BossRules
-- (their mark is in the cell's key: a moved HpTier / HpFactor / attack / MinionDamage / DamageGroup fights the cell
-- again). After any other balance change (a pet's moves, BattleSim itself, Config.Battle) delete the cells log and
-- run the ladder again. The fixture says how many of its cells were read from the log.
----------------------------------------------------------------------
do
	local L = {
		Step = 4,
		Seeds = { [1] = 24, [3] = 24, [8] = 12 },
		Confirm = 48,
		Sizes = { 1, 3, 8 },
		SizeNames = { [1] = "alone", [3] = "in three", [8] = "in eight" },
		Goals = {
			{ Id = "A", Players = 8, Pct = SIM.Targets.Raid.Eight, Words = "eight teams" },
			{ Id = "B", Players = 3, Pct = 50, Words = "three teams" },
		},
		CellsFile = "C16_recommended_cells.txt",
		TableFile = "C16_recommended_table.txt",
		Fixture = "tools/fixtures/c16_recommended.lua",
		BossShort = { storm_titan = "st", lava_golem = "lg", frost_wyrm = "fw", shadow_hydra = "sh" },
	}
	SIM.Ladder = L
	local ceil = math.ceil

	local function refTopOf(tierId)
		local top = 0
		for _, p in ipairs(SIM.RaidTeams[tierId] or {}) do
			top = max(top, p.Level)
		end
		return top
	end

	-- the rung whose highest pet is at `top`: the tier's reference team, every pet moved by the same number of levels
	function SIM.ladderTeam(tierId, top)
		local tier, ref = BC.RaidTierById(tierId), SIM.RaidTeams[tierId]
		if not tier or not ref or type(top) ~= "number" or top ~= floor(top) or top < tier.Level[1] or top > tier.Level[2] then
			return nil
		end
		local shift = top - refTopOf(tierId)
		local pets = {}
		for i, p in ipairs(ref) do
			local e = copyEntry(p)
			local least = max(tier.Level[1], (p.Evo and p.Evo > 0) and (PC.EvolutionLevels[p.Evo] or 0) or 0)
			e.Level = max(least, min(tier.Level[2], p.Level + shift))
			pets[i] = e
		end
		return pets
	end

	-- the sweep's rungs by the highest pet's level, highest first
	function SIM.ladderRungs(tierId, step)
		local tier = BC.RaidTierById(tierId)
		if not tier or not SIM.RaidTeams[tierId] then
			return {}
		end
		step = max(1, floor(tonumber(step) or L.Step))
		local lo, hi = tier.Level[1], tier.Level[2]
		local ref = min(hi, max(lo, refTopOf(tierId)))
		local rungs, seen = {}, {}
		local function add(top)
			if not seen[top] then
				seen[top] = true
				rungs[#rungs + 1] = top
			end
		end
		add(hi)
		add(ref)
		local top = ref - step
		while top > lo do
			add(top)
			top = top - step
		end
		add(lo)
		return rungs
	end

	-- N: a power rounded UP to two significant digits (121 -> 130, 1234 -> 1300, 99 -> 99)
	function SIM.ladderRoundUp(power)
		local p = ceil(tonumber(power) or 0)
		if p < 100 then
			return p
		end
		local unit = 1
		while p / unit >= 100 do
			unit = unit * 10
		end
		return ceil(p / unit) * unit
	end

	-- one seed of SIM.raidCell: won, the fight's seconds
	function SIM.ladderFight(boss, tierId, players, seed, pets)
		pets = pets or SIM.RaidTeams[tierId]
		local teams, policies = {}, {}
		for i = 1, players do
			teams[i] = team(100 + i, 1, pets)
			policies[100 + i] = "player"
		end
		local result = SIM.run({ Mode = "Raid", Boss = boss, RaidTier = tierId, Seed = seed, Teams = teams }, policies)
		if not result then
			return false, 0
		end
		return result.WinnerSide == 1, result.Duration
	end

	local function diskFs()
		local function put(mode, path, text)
			local fh, err = io.open(path, mode)
			if not fh then
				error("sim_battle ladder: cannot write " .. tostring(path) .. " (" .. tostring(err) .. "); make its folder first", 0)
			end
			fh:write(text)
			fh:close()
		end
		return {
			read = readFile,
			append = function(path, text)
				put("ab", path, text)
			end,
			write = function(path, text)
				put("wb", path, text)
			end,
		}
	end

	local function round1(x)
		return tonumber(fmt("%.1f", tonumber(x) or 0))
	end

	local function list(values)
		local parts = {}
		for i, v in ipairs(values) do
			parts[i] = tostring(v)
		end
		return table.concat(parts, ", ")
	end

	-- a short, stable mark of every number and word inside a value (tables by their sorted keys): the cells log's key
	local function mark(value)
		local parts, seen = {}, {}
		local function walk(v, depth)
			local kind = type(v)
			if kind == "number" then
				parts[#parts + 1] = fmt("%.10g", v)
			elseif kind == "string" or kind == "boolean" then
				parts[#parts + 1] = tostring(v)
			elseif kind == "table" and depth < 8 and not seen[v] then
				seen[v] = true
				local keys = {}
				for k in pairs(v) do
					keys[#keys + 1] = { name = type(k) .. ":" .. tostring(k), key = k }
				end
				table.sort(keys, function(a, b)
					return a.name < b.name
				end)
				parts[#parts + 1] = "{"
				for _, entry in ipairs(keys) do
					parts[#parts + 1] = entry.name
					walk(v[entry.key], depth + 1)
				end
				parts[#parts + 1] = "}"
			else
				parts[#parts + 1] = "<" .. kind .. ">"
			end
		end
		walk(value, 0)
		local text = table.concat(parts, ";")
		local h = 5381
		for i = 1, #text do
			h = (h * 33 + text:byte(i)) % 4294967296
		end
		return fmt("%04x%04x", floor(h / 65536), h % 65536)
	end

	-- the raid numbers a cell was fought under: the tier's own (readable, as before), then the mark of the whole tier
	-- entry and BossRules, then the mark of the boss's own entry (HpFactor, HpTier, its attacks, its minions). A logged
	-- cell made under other numbers is not reused. No spaces: it is one word of the cells log's line
	local function cellSig(tierId, boss)
		local t = BC.RaidTierById(tierId)
		return fmt("%g:%g:%g:%g:%g:%g:%s:%s", t.BossLevel or 0, t.Hit or 0, t.Scale or 0, t.HpSeconds or 0, t.SoloHit or 0, t.GroupMin or 0, mark({ t, BC.BossRules }), mark(BC.Bosses[boss]))
	end

	local function petsText(pets)
		local parts = {}
		for i, p in ipairs(pets) do
			parts[i] = fmt("%s L%d%s%s", tostring(p.Key), p.Level, (p.Tier and p.Tier ~= "Normal") and (" " .. p.Tier) or "", (p.Evo and p.Evo > 0) and (" stage " .. p.Evo) or "")
		end
		return table.concat(parts, ", ")
	end

	-- a team as one word of the cells log's line
	local function teamSig(pets)
		local parts = {}
		for i, p in ipairs(pets) do
			parts[i] = fmt("%s.%d%s%s%s", tostring(p.Key), p.Level, (p.Tier and p.Tier ~= "Normal") and ("." .. p.Tier) or "", (p.Evo and p.Evo > 0) and (".e" .. p.Evo) or "", p.Train and (".t" .. mark(p.Train)) or "")
		end
		return table.concat(parts, "+")
	end

	-- The game's own teams of a fight tier (the ladder's rungs hold the species fixed; these do not): every SIM.Stages
	-- team whose highest pet puts it in the tier (BattleCatalog.RaidTierOfTeam: the tier it really fights), in the
	-- stages' order, then the tier's bottom-edge team SIM.RaidBottom (marked on the stage row when it IS a stage team)
	function SIM.ladderGameTeams(tierId)
		local list, bySig = {}, {}
		local function add(id, name, kind, pets)
			if type(pets) ~= "table" or BC.RaidTierOfTeam(pets).Id ~= tierId then
				return
			end
			local sig = teamSig(pets)
			if bySig[sig] then
				if kind == "bottom" then
					bySig[sig].AlsoBottom = true
				end
				return
			end
			local gt = { Id = id, Name = name, Kind = kind, Pets = pets, Sig = sig, Power = powerOf(pets), Label = kind == "stage" and (id .. " " .. name) or "the game's bottom-edge team" }
			bySig[sig] = gt
			list[#list + 1] = gt
		end
		for _, st in ipairs(SIM.Stages) do
			add(st.Id, st.Name, "stage", st.Pets)
		end
		add("Bottom", "bottom edge", "bottom", SIM.RaidBottom[tierId])
		return list
	end

	-- May C16's step 3 take this goal's N for the tier (`Recommended`)? Only when the goal has a rung AND no game team at
	-- or above N fails it. Reads the fixture's ROWS (the wins), not only its flag. -> ok, why
	function SIM.ladderNHolds(fx, tierId, goalId)
		local t = type(fx) == "table" and type(fx.Tiers) == "table" and fx.Tiers[tierId] or nil
		if type(t) ~= "table" then
			return false, "the fixture has no tier " .. tostring(tierId)
		end
		local entry = t[goalId]
		local goal = type(fx.Goals) == "table" and fx.Goals[goalId] or nil
		if type(entry) ~= "table" or type(entry.N) ~= "number" or type(goal) ~= "table" then
			return false, fmt("goal %s has no rung in %s (none at the ladder's rungs)", tostring(goalId), tostring(tierId))
		end
		if type(t.GameTeams) ~= "table" then
			return false, "the fixture has no GameTeams block (it was made before the game's own teams were fought): run the ladder again"
		end
		local fail, tried = {}, 0
		for _, row in ipairs(t.GameTeams) do
			if type(row) == "table" and type(row.Power) == "number" and row.Power >= entry.N then
				tried = tried + 1
				local g = row[goalId]
				local meets = type(g) == "table" and type(g.Wins) == "table" and type(g.Seeds) == "number" and g.Seeds > 0 and g.Meets == true
				for _, boss in ipairs(type(fx.Bosses) == "table" and fx.Bosses or {}) do
					meets = meets and type(g.Wins[boss]) == "number" and g.Wins[boss] * 100 >= goal.Pct * g.Seeds
				end
				if not meets then
					fail[#fail + 1] = fmt("%s (power %d%s)", tostring(row.Id), row.Power, type(g) == "table" and g.WorstPct and fmt(", worst boss %d%%", g.WorstPct) or "")
				end
			end
		end
		if #fail > 0 then
			return false, fmt("N = %d does not hold for the game's own teams at or above it: %s fail goal %s", entry.N, table.concat(fail, ", "), tostring(goalId))
		end
		if entry.GameTeamsHold ~= true then
			return false, "the fixture's GameTeamsHold is not true"
		end
		return true, tried == 0 and "no game team at or above N was tried" or fmt("%d game teams at or above N meet the goal", tried)
	end

	-- the asked ids in the catalog's order -> list, "all of them?", or nil + what is wrong
	local function known(wanted, all, what)
		if not wanted then
			return all, true
		end
		local have, asked, picked = {}, {}, {}
		for _, id in ipairs(all) do
			have[id] = true
		end
		for _, id in ipairs(wanted) do
			if not have[id] then
				return nil, false, fmt("unknown %s %s (known: %s)", what, tostring(id), table.concat(all, ", "))
			end
			asked[id] = true
		end
		for _, id in ipairs(all) do
			if asked[id] then
				picked[#picked + 1] = id
			end
		end
		return picked, #picked == #all
	end

	-- opts: tiers, bosses (lists), step, seeds1 / seeds3 / seeds8, confirm, out, fixture, cost, args (the command, for the
	-- headers), quiet; for the checks: fs = { read, append, write }, run = SIM.raidCell's shape, fight = SIM.ladderFight's.
	-- gameTeams = function(tierId) -> list in SIM.ladderGameTeams' shape (replaces the game's own teams: a TRIAL run).
	-- Returns { ok, official, fights, cellsRun, cellsReused, tiers = { [id] = { rungs, picks, teams } }, table, fixture, paths, cost }
	function SIM.raidLadder(opts)
		opts = opts or {}
		local res = { ok = false, official = false, fights = 0, cellsRun = 0, cellsReused = 0, tiers = {}, paths = {} }
		local function say(s)
			if not opts.quiet then
				SIM.print(s)
			end
		end
		local tiers, allTiers, tierErr = known(opts.tiers, BC.RaidTierOrder, "tier")
		local bosses, allBosses, bossErr = known(opts.bosses, BC.BossOrder, "boss")
		if not tiers or not bosses then
			say("ladder: REFUSED: " .. tostring(tierErr or bossErr))
			return res
		end
		if BC.Raid.MaxRaiders ~= L.Goals[1].Players then
			say(fmt("ladder: REFUSED: goal A is a full party of %d, BattleCatalog.Raid.MaxRaiders is %s", L.Goals[1].Players, tostring(BC.Raid.MaxRaiders)))
			return res
		end
		local step = max(1, floor(tonumber(opts.step) or L.Step))
		local seeds = {
			[1] = max(1, floor(tonumber(opts.seeds1) or L.Seeds[1])),
			[3] = max(1, floor(tonumber(opts.seeds3) or L.Seeds[3])),
			[8] = max(1, floor(tonumber(opts.seeds8) or L.Seeds[8])),
		}
		local confirm = max(1, floor(tonumber(opts.confirm) or L.Confirm))
		local run = opts.run or SIM.raidCell
		local gameTeamsOf = type(opts.gameTeams) == "function" and opts.gameTeams or SIM.ladderGameTeams
		local fight = opts.fight or SIM.ladderFight
		local args = tostring(opts.args or "ladder")

		-- `cost`: one timed fight a group size and tier, the run's expected length; nothing is written
		if opts.cost then
			local cost = { sweepFights = 0, expectedSeconds = 0, perFight = {} }
			say(fmt("C16 ladder cost (SIM_BATTLE=\"%s\"): one timed fight alone, in three and in eight a tier (the reference team, %s, seed 1)", args, bosses[1]))
			for _, tierId in ipairs(tiers) do
				local rungs = SIM.ladderRungs(tierId, step)
				local per = {}
				local tierSeconds, tierFights = 0, 0
				for _, players in ipairs(L.Sizes) do
					local t0 = clock()
					fight(bosses[1], tierId, players, 1, SIM.RaidTeams[tierId])
					per[players] = clock() - t0
					res.fights = res.fights + 1
					tierFights = tierFights + #rungs * #bosses * seeds[players]
					tierSeconds = tierSeconds + #rungs * #bosses * seeds[players] * per[players]
				end
				cost.perFight[tierId] = per
				cost.sweepFights = cost.sweepFights + tierFights
				cost.expectedSeconds = cost.expectedSeconds + tierSeconds
				say(fmt("  ladder cost %-7s %d rungs x %d bosses: a fight takes %.2f s alone, %.2f s in three, %.2f s in eight -> the sweep's %d fights about %.0f s", tierId, #rungs, #bosses, per[1], per[3], per[8], tierFights, tierSeconds))
			end
			-- the one-level steps and the picked rungs, at the least: per tier and goal (step - 1) levels at the sweep's seeds
			-- in three sizes and two rungs of `confirm` seeds on every boss (a pick that moves adds one rung a move)
			local extra = 0
			for _, tierId in ipairs(tiers) do
				local per = cost.perFight[tierId]
				for _, goal in ipairs(L.Goals) do
					extra = extra + (step - 1) * #bosses * (seeds[1] * per[1] + seeds[3] * per[3] + seeds[8] * per[8]) + 2 * #bosses * confirm * per[goal.Players]
				end
			end
			-- the game's own teams: per tier every team with `confirm` seeds on every boss in each goal's group size (timed
			-- on the reference team's fights: an estimate)
			for _, tierId in ipairs(tiers) do
				local per = cost.perFight[tierId]
				for _, goal in ipairs(L.Goals) do
					extra = extra + #gameTeamsOf(tierId) * #bosses * confirm * per[goal.Players]
				end
			end
			cost.refineSeconds = extra
			say(fmt("  ladder cost: the sweep's expected length is about %.0f s (%.1f min) for %d fights; the one-level steps, the %d-seed rungs and the game's own teams add about %.0f s or more", cost.expectedSeconds, cost.expectedSeconds / 60, cost.sweepFights, confirm, extra))
			res.cost = cost
			res.ok = true
			return res
		end

		if type(opts.out) ~= "string" or opts.out == "" then
			say("ladder: REFUSED: a ladder run needs out=DIR, the folder its cells log and its table go to (no spaces; relative to the working directory). Example:")
			say("  SIM_BATTLE=\"ladder out=../../../.superpowers/held-calls/evidence/hc-arena\"   (or \"ladder cost\" for the expected length only)")
			return res
		end
		local fs = opts.fs or diskFs()
		local cellsPath = opts.out .. "/" .. L.CellsFile
		local tablePath = opts.out .. "/" .. L.TableFile
		local fixturePath = (type(opts.fixture) == "string" and opts.fixture ~= "") and opts.fixture or L.Fixture
		res.paths = { cells = cellsPath, table = tablePath, fixture = fixturePath }

		local trial = {}
		if not allTiers then
			trial[#trial + 1] = "not every tier"
		end
		if not allBosses then
			trial[#trial + 1] = "not every boss"
		end
		if seeds[1] < L.Seeds[1] or seeds[3] < L.Seeds[3] or seeds[8] < L.Seeds[8] then
			trial[#trial + 1] = fmt("fewer sweep seeds than %d / %d / %d", L.Seeds[1], L.Seeds[3], L.Seeds[8])
		end
		if confirm < L.Confirm then
			trial[#trial + 1] = fmt("fewer than %d seeds at the picked rungs", L.Confirm)
		end
		if gameTeamsOf ~= SIM.ladderGameTeams then
			trial[#trial + 1] = "not the game's own teams"
		end
		res.official = #trial == 0

		-- the cells log: what a killed run already fought
		local cells = {}
		local logText = fs.read(cellsPath)
		if logText then
			for line in logText:gmatch("[^\r\n]+") do
				-- "cell v1": a rung of the ladder (<who> = its highest level, <what> = its levels); "cell t1": one of the game's
				-- own teams (<who> = its id, <what> = its pets as one word)
				local kind, tierId, who, what, power, sig, boss, players, n0, wins, n, avgDur, avgWon, timeouts = line:match("^cell ([vt]1) (%S+) (%S+) (%S+) (%d+) (%S+) (%S+) (%d+) (%d+) (%d+) (%d+) (%S+) (%S+) (%d+)$")
				if tierId then
					local key = table.concat({ kind, tierId, who, what, power, sig, boss, players, n0 }, "|")
					cells[key] = { wins = tonumber(wins), n = tonumber(n), avgDur = tonumber(avgDur) or 0, avgWonDur = tonumber(avgWon) or 0, timeouts = tonumber(timeouts), logged = true }
				end
			end
		else
			fs.append(cellsPath, "# C16 ladder cells log (tools/sim_battle.lua, SIM_BATTLE=\"ladder ...\"): one line a finished cell; a run reads it and fights only the cells that are missing. A cell is read only under the same tier numbers, BossRules and boss numbers (their marks are in its line); delete the log after any other balance change.\n# cell v1 <tier> <highest level> <levels> <TeamPower> <tier numbers:tier+BossRules mark:boss mark> <boss> <teams> <seeds 1..N> <wins> <fights> <avg s> <avg won s> <timeouts>\n# cell t1 <tier> <game team> <its pets> <TeamPower> <the same marks> <boss> <teams> <seeds 1..N> <wins> <fights> <avg s> <avg won s> <timeouts>\n")
		end

		-- rungs: one row a level that was fought, per tier
		local rows = {} -- [tierId][top] = row
		local function rowOf(tierId, top)
			rows[tierId] = rows[tierId] or {}
			local row = rows[tierId][top]
			if not row then
				local pets = SIM.ladderTeam(tierId, top)
				local power = BC.TeamPower(pets)
				local levels = {}
				for i, p in ipairs(pets) do
					levels[i] = p.Level
				end
				row = { Top = top, Levels = levels, LevelsText = table.concat(levels, "/"), Power = power, N = SIM.ladderRoundUp(power), Pets = pets, Sweep = false, Refined = false, Cells = {}, Notes = {} }
				rows[tierId][top] = row
			end
			return row
		end

		-- the raid numbers' mark, worked out once a run for each tier and boss
		local sigs = {}
		local function sigOf(tierId, boss)
			local id = tierId .. "|" .. boss
			sigs[id] = sigs[id] or cellSig(tierId, boss)
			return sigs[id]
		end

		-- one cell: read from the log when it was fought under the same numbers, else fought and logged
		local function cellAt(kind, tierId, who, what, power, boss, players, n, pets)
			local sig = sigOf(tierId, boss)
			local key = table.concat({ kind, tierId, who, what, tostring(power), sig, boss, tostring(players), tostring(n) }, "|")
			local cell = cells[key]
			if cell then
				if cell.logged and not cell.used then
					cell.used = true
					res.cellsReused = res.cellsReused + 1
				end
				return cell
			end
			local agg = run(boss, tierId, players, n, pets)
			cell = { wins = agg.wins[1], n = agg.n, avgDur = round1(agg.avgDur), avgWonDur = round1(agg.avgWonDur), timeouts = agg.timeouts or 0 }
			cells[key] = cell
			res.cellsRun = res.cellsRun + 1
			res.fights = res.fights + n
			fs.append(cellsPath, fmt("cell %s %s %s %s %d %s %s %d %d %d %d %.1f %.1f %d\n", kind, tierId, who, what, power, sig, boss, players, n, cell.wins, cell.n, cell.avgDur, cell.avgWonDur, cell.timeouts))
			return cell
		end

		local function cellOf(tierId, top, boss, players, n)
			local row = rowOf(tierId, top)
			return cellAt("v1", tierId, tostring(top), row.LevelsText, row.Power, boss, players, n, row.Pets)
		end

		-- a level's row of the table: alone, in three and in eight at the sweep's seeds, on every boss
		local function sweepRow(tierId, top)
			local row = rowOf(tierId, top)
			if not row.Fought then
				for _, boss in ipairs(bosses) do
					row.Cells[boss] = row.Cells[boss] or {}
					for _, players in ipairs(L.Sizes) do
						row.Cells[boss][players] = cellOf(tierId, top, boss, players, seeds[players])
					end
				end
				row.Fought = true
			end
			return row
		end

		-- does the group of `goal` meet it at this level, with n seeds a boss? (every boss; exact counts, no rounding)
		local confirmedAt = {} -- [tierId][goal id][top] = true: the levels judged with the picked rungs' seeds
		-- fills a judgement from its cells: Meets (every boss; exact counts, no rounding), Full (every fight won), the worst boss
		local function score(j, goal, cellFor)
			local worst = huge
			for _, boss in ipairs(bosses) do
				local cell = cellFor(boss)
				j.Wins[boss] = cell.wins
				j.Full = j.Full and cell.wins >= cell.n
				if cell.wins * 100 < goal.Pct * cell.n then
					j.Meets = false
				end
				local share = cell.wins / max(1, cell.n)
				if share < worst then
					worst = share
					j.WorstPct, j.WorstBoss = floor(100 * cell.wins / max(1, cell.n)), boss
				end
			end
			return j
		end
		local function judge(tierId, top, goal, n)
			local row = rowOf(tierId, top)
			local j = { Top = top, Levels = row.Levels, Power = row.Power, N = row.N, Seeds = n, Players = goal.Players, Meets = true, Full = true, Wins = {}, WorstPct = 100, WorstBoss = bosses[1] }
			if n == confirm then
				confirmedAt[tierId] = confirmedAt[tierId] or {}
				confirmedAt[tierId][goal.Id] = confirmedAt[tierId][goal.Id] or {}
				confirmedAt[tierId][goal.Id][top] = true
			end
			return score(j, goal, function(boss)
				return cellOf(tierId, top, boss, goal.Players, n)
			end)
		end
		-- one of the game's own teams against a goal, in the goal's group size
		local function judgeTeam(tierId, gt, goal, n)
			local j = { Id = gt.Id, Name = gt.Name, Kind = gt.Kind, Label = gt.Label or tostring(gt.Id), Power = gt.Power, Seeds = n, Players = goal.Players, Meets = true, Full = true, Wins = {}, WorstPct = 100, WorstBoss = bosses[1] }
			return score(j, goal, function(boss)
				return cellAt("t1", tierId, tostring(gt.Id), gt.Sig or teamSig(gt.Pets), gt.Power, boss, goal.Players, n, gt.Pets)
			end)
		end
		-- the levels of a tier that were judged with the picked rungs' seeds for a goal, highest first
		local function confirmedLevels(tierId, goal)
			local tops = {}
			for top in pairs(confirmedAt[tierId] and confirmedAt[tierId][goal.Id] or {}) do
				tops[#tops + 1] = top
			end
			table.sort(tops, function(a, b)
				return a > b
			end)
			return tops
		end

		local function note(tierId, top, text)
			local row = sweepRow(tierId, top)
			row.Notes[#row.Notes + 1] = text
		end

		local function pickGoal(tierId, goal, sweep)
			local tier = BC.RaidTierById(tierId)
			local lo, hi = tier.Level[1], tier.Level[2]
			local n = seeds[goal.Players]
			local none = { None = true, Goal = goal.Id, Players = goal.Players, Pct = goal.Pct }
			-- the lowest sweep rung that meets the goal, and the rung under it
			local meetAt = nil
			for i = #sweep, 1, -1 do
				if judge(tierId, sweep[i], goal, n).Meets then
					meetAt = i
					break
				end
			end
			local candidate, sweepMeet, sweepUnder = nil, nil, nil
			if meetAt then
				sweepMeet, sweepUnder = sweep[meetAt], sweep[meetAt + 1]
				candidate = sweepMeet
				if sweepUnder then
					-- the levels between them, one at a time (alone, in three and in eight: they are rows of the table)
					for top = sweepUnder + 1, sweepMeet - 1 do
						sweepRow(tierId, top).Refined = true
					end
					for top = sweepMeet - 1, sweepUnder + 1, -1 do
						if not judge(tierId, top, goal, n).Meets then
							break
						end
						candidate = top
					end
				end
			else
				-- no sweep rung meets it: "none" must rest on the picked rungs' seeds, at the tier's top rung and at the sweep's best
				local best, bestPct = hi, -1
				for _, top in ipairs(sweep) do
					local j = judge(tierId, top, goal, n)
					if j.WorstPct > bestPct then
						best, bestPct = top, j.WorstPct
					end
				end
				local closest = nil
				none.Tried = {}
				for i, top in ipairs(best ~= hi and { hi, best } or { hi }) do
					local j = judge(tierId, top, goal, confirm)
					j.Label = i == 1 and "the tier's top rung" or "the sweep's best rung"
					none.Tried[i] = j
					if j.Meets and (not candidate or top < candidate) then
						candidate = top
					end
					if not closest or j.WorstPct > closest.WorstPct then
						closest = j
					end
				end
				if not candidate then
					none.Best = closest
					none.Confirmed = confirmedLevels(tierId, goal)
					return none
				end
			end
			-- the picked rung and the rung under it, with the picked rungs' seeds in the goal's group size on every boss
			local c = candidate
			while c <= hi and not judge(tierId, c, goal, confirm).Meets do
				c = c + 1
			end
			if c > hi then
				-- the rung that met the goal with the sweep's seeds does not with the picked rungs' seeds, and no level above
				-- it does either: "none", resting on EVERY level from that rung to the tier's top; the closest is the best of them
				local first = judge(tierId, candidate, goal, confirm)
				first.Label = fmt("the lowest sweep rung that met it with %d seeds", n)
				local best = first
				for top = candidate + 1, hi do
					local j = judge(tierId, top, goal, confirm)
					if j.WorstPct > best.WorstPct then
						best = j
					end
				end
				none.Walked = { From = candidate, To = hi, Count = hi - candidate + 1 }
				none.Tried = { first }
				if best ~= first then
					best.Label = fmt("the closest of the %d levels", none.Walked.Count)
					none.Tried[#none.Tried + 1] = best
				end
				local topRung = judge(tierId, hi, goal, confirm)
				if topRung.Top ~= first.Top and topRung.Top ~= best.Top then
					topRung.Label = "the tier's top rung"
					none.Tried[#none.Tried + 1] = topRung
				end
				none.Best = best
				none.Confirmed = confirmedLevels(tierId, goal)
				return none
			end
			while c > lo and judge(tierId, c - 1, goal, confirm).Meets do
				c = c - 1
			end
			local pick = judge(tierId, c, goal, confirm)
			pick.Goal, pick.Pct, pick.SweepMeet, pick.SweepUnder = goal.Id, goal.Pct, sweepMeet, sweepUnder
			pick.Under = c > lo and judge(tierId, c - 1, goal, confirm) or false
			note(tierId, c, "pick " .. goal.Id)
			if pick.Under then
				note(tierId, c - 1, "under " .. goal.Id)
			end
			-- Does every rung of the sweep meet the goal? Then a pick at the tier's bottom is the tier's floor (for the
			-- reference species), not a threshold. The sweep's seeds alone do not say it (10 of 12 in eight is "83%" and
			-- cannot tell 70% from a failing rate): a sweep rung ABOVE the pick that is under a full score with the sweep's
			-- seeds, or fails with them, is run with the picked rungs' seeds first (SweepChecked). One that fails with those
			-- is a hole above the pick: named (NOT MONOTONE), and "every rung meets" is not said. The pick's own rung is the
			-- pick (already at the picked rungs' seeds); rungs under the pick keep the sweep's reading
			pick.SweepAllMeet = true
			pick.SweepChecked, pick.Holes = {}, {}
			for _, top in ipairs(sweep) do
				local j = judge(tierId, top, goal, n)
				if top == c then
					j = pick
				elseif top > c and not (j.Meets and j.Full) then
					j = judge(tierId, top, goal, confirm)
					if j.Meets then
						pick.SweepChecked[#pick.SweepChecked + 1] = j
					else
						pick.Holes[#pick.Holes + 1] = j
					end
				end
				pick.SweepAllMeet = pick.SweepAllMeet and j.Meets
				if not pick.SweepLeast or j.WorstPct < pick.SweepLeast.WorstPct then
					pick.SweepLeast = j
				end
			end
			return pick
		end

		-- the table -----------------------------------------------------------------------------------------------
		local function winsText(j)
			local parts = {}
			for _, boss in ipairs(bosses) do
				parts[#parts + 1] = fmt("%s %d/%d", L.BossShort[boss] or boss, j.Wins[boss], j.Seeds)
			end
			return table.concat(parts, "  ")
		end

		local function sortedRows(tierId)
			local sorted = {}
			for _, row in pairs(rows[tierId] or {}) do
				if row.Fought then
					sorted[#sorted + 1] = row
				end
			end
			table.sort(sorted, function(a, b)
				return a.Top > b.Top
			end)
			return sorted
		end

		local function tableText()
			local t = {}
			local function add(s)
				t[#t + 1] = s
			end
			add(fmt("C16 ladder: recommended power per fight tier (tools/sim_battle.lua, SIM_BATTLE=\"%s\")", args))
			if not res.official then
				add(fmt("TRIAL RUN (%s): not evidence for C16, no fixture written.", table.concat(trial, "; ")))
			end
			add(fmt("Seeds: a cell is seeds 1..N of SIM.raidCell (the default trainer): %d alone, %d in three, %d in eight; %d at the picked rungs.", seeds[1], seeds[3], seeds[8], confirm))
			add(fmt("Rungs: the tier's reference team (SIM.RaidTeams), only Level moved, every pet by the same number of levels inside the tier: the top, the reference, every %d levels down, the bottom; then one level at a time around each goal.", step))
			add(fmt("Goal A: eight teams win at least %d%% on EVERY boss. Goal B: three teams win at least %d%% on every boss.", L.Goals[1].Pct, L.Goals[2].Pct))
			add("Power = BattleCatalog.TeamPower. N = the power rounded UP to two significant digits. A % is wins / fights in whole percents, rounded down; worst = the boss the group wins least against.")
			local shorts = {}
			for _, boss in ipairs(bosses) do
				shorts[#shorts + 1] = fmt("%s = %s", L.BossShort[boss] or boss, boss)
			end
			add("Bosses: " .. table.concat(shorts, ", "))
			for _, tierId in ipairs(tiers) do
				local entry = res.tiers[tierId]
				if entry then
					local tier = BC.RaidTierById(tierId)
					local ref = {}
					for i, p in ipairs(SIM.RaidTeams[tierId]) do
						ref[i] = fmt("%s L%d%s%s", p.Key, p.Level, (p.Tier and p.Tier ~= "Normal") and (" " .. p.Tier) or "", (p.Evo and p.Evo > 0) and (" stage " .. p.Evo) or "")
					end
					add("")
					add(fmt("== %s (levels %d-%d, boss level %d; reference team: %s) ==", tierId, tier.Level[1], tier.Level[2], tier.BossLevel, table.concat(ref, ", ")))
					local head = fmt("  %-13s %7s %7s", "levels", "power", "N")
					for _, players in ipairs(L.Sizes) do
						head = head .. fmt(" | %-8s", L.SizeNames[players])
						for _, boss in ipairs(bosses) do
							head = head .. fmt(" %4s", L.BossShort[boss] or boss:sub(1, 2))
						end
						head = head .. " worst"
					end
					add(head .. " | rung")
					for _, row in ipairs(entry.rungs) do
						local line = fmt("  %-13s %7d %7d", "L" .. row.LevelsText, row.Power, row.N)
						for _, players in ipairs(L.Sizes) do
							line = line .. fmt(" | %-8s", "")
							local worst = 100
							for _, boss in ipairs(bosses) do
								local cell = row.Cells[boss][players]
								local p = floor(100 * cell.wins / max(1, cell.n))
								worst = min(worst, p)
								line = line .. fmt(" %3d%%", p)
							end
							line = line .. fmt(" %4d%%", worst)
						end
						local notes = {}
						if row.Top == tier.Level[2] then
							notes[#notes + 1] = "top"
						end
						if row.Top == refTopOf(tierId) then
							notes[#notes + 1] = "reference"
						end
						if row.Top == tier.Level[1] then
							notes[#notes + 1] = "bottom"
						end
						if row.Refined then
							notes[#notes + 1] = "one-level step"
						end
						for _, text in ipairs(row.Notes) do
							notes[#notes + 1] = text
						end
						add(line .. " | " .. table.concat(notes, ", "))
					end
					-- the game's own teams of the tier: the rungs above hold the species fixed, these rows do not
					local teamRows = entry.teams or {}
					if #teamRows > 0 then
						add(fmt("  The game's own teams in this tier (SIM.Stages, each in the fight tier of its highest pet; SIM.RaidBottom), %d seeds a boss:", confirm))
						local thead = fmt("  %-34s %7s", "team", "power")
						for _, goal in ipairs(L.Goals) do
							thead = thead .. fmt(" | %-8s", L.SizeNames[goal.Players])
							for _, boss in ipairs(bosses) do
								thead = thead .. fmt(" %4s", L.BossShort[boss] or boss:sub(1, 2))
							end
							thead = thead .. " worst"
						end
						add(thead .. " | pets")
						for _, trow in ipairs(teamRows) do
							local gt = trow.Team
							local name = gt.Kind == "stage" and (gt.Id .. " " .. gt.Name .. (gt.AlsoBottom and " (= the bottom edge)" or "")) or "Bottom (SIM.RaidBottom)"
							local line = fmt("  %-34s %7d", name, gt.Power)
							for _, goal in ipairs(L.Goals) do
								local j = trow.Goals[goal.Id]
								line = line .. fmt(" | %-8s", "")
								for _, boss in ipairs(bosses) do
									line = line .. fmt(" %3d%%", floor(100 * j.Wins[boss] / max(1, j.Seeds)))
								end
								line = line .. fmt(" %4d%%", j.WorstPct)
							end
							add(line .. " | " .. petsText(gt.Pets))
						end
					end
					for _, goal in ipairs(L.Goals) do
						local pick = entry.picks[goal.Id]
						local size = L.SizeNames[goal.Players]
						if pick.None then
							add(fmt("  Goal %s (%s, at least %d%% on every boss): NONE at any rung of the ladder (the reference species)", goal.Id, goal.Words, goal.Pct))
							if pick.Walked then
								add(fmt("      every level from L%d to L%d (%d levels) was run with %d seeds %s on every boss: none meets the goal", pick.Walked.From, pick.Walked.To, pick.Walked.Count, pick.Best.Seeds, size))
							end
							for _, j in ipairs(pick.Tried) do
								add(fmt("      %d seeds %s at L%s (%s): %s, worst %d%% (%s): does not meet", j.Seeds, size, table.concat(j.Levels, "/"), j.Label, winsText(j), j.WorstPct, j.WorstBoss))
							end
							-- which levels that rests on: never "no level of the tier" unless every level was run
							local ran = pick.Confirmed or {}
							local levelsInTier = tier.Level[2] - tier.Level[1] + 1
							if #ran >= levelsInTier then
								add(fmt("      levels run with %d seeds %s: every level of the tier (%d)", pick.Best.Seeds, size, levelsInTier))
							else
								local names = {}
								for i, top in ipairs(ran) do
									names[i] = "L" .. top
								end
								add(fmt("      levels run with %d seeds %s: %s (%d of the tier's %d levels); the other levels were not fought %s with %d seeds", pick.Best.Seeds, size, table.concat(names, ", "), #ran, levelsInTier, size, pick.Best.Seeds))
							end
							if pick.GameMeet and #pick.GameMeet > 0 then
								local met = {}
								for i, j in ipairs(pick.GameMeet) do
									met[i] = fmt("%s (power %d) MEETS goal %s with %d seeds %s (%s, worst %d%%)", j.Label, j.Power, goal.Id, j.Seeds, size, winsText(j), j.WorstPct)
								end
								add(fmt("      BUT of the game's own teams in this tier %s: `none` is true of the reference species only", table.concat(met, "; ")))
							elseif pick.GameMeet and #teamRows > 0 then
								add(fmt("      none of the game's own teams in this tier (%d) meets goal %s with %d seeds %s either", #teamRows, goal.Id, confirm, size))
							end
						else
							add(fmt("  Goal %s (%s, at least %d%% on every boss): L%s, power %d -> N = %d", goal.Id, goal.Words, goal.Pct, table.concat(pick.Levels, "/"), pick.Power, pick.N))
							add(fmt("      %d seeds %s at L%s (the picked rung): %s, worst %d%% (%s): meets", pick.Seeds, size, table.concat(pick.Levels, "/"), winsText(pick), pick.WorstPct, pick.WorstBoss))
							for _, j in ipairs(pick.SweepChecked) do
								add(fmt("      under a full score with the sweep's %d seeds, so run with %d: L%s: %s, worst %d%% (%s): meets", seeds[goal.Players], j.Seeds, table.concat(j.Levels, "/"), winsText(j), j.WorstPct, j.WorstBoss))
							end
							if pick.Under then
								add(fmt("      %d seeds %s at L%s (the rung under it, power %d): %s, worst %d%% (%s): does not meet", pick.Under.Seeds, size, table.concat(pick.Under.Levels, "/"), pick.Under.Power, winsText(pick.Under), pick.Under.WorstPct, pick.Under.WorstBoss))
							elseif pick.SweepAllMeet then
								add(fmt("      the picked rung is the tier's bottom and EVERY rung of the sweep meets the goal (the least: %d%% against %s at L%s, %d seeds):", pick.SweepLeast.WorstPct, pick.SweepLeast.WorstBoss, table.concat(pick.SweepLeast.Levels, "/"), pick.SweepLeast.Seeds))
								add(fmt("      the ladder found NO level inside the tier under which %s of the reference species fail: for those species N is the tier's floor and not a threshold.", goal.Words))
							else
								add("      the picked rung is the tier's bottom: there is no rung under it")
							end
							for _, hole in ipairs(pick.Holes) do
								add(fmt("      NOT MONOTONE: L%s above the pick (power %d) fails with %d seeds %s: %s, worst %d%% (%s)", table.concat(hole.Levels, "/"), hole.Power, hole.Seeds, size, winsText(hole), hole.WorstPct, hole.WorstBoss))
							end
							-- does N hold for the game's own teams at or above it?
							if pick.GameFail and #pick.GameFail > 0 then
								local failed = {}
								for i, j in ipairs(pick.GameFail) do
									failed[i] = fmt("%s (power %d) worst %d%% (%s)", j.Label, j.Power, j.WorstPct, j.WorstBoss)
								end
								add(fmt("      N DOES NOT HOLD for the game's own teams: %d of the %d at or above N = %d fail goal %s with %d seeds %s: %s.", #pick.GameFail, pick.GameAtOrAbove, pick.N, goal.Id, confirm, size, table.concat(failed, ", ")))
								add("      The pick is true of the reference species only: N is not a power at which the group the words name wins.")
							elseif pick.GameFail and pick.GameAtOrAbove > 0 then
								add(fmt("      the game's own teams at or above N = %d (%d of them) all meet goal %s with %d seeds %s", pick.N, pick.GameAtOrAbove, goal.Id, confirm, size))
							elseif pick.GameFail then
								add(fmt("      none of the game's own teams in this tier is at or above N = %d: N was not tried on a game team", pick.N))
							end
						end
					end
					-- alone: the owner's "solo barely possible"
					local bestCell, bestRow, bestBoss = -1, nil, nil
					for _, row in ipairs(entry.rungs) do
						for _, boss in ipairs(bosses) do
							local cell = row.Cells[boss][1]
							local p = floor(100 * cell.wins / max(1, cell.n))
							if p > bestCell then
								bestCell, bestRow, bestBoss = p, row, boss
							end
						end
					end
					if bestRow then
						add(fmt("  Alone: the most any rung wins against any one boss is %d%% (L%s against %s, %d seeds).", bestCell, bestRow.LevelsText, bestBoss, seeds[1]))
					end
				end
			end
			add("")
			add("== Candidates (N = the picked rung's power rounded up to two significant digits) ==")
			for _, tierId in ipairs(tiers) do
				local entry = res.tiers[tierId]
				if entry then
					local parts = {}
					for _, goal in ipairs(L.Goals) do
						local pick = entry.picks[goal.Id]
						local teamIds = {}
						for i, j in ipairs(pick.GameFail or pick.GameMeet or {}) do
							teamIds[i] = j.Id
						end
						if pick.None then
							parts[#parts + 1] = fmt("%s (party of %d, %d%%): none at the ladder's rungs (closest L%d: worst %d%% of %d)%s", goal.Id, goal.Players, goal.Pct, pick.Best.Top, pick.Best.WorstPct, pick.Best.Seeds, #teamIds > 0 and fmt(" [reference species only: a game team meets it: %s]", table.concat(teamIds, ", ")) or "")
						else
							parts[#parts + 1] = fmt("%s (party of %d, %d%%): N = %d (L%s, power %d, worst %d%% of %d)%s", goal.Id, goal.Players, goal.Pct, pick.N, table.concat(pick.Levels, "/"), pick.Power, pick.WorstPct, pick.Seeds, #teamIds > 0 and fmt(" [reference species only: %s at or above N fail]", table.concat(teamIds, ", ")) or "")
						end
					end
					add(fmt("  %-7s %s", tierId, table.concat(parts, " | ")))
				end
			end
			return table.concat(t, "\n") .. "\n"
		end

		-- the run ---------------------------------------------------------------------------------------------------
		say(fmt("C16 ladder (SIM_BATTLE=\"%s\"): %s; cells log %s", args, res.official and "official run" or ("TRIAL run: " .. table.concat(trial, "; ")), cellsPath))
		for _, tierId in ipairs(tiers) do
			local sweep = SIM.ladderRungs(tierId, step)
			for _, top in ipairs(sweep) do
				local row = sweepRow(tierId, top)
				row.Sweep = true
				say(fmt("  ladder %-7s L%-9s power %6d: fought (%d cells run, %d read from the log so far)", tierId, row.LevelsText, row.Power, res.cellsRun, res.cellsReused))
			end
			local picks = {}
			for _, goal in ipairs(L.Goals) do
				picks[goal.Id] = pickGoal(tierId, goal, sweep)
			end
			-- the game's own teams of the tier, with the picked rungs' seeds in each goal's group size on every boss
			local teamRows = {}
			for _, gt in ipairs(gameTeamsOf(tierId) or {}) do
				local trow = { Team = gt, Goals = {} }
				for _, goal in ipairs(L.Goals) do
					trow.Goals[goal.Id] = judgeTeam(tierId, gt, goal, confirm)
				end
				teamRows[#teamRows + 1] = trow
				say(fmt("  ladder %-7s %-10s power %6d: the game's own team fought (%d cells run, %d read from the log so far)", tierId, tostring(gt.Id), gt.Power, res.cellsRun, res.cellsReused))
			end
			-- a pick is flagged when a game team at or above its N fails the goal; a "none" when a game team meets it
			for _, goal in ipairs(L.Goals) do
				local pick = picks[goal.Id]
				if pick.None then
					pick.GameMeet = {}
					for _, trow in ipairs(teamRows) do
						if trow.Goals[goal.Id].Meets then
							pick.GameMeet[#pick.GameMeet + 1] = trow.Goals[goal.Id]
						end
					end
				else
					pick.GameFail, pick.GameAtOrAbove = {}, 0
					for _, trow in ipairs(teamRows) do
						if trow.Team.Power >= pick.N then
							pick.GameAtOrAbove = pick.GameAtOrAbove + 1
							if not trow.Goals[goal.Id].Meets then
								pick.GameFail[#pick.GameFail + 1] = trow.Goals[goal.Id]
							end
						end
					end
					pick.GameHold = #pick.GameFail == 0
				end
			end
			res.tiers[tierId] = { rungs = sortedRows(tierId), picks = picks, teams = teamRows }
			res.table = tableText()
			fs.write(tablePath, res.table)
			say(fmt("  ladder %-7s done: table written to %s", tierId, tablePath))
		end

		-- the fixture: an official run only -----------------------------------------------------------------------
		if res.official then
			local f = {}
			local function add(s)
				f[#f + 1] = s
			end
			local function quotedIds(judgements)
				local ids = {}
				for i, j in ipairs(judgements or {}) do
					ids[i] = fmt("%q", tostring(j.Id))
				end
				return table.concat(ids, ", ")
			end
			local function judged(j)
				local wins = {}
				for _, boss in ipairs(bosses) do
					wins[#wins + 1] = fmt("%s = %d", boss, j.Wins[boss])
				end
				return fmt("Top = %d, Levels = { %s }, Power = %d, Players = %d, Seeds = %d, WorstPct = %d, WorstBoss = %q, Wins = { %s }", j.Top, list(j.Levels), j.Power, j.Players, j.Seeds, j.WorstPct, j.WorstBoss, table.concat(wins, ", "))
			end
			add("-- tools/fixtures/c16_recommended.lua: WRITTEN BY tools/sim_battle.lua's opt-in ladder mode (SIM_BATTLE=\"ladder ...\"); never by hand.")
			add("-- held-calls PLAN.md section 4, C16 step 1: per fight tier the candidate \"Recommended power\" N of each goal the owner's")
			add("-- question Q4 offers, the rung it was measured on and the seeds. Goal A = a full party of eight wins at least 70% on")
			add("-- every boss; goal B = three teams win at least half on every boss (false = no RUNG OF THE LADDER meets it; Closest")
			add("-- says how far the best rung is; Confirmed = the levels that were run with Seeds, highest first: the other levels of")
			add("-- the tier were not; EveryLevelFrom / To: every level in that range was run with Seeds and none met the goal).")
			add("-- N = the rung's BattleCatalog.TeamPower rounded UP to two significant digits. Wins are out of")
			add("-- Seeds fights (seeds 1..Seeds of SIM.raidCell) in a group of Players. Bottom = the picked rung is the tier's bottom;")
			add("-- SweepAllMeet = every rung of the sweep meets the goal (with Bottom: for the reference species N is the tier's floor,")
			add("-- not a threshold); SweepChecked = the sweep rungs that were under a full score with the sweep's seeds and were run")
			add("-- with Seeds before that was said.")
			add("-- THE RUNGS HOLD THE SPECIES FIXED (the tier's reference team, only Level moved), so N is a number for those species.")
			add("-- GameTeams = the game's own teams of the tier (SIM.Stages in the fight tier of their highest pet; Kind \"bottom\" =")
			add("-- SIM.RaidBottom): their power and, per goal, the wins in that goal's group size. On a goal: GameTeamsHold = false")
			add("-- when a game team AT OR ABOVE N fails it (GameTeamsFail names them; GameTeamsAtOrAbove = how many were at or above")
			add("-- N, 0 = N was not tried on a game team). On a goal that is false: Closest.<goal>.GameTeamsMeet = the game teams that")
			add("-- DO meet it. ASK SIM.ladderNHolds(fixture, tier, goal) BEFORE TAKING AN N (hc_c16_recommended must): an N whose")
			add("-- GameTeamsHold is false is not a power at which the group the words name wins.")
			add("-- Fights: three recorded fights for the drift")
			add("-- pin, one a group size (SIM.ladderFight(Boss, Tier, Players, Seed, SIM.ladderTeam(Tier, Top)) -> Won, Seconds). The")
			add("-- proof itself is the ladder's table (C16_recommended_table.txt) and its stamped log. A balance change: run the ladder again.")
			add(fmt("-- This file's cells: fought in the run that wrote it: %d; cells read from the log: %d (a log line is read only", res.cellsRun, res.cellsReused))
			add("-- under the same tier numbers, BossRules and boss numbers; after any other balance change delete the log first).")
			add("return {")
			add(fmt("\tCommand = %q,", args))
			add(fmt("\tStep = %d,", step))
			add(fmt("\tSeeds = { Alone = %d, Three = %d, Eight = %d, Confirm = %d, First = 1 },", seeds[1], seeds[3], seeds[8], confirm))
			add(fmt("\tCells = { Fought = %d, FromLog = %d },", res.cellsRun, res.cellsReused))
			local quoted = {}
			for i, boss in ipairs(bosses) do
				quoted[i] = fmt("%q", boss)
			end
			add(fmt("\tBosses = { %s },", table.concat(quoted, ", ")))
			add("\tGoals = {")
			for _, goal in ipairs(L.Goals) do
				add(fmt("\t\t%s = { Players = %d, Pct = %d },", goal.Id, goal.Players, goal.Pct))
			end
			add("\t},")
			quoted = {}
			for i, tierId in ipairs(tiers) do
				quoted[i] = fmt("%q", tierId)
			end
			add(fmt("\tTierOrder = { %s },", table.concat(quoted, ", ")))
			add("\tTiers = {")
			for _, tierId in ipairs(tiers) do
				local tier = BC.RaidTierById(tierId)
				local entry = res.tiers[tierId]
				local refRow = rowOf(tierId, min(tier.Level[2], max(tier.Level[1], refTopOf(tierId))))
				add(fmt("\t\t%s = {", tierId))
				add(fmt("\t\t\tLevel = { %d, %d },", tier.Level[1], tier.Level[2]))
				add(fmt("\t\t\tReference = { Top = %d, Levels = { %s }, Power = %d },", refRow.Top, list(refRow.Levels), refRow.Power))
				local closest = {}
				for _, goal in ipairs(L.Goals) do
					local pick = entry.picks[goal.Id]
					if pick.None then
						add(fmt("\t\t\t%s = false,", goal.Id))
						closest[#closest + 1] = fmt("\t\t\t\t%s = { %s%s, Confirmed = { %s }, GameTeamsMeet = { %s } },", goal.Id, judged(pick.Best), pick.Walked and fmt(", EveryLevelFrom = %d, EveryLevelTo = %d", pick.Walked.From, pick.Walked.To) or "", list(pick.Confirmed or {}), quotedIds(pick.GameMeet))
					else
						add(fmt("\t\t\t%s = {", goal.Id))
						add(fmt("\t\t\t\tN = %d, %s,", pick.N, judged(pick)))
						add(fmt("\t\t\t\tGameTeamsHold = %s, GameTeamsAtOrAbove = %d, GameTeamsFail = { %s },", tostring(pick.GameHold == true), pick.GameAtOrAbove or 0, quotedIds(pick.GameFail)))
						add(fmt("\t\t\t\tBottom = %s, SweepAllMeet = %s,", tostring(pick.Under == false), tostring(pick.SweepAllMeet)))
						if #pick.SweepChecked > 0 then
							add("\t\t\t\tSweepChecked = {")
							for _, j in ipairs(pick.SweepChecked) do
								add(fmt("\t\t\t\t\t{ %s },", judged(j)))
							end
							add("\t\t\t\t},")
						else
							add("\t\t\t\tSweepChecked = {},")
						end
						if pick.Under then
							add(fmt("\t\t\t\tUnder = { %s },", judged(pick.Under)))
						else
							add("\t\t\t\tUnder = false,")
						end
						if #pick.Holes > 0 then
							add("\t\t\t\tHoles = {")
							for _, hole in ipairs(pick.Holes) do
								add(fmt("\t\t\t\t\t{ %s },", judged(hole)))
							end
							add("\t\t\t\t},")
						else
							add("\t\t\t\tHoles = {},")
						end
						add("\t\t\t},")
					end
				end
				if #closest > 0 then
					add("\t\t\tClosest = {")
					for _, line in ipairs(closest) do
						add(line)
					end
					add("\t\t\t},")
				end
				add("\t\t\tGameTeams = {")
				for _, trow in ipairs(entry.teams or {}) do
					local gt = trow.Team
					local goals = {}
					for _, goal in ipairs(L.Goals) do
						local j = trow.Goals[goal.Id]
						local wins = {}
						for _, boss in ipairs(bosses) do
							wins[#wins + 1] = fmt("%s = %d", boss, j.Wins[boss])
						end
						goals[#goals + 1] = fmt("\t\t\t\t\t%s = { Players = %d, Seeds = %d, Meets = %s, WorstPct = %d, WorstBoss = %q, Wins = { %s } },", goal.Id, j.Players, j.Seeds, tostring(j.Meets), j.WorstPct, j.WorstBoss, table.concat(wins, ", "))
					end
					add(fmt("\t\t\t\t{ Id = %q, Name = %q, Kind = %q, AlsoBottom = %s, Power = %d, Pets = %q,", tostring(gt.Id), tostring(gt.Name), tostring(gt.Kind), tostring(gt.AlsoBottom == true), gt.Power, petsText(gt.Pets)))
					for _, line in ipairs(goals) do
						add(line)
					end
					add("\t\t\t\t},")
				end
				add("\t\t\t},")
				add("\t\t},")
			end
			add("\t},")
			-- the drift pin's fights: the first tier, goal A's rung (the reference rung when A has none), one fight a group
			-- size (alone, in three, in eight: a lone team's hits, the group line and the full party each have one), three bosses
			local pinTier = tiers[1]
			local pinPick = res.tiers[pinTier].picks[L.Goals[1].Id]
			local pinRow = rowOf(pinTier, pinPick.None and refTopOf(pinTier) or pinPick.Top)
			add("\tFights = {")
			for i, players in ipairs(L.Sizes) do
				local boss = bosses[(i - 1) % #bosses + 1]
				local won, seconds = fight(boss, pinTier, players, i, pinRow.Pets)
				res.fights = res.fights + 1
				add(fmt("\t\t{ Tier = %q, Top = %d, Levels = { %s }, Players = %d, Boss = %q, Seed = %d, Won = %s, Seconds = %.1f },", pinTier, pinRow.Top, list(pinRow.Levels), players, boss, i, tostring(won), seconds))
			end
			add("\t},")
			add("}")
			res.fixture = table.concat(f, "\n") .. "\n"
			fs.write(fixturePath, res.fixture)
			say("  ladder: fixture written to " .. fixturePath)
		else
			say("  ladder: TRIAL run, no fixture written (" .. table.concat(trial, "; ") .. ")")
		end
		say("")
		for line in (res.table or ""):gmatch("([^\n]*)\n") do
			say(line)
		end
		say(fmt("ladder: %d cells fought, %d cells read from the log, %d fights in this run", res.cellsRun, res.cellsReused, res.fights))
		res.ok = true
		return res
	end
end

----------------------------------------------------------------------
-- Main
----------------------------------------------------------------------
function SIM.main(argString)
	local opts = parseArgs(argString)
	if opts.ladder then -- the opt-in ladder mode and nothing else (no report, no section, no target)
		opts.args = tostring(argString or "")
		local res = SIM.raidLadder(opts)
		return res.ok, res
	end
	if opts.seeds == nil then
		opts.seeds = opts.quick and 24 or 64
	end
	XP_MULT = opts.xpmult or 1
	out(fmt("Nimbus Climb battle balance report (%s, %d seeds per matchup%s)", opts.quick and "quick" or "full", opts.seeds, XP_MULT ~= 1 and fmt(", XP x%g", XP_MULT) or ""))
	local started = clock()
	for _, name in ipairs(order) do
		if not opts.only or opts.only[name] then
			local t0 = clock()
			local ok, err = pcall(sections[name], opts)
			if not ok then
				out("  section " .. name .. " crashed: " .. tostring(err))
				target("section " .. name .. " runs", false, tostring(err))
			end
			if opts.verbose then
				out(fmt("  (%.1f s)", clock() - t0))
			end
		end
	end
	local met = 0
	for _, t in ipairs(targets) do
		if t.ok then
			met = met + 1
		end
	end
	out("")
	out(fmt("SUMMARY: %d of %d targets met (%.0f s)", met, #targets, clock() - started))
	for _, t in ipairs(targets) do
		if not t.ok then
			out("  MISS " .. t.name .. (t.detail ~= "" and (": " .. t.detail) or ""))
		end
	end
	return met == #targets, targets, lines
end

SIM.sections = sections
SIM.order = order
SIM.targets = targets
SIM.Player = Player
SIM.team = team
SIM.pet = pet
SIM.npcOf = npcOf
SIM.powerOf = powerOf
SIM.series = series
SIM.starters = starters
SIM.trained = trained
SIM.ranks = ranks
SIM.median = median
SIM.parseArgs = parseArgs

-- The command line's entry: what this file runs when it is not loaded as a library. SIM.main's own returns, except
-- that a ladder run that did not run (REFUSED: no out=, an unknown tier or boss) is an ERROR, so the process ends
-- non-zero and tools/hc_run.py never stamps a run that fought nothing "exit=0 status=ok". The report is not touched.
function SIM.cli(argString)
	local ok, a, b = SIM.main(argString)
	if parseArgs(argString).ladder and ok ~= true then
		error("sim_battle ladder: refused, nothing was fought (the REFUSED line above says why)", 0)
	end
	return ok, a, b
end

if SIM_BATTLE_LIBRARY then
	return SIM
end

return SIM.cli(os.getenv and os.getenv("SIM_BATTLE") or SIM_BATTLE_ARGS or "")
