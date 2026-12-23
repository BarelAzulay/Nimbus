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
--   The second round (the design read of the lane note, its section 13; the cases live in the table X): the Ups rules that
--   were written and never run (a pet that levels in two rounds, ten rounds, a three-member room), a Draw, the shutdown
--   and error ends, "no card: the toast is kept" (an End that cannot be sent, an end that fails after its payer), junk
--   in run.Ups / a member's Ups (white-box), the largest payloads; a share just under a medal (never sent as the
--   medal's share), a watcher who walks in, the best raiders leaving, long 2- and 3-byte names, the last Share of a lost
--   fight, a shutdown and a result without Shares; in hc_pay_same the rng's next number, the helper's AddPetXp fallback,
--   a Pro pack owner (the source string is money) and every level-up's source.
--   Review round 1 (the stage S adversarial review, 2026-11-29): in hc_c21_quiet_rounds a WON round whose end fails after
--   its payer still gets the run-over toast (the only message that says what was paid) and a text owed for a won round
--   is dropped when the run goes on; the raid of part F is the positive control of the two "no Share" lines; in
--   hc_i3_live_share a raid whose end fails (no last Share, the End "Error" still goes out) and a fight with no damage
--   at all (every Share 0, no "Top damage" part); and a fourth scenario:
--   hc_probe_exploit      the exploiter's sequences through the REAL remotes (written by the review as a scratch patch,
--                         folded in here so later stages keep them): LEAVE x41 in the frame the champion falls, LEAVE and
--                         Ring replayed between two rounds and with no run at all, the same account back after a
--                         disconnect in a ring round and in a raid, a leaver who watches its old fight, 600 commands
--                         against the Share rate, the same room's end and Quit replayed. Nothing is paid twice, nobody
--                         who left is paid, no Share reaches anyone but a raider still in. Its "nothing happened" lines
--                         are green on the base; the same scenario holds their positive controls (Run.Ups, the live and
--                         the last Share, "Top damage", the End's Ups), which are red there.
-- Plain Lua 5.1 syntax only. Deterministic: the mock clock, fixed user ids, BattleService's rng pinned in every scenario.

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
			-- (lane hc-chest) the chests rolled from the base formula's inputs of that seed, so the pay record stays the
			-- base's (the chest input is a server-only secret now: Dg.chestInput)
			run.ChestIn = { 4242 + 7919, 4242 + 2 * 7919, 4242 + 3 * 7919, 4242 + 4 * 7919 }
		end
		return run
	end

	-- `uid`: the member who qualified, or a list of them (a member left out is in the room and did not qualify)
	local function roomEnds(run, room, reason, uid)
		run.Room = room
		run.State = "Fight"
		run.Battle = nil
		local result = { Reason = reason, Duration = reason == "Cleared" and 30 or 25, Fighters = type(uid) == "table" and uid or { uid }, Damage = {}, Hp = { [2] = reason == "Cleared" and 0 or 0.9 } }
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
			-- (what the white-box cases swap out comes back whatever fails: pet care, the champions, the BattleState remote)
			local care0, champion0 = St.deps.PetCareService, BC().ChampionTeam
			local players = {}
			local function add(p)
				players[#players + 1] = p
				return p
			end
			quietReplication()
			local ok, err = pcall(fn, add)
			St.deps.PetCareService, BC().ChampionTeam = care0, champion0
			St.remotes.BattleState = nil -- (a "missing" remote is looked up again)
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
	-- The second round of checks: the design read of the lane note, folded in (the note's section 13). One function a
	-- case in the table X, so no scenario runs out of upvalues; each case is called from the scenario that owns its rule.
	------------------------------------------------------------------------------------------------
	local X = {}

	-- a share as it goes on the wire (the note 2.6): rounded to 0.001 and kept on the raw share's side of every medal's
	-- MinShare (24.96% reads 0.249, never the 0.25 that says Gold). Written from the note, not copied from the service.
	local function wire(share)
		share = tonumber(share) or 0
		local n = floor(share * 1000 + 0.5)
		for _, tier in ipairs(BC().Raid.Tiers) do
			local m = tier.MinShare
			if m > 0 and share < m and n / 1000 >= m then
				n = n - 1
			elseif m > 0 and share >= m and n / 1000 < m then
				n = n + 1
			end
		end
		return n / 1000
	end

	-- the three LONG pets at these levels, each 1 XP short of its next level
	function X.pets(p, l1, l2, l3)
		setPet(p, LONG[1], l1, 1)
		setPet(p, LONG[2], l2, 1)
		setPet(p, LONG[3], l3, 1)
	end

	-- the last End of `p` after `mark`: the payload, its Rewards, its Rewards.Run (empty tables when missing)
	function X.lastEnd(p, mark)
		local e = lastMsg(p, "End", mark)
		local rw = e and type(e.Rewards) == "table" and e.Rewards or {}
		return e, rw, type(rw.Run) == "table" and rw.Run or {}
	end

	-- a level-up list as text, in the order of `ids`: "4 / 20 ready / 6 (3)" = Lv 4, Lv 20 with Ready = true, Lv 6, three
	-- entries in all ("-" = that pet is not in the list)
	function X.upsText(ups, ids)
		if type(ups) ~= "table" then
			return "no list"
		end
		local out = {}
		for i, id in ipairs(ids) do
			local u = findName(ups, nameOf(id))
			if not u then
				out[i] = "-"
			elseif u.Ready == true then
				out[i] = tostring(u.Level) .. " ready"
			elseif u.Ready ~= nil then
				out[i] = tostring(u.Level) .. " Ready=" .. tostring(u.Ready)
			else
				out[i] = tostring(u.Level)
			end
		end
		return table.concat(out, " / ") .. " (" .. #ups .. ")"
	end

	-- how many loss rows carry Ready = true
	function X.readyRows(rows)
		local n = 0
		for _, row in ipairs(type(rows) == "table" and rows or {}) do
			if row.Ready == true then
				n = n + 1
			end
		end
		return n
	end

	-- waits until the run's round `round` runs (its Start is out); -> its battle | nil
	function X.waitRound(p, round)
		local t0 = Mock.Clock.now
		local b = battleOf(p)
		while not (b and b.Round == round and b.State == "Running") and Mock.Clock.now - t0 < 8 do
			advance(0.1)
			b = battleOf(p)
		end
		if not (b and b.Round == round and b.State == "Running") then
			T.fail("(setup) round " .. round .. " of " .. p.Name .. " never started", tostring(b and b.Round))
			return nil
		end
		stall(b) -- (at once: a strong team would beat the champion before the next look)
		advance(0.3)
		return b
	end

	-- starts a run for a team that would beat round 1's champion before the first look: the champion is stalled at once
	function X.startStalled(p, label)
		toRing(p)
		local ok, id = BS().StartRing(p)
		local run = svcState().ringRuns[p]
		local b = run and run.Battle or nil
		if b then
			stall(b)
		end
		advance(0.5)
		return T.check(ok == true and b ~= nil and b.Mode == "Ring" and b.State == "Running", label .. ": (setup) the ring run starts", tostring(id)), b
	end

	function X.quit(p)
		Mock.FromClient(K.remoteFolder():FindFirstChild("DungeonRequest"), p, "Quit")
		advance(0.5)
	end

	-- the dungeon's last End of `p` after `mark` ({} when none)
	function X.dungeonEnd(p, mark)
		local ends = dstates(p, "End", mark)
		return ends[#ends] or {}, #ends
	end

	-- junk a level-up list may hold (white-box): nothing built from it may throw
	X.JUNK = {
		{ "a number", function()
			return 7
		end },
		{ "junk entries", function()
			return { [LONG[1]] = "x", [LONG[2]] = { Name = {}, Level = "x", Ready = "yes" }, [LONG[3]] = false }
		end },
		{ "a table that throws when read", function()
			return setmetatable({}, { __index = function()
				error("hc-fight: a junk level-up list was read without a guard (test)", 0)
			end })
		end },
	}

	-- gap 6a: ten rounds, twelve level-ups in nine of them: Run.Ups is each pet once, at its last level
	function X.tenRounds(a)
		setPet(a, LONG[1], 1)
		setPet(a, LONG[2], 19, 30)
		setPet(a, LONG[3], 3, 15)
		if not startRing(a, "C21 ring ten rounds") then
			return
		end
		local mark0 = K.logSize()
		local ups = {}
		for round = 1, 10 do
			local e = winRound(a, round, 0.6)
			ups[round] = e and type(e.Rewards) == "table" and tostring(e.Rewards.LevelUps) or "no End"
		end
		T.check(table.concat(ups, ",") == "3,1,0,2,1,1,1,1,1,1", "C21 ring ten rounds: (setup) the level-ups a round are 3, 1, 0, 2, 1, 1, 1, 1, 1, 1 (Rewards.LevelUps)", table.concat(ups, ","))
		local markF = K.logSize()
		BS().Forfeit(a)
		advance(0.4)
		local _, _, run = X.lastEnd(a, markF)
		T.check(X.upsText(run.Ups, LONG) == "7 / 20 ready / 8 (3)", "C21 ring ten rounds: Run.Ups is three entries, each pet ONCE at its level when the run ended (Lv 7, 20, 8), Ready on the Lv 20 one",
			X.upsText(run.Ups, LONG))
		T.check(noted(a, "reached Lv", mark0) == 0 and noted(a, "won!", mark0) == 0, "C21 ring ten rounds: ...and ten won rounds sent no level-up and no round-won toast",
			noted(a, "reached Lv", mark0) .. " level-up toasts, " .. noted(a, "won!", mark0) .. " round toasts")
		afterRun(a)
	end

	-- gap 1: both sides knocked out in one step: the round ends "Draw" (only duels are judged by damage)
	function X.draw(a)
		X.pets(a, 3, 19, 5)
		local ok, b = startRing(a, "C21 ring draw")
		if not ok then
			return
		end
		advance(0.3)
		local mark = K.logSize()
		knockOut(b, 1)
		knockOut(b, 2)
		advance(0.6)
		local e, rw, run = X.lastEnd(a, mark)
		local third = BC().LossXp(BC().Ring.XpBase + BC().Ring.XpPerRound, 0.5, 1)
		T.check(e ~= nil and e.Reason == "Draw" and rw.Final == true and rw.Pets == nil and third > 0 and rw.Xp == third,
			"C21 ring draw: (setup) both sides fall in one step: the round ends Draw, pays the loss third (" .. third .. " XP a pet) and is the run's last End, without loss rows (the RUN OVER card)",
			e and fmt("%s, Final %s, Xp %s, Pets %s", tostring(e.Reason), tostring(rw.Final), tostring(rw.Xp), type(rw.Pets)) or "no End")
		T.check(X.upsText(run.Ups, LONG) == "4 / 20 ready / 6 (3)", "C21 ring draw: that End carries Run.Ups with the loss XP's level-ups (Ready on the Lv 20 pet): the only place they are said",
			X.upsText(run.Ups, LONG))
		T.check(noted(a, "Run over after round", mark) == 0, "C21 ring draw: no run-over toast (the RUN OVER card shows the run; a reason no rule names is quiet)", joined(notes(a, mark)))
		T.check(noted(a, "reached Lv", mark) == 0, "C21 ring draw: ...and no level-up toast", joined(notes(a, mark)))
		afterRun(a)
	end

	-- gap 7: a shutdown in a round and between two rounds, an error between two rounds
	function X.shutdown(a)
		local bs = BS()
		X.pets(a, 3, 19, 5)
		if startRing(a, "C21 ring shutdown in a round") then
			winRound(a, 1, 0.3)
			if X.waitRound(a, 2) then
				local mark = K.logSize()
				bs.Shutdown()
				advance(0.3)
				bs.SetClosing(false)
				local e, rw, run = X.lastEnd(a, mark)
				T.check(e ~= nil and e.Reason == "Shutdown" and rw.Void == true and rw.Final == true and run.Wins == 1, "C21 ring shutdown: (setup) a shutdown in round 2: the void round's End is the run's last, the win kept",
					e and tostring(e.Reason) or "no End")
				T.check(X.upsText(run.Ups, LONG) == "4 / 20 ready / 6 (3)", "C21 ring shutdown: the void End still carries Run.Ups for the round already won", X.upsText(run.Ups, LONG))
				T.check(noted(a, "ring round does not count", mark) == 1 and noted(a, "Run over after round", mark) == 0, "C21 ring shutdown: ...its 'does not count' toast stays, no run-over toast",
					joined(notes(a, mark)))
			end
			bs.SetClosing(false)
			afterRun(a)
		end
		X.pets(a, 3, 19, 5)
		if startRing(a, "C21 ring shutdown between two rounds") then
			winRound(a, 1, 0.6)
			local mark = K.logSize()
			bs.Shutdown()
			advance(0.3)
			bs.SetClosing(false)
			local e, rw, run = X.lastEnd(a, mark)
			T.check(e ~= nil and e.Reason == "Shutdown" and rw.Final == true and X.upsText(run.Ups, LONG) == "4 / 20 ready / 6 (3)", "C21 ring shutdown: a shutdown between two rounds: the End carries Run.Ups",
				e and (tostring(e.Reason) .. ", " .. X.upsText(run.Ups, LONG)) or "no End")
			T.check(noted(a, "Run over after round", mark) == 0, "C21 ring shutdown: ...and no run-over toast (the RUN OVER card shows the run)", joined(notes(a, mark)))
			afterRun(a)
		end
		X.pets(a, 3, 19, 5)
		if startRing(a, "C21 ring error between two rounds") then
			winRound(a, 1, 0.6)
			local mark = K.logSize()
			local champion = BC().ChampionTeam
			BC().ChampionTeam = function()
				error("hc-fight: no champion for the next round (test)", 0)
			end
			advance(3.4)
			BC().ChampionTeam = champion
			local e, rw, run = X.lastEnd(a, mark)
			T.check(e ~= nil and e.Reason == "Error" and rw.Final == true and X.upsText(run.Ups, LONG) == "4 / 20 ready / 6 (3)", "C21 ring error: the next round cannot start: the run ends Error between two rounds, its End carries Run.Ups",
				e and (tostring(e.Reason) .. ", " .. X.upsText(run.Ups, LONG)) or "no End")
			T.check(noted(a, "Run over after round", mark) == 0, "C21 ring error: ...and no run-over toast", joined(notes(a, mark)))
			T.check(noted(a, "could not start", mark) == 1, "C21 ring error: ...the reason's own toast stays", joined(notes(a, mark)))
			afterRun(a)
		end
	end

	-- gap 7 "End could not be sent: toast kept", gap 9 "the end fails after the payer ran": no card, so the toast still says it
	function X.noCard(a)
		local St = svcState()
		X.pets(a, 3, 19, 5)
		local okN, bN = startRing(a, "C21 ring unsent End (fainted)")
		if okN then
			advance(0.3)
			local mark = K.logSize()
			St.remotes.BattleState = false -- (white-box: the remote is "missing": send() answers false)
			winFainted(bN, a)
			advance(0.6)
			St.remotes.BattleState = nil
			T.check(lastMsg(a, "End", mark) == nil, "C21 ring unsent End: (setup) no End reaches the climber of a fainted run")
			T.check(noted(a, "Run over after round 1: 1 win", mark) == 1 and noted(a, "whole team fainted", mark) == 1, "C21 ring unsent End: with no End there is no card: the run-over toast and 'Your whole team fainted' are kept",
				joined(notes(a, mark)))
			afterRun(a)
		end
		X.pets(a, 3, 19, 5)
		local okW, bW = startRing(a, "C21 ring unsent End (wipe)")
		if okW then
			stall(bW)
			advance(21)
			local mark = K.logSize()
			St.remotes.BattleState = false
			knockOut(bW, 1)
			advance(0.6)
			St.remotes.BattleState = nil
			T.check(lastMsg(a, "End", mark) == nil and noted(a, "Run over after round 1: 0 wins", mark) == 1, "C21 ring unsent End: ...and a wiped run whose End cannot be sent keeps its run-over toast",
				joined(notes(a, mark)))
			afterRun(a)
		end
		X.pets(a, 3, 19, 5)
		local okF, bF = startRing(a, "C21 ring failed end")
		if okF then
			stall(bF)
			advance(21)
			local mark = K.logSize()
			-- (white-box) the end fails AFTER the payer ran and BEFORE any End went out: keeping the battle's result throws
			setmetatable(bF, { __newindex = function(t, k, v)
				if k == "Result" then
					error("hc-fight: the end fails after the payer (test)", 0)
				end
				rawset(t, k, v)
			end })
			knockOut(bF, 1)
			advance(0.6)
			setmetatable(bF, nil)
			local e = lastMsg(a, "End", mark)
			T.check(e ~= nil and e.Reason == "Error" and e.Rewards == nil, "C21 ring failed end: (setup) the round's end fails after its payer ran: the fail-safe's End Error carries no rewards",
				e and tostring(e.Reason) or "no End")
			T.check(noted(a, "Run over after round 1: 0 wins", mark) == 1, "C21 ring failed end: ...so the run-over toast is still sent: the only message with the run's totals on that path", joined(notes(a, mark)))
			advance(5)
			T.check(a:GetAttribute("InBattle") == nil and St.ringRuns[a] == nil, "C21 ring failed end: ...and the climber is free")
		end
		-- (review round 1) the other half of gap 9: the same failure after a WON round's payer. The climber is paid, the
		-- fail-safe's End carries no rewards and no between-round card comes, so the run-over toast must say what was paid
		-- (on the base the payer's own "Round 1 won!" toast had already gone out)
		X.pets(a, 3, 19, 5)
		local okV, bV = startRing(a, "C21 ring failed end (a won round)")
		if okV then
			stall(bV)
			advance(0.3)
			local cash0 = wallet(a).Cash
			local mark = K.logSize()
			setmetatable(bV, { __newindex = function(t, k, v)
				if k == "Result" then
					error("hc-fight: the end fails after the payer (test)", 0)
				end
				rawset(t, k, v)
			end })
			knockOut(bV, 2)
			advance(0.6)
			setmetatable(bV, nil)
			local e = lastMsg(a, "End", mark)
			local paid = wallet(a).Cash - cash0
			local l1, l2, l3 = levelOf(a, LONG[1]), levelOf(a, LONG[2]), levelOf(a, LONG[3])
			T.check(e ~= nil and e.Reason == "Error" and e.Rewards == nil and paid > 0 and l1 == 4 and l2 == 20 and l3 == 6,
				"C21 ring failed end (a won round): (setup) a WON round's end fails after its payer ran: the climber is paid (Cash, three level-ups) and the fail-safe's End Error carries no rewards",
				e and fmt("%s, Rewards %s, paid $%s, Lv %s / %s / %s", tostring(e.Reason), type(e.Rewards), tostring(paid), tostring(l1), tostring(l2), tostring(l3)) or "no End")
			local want = "Run over after round 1: 1 win, +$" .. tostring(paid) .. ", +" .. tostring(BC().Ring.XpBase + BC().Ring.XpPerRound) .. " XP"
			T.check(noted(a, want, mark) == 1 and noted(a, "Run over after round", mark) == 1,
				"C21 ring failed end (a won round): ...so the run-over toast is sent, once, with the win and what it paid: no card says it on that path", want .. " <> " .. joined(notes(a, mark)))
			advance(5)
			T.check(a:GetAttribute("InBattle") == nil and St.ringRuns[a] == nil, "C21 ring failed end (a won round): ...and the climber is free")
			if a:GetAttribute("InBattle") ~= nil then
				afterRun(a)
			end
		end
		-- (review round 1) ...and a text owed for a WON round is dropped when the run goes on: round 1's End cannot be sent,
		-- the run goes on, the climber runs off in round 2 and that End cannot be sent either. ONE run-over toast, round
		-- 2's own (sent at once: the server found the climber away), never round 1's old text beside it
		X.pets(a, 3, 19, 5)
		local okS, bS = startRing(a, "C21 ring owed text of a won round")
		if okS then
			stall(bS)
			advance(0.3)
			local mark1 = K.logSize()
			St.remotes.BattleState = false
			knockOut(bS, 2)
			advance(0.6)
			St.remotes.BattleState = nil
			local b2 = X.waitRound(a, 2)
			T.check(b2 ~= nil and lastMsg(a, "End", mark1) == nil and noted(a, "Run over after round", mark1) == 0,
				"C21 ring owed text: (setup) round 1 is won, its End cannot be sent, and the run goes on to round 2 without a run-over toast", joined(notes(a, mark1)))
			if b2 then
				local mark = K.logSize()
				St.remotes.BattleState = false
				toLobby(a)
				advance(1.8)
				St.remotes.BattleState = nil
				T.check(lastMsg(a, "End", mark) == nil and noted(a, "You left the ring", mark) == 1, "C21 ring owed text: (setup) the climber runs off in round 2 (the presence check's forfeit) and that End cannot be sent either",
					joined(notes(a, mark)))
				T.check(noted(a, "Run over after round 2: 1 win", mark) == 1 and noted(a, "Run over after round", mark) == 1,
					"C21 ring owed text: exactly ONE run-over toast, round 2's own: the text owed for the won round 1 was dropped when the run went on", joined(notes(a, mark)))
			end
			afterRun(a)
		end
	end

	-- gap 2: junk in run.Ups (white-box): the payer's End is whole, the run's last End still goes out, the climber is released
	function X.junkRing(a)
		local bs, St = BS(), svcState()
		X.pets(a, 3, 19, 5)
		if startRing(a, "C21 ring planted list") then
			winRound(a, 1, 0.6)
			local run = St.ringRuns[a]
			local planted = run ~= nil and type(run.Ups) == "table" and type(run.Ups[LONG[1]]) == "table"
			if planted then
				run.Ups[LONG[1]].Level = 77
			end
			local mark = K.logSize()
			bs.Forfeit(a)
			advance(0.4)
			local _, _, card = X.lastEnd(a, mark)
			T.check(planted and X.upsText(card.Ups, LONG) == "77 / 20 ready / 6 (3)", "C21 ring junk: (the positive control) the run keeps its level-ups in run.Ups, a map by pet key, and the last End is built from it",
				(planted and "planted, " or "no run.Ups to plant in, ") .. X.upsText(card.Ups, LONG))
			afterRun(a)
		end
		for _, case in ipairs(X.JUNK) do
			X.pets(a, 3, 19, 5)
			if startRing(a, "C21 ring junk (" .. case[1] .. ")") then
				winRound(a, 1, 0.6)
				local run = St.ringRuns[a]
				if run then
					run.Ups = case[2]()
				end
				X.pets(a, 4, 20, 6)
				local e2 = winRound(a, 2, 0.6)
				local rw2 = e2 and type(e2.Rewards) == "table" and e2.Rewards or {}
				T.check(rw2.Won == true and rw2.LevelUps == 3 and (rw2.Cash or 0) > 0 and rw2.Next == 3, "C21 ring junk: with " .. case[1] .. " in run.Ups a won round's End still carries its whole rewards (the payer did not throw)",
					e2 and fmt("Won %s, LevelUps %s, Cash %s", tostring(rw2.Won), tostring(rw2.LevelUps), tostring(rw2.Cash)) or "no End")
				if run then
					run.Ups = case[2]()
				end
				local mark = K.logSize()
				bs.Forfeit(a)
				advance(0.4)
				local e, rw, card = X.lastEnd(a, mark)
				T.check(e ~= nil and rw.Final == true and card.Wins == 2 and card.Ups == nil, "C21 ring junk: ...and the run's last End still goes out with the run's totals, without Ups",
					e and fmt("Final %s, Wins %s, Ups %s", tostring(rw.Final), tostring(card.Wins), type(card.Ups)) or "no End")
				advance(5)
				T.check(a:GetAttribute("InBattle") == nil and St.ringRuns[a] == nil, "C21 ring junk: ...and the run ends: the climber is released")
				if a:GetAttribute("InBattle") ~= nil then
					afterRun(a)
				end
			end
		end
		-- the loss rows: junk never stops them
		X.pets(a, 3, 19, 5)
		if startRing(a, "C21 ring junk (loss rows)") then
			winRound(a, 1, 0.3)
			local b2 = X.waitRound(a, 2)
			if b2 then
				local run = St.ringRuns[a]
				if run then
					run.Ups = X.JUNK[3][2]()
				end
				stall(b2)
				advance(21)
				local mark = K.logSize()
				knockOut(b2, 1)
				advance(0.6)
				local e, rw, card = X.lastEnd(a, mark)
				T.check(e ~= nil and e.Reason == "Wipe" and rw.Final == true and type(rw.Pets) == "table" and #rw.Pets == 3 and card.Wins == 1, "C21 ring junk: a lost round's End still carries its loss rows and the run's totals",
					e and fmt("%s, Final %s, Pets %s", tostring(e.Reason), tostring(rw.Final), type(rw.Pets) == "table" and tostring(#rw.Pets) or type(rw.Pets)) or "no End")
			end
			afterRun(a)
		end
	end

	-- gap 2: junk in a member's Ups (white-box): the room pays and moves on, the End goes out, the member is let go
	function X.junkDungeon(d)
		local dgs = DGS()
		local uid = d.UserId
		X.pets(d, 3, 19, 5)
		local run = startSolo(d, 1)
		if T.check(run ~= nil, "C21 dungeon planted list: (setup) a solo run") then
			roomEnds(run, 1, "Cleared", uid)
			local m = run.Members[uid]
			local planted = type(m.Ups) == "table" and type(m.Ups[LONG[1]]) == "table"
			if planted then
				m.Ups[LONG[1]].Level = 77
			end
			local mark = K.logSize()
			X.quit(d)
			local eQ = X.dungeonEnd(d, mark)
			T.check(planted and X.upsText(eQ.Ups, LONG) == "77 / 20 ready / 6 (3)", "C21 dungeon junk: (the positive control) a member keeps its level-ups in its own Ups, a map by pet key, and its End is built from it",
				(planted and "planted, " or "no member Ups to plant in, ") .. X.upsText(eQ.Ups, LONG))
			advance(5)
		end
		for _, case in ipairs(X.JUNK) do
			X.pets(d, 3, 19, 5)
			run = startSolo(d, 1)
			if T.check(run ~= nil, "C21 dungeon junk (" .. case[1] .. "): (setup) a solo run") then
				local m = run.Members[uid]
				m.Ups = case[2]()
				local markR = K.logSize()
				roomEnds(run, 1, "Cleared", uid)
				local loot = dstates(d, "Loot", markR)[1] or {}
				T.check(loot.Xp == 70 and loot.LevelUps == 3 and loot.Cash == 30 and run.State == "Corridor", "C21 dungeon junk: with " .. case[1] .. " in the member's Ups the room still pays, sends its Loot and moves on",
					fmt("Xp %s, LevelUps %s, Cash %s, State %s", tostring(loot.Xp), tostring(loot.LevelUps), tostring(loot.Cash), tostring(run.State)))
				m.Ups = case[2]()
				local mark = K.logSize()
				X.quit(d)
				local eQ, n = X.dungeonEnd(d, mark)
				T.check(n >= 1 and eQ.Ups == nil and type(eQ.Totals) == "table" and eQ.Totals.Xp == 70, "C21 dungeon junk: ...and its End still goes out with its totals, without Ups",
					fmt("%d End, Ups %s, Xp %s", n, type(eQ.Ups), tostring(type(eQ.Totals) == "table" and eQ.Totals.Xp)))
				T.check(dgs.St.runOf[d] == nil, "C21 dungeon junk: ...and the member is let go (no run holds it)")
				advance(5)
			end
		end
		X.pets(d, 3, 19, 5)
		run = startSolo(d, 1)
		if T.check(run ~= nil, "C21 dungeon junk (loss rows): (setup) a solo run") then
			run.Members[uid].Ups = X.JUNK[3][2]()
			local mark = K.logSize()
			roomEnds(run, 1, "Wipe", uid)
			advance(0.3)
			local eW = X.dungeonEnd(d, mark)
			T.check(eW.Reason == "Wipe" and type(eW.Pets) == "table" and #eW.Pets == 3, "C21 dungeon junk: a lost floor's End still carries its loss rows",
				fmt("%s, Pets %s", tostring(eW.Reason), type(eW.Pets) == "table" and tostring(#eW.Pets) or type(eW.Pets)))
			advance(5)
			T.check(dgs.St.runOf[d] == nil, "C21 dungeon junk: ...and the run ends: the member is let go")
		end
	end

	-- gap 6b: two members with the SAME three pets at different levels, and one who did not qualify: each End lists its own
	function X.party(add)
		local dgs = DGS()
		local x = add(newPlayer("HcQuietPartyX", 990211, { { LONG[1], 3, 1 }, { LONG[2], 19, 1 }, { LONG[3], 5, 1 } }))
		local y = add(newPlayer("HcQuietPartyY", 990212, { { LONG[1], 7, 1 }, { LONG[2], 12, 1 }, { LONG[3], 9, 1 } }))
		local z = add(newPlayer("HcQuietPartyZ", 990213, { { LONG[1], 30, 1 }, { LONG[2], 30, 1 }, { LONG[3], 30, 1 } }))
		local remote = K.remoteFolder():FindFirstChild("DungeonRequest")
		local info = DGB().GetInfo()
		local pad = info and (info.Pad or info.PromptPart)
		for i, p in ipairs({ x, y, z }) do
			if pad then
				Mock.Teleport(p, CFrame.new(pad.Position + Vector3.new(i * 2 - 4, 3.5, 0)))
			end
		end
		advance(0.05)
		for _, step in ipairs({ { x, "Create", 1 }, { y, "Join", x.UserId }, { y, "Ready", true }, { z, "Join", x.UserId }, { z, "Ready", true }, { x, "Start" } }) do
			Mock.FromClient(remote, step[1], step[2], step[3])
			advance(0.05)
		end
		advance(6.6)
		local run = dgs.St.runOf[x]
		if not T.check(run ~= nil and dgs.St.runOf[y] == run and dgs.St.runOf[z] == run, "C21 dungeon party: (setup) a three-member run") then
			return
		end
		run.Waves = 2
		local mark = K.logSize()
		roomEnds(run, 1, "Cleared", { x.UserId, y.UserId }) -- (z is in the room and did not qualify)
		local lx, ly = dstates(x, "Loot", mark)[1] or {}, dstates(y, "Loot", mark)[1] or {}
		T.check(lx.LevelUps == 3 and ly.LevelUps == 3 and #dstates(z, "Loot", mark) == 0, "C21 dungeon party: (setup) room 1 pays the two who qualified, three level-ups each, and not the third",
			fmt("%s / %s / %d Loot", tostring(lx.LevelUps), tostring(ly.LevelUps), #dstates(z, "Loot", mark)))
		T.check(noted(x, "reached Lv", mark) + noted(y, "reached Lv", mark) == 0, "C21 dungeon party: ...and no level-up toast for either", joined(notes(x, mark)))
		local markE = K.logSize()
		dgs.Dg.endRun(run, false, "Abandoned")
		advance(0.3)
		local ex, ey, ez = X.dungeonEnd(x, markE), X.dungeonEnd(y, markE), X.dungeonEnd(z, markE)
		T.check(X.upsText(ex.Ups, LONG) == "4 / 20 ready / 6 (3)", "C21 dungeon party: a member's End lists its own level-ups (Lv 4, Lv 20 ready, Lv 6)", X.upsText(ex.Ups, LONG))
		T.check(X.upsText(ey.Ups, LONG) == "8 / 13 / 10 (3)", "C21 dungeon party: ...the second member's End lists ITS levels of the same three pets (Lv 8, 13, 10, none ready), never the first member's",
			X.upsText(ey.Ups, LONG))
		T.check(ez.Reason == "Abandoned" and ez.Ups == nil, "C21 dungeon party: ...and a member who did not qualify (no XP) gets an End without Ups", tostring(ez.Reason) .. ", " .. X.upsText(ez.Ups, LONG))
		advance(5)
	end

	-- gap 8: the plan's largest case, three long names ALL ready to evolve, on all four last messages
	function X.sizes(a, add)
		local bs = BS()
		X.pets(a, 19, 19, 19)
		if X.startStalled(a, "C21 sizes ring") then
			winRound(a, 1, 0.6)
			local mark = K.logSize()
			bs.Forfeit(a)
			advance(0.4)
			local e, _, run = X.lastEnd(a, mark)
			local bytes = e and bs.EstimateBytes(e) or 0
			T.check(X.upsText(run.Ups, LONG) == "20 ready / 20 ready / 20 ready (3)" and bytes > 0 and bytes < 1024, "C21 sizes: the ring's last End with the three longest names ALL ready to evolve is under 1 KB",
				X.upsText(run.Ups, LONG) .. ", " .. bytes .. " B")
			T.info("*C21 sizes (three ready): the ring's last End after LEAVE is " .. bytes .. " B")
			afterRun(a)
		end
		X.pets(a, 19, 19, 19)
		local okW, bW = X.startStalled(a, "C21 sizes ring loss")
		if okW then
			advance(21)
			local mark = K.logSize()
			knockOut(bW, 1)
			advance(0.6)
			local e, rw = X.lastEnd(a, mark)
			local bytes = e and bs.EstimateBytes(e) or 0
			T.check(X.readyRows(rw.Pets) == 3 and bytes > 0 and bytes < 1024, "C21 sizes: a lost ring run's last End, three loss rows ALL ready to evolve, is under 1 KB",
				X.readyRows(rw.Pets) .. " ready rows, " .. bytes .. " B")
			T.info("*C21 sizes (three ready): a lost ring run's last End is " .. bytes .. " B")
			afterRun(a)
		end
		local s = add(newPlayer("HcQuietSizes", 990208, { { LONG[1], 19, 1 }, { LONG[2], 19, 1 }, { LONG[3], 19, 1 } }))
		local run = startSolo(s, 1)
		if T.check(run ~= nil, "C21 sizes dungeon: (setup) a solo run on floor 1") then
			for room = 1, 4 do
				roomEnds(run, room, "Cleared", s.UserId)
			end
			local mark = K.logSize()
			DGS().Dg.endRun(run, true, "Cleared")
			advance(0.3)
			local eD = X.dungeonEnd(s, mark)
			local bytes = bs.EstimateBytes(eD)
			T.check(type(eD.FirstClear) == "table" and X.upsText(eD.Ups, LONG) == "20 ready / 20 ready / 20 ready (3)" and bytes < 1024, "C21 sizes: a first-cleared floor's End with three ready pets is under DungeonState's 1 KB",
				X.upsText(eD.Ups, LONG) .. ", " .. bytes .. " B")
			T.info("*C21 sizes (three ready): a first-cleared floor's End is " .. bytes .. " B")
			advance(5)
		end
		X.pets(s, 19, 19, 19)
		run = startSolo(s, 1)
		if T.check(run ~= nil, "C21 sizes dungeon loss: (setup) a second solo run") then
			local mark = K.logSize()
			roomEnds(run, 1, "Wipe", s.UserId)
			advance(0.3)
			local eW = X.dungeonEnd(s, mark)
			local bytes = bs.EstimateBytes(eW)
			T.check(X.readyRows(eW.Pets) == 3 and bytes < 1024, "C21 sizes: a lost floor's End, three loss rows ALL ready to evolve, is under DungeonState's 1 KB", X.readyRows(eW.Pets) .. " ready rows, " .. bytes .. " B")
			T.info("*C21 sizes (three ready): a lost floor's End is " .. bytes .. " B")
			advance(5)
		end
	end

	------------------------------------------------------------------------------------------------
	-- hc_c21_quiet_rounds
	------------------------------------------------------------------------------------------------
	S.hc_c21_quiet_rounds = scenario("hc_c21_quiet_rounds", function(add)
		local bs, data = BS(), DS()
		bs.SetDoubleRewards(false)
		svcState().rng = Random.new(RING_SEED + 1) -- (every round's seed: the same fights every run; the wrapper puts the rng back)

		-- A. the Ring: a quiet round, then Rewards.Run.Ups on the LEAVE press after round 3. The second pet levels in TWO
		-- rounds (18 -> 19 in round 1, 19 -> 20 in round 3) and nothing levels in round 2: one entry a pet, its last level,
		-- Ready as it stands at the end (a list that grows a round, keeps the first level or freezes Ready fails here)
		local a = add(newPlayer("HcQuietRing", 990201, { { LONG[1], 3, 1 }, { LONG[2], 18, 1 }, { LONG[3], 5, 1 } }))
		T.check(claimHome(a) ~= nil, "C21 ring: (setup) the climber claims a home")
		if startRing(a, "C21 ring") then
			local e1, mark1 = winRound(a, 1, 1.0)
			local rw1 = e1 and e1.Rewards or {}
			T.check(rw1.Won == true and rw1.Next == 2 and rw1.LevelUps == 3, "C21 ring: round 1 is won and its three pets level up: Rewards.LevelUps = 3",
				fmt("Won %s, Next %s, LevelUps %s", tostring(rw1.Won), tostring(rw1.Next), tostring(rw1.LevelUps)))
			local shown = notes(a, mark1)
			T.check(#shown == 0, "C21 ring: a won round sends no toast at all (no 'Round 1 won!', no 'reached Lv': the between-round card says it)", joined(shown))
			local e2 = winRound(a, 2, 0.6)
			setPet(a, LONG[2], 19, 1) -- (white-box, between two rounds: the next round's XP takes it to its evolve level)
			local e3, mark3 = winRound(a, 3, 0.6)
			T.check(e2 ~= nil and e2.Rewards.LevelUps == 0 and e3 ~= nil and e3.Rewards.LevelUps == 1, "C21 ring: (setup) round 2 levels nobody, round 3 takes the second pet from Lv 19 to 20",
				fmt("%s / %s", tostring(e2 and e2.Rewards.LevelUps), tostring(e3 and e3.Rewards.LevelUps)))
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
			T.check(type(rwN.Run) == "table" and rwN.Run.Ups == nil, "C21 ring: ...the fainted End, with its loss rows, carries no Run.Ups either (one list an End)")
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
			-- (review round 1) the positive control of this scenario's two "no Share" lines (the ring run above, the duel
			-- below): a base that sends no Share at all passes those two and fails here
			local sharesR = msgs(r, "Share", 0)
			T.check(#sharesR >= 1 and sharesR[#sharesR].payload.Final == true, "I3: (the positive control of 'a ring run / a duel sends no Share') the raid of this scenario DOES send its raider a Share, the last one Final",
				#sharesR .. " Share messages")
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

		-- I to P. the second round (the design read of the lane note): the rules that were written and never run
		X.tenRounds(a) -- each pet once, at its last level, over ten rounds
		X.draw(a) -- a Draw: quiet, Run.Ups with the loss XP's level-ups
		X.shutdown(a) -- a shutdown in a round and between two rounds, an error between two rounds
		X.noCard(a) -- no End, or an end that failed after the payer: the run-over toast is kept
		X.junkRing(a) -- junk in run.Ups never stops a payer's End, the run's last End or the release
		X.junkDungeon(d) -- the same for a dungeon member's Ups
		X.party(add) -- two members with the same pets, one who did not qualify: each End its own list
		X.sizes(a, add) -- the plan's largest case: three long names all ready, under 1 KB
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

	-- `n` raiders with level-5 teams (the Starter tier)
	function X.raiders(add, prefix, firstId, n)
		local list = {}
		for i = 1, n do
			list[i] = add(newPlayer(prefix .. i, firstId + i, { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }))
		end
		return list
	end

	-- every raider walks into ONE fight, stops swinging and stands at its number of `damages`; a live Share is then due.
	-- -> the fight's id | nil
	function X.fight(label, list, damages)
		local bs = BS()
		for i, p in ipairs(list) do
			toArena(p, i * 2 - 9, 3)
		end
		local id, all = nil, true
		for _, p in ipairs(list) do
			local ok, idN = bs.EnterRaid(p)
			id = id or idN
			all = all and ok == true and idN == id
		end
		if not T.check(all, label .. ": (setup) " .. #list .. " raiders in one fight", tostring(id)) then
			return nil
		end
		advance(0.5)
		for _, p in ipairs(list) do
			holdAttacks(id, p)
		end
		advance(1.2) -- (a swing in flight lands first: the damage then stands still)
		for i, p in ipairs(list) do
			setDamage(id, p, damages[i])
		end
		advance(1.3)
		return id
	end

	-- every raider's last Share after `mark`: Final, before its End, the wanted number; the End's reason; Rewards.Share (when
	-- the fight paid) the same number
	function X.finals(label, list, mark, want, reason)
		local ok, why = true, ""
		for i, p in ipairs(list) do
			local eEnd, endEntry = lastMsg(p, "End", mark)
			local shares = msgs(p, "Share", mark)
			local last = shares[#shares]
			local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
			if not (eEnd and eEnd.Reason == reason and last and last.payload.Final == true and last.payload.Share == want[i] and last.index < endEntry.index and (rw.Share == nil or rw.Share == want[i])) then
				ok = false
				why = why .. fmt(" #%d: End %s, last Share %s (Final %s), Rewards.Share %s", i, tostring(eEnd and eEnd.Reason), tostring(last and last.payload.Share), tostring(last and last.payload.Final), tostring(rw.Share))
			end
		end
		T.check(ok, label .. ": every raider still in gets one last Share (Final) before its End: the result's own share", why)
	end

	-- gap 3: shares just under a medal (24.96%, 9.96%, 1.96%): half-up rounding would send the medal's own share
	function X.medalEdge(add, results, boss)
		raidSetUp(24000)
		local list = X.raiders(add, "HcShareEdge", 990330, 6)
		local damages = { 2496, 996, 196, 2400, 2300, 1612 } -- 10,000 in all
		local medals = { "Silver", "Bronze", "Helper", "Silver", "Silver", "Silver" }
		local sent = { 0.249, 0.099, 0.019, 0.24, 0.23, 0.161 }
		local id = X.fight("I3 medal edge", list, damages)
		if id then
			local ok, why = true, ""
			for i, p in ipairs(list) do
				local live = lastMsg(p, "Share", 0)
				if not (live and live.Share == sent[i]) then
					ok = false
					why = why .. fmt(" #%d: %s, want %s", i, tostring(live and live.Share), tostring(sent[i]))
				end
			end
			T.check(ok, "I3 medal edge: a live Share never reaches a medal's share the raw share has not reached (24.96% reads 0.249, 9.96% 0.099, 1.96% 0.019; the others to 0.001)", why)
			local mark = K.logSize()
			killBoss(id)
			advance(0.4)
			local res = results[id] or {}
			local shares = type(res.Shares) == "table" and res.Shares or {}
			local okPaid, okLast, okTier, okNear = true, true, true, true
			local whyPaid, whyLast, whyTier, whyNear = "", "", "", ""
			for i, p in ipairs(list) do
				local eEnd = lastMsg(p, "End", mark)
				local last = lastMsg(p, "Share", mark)
				local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
				if not (shares[p.UserId] == damages[i] / 10000 and rw.Tier == medals[i]) then
					okPaid = false
					whyPaid = whyPaid .. fmt(" #%d: share %s, %s", i, tostring(shares[p.UserId]), tostring(rw.Tier))
				end
				if not (last and last.Final == true and last.Share == sent[i] and last.Share == wire(shares[p.UserId])) then
					okLast = false
					whyLast = whyLast .. fmt(" #%d: %s, want %s", i, tostring(last and last.Share), tostring(sent[i]))
				end
				local derived = last and BC().RaidTier(last.Share, true, "Starter") or nil
				if not (derived and derived.Id == rw.Tier) then
					okTier = false
					whyTier = whyTier .. fmt(" #%d: a reader gets %s, paid %s", i, tostring(derived and derived.Id), tostring(rw.Tier))
				end
				if not (last and type(rw.Share) == "number" and math.abs(last.Share - rw.Share) <= 0.001 + 1e-9) then
					okNear = false
					whyNear = whyNear .. fmt(" #%d: %s vs %s", i, tostring(last and last.Share), tostring(rw.Share))
				end
			end
			T.check(okPaid, "I3 medal edge: (setup) the result's shares are 24.96%, 9.96%, 1.96% ... and the medals paid are Silver, Bronze, Helper, Silver, Silver, Silver", whyPaid)
			T.check(okLast, "I3 medal edge: the last Share (Final) follows the same rule: 0.249, 0.099, 0.019, never the medal's own share", whyLast)
			T.check(okTier, "I3 medal edge: ...so the medal a reader derives from the last Share is the medal that was paid, for every raider (nobody reads Gold for a Silver)", whyTier)
			T.check(okNear, "I3 medal edge: ...and the last Share is within 0.001 of Rewards.Share (the payer rounds half up; its bytes are pinned)", whyNear)
			local want = boss .. " (Starter) was defeated by 6 raiders! Top damage: " .. shownName(list[1]) .. ", 24%"
			T.check(noted(list[2], want, mark) == 1, "I3 medal edge: the win toast's percent does not reach a medal's share either (24.96% reads 24%, not the 25% of Gold)", want .. " <> " .. joined(notes(list[2], mark)))
		end
		raidTearDown()
	end

	-- gap 4b / 4c: the five best raiders leave; the boards' five rows are then all leavers
	function X.topLeft(add, boss)
		local bs = BS()
		raidSetUp(29000)
		local list = X.raiders(add, "HcShareTop", 990340, 8)
		local id = X.fight("I3 top left", list, { 900, 800, 700, 600, 500, 310, 150, 50 }) -- 4,010 in all
		if id then
			for i = 1, 5 do
				bs.LeaveRaid(list[i])
			end
			advance(1.2)
			local mark = K.logSize()
			killBoss(id)
			advance(0.4)
			local want = boss .. " (Starter) was defeated by 3 raiders! Top damage: " .. shownName(list[6]) .. ", 8%"
			T.check(noted(list[6], want, mark) == 1 and noted(list[1], want, mark) == 1, "I3 top left: when the best raiders left, the win toast names the best raider STILL IN with its own share (310 / 4,010 = 8%)",
				want .. " <> " .. joined(notes(list[6], mark)))
			local state = ES().GetState()
			local top = type(state) == "table" and type(state.LastRaid) == "table" and type(state.LastRaid.Top) == "table" and state.LastRaid.Top or {}
			T.check(#top == 5 and top[1].Name == shownName(list[1]) and top[5].Name == shownName(list[5]), "I3 top left: ...while the boards' list is what it was: the five best by damage, all of them leavers here",
				#top .. " rows, first " .. tostring(top[1] and top[1].Name))
		end
		raidTearDown()
	end

	-- gap 4a: a display name of 20 letters that are 3 or 2 bytes each: the NAME is shortened, not the line
	function X.longName(add, boss)
		local cases = { { "20 letters of 3 bytes", "\231\149\140" }, { "20 Hebrew letters", "\215\169" } }
		for n, case in ipairs(cases) do
			raidSetUp(34000 + n * 5000)
			local list = X.raiders(add, "HcShareName" .. n, 990350 + n * 10, 2)
			local letter = case[2]
			list[1].DisplayName = string.rep(letter, 20)
			local id = X.fight("I3 long name", list, { 600, 400 })
			if id then
				local mark = K.logSize()
				killBoss(id)
				advance(0.4)
				local head = boss .. " (Starter) was defeated by 2 raiders! Top damage: "
				local _, text = noted(list[2], "was defeated by 2 raiders!", mark)
				text = text or ""
				-- (a failure prints the bytes as numbers: a toast cut inside a letter is not valid UTF-8)
				local function bytes(s)
					return (s:gsub("[\128-\255]", function(c)
						return "<" .. c:byte() .. ">"
					end))
				end
				T.check(shownName(list[1]) == string.rep(letter, 20) and text:sub(1, #head) == head and text:sub(-5) == ", 60%" and #text <= 90,
					"I3 long name (" .. case[1] .. "): the win toast still ends in the raider's percent and is 90 bytes at most", #text .. " B: " .. bytes(text))
				local shown = text:sub(#head + 1, -6)
				local letters = (#shown - 1) / #letter
				T.check(shown:sub(-1) == "." and letters == floor(letters) and letters >= 5 and shown == string.rep(letter, letters) .. ".",
					"I3 long name (" .. case[1] .. "): ...the name is cut between two letters, never inside one (at least five stay, then a '.')", #shown .. " B: " .. bytes(shown))
			end
			raidTearDown()
		end
	end

	-- gap 7: the last Share of a fight that was lost (EndRaids: a timeout) and of one a shutdown ended
	function X.lostEnds(add)
		local bs = BS()
		raidSetUp(49000)
		local list = X.raiders(add, "HcShareLost", 990380, 2)
		local id = X.fight("I3 lost raid", list, { 300, 700 })
		if id then
			local mark = K.logSize()
			bs.EndRaids("Ended")
			advance(0.4)
			X.finals("I3 lost raid (EndRaids: a timeout)", list, mark, { 0.3, 0.7 }, "Timeout")
		end
		raidTearDown()
		raidSetUp(54000)
		list = X.raiders(add, "HcShareDown", 990385, 2)
		id = X.fight("I3 shutdown", list, { 200, 800 })
		if id then
			local mark = K.logSize()
			bs.Shutdown()
			advance(0.4)
			bs.SetClosing(false)
			X.finals("I3 shutdown", list, mark, { 0.2, 0.8 }, "Shutdown")
		end
		bs.SetClosing(false)
		raidTearDown()
	end

	-- gap 2: a result with no Shares entry at all (white-box: the sim gives no result) must not stop the loop
	function X.noShares(add)
		local bs, St = BS(), svcState()
		raidSetUp(59000)
		local list = X.raiders(add, "HcShareNone", 990390, 2)
		local id = X.fight("I3 no result", list, { 300, 700 })
		if id then
			St.battles[id].Sim.Result = function()
				error("hc-fight: the sim gives no result (test)", 0)
			end
			local mark = K.logSize()
			bs.EndRaids("Ended")
			advance(0.4)
			local ok, why = true, ""
			for i, p in ipairs(list) do
				local eEnd, endEntry = lastMsg(p, "End", mark)
				local shares = msgs(p, "Share", mark)
				local last = shares[#shares]
				if not (eEnd and last and last.payload.Final == true and last.payload.Share == 0 and last.index < endEntry.index) then
					ok = false
					why = why .. fmt(" #%d: End %s, last Share %s", i, tostring(eEnd and eEnd.Reason), tostring(last and last.payload.Share))
				end
			end
			T.check(ok, "I3 no result: a result without a Shares entry sends EVERY raider a last Share of 0 (one missing entry does not stop the others')", why)
		end
		raidTearDown()
	end

	-- (review round 1; the note's section 7, "the end fails") a raid whose end FAILS (BattleService.Debug.FailEnd: the
	-- fail-safe path) has no result: no last Share goes out, the row keeps its last live number, and the fail-safe's End
	-- "Error" still reaches every raider and lets them go
	function X.failedEnd(add)
		local bs, St = BS(), svcState()
		raidSetUp(64000)
		local list = X.raiders(add, "HcShareFail", 990440, 2)
		local id = X.fight("I3 failed end", list, { 300, 700 })
		if id then
			local live = {}
			for i, p in ipairs(list) do
				local e = lastMsg(p, "Share", 0)
				live[i] = e and e.Share or nil
			end
			T.check(live[1] == 0.3 and live[2] == 0.7, "I3 failed end: (the positive control) both raiders have their live Share before the end (0.3 and 0.7)", fmt("%s / %s", tostring(live[1]), tostring(live[2])))
			local mark = K.logSize()
			bs.Debug.FailEnd = 1
			killBoss(id)
			advance(0.4)
			local ok, why = true, ""
			for i, p in ipairs(list) do
				local ends = msgs(p, "End", mark)
				local eEnd = ends[#ends] and ends[#ends].payload or nil
				local finals = 0
				for _, e in ipairs(msgs(p, "Share", mark)) do
					if e.payload.Final == true then
						finals = finals + 1
					end
				end
				if not (#ends == 1 and eEnd.Reason == "Error" and eEnd.Rewards == nil and finals == 0 and p:GetAttribute("InBattle") == nil) then
					ok = false
					why = why .. fmt(" #%d: %d End (%s), %d last Share, InBattle %s", i, #ends, tostring(eEnd and eEnd.Reason), finals, tostring(p:GetAttribute("InBattle")))
				end
			end
			T.check((tonumber(bs.Debug and bs.Debug.FailEnd) or 0) == 0 and St.battles[id] == nil, "I3 failed end: (setup) the end of the fight failed (the injected failure was used) and the fight is gone")
			T.check(ok, "I3 failed end: a raid whose end fails sends NO last Share (there is no result to take it from); the fail-safe's one End Error still reaches every raider and lets them go", why)
		end
		raidTearDown()
	end

	-- (review round 1; the note's section 7, "zero damage") a fight with no damage at all: every share is 0, the first
	-- Share is sent (a 0 too) and stays the only live one, the last Share is 0, nobody is paid a medal, and the win toast
	-- has no "Top damage" part (0% names nobody)
	function X.noDamage(add, boss)
		local bs = BS()
		raidSetUp(69000)
		local list = X.raiders(add, "HcShareZero", 990450, 2)
		for i, p in ipairs(list) do
			toArena(p, i * 2 - 9, 3)
		end
		local mark0 = K.logSize()
		local id, all = nil, true
		for _, p in ipairs(list) do
			local okE, idN = bs.EnterRaid(p)
			id = id or idN
			all = all and okE == true and idN == id
			if okE == true then
				holdAttacks(idN, p) -- (at once: no pet ever swings)
			end
		end
		if T.check(all, "I3 no damage: (setup) two raiders in one fight, no pet swings", tostring(id)) then
			advance(3.0)
			for _, p in ipairs(list) do
				holdAttacks(id, p)
			end
			local _, total = simShares(id)
			local okLive, whyLive = true, ""
			for i, p in ipairs(list) do
				local shares = msgs(p, "Share", mark0)
				if not (#shares == 1 and shares[1].payload.Share == 0 and shares[1].payload.Final == nil) then
					okLive = false
					whyLive = whyLive .. fmt(" #%d: %d Share, first %s", i, #shares, tostring(shares[1] and shares[1].payload.Share))
				end
			end
			T.check(total == 0, "I3 no damage: (setup) after 3 s nobody has hit the boss (the fight's damage is 0)", fmt("total %s", tostring(total)))
			T.check(okLive, "I3 no damage: every raider gets its first Share, a 0, and no second one while the number stands (one live Share each in 3 s)", whyLive)
			local mark = K.logSize()
			killBoss(id)
			advance(0.4)
			local okLast, whyLast = true, ""
			for i, p in ipairs(list) do
				local eEnd = lastMsg(p, "End", mark)
				local last = lastMsg(p, "Share", mark)
				local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
				if not (eEnd and eEnd.Won == true and rw.Tier == "None" and last and last.Final == true and last.Share == 0) then
					okLast = false
					whyLast = whyLast .. fmt(" #%d: Won %s, tier %s, last Share %s", i, tostring(eEnd and eEnd.Won), tostring(rw.Tier), tostring(last and last.Share))
				end
			end
			T.check(okLast, "I3 no damage: the boss falls with no damage dealt: every last Share is 0 and nobody is paid a medal (tier None)", whyLast)
			local n, text = noted(list[1], "was defeated by 2 raiders!", mark)
			T.check(n == 1 and text == boss .. " (Starter) was defeated by 2 raiders!", "I3 no damage: the win toast has no 'Top damage' part (a 0% share names nobody)", tostring(text))
		end
		raidTearDown()
	end

	-- gap 7: a dungeon-mode fight (the encounter API) sends no Share
	function X.dungeonFight(add)
		local bs = BS()
		local p = add(newPlayer("HcShareDgn", 990398, { { COMMON[1], 20 }, { COMMON[2], 20 }, { COMMON[3], 20 } }))
		local zone = Instance.new("Part")
		zone.Name = "NC_BattleZone"
		zone.Anchored = true
		zone.CanCollide = false
		zone.Transparency = 1
		zone.Size = Vector3.new(44, 2, 44)
		zone.CFrame = CFrame.new(3000, 600, -4100)
		zone:SetAttribute("Mode", "Dungeon")
		zone.Parent = workspace
		Mock.Teleport(p, zone.CFrame * CFrame.new(-6, 3, -14))
		advance(0.05)
		local function quiet()
		end
		local mark = K.logSize()
		local id, why = bs.OpenEncounter({
			Mode = "Dungeon", Zone = zone, Seed = 4242, TimeLimit = 120, Label = "hc-fight", Teams = { { Player = p } },
			Extra = { Floor = 1, Room = 1, Wave = 1, Waves = 1, Name = "Test Room" }, KeepInBattle = true,
			OnEnd = quiet, OnWave = quiet, OnBossHp = quiet, OnDown = quiet, OnLeave = quiet,
		})
		if T.check(type(id) == "string", "I3 dungeon: (setup) a dungeon encounter opens", tostring(why)) then
			bs.SpawnWave(id, { { PetId = "honey_bunny", Level = 30, Handicap = 0.3 }, { PetId = "puddle_frog", Level = 30, Handicap = 0.3 } }, { Wave = 1, Name = "Test" })
			advance(2.6)
			T.check(#msgs(p, "Snapshot", mark) >= 10, "I3 dungeon: (setup) the fight runs for 2.6 s (its snapshots reach the fighter)", #msgs(p, "Snapshot", mark) .. " snapshots")
			T.check(#msgs(p, "Share", mark) == 0, "I3: a dungeon fight sends no Share (raids only)", #msgs(p, "Share", mark) .. " messages")
			bs.FinishEncounter(id, "Abandoned")
			advance(0.3)
		end
		zone:Destroy()
	end

	S.hc_i3_live_share = scenario("hc_i3_live_share", function(add)
		local bs = BS()
		local St = svcState()
		local results = watchEnded()
		local boss = BC().Bosses[BC().BossOrder[1]].Name
		St.rng = Random.new(RAID_SEED + 2) -- (every fight's seed: the same fights every run; the wrapper puts the rng back)

		-- A. a 3-player raid with a watcher: live shares, a leaver, the last Share at the End
		raidSetUp(5000)
		local A = add(newPlayer("HcShareAnn", 990301, { { "cloudy_dragon", 44 }, { "ember_phoenix", 40 }, { "aurora_fox", 36 } }))
		local B = add(newPlayer("HcShareBob", 990302, { { "twilight_dragon", 30 }, { "moonlit_owl", 28 }, { "candy_unicorn", 26 } }))
		local C = add(newPlayer("HcShareCid", 990303, { { COMMON[1], 22 }, { COMMON[2], 21 }, { COMMON[3], 20 } }))
		local W = add(newPlayer("HcShareWatch", 990304, { { COMMON[1], 22 } }))
		local V = add(newPlayer("HcShareLate", 990305, { { COMMON[1], 22 }, { COMMON[2], 21 }, { COMMON[3], 20 } })) -- (a Mid team: it watches first, then walks in)
		toArena(A, 2, 0)
		toArena(B, 4, 0)
		toArena(C, 6, 0)
		toArena(W, 8, 0)
		toArena(V, 10, 0)
		local mark = K.logSize()
		local okA, id = bs.EnterRaid(A)
		local okB, idB = bs.EnterRaid(B)
		local okC, idC = bs.EnterRaid(C)
		if T.check(okA == true and okB == true and okC == true and idB == id and idC == id, "I3: (setup) three raiders in one Mid fight", fmt("%s / %s / %s", tostring(id), tostring(idB), tostring(idC))) then
			Mock.Teleport(W, arenaInfo().Floor.CFrame * CFrame.new(0, 3, 62)) -- in the stands: a spectator of the floor fight
			Mock.Teleport(V, arenaInfo().Floor.CFrame * CFrame.new(8, 3, 62))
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
				T.check(last ~= nil and last.payload.Share == wire(shares[p.UserId]), "I3: ...its newest is its own share by the sim's rule (team damage / side 1's player damage, at 0.001)",
					fmt("got %s, the sim's %s", tostring(last and last.payload.Share), tostring(wire(shares[p.UserId]))))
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
			T.check(newA ~= nil and newA.Share == wire(sharesL[A.UserId]) and sharesL[C.UserId] > 0 and round3(sharesL[A.UserId] + sharesL[B.UserId]) < 1,
				"I3: ...and the others' shares still count the leaver's damage (the rule the medals are paid by)",
				fmt("A %s, the sim's %s, the leaver's %.3f", tostring(newA and newA.Share), tostring(wire(sharesL[A.UserId])), sharesL[C.UserId] or -1))
			T.check(#msgs(W, "Share", mark) == 0, "I3: ...the spectator still gets none")
			-- a watcher walks in: a fighter from then on (a late joiner): its first Share within a second of its Start
			local watchedV = lastMsg(V, "Start", mark)
			T.check(watchedV ~= nil and watchedV.Spectator == true and #msgs(V, "Share", mark) == 0, "I3: (setup) a second player watches the fight too, and gets no Share while it only watches")
			local markV = K.logSize()
			local okV, idV = bs.EnterRaid(V)
			advance(1.25)
			local startV = nil
			for _, e in ipairs(msgs(V, "Start", markV)) do
				if e.payload.Spectator ~= true then
					startV = startV or e
				end
			end
			local firstV = msgs(V, "Share", markV)[1]
			T.check(okV == true and idV == id and startV ~= nil, "I3: (setup) the watcher walks into the fight it watched: a fighter's Start", tostring(idV))
			T.check(startV ~= nil and firstV ~= nil and firstV.index > startV.index and firstV.time - startV.time <= 1.05 and #shareShape({ firstV }) == 0,
				"I3: a watcher who walks in (a late joiner) gets its first Share within a second of its Start", startV and firstV and fmt("%.2f s after its Start", firstV.time - startV.time) or "no Share")
			holdAttacks(id, V)
			advance(1.2)
			local beforeA = lastMsg(A, "Share", mark)
			setDamage(id, V, (simTeam(id, V) or { damage = 0 }).damage + 400)
			advance(1.3)
			local sharesV = simShares(id)
			local newV, againA = lastMsg(V, "Share", markV), lastMsg(A, "Share", markV)
			T.check(newV ~= nil and newV.Share > 0 and newV.Share == wire(sharesV[V.UserId]) and againA ~= nil and beforeA ~= nil and againA.Share == wire(sharesV[A.UserId]) and againA.Share < beforeA.Share,
				"I3: ...then its Share is its own share, and the others' fall as its damage joins the total",
				fmt("the joiner %s (the sim's %s), A %s -> %s", tostring(newV and newV.Share), tostring(wire(sharesV[V.UserId])), tostring(beforeA and beforeA.Share), tostring(againA and againA.Share)))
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
				-- (exactly, unless the raw share sits just under a medal: then 0.001 below it, X.medalEdge's case)
				local raw = type(res.Shares) == "table" and res.Shares[p.UserId] or -1
				T.check(last ~= nil and (last.payload.Share == rw.Share or (wire(raw) ~= round3(raw) and math.abs(last.payload.Share - rw.Share) <= 0.001 + 1e-9)),
					"I3: ...and it is the share the reward is paid by, exactly (Rewards.Share)", fmt("%s vs %s", tostring(last and last.payload.Share), tostring(rw.Share)))
				T.check(last ~= nil and type(res.Shares) == "table" and last.payload.Share == wire(res.Shares[p.UserId] or -1), "I3: ...the result's own Shares entry")
			end
			local lastV = lastMsg(V, "Share", markE)
			T.check(lastV ~= nil and lastV.Final == true and type(res.Shares) == "table" and lastV.Share == wire(res.Shares[V.UserId] or -1), "I3: ...the late joiner gets its own last Share too",
				tostring(lastV and lastV.Share))
			T.check(#msgs(C, "Share", markE) == 0 and #msgs(W, "Share", markE) == 0, "I3: the leaver and the spectator get no last Share")
			-- the win toast: the top raider still in, with that raider's own paid percent
			local pct = floor((res.Shares and res.Shares[A.UserId] or 0) * 100 + 0.5)
			local want = boss .. " (Mid) was defeated by 3 raiders! Top damage: " .. shownName(A) .. ", " .. pct .. "%"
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
		raidTearDown()

		-- D to I. the second round (the design read of the lane note)
		X.medalEdge(add, results, boss) -- a share just under a medal is never sent as the medal's share
		X.topLeft(add, boss) -- the best raiders left: the toast names the best one still in
		X.longName(add, boss) -- a long name in 2- and 3-byte letters: the name is shortened, the percent stays
		X.lostEnds(add) -- the last Share of a lost fight (EndRaids) and of a shutdown
		X.noShares(add) -- a result without Shares: every raider still gets its last Share
		X.dungeonFight(add) -- a dungeon fight sends none
		-- J, K. review round 1: two rows of the note's section 7 that were held by reading only
		X.failedEnd(add) -- the end of a raid fails: no last Share, the End "Error" still goes out
		X.noDamage(add, boss) -- no damage at all: every Share 0, no "Top damage" part
	end)

	------------------------------------------------------------------------------------------------
	-- hc_pay_same
	------------------------------------------------------------------------------------------------
	-- Recorded on the lane's base (held-calls dab6f662), before the first src edit:
	--   py -3.12 tools/hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only hc_pay_same
	-- with an empty table here (the scenario then prints what the base pays). A key is "<part>.<what>"; a number is a
	-- whole number, a share is its text at 0.001. Three runs on the base, alone and in two other orders, printed the same
	-- 249 numbers (the dumps: evidence\hc-fight\work_bootstrap_run1 / run2_alone / run3_order.record.txt; the second
	-- round's 45 more numbers: work2_r2_on_base.log, green there in base2_pay_same_*.log). A later lane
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
		-- The second round (the design read of the lane note, gap 5), recorded on the same base (held-calls dab6f662, src
		-- untouched) before the first src edit: 45 more numbers, 294 in all.
		-- every level-up's source, a part (PetCareService.LevelUp's fourth argument; the two lost parts level nobody)
		["ring.levelups.Ring"] = 12, ["dgn.levelups.Dungeon"] = 6, ["raid.levelups.Raid"] = 9, ["duel.levelups.Duel"] = 6,
		-- the rng's next number after the raid and its payer (one draw more or fewer anywhere in between moves it)
		["raid.rng.next"] = "0.764918449824",
		-- the helper's fallback: pet care "not ready" in round 1, pet care that throws in round 2 (DataService.AddPetXp)
		["ringstub.pet1.Level"] = 12, ["ringstub.pet1.Xp"] = 55, ["ringstub.pet2.Level"] = 14, ["ringstub.pet2.Xp"] = 55, ["ringstub.pet3.Level"] = 16,
		["ringstub.pet3.Xp"] = 55, ["ringstub.r1.Cash"] = 22, ["ringstub.r1.LevelUps"] = 3, ["ringstub.r1.Xp"] = 33, ["ringstub.r1.pet1.Level"] = 11,
		["ringstub.r1.pet1.Xp"] = 32, ["ringstub.r1.pet2.Level"] = 13, ["ringstub.r1.pet2.Xp"] = 32, ["ringstub.r1.pet3.Level"] = 15,
		["ringstub.r1.pet3.Xp"] = 32, ["ringstub.r2.Cash"] = 24, ["ringstub.r2.LevelUps"] = 3, ["ringstub.r2.Xp"] = 56, ["ringstub.run.Ups"] = "nil",
		["ringstub.run.Wins"] = 2, ["ringstub.run.Xp"] = 89, ["ringstub.wallet.Cash"] = 46, ["ringstub.wallet.Gems"] = 0, ["ringstub.wallet.Tokens"] = 0,
		-- the Pro pack owner: the Ring's XP x1 (33, then +19 = 52), the Dungeon's x1.5 (+105 = 157, then +34 = 191)
		["pro.ring.r1.Xp"] = 33, ["pro.ring.r1.pet1.Xp"] = 33, ["pro.ring.r1.pet2.Xp"] = 33, ["pro.ring.r1.pet3.Xp"] = 33, ["pro.ring.loss.Xp"] = 19,
		["pro.ring.loss.pet1.Xp"] = 52, ["pro.ring.loss.pet2.Xp"] = 52, ["pro.ring.loss.pet3.Xp"] = 52, ["pro.dgn.r1.Xp"] = 70, ["pro.dgn.r1.pet1.Xp"] = 157,
		["pro.dgn.r1.pet2.Xp"] = 157, ["pro.dgn.r1.pet3.Xp"] = 157, ["pro.dgn.loss.Xp"] = 23, ["pro.dgn.loss.pet1.Xp"] = 191,
		["pro.dgn.loss.pet2.Xp"] = 191, ["pro.dgn.loss.pet3.Xp"] = 191,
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
		-- every level-up's source, a part: PetCareService.LevelUp's fourth argument is the very variable Multipliers.PetXp
		-- reads ("<part>.levelups.<source>" = how many; a grant line that passes another source shows here)
		local sources = {}
		watching[#watching + 1] = CARE().LevelUp:Connect(function(_, _, _, source)
			sources[#sources + 1] = tostring(source)
		end)
		local function putSources(part)
			local count = {}
			for _, source in ipairs(sources) do
				count[source] = (count[source] or 0) + 1
			end
			for source, n in pairs(count) do
				put(part .. ".levelups." .. source, n)
			end
			sources = {}
		end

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
		putSources("ring")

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
		putSources("ringloss")

		-- 2b. the helper's fallback (the design read, gap 5b): pet care "not ready" for round 1 and pet care that THROWS for
		-- round 2: the XP still lands, once, through DataService.AddPetXp, and its level-ups are counted (no names: the
		-- run's last End carries no Ups)
		w0 = wallet(a)
		local care0 = St.deps.PetCareService
		local okStub, errStub = pcall(function()
			X.pets(a, 10, 12, 14)
			St.deps.PetCareService = { GrantXp = function()
				return 0, 0, "Pet care is not ready yet"
			end }
			if startRing(a, "pay same ring, pet care not ready") then
				local e1 = winRound(a, 1, 0.6)
				local rw1 = e1 and e1.Rewards or {}
				put("ringstub.r1.Cash", rw1.Cash)
				put("ringstub.r1.Xp", rw1.Xp)
				put("ringstub.r1.LevelUps", rw1.LevelUps)
				putPets("ringstub.r1", a, LONG)
				X.pets(a, 11, 13, 15)
				St.deps.PetCareService = { GrantXp = function()
					error("hc-fight: pet care throws (test)", 0)
				end }
				local e2 = winRound(a, 2, 0.6)
				local rw2 = e2 and e2.Rewards or {}
				put("ringstub.r2.Cash", rw2.Cash)
				put("ringstub.r2.Xp", rw2.Xp)
				put("ringstub.r2.LevelUps", rw2.LevelUps)
				local markF = K.logSize()
				bs.Forfeit(a)
				advance(0.4)
				local _, _, run = X.lastEnd(a, markF)
				put("ringstub.run.Wins", run.Wins)
				put("ringstub.run.Xp", run.Xp)
				put("ringstub.run.Ups", run.Ups)
				afterRun(a)
			end
		end)
		St.deps.PetCareService = care0
		if not okStub then
			error(errStub, 0)
		end
		putWallet("ringstub", a, w0)
		putPets("ringstub", a, LONG)
		putSources("ringstub")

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
		putSources("dgn")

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
		putSources("dgnloss")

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
			-- the rng's NEXT number after the fight and its payer (the design read, gap 5a): one more or one fewer draw
			-- anywhere in the fight, in the share senders or in the payer shows here, whatever the rolls came to
			put("raid.rng.next", fmt("%.12f", St.rng:NextNumber()))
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
		putSources("raid")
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
		putSources("duel")

		-- 7. a Pro pack owner (the design read, gap 5c): Multipliers.PetXp pays the pack's x1.5 for the sources "Dungeon"
		-- and "Raid" only, so the source string a grant line passes IS money. One player through the four grant lines stage
		-- S rewrites: a won ring round and a lost one (x1: never "Ring"), a cleared dungeon room and a lost one (x1.5)
		local pro = add(newPlayer("HcPayPro", 990431, { { LONG[1], 5 }, { LONG[2], 6 }, { LONG[3], 7 } }))
		T.check(claimHome(pro) ~= nil and data.MarkBought(pro, "Pro") == true, "pay same pro: (setup) a climber with a home who owns the Pro pack")
		local function petXp(key)
			for i, id in ipairs(LONG) do
				local _, xp = levelOf(pro, id)
				put(key .. ".pet" .. i .. ".Xp", xp)
			end
		end
		St.rng = Random.new(RING_SEED + 7)
		if startRing(pro, "pay same pro ring") then
			local e1 = winRound(pro, 1, 0.3)
			put("pro.ring.r1.Xp", e1 and e1.Rewards.Xp)
			petXp("pro.ring.r1")
			local b2 = X.waitRound(pro, 2)
			if b2 then
				advance(21)
				local markW = K.logSize()
				knockOut(b2, 1)
				advance(0.6)
				local _, rw = X.lastEnd(pro, markW)
				put("pro.ring.loss.Xp", rw.Xp)
				petXp("pro.ring.loss")
			end
			afterRun(pro)
		end
		run = startSolo(pro, 1)
		if T.check(run ~= nil, "pay same pro: (setup) a solo dungeon run") then
			local markR = K.logSize()
			roomEnds(run, 1, "Cleared", pro.UserId)
			put("pro.dgn.r1.Xp", (dstates(pro, "Loot", markR)[1] or {}).Xp)
			petXp("pro.dgn.r1")
			X.quit(pro)
			advance(5)
		end
		run = startSolo(pro, 1)
		if T.check(run ~= nil, "pay same pro: (setup) a second solo dungeon run") then
			local markW = K.logSize()
			roomEnds(run, 1, "Wipe", pro.UserId)
			advance(0.3)
			put("pro.dgn.loss.Xp", (dstates(pro, "Loot", markW)[1] or {}).Xp)
			petXp("pro.dgn.loss")
			advance(5)
		end
		putSources("pro")

		-- the comparison, and its own proof that it can fail
		local n = 0
		for _ in pairs(got) do
			n = n + 1
		end
		if next(PAY_RECORD) == nil then
			dump("PAY_RECORD", got)
			T.fail("pay same: no record yet: the " .. n .. " numbers above are what this build pays (record them on the lane's base, before the first src edit)")
		else
			for _, part in ipairs({ "ring.", "ringloss.", "ringstub.", "dgn.", "dgnloss.", "raid.", "duel.", "pro." }) do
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
			T.check(n >= 290, "pay same: the record covers the run (" .. n .. " numbers)")
			-- the same record with ONE number changed must fail the same comparison (a check that cannot fail proves nothing)
			for _, key in ipairs({ "ring.wallet.Cash", "ring.r10.Tokens", "dgn.end.FirstTokens", "raid.p1.Tokens", "raid.p3.pet1.Xp", "duel.p1.LevelUps", "ringloss.end.Xp", "ringstub.r2.LevelUps", "pro.dgn.r1.pet1.Xp", "dgn.levelups.Dungeon" }) do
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

	------------------------------------------------------------------------------------------------
	-- hc_probe_exploit: the exploiter's sequences (the stage S adversarial review wrote them as a scratch patch,
	-- evidence\hc-fight\review_adversarial_probe.patch; review round 1 folds them in so later stages keep them). A modified
	-- client that replays, spams and reorders the REAL remotes, leaves and comes back with the same account. Its own
	-- user ids (9905xx): no other scenario's save is read. The "nothing happened" lines are green on a base without the
	-- feature; their positive controls in the same scenario (Run.Ups, the live and the last Share, "Top damage", the
	-- End's Ups) are red there.
	------------------------------------------------------------------------------------------------
	local P = {}

	function P.finalEnds(p, mark)
		local n, all = 0, msgs(p, "End", mark)
		for _, e in ipairs(all) do
			if type(e.payload.Rewards) == "table" and e.payload.Rewards.Final == true then
				n = n + 1
			end
		end
		return n, #all
	end

	function P.xp(p, ids)
		local s = ""
		for _, id in ipairs(ids or LONG) do
			local l, x = levelOf(p, id)
			s = s .. tostring(l) .. ":" .. tostring(x) .. " "
		end
		return s
	end

	function P.purse(w)
		return fmt("$%s T%s G%s", tostring(w.Cash), tostring(w.Tokens), tostring(w.Gems))
	end

	function P.same(w1, w0)
		return w1.Cash == w0.Cash and w1.Tokens == w0.Tokens and w1.Gems == w0.Gems
	end

	function P.ring(add)
		local bs, data, St = BS(), DS(), svcState()
		local cmd = K.remoteFolder():FindFirstChild("BattleCommand")
		local request = K.remoteFolder():FindFirstChild("BattleRequest")
		local a = add(newPlayer("HcProbeRing", 990501, { { LONG[1], 3, 1 }, { LONG[2], 18, 1 }, { LONG[3], 5, 1 } }))
		if not T.check(claimHome(a) ~= nil and cmd ~= nil and request ~= nil, "probe ring: (setup) a home and the two remotes") then
			return
		end
		local function runs()
			local ring = data.GetRing(a)
			return type(ring) == "table" and tonumber(ring.Runs) or 0
		end

		-- R1. the champion is down (the next step would pay a WIN) and the client sends LEAVE in that very frame, 41 times
		local runs0 = runs()
		local ok1, b1 = startRing(a, "probe ring R1")
		if ok1 then
			stall(b1)
			advance(0.3)
			local w0, x0 = wallet(a), P.xp(a)
			local mark = K.logSize()
			knockOut(b1, 2)
			local junk = { 7, { 1, 2 }, -1, 1e300 }
			Mock.FromClient(cmd, a, "Forfeit")
			for i = 1, 40 do
				Mock.FromClient(cmd, a, "Forfeit", junk[i % #junk + 1])
			end
			advance(0.6)
			local finals, ends = P.finalEnds(a, mark)
			local e = lastMsg(a, "End", mark)
			local rw = e and type(e.Rewards) == "table" and e.Rewards or {}
			local w1 = wallet(a)
			T.check(finals == 1 and ends == 1, "probe ring R1: LEAVE x41 in the frame the champion fell: exactly one End, the run's last", fmt("%d final of %d", finals, ends))
			T.check(rw.Won ~= true and (rw.Cash or 0) == 0 and (rw.Xp or 0) == 0 and (rw.Tokens or 0) == 0 and (rw.LevelUps or 0) == 0,
				"probe ring R1: ...which pays nothing (a forfeit is never a win, whatever the champion's health)", fmt("Won %s, Cash %s, Xp %s, Reason %s", tostring(rw.Won), tostring(rw.Cash), tostring(rw.Xp), tostring(e and e.Reason)))
			T.check(P.same(w1, w0) and P.xp(a) == x0, "probe ring R1: ...the wallet and every pet's XP are what they were", P.purse(w0) .. " -> " .. P.purse(w1) .. " | " .. x0 .. "-> " .. P.xp(a))
			T.check(type(rw.Run) == "table" and rw.Run.Ups == nil and rw.Run.Wins == 0, "probe ring R1: ...the summary: no win, no level-up list", tostring(type(rw.Run) == "table" and rw.Run.Wins))
			afterRun(a)
			T.check(runs() == runs0 + 1, "probe ring R1: ...Ring.Runs + 1, exactly once", runs0 .. " -> " .. runs())
		end

		-- R2. a won round is paid once; LEAVE and "Ring" are then replayed 30 times each between two rounds
		runs0 = runs()
		if startRing(a, "probe ring R2") then
			local w0 = wallet(a)
			local l0 = { levelOf(a, LONG[1]), levelOf(a, LONG[2]), levelOf(a, LONG[3]) }
			local e1 = winRound(a, 1, 0.3)
			local rw1 = e1 and e1.Rewards or {}
			local w1, x1 = wallet(a), P.xp(a)
			local levelled = 0
			for i, id in ipairs(LONG) do
				if levelOf(a, id) > l0[i] then
					levelled = levelled + 1
				end
			end
			T.check(rw1.Won == true and (rw1.Cash or 0) > 0 and w1.Cash - w0.Cash == rw1.Cash and levelled >= 1, "probe ring R2: (setup) round 1 is won and paid: the wallet grew by Rewards.Cash, pets levelled",
				fmt("Cash %s, wallet +%s, %d pets levelled", tostring(rw1.Cash), tostring(w1.Cash - w0.Cash), levelled))
			local markF = K.logSize()
			for _ = 1, 30 do
				Mock.FromClient(cmd, a, "Forfeit")
				Mock.FromClient(request, a, "Ring", 1)
				Mock.FromClient(request, a, "Ring")
			end
			for _ = 1, 5 do
				bs.Forfeit(a) -- (as if the rate bucket had let every one of them through)
			end
			advance(0.5)
			local finals, ends = P.finalEnds(a, markF)
			local eF = lastMsg(a, "End", markF)
			local run = eF and type(eF.Rewards) == "table" and type(eF.Rewards.Run) == "table" and eF.Rewards.Run or {}
			T.check(finals == 1 and ends == 1, "probe ring R2: LEAVE x35 and Ring x60 between two rounds: exactly one End, the run's last", fmt("%d final of %d", finals, ends))
			T.check(run.Wins == 1 and run.Cash == rw1.Cash and type(run.Ups) == "table" and #run.Ups == levelled, "probe ring R2: ...its summary: one win, that round's Cash, each levelled pet once (the positive control: Run.Ups)",
				fmt("Wins %s, Cash %s, Ups %s", tostring(run.Wins), tostring(run.Cash), type(run.Ups) == "table" and tostring(#run.Ups) or "none"))
			local w2 = wallet(a)
			T.check(P.same(w2, w1) and P.xp(a) == x1, "probe ring R2: ...and nothing more is paid by any replay", P.purse(w1) .. " -> " .. P.purse(w2))
			advance(1.0)
			T.check(#msgs(a, "Start", markF) == 0, "probe ring R2: ...no replayed Ring request starts a second run while the first is ending", #msgs(a, "Start", markF) .. " Start")
			afterRun(a)
			local markZ = K.logSize()
			for _ = 1, 10 do
				Mock.FromClient(cmd, a, "Forfeit") -- out of order: there is no run at all
			end
			advance(0.5)
			T.check(#msgs(a, "End", markZ) == 0 and P.same(wallet(a), w2) and runs() == runs0 + 1, "probe ring R2: LEAVE with no run at all: no End, no pay, Ring.Runs + 1 only once for the run",
				fmt("%d End, runs %s -> %s", #msgs(a, "End", markZ), tostring(runs0), tostring(runs())))
		end

		-- R3. the climber drops its connection in a round and the same account is back at once (the note's section 7,
		-- "disconnect in a fight": run.Ups goes with the run, nothing is sent to a gone player)
		local ok3, b3 = startRing(a, "probe ring R3")
		if ok3 then
			stall(b3)
			advance(0.3)
			local run3 = St.ringRuns[a]
			local w0 = wallet(a)
			local mark = K.logSize()
			K.removePlayers({ a })
			local a2 = add(Mock.AddPlayer("HcProbeRing", 990501))
			advance(1.0)
			local wBack = wallet(a2)
			advance(6)
			local paidEnds = 0
			for _, e in ipairs(msgs(a2, "End", mark)) do
				if type(e.payload.Rewards) == "table" then
					paidEnds = paidEnds + 1
				end
			end
			T.check(paidEnds == 0 and #msgs(a2, "Share", mark) == 0, "probe ring R3: the same account back after a disconnect in a round: no End with rewards, no Share reaches it", paidEnds .. " End with rewards")
			T.check(noted(a2, "Run over after round", mark) == 0, "probe ring R3: ...and no run-over toast of the dropped run waits for it (nothing is sent to a player who is gone)", joined(notes(a2, mark)))
			T.check(type(run3) == "table" and run3.State == "Ended" and St.ringRuns[a2] == nil and St.ringRuns[a] == nil and a2:GetAttribute("InBattle") == nil,
				"probe ring R3: ...the old run is closed and the returning account holds no run", tostring(run3 and run3.State))
			T.check(P.same(wallet(a2), wBack) and (wBack.Cash == nil or wBack.Cash == w0.Cash), "probe ring R3: ...and its wallet is the one it left with (nothing paid for the dropped round)",
				P.purse(w0) .. " -> " .. P.purse(wBack) .. " -> " .. P.purse(wallet(a2)))
		end
	end

	function P.raid(add)
		local bs, St = BS(), svcState()
		local cmd = K.remoteFolder():FindFirstChild("BattleCommand")
		local request = K.remoteFolder():FindFirstChild("BattleRequest")
		local results = watchEnded()
		local boss = BC().Bosses[BC().BossOrder[1]].Name
		raidSetUp(31000)
		local team = { { COMMON[1], 5 }, { COMMON[2], 5 }, { COMMON[3], 5 } }
		local A = add(newPlayer("HcProbeAnn", 990521, team))
		local B = add(newPlayer("HcProbeBob", 990522, team))
		local Cc = add(newPlayer("HcProbeCid", 990523, team))
		local D = add(newPlayer("HcProbeDee", 990524, team))
		local W = add(newPlayer("HcProbeWatch", 990525, { { COMMON[1], 5 } }))
		local markFight = K.logSize()
		local id = X.fight("probe raid", { A, B, Cc, D }, { 500, 5000, 200, 100 })
		if not id then
			raidTearDown()
			return
		end
		local b = St.battles[id]
		Mock.Teleport(W, arenaInfo().Floor.CFrame * CFrame.new(0, 3, 62))
		advance(2.5)
		local parts0 = #b.PartList

		-- 1) Cc leaves through the real remote, then tries every way back in and keeps listening
		local wC = wallet(Cc)
		Mock.FromClient(request, Cc, "LeaveRaid")
		advance(0.1)
		local markC = K.logSize()
		T.check(b.Parts[Cc.UserId] ~= nil and b.Parts[Cc.UserId].Left == true, "probe raid: (setup) BattleRequest LeaveRaid takes the raider out")
		for _ = 1, 12 do
			Mock.FromClient(request, Cc, "RaidDare", "Starter")
			Mock.FromClient(request, Cc, "RaidDare")
			Mock.FromClient(cmd, Cc, "Forfeit")
			Mock.FromClient(cmd, Cc, "Attack", 1)
			advance(0.5)
		end
		local okIn, whyIn = bs.EnterRaid(Cc) -- (as if the rate bucket had let it through)
		T.check(okIn ~= true and #b.PartList == parts0 and St.battleOf[Cc] == nil, "probe raid: a raider who left cannot get back into the fight (no second participant record)", tostring(whyIn) .. ", " .. #b.PartList .. " records")
		local watchingC = false
		for _, e in ipairs(msgs(Cc, "Start", markC)) do
			if type(e.payload) == "table" and e.payload.Spectator == true then
				watchingC = true
			end
		end
		T.check(watchingC and b.Spectators[Cc] == true, "probe raid: (setup) the leaver, still beside the floor, now WATCHES the fight it left (a spectator's Start)")
		setDamage(id, A, simTeam(id, A).damage + 300)
		advance(2.2)
		T.check(#msgs(A, "Share", markC) >= 1, "probe raid: (the positive control) fresh live Shares went out meanwhile", #msgs(A, "Share", markC) .. " to A")
		T.check(#msgs(Cc, "Share", markC) == 0, "probe raid: a leaver gets no Share, also while it watches its old fight", #msgs(Cc, "Share", markC) .. " messages")

		-- 2) B (the top damage) drops its connection and the same account comes back and walks up to the floor
		K.removePlayers({ B })
		local markB = K.logSize()
		T.check(b.Parts[B.UserId] ~= nil and b.Parts[B.UserId].Left == true, "probe raid: (setup) a disconnect is a leave")
		local B2 = add(Mock.AddPlayer("HcProbeBob", 990522))
		advance(1.0)
		toArena(B2, 4, 3)
		local wB = wallet(B2)
		local okB2, whyB2 = bs.EnterRaid(B2)
		Mock.FromClient(request, B2, "RaidDare", "Starter")
		advance(0.2)
		T.check(okB2 ~= true and #b.PartList == parts0 and St.battleOf[B2] == nil, "probe raid: the same account back after a disconnect cannot re-enter the fight it left", tostring(whyB2))
		Mock.Teleport(B2, arenaInfo().Floor.CFrame * CFrame.new(4, 3, 62))
		setDamage(id, A, simTeam(id, A).damage + 200)
		advance(4.5)
		T.check(#msgs(B2, "Share", markB) == 0, "probe raid: ...and it gets no Share for its old team's damage", #msgs(B2, "Share", markB) .. " messages")

		-- 3) command spam from the two fighters still in, the damage moving every step: still one Share a second each
		local markS = K.logSize()
		local tS = Mock.Clock.now
		for i = 1, 30 do
			setDamage(id, A, simTeam(id, A).damage + 7)
			for k = 1, 20 do
				Mock.FromClient(cmd, A, (k % 3 == 0) and "Attack" or ((k % 3 == 1) and "Dash" or "Target"), (k % 2 == 0) and { i, -k } or k)
				Mock.FromClient(cmd, D, "Engage")
			end
			advance(0.1)
		end
		local span = Mock.Clock.now - tS
		for _, p in ipairs({ A, D }) do
			local list = msgs(p, "Share", markS)
			local gap = math.huge
			for i = 2, #list do
				gap = math.min(gap, list[i].time - list[i - 1].time)
			end
			T.check(#list <= math.floor(span) + 1 and (#list < 2 or gap >= 0.95), "probe raid: 600 commands in 3 s do not raise " .. p.Name .. "'s Share rate (one a second at most)",
				fmt("%d Share in %.2f s, smallest gap %.2f", #list, span, #list >= 2 and gap or 0))
		end
		-- (the spammed orders may have set pets swinging again: hold them, let a swing in flight land, then pin the damage)
		holdAttacks(id, A)
		holdAttacks(id, D)
		advance(1.2)
		setDamage(id, A, 800)
		setDamage(id, D, 100)
		advance(1.3)
		local live = simShares(id)
		local lastA, lastD = lastMsg(A, "Share", markS), lastMsg(D, "Share", markFight)
		T.check(lastA ~= nil and lastA.Share == wire(live[A.UserId]) and lastD ~= nil and lastD.Share == wire(live[D.UserId]) and lastA.Share ~= lastD.Share,
			"probe raid: each fighter still in reads its OWN share (the leavers' damage counted in the total)", fmt("A %s (sim %s), D %s (sim %s)", tostring(lastA and lastA.Share), tostring(wire(live[A.UserId])), tostring(lastD and lastD.Share), tostring(wire(live[D.UserId]))))

		-- 4) the end: only the two still in are paid, once; the last Share goes to them only
		local wA, wD = wallet(A), wallet(D)
		local markE = K.logSize()
		killBoss(id)
		advance(0.4)
		local res = results[id] or {}
		local shares = type(res.Shares) == "table" and res.Shares or {}
		for _, row in ipairs({ { A, wA }, { D, wD } }) do
			local p, w = row[1], row[2]
			local eEnd, endEntry = lastMsg(p, "End", markE)
			local list = msgs(p, "Share", markE)
			local last = list[#list]
			local rw = eEnd and type(eEnd.Rewards) == "table" and eEnd.Rewards or {}
			local wNow = wallet(p)
			T.check(#msgs(p, "End", markE) == 1 and eEnd ~= nil and eEnd.Won == true, "probe raid: " .. p.Name .. " gets exactly one End, a win", tostring(#msgs(p, "End", markE)))
			T.check(wNow.Tokens - w.Tokens == (rw.Tokens or 0) and wNow.Gems - w.Gems == (rw.Gems or 0) and wNow.Cash == w.Cash, "probe raid: ...and is paid what that End says, once",
				fmt("Tokens +%s (End %s), Gems +%s (End %s), tier %s", tostring(wNow.Tokens - w.Tokens), tostring(rw.Tokens), tostring(wNow.Gems - w.Gems), tostring(rw.Gems), tostring(rw.Tier)))
			T.check(last ~= nil and last.payload.Final == true and endEntry ~= nil and last.index < endEntry.index and #list <= 2 and last.payload.Share == wire(shares[p.UserId] or -1),
				"probe raid: ...its last Share is its own entry of the result, before the End", fmt("%d Share, last %s, the result's %s", #list, tostring(last and last.payload.Share), tostring(wire(shares[p.UserId] or -1))))
		end
		T.check(#msgs(Cc, "Share", markC) == 0 and #msgs(B2, "Share", markB) == 0 and #msgs(W, "Share", 0) == 0, "probe raid: no Share at all, live or last, to the leaver, the returning account or the watcher",
			fmt("%d / %d / %d", #msgs(Cc, "Share", markC), #msgs(B2, "Share", markB), #msgs(W, "Share", 0)))
		local paidOthers = 0
		for _, row in ipairs({ { Cc, markC }, { B2, markB }, { W, 0 } }) do
			for _, e in ipairs(msgs(row[1], "End", row[2])) do
				if type(e.payload.Rewards) == "table" then
					paidOthers = paidOthers + 1
				end
			end
		end
		T.check(paidOthers == 0 and P.same(wallet(Cc), wC) and P.same(wallet(B2), wB), "probe raid: nobody who left is paid: not the leaver, not the account that came back (5,000 of the 6,100 damage)",
			fmt("%d End with rewards; C %s -> %s; B %s -> %s", paidOthers, P.purse(wC), P.purse(wallet(Cc)), P.purse(wB), P.purse(wallet(B2))))
		local pct = math.floor((shares[A.UserId] or 0) * 100 + 0.5)
		local want = boss .. " (Starter) was defeated by 2 raiders! Top damage: " .. shownName(A) .. ", " .. pct .. "%"
		T.check(noted(W, want, markE) == 1 and noted(W, "HcProbeBob", markE) == 0, "probe raid: the win toast names the best raider STILL IN with its own share, never the account that left and came back", want .. " <> " .. joined(notes(W, markE)))
		-- every Share of the whole fight: to a participant, and never after it left
		local stray = {}
		local log = Mock.RemoteLog
		for i = markFight + 1, #log do
			local e = log[i]
			if e.remote == "BattleState" and e.kind ~= "server" and e.args[1] == "Share" then
				local uid = e.userId
				local okTo = (uid == A.UserId or uid == D.UserId) or (uid == B.UserId and i <= markB) or (uid == Cc.UserId and i <= markC)
				if e.kind == "all" or not okTo then
					stray[#stray + 1] = tostring(uid) .. "@" .. i
				end
			end
		end
		T.check(#stray == 0, "probe raid: every Share of the fight went to a raider who was in it at that moment", joined(stray))
		-- 5) replays after the end
		local wA2 = wallet(A)
		local markZ = K.logSize()
		for _ = 1, 20 do
			Mock.FromClient(cmd, A, "Forfeit")
			Mock.FromClient(request, A, "LeaveRaid")
		end
		advance(1.5)
		T.check(#msgs(A, "End", markZ) == 0 and #msgs(A, "Share", markZ) == 0 and P.same(wallet(A), wA2), "probe raid: LEAVE and LeaveRaid replayed after the end: no End, no Share, no pay", P.purse(wA2) .. " -> " .. P.purse(wallet(A)))
		raidTearDown()
	end

	function P.dungeon(add)
		local dreq = K.remoteFolder():FindFirstChild("DungeonRequest")
		local d = add(newPlayer("HcProbeDgn", 990531, { { LONG[1], 3, 1 }, { LONG[2], 19, 1 }, { LONG[3], 5, 1 } }))
		local run = startSolo(d, 1)
		if not T.check(run ~= nil and dreq ~= nil, "probe dungeon: (setup) a solo run on floor 1") then
			return
		end
		local uid = d.UserId
		local w0 = wallet(d)
		local markR = K.logSize()
		roomEnds(run, 1, "Cleared", uid)
		local w1, x1 = wallet(d), P.xp(d)
		local loot = dstates(d, "Loot", markR)[1] or {}
		T.check(w1.Cash - w0.Cash == (loot.Cash or -1) and w1.Tokens - w0.Tokens == (loot.Tokens or -1) and loot.LevelUps == 3, "probe dungeon: (setup) room 1 pays its Loot once", fmt("Cash +%s, Loot %s", tostring(w1.Cash - w0.Cash), tostring(loot.Cash)))
		-- the same room's end arrives again (a replayed end): the pay-once mark holds, the level-up list does not grow
		roomEnds(run, 1, "Cleared", uid)
		roomEnds(run, 1, "Wipe", uid)
		local w2 = wallet(d)
		T.check(#dstates(d, "Loot", markR) == 1 and P.same(w2, w1) and P.xp(d) == x1, "probe dungeon: the same room's end replayed (cleared again, then lost): no second Loot, no XP, no pay",
			fmt("%d Loot, %s -> %s, %s -> %s", #dstates(d, "Loot", markR), P.purse(w1), P.purse(w2), x1, P.xp(d)))
		advance(5.5)
		-- a fresh run: Quit replayed 50 times, with junk arguments
		setPet(d, LONG[1], 3, 1)
		setPet(d, LONG[2], 19, 1)
		setPet(d, LONG[3], 5, 1)
		run = startSolo(d, 1)
		if not T.check(run ~= nil, "probe dungeon: (setup) a second solo run") then
			return
		end
		roomEnds(run, 1, "Cleared", uid)
		local w3, x3 = wallet(d), P.xp(d)
		local markQ = K.logSize()
		for i = 1, 25 do
			Mock.FromClient(dreq, d, "Quit")
			Mock.FromClient(dreq, d, "Quit", { i, "x" }, 1e300)
		end
		advance(0.5)
		local ends = dstates(d, "End", markQ)
		local eQ = ends[1] or {}
		T.check(#ends == 1 and type(eQ.Ups) == "table" and #eQ.Ups == 3 and eQ.Pets == nil, "probe dungeon: Quit x50: exactly one End, with the run's three level-ups once (the positive control: Ups)", fmt("%d End, Ups %s", #ends, type(eQ.Ups) == "table" and tostring(#eQ.Ups) or "none"))
		T.check(P.same(wallet(d), w3) and P.xp(d) == x3, "probe dungeon: ...and the quit pays nothing", P.purse(w3) .. " -> " .. P.purse(wallet(d)))
		advance(5.5)
		local markZ = K.logSize()
		for _ = 1, 10 do
			Mock.FromClient(dreq, d, "Quit")
		end
		advance(1.0)
		T.check(#dstates(d, "End", markZ) == 0 and P.same(wallet(d), w3), "probe dungeon: Quit with no run at all: no End, no pay")
	end

	S.hc_probe_exploit = scenario("hc_probe_exploit", function(add)
		BS().SetDoubleRewards(false)
		svcState().rng = Random.new(RING_SEED + 77)
		P.ring(add)
		P.raid(add)
		P.dungeon(add)
	end)

	return S
end

----------------------------------------------------------------------------------------------------------------------
-- STAGE C (the client half; PLAN.md section 4, lane hc-fight: C21's cards, TOASTFIGHT, I11, I3's row, I16). Client world,
-- each case at its own screen size and input (at(): touch or keyboard, Theme.Measure at real widths, the touch RUN / DASH as a
-- phone boot builds them). A battle is sent the way BattleService sends it (BattleState Start / Snapshot / Events / End from a
-- real BattleSim, as tools/dump_gui.lua's battle views), so the HUD lays out as in Roblox.
--   hc_c21_cards          C21's cards: the between-round card's line ends "3 level ups!" ("1 level up!"; nothing for 0); the
--                         line with Tokens ("+$279   +79 XP   +5 tokens   3 level ups!") stands whole at 640x360 and 667x375
--                         (its chevron form where the words do not fit); the RUN OVER card's "Level ups:" row whole at
--                         844x390, 640x360 and 1280x720, "ready to evolve!" (gold) for a pet that reached its evolve level;
--                         the dungeon's End card the same row; the loss screen of a wiped ring run and of a lost floor
--                         "ready to evolve!" on that pet's row; the words whole on a card: no toast after; the row cut to
--                         "+N more": exactly one local toast naming the rest, after the fight's HUD has closed, none before;
--                         the dungeon's loot chip: the chevron and the count after its whole words at 640x360, 667x375,
--                         844x390, and at 926x428, 932x430, 956x440 (Roblox's top band reported, a whole wallet) where it
--                         leaves the band for the count, clear of the wallet, back in the band after the flash; a loot with
--                         no level up keeps the band
--   hc_toastfight_strip   TOASTFIGHT: in a ring, dungeon, raid and duel fight on a short landscape touch phone (667x375,
--                         640x360, 844x390) a toast is ONE slim line under the top card: its first sentence, the top card's
--                         x (within 2 px), 4 to 10 px under it, clear of the enemy rows, the team, the keys, Leave, the
--                         between-round card, the dungeon's run card / chip; a second toast after the first, never beside
--                         it; between two ring rounds the strip hangs from the top card (it stays on screen); 1280x720 and a
--                         portrait phone keep the column
--   hc_toastfight_forms   TOASTFIGHT: every row of the strip-form table, fed the real server string through the client's own
--                         path (touch words first), shows its strip form whole at 640x360; a string that no longer matches its
--                         row fails here instead of falling back to the first sentence
--   hc_i11_wallet_away    I11 (owner decision 2): on a phone (360x640, 390x844, 640x360, 667x375, 844x390, touch) the wallet's
--                         Currency frame is away for a Raid and a Dungeon fight and through its waves, and back once the fight's
--                         HUD has closed; 1024x768 (touch) and 1280x720 keep it; a Ring fight is not this hold's; at 360x640 a
--                         dungeon room of five enemies shows two rows and "+3 more" beside the fighter card, clear of it,
--                         of the keys and of CHEER
--   hc_i3_share_row       I3's row: "Your share 18%" and "Gold at 25%" for 0.18, "Gold!" for 0.30, "Bronze at 2%" for 0 (a
--                         share of 0 is no "no reward"); a short landscape phone's pill form; clear of the boss's name, its HP
--                         track and Leave; the full raid's card no taller with the share (640x360, 667x375, 844x390); a Share
--                         for another battle is ignored; the result card's "Your share" is the last Share's (floored), never
--                         "25%" beside a Silver medal
--   hc_i16_watching_strip I16: a spectator's card at 640x360, 844x390, 1280x720, 1920x1080: the WATCHING tag whole at every
--                         width (also beside two 20-letter names), two fighter cells whose health blocks follow the snapshots,
--                         clear of the menu tiles, the top bar's pill and the vitals
-- Every scenario is red on the lane's stage C base (hc-fight 55ac74d2, held-calls dab6f662 with hc-hud merged in): the
-- red log is evidence\hc-fight\stageC_red_on_base.log.
-- Fable gate round 1 (red on cec7b309: evidence\hc-fight\fr1_red_on_cec7b309_smoke.log):
--   hc_c21_cards          the Tokens line at 568x320, 640x360, 667x375, 812x375, 844x390, 896x414, 932x430 and the DASH
--                         cases: the level-up part keeps 4 px of ink off the inline LEAVE's edge (offLeave) and, on a
--                         landscape phone, rides a pay row (the gate's "add no card height"); the chevron only where the
--                         words had no place before it or every form before it reached past DASH (UpsPlaces / FormsTried)
--   hc_i16_watching_strip the tutorial's folded quest strip (step 18) up before the watch and arriving during it, at 640x360,
--                         667x375 and 844x390 (a duel; a watched raid at 844x390): the card's ink 4 px off the strip's, its
--                         "+" block uncovered, clear of DASH, RUN and the vitals; whole names at 844x390 (PetNames: a
--                         15-letter catalog name); the clock at 640x360 (a guard: battle_hud_no_overlap's is the red one)
--   hc_i3_share_row       at 320x568 the portrait full raid's share, where it shows, keeps 4 px of ink off MOVE, DASH and
--                         RUN; else it joins the players pill or stays off where every form broke a rule (ShareTried "key")
-- Fable gate round 2 (red on 7c3b57b1: evidence\hc-fight\fr2_red_on_7c3b57b1_smoke.log):
--   hc_c21_cards          the record round and the server's own Tokens round (round 10's first win: 240 XP, 100 tokens, the
--                         record line; Cash 375 and 34500), with no level up and with three, at 640x360, 667x375, 812x375
--                         and 844x390: the pay rows in reading order, every part (the title too) whole and inside the card, the level-up part
--                         4 px off LEAVE, the card 4 px off DASH (the boss round at 640x360: its shortest form, less on
--                         DASH than held-calls' 5.0 px; base_reds.txt), the chevron on a pay row with the card no taller
--                         than with none; the record
--                         round at 360x640 and 384x640 4 px off the fighter card; review C's rule back in every C21 case
--                         (chevronRule: the chevron only where every words form reaches past DASH or LEAVE, the words on a
--                         row of their own measured at their real width); round 1's "rides a pay row" pin dropped
-- pitch4 raidfold, owner decisions 24 / 38 pick A (lane hc-fold; red on held-calls 59e0ab36: evidence\hc-fold\t3_red_*.log):
--   hc_i16_watching_strip a watched raid and a watched duel at 640x360, 667x375 and 844x390 with the tutorial's folded strip
--                         (step 18): the card keeps its top-band place (as with no tutorial), the strip folds to Nimbus'
--                         lone tile beside it (8 px of ink off the card and the top-right pieces, level with the card's
--                         top, else 8 px under the coin pill), the tile takes no tap during the watch, the strip back
--                         whole within 1.5 s of the watch's end; round 1's card-under-the-strip pins replaced.
--                         (pitch4 hc-fold fix round 1) read on every frame: RF2 at 640x360, 667x375, 780x360, 844x390
--                         (no slide while a block shows), RF1 a turn during the watch, RF5's neighbours V2 - V4, toasts
--                         during a watched raid and duel at the five gate sizes (none on the tile, none at rest on the
--                         vitals).
--                         (fix round 2) in those cases each toast's resting place unchanged while it shows (but on a frame
--                         a toast arrives), the newest never replaced, no flash of the tile under 3 frames between two hides,
--                         and where every toast rests clear of the tile the tile out of sight on no frame; one toast that
--                         fits at 640x360 / 667x375 (a raid); the toast order at 844x390 (tutorial on) and 896x414 (off)
----------------------------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local T = SmokeCommon.T
	local guarded = SmokeCommon.guarded
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local Players = game:GetService("Players")
	local lp = Players.LocalPlayer
	local fmt = string.format

	local function req(path)
		local inst = Mock.GetPath(path)
		local ok, mod = false, nil
		if inst then
			ok, mod = pcall(require, inst)
		end
		return (ok and type(mod) == "table") and mod or nil
	end
	local function shared(name)
		return req(ROOTS.shared .. "/" .. name)
	end
	local function client(path)
		return req(ROOTS.client .. "/" .. path)
	end
	local function pg()
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	-- an object's box in screen px (Roblox's top bar included)
	local function rect(obj)
		local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
		local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
	end
	local function show(r)
		return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
	end
	local function overlap(a, b)
		return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
	end
	local function shown(obj)
		local cur = obj
		while cur and not cur:IsA("LayerCollector") do
			if cur:IsA("GuiObject") and not cur.Visible then
				return false
			end
			cur = cur.Parent
		end
		return cur ~= nil and (not cur:IsA("ScreenGui") or cur.Enabled)
	end
	-- the product of the UIScales on an object and every GuiObject above it (screen px per design px)
	local function scaleOf(o)
		local s, cur = 1, o
		while cur and not cur:IsA("LayerCollector") do
			if cur:IsA("GuiObject") then
				for _, c in ipairs(cur:GetChildren()) do
					if c:IsA("UIScale") and c.Scale > 0 then
						s = s * c.Scale
					end
				end
			end
			cur = cur.Parent
		end
		return s
	end
	-- a rich text's words (its tags dropped)
	local function plain(text)
		return (tostring(text or ""):gsub("<[^>]->", ""))
	end
	-- Theme.Measure at real widths for one-line texts (the mock's is a flat 0.5 em), as smoke_hc_hud.lua's measureReal.
	-- Returns the function that puts the mock's back
	local function measureReal()
		local Theme = shared("Theme")
		local mockMeasure = Theme.Measure
		Theme.Measure = function(text, role, size, width)
			if (tonumber(width) == nil or tonumber(width) >= 4096) and not tostring(text):find("\n") then
				local font, spare = role, 1
				text = tostring(text or "")
				if type(role) == "string" and Theme.Fonts[role] then
					font, spare = Theme.Fonts[role], Theme.MeasureSpare[role] or 1
					if Theme.CapsRoles[role] then
						text = Theme.Caps(text)
					end
				end
				local w = typeof(font) == "EnumItem" and SmokeCommon.RealWidth(text, tonumber(size) or 14, font, true) or nil
				if w then
					return Vector2.new(math.ceil(w * spare), tonumber(size) or 14)
				end
			end
			return mockMeasure(text, role, size, width)
		end
		return function()
			Theme.Measure = mockMeasure
		end
	end
	-- `text` at `size` screen px in `label`'s face: the real advance widths of its Enum font (Theme.FontOf: a Nunito label
	-- reads .Font = Unknown, as in Roblox) widened by its role's spare (Body / Label / Toast draw Nunito ExtraBold), as
	-- smoke_hc_pets.lua's H.textW; nil for a face outside SmokeCommon's table
	local function faceW(label, text, size)
		local Theme = shared("Theme")
		local role = label:GetAttribute("FontRole")
		local spare = (role and Theme.MeasureSpare and Theme.MeasureSpare[role]) or 1
		local font = (type(Theme.FontOf) == "function" and Theme.FontOf(label)) or label.Font
		local w = SmokeCommon.RealWidth(plain(text), size, font, true)
		return w and w * spare or nil
	end
	-- a label's text at its real width (screen px), its words only
	local function realW(label, text)
		local k = scaleOf(label)
		return faceW(label, text or label.Text, label.TextSize * k) or label.TextBounds.X
	end
	-- a one-line label reads whole in its box (its padding counted): -> ok, how
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local w = realW(label)
		local text = plain(label.Text)
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", text, w, inner)
	end
	-- a wrapped label's lines at real widths (greedy word wrap in its box)
	local function linesOf(label)
		local k = scaleOf(label)
		local size = label.TextSize * k
		local room = label.AbsoluteSize.X
		local pad = label:FindFirstChildOfClass("UIPadding")
		if pad then
			room = room - (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k
		end
		local lines, line, widest = 1, "", 0
		for word in plain(label.Text):gmatch("%S+") do
			local try = (line == "") and word or (line .. " " .. word)
			local w = faceW(label, try, size) or 0
			if line ~= "" and w > room then
				lines, line = lines + 1, word
				widest = math.max(widest, faceW(label, word, size) or 0)
			else
				line = try
				widest = math.max(widest, w)
			end
		end
		return lines, widest, room
	end
	-- (Fable gate round 1) what a part paints, screen px: its box and its visible descendants' (a card's hard shadow, a strip's
	-- "+" block, a pill's sword), each with its border stroke (a UIStroke drawn outside the box)
	local function inkOf(root)
		local r = nil
		local function addBox(o)
			local b = rect(o)
			local out = 0
			for _, c in ipairs(o:GetChildren()) do
				if c:IsA("UIStroke") and c.Enabled ~= false and c.Transparency < 0.99 and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
					out = math.max(out, c.Thickness * scaleOf(o))
				end
			end
			b = { X = b.X - out, Y = b.Y - out, R = b.R + out, B = b.B + out }
			r = r and { X = math.min(r.X, b.X), Y = math.min(r.Y, b.Y), R = math.max(r.R, b.R), B = math.max(r.B, b.B) } or b
		end
		addBox(root)
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0.5 and d.AbsoluteSize.Y > 0.5 and d.BackgroundTransparency < 0.99 then
				addBox(d)
			end
		end
		return r
	end
	-- the gap between two boxes (negative: they overlap by that much on the axis that separates them least)
	local function apart(a, b)
		return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
	end

	local function closeEverything()
		local BC = client("Controllers/BattleController")
		local LS = client("Controllers/LossScreen")
		lp:SetAttribute("InBattle", nil)
		if BC and type(BC.HideResult) == "function" then
			pcall(BC.HideResult)
		end
		if LS and type(LS.Hide) == "function" then
			pcall(LS.Hide)
		end
		local run = pg():FindFirstChild("NimbusDungeonRun")
		local endCard = run and run:FindFirstChild("EndCard", true)
		local ok = endCard and shown(endCard) and endCard:FindFirstChild("OkButton", true)
		if ok then
			Mock.Click(ok)
		end
		KC.advance(0.5)
	end

	-- runs fn(tag) at a screen size and input (touch: the touch RUN / DASH too), Theme.Measure at real widths; every battle,
	-- card and toast gone before and after
	local function at(w, h, touch, label, fn)
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local restore = measureReal()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		local MC = touch and client("Controllers/MovementController")
		if MC and MC._TouchButtons then
			MC._TouchButtons(true)
		end
		KC.advance(9) -- the HUD's layout poll; every earlier toast gone
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		pcall(closeEverything)
		KC.advance(9)
		if MC and MC._TouchButtons then
			MC._TouchButtons(false)
		end
		restore()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	-- a battle team of `count` combat pets, one of each special (as tools/dump_gui.lua battleTeam)
	local function petTeam(count, skip, level)
		local PetCatalog = shared("PetCatalog")
		local out, kinds = {}, {}
		skip = skip or 0
		for _, def in ipairs(PetCatalog and PetCatalog.Pets or {}) do
			local sp = type(def.Special) == "table" and def.Special.Kind or nil
			if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
				if skip > 0 then
					skip = skip - 1
				else
					kinds[sp] = true
					out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = (level or 30) + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
					if #out >= count then
						break
					end
				end
			end
		end
		return out
	end

	-- a battle sent the way BattleService sends it. mode: Ring | Dungeon | Raid | Duel | Spectate. opts: Round (ring), Enemies
	-- (dungeon), Full (raid: the boss at 28 % so it enrages and sends its waves), Names ({ ["77"], ["78"] }). -> b with
	-- b.Id, b.Sim, b.Run(seconds), b.Send(kind, payload), b.End(payload)
	local SEQ = 0
	local function battle(mode, opts)
		opts = opts or {}
		local Sim, BCat = shared("BattleSim"), shared("BattleCatalog")
		if not Sim or not BCat then
			return nil
		end
		SEQ = SEQ + 1
		local me = lp.UserId
		local id = "hcf_" .. mode .. "_" .. SEQ
		-- (Fable gate round 1) opts.Watch: a raid watched from the stands (three raiders, 77, 78 and 79, the local player in none)
		local spectate = mode == "Spectate" or (mode == "Raid" and opts.Watch == true)
		local mine = { Owner = me, Side = 1, Pets = petTeam(3, 0, 30), Auto = true }
		local setup = { Seed = 11, Id = id }
		local extra, wave = {}, nil
		if mode == "Raid" then
			setup.Mode, setup.Boss = "Raid", "storm_titan"
			setup.Teams = { spectate and { Owner = 79, Side = 1, Pets = petTeam(3, 0, 30), Auto = true } or mine, { Owner = 77, Side = 1, Pets = petTeam(3, 2, 26), Auto = true }, { Owner = 78, Side = 1, Pets = petTeam(3, 4, 28), Auto = true } }
			extra.Raid = { Tier = "Starter", BossId = "storm_titan" }
		elseif mode == "Dungeon" then
			setup.Mode, setup.Zone, setup.TimeLimit = "Dungeon", { X = 44, Z = 44 }, 90
			setup.Teams = { mine }
			extra.Dungeon = { Floor = 3, Room = 2, Wave = 1, Waves = 3, Name = "Ember Hall", Boss = false }
			wave = petTeam(opts.Enemies or 4, 3, 24)
			for _, p in ipairs(wave) do
				p.Wild = true
			end
			wave[#wave].Boss = true
		elseif mode == "Duel" or spectate then
			setup.Mode = "Duel"
			setup.Teams = { spectate and { Owner = 77, Side = 1, Pets = petTeam(3, 2, 26), Auto = true } or mine, { Owner = 78, Side = 2, Pets = petTeam(3, 3, 30), Auto = true } }
		else
			local round = opts.Round or 3
			setup.Mode, setup.Round, setup.Zone, setup.TimeLimit = "Ring", round, { X = 44, Z = 44 }, 90
			local champ = BCat.ChampionTeam(round, 7)
			setup.Teams = { mine, champ }
			local ch = champ.Champion or {}
			extra.Ring = { Round = round, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
		end
		local sim = Sim.new(setup)
		if not sim then
			return nil
		end
		-- (Fable gate round 1) opts.PetNames: { [owner] = name } the fighters' shown names (a catalog name of that length)
		for owner, nm in pairs(opts.PetNames or {}) do
			local team = sim.teamByOwner and sim.teamByOwner[owner]
			if team and team.fighter then
				team.fighter.name = nm
			end
		end
		if wave then
			sim:SpawnEnemies(wave, { Wave = 1, Anchor = { 0, 12 } })
		end
		local b = { Id = id, Sim = sim, Mode = mode }
		function b.Send(kind, payload)
			KC.toClient("BattleState", kind, payload, id)
		end
		function b.Run(seconds, each)
			for i = 1, math.floor(seconds / 0.1 + 0.5) do
				if each then
					each(i)
				end
				local evs = sim:Step(0.1)
				if #evs > 0 then
					b.Send("Events", evs)
				end
				local snap = sim:Snapshot()
				snap.BattleId = id
				b.Send("Snapshot", snap)
				KC.advance(0.1)
				if sim:IsFinished() then
					break
				end
			end
		end
		function b.End(payload)
			payload.BattleId = id
			b.Send("End", payload)
			KC.advance(0.1)
		end
		local d = sim:Describe()
		d.BattleId = id
		d.Zone = { CFrame = CFrame.new(0, 300, 0), Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
		local names = opts.Names or {}
		d.Names = { [tostring(me)] = lp.Name, ["77"] = names["77"] or "Buddy", ["78"] = names["78"] or "Rival" }
		d.Side = spectate and 0 or 1
		d.Spectator = spectate
		d.T = sim:Time()
		for k, v in pairs(extra) do
			d[k] = v
		end
		if not spectate then
			local team = sim:TeamOf(me)
			if team then
				d.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed,
					Cooldowns = { Element = team.Cooldowns.Element, Dash = team.Cooldowns.Dash, Swap = team.Cooldowns.Swap, Buff = {} } }
			end
		end
		lp:SetAttribute("InBattle", (not spectate) and id or nil)
		b.Send("Start", d)
		b.Run(opts.Seconds or 2, function(i)
			if opts.Full and i == 2 and sim.boss then
				sim.boss.hp = sim.boss.maxHp * 0.28 -- (after the joins' max HP: the next step enrages it and sends both waves)
			end
		end)
		return b
	end
	local function battleGui()
		return pg():FindFirstChild("NimbusBattle")
	end
	local function part(name)
		local bg = battleGui()
		return bg and bg:FindFirstChild(name, true)
	end
	-- a won ring round's End (Rewards for the between-round card)
	local function ringWon(round, rw)
		local r = { Won = true, Next = round + 1, Round = round, Cash = 279, Xp = 79, Tokens = 0, Record = false, LevelUps = 0 }
		for k, v in pairs(rw or {}) do
			r[k] = v
		end
		return { Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe", Rewards = r }
	end
	-- the run's last End after LEAVE (the RUN OVER card), with its level-ups
	local function ringFinal(round, ups)
		return { Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Forfeit", Round = round,
			Rewards = { Won = false, Final = true, Round = round, Cash = 0, Xp = 0, LevelUps = 0,
				Run = { Wins = round, Cash = 2571, Xp = 806, Tokens = 0, Round = round, Start = 1, Best = 12, Ups = ups } } }
	end
	local function petName(id)
		local PetCatalog = shared("PetCatalog")
		local ok, d = pcall(PetCatalog.Get, id)
		return (ok and type(d) == "table") and (d.DisplayName or d.Name) or id
	end
	-- the shown toast cards -> { { Card, Label, Text } }
	local function toasts()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.Y > 0 then
				local l = d:FindFirstChild("Text")
				out[#out + 1] = { Card = d, Label = l, Text = l and l.Text or "" }
			end
		end
		return out
	end
	local function toastTexts()
		local t = {}
		for _, x in ipairs(toasts()) do
			t[#t + 1] = "'" .. x.Text .. "'"
		end
		return table.concat(t, ", ")
	end

	----------------------------------------------------------------------------------------------------------------
	-- C21 hc_c21_cards
	----------------------------------------------------------------------------------------------------------------
	S.hc_c21_cards = guarded("hc_c21_cards", function()
		local NC = client("Controllers/NotifyController")
		local LONG = { "starlight_unicorn", "frostling_penguin", "obsidian_phoenix" }
		local STORM, PHOENIX, MAGMA = petName("stormfang"), petName("obsidian_phoenix"), petName("magma_cub")
		T.check(STORM ~= "stormfang" and MAGMA ~= "magma_cub", "C21 cards: (setup) the catalog names the pets", STORM .. ", " .. MAGMA)
		-- the between-round card: the count after Cash and XP
		-- the card, its pay row and its level-up part: the words (Ups) or the up-chevron and the count (UpsChevron), whichever shows
		local function nextCard()
			local card = part("NextRoundCard")
			local ups = card and card:FindFirstChild("Ups")
			local chev = card and card:FindFirstChild("UpsChevron")
			if chev and shown(chev) and not (ups and shown(ups)) then
				ups = chev
			end
			return card, card and card:FindFirstChild("Pay"), ups
		end
		-- (Fable gate round 1) a landscape phone's LEAVE shares the countdown's row and stands up into the row above it: the
		-- level-up part (the words, or the chevron and its count) keeps 4 px of ink off LEAVE's (its wood edge, a border stroke
		-- outside its box, counted; the part by its label's height and its drawn width). -> ok, how
		local function offLeave(card, ups)
			local leave = card:FindFirstChild("LeaveButton")
			if not (leave and shown(leave) and leave.AbsoluteSize.X > 1) then
				return true, "no LEAVE on the card"
			end
			local lr = rect(leave)
			local edge = leave:FindFirstChild("SignEdge")
			local out = (edge and edge:IsA("UIStroke")) and edge.Thickness * scaleOf(leave) or 0
			local li = { X = lr.X - out, Y = lr.Y - out, R = lr.R + out, B = lr.B + out }
			local ur = rect(ups)
			local upad = ups:FindFirstChildOfClass("UIPadding")
			local lead = upad and upad.PaddingLeft.Offset * scaleOf(ups) or 0
			local ui = { X = ur.X, Y = ur.Y, R = ur.X + lead + realW(ups), B = ur.B }
			local dx = math.max(li.X - ui.R, ui.X - li.R)
			local dy = math.max(li.Y - ui.B, ui.Y - li.B)
			return dx >= 4 - 0.05 or dy >= 4 - 0.05, fmt("'%s' %s, LEAVE's ink %s: %.1f px across, %.1f px down", plain(ups.Text), show(ui), show(li), dx, dy)
		end
		-- (Fable gate round 2: review C's rule back, "the chevron only where every words form reaches past DASH or LEAVE"; round
		-- 1's "places that add no row first" had put the chevron before the words on a row of their own) -> ok, how. The card's
		-- forms in their order (FormsTried: each form and its box bottom in design px, "+" a row of its own; the chosen one is
		-- the first within DashLimit, else the first of the shortest; empty: the first form, which kept clear): a chevron is
		-- chosen only after a words form, or where the card had no place for the words at all (UpsPlaces); and where the
		-- chevron stands on a row of its own and the words at their real width (4 % spare, its size) fit that row (up to
		-- LEAVE's ink less 4 px where LEAVE stands up into it, the plain round's; else the row's box), a words form on a row of
		-- its own was tried before it and reached past DASH
		local function chevronRule(card, rows)
			local chevron = card:FindFirstChild("UpsChevron")
			if not (chevron and shown(chevron)) then
				return true, "the words show"
			end
			local limit = card:GetAttribute("DashLimit")
			local triedS = tostring(card:GetAttribute("FormsTried") or "")
			local places = tostring(card:GetAttribute("UpsPlaces") or "")
			local how = fmt("limit %s, tried %s, places %s", tostring(limit), triedS, places)
			local entries = {}
			for e in triedS:gmatch("[^,]+") do
				entries[#entries + 1] = { form = e:match("^(%a+)"), own = e:match("^%a+%+") ~= nil, at = tonumber(e:match(":([%d%.]+)$")) }
			end
			local chosen = nil
			if #entries > 0 then
				for i, e in ipairs(entries) do
					if type(limit) == "number" and e.at and e.at <= limit then
						chosen = i
						break
					end
				end
				if not chosen then
					chosen = 1
					for i, e in ipairs(entries) do
						if e.at and entries[chosen].at and e.at < entries[chosen].at - 0.05 then
							chosen = i
						end
					end
				end
				if entries[chosen].form ~= "chevron" then
					return false, "the chosen form is not the chevron: " .. how
				end
			end
			local wordsBefore, ownWordsOver = false, false
			for i = 1, (chosen or 1) - 1 do
				local e = entries[i]
				if e.form == "words" then
					wordsBefore = true
					ownWordsOver = ownWordsOver or (e.own and type(limit) == "number" and e.at ~= nil and e.at > limit)
				end
			end
			local noWordsPlace = not places:find("words", 1, true)
			if not (wordsBefore or noWordsPlace) then
				return false, "no words form tried before the chevron: " .. how
			end
			local cr = rect(chevron)
			local onPay = false
			for _, r in ipairs(rows) do
				onPay = onPay or math.abs(rect(r).Y - cr.Y) <= 1
			end
			if not onPay then
				local extra = card:FindFirstChild("Extra")
				local roomEnd = cr.R
				local leave = card:FindFirstChild("LeaveButton")
				if not (extra and shown(extra) and plain(extra.Text) ~= "") and leave and shown(leave) and leave.AbsoluteSize.X > 1 then
					local edge = leave:FindFirstChild("SignEdge")
					local out = (edge and edge:IsA("UIStroke")) and edge.Thickness * scaleOf(leave) or 0
					roomEnd = math.min(roomEnd, rect(leave).X - out - 4)
				end
				local n = tonumber(plain(chevron.Text)) or 0
				local words = (n == 1) and "1 level up!" or (n .. " level ups!")
				local need = realW(chevron, words) * 1.04 + 2
				if cr.X + need <= roomEnd and not ownWordsOver then
					return false, fmt("the words ('%s', %.1f px with 4 %% spare and 2 px of slack) fit the chevron's own row (%.1f px to %.1f) and no words form on a row of its own was tried: %s", words, need, cr.X, roomEnd, how)
				end
			end
			return true, how
		end
		-- the pay rows (Pay, Pay2) shown on the card
		local function payRows(card, pay)
			local rows = { pay }
			local pay2 = card:FindFirstChild("Pay2")
			if pay2 and shown(pay2) and plain(pay2.Text) ~= "" then
				rows[2] = pay2
			end
			return rows
		end
		-- a landscape phone's card against DASH: -> ink gap (screen px: the card's edge and hard shadow under its box, DASH's 3 px
		-- wood edge over its own), how; nil where DASH is not under the card
		local function dashInk(card, dash)
			local cr, dr = rect(card), rect(dash)
			if not (cr.X < dr.R and dr.X < cr.R) then
				return nil, "DASH not under the card"
			end
			local cf = card.AbsoluteSize.X / math.max(1, card.Size.X.Offset)
			local reach = math.max(1, math.floor(3 * cf + 0.5)) + math.max(1, math.floor(5 * cf + 0.5))
			local ink = (dr.Y - 3) - (cr.B + reach)
			return ink, fmt("card %s, DASH %s: %.1f px of ink between (limit %s, tried %s)", show(cr), show(dr), ink, tostring(card:GetAttribute("DashLimit")), tostring(card:GetAttribute("FormsTried")))
		end
		for _, c in ipairs({ { 3, "3 level ups!" }, { 1, "1 level up!" }, { 0, nil } }) do
			at(1280, 720, false, "C21 between-round card, " .. c[1] .. " level ups", function(tag)
				local b = battle("Ring", { Round = 3 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End(ringWon(3, { LevelUps = c[1] }))
				KC.advance(0.9)
				local card, pay, ups = nextCard()
				if not T.check(card ~= nil and shown(card) and pay ~= nil, tag .. ": (setup) the between-round card and its pay line show") then
					return
				end
				T.check(plain(pay.Text):find("+$279", 1, true) and plain(pay.Text):find("+79 XP", 1, true), tag .. ": the pay line keeps Cash and XP", plain(pay.Text))
				if c[2] then
					T.check(ups ~= nil and shown(ups) and plain(ups.Text) == c[2], tag .. ": the line ends '" .. c[2] .. "'",
						ups and ("'" .. plain(ups.Text) .. "' shown " .. tostring(shown(ups))) or "no Ups label")
				else
					T.check(ups == nil or not shown(ups) or plain(ups.Text) == "", tag .. ": no level-up words for a round with none", ups and plain(ups.Text) or "none")
				end
				b.End(ringFinal(3))
			end)
		end
		-- the tight line (the approved risk, review 9): Cash, XP, Tokens and three level ups at 640x360 and 667x375 (touch), every
		-- part whole (real widths), none cut, the level ups in words or as the up-chevron and the count where the words do not
		-- fit; the parts flow in reading order over the pay rows (Pay, Pay2), the level-up part after the last of them, 4 px of
		-- ink apart, all inside the card. 1280x720: one row, the words. (Fable gate round 1) 568x320, 812x375, 896x414 and
		-- 932x430 too, and the level-up part keeps 4 px of ink off the inline LEAVE's edge (640x360's chevron stood 3 px into
		-- it, 812x375's "3 level ups!" 0.4 px, 844x390 to 932x430's 1.6 px above it). (Fable gate round 2) This +5 tokens
		-- round is NOT a server payload: BattleCatalog.RingRewards pays Tokens only on a boss round's first win, 100 with the
		-- record line; the server's own Tokens round is the boss round below. Kept as the line the plan's approved risk names
		for _, s in ipairs({ { 568, 320, true }, { 640, 360, true }, { 667, 375, true }, { 812, 375, true }, { 844, 390, true }, { 896, 414, true }, { 932, 430, true }, { 1280, 720, false } }) do
			at(s[1], s[2], s[3], "C21 between-round line with Tokens", function(tag)
				local b = battle("Ring", { Round = 8 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End(ringWon(8, { Cash = 279, Xp = 79, Tokens = 5, LevelUps = 3 }))
				KC.advance(0.9)
				local card, pay, ups = nextCard()
				if not T.check(card ~= nil and shown(card) and pay ~= nil, tag .. ": (setup) the between-round card and its pay line show") then
					return
				end
				if not T.check(ups ~= nil and shown(ups), tag .. ": the line has its level-up part (Ups)", ups and "hidden" or "no Ups label") then
					return
				end
				local pay2 = card:FindFirstChild("Pay2")
				local rows = { pay }
				if pay2 and shown(pay2) and plain(pay2.Text) ~= "" then
					rows[2] = pay2
				end
				local texts = {}
				for _, r in ipairs(rows) do
					texts[#texts + 1] = plain(r.Text)
				end
				local joined = table.concat(texts, "   ")
				T.check(joined == "+$279   +79 XP   +5 tokens", tag .. ": Cash, XP and Tokens in reading order over the pay rows ('+$279   +79 XP   +5 tokens')",
					table.concat(texts, " / "))
				local u = plain(ups.Text)
				local icon = ups:FindFirstChild("LeadIcon")
				local chevron = u == "3" and icon ~= nil and shown(icon)
				T.check(u == "3 level ups!" or chevron, tag .. ": the level-up part reads '3 level ups!', or the up-chevron and '3' where the words do not fit",
					"'" .. u .. "', icon " .. tostring(icon ~= nil))
				if not s[3] then
					T.check(u == "3 level ups!" and #rows == 1, tag .. ": on a PC card the whole line is one row, in words", table.concat(texts, " / ") .. " + '" .. u .. "'")
				end
				local cr = rect(card)
				for _, l in ipairs({ pay, pay2 or pay, ups }) do
					local ok, how = whole(l)
					T.check(ok, tag .. ": " .. l.Name .. " stands whole (real width)", how)
				end
				-- the level-up part after the ink of the pay row it shares (or alone on its row), inside the card
				local ur = rect(ups)
				local upad = ups:FindFirstChildOfClass("UIPadding")
				local lead = upad and upad.PaddingLeft.Offset * scaleOf(ups) or 0 -- (the chevron's room: PixelIcon.Lead pads the label)
				local bad = {}
				for _, r in ipairs(rows) do
					local rr = rect(r)
					local inkR = rr.X + realW(r)
					if ur.Y < rr.B - 0.5 and rr.Y < ur.B - 0.5 and ur.X < inkR + 4 - 0.5 then
						bad[#bad + 1] = r.Name .. " ink ends " .. fmt("%.1f", inkR)
					end
					if rr.X < cr.X + 4 - 0.5 or inkR > cr.R - 4 + 0.5 then
						bad[#bad + 1] = r.Name .. " outside the card " .. show(rr)
					end
				end
				local upsInk = ur.X + lead + realW(ups)
				if upsInk > cr.R - 4 + 0.5 then
					bad[#bad + 1] = "Ups ink ends " .. fmt("%.1f", upsInk)
				end
				T.check(#bad == 0, tag .. ": the parts 4 px of ink apart, inside the card", table.concat(bad, "; ") .. " | ups " .. show(ur) .. ", card " .. show(cr))
				local okL, howL = offLeave(card, ups)
				T.check(okL, tag .. ": the level-up part keeps 4 px of ink off LEAVE's edge (LEAVE stands up into the row above it)", howL)
				-- (Fable gate round 2: round 1's pin "the level-up part rides a pay row" held the chevron over the words at 896x414
				-- and 932x430, where the words on a row of their own keep clear of DASH; dropped for review C's rule) a landscape
				-- phone: the chevron only where every words form reached past DASH or LEAVE
				if s[3] then
					local okC, howC = chevronRule(card, rows)
					T.check(okC, tag .. ": the chevron only where every words form reaches past DASH or LEAVE (the words first)", howC)
				end
				b.End(ringFinal(8))
			end)
		end

		-- (review C) the between-round card on a landscape phone stays clear of DASH (the kit's 4 px of ink: the card's 2 px
		-- edge, DASH's 2 px edge), the Tokens round too (640 x 360: 6.6 px on DASH); where the taller card with the words on
		-- a row of their own stays clear (667 x 375, 844 x 390) the level ups read in words, as the approved C21_B
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			for _, tokens in ipairs({ 0, 5 }) do
				at(s[1], s[2], true, "C21 between-round card beside DASH" .. (tokens > 0 and ", Tokens" or ""), function(tag)
					local b = battle("Ring", { Round = 8 })
					if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
						return
					end
					b.End(ringWon(8, { Cash = 279, Xp = 79, Tokens = tokens, LevelUps = 3 }))
					KC.advance(0.9)
					local card, _, ups = nextCard()
					local mobile = pg():FindFirstChild("MobileControls")
					local dash = mobile and mobile:FindFirstChild("DashButton", true)
					if not T.check(card ~= nil and shown(card) and dash ~= nil and shown(dash), tag .. ": (setup) the between-round card and DASH show") then
						return
					end
					local cr, dr = rect(card), rect(dash)
					local xOver = cr.X < dr.R and dr.X < cr.R
					local gap = dr.Y - cr.B
					-- (the card's ink under its box: its edge and its drawn hard shadow, whole screen px, as the gate tool paints
					-- them: 6 px at 640 x 360, where the edge alone, 2.4, let the shadow stand 2.2 px from DASH's wood edge)
					local cf = card.AbsoluteSize.X / math.max(1, card.Size.X.Offset)
					local reach = math.max(1, math.floor(3 * cf + 0.5)) + math.max(1, math.floor(5 * cf + 0.5))
					local need = reach + 4 + 3 - 0.5
					T.check(not xOver or gap >= need, tag .. ": the card's ink keeps 4 px off DASH's (the card's edge and hard shadow under its box, DASH's 3 px wood edge over its own)",
						fmt("card %s, DASH %s: %.1f px, needs %.1f (limit %s, tried %s)", show(cr), show(dr), gap, need, tostring(card:GetAttribute("DashLimit")), tostring(card:GetAttribute("FormsTried"))))
					-- (review C: at 667 x 375 / 844 x 390 the chevron hid the words where the words' card stayed clear) the words
					-- where that card stays clear (844 x 390 both rounds); the chevron only where every form tried before it, the
					-- words among them, reached past DASH's limit (the card's own measure: DashLimit, FormsTried)
					local chevron = card:FindFirstChild("UpsChevron")
					-- (Fable gate round 1) the plain round at 844x390: its words on a row of their own stay clear of DASH and of the
					-- inline LEAVE (as before the fix). (Fable gate round 2) The Tokens round there is read by the rule below: the
					-- words first, the chevron only where every words form reaches past DASH or LEAVE
					if s[1] == 844 and tokens == 0 then
						T.check(ups ~= nil and shown(ups) and plain(ups.Text) == "3 level ups!", tag .. ": the level ups in words ('3 level ups!') where the card stays clear in that form",
							ups and plain(ups.Text) or "none")
					end
					if ups and shown(ups) then
						local okL, howL = offLeave(card, ups)
						T.check(okL, tag .. ": the level-up part keeps 4 px of ink off LEAVE's edge (LEAVE stands up into the row above it)", howL)
					end
					if chevron and shown(chevron) then
						-- (Fable gate round 2: review C's rule back, the words first) the chevron only where every words form tried
						-- before it reached past DASH's limit, and none was left out that fits (chevronRule)
						local okC, howC = chevronRule(card, payRows(card, card:FindFirstChild("Pay")))
						T.check(okC, tag .. ": the chevron only where every words form reaches past DASH or LEAVE (the words first)", howC .. ", off LEAVE " .. tostring(card:GetAttribute("FormsOffLeave")))
					end
					b.End(ringFinal(8))
				end)
			end
		end

		-- (Fable gate round 2) the record round and the server's own Tokens round on a landscape phone (DASH under the card at
		-- 640x360, 667x375, 812x375; 844x390 the control). The record line ("New record! Cash x3") lies between the pay rows and
		-- the countdown, so the pay rows' last one is not the row LEAVE stands up into: round 1 gave the level-up part LEAVE's
		-- room there anyway and pushed it onto a row of its own, the card a row taller (667x375's approved C21_B scene and
		-- 812x375 0.0 px from DASH, 640x360 11.4 px on it). And BattleCatalog.RingRewards pays Tokens only on a boss round's
		-- first win (100, with the record line): that card stood on DASH from stage C on (640x360 11.4 px; the tests' +5
		-- tokens round has no record line). Each round with no level up and with three:
		--   the pay rows in reading order, the record line, every part (the title too) whole and inside the card, 4 px of ink apart;
		--   the level-up part 4 px of ink off LEAVE, the chevron only where every words form reached past DASH or LEAVE;
		--   the card's ink 4 px off DASH's (the boss round at 640x360, the gate's acceptance: clear, or in its shortest form
		--   less on DASH than held-calls 2641cb90's 5.0 px; the 4 px rule's shortfall is carried in base_reds.txt);
		--   where the level ups show as the chevron, it rides a pay row and the card is no taller than the round's with none
		local ROUNDS = {
			{ name = "record round", round = 8, rw = { Cash = 279, Xp = 79, Record = true }, line = "+$279   +79 XP" },
			{ name = "boss round", round = 10, rw = { Cash = 375, Xp = 240, Tokens = 100, Record = true }, line = "+$375   +240 XP   +100 tokens", boss = true },
			{ name = "boss round, five-figure Cash", round = 10, rw = { Cash = 34500, Xp = 240, Tokens = 100, Record = true }, line = "+$34.5K   +240 XP   +100 tokens", boss = true },
		}
		do
			-- (the boss rounds' numbers are the server's: BattleCatalog.RingRewards(10, ..., true))
			local BCat = shared("BattleCatalog")
			local rr = BCat and type(BCat.RingRewards) == "function" and BCat.RingRewards(10, 0, true) or {}
			T.check(rr.Tokens == 100 and rr.Xp == 240 and rr.Record == true, "C21 boss round: (setup) the server's round 10 record win pays 240 XP, 100 tokens and the record line",
				fmt("Xp %s, Tokens %s, Record %s", tostring(rr.Xp), tostring(rr.Tokens), tostring(rr.Record)))
		end
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 812, 375 }, { 844, 390 } }) do
			for _, R in ipairs(ROUNDS) do
				local heights = {}
				for _, ups in ipairs({ 0, 3 }) do
					at(s[1], s[2], true, "C21 between-round card, " .. R.name .. ", " .. ups .. " level ups", function(tag)
						local b = battle("Ring", { Round = R.round })
						if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
							return
						end
						local rw = { LevelUps = ups }
						for k, v in pairs(R.rw) do
							rw[k] = v
						end
						b.End(ringWon(R.round, rw))
						KC.advance(0.9)
						local card, pay, upsL = nextCard()
						local mobile = pg():FindFirstChild("MobileControls")
						local dash = mobile and mobile:FindFirstChild("DashButton", true)
						if not T.check(card ~= nil and shown(card) and pay ~= nil and dash ~= nil and shown(dash), tag .. ": (setup) the between-round card, its pay line and DASH show") then
							b.End(ringFinal(R.round))
							return
						end
						local rows = payRows(card, pay)
						local texts = {}
						for _, r in ipairs(rows) do
							texts[#texts + 1] = plain(r.Text)
						end
						T.check(table.concat(texts, "   ") == R.line, tag .. ": the pay rows in reading order ('" .. R.line .. "')", table.concat(texts, " / "))
						local extra = card:FindFirstChild("Extra")
						T.check(extra ~= nil and shown(extra) and plain(extra.Text) == "New record! Cash x3", tag .. ": the record line shows", extra and plain(extra.Text) or "none")
						local cr = rect(card)
						local bad = {}
						local parts = { pay, rows[2], extra, card:FindFirstChild("Countdown") }
						if ups > 0 then
							parts[#parts + 1] = upsL
						end
						for _, l in pairs(parts) do
							if l and shown(l) and plain(l.Text) ~= "" then
								local okW, howW = whole(l)
								if not okW then
									bad[#bad + 1] = l.Name .. " not whole: " .. howW
								end
								local lr = rect(l)
								local lpad = l:FindFirstChildOfClass("UIPadding")
								local inkR = lr.X + (lpad and lpad.PaddingLeft.Offset * scaleOf(l) or 0) + realW(l)
								if lr.X < cr.X + 4 - 0.5 or inkR > cr.R - 4 + 0.5 then
									bad[#bad + 1] = fmt("%s ink %.1f..%.1f outside the card %s", l.Name, lr.X, inkR, show(cr))
								end
							end
						end
						if ups > 0 and upsL then
							local ur = rect(upsL)
							for _, r in ipairs(rows) do
								local rr = rect(r)
								local inkR = rr.X + realW(r)
								if ur.Y < rr.B - 0.5 and rr.Y < ur.B - 0.5 and ur.X < inkR + 4 - 0.5 then
									bad[#bad + 1] = r.Name .. " ink ends " .. fmt("%.1f", inkR) .. " under the level-up part at " .. fmt("%.1f", ur.X)
								end
							end
						end
						-- (the title too: the boss round's "ROUND 10 WON!" at 28 px ran past the card's edge on 7c3b57b1; as drawn,
						-- its caps role's capitals at their real width)
						local title = card:FindFirstChild("Title")
						if title and shown(title) then
							local Theme = shared("Theme")
							local tt = plain(title.Text)
							if Theme.CapsRoles and Theme.CapsRoles[title:GetAttribute("FontRole")] and type(Theme.Caps) == "function" then
								tt = Theme.Caps(tt)
							end
							local tr = rect(title)
							local inkR = tr.X + realW(title, tt)
							if tr.X < cr.X + 4 - 0.5 or inkR > cr.R - 4 + 0.5 then
								local okM, mv = pcall(Theme.Measure, title.Text, "Title", 28)
								bad[#bad + 1] = fmt("Title '%s' ink %.1f..%.1f outside the card %s (TextSize %s; Theme.Measure at 28: %s)", tt, tr.X, inkR, show(cr), tostring(title.TextSize), okM and tostring(mv) or "error")
							end
						end
						T.check(#bad == 0, tag .. ": every part whole and inside the card, 4 px of ink apart", table.concat(bad, "; "))
						if ups > 0 then
							if T.check(upsL ~= nil and shown(upsL), tag .. ": the line has its level-up part", upsL and "hidden" or "none") then
								local u = plain(upsL.Text)
								local icon = upsL:FindFirstChild("LeadIcon")
								T.check(u == "3 level ups!" or (u == "3" and icon ~= nil and shown(icon)), tag .. ": the level-up part reads '3 level ups!', or the up-chevron and '3'", "'" .. u .. "'")
								local okL, howL = offLeave(card, upsL)
								T.check(okL, tag .. ": the level-up part keeps 4 px of ink off LEAVE's edge", howL)
								local okC, howC = chevronRule(card, rows)
								T.check(okC, tag .. ": the chevron only where every words form reaches past DASH or LEAVE (the words first)", howC)
							end
						end
						local ink, howD = dashInk(card, dash)
						if ink then
							if R.boss and s[1] == 640 then
								-- (the gate's acceptance: clear, or no worse than held-calls 2641cb90, which drew it 5.0 px over DASH with its
								-- record line off the screen; the 4 px rule's shortfall is carried in base_reds.txt) 4 px off DASH, or where no
								-- form keeps that, the shortest form (FormsTried: each form's box bottom, design px), less than 5.0 px on DASH
								local triedS = tostring(card:GetAttribute("FormsTried") or "")
								local lowest = nil
								for e in triedS:gmatch("[^,]+") do
									local v = tonumber(e:match(":([%d%.]+)$"))
									lowest = (v and (lowest == nil or v < lowest)) and v or lowest
								end
								local bottom = card.Position.Y.Offset + card.Size.Y.Offset
								local shortest = lowest ~= nil and math.abs(bottom - lowest) <= 0.1
								T.check(ink >= 4 - 0.5 or (shortest and ink > -5.0), tag .. ": the card's ink 4 px off DASH's, or in its shortest form less on it than held-calls' 5.0 px (base_reds.txt)",
									howD .. fmt(", the card's bottom %.1f, the shortest %s", bottom, tostring(lowest)))
							else
								T.check(ink >= 4 - 0.5, tag .. ": the card's ink keeps 4 px off DASH's", howD)
							end
						end
						heights[ups] = { H = cr.B - cr.Y, Chevron = ups > 0 and upsL ~= nil and upsL.Name == "UpsChevron" and shown(upsL), UpsY = upsL and rect(upsL).Y, Rows = (function()
							local ys = {}
							for _, r in ipairs(rows) do
								ys[#ys + 1] = rect(r).Y
							end
							return ys
						end)() }
						b.End(ringFinal(R.round))
					end)
				end
				local h0, h3 = heights[0], heights[3]
				if h0 and h3 and h3.Chevron then
					local onRow = false
					for _, y in ipairs(h3.Rows) do
						onRow = onRow or math.abs(y - (h3.UpsY or -1e9)) <= 1
					end
					T.check(onRow and h3.H <= h0.H + 0.5, fmt("C21 between-round card, %s %dx%d: the chevron rides a pay row, the card no taller than with no level up", R.name, s[1], s[2]),
						fmt("chevron on a pay row %s, %.1f px against %.1f", tostring(onRow), h3.H, h0.H))
				end
			end
		end
		-- (Fable gate round 2) a portrait phone whose LEAVE shares the countdown's row (360x640, 384x640): the record round with
		-- three level ups keeps its ink 4 px off the fighter card's (round 1's own row took it 4.0 px onto it)
		for _, s in ipairs({ { 360, 640 }, { 384, 640 } }) do
			at(s[1], s[2], true, "C21 between-round card, record round, portrait", function(tag)
				local b = battle("Ring", { Round = 8 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End(ringWon(8, { Cash = 279, Xp = 79, Record = true, LevelUps = 3 }))
				KC.advance(0.9)
				local card, _, upsL = nextCard()
				local fighter = part("Fighter")
				if not T.check(card ~= nil and shown(card) and fighter ~= nil and shown(fighter) and upsL ~= nil and shown(upsL), tag .. ": (setup) the card, its level-up part and the fighter card show") then
					b.End(ringFinal(8))
					return
				end
				local gapF = apart(inkOf(card), inkOf(fighter))
				T.check(gapF >= 4 - 0.5, tag .. ": the card's ink keeps 4 px off the fighter card's", fmt("card %s, fighter %s: %.1f px", show(inkOf(card)), show(inkOf(fighter)), gapF))
				local okL, howL = offLeave(card, upsL)
				T.check(okL, tag .. ": the level-up part keeps 4 px of ink off LEAVE's edge", howL)
				b.End(ringFinal(8))
			end)
		end

		-- the RUN OVER card's "Level ups:" row (LEAVE after round 3): the three pets, the ready one's words gold
		local function upsRow(root)
			local found = nil
			for _, d in ipairs(root and root:GetDescendants() or {}) do
				if d:IsA("TextLabel") and d.Name == "LevelUps" and shown(d) then
					found = d
				end
			end
			return found
		end
		local function rowWhole(tag, row, card)
			local lines, widest, room = linesOf(row)
			T.check(lines <= 2 and widest <= room + 0.5, tag .. ": the 'Level ups:' row is whole in two lines at most", fmt("%d lines, widest %.1f in %.1f: '%s'", lines, widest, room, plain(row.Text)))
			local k = scaleOf(row)
			local need = lines * row.TextSize * k
			local rr = rect(row)
			T.check(rr.B - rr.Y >= need - 1 and card ~= nil and rr.X >= rect(card).X - 0.5 and rr.R <= rect(card).R + 0.5 and rr.B <= rect(card).B + 0.5,
				tag .. ": its box holds its lines, inside the card", show(rr) .. " for " .. fmt("%.1f", need) .. " px, card " .. (card and show(rect(card)) or "nil"))
			T.check(not plain(row.Text):find("%.%.%.$"), tag .. ": never cut with '...'", plain(row.Text))
		end
		local ups3 = { { Name = STORM, Level = 4 }, { Name = PHOENIX, Level = 4 }, { Name = MAGMA, Level = 4 } }
		for _, s in ipairs({ { 1280, 720, false }, { 844, 390, true }, { 640, 360, true } }) do
			at(s[1], s[2], s[3], "C21 RUN OVER card", function(tag)
				local b = battle("Ring", { Round = 3 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End(ringWon(3, { LevelUps = 3 }))
				KC.advance(0.9)
				b.End(ringFinal(3, ups3))
				KC.advance(0.8)
				local result = part("ResultCard")
				local row = upsRow(battleGui())
				if not T.check(row ~= nil, tag .. ": the RUN OVER card shows a 'Level ups:' row", "none") then
					return
				end
				local text = plain(row.Text)
				T.check(text:sub(1, 11) == "Level ups: " and text:find(STORM .. " Lv 4", 1, true) ~= nil, tag .. ": it names the pets and their levels", text)
				T.check(text == "Level ups: " .. STORM .. " Lv 4, " .. PHOENIX .. " Lv 4, " .. MAGMA .. " Lv 4" or text:find(", %+%d+ more$") ~= nil,
					tag .. ": all three, or the first ones and '+N more'", text)
				if s[1] == 1280 or s[1] == 844 then
					T.check(text == "Level ups: " .. STORM .. " Lv 4, " .. PHOENIX .. " Lv 4, " .. MAGMA .. " Lv 4", tag .. ": all three where the card has the room", text)
				end
				local icon = row:FindFirstChild("LeadIcon")
				T.check(icon ~= nil and shown(icon), tag .. ": the row leads with the up-chevron", tostring(icon))
				rowWhole(tag, row, result)
			end)
		end
		-- a pet that reached its evolve level in the run: "ready to evolve!" (gold words); whole on the card: no toast after
		at(1280, 720, false, "C21 ready to evolve, whole on the card", function(tag)
			local b = battle("Ring", { Round = 3 })
			if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
				return
			end
			b.End(ringWon(3, { LevelUps = 2 }))
			KC.advance(0.9)
			b.End(ringFinal(3, { { Name = STORM, Level = 20, Ready = true }, { Name = MAGMA, Level = 4 } }))
			KC.advance(0.8)
			local row = upsRow(battleGui())
			if T.check(row ~= nil, tag .. ": the 'Level ups:' row shows") then
				local text = plain(row.Text)
				T.check(text:find(STORM .. " Lv 20, ready to evolve!", 1, true) ~= nil, tag .. ": the pet reads '" .. STORM .. " Lv 20, ready to evolve!'", text)
				T.check(row.RichText == true and tostring(row.Text):find('<font color="#[%x]+">ready to evolve!</font>') ~= nil, tag .. ": the last words in their own (gold) colour", tostring(row.Text))
				rowWhole(tag, row, part("ResultCard"))
			end
			lp:SetAttribute("InBattle", nil)
			local BC = client("Controllers/BattleController")
			pcall(BC.HideResult)
			KC.advance(6)
			T.check(#toasts() == 0, tag .. ": shown whole on the card: no 'ready to evolve' toast follows", toastTexts())
		end)
		-- the row cut to "+N more" (three long names, all ready, at 640x360): one local toast after the HUD, none before
		at(640, 360, true, "C21 ready to evolve, cut to +N more", function(tag)
			local b = battle("Ring", { Round = 3 })
			if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
				return
			end
			b.End(ringWon(3, { LevelUps = 3 }))
			KC.advance(0.9)
			local list = {}
			for _, id in ipairs(LONG) do
				list[#list + 1] = { Name = petName(id), Level = 20, Ready = true }
			end
			b.End(ringFinal(3, list))
			KC.advance(0.8)
			local row = upsRow(battleGui())
			local text = row and plain(row.Text) or ""
			if not T.check(row ~= nil and text:find("[,!] %+%d+ more$") ~= nil, tag .. ": three long names, all ready, do not fit two lines here: the row is cut to '+N more'", text) then
				return
			end
			rowWhole(tag, row, part("ResultCard"))
			local hidden = {}
			for _, e in ipairs(list) do
				if not text:find(e.Name .. " Lv 20, ready to evolve!", 1, true) then
					hidden[#hidden + 1] = e.Name
				end
			end
			for _ = 1, 6 do
				KC.advance(0.5)
				local bad = {}
				for _, x in ipairs(toasts()) do
					if x.Text:find("ready to evolve", 1, true) then
						bad[#bad + 1] = x.Text
					end
				end
				T.check(#bad == 0, tag .. ": no 'ready to evolve' toast while the card is up", table.concat(bad, " | "))
			end
			lp:SetAttribute("InBattle", nil)
			pcall(client("Controllers/BattleController").HideResult)
			local got = {}
			for _ = 1, 12 do
				KC.advance(0.5)
				-- (lane hc-toast33 fix round 1) a slim line shows a short form: read by the whole text it stands for (StripOf); what it
				-- shows still says "evolve" and is no "..." stub ("Frostling Penguin..." was)
				for _, x in ipairs(toasts()) do
					local of = x.Card and x.Card:GetAttribute("StripOf") or x.Text
					if of:find("ready to evolve", 1, true) and x.Text:find("evolve", 1, true) and not x.Text:find("...", 1, true) then
						got[of] = true
					end
				end
			end
			local texts = {}
			for t in pairs(got) do
				texts[#texts + 1] = t
			end
			local want = (#hidden == 1) and (hidden[1] .. " is ready to evolve!") or (hidden[1] .. " and " .. (#hidden - 1) .. " more are ready to evolve!")
			T.check(#texts == 1 and texts[1] == want, tag .. ": exactly one local toast after the HUD has closed: '" .. want .. "'", table.concat(texts, " | "))
		end)
		-- no card at all (an End the client could not match to a card): every ready pet gets the toast
		if T.check(NC and type(NC.ReadyAfterFight) == "function", "C21 cards: NotifyController.ReadyAfterFight (the one local toast)") then
			at(1280, 720, false, "C21 ready, no card", function(tag)
				NC.ReadyAfterFight({ STORM, MAGMA })
				KC.advance(3)
				local hit = 0
				for _, x in ipairs(toasts()) do
					if x.Text == STORM .. " and 1 more are ready to evolve!" then
						hit = hit + 1
					end
				end
				T.check(hit == 1, tag .. ": no card drew the words: one toast for both", toastTexts())
			end)
		end

		-- (review C, C21: "the dungeon loot chip already says 3 level ups!" was not true: the chip shows the toast's short form,
		-- which had no count, and the level-up toasts of a dungeon room are gone) the loot chip of a room that paid level ups
		-- carries the up-chevron and the count after its words, whole, inside the chip, at the phone sizes and on a PC
		-- (a PC between two rooms shows the run card, whose loot toast keeps its words, "(3 level ups!)": smoke_p5_dungeon.lua)
		-- (gate 2 C21, Opus stand-in) the chip sizes itself with DungeonController's R.measure, which on a device is
		-- TextService's real width; the mock's TextService is a flat 0.5 em ("+$380 +24 tokens +70XP" 209 design px, really
		-- 220.6), so the chip would size itself to words narrower than it draws. Its MEASURE hook gives it the real widths
		-- (faceW, the widths the "whole" lines read) for these cases, as the renders' metrics do; put back after
		local function realChip(fn)
			return function(tag)
				local DC = client("Controllers/DungeonController")
				local metrics = DC and type(DC.Metrics) == "table" and DC.Metrics or nil
				T.check(metrics ~= nil, tag .. ": (setup) DungeonController.Metrics, the chip's measure hook")
				local saved = metrics and metrics.MEASURE
				if metrics then
					metrics.MEASURE = function(label, text)
						local w = faceW(label, text, label.TextSize)
						return w and Vector2.new(w, label.TextSize) or nil
					end
				end
				local ok, err = pcall(fn, tag)
				if metrics then
					metrics.MEASURE = saved
				end
				if not ok then
					error(err, 0)
				end
			end
		end
		-- band: the case of the largest phones (below)
		local function lootChip(tag, band)
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			-- (a band case keeps its run past the flash: an InBattle that starts with "D", as the server's run sets it, else
			-- DungeonController's R.check drops the run 3 s after the attribute changes)
			lp:SetAttribute("InBattle", band and "DHcf10" or "HcfD10")
			KC.toClient("DungeonState", "Run", { RunId = "HcfD10", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
				State = "Corridor", Phase = "Walk", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
			KC.advance(0.4)
			KC.toClient("DungeonState", "Loot", { Room = 2, Cash = 380, Tokens = 24, Xp = 70, LevelUps = 3 })
			KC.advance(0.4)
			local run = pg():FindFirstChild("NimbusDungeonRun")
			local chip = run and run:FindFirstChild("RunChip", true)
			local text = chip and chip:FindFirstChild("Text", true)
			if not T.check(chip ~= nil and shown(chip) and text ~= nil and shown(text) and plain(text.Text):find("+$380", 1, true) ~= nil,
				tag .. ": (setup) the chip flashes the room's loot", text and plain(text.Text) or "no chip") then
				return
			end
			local ups = chip:FindFirstChild("Ups", true)
			if not T.check(ups ~= nil and shown(ups) and plain(ups.Text) == "3", tag .. ": the chip counts the room's level ups ('3' after the loot)",
				ups and ("'" .. plain(ups.Text) .. "' shown " .. tostring(shown(ups))) or "no Ups part") then
				return
			end
			local icon = ups:FindFirstChild("LeadIcon")
			T.check(icon ~= nil and shown(icon), tag .. ": with the up-chevron", tostring(icon))
			local cr, ur = rect(chip), rect(ups)
			local upad = ups:FindFirstChildOfClass("UIPadding")
			local inkR = ur.X + (upad and upad.PaddingLeft.Offset * scaleOf(ups) or 0) + realW(ups)
			T.check(ur.X >= cr.X - 0.5 and inkR <= cr.R + 0.5 and ur.Y >= cr.Y - 0.5 and ur.B <= cr.B + 0.5, tag .. ": the count inside the chip",
				show(ur) .. fmt(" (ink to %.1f)", inkR) .. " in " .. show(cr))
			local tr = rect(text)
			T.check(ur.X >= tr.X + math.min(realW(text), tr.R - tr.X) - 0.5, tag .. ": after the loot's words", show(ur) .. " vs words " .. show(tr))
			local ok, how = whole(text)
			local inBand = cr.Y < (Mock.TopInset or 0) - 0.5
			T.check(ok, tag .. ": the loot's words whole beside it", how .. (inBand and " (the chip in Roblox's top band)" or " (the chip under the band)"))
			if band then
				-- wherever the chip goes for the words and the count, it stays clear of the wallet strips it sits beside or
				-- hangs under, inside the screen, and in the band left of Roblox's "..." button (the band's right 60 px)
				local vp = Mock.Viewport
				local hud = pg():FindFirstChild("NimbusHud")
				local cur = hud and hud:FindFirstChild("Currency", true)
				local wr = (cur and shown(cur) and cur.AbsoluteSize.X > 0) and rect(cur) or nil
				T.check(wr ~= nil, tag .. ": (setup) the wallet strips show beside the loot chip")
				T.check(wr == nil or not overlap(cr, wr), tag .. ": the chip clear of the wallet strips", show(cr) .. " vs wallet " .. show(wr))
				T.check(cr.X >= -0.5 and cr.R <= vp.X + 0.5 and cr.B <= vp.Y + 0.5 and (not inBand or cr.R <= vp.X - 60 + 0.5),
					tag .. ": the chip inside the screen (in the band: left of Roblox's '...' button)", show(cr) .. fmt(" in %dx%d", vp.X, vp.Y))
				-- the flash over (its 4 s), the chip is back in the band with the run's words and no count
				KC.advance(4.5)
				local after = rect(chip)
				local left = chip:FindFirstChild("Ups", true)
				T.check(shown(chip) and after.Y < (Mock.TopInset or 0) - 0.5 and not (left and shown(left)),
					tag .. ": the flash over, the chip is back in the band, no count", show(after) .. " '" .. plain(text.Text) .. "'" .. ((left and shown(left)) and " with a count" or ""))
			end
		end
		-- the band sizes' own control: a room's loot with no level up keeps the chip in the band, its words whole, as before
		-- the count (the chip leaves the band only for a count it cannot hold beside the whole words)
		local function lootNoUps(tag)
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			lp:SetAttribute("InBattle", "DHcf11")
			KC.toClient("DungeonState", "Run", { RunId = "HcfD11", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
				State = "Corridor", Phase = "Walk", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
			KC.advance(0.4)
			KC.toClient("DungeonState", "Loot", { Room = 2, Cash = 380, Tokens = 24, Xp = 70, LevelUps = 0 })
			KC.advance(0.4)
			local run = pg():FindFirstChild("NimbusDungeonRun")
			local chip = run and run:FindFirstChild("RunChip", true)
			local text = chip and chip:FindFirstChild("Text", true)
			if not T.check(chip ~= nil and shown(chip) and text ~= nil and shown(text) and plain(text.Text):find("+$380", 1, true) ~= nil,
				tag .. ": (setup) the chip flashes the room's loot", text and plain(text.Text) or "no chip") then
				return
			end
			local ups = chip:FindFirstChild("Ups", true)
			local cr = rect(chip)
			T.check(not (ups and shown(ups)), tag .. ": no count", ups and plain(ups.Text) or "")
			T.check(cr.Y < (Mock.TopInset or 0) - 0.5, tag .. ": the chip stays in Roblox's top band", show(cr))
			local ok, how = whole(text)
			T.check(ok, tag .. ": the loot's words whole", how)
		end
		for _, s in ipairs({ { 640, 360, true }, { 667, 375, true }, { 844, 390, true } }) do
			at(s[1], s[2], s[3], "C21 dungeon loot chip", realChip(function(tag)
				lootChip(tag, false)
			end))
		end
		-- (gate 2 C21, Opus stand-in: on the largest iPhones in landscape the chip sits in Roblox's top band beside a whole
		-- wallet, sized to the band's free span, and the count took its room out of the words: "+$380 +24 tokens..." and the
		-- chevron at 932x430, "+70.." at 956x440; the words were whole there before the count) the band sizes as a phone
		-- draws them: Roblox's top band reported (GuiService.TopbarInset: its left buttons to 112, its "..." from W - 72, as
		-- the client reads it on a device and the renders draw it; the mock's nil puts the pill at the 212 fallback, 92 px
		-- right, and the chip then drops under the band) and the render's whole wallet (48.2K, 320, 1.25K tokens); both
		-- put back after
		local Cfg = shared("Config")
		local WALLET = { { (Cfg and Cfg.Attr.Cash) or "Cash", 48200 }, { (Cfg and Cfg.Attr.Gems) or "Gems", 320 }, { (Cfg and Cfg.Attr.Tokens) or "CloudTokens", 1250 } }
		local kept = {}
		for i, a in ipairs(WALLET) do
			kept[i] = lp:GetAttribute(a[1])
			lp:SetAttribute(a[1], a[2])
		end
		for _, s in ipairs({ { 926, 428, true }, { 932, 430, true }, { 956, 440, true } }) do
			Mock.TopbarInset = Rect.new(112, 0, s[1] - 72, 58)
			at(s[1], s[2], s[3], "C21 dungeon loot chip, the top band", realChip(function(tag)
				local tb = pg():FindFirstChild("NimbusTopBar")
				local pill = tb and tb:FindFirstChild("Pill", true)
				local pr = pill and shown(pill) and rect(pill) or nil
				-- (the band as a phone reports it: the pill right of Roblox's buttons at 112 + 8, not at the mock's 212 fallback)
				if T.check(pr ~= nil and math.abs(pr.X - 120) < 0.5, tag .. ": (setup) Roblox's top band reported: the pill starts at 120", show(pr)) then
					lootChip(tag, true)
				end
			end))
			at(s[1], s[2], s[3], "C21 dungeon loot chip, the top band, no level up", realChip(lootNoUps))
			Mock.TopbarInset = nil
		end
		for i, a in ipairs(WALLET) do
			lp:SetAttribute(a[1], kept[i])
		end

		-- the dungeon's End card: the same row from the End's Ups
		for _, s in ipairs({ { 1280, 720, false }, { 844, 390, true } }) do
			at(s[1], s[2], s[3], "C21 dungeon End card", function(tag)
				KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
				lp:SetAttribute("InBattle", "HcfD7")
				KC.toClient("DungeonState", "Run", { RunId = "HcfD7", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 4, RoomCount = 4, Wave = 2, Waves = 2,
					State = "Treasure", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
				KC.advance(0.4)
				KC.toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = true, Reason = "Cleared", Room = 4,
					Totals = { Cash = 1630, Tokens = 170, Xp = 360, Gems = 0 }, Ups = { { Name = STORM, Level = 20, Ready = true }, { Name = MAGMA, Level = 9 } } })
				lp:SetAttribute("InBattle", nil)
				KC.advance(0.8)
				local run = pg():FindFirstChild("NimbusDungeonRun")
				local card = run and run:FindFirstChild("EndCard", true)
				local row = upsRow(card)
				if not T.check(card ~= nil and shown(card) and row ~= nil, tag .. ": the End card shows a 'Level ups:' row") then
					return
				end
				local text = plain(row.Text)
				T.check(text == "Level ups: " .. STORM .. " Lv 20, ready to evolve! " .. MAGMA .. " Lv 9", tag .. ": it names both, the ready one's words after its level", text)
				rowWhole(tag, row, card)
			end)
		end

		-- the loss screen: a wiped ring run and a lost dungeon floor, "ready to evolve!" on that pet's row
		local function lossReady(tag)
			local gui = pg():FindFirstChild("NimbusLoss")
			local found, rows = nil, 0
			for _, d in ipairs(gui and gui:GetDescendants() or {}) do
				if d:IsA("Frame") and d.Name:match("^PetRow%d$") and shown(d) then
					rows = rows + 1
					local ready = d:FindFirstChild("Ready", true)
					if ready and shown(ready) then
						found = { Row = d, Label = ready }
					end
				end
			end
			T.check(rows == 3, tag .. ": (setup) the loss screen shows the three pet rows", tostring(rows))
			if T.check(found ~= nil, tag .. ": a pet row shows 'ready to evolve!'") then
				T.check(plain(found.Label.Text) == "ready to evolve!", tag .. ": its words", plain(found.Label.Text))
				local ok, how = whole(found.Label)
				T.check(ok, tag .. ": whole", how)
				-- (review C) a kit gold tag, as the battle HUD's TARGET: the gold face, the brown ink, a 2 px wood edge
				local Sign = shared("Theme").Sign
				local stroke = found.Label:FindFirstChildOfClass("UIStroke")
				T.check(found.Label.BackgroundTransparency < 0.5 and found.Label.BackgroundColor3 == Sign.Gold and found.Label.TextColor3 == Sign.Text
					and stroke ~= nil and stroke.Thickness >= 2 - 0.01, tag .. ": a gold tag (the gold face, the brown ink, its 2 px edge: PixelIcon.WholeTree makes it 2 whole screen px), as TARGET",
					fmt("face %s (T %.1f), ink %s, edge %s", tostring(found.Label.BackgroundColor3), found.Label.BackgroundTransparency, tostring(found.Label.TextColor3), tostring(stroke and stroke.Thickness)))
				local rr, lr = rect(found.Row), rect(found.Label)
				T.check(lr.X >= rr.X - 0.5 and lr.R <= rr.R + 0.5 and lr.Y >= rr.Y - 0.5 and lr.B <= rr.B + 0.5, tag .. ": inside its row", show(lr) .. " in " .. show(rr))
				local name = found.Row:FindFirstChild("Name")
				T.check(name ~= nil and plain(name.Text) == STORM, tag .. ": on the row of the pet that is ready", name and name.Text or "?")
			end
			local others = 0
			for _, d in ipairs(gui and gui:GetDescendants() or {}) do
				if d.Name == "Ready" and d:IsA("TextLabel") and shown(d) then
					others = others + 1
				end
			end
			T.check(others == 1, tag .. ": only that row", tostring(others))
		end
		local lossPets = {
			{ Key = "stormfang", PetId = "stormfang", Before = 18, After = 20, XpFrac = 0.1, XpBefore = 0.7, Ready = true },
			{ Key = "magma_cub", PetId = "magma_cub", Before = 12, After = 13, XpFrac = 0.4, XpBefore = 0.3 },
			{ Key = "obsidian_phoenix", PetId = "obsidian_phoenix", Before = 9, After = 9, XpFrac = 0.6, XpBefore = 0.2 },
		}
		for _, s in ipairs({ { 1280, 720, false }, { 844, 390, true }, { 640, 360, true } }) do
			at(s[1], s[2], s[3], "C21 loss screen, a wiped ring run", function(tag)
				local b = battle("Ring", { Round = 3 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End({ Mode = "Ring", Outcome = "Loss", Won = false, Spectator = false, Reason = "Wipe", Round = 3,
					Rewards = { Won = false, Final = true, Round = 3, Cash = 0, Xp = 40, LevelUps = 1, Start = 1, Pets = lossPets,
						Run = { Wins = 2, Cash = 540, Xp = 120, Tokens = 0, Round = 3, Start = 1, Best = 12 } } })
				KC.advance(1.2)
				lossReady(tag)
				-- the words whole on the loss screen: no toast after it closes
				pcall(client("Controllers/LossScreen").Hide)
				lp:SetAttribute("InBattle", nil)
				KC.advance(6)
				local bad = {}
				for _, x in ipairs(toasts()) do
					if x.Text:find("ready to evolve", 1, true) then
						bad[#bad + 1] = x.Text
					end
				end
				T.check(#bad == 0, tag .. ": the loss screen said it: no toast after", table.concat(bad, " | "))
			end)
			at(s[1], s[2], s[3], "C21 loss screen, a lost dungeon floor", function(tag)
				KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
				lp:SetAttribute("InBattle", "HcfD8")
				KC.toClient("DungeonState", "Run", { RunId = "HcfD8", Floor = 5, Name = "Ember Forge", Element = "Fire", Room = 3, RoomCount = 4, Wave = 1, Waves = 2,
					State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
				KC.advance(0.4)
				KC.toClient("DungeonState", "End", { Floor = 5, Name = "Ember Forge", Cleared = false, Reason = "Wipe", Room = 3, Solo = true,
					Totals = { Cash = 520, Tokens = 52, Xp = 160, Gems = 0 }, Pets = lossPets })
				lp:SetAttribute("InBattle", nil)
				KC.advance(1.2)
				lossReady(tag)
			end)
		end
		KC.flushErrors("hc_c21_cards")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- TOASTFIGHT hc_toastfight_strip, hc_toastfight_forms
	----------------------------------------------------------------------------------------------------------------
	local LEVEL_UP = "Stormfang reached Lv 5! Power 101, Health 573, Speed 273"
	-- the HUD parts a strip keeps off (the boxes of their shown children where the holder is a holder)
	local function fightParts()
		local out = {}
		local bg = battleGui()
		local function add(name, obj)
			if obj and obj:IsA("GuiObject") and shown(obj) and obj.AbsoluteSize.X > 4 then
				out[#out + 1] = { Name = name, Rect = rect(obj) }
			end
		end
		for _, holder in ipairs({ "Enemies", "Team", "Commands" }) do
			local h = bg and bg:FindFirstChild(holder, true)
			for _, c in ipairs(h and shown(h) and h:GetChildren() or {}) do
				add(holder .. "." .. c.Name, c)
			end
		end
		for _, name in ipairs({ "LeaveButton", "NextRoundCard", "Cheer", "Retreat" }) do
			for _, d in ipairs(bg and bg:GetDescendants() or {}) do
				if d.Name == name and d:IsA("GuiObject") then
					add(name, d)
				end
			end
		end
		local run = pg():FindFirstChild("NimbusDungeonRun")
		for _, name in ipairs({ "RunCard", "RunChip" }) do
			add(name, run and run:FindFirstChild(name, true))
		end
		local mobile = pg():FindFirstChild("MobileControls")
		for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
			if (d:IsA("TextButton") or d:IsA("ImageButton")) then
				add("MobileControls." .. d.Name, d)
			end
		end
		return out
	end
	-- the one strip under the top card: checks its place and returns it (nil when none shows)
	local function checkStrip(tag, want)
		local top = part("TopCard")
		local list = toasts()
		T.check(top ~= nil and shown(top), tag .. ": (setup) the top card shows")
		if not T.check(#list == 1, tag .. ": one toast shows: the strip", toastTexts()) then
			return nil
		end
		local s = list[1]
		local tr, sr = rect(top), rect(s.Card)
		T.check(s.Card:GetAttribute("FightStrip") == true, tag .. ": it is the fight strip (FightStrip)", tostring(s.Card:GetAttribute("FightStrip")))
		T.check(plain(s.Text) == want, tag .. ": it reads '" .. want .. "'", "'" .. plain(s.Text) .. "'")
		local ok, how = whole(s.Label)
		-- (lane hc-toast33, owner decision 39 part 1) the slim label wraps (TextWrapped) where its home allows 2 lines; the
		-- fighter's strip stays one line (SlimLines 1, plan rule 8)
		T.check(ok and (s.Label.TextWrapped ~= true or s.Card:GetAttribute("SlimLines") == 1), tag .. ": one line, whole", how .. " SlimLines " .. tostring(s.Card:GetAttribute("SlimLines")))
		T.check(math.abs(sr.X - tr.X) <= 2 and math.abs(sr.R - tr.R) <= 2, tag .. ": as wide as the top card (within 2 px)", show(sr) .. " vs top card " .. show(tr))
		-- (review C: the strip's width taken from its unrounded right edge put its left edge 0.2 px left of the card's, its ink
		-- 3.8 px from the fighter card's at 640 x 360) never left of the card, never past its right edge
		T.check(sr.X >= tr.X - 0.05 and sr.R <= tr.R + 0.05, tag .. ": inside the top card's span (its left edge the card's)", fmt("strip %.2f..%.2f, card %.2f..%.2f", sr.X, sr.R, tr.X, tr.R))
		-- (PLAN: "6 px under the card's shadow") the strip's wood edge (2 px outside its box) 6 to 10 px under the top card's
		-- drawn hard shadow (BattleController K.SHADOW_PX: 6 px past its box)
		local air = (sr.Y - 2) - (tr.B + 6)
		T.check(air >= 5.5 and air <= 10, tag .. ": 6 to 10 px under the top card's shadow", fmt("%.1f px (box to box %.1f)", air, sr.Y - tr.B))
		local h = sr.B - sr.Y
		local k = scaleOf(s.Card)
		T.check(math.abs(h - 40 * k) <= 1, tag .. ": 40 design px tall (" .. fmt("%.0f", 40 * k) .. " px)", fmt("%.1f px", h))
		local bad = {}
		for _, p in ipairs(fightParts()) do
			if overlap(sr, p.Rect) then
				bad[#bad + 1] = p.Name .. " " .. show(p.Rect)
			end
		end
		T.check(#bad == 0, tag .. ": clear of the enemy rows, the team, the keys, Leave, the between-round card and the run card", show(sr) .. " on " .. table.concat(bad, "; "))
		T.check(sr.B <= Mock.Viewport.Y + 0.5 and sr.X >= -0.5 and sr.R <= Mock.Viewport.X + 0.5, tag .. ": inside the screen", show(sr))
		return s
	end
	S.hc_toastfight_strip = guarded("hc_toastfight_strip", function()
		for _, s in ipairs({ { 667, 375 }, { 640, 360 }, { 844, 390 } }) do
			for _, mode in ipairs({ "Ring", "Dungeon", "Raid", "Duel" }) do
				at(s[1], s[2], true, "TOASTFIGHT strip, " .. mode, function(tag)
					local b = battle(mode, { Round = 1, Full = mode == "Raid" and s[1] == 640 })
					if not T.check(b ~= nil, tag .. ": (setup) a " .. mode .. " fight") then
						return
					end
					if mode == "Dungeon" then
						KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
						KC.toClient("DungeonState", "Run", { RunId = "HcfD9", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 1, Waves = 3,
							State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = true })
						KC.advance(0.6)
					end
					KC.toClient("Notify", LEVEL_UP, "good", 4)
					KC.advance(1)
					checkStrip(tag, "Stormfang reached Lv 5!")
					-- a second toast waits for the first: never beside it
					KC.toClient("Notify", "Room 1 cleared! +$155 +5 tokens", "token", 4)
					KC.advance(0.6)
					local list = toasts()
					T.check(#list == 1 and plain(list[1].Text) == "Stormfang reached Lv 5!", tag .. ": a second toast waits: the first one stays alone", toastTexts())
					KC.advance(4.5)
					list = toasts()
					T.check(#list == 1 and plain(list[1].Text) == "Room 1 cleared!", tag .. ": then the second shows, alone, in the strip", toastTexts())
					b.End({ Mode = mode, Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
				end)
			end
			-- between two ring rounds: the top card stays, the strip hangs from it, clear of the between-round card
			at(s[1], s[2], true, "TOASTFIGHT strip between two ring rounds", function(tag)
				local b = battle("Ring", { Round = 3 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				b.End(ringWon(3))
				KC.advance(0.9)
				local card = part("NextRoundCard")
				T.check(card ~= nil and shown(card), tag .. ": (setup) the between-round card shows")
				KC.toClient("Notify", LEVEL_UP, "good", 4)
				KC.advance(1)
				checkStrip(tag, "Stormfang reached Lv 5!")
				b.End(ringFinal(3))
			end)
		end
		-- (review C) the strip is a fighter's: a spectator (no InBattle; spectating starts by itself near a running duel or raid)
		-- keeps the column, and a docked window (the Arena window beside the arena) turns the strip off for anyone, so no
		-- toast hangs over the window from a card it covers
		local NK = client("UI/NeonKit")
		for _, s in ipairs({ { 640, 360 }, { 844, 390 } }) do
			for _, docked in ipairs({ false, true }) do
				at(s[1], s[2], true, docked and "TOASTFIGHT spectator, docked window" or "TOASTFIGHT spectator", function(tag)
					local b = battle("Spectate", { Seconds = 1.5 })
					if not T.check(b ~= nil and part("TopCard") ~= nil and shown(part("TopCard")), tag .. ": (setup) a duel from the stands, its card shown") then
						return
					end
					local gui, dock = nil, nil
					if docked then
						if not T.check(NK and type(NK.Dock) == "function", tag .. ": (setup) NeonKit.Dock") then
							return
						end
						gui = Instance.new("ScreenGui")
						gui.Name = "HcfDockTest"
						gui.IgnoreGuiInset = false
						gui.Parent = pg()
						local holder = Instance.new("Frame")
						holder.Name = "Holder"
						holder.Parent = gui
						dock = NK.Dock(holder, nil, 560, 560)
						KC.advance(0.3)
					end
					local ok, err = pcall(function()
						KC.toClient("Notify", "Welcome back to Nimbus Climb! Your pets missed you.", "info", 4)
						KC.advance(1)
						local list = toasts()
						if T.check(#list >= 1, tag .. ": (setup) the toast shows", toastTexts()) then
							local t = list[#list]
							-- (lane hc-toast33, owner decision 39 part 1 and plan rule 9) a spectator's toast is the watch home's slim line
							-- under the watch card (S2); a window docked during the watch caps its right end 8 px left of the window,
							-- else (no room) the column
							local home = t.Card:GetAttribute("SlimHome")
							local r = rect(t.Card)
							local okHome = home == "watch"
							if docked then
								local x0 = nil
								for _, d in ipairs((NK and NK.OpenDocks and NK.OpenDocks()) or {}) do
									x0 = math.min(x0 or math.huge, d.x0)
								end
								okHome = (home == "watch" and x0 ~= nil and r.R <= x0 - 8 + 0.5) or t.Card:GetAttribute("FightStrip") ~= true
							end
							T.check(okHome, tag .. ": (decision 39) a spectator's toast is the watch home's line (docked: capped 8 px left of the window, else the column)",
								"'" .. plain(t.Text) .. "' home " .. tostring(home) .. " " .. show(r))
							-- (the column itself, where no spot beside the window holds a toast on a phone in a fight, keeps its corner:
							-- the C7 rule held for the owner, playtest 1128 group A; this lane's part is the strip, off over a window)
						end
					end)
					if dock and dock.Disconnect then
						pcall(dock.Disconnect)
					end
					if gui then
						gui:Destroy()
					end
					b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
					if not ok then
						error(err, 0)
					end
				end)
			end
		end
		-- (review C) a repeated toast on the strip: its form fitted beside the count, the count whole at the line's end (the
		-- form used to fit the whole room and the count ran past the strip, cut by the label's AtEnd)
		at(640, 360, true, "TOASTFIGHT strip repeat count", function(tag)
			local b = battle("Raid", { Seconds = 1.5 })
			if not T.check(b ~= nil, tag .. ": (setup) a raid") then
				return
			end
			KC.toClient("Notify", "Bubble Axolotl reached Lv 12! Power 88, Health 410, Speed 190", "good", 6)
			KC.advance(0.2)
			KC.toClient("Notify", "Bubble Axolotl reached Lv 12! Power 88, Health 410, Speed 190", "good", 6)
			KC.advance(1)
			local list = toasts()
			if T.check(#list == 1 and list[1].Card:GetAttribute("FightStrip") == true, tag .. ": (setup) one strip", toastTexts()) then
				local s = list[1]
				local line = plain(s.Text)
				T.check(line:find("  x2$") ~= nil, tag .. ": the strip ends with its count ('  x2')", "'" .. line .. "'")
				local ok, how = whole(s.Label)
				T.check(ok, tag .. ": the line with its count whole", how)
			end
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- (review C) a toast of one word wider than the strip is cut at a character, never inside one ("a" then 30 two-byte
		-- letters: an 8-byte cut split the fourth)
		at(640, 360, true, "TOASTFIGHT strip, one long accented word", function(tag)
			local b = battle("Raid", { Seconds = 1.5 })
			if not T.check(b ~= nil, tag .. ": (setup) a raid") then
				return
			end
			KC.toClient("Notify", "a" .. string.rep("\195\133", 30), "info", 4)
			KC.advance(1)
			local list = toasts()
			if T.check(#list >= 1 and list[#list].Card:GetAttribute("FightStrip") == true, tag .. ": (setup) the strip shows", toastTexts()) then
				local text = list[#list].Label.Text
				-- (the mock's utf8.len counts bytes: the bytes walked here) every lead byte with its continuation bytes
				local function valid(s)
					local i = 1
					while i <= #s do
						local c = s:byte(i)
						local len = (c < 128 and 1) or (c >= 194 and c <= 223 and 2) or (c >= 224 and c <= 239 and 3) or (c >= 240 and c <= 244 and 4) or nil
						if not len or i + len - 1 > #s then
							return false
						end
						for j = i + 1, i + len - 1 do
							local d = s:byte(j)
							if d < 128 or d > 191 then
								return false
							end
						end
						i = i + len
					end
					return true
				end
				T.check(valid(text) and text:find("...", 1, true) ~= nil, tag .. ": the strip's words are whole UTF-8 (no letter split)", fmt("%q", text))
			end
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- (review C) a fighter's own fight with a docked window open: the column's rule there too
		at(844, 390, true, "TOASTFIGHT fighter, docked window", function(tag)
			local b = battle("Raid", { Seconds = 1.5 })
			if not T.check(b ~= nil and NK and type(NK.Dock) == "function", tag .. ": (setup) a raid and NeonKit.Dock") then
				return
			end
			local gui = Instance.new("ScreenGui")
			gui.Name = "HcfDockTest"
			gui.IgnoreGuiInset = false
			gui.Parent = pg()
			local holder = Instance.new("Frame")
			holder.Name = "Holder"
			holder.Parent = gui
			local dock = NK.Dock(holder, nil, 560, 560)
			KC.advance(0.3)
			local ok, err = pcall(function()
				KC.toClient("Notify", LEVEL_UP, "good", 4)
				KC.advance(1)
				local list = toasts()
				if T.check(#list >= 1, tag .. ": (setup) the toast shows", toastTexts()) then
					T.check(list[#list].Card:GetAttribute("FightStrip") ~= true, tag .. ": no fight strip while a window is docked", toastTexts())
				end
			end)
			if dock and dock.Disconnect then
				pcall(dock.Disconnect)
			end
			gui:Destroy()
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
			if not ok then
				error(err, 0)
			end
		end)
		-- the column elsewhere: a PC, a tablet, a portrait phone (no strip)
		for _, s in ipairs({ { 1280, 720, false }, { 1024, 768, true }, { 390, 844, true } }) do
			at(s[1], s[2], s[3], "TOASTFIGHT column kept", function(tag)
				local b = battle("Ring", { Round = 1 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				KC.toClient("Notify", LEVEL_UP, "good", 4)
				KC.advance(1)
				local list = toasts()
				if T.check(#list >= 1, tag .. ": (setup) the toast shows") then
					T.check(list[1].Card:GetAttribute("FightStrip") ~= true and plain(list[1].Text) == LEVEL_UP, tag .. ": the column's toast with its whole text", "'" .. plain(list[1].Text) .. "'")
				end
				b.End({ Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
			end)
		end
		KC.flushErrors("hc_toastfight_strip")
	end)

	-- the strip-form table (PLAN section 4, TOASTFIGHT), each row's server string as its sender writes it (the file and the
	-- literal the source must still hold) and the strip form
	local FORMS = {
		-- (f[6]: the 640x360 form where the plan's is measured too wide for the strip there: checked below, so a wider strip
		-- brings the plan's form back)
		{ "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash", "info", "Round 1: Obsidian Phoenix!", "server/Services/BattleService.lua", '"Champion Ring, round " .. first .. who .. "! F = target', "Round 1: Phoenix!" },
		{ "Double Rewards hour in 2 minutes! Battle tokens x2.", "info", "x2 Rewards in 2 minutes!", "server/Services/EventService.lua", '"Double Rewards hour in " .. minutesText(secondsLeft) .. "! Battle tokens x"' },
		-- (review C: 640 x 360's strip keeps its whole-px edges inside the card's span, 181 px: the plan's form is measured too wide)
		{ "Step into the battle zone to fight.", "bad", "Step into the battle zone.", "server/Services/BattleService.lua", "Step into the battle zone to fight.", "Enter the battle zone." },
		{ "Your pet is back with you: press Engage first.", "bad", "Engage first.", "server/Services/BattleService.lua", "Your pet is back with you: press Engage first." },
		{ "Stormfang reached Lv 5! Power 101, Health 573, Speed 273", "good", "Stormfang reached Lv 5!", "server/Services/PetCareService.lua", 'petName(def, key) .. " reached Lv " .. level' },
		{ "Storm Titan (Starter) was defeated by 3 raiders! Top damage: Mia, 41%", "good", "Storm Titan defeated!", "server/Services/EventService.lua", 'who .. " was defeated by " .. #fighters' },
		-- (stage S fix round 1's note: the run-over toast can arrive as the fight's HUD closes)
		{ "Run over after round 12: 11 wins, +$2,571, +806 XP. New record: round 11!", "info", "Run over after round 12.", "server/Services/BattleService.lua", 'local text = "Run over after round " .. tostring(s.Round) .. ": "' },
		{ "Your whole team fainted: the run is over", "bad", "Your team fainted.", "server/Services/BattleService.lua", "Your whole team fainted: the run is over" },
		-- (review C) the raid's start toast (BattleService, a raid fighter's Start): its one teaching sentence, the dodge, is
		-- what the strip keeps (the first-sentence rule cut it to "You fight Storm...", the advice never shown on a phone)
		{ "You fight Storm Titan (Starter tier)! DASH out of glowing circles and lines.", "info", "DASH out of glowing circles!", "server/Services/BattleService.lua",
			'" (" .. tier.Id .. " tier)! DASH out of glowing circles and lines."', "DASH out of the circles!" },
	}
	S.hc_toastfight_forms = guarded("hc_toastfight_forms", function()
		local NC = client("Controllers/NotifyController")
		T.check(NC and type(NC.StripRow) == "function", "TOASTFIGHT forms: NotifyController.StripRow (the table's row a text matches)")
		-- the senders still write these strings (a renamed toast fails here, not silently in the fallback)
		local root = (ARGS and ARGS.root) or "."
		for _, f in ipairs(FORMS) do
			local fh = io.open(root .. "/src/" .. f[4], "rb")
			local src = fh and fh:read("*a") or ""
			if fh then
				fh:close()
			end
			T.check(src:find(f[5], 1, true) ~= nil, "TOASTFIGHT forms: " .. f[4] .. " still sends '" .. f[5] .. "'", #src .. " bytes read")
		end
		for _, size in ipairs({ { 640, 360 }, { 667, 375 } }) do
			local small = size[1] == 640
			at(size[1], size[2], true, "TOASTFIGHT forms", function(tag)
				local b = battle("Ring", { Round = 1, Seconds = 1 })
				if not T.check(b ~= nil, tag .. ": (setup) a ring fight") then
					return
				end
				for i, f in ipairs(FORMS) do
					local want = (small and f[6]) or f[3]
					if NC and type(NC.StripRow) == "function" then
						local DW = shared("DeviceWords")
						local words = DW and DW.Text(f[1]) or f[1]
						T.check(NC.StripRow(words) == i, tag .. ": row " .. i .. " matches its own (touch) text, not the fallback", "'" .. words .. "' -> " .. tostring(NC.StripRow(words)))
					end
					KC.toClient("Notify", f[1], f[2], 3)
					KC.advance(1)
					local list = toasts()
					local got = list[1]
					if T.check(#list == 1 and got ~= nil and got.Card:GetAttribute("FightStrip") == true, tag .. ": row " .. i .. ": the strip shows", toastTexts()) then
						T.check(plain(got.Text) == want, tag .. ": row " .. i .. " reads '" .. want .. "'", "'" .. plain(got.Text) .. "'")
						local ok, how = whole(got.Label)
						T.check(ok, tag .. ": row " .. i .. " whole (no '...')", how)
						if small and f[6] then
							-- the plan's own form really is too wide here (else the plan's form must show)
							local room = got.Label.AbsoluteSize.X
							local need = realW(got.Label, f[3])
							T.check(need > room, tag .. ": row " .. i .. ": the plan's '" .. f[3] .. "' does not fit the strip here", fmt("%.1f px for %.1f", need, room))
						end
					end
					KC.advance(3)
				end
				b.End({ Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
			end)
		end
		-- (review C, the render toasts:raidstart) in a real raid at 640 x 360 the strip stops short of DASH beside it: the raid
		-- start's line still says the dodge whole ("DASH out of ... circles!"), never the word cut "DASH out of the..."
		at(640, 360, true, "TOASTFIGHT raid start in a raid", function(tag)
			local b = battle("Raid")
			if not T.check(b ~= nil, tag .. ": (setup) a raid") then
				return
			end
			b.Run(1)
			KC.toClient("Notify", FORMS[9][1], FORMS[9][2], 4)
			KC.advance(1)
			local list = toasts()
			local got = list[1]
			if T.check(#list == 1 and got ~= nil and got.Card:GetAttribute("FightStrip") == true, tag .. ": (setup) the strip shows", toastTexts()) then
				local text = plain(got.Text)
				T.check(text:find("^DASH out of .*circles!$") ~= nil, tag .. ": the dodge whole ('DASH out of ... circles!')", "'" .. text .. "'")
				local ok, how = whole(got.Label)
				T.check(ok, tag .. ": whole (no '...')", how)
			end
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		KC.flushErrors("hc_toastfight_forms")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- I11 hc_i11_wallet_away
	----------------------------------------------------------------------------------------------------------------
	local function wallet()
		local hud = pg():FindFirstChild("NimbusHud")
		local cur = hud and hud:FindFirstChild("Currency", true)
		return cur, cur ~= nil and shown(cur) and cur.AbsoluteSize.X > 0
	end
	S.hc_i11_wallet_away = guarded("hc_i11_wallet_away", function()
		local Cfg = shared("Config")
		local CASH, GEMS = (Cfg and Cfg.Attr.Cash) or "Cash", (Cfg and Cfg.Attr.Gems) or "Gems"
		lp:SetAttribute(CASH, 48200)
		lp:SetAttribute(GEMS, 320)
		local PHONE = { [true] = { { 360, 640 }, { 390, 844 }, { 640, 360 }, { 667, 375 }, { 844, 390 } }, [false] = { { 1024, 768, true }, { 1280, 720, false } } }
		for _, away in ipairs({ true, false }) do
			for _, s in ipairs(PHONE[away]) do
				local touch = away or s[3]
				for _, mode in ipairs({ "Raid", "Dungeon" }) do
					at(s[1], s[2], touch, "I11 wallet, " .. mode, function(tag)
						local _, before = wallet()
						T.check(before, tag .. ": (setup) the wallet shows before the fight")
						local b = battle(mode, { Full = mode == "Raid" })
						if not T.check(b ~= nil, tag .. ": (setup) a " .. mode .. " fight") then
							return
						end
						KC.advance(0.6)
						local _, during = wallet()
						if away then
							T.check(not during, tag .. ": the wallet is away for the fight")
						else
							T.check(during, tag .. ": a tablet / PC keeps the wallet in the fight")
						end
						-- a new wave (a raid's minions came with the enrage; a dungeon's second wave)
						if mode == "Dungeon" then
							b.Sim:SpawnEnemies(petTeam(2, 6, 24), { Wave = 2, Anchor = { 0, 12 } })
						end
						b.Run(1.5)
						local _, waves = wallet()
						T.check(waves == not away, tag .. ": the same through the fight's waves", "shown " .. tostring(waves))
						b.End({ Mode = mode, Outcome = "Win", Won = true, Spectator = false, Reason = mode == "Raid" and "BossDown" or "Cleared",
							Rewards = mode == "Raid" and { Tokens = 420, Gems = 5, Xp = 180, LevelUps = 0, Tier = "Gold", Share = 0.34, Damage = 5120 } or { Dungeon = true } })
						lp:SetAttribute("InBattle", nil)
						KC.advance(0.5)
						pcall(client("Controllers/BattleController").HideResult)
						KC.advance(6)
						local _, after = wallet()
						T.check(after, tag .. ": the wallet is back once the fight's HUD has closed")
					end)
				end
			end
		end
		-- a ring fight is not this hold's (the portrait boss strip's own holds may step the strips aside there)
		at(844, 390, true, "I11 wallet, Ring", function(tag)
			local b = battle("Ring", { Round = 2 })
			if not T.check(b ~= nil, tag .. ": (setup) a ring fight") then
				return
			end
			KC.advance(0.6)
			local _, during = wallet()
			T.check(during, tag .. ": a ring fight keeps the wallet (the item is the Raid and the Dungeon)")
			b.End({ Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- the enemy list's shown rows and its "+n more" tag
		local function listParts()
			local bg = battleGui()
			local en = bg and bg:FindFirstChild("Enemies", true)
			local rows, more = {}, nil
			for _, c in ipairs(en and en:GetChildren() or {}) do
				if c.Name:match("^Row%d+$") and shown(c) then
					rows[#rows + 1] = c
				elseif c.Name == "More" and shown(c) then
					more = c
				end
			end
			table.sort(rows, function(a, c)
				return rect(a).Y < rect(c).Y
			end)
			return rows, more
		end
		-- every shown row and the tag clear of the fighter card, the keys, CHEER / BACK and the run chip; the names whole
		local function listClear(tag, rows, more)
			local fighter = part("Fighter")
			local bad = {}
			local obstacles = {}
			if fighter then
				obstacles[#obstacles + 1] = { "the fighter card", rect(fighter) }
			end
			for _, p in ipairs(fightParts()) do
				if p.Name:find("^Commands%.") or p.Name == "Cheer" or p.Name == "Retreat" or p.Name:find("^MobileControls%.") or p.Name == "RunChip" then
					obstacles[#obstacles + 1] = { p.Name, p.Rect }
				end
			end
			-- (review C) the helper cards under the fighter card (side by side they reach under the list's column)
			local bgH = battleGui()
			local holderH = bgH and bgH:FindFirstChild("Team", true)
			holderH = holderH and holderH:FindFirstChild("Helpers")
			for _, hcell in ipairs(holderH and holderH:GetChildren() or {}) do
				if hcell:IsA("GuiObject") and hcell.Name:match("^Helper%d$") and shown(hcell) then
					obstacles[#obstacles + 1] = { "helper " .. hcell.Name, rect(hcell) }
				end
			end
			local list = {}
			for _, r in ipairs(rows) do
				list[#list + 1] = r
			end
			list[#list + 1] = more
			for _, r in ipairs(list) do
				for _, o in ipairs(obstacles) do
					if overlap(rect(r), o[2]) then
						bad[#bad + 1] = r.Name .. " " .. show(rect(r)) .. " on " .. o[1] .. " " .. show(o[2])
					end
				end
			end
			T.check(fighter ~= nil and #bad == 0, tag .. ": no row on the fighter card, a helper, a key, CHEER or the run chip", table.concat(bad, "; "))
			-- (review C, I11: beside the fighter card under a portrait strip the first row kept 6.4 px of the 8 off the strip's
			-- shadow, battle_hud_no_overlap's rule) the rows' selected bracket (4 design px and its 2.4 px edge) 8 px under the
			-- top card's 6 px shadow, where the card stands above them
			local topCard = part("TopCard")
			if topCard and rows[1] and rect(topCard).B <= rect(rows[1]).Y then
				local f = rows[1].AbsoluteSize.Y / math.max(1, rows[1].Size.Y.Offset)
				local air = rect(rows[1]).Y - (4 * f + 2.4) - (rect(topCard).B + 6)
				T.check(air >= 8 - 0.5, tag .. ": the rows keep 8 px off the top card above them (its shadow and their bracket counted)", fmt("%.1f px", air))
			end
			-- the fighter's name whole beside the list, and every row's name whole (the row's base name where the whole one has no
			-- room: the kit's fallback, as the spectator's cells and the fight strip)
			local fname = fighter and fighter:FindFirstChild("PetName", true)
			if fname and fname:IsA("TextLabel") then
				local ok, how = whole(fname)
				T.check(ok, tag .. ": the fighter's name whole", how)
			end
			for _, r in ipairs(rows) do
				local name = r:FindFirstChild("PetName")
				if name then
					local ok, how = whole(name)
					T.check(ok, tag .. ": " .. r.Name .. "'s name whole", how)
				end
			end
			return fighter
		end
		-- the real dungeon run's room fight (DungeonController's run chip shown, its room reserved under the list, as the
		-- dungeon:run view draws it): the run state first, then the room's battle
		local function dungeonRoom(enemies, runId)
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			local b = battle("Dungeon", { Enemies = enemies })
			lp:SetAttribute("InBattle", runId)
			KC.toClient("DungeonState", "Run", { RunId = runId, Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 1, Waves = 3,
				State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = true })
			KC.advance(0.6)
			if b then
				b.Run(0.5)
			end
			return b
		end
		-- 360x640, a dungeon room of five in the real run: two rows and "+3 more" in the freed spot right of the fighter card
		-- (PLAN I11, the approved I11_A), clear of the fighter card, the keys, CHEER and the run chip
		at(360, 640, true, "I11 dungeon list in the freed spot", function(tag)
			local b = dungeonRoom(5, "HcfD11")
			if not T.check(b ~= nil, tag .. ": (setup) a dungeon room of five") then
				return
			end
			local chip = pg():FindFirstChild("NimbusDungeonRun")
			chip = chip and chip:FindFirstChild("RunChip", true)
			T.check(chip ~= nil and shown(chip), tag .. ": (setup) the run's chip shows (the real dungeon:run view)")
			local rows, more = listParts()
			T.check(#rows == 2, tag .. ": two enemy rows", tostring(#rows))
			-- (review C: in the real run the helpers stand side by side under the fighter card, helper 2 reaching under the
			-- list's column: "+3 more" at either end of the column lay on it, 8.8 px in the render) "+3 more", or its short
			-- form "+3" (Hud.TagBeside's) only where the whole tag, at the column's right end, would reach a helper
			local moreText = more and plain(more.Text) or nil
			local fullFits = true
			if moreText == "+3" and rows[1] then
				local size = more.TextSize
				local fullW = #"+3 more" * size * 0.53 + 18 * (more.AbsoluteSize.X / math.max(1, more.Size.X.Offset))
				local colR = rect(rows[1]).R
				local tagY0, tagY1 = rect(more).Y, rect(more).B
				local holderH = battleGui() and battleGui():FindFirstChild("Team", true)
				holderH = holderH and holderH:FindFirstChild("Helpers")
				for _, hcell in ipairs(holderH and holderH:GetChildren() or {}) do
					if hcell:IsA("GuiObject") and hcell.Name:match("^Helper%d$") and shown(hcell) then
						local hr = rect(hcell)
						if hr.R + 4 > colR - fullW and hr.Y < tagY1 + 4 and hr.B > tagY0 then
							fullFits = false
						end
					end
				end
			end
			T.check(moreText == "+3 more" or (moreText == "+3" and not fullFits), tag .. ": '+3 more' under them (or '+3' where the whole tag would reach a helper)",
				tostring(moreText))
			local fighter = listClear(tag, rows, more)
			if fighter and rows[1] then
				T.check(rect(rows[1]).X >= rect(fighter).R and rect(rows[1]).Y < rect(fighter).B, tag .. ": the rows stand beside the fighter card (the freed spot)",
					show(rect(rows[1])) .. " vs " .. show(rect(fighter)))
			end
			b.End({ Mode = "Dungeon", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- (review C) the full raid at 360 x 640 and the C5 views at 320 x 568 (the base's enemy rows on the fighter card, 15.2 /
		-- 36 to 42 px; with the wallet away they started at the top beside a wider card, 32.8 px on it): the list in the freed
		-- spot, no row on the fighter card
		for _, c in ipairs({ { 360, 640, "Raid" }, { 320, 568, "Raid" }, { 320, 568, "Dungeon" }, { 320, 568, "DungeonRun" } }) do
			at(c[1], c[2], true, "I11 list beside the fighter card, " .. c[3], function(tag)
				local b
				if c[3] == "DungeonRun" then
					b = dungeonRoom(4, "HcfD12")
				else
					b = battle(c[3], { Full = c[3] == "Raid", Seconds = 4 })
					if b then
						b.Run(1)
					end
				end
				if not T.check(b ~= nil, tag .. ": (setup) the fight") then
					return
				end
				local rows, more = listParts()
				T.check(#rows >= 1, tag .. ": (setup) the enemy list shows", tostring(#rows))
				local fighter = listClear(tag, rows, more)
				if fighter and rows[1] and rect(rows[1]).Y < rect(fighter).B then
					T.check(rect(rows[1]).X >= rect(fighter).R, tag .. ": a row level with the fighter card stands right of it", show(rect(rows[1])) .. " vs " .. show(rect(fighter)))
				end
				b.End({ Mode = c[3] == "Raid" and "Raid" or "Dungeon", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
			end)
		end
		lp:SetAttribute(CASH, nil)
		lp:SetAttribute(GEMS, nil)
		KC.flushErrors("hc_i11_wallet_away")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- I3 hc_i3_share_row
	----------------------------------------------------------------------------------------------------------------
	S.hc_i3_share_row = guarded("hc_i3_share_row", function()
		local function shareParts()
			local top = part("TopCard")
			local row = top and top:FindFirstChild("ShareRow", true)
			local pill = top and top:FindFirstChild("SharePill", true)
			local players = top and top:FindFirstChild("Players", true)
			return top, row, pill, players
		end
		-- the row's words: "Your share 18%" + "Gold at 25%" (PC and portrait), or the pill
		local CASES = { { 0.18, "18%", "Gold at 25%" }, { 0.30, "30%", "Gold!" }, { 0, "0%", "Bronze at 2%" }, { 0.249, "24%", "Gold at 25%" }, { 0.05, "5%", "Silver at 10%" } }
		for _, s in ipairs({ { 1920, 1080, false }, { 1280, 720, false }, { 390, 844, true }, { 360, 640, true } }) do
			at(s[1], s[2], s[3], "I3 share row", function(tag)
				local b = battle("Raid")
				if not T.check(b ~= nil, tag .. ": (setup) a raid") then
					return
				end
				-- (review C: at 390 x 844 the 15 blocks were 3 px wide, all edge: the 18 % and the 30 % meters drew the same) the
				-- meter's blocks each show a face (no pips) and its lit part follows the share
				local litAt = {}
				for _, c in ipairs(CASES) do
					b.Send("Share", { Share = c[1] })
					b.Run(0.4)
					local top, row = shareParts()
					local blocks = row and row:FindFirstChild("Meter") and row.Meter:FindFirstChild("Blocks", true)
					if blocks and shown(blocks) then
						local lit, n, minW = 0, 0, math.huge
						local stone = shared("Theme") and shared("Theme").Sign and shared("Theme").Sign.Stone
						for _, blk in ipairs(blocks:GetChildren()) do
							local face = blk.Name:match("^Block%d+$") and blk:FindFirstChild("Face")
							if face then
								n = n + 1
								minW = math.min(minW, blk.AbsoluteSize.X)
								if stone and face.BackgroundColor3 ~= stone then
									lit = lit + 1
								end
							end
						end
						litAt[c[1]] = { Lit = lit, Count = n, Px = minW }
					end
					if T.check(row ~= nil and shown(row), tag .. ": the share row shows (" .. c[1] .. ")") then
						local text, nextMedal = row:FindFirstChild("ShareText"), row:FindFirstChild("NextMedal")
						T.check(text ~= nil and plain(text.Text) == "Your share " .. c[2], tag .. ": 'Your share " .. c[2] .. "' for " .. c[1], text and plain(text.Text) or "none")
						T.check(nextMedal ~= nil and plain(nextMedal.Text) == c[3], tag .. ": '" .. c[3] .. "' for " .. c[1], nextMedal and plain(nextMedal.Text) or "none")
						for _, l in ipairs({ text, nextMedal }) do
							if l then
								local ok, how = whole(l)
								T.check(ok, tag .. ": " .. l.Name .. " whole", how)
							end
						end
						local meter = row:FindFirstChild("Meter")
						T.check(meter ~= nil and meter:FindFirstChild("MarkBronze") and meter:FindFirstChild("MarkSilver") and meter:FindFirstChild("MarkGold"), tag .. ": the meter with its three marks")
						local rr = rect(row)
						for _, name in ipairs({ "BossName", "Hp", "LeaveButton" }) do
							local o = top:FindFirstChild(name, true) or part(name)
							if o and shown(o) then
								T.check(not overlap(rr, rect(o)), tag .. ": the row clear of " .. name, show(rr) .. " vs " .. show(rect(o)))
							end
						end
						T.check(rr.X >= rect(top).X - 0.5 and rr.R <= rect(top).R + 0.5 and rr.B <= rect(top).B + 0.5, tag .. ": inside the boss card", show(rr) .. " in " .. show(rect(top)))
					end
				end
				local a, z = litAt[0.18], litAt[0.30]
				if a or z then
					-- (SignKit's layFit: a block's face shows inside its 2 px wood edges where it keeps MIN_FACE, 4 px: 8 screen px a
					-- block) every block 8 screen px or more, the lit part growing with the share
					local function faces(r)
						return r ~= nil and type(r.Px) == "number" and r.Px >= 8 - 0.05
					end
					T.check(faces(a) and faces(z) and z.Lit > a.Lit,
						tag .. ": the meter's blocks show their faces (8 px or more) and the 30 % meter is fuller than the 18 % one",
						fmt("18%%: %s of %s lit, blocks %s px; 30%%: %s of %s lit, blocks %s px", tostring(a and a.Lit), tostring(a and a.Count), tostring(a and a.Px),
							tostring(z and z.Lit), tostring(z and z.Count), tostring(z and z.Px)))
				end
				-- a Share for another battle: ignored
				KC.toClient("BattleState", "Share", { Share = 0.9 }, "not_this_battle")
				b.Run(0.4)
				local _, row = shareParts()
				local text = row and row:FindFirstChild("ShareText")
				T.check(text ~= nil and plain(text.Text) == "Your share 5%", tag .. ": a Share for another battle id changes nothing", text and plain(text.Text) or "none")
				-- the result card: the last Share (Final), floored, beside the medal paid (0.249 -> 24%, the payer's 0.2496 -> 25% half up)
				b.Send("Share", { Share = 0.249, Final = true })
				KC.advance(0.1)
				b.End({ Mode = "Raid", Outcome = "Win", Won = true, Spectator = false, Reason = "BossDown",
					Rewards = { Tokens = 300, Gems = 5, Xp = 180, LevelUps = 0, Tier = "Silver", Share = 0.2496, Damage = 5120 } })
				KC.advance(0.8)
				local result = part("ResultCard")
				local stat = result and result:FindFirstChild("Stat_Damage", true)
				local value = stat and stat:FindFirstChild("Value")
				T.check(value ~= nil and plain(value.Text) == "24%", tag .. ": the result card's share is the last Share's, floored ('24%' beside Silver, never '25%')", value and plain(value.Text) or "none")
			end)
		end
		-- a short landscape phone: the pill form, and the full raid's card no taller with the share
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			for _, full in ipairs({ false, true }) do
				at(s[1], s[2], true, full and "I3 share pill, full raid" or "I3 share pill", function(tag)
					local b = battle("Raid", { Full = full, Seconds = full and 4 or 2 })
					if not T.check(b ~= nil, tag .. ": (setup) a raid") then
						return
					end
					b.Run(2) -- (the full raid's waves and pills settle first: the height before the share is the settled card's)
					local top = part("TopCard")
					local h0 = top and top.AbsoluteSize.Y or 0
					b.Send("Share", { Share = 0.18 })
					b.Run(0.4)
					local _, row, pill, players = shareParts()
					T.check(row == nil or not shown(row), tag .. ": no row on a short landscape phone (the card may not grow)")
					local inPill = pill and shown(pill) and plain(pill.Text) or nil
					local inPlayers = players and shown(players) and plain(players.Text) or nil
					-- (review C: the share took any row it needed, a pill alone on it, the card past 45 %) the share's forms in their
					-- order (Share.FitPill): the whole pill, "18% · Gold 25%" with the sword, "18%·Gold 25%" without it, each in its own
					-- place then in the tier pill's; "18%"; joined to the players pill; none. A form is taken only where every one before
					-- it broke a rule, as the card's own measure shows (ShareTried: "wide" wider than the pill column, "tall" past the
					-- card's limit, "lone" a pill more alone on a row), and the one taken keeps them (the pills' rows and lone pills
					-- read below)
					local form = top and top:GetAttribute("ShareForm")
					local triedS = top and top:GetAttribute("ShareTried") or ""
					local base, pRows, jRows = top and top:GetAttribute("ShareBaseRows"), top and top:GetAttribute("SharePillRows"), top and top:GetAttribute("ShareJoinRows")
					local FORMS = { ["18% · Gold at 25%"] = "whole", ["18% · Gold 25%"] = "mid", ["18%·Gold 25%"] = "bare", ["18%"] = "short" }
					local taken = (inPill and FORMS[inPill]) or ((inPlayers and inPlayers:find(" · 18%", 1, true)) and "join") or (form == "none" and "none") or nil
					T.check(taken ~= nil, tag .. ": the share as one of its forms (a pill, joined to the players pill, or none)", tostring(inPill) .. " / " .. tostring(inPlayers))
					local before, okBefore = {}, true
					for entry in tostring(triedS):gmatch("[^,]+") do
						local f, why = entry:match("^([%w/]+):(%a+)$")
						if f then
							before[#before + 1] = entry
							if why == "ok" then
								okBefore = (f:gsub("/tier", "") == taken)
								break
							end
						end
					end
					T.check(taken == nil or taken == "none" or taken == "join" or okBefore, tag .. ": the form taken is the first that keeps the rules (each one before it broke one)",
						fmt("taken %s; tried %s", tostring(taken), table.concat(before, ",")))
					-- (the whole form's own measure: its width against the column, its rows and lone pills against the card's)
					local pillW, colW = top and top:GetAttribute("SharePillW"), top and top:GetAttribute("SharePillCol")
					if taken and taken ~= "whole" then
						local wholeWhy = tostring(triedS):match("^whole:(%a+)")
						T.check(wholeWhy == "wide" and type(pillW) == "number" and type(colW) == "number" and pillW > colW
							or wholeWhy == "tall" or wholeWhy == "lone", tag .. ": a shorter form only where the whole pill breaks a rule (the card's own measure)",
							fmt("whole: %s; pill %s, column %s, rows %s of %s", tostring(wholeWhy), tostring(pillW), tostring(colW), tostring(pRows), tostring(top and top:GetAttribute("ShareLimit"))))
					end
					if not full then
						T.check(inPill ~= nil, tag .. ": a raid that is not full shows the pill itself (PLAN: 'at 640x360 the pill form')", tostring(inPill) .. " / " .. tostring(inPlayers))
					end
					-- the pills keep the kit's rule: no more pills alone on a row than without the share
					local lone, rowsY = 0, {}
					for _, p in ipairs(top and top:FindFirstChild("Pills", true) and top:FindFirstChild("Pills", true):GetChildren() or {}) do
						if p:IsA("GuiObject") and shown(p) and p.AbsoluteSize.X > 1 then
							local k = math.floor(rect(p).Y / 4 + 0.5)
							rowsY[k] = (rowsY[k] or 0) + 1
						end
					end
					local nRows = 0
					for _, n in pairs(rowsY) do
						nRows = nRows + 1
						if n == 1 then
							lone = lone + 1
						end
					end
					local baseLone = top and top:GetAttribute("ShareBaseLone")
					T.check(type(baseLone) == "number" and (nRows < 2 and 0 or lone) <= baseLone, tag .. ": no more pills alone on a row than without the share",
						fmt("%s alone now, %s without the share", tostring(nRows < 2 and 0 or lone), tostring(baseLone)))
					-- the pill's sword inside the pill's own box (640 x 360: it stood 8.6 px out of it, on the card's ink)
					local leadIcon = pill and shown(pill) and pill:FindFirstChild("LeadIcon")
					if leadIcon then
						local lr, pr = rect(leadIcon), rect(pill)
						T.check(lr.X >= pr.X - 2.5 and lr.R <= pr.R + 0.5, tag .. ": the pill's sword inside the pill (its 2 px wood edge)", show(lr) .. " in " .. show(pr))
					end
					if pill and shown(pill) then
						local lead = pill:FindFirstChild("LeadIcon")
						T.check((lead ~= nil) == (taken ~= "bare"), tag .. ": the pill leads with the sword (all but the bare form)", tostring(taken) .. ", sword " .. tostring(lead ~= nil))
					end
					-- the form that shows stands inside the boss card (its laid-out place, not a pill left outside the flow)
					local form = (pill and shown(pill)) and pill or ((players and shown(players)) and players or nil)
					if form and top then
						local fr, tr = rect(form), rect(top)
						T.check(fr.X >= tr.X - 0.5 and fr.R <= tr.R + 0.5 and fr.Y >= tr.Y - 0.5 and fr.B <= tr.B + 0.5, tag .. ": the share's " .. form.Name .. " inside the boss card", show(fr) .. " in " .. show(tr))
					end
					local h1 = top and top.AbsoluteSize.Y or 0
					if full then
						T.check(h1 <= h0 + 0.5, tag .. ": the full raid's card is no taller with the share", fmt("%.1f -> %.1f px", h0, h1))
					else
						-- (review C: at 640 x 360 the pill alone on a fourth pill row took the card from 43.8 % to 50.9 % of the height)
						-- the share never takes a landscape phone's card past 45 % of the screen's height (the kit's rule the gate tool
						-- reads for the full raid)
						local cap = 0.45 * Mock.Viewport.Y
						T.check(h1 <= math.max(h0, cap) + 0.5, tag .. ": the share keeps the card under 45 % of the height (or no taller)",
							fmt("%.1f -> %.1f px, 45 %% = %.1f", h0, h1, cap))
						-- (review C: "18%" alone dropped the next medal, the item's point) a raid that is not full names the next medal;
						-- at 640 x 360 it does (the bare form in the tier's place). Elsewhere "18%" only where every form that names it
						-- broke a rule (ShareTried: no "ok" before "short")
						local names = inPill ~= nil and inPill:find("Gold", 1, true) ~= nil and inPill:find("25%%") ~= nil
						local medalTried, medalOk = 0, false
						for entry in tostring(triedS):gmatch("[^,]+") do
							local f, why = entry:match("^(%a+)[/%a]*:(%a+)$")
							if f == "whole" or f == "mid" or f == "bare" then
								medalTried = medalTried + 1
								medalOk = medalOk or why == "ok"
							end
						end
						local medalBroke = taken == "short" and medalTried >= 3 and not medalOk
						T.check(names or (s[1] ~= 640 and medalBroke), tag .. ": the pill names the next medal ('Gold' and '25%'" .. (s[1] ~= 640 and ", or every form naming it breaks a rule)" or ")"),
							tostring(inPill) .. " (tried " .. tostring(triedS) .. ")")
					end
					b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
				end)
			end
		end
		-- (stage C, C5 at 320 x 568) a portrait phone whose boss strip has no room for the row (the card may not grow): the
		-- 34 px row turned the strip into the old card beside the fighter's, 1.6 px on it. The strip keeps the top of the
		-- screen above the fighter card, no taller with the share, the share a pill or joined to the players pill
		at(320, 568, true, "I3 share, tight strip", function(tag)
			local b = battle("Raid")
			if not T.check(b ~= nil, tag .. ": (setup) a raid") then
				return
			end
			b.Run(1)
			local top = part("TopCard")
			local h0 = top and top.AbsoluteSize.Y or 0
			b.Send("Share", { Share = 0.18 })
			b.Run(0.4)
			local _, row, pill, players = shareParts()
			top = part("TopCard")
			local fighter = part("Fighter")
			local tr, fr = top and rect(top), fighter and rect(fighter)
			T.check(tr ~= nil and fr ~= nil and tr.B <= fr.Y and tr.X < fr.R, tag .. ": the boss strip spans the top, above the fighter card",
				(tr and show(tr) or "no card") .. " vs " .. (fr and show(fr) or "no fighter card"))
			T.check(row == nil or not shown(row), tag .. ": no share row in the tight strip")
			local inPill = pill and shown(pill) and plain(pill.Text) or nil
			local inPlayers = players and shown(players) and plain(players.Text) or nil
			-- (review C) one of the pill's forms (Share.FitPill: in its own place or the tier pill's), or joined
			local PILLS = { ["18% · Gold at 25%"] = true, ["18% · Gold 25%"] = true, ["18%·Gold 25%"] = true, ["18%"] = true }
			T.check((inPill ~= nil and PILLS[inPill] == true) or (inPlayers ~= nil and inPlayers:find(" · 18%", 1, true) ~= nil),
				tag .. ": the share as a pill or joined to the players pill", tostring(inPill) .. " / " .. tostring(inPlayers))
			T.check(top ~= nil and top.AbsoluteSize.Y <= h0 + 0.5, tag .. ": the strip no taller with the share", fmt("%.1f -> %.1f px", h0, top and top.AbsoluteSize.Y or 0))
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- (stage C) the won raid's last Share (Final) changes the share pill's words under the result card: the card stays
		-- hidden behind it (the pills' relayout showed it again, 11 px out beside the result card at 844 x 390)
		at(844, 390, true, "I3 share, won raid", function(tag)
			local b = battle("Raid")
			if not T.check(b ~= nil, tag .. ": (setup) a raid") then
				return
			end
			b.Send("Share", { Share = 0.18 })
			b.Run(1)
			-- (review C: with an advance between them the pills relaid while the boss card still showed, so the check passed
			-- without its fix) the last Share and the End in one server step, as BattleService sends them: the pills' words
			-- change only once the result card holds the screen
			b.Send("Share", { Share = 0.34, Final = true })
			b.Send("End", { BattleId = b.Id, Mode = "Raid", Outcome = "Win", Won = true, Spectator = false, Reason = "BossDown",
				Rewards = { Tokens = 420, Gems = 5, Xp = 180, LevelUps = 2, Tier = "Gold", Share = 0.34, Damage = 5120 } })
			local peeked = nil
			for _ = 1, 15 do
				KC.advance(0.1)
				local top = part("TopCard")
				if not peeked and top and shown(top) and part("ResultCard") and shown(part("ResultCard")) then
					peeked = show(rect(top))
				end
			end
			local result, top = part("ResultCard"), part("TopCard")
			T.check(result ~= nil and shown(result), tag .. ": (setup) the result card shows")
			T.check(peeked == nil and not (top and shown(top)), tag .. ": the boss card stays hidden behind the result card (every frame)", peeked or (top and show(rect(top))) or "")
		end)
		-- (review C) the battle HUD built anew (its gui gone: Hud.Ensure builds it again; BattleController.Stop): the share row
		-- is built on the new boss card (Share.row cached the old card's, so the new card had none)
		at(1280, 720, false, "I3 share row on a rebuilt HUD", function(tag)
			local first = battle("Raid")
			if first then
				first.Send("Share", { Share = 0.18 })
				first.Run(0.4)
				first.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
				KC.advance(4)
			end
			local old = pg():FindFirstChild("NimbusBattle")
			if old then
				old:Destroy()
			end
			local b = battle("Raid")
			if not T.check(b ~= nil, tag .. ": (setup) a raid on the rebuilt HUD") then
				return
			end
			b.Send("Share", { Share = 0.18 })
			b.Run(0.4)
			local top, row = shareParts()
			T.check(top ~= nil and shown(top) and row ~= nil and shown(row), tag .. ": the share row shows on the new boss card",
				top and (row and show(rect(row)) or "no ShareRow under the new card") or "no card")
			b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		end)
		-- (stage C) a full raid on a portrait phone falls back to the old card in the right column (a base red: "the top card
		-- spans the top of the screen"); at 320 x 568 it ran under HALO. That card takes no share row either: the share joins
		-- the players pill, or leaves where the card's own measure shows both forms a row taller
		for _, s in ipairs({ { 360, 640 }, { 320, 568 } }) do
			at(s[1], s[2], true, "I3 share, portrait full raid", function(tag)
				local b = battle("Raid", { Full = true, Seconds = 4 })
				if not T.check(b ~= nil, tag .. ": (setup) a full raid") then
					return
				end
				b.Run(2)
				local top = part("TopCard")
				local h0 = top and top.AbsoluteSize.Y or 0
				b.Send("Share", { Share = 0.18 })
				b.Run(0.4)
				local _, row, pill, players = shareParts()
				top = part("TopCard")
				-- (the smoke's full raid at 360 x 640 keeps the strip: its pills still take one row there, so the strip has the
				-- room and the row is drawn in it, as the plan's portrait row; the render's full raid falls back. The check
				-- holds where the card is the fallback: it starts below the fighter card's top, in the right column)
				local fighter = part("Fighter")
				local tr, fr = top and rect(top), fighter and rect(fighter)
				if tr and fr and tr.Y < fr.Y then
					T.check(true, tag .. ": (setup) the strip held at this size; the row in it is the plan's portrait row")
					b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
					return
				end
				T.check(row == nil or not shown(row), tag .. ": no share row in the fallback card")
				local inPlayers = players and shown(players) and plain(players.Text) or nil
				local inPill = pill and shown(pill) and plain(pill.Text) or nil
				local form = top and top:GetAttribute("ShareForm")
				local base, pRows, jRows = top and top:GetAttribute("ShareBaseRows"), top and top:GetAttribute("SharePillRows"), top and top:GetAttribute("ShareJoinRows")
				local triedS = tostring(top and top:GetAttribute("ShareTried") or "")
				-- (Fable gate round 1) left out where every form broke a rule: a row taller, or (320x568) its row under a key
				local everyBroke = triedS:find("join:", 1, true) ~= nil and not triedS:find(":ok", 1, true)
				local leftOut = form == "none" and type(base) == "number" and type(pRows) == "number" and type(jRows) == "number"
					and ((pRows > base + 0.5 and jRows > base + 0.5) or everyBroke)
				-- (review C: Share.FitPill tries each pill form in its own place and in the tier pill's, where it adds no row: the
				-- card's height is checked below)
				local PILLS = { ["18% · Gold at 25%"] = true, ["18% · Gold 25%"] = true, ["18%·Gold 25%"] = true, ["18%"] = true }
				local asPill = inPill ~= nil and PILLS[inPill] == true and form == "pill"
				T.check((inPlayers ~= nil and inPlayers:find(" · 18%", 1, true) ~= nil) or leftOut or asPill,
					tag .. ": the share as a pill that adds no row (its place or the tier pill's), joined to the players pill, or left out",
					tostring(inPill) .. " / " .. tostring(inPlayers) .. fmt(" (form %s: pills %s, with the pill %s, joined %s; tried %s)", tostring(form), tostring(base), tostring(pRows),
						tostring(jRows), tostring(top and top:GetAttribute("ShareTried"))))
				T.check(top ~= nil and top.AbsoluteSize.Y <= h0 + 0.5, tag .. ": the card no taller with the share", fmt("%.1f -> %.1f px", h0, top and top.AbsoluteSize.Y or 0))
				-- (Fable gate round 1: at 320x568 the share pill "18%·Gold 25%" in the tier's place, the fallback card's last row,
				-- lay 8.8 of its 17.6 px under HALO, the live number unreadable) the share, where it shows, keeps 4 px of ink off
				-- every key (MOVE, DASH, RUN); else it is joined to the players pill or left out
				local shownAs = (pill and shown(pill) and form == "pill") and pill or ((inPlayers ~= nil and inPlayers:find(" · 18%", 1, true) ~= nil) and players or nil)
				if shownAs then
					local si = inkOf(shownAs)
					local bad = {}
					local bg = battleGui()
					local cmd = bg and bg:FindFirstChild("Commands", true)
					local mobile = pg():FindFirstChild("MobileControls")
					for _, k in ipairs({ cmd and cmd:FindFirstChild("ElementButton"), cmd and cmd:FindFirstChild("DashButton"), mobile and mobile:FindFirstChild("DashButton", true), mobile and mobile:FindFirstChild("RunButton", true) }) do
						if k and shown(k) and k.AbsoluteSize.X > 4 and apart(si, inkOf(k)) < 4 - 0.05 then
							bad[#bad + 1] = k.Name .. " " .. show(inkOf(k))
						end
					end
					T.check(#bad == 0, tag .. ": the share's " .. shownAs.Name .. " ('" .. plain(shownAs.Text) .. "') keeps 4 px of ink off every key", show(si) .. " on " .. table.concat(bad, ", ") .. " (tried " .. triedS .. ")")
				end
				b.End({ Mode = "Raid", Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
			end)
		end
		KC.flushErrors("hc_i3_share_row")
	end)

	-- (lane hc-small C5a, PLAN_hc-small 6.4) the I16 helpers, moved here with their bodies unchanged from
	-- hc_i16_watching_strip (which calls this once) so hc_i16_watch_wide shares them: the guide read (Steps .. takersAt), then the
	-- frame-by-frame toast reads (FRAME .. judgeTrack). Returns them in one table
	local function i16Kit()
		local Cfg = shared("Config")
		local Steps = shared("TutorialSteps")
		local TC = client("Controllers/TutorialController")
		local tut = (Cfg and Cfg.Tutorial) or {}
		local function tutorialAt(index)
			local step = Steps.Steps[index]
			local text = tostring(step.Text or ""):gsub("{GiftTokens}", tostring(tut.GiftTokens or 0))
			text = text:gsub("{FinishTokens}", tostring((tut.FinishReward or {}).Tokens or 0)):gsub("{RaidMinutes}", "20")
			return { Step = index, Total = #Steps.Steps, Id = step.Id, Title = step.Title, Text = text, Target = step.Target, Chapter = step.Chapter or 1,
				CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, Gift = step.Gift == true, Done = false, Completed = false, Skipped = false, Reward = 0 }
		end
		local function tutorialOffState()
			return { Done = true, Step = #Steps.Steps, Total = #Steps.Steps }
		end
		-- (the full list's client world: an earlier scenario, client_p3fixcli_tutorial, opens the guide's card and leaves it
		-- open, and an opened card stays open across steps) the state under test is the folded strip, a phone's default:
		-- where the card is open, its portrait (Toggle) folds it, as the player's tap does; opened again after. -> folded?
		local function foldCard()
			local tg = pg():FindFirstChild("NimbusTutorial")
			local main = tg and tg:FindFirstChild("Main", true)
			local st = tg and tg:FindFirstChild("QuestStrip", true)
			if main and shown(main) and main.AbsoluteSize.X > 0 and not (st and shown(st)) then
				local t = tg:FindFirstChild("Toggle", true)
				if t then
					Mock.Click(t)
					T.info("I16 quest strip: (setup) the guide's card was open (an earlier scenario's): folded by its portrait")
					return true
				end
			end
			return false
		end
		-- what a part draws (TutorialController's Cover.drawn) and its box grown by its wood edge (a Border UIStroke)
		local function draws(o)
			if o.BackgroundTransparency < 0.99 or o:FindFirstChildOfClass("UIStroke") then
				return true
			end
			if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.99 then
				return true
			end
			return (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 0.99
		end
		local function edgeBox(o)
			local r = rect(o)
			local st = o:FindFirstChildOfClass("UIStroke")
			if st and st.Enabled ~= false and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				local e = st.Thickness * scaleOf(o)
				r = { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e }
			end
			return r
		end
		-- the guide as it stands: Kind "strip" (the quest strip), "tile" (Nimbus' portrait alone), "card" (open) or "hidden";
		-- Ink: its Slide's drawn parts (screen px)
		local function guideNow()
			local tg = pg():FindFirstChild("NimbusTutorial")
			local root = tg and tg:FindFirstChild("TutorialPanel")
			local slide = root and root:FindFirstChild("Slide")
			local out = { Kind = "hidden", Gui = tg }
			if not (slide and shown(slide)) then
				return out
			end
			local main, strip, portrait = slide:FindFirstChild("Main", true), slide:FindFirstChild("QuestStrip", true), slide:FindFirstChild("Portrait", true)
			out.Toggle, out.Strip = slide:FindFirstChild("Toggle", true), strip
			if main and shown(main) then
				out.Kind = "card"
			elseif strip and shown(strip) then
				out.Kind = "strip"
			elseif portrait and shown(portrait) then
				out.Kind = "tile"
			end
			local box = nil
			local function walk(o)
				for _, c in ipairs(o:GetChildren()) do
					if c:IsA("GuiObject") and c.Visible then
						if c.AbsoluteSize.X > 1 and c.AbsoluteSize.Y > 1 and draws(c) then
							local r = edgeBox(c)
							box = box and { X = math.min(box.X, r.X), Y = math.min(box.Y, r.Y), R = math.max(box.R, r.R), B = math.max(box.B, r.B) } or r
						end
						walk(c)
					end
				end
			end
			walk(slide)
			out.Ink = box
			return out
		end
		local function sameBox(a, b)
			return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= 0.5 and math.abs(a.Y - b.Y) <= 0.5 and math.abs(a.R - b.R) <= 0.5 and math.abs(a.B - b.B) <= 0.5
		end
		-- the top-right pieces round the tile's spot: the wallet's strips (the coin pill first) and the Gift tile, their ink
		local function topRightPieces()
			local out = {}
			local hud = pg():FindFirstChild("NimbusHud")
			for _, d in ipairs(hud and hud:GetDescendants() or {}) do
				if d:IsA("GuiObject") and d.Name:match("^Currency_") and shown(d) and d.AbsoluteSize.X > 4 then
					out[#out + 1] = { Name = d.Name, Box = inkOf(d) }
				end
			end
			local daily = pg():FindFirstChild("NimbusDaily")
			local gift = daily and daily:FindFirstChild("GiftsButton", true)
			if gift and shown(gift) and gift.AbsoluteSize.X > 4 then
				out[#out + 1] = { Name = "GiftsButton", Box = inkOf(gift) }
			end
			return out
		end
		-- the shown parts of the tutorial's gui that take a tap at (x, y): a shown button (Interactable; a GuiButton takes the
		-- tap whatever its Active) or a shown Active part (smoke_hc_dock_o2's takersAt)
		local function takersAt(gui, x, y)
			local out = {}
			for _, d in ipairs(gui and gui:GetDescendants() or {}) do
				if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0 and d.AbsoluteSize.Y > 0 then
					local r = rect(d)
					if x >= r.X and x <= r.R and y >= r.Y and y <= r.B then
						local takes
						if d:IsA("GuiButton") then
							takes = d.Interactable ~= false
						else
							takes = d.Active == true
						end
						if takes then
							out[#out + 1] = d.Name
						end
					end
				end
			end
			return out
		end
		local FRAME = 1 / 30
		local function toastBoxes()
			local out = {}
			for _, x in ipairs(toasts()) do
				out[#out + 1] = { Box = edgeBox(x.Card), Text = tostring(x.Text) }
			end
			return out
		end
		local function dockBoxes()
			local NK = client("UI/NeonKit")
			local okD, list = pcall(function()
				return NK.OpenDocks()
			end)
			local out = {}
			for _, d in ipairs((okD and type(list) == "table") and list or {}) do
				out[#out + 1] = { X = d.x0, Y = d.y0, R = d.x1, B = d.y1 }
			end
			return out
		end
		local function closeWindows()
			for _, name in ipairs({ "Controllers/CareController", "Controllers/IndexController", "Controllers/MenuController" }) do
				local m = client(name)
				if m and type(m.Close) == "function" then
					pcall(m.Close, true)
				end
			end
			local MMC = client("Controllers/MainMenuController")
			if MMC and type(MMC.CloseWindows) == "function" then
				pcall(MMC.CloseWindows)
			end
		end
		-- one read: the guide, the card's ink while it shows, the docks, the toasts; Meet: a toast within 4 px of `place`
		-- (the strip's ink before); Bad: a toast within 4 px of the drawn guide, the guide within 8 px of the card's ink or
		-- 4 px of a docked window
		local function read(t, place, log)
			local g = guideNow()
			local top = part("TopCard")
			local s = { T = t, Kind = g.Kind, Ink = g.Ink, Card = (top and shown(top)) and inkOf(top) or nil, Docks = dockBoxes(), Toasts = toastBoxes(), Bad = {}, Meet = false }
			local drawn = g.Ink ~= nil and g.Kind ~= "hidden"
			for _, c in ipairs(s.Toasts) do
				if apart(place, c.Box) < 4 then
					s.Meet = true
				end
				if drawn and apart(g.Ink, c.Box) < 4 then
					s.Bad[#s.Bad + 1] = fmt("'%s' %s on the %s %s", c.Text:sub(1, 20), show(c.Box), g.Kind, show(g.Ink))
				end
			end
			if drawn and s.Card and apart(g.Ink, s.Card) < 8 - 0.05 then
				s.Bad[#s.Bad + 1] = fmt("the %s %s within 8 px of the card %s (%.1f)", g.Kind, show(g.Ink), show(s.Card), apart(g.Ink, s.Card))
			end
			for _, d in ipairs(s.Docks) do
				if drawn and apart(g.Ink, d) < 4 then
					s.Bad[#s.Bad + 1] = fmt("the %s %s on the window %s", g.Kind, show(g.Ink), show(d))
				end
			end
			log[#log + 1] = s
			return s
		end
		local function timeline(tag, log)
			local line, prev = {}, nil
			for _, s in ipairs(log) do
				local texts = {}
				for _, c in ipairs(s.Toasts) do
					texts[#texts + 1] = c.Text:sub(1, 16)
				end
				local k = fmt("%s %s%s%s [%s]", s.Kind, show(s.Ink), s.Card and " +card" or "", #s.Docks > 0 and " +dock" or "", table.concat(texts, " | "))
				if k ~= prev then
					line[#line + 1] = fmt("t %.2f %s", s.T, k)
					prev = k
				end
			end
			T.info(tag .. ": " .. table.concat(line, ", "))
		end
		local function badReads(log)
			local n, out = 0, {}
			for _, s in ipairs(log) do
				if #s.Bad > 0 then
					n = n + 1
					if #out < 3 then
						out[#out + 1] = fmt("t %.2f %s", s.T, table.concat(s.Bad, "; "))
					end
				end
			end
			return n, table.concat(out, " | ")
		end
		local function stopRaid(b)
			b.End({ Mode = "Raid", Outcome = "Win", Won = true, Spectator = true, Reason = "BossDown", Rewards = {} })
		end
		-- the tutorial at step 18, folded -> its strip's ink (nil when the strip does not show), the folded flag, the state
		local function stripUp()
			local saved = (TC and type(TC.GetState) == "function") and TC.GetState() or nil
			KC.toClient("TutorialState", tutorialAt(18))
			KC.advance(5)
			local folded = foldCard()
			if folded then
				KC.advance(1)
			end
			local g0 = guideNow()
			return g0.Kind == "strip" and g0.Ink or nil, folded, saved, g0.Kind
		end
		local function putBack(folded, saved)
			if folded then
				local tutGui = pg():FindFirstChild("NimbusTutorial")
				local t = tutGui and tutGui:FindFirstChild("Toggle", true)
				if t then
					Mock.Click(t)
					KC.advance(0.6)
				end
			end
			KC.toClient("TutorialState", saved or tutorialOffState())
			KC.advance(1.2)
		end
		-- (pitch4 hc-fold, the Opus stand-in gate's fix round 1, owner decision 19) the watch read on EVERY frame of 1/30 s,
		-- the sim stepped with it: `each(i)` after each frame
		local function frames(b, seconds, each)
			for i = 1, math.floor(seconds / FRAME + 0.5) do
				if b and not b.Sim:IsFinished() then
					local evs = b.Sim:Step(FRAME)
					if #evs > 0 then
						b.Send("Events", evs)
					end
					local snap = b.Sim:Snapshot()
					snap.BattleId = b.Id
					b.Send("Snapshot", snap)
				end
				KC.advance(FRAME)
				if each then
					each(i)
				end
			end
		end
		-- a watch's End sent with no clock move (b.End moves it 0.1 s unread)
		local function endWatch(b, raid)
			b.Send("End", { Mode = raid and "Raid" or "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = raid and "BossDown" or "Wipe", Rewards = {}, BattleId = b.Id })
		end
		-- read(), and the drawn guide MIN 4 px off the shown vitals and touch keys (a slide across them shows here)
		local function readAll(t, place, log)
			local s = read(t, place, log)
			if s.Ink and s.Kind ~= "hidden" then
				local hud = pg():FindFirstChild("NimbusHud")
				local v = hud and hud:FindFirstChild("Vitals", true)
				if v and shown(v) and v.AbsoluteSize.X > 4 and apart(s.Ink, inkOf(v)) < 4 - 0.05 then
					s.Bad[#s.Bad + 1] = fmt("the %s %s on the vitals %s (%.1f)", s.Kind, show(s.Ink), show(inkOf(v)), apart(s.Ink, inkOf(v)))
				end
				local mobile = pg():FindFirstChild("MobileControls")
				for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
					if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 and apart(s.Ink, inkOf(d)) < 4 - 0.05 then
						s.Bad[#s.Bad + 1] = fmt("the %s %s on the key %s %s (%.1f)", s.Kind, show(s.Ink), d.Name, show(inkOf(d)), apart(s.Ink, inkOf(d)))
					end
				end
			end
			return s
		end
		-- where each shown toast card comes to rest (its slot; a card sliding in or out is offset from it), with its edge
		local function restBoxes()
			local out = {}
			for _, x in ipairs(toasts()) do
				local slot = x.Card.Parent
				local dx = (slot and slot:IsA("GuiObject")) and (x.Card.AbsolutePosition.X - slot.AbsolutePosition.X) or 0
				local r = edgeBox(x.Card)
				-- (lane hc-toast33, owner decision 39 part 2) a tier line's pop scales its card for 0.27 s round its centre: no move
				local fx = x.Card:FindFirstChild("FxScale")
				out[#out + 1] = { X = r.X - dx, Y = r.Y, R = r.R - dx, B = r.B, Pop = fx ~= nil and math.abs(fx.Scale - 1) > 1e-3 }
			end
			return out
		end
		-- (pitch4 hc-fold, fix round 2 of the Opus stand-in gate, owner decision 19) a toast sequence read on every frame:
		-- the frames the guide is out of sight, the frames a card's slot rests within 4 px of the tile, each toast's resting
		-- column while it shows (its slot's left and right edge, frame to frame), and the runs of the newest toast (sent last)
		local function newTrack()
			return { Hidden = 0, RestOver = 0, MoveN = 0, Moves = {}, Prev = {}, Runs = 0, WasNewest = false, Kinds = {} }
		end
		-- s: read()'s frame (its Toasts in toasts() order, as restBoxes()); tile: the tile's ink (nil: no tile, the tutorial
		-- off); newest: the text sent last (nil before it is sent)
		local function trackFrame(tr, s, tile, newest)
			local hidden = s.Kind == "hidden"
			tr.Hidden = tr.Hidden + ((tile and hidden) and 1 or 0)
			tr.Kinds[#tr.Kinds + 1] = { T = s.T, Hidden = hidden }
			local now, over, arrived = {}, false, false
			for _, c in ipairs(s.Toasts) do
				arrived = arrived or tr.Prev[c.Text:sub(1, 20)] == nil
			end
			for i, r in ipairs(restBoxes()) do
				over = over or (tile ~= nil and apart(tile, r) < 4)
				local c = s.Toasts[i]
				if c then
					local key = c.Text:sub(1, 20)
					now[key] = r
					local p = tr.Prev[key]
					-- (a frame a toast arrives, new or back from waiting, places the column for it: the ones showing go with it)
					if p and not arrived and not r.Pop and not p.Pop and (math.abs(p.X - r.X) > 0.5 or math.abs(p.R - r.R) > 0.5) then
						tr.MoveN = tr.MoveN + 1
						if #tr.Moves < 3 then
							tr.Moves[#tr.Moves + 1] = fmt("t %.2f '%s' %.1f..%.1f -> %.1f..%.1f", s.T, key, p.X, p.R, r.X, r.R)
						end
					end
				end
			end
			tr.Prev = now
			tr.RestOver = tr.RestOver + (over and 1 or 0)
			if newest then
				local on = now[newest:sub(1, 20)] ~= nil
				if on and not tr.WasNewest then
					tr.Runs = tr.Runs + 1
				end
				tr.WasNewest = on
			end
		end
		-- the round's lines on a track. mustFit: every toast of this case rests clear of the tile (the no-grace line may not
		-- pass on a case where none fits); noTile: the tutorial off (the order lines only)
		local function judgeTrack(tag, tr, mustFit, noTile)
			T.check(tr.MoveN == 0, tag .. ": (fix round 2) a toast's resting place (its slot's left and right edge) does not change while it shows (but on a frame a toast arrives)",
				fmt("%d frame(s): %s", tr.MoveN, table.concat(tr.Moves, " | ")))
			T.check(tr.Runs == 1, tag .. ": (fix round 2) the newest toast (sent last) is never replaced by an older one: it shows in one unbroken run", fmt("%d run(s)", tr.Runs))
			if noTile then
				return
			end
			local flashes, run, sawHidden = {}, 0, false
			for _, k in ipairs(tr.Kinds) do
				if k.Hidden then
					if sawHidden and run > 0 and run < 3 and #flashes < 3 then
						flashes[#flashes + 1] = fmt("t %.2f (%d frame(s))", k.T - run * FRAME, run)
					end
					sawHidden, run = true, 0
				else
					run = run + 1
				end
			end
			T.check(#flashes == 0, tag .. ": (fix round 2) between two hides the tile never shows for fewer than 3 frames (no flash between two toasts)", table.concat(flashes, ", "))
			if mustFit then
				T.check(tr.RestOver == 0, tag .. ": (fix round 2, setup) every toast of this case rests clear of the tile (4 px)", fmt("%d frame(s) with a card's slot within 4 px of it", tr.RestOver))
			end
			if tr.RestOver == 0 then
				T.check(tr.Hidden == 0, tag .. ": (fix round 2, owner decisions 22 / 35) with only toasts that rest clear of the tile, the tile is out of sight on no frame (no grace)",
					fmt("hidden in %d frame(s)", tr.Hidden))
			else
				T.info(fmt("%s: (fix round 2) a toast rests over the tile here in %d frame(s): the tile steps aside for it (owner decision 31), hidden in %d frame(s)", tag, tr.RestOver, tr.Hidden))
			end
		end
		return {
			Steps = Steps,
			TC = TC,
			tut = tut,
			tutorialAt = tutorialAt,
			tutorialOffState = tutorialOffState,
			foldCard = foldCard,
			draws = draws,
			edgeBox = edgeBox,
			guideNow = guideNow,
			sameBox = sameBox,
			topRightPieces = topRightPieces,
			takersAt = takersAt,
			FRAME = FRAME,
			toastBoxes = toastBoxes,
			dockBoxes = dockBoxes,
			closeWindows = closeWindows,
			read = read,
			timeline = timeline,
			badReads = badReads,
			stopRaid = stopRaid,
			stripUp = stripUp,
			putBack = putBack,
			frames = frames,
			endWatch = endWatch,
			readAll = readAll,
			restBoxes = restBoxes,
			newTrack = newTrack,
			trackFrame = trackFrame,
			judgeTrack = judgeTrack,
		}
	end

	----------------------------------------------------------------------------------------------------------------
	-- I16 hc_i16_watching_strip
	----------------------------------------------------------------------------------------------------------------
	S.hc_i16_watching_strip = guarded("hc_i16_watching_strip", function()
		for _, s in ipairs({ { 640, 360, true }, { 844, 390, true }, { 1280, 720, false }, { 1920, 1080, false } }) do
			for _, long in ipairs({ false, true }) do
				at(s[1], s[2], s[3], long and "I16 watching, 20-letter names" or "I16 watching", function(tag)
					local names = long and { ["77"] = "BuddyTheBraveClimber", ["78"] = "RivalOfTheCloudRings" } or nil
					local b = battle("Spectate", { Names = names, Seconds = 1.5 })
					if not T.check(b ~= nil, tag .. ": (setup) a duel from the stands") then
						return
					end
					local top = part("TopCard")
					if not T.check(top ~= nil and shown(top), tag .. ": (setup) the spectator's card shows") then
						return
					end
					local tagL = top:FindFirstChild("WatchTag", true)
					if T.check(tagL ~= nil and shown(tagL) and plain(tagL.Text) == "WATCHING", tag .. ": the WATCHING tag shows", tagL and plain(tagL.Text) or "none") then
						local ok, how = whole(tagL)
						T.check(ok, tag .. ": the tag whole", how)
					end
					local mode = top:FindFirstChild("Mode", true)
					T.check(mode ~= nil and not plain(mode.Text):find("WATCHING", 1, true), tag .. ": the names line no longer carries the word (the tag does)", mode and plain(mode.Text) or "none")
					local cells = {}
					for _, name in ipairs({ "CellA", "CellB" }) do
						local c = top:FindFirstChild(name, true)
						if c and shown(c) then
							cells[#cells + 1] = c
						end
					end
					if T.check(#cells == 2, tag .. ": two fighter cells", tostring(#cells)) then
						local tr = rect(top)
						for _, c in ipairs(cells) do
							local cr = rect(c)
							T.check(cr.X >= tr.X - 0.5 and cr.R <= tr.R + 0.5 and cr.B <= tr.B + 0.5, tag .. ": " .. c.Name .. " inside the card", show(cr) .. " in " .. show(tr))
							local nm = c:FindFirstChild("PetName")
							if nm then
								local ok, how = whole(nm)
								T.check(ok, tag .. ": " .. c.Name .. "'s pet name whole", how)
							end
						end
						T.check(not overlap(rect(cells[1]), rect(cells[2])), tag .. ": the two cells apart")
						-- the health blocks follow the snapshots: each cell lights its fighter's HP (a block while any is left)
						local function check(when)
							for i, owner in ipairs({ 77, 78 }) do
								local team = b.Sim.teamByOwner and b.Sim.teamByOwner[owner]
								local u = team and team.fighter
								local hp = cells[i]:FindFirstChild("Hp")
								local count = hp and hp:GetAttribute("Count") or 0
								local lit = hp and hp:GetAttribute("Filled") or -1
								local want = (u and u.maxHp and u.maxHp > 0) and ((u.hp <= 0) and 0 or math.max(1, math.ceil(math.min(1, u.hp / u.maxHp) * count - 1e-6))) or -2
								T.check(hp ~= nil and count > 0 and math.abs(lit - want) <= 1, tag .. ": " .. cells[i].Name .. "'s health blocks follow the snapshots (" .. when .. ")",
									fmt("lit %s of %s, the sim's %s", tostring(lit), tostring(count), tostring(want)))
							end
						end
						check("first")
						b.Run(4)
						check("second")
					end
					-- clear of the menu tiles, the top bar's pill and the vitals
					local tr = rect(top)
					local bad = {}
					local menu = pg():FindFirstChild("NimbusMenu")
					local column = menu and menu:FindFirstChild("MenuColumn", true)
					for _, d in ipairs(column and column:GetDescendants() or {}) do
						if d:IsA("GuiObject") and d.Name:sub(1, 6) == "Entry_" and shown(d) and overlap(tr, rect(d)) then
							bad[#bad + 1] = d.Name
						end
					end
					local hud = pg():FindFirstChild("NimbusHud")
					for _, name in ipairs({ "Vitals", "HudPill", "Pill" }) do
						local o = hud and hud:FindFirstChild(name, true)
						if o and o:IsA("GuiObject") and shown(o) and o.AbsoluteSize.X > 4 and overlap(tr, rect(o)) then
							bad[#bad + 1] = name .. " " .. show(rect(o))
						end
					end
					T.check(#bad == 0, tag .. ": the card clear of the menu tiles, the pill and the vitals", show(tr) .. " on " .. table.concat(bad, ", "))
					b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
				end)
			end
		end
		-- (review C) the names line's shortened names are cut at a character, never inside one (a display name's accent: "a"
		-- then 14 two-byte letters, cut at 10 / 6 bytes split the fifth / third one)
		at(640, 360, true, "I16 watching, accented names", function(tag)
			local acc = "a" .. string.rep("\195\133", 14)
			local b = battle("Spectate", { Names = { ["77"] = acc, ["78"] = "b" .. string.rep("\195\152", 14) }, Seconds = 1.5 })
			local top = part("TopCard")
			if not T.check(b ~= nil and top ~= nil and shown(top), tag .. ": (setup) a duel from the stands") then
				return
			end
			local mode = top:FindFirstChild("Mode", true)
			local text = mode and mode.Text or ""
			-- (the mock's utf8.len counts bytes: the bytes walked here) every lead byte with its continuation bytes
			local function valid(s)
				local i = 1
				while i <= #s do
					local c = s:byte(i)
					local len = (c < 128 and 1) or (c >= 194 and c <= 223 and 2) or (c >= 224 and c <= 239 and 3) or (c >= 240 and c <= 244 and 4) or nil
					if not len or i + len - 1 > #s then
						return false
					end
					for j = i + 1, i + len - 1 do
						local d = s:byte(j)
						if d < 128 or d > 191 then
							return false
						end
					end
					i = i + len
				end
				return true
			end
			T.check(mode ~= nil and valid(text) and text:find(" vs ", 1, true) ~= nil, tag .. ": the names line is whole UTF-8 (no letter split)", fmt("%q", text))
			b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
		end)
		-- (review C) the battle HUD built anew (Hud.Ensure, BattleController.Stop): a spectator's two cells are built on the new
		-- top card (Hud.watchCells cached the old card's)
		at(1280, 720, false, "I16 watching cells on a rebuilt HUD", function(tag)
			local first = battle("Spectate", { Seconds = 1.5 })
			if first then
				first.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
				KC.advance(4)
			end
			local old = pg():FindFirstChild("NimbusBattle")
			if old then
				old:Destroy()
			end
			local b = battle("Spectate", { Seconds = 1.5 })
			local top = part("TopCard")
			if not T.check(b ~= nil and top ~= nil and shown(top), tag .. ": (setup) a duel from the stands on the rebuilt HUD") then
				return
			end
			local a, c = top:FindFirstChild("CellA", true), top:FindFirstChild("CellB", true)
			T.check(a ~= nil and shown(a) and c ~= nil and shown(c), tag .. ": both fighters' cells show on the new card", tostring(a) .. " / " .. tostring(c))
			b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
		end)
		-- (review C) a real player's wallet (Cash, Gems and Tokens): on a short landscape phone the Gifts button stands left of
		-- the three strips, in the band the spectator's card reaches into. The card stays clear of it and of the strips, its
		-- clock and timer whole
		local Cfg = shared("Config")
		local CASH, GEMS = (Cfg and Cfg.Attr.Cash) or "Cash", (Cfg and Cfg.Attr.Gems) or "Gems"
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			lp:SetAttribute(CASH, 48200)
			lp:SetAttribute(GEMS, 320)
			at(s[1], s[2], true, "I16 watching beside a full wallet", function(tag)
				local b = battle("Spectate", { Seconds = 1.5 })
				local top = part("TopCard")
				if not T.check(b ~= nil and top ~= nil and shown(top), tag .. ": (setup) the spectator's card shows") then
					return
				end
				KC.advance(1)
				local daily = pg():FindFirstChild("NimbusDaily")
				local gift = daily and daily:FindFirstChild("GiftsButton", true)
				T.check(gift ~= nil and shown(gift) and gift.AbsoluteSize.X > 4, tag .. ": (setup) the Gifts button shows")
				local hud = pg():FindFirstChild("NimbusHud")
				local tr = rect(top)
				local bad = {}
				if gift and shown(gift) and overlap(tr, rect(gift)) then
					bad[#bad + 1] = "GiftsButton " .. show(rect(gift))
				end
				for _, d in ipairs(hud and hud:GetDescendants() or {}) do
					if d:IsA("GuiObject") and d.Name:match("^Currency_") and shown(d) and d.AbsoluteSize.X > 4 and overlap(tr, rect(d)) then
						bad[#bad + 1] = d.Name .. " " .. show(rect(d))
					end
				end
				T.check(#bad == 0, tag .. ": the card clear of the Gifts button and the currency strips", show(tr) .. " on " .. table.concat(bad, ", "))
				b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
			end)
			lp:SetAttribute(CASH, nil)
			lp:SetAttribute(GEMS, nil)
		end

		-- (Fable gate round 1, the approved I16_B draws the clock at 640x360) the duel's card wears the clock before the time at
		-- 640x360 too, the names line whole beside it, 4 px of ink between the names, the clock and the time. (A guard: the
		-- smoke's card here has more room than the render's, whose menu column and Gift button narrow it, so it wore the clock
		-- before the fix too; battle_hud_no_overlap's clock check on battle:spectate at 640x360 is the one the fix turns green)
		at(640, 360, true, "I16 watching, the clock", function(tag)
			local b = battle("Spectate", { Seconds = 1.5 })
			local top = part("TopCard")
			if not T.check(b ~= nil and top ~= nil and shown(top), tag .. ": (setup) a duel from the stands") then
				return
			end
			KC.advance(0.5)
			local clock, mode, timer = top:FindFirstChild("Clock", true), top:FindFirstChild("Mode", true), top:FindFirstChild("Timer", true)
			if T.check(clock ~= nil and shown(clock), tag .. ": the timer wears its clock") and mode and timer then
				local okM, howM = whole(mode)
				T.check(okM and plain(mode.Text) == "Buddy vs Rival", tag .. ": the names line whole beside it ('Buddy vs Rival')", howM)
				local mr, kr, tr = rect(mode), inkOf(clock), rect(timer)
				local namesR = mr.X + realW(mode)
				local timeX = tr.R - realW(timer) -- (the time right-aligned in its box)
				T.check(kr.X - namesR >= 4 - 0.05 and timeX - kr.R >= 4 - 0.05, tag .. ": 4 px of ink between the names, the clock and the time",
					fmt("names end %.1f, clock %s, time starts %.1f", namesR, show(kr), timeX))
			end
			b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
		end)

		-- (Fable gate round 1, the Fable review's I16 note 3: at 844x390 "Bamboo Panda" read "Panda" while the card, capped at
		-- K.TOP_W_SPECTATE, had free room beside it) the card takes the room its cells need for each fighter's whole name.
		-- (The smoke's real widths are a few px narrower than the renderer's, so "Bamboo Panda" fits the old card here: the
		-- catalog's 15-letter "Phantom Kitsune" stands in for it; the render shows "Bamboo Panda" whole, the lane report)
		at(844, 390, true, "I16 watching, whole names", function(tag)
			local b = battle("Spectate", { Seconds = 1.5, PetNames = { [78] = "Phantom Kitsune" } })
			local top = part("TopCard")
			if not T.check(b ~= nil and top ~= nil and shown(top), tag .. ": (setup) a duel from the stands") then
				return
			end
			for i, owner in ipairs({ 77, 78 }) do
				local team = b.Sim.teamByOwner and b.Sim.teamByOwner[owner]
				local want = team and team.fighter and team.fighter.name
				local cell = top:FindFirstChild(i == 1 and "CellA" or "CellB", true)
				local nm = cell and cell:FindFirstChild("PetName")
				T.check(nm ~= nil and want ~= nil and plain(nm.Text) == want, tag .. ": " .. (i == 1 and "CellA" or "CellB") .. " reads its fighter's whole name",
					fmt("'%s', the fighter '%s'", nm and plain(nm.Text) or "none", tostring(want)))
				if nm then
					local ok, how = whole(nm)
					T.check(ok, tag .. ": " .. (i == 1 and "CellA" or "CellB") .. "'s name stands whole in its box", how)
				end
			end
			b.End({ Mode = "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = "Wipe", Rewards = {} })
		end)

		-- (Fable gate round 1) a new player still in the tutorial watching from the stands: chapter 3 sends them to the Battle
		-- Arena and the raid floor, where spectating starts by itself, and the tutorial folds its quest strip away only for a
		-- fighter (TutorialController's battleTeamRect). At step 18 the card covered 99 % of the strip at 640x360 (98 % at
		-- 667x375, 65 % at 844x390) and its "+" block.
		-- (pitch4 raidfold, owner decisions 24 and 38: pick A) one rule at every phone size, the O2 rule beside a docked window:
		-- the card keeps its top-band place (its box as with no tutorial; at 844x390 it no longer goes under the strip, which
		-- with it covered y 78-264 of 390) and the folded strip yields to it, Nimbus' lone tile beside it. Nothing of the guide
		-- under the card (its ink 8 px or more off the card's), the tile's ink 8 px or more off the top-right pieces (the coin
		-- pill, the wallet's strips, the Gift tile), as high as that lets it stand: level with the card's top, else 8 px under
		-- the piece over it (the coin pill at 640x360 / 667x375; Gemini's "8 px aligned with the coin pill", kept). A tap on the
		-- tile does nothing during the watch (as T1 beside a window; decision 38). The watch over, the strip is back whole (its
		-- place and size before the watch) within 1.5 s. A watched raid and a watched duel at 640x360, 667x375 and 844x390; the
		-- strip up before the watch (the real order) and arriving during it. (Round 1's pins - the card under the strip at
		-- 844x390, its ink 4 px off the strip's - are replaced by these lines, red first on held-calls 59e0ab36:
		-- evidence\hc-fold\t3_red_*.log)
		local I16 = i16Kit() -- (hc-small C5a) the helpers that stood here: i16Kit, bodies unchanged
		local Steps, TC, tut, tutorialAt, tutorialOffState, foldCard, draws, edgeBox, guideNow, sameBox, topRightPieces, takersAt =
			I16.Steps, I16.TC, I16.tut, I16.tutorialAt, I16.tutorialOffState, I16.foldCard, I16.draws, I16.edgeBox, I16.guideNow, I16.sameBox, I16.topRightPieces, I16.takersAt
		local baseCard, stripBefore = {}, {}
		local WATCH_CASES = { { 640, 360, true }, { 667, 375, true }, { 844, 390, true }, { 640, 360, false }, { 667, 375, false }, { 844, 390, false } }
		for _, s in ipairs(WATCH_CASES) do
			local size = fmt("%dx%d", s[1], s[2])
			local key = size .. (s[3] and " raid" or " duel")
			local function watch()
				return s[3] and battle("Raid", { Watch = true, Seconds = 2 }) or battle("Spectate", { Seconds = 1.5 })
			end
			local function stop(b)
				b.End({ Mode = s[3] and "Raid" or "Duel", Outcome = "Win", Won = true, Spectator = true, Reason = s[3] and "BossDown" or "Wipe", Rewards = {} })
			end
			for _, late in ipairs({ false, true }) do
				at(s[1], s[2], true, "I16 watching with the tutorial's quest strip" .. (s[3] and ", a raid" or ", a duel") .. (late and ", the strip arriving" or ""), function(tag)
					if not T.check(Steps ~= nil and Steps.Steps ~= nil and Steps.Steps[18] ~= nil, tag .. ": (setup) the tutorial has a step 18") then
						return
					end
					local saved = (TC and type(TC.GetState) == "function") and TC.GetState() or nil
					if not late then
						-- the card's place with no tutorial (the base record its place is kept to)
						KC.toClient("TutorialState", tutorialOffState())
						KC.advance(1.2)
						local b0 = watch()
						if b0 then
							b0.Run(1)
							local top0 = part("TopCard")
							baseCard[key] = (top0 and shown(top0)) and rect(top0) or nil
							stop(b0)
							KC.advance(1.2)
						end
						T.info(fmt("%s: (record) the watch card with no tutorial %s", tag, show(baseCard[key])))
					end
					local folded = false
					if not late then
						KC.toClient("TutorialState", tutorialAt(18))
						KC.advance(5)
						if foldCard() then
							folded = true
							KC.advance(1)
						end
						local g0 = guideNow()
						if g0.Kind == "strip" then
							stripBefore[size] = g0.Ink
						end
						T.info(fmt("%s: (record) the folded guide before the watch: %s %s", tag, g0.Kind, show(g0.Ink)))
					end
					local b = watch()
					if late then
						KC.toClient("TutorialState", tutorialAt(18))
					end
					if b then
						b.Run(late and 5 or 1)
						if late and foldCard() then
							folded = true
							b.Run(1.5)
						end
					end
					local top = part("TopCard")
					local g = guideNow()
					if T.check(b ~= nil and top ~= nil and shown(top) and (g.Kind == "tile" or g.Kind == "strip"), tag .. ": (setup) the spectator's card and the folded guide show",
						fmt("card %s, the guide %s", tostring(top ~= nil and shown(top)), g.Kind)) then
						local ci = inkOf(top)
						T.check(baseCard[key] ~= nil and sameBox(rect(top), baseCard[key]), tag .. ": the card keeps its top-band place (its box as with no tutorial)",
							fmt("%s, with no tutorial %s", show(rect(top)), show(baseCard[key])))
						T.check(g.Kind == "tile", tag .. ": the folded strip yields to the card: Nimbus' lone tile shows (not the strip)", fmt("%s %s", g.Kind, show(g.Ink)))
						T.check(g.Ink ~= nil and apart(g.Ink, ci) >= 8 - 0.05, tag .. ": nothing of the guide under the card: its ink keeps 8 px off the card's",
							fmt("the guide %s %s, the card %s: %.1f px", g.Kind, show(g.Ink), show(ci), g.Ink and apart(g.Ink, ci) or 0))
						if g.Kind == "tile" and g.Ink then
							local gi = g.Ink
							local near, want, over = {}, ci.Y, "the card's top"
							for _, p in ipairs(topRightPieces()) do
								local a = apart(gi, p.Box)
								if a < 8 - 0.05 then
									near[#near + 1] = fmt("%s %s %.1f px", p.Name, show(p.Box), a)
								end
								if p.Box.X < gi.R + 8 and p.Box.R > gi.X - 8 and p.Box.Y < gi.B and p.Box.B + 8 > want then
									want, over = p.Box.B + 8, "8 px under " .. p.Name
								end
							end
							T.check(#near == 0, tag .. ": the tile's ink keeps 8 px off the coin pill, the wallet's strips and the Gift tile", show(gi) .. " | " .. table.concat(near, "; "))
							T.check(math.abs(gi.Y - want) <= 1, tag .. ": the tile stands as high as that lets it: level with the card's top, else 8 px under the piece over it",
								fmt("the tile's top %.1f, want %.1f (%s; the card's top %.1f)", gi.Y, want, over, ci.Y))
						end
						-- (decision 38: a tap on the tile during a watch does nothing, as T1 beside a window) read on Nimbus' portrait in
						-- whatever form the folded guide has (on the base, the strip's portrait: it opens the card over the watch)
						local face = g.Gui and g.Gui:FindFirstChild("Portrait", true)
						if face and shown(face) then
							local fr = rect(face)
							local cx, cy = (fr.X + fr.R) / 2, (fr.Y + fr.B) / 2
							local takers = takersAt(g.Gui, cx, cy)
							T.check(#takers == 0, tag .. ": Nimbus' portrait is no button during the watch: nothing of the guide takes a tap at its centre",
								fmt("the guide %s; at %.0f,%.0f: %s", g.Kind, cx, cy, table.concat(takers, ", ")))
							if g.Toggle then
								Mock.Click(g.Toggle) -- (as a tap that reached it would)
							end
							KC.advance(1)
							local after = guideNow()
							T.check(after.Kind == g.Kind and shown(top), tag .. ": a tap on it opens no card during the watch (the guide as it was, the card shows)",
								fmt("%s -> %s, the card %s", g.Kind, after.Kind, tostring(shown(top))))
							if after.Kind == "card" then
								local fold = g.Gui:FindFirstChild("Fold", true)
								if fold then
									Mock.Click(fold) -- (the base: the opened card folded again, so the rest reads the watch as before)
									KC.advance(1)
								end
							end
						end
						local bad = {}
						local mobile = pg():FindFirstChild("MobileControls")
						for _, name in ipairs({ "DashButton", "RunButton" }) do
							local k = mobile and mobile:FindFirstChild(name, true)
							if k and shown(k) and apart(ci, inkOf(k)) < 4 - 0.05 then
								bad[#bad + 1] = name .. " " .. show(inkOf(k))
							end
						end
						local hud = pg():FindFirstChild("NimbusHud")
						local vitals = hud and hud:FindFirstChild("Vitals", true)
						if vitals and shown(vitals) and vitals.AbsoluteSize.X > 4 and apart(ci, inkOf(vitals)) < 4 - 0.05 then
							bad[#bad + 1] = "Vitals " .. show(inkOf(vitals))
						end
						if ci.B > Mock.Viewport.Y + 0.5 then
							bad[#bad + 1] = "past the screen's foot"
						end
						T.check(#bad == 0, tag .. ": the card's ink keeps 4 px off the touch keys and the vitals, on the screen", show(ci) .. " on " .. table.concat(bad, ", "))
					end
					if b then
						-- the watch over: the strip back whole (its place and size before the watch) within 1.5 s, read every frame
						stop(b)
						local backAt, last = nil, nil
						for f = 1, 42 do
							KC.advance(1 / 30)
							last = guideNow()
							if last.Kind == "strip" and sameBox(last.Ink, stripBefore[size]) then
								backAt = 0.1 + f / 30
								break
							end
						end
						T.check(backAt ~= nil, tag .. ": the watch over, the strip is back whole (its place and size before the watch) within 1.5 s",
							fmt("%s; at the end %s %s, before the watch %s", backAt and fmt("back at %.2f s", backAt) or "not back", last and last.Kind or "-", show(last and last.Ink), show(stripBefore[size])))
						if backAt and last.Strip then
							local title = last.Strip:FindFirstChild("QuestTitle", true)
							if title and shown(title) then
								local ok, how = whole(title)
								T.check(ok, tag .. ": the strip's title reads whole again", how)
							end
						end
						KC.advance(1)
					end
					if folded then
						-- (the card the earlier scenario opened, opened again: the world as it was)
						local tutGui = pg():FindFirstChild("NimbusTutorial")
						local t = tutGui and tutGui:FindFirstChild("Toggle", true)
						if t then
							Mock.Click(t)
							KC.advance(0.6)
						end
					end
					KC.toClient("TutorialState", saved or tutorialOffState())
					KC.advance(1.2)
				end)
			end
		end
		-- (pitch4, lane hc-fold Task 5: the plan's Review Focus 5 and 2; red on the lane after Task 4: evidence\hc-fold\t5_red_*.log)
		-- At 640x360 (where a toast meets the strip's place, decision 33 B), a watched raid with the tutorial's strip folded
		-- (step 18), read every 0.1 s during the watch and every frame of 1/30 s after it:
		--   RF5  a toast folds the strip, the watch starts (the tile beside the card) and ends while the toast still shows:
		--        the strip comes back once, whole (its place and size before), only after both are gone (the watch over and
		--        K.UNFOLD_HOLD, 1.5 s, since a toast card last met its place); no toast within 4 px of the drawn guide and
		--        nothing of it under the card on any read
		--   RF2  a toast, the watch card and a docked window at once (the Food Machine where this world has the pet, else the
		--        Pet Index, opened during the watch; a level-up toast raised): on every read the drawn guide keeps 8 px off the
		--        card and 4 px off the window and has no toast within 4 px of it; all gone (the toast, the window, the watch),
		--        the strip is back whole within 2.5 s and stays
		do
			local FRAME, toastBoxes, dockBoxes, closeWindows, read, timeline, badReads, stopRaid, stripUp, putBack, frames, endWatch, readAll, restBoxes, newTrack, trackFrame, judgeTrack =
				I16.FRAME, I16.toastBoxes, I16.dockBoxes, I16.closeWindows, I16.read, I16.timeline, I16.badReads, I16.stopRaid, I16.stripUp, I16.putBack, I16.frames, I16.endWatch, I16.readAll, I16.restBoxes, I16.newTrack, I16.trackFrame, I16.judgeTrack
			at(640, 360, true, "I16 RF5: a watch that ends while a toast folds the strip", function(tag)
				local place, folded, saved, kind0 = stripUp()
				if T.check(place ~= nil, tag .. ": (setup) the folded strip shows", kind0) then
					local log, t = {}, 0
					KC.toClient("Notify", "+25 cloud tokens", "token", 4)
					for _ = 1, 15 do
						KC.advance(FRAME)
						t = t + FRAME
						read(t, place, log)
					end
					local b = battle("Raid", { Watch = true })
					if T.check(b ~= nil, tag .. ": (setup) the watch starts") then
						for _ = 1, 15 do
							b.Run(0.1)
							t = t + 0.1
							read(t, place, log)
						end
						stopRaid(b)
						t = t + 0.1
						local tEnd = t
						read(t, place, log)
						for _ = 1, math.floor(7 / FRAME) do
							KC.advance(FRAME)
							t = t + FRAME
							read(t, place, log)
						end
						timeline(tag, log)
						local backs, lastMeet, firstTile = {}, nil, nil
						for i, s in ipairs(log) do
							if s.Meet then
								lastMeet = s.T
							end
							firstTile = firstTile or (s.Kind == "tile" and s.T or nil)
							if s.Kind == "strip" and i > 1 and log[i - 1].Kind ~= "strip" then
								backs[#backs + 1] = fmt("%.2f", s.T)
							end
						end
						local want = math.max(tEnd, (lastMeet or -math.huge) + 1.5)
						local back = tonumber(backs[1] or "")
						T.check(firstTile ~= nil and firstTile < 0.5, tag .. ": (setup) the toast folds the strip before the watch starts", fmt("the tile first at t %s", tostring(firstTile)))
						T.check(#backs == 1, tag .. ": (Review Focus 5) the strip comes back once", fmt("%d time(s): t %s", #backs, table.concat(backs, ", ")))
						T.check(back ~= nil and back >= want - FRAME - 1e-6, tag .. ": (Review Focus 5) only after both are gone (the watch over, no toast card on its place for 1.5 s)",
							fmt("back at t %s; the watch over at t %.2f, a toast on its place last at t %s", backs[1] or "never", tEnd, lastMeet and fmt("%.2f", lastMeet) or "-"))
						local last = log[#log]
						T.check(last.Kind == "strip" and sameBox(last.Ink, place), tag .. ": (Review Focus 5) the strip back whole in its place and size",
							fmt("%s %s, before %s", last.Kind, show(last.Ink), show(place)))
						local n, how = badReads(log)
						T.check(n == 0, tag .. ": on every read no toast within 4 px of the drawn guide and nothing of it within 8 px of the card", fmt("%d read(s): %s", n, how))
					end
				end
				putBack(folded, saved)
			end)
			-- (fix round 1 of the Opus stand-in gate, owner decision 19; red on the lane head 877787a7: the gate's RF2 probe
			-- found the tile 8 frames on the vitals at 667x375 after the close, read every 0.1 s here it did not show) RF2 read on
			-- EVERY frame, the window's open and close included, at 640x360, 667x375, 780x360 and 844x390; the drawn guide also
			-- keeps 4 px off the vitals and the touch keys; and the lone tile never stands at a stale spot (it never slides while
			-- a block shows): beside the card alone where the watch put it, beside the window where the docked window put it
			for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 } }) do
				at(sz[1], sz[2], true, "I16 RF2: a toast, the watch card and a docked window at once", function(tag)
					local place, folded, saved, kind0 = stripUp()
					if T.check(place ~= nil, tag .. ": (setup) the folded strip shows", kind0) then
						local b = battle("Raid", { Watch = true })
						if T.check(b ~= nil, tag .. ": (setup) the watch starts") then
							frames(b, 1)
							local watchSpot = guideNow()
							local log, t = {}, 0
							local function each()
								t = t + FRAME
								readAll(t, place, log)
							end
							local which = "the Food Machine"
							local CC = client("Controllers/CareController")
							if CC and type(CC.Open) == "function" then
								pcall(CC.Open, "Feed", { Slot = 4 })
							end
							frames(b, 2, each)
							if #dockBoxes() == 0 then
								which = "the Pet Index"
								KC.toClient("OpenPanel", "Index", nil)
								frames(b, 2.5, each)
							end
							local dockSpot = guideNow()
							local top = part("TopCard")
							if T.check(#dockBoxes() >= 1 and top ~= nil and shown(top), tag .. ": (setup) the watch card and a docked window show (" .. which .. ")",
								fmt("%d dock(s), the card %s", #dockBoxes(), tostring(top ~= nil and shown(top)))) then
								T.info(fmt("%s: the tile beside the card %s %s, beside the window too %s %s", tag, watchSpot.Kind, show(watchSpot.Ink), dockSpot.Kind, show(dockSpot.Ink)))
								KC.toClient("Notify", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "good", 3)
								frames(b, 4, each)
								closeWindows()
								frames(b, 1, each)
								endWatch(b, true)
								local tGone = t
								frames(nil, 4, each)
								timeline(tag, log)
								local n, how = badReads(log)
								T.check(n == 0, tag .. ": (Review Focus 2) on every frame the drawn guide keeps 8 px off the card, 4 px off the window, the vitals and the touch keys, and no toast within 4 px of it",
									fmt("%d frame(s): %s", n, how))
								local stale, nStale = {}, 0
								for _, s in ipairs(log) do
									if s.Kind == "tile" and s.Card then
										local want = (#s.Docks > 0) and dockSpot or watchSpot
										if not (want.Kind == "tile" and sameBox(s.Ink, want.Ink)) then
											nStale = nStale + 1
											if #stale < 3 then
												stale[#stale + 1] = fmt("t %.3f the tile %s with %d dock(s), want %s %s", s.T, show(s.Ink), #s.Docks, want.Kind, show(want.Ink))
											end
										end
									end
								end
								T.check(nStale == 0, tag .. ": (Review Focus 2) the lone tile never stands at a stale spot (no slide while a block shows): beside the card alone where the watch puts it, beside the window where the window puts it",
									fmt("%d frame(s): %s", nStale, table.concat(stale, " | ")))
								local backAt = nil
								for _, s in ipairs(log) do
									if s.T >= tGone - 1e-6 then
										if s.Kind == "strip" and sameBox(s.Ink, place) then
											backAt = backAt or s.T
										else
											backAt = nil
										end
									end
								end
								T.check(backAt ~= nil and backAt - tGone <= 2.5 + 1e-6, tag .. ": (Review Focus 2) all gone (the toast, the window, the watch), the strip is back whole within 2.5 s and stays",
									fmt("back at t %s, all gone at t %.2f; at the end %s %s, before %s", backAt and fmt("%.2f", backAt) or "never (to the end)", tGone, log[#log].Kind, show(log[#log].Ink), show(place)))
							else
								stopRaid(b)
							end
						end
					end
					closeWindows()
					KC.advance(1)
					putBack(folded, saved)
				end)
			end
			-- (fix round 1, review focus 1: "a turn or resize with a panel open: the layout re-decides once and lands on the same
			-- rects as a fresh open"; red on 877787a7, where the tile stood on the new card for 20 frames after the turn to
			-- 844x390 and moved twice) RF1: a watched raid with the strip folded to the tile at 640x360, turned to 844x390, to
			-- 667x375 and back to 640x360, read every frame for 1.5 s after each turn: on every frame the drawn guide keeps 8 px
			-- off the card and 4 px off the vitals and the touch keys; from the first frame after the turn it moves only with the
			-- card (it decides once); it and the card end where a fresh watch at that size puts them; the watch over, the strip
			-- is back whole within 1.5 s
			local fresh = {}
			for _, sz in ipairs({ { 640, 360 }, { 844, 390 }, { 667, 375 } }) do
				at(sz[1], sz[2], true, "I16 RF1 (record) a fresh watch", function(tag)
					local place, folded, saved = stripUp()
					local b = place and battle("Raid", { Watch = true }) or nil
					if b then
						frames(b, 1.5)
						local g = guideNow()
						local top = part("TopCard")
						fresh[sz[1]] = { Kind = g.Kind, Ink = g.Ink, Card = (top and shown(top)) and rect(top) or nil }
						T.info(fmt("%s: (record) the guide %s %s, the card %s", tag, g.Kind, show(g.Ink), show(fresh[sz[1]].Card)))
						stopRaid(b)
					end
					putBack(folded, saved)
				end)
			end
			at(640, 360, true, "I16 RF1: a turn during a watch", function(tag)
				local place, folded, saved, kind0 = stripUp()
				local b = place and battle("Raid", { Watch = true }) or nil
				if T.check(place ~= nil and b ~= nil, tag .. ": (setup) the folded strip shows and the watch starts", kind0) then
					frames(b, 1.5)
					for _, sz in ipairs({ { 844, 390 }, { 667, 375 }, { 640, 360 } }) do
						local stag = fmt("%s, turned to %dx%d", tag, sz[1], sz[2])
						Mock.SetViewport(sz[1], sz[2])
						local log, t, moves, cardMoves, prev, prevCard = {}, 0, 0, 0, nil, nil
						frames(b, 1.5, function()
							t = t + FRAME
							local s = readAll(t, place, log)
							if s.Kind ~= "hidden" and s.Ink then
								if prev and not sameBox(prev, s.Ink) then
									moves = moves + 1
								end
								prev = s.Ink
							end
							if s.Card then
								if prevCard and not sameBox(prevCard, s.Card) then
									cardMoves = cardMoves + 1
								end
								prevCard = s.Card
							end
						end)
						timeline(stag, log)
						local n, how = badReads(log)
						T.check(n == 0, stag .. ": (Review Focus 1) on every frame after the turn the drawn guide keeps 8 px off the card and 4 px off the vitals and the touch keys",
							fmt("%d frame(s): %s", n, how))
						T.check(moves <= cardMoves, stag .. ": (Review Focus 1) the guide decides once: from the first frame after the turn it moves only with the card",
							fmt("the guide moved %d time(s), the card %d", moves, cardMoves))
						local f, last, top = fresh[sz[1]], log[#log], part("TopCard")
						T.check(f ~= nil and last.Kind == f.Kind and sameBox(last.Ink, f.Ink), stag .. ": (Review Focus 1) the guide lands where a fresh watch puts it",
							fmt("%s %s, fresh %s %s", last.Kind, show(last.Ink), f and f.Kind or "-", show(f and f.Ink)))
						T.check(f ~= nil and top ~= nil and shown(top) and sameBox(rect(top), f.Card), stag .. ": (Review Focus 1) the card lands where a fresh watch puts it",
							fmt("%s, fresh %s", show(top and rect(top)), show(f and f.Card)))
					end
					stopRaid(b)
					local backAt, last = nil, nil
					for f = 1, 45 do
						KC.advance(FRAME)
						last = guideNow()
						if last.Kind == "strip" and sameBox(last.Ink, place) then
							backAt = 0.1 + f * FRAME
							break
						end
					end
					T.check(backAt ~= nil, tag .. ": the watch over after the turns, the strip is back whole in its place within 1.5 s",
						fmt("%s; at the end %s %s, before %s", backAt and fmt("back at %.2f s", backAt) or "not back", last and last.Kind or "-", show(last and last.Ink), show(place)))
				end
				putBack(folded, saved)
			end)
			-- (fix round 1; red on 877787a7) RF5's neighbours, every frame at 640x360 and 667x375 (RF5 above: the toast first,
			-- then the watch):
			--   V2  the toast gone, a watch starts inside the strip's 1.5 s hold and ends 2 s later
			--   V3  the watch on, a toast arrives during it, the watch ends while the toast shows
			--   V4  the watch ends and a toast arrives on the same frame (a raid's end toast)
			-- on every frame no toast within 4 px of the drawn guide (sliding or at rest) and nothing of it within 8 px of the card;
			-- the whole strip never shows while a toast meets its place; it comes back once, only after both are gone (the watch
			-- over, K.UNFOLD_HOLD since a toast last met its place), whole in its place
			for _, sz in ipairs({ { 640, 360 }, { 667, 375 } }) do
				for _, v in ipairs({ "V2", "V3", "V4" }) do
					at(sz[1], sz[2], true, "I16 RF5 " .. v, function(tag)
						local place, folded, saved, kind0 = stripUp()
						if T.check(place ~= nil, tag .. ": (setup) the folded strip shows", kind0) then
							local log, t, tEnd = {}, 0, nil
							local function each()
								t = t + FRAME
								readAll(t, place, log)
							end
							local b
							if v == "V2" then
								KC.toClient("Notify", "+25 cloud tokens", "token", 1.5)
								frames(nil, 2.2, each)
								b = battle("Raid", { Watch = true, Seconds = 0.1 })
								frames(b, 2, each)
							elseif v == "V3" then
								b = battle("Raid", { Watch = true, Seconds = 0.1 })
								frames(b, 1, each)
								KC.toClient("Notify", "+25 cloud tokens", "token", 3)
								frames(b, 1, each)
							else
								b = battle("Raid", { Watch = true, Seconds = 0.1 })
								frames(b, 1.5, each)
							end
							if T.check(b ~= nil, tag .. ": (setup) the watch starts") then
								endWatch(b, true)
								if v == "V4" then
									KC.toClient("Notify", "+25 cloud tokens", "token", 3)
								end
								tEnd = t
								frames(nil, 6, each)
								timeline(tag, log)
								local backs, lastMeet, under = {}, nil, {}
								for i, s in ipairs(log) do
									if s.Meet then
										lastMeet = s.T
									end
									if s.Kind == "strip" and i > 1 and log[i - 1].Kind ~= "strip" then
										backs[#backs + 1] = fmt("%.3f", s.T)
									end
									if s.Kind == "strip" and s.Meet and #under < 3 then
										under[#under + 1] = fmt("t %.3f", s.T)
									end
								end
								local n, how = badReads(log)
								T.check(n == 0, tag .. ": on every frame no toast within 4 px of the drawn guide and nothing of it within 8 px of the card (4 px off the vitals and the keys)",
									fmt("%d frame(s): %s", n, how))
								T.check(#under == 0, tag .. ": the whole strip never shows while a toast meets its place", table.concat(under, ", "))
								T.check(#backs == 1, tag .. ": the strip comes back once", fmt("%d time(s): t %s", #backs, table.concat(backs, ", ")))
								local want = math.max(tEnd, (lastMeet or -math.huge) + 1.5)
								local back = tonumber(backs[#backs] or "")
								T.check(back ~= nil and back >= want - FRAME - 1e-6, tag .. ": only after both are gone (the watch over, no toast card on its place for 1.5 s)",
									fmt("back at t %s; the watch over at t %.2f, a toast on its place last at t %s", backs[#backs] or "never", tEnd, lastMeet and fmt("%.2f", lastMeet) or "-"))
								local last = log[#log]
								T.check(last.Kind == "strip" and sameBox(last.Ink, place), tag .. ": the strip back whole in its place and size", fmt("%s %s, before %s", last.Kind, show(last.Ink), show(place)))
							end
						end
						putBack(folded, saved)
					end)
				end
			end
			-- (fix round 1, owner decisions 22 / 24 / 31: the O2 rule beside the watch card; red on 877787a7, where a resting
			-- toast stood 3 px under the tile at 667x375 in a watched duel) toasts during a watch, a raid and a duel at the five
			-- gate sizes: a short toast, then a tall level-up 0.3 s after, read every frame until the column has been empty
			-- for 1 s: no toast within 4 px of the drawn guide (sliding or at rest) and nothing of it within 8 px of the card;
			-- the tile out of sight only while a toast stands over its place, drawn or where its card rests (0.7 s either side:
			-- the slide in and out); none lost; the column empty, the tile back in its place
			for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 800, 360 }, { 844, 390 } }) do
				for _, raid in ipairs({ true, false }) do
					at(sz[1], sz[2], true, "I16 toasts during a watch" .. (raid and ", a raid" or ", a duel"), function(tag)
						local place, folded, saved, kind0 = stripUp()
						local b = place and (raid and battle("Raid", { Watch = true }) or battle("Spectate", { Seconds = 1.5 })) or nil
						if T.check(place ~= nil and b ~= nil, tag .. ": (setup) the folded strip shows and the watch starts", kind0) then
							frames(b, 1)
							local g0 = guideNow()
							if T.check(g0.Kind == "tile" and g0.Ink ~= nil, tag .. ": (setup) Nimbus' lone tile shows beside the card", g0.Kind .. " " .. show(g0.Ink)) then
								local tile, log, t, quiet = g0.Ink, {}, 0, 0
								local SHORT_T, TALL_T = "+25 cloud tokens", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30"
								local seen, raised2 = {}, false
								local onVitals = {} -- (a toast card at rest within 4 px of the shown vitals)
								local track = newTrack()
								KC.toClient("Notify", SHORT_T, "token", 3)
								for _ = 1, math.floor(14 / FRAME) do
									frames(b, FRAME)
									t = t + FRAME
									if not raised2 and t >= 0.3 - 1e-6 then
										KC.toClient("Notify", TALL_T, "good", 3)
										raised2 = true
									end
									local s = readAll(t, tile, log)
									s.Over = s.Meet
									for _, r in ipairs(restBoxes()) do
										s.Over = s.Over or apart(tile, r) < 4
									end
									trackFrame(track, s, tile, raised2 and TALL_T or nil)
									for _, c in ipairs(s.Toasts) do
										seen[c.Text:find("+25", 1, true) and "short" or "tall"] = true
									end
									local hud = pg():FindFirstChild("NimbusHud")
									local v = hud and hud:FindFirstChild("Vitals", true)
									if v and shown(v) and v.AbsoluteSize.X > 4 then
										local vb = inkOf(v)
										for i, r in ipairs(restBoxes()) do
											local c = s.Toasts[i]
											if c and sameBox(c.Box, r) and apart(r, vb) < 4 - 0.05 and #onVitals < 3 then
												onVitals[#onVitals + 1] = fmt("t %.2f '%s' %s on the vitals %s (%.1f)", t, c.Text:sub(1, 20), show(r), show(vb), apart(r, vb))
											end
										end
									end
									quiet = (#s.Toasts == 0) and (quiet + FRAME) or 0
									if raised2 and seen.tall and quiet >= 1 - 1e-6 then
										break
									end
								end
								timeline(tag, log)
								local n, how = badReads(log)
								T.check(n == 0, tag .. ": on every frame no toast within 4 px of the drawn guide (sliding or at rest) and nothing of it within 8 px of the card",
									fmt("%d frame(s): %s", n, how))
								local stray = {}
								for _, s in ipairs(log) do
									if s.Kind == "hidden" then
										local near = false
										for _, o in ipairs(log) do
											near = near or (o.Over and math.abs(o.T - s.T) <= 0.7 + 1e-6)
										end
										if not near and #stray < 3 then
											stray[#stray + 1] = fmt("t %.3f", s.T)
										end
									end
								end
								T.check(#stray == 0, tag .. ": (owner decisions 22 / 31) the tile is out of sight only while a toast stands over its place (0.7 s either side)",
									"hidden with no toast over its place at " .. table.concat(stray, ", "))
								-- (fix round 1: the column beside the watch card took the room under the menu tiles, whose soft floor is under
								-- the vitals' name tab at 640x360: a toast stood on it, 0 px)
								T.check(#onVitals == 0, tag .. ": no toast at rest within 4 px of the shown vitals", table.concat(onVitals, " | "))
								T.check(seen.short == true and seen.tall == true, tag .. ": none lost: both toasts were read", fmt("short %s, tall %s", tostring(seen.short == true), tostring(seen.tall == true)))
								local last = log[#log]
								T.check(last.Kind == "tile" and sameBox(last.Ink, tile) and #last.Toasts == 0, tag .. ": the column empty, the tile is back in its place",
									fmt("%s %s (was %s), %d toast(s)", last.Kind, show(last.Ink), show(tile), #last.Toasts))
								-- (fix round 2) at 640x360 and 667x375 the raid's toasts rest clear of the tile (the column held over the card's
								-- right part, the tile 12 px right of it)
								judgeTrack(tag, track, raid and (sz[1] == 640 or sz[1] == 667))
							end
							endWatch(b, raid)
							KC.advance(1.5)
						end
						putBack(folded, saved)
					end)
				end
			end
			-- (pitch4 hc-fold, fix round 2 of the Opus stand-in gate, owner decision 19; red on the lane head 4b1e7435)
			--   one toast   at 640x360 and 667x375 a watched raid and ONE toast that fits ('+25 cloud tokens', resting 12 px
			--               left of the tile): the tile is out of sight on no frame, its arrival and its going included (owner
			--               decisions 22 / 35: on the head its slide in and out crossed the tile, hidden 0.40 s and 0.47 s)
			--   order       at 844x390 a watched duel, the level-up first and '+25 cloud tokens' 0.3 s after (tutorial on), and
			--               at 896x414 a watched duel, '+25' then the level-up with the tutorial off (NotifyController's older
			--               case): each toast's resting place does not change while it shows, the newest is never replaced by an
			--               older one (on the head the column jumped between two places every ~0.53 s)
			for _, c in ipairs({
				{ 640, 360, "raid", true, { "+25 cloud tokens" } },
				{ 667, 375, "raid", true, { "+25 cloud tokens" } },
				{ 844, 390, "duel", true, { "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "+25 cloud tokens" } },
				{ 896, 414, "duel", false, { "+25 cloud tokens", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30" } },
			}) do
				local label = #c[5] == 1 and "I16 one toast that fits during a watch" or "I16 the toast order during a watch"
				at(c[1], c[2], true, fmt("%s, a %s, tutorial %s", label, c[3], c[4] and "on" or "off"), function(tag)
					local place, folded, saved, kind0 = nil, false, nil, nil
					if c[4] then
						place, folded, saved, kind0 = stripUp()
					else
						saved = (TC and type(TC.GetState) == "function") and TC.GetState() or nil
						KC.toClient("TutorialState", tutorialOffState())
						KC.advance(1.2)
					end
					local raid = c[3] == "raid"
					local b = (place ~= nil or not c[4]) and (raid and battle("Raid", { Watch = true }) or battle("Spectate", { Seconds = 1.5 })) or nil
					if T.check(b ~= nil, tag .. ": (setup) the watch starts" .. (c[4] and " with the folded strip up" or ""), tostring(kind0)) then
						frames(b, 1)
						local g0 = guideNow()
						local tile = c[4] and g0.Kind == "tile" and g0.Ink or nil
						if T.check(tile ~= nil or not c[4], tag .. ": (setup) Nimbus' lone tile shows beside the card", g0.Kind .. " " .. show(g0.Ink)) then
							local log, t, quiet, track, sent = {}, 0, 0, newTrack(), 0
							for _ = 1, math.floor(14 / FRAME) do
								if sent < #c[5] and t >= 0.3 * sent - 1e-6 then
									sent = sent + 1
									local text = c[5][sent]
									KC.toClient("Notify", text, text:find("+25", 1, true) and "token" or "good", 3)
								end
								frames(b, FRAME)
								t = t + FRAME
								local s = read(t, tile or { X = -100, Y = -100, R = -90, B = -90 }, log)
								trackFrame(track, s, tile, sent == #c[5] and c[5][#c[5]] or nil)
								quiet = (#s.Toasts == 0) and (quiet + FRAME) or 0
								if sent == #c[5] and quiet >= 1 - 1e-6 then
									break
								end
							end
							timeline(tag, log)
							judgeTrack(tag, track, tile ~= nil, tile == nil)
							if tile then
								local n, how = badReads(log)
								T.check(n == 0, tag .. ": on every frame no toast within 4 px of the drawn guide and nothing of it within 8 px of the card", fmt("%d frame(s): %s", n, how))
								local last = log[#log]
								T.check(last.Kind == "tile" and sameBox(last.Ink, tile) and #last.Toasts == 0, tag .. ": the column empty, the tile is back in its place",
									fmt("%s %s (was %s), %d toast(s)", last.Kind, show(last.Ink), show(tile), #last.Toasts))
							end
						end
						endWatch(b, raid)
						KC.advance(1.5)
					end
					if c[4] then
						putBack(folded, saved)
					else
						KC.toClient("TutorialState", saved or tutorialOffState())
						KC.advance(1.2)
					end
				end)
			end
		end
		KC.flushErrors("hc_i16_watching_strip")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- hc-small item 5 (hc-fold #8; PLAN_hc-small.md 6.3): hc_i16_watch_wide
	----------------------------------------------------------------------------------------------------------------
	-- At 844x390 watching a raid or a duel from the stands with the tutorial on (step 18, its folded strip -> Nimbus' lone tile
	-- beside the card), a long toast takes the wide place it takes with the tutorial off and the tile steps aside while it
	-- shows; a short toast keeps its narrow place beside the tile. Text wraps as Roblox wraps it here (Mock.ClampWrappedLines),
	-- read on every frame of 1/30 s. R = red on the base 61fd9f2d, S = as on the base:
	--   w1 (R) the level-up rests at the rect the same toast takes with the tutorial off (0.5 px; both measured in the run)
	--   w2 (R) while it rests there the tile is out of sight, and back in its place within 1 s after the column empties
	--   w3 (R) on no frame of a watch with the tutorial on does a toast rest wrapped to more lines than at the wide column, in
	--          a column narrower than it
	--   w4 both orders (+25 then the level-up 0.3 s later, and the reverse): judgeTrack's lines and badReads
	--   w5 (S) "+25 cloud tokens" alone keeps its narrow place clear of the tile, and the tile is never hidden
	--   w6 (S) the hold ends: the level-up, the column empty for 1 s, then "+25": the narrow place again, the tile stays
	S.hc_i16_watch_wide = guarded("hc_i16_watch_wide", function()
		local I = i16Kit()
		local FRAME, guideNow, stripUp, putBack, frames, read, badReads, timeline = I.FRAME, I.guideNow, I.stripUp, I.putBack, I.frames, I.read, I.badReads, I.timeline
		local newTrack, trackFrame, judgeTrack, endWatch, restBoxes, sameBox, edgeBox = I.newTrack, I.trackFrame, I.judgeTrack, I.endWatch, I.restBoxes, I.sameBox, I.edgeBox
		local TC, tutorialOffState = I.TC, I.tutorialOffState
		local SHORT_T, TALL_T = "+25 cloud tokens", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30"
		local FAR = { X = -100, Y = -100, R = -90, B = -90 }
		-- the lines a toast's text takes in its label as Roblox wraps it (the renderer's metrics at the label's own width)
		local function linesOf(x)
			local l = x.Label
			if not l then
				return 0
			end
			local k = scaleOf(l)
			local _, h = Mock.TextExtent(l, l.AbsoluteSize.X / math.max(k, 1e-6))
			local lineH = l.TextSize * (l.LineHeight or 1)
			return math.max(1, math.floor(h / lineH + 0.5))
		end
		-- one watch at 844x390: `tutorial` on (the folded strip up first) or off; `seq` the toasts { text, at (s after the tile
		-- shows) }, each 3 s; read on every frame until the column has been empty for 1.5 s after the last one. -> the run:
		-- Tile (its ink; nil with the tutorial off), Log (read()'s frames), Track, Rest[text] (each toast's last resting box,
		-- edge included, with its card's width and lines there), Frames (per frame: T, Kind, Ink, the resting toasts)
		local function watchRun(tag, raid, tutorial, seq)
			local out = nil
			local place, folded, saved, kind0 = nil, false, nil, nil
			Mock.ClampWrappedLines = true
			local okRun, errRun = pcall(function()
				if tutorial then
					place, folded, saved, kind0 = stripUp()
				else
					saved = (TC and type(TC.GetState) == "function") and TC.GetState() or nil
					KC.toClient("TutorialState", tutorialOffState())
					KC.advance(1.2)
				end
				local b = (place ~= nil or not tutorial) and (raid and battle("Raid", { Watch = true }) or battle("Spectate", { Seconds = 1.5 })) or nil
				if not T.check(b ~= nil, tag .. ": (setup) the watch starts" .. (tutorial and " with the folded strip up" or ""), tostring(kind0)) then
					return
				end
				frames(b, 1)
				local g0 = guideNow()
				local tile = tutorial and g0.Kind == "tile" and g0.Ink or nil
				if T.check(tile ~= nil or not tutorial, tag .. ": (setup) Nimbus' lone tile shows beside the card", g0.Kind .. " " .. show(g0.Ink)) then
					local run = { Tile = tile, Log = {}, Track = newTrack(), Rest = {}, Frames = {} }
					local t, quiet, sent = 0, 0, 0
					for _ = 1, math.floor(20 / FRAME) do
						while seq[sent + 1] and t >= seq[sent + 1][2] - 1e-6 do
							sent = sent + 1
							local text = seq[sent][1]
							KC.toClient("Notify", text, text:find("+25", 1, true) and "token" or "good", 3)
						end
						frames(b, FRAME)
						t = t + FRAME
						local s = read(t, tile or FAR, run.Log)
						trackFrame(run.Track, s, tile, sent == #seq and seq[#seq][1] or nil)
						local f = { T = t, Kind = s.Kind, Ink = s.Ink, Resting = {}, N = #s.Toasts }
						local rb = restBoxes()
						for i, x in ipairs(toasts()) do
							local r = rb[i]
							if r and not r.Pop and sameBox(edgeBox(x.Card), r) then
								-- (lane hc-toast33) a B+ slim line is read by its whole text (StripOf): it shows a form of it
								local whole = x.Card:GetAttribute("StripOf") or x.Text
								local one = { Text = whole, Box = r, W = x.Card.AbsoluteSize.X, Lines = linesOf(x), Slim = x.Card:GetAttribute("SlimHome") }
								f.Resting[#f.Resting + 1] = one
								run.Rest[whole] = one
							end
						end
						run.Frames[#run.Frames + 1] = f
						quiet = (#s.Toasts == 0) and (quiet + FRAME) or 0
						if sent == #seq and quiet >= 1.5 - 1e-6 then
							break
						end
					end
					timeline(tag, run.Log)
					out = run
				end
				endWatch(b, raid)
				KC.advance(1.5)
			end)
			Mock.ClampWrappedLines = false
			if tutorial then
				putBack(folded, saved)
			else
				KC.toClient("TutorialState", saved or tutorialOffState())
				KC.advance(1.2)
			end
			T.check(okRun, tag .. ": the watch ran", tostring(errRun))
			return out
		end
		local function boxText(r)
			return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "-"
		end
		-- the wide place of each toast alone (the tutorial off), per mode
		local REF = { raid = {}, duel = {} }
		for _, mode in ipairs({ "raid", "duel" }) do
			for _, text in ipairs({ TALL_T, SHORT_T }) do
				at(844, 390, true, fmt("I16 watch wide: the wide place, a %s, tutorial off, '%s'", mode, text:sub(1, 16)), function(tag)
					local run = watchRun(tag, mode == "raid", false, { { text, 0 } })
					local r = run and run.Rest[text]
					if T.check(r ~= nil, tag .. ": (setup) the toast came to rest", run and "" or "no run") then
						REF[mode][text] = r
						T.info(fmt("%s: rests at %s, %.1f px wide, %d line(s)", tag, boxText(r.Box), r.W, r.Lines))
					end
				end)
			end
		end
		-- w3 over a run with the tutorial on: no toast at rest narrower than its wide place and wrapped to more lines there
		local function w3(tag, run, mode)
			local bad = {}
			for _, f in ipairs(run.Frames) do
				for _, one in ipairs(f.Resting) do
					local ref = REF[mode][one.Text]
					if ref and one.W < ref.W - 0.5 and one.Lines > ref.Lines and #bad < 3 then
						bad[#bad + 1] = fmt("t %.2f '%s' %d line(s) in %.1f px (wide: %d in %.1f)", f.T, one.Text:sub(1, 20), one.Lines, one.W, ref.Lines, ref.W)
					end
				end
			end
			T.check(#bad == 0, tag .. ": (R, hc-small w3) on no frame does a toast rest wrapped to more lines than at the wide column, in a column narrower than it",
				table.concat(bad, " | "))
		end
		for _, mode in ipairs({ "raid", "duel" }) do
			-- w1 / w2 / w3: the level-up alone
			at(844, 390, true, fmt("I16 watch wide: the level-up alone, a %s, tutorial on", mode), function(tag)
				local ref = REF[mode][TALL_T]
				if not T.check(ref ~= nil, tag .. ": (setup) the tutorial-off run gave the wide place") then
					return
				end
				local run = watchRun(tag, mode == "raid", true, { { TALL_T, 0 } })
				if not run then
					return
				end
				local r = run.Rest[TALL_T]
				T.check(r ~= nil and math.abs(r.Box.X - ref.Box.X) <= 0.5 and math.abs(r.Box.Y - ref.Box.Y) <= 0.5 and math.abs(r.Box.R - ref.Box.R) <= 0.5
					and math.abs(r.Box.B - ref.Box.B) <= 0.5,
					tag .. ": (R, hc-small w1) the level-up rests at the rect it takes with the tutorial off (0.5 px)",
					fmt("rests at %s (%s line(s), %s px wide); tutorial off %s (%d line(s), %.1f px wide)", r and boxText(r.Box) or "never", r and tostring(r.Lines) or "-",
						r and fmt("%.1f", r.W) or "-", boxText(ref.Box), ref.Lines, ref.W))
				-- w2: hidden on every frame it rests at the wide place; back within 1 s of the column emptying
				local shownOn, restN, emptyAt, backAt = {}, 0, nil, nil
				for _, f in ipairs(run.Frames) do
					for _, one in ipairs(f.Resting) do
						if one.Text == TALL_T and sameBox(one.Box, ref.Box) then
							restN = restN + 1
							-- (lane hc-toast33, owner decision 39 part 1: a spectator's toast is the B+ slim line "under the watch card")
							-- a slim line resting 4 px or more clear of the tile's ink leaves the tile in its place (the badReads check
							-- below holds it clear of the drawn guide on every frame)
							local clear = one.Slim ~= nil and f.Ink ~= nil and apart(one.Box, f.Ink) >= 4
							if f.Kind ~= "hidden" and not clear and #shownOn < 3 then
								shownOn[#shownOn + 1] = fmt("t %.2f %s %s", f.T, f.Kind, boxText(f.Ink))
							end
						end
					end
					if restN > 0 and f.N == 0 and not emptyAt then
						emptyAt = f.T
					end
					if emptyAt and not backAt and f.Kind == "tile" and sameBox(f.Ink, run.Tile) then
						backAt = f.T
					end
				end
				T.check(restN > 0 and #shownOn == 0, tag .. ": (R, hc-small w2) while the level-up rests at its wide place the tile is out of sight",
					fmt("%d frame(s) at rest there (%s); shown on %s", restN, r and boxText(r.Box) .. " " .. tostring(r.Slim) or "-", table.concat(shownOn, ", ")))
				T.check(emptyAt ~= nil and backAt ~= nil and backAt - emptyAt <= 1 + FRAME + 1e-6,
					tag .. ": (R, hc-small w2) the tile is back in its place within 1 s after the column empties",
					fmt("empty at t %s, back at t %s", emptyAt and fmt("%.2f", emptyAt) or "-", backAt and fmt("%.2f", backAt) or "never"))
				w3(tag, run, mode)
				local n, how = badReads(run.Log)
				T.check(n == 0, tag .. ": on every frame no toast within 4 px of the drawn guide and nothing of it within 8 px of the card", fmt("%d frame(s): %s", n, how))
			end)
			-- w4: both orders
			for _, order in ipairs({ { SHORT_T, TALL_T }, { TALL_T, SHORT_T } }) do
				at(844, 390, true, fmt("I16 watch wide: '%s' then '%s', a %s, tutorial on", order[1]:sub(1, 12), order[2]:sub(1, 12), mode), function(tag)
					local run = watchRun(tag, mode == "raid", true, { { order[1], 0 }, { order[2], 0.3 } })
					if not run then
						return
					end
					judgeTrack(tag .. " (hc-small w4)", run.Track, false, false)
					local n, how = badReads(run.Log)
					T.check(n == 0, tag .. ": (hc-small w4) on every frame no toast within 4 px of the drawn guide (sliding or at rest) and nothing of it within 8 px of the card",
						fmt("%d frame(s): %s", n, how))
					w3(tag, run, mode)
					local last = run.Log[#run.Log]
					T.check(last.Kind == "tile" and sameBox(last.Ink, run.Tile) and #last.Toasts == 0, tag .. ": (hc-small w4) the column empty, the tile is back in its place",
						fmt("%s %s (was %s), %d toast(s)", last.Kind, show(last.Ink), show(run.Tile), #last.Toasts))
				end)
			end
			-- w5: "+25" alone; w6: the level-up, the column empty for 1 s, then "+25"
			for _, c in ipairs({ { "w5", { { SHORT_T, 0 } } }, { "w6", { { TALL_T, 0 }, { SHORT_T, 0 } } } }) do
				at(844, 390, true, fmt("I16 watch wide: %s, a %s, tutorial on", c[1] == "w5" and "'+25' alone" or "the level-up, 1 s empty, then '+25'", mode), function(tag)
					local seq = c[2]
					local run
					if c[1] == "w6" then
						-- the second toast sent once the column has been empty for 1 s (its time found by a first run's frames is not
						-- stable, so the run sends it itself: watchRun's seq times are from the tile's showing; 3 s + the slide out +
						-- the collapse + 1 s)
						seq = { { TALL_T, 0 }, { SHORT_T, 6.5 } }
					end
					run = watchRun(tag, mode == "raid", true, seq)
					if not run then
						return
					end
					-- the "+25" phase: from the frame it is sent
					local from = seq[#seq][2]
					local over, hidden, emptyBefore = {}, {}, nil
					local lastTall = nil
					for _, f in ipairs(run.Frames) do
						if f.T < from - 1e-6 and f.N > 0 then
							lastTall = f.T
						end
						if f.T >= from - 1e-6 then
							for _, one in ipairs(f.Resting) do
								if one.Text == SHORT_T and apart(one.Box, run.Tile) < 4 and #over < 3 then
									over[#over + 1] = fmt("t %.2f %s", f.T, boxText(one.Box))
								end
							end
							if f.Kind == "hidden" and #hidden < 3 then
								hidden[#hidden + 1] = fmt("t %.2f", f.T)
							end
						end
					end
					if c[1] == "w6" then
						T.check(lastTall ~= nil and from - lastTall >= 1 - 1e-6, tag .. ": (setup) the column was empty for 1 s before '+25'",
							fmt("the level-up last shown at t %s, '+25' at t %.2f", lastTall and fmt("%.2f", lastTall) or "never", from))
					end
					local r = run.Rest[SHORT_T]
					T.check(r ~= nil and #over == 0, tag .. ": (S, hc-small " .. c[1] .. ") '+25 cloud tokens' rests in its narrow place, 4 px or more clear of the tile",
						fmt("rests at %s; on the tile at %s", r and boxText(r.Box) or "never", table.concat(over, ", ")))
					T.check(#hidden == 0, tag .. ": (S, hc-small " .. c[1] .. ") the tile stays in sight while '+25' shows", table.concat(hidden, ", "))
					local n, how = badReads(run.Log)
					T.check(n == 0, tag .. ": on every frame no toast within 4 px of the drawn guide and nothing of it within 8 px of the card", fmt("%d frame(s): %s", n, how))
				end)
			end
		end
		KC.flushErrors("hc_i16_watch_wide")
	end)


	----------------------------------------------------------------------------------------------------------------
	-- (lane hc-toast33, owner decision 39 part 1; S2, S6-S9) hc_t33_home_watch: a watched raid or duel on a short landscape
	-- touch phone: the toast is the slim line under the watch card, as wide as its body, its box 8 px under the card's ink
	-- (6 px of air and the line's 2 px edge), one line, the tile never stepping aside for it; a Pet Index docked meanwhile caps
	-- its right end 8 px off the window. The pitch's boxes (bplus_measures.json, screen px), +-0.5
	----------------------------------------------------------------------------------------------------------------
	S.hc_t33_home_watch = guarded("hc_t33_home_watch", function()
		local I = i16Kit()
		local FRAME_W = 1 / 30
		local PINS = {
			["640x360 raid"] = { 167.2, 213.6, 473.6 }, ["640x360 duel"] = { 167.2, 165.6, 473.6 }, ["667x375 raid"] = { 167.2, 213.6, 500 },
			["896x414 duel"] = { 249.6, 165.6, 588 }, ["896x414 raid"] = { 218.8, 192.8, 618.8 }, ["720x360 raid"] = { 167.2, 192.8, 553.6 },
			["740x360 raid"] = { 170.4, 192.8, 570.4 }, ["700x394 raid"] = { 118, 192.8, 518 }, ["720x405 raid"] = { 130, 192.8, 530 },
			["732x412 raid"] = { 136.8, 192.8, 536.8 }, ["736x414 raid"] = { 138.8, 192.8, 538.8 }, ["824x412 raid"] = { 182.8, 192.8, 582.8 },
			["926x428 raid"] = { 233.6, 192.8, 633.6 }, ["932x430 raid"] = { 236.8, 192.8, 636.8 }, ["844x390 raid"] = { 189.2, 192.8, 589.2 },
			["851x393 raid"] = { 193.2, 192.8, 593.2 },
		}
		-- (the line's box is on whole screen px: the stack's PixelCrisp snap; the card's body need not be)
		local function near(a, b)
			return math.abs(a - b) <= 1 + 1e-6
		end
		local CASES = {
			{ 640, 360, "raid", true }, { 640, 360, "duel", true }, { 640, 360, "raid", false }, { 667, 375, "raid", true }, { 667, 375, "raid", false },
			{ 896, 414, "duel", true }, { 896, 414, "raid", true }, { 720, 360, "raid", true }, { 740, 360, "raid", true }, { 780, 360, "raid", true },
			{ 800, 360, "raid", true }, { 700, 394, "raid", true }, { 720, 405, "raid", true }, { 732, 412, "raid", true }, { 736, 414, "raid", true },
			{ 824, 412, "raid", true }, { 926, 428, "raid", true }, { 932, 430, "raid", true }, { 844, 390, "raid", true }, { 851, 393, "raid", true },
		}
		for _, c in ipairs(CASES) do
			local w, h, mode, tutorial = c[1], c[2], c[3], c[4]
			at(w, h, true, "t33 watch " .. mode .. (tutorial and " (tutorial)" or ""), function(tag)
				local folded, saved = false, nil
				if tutorial then
					local _
					_, folded, saved = I.stripUp()
				else
					saved = (I.TC and type(I.TC.GetState) == "function") and I.TC.GetState() or nil
					KC.toClient("TutorialState", I.tutorialOffState())
					KC.advance(1.2)
				end
				local raid = mode == "raid"
				local b = raid and battle("Raid", { Watch = true }) or battle("Spectate", { Seconds = 1.5 })
				if T.check(b ~= nil and part("TopCard") ~= nil and shown(part("TopCard")), tag .. ": (setup) the watch card shows") then
					I.frames(b, 0.5)
					local top = part("TopCard")
					local body, cardInk = rect(top), inkOf(top)
					for _, key in ipairs({ { "+25 Cloud Tokens", "token" }, { "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "good" } }) do
						KC.toClient("Notify", key[1], key[2], 4)
						local aside = 0
						I.frames(b, 0.9, function()
							local g = I.guideNow()
							if tutorial and g.Kind == "hidden" then
								aside = aside + 1
							end
						end)
						local xs = toasts()
						local x = xs[1]
						if T.check(#xs == 1, tag .. " '" .. key[1] .. "': one line shows", tostring(#xs)) then
							local card = x.Card
							local r = rect(card)
							T.info(fmt("%s '%s': line %s '%s' home %s lines %s; card body %s ink %s", tag, key[1], show(r), x.Text, tostring(card:GetAttribute("SlimHome")),
								tostring(card:GetAttribute("SlimLines")), show(body), show(cardInk)))
							T.check(card:GetAttribute("FightStrip") == true and card:GetAttribute("SlimHome") == "watch" and card:GetAttribute("SlimLines") == 1,
								tag .. " '" .. key[1] .. "': (part 1) the watch home's slim line, one line", tostring(card:GetAttribute("SlimHome")))
							T.check(near(r.X, body.X) and near(r.R, body.R) and near(r.Y, cardInk.B + 8) and near(r.B - r.Y, 32),
								tag .. " '" .. key[1] .. "': as wide as the card's body, 8 px under its ink, 32 px tall", show(r) .. " want " .. fmt("%.1f,%.1f..%.1f", body.X, cardInk.B + 8, body.R))
							local pin = PINS[w .. "x" .. h .. " " .. mode]
							if pin then
								-- (the pitch's boxes come from the dump world's watch card; the smoke world's card is laid out wider:
								-- the rule above is the pin here, the pitch's boxes are compared in the renders, WAVE 5)
								T.info(fmt("%s '%s': the pitch's box %g,%g..%g; here %s", tag, key[1], pin[1], pin[2], pin[3], show(r)))
							end
							local hud = pg():FindFirstChild("NimbusHud")
							local v = hud and hud:FindFirstChild("Vitals", true)
							T.check(not (v and shown(v) and v.AbsoluteSize.X > 4 and apart(inkOf(card), inkOf(v)) < 4 - 0.05), tag .. " '" .. key[1] .. "': 4 px off the vitals")
							T.check(aside == 0, tag .. " '" .. key[1] .. "': the tile never steps aside for the line", tostring(aside))
						end
						I.frames(b, 4.5)
					end
					-- a Pet Index, then the Food Machine, docked during the watch: under the card, capped 8 px left of the window, else
					-- (fix round 1: it was the old card with the stats) the slim line in the column's own slot; never over the window
					for _, win in ipairs({ "Index", "Feed" }) do
						if win == "Index" then
							KC.toClient("OpenPanel", "Index", nil)
						else
							client("Controllers/CareController").Open("Feed", { Slot = 4 })
						end
						I.frames(b, 1.2)
						local docks = I.dockBoxes and I.dockBoxes() or {}
						KC.toClient("Notify", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "good", 4)
						I.frames(b, 0.9)
						local x = toasts()[1]
						local winX0 = nil
						for _, d in ipairs(docks) do
							winX0 = math.min(winX0 or math.huge, d.X or d.x0 or math.huge)
						end
						local topNow = part("TopCard")
						if x and winX0 and winX0 < math.huge and topNow and shown(topNow) then
							local r = rect(x.Card)
							local home = tostring(x.Card:GetAttribute("SlimHome"))
							T.info(fmt("%s: with %s docked: %s '%s' home %s, window x0 %.1f, card %s", tag, win, show(r), x.Text, home, winX0, show(rect(topNow))))
							T.check(x.Card:GetAttribute("FightStrip") == true and (home == "watch" or home == "dock" or home == "slot") and not x.Text:find("Power", 1, true)
								and not x.Text:find("...", 1, true),
								tag .. ": with " .. win .. " docked during the watch the toast is still the slim line, no '...' stub", home .. " '" .. x.Text .. "'")
							local over = {}
							for _, d in ipairs(docks) do
								local dr = d.X and d or { X = d.x0, Y = d.y0, R = d.x1, B = d.y1 }
								if apart(rect(x.Card), dr) < 8 - 0.5 then
									over[#over + 1] = show(dr)
								end
							end
							T.check(home ~= "watch" or r.R <= winX0 - 8 + 0.5, tag .. ": with " .. win .. " docked the watch line ends 8 px left of the window", show(r) .. fmt(" window x0 %.1f", winX0))
							T.check(#over == 0, tag .. ": with " .. win .. " docked the line's box keeps 8 px off the window", show(r) .. " home " .. home .. ", window " .. table.concat(over, "; "))
						else
							T.info(tag .. ": the docked-window case was not read with " .. win .. " (" .. tostring(x ~= nil) .. ", " .. tostring(winX0) .. ")")
						end
						-- (fix round 2) the window closed by its own X under the line: every frame is the slim line, never on the watch
						-- card (the tall card flashed on the boss's card for 4 frames)
						local closeX = nil
						for _, g in ipairs(x and pg():GetChildren() or {}) do
							for _, d in ipairs((g:IsA("ScreenGui") and g.Enabled and g.Name ~= "NimbusBattle") and g:GetDescendants() or {}) do
								if d:IsA("GuiButton") and (d.Name == "Close" or d.Name == "CloseButton" or d.Name == "X") and shown(d) then
									closeX = closeX or d
								end
							end
						end
						if closeX then
							Mock.Click(closeX)
							local old, onCard, seen = 0, 0, 0
							I.frames(b, 0.6, function()
								local y = toasts()[1]
								if y then
									seen = seen + 1
									old = old + (y.Card:GetAttribute("FightStrip") == true and 0 or 1)
									local tc = part("TopCard")
									onCard = onCard + ((tc and shown(tc) and apart(rect(y.Card), rect(tc)) < 0) and 1 or 0)
								end
							end)
							T.check(seen > 0 and old == 0 and onCard == 0, tag .. ": " .. win .. " closed by its X: the slim line on every frame, never on the watch card",
								fmt("%d frames read, %d of the old card, %d on the watch card", seen, old, onCard))
						end
						I.frames(b, 4.5)
						pcall(I.closeWindows)
						I.frames(b, 0.6)
					end
					I.endWatch(b, raid)
					KC.advance(1.5)
				end
				if tutorial then
					I.putBack(folded, saved)
				else
					KC.toClient("TutorialState", saved or I.tutorialOffState())
					KC.advance(1.2)
				end
			end)
		end
		KC.flushErrors("hc_t33_home_watch")
	end)
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
