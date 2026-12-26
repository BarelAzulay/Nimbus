-- smoke_hc_battle1.lua: the held-calls lane `hc-battle1` (owner decision 66, .superpowers/held-calls/WAVE_hc-battle1.md): after a WIN
-- the raid boss is closed for that player until the saved win clock (Battle.RaidRewardAt + Raid.RewardMinutes) is 0. Loaded by
-- tools/smoke.py in the server world (booted), the client world and the phone world:
--   hc_raid_closed_gate   (server) a winner walking into the gate stays out: one toast per walk-in ("info", the time left), none while
--                         they stand there, closed at 1 s left, open at 0; another player's gate is open
--   hc_raid_closed_wait   (server) waiting in the gate: taken in when the clock reaches 0, by itself, once, nothing said before; never after
--                         a step out, a respawn or a fight there; a clock that moves, a record that cannot be read, a boss that is away at
--                         0; every other refusal as before; a friend's running fight is joined
--   hc_raid_closed_ways   (server) every other way in: every dare through the remote, spam and junk, EnterRaid itself, a friend's running
--                         fight, another team (another tier), a new character; the fight can still be watched
--   hc_raid_closed_never  (server) what never closes it: a loss, LEAVE, the timeout, the fight area, a win without one hit, a disconnect;
--                         and one winner's clock is not the clock of the others in that fight
--   hc_raid_closed_hop    (server) a server hop: closed from the save; a stamp that arrives DURING a fight (a late merge): that win pays
--                         nothing, does not restart the clock and the raid opens when the first clock ends; no record = refused; a
--                         server clock behind never says more than the limit
--   hc_raid_closed_keeps  (server) the boss's 60 s return and the rotation as before, Double Rewards pay, a second win after the clock
--                         pays again; the tutorial's raid step never waits for a closed player
--   hc_raid_closed_dev    (server) /raid open: a developer opens their own raid again (stays open after a save), nobody else can
--   hc_raid_closed_tag    (client) the gate's tag and the Raid page: the clock, live, by the SERVER's time (a wrong device clock), and back
--   hc_raid_closed_panel  (client; _phone in the phone world) the dare panel at PC and phone sizes: the clock line and each Dare block's
--                         clock, whole, live; a tap sends nothing; it opens again by itself at 0; the rows stand where they stood
-- White-box: the kills write the sim's boss (St is an upvalue of IsInBattle, as in smoke_raid_service.lua). Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"
local fmt = string.format

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local advance = K.advance
	local RETURN_DELAY = 4 -- BattleService's C.RETURN_DELAY
	local COMMON = { "pebble_pup", "honey_bunny", "puddle_frog" }
	local CLOSED = "^You beat the boss! Come back in (%d+:%d%d)%.$"
	local seq = 0

	local function req(path)
		local inst = K.moduleInstance(path)
		local ok, m = pcall(function()
			return inst and require(inst)
		end)
		return ok and type(m) == "table" and m or nil
	end
	local function BS()
		return req("server/Services/BattleService")
	end
	local function DS()
		return req("server/Services/DataService")
	end
	local function BC()
		return req("shared/BattleCatalog")
	end
	local function arenaInfo()
		local ab = req("server/Services/ArenaBuilder")
		return ab and ab.GetInfo and ab.GetInfo() or nil
	end
	local function svcState()
		local f = BS().IsInBattle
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
	local function battleOf(id)
		local St = svcState()
		return St and id and St.battles[id] or nil
	end

	local function setTeam(p, level, pets)
		local data = DS()
		local prof = data.GetProfile(p)
		pets = pets or COMMON
		for _, id in ipairs(pets) do
			prof.Pets[id] = math.max(prof.Pets[id] or 0, 1)
			prof.PetLevels[id] = { Level = level, Xp = 0 }
		end
		data.MarkDirty(p)
		local ok, why = data.SetTeam(p, 1, pets)
		if not ok then
			T.fail("(setup) SetTeam for " .. p.Name .. " failed", tostring(why))
		end
	end
	local function newPlayer(prefix, level, userId)
		seq = seq + 1
		local p = Mock.AddPlayer(prefix .. seq, userId or (986000 + seq))
		advance(1)
		setTeam(p, level or 10)
		return p
	end
	local function toArena(p, dx, dz)
		Mock.Teleport(p, arenaInfo().Spawn * CFrame.new(dx or 0, 0, dz or 0))
		advance(0.05)
	end
	local function lastMsg(p, kind, from)
		local found = nil
		for i = (from or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.remote == "BattleState" and e.kind == "client" and e.userId == p.UserId and e.args[1] == kind then
				found = e.args[2]
			end
		end
		return found
	end
	-- the player's toasts since `from`: { text, kind }
	local function toasts(p, from, pattern)
		local out = {}
		for i = (from or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.remote == "Notify" and e.kind == "client" and e.userId == p.UserId and (not pattern or tostring(e.args[1]):find(pattern)) then
				out[#out + 1] = { text = tostring(e.args[1]), kind = e.args[2] }
			end
		end
		return out
	end
	local function said(list)
		local out = { tostring(#list) }
		for _, t in ipairs(list) do
			out[#out + 1] = t.text .. " (" .. tostring(t.kind) .. ")"
		end
		return table.concat(out, " | ")
	end
	local function hit(b, p, damage)
		local team = b.Sim.teamByOwner[p.UserId]
		team.damage = team.damage + (damage or 1000)
	end
	local function killBoss(id, by)
		local b = battleOf(id)
		if not b then
			T.fail("(setup) no battle " .. tostring(id))
			return
		end
		if by then
			hit(b, by)
		end
		b.Sim.boss.hp, b.Sim.boss.alive = 0, false
		advance(0.3)
	end
	local function clearClosures()
		local St = svcState()
		for tier in pairs(St.raidClosed) do
			St.raidClosed[tier] = nil
		end
		St.raidFloorHiddenUntil = nil
	end
	local function inFight(p)
		return p:GetAttribute("InBattle") ~= nil
	end

	local fakeNow = 5000
	local function scenario(name, fn)
		return guarded(name, function()
			if not K.needBoot() then
				return
			end
			local info = arenaInfo()
			if not T.check(BS() ~= nil and info ~= nil and type(info.Gate) == "table", name .. ": (setup) BattleService and the boss gate") then
				return
			end
			local bs = BS()
			bs.EndRaids("Ended")
			advance(0.2)
			clearClosures()
			fakeNow = 5000
			bs.Debug = { RaidNow = function()
				return fakeNow
			end }
			bs.SetDoubleRewards(nil)
			local players = {}
			local function add(p)
				players[#players + 1] = p
				return p
			end
			local ok, err = pcall(fn, add, bs, info.Gate)
			bs.EndRaids("Ended")
			advance(0.2)
			bs.Debug = nil
			bs.SetDoubleRewards(nil)
			local alive = {}
			for _, p in ipairs(players) do
				if p.Parent then
					alive[#alive + 1] = p
				end
			end
			K.removePlayers(alive)
			advance(RETURN_DELAY + 1)
			clearClosures()
			if not ok then
				error(err, 0)
			end
			K.flushErrors(name)
		end)
	end
	-- `p` fights and wins now (fakeNow), the 60 s return is taken away, p stands at the arena's forum
	local function win(p, bs, tierId)
		toArena(p, 2, 0)
		local mark = K.logSize()
		local ok, id = bs.EnterRaid(p, tierId)
		if not ok then
			T.fail("(setup) " .. p.Name .. " could not enter", tostring(id))
			return {}
		end
		killBoss(id, p)
		local msg = lastMsg(p, "End", mark)
		advance(RETURN_DELAY + 0.5)
		clearClosures()
		toArena(p, 2, 0)
		advance(3)
		return msg and msg.Rewards or {}
	end
	local function walkIn(p, gate, seconds)
		local mark = K.logSize()
		Mock.Teleport(p, gate.CFrame)
		advance(seconds or 0.6)
		return toasts(p, mark)
	end
	local function walkOut(p)
		toArena(p, 2, 0)
		advance(3.2)
	end

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_gate = scenario("hc_raid_closed_gate", function(add, bs, gate)
		local p = add(newPlayer("ClosedGate", 10))
		local friend = add(newPlayer("ClosedGateF", 10))
		toArena(friend, -6, 0)
		local rw = win(p, bs)
		T.check(rw.Tier == "Gold" and DS().GetBattle(p).RaidRewardAt == 5000, "closed gate: (setup) a paid win at 5000", tostring(rw.Tier))

		fakeNow = 5028
		local got = walkIn(p, gate, 2.5)
		T.check(not inFight(p) and bs.GetRaidStatus().Fights.Starter == nil, "closed gate: a winner who walks into the gate is not in a fight")
		T.check(#got == 1 and got[1].text == "You beat the boss! Come back in 19:32.", "closed gate: ...one toast, with the time left", said(got))
		T.eq(got[1] and got[1].kind, "info", "closed gate: ...said as news, not as an error")
		local mark = K.logSize()
		for _ = 1, 20 do
			fakeNow = fakeNow + 1
			advance(1)
		end
		T.eq(#toasts(p, mark), 0, "closed gate: ...and nothing more in 20 s of standing in the gate")
		T.check(not inFight(p), "closed gate: ...still no fight")
		walkOut(p)
		got = walkIn(p, gate)
		T.check(not inFight(p) and #got == 1 and got[1].text:find(CLOSED) ~= nil, "closed gate: walking in again says it once more", said(got))
		walkOut(p)

		-- the others' gate is open, and their fight does not let the winner in
		walkIn(friend, gate)
		T.check(inFight(friend), "closed gate: another player walks in and fights")
		walkIn(p, gate)
		local fight = bs.GetRaidStatus().Fights.Starter
		T.check(not inFight(p) and fight ~= nil and fight.Players == 1, "closed gate: the winner cannot walk into that running fight")
		bs.LeaveRaid(friend)
		walkOut(p)

		-- the edge: 1 s left is closed, 0 is open
		fakeNow = 5000 + 20 * 60 - 1
		got = walkIn(p, gate)
		T.check(not inFight(p) and got[1] and got[1].text == "You beat the boss! Come back in 0:01.", "closed gate: 1 s left: closed", said(got))
		walkOut(p)
		fakeNow = 5000 + 20 * 60
		got = walkIn(p, gate)
		T.check(inFight(p), "closed gate: at 0 the gate is open again", said(got))
	end)

	------------------------------------------------------------------------------------------------
	-- waiting in the gate for the clock (review round 1): taken in at 0 by itself, once, nothing said before
	S.hc_raid_closed_wait = scenario("hc_raid_closed_wait", function(add, bs, gate)
		local data = DS()
		local OPEN_AT = 5000 + 20 * 60
		local p = add(newPlayer("ClosedWait", 10))
		local friend = add(newPlayer("ClosedWaitF", 10))
		toArena(friend, -6, 0)
		win(p, bs)
		-- p is closed again until OPEN_AT and walks into the gate with `left` seconds to go
		local function waitIn(left)
			bs.LeaveRaid(p)
			advance(RETURN_DELAY)
			clearClosures()
			walkOut(p)
			data.GetProfile(p).Battle.RaidRewardAt = 5000
			fakeNow = OPEN_AT - left
			return walkIn(p, gate)
		end

		local got = waitIn(2)
		T.check(not inFight(p) and #got == 1 and got[1].text == "You beat the boss! Come back in 0:02.", "closed wait: 2 s left: out, told once", said(got))
		local mark = K.logSize()
		fakeNow = OPEN_AT - 1
		advance(1)
		T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: 1 s left: still out, nothing more said", said(toasts(p, mark)))
		fakeNow = OPEN_AT
		advance(0.5)
		local id = p:GetAttribute("InBattle")
		T.check(id ~= nil and bs.GetRaidStatus().Fights.Starter ~= nil, "closed wait: at 0 the gate takes in who waits there, by itself, within half a second")
		T.check(#toasts(p, mark, "beat the boss") == 0 and #toasts(p, mark, "back in") == 0, "closed wait: ...with no word before it", said(toasts(p, mark)))

		-- once: a fight that ends with the player still standing in the gate opens no other one
		if id then
			Mock.Teleport(p, gate.CFrame)
			advance(0.6)
			bs.LeaveRaid(p)
			Mock.Teleport(p, gate.CFrame)
			mark = K.logSize()
			for _ = 1, 12 do
				advance(0.5)
				Mock.Teleport(p, gate.CFrame)
			end
			T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: ...once: after that fight the gate waits for a step out, as before", said(toasts(p, mark)))
		end

		-- fought and won while standing in the gate (it lies inside the fight area), still there when the next clock ends: no loop of
		-- fights while nobody plays, only a walk-in arms the wait
		waitIn(1)
		fakeNow = OPEN_AT
		advance(0.5)
		id = p:GetAttribute("InBattle")
		if T.check(id ~= nil, "closed wait: (setup) taken in again after a new walk-in") then
			Mock.Teleport(p, gate.CFrame)
			advance(0.6)
			killBoss(id, p)
			advance(RETURN_DELAY + 1)
			clearClosures()
			Mock.Teleport(p, gate.CFrame)
			T.eq(data.GetBattle(p).RaidRewardAt, OPEN_AT, "closed wait: (setup) that fight is won: a new clock")
			mark = K.logSize()
			fakeNow = OPEN_AT + 1200
			advance(5)
			T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: a winner who fought in the gate and never left it is not taken in when the next clock ends (no loop)", said(toasts(p, mark)))
		end

		-- stepped out in time: never pulled in
		waitIn(2)
		walkOut(p)
		mark = K.logSize()
		fakeNow = OPEN_AT + 5
		advance(3)
		T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: who stepped out before 0 is not pulled in", said(toasts(p, mark)))
		-- (the step out and the end of the clock between two looks of the server)
		waitIn(2)
		fakeNow = OPEN_AT
		toArena(p, 2, 0)
		advance(3)
		T.check(not inFight(p), "closed wait: ...nor who steps out as it ends")
		-- a new character stands elsewhere
		waitIn(2)
		p:LoadCharacter()
		advance(0.5)
		fakeNow = OPEN_AT
		advance(3)
		T.check(not inFight(p), "closed wait: ...nor after a respawn")

		-- a clock that moves while they wait (another server's win merged in late): on to its new end, still silent
		waitIn(2)
		data.MutateBattle(p, function(rec)
			rec.RaidRewardAt = 5100
		end)
		mark = K.logSize()
		fakeNow = OPEN_AT + 1
		advance(1)
		T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: a later stamp that arrives while they wait keeps them out", said(toasts(p, mark)))
		fakeNow = OPEN_AT + 100
		advance(0.5)
		T.check(inFight(p), "closed wait: ...until its own end")
		-- the record cannot be read at 0: neither in nor told, then in
		waitIn(2)
		local real = data.GetBattle
		data.GetBattle = function()
			return nil
		end
		mark = K.logSize()
		fakeNow = OPEN_AT
		advance(1)
		data.GetBattle = real
		T.check(not inFight(p) and #toasts(p, mark) == 0, "closed wait: no record to read at 0: not in, nothing said", said(toasts(p, mark)))
		advance(0.5)
		T.check(inFight(p), "closed wait: ...in when it can be read")

		-- the boss is away at 0 (its own 60 s): that refusal, once, and then as every refusal: a step out before the next try
		waitIn(2)
		svcState().raidClosed.Starter = os.clock() + 8
		mark = K.logSize()
		fakeNow = OPEN_AT
		advance(4)
		got = toasts(p, mark)
		T.check(not inFight(p) and #got == 1 and got[1].text:find("is back in %d+ s$") ~= nil and got[1].kind == "bad", "closed wait: the boss away at 0: its own refusal, once", said(got))
		advance(8)
		T.check(not inFight(p) and #toasts(p, mark) == 1, "closed wait: ...and no try after it without a step out", said(toasts(p, mark)))
		-- the other refusals never wait: a player without a clock in front of a boss that is away
		clearClosures()
		svcState().raidClosed.Starter = os.clock() + 4
		mark = K.logSize()
		got = walkIn(friend, gate)
		T.check(not inFight(friend) and #got == 1, "closed wait: (setup) the friend finds the boss away", said(got))
		advance(8)
		T.check(not inFight(friend) and #toasts(friend, mark) == 1, "closed wait: every other refusal is as before: standing there does not try again", said(toasts(friend, mark)))

		-- a friend's running fight: at 0 the one who waits joins it
		clearClosures()
		waitIn(2)
		walkOut(friend)
		walkIn(friend, gate)
		T.check(inFight(friend) and not inFight(p), "closed wait: (setup) the friend fights, the winner waits")
		fakeNow = OPEN_AT
		advance(0.6)
		T.check(p:GetAttribute("InBattle") ~= nil and p:GetAttribute("InBattle") == friend:GetAttribute("InBattle"), "closed wait: at 0 they join the friend's fight", tostring(p:GetAttribute("InBattle")))
	end)

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_ways = scenario("hc_raid_closed_ways", function(add, bs, gate)
		local rq = K.remoteFolder():FindFirstChild("BattleRequest")
		local p = add(newPlayer("ClosedWays", 10))
		local friend = add(newPlayer("ClosedWaysF", 90))
		win(p, bs)
		fakeNow = 5060
		Mock.Teleport(p, gate.CFrame * CFrame.new(0, 3, -6))
		advance(1.1)
		for _, tier in ipairs({ "Mid", "High", "Max" }) do
			local mark = K.logSize()
			Mock.FromClient(rq, p, "RaidDare", tier)
			advance(1.2)
			local got = toasts(p, mark)
			T.check(not inFight(p) and bs.GetRaidStatus().Fights[tier] == nil, "closed ways: a dare of " .. tier .. " at the gate starts nothing")
			T.check(#got == 1 and got[1].text == "You beat the boss! Come back in 19:00." and got[1].kind == "info", "closed ways: ...one toast with the time left (" .. tier .. ")", said(got))
			bs.LeaveRaid(p)
			Mock.Teleport(p, gate.CFrame * CFrame.new(0, 3, -6))
			advance(3)
		end
		-- a hacked client: junk and spam on every raid word of the remote
		local mark = K.logSize()
		local junk = { "Max", "Starter", "max", 3, {}, 0 / 0, true, "Mid" }
		for i = 1, 60 do
			Mock.FromClient(rq, p, "RaidDare", junk[i % 8 + 1])
			Mock.FromClient(rq, p, "LeaveRaid", i)
			Mock.FromClient(rq, p, "EnterRaid", "Starter")
			Mock.FromClient(rq, p, "Raid", "Max")
			advance(0.05)
		end
		advance(1.2)
		for _, tier in ipairs({ "Mid", "Max" }) do
			Mock.FromClient(rq, p, "RaidDare", tier)
			advance(1.2)
		end
		T.check(not inFight(p) and next(bs.GetRaidStatus().Fights) == nil, "closed ways: 240 spammed and junk requests in 3 s start nothing")
		T.check(#toasts(p, mark, "beat the boss") <= 6, "closed ways: ...at most one toast a second", said(toasts(p, mark, "beat the boss")))
		T.eq(DS().GetBattle(p).RaidRewardAt, 5000, "closed ways: ...and the clock stands where it was")
		-- the one server function every way goes through, for every tier
		for _, tier in ipairs({ false, "Starter", "Mid", "High", "Max" }) do
			local ok, why = bs.EnterRaid(p, tier or nil)
			T.check(ok == false and not inFight(p), "closed ways: EnterRaid(" .. tostring(tier or nil) .. ") is refused", tostring(why))
			bs.LeaveRaid(p)
			toArena(p, 2, 0)
		end
		-- a stronger team is another tier, not another clock
		setTeam(p, 60, { "cloudy_dragon", "pebble_pup", "honey_bunny" })
		T.eq((bs.RaidTierFor(p)), "High", "closed ways: (setup) the winner's team is High now")
		walkOut(p)
		walkIn(p, gate)
		T.check(not inFight(p), "closed ways: another team, another tier: still closed")
		bs.LeaveRaid(p)
		walkOut(p)
		-- a new character
		p:LoadCharacter()
		advance(1)
		walkIn(p, gate)
		T.check(not inFight(p), "closed ways: after a respawn: still closed")
		bs.LeaveRaid(p)
		walkOut(p)
		-- a friend's running fight: no way in, but the stands show it
		toArena(friend, -4, 0)
		local okF, idF = bs.EnterRaid(friend)
		T.check(okF == true and bs.GetRaidStatus().FloorTier == "Max", "closed ways: (setup) a friend fights on the floor", tostring(idF))
		mark = K.logSize()
		Mock.Teleport(p, arenaInfo().Floor.CFrame * CFrame.new(0, 12, -100))
		advance(1.5)
		local start = lastMsg(p, "Start", mark)
		T.check(start ~= nil and start.Spectator == true and start.BattleId == idF, "closed ways: a closed player still watches the friend's fight", tostring(start and start.BattleId))
		Mock.Teleport(p, gate.CFrame * CFrame.new(0, 3, -6))
		advance(1.2)
		Mock.FromClient(rq, p, "RaidDare", "Max")
		advance(0.2)
		local fight = bs.GetRaidStatus().Fights.Max
		T.check(not inFight(p) and fight ~= nil and fight.Players == 1, "closed ways: ...and cannot dare into it")
	end)

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_never = scenario("hc_raid_closed_never", function(add, bs, gate)
		local p = add(newPlayer("ClosedNever", 10))
		local function again(what)
			advance(RETURN_DELAY)
			walkOut(p)
			clearClosures()
			local got = walkIn(p, gate)
			T.check(inFight(p) and DS().GetBattle(p).RaidRewardAt == 0, "closed never: " .. what .. ": the gate is open", said(got))
			return p:GetAttribute("InBattle")
		end
		local id = again("a new player")
		hit(battleOf(id), p)
		battleOf(id).Sim:Command(p.UserId, "Forfeit") -- lives 0 = the team is wiped
		advance(0.3)
		id = again("after a wipe")
		hit(battleOf(id), p)
		bs.LeaveRaid(p)
		advance(0.3)
		id = again("after LEAVE with damage done")
		hit(battleOf(id), p)
		bs.EndRaids("Timeout")
		advance(0.3)
		T.check(DS().GetBattle(p).RaidLossAt > 0, "closed never: (the loss clock runs)")
		id = again("after the time ran out, the loss clock running")
		hit(battleOf(id), p)
		toArena(p, 2, 0) -- (the forum: solid ground outside the fight area)
		advance(8)
		T.check(not inFight(p), "closed never: (setup) out of the fight area = out of the raid")
		id = again("after running out of the fight area")
		-- the boss falls, but this player never hit it: no win of theirs
		battleOf(id).Sim.teamByOwner[p.UserId].damage = 0
		killBoss(id)
		id = again("after a boss kill without one hit (no reward)")
		-- two in one fight: the one who hit wins and is closed, the idle one is not
		local idle = add(newPlayer("ClosedIdle", 10))
		walkIn(idle, gate)
		T.check(idle:GetAttribute("InBattle") == id, "closed never: (setup) two in one fight")
		battleOf(id).Sim.teamByOwner[idle.UserId].damage = 0
		killBoss(id, p)
		advance(RETURN_DELAY + 1)
		clearClosures()
		T.check(DS().GetBattle(p).RaidRewardAt == 5000 and DS().GetBattle(idle).RaidRewardAt == 0, "closed never: one fight, two clocks")
		walkOut(p)
		walkOut(idle)
		walkIn(p, gate)
		walkIn(idle, gate)
		T.check(not inFight(p) and inFight(idle), "closed never: ...the winner is closed, the idle one is not")
		-- leaving the game in a fight
		local quit = newPlayer("ClosedQuit", 10, 986900)
		walkIn(quit, gate)
		T.check(inFight(quit), "closed never: (setup) a third one fights")
		hit(battleOf(quit:GetAttribute("InBattle")), quit)
		K.removePlayers({ quit })
		bs.EndRaids("Ended") -- (nobody comes back into the fight they left; the next one is theirs)
		advance(1)
		clearClosures()
		quit = add(Mock.AddPlayer("ClosedQuitB", 986900))
		advance(1)
		toArena(quit, 5, 0)
		walkIn(quit, gate)
		T.check(inFight(quit), "closed never: leaving the game during a fight closes nothing")
	end)

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_hop = scenario("hc_raid_closed_hop", function(add, bs, gate)
		local data = DS()
		local userId = 986800
		local p = newPlayer("ClosedHop", 10, userId)
		win(p, bs)
		K.removePlayers({ p })
		advance(RETURN_DELAY + 1)
		fakeNow = 5600
		p = add(Mock.AddPlayer("ClosedHopB", userId))
		-- straight into the gate, before and while the save arrives
		local early = false
		for _ = 1, 20 do
			Mock.Teleport(p, gate.CFrame)
			advance(0.1)
			early = early or inFight(p)
		end
		T.check(not early, "closed hop: the first 2 s on the new server, standing in the gate: no fight")
		bs.LeaveRaid(p)
		walkOut(p)
		local got = walkIn(p, gate)
		T.check(not inFight(p) and got[1] and got[1].text == "You beat the boss! Come back in 10:00.", "closed hop: closed from the save on another server", said(got))
		bs.LeaveRaid(p)
		walkOut(p)

		-- the server's clock behind the one that stamped: never more than the limit
		fakeNow = 4000
		got = walkIn(p, gate)
		T.check(not inFight(p) and got[1] and got[1].text == "You beat the boss! Come back in 20:00.", "closed hop: a server clock behind says at most 20:00", said(got))
		bs.LeaveRaid(p)
		walkOut(p)

		-- the record cannot be read: closed (never open by accident), said as loading
		fakeNow = 9000
		local real = data.GetBattle
		data.GetBattle = function()
			return nil
		end
		local okRead, whyRead = bs.EnterRaid(p)
		data.GetBattle = real
		T.check(okRead == false and tostring(whyRead):find("still loading") ~= nil, "closed hop: no record to read: refused, not open", tostring(whyRead))
		bs.LeaveRaid(p)

		-- a stamp that arrives during a fight (a late merge of another server's win): this win pays nothing, the clock is not
		-- restarted, the raid opens when the first clock ends
		walkOut(p)
		walkIn(p, gate)
		local id = p:GetAttribute("InBattle")
		if not T.check(id ~= nil, "closed hop: (setup) the clock ran out, a new fight") then
			return
		end
		data.MutateBattle(p, function(rec)
			rec.RaidRewardAt = 8700
		end)
		local mark, tokens = K.logSize(), data.GetTokens(p)
		killBoss(id, p)
		local msg = lastMsg(p, "End", mark)
		T.check(msg and msg.Rewards and msg.Rewards.Tier == "Cooldown" and msg.Rewards.AgainIn == 900 and data.GetTokens(p) == tokens, "closed hop: a win while the clock runs pays nothing",
			msg and msg.Rewards and tostring(msg.Rewards.Tier))
		T.eq(data.GetBattle(p).RaidRewardAt, 8700, "closed hop: ...and does not restart the clock")
		advance(RETURN_DELAY + 1)
		clearClosures()
		walkOut(p)
		got = walkIn(p, gate)
		T.check(not inFight(p) and got[1] and got[1].text == "You beat the boss! Come back in 15:00.", "closed hop: ...the raid is closed for the rest of that clock", said(got))
		bs.LeaveRaid(p)
		walkOut(p)
		fakeNow = 8700 + 1200
		walkIn(p, gate)
		T.check(inFight(p), "closed hop: ...and open when it ends")
	end)

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_keeps = scenario("hc_raid_closed_keeps", function(add, bs, gate)
		local catalog, data = BC(), DS()
		local tut, steps = req("server/Services/TutorialService"), req("shared/TutorialSteps")
		T.eq(bs.PayRaidRewards, true, "closed keeps: BattleService pays the raids itself (the win clock is stamped by its payer: the rule needs this default)")
		local p = add(newPlayer("ClosedKeeps", 10))
		local other = add(newPlayer("ClosedKeepsO", 10))
		toArena(p, 2, 0)
		local _, id = bs.EnterRaid(p)
		killBoss(id, p)
		-- the boss's own 60 s, for everybody; the winner hears their own clock
		toArena(other, -4, 0)
		local got = walkIn(other, gate)
		T.check(not inFight(other) and got[1] and got[1].text:find("is back in %d+ s$") ~= nil and got[1].kind == "bad", "closed keeps: the others hear the boss's 60 s return as before", said(got))
		walkOut(p)
		walkOut(p)
		got = walkIn(p, gate)
		T.check(got[1] and got[1].text:find(CLOSED) ~= nil, "closed keeps: ...the winner their own clock", said(got))
		advance(61)
		walkOut(other)
		walkIn(other, gate)
		T.check(inFight(other), "closed keeps: ...after it the others fight again")
		bs.LeaveRaid(other)
		advance(0.3)
		-- the rotation
		local now = bs.GetRaidStatus().BossId
		local nextBoss = catalog.BossOrder[1] == now and catalog.BossOrder[2] or catalog.BossOrder[1]
		T.check(bs.SetRaidBoss(nextBoss) == true and bs.GetRaidStatus().BossId == nextBoss, "closed keeps: the boss still rotates")
		walkOut(p)
		walkIn(p, gate)
		T.check(not inFight(p), "closed keeps: ...a new boss does not open the winner's raid (one clock, all bosses)")
		bs.LeaveRaid(p)
		walkOut(p)
		bs.SetRaidBoss(now)
		-- the next win after the clock, on Double Rewards
		fakeNow = 5000 + 1200
		bs.SetDoubleRewards(true, 600)
		local rw = win(p, bs)
		T.check(rw.Tier == "Gold" and rw.Double == true and rw.Tokens == 400 and data.GetBattle(p).RaidRewardAt == 6200, "closed keeps: a win after the clock pays, doubled, and starts it again",
			tostring(rw.Tier) .. " " .. tostring(rw.Tokens))
		bs.SetDoubleRewards(nil)
		walkIn(p, gate)
		T.check(not inFight(p), "closed keeps: ...and closes the raid again")
		bs.LeaveRaid(p)
		walkOut(p)
		-- the tutorial's raid step with a closed raid (a replay): a raid in the record passes it by itself, no gate needed
		data.SetTutorial(p, { Step = steps.IndexOf.raid, Done = true, Gifted = true })
		tut.Reload(p)
		advance(1.5)
		local st = tut.GetState(p)
		T.check(st ~= nil and st.Id ~= "raid" and steps.IndexOf[st.Id] ~= nil and steps.IndexOf[st.Id] > steps.IndexOf.raid and not inFight(p),
			"closed keeps: the tutorial's raid step never waits for a closed player", st and tostring(st.Id))
	end)

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_dev = scenario("hc_raid_closed_dev", function(add, bs, gate)
		local data, dev, Config = DS(), req("server/Services/DevService"), req("shared/Config")
		if not T.check(dev ~= nil and type(dev.Run) == "function", "closed dev: (setup) DevService") then
			return
		end
		local admins, creator, creatorType = Config.Dev.Admins, game.CreatorId, game.CreatorType
		local studio = Mock.Options.Studio
		local ok, err = pcall(function()
			Mock.Options.Studio = false -- a live server: only the owner and the Admins are developers
			game.CreatorId = 31337
			local userId = 986700
			local p = newPlayer("ClosedDev", 10, userId)
			local other = add(newPlayer("ClosedDevO", 10))
			win(p, bs)
			win(other, bs)
			fakeNow = 5300
			advance(0.6)
			if not T.check(dev.IsAllowed(p) == false, "closed dev: (setup) a normal player") then
				return
			end
			local okNo = dev.Run(p, "raid", "open", "smoke")
			T.check(okNo == false and data.GetBattle(p).RaidRewardAt == 5000, "closed dev: /raid open from a normal player: refused, the clock stands")
			Config.Dev.Admins = { userId }
			advance(2.5)
			local okD, why = dev.Run(p, "raid", "open", "smoke")
			T.check(okD == true and data.GetBattle(p).RaidRewardAt == 0, "closed dev: /raid open from a developer clears their own win clock", tostring(why))
			T.eq(data.GetBattle(other).RaidRewardAt, 5000, "closed dev: ...nobody else's")
			walkOut(p)
			walkIn(p, gate)
			T.check(inFight(p), "closed dev: ...and the gate is open for them")
			bs.LeaveRaid(p)
			advance(RETURN_DELAY + 1)
			T.eq(data.Save(p), true, "closed dev: (a save)")
			K.removePlayers({ p })
			advance(1)
			p = add(Mock.AddPlayer("ClosedDevB", userId))
			advance(1)
			local rec = data.GetBattle(p)
			T.check(rec ~= nil and rec.RaidRewardAt == 0 and rec.Raids == 1, "closed dev: ...it stays open after a save and a rejoin, the rest of the record kept", rec and (rec.RaidRewardAt .. " / " .. rec.Raids))
			advance(2.5)
			dev.Run(p, "raid", "end", "smoke")
			local okL, whyL = dev.Run(p, "raid", "lava", "smoke")
			local okX, whyX = dev.Run(p, "raid", "zzz", "smoke")
			T.check(okL == true and okX == false, "closed dev: /raid <boss> and a wrong word as before", tostring(whyL) .. " / " .. tostring(whyX))
		end)
		Config.Dev.Admins, game.CreatorId, game.CreatorType, Mock.Options.Studio = admins, creator, creatorType, studio
		if not ok then
			error(err, 0)
		end
	end)

	return S
end

----------------------------------------------------------------------------------------------------
-- client half (the PC world and the phone world)
----------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local Players = game:GetService("Players")
	local CollectionService = game:GetService("CollectionService")
	local UIS = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")
	local lp = Players.LocalPlayer

	local function mod(name)
		if KC.M and KC.M[name] then
			return KC.M[name]
		end
		local inst = Mock.GetPath(ROOTS.client .. "/Controllers/" .. name)
		local ok, m = pcall(function()
			return inst and require(inst)
		end)
		return ok and m or nil
	end
	local function req(path)
		local inst = Mock.GetPath(ROOTS.client .. "/" .. path)
		local ok, m = pcall(function()
			return inst and require(inst)
		end)
		return ok and type(m) == "table" and m or nil
	end
	local function pg()
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end
	local function textAt(root, name)
		local d = find(root, name)
		return d and tostring(d.Text) or "(none)"
	end
	local function texts(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				out[#out + 1] = tostring(d.Text)
			end
		end
		return table.concat(out, " | ")
	end
	local function scaleOf(obj)
		local k = 1
		while obj do
			local s = obj:FindFirstChildOfClass("UIScale")
			k = k * (s and s.Scale or 1)
			obj = obj.Parent
		end
		return k
	end
	-- a label's whole text on one line inside its box, by the renderer's own font widths
	local function whole(label)
		if not label then
			return false, "no label"
		end
		local k = scaleOf(label)
		local w = SmokeCommon.RealWidth(label.Text, label.TextSize * k, label.Font, true) or label.TextBounds.X
		return w <= label.AbsoluteSize.X + 0.5, fmt("'%s' %.1f px in %.1f", label.Text, w, label.AbsoluteSize.X)
	end
	local TEAMS = {
		Starter = { ember_phoenix = 5, biscuit_bear = 3, sunbeam_bear = 1 },
		Mid = { ember_phoenix = 30, biscuit_bear = 20, sunbeam_bear = 10 },
		Max = { ember_phoenix = 90, biscuit_bear = 20, sunbeam_bear = 10 },
	}
	local function sync(team, stamp)
		local owned, levels, keys, discovered = {}, {}, {}, {}
		for key, level in pairs(TEAMS[team]) do
			owned[key], levels[key], discovered[key] = 1, { Level = level, Xp = 0 }, true
			keys[#keys + 1] = key
		end
		table.sort(keys)
		KC.toClient("ProfileSync", {
			Tokens = 900, Pets = owned, Equipped = keys, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered, IndexClaimed = {}, Tutorial = { Step = 1000, Done = true, Gifted = true }, Cash = 0, Gems = 0,
			Home = { Level = 5, Prestige = 0, Stations = {}, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = {}, Hybrids = {}, PetLevels = levels,
			Teams = { Presets = { keys, {}, {} }, Active = 1, Slots = 3, Busy = {} },
			Battle = { Trophies = 1, TrialBest = 0, TrialCleared = {}, Raids = 0, RaidBestDamage = 0, PvPWins = 0, PvPLosses = 0, EventPets = {}, RaidRewardAt = stamp or 0 },
			PetGrowth = {}, Ring = { Best = 0, Runs = 0 },
		})
		KC.advance(0.3)
	end
	local function pushArena(extra)
		local raid = { BossId = "frost_wyrm", Name = "Frost Wyrm", Active = false, FloorHiddenIn = 0, Fights = {}, Closed = {}, NextBossIn = 300 }
		for k, v in pairs(extra or {}) do
			raid[k] = v
		end
		KC.toClient("ArenaState", { Raid = raid, Double = { Active = false }, Leaderboard = {} })
		KC.advance(0.3)
	end
	local function serverNow()
		return math.floor(Workspace:GetServerTimeNow())
	end
	local function clockIn(text)
		local m, s = tostring(text):match("(%d+):(%d%d)")
		return m and tonumber(m) * 60 + tonumber(s) or -1
	end
	-- a gate far away from everything
	local function atGate(label, fn)
		local RG, AC = mod("RaidGateController"), mod("ArenaController")
		if not T.check(RG ~= nil and AC ~= nil, label .. ": (setup) the controllers load") then
			return
		end
		pcall(RG.Init)
		pcall(AC.Init)
		local gate = Instance.new("Part")
		gate.Name, gate.Anchored, gate.CanCollide = "RaidGate", true, false
		gate.Size, gate.CFrame = Vector3.new(11, 8, 8), CFrame.new(7000, 200, 7000)
		CollectionService:AddTag(gate, "NC_RaidGate")
		gate.Parent = Workspace
		lp:SetAttribute("InBattle", nil)
		pushArena()
		local ok, err = pcall(fn, RG, AC)
		pcall(RG.Close)
		pcall(AC.Close)
		sync("Mid")
		KC.toClient("ArenaState", { Double = { Active = false }, Leaderboard = {} })
		gate:Destroy()
		KC.advance(0.5)
		pcall(RG.Refresh)
		T.check(ok, label .. " ran without errors", tostring(err))
		KC.flushErrors(label)
	end

	------------------------------------------------------------------------------------------------
	S.hc_raid_closed_tag = guarded("hc_raid_closed_tag", function()
		atGate("hc_raid_closed_tag", function(RG, AC)
			sync("Mid", serverNow() - 28)
			KC.advance(1.1)
			local tag = find(Workspace, "RaidGateTag")
			if not T.check(tag ~= nil, "closed tag: (setup) the gate's tag") then
				return
			end
			local l1, l2, l3 = find(tag, "Line1"), find(tag, "Line2"), find(tag, "Line3")
			T.check(l1.Text:find("Frost Wyrm", 1, true) ~= nil and l2.Text == "You beat the boss!" and l3.Text:find("^Come back in 19:%d%d$") ~= nil, "closed tag: the gate says why and when", texts(tag))
			T.check(not texts(tag):find("Walk through", 1, true) and not texts(tag):find("Rewards", 1, true), "closed tag: ...and does not call me in", texts(tag))
			local was = clockIn(l3.Text)
			KC.advance(3)
			local is = clockIn(l3.Text)
			T.check(was > 0 and was - is >= 2 and was - is <= 4, "closed tag: the clock runs", fmt("%d -> %d", was, is))
			local ok2, how2 = whole(l2)
			local ok3, how3 = whole(l3)
			T.check(ok2 and ok3, "closed tag: both lines whole", how2 .. " / " .. how3)
			-- the boss's own 60 s is not my clock
			pushArena({ Closed = { Mid = 42 } })
			T.check(l3.Text:find("^Come back in") ~= nil, "closed tag: my clock goes before the boss's 60 s", l3.Text)
			pushArena()
			-- a device clock an hour wrong
			local realTime = os.time
			for _, off in ipairs({ 3600, -3600 }) do
				local before = clockIn(l3.Text)
				os.time = function(t)
					return t and realTime(t) or realTime() + off
				end
				KC.advance(1.1)
				local seen = clockIn(l3.Text)
				os.time = realTime
				T.check(before > 0 and before - seen >= 0 and before - seen <= 3, fmt("closed tag: a device clock %d s off changes nothing", off), fmt("%d -> %s", before, l3.Text))
			end
			-- the Raid page
			AC.OpenArena("Raid")
			KC.advance(0.6)
			local win = find(pg(), "Window_Arena")
			local card = find(win, "Boss")
			local reward, line, state = find(win, "RewardLine"), card and card:FindFirstChild("Line"), find(card, "State")
			if not T.check(reward ~= nil and line ~= nil and state ~= nil, "closed tag: (setup) the Raid page") then
				return
			end
			T.check(reward.Text:find("^You beat the boss! Come back in 19:%d%d$") ~= nil, "closed tag: the Raid page shows the same clock", reward.Text)
			T.check(line.Text == "You can still watch the fights from the stands.", "closed tag: ...and what I can do meanwhile, not 'walk through'", line.Text)
			T.check(state.Text == "CLOSED", "closed tag: ...the chip says CLOSED", state.Text)
			-- the boss rotates while I wait: the chip stands beside a boss I never fought
			pushArena({ BossId = "lava_golem", Name = "Lava Golem" })
			T.check(texts(card):upper():find("LAVA GOLEM", 1, true) ~= nil, "closed tag: (setup) another boss on the page", texts(card))
			T.check(state.Text == "CLOSED" and not texts(card):find("BEATEN", 1, true), "closed tag: ...the chip never calls a boss I did not fight beaten", state.Text)
			pushArena()
			was = clockIn(reward.Text)
			KC.advance(2)
			is = clockIn(reward.Text)
			T.check(is >= 0 and is < was, "closed tag: ...live", fmt("%d -> %d", was, is))
			pushArena({ Fights = { Mid = { Tier = "Mid", Floor = true, Players = 2, Hp = 5, MaxHp = 10, EndsIn = 100 } }, Active = true, FloorTier = "Mid" })
			KC.advance(0.4)
			T.check(state.Text == "LIVE" and line.Text:find("watch", 1, true) ~= nil, "closed tag: friends fighting on my tier: LIVE, to watch", state.Text .. " / " .. line.Text)
			pushArena()
			-- a stamp ahead of the server time this client reads (the server caps its own words the same way): never more than 20:00
			sync("Mid", serverNow() + 600)
			KC.advance(1.1)
			tag = find(Workspace, "RaidGateTag")
			T.eq(RG.WinIn(), 1200, "closed tag: a stamp 10 minutes ahead: 20:00 left, never more")
			T.check(textAt(tag, "Line3") == "Come back in 20:00" and reward.Text == "You beat the boss! Come back in 20:00", "closed tag: ...on the tag and on the Raid page", textAt(tag, "Line3") .. " / " .. reward.Text)
			-- it opens by itself, with nothing new from the server
			sync("Mid", serverNow() - 1200 + 4)
			KC.advance(0.6)
			T.check(reward.Text:find("Come back in 0:0", 1, true) ~= nil, "closed tag: (a few seconds left)", reward.Text)
			KC.advance(5)
			T.check(reward.Text == "Rewards ready" and line.Text:find("^Walk through") ~= nil and state.Text == "WAITING", "closed tag: at 0 the page is as before", reward.Text .. " / " .. state.Text)
			tag = find(Workspace, "RaidGateTag")
			T.check(textAt(tag, "Line2") == "Rewards ready" and textAt(tag, "Line3") == "Walk through to fight", "closed tag: ...and the gate calls me in again", texts(tag))
		end)
	end)

	------------------------------------------------------------------------------------------------
	-- the panel's rows as laid out (from the panel's corner)
	local function rowBoxes(win)
		local out, base = {}, win.AbsolutePosition
		for _, id in ipairs({ "Mid", "High", "Max" }) do
			local r = find(win, "Row_" .. id)
			if r then
				out[#out + 1] = fmt("%s %.0f,%.0f %.0fx%.0f", id, r.AbsolutePosition.X - base.X, r.AbsolutePosition.Y - base.Y, r.AbsoluteSize.X, r.AbsoluteSize.Y)
			end
		end
		return table.concat(out, "; ")
	end
	local function off(button)
		return button ~= nil and button:GetAttribute("Disabled") == true
	end
	local function panelCase(RG, w, h, team)
		local tag = fmt("closed panel %dx%d %s", w, h, team)
		sync(team)
		RG.OpenDare()
		KC.advance(0.6)
		local win = find(pg(), "Dare")
		local open = rowBoxes(win)
		T.check(textAt(win, "Dare_Max") == "Dare" and not off(find(win, "Dare_Max")), tag .. ": (open) Dare")
		-- the clock starts while the panel is open
		sync(team, serverNow() - 28)
		KC.advance(1.1)
		local line = find(win, "ClosedLine")
		T.check(line ~= nil and KC.isShown(line) and line.Text:find("^You beat the boss! Come back in 19:%d%d$") ~= nil, tag .. ": the clock line shows", line and line.Text or "none")
		local okW, how = whole(line)
		T.check(okW, tag .. ": ...whole on one line", how)
		T.eq(rowBoxes(win), open, tag .. ": the rows stand where they stood")
		for _, id in ipairs(team == "Starter" and { "Mid", "High", "Max" } or { "High", "Max" }) do
			local button = find(win, "Dare_" .. id)
			T.check(off(button) and button.Text:find("^19:%d%d$") ~= nil, tag .. ": " .. id .. "'s block shows the clock, switched off", button and button.Text)
		end
		local was = clockIn(textAt(win, "Dare_Max"))
		KC.advance(2.1)
		local a, b = clockIn(textAt(win, "Dare_Max")), clockIn(textAt(win, "ClosedLine"))
		T.check(a > 0 and a < was and a == b, tag .. ": ...both live, the same", fmt("%d -> %d / %d", was, a, b))
		local mark = #Mock.RemoteLog
		Mock.Click(find(win, "Dare_Max"))
		KC.advance(0.3)
		local sent = 0
		for _, c in ipairs(KC.serverCalls("BattleRequest", mark)) do
			sent = sent + (c.args[1] == "RaidDare" and 1 or 0)
		end
		T.check(sent == 0 and RG.IsOpen(), tag .. ": a tap on it sends nothing and leaves the panel open", tostring(sent))
		if not RG.IsOpen() then
			RG.OpenDare()
		end
		-- it opens by itself at 0
		sync(team, serverNow() - 1200 + 2)
		KC.advance(3.2)
		T.check(find(win, "ClosedLine") == nil and textAt(win, "Dare_Max") == "Dare" and not off(find(win, "Dare_Max")), tag .. ": at 0 the dares are open again by themselves", textAt(win, "Dare_Max"))
		T.eq(rowBoxes(win), open, tag .. ": ...the rows as before")
		sync(team, serverNow() + 600)
		KC.advance(1.1)
		T.check(textAt(win, "Dare_Max") == "20:00" and textAt(win, "ClosedLine") == "You beat the boss! Come back in 20:00", tag .. ": a stamp ahead of my clock: 20:00, never more", textAt(win, "Dare_Max"))
		RG.Close()
		KC.advance(0.4)
		-- closed, the panel measures nothing (its rows are decided at the next open)
		local kit = req("UI/NeonKit")
		local real, asked = kit and kit.SideRect, 0
		if T.check(type(real) == "function", tag .. ": (setup) NeonKit.SideRect") then
			kit.SideRect = function(...)
				asked = asked + 1
				return real(...)
			end
			KC.advance(2)
			local shut = asked
			RG.OpenDare()
			KC.advance(1)
			kit.SideRect = real
			T.check(shut == 0 and asked > 0, tag .. ": the closed panel does no layout work, the open one does", fmt("%d closed, %d after", shut, asked))
			RG.Close()
			KC.advance(0.4)
		end
	end
	local function panel(label, sizes)
		atGate(label, function(RG)
			local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
			local ok, err = pcall(function()
				for _, size in ipairs(sizes) do
					local touch = size[3] == true
					UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
					Mock.SetViewport(size[1], size[2])
					KC.advance(1)
					panelCase(RG, size[1], size[2], "Starter")
					panelCase(RG, size[1], size[2], "Mid")
					sync("Max", serverNow() - 28)
					RG.OpenDare()
					KC.advance(0.5)
					local win = find(pg(), "Dare")
					T.check(textAt(win, "ClosedLine"):find("Come back in 19:", 1, true) ~= nil, fmt("closed panel %dx%d Max: the top team (no tier to dare) sees the clock too", size[1], size[2]), texts(win))
					RG.Close()
					KC.advance(0.4)
				end
			end)
			UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
			Mock.SetViewport(old[1], old[2])
			KC.advance(0.6)
			if not ok then
				error(err, 0)
			end
		end)
	end
	S.hc_raid_closed_panel = guarded("hc_raid_closed_panel", function()
		panel("hc_raid_closed_panel", { { 1280, 720 }, { 1920, 1080 } })
	end)
	S.hc_raid_closed_panel_phone = guarded("hc_raid_closed_panel_phone", function()
		panel("hc_raid_closed_panel_phone", { { 844, 390, true }, { 640, 360, true }, { 568, 320, true }, { 390, 844, true }, { 360, 640, true } })
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
