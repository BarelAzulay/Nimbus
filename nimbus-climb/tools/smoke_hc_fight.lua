-- smoke_hc_fight.lua: the held-calls lane `hc-fight` (C21, TOASTFIGHT, I11, I3, I16; wave 1b, .superpowers/held-calls/PLAN.md section 4).
-- Both worlds (ARGS.context picks the half; the phone world loads the client half); registered on its own hc(...) line in
-- tools/smoke.py. STAGE S (the server halves of C21 and I3; the lane note: docs/superpowers/plans/2026-11-29-hc-fight-stage-s-note.md)
-- owns the three server scenarios below; stage C (the cards, TOASTFIGHT, I11, I3's row, I16) adds its client scenarios in its
-- own first commit.
--   hc_c21_quiet_rounds   C21, server half (red on the base). The Ring: a won round whose three pets level up sends no toast
--                         at all and Rewards.LevelUps = 3; the LEAVE press after round 3 sends Rewards.Run.Ups = three
--                         { Name, Level, Ready } (Ready only on the pet that reached its evolve level; the End under 1 KB with
--                         the catalog's three longest names); a run lost by a wipe and a run that fainted send Rewards.Pets
--                         with Ready on that pet's row, no Run.Ups beside it, no run-over toast and no "team fainted" toast; a
--                         LEAVE press in a round sends no run-over toast; a climber the SERVER found away from the ring (ran
--                         off between two rounds, ran off in a round) keeps it. The Dungeon: a cleared room and a lost room
--                         send no level-up toast, the cleared / quit End carries Ups, a lost floor's End.Pets carries Ready
--                         (no Ups beside Pets: DungeonState stays under 1 KB), no first-clear toast where the End card says
--                         it. Kept: a raid's, a duel's and a Food Machine feed's level-up toast, a refused TeamSet's refusal;
--                         gone: "Team N saved."
--   hc_i3_live_share      I3, server half (red on the base). A 3-player raid: every fighter gets BattleState "Share"
--                         { Share } at most once a second, its own share by the sim's rule (team damage / the damage of every
--                         player team of side 1, leavers counted, to 0.001), the three sum to 1; a spectator gets none; a
--                         leaver gets none after leaving and the others' shares still count the leaver's damage; no Share is
--                         over 40 B or carries anything but Share / Final; the last Share comes before the End and equals the
--                         share the rewards are paid by, exactly (Rewards.Share; with BattleService.PayRaidRewards = false:
--                         the result's Shares, the number EventService's payer reads). The win toast names the top raider
--                         still in and that raider's own paid percent, in an eight-raider fight too (where the boards' list,
--                         cut to five, would give a higher number); one raider: no "Top damage" part.
--   hc_pay_same           the money check of stage S (GREEN on the base by design: PLAN section 1). A ring run of ten rounds
--                         (the boss round's tokens) ended by LEAVE, a ring run lost in round 2, a dungeon floor with its
--                         first clear and its chest, a lost dungeon room, a 3-player raid and a duel pay every player exactly
--                         the Cash, Tokens, Gems, XP and levels in PAY_RECORD, recorded on the lane's base (held-calls
--                         dab6f662) before the first src edit; the record with one number changed makes the same comparison
--                         fail. KEPT_BYTES: the functions the note says are called and never edited (the raid and duel
--                         payers, payOnce, RaidTier, the sim's result builder, EventService's payer, PetCareService's inner
--                         grantXp, the catalog's reward tables) are byte-identical to the base.
-- Plain Lua 5.1 syntax only. Deterministic: the mock clock, fixed user ids, BattleService's rng pinned for every paid part.

local function serverScenarios()
	local K = _G.K
	local T = K.T
	local guarded = K.guarded
	local advance = K.advance
	local fmt = string.format
	local floor = math.floor
	local S = {}

	local ALLOWED_WARNINGS = { "[BattleService]", "[DataService]", "[TycoonService]", "[PetCareService]", "[MeshLibrary]", "[DungeonService]", "[EventService]" }
	local LONG = { "starlight_unicorn", "frostling_penguin", "obsidian_phoenix" } -- the catalog's three longest names; the Rare evolves once, at 20
	local COMMON = { "pebble_pup", "honey_bunny", "puddle_frog" }
	local RING_SEED, RAID_SEED = 20261129, 20261130

	local function req(path)
		local inst = K.moduleInstance(path)
		if not inst then
			return nil
		end
		local ok, m = pcall(require, inst)
		if ok and type(m) == "table" then
			return m
		end
		return nil
	end

	local function BS() return req("server/Services/BattleService") end
	local function DS() return req("server/Services/DataService") end
	local function ES() return req("server/Services/EventService") end
	local function AB() return req("server/Services/ArenaBuilder") end
	local function TY() return req("server/Services/TycoonService") end
	local function CARE() return req("server/Services/PetCareService") end
	local function DGS() return req("server/Services/DungeonService") end
	local function DGB() return req("server/Services/DungeonBuilder") end
	local function BC() return req("shared/BattleCatalog") end
	local function TC() return req("shared/TycoonCatalog") end
	local function PC() return req("shared/PetCatalog") end

	-- BattleService's St (white-box, tests only: an upvalue of IsInBattle)
	local function svcState()
		local f = BS() and BS().IsInBattle
		if type(f) ~= "function" then
			return nil
		end
		for i = 1, 80 do
			local name, v = debug.getupvalue(f, i)
			if not name then
				break
			end
			if name == "St" and type(v) == "table" and type(v.battles) == "table" then
				return v
			end
		end
		return nil
	end

	local function ready(label)
		if not K.needBoot() then
			return false
		end
		if not BS() or not DS() or not ES() or not AB() or not TY() or not CARE() or not DGS() or not DGB() or not BC() or not TC() or not PC() or not svcState() then
			T.fail(label .. ": skipped, a service or a shared module did not load")
			return false
		end
		if not AB().GetInfo() or not DGB().GetInfo() then
			T.fail(label .. ": skipped, no arena or no dungeon in this build")
			return false
		end
		return true
	end

	------------------------------------------------------------------------------------------------
	-- players, pets, wallets
	------------------------------------------------------------------------------------------------
	local function xpFor(level, short)
		return short and math.max(0, TC().XpToNext(level) - short) or 0
	end

	-- a pet's level, with `short` XP missing to the next one (nil: 0 XP)
	local function setPet(p, id, level, short)
		local prof = DS().GetProfile(p)
		prof.Pets[id] = prof.Pets[id] or 1
		prof.PetLevels[id] = { Level = level, Xp = xpFor(level, short) }
		DS().MarkDirty(p)
	end

	-- a player whose team 1 is exactly `pets` = { { id, level, short }... }
	local function newPlayer(name, userId, pets)
		local p = Mock.AddPlayer(name, userId)
		advance(1.0)
		local ids = {}
		for i, row in ipairs(pets) do
			setPet(p, row[1], row[2], row[3])
			ids[i] = row[1]
		end
		local ok, why = DS().SetTeam(p, 1, ids)
		if not ok then
			T.fail("(setup) SetTeam for " .. name .. " failed", tostring(why))
		end
		return p
	end

	local function levelOf(p, id)
		local level, xp = DS().GetPetLevel(p, id)
		return level, xp
	end

	local function wallet(p)
		return { Cash = DS().GetCash(p), Tokens = DS().GetTokens(p), Gems = DS().GetGems(p) }
	end

	local function claimHome(p)
		local SS = req("server/Services/SpotService")
		local spots = (K.W.lobbyInfo and K.W.lobbyInfo.Spots) or {}
		for i = 1, K.config().Lobby.SpotCount do
			if spots[i] and not (SS and SS.GetOwner(i)) and TY().Claim(p, i) then
				advance(0.6)
				return i
			end
		end
		return nil
	end

	local function nameOf(id)
		local def = PC().Get(id)
		return def and (def.DisplayName or def.Name) or id
	end

	local function shownName(p)
		local n = p.DisplayName
		if type(n) ~= "string" or n == "" then
			n = p.Name
		end
		return n
	end

	------------------------------------------------------------------------------------------------
	-- the remote log
	------------------------------------------------------------------------------------------------
	-- BattleState messages of one kind to `p` after `mark`: { { payload, time, index, id }... }
	local function msgs(p, kind, mark)
		local out = {}
		local log = Mock.RemoteLog
		for i = (mark or 0) + 1, #log do
			local e = log[i]
			if e.remote == "BattleState" and e.kind == "client" and e.userId == p.UserId and e.args[1] == kind then
				out[#out + 1] = { payload = e.args[2], time = e.time, index = i, id = e.args[3] }
			end
		end
		return out
	end

	local function lastMsg(p, kind, mark)
		local list = msgs(p, kind, mark)
		local e = list[#list]
		return e and e.payload or nil, e
	end

	-- the side toasts `p` got after `mark`
	local function notes(p, mark)
		local out = {}
		for _, e in ipairs(K.remotesFor("Notify", p.UserId, mark or 0)) do
			out[#out + 1] = tostring(e.args[1])
		end
		return out
	end

	local function noted(p, needle, mark)
		local n, first = 0, nil
		for _, text in ipairs(notes(p, mark)) do
			if text:find(needle, 1, true) then
				n = n + 1
				first = first or text
			end
		end
		return n, first
	end

	local function dstates(p, kind, mark)
		local out = {}
		for _, e in ipairs(K.remotesFor("DungeonState", p.UserId, mark or 0)) do
			if e.args[1] == kind then
				out[#out + 1] = e.args[2]
			end
		end
		return out
	end

	local function joined(list)
		return table.concat(list, " | ")
	end

	local function find(rows, id)
		for _, row in ipairs(type(rows) == "table" and rows or {}) do
			if row.PetId == id or row.Key == id then
				return row
			end
		end
		return nil
	end

	local function findName(rows, name)
		for _, row in ipairs(type(rows) == "table" and rows or {}) do
			if row.Name == name then
				return row
			end
		end
		return nil
	end

	------------------------------------------------------------------------------------------------
	-- the Champion Ring (white-box ends, as tools/smoke_tb_loss.lua does them)
	------------------------------------------------------------------------------------------------
	local function battleOf(p)
		local St = svcState()
		local id = p:GetAttribute("InBattle")
		return St and type(id) == "string" and St.battles[id] or nil
	end

	local function toRing(p)
		local portal = workspace:FindFirstChild("Portal_Ring", true)
		local pos = portal and (portal:IsA("BasePart") and portal.Position or portal:GetPivot().Position)
		if pos then
			Mock.Teleport(p, CFrame.new(pos + Vector3.new(0, 3, 6)))
			advance(0.05)
		end
		return pos ~= nil
	end

	local function toLobby(p)
		Mock.Teleport(p, CFrame.new(K.config().Lobby.Origin + Vector3.new(10, 4, 10)))
		advance(0.05)
	end

	-- the champion cannot be hurt and does not hurt
	local function stall(b)
		for _, u in ipairs(b.Sim.units) do
			if u.side == 2 then
				u.maxHp, u.hp, u.hit = 1e9, 1e9, 0
			end
		end
	end

	local function knockOut(b, side)
		for _, u in ipairs(b.Sim.units) do
			if u.side == side then
				u.hp = 0
				u.alive = false
				u.state = 5
			end
		end
	end

	-- the round is won with nobody left standing (the run ends "Fainted" between two rounds)
	local function winFainted(b, p)
		local team = b.Sim.teamByOwner[p.UserId]
		for _, u in ipairs(team and team.units or {}) do
			u.hp = 0
		end
		knockOut(b, 2)
	end

	-- starts a run at the portal; -> true when round 1 runs
	local function startRing(p, label)
		toRing(p)
		local ok, id = BS().StartRing(p)
		advance(0.5) -- the round's Start and the run's start toast are out
		local b = battleOf(p)
		return T.check(ok == true and b ~= nil and b.Mode == "Ring", label .. ": (setup) the ring run starts", tostring(id)), b
	end

	-- waits for the run's round `round`, knocks the champion out and lets the End go out (`settle` s into the intermission);
	-- -> the round's End payload, the log mark taken just before the knock-out
	local function winRound(p, round, settle)
		local t0 = Mock.Clock.now
		local b = battleOf(p)
		while not (b and b.Round == round and b.State == "Running") and Mock.Clock.now - t0 < 8 do
			advance(0.1)
			b = battleOf(p)
		end
		if not (b and b.Round == round and b.State == "Running") then
			T.fail("(setup) round " .. round .. " of " .. p.Name .. " never started", tostring(b and b.Round))
			return nil, K.logSize()
		end
		advance(0.3) -- the round's Start is out
		local mark = K.logSize()
		knockOut(b, 2)
		advance(settle or 0.6)
		local won = nil
		for _, e in ipairs(msgs(p, "End", mark)) do
			if type(e.payload.Rewards) == "table" and e.payload.Rewards.Round == round and e.payload.Rewards.Final ~= true then
				won = e.payload
			end
		end
		return won, mark
	end

	-- the run is over and the climber released (RETURN_DELAY 4 s)
	local function afterRun(p)
		advance(5)
		if p:GetAttribute("InBattle") ~= nil then
			BS().Forfeit(p)
			advance(5)
		end
	end

	------------------------------------------------------------------------------------------------
	-- raids (as tools/smoke_raid_service.lua sets them up)
	------------------------------------------------------------------------------------------------
	local raidNow = 5000
	local fakeGate = false

	local function arenaInfo()
		return AB().GetInfo()
	end

	local function toArena(p, dx, dz)
		Mock.Teleport(p, arenaInfo().Spawn * CFrame.new(dx or 0, 0, dz or 0))
		advance(0.05)
	end

	local function raidSetUp(now)
		local bs = BS()
		local St = svcState()
		bs.EndRaids("Ended")
		advance(0.2)
		local info = arenaInfo()
		fakeGate = false
		if not info.Gate then
			fakeGate = true
			info.Gate = { CFrame = info.Floor.CFrame * CFrame.new(0, 0, 78), Size = Vector3.new(11, 8, 6), Return = info.Floor.CFrame * CFrame.new(0, 3, 68) }
		end
		if not St.arenaInfo.Gate then
			St.arenaInfo.Gate = info.Gate
		end
		raidNow = now or 5000
		bs.Debug = { RaidNow = function()
			return raidNow
		end }
		bs.SetDoubleRewards(false)
		ES().StartNow("BossRaid", BC().BossOrder[1])
		advance(0.1)
		for tier in pairs(St.raidClosed) do
			St.raidClosed[tier] = nil
		end
		St.raidFloorHiddenUntil = nil
	end

	local function raidTearDown()
		local bs = BS()
		local St = svcState()
		bs.EndRaids("Ended")
		advance(0.2)
		bs.Debug = nil
		bs.PayRaidRewards = true
		bs.SetDoubleRewards(nil)
		if fakeGate then
			arenaInfo().Gate = nil
			St.arenaInfo.Gate = nil
			fakeGate = false
		end
		advance(5)
		for tier in pairs(St.raidClosed) do
			St.raidClosed[tier] = nil
		end
		St.raidFloorHiddenUntil = nil
	end

	local function simTeam(battleId, p)
		local b = svcState().battles[battleId]
		return b and b.Sim.teamByOwner[p.UserId] or nil, b
	end

	-- no pet of this team swings any more (its damage stays what it is)
	local function holdAttacks(battleId, p)
		local team = simTeam(battleId, p)
		for _, u in ipairs(team and team.units or {}) do
			u.nextAttack = math.huge
		end
	end

	local function setDamage(battleId, p, damage)
		local team = simTeam(battleId, p)
		if team then
			team.damage = damage
		end
	end

	-- the boss falls on the next step; nobody's damage is touched
	local function killBoss(battleId)
		local b = svcState().battles[battleId]
		if b and b.Sim.boss then
			b.Sim.boss.hp = 0
			b.Sim.boss.alive = false
		end
		return b ~= nil
	end

	local function round3(x)
		return floor(x * 1000 + 0.5) / 1000
	end

	-- the sim's own share rule, read off the live teams (BattleSim's result code: team.damage / the damage of side 1's
	-- player teams, a leaver's damage included)
	local function simShares(battleId)
		local b = svcState().battles[battleId]
		local out, total = {}, 0
		for _, team in ipairs(b and b.Sim.teams or {}) do
			if team.player and team.side == 1 then
				total = total + team.damage
			end
		end
		for _, team in ipairs(b and b.Sim.teams or {}) do
			if team.player and team.side == 1 then
				out[team.owner] = total > 0 and team.damage / total or 0
			end
		end
		return out, total
	end

	-- every battle's result by its id, from BattleEnded; the scenario wrapper disconnects it
	local watching = {}
	local function watchEnded()
		local list = {}
		watching[#watching + 1] = BS().BattleEnded:Connect(function(id, result)
			list[id] = result
		end)
		return list
	end

	------------------------------------------------------------------------------------------------
	-- the dungeon (white-box room ends, as tools/smoke_p5_dungeon.lua's p5dgn_loot pays them)
	------------------------------------------------------------------------------------------------
	local function startSolo(p, floorIndex)
		local info = DGB().GetInfo()
		local pad = info and (info.Pad or info.PromptPart)
		if pad then
			Mock.Teleport(p, CFrame.new(pad.Position + Vector3.new(0, 3.5, 0)))
		end
		advance(0.05)
		Mock.FromClient(K.remoteFolder():FindFirstChild("DungeonRequest"), p, "Solo", floorIndex or 1)
		advance(0.05)
		local run = DGS().St.runOf[p]
		if run then
			advance(0.6) -- the entrance cover, then the hall
			run.Waves = 2
			run.Seed = 4242
		end
		return run
	end

	local function roomEnds(run, room, reason, uid)
		run.Room = room
		run.State = "Fight"
		run.Battle = nil
		local result = { Reason = reason, Duration = reason == "Cleared" and 30 or 25, Fighters = { uid }, Damage = {}, Hp = { [2] = reason == "Cleared" and 0 or 0.9 } }
		DGS().Dg.onRoomEnd(run, result, nil)
		advance(0.1)
	end

	local function endDungeons()
		local dgs = DGS()
		for _, id in ipairs({ unpack(dgs.St.runOrder) }) do
			local run = dgs.St.runs[id]
			if run then
				dgs.Dg.endRun(run, false, "Abandoned", true)
			end
		end
		dgs.SetClosing(false)
		advance(0.2)
	end

	------------------------------------------------------------------------------------------------
	-- every scenario: its players out again, the services as they were, whatever failed
	------------------------------------------------------------------------------------------------
	-- the BattleState traffic of these fights stays out of the client replay log (thousands of snapshots), as the ring's
	-- and the dungeon's smoke files keep theirs; Mock.RemoteLog, which the checks read, still holds every message
	local savedHook = nil
	local function quietReplication()
		if savedHook == nil and Mock._onRemote then
			savedHook = Mock._onRemote
			Mock._onRemote = function(entry)
				if entry.remote ~= "BattleState" then
					savedHook(entry)
				end
			end
		end
	end
	local function loudReplication()
		if savedHook then
			Mock._onRemote = savedHook
			savedHook = nil
		end
	end

	local function scenario(name, fn)
		return guarded(name, function()
			if not ready(name) then
				return
			end
			local bs, St = BS(), svcState()
			local rng0 = St.rng
			local players = {}
			local function add(p)
				players[#players + 1] = p
				return p
			end
			quietReplication()
			local ok, err = pcall(fn, add)
			for _, conn in ipairs(watching) do
				pcall(conn.Disconnect, conn)
			end
			watching = {}
			pcall(endDungeons)
			for _, p in ipairs(players) do
				if p.Parent and bs.IsInBattle(p) then
					pcall(bs.Forfeit, p)
				end
			end
			pcall(raidTearDown)
			St.rng = rng0
			bs.Debug = nil
			bs.PayRaidRewards = true
			bs.SetDoubleRewards(nil)
			bs.SetClosing(false)
			K.removePlayers(players)
			advance(5)
			for _, p in ipairs(players) do
				St.ringBoard[p.UserId] = nil
			end
			loudReplication()
			if not ok then
				error(err, 0)
			end
			K.flushErrors(name)
			K.flushWarnings(name, ALLOWED_WARNINGS)
		end)
	end

	------------------------------------------------------------------------------------------------
	-- hc_c21_quiet_rounds
	------------------------------------------------------------------------------------------------
	S.hc_c21_quiet_rounds = scenario("hc_c21_quiet_rounds", function(add)
		local bs, data = BS(), DS()
		bs.SetDoubleRewards(false)

		-- A. the Ring: a quiet round, then Rewards.Run.Ups on the LEAVE press after round 3
		local a = add(newPlayer("HcQuietRing", 990201, { { LONG[1], 3, 1 }, { LONG[2], 19, 1 }, { LONG[3], 5, 1 } }))
		T.check(claimHome(a) ~= nil, "C21 ring: (setup) the climber claims a home")
		if startRing(a, "C21 ring") then
			local e1, mark1 = winRound(a, 1, 1.0)
			local rw1 = e1 and e1.Rewards or {}
			T.check(rw1.Won == true and rw1.Next == 2 and rw1.LevelUps == 3, "C21 ring: round 1 is won and its three pets level up: Rewards.LevelUps = 3",
				fmt("Won %s, Next %s, LevelUps %s", tostring(rw1.Won), tostring(rw1.Next), tostring(rw1.LevelUps)))
			local shown = notes(a, mark1)
			T.check(#shown == 0, "C21 ring: a won round sends no toast at all (no 'Round 1 won!', no 'reached Lv': the between-round card says it)", joined(shown))
			winRound(a, 2, 0.6)
			local _, mark3 = winRound(a, 3, 0.6)
			T.check(#notes(a, mark3) == 0, "C21 ring: ...round 3 neither", joined(notes(a, mark3)))
			local l1, l2, l3 = levelOf(a, LONG[1]), levelOf(a, LONG[2]), levelOf(a, LONG[3])
			T.check(l1 == 4 and l2 == 20 and l3 == 6, "C21 ring: (setup) after three rounds the pets stand at Lv 4, 20 and 6", fmt("%s / %s / %s", tostring(l1), tostring(l2), tostring(l3)))
			local markF = K.logSize()
			bs.Forfeit(a) -- the LEAVE press between two rounds
			advance(0.4)
			local eF = lastMsg(a, "End", markF)
			local rwF = eF and eF.Rewards or {}
			local run = type(rwF.Run) == "table" and rwF.Run or {}
			local ups = run.Ups
			T.check(rwF.Final == true and type(ups) == "table" and #ups == 3, "C21 ring: the run's last End carries Rewards.Run.Ups, one entry a pet that levelled (3)",
				fmt("Final %s, Ups %s", tostring(rwF.Final), type(ups) == "table" and tostring(#ups) or type(ups)))
			ups = type(ups) == "table" and ups or {}
			local u1, u2, u3 = ups[1] or {}, ups[2] or {}, ups[3] or {}
			T.check(u1.Name == nameOf(LONG[1]) and u1.Level == 4 and u2.Name == nameOf(LONG[2]) and u2.Level == 20 and u3.Name == nameOf(LONG[3]) and u3.Level == 6,
				"C21 ring: ...each { Name, Level }: the pet's name and its level when the run ended, in team order",
				fmt("%s %s | %s %s | %s %s", tostring(u1.Name), tostring(u1.Level), tostring(u2.Name), tostring(u2.Level), tostring(u3.Name), tostring(u3.Level)))
			T.check(u2.Ready == true and u1.Ready == nil and u3.Ready == nil, "C21 ring: ...Ready = true on the pet that reached its evolve level (Lv 20), absent on the others",
				fmt("%s / %s / %s", tostring(u1.Ready), tostring(u2.Ready), tostring(u3.Ready)))
			T.check(rwF.Pets == nil, "C21 ring: ...a LEAVE is no loss screen: no Rewards.Pets")
			local bytes = eF and bs.EstimateBytes(eF) or 0
			T.check(bytes > 0 and bytes < 1024, "C21 ring: that End, with the catalog's three longest names, is under 1 KB", bytes .. " B")
			T.info("*C21 sizes: the ring's last End after LEAVE is " .. bytes .. " B")
			T.check(noted(a, "Run over after round", markF) == 0, "C21 ring: the LEAVE press between two rounds sends no run-over toast (as before)")
			T.check(#msgs(a, "Share", 0) == 0, "I3: a ring run sends no Share (raids only)")
			afterRun(a)
		end

		-- B. a run lost by a wipe: the loss screen's rows carry Ready, no run-over toast
		setPet(a, LONG[2], 19, 1)
		local okB, bB = startRing(a, "C21 ring loss")
		if okB then
			stall(bB)
			advance(21)
			local markW = K.logSize()
			knockOut(bB, 1)
			advance(0.6)
			local eW = lastMsg(a, "End", markW)
			local rwW = eW and eW.Rewards or {}
			local third = BC().LossXp(BC().Ring.XpBase + BC().Ring.XpPerRound, 21, 0)
			T.check(eW ~= nil and eW.Reason == "Wipe" and rwW.Final == true and type(rwW.Pets) == "table" and #rwW.Pets == 3 and third > 0 and rwW.Xp == third,
				"C21 ring: (setup) round 1 lost by a wipe after 21 s: the loss third (" .. third .. " XP a pet) and the loss screen's three rows",
				eW and fmt("%s, Xp %s, Pets %s", tostring(eW.Reason), tostring(rwW.Xp), type(rwW.Pets) == "table" and tostring(#rwW.Pets) or "none") or "no End")
			local row = find(rwW.Pets, LONG[2]) or {}
			local r1, r3 = find(rwW.Pets, LONG[1]) or {}, find(rwW.Pets, LONG[3]) or {}
			T.check(row.Before == 19 and row.After == 20 and row.Ready == true, "C21 ring: a lost run's Rewards.Pets marks the pet that reached its evolve level: Ready = true",
				fmt("%s -> %s, Ready %s", tostring(row.Before), tostring(row.After), tostring(row.Ready)))
			T.check(r1.Ready == nil and r3.Ready == nil, "C21 ring: ...and no other row")
			T.check(type(rwW.Run) == "table" and rwW.Run.Ups == nil, "C21 ring: ...an End with Pets carries no Run.Ups (one list an End)")
			T.check(noted(a, "Run over after round", markW) == 0, "C21 ring: a lost run sends no run-over toast (the loss screen shows the run)", joined(notes(a, markW)))
			T.check(noted(a, "reached Lv", markW) == 0, "C21 ring: ...and no level-up toast for its loss XP", joined(notes(a, markW)))
			T.info("*C21 sizes: a lost ring run's last End (the loss rows) is " .. (eW and bs.EstimateBytes(eW) or 0) .. " B")
			afterRun(a)
		end

		-- C. a run that fainted between two rounds: no "team fainted" toast, no run-over toast
		setPet(a, LONG[2], 19, 1)
		local okC, bC = startRing(a, "C21 ring fainted")
		if okC then
			local markN = K.logSize()
			winFainted(bC, a)
			advance(0.6)
			local eN = lastMsg(a, "End", markN)
			local rwN = eN and eN.Rewards or {}
			T.check(eN ~= nil and eN.Reason == "Fainted" and rwN.Final == true and type(rwN.Pets) == "table" and #rwN.Pets == 3, "C21 ring: (setup) round 1 won with nobody left standing: the run ends Fainted with its loss rows",
				eN and tostring(eN.Reason) or "no End")
			local row = find(rwN.Pets, LONG[2]) or {}
			local plain = find(rwN.Pets, LONG[1]) or {}
			T.check(row.After == 20 and row.Ready == true, "C21 ring: the fainted run's Rewards.Pets carries Ready for the pet the won round took to Lv 20", fmt("%s, Ready %s", tostring(row.After), tostring(row.Ready)))
			T.check((plain.After or 0) > (plain.Before or 0) and plain.Ready == nil, "C21 ring: ...a pet that levelled and cannot evolve yet has no Ready",
				fmt("%s -> %s, Ready %s", tostring(plain.Before), tostring(plain.After), tostring(plain.Ready)))
			T.check(noted(a, "whole team fainted", markN) == 0, "C21 ring: no 'Your whole team fainted' toast where the loss screen says it", joined(notes(a, markN)))
			T.check(noted(a, "Run over after round", markN) == 0, "C21 ring: ...and no run-over toast", joined(notes(a, markN)))
			afterRun(a)
		end

		-- D. the "card shown" rule: a LEAVE press in a round is quiet; a climber the server found away keeps the toast
		local okD, bD = startRing(a, "C21 ring leave")
		if okD then
			stall(bD)
			local markP = K.logSize()
			bs.Forfeit(a)
			advance(0.6)
			local eP = lastMsg(a, "End", markP)
			T.check(eP ~= nil and type(eP.Rewards) == "table" and eP.Rewards.Final == true and eP.Rewards.Pets == nil, "C21 ring: (setup) LEAVE in a round: the run's last End (the RUN OVER card)", eP and tostring(eP.Reason) or "no End")
			T.check(noted(a, "Run over after round", markP) == 0, "C21 ring: a LEAVE press in a round sends no run-over toast (the RUN OVER card shows the run)", joined(notes(a, markP)))
			T.check(noted(a, "You left the Champion Ring", markP) == 1, "C21 ring: ...the 'You left the Champion Ring.' toast stays", joined(notes(a, markP)))
			afterRun(a)
		end
		if startRing(a, "C21 ring away") then
			winRound(a, 1, 0.3)
			local markL = K.logSize()
			toLobby(a) -- runs off between two rounds: the server's presence check ends the run
			advance(1.8)
			local eL = lastMsg(a, "End", markL)
			T.check(eL ~= nil and eL.Reason == "Left" and type(eL.Rewards) == "table" and eL.Rewards.Final == true, "C21 ring: (setup) a climber who ran off between two rounds: the run ends Left", eL and tostring(eL.Reason) or "no End")
			T.check(noted(a, "Run over after round 1: 1 win", markL) == 1, "C21 ring: a climber the server found away from the ring keeps the run-over toast (between two rounds)", joined(notes(a, markL)))
			afterRun(a)
		end
		local okM, bM = startRing(a, "C21 ring away in a round")
		if okM then
			stall(bM)
			local markM = K.logSize()
			toLobby(a)
			advance(1.8)
			T.check(noted(a, "You left the ring", markM) == 1 and noted(a, "Run over after round 1: 0 wins", markM) == 1,
				"C21 ring: ...and in a round (the presence check's forfeit): the run-over toast stays", joined(notes(a, markM)))
			afterRun(a)
		end

		-- E. the Dungeon: quiet rooms, Ups on the End card, Ready on a lost floor's rows, no first-clear toast
		local d = add(newPlayer("HcQuietDgn", 990202, { { LONG[1], 3, 1 }, { LONG[2], 19, 1 }, { LONG[3], 5, 1 } }))
		local run = startSolo(d, 1)
		if T.check(run ~= nil, "C21 dungeon: (setup) a solo run on floor 1") then
			local uid = d.UserId
			local markR = K.logSize()
			roomEnds(run, 1, "Cleared", uid)
			local loots = dstates(d, "Loot", markR)
			T.check(#loots == 1 and loots[1].Xp == 70 and loots[1].LevelUps == 3, "C21 dungeon: (setup) room 1 pays 70 XP a pet and its Loot says three level-ups",
				loots[1] and fmt("Xp %s, LevelUps %s", tostring(loots[1].Xp), tostring(loots[1].LevelUps)) or "no Loot")
			T.check(noted(d, "reached Lv", markR) == 0, "C21 dungeon: a cleared room sends no level-up toast (its loot chip says '3 level ups!')", joined(notes(d, markR)))
			local markC = K.logSize()
			roomEnds(run, 2, "Cleared", uid)
			roomEnds(run, 3, "Cleared", uid)
			roomEnds(run, 4, "Cleared", uid)
			T.check(run.Cleared == true and type(run.Members[uid].FirstClear) == "table", "C21 dungeon: (setup) the floor is cleared for the first time")
			T.check(noted(d, "First clear of floor", markC) == 0, "C21 dungeon: no first-clear toast (the End card's note says it)", joined(notes(d, markC)))
			T.check(noted(d, "reached Lv", markC) == 0, "C21 dungeon: ...and no level-up toast in rooms 2 to 4", joined(notes(d, markC)))
			local markE = K.logSize()
			DGS().Dg.endRun(run, true, "Cleared")
			advance(0.3)
			local ends = dstates(d, "End", markE)
			local eD = ends[#ends] or {}
			T.check(eD.Cleared == true and type(eD.FirstClear) == "table" and eD.FirstClear.Tokens == 300 and eD.FirstClear.Gems == 3, "C21 dungeon: the End card carries the first clear (300 tokens, 3 gems)")
			local ups = type(eD.Ups) == "table" and eD.Ups or {}
			local uA, uB, uC = findName(ups, nameOf(LONG[1])) or {}, findName(ups, nameOf(LONG[2])) or {}, findName(ups, nameOf(LONG[3])) or {}
			T.check(#ups == 3 and uA.Level == levelOf(d, LONG[1]) and uB.Level == 20 and uC.Level == levelOf(d, LONG[3]), "C21 dungeon: the End card's payload carries Ups: three { Name, Level } at the run's end",
				fmt("%d entries: %s / %s / %s", #ups, tostring(uA.Level), tostring(uB.Level), tostring(uC.Level)))
			T.check(uB.Ready == true and uA.Ready == nil and uC.Ready == nil, "C21 dungeon: ...Ready = true on the pet that reached Lv 20 only")
			T.check(eD.Pets == nil, "C21 dungeon: ...a cleared floor carries no Pets")
			local bytes = bs.EstimateBytes(eD)
			T.check(bytes < 1024, "C21 dungeon: that End is under DungeonState's 1 KB", bytes .. " B")
			T.info("*C21 sizes: a cleared floor's End is " .. bytes .. " B")
			advance(5)
		end
		-- a LEAVE: the card of a run that was quit carries Ups too
		setPet(d, LONG[1], 7, 1)
		setPet(d, LONG[2], 19, 1)
		setPet(d, LONG[3], 8, 1)
		run = startSolo(d, 1)
		if T.check(run ~= nil, "C21 dungeon: (setup) a second solo run") then
			roomEnds(run, 1, "Cleared", d.UserId)
			local markQ = K.logSize()
			Mock.FromClient(K.remoteFolder():FindFirstChild("DungeonRequest"), d, "Quit")
			advance(0.5)
			local ends = dstates(d, "End", markQ)
			local eQ = ends[#ends] or {}
			local ups = type(eQ.Ups) == "table" and eQ.Ups or {}
			local uB = findName(ups, nameOf(LONG[2])) or {}
			T.check(ends[1] ~= nil and #ups == 3 and uB.Level == 20 and uB.Ready == true and eQ.Pets == nil, "C21 dungeon: a run that was quit sends its End with Ups (three pets, Ready on the Lv 20 one)",
				fmt("End %s, Ups %d", tostring(eQ.Reason), #ups))
			advance(5)
		end
		-- a lost floor: the loss screen's rows carry Ready
		setPet(d, LONG[1], 9, 1)
		setPet(d, LONG[2], 19, 1)
		setPet(d, LONG[3], 10, 1)
		run = startSolo(d, 1)
		if T.check(run ~= nil, "C21 dungeon: (setup) a third solo run") then
			local markW = K.logSize()
			roomEnds(run, 1, "Wipe", d.UserId)
			advance(0.3)
			local ends = dstates(d, "End", markW)
			local eW = ends[#ends] or {}
			local row = find(eW.Pets, LONG[2]) or {}
			local other = find(eW.Pets, LONG[1]) or {}
			T.check(eW.Reason == "Wipe" and type(eW.Pets) == "table" and #eW.Pets == 3 and row.Before == 19 and row.After == 20, "C21 dungeon: (setup) a real loss in room 1 pays the loss third: the loss rows, Lv 19 -> 20",
				fmt("%s, %s -> %s", tostring(eW.Reason), tostring(row.Before), tostring(row.After)))
			T.check(row.Ready == true and other.Ready == nil, "C21 dungeon: a lost floor's End.Pets marks the pet that reached its evolve level: Ready = true", tostring(row.Ready))
			T.check(eW.Ups == nil, "C21 dungeon: ...an End with Pets carries no Ups (one list an End)")
			T.check(noted(d, "reached Lv", markW) == 0, "C21 dungeon: ...and the loss XP sends no level-up toast", joined(notes(d, markW)))
			local bytes = bs.EstimateBytes(eW)
			T.check(bytes < 1024, "C21 dungeon: the lost floor's End is under DungeonState's 1 KB", bytes .. " B")
			T.info("*C21 sizes: a lost floor's End (the loss rows) is " .. bytes .. " B")
			advance(5)
		end

		-- F. kept: a raid's and a duel's level-up toast (only the Ring and the Dungeon go quiet)
		raidSetUp(5000)
		local r = add(newPlayer("HcQuietRaid", 990203, { { COMMON[1], 10, 1 }, { COMMON[2], 10, 1 }, { COMMON[3], 10, 1 } }))
		toArena(r, 2, 0)
		local okE, idE = bs.EnterRaid(r)
		if T.check(okE == true, "C21 raid: (setup) a raider walks in", tostring(idE)) then
			advance(0.3)
			setDamage(idE, r, 1000)
			local markX = K.logSize()
			killBoss(idE)
			advance(0.4)
			T.check(noted(r, "reached Lv 11", markX) >= 1, "C21: a raid keeps its level-up toast", joined(notes(r, markX)))
		end
		raidTearDown()
		local da = add(newPlayer("HcQuietDuelA", 990204, { { COMMON[1], 10, 1 }, { COMMON[2], 10, 1 }, { COMMON[3], 10, 1 } }))
		local db = add(newPlayer("HcQuietDuelB", 990205, { { COMMON[1], 10 }, { COMMON[2], 10 }, { COMMON[3], 10 } }))
		toArena(da, 4, 0)
		toArena(db, -4, 0)
		local okDu, idDu = bs.StartDuel(da, db)
		if T.check(okDu == true, "C21 duel: (setup) a duel starts", tostring(idDu)) then
			advance(0.5)
			local loser = simTeam(idDu, db)
			loser.damage = 50
			local markDu = K.logSize()
			for _, u in ipairs(loser.units) do
				u.hp = 0
				u.alive = false
				u.state = 5
			end
			advance(0.5)
			local eDu = lastMsg(da, "End", markDu)
			T.check(eDu ~= nil and eDu.Won == true and type(eDu.Rewards) == "table" and (eDu.Rewards.Xp or 0) > 0, "C21 duel: (setup) the duel is won and pays its XP", eDu and tostring(eDu.Outcome) or "no End")
			T.check(noted(da, "reached Lv 11", markDu) >= 1, "C21: a duel keeps its level-up toast", joined(notes(da, markDu)))
			T.check(#msgs(da, "Share", 0) == 0 and #msgs(db, "Share", 0) == 0, "I3: a duel sends no Share (raids only)")
			advance(5)
		end

		-- G. kept: the Food Machine's level-up toast
		local f = add(newPlayer("HcQuietFeed", 990206, { { COMMON[1], 1, 1 } }))
		if T.check(claimHome(f) ~= nil, "C21 feed: (setup) a home") then
			data.MutateHome(f, function(h)
				h.Stations.Garden = 1
				h.Stations.Press1 = 1
				h.Stations.Kitchen = 1
				h.Level = TC().HomeLevelOf(h)
			end)
			advance(2.1)
			data.AddBerries(f, 100000)
			local markFd = K.logSize()
			local okFd, info = CARE().Feed(f, COMMON[1])
			advance(0.1)
			T.check(okFd == true and levelOf(f, COMMON[1]) == 2 and noted(f, "reached Lv 2", markFd) == 1, "C21: a feed at the Food Machine keeps its level-up toast",
				tostring(okFd) .. " " .. tostring(info) .. " | " .. joined(notes(f, markFd)))
		end

		-- H. TeamSet: no "Team N saved." (the Pets window shows the saved team); a refused set keeps its refusal
		local request = K.remoteFolder():FindFirstChild("BattleRequest")
		advance(0.6)
		local markT = K.logSize()
		Mock.FromClient(request, f, "TeamSet", 2, { COMMON[1] })
		advance(0.2)
		local teams = data.GetTeams(f)
		T.check(type(teams) == "table" and type(teams.Presets) == "table" and teams.Presets[2][1] == COMMON[1], "C21 teams: (setup) BattleRequest TeamSet saves team 2")
		T.check(#notes(f, markT) == 0, "C21 teams: a saved team sends no 'Team N saved.' toast", joined(notes(f, markT)))
		advance(0.6)
		local markT2 = K.logSize()
		Mock.FromClient(request, f, "TeamSet", 2, { "hc_fight_no_such_pet" })
		advance(0.2)
		T.check(#notes(f, markT2) == 1 and data.GetTeams(f).Presets[2][1] == COMMON[1], "C21 teams: a refused TeamSet still gets its refusal toast and changes nothing", joined(notes(f, markT2)))
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i3_live_share
	------------------------------------------------------------------------------------------------
	-- the Share payloads of one fighter: only Share (a number 0..1 at 0.001) and Final (true on the last), at most 40 B
	local function shareShape(list)
		local bad = {}
		for _, e in ipairs(list) do
			local p = e.payload
			local keys = 0
			for k in pairs(type(p) == "table" and p or {}) do
				keys = keys + 1
				if k ~= "Share" and k ~= "Final" then
					bad[#bad + 1] = "field " .. tostring(k)
				end
			end
			if type(p) ~= "table" or type(p.Share) ~= "number" or p.Share < 0 or p.Share > 1 or math.abs(round3(p.Share) - p.Share) > 1e-9 then
				bad[#bad + 1] = "Share " .. tostring(type(p) == "table" and p.Share)
			elseif BS().EstimateBytes(p) > 40 then
				bad[#bad + 1] = BS().EstimateBytes(p) .. " B"
			end
			if keys == 0 then
				bad[#bad + 1] = "empty"
			end
		end
		return bad
	end

	-- the smallest gap in seconds between two messages in a row
	local function smallestGap(list)
		local gap = math.huge
		for i = 2, #list do
			gap = math.min(gap, list[i].time - list[i - 1].time)
		end
		return gap
	end

	S.hc_i3_live_share = scenario("hc_i3_live_share", function(add)
		local bs = BS()
		local St = svcState()
		local results = watchEnded()
		local boss = BC().Bosses[BC().BossOrder[1]].Name

		-- A. a 3-player raid with a watcher: live shares, a leaver, the last Share at the End
		raidSetUp(5000)
		local A = add(newPlayer("HcShareAnn", 990301, { { "cloudy_dragon", 44 }, { "ember_phoenix", 40 }, { "aurora_fox", 36 } }))
		local B = add(newPlayer("HcShareBob", 990302, { { "twilight_dragon", 30 }, { "moonlit_owl", 28 }, { "candy_unicorn", 26 } }))
		local C = add(newPlayer("HcShareCid", 990303, { { COMMON[1], 22 }, { COMMON[2], 21 }, { COMMON[3], 20 } }))
		local W = add(newPlayer("HcShareWatch", 990304, { { COMMON[1], 22 } }))
		toArena(A, 2, 0)
		toArena(B, 4, 0)
		toArena(C, 6, 0)
		toArena(W, 8, 0)
		local mark = K.logSize()
		local okA, id = bs.EnterRaid(A)
		local okB, idB = bs.EnterRaid(B)
		local okC, idC = bs.EnterRaid(C)
		if T.check(okA == true and okB == true and okC == true and idB == id and idC == id, "I3: (setup) three raiders in one Mid fight", fmt("%s / %s / %s", tostring(id), tostring(idB), tostring(idC))) then
			Mock.Teleport(W, arenaInfo().Floor.CFrame * CFrame.new(0, 3, 62)) -- in the stands: a spectator of the floor fight
			advance(5.0)
			T.check(lastMsg(W, "Start", mark) ~= nil and lastMsg(W, "Start", mark).Spectator == true, "I3: (setup) a player beside the floor watches the fight (a spectator's Start)")
			-- every pet stops swinging: the damage stands still, so the newest Share must be the sim's share of this moment
			holdAttacks(id, A)
			holdAttacks(id, B)
			holdAttacks(id, C)
			advance(1.5)
			local shares, total = simShares(id)
			T.check(total > 0 and shares[A.UserId] > 0 and shares[B.UserId] > 0 and shares[C.UserId] > 0, "I3: (setup) all three teams have hit the boss", fmt("total %.1f", total))
			advance(1.3)
			local sum, lastOf = 0, {}
			for _, p in ipairs({ A, B, C }) do
				local list = msgs(p, "Share", mark)
				local last = list[#list]
				lastOf[p] = last and last.payload.Share or nil
				T.check(#list >= 3, "I3: " .. p.Name .. " gets BattleState 'Share' messages during the fight", #list .. " in 7.8 s")
				T.check(#list <= 9 and (#list < 2 or smallestGap(list) >= 0.95), "I3: ...at most once a second", fmt("%d messages, smallest gap %.2f s", #list, #list >= 2 and smallestGap(list) or 0))
				T.check(last ~= nil and last.payload.Share == round3(shares[p.UserId]), "I3: ...its newest is its own share by the sim's rule (team damage / side 1's player damage, at 0.001)",
					fmt("got %s, the sim's %s", tostring(last and last.payload.Share), tostring(round3(shares[p.UserId]))))
				local bad = shareShape(list)
				T.check(#list > 0 and #bad == 0, "I3: ...each payload is { Share } alone, 40 B at most (nothing about another player)", joined(bad))
				T.check(#list > 0 and list[1].id == id, "I3: ...sent with the fight's battle id")
				sum = sum + (lastOf[p] or 0)
			end
			T.check(math.abs(sum - 1) <= 0.01, "I3: the three shares sum to 1 (within 0.01)", fmt("%.3f", sum))
			T.check(#msgs(W, "Share", mark) == 0, "I3: a spectator gets no Share")
			-- a leaver: nothing after the leave; the others' shares still count the leaver's damage (the paid rule)
			local markL = K.logSize()
			bs.LeaveRaid(C)
			setDamage(id, A, simTeam(id, A).damage + 500) -- (A hits on: a fresh Share is due)
			advance(2.3)
			local sharesL = simShares(id)
			T.check(#msgs(C, "Share", markL) == 0, "I3: a raider who left gets no Share after the leave", #msgs(C, "Share", markL) .. " messages")
			local newA = lastMsg(A, "Share", markL)
			T.check(newA ~= nil and newA.Share == round3(sharesL[A.UserId]) and sharesL[C.UserId] > 0 and round3(sharesL[A.UserId] + sharesL[B.UserId]) < 1,
				"I3: ...and the others' shares still count the leaver's damage (the rule the medals are paid by)",
				fmt("A %s, the sim's %s, the leaver's %.3f", tostring(newA and newA.Share), tostring(round3(sharesL[A.UserId])), sharesL[C.UserId] or -1))
			T.check(#msgs(W, "Share", mark) == 0, "I3: ...the spectator still gets none")
			-- the End: one last Share before it, the share the medal is paid by
			setDamage(id, B, simTeam(id, B).damage + 137) -- (damage after the last live message: the row must not end on a stale number)
			local markE = K.logSize()
			local simA = St.battles[id].Sim
			killBoss(id)
			advance(0.4)
			local res = results[id] or {}
			local live = type(simA.LiveShares) == "function" and simA:LiveShares() or nil
			local own = simA:Result()
			T.check(live ~= nil and own ~= nil and live[A.UserId] == own.Shares[A.UserId] and live[B.UserId] == own.Shares[B.UserId] and live[C.UserId] == own.Shares[C.UserId],
				"I3: BattleSim:LiveShares() is the result's own rule: after the end it equals Result().Shares for every team, the leaver's too",
				live and fmt("%s / %s / %s", tostring(live[A.UserId]), tostring(live[B.UserId]), tostring(live[C.UserId])) or "no BattleSim:LiveShares")
			for _, p in ipairs({ A, B }) do
				local eEnd, endEntry = lastMsg(p, "End", markE)
				local list = msgs(p, "Share", markE)
				local last = list[#list]
				local rw = eEnd and eEnd.Rewards or {}
				T.check(eEnd ~= nil and eEnd.Won == true and type(rw.Share) == "number" and rw.Tier ~= nil, "I3: (setup) " .. p.Name .. " wins and is paid a medal", eEnd and tostring(rw.Tier) or "no End")
				T.check(last ~= nil and last.payload.Final == true and endEntry ~= nil and last.index < endEntry.index, "I3: ...one last Share (Final) reaches " .. p.Name .. " before the End",
					fmt("%d Share after the kill", #list))
				T.check(last ~= nil and last.payload.Share == rw.Share, "I3: ...and it is the share the reward is paid by, exactly (Rewards.Share)", fmt("%s vs %s", tostring(last and last.payload.Share), tostring(rw.Share)))
				T.check(last ~= nil and type(res.Shares) == "table" and last.payload.Share == round3(res.Shares[p.UserId] or -1), "I3: ...the result's own Shares entry")
			end
			T.check(#msgs(C, "Share", markE) == 0 and #msgs(W, "Share", markE) == 0, "I3: the leaver and the spectator get no last Share")
			-- the win toast: the top raider still in, with that raider's own paid percent
			local pct = floor((res.Shares and res.Shares[A.UserId] or 0) * 100 + 0.5)
			local want = boss .. " (Mid) was defeated by 2 raiders! Top damage: " .. shownName(A) .. ", " .. pct .. "%"
			T.check(noted(W, want, markE) == 1 and noted(A, want, markE) == 1, "I3: the win toast names the top raider and that raider's paid percent, to the whole server", want .. " <> " .. joined(notes(W, markE)))
		end
		raidTearDown()

		-- B. eight raiders: the percent is the top raider's own share, not its share of the boards' five; a zero-damage
		-- raider; a disconnect in the fight
		raidSetUp(9000)
		local eight, damages = {}, { 400, 300, 100, 50, 50, 40, 30, 0 }
		for i = 1, 8 do
			eight[i] = add(newPlayer("HcShareEight" .. i, 990310 + i, { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }))
			toArena(eight[i], i * 2 - 9, 3)
		end
		local id8 = nil
		local all = true
		for i = 1, 8 do
			local ok8, idN = bs.EnterRaid(eight[i])
			id8 = id8 or idN
			all = all and ok8 == true and idN == id8
		end
		if T.check(all, "I3 eight: (setup) eight raiders in one Starter fight", tostring(id8)) then
			advance(0.5)
			for i = 1, 8 do
				holdAttacks(id8, eight[i])
			end
			advance(1.2) -- (a swing in flight lands first: the damage then stands still)
			for i = 1, 8 do
				setDamage(id8, eight[i], damages[i])
			end
			advance(1.3)
			local zero = lastMsg(eight[8], "Share", 0)
			T.check(zero ~= nil and zero.Share == 0, "I3 eight: a raider who has not hit the boss gets Share = 0 (the row starts at 'Bronze at 2%')", tostring(zero and zero.Share))
			K.removePlayers({ eight[7] }) -- a disconnect in the fight: out like a leaver, its 30 damage stays in the total
			advance(1.2)
			local markK = K.logSize()
			killBoss(id8)
			advance(0.4)
			local res = results[id8] or {}
			local sum, okAll, why = 0, true, ""
			for i = 1, 6 do
				local eEnd = lastMsg(eight[i], "End", markK)
				local last = lastMsg(eight[i], "Share", markK)
				local rw = eEnd and eEnd.Rewards or {}
				if not (last and last.Final == true and last.Share == rw.Share and type(res.Shares) == "table" and last.Share == round3(res.Shares[eight[i].UserId] or -1) and last.Share == round3(damages[i] / 970)) then
					okAll = false
					why = why .. fmt(" #%d: %s vs %s", i, tostring(last and last.Share), tostring(rw.Share))
				end
				sum = sum + (last and last.Share or 0)
			end
			T.check(okAll, "I3 eight: every raider's last Share is the share its medal is paid by (damage / 970, the disconnected raider's 30 counted)", why)
			local eZero = lastMsg(eight[8], "End", markK)
			local lastZero = lastMsg(eight[8], "Share", markK)
			T.check(eZero ~= nil and type(eZero.Rewards) == "table" and eZero.Rewards.Tier == "None" and lastZero ~= nil and lastZero.Share == 0, "I3 eight: zero damage: the last Share is 0 and the reward is tier None")
			T.check(math.abs(sum + 30 / 970 - 1) <= 0.01, "I3 eight: the shares of the raiders still in, plus the leaver's, sum to 1", fmt("%.3f", sum + 30 / 970))
			local want = boss .. " (Starter) was defeated by 7 raiders! Top damage: " .. shownName(eight[1]) .. ", 41%"
			T.check(noted(eight[2], want, markK) == 1, "I3 eight: the win toast's percent is the top raider's own paid share (400 / 970 = 41%; of the boards' five it would read 44%)",
				want .. " <> " .. joined(notes(eight[2], markK)))
			T.check(type(res.Shares) == "table" and floor(res.Shares[eight[1].UserId] * 100 + 0.5) == 41, "I3 eight: (setup) the result's Shares say 41%")
		end
		raidTearDown()

		-- C. BattleService.PayRaidRewards = false (EventService's payer reads the same result): a tie; one raider
		raidSetUp(14000)
		bs.PayRaidRewards = false
		local P = add(newPlayer("HcSharePia", 990321, { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }))
		local Q = add(newPlayer("HcShareQuin", 990322, { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }))
		toArena(P, 2, 0)
		toArena(Q, 4, 0)
		local okP, idP = bs.EnterRaid(P)
		local okQ, idQ = bs.EnterRaid(Q)
		if T.check(okP == true and okQ == true and idP == idQ, "I3 other payer: (setup) two raiders, BattleService.PayRaidRewards = false") then
			advance(0.5)
			for _, p in ipairs({ P, Q }) do
				holdAttacks(idP, p)
			end
			advance(1.2)
			for _, p in ipairs({ P, Q }) do
				setDamage(idP, p, 500)
			end
			advance(1.3)
			local markK = K.logSize()
			killBoss(idP)
			advance(0.4)
			local res = results[idP] or {}
			local shares = type(res.Shares) == "table" and res.Shares or {}
			for _, p in ipairs({ P, Q }) do
				local last = lastMsg(p, "Share", markK)
				local eEnd = lastMsg(p, "End", markK)
				T.check(eEnd ~= nil and eEnd.Rewards == nil, "I3 other payer: (setup) BattleService paid " .. p.Name .. " nothing itself")
				T.check(last ~= nil and last.Final == true and last.Share == round3(shares[p.UserId] or -1) and last.Share == 0.5, "I3 other payer: the last Share is the result's Shares entry (what EventService's payer reads): a tie, 0.5 each",
					tostring(last and last.Share))
			end
			-- a tie: the toast names the raider the arena boards list first (EventService's LastRaid.Top[1]; its sort is not touched)
			local state = ES().GetState()
			local first = type(state) == "table" and type(state.LastRaid) == "table" and type(state.LastRaid.Top) == "table" and state.LastRaid.Top[1] or {}
			local want = boss .. " (Starter) was defeated by 2 raiders! Top damage: " .. tostring(first.Name) .. ", 50%"
			T.check((first.Name == shownName(P) or first.Name == shownName(Q)) and noted(P, want, markK) == 1 and noted(Q, want, markK) == 1,
				"I3 tie: the win toast names the tied raider the boards list first, at 50%", want .. " <> " .. joined(notes(P, markK)))
		end
		raidTearDown()
		raidSetUp(19000)
		local solo = add(newPlayer("HcShareSolo", 990323, { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }))
		toArena(solo, 2, 0)
		local okS, idS = bs.EnterRaid(solo)
		if T.check(okS == true, "I3 solo: (setup) one raider", tostring(idS)) then
			advance(0.5)
			holdAttacks(idS, solo)
			advance(1.2)
			setDamage(idS, solo, 800)
			advance(1.3)
			local markK = K.logSize()
			killBoss(idS)
			advance(0.4)
			local last = lastMsg(solo, "Share", markK)
			T.check(last ~= nil and last.Share == 1 and last.Final == true, "I3 solo: a lone raider's last Share is 1", tostring(last and last.Share))
			local n, text = noted(solo, "was defeated by 1 raider!", markK)
			T.check(n == 1 and text == boss .. " (Starter) was defeated by 1 raider!", "I3 solo: one raider: the win toast has no 'Top damage' part", tostring(text))
		end
	end)

	------------------------------------------------------------------------------------------------
	-- hc_pay_same
	------------------------------------------------------------------------------------------------
	-- Recorded on the lane's base (held-calls dab6f662), before the first src edit:
	--   py -3.12 tools/hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only hc_pay_same
	-- with an empty table here (the scenario then prints what the base pays: evidence\hc-fight\pay_record_base.log).
	-- A key is "<part>.<what>"; a number is a whole number, a share is its text at 0.001. Three runs on the base, alone and
	-- in two other orders, printed the same 249 numbers (evidence\hc-fight\work_bootstrap_run*.record.txt). A later lane
	-- that changes a payout on purpose records the changed numbers again in the same commit and says so in its report.
	local PAY_RECORD = {
		-- the ring run of ten rounds, ended by LEAVE (round 10: the boss round's 100 tokens)
		["ring.end.Xp"] = 0, ["ring.pet1.Level"] = 7, ["ring.pet1.Xp"] = 370, ["ring.pet2.Level"] = 20, ["ring.pet2.Xp"] = 1335, ["ring.pet3.Level"] = 8,
		["ring.pet3.Xp"] = 100, ["ring.r1.Cash"] = 66, ["ring.r1.LevelUps"] = 3, ["ring.r1.Record"] = "true", ["ring.r1.Tokens"] = 0, ["ring.r1.Xp"] = 33,
		["ring.r10.Cash"] = 120, ["ring.r10.LevelUps"] = 1, ["ring.r10.Record"] = "true", ["ring.r10.Tokens"] = 100, ["ring.r10.Xp"] = 240,
		["ring.r2.Cash"] = 72, ["ring.r2.LevelUps"] = 1, ["ring.r2.Record"] = "true", ["ring.r2.Tokens"] = 0, ["ring.r2.Xp"] = 56, ["ring.r3.Cash"] = 78,
		["ring.r3.LevelUps"] = 0, ["ring.r3.Record"] = "true", ["ring.r3.Tokens"] = 0, ["ring.r3.Xp"] = 79, ["ring.r4.Cash"] = 84,
		["ring.r4.LevelUps"] = 2, ["ring.r4.Record"] = "true", ["ring.r4.Tokens"] = 0, ["ring.r4.Xp"] = 102, ["ring.r5.Cash"] = 90,
		["ring.r5.LevelUps"] = 1, ["ring.r5.Record"] = "true", ["ring.r5.Tokens"] = 0, ["ring.r5.Xp"] = 125, ["ring.r6.Cash"] = 96,
		["ring.r6.LevelUps"] = 1, ["ring.r6.Record"] = "true", ["ring.r6.Tokens"] = 0, ["ring.r6.Xp"] = 148, ["ring.r7.Cash"] = 102,
		["ring.r7.LevelUps"] = 1, ["ring.r7.Record"] = "true", ["ring.r7.Tokens"] = 0, ["ring.r7.Xp"] = 171, ["ring.r8.Cash"] = 108,
		["ring.r8.LevelUps"] = 1, ["ring.r8.Record"] = "true", ["ring.r8.Tokens"] = 0, ["ring.r8.Xp"] = 194, ["ring.r9.Cash"] = 114,
		["ring.r9.LevelUps"] = 1, ["ring.r9.Record"] = "true", ["ring.r9.Tokens"] = 0, ["ring.r9.Xp"] = 217, ["ring.run.Best"] = 10,
		["ring.run.Cash"] = 930, ["ring.run.Record"] = 10, ["ring.run.Round"] = 10, ["ring.run.Start"] = 1, ["ring.run.Tokens"] = 100,
		["ring.run.Wins"] = 10, ["ring.run.Xp"] = 1365, ["ring.save.Best"] = 10, ["ring.save.Runs"] = 1, ["ring.wallet.Cash"] = 930,
		["ring.wallet.Gems"] = 0, ["ring.wallet.Tokens"] = 100,
		-- the ring run lost in round 2 (a wipe after 21 s: the loss third)
		["ringloss.end.LevelUps"] = 0, ["ringloss.end.Reason"] = "Wipe", ["ringloss.end.Xp"] = 19, ["ringloss.pet1.Level"] = 7, ["ringloss.pet1.Xp"] = 422,
		["ringloss.pet2.Level"] = 20, ["ringloss.pet2.Xp"] = 1387, ["ringloss.pet3.Level"] = 8, ["ringloss.pet3.Xp"] = 152, ["ringloss.pets1.After"] = 7,
		["ringloss.pets1.Before"] = 7, ["ringloss.pets2.After"] = 20, ["ringloss.pets2.Before"] = 20, ["ringloss.pets3.After"] = 8,
		["ringloss.pets3.Before"] = 8, ["ringloss.r1.Cash"] = 22, ["ringloss.r1.LevelUps"] = 0, ["ringloss.r1.Record"] = "false",
		["ringloss.run.Cash"] = 22, ["ringloss.run.Wins"] = 1, ["ringloss.run.Xp"] = 52, ["ringloss.save.Runs"] = 2, ["ringloss.wallet.Cash"] = 22,
		["ringloss.wallet.Gems"] = 0, ["ringloss.wallet.Tokens"] = 0,
		-- the dungeon floor (four rooms, the first clear, the chest)
		["dgn.chest.Amount"] = 50, ["dgn.chest.Kind"] = "Cash", ["dgn.chest.Opened"] = "true", ["dgn.end.Cash"] = 170, ["dgn.end.Cleared"] = "true",
		["dgn.end.FirstGems"] = 3, ["dgn.end.FirstTokens"] = 300, ["dgn.end.Gems"] = 3, ["dgn.end.NewBest"] = "true", ["dgn.end.Tokens"] = 350,
		["dgn.end.Unlocked"] = 2, ["dgn.end.Xp"] = 350, ["dgn.pet1.Level"] = 4, ["dgn.pet1.Xp"] = 155, ["dgn.pet2.Level"] = 20, ["dgn.pet2.Xp"] = 250,
		["dgn.pet3.Level"] = 5, ["dgn.pet3.Xp"] = 150, ["dgn.r1.Cash"] = 30, ["dgn.r1.LevelUps"] = 2, ["dgn.r1.Tokens"] = 10, ["dgn.r1.Xp"] = 70,
		["dgn.r2.Cash"] = 30, ["dgn.r2.LevelUps"] = 2, ["dgn.r2.Tokens"] = 10, ["dgn.r2.Xp"] = 70, ["dgn.r3.Cash"] = 30, ["dgn.r3.LevelUps"] = 2,
		["dgn.r3.Tokens"] = 10, ["dgn.r3.Xp"] = 70, ["dgn.r4.Cash"] = 30, ["dgn.r4.LevelUps"] = 0, ["dgn.r4.Tokens"] = 20, ["dgn.r4.Xp"] = 140,
		["dgn.save.Best"] = 1, ["dgn.save.Clears"] = 1, ["dgn.save.Runs"] = 1, ["dgn.wallet.Cash"] = 170, ["dgn.wallet.Gems"] = 3,
		["dgn.wallet.Tokens"] = 350,
		-- the lost dungeon room (the loss third)
		["dgnloss.end.Reason"] = "Wipe", ["dgnloss.end.Xp"] = 23, ["dgnloss.loot.Loss"] = "true", ["dgnloss.loot.Xp"] = 23, ["dgnloss.pet1.Level"] = 4,
		["dgnloss.pet1.Xp"] = 178, ["dgnloss.pet2.Level"] = 20, ["dgnloss.pet2.Xp"] = 273, ["dgnloss.pet3.Level"] = 5, ["dgnloss.pet3.Xp"] = 173,
		["dgnloss.pets1.After"] = 4, ["dgnloss.pets1.Before"] = 4, ["dgnloss.pets2.After"] = 20, ["dgnloss.pets2.Before"] = 20,
		["dgnloss.pets3.After"] = 5, ["dgnloss.pets3.Before"] = 5, ["dgnloss.save.Runs"] = 2, ["dgnloss.wallet.Cash"] = 0, ["dgnloss.wallet.Gems"] = 0,
		["dgnloss.wallet.Tokens"] = 0,
		-- the raid: the three raiders in the order they walked in
		["raid.p1.Damage"] = 4775, ["raid.p1.EventPet"] = "nil", ["raid.p1.Gems"] = 7, ["raid.p1.LevelUps"] = 3, ["raid.p1.SatOut"] = "nil",
		["raid.p1.Share"] = "0.708", ["raid.p1.Tier"] = "Gold", ["raid.p1.Tokens"] = 350, ["raid.p1.Won"] = "true", ["raid.p1.Xp"] = 280,
		["raid.p1.pet1.Level"] = 45, ["raid.p1.pet1.Xp"] = 230, ["raid.p1.pet2.Level"] = 41, ["raid.p1.pet2.Xp"] = 230, ["raid.p1.pet3.Level"] = 37,
		["raid.p1.pet3.Xp"] = 230, ["raid.p1.save.RaidBestDamage"] = 4775, ["raid.p1.save.RaidRewardAt"] = 5000, ["raid.p1.save.Raids"] = 1,
		["raid.p1.wallet.Cash"] = 0, ["raid.p1.wallet.Gems"] = 7, ["raid.p1.wallet.Tokens"] = 350,
		["raid.p2.Damage"] = 1578, ["raid.p2.EventPet"] = "nil", ["raid.p2.Gems"] = 0, ["raid.p2.LevelUps"] = 3, ["raid.p2.SatOut"] = "nil",
		["raid.p2.Share"] = "0.234", ["raid.p2.Tier"] = "Silver", ["raid.p2.Tokens"] = 210, ["raid.p2.Won"] = "true", ["raid.p2.Xp"] = 175,
		["raid.p2.pet1.Level"] = 31, ["raid.p2.pet1.Xp"] = 125, ["raid.p2.pet2.Level"] = 29, ["raid.p2.pet2.Xp"] = 125, ["raid.p2.pet3.Level"] = 27,
		["raid.p2.pet3.Xp"] = 125, ["raid.p2.save.RaidBestDamage"] = 1578, ["raid.p2.save.RaidRewardAt"] = 5000, ["raid.p2.save.Raids"] = 1,
		["raid.p2.wallet.Cash"] = 0, ["raid.p2.wallet.Gems"] = 0, ["raid.p2.wallet.Tokens"] = 210,
		["raid.p3.Damage"] = 388, ["raid.p3.EventPet"] = "nil", ["raid.p3.Gems"] = 0, ["raid.p3.LevelUps"] = 3, ["raid.p3.SatOut"] = "nil",
		["raid.p3.Share"] = "0.058", ["raid.p3.Tier"] = "Bronze", ["raid.p3.Tokens"] = 105, ["raid.p3.Won"] = "true", ["raid.p3.Xp"] = 84,
		["raid.p3.pet1.Level"] = 23, ["raid.p3.pet1.Xp"] = 34, ["raid.p3.pet2.Level"] = 22, ["raid.p3.pet2.Xp"] = 34, ["raid.p3.pet3.Level"] = 21,
		["raid.p3.pet3.Xp"] = 34, ["raid.p3.save.RaidBestDamage"] = 388, ["raid.p3.save.RaidRewardAt"] = 5000, ["raid.p3.save.Raids"] = 1,
		["raid.p3.wallet.Cash"] = 0, ["raid.p3.wallet.Gems"] = 0, ["raid.p3.wallet.Tokens"] = 105,
		-- the duel: the winner, then the loser
		["duel.p1.LevelUps"] = 3, ["duel.p1.Outcome"] = "Win", ["duel.p1.Tokens"] = 40, ["duel.p1.Trophies"] = 5, ["duel.p1.Xp"] = 60,
		["duel.p1.pet1.Level"] = 11, ["duel.p1.pet1.Xp"] = 59, ["duel.p1.pet2.Level"] = 11, ["duel.p1.pet2.Xp"] = 59, ["duel.p1.pet3.Level"] = 11,
		["duel.p1.pet3.Xp"] = 59, ["duel.p1.wallet.Cash"] = 0, ["duel.p1.wallet.Gems"] = 0, ["duel.p1.wallet.Tokens"] = 40,
		["duel.p2.LevelUps"] = 3, ["duel.p2.Outcome"] = "Loss", ["duel.p2.Tokens"] = 10, ["duel.p2.Trophies"] = 0, ["duel.p2.Xp"] = 25,
		["duel.p2.pet1.Level"] = 11, ["duel.p2.pet1.Xp"] = 24, ["duel.p2.pet2.Level"] = 11, ["duel.p2.pet2.Xp"] = 24, ["duel.p2.pet3.Level"] = 11,
		["duel.p2.pet3.Xp"] = 24, ["duel.p2.wallet.Cash"] = 0, ["duel.p2.wallet.Gems"] = 0, ["duel.p2.wallet.Tokens"] = 10,
	}

	-- The functions the lane note says are called and never edited: { module, from (the block's first words), to (the first
	-- words after it), the block's length in bytes and its Adler-32 } on the lane's base. A later lane that changes one of
	-- them on purpose records its line again in the same commit and says so in its report.
	local KEPT_BYTES = {
		{ 295, 1942838695 }, -- 1. server/Services/BattleService: local function grantTokens(player, n)
		{ 907, 3845991403 }, -- 2. server/Services/BattleService: local function payDuelForfeit(b, part)
		{ 3868, 2376529186 }, -- 3. server/Services/BattleService: local function payDuel(b, part, res)
		{ 4255, 2078891128 }, -- 4. server/Services/BattleService: local function payRaid(b, part, res)
		{ 1464, 2784477869 }, -- 5. server/Services/BattleService: local function payOnce(b, part, res)
		{ 2555, 522596496 }, -- 6. server/Services/EventService: local function payRaider(battleId, result, uid, won)
		{ 1586, 1396241547 }, -- 7. server/Services/PetCareService: local function grantXp(player, key, xp, source)
		{ 2260, 4096577416 }, -- 8. shared/BattleSim: local function finish(self, winnerSide, reason, events)
		{ 1046, 2174701758 }, -- 9. shared/BattleCatalog: local function scaledMedal(medal, tierId)
		{ 566, 2914366389 }, -- 10. shared/BattleCatalog: function BattleCatalog.RealLoss(seconds, dealtShare)
		{ 769, 3954764753 }, -- 11. shared/BattleCatalog: function BattleCatalog.RingRewards(round, incomePerSecond, isRecord)
		{ 1137, 326658788 }, -- 12. shared/BattleCatalog: function BattleCatalog.DungeonRewards(floorIndex, room, waves, incomePerSecond, double)
	}

	local function adler32(text)
		local a, b = 1, 0
		for i = 1, #text do
			a = (a + text:byte(i)) % 65521
			b = (b + a) % 65521
		end
		return b * 65536 + a
	end

	local function sourceOf(path)
		local inst = K.moduleInstance(path)
		local ok, src = pcall(function()
			return inst.Source
		end)
		if ok and type(src) == "string" and #src > 0 then
			return (src:gsub("\r", ""))
		end
		return nil
	end

	local KEPT_BLOCKS = {
		{ "server/Services/BattleService", "local function grantTokens(player, n)", "-- pet XP to every key of the team" },
		{ "server/Services/BattleService", "local function payDuelForfeit(b, part)", "-- gives a forfeit penalty back" },
		{ "server/Services/BattleService", "local function payDuel(b, part, res)", "local function payRaid(b, part, res)" },
		{ "server/Services/BattleService", "local function payRaid(b, part, res)", "-- Dungeon is absent on purpose" },
		{ "server/Services/BattleService", "local function payOnce(b, part, res)", "-- Spectators: a player in no battle" },
		{ "server/Services/EventService", "local function payRaider(battleId, result, uid, won)", "local function onBattleEnded(battleId, result)" },
		{ "server/Services/PetCareService", "local function grantXp(player, key, xp, source)", "-- Plots (TycoonService) and station models" },
		{ "shared/BattleSim", "local function finish(self, winnerSide, reason, events)", "local function byDamage(self)" },
		{ "shared/BattleCatalog", "local function scaledMedal(medal, tierId)", "function BattleCatalog.EventPets()" },
		{ "shared/BattleCatalog", "function BattleCatalog.RealLoss(seconds, dealtShare)", "-- The Champion Ring (Phase 4 3.8" },
		{ "shared/BattleCatalog", "function BattleCatalog.RingRewards(round, incomePerSecond, isRecord)", "-- Duels (4.2)" },
		{ "shared/BattleCatalog", "function BattleCatalog.DungeonRewards(floorIndex, room, waves, incomePerSecond, double)", "-- the boss chest of a run" },
	}

	local function blockOf(row)
		local src = sourceOf(row[1])
		if not src then
			return nil, "no source for " .. row[1]
		end
		local from = src:find(row[2], 1, true)
		local to = from and src:find(row[3], from + #row[2], true)
		if not from or not to then
			return nil, "block not found in " .. row[1] .. ": " .. row[2]
		end
		return src:sub(from, to - 1)
	end

	-- the keys of `want` and `got` that differ, as text
	local function recordDiff(want, got)
		local bad = {}
		for k, v in pairs(want) do
			if got[k] ~= v then
				bad[#bad + 1] = k .. ": recorded " .. tostring(v) .. ", paid " .. tostring(got[k])
			end
		end
		for k, v in pairs(got) do
			if want[k] == nil then
				bad[#bad + 1] = k .. ": not in the record (paid " .. tostring(v) .. ")"
			end
		end
		table.sort(bad)
		return bad
	end

	local function dump(label, map)
		local keys = {}
		for k in pairs(map) do
			keys[#keys + 1] = k
		end
		table.sort(keys)
		for _, k in ipairs(keys) do
			local v = map[k]
			T.info("*" .. label .. " [" .. fmt("%q", k) .. "] = " .. (type(v) == "string" and fmt("%q", v) or tostring(v)) .. ",")
		end
	end

	S.hc_pay_same = scenario("hc_pay_same", function(add)
		local bs, data = BS(), DS()
		local St = svcState()
		local got = {}
		local function put(key, value)
			if type(value) == "boolean" or value == nil then
				value = tostring(value)
			end
			got[key] = value
		end
		local function putWallet(part, p, w0)
			local w = wallet(p)
			put(part .. ".wallet.Cash", w.Cash - w0.Cash)
			put(part .. ".wallet.Tokens", w.Tokens - w0.Tokens)
			put(part .. ".wallet.Gems", w.Gems - w0.Gems)
		end
		local function putPets(part, p, ids)
			for i, id in ipairs(ids) do
				local level, xp = levelOf(p, id)
				put(part .. ".pet" .. i .. ".Level", level)
				put(part .. ".pet" .. i .. ".Xp", xp)
			end
		end
		bs.SetDoubleRewards(false)

		-- 1. the Ring: ten rounds (round 10 is the boss round: its tokens), then LEAVE between two rounds
		local a = add(newPlayer("HcPayRing", 990401, { { LONG[1], 1 }, { LONG[2], 19, 30 }, { LONG[3], 3, 15 } }))
		T.check(claimHome(a) ~= nil, "pay same: (setup) the climber claims a home")
		St.rng = Random.new(RING_SEED)
		local w0 = wallet(a)
		if startRing(a, "pay same ring") then
			for round = 1, 10 do
				local e = winRound(a, round, 0.6)
				local rw = e and e.Rewards or {}
				local key = "ring.r" .. round
				put(key .. ".Cash", rw.Cash)
				put(key .. ".Xp", rw.Xp)
				put(key .. ".Tokens", rw.Tokens)
				put(key .. ".LevelUps", rw.LevelUps)
				put(key .. ".Record", rw.Record)
			end
			local markF = K.logSize()
			bs.Forfeit(a)
			advance(0.4)
			local eF = lastMsg(a, "End", markF)
			local run = eF and type(eF.Rewards) == "table" and type(eF.Rewards.Run) == "table" and eF.Rewards.Run or {}
			for _, k in ipairs({ "Wins", "Cash", "Xp", "Tokens", "Round", "Start", "Record", "Best" }) do
				put("ring.run." .. k, run[k])
			end
			put("ring.end.Xp", eF and eF.Rewards and eF.Rewards.Xp)
			afterRun(a)
		end
		putWallet("ring", a, w0)
		putPets("ring", a, LONG)
		put("ring.save.Best", data.GetRing(a).Best)
		put("ring.save.Runs", data.GetRing(a).Runs)

		-- 2. a ring run lost in round 2 (a real loss: 21 s): the loss third
		w0 = wallet(a)
		local okL = startRing(a, "pay same ring loss")
		if okL then
			local e1 = winRound(a, 1, 0.6)
			put("ringloss.r1.Cash", e1 and e1.Rewards.Cash)
			put("ringloss.r1.Record", e1 and e1.Rewards.Record)
			put("ringloss.r1.LevelUps", e1 and e1.Rewards.LevelUps)
			local t0 = Mock.Clock.now
			local b2 = battleOf(a)
			while not (b2 and b2.Round == 2 and b2.State == "Running") and Mock.Clock.now - t0 < 8 do
				advance(0.1)
				b2 = battleOf(a)
			end
			if T.check(b2 ~= nil and b2.Round == 2, "pay same ring loss: (setup) round 2 runs") then
				stall(b2)
				advance(21)
				local markW = K.logSize()
				knockOut(b2, 1)
				advance(0.6)
				local eW = lastMsg(a, "End", markW)
				local rw = eW and eW.Rewards or {}
				put("ringloss.end.Reason", eW and eW.Reason)
				put("ringloss.end.Xp", rw.Xp)
				put("ringloss.end.LevelUps", rw.LevelUps)
				put("ringloss.run.Wins", rw.Run and rw.Run.Wins)
				put("ringloss.run.Cash", rw.Run and rw.Run.Cash)
				put("ringloss.run.Xp", rw.Run and rw.Run.Xp)
				for i, id in ipairs(LONG) do
					local row = find(rw.Pets, id) or {}
					put("ringloss.pets" .. i .. ".Before", row.Before)
					put("ringloss.pets" .. i .. ".After", row.After)
				end
			end
			afterRun(a)
		end
		putWallet("ringloss", a, w0)
		putPets("ringloss", a, LONG)
		put("ringloss.save.Runs", data.GetRing(a).Runs)

		-- 3. a dungeon floor: four rooms, the first clear, the chest, the End card's totals
		local d = add(newPlayer("HcPayDgn", 990402, { { LONG[1], 1 }, { LONG[2], 19, 100 }, { LONG[3], 3, 15 } }))
		w0 = wallet(d)
		local run = startSolo(d, 1)
		if T.check(run ~= nil, "pay same dungeon: (setup) a solo run on floor 1") then
			local uid = d.UserId
			for room = 1, 4 do
				local markR = K.logSize()
				roomEnds(run, room, "Cleared", uid)
				local loot = dstates(d, "Loot", markR)[1] or {}
				for _, k in ipairs({ "Cash", "Tokens", "Xp", "LevelUps" }) do
					put("dgn.r" .. room .. "." .. k, loot[k])
				end
			end
			local markC = K.logSize()
			DGS().Dg.enterTreasure(run)
			local chest = run.Pocket and run.Pocket.Rooms[5] and run.Pocket.Rooms[5].Chests and run.Pocket.Rooms[5].Chests[1]
			if chest then
				Mock.Teleport(d, CFrame.new(chest.CFrame:PointToWorldSpace(Vector3.new(0, 2, 3))))
			end
			advance(0.6)
			put("dgn.chest.Opened", DGS().OpenChest(d, 1))
			advance(0.1)
			local card = dstates(d, "Chest", markC)[1] or {}
			put("dgn.chest.Kind", card.Kind)
			put("dgn.chest.Amount", card.Amount)
			local markE = K.logSize()
			DGS().Dg.endRun(run, true, "Cleared")
			advance(0.3)
			local ends = dstates(d, "End", markE)
			local eD = ends[#ends] or {}
			local totals = type(eD.Totals) == "table" and eD.Totals or {}
			for _, k in ipairs({ "Cash", "Tokens", "Xp", "Gems" }) do
				put("dgn.end." .. k, totals[k])
			end
			put("dgn.end.Cleared", eD.Cleared)
			put("dgn.end.FirstTokens", type(eD.FirstClear) == "table" and eD.FirstClear.Tokens or nil)
			put("dgn.end.FirstGems", type(eD.FirstClear) == "table" and eD.FirstClear.Gems or nil)
			put("dgn.end.Unlocked", eD.Unlocked)
			put("dgn.end.NewBest", eD.NewBest)
			advance(5)
		end
		putWallet("dgn", d, w0)
		putPets("dgn", d, LONG)
		local recD = data.GetDungeon(d)
		put("dgn.save.Best", recD.Best)
		put("dgn.save.Clears", recD.Clears)
		put("dgn.save.Runs", recD.Runs)

		-- 4. a lost dungeon room (a real loss): the loss third
		w0 = wallet(d)
		run = startSolo(d, 1)
		if T.check(run ~= nil, "pay same dungeon loss: (setup) a second solo run") then
			local markW = K.logSize()
			roomEnds(run, 1, "Wipe", d.UserId)
			advance(0.3)
			local loot = dstates(d, "Loot", markW)[1] or {}
			put("dgnloss.loot.Xp", loot.Xp)
			put("dgnloss.loot.Loss", loot.Loss)
			local ends = dstates(d, "End", markW)
			local eW = ends[#ends] or {}
			put("dgnloss.end.Reason", eW.Reason)
			put("dgnloss.end.Xp", type(eW.Totals) == "table" and eW.Totals.Xp or nil)
			for i, id in ipairs(LONG) do
				local row = find(eW.Pets, id) or {}
				put("dgnloss.pets" .. i .. ".Before", row.Before)
				put("dgnloss.pets" .. i .. ".After", row.After)
			end
			advance(5)
		end
		putWallet("dgnloss", d, w0)
		putPets("dgnloss", d, LONG)
		put("dgnloss.save.Runs", data.GetDungeon(d).Runs)

		-- 5. a 3-player raid: 8 s of the real fight (seeded), then the boss falls: the medals by the real shares
		raidSetUp(5000)
		local raiders = {
			add(newPlayer("HcPayRaidA", 990411, { { "cloudy_dragon", 44, 50 }, { "ember_phoenix", 40, 50 }, { "aurora_fox", 36, 50 } })),
			add(newPlayer("HcPayRaidB", 990412, { { "twilight_dragon", 30, 50 }, { "moonlit_owl", 28, 50 }, { "candy_unicorn", 26, 50 } })),
			add(newPlayer("HcPayRaidC", 990413, { { COMMON[1], 22, 50 }, { COMMON[2], 21, 50 }, { COMMON[3], 20, 50 } })),
		}
		local raidPets = { { "cloudy_dragon", "ember_phoenix", "aurora_fox" }, { "twilight_dragon", "moonlit_owl", "candy_unicorn" }, COMMON }
		local before = {}
		for i, p in ipairs(raiders) do
			toArena(p, i * 2, 0)
			before[i] = wallet(p)
		end
		St.rng = Random.new(RAID_SEED)
		local idR, okAll = nil, true
		for _, p in ipairs(raiders) do
			local okE, idE = bs.EnterRaid(p)
			idR = idR or idE
			okAll = okAll and okE == true and idE == idR
		end
		if T.check(okAll, "pay same raid: (setup) three raiders in one Mid fight", tostring(idR)) then
			advance(8.0)
			local markK = K.logSize()
			killBoss(idR)
			advance(0.4)
			for i, p in ipairs(raiders) do
				local eEnd = lastMsg(p, "End", markK)
				local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
				local key = "raid.p" .. i
				put(key .. ".Won", eEnd and eEnd.Won)
				put(key .. ".Tier", rw.Tier)
				put(key .. ".Share", type(rw.Share) == "number" and fmt("%.3f", rw.Share) or tostring(rw.Share))
				put(key .. ".Damage", rw.Damage)
				put(key .. ".Tokens", rw.Tokens)
				put(key .. ".Gems", rw.Gems)
				put(key .. ".Xp", rw.Xp)
				put(key .. ".LevelUps", rw.LevelUps)
				put(key .. ".EventPet", tostring(rw.EventPet))
				put(key .. ".SatOut", rw.SatOut)
				putWallet(key, p, before[i])
				putPets(key, p, raidPets[i])
				local rec = data.GetBattle(p)
				put(key .. ".save.Raids", rec.Raids)
				put(key .. ".save.RaidBestDamage", rec.RaidBestDamage)
				put(key .. ".save.RaidRewardAt", rec.RaidRewardAt)
			end
		end
		raidTearDown()

		-- 6. a duel (the other payer that ignores the helper's list): the winner's and the loser's pay
		local da = add(newPlayer("HcPayDuelA", 990421, { { COMMON[1], 10, 1 }, { COMMON[2], 10, 1 }, { COMMON[3], 10, 1 } }))
		local db = add(newPlayer("HcPayDuelB", 990422, { { COMMON[1], 10, 1 }, { COMMON[2], 10, 1 }, { COMMON[3], 10, 1 } }))
		toArena(da, 4, 0)
		toArena(db, -4, 0)
		local wa, wb = wallet(da), wallet(db)
		St.rng = Random.new(RAID_SEED + 1)
		local okDu, idDu = bs.StartDuel(da, db)
		if T.check(okDu == true, "pay same duel: (setup) a duel starts", tostring(idDu)) then
			advance(0.5)
			local loser = simTeam(idDu, db)
			holdAttacks(idDu, da)
			holdAttacks(idDu, db)
			loser.damage = 50
			local markDu = K.logSize()
			for _, u in ipairs(loser.units) do
				u.hp = 0
				u.alive = false
				u.state = 5
			end
			advance(0.5)
			for i, p in ipairs({ da, db }) do
				local eEnd = lastMsg(p, "End", markDu)
				local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
				local key = "duel.p" .. i
				put(key .. ".Outcome", eEnd and eEnd.Outcome)
				put(key .. ".Trophies", rw.Trophies)
				put(key .. ".Tokens", rw.Tokens)
				put(key .. ".Xp", rw.Xp)
				put(key .. ".LevelUps", rw.LevelUps)
				putWallet(key, p, i == 1 and wa or wb)
				putPets(key, p, COMMON)
			end
			advance(5)
		end

		-- the comparison, and its own proof that it can fail
		local n = 0
		for _ in pairs(got) do
			n = n + 1
		end
		if next(PAY_RECORD) == nil then
			dump("PAY_RECORD", got)
			T.fail("pay same: no record yet: the " .. n .. " numbers above are what this build pays (record them on the lane's base, before the first src edit)")
		else
			for _, part in ipairs({ "ring.", "ringloss.", "dgn.", "dgnloss.", "raid.", "duel." }) do
				local want, have = {}, {}
				for k, v in pairs(PAY_RECORD) do
					if k:sub(1, #part) == part then
						want[k] = v
					end
				end
				for k, v in pairs(got) do
					if k:sub(1, #part) == part then
						have[k] = v
					end
				end
				local bad = recordDiff(want, have)
				T.check(next(want) ~= nil and #bad == 0, "pay same: '" .. part .. "' pays every player exactly what the base paid (Cash, Tokens, Gems, XP, levels)", joined(bad))
			end
			local bad = recordDiff(PAY_RECORD, got)
			if #bad > 0 then
				dump("paid", got)
			end
			T.check(n >= 150, "pay same: the record covers the run (" .. n .. " numbers)")
			-- the same record with ONE number changed must fail the same comparison (a check that cannot fail proves nothing)
			for _, key in ipairs({ "ring.wallet.Cash", "ring.r10.Tokens", "dgn.end.FirstTokens", "raid.p1.Tokens", "raid.p3.pet1.Xp", "duel.p1.LevelUps", "ringloss.end.Xp" }) do
				local tampered = {}
				for k, v in pairs(PAY_RECORD) do
					tampered[k] = v
				end
				local was = tampered[key]
				tampered[key] = type(was) == "number" and was + 1 or "tampered"
				local found = recordDiff(tampered, got)
				T.check(type(was) == "number" and #found == #bad + 1, "pay same: the record with '" .. key .. "' changed by 1 fails the comparison", fmt("%s differences, %s without the change", #found, #bad))
			end
		end

		-- the functions that are called and never edited keep their bytes
		if next(KEPT_BYTES) == nil then
			for i, row in ipairs(KEPT_BLOCKS) do
				local text, why = blockOf(row)
				T.info("*KEPT_BYTES [" .. i .. "] = { " .. (text and (#text .. ", " .. adler32(text)) or ("nil --[[ " .. tostring(why) .. " ]]")) .. " }, -- " .. row[1] .. ": " .. row[2])
			end
			T.fail("pay same: no byte record yet for the " .. #KEPT_BLOCKS .. " functions that must keep their bytes")
		else
			for i, row in ipairs(KEPT_BLOCKS) do
				local text, why = blockOf(row)
				local want = KEPT_BYTES[i] or {}
				T.check(text ~= nil and #text == want[1] and adler32(text) == want[2], "pay same: kept bytes: " .. row[1] .. " '" .. row[2] .. "' is the base's text",
					text and fmt("%d B, sum %d (the base: %s B, sum %s)", #text, adler32(text), tostring(want[1]), tostring(want[2])) or tostring(why))
			end
			local text = blockOf(KEPT_BLOCKS[4])
			T.check(text ~= nil and adler32(text .. " ") ~= KEPT_BYTES[4][2] and #(text .. " ") ~= KEPT_BYTES[4][1], "pay same: kept bytes: one more byte in the raid payer fails its pin")
		end
	end)

	return S
end

local function clientScenarios()
	local S = {}
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
