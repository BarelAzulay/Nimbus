-- smoke_hc_chest.lua: the held-calls money lane `hc-chest` (.superpowers/held-calls/PLAN_hc-chest.md): the dungeon's boss
-- chest roll. Base: hc-cards 1e8d2afb. Both worlds load this file (ARGS.context picks the half); registered on its own
-- hc(...) line in tools/smoke.py. Server world only (no client half: the lane touches no client file).
--
--   hc_chest_never_replays  F15: the same leader on the same floor, any order of pad (Solo / a party's Start) and
--                           restart ("Again" / "Next") starts, a quiet server, a server restart in between: no chest
--                           ever starts its roll from a stream state an earlier chest used (identical state = identical
--                           roll), and no chest INPUT is used twice either (a "Next" that kept the ended run's inputs
--                           rolls a known neighbour: fix round 1); no chest of the ten runs (party and "Next" included)
--                           is the public formula run.Seed + slot * 7919. Each comparison can fail (made-up pairs).
--                           Fix round 2: in each of the ten runs one chest is opened the way a player does (standing
--                           at chest N, the DungeonRequest remote "Chest", N; N = 2, 3, 4 in turn), the rest through
--                           the auto pick; the picked roll is exactly that chest's own input, once, and is in every
--                           comparison above.
--                           Fix round 3: every one of the 40 chests (the auto pick too) rolls exactly run.ChestIn[slot],
--                           once; the PLUMBING of every real start: Chest.perm and Dg.begin wrapped call-through, each of
--                           the ten starts draws exactly four counter values in its own Dg.begin, its run's inputs are
--                           Chest.perm(counter before + slot) in order, and the permutation is called nowhere else (what
--                           real runs get, not only Dg.chestInput on made-up runs: a start that draws again or takes a
--                           formula is red). The other members' chests count as opened after the harvest (a fifth slot
--                           past CHEST_SLOTS is unreachable in a real party).
--   hc_chest_secret         the chest roll cannot be computed from what a client sees: (a) two fresh servers with the
--                           same public values (leader, run counter, floor, pad and "Again") roll different inputs in
--                           every slot; (b) no opened chest's input is the public formula run.Seed + slot * 7919;
--                           (c) no attribute / Value outside ServerStorage + ServerScriptService and no remote payload
--                           holds a chest input, scanned WHILE each run lives (in the hall, in the alcove before a pick,
--                           after a pick) and after it; the four closed chests look alike to a client (no per-slot
--                           attribute, Value or text); both can fail (an input planted on a live chest part is found
--                           and makes it look different, every run); (d) the public values held fixed, 2000 fresh
--                           secrets give the catalog's odds (chi-square); (e) where the secret comes from: one server
--                           start makes a NEW engine-seeded generator (Random.new with no argument, never a seed: not
--                           the clock, not a constant) and draws a GUID; (f) its strength: 2000 servers started in the
--                           same mock second have >= 1990 distinct first inputs, and on one server 20 000 consecutive
--                           inputs have no constant step and independent neighbour kinds (lag 1 and lag 4, chi-square)
--                           Fix round 2: (c) the SECRET itself is looked for too: the six round keys (read through
--                           debug.getupvalue(Dg.chestInput): the module-local Chest table) at the same 16 live scans
--                           and right after a server start, the scan proven on a planted key; the chests still closed
--                           after the first pick look alike; a chest's looks include its children's classes and the
--                           parts' colour, material, transparency, size and the lights' settings; (e) both sources
--                           reach the keys: the GUID held to one constant, 2000 starts in one mock second still give
--                           >= 1990 distinct first inputs (the generator alone carries the secret); the generator held
--                           to one fixed seed, 200 starts give >= 199 (the GUID alone moves the keys); both held, one
--                           input (nothing else, not the clock, is in the secret); a start makes one generator and
--                           draws >= 6 integers from it; (f) 40 000 consecutive inputs of one server (past the
--                           counter's low-half wrap at 32 768) are all distinct integers in [0, 2^30)
--                           Fix round 3: (c) a player who JOINS after a server start is sent nothing with a key; (e) all
--                           six draws reach the inputs (the GUID held, the generator scripted: changing draw i alone,
--                           i = 1..6, changes the first four inputs) and all six keys are used (changing key i alone
--                           changes >= 900 of the inputs of counters 1..1000)
--   hc_chest_view           (fix round 2) non-interference: three fresh servers with the same public values (leader,
--                           run id, run seed, floor) and other chest secrets, the run's inputs pinned to other KINDS on
--                           server 1 than on servers 2 and 3 (slot 1 Cash on all three). Everything a client can read
--                           (every instance outside ServerStorage / ServerScriptService: that it exists, its attributes,
--                           a list of properties; every remote payload since the run's start) is equal in the hall, in
--                           the alcove before a pick and after the player picks chest 1 (the chests still closed hold
--                           other kinds). A leak of an input, a kind, a roll or the keys in ANY form is a difference.
--                           Masked (they move with the clock or the wallet, never with a chest): the wallet and the
--                           run counters, MeshLibrary status, the event board's clocks, the ArenaState broadcasts and
--                           the DailyState pushes. The comparison can fail (a light under one chest, an attribute on
--                           a closed chest after the pick). The Chest message holds exactly Kind, Amount, Slot.
--                           Fix round 3: a PARTY of two on every server; a fourth comparison after the leader leaves the
--                           alcove (its End message) while the mate still owes a chest; the world view adds every
--                           instance's CollectionService tags and, under a ChestBox, its CFrame; the remote traffic is
--                           ATTRIBUTED by the call stack (a hook on the mock's remote log): only what DungeonService's own
--                           code sends is compared (DungeonState as sent but four run counters, Notify toasts as sent,
--                           digits kept; any other remote it makes send at once with numbers masked); every other
--                           service's traffic runs on its own clock (the leaderboard's 240 s push made fix round 2 red or
--                           green by where the mock clock stood) and is left out, counted. hc_chest_pin pins the
--                           dungeon's two FireClient sites. The pets' levels are set back before each server.
--   hc_chest_load           (fix round 2) what a REAL server holds: the DungeonService ModuleScript cloned and required
--                           fresh (the mock's require caches by instance), Random.new and GenerateGUID watched: the
--                           LOAD itself makes a generator from Random.new() with no argument and draws a GUID, and three
--                           fresh loads roll three different first inputs; fix round 3: right after each load nothing a
--                           client reads holds one of the keys THAT load drew (its own Chest table)
--   hc_chest_pin            (fix round 3) the secret's TEXT (a real server draws its secret once, at the load line, before
--                           Init and before any player; no dynamic check sees what happens to it there): the module-local
--                           Chest table and run.ChestIn are named only inside "local Chest = {" .. the end of
--                           Dg.chestInput; that block keeps its recorded bytes (1835 B, adler32 96876654); Dg.chestServerStart
--                           is called at two places (the lazy branch, the load line), Dg.chestInput at two (Dg.begin, the
--                           payer); DungeonService sends at exactly two FireClient sites (DungeonState, Notify), never
--                           FireAllClients. A legitimate edit of the block updates the record in the same, reviewed commit
--   hc_chest_odds          odds and amounts unchanged: (a) floors 1..7, 20 000 new inputs a floor from five fresh
--                           secrets against 20 000 base-formula inputs and the catalog's odds (kinds, chi-square), the
--                           roll 1..100 uniform, the same amounts per (floor, kind); (b) the payer pays exactly the
--                           catalog's drop of the input it used, the run's four inputs pinned to one Cash, one Tokens,
--                           one 2 Gems and one 5 Gems chest so every payout branch is paid (the comparison can fail:
--                           NC_HC_CHEST_TAMPER=pay reads the expected amount + 1); fix round 2: each Chest message
--                           holds exactly the keys Kind, Amount, Slot (the opened chest only: no peek at the others);
--                           fix round 3: (a) floors 3..7 pooled (100 000 inputs, chi-square df 3) so a one-in-eight cut
--                           of the best chest shows; (b) the same four pinned chests also PICKED BY HAND (standing at each,
--                           the remote): each pays exactly the catalog's drop, once, into the right wallet only
--   (hc-small3, the gate 4 minors; checks only, DungeonService untouched)
--   hc_chest_view_edge      hc_chest_view with a Double Rewards START placed inside the three servers' comparison (the
--                           gate 4 critic's clock phase 10703, red on the correct product): hc_chest_view runs any Double
--                           Rewards edge closer than X.DR_CLEAR past before it compares, and both check that Double
--                           Rewards is in one state at all twelve snapshots; (fix round 4) also entered less than 55 s before
--                           a Double Rewards start
--   hc_chest_member_floors  a MEMBER's chest (by hand, a second pick refused, the auto pick when leaving) and floors 1, 2
--                           and 5 (all chests before were floors 3 / 4 or made-up inputs): each roll is its run's own
--                           input of that chest, once, on its floor, paid to the picker only; the 12 inputs all differ,
--                           none the public formula; (fix round 4) Cash to the coin, with and without an income
--   hc_chest_props          the chests' own pieces read with a DERIVED property list (X.derived: the mock's class tables
--                           and the values written; X.PROPS stays the world view's list elsewhere, why: at X.derived);
--                           can fail: a property outside X.PROPS on chest 2 alone is seen by chestLooks and the view
--   hc_chest_pin also counts every form that reaches Dg.chestServerStart / Dg.chestInput (pcall(f), task.spawn(f), an
--                           alias, a method, a string key), with a can-fail line; (fix round 4) one-line functions too
-- The statistical legs (chi-square at p = 1e-4) read the mock's deterministic streams (Random.new() auto-seeds from a
-- counter and the mock clock; the mock GUID reads math.random), so their numbers depend on which scenarios ran before
-- and in what order; each list is repeatable. A red of one of those statistical legs on a new suite order is about 1 in
-- 10 000 a test: re-check it with another order before reading it as a fault. That figure is for the chi-square legs
-- only: hc_chest_view is not statistical. In fix round 2 it compared other services' clocked pushes too and was red on
-- the correct product behind some lists (the leaderboard's push landing in one server's window); since fix round 3 it
-- compares only what the dungeon's own code sends, so a red there is a real difference. NEVER seed Chest.rng (or Random.new) "to make this stable": a seeded
-- chest generator is the exact hole leg (e) exists to catch.
-- White-box reads (tests only): DungeonService.St / .Dg (St.seq, St.runOf, St.runs, Dg.begin, Dg.openChest,
-- Dg.onRoomEnd, Dg.enterTreasure), the lane's Dg.chestServerStart() (what a server restart does to the chest secret)
-- and Dg.chestInput(run, slot); debug.getupvalue(Dg.chestInput) for the module-local Chest table (its round keys, to
-- look for the secret itself). BattleCatalog.DungeonChest is wrapped call-through to read each roll's input.
-- Fix round 3: Chest.perm, Chest.keys (set and put back), Dg.begin (wrapped call-through in hc_chest_never_replays),
-- Mock._onRemote (chained: hc_chest_view's attribution), debug.getinfo (the call stack of a remote message) and the
-- DungeonService ModuleScript's Source (hc_chest_pin).
-- Plain Lua 5.1 syntax only.

local TAMPER_VAR = "NC_HC_CHEST_TAMPER"

local function serverScenarios()
	local K = _G.K
	local T = K.T
	local guarded = K.guarded
	local advance = K.advance
	local fmt = string.format
	local S = {}
	local H = {}
	local X = {}

	local ALLOWED_WARNINGS = { "[BattleService]", "[DataService]", "[TycoonService]", "[PetCareService]", "[MeshLibrary]", "[DungeonService]", "[EventService]", "[MatchService]", "[PortalService]", "[TutorialService]" }
	local PETS = { "pebble_pup", "honey_bunny", "puddle_frog" }
	local M = 2147483647
	local SLOTS = 4
	local WINDOW = 30 -- the I2 restart record's window (a rewound counter must not meet a live record)
	-- chi-square at p = 1e-4 (df 1, 3, 99): a fair input fails one run in ten thousand
	local CHI = { [1] = 15.14, [3] = 21.11, [8] = 31.83, [99] = 161.0 }

	function H.req(path)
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
	function H.DGS() return H.req("server/Services/DungeonService") end
	function H.DGB() return H.req("server/Services/DungeonBuilder") end
	function H.DS() return H.req("server/Services/DataService") end
	function H.TSv() return H.req("server/Services/TutorialService") end
	function H.BC() return H.req("shared/BattleCatalog") end
	function H.St() return H.DGS().St end
	function H.Dg() return H.DGS().Dg end
	function H.tamper()
		local v = type(os) == "table" and type(os.getenv) == "function" and os.getenv(TAMPER_VAR) or nil
		return (type(v) == "string" and v ~= "") and v or nil
	end
	function H.ready(label)
		if not K.needBoot() then
			return false
		end
		if not H.DGS() or not H.DGB() or not H.DS() or not H.TSv() or not H.BC() then
			T.fail(label .. ": skipped, a service or a shared module did not load")
			return false
		end
		if type(H.DGS().St) ~= "table" or type(H.DGS().Dg) ~= "table" or not H.DGB().GetInfo() then
			T.fail(label .. ": skipped, no dungeon in this build (DungeonService.St / .Dg, DungeonBuilder.GetInfo)")
			return false
		end
		return true
	end

	------------------------------------------------------------------------------------------------
	-- players and runs (the white-box room ends of smoke_hc_cards_srv.lua)
	------------------------------------------------------------------------------------------------
	H.seq = 0
	function H.player(name, best)
		H.seq = H.seq + 1
		local p = Mock.AddPlayer(name .. H.seq, 994000 + H.seq)
		advance(1.0)
		local ds = H.DS()
		local prof = ds.GetProfile(p)
		for _, id in ipairs(PETS) do
			prof.Pets[id] = prof.Pets[id] or 1
			prof.PetLevels[id] = { Level = 5, Xp = 0 }
		end
		ds.MarkDirty(p)
		local ok, why = ds.SetTeam(p, 1, PETS)
		if not ok then
			T.fail("(setup) SetTeam for " .. p.Name .. " failed", tostring(why))
		end
		if best and best > 0 then
			ds.MutateDungeon(p, function(rec)
				rec.Best = best
				rec.Cleared = type(rec.Cleared) == "table" and rec.Cleared or {}
				for i = 1, best do
					rec.Cleared[i] = true
				end
			end)
		end
		-- the tutorial done (the I2 restart is refused while it is not: D21)
		ds.SetTutorial(p, { Step = 99, Done = true, Gifted = true })
		H.TSv().Reload(p)
		advance(0.3)
		return p
	end
	function H.toPad(p, dx)
		local info = H.DGB().GetInfo()
		local pad = info and (info.Pad or info.PromptPart)
		Mock.Teleport(p, CFrame.new(pad.Position + Vector3.new(dx or 0, 3.5, 0)))
	end
	function H.prep(run)
		advance(0.7)
		run.Waves = 2
		return run
	end
	-- a pad start: one player through StartSolo, more through a party and Dg.begin (the countdown's last step)
	function H.padRun(players, floorIndex)
		local dgs = H.DGS()
		for i, p in ipairs(players) do
			H.toPad(p, (i - 1) * 3)
		end
		advance(0.05)
		if #players == 1 then
			local ok, idOrWhy = dgs.StartSolo(players[1], floorIndex)
			if not ok then
				return nil, idOrWhy
			end
			return H.prep(dgs.St.runs[idOrWhy])
		end
		local ok, party = dgs.CreateParty(players[1], floorIndex)
		if not ok then
			return nil, party
		end
		for i = 2, #players do
			local okJ, whyJ = dgs.JoinParty(players[i], players[1].UserId)
			if not okJ then
				return nil, whyJ
			end
			dgs.SetReady(players[i], true)
		end
		local okB, idOrWhy = dgs.Dg.begin(party)
		if not okB then
			return nil, idOrWhy
		end
		return H.prep(dgs.St.runs[idOrWhy])
	end
	function H.live(run)
		local out = {}
		for _, uid in ipairs(run.Order) do
			local m = run.Members[uid]
			if m and not m.Left then
				out[#out + 1] = uid
			end
		end
		return out
	end
	function H.toTreasure(run)
		local dg = H.Dg()
		for room = 1, 4 do
			run.Room = room
			run.State = "Fight"
			run.Battle = nil
			dg.onRoomEnd(run, { Reason = "Cleared", Duration = 30, Fighters = H.live(run), Damage = {}, Hp = { [2] = 0 } }, nil)
			advance(0.1)
		end
		dg.enterTreasure(run)
		advance(0.1)
	end
	function H.dstates(p, kind, mark)
		local out = {}
		for _, e in ipairs(K.remotesFor("DungeonState", p.UserId, mark or 0)) do
			if e.args[1] == kind then
				out[#out + 1] = e.args[2]
			end
		end
		return out
	end
	-- every run ended (none left holding a pocket), the ones already ending let go
	function H.settle()
		local dgs = H.DGS()
		local waiting = false
		for _, id in ipairs({ unpack(dgs.St.runOrder) }) do
			local run = dgs.St.runs[id]
			if run then
				if run.State == "Ending" then
					waiting = true
				else
					dgs.Dg.endRun(run, false, "Error", true)
				end
			end
		end
		advance(waiting and 4.3 or 0.1)
	end

	------------------------------------------------------------------------------------------------
	-- the rolls: a call-through spy on BattleCatalog.DungeonChest, the roll's stream state (DungeonChest's own steps:
	-- its bytes are pinned by hc_i2_kept_bytes row 23, so this copy cannot drift unseen)
	------------------------------------------------------------------------------------------------
	function X.roll(floorIndex, seed)
		local f = math.floor(tonumber(floorIndex) or 1)
		f = math.max(1, math.min(f, 12))
		local s = math.floor(math.abs(tonumber(seed) or 1)) % (M - 1)
		local x = (s * 977 + f * 7) % M
		x = (x * 7919 + 104729) % M
		if x == 0 then
			x = 1
		end
		local state = x
		x = (x * 48271) % M
		return 1 + (x % 100), state
	end
	H.spy = { list = {} }
	H.picks = {}
	-- fix round 3: every chest H.harvest rolls (auto and picked): did the payer roll the run's own input of that slot, once
	H.rolled = { n = 0, bad = {} }
	function H.spyOn()
		local bc = H.BC()
		local real = bc.DungeonChest
		H.spy.list, H.spy.real = {}, real
		bc.DungeonChest = function(floorIndex, seed, ...)
			H.spy.list[#H.spy.list + 1] = { floor = floorIndex, input = seed }
			return real(floorIndex, seed, ...)
		end
	end
	function H.spyOff()
		if H.spy.real then
			H.BC().DungeonChest = H.spy.real
			H.spy.real = nil
		end
	end

	-- the chest part of `slot` in the run's alcove
	function H.chestPart(run, slot)
		local room = run.Pocket and run.Pocket.Rooms and run.Pocket.Rooms[5]
		return room and type(room.Chests) == "table" and room.Chests[slot] or nil
	end
	-- a pick the way a player makes it: `p` walks to chest `slot` and presses E (the DungeonRequest remote "Chest", slot:
	-- Dg.openChest with a real slot, auto false, the range checked). Returns the Chest message, or nil
	function H.pickAt(run, p, slot)
		local part = H.chestPart(run, slot)
		local folder = K.remoteFolder()
		local remote = folder and folder:FindFirstChild("DungeonRequest")
		if not part or not remote then
			return nil
		end
		Mock.Teleport(p, CFrame.new(part.CFrame:PointToWorldSpace(Vector3.new(0, 2, 3))))
		advance(0.6)
		local markC = K.logSize()
		Mock.FromClient(remote, p, "Chest", slot)
		advance(0.05)
		return H.dstates(p, "Chest", markC)[1]
	end
	-- all four slots of `run` read through the real payer: `p` opens the first free chest four times (the auto pick, the
	-- way the 45 s exit opens one), its own chest set back to "Closed" between. Returns { [slot] = { input, state } }
	-- afterFirst (optional): called once, right after the first chest is opened
	-- pickSlot (optional): the FIRST chest is opened the way a player does (H.pickAt: standing at chest pickSlot, the
	-- remote); its roll is noted in H.picks (the input rolled, the run's own input of that slot, the rolls it made)
	function H.harvest(run, p, label, afterFirst, pickSlot)
		local dg = H.Dg()
		local uid = p.UserId
		local m = run.Members[uid]
		local out = {}
		if not T.check(m ~= nil and run.State == "Treasure", "(setup) " .. label .. ": the run is in the treasure alcove with " .. p.Name) then
			return out
		end
		for pick = 1, SLOTS do
			if pick == 2 and afterFirst then
				afterFirst()
			end
			run.Chests[uid] = "Closed"
			local from = #H.spy.list
			local ok, got
			if pick == 1 and pickSlot then
				local msg = H.pickAt(run, p, pickSlot)
				local c = H.spy.list[from + 1]
				H.picks[#H.picks + 1] = { label = label, slot = pickSlot, msgSlot = type(msg) == "table" and msg.Slot or nil, input = c and c.input, own = dg.chestInput(run, pickSlot),
					rolls = #H.spy.list - from }
				ok, got = msg ~= nil, msg
			else
				ok, got = dg.openChest(run, m, nil, true)
			end
			local call = H.spy.list[from + 1]
			local slot = type(got) == "table" and got.Slot or nil
			if ok and call and slot then
				local _, state = X.roll(call.floor, call.input)
				out[slot] = { input = call.input, state = state, floor = call.floor }
			end
			-- fix round 3: the payer rolled exactly this run's own input of the slot it opened, once (the auto pick too,
			-- not only the chest picked by hand); read from the server-only run table, so nothing is drawn here
			local nRolls = #H.spy.list - from
			local own = (slot and type(run.ChestIn) == "table") and run.ChestIn[slot] or nil
			H.rolled.n = H.rolled.n + 1
			if not (ok and call and slot and own ~= nil and nRolls == 1 and call.input == own and call.floor == run.Floor) then
				H.rolled.bad[#H.rolled.bad + 1] = fmt("%s chest %s (%s): rolled %s, its own %s, %d rolls", label, tostring(slot), (pick == 1 and pickSlot) and "picked" or "auto", tostring(call and call.input),
					tostring(own), nRolls)
			end
		end
		local n = 0
		for _ in pairs(out) do
			n = n + 1
		end
		T.check(n == SLOTS, "(setup) " .. label .. ": all four chests of the run were rolled through Dg.openChest", tostring(n))
		return out
	end
	-- a cleared run: the treasure, the four rolls read, everybody out through the Exit (the leader last)
	function H.clearRun(run, players, label, pickSlot)
		H.toTreasure(run)
		local got = H.harvest(run, players[1], label, nil, pickSlot)
		-- (fix round 3) the harvest took all four chests through the leader, so the other members' chests count as
		-- opened: a member quitting with a chest still owed would otherwise auto-open a fifth slot past CHEST_SLOTS,
		-- which no real party reaches (MAX_PARTY <= CHEST_SLOTS) and which draws an input outside Dg.begin
		for i = 2, #players do
			if run.Chests[players[i].UserId] == "Closed" then
				run.Chests[players[i].UserId] = "Opened"
			end
		end
		for i = #players, 1, -1 do
			H.DGS().Quit(players[i])
		end
		advance(0.1)
		return got
	end
	-- a restart from the ended run `ended` ("Again" / "Next") by its leader: the new run, or nil
	function H.restart(L, action, ended)
		advance(1.6)
		local ok, why = H.DGS().Request(L, action, ended.Id)
		local new = H.St().runOf[L]
		if not T.check(ok == true and new ~= nil and new ~= ended, "(setup) \"" .. action .. "\" starts a restarted run", tostring(why)) then
			return nil
		end
		return H.prep(new)
	end
	-- (a server restart) the chest secret drawn again, as a fresh server draws it; false on a build without the hook
	function H.serverStart(label)
		local dg = H.Dg()
		local okHook = T.check(type(dg.chestServerStart) == "function", label .. ": a server draws its own chest secret (Dg.chestServerStart, what a server restart runs)")
		if okHook then
			dg.chestServerStart()
		end
		return okHook
	end
	-- the dungeon free again, every restart record's window over, so a rewound run counter meets no live record
	function H.quietServer()
		H.settle()
		advance(WINDOW + 2)
	end

	-- the pairs of chests (across `runs`, a list of { label, slots }) that start from one stream state (field "state",
	-- the default) or share one chest input (field "input")
	function X.replays(runs, field)
		field = field or "state"
		local seen, hits = {}, {}
		for _, r in ipairs(runs) do
			for slot = 1, SLOTS do
				local c = r.slots[slot]
				if c and c[field] ~= nil then
					local key = tostring(c[field])
					if seen[key] then
						hits[#hits + 1] = seen[key] .. " = " .. r.label .. " slot " .. slot
					else
						seen[key] = r.label .. " slot " .. slot
					end
				end
			end
		end
		return hits
	end

	function H.scenario(name, fn)
		return guarded(name, function()
			if not H.ready(name) then
				return
			end
			local players = {}
			local function add(p)
				players[#players + 1] = p
				return p
			end
			H.spyOn()
			H.picks = {}
			H.rolled = { n = 0, bad = {} }
			local ok, err = pcall(fn, add)
			H.spyOff()
			pcall(H.settle)
			pcall(function()
				H.DGS().SetClosing(false)
			end)
			K.removePlayers(players)
			advance(5)
			if not ok then
				error(err, 0)
			end
			K.flushErrors(name)
			K.flushWarnings(name, ALLOWED_WARNINGS)
		end)
	end

	------------------------------------------------------------------------------------------------
	-- hc_chest_never_replays (F15)
	------------------------------------------------------------------------------------------------
	S.hc_chest_never_replays = H.scenario("hc_chest_never_replays", function(add)
		-- fix round 3: the plumbing of every real start. Chest.perm (the module-local Chest table, read through
		-- debug.getupvalue(Dg.chestInput)) and Dg.begin are wrapped call-through for the whole scenario: each of the ten
		-- starts (pad Solo, a party's Start, "Again", "Next", after a server restart) must draw exactly CHEST_SLOTS counter
		-- values inside its own Dg.begin, its run's four inputs must be Chest.perm(counter before + slot) in order, and the
		-- permutation must be called nowhere else (a start that draws some inputs again, or takes them from any formula,
		-- is red here: the odds and the secret of what real runs get, not only of Dg.chestInput on made-up runs)
		local Chest = X.chestTable()
		if not T.check(Chest ~= nil and type(Chest.perm) == "function", "(setup) never replays: the module-local Chest table (debug.getupvalue(Dg.chestInput)) and its permutation can be read") then
			return
		end
		local dg = H.Dg()
		local plumb = { perms = {}, begins = {}, depth = 0, bad = {}, checked = 0 }
		local origPerm, origBegin = Chest.perm, dg.begin
		Chest.perm = function(u)
			local v = origPerm(u)
			plumb.perms[#plumb.perms + 1] = { u = u, v = v, inBegin = plumb.depth > 0 }
			if plumb.depth == 0 and not plumb.firstOutside then
				plumb.firstOutside = debug.traceback("counter " .. tostring(u), 2):gsub("\n%s*", " <- "):sub(1, 600)
			end
			return v
		end
		dg.begin = function(...)
			plumb.depth = plumb.depth + 1
			local from, n0 = #plumb.perms, Chest.n
			local okP, a, b = pcall(origBegin, ...)
			plumb.depth = plumb.depth - 1
			plumb.begins[#plumb.begins + 1] = { from = from, to = #plumb.perms, n0 = n0, n1 = Chest.n, ok = okP and a == true, id = (okP and a == true) and b or nil }
			if not okP then
				error(a, 0)
			end
			return a, b
		end
		-- a begin record against the run it started: nil when it is right, else what is wrong
		local function beginWrong(bg, run, perms)
			if not (bg and bg.ok and run and bg.id == run.Id) then
				return "no successful Dg.begin of this run (" .. tostring(bg and bg.id) .. ")"
			end
			if bg.to - bg.from ~= SLOTS or bg.n1 - bg.n0 ~= SLOTS then
				return fmt("the begin of %s made %d permutation calls and moved the counter %s -> %s (want %d)", tostring(run.Id), bg.to - bg.from, tostring(bg.n0), tostring(bg.n1), SLOTS)
			end
			for s = 1, SLOTS do
				local e = perms[bg.from + s]
				local held = type(run.ChestIn) == "table" and run.ChestIn[s] or nil
				if not (e and e.u == bg.n0 + s and held == e.v and held == origPerm(bg.n0 + s)) then
					return fmt("slot %d: the run holds %s, the begin's call %d read counter %s and gave %s, Chest.perm(%s + %d) = %s", s, tostring(held), s, tostring(e and e.u), tostring(e and e.v), tostring(bg.n0), s,
						tostring(origPerm(bg.n0 + s)))
				end
			end
			return nil
		end
		local function body()
			-- the comparison can fail: the base's two runs one counter step apart share three stream states
			local base = 1000
			local made = { { label = "made-up A", slots = {} }, { label = "made-up B", slots = {} } }
			for s = 1, SLOTS do
				local _, a = X.roll(3, base + s * 7919)
				local _, b = X.roll(3, base + 7919 + s * 7919)
				made[1].slots[s] = { state = a }
				made[2].slots[s] = { state = b }
			end
			T.eq(#X.replays(made), 3, "never replays: (the comparison can fail) a made-up pair one counter step apart replays three chests")
			-- the input comparison can fail too: a "Next" that kept the ended run's inputs (other floor, so other states)
			local kept = { { label = "made-up floor 3", slots = {} }, { label = "made-up floor 4", slots = {} } }
			for s = 1, SLOTS do
				local _, a = X.roll(3, base + s * 7919)
				local _, b = X.roll(4, base + s * 7919)
				kept[1].slots[s] = { state = a, input = base + s * 7919 }
				kept[2].slots[s] = { state = b, input = base + s * 7919 }
			end
			T.check(#X.replays(kept) == 0 and #X.replays(kept, "input") == 4,
				"never replays: (the input comparison can fail) a made-up \"Next\" that keeps the ended run's four inputs shares no stream state but four inputs")

			local L = add(H.player("ChestLead", 2))
			local Q = add(H.player("ChestMate", 0))
			local seq0 = H.St().seq
			local runs = {}
			local function keep(label, run, players)
				if not run then
					T.fail("(setup) never replays: " .. label .. ": no run")
					return nil
				end
				local seed = run.Seed
				-- fix round 3: this start's own Dg.begin, read before anything else touches the run
				plumb.checked = plumb.checked + 1
				local wrong = beginWrong(plumb.begins[#plumb.begins], run, plumb.perms)
				if wrong then
					plumb.bad[#plumb.bad + 1] = label .. ": " .. wrong
				end
				-- one chest a run picked the way a player does: chest 2, 3, 4 in turn (never chest 1, so a picked chest that
				-- rolled chest 1's input would meet chest 1's own roll)
				local slots = H.clearRun(run, players, label, 2 + (#runs % 3))
				runs[#runs + 1] = { label = label, slots = slots, id = run.Id, floor = run.Floor, seed = seed }
				return run
			end
			-- the pad twice in a row on a quiet server (F15's case), then the pad and the restarts mixed
			local r1 = keep("pad Solo #1 (floor 3)", H.padRun({ L }, 3), { L })
			if not r1 then
				return
			end
			local r2 = keep("pad Solo #2 (floor 3)", H.padRun({ L }, 3), { L })
			if not r2 then
				return
			end
			local r3 = keep("\"Again\" after pad #2", H.restart(L, "Again", r2), { L })
			if not r3 then
				return
			end
			local r4 = keep("pad Solo after \"Again\"", H.padRun({ L }, 3), { L })
			if not r4 then
				return
			end
			local r5 = keep("\"Again\" after the pad", H.restart(L, "Again", r4), { L })
			if not r5 then
				return
			end
			keep("\"Next\" (floor 4)", H.restart(L, "Next", r5), { L })
			keep("pad Solo back on floor 3", H.padRun({ L }, 3), { L })
			keep("a party's pad Start (floor 3)", H.padRun({ L, Q }, 3), { L, Q })
			-- a server restart: the run counter starts where it started, the chest secret is drawn again, the same first run
			H.quietServer()
			local seqMax = H.St().seq
			H.St().seq = seq0
			-- the rewound counter is put back even when a run below raises (later scenarios must not reuse run ids)
			local okR, errR = pcall(function()
				H.serverStart("never replays")
				keep("pad Solo #1 again after a server restart", H.padRun({ L }, 3), { L })
				keep("pad Solo #2 again after a server restart", H.padRun({ L }, 3), { L })
				H.quietServer()
			end)
			H.St().seq = math.max(seqMax, H.St().seq)
			if not okR then
				error(errR, 0)
			end

			local hits = X.replays(runs)
			T.check(#runs == 10, "(setup) never replays: ten runs read (pad, Again, Next, a party, a server restart)", tostring(#runs))
			T.check(#hits == 0, "never replays: no chest of the ten runs starts its roll from a stream state an earlier chest used (same leader, floor 3 and 4, pad / Again / Next in every order, a server restart)",
				#hits .. " replayed: " .. table.concat(hits, "; ", 1, math.min(#hits, 6)))
			local inHits = X.replays(runs, "input")
			T.check(#inHits == 0, "never replays: no chest input appears twice across the ten runs (floors 3 and 4 together: a \"Next\" never rolls a known neighbour of the ended run's chest)",
				#inHits .. " shared: " .. table.concat(inHits, "; ", 1, math.min(#inHits, 6)))
			local public, nChests = {}, 0
			for _, r in ipairs(runs) do
				for slot = 1, SLOTS do
					local c = r.slots[slot]
					if c then
						nChests = nChests + 1
						if c.input == r.seed + slot * 7919 then
							public[#public + 1] = r.label .. " slot " .. slot
						end
					end
				end
			end
			T.check(nChests == 40 and #public == 0, "never replays: none of the " .. nChests .. " chests (Solo, a party's Start, \"Again\", \"Next\", after a server restart) is the public formula run.Seed + slot x 7919",
				#public .. " are: " .. table.concat(public, "; ", 1, math.min(#public, 4)))
			-- the path a player really takes: one chest a run opened standing at it through the remote (in every comparison
			-- above too: the harvest keeps its roll under its slot)
			local badPick = {}
			for _, pk in ipairs(H.picks) do
				if not (pk.input ~= nil and pk.input == pk.own and pk.msgSlot == pk.slot and pk.rolls == 1) then
					badPick[#badPick + 1] = fmt("%s chest %d: rolled %s (its own %s), %d rolls, the message says chest %s", pk.label, pk.slot, tostring(pk.input), tostring(pk.own), pk.rolls, tostring(pk.msgSlot))
				end
			end
			T.check(#H.picks == 10 and #badPick == 0,
				"never replays: in each of the ten runs the leader opens one chest the way a player does (standing at chest 2, 3 or 4, the DungeonRequest remote \"Chest\"), and it rolls exactly that chest's own input, once",
				#H.picks .. " picks; " .. table.concat(badPick, "; ", 1, math.min(#badPick, 3)))
			-- fix round 3: every chest of the ten runs, the 30 opened by the auto pick (the 45 s exit / a leaver) as well as the
			-- ten picked by hand, rolled exactly its run's own input of its slot, once
			T.check(H.rolled.n == 40 and #H.rolled.bad == 0,
				"never replays: every one of the 40 chests, the auto pick (the 45 s exit, a leaver) as well as the one picked by hand, rolls exactly its run's own input of its slot (run.ChestIn), once",
				H.rolled.n .. " chests; " .. table.concat(H.rolled.bad, "; ", 1, math.min(#H.rolled.bad, 3)))
			-- F15's own pair, named: the second pad run against the first
			local pair = X.replays({ runs[1], runs[2] })
			T.eq(#pair, 0, "never replays: F15: the same leader's second pad run of floor 3 on a quiet server replays none of the first run's chests")
			local after = X.replays({ runs[1], runs[9] })
			T.eq(#after, 0, "never replays: after a server restart the leader's first run of the floor replays none of the chests of the first server's first run")
			T.info(fmt("*hc_chest_never_replays: %d runs, %d chests, %d replayed", #runs, #runs * SLOTS, #hits))
		end
		local okB, errB = pcall(body)
		Chest.perm, dg.begin = origPerm, origBegin
		if not okB then
			error(errB, 0)
		end
		local outside = 0
		for _, e in ipairs(plumb.perms) do
			if not e.inBegin then
				outside = outside + 1
			end
		end
		-- the plumbing comparison can fail: a made-up begin that drew five inputs (one drawn again), and one whose run
		-- holds inputs that are not the permutation's outputs
		local fakeRun = { Id = "fake", ChestIn = {} }
		local fakePerms = {}
		for s = 1, SLOTS + 1 do
			fakePerms[s] = { u = s, v = origPerm(s) }
		end
		for s = 1, SLOTS do
			fakeRun.ChestIn[s] = fakePerms[s].v
		end
		local five = beginWrong({ ok = true, id = "fake", from = 0, to = SLOTS + 1, n0 = 0, n1 = SLOTS + 1 }, fakeRun, fakePerms)
		fakeRun.ChestIn[3] = fakeRun.ChestIn[3] + 1
		local other = beginWrong({ ok = true, id = "fake", from = 0, to = SLOTS, n0 = 0, n1 = SLOTS }, fakeRun, fakePerms)
		T.check(five ~= nil and other ~= nil, "never replays: (the plumbing comparison can fail) a made-up start that draws five inputs, and one whose run holds an input the permutation did not give, are both wrong")
		T.check(plumb.checked == 10 and #plumb.bad == 0,
			"never replays: each of the ten real starts (pad Solo, a party's Start, \"Again\", \"Next\", after a server restart) draws exactly four counter values in its own Dg.begin, and its run's four inputs are Chest.perm(counter before + slot), in order",
			plumb.checked .. " starts read; " .. table.concat(plumb.bad, " | ", 1, math.min(#plumb.bad, 3)))
		T.check(#plumb.perms == 40 and outside == 0, "never replays: the permutation is called only inside Dg.begin (40 calls for ten runs: no pick, auto pick, exit, restart or server restart draws an input anywhere else)",
			fmt("%d calls, %d outside Dg.begin; the first outside: %s", #plumb.perms, outside, tostring(plumb.firstOutside)))
		T.info(fmt("*hc_chest_never_replays (plumbing): %d begins, %d permutation calls, %d outside Dg.begin", #plumb.begins, #plumb.perms, outside))
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_secret
	------------------------------------------------------------------------------------------------
	-- every place a client can read: attributes and Values outside the server-only services, and the remote payloads
	-- after `mark`; `wanted` = { [number] = true }. Returns the hits (where)
	function X.scan(wanted, mark)
		local texts = {}
		for v in pairs(wanted) do
			local t = tostring(v)
			if #t >= 7 then
				texts[#texts + 1] = t
			end
		end
		local hits = {}
		local seen = {}
		local function look(v, where, depth)
			local tv = type(v)
			if tv == "number" then
				if wanted[v] then
					hits[#hits + 1] = where
				end
			elseif tv == "string" then
				for _, t in ipairs(texts) do
					if v:find(t, 1, true) then
						hits[#hits + 1] = where
						break
					end
				end
			elseif tv == "table" and depth < 8 and not seen[v] then
				seen[v] = true
				for k, x in pairs(v) do
					look(k, where .. ".<key>", depth + 1)
					look(x, where .. "." .. tostring(k), depth + 1)
				end
			end
		end
		local skip = { ServerStorage = true, ServerScriptService = true }
		for _, svc in ipairs(game:GetChildren()) do
			if not skip[svc.Name] then
				local list = { svc }
				local okD, desc = pcall(function()
					return svc:GetDescendants()
				end)
				if okD and type(desc) == "table" then
					for _, d in ipairs(desc) do
						list[#list + 1] = d
					end
				end
				for _, inst in ipairs(list) do
					local okA, attrs = pcall(function()
						return inst:GetAttributes()
					end)
					if okA and type(attrs) == "table" then
						for k, v in pairs(attrs) do
							look(v, inst.Name .. "@" .. tostring(k), 0)
						end
					end
					local okV, isValue = pcall(function()
						return inst:IsA("ValueBase")
					end)
					if okV and isValue then
						local okX, value = pcall(function()
							return inst.Value
						end)
						if okX then
							look(value, inst.Name .. ".Value", 0)
						end
					end
				end
			end
		end
		local log = Mock.RemoteLog
		for i = (mark or 0) + 1, #log do
			local e = log[i]
			if e.kind ~= "server" then
				look(e.args, "remote " .. tostring(e.remote) .. " #" .. i, 0)
			end
		end
		return hits
	end

	-- a value as one comparable text (tables by sorted keys, instances by full name, numbers exact)
	function X.ser(v, depth)
		depth = depth or 0
		local tv = type(v)
		if tv == "number" then
			return string.format("%.17g", v)
		elseif tv == "string" then
			return "s:" .. v
		elseif tv == "boolean" or tv == "nil" then
			return tostring(v)
		end
		local okT, ty = pcall(typeof, v)
		if okT and ty == "Instance" then
			local okN, name = pcall(function()
				return v:GetFullName()
			end)
			return "i:" .. tostring(okN and name or "?")
		end
		if tv == "table" then
			if depth > 8 then
				return "{..}"
			end
			local keys = {}
			for k in pairs(v) do
				keys[#keys + 1] = k
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			local parts = {}
			for _, k in ipairs(keys) do
				parts[#parts + 1] = tostring(k) .. "=" .. X.ser(v[k], depth + 1)
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
		local text = tostring(v)
		if text:find("^%a+: 0x") and depth <= 8 then
			-- a value type the mock prints as an address (ColorSequence, NumberSequence, their keypoints, NumberRange):
			-- read through its fields, so two equal values give one text and two different ones two
			local parts = {}
			for _, f in ipairs({ "Keypoints", "Time", "Value", "Envelope", "Min", "Max" }) do
				local okF, x = pcall(function()
					return v[f]
				end)
				if okF and x ~= nil then
					parts[#parts + 1] = f .. "=" .. X.ser(x, depth + 1)
				end
			end
			local okT2, ty2 = pcall(typeof, v)
			return "<" .. tostring(okT2 and ty2 or "?") .. ">{" .. table.concat(parts, ",") .. "}"
		end
		return text
	end
	-- the properties a client sees (fix round 2: the chests' looks and the whole-world view read these)
	X.PROPS = { "ClassName", "Text", "ActionText", "ObjectText", "Enabled", "Color", "Material", "Transparency", "Size", "Reflectance", "Brightness", "Range", "Rate", "MeshId",
		"TextureID", "Texture", "Image", "Visible", "CanCollide", "HoldDuration", "MaxActivationDistance", "Value", "Shape", "LightEmission", "Shadows" }
	function X.props(inst, put)
		for _, prop in ipairs(X.PROPS) do
			local okP, v = pcall(function()
				return inst[prop]
			end)
			if okP and v ~= nil then
				local okT, ty = pcall(typeof, v)
				if not (okT and ty == "Instance") then
					put(prop, X.ser(v))
				end
			end
		end
	end

	-- (hc-small3, gate 4 minor "a fixed 25-property list") the chests' OWN pieces read every property the mock models for
	-- their class (its property table, its read-write properties) and every value written on them, X.PROPS included: a
	-- kind shown through a property outside the fixed list (a label's TextColor3, a part's CastShadow) is a difference.
	-- The pose is X.pose's (InBody / .CFrame), Parent and Name are the path. WHY X.PROPS stays the list outside the
	-- chests: the whole-world view reads about 19 000 instances; with every modelled property it would compare the clocked
	-- state of everything else (NPC poses, particles, tweens) and grow each snapshot several times, while the chest secret
	-- can only reach a client through the chests' own instances (read whole here), an attribute or Value (read whole
	-- everywhere) or a remote payload (read whole); hc_chest_pin keeps the secret's text inside its block
	X.POSE = { CFrame = true, Position = true, Orientation = true, Rotation = true, WorldPivot = true, Parent = true, Name = true,
		AssemblyLinearVelocity = true, AssemblyAngularVelocity = true, Velocity = true, RotVelocity = true }
	function X.derived(inst)
		local I = rawget(Mock, "Internals") or rawget(Mock, "_internals")
		local names = {}
		-- (the mock's type() reads an instance as "userdata"; its state sits raw under Internals.STATE)
		if type(I) == "table" and I.STATE ~= nil then
			local okR, st = pcall(rawget, inst, I.STATE)
			if okR and type(st) == "table" and type(st.class) == "table" then
				local cls = st.class
				for k in pairs(cls.propspec or {}) do
					names[k] = true
				end
				for k in pairs(cls.getters or {}) do
					if (cls.setters or {})[k] then
						names[k] = true
					end
				end
				for k in pairs(st.props or {}) do
					names[k] = true
				end
			end
		end
		for _, prop in ipairs(X.PROPS) do
			names[prop] = true
		end
		local list = {}
		for k in pairs(names) do
			if type(k) == "string" and not X.POSE[k] then
				list[#list + 1] = k
			end
		end
		table.sort(list)
		return list
	end
	function X.propsAll(inst, put)
		for _, prop in ipairs(X.derived(inst)) do
			local okP, v = pcall(function()
				return inst[prop]
			end)
			if okP and v ~= nil then
				local okT, ty = pcall(typeof, v)
				if not (okT and (ty == "Instance" or ty == "RBXScriptSignal" or ty == "function")) then
					put(prop, X.ser(v))
				end
			end
		end
	end

	-- what a client sees of each of the run's four chests (the chest's ChestBox and everything in it): every attribute
	-- but ChestSlot, every Value, the prompts' and labels' texts; fix round 2: every instance's class and name and the
	-- properties of X.PROPS (a part's colour, material, transparency, size; a light's settings); one sorted line a slot
	-- (hc-small3) every property X.derived finds, not only X.PROPS
	function X.chestLooks(run)
		local room = run.Pocket and run.Pocket.Rooms and run.Pocket.Rooms[5]
		local chests = room and room.Chests
		local out = {}
		for slot = 1, SLOTS do
			local part = type(chests) == "table" and chests[slot] or nil
			if part and part.Parent then
				local box = part.Parent
				local list = { box }
				for _, d in ipairs(box:GetDescendants()) do
					list[#list + 1] = d
				end
				local lines = {}
				local okB, bodyCf = pcall(function()
					return part.CFrame
				end)
				for _, inst in ipairs(list) do
					local path = inst == box and "<box>" or inst.Name
					lines[#lines + 1] = path .. "<is>"
					X.propsAll(inst, function(prop, text)
						lines[#lines + 1] = path .. "." .. prop .. "=" .. text
					end)
					-- fix round 3: its tags, and where it stands in the chest body's own frame (a body lifted or turned
					-- on its own moves every other piece of its box in that frame)
					local tags = X.tags(inst)
					if tags ~= "" then
						lines[#lines + 1] = path .. "<tags>=" .. tags
					end
					local okC, cf = pcall(function()
						return inst.CFrame
					end)
					local okTy, ty = pcall(typeof, okC and cf or nil)
					if okB and bodyCf and okC and okTy and ty == "CFrame" and inst ~= part then
						lines[#lines + 1] = path .. ".InBody=" .. X.pose(nil, bodyCf:ToObjectSpace(cf))
					end
					local okA, attrs = pcall(function()
						return inst:GetAttributes()
					end)
					if okA and type(attrs) == "table" then
						for k, v in pairs(attrs) do
							if k ~= "ChestSlot" then
								lines[#lines + 1] = path .. "@" .. tostring(k) .. "=" .. tostring(v)
							end
						end
					end
					if inst:IsA("ValueBase") then
						lines[#lines + 1] = path .. ".Value=" .. tostring(inst.Value)
					end
					if inst:IsA("ProximityPrompt") then
						lines[#lines + 1] = path .. ".Prompt=" .. tostring(inst.ActionText) .. "/" .. tostring(inst.ObjectText) .. "/" .. tostring(inst.Enabled)
					end
					if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
						lines[#lines + 1] = path .. ".Text=" .. tostring(inst.Text)
					end
				end
				table.sort(lines)
				out[slot] = table.concat(lines, "|")
			end
		end
		return out
	end
	function X.alike(looks)
		local n = 0
		for slot = 1, SLOTS do
			if looks[slot] ~= nil then
				n = n + 1
			end
		end
		if n ~= SLOTS then
			return false, n .. " chests found"
		end
		for slot = 2, SLOTS do
			if looks[slot] ~= looks[1] then
				return false, "slot 1 [" .. looks[1] .. "] vs slot " .. slot .. " [" .. looks[slot] .. "]"
			end
		end
		return true, looks[1]
	end
	-- the chests of `slots` (a list, at least two) look alike
	function X.alikeSome(looks, slots)
		if #slots < 2 then
			return false, #slots .. " chests to compare"
		end
		local a = slots[1]
		if looks[a] == nil then
			return false, "chest " .. a .. " not found"
		end
		for i = 2, #slots do
			local b = slots[i]
			if looks[b] ~= looks[a] then
				return false, "slot " .. a .. " [" .. looks[a] .. "] vs slot " .. b .. " [" .. tostring(looks[b]) .. "]"
			end
		end
		return true, looks[a]
	end
	-- the server's six round keys as a set (the SECRET itself; tests only): the module-local Chest table is an upvalue
	-- of Dg.chestInput. found = false when it cannot be read (no debug library, the table renamed)
	-- (fix round 3) the module-local Chest table of a Dg.chestInput (the loaded module's by default): its keys, counter
	-- n, generator and permutation; nil when it cannot be read (no debug library, the table renamed)
	function X.chestTable(fn)
		fn = fn or H.Dg().chestInput
		if type(debug) == "table" and type(debug.getupvalue) == "function" and type(fn) == "function" then
			local i = 1
			while true do
				local name, v = debug.getupvalue(fn, i)
				if not name then
					break
				end
				if name == "Chest" and type(v) == "table" then
					return v
				end
				i = i + 1
			end
		end
		return nil
	end
	function X.secretNow(fn)
		local chest = X.chestTable(fn)
		local out, found = {}, false
		if chest and type(chest.keys) == "table" then
			found = true
			for _, k in ipairs(chest.keys) do
				out[k] = true
			end
		end
		return out, found
	end
	function X.count(set)
		local n = 0
		for _ in pairs(set) do
			n = n + 1
		end
		return n
	end
	-- a run read while it lives: `live` collects { n scans, hits, planted proofs, looks }. The run's own four inputs
	-- (Dg.chestInput) are looked for in the hall, in the alcove before a pick, after one pick and after the run, in
	-- attributes, Values and the remote payloads since `mark` (the run's start)
	function H.liveRun(run, players, label, mark, live)
		local dg = H.Dg()
		local want, wantN = {}, 0
		for slot = 1, SLOTS do
			local v = type(dg.chestInput) == "function" and dg.chestInput(run, slot) or nil
			if v ~= nil then
				want[v] = true
				wantN = wantN + 1
			end
		end
		live.inputs = live.inputs + wantN
		local function at(where)
			live.n = live.n + 1
			if wantN == 0 then
				return
			end
			local hits = X.scan(want, mark)
			if #hits > 0 then
				live.hits[#live.hits + 1] = label .. " " .. where .. ": " .. table.concat(hits, "; ", 1, math.min(#hits, 3))
			end
			-- the secret itself: the six round keys this server holds now
			local keySet, okKeys = X.secretNow()
			if okKeys and X.count(keySet) == 6 then
				live.keyReads = live.keyReads + 1
			end
			local kh = X.scan(keySet, mark)
			if #kh > 0 then
				live.keyHits[#live.keyHits + 1] = label .. " " .. where .. ": " .. table.concat(kh, "; ", 1, math.min(#kh, 3))
			end
		end
		at("in the hall")
		H.toTreasure(run)
		at("in the alcove, every chest closed")
		local okLook, why = X.alike(X.chestLooks(run))
		live.looks[#live.looks + 1] = { label = label, ok = okLook, why = why }
		-- the proofs, on a chest part of this live room: a planted input is found, and the chest then looks different
		local room = run.Pocket and run.Pocket.Rooms and run.Pocket.Rooms[5]
		local part = room and type(room.Chests) == "table" and room.Chests[1] or nil
		local probe = next(want)
		if part and probe then
			part:SetAttribute("HcChestProbe", probe)
			local planted = X.scan(want, K.logSize())
			local okP = false
			for _, w in ipairs(planted) do
				okP = okP or w:find("HcChestProbe", 1, true) ~= nil
			end
			local differs = not X.alike(X.chestLooks(run))
			part:SetAttribute("HcChestProbe", nil)
			live.planted[#live.planted + 1] = okP and differs
		else
			live.planted[#live.planted + 1] = false
		end
		-- the first chest picked the way a player does (chest 2), then: the chests still closed look alike
		local got = H.harvest(run, players[1], label, function()
			at("after one pick")
			local closed = {}
			for slot = 1, SLOTS do
				if not (run.ChestTaken and run.ChestTaken[slot]) then
					closed[#closed + 1] = slot
				end
			end
			local okAfter, whyAfter = X.alikeSome(X.chestLooks(run), closed)
			live.looksAfter[#live.looksAfter + 1] = { label = label, ok = okAfter and #closed == SLOTS - 1, why = #closed .. " closed: " .. tostring(whyAfter) }
		end, 2)
		for i = #players, 1, -1 do
			H.DGS().Quit(players[i])
		end
		advance(0.1)
		at("after the run")
		return got
	end
	-- calls fn with Random.new and HttpService:GenerateGUID watched: the argument count of every Random.new call, the
	-- GUID count, whether the GUID method could be watched
	function H.watchSource(fn)
		local origNew = Random.new
		local calls = {}
		Random.new = function(...)
			calls[#calls + 1] = select("#", ...)
			return origNew(...)
		end
		local methods = Mock.Classes and Mock.Classes.HttpService and Mock.Classes.HttpService.methods
		local origG = methods and methods.GenerateGUID
		local guids = 0
		if origG then
			methods.GenerateGUID = function(...)
				guids = guids + 1
				return origG(...)
			end
		end
		local ok, err = pcall(fn)
		Random.new = origNew
		if origG then
			methods.GenerateGUID = origG
		end
		return ok, err, calls, guids, origG ~= nil
	end

	S.hc_chest_secret = H.scenario("hc_chest_secret", function(add)
		local L = add(H.player("SecretLead", 2))
		local mark = K.logSize()
		local wanted, opened = {}, {}
		local live = { n = 0, inputs = 0, hits = {}, planted = {}, looks = {}, looksAfter = {}, keyReads = 0, keyHits = {} }
		local function note(slots, run)
			for slot = 1, SLOTS do
				local c = slots[slot]
				if c then
					wanted[c.input] = true
					opened[#opened + 1] = { input = c.input, seed = run.Seed, slot = slot }
				end
			end
		end
		-- (a) two fresh servers, the same public values: the run counter set to one far value, the same leader, floor 3,
		-- a pad run and its "Again"
		H.quietServer()
		local seqMax = H.St().seq
		local S0 = seqMax + 1000
		local servers = {}
		local okS, errS = pcall(function()
			for i = 1, 2 do
				H.St().seq = S0
				H.serverStart("secret (a) server " .. i)
				local markPad = K.logSize()
				local pad = H.padRun({ L }, 3)
				if not pad then
					T.fail("(setup) secret: no pad run on server " .. i)
					return
				end
				local padId, padSeed = pad.Id, pad.Seed
				local padSlots = H.liveRun(pad, { L }, "server " .. i .. " pad", markPad, live)
				note(padSlots, pad)
				local markAgain = K.logSize()
				local again = H.restart(L, "Again", pad)
				if not again then
					return
				end
				local againId, againSeed = again.Id, again.Seed
				local againSlots = H.liveRun(again, { L }, "server " .. i .. " Again", markAgain, live)
				note(againSlots, again)
				servers[i] = { padId = padId, padSeed = padSeed, pad = padSlots, againId = againId, againSeed = againSeed, again = againSlots }
				H.quietServer()
			end
		end)
		-- the counter put back past every id used here, even when a run above raised
		H.St().seq = math.max(H.St().seq, S0 + 100)
		if not okS then
			error(errS, 0)
		end
		if not (servers[1] and servers[2]) then
			return
		end
		local s1, s2 = servers[1], servers[2]
		T.check(s1.padId == s2.padId and s1.padSeed == s2.padSeed and s1.againId == s2.againId and s1.againSeed == s2.againSeed,
			"(setup) secret (a): both servers show a client the same public values (run ids, the public run seed)",
			fmt("%s/%s vs %s/%s", tostring(s1.padId), tostring(s1.againId), tostring(s2.padId), tostring(s2.againId)))
		local samePad, sameAgain = {}, {}
		for slot = 1, SLOTS do
			local a, b = s1.pad[slot], s2.pad[slot]
			if a and b and a.input == b.input then
				samePad[#samePad + 1] = slot
			end
			a, b = s1.again[slot], s2.again[slot]
			if a and b and a.input == b.input then
				sameAgain[#sameAgain + 1] = slot
			end
		end
		T.check(#samePad == 0, "secret (a): two fresh servers, the same leader, run counter and floor: the pad run's four chest inputs all differ", "same in slots " .. table.concat(samePad, ","))
		T.check(#sameAgain == 0, "secret (a): ... and the \"Again\" run's four chest inputs all differ (the I2 restart path)", "same in slots " .. table.concat(sameAgain, ","))

		-- (b) the formula a client computes today (run.Seed from the leader's UserId, the run id, the floor)
		local public = {}
		for _, o in ipairs(opened) do
			if o.input == o.seed + o.slot * 7919 then
				public[#public + 1] = tostring(o.input)
			end
		end
		T.check(#opened == 16 and #public == 0, "secret (b): no opened chest's input is the public formula run.Seed + slot x 7919 (" .. #opened .. " chests)", #public .. " are: " .. table.concat(public, ",", 1, math.min(#public, 4)))

		-- (c) nothing a client can read holds an input, while each run lives and after; the four closed chests look
		-- alike. Both can fail: an input planted on a live chest part is found, and that chest then looks different
		local plantedOk = #live.planted == 4
		for _, okP in ipairs(live.planted) do
			plantedOk = plantedOk and okP
		end
		T.check(plantedOk, "secret (c): (the scan can fail) in each of the four live alcoves a chest input planted as an attribute on chest 1 is found, and chest 1 then looks different from the others",
			#live.planted .. " proofs")
		T.check(live.n == 16 and live.inputs == 16 and #live.hits == 0,
			"secret (c): while each run lives (in the hall, in the alcove before a pick, after one pick) and after it, no attribute, Value or remote payload a client can read holds that run's chest inputs (pad and \"Again\", two servers: "
				.. live.n .. " scans)",
			table.concat(live.hits, " | ", 1, math.min(#live.hits, 4)))
		local badLooks = {}
		for _, l in ipairs(live.looks) do
			if not l.ok then
				badLooks[#badLooks + 1] = l.label .. ": " .. tostring(l.why)
			end
		end
		T.check(#live.looks == 4 and #badLooks == 0, "secret (c): in the alcove before any pick the four closed chests look alike to a client (attributes but ChestSlot, Values, prompt and label texts)",
			table.concat(badLooks, " | ", 1, math.min(#badLooks, 2)))
		if live.looks[1] then
			T.info("*hc_chest_secret (c): a closed chest as a client sees it: " .. tostring(live.looks[1].why):sub(1, 300))
		end
		local hits = X.scan(wanted, mark)
		T.check(#hits == 0, "secret (c): no attribute, Value or remote payload a client can read holds any of the " .. #opened .. " chest inputs", table.concat(hits, "; ", 1, math.min(#hits, 6)))
		-- (c), fix round 2: the chests still closed after the first pick look alike too (the party's next picker)
		local badAfter = {}
		for _, l in ipairs(live.looksAfter) do
			if not l.ok then
				badAfter[#badAfter + 1] = l.label .. ": " .. tostring(l.why)
			end
		end
		T.check(#live.looksAfter == 4 and #badAfter == 0, "secret (c): after the first pick (chest 2, picked standing at it) the three chests still closed look alike to a client",
			#live.looksAfter .. " reads; " .. table.concat(badAfter, " | ", 1, math.min(#badAfter, 2)))
		-- (c), fix round 2: the SECRET itself (the six round keys) is never where a client reads it
		T.check(live.keyReads == 16, "(setup) secret (c): the six round keys can be read (debug.getupvalue(Dg.chestInput): the module-local Chest table) at each of the 16 live scans",
			live.keyReads .. " reads")
		T.check(#live.keyHits == 0, "secret (c): while each run lives (hall, alcove, after one pick) and after it, no attribute, Value or remote payload a client can read holds one of the server's six round keys (the secret itself)",
			table.concat(live.keyHits, " | ", 1, math.min(#live.keyHits, 3)))
		do
			local markK = K.logSize()
			H.Dg().chestServerStart()
			local keys, okK = X.secretNow()
			local after = X.scan(keys, markK)
			T.check(okK and X.count(keys) == 6 and #after == 0, "secret (c): right after a server start (Dg.chestServerStart) no attribute, Value or remote payload holds one of the six new round keys",
				X.count(keys) .. " keys; " .. table.concat(after, "; ", 1, math.min(#after, 3)))
			-- the key scan can fail: a key planted as an attribute where a client reads it is found
			local one = next(keys)
			local rs = game:GetService("ReplicatedStorage")
			local plantedK = {}
			if one then
				rs:SetAttribute("HcChestKeyProbe", one)
				plantedK = X.scan(keys, K.logSize())
				rs:SetAttribute("HcChestKeyProbe", nil)
			end
			local foundK = false
			for _, w in ipairs(plantedK) do
				foundK = foundK or w:find("HcChestKeyProbe", 1, true) ~= nil
			end
			T.check(foundK, "secret (c): (the key scan can fail) a round key planted as an attribute on ReplicatedStorage is found", #plantedK .. " hits")
			-- fix round 3: a player who JOINS after a server start (what every real server sees: its secret is drawn at
			-- load, the players come later) is sent nothing, and finds nothing in the world, that holds one of the keys
			local markJ = K.logSize()
			local J = add(H.player("SecretJoin", 0))
			advance(1.0)
			local keysJ, okJ = X.secretNow()
			local joinHits = X.scan(keysJ, markJ)
			local toJ = #K.remotesFor("DungeonState", J.UserId, markJ) + #K.remotesFor("Notify", J.UserId, markJ)
			T.info(fmt("*hc_chest_secret (c): a player joined after a server start: %d dungeon payloads to it", toJ))
			T.check(okJ and X.count(keysJ) == 6 and #joinHits == 0, "secret (c): a player who joins after a server start is sent nothing (and the world holds nothing) with one of the server's six round keys",
				table.concat(joinHits, "; ", 1, math.min(#joinHits, 3)))
		end

		-- (d) the public values held fixed (one run table, slot 1, a fresh server each time): the catalog's odds
		local dg = H.Dg()
		if T.check(type(dg.chestServerStart) == "function" and type(dg.chestInput) == "function", "secret (d): the lane's Dg.chestServerStart / Dg.chestInput are there") then
			local counts = { Cash = 0, Tokens = 0, Gems2 = 0, Gems5 = 0 }
			local N = 2000
			local firsts, distinct = {}, 0
			for _ = 1, N do
				dg.chestServerStart()
				local fake = { Id = "D" .. S0, Floor = 3, Seed = s1.padSeed }
				local input = dg.chestInput(fake, 1)
				if not firsts[input] then
					firsts[input] = true
					distinct = distinct + 1
				end
				local c = H.spy.real(3, input)
				local key = c.Kind == "Gems" and ("Gems" .. tostring(c.Amount)) or c.Kind
				counts[key] = (counts[key] or 0) + 1
			end
			dg.chestServerStart()
			-- (f) strength, across servers: the 2000 servers above started in one mock second (the clock held still)
			T.check(distinct >= 1990, "secret (f): 2000 servers started in the same second roll at least 1990 distinct first chest inputs (a weak or clock-made secret repeats)",
				distinct .. " distinct")
			T.info(fmt("*hc_chest_secret (f): %d of %d first inputs distinct", distinct, N))
			local p = { Cash = 0.60, Tokens = 0.30, Gems2 = 0.08, Gems5 = 0.02 }
			local chi = 0
			for k, q in pairs(p) do
				local e = q * N
				chi = chi + (counts[k] - e) ^ 2 / e
			end
			T.check(chi < CHI[3], "secret (d): with every public value held fixed, 2000 fresh servers roll the catalog's odds (chi-square df 3 < " .. CHI[3] .. ")",
				fmt("chi %.2f: Cash %d Tokens %d Gems2 %d Gems5 %d", chi, counts.Cash, counts.Tokens, counts.Gems2, counts.Gems5))
			T.info(fmt("*hc_chest_secret (d): chi %.2f: Cash %d Tokens %d Gems2 %d Gems5 %d of %d", chi, counts.Cash, counts.Tokens, counts.Gems2, counts.Gems5, N))

			-- (f) strength, on one server: 20 000 consecutive inputs (5000 runs x 4 slots). No constant step (an additive
			-- "permutation" pins every chest from one seen), and the kinds of neighbours are independent: lag 1 and lag 4
			-- (the same slot of the next run), 10 000 disjoint pairs each, Cash / Tokens / Gems (2 + 5 merged), 9 cells
			-- against the catalog's odds squared (chi-square df 8)
			-- fix round 2: the core of F15 asserted directly: 40 000 consecutive inputs (10 000 runs, past counter 32 768
			-- where the permutation's low half wraps) are all distinct integers in [0, 2^30). The first 20 000 feed the
			-- step and lag legs below
			dg.chestServerStart()
			local seq, all = {}, {}
			for r = 1, 10000 do
				local fake = { Id = "F" .. r, Floor = 3, Seed = 0 }
				for slot = 1, SLOTS do
					local v = dg.chestInput(fake, slot)
					all[#all + 1] = v
					if r <= 5000 then
						seq[#seq + 1] = v
					end
				end
			end
			dg.chestServerStart()
			local seenAll, dupAll, outside, firstDup = {}, 0, 0, nil
			for i, v in ipairs(all) do
				if type(v) ~= "number" or v ~= math.floor(v) or v < 0 or v >= 1073741824 then
					outside = outside + 1
				end
				if seenAll[v] then
					dupAll = dupAll + 1
					firstDup = firstDup or fmt("input %s at %d and %d", tostring(v), seenAll[v], i)
				else
					seenAll[v] = i
				end
			end
			T.check(#all == 40000 and dupAll == 0, "secret (f): on one server 40 000 consecutive chest inputs (10 000 runs, past the counter's low-half wrap at 32 768) are all distinct: no chest input is ever used twice",
				dupAll .. " used again; " .. tostring(firstDup))
			T.check(#all == 40000 and outside == 0, "secret (f): ... and every one is an integer in [0, 2^30)", outside .. " outside")
			T.info(fmt("*hc_chest_secret (f): %d inputs, %d used again, %d outside [0, 2^30)", #all, dupAll, outside))
			local steps, stepN = {}, 0
			for i = 1, #seq - 1 do
				local d = (seq[i + 1] - seq[i]) % 1073741824
				if not steps[d] then
					steps[d] = true
					stepN = stepN + 1
				end
			end
			T.check(#seq == 20000 and stepN >= 19900, "secret (f): on one server 20 000 consecutive chest inputs have no constant step (at least 19 900 distinct steps of 19 999)", stepN .. " distinct steps")
			local P3 = { Cash = 0.60, Tokens = 0.30, Gems = 0.10 }
			local function kind3(x)
				local c = H.spy.real(3, x)
				return c.Kind == "Gems" and "Gems" or c.Kind
			end
			local kinds = {}
			for i = 1, #seq do
				kinds[i] = kind3(seq[i])
			end
			local function pairChi(pairs_)
				local cells = {}
				for _, pr in ipairs(pairs_) do
					local k = kinds[pr[1]] .. "/" .. kinds[pr[2]]
					cells[k] = (cells[k] or 0) + 1
				end
				local n, chiP = #pairs_, 0
				for a, pa in pairs(P3) do
					for b, pb in pairs(P3) do
						local e = n * pa * pb
						chiP = chiP + ((cells[a .. "/" .. b] or 0) - e) ^ 2 / e
					end
				end
				return chiP
			end
			local lag1, lag4 = {}, {}
			for i = 1, #seq - 1, 2 do
				lag1[#lag1 + 1] = { i, i + 1 }
			end
			for b = 0, #seq / 8 - 1 do
				for j = 1, 4 do
					lag4[#lag4 + 1] = { 8 * b + j, 8 * b + j + 4 }
				end
			end
			local chi1, chi4 = pairChi(lag1), pairChi(lag4)
			T.check(#lag1 == 10000 and #lag4 == 10000 and chi1 < CHI[8] and chi4 < CHI[8],
				"secret (f): ... and the kinds of neighbouring chests are independent (lag 1 and lag 4, 10 000 pairs each, chi-square df 8 < " .. CHI[8] .. ")",
				fmt("lag 1 chi %.2f, lag 4 chi %.2f", chi1, chi4))
			T.info(fmt("*hc_chest_secret (f): %d distinct steps; lag 1 chi %.2f, lag 4 chi %.2f", stepN, chi1, chi4))
		end

		-- (e) where the secret comes from: one server start makes a NEW generator from Random.new() with no argument
		-- (engine entropy: never the clock, a constant or a public value) and draws a GUID
		local okW, errW, calls, guids, watched = H.watchSource(function()
			H.Dg().chestServerStart()
		end)
		local seeded = 0
		for _, argc in ipairs(calls) do
			if argc ~= 0 then
				seeded = seeded + 1
			end
		end
		T.check(watched, "(setup) secret (e): HttpService:GenerateGUID can be watched (Mock.Classes)")
		T.check(okW and #calls >= 1 and seeded == 0,
			"secret (e): a server start (Dg.chestServerStart) makes a new chest generator from Random.new() with no argument, never a seed (not the clock, not a constant)",
			fmt("%s; %d Random.new calls, %d with a seed", tostring(errW or "ran"), #calls, seeded))
		T.check(okW and guids >= 1, "secret (e): ... and mixes in a GUID (HttpService:GenerateGUID)", guids .. " GUIDs")

		-- (e), fix round 2: BOTH sources reach the round keys (made and drawn is not used). One source held at a time:
		-- the GUID held to one constant string, the new generator alone must still move the keys; the generator held
		-- (Random.new() returns a generator of one fixed seed: test stub only), the GUID alone must move them; both held,
		-- every start must roll one input (nothing else, not the clock, is in the secret); and a start draws at least
		-- one integer a round (6) from the one generator it makes
		local methods = Mock.Classes and Mock.Classes.HttpService and Mock.Classes.HttpService.methods
		local origG = methods and methods.GenerateGUID
		local origNew = Random.new
		local function starts(n, fixGuid, fixRng)
			local seen, distinct, draws, news = {}, 0, 0, 0
			local okR, errR = pcall(function()
				if fixGuid then
					methods.GenerateGUID = function()
						return "0f8fad5b-d9cb-469f-a165-70867728950e"
					end
				end
				Random.new = function(...)
					news = news + 1
					local r = fixRng and origNew(424242) or origNew(...)
					return setmetatable({}, {
						__index = function(_, k)
							local v = r[k]
							if type(v) ~= "function" then
								return v
							end
							return function(_, ...)
								if k == "NextInteger" then
									draws = draws + 1
								end
								return v(r, ...)
							end
						end,
					})
				end
				for _ = 1, n do
					H.Dg().chestServerStart()
					local first = H.Dg().chestInput({ Id = "D1", Floor = 3, Seed = 0 }, 1)
					if not seen[first] then
						seen[first] = true
						distinct = distinct + 1
					end
				end
			end)
			Random.new = origNew
			if origG then
				methods.GenerateGUID = origG
			end
			return okR, errR, distinct, draws, news
		end
		if T.check(origG ~= nil, "(setup) secret (e): the mock's HttpService:GenerateGUID can be held") then
			local ok0, err0, d0, draws0, news0 = starts(200, false, false)
			local ok1, err1, d1 = starts(2000, true, false)
			local ok2, err2, d2 = starts(200, false, true)
			local ok3, err3, d3 = starts(200, true, true)
			H.Dg().chestServerStart()
			T.info(fmt("*hc_chest_secret (e): distinct first inputs: both free %d of 200, GUID held %d of 2000, generator held %d of 200, both held %d of 200; %d generators, %d integers drawn in 200 starts",
				d0, d1, d2, d3, news0, draws0))
			T.check(ok0 and ok1 and ok2 and ok3, "(setup) secret (e): the four rounds of server starts ran", tostring(err0 or err1 or err2 or err3))
			T.check(d3 == 1, "secret (e): with the GUID and the generator both held, every server start rolls the same first input (the two are the whole secret: not the clock, not a counter)", d3 .. " distinct")
			T.check(d1 >= 1990, "secret (e): with the GUID held to one constant, 2000 server starts in one mock second still roll >= 1990 distinct first inputs (the engine-seeded generator alone carries the secret)",
				d1 .. " of 2000")
			T.check(d2 >= 199, "secret (e): with the generator held to one seed, the GUID alone gives 200 server starts >= 199 distinct first inputs (the GUID reaches the keys)", d2 .. " of 200")
			T.check(news0 == 200 and draws0 >= 200 * 6, "secret (e): a server start makes one generator and draws at least one integer a round key (6) from it",
				fmt("%d generators, %d draws in 200 starts", news0, draws0))
			-- fix round 3: ALL six draws reach the keys. The GUID held and the generator scripted (its integers a fixed
			-- list): a start with the same list twice rolls the same four first inputs, and changing only draw i
			-- (i = 1..6) changes them. Six integers drawn but one used (a 31-bit secret) is red here
			local function scripted(changeAt)
				local okS2, res = pcall(function()
					methods.GenerateGUID = function()
						return "0f8fad5b-d9cb-469f-a165-70867728950e"
					end
					Random.new = function()
						local j = 0
						local fake = {}
						function fake.NextInteger(_, lo, hi)
							j = j + 1
							local v = (j * 7919 * 104729 + 12345) % 2147483647
							if j == changeAt then
								v = (v + 987654321) % 2147483647
							end
							lo, hi = lo or 0, hi or 2147483646
							return lo + v % (hi - lo + 1)
						end
						function fake.NextNumber(_, a, b)
							a, b = a or 0, b or 1
							return a + (b - a) * 0.5
						end
						return fake
					end
					H.Dg().chestServerStart()
					local fakeRun = { Id = "D1", Floor = 3, Seed = 0 }
					local t = {}
					for s = 1, SLOTS do
						t[s] = tostring(H.Dg().chestInput(fakeRun, s))
					end
					return table.concat(t, ",")
				end)
				Random.new = origNew
				methods.GenerateGUID = origG
				return okS2 and res or ("error " .. tostring(res))
			end
			local base1, base2 = scripted(0), scripted(0)
			local sameDraw = {}
			for i = 1, 6 do
				if scripted(i) == base1 then
					sameDraw[#sameDraw + 1] = i
				end
			end
			H.Dg().chestServerStart()
			T.check(base1 == base2 and not base1:find("error", 1, true), "(setup) secret (e): the GUID held and the generator scripted, two starts roll the same first inputs", base1 .. " / " .. base2)
			T.check(#sameDraw == 0, "secret (e): every one of the six integers a start draws reaches the chest inputs (changing draw i alone, i = 1..6, changes the first four inputs)",
				"no change for draw " .. table.concat(sameDraw, ","))
		end
		-- fix round 3: ALL six round keys are used. Through the Chest table: change key i alone (i = 1..6) and at least
		-- 900 of the inputs of counters 1..1000 change (a round that reads another round's key leaves them all)
		local chestT = X.chestTable()
		if T.check(chestT ~= nil and type(chestT.perm) == "function" and type(chestT.keys) == "table" and #chestT.keys == 6, "(setup) secret (e): the six round keys and the permutation can be read") then
			local origKeys = chestT.keys
			local baseOut = {}
			for u = 1, 1000 do
				baseOut[u] = chestT.perm(u)
			end
			local moved = {}
			local okK, errK = pcall(function()
				for i = 1, 6 do
					local ks = { unpack(origKeys) }
					ks[i] = (ks[i] + 1234567891) % 2147483647
					chestT.keys = ks
					local n = 0
					for u = 1, 1000 do
						if chestT.perm(u) ~= baseOut[u] then
							n = n + 1
						end
					end
					moved[i] = n
				end
			end)
			chestT.keys = origKeys
			local weak = {}
			for i = 1, 6 do
				if not (moved[i] and moved[i] >= 900) then
					weak[#weak + 1] = fmt("key %d moves %s", i, tostring(moved[i]))
				end
			end
			T.info("*hc_chest_secret (e): inputs of 1000 counters changed by each key alone: " .. table.concat(moved, ", "))
			T.check(okK and #weak == 0, "secret (e): every one of the six round keys is used (changing key i alone, i = 1..6, changes at least 900 of the inputs of counters 1..1000)",
				tostring(errK or "") .. table.concat(weak, "; "))
		end
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_odds
	------------------------------------------------------------------------------------------------
	function X.kindKey(c)
		return c.Kind == "Gems" and ("Gems" .. tostring(c.Amount)) or c.Kind
	end
	-- the catalog's odds of floor f (BattleCatalog.Dungeon: floors 1-2 Cash 70 / Tokens 30; from 3 Cash 60 / Tokens 30 /
	-- 2 Gems 8 / 5 Gems 2)
	function X.odds(f)
		if f <= 2 then
			return { Cash = 0.70, Tokens = 0.30 }
		end
		return { Cash = 0.60, Tokens = 0.30, Gems2 = 0.08, Gems5 = 0.02 }
	end

	S.hc_chest_odds = H.scenario("hc_chest_odds", function(add)
		local real = H.spy.real
		-- the roll copy is DungeonChest's own (checked against the catalog, every run)
		local agree = true
		for i = 1, 400 do
			local f = 1 + (i % 7)
			local seed = (i * 104729 + 7) % M
			local roll = X.roll(f, seed)
			local c = real(f, seed)
			local want = (f <= 2) and (roll <= 70 and "Cash" or "Tokens") or (roll <= 60 and "Cash" or roll <= 90 and "Tokens" or roll <= 98 and "Gems2" or "Gems5")
			agree = agree and X.kindKey(c) == want
		end
		T.check(agree, "odds: (setup) the test's roll copy gives DungeonChest's kind for 400 inputs")
		local dg = H.Dg()
		if not T.check(type(dg.chestServerStart) == "function" and type(dg.chestInput) == "function", "odds (a): the lane's Dg.chestServerStart / Dg.chestInput are there") then
			return
		end
		-- (a) floors 1..7: the new inputs (five fresh servers a floor, 1000 fake runs each, the four slots) against the
		-- base formula's inputs (runSeed of a pseudo-random leader / counter + slot x 7919) and against the catalog
		local N, SECRETS = 20000, 5
		local rolls, rollN = {}, 0
		for r = 1, 100 do
			rolls[r] = 0
		end
		local amounts = {}
		local lcg = 12345
		local function nextInt(n)
			lcg = (lcg * 48271) % M
			return lcg % n
		end
		local worst = { chi = 0 }
		local allOk, twoOk = true, true
		-- fix round 3: floors 3..7 pooled (one odds table: 100 000 inputs), so a skew too small for one floor's 20 000
		-- (one best chest in eight kept back) still shows
		local pooled, pooledN = {}, 0
		local lines = {}
		for f = 1, 7 do
			local new, old = {}, {}
			for i = 1, N / SLOTS do
				if (i - 1) % (N / SLOTS / SECRETS) == 0 then
					dg.chestServerStart()
				end
				local fake = { Id = "D" .. i, Floor = f, Seed = 0 }
				for slot = 1, SLOTS do
					local input = dg.chestInput(fake, slot)
					local c = real(f, input)
					local key = X.kindKey(c)
					new[key] = (new[key] or 0) + 1
					if f >= 3 then
						pooled[key] = (pooled[key] or 0) + 1
						pooledN = pooledN + 1
					end
					amounts["new " .. f .. " " .. key .. " " .. tostring(c.Amount) .. " " .. tostring(c.Seconds)] = true
					local roll = X.roll(f, input)
					rolls[roll] = rolls[roll] + 1
					rollN = rollN + 1
				end
				local leader, seq = 1 + nextInt(2000000000), 1 + nextInt(100000)
				local seed = (leader * 31 + seq * 7919 + f * 131) % M
				for slot = 1, SLOTS do
					local c = real(f, seed + slot * 7919)
					local key = X.kindKey(c)
					old[key] = (old[key] or 0) + 1
					amounts["old " .. f .. " " .. key .. " " .. tostring(c.Amount) .. " " .. tostring(c.Seconds)] = true
				end
			end
			local p = X.odds(f)
			local chi, chi2, df = 0, 0, -1
			for k, q in pairs(p) do
				local e = q * N
				chi = chi + ((new[k] or 0) - e) ^ 2 / e
				local a, b = new[k] or 0, old[k] or 0
				if a + b > 0 then
					chi2 = chi2 + (a - b) ^ 2 / (a + b)
				end
				df = df + 1
			end
			local extra = 0
			for k, n in pairs(new) do
				if not p[k] then
					extra = extra + n
				end
			end
			local okF = chi < CHI[df] and extra == 0
			local okT = chi2 < CHI[df]
			allOk = allOk and okF
			twoOk = twoOk and okT
			lines[#lines + 1] = fmt("f%d chi %.2f two %.2f (Cash %d/%d Tokens %d/%d Gems2 %d/%d Gems5 %d/%d)", f, chi, chi2, new.Cash or 0, old.Cash or 0, new.Tokens or 0, old.Tokens or 0,
				new.Gems2 or 0, old.Gems2 or 0, new.Gems5 or 0, old.Gems5 or 0)
		end
		dg.chestServerStart()
		T.check(allOk, "odds (a): floors 1..7, 20 000 new chest inputs a floor (five fresh secrets x 4000) roll the catalog's odds (chi-square p > 1e-4; no other kind)", table.concat(lines, " | "))
		T.check(twoOk, "odds (a): ... and the same odds as 20 000 inputs of the base formula a floor (two-sample chi-square p > 1e-4)", table.concat(lines, " | "))
		do
			local p3 = X.odds(3)
			local chiP, extraP = 0, 0
			for k, q in pairs(p3) do
				local ex = q * pooledN
				chiP = chiP + ((pooled[k] or 0) - ex) ^ 2 / ex
			end
			for k, n in pairs(pooled) do
				if not p3[k] then
					extraP = extraP + n
				end
			end
			local line = fmt("chi %.2f over %d: Cash %d Tokens %d Gems2 %d Gems5 %d", chiP, pooledN, pooled.Cash or 0, pooled.Tokens or 0, pooled.Gems2 or 0, pooled.Gems5 or 0)
			T.info("*hc_chest_odds (a) floors 3..7 pooled: " .. line)
			T.check(pooledN == 100000 and extraP == 0 and chiP < CHI[3], "odds (a): floors 3..7 pooled (100 000 new inputs, one odds table) roll the catalog's odds (chi-square df 3 < " .. CHI[3] .. ")", line)
		end
		local chiR = 0
		local e = rollN / 100
		for r = 1, 100 do
			chiR = chiR + (rolls[r] - e) ^ 2 / e
		end
		T.info("*hc_chest_odds (a): " .. table.concat(lines, " | ") .. fmt(" | roll chi %.1f over %d", chiR, rollN))
		T.check(chiR < CHI[99], "odds (a): the roll 1..100 of the new inputs is uniform (chi-square df 99 < " .. CHI[99] .. ")", fmt("chi %.1f over %d rolls", chiR, rollN))
		local onlyNew, onlyOld = {}, {}
		for k in pairs(amounts) do
			local twin = k:sub(1, 3) == "new" and ("old" .. k:sub(4)) or ("new" .. k:sub(4))
			if not amounts[twin] then
				if k:sub(1, 3) == "new" then
					onlyNew[#onlyNew + 1] = k
				else
					onlyOld[#onlyOld + 1] = k
				end
			end
		end
		T.check(#onlyNew == 0 and #onlyOld == 0, "odds (a): every floor pays the same amounts per kind with the new inputs as with the base formula's", table.concat(onlyNew, ",") .. " / " .. table.concat(onlyOld, ","))

		-- (b) the payer pays the catalog's drop of the input it rolled (Tokens / Gems exactly; Cash its Seconds of income,
		-- at least the catalog's Amount), and the Chest message says so
		local P = add(H.player("OddsPay", 2))
		local run = H.padRun({ P }, 3)
		if not T.check(run ~= nil, "(setup) odds (b): a solo run on floor 3") then
			return
		end
		-- the run's four inputs pinned (server-only run table) to the first inputs that roll Cash, Tokens, 2 Gems and 5
		-- Gems on floor 3, so the auto pick (slots 1..4 in order) pays every branch of the payer
		local order = { "Cash", "Tokens", "Gems2", "Gems5" }
		local pick = {}
		local x = 0
		while x < 100000 and not (pick.Cash and pick.Tokens and pick.Gems2 and pick.Gems5) do
			x = x + 1
			local key = X.kindKey(real(3, x))
			pick[key] = pick[key] or x
		end
		if not T.check(pick.Cash and pick.Tokens and pick.Gems2 and pick.Gems5, "(setup) odds (b): an input of every kind found on floor 3") then
			return
		end
		run.ChestIn = { pick.Cash, pick.Tokens, pick.Gems2, pick.Gems5 }
		H.toTreasure(run)
		local tamper = H.tamper() == "pay" and 1 or 0
		if tamper == 1 then
			T.info("*hc_chest_odds: " .. TAMPER_VAR .. "=pay: the expected amount is read + 1 for this run")
		end
		local ds = H.DS()
		local uid = P.UserId
		local m = run.Members[uid]
		local paidOk, viaChestIn, shown = true, true, {}
		local paidKinds = {}
		local msgKeysOk, msgKeyLines = true, {}
		for _ = 1, SLOTS do
			run.Chests[uid] = "Closed"
			local w0 = { Cash = ds.GetCash(P) or 0, Tokens = ds.GetTokens(P) or 0, Gems = ds.GetGems(P) or 0 }
			local from = #H.spy.list
			local markC = K.logSize()
			local ok, got = dg.openChest(run, m, nil, true)
			advance(0.05)
			local call = H.spy.list[from + 1]
			local msg = H.dstates(P, "Chest", markC)[1]
			if not (ok and call and type(got) == "table" and msg) then
				paidOk = false
			else
				local want = real(call.floor, call.input)
				local w1 = { Cash = ds.GetCash(P) or 0, Tokens = ds.GetTokens(P) or 0, Gems = ds.GetGems(P) or 0 }
				local delta = w1[want.Kind] - w0[want.Kind]
				local wantAmount = want.Amount + tamper
				local okAmount
				if want.Kind == "Cash" then
					okAmount = msg.Amount >= wantAmount and delta == msg.Amount
				else
					okAmount = msg.Amount == wantAmount and delta == wantAmount
				end
				paidOk = paidOk and msg.Kind == want.Kind and got.Kind == want.Kind and okAmount
				-- fix round 2: the opened chest only, nothing about the others (a peek at their kinds)
				local keys = {}
				for k in pairs(msg) do
					keys[#keys + 1] = tostring(k)
				end
				table.sort(keys)
				local keyLine = table.concat(keys, ",")
				msgKeysOk = msgKeysOk and keyLine == "Amount,Kind,Slot" and msg.Slot == got.Slot
				msgKeyLines[keyLine] = true
				paidKinds[X.kindKey(want)] = (paidKinds[X.kindKey(want)] or 0) + 1
				viaChestIn = viaChestIn and call.input == dg.chestInput(run, got.Slot)
				shown[#shown + 1] = fmt("slot %d %s %s (paid %s)", got.Slot, tostring(msg.Kind), tostring(msg.Amount), tostring(delta))
			end
		end
		T.check(paidOk, "odds (b): each of the four chests pays exactly the catalog's drop of the input the payer rolled (kind, amount, wallet, the Chest message)", table.concat(shown, "; "))
		T.check(viaChestIn, "odds (b): the payer rolled the run's own chest input in every slot (Dg.chestInput)")
		local seenLines = {}
		for l in pairs(msgKeyLines) do
			seenLines[#seenLines + 1] = "[" .. l .. "]"
		end
		T.check(msgKeysOk and #shown == SLOTS, "odds (b): each Chest message holds exactly Kind, Amount and Slot of the chest opened (no field about the other chests)", table.concat(seenLines, " "))
		local every = true
		for _, k in ipairs(order) do
			every = every and paidKinds[k] == 1
		end
		T.check(every, "odds (b): the four paid chests were one Cash, one Tokens, one 2 Gems and one 5 Gems (every payout branch paid and compared)", table.concat(shown, "; "))
		H.DGS().Quit(P)
		advance(0.1)

		-- (b), fix round 3: the same four chests PICKED BY HAND, the way a player does (standing at chest N, the
		-- DungeonRequest remote "Chest", N): each pays exactly the catalog's drop of its input, once, and nothing else
		local run2 = H.padRun({ P }, 3)
		if not T.check(run2 ~= nil, "(setup) odds (b): a second solo run on floor 3 (the chests picked by hand)") then
			return
		end
		run2.ChestIn = { pick.Cash, pick.Tokens, pick.Gems2, pick.Gems5 }
		H.toTreasure(run2)
		local m2 = run2.Members[uid]
		local handOk, handShown, handKinds = m2 ~= nil, {}, {}
		for slot = 1, SLOTS do
			run2.Chests[uid] = "Closed"
			local w0 = { Cash = ds.GetCash(P) or 0, Tokens = ds.GetTokens(P) or 0, Gems = ds.GetGems(P) or 0 }
			local from = #H.spy.list
			local msg = H.pickAt(run2, P, slot)
			advance(0.05)
			local call = H.spy.list[from + 1]
			local w1 = { Cash = ds.GetCash(P) or 0, Tokens = ds.GetTokens(P) or 0, Gems = ds.GetGems(P) or 0 }
			if not (call and type(msg) == "table" and #H.spy.list - from == 1 and call.input == run2.ChestIn[slot]) then
				handOk = false
				handShown[#handShown + 1] = fmt("chest %d: %d rolls, input %s (its own %s), message %s", slot, #H.spy.list - from, tostring(call and call.input), tostring(run2.ChestIn[slot]), X.ser(msg))
			else
				local want = real(call.floor, call.input)
				local wantAmount = want.Amount + tamper
				local okAmount = true
				for _, kind in ipairs({ "Cash", "Tokens", "Gems" }) do
					local delta = w1[kind] - w0[kind]
					if kind == want.Kind then
						if kind == "Cash" then
							okAmount = okAmount and msg.Amount >= wantAmount and delta == msg.Amount
						else
							okAmount = okAmount and msg.Amount == wantAmount and delta == wantAmount
						end
					else
						okAmount = okAmount and delta == 0
					end
				end
				handOk = handOk and okAmount and msg.Kind == want.Kind and msg.Slot == slot
				handKinds[X.kindKey(want)] = (handKinds[X.kindKey(want)] or 0) + 1
				handShown[#handShown + 1] = fmt("chest %d %s %s (Cash +%d Tokens +%d Gems +%d)", slot, tostring(msg.Kind), tostring(msg.Amount), w1.Cash - w0.Cash, w1.Tokens - w0.Tokens, w1.Gems - w0.Gems)
			end
		end
		local everyHand = true
		for _, k in ipairs(order) do
			everyHand = everyHand and handKinds[k] == 1
		end
		T.check(handOk and everyHand,
			"odds (b): the four chests PICKED BY HAND (Cash, Tokens, 2 Gems, 5 Gems; standing at each, the remote) each pay exactly the catalog's drop of the input rolled, once, into the right wallet and no other",
			table.concat(handShown, "; "))
		H.DGS().Quit(P)
		advance(0.1)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_view (fix round 2): what a client can read does not depend on the chests (non-interference)
	------------------------------------------------------------------------------------------------
	-- everything a client can read of the world: every instance outside ServerStorage / ServerScriptService (that it
	-- is there, its attributes, the properties of X.PROPS), one map path -> text
	function X.view()
		local out, dup, nInst, nKeys = {}, {}, 0, 0
		local function put(key, val)
			local n = (dup[key] or 0) + 1
			dup[key] = n
			out[n == 1 and key or (key .. " #" .. n)] = val
			nKeys = nKeys + 1
		end
		local skip = { ServerStorage = true, ServerScriptService = true }
		for _, svc in ipairs(game:GetChildren()) do
			if not skip[svc.Name] then
				local list = { svc }
				local okD, desc = pcall(function()
					return svc:GetDescendants()
				end)
				if okD and type(desc) == "table" then
					for _, d in ipairs(desc) do
						list[#list + 1] = d
					end
				end
				for _, inst in ipairs(list) do
					nInst = nInst + 1
					local okN, path = pcall(function()
						return inst:GetFullName()
					end)
					path = okN and path or tostring(inst.Name)
					put(path .. " <is>", "1")
					local okA, attrs = pcall(function()
						return inst:GetAttributes()
					end)
					if okA and type(attrs) == "table" then
						for k, v in pairs(attrs) do
							put(path .. " @" .. tostring(k), X.ser(v))
						end
					end
					-- (hc-small3) under a chest's ChestBox every property X.derived finds; elsewhere X.PROPS (see X.derived)
					local under = path:find("ChestBox", 1, true) ~= nil
					;(under and X.propsAll or X.props)(inst, function(prop, text)
						put(path .. " ." .. prop, text)
					end)
					-- fix round 3: the CollectionService tags of every instance (they replicate; the dungeon drives client
					-- effects through them) and, under a chest's ChestBox, where it stands and how it is turned
					local tags = X.tags(inst)
					if tags ~= "" then
						put(path .. " <tags>", tags)
					end
					if path:find("ChestBox", 1, true) then
						local pose = X.pose(inst)
						if pose then
							put(path .. " .CFrame", pose)
						end
					end
				end
			end
		end
		return out, nInst, nKeys
	end
	-- (fix round 3) an instance's tags as one sorted text ("" for none)
	function X.tags(inst)
		local okT, tags = pcall(function()
			return inst:GetTags()
		end)
		if not (okT and type(tags) == "table") or #tags == 0 then
			return ""
		end
		local c = {}
		for i, t in ipairs(tags) do
			c[i] = tostring(t)
		end
		table.sort(c)
		return table.concat(c, ",")
	end
	-- (fix round 3) a number to 0.01 (no "-0.00"), and a CFrame (of the instance, or `cf`) as its 12 components
	function X.r2(x)
		return string.format("%.2f", math.floor(x * 100 + 0.5) / 100)
	end
	function X.pose(inst, cf)
		if cf == nil then
			local okC, v = pcall(function()
				return inst.CFrame
			end)
			if not okC or v == nil then
				return nil
			end
			local okTy, ty = pcall(typeof, v)
			if not (okTy and ty == "CFrame") then
				return nil
			end
			cf = v
		end
		local parts = { cf:GetComponents() }
		for i, x in ipairs(parts) do
			parts[i] = X.r2(x)
		end
		return table.concat(parts, " ")
	end
	-- fix round 3: the remote traffic is attributed to the code that sent it. While hc_chest_view runs, a hook on the
	-- mock's remote log marks every message sent with DungeonService's code on the call stack (its own FireClient
	-- sites, a task it spawned or delayed, a service it called that sends at once). Only those are compared; every
	-- other service's traffic runs on its own clock (the leaderboard's 240 s push, the arena broadcasts, the daily
	-- push: fix round 2 compared them and was red or green by where the mock clock stood) and is left out, counted by
	-- remote. hc_chest_pin pins DungeonService's own remote sites (FireClient twice: DungeonState and Notify).
	function X.attributeOn()
		local prev = Mock._onRemote
		X.prevOnRemote = prev
		X.attributing = true
		Mock._onRemote = function(entry)
			local from = false
			if type(debug) == "table" and type(debug.getinfo) == "function" then
				for level = 2, 80 do
					local info = debug.getinfo(level, "S")
					if not info then
						break
					end
					if tostring(info.source):find("DungeonService", 1, true) then
						from = true
						break
					end
				end
			end
			entry.hcFromDungeon = from
			if prev then
				return prev(entry)
			end
		end
	end
	function X.attributeOff()
		if X.attributing then
			Mock._onRemote = X.prevOnRemote
			X.attributing = false
		end
	end
	-- one message as a comparable line, or nil (left out: another service's message). DungeonState as sent but Power /
	-- LevelUps / Clears / Runs (the pets' levels and the player's run counters grow from run to run here); Notify (the
	-- dungeon's toasts) as sent, digits kept; any other remote the dungeon's code makes send at once (ProfileSync: the
	-- wallet) with its numbers masked
	function X.lineOf(e)
		if e.kind == "server" or not e.hcFromDungeon then
			return nil
		end
		local text = X.ser(e.args)
		if e.remote == "DungeonState" then
			text = text:gsub("Power=%d+", "Power=#"):gsub("LevelUps=%d+", "LevelUps=#"):gsub("Clears=%d+", "Clears=#"):gsub("Runs=%d+", "Runs=#")
		elseif e.remote ~= "Notify" then
			text = text:gsub("[%d%.]+", "#")
		end
		return tostring(e.remote) .. " to " .. tostring(e.userId or e.kind) .. " " .. text
	end
	-- the dungeon's payloads since `mark`: to one player (in order) and to all (in order); `left` counts the rest by remote
	function X.remoteView(mark)
		local one, all, left = {}, {}, {}
		local log = Mock.RemoteLog
		for i = (mark or 0) + 1, #log do
			local e = log[i]
			if e.kind ~= "server" then
				local line = X.lineOf(e)
				if line == nil then
					local key = tostring(e.remote) .. (e.kind == "all" and " (to all)" or "")
					left[key] = (left[key] or 0) + 1
				elseif e.kind == "all" then
					all[#all + 1] = line
				else
					one[#one + 1] = line
				end
			end
		end
		return one, all, left
	end
	-- keys of the world view that move with the clock or the wallet here (never with a chest)
	function X.viewNoise(k)
		return k:find("^ReplicatedStorage%.MeshLibrary%.") ~= nil or k:find("EventBoard", 1, true) ~= nil or k:find("leaderstats", 1, true) ~= nil
			or k:find("^Players%.[^ ]+ @Cash") ~= nil or k:find("^Players%.[^ ]+ @CloudTokens") ~= nil or k:find("^Players%.[^ ]+ @EquippedInfo") ~= nil
	end
	function X.diffMaps(a, b)
		local d = {}
		for k, v in pairs(a) do
			if b[k] ~= v and not X.viewNoise(k) then
				d[#d + 1] = k .. " : " .. tostring(v):sub(1, 110) .. " | " .. tostring(b[k]):sub(1, 110)
			end
		end
		for k, v in pairs(b) do
			if a[k] == nil and not X.viewNoise(k) then
				d[#d + 1] = k .. " : nil | " .. tostring(v):sub(1, 110)
			end
		end
		table.sort(d)
		return d
	end
	function X.diffLists(a, b)
		local d = {}
		for i = 1, math.max(#a, #b) do
			if a[i] ~= b[i] then
				local sa, sb = tostring(a[i]), tostring(b[i])
				local at = 1
				while at <= #sa and at <= #sb and sa:sub(at, at) == sb:sub(at, at) do
					at = at + 1
				end
				d[#d + 1] = "#" .. i .. " differs at char " .. at .. ": ..." .. sa:sub(math.max(1, at - 70), at + 70) .. "... | ..." .. sb:sub(math.max(1, at - 70), at + 70) .. "..."
			end
		end
		return d
	end
	function X.diffSets(a, b)
		local sa, sb, d = {}, {}, {}
		for _, l in ipairs(a) do
			sa[l] = true
		end
		for _, l in ipairs(b) do
			sb[l] = true
		end
		for l in pairs(sa) do
			if not sb[l] then
				d[#d + 1] = "only A: " .. l:sub(1, 600)
			end
		end
		for l in pairs(sb) do
			if not sa[l] then
				d[#d + 1] = "only B: " .. l:sub(1, 600)
			end
		end
		table.sort(d)
		return d
	end
	-- the dungeon's own messages to the player (in order) and the rest (the Lobby list, re-sent on a clock, and the
	-- other services' masked lines, which interleave by the clock: compared as a set)
	function X.dungeonOnly(list, want)
		local out = {}
		for _, l in ipairs(list) do
			local mine = l:find("^DungeonState to ") ~= nil and not l:find("{1=s:Lobby,", 1, true)
			if mine == want then
				out[#out + 1] = l
			end
		end
		return out
	end
	-- every difference a client could see between two servers' snapshots `a` and `b` (fields world / one / all)
	function X.differences(a, b)
		local d = {}
		local function add(what, list)
			for _, l in ipairs(list) do
				d[#d + 1] = what .. ": " .. l
			end
		end
		add("world", X.diffMaps(a.world, b.world))
		add("the dungeon's messages in order", X.diffLists(X.dungeonOnly(a.one, true), X.dungeonOnly(b.one, true)))
		add("the other payloads to the player", X.diffSets(X.dungeonOnly(a.one, false), X.dungeonOnly(b.one, false)))
		add("broadcasts", X.diffSets(a.all, b.all))
		return d
	end
	function X.snap(mark)
		local world, nInst, nKeys = X.view()
		local one, all, left = X.remoteView(mark)
		return { world = world, one = one, all = all, left = left, nInst = nInst, nKeys = nKeys }
	end

	-- (hc-small3, gate 4 critic: hc_chest_view red on the correct product at clock phase 10703) the Double Rewards hour
	-- as EventService keeps it: seconds to its next edge (a start, or the end of a running hour); nil when unreadable
	function X.drEdge()
		local ev = H.req("server/Services/EventService")
		if not ev then
			return nil
		end
		local e = nil
		local okS, untilS = pcall(ev.SecondsUntil, "DoubleRewards")
		if okS and type(untilS) == "number" then
			e = untilS
		end
		local okD, d = pcall(ev.GetDouble)
		if okD and type(d) == "table" and type(d.EndsIn) == "number" then
			e = e and math.min(e, d.EndsIn) or d.EndsIn
		end
		return e
	end
	function X.drOn()
		return workspace:GetAttribute("DoubleRewards") == true
	end
	-- hc_chest_view_edge's hook (run where the three servers' loop starts): the next Double Rewards START placed
	-- X.EDGE_AHEAD s ahead, between server 1's last snapshot (about +40 s) and server 2's first (about +73 s)
	X.EDGE_AHEAD = 55
	-- the view runs past a Double Rewards edge due within this many seconds (the comparison takes about 120 s)
	X.DR_CLEAR = 400
	function X.edgeAhead()
		local e = X.drEdge()
		if not T.check(e ~= nil, "(setup) view edge: EventService's Double Rewards schedule can be read (SecondsUntil / GetDouble)") then
			return
		end
		-- a running hour first ends (its end is an edge too), so the next edge is a start; (fix round 4) a start closer than
		-- X.EDGE_AHEAD is run past too, with its hour (the scenario entered less than 55 s before one was red on the setup line)
		local guard = 0
		while e and (X.drOn() or e < X.EDGE_AHEAD) and guard < 4 do
			Mock.Advance(e + 2, 1)
			e = X.drEdge()
			guard = guard + 1
		end
		if e and e > X.EDGE_AHEAD + 10 then
			Mock.Advance(e - X.EDGE_AHEAD - 10, 5)
			e = X.drEdge()
		end
		if e and e > X.EDGE_AHEAD then
			Mock.Advance(e - X.EDGE_AHEAD, 0.5)
		end
		advance(0.05)
		local e2 = X.drEdge()
		X.edgeAt = e2
		T.check(e2 ~= nil and not X.drOn() and math.abs(e2 - X.EDGE_AHEAD) <= 2,
			"(setup) view edge: as the three servers start, Double Rewards is off and its next start is " .. X.EDGE_AHEAD .. " s ahead (inside the comparison)", fmt("%s s, on %s", tostring(e2), tostring(X.drOn())))
	end
	function X.viewRun(add, pre)
		local dgs, dg = H.DGS(), H.Dg()
		local real = H.spy.real
		local L = add(H.player("ViewLead", 3))
		-- fix round 3: a party of two (Q still owes a chest while L picks and while L leaves: a peek only a party sees)
		local Q = add(H.player("ViewMate", 3))
		-- two inputs of every kind on floor 3 (A and B)
		local function kindsOf(start)
			local pick, x = {}, start
			while x < start + 200000 and not (pick.Cash and pick.Tokens and pick.Gems2 and pick.Gems5) do
				x = x + 1
				local key = X.kindKey(real(3, x))
				pick[key] = pick[key] or x
			end
			return pick, x
		end
		local pickA, xA = kindsOf(0)
		local pickB = kindsOf(xA)
		if not T.check(pickA.Gems5 and pickB.Gems5 and pickA.Cash ~= pickB.Cash, "(setup) view: two inputs of every kind found on floor 3") then
			return
		end
		-- slot 1 Cash on all three (the chest the player picks: the same drop); the chests left closed hold four Cash on
		-- server 1 and 5 Gems / 2 Gems / Tokens on servers 2 and 3. Every input differs between neighbouring servers
		local PIN = {
			{ pickA.Cash, pickB.Cash, pickA.Cash, pickB.Cash },
			{ pickB.Cash, pickA.Gems5, pickA.Gems2, pickA.Tokens },
			{ pickA.Cash, pickB.Gems5, pickB.Gems2, pickB.Tokens },
		}
		-- a warm-up run, so the first clear / the board / the best floor are the same for the three servers
		local warm = H.padRun({ L, Q }, 3)
		if not T.check(warm ~= nil, "(setup) view: the warm-up run (the same party)") then
			return
		end
		H.toTreasure(warm)
		warm.Chests[L.UserId] = "Opened"
		warm.Chests[Q.UserId] = "Opened"
		dgs.Quit(Q)
		dgs.Quit(L)
		advance(0.1)
		H.quietServer()
		local S0 = H.St().seq + 1000
		local views = {}
		local proofAlcove, proofAfter = nil, nil
		local proofTag, proofPose, proofLeft = nil, nil, nil
		if pre then
			pre()
		end
		-- (hc-small3) the three servers take about two minutes of the mock clock: a Double Rewards edge (a start, or the
		-- end of a running hour) closer than X.DR_CLEAR is run past first, so all twelve snapshots see one Double Rewards
		-- state (an edge between two servers doubles one End message's Tokens and flips a Workspace attribute: the
		-- clock, not a chest)
		X.drDodged = nil
		for _ = 1, 3 do
			local e = X.drEdge()
			if not (e and e < X.DR_CLEAR) then
				break
			end
			Mock.Advance(math.max(0, e) + 2, 1)
			advance(0.05)
			X.drDodged = (X.drDodged or 0) + 1
		end
		if X.drDodged then
			T.info(fmt("*hc_chest_view: a Double Rewards edge was due inside the comparison: run past it %d time(s) (Double Rewards now %s, next edge in %s s)", X.drDodged, tostring(X.drOn()), tostring(X.drEdge())))
		end
		-- (hc-small3) the Double Rewards state at every snapshot (an edge inside the comparison flips the Workspace attribute
		-- and doubles the End message's Tokens on one server and not the next: not a chest leak)
		local dr = {}
		local t0 = Mock.Clock.now
		X.attributeOn()
		local okS, errS = pcall(function()
			for i = 1, 3 do
				H.quietServer()
				-- (fix round 3) the same public state on every server: the pets' levels set back (the End message lists
				-- the level-ups of the run)
				for _, p in ipairs({ L, Q }) do
					local prof = H.DS().GetProfile(p)
					for _, id in ipairs(PETS) do
						prof.PetLevels[id] = { Level = 5, Xp = 0 }
					end
					H.DS().MarkDirty(p)
				end
				advance(0.3)
				H.St().seq = S0
				dg.chestServerStart()
				local mark = K.logSize()
				local run = H.padRun({ L, Q }, 3)
				if not run then
					error("view: no run on server " .. i, 0)
				end
				local v = { id = run.Id, seed = run.Seed, own = {} }
				for s = 1, SLOTS do
					v.own[s] = dg.chestInput(run, s)
				end
				v.hall = X.snap(mark)
				dr[#dr + 1] = fmt("server %d hall +%.0fs %s", i, Mock.Clock.now - t0, tostring(X.drOn()))
				run.ChestIn = { unpack(PIN[i]) }
				H.toTreasure(run)
				-- the Lobby list goes to a client at most once a second (K.LOBBY_GAP) and an owed one on the next heartbeat:
				-- waited out, so the alcove's row is in every server's list whatever the clock was
				advance(1.6)
				v.state = run.State
				v.alcove = X.snap(mark)
				dr[#dr + 1] = fmt("server %d alcove +%.0fs %s", i, Mock.Clock.now - t0, tostring(X.drOn()))
				local kinds = {}
				for s = 1, SLOTS do
					kinds[s] = X.kindKey(real(3, run.ChestIn[s]))
				end
				v.kinds = table.concat(kinds, ",")
				if i == 3 then
					-- the comparison can fail: a light under chest 2 (no attribute, no Value, no text)
					local part = H.chestPart(run, 2)
					if part then
						local shine = Instance.new("PointLight")
						shine.Name = "Shine"
						shine.Parent = part
						proofAlcove = #X.differences(v.alcove, X.snap(mark))
						shine:Destroy()
						-- fix round 3: a tag on chest 2, and chest 4 lifted 0.1 stud (no attribute, child, colour or size)
						part:AddTag("HcChestProbeTag")
						proofTag = #X.differences(v.alcove, X.snap(mark))
						part:RemoveTag("HcChestProbeTag")
					end
					local part4 = H.chestPart(run, 4)
					if part4 then
						local cf0 = part4.CFrame
						part4.CFrame = cf0 + Vector3.new(0, 0.1, 0)
						proofPose = #X.differences(v.alcove, X.snap(mark))
						part4.CFrame = cf0
					end
				end
				-- the player walks to chest 1 and presses E
				local markPick = K.logSize()
				v.msg = H.pickAt(run, L, 1)
				v.chestMsgs = H.dstates(L, "Chest", markPick)
				advance(1.6)
				v.after = X.snap(mark)
				dr[#dr + 1] = fmt("server %d after +%.0fs %s", i, Mock.Clock.now - t0, tostring(X.drOn()))
				if i == 3 then
					-- the comparison can fail after the pick too: an attribute on a chest still closed
					local part = H.chestPart(run, 3)
					if part then
						part:SetAttribute("HcChestProbe", true)
						proofAfter = #X.differences(v.after, X.snap(mark))
						part:SetAttribute("HcChestProbe", nil)
					end
				end
				-- fix round 3: the leader leaves the alcove (its End message) while the mate still owes a chest; what
				-- both are sent and the world are compared again
				v.qOwes = run.Chests[Q.UserId]
				dgs.Quit(L)
				advance(1.6)
				v.qStill = run.Chests[Q.UserId]
				v.left = X.snap(mark)
				dr[#dr + 1] = fmt("server %d left +%.0fs %s", i, Mock.Clock.now - t0, tostring(X.drOn()))
				if i == 3 then
					-- the comparison can fail here too: an attribute on a chest still closed
					local part = H.chestPart(run, 2)
					if part then
						part:SetAttribute("HcChestProbe", true)
						proofLeft = #X.differences(v.left, X.snap(mark))
						part:SetAttribute("HcChestProbe", nil)
					end
				end
				views[i] = v
				-- the mate's chest counted as opened (no auto payout: the wallets stay the same for the next server)
				run.Chests[Q.UserId] = "Opened"
				dgs.Quit(Q)
				advance(0.1)
			end
		end)
		X.attributeOff()
		H.St().seq = math.max(H.St().seq, S0 + 100)
		if not okS then
			error(errS, 0)
		end
		local drSeen = {}
		for _, l in ipairs(dr) do
			drSeen[l:match("(%S+)$")] = true
		end
		T.check(#dr == 12 and X.count(drSeen) == 1,
			"(setup) view: Double Rewards is in one state at all twelve snapshots (no Double Rewards edge inside the comparison; a red here is the test's clock, not a chest)",
			table.concat(dr, ", "))
		local v1, v2, v3 = views[1], views[2], views[3]
		T.check(v1.id == v2.id and v2.id == v3.id and v1.seed == v2.seed and v2.seed == v3.seed and v1.state == "Treasure" and v2.state == "Treasure" and v3.state == "Treasure",
			"(setup) view: three servers, the same run id and public seed, each in the alcove", fmt("%s %s %s", tostring(v1.id), tostring(v2.id), tostring(v3.id)))
		local sameOwn = 0
		for s = 1, SLOTS do
			if v1.own[s] == v2.own[s] or v2.own[s] == v3.own[s] then
				sameOwn = sameOwn + 1
			end
		end
		T.check(sameOwn == 0, "(setup) view: the three servers drew different chest inputs in every slot")
		local chestKeys = 0
		for k in pairs(v1.alcove.world) do
			if k:find("ChestBox", 1, true) then
				chestKeys = chestKeys + 1
			end
		end
		T.info(fmt("*hc_chest_view: %d instances, %d keys a snapshot, %d under a ChestBox; the pinned kinds: server 1 %s; server 2 %s; server 3 %s", v1.alcove.nInst, v1.alcove.nKeys, chestKeys, v1.kinds, v2.kinds,
			v3.kinds))
		T.check(chestKeys >= 16 and (proofAlcove or 0) >= 1 and (proofAfter or 0) >= 1,
			"view: (the comparison can fail) the snapshot holds the alcove's chests and sees a light added under chest 2 before the pick and an attribute on closed chest 3 after it",
			fmt("%d chest keys, %s / %s differences", chestKeys, tostring(proofAlcove), tostring(proofAfter)))
		-- fix round 3: the new parts of the comparison can fail as well: a tag, a chest lifted 0.1 stud, an attribute
		-- after the leader left; a dungeon toast is compared with its digits (two toasts that differ in one digit differ),
		-- another service's message is left out
		local function entry(text, fromDungeon)
			return { kind = "client", remote = "Notify", userId = 1, args = { n = 3, text, "info", 3 }, hcFromDungeon = fromDungeon }
		end
		local digitsKept = X.lineOf(entry("Chest 3 glitters", true)) ~= X.lineOf(entry("Chest 4 glitters", true))
		local otherOut = X.lineOf(entry("Chest 3 glitters", false)) == nil
		T.check((proofTag or 0) >= 1 and (proofPose or 0) >= 1 and (proofLeft or 0) >= 1 and digitsKept and otherOut,
			"view: (the comparison can fail) it sees a tag on chest 2, chest 4 lifted 0.1 stud, an attribute on a closed chest after the leader left, and a digit in a dungeon toast; another service's message is left out",
			fmt("tag %s, lift %s, after leaving %s, digits %s, other left out %s", tostring(proofTag), tostring(proofPose), tostring(proofLeft), tostring(digitsKept), tostring(otherOut)))
		-- the attribution reads the dungeon's own messages (a broken stack read would compare nothing)
		local dungeonLines, toasts = 0, 0
		for _, l in ipairs(v1.left.one) do
			if l:find("^DungeonState to ") then
				dungeonLines = dungeonLines + 1
			elseif l:find("^Notify to ") then
				toasts = toasts + 1
			end
		end
		local leftOut = {}
		for i, v in ipairs(views) do
			local l = {}
			for k, n in pairs(v.left.left) do
				l[#l + 1] = k .. " " .. n
			end
			table.sort(l)
			leftOut[i] = "server " .. i .. ": " .. (#l > 0 and table.concat(l, ", ") or "none")
		end
		T.info(fmt("*hc_chest_view: compared up to the leader's leaving on server 1: %d DungeonState and %d Notify payloads from the dungeon's code, %d other lines, %d broadcasts; left out (other services' clocks): %s",
			dungeonLines, toasts, #v1.left.one - dungeonLines - toasts, #v1.left.all, table.concat(leftOut, "; ")))
		T.check(dungeonLines >= 10, "(setup) view: the attribution finds the dungeon's own DungeonState payloads (the stack read works)", dungeonLines .. " lines")
		T.check(v1.qOwes == "Closed" and v2.qOwes == "Closed" and v3.qOwes == "Closed" and v1.qStill == "Closed" and v2.qStill == "Closed" and v3.qStill == "Closed",
			"(setup) view: the mate still owes a chest when the leader picks and after the leader has left (a party's peek is in reach)",
			fmt("%s/%s %s/%s %s/%s", tostring(v1.qOwes), tostring(v1.qStill), tostring(v2.qOwes), tostring(v2.qStill), tostring(v3.qOwes), tostring(v3.qStill)))
		local okMsg = true
		for _, v in ipairs(views) do
			local keys = {}
			local m = v.chestMsgs[1]
			for k in pairs(type(m) == "table" and m or {}) do
				keys[#keys + 1] = tostring(k)
			end
			table.sort(keys)
			okMsg = okMsg and #v.chestMsgs == 1 and table.concat(keys, ",") == "Amount,Kind,Slot" and m.Slot == 1 and m.Kind == "Cash"
		end
		T.check(okMsg, "view: the pick of chest 1 sends one Chest message with exactly Kind, Amount and Slot (chest 1, Cash) on each server", X.ser(v1.chestMsgs))
		local function compare(name, a, b)
			local d = X.differences(a, b)
			T.info(fmt("*hc_chest_view: %s: %d differences", name, #d))
			for i = 1, math.min(#d, 12) do
				T.info("*      " .. d[i]:sub(1, 700))
			end
			return d
		end
		local h12 = compare("hall, server 1 vs 2 (other secret)", v1.hall, v2.hall)
		local h23 = compare("hall, server 2 vs 3 (other secret)", v2.hall, v3.hall)
		T.check(#h12 + #h23 == 0, "view: in the hall three fresh servers with the same public values and other chest secrets show a client the same instances, attributes, properties and remote payloads",
			(#h12 + #h23) .. " differences")
		local a12 = compare("alcove before a pick, server 1 vs 2 (other secret, other KINDS)", v1.alcove, v2.alcove)
		local a23 = compare("alcove before a pick, server 2 vs 3 (other secret, the same kinds)", v2.alcove, v3.alcove)
		T.check(#a12 + #a23 == 0, "view: in the alcove before any pick the servers show a client the same world and payloads although the four chests hold other inputs and other KINDS",
			(#a12 + #a23) .. " differences")
		local p12 = compare("after the pick of chest 1, server 1 vs 2 (the chests still closed: other KINDS)", v1.after, v2.after)
		local p23 = compare("after the pick of chest 1, server 2 vs 3", v2.after, v3.after)
		T.check(#p12 + #p23 == 0, "view: after the player picks chest 1 (Cash on all three) the servers still show the same world and payloads although the chests still closed hold other KINDS",
			(#p12 + #p23) .. " differences")
		local l12 = compare("after the leader left the alcove, the mate still owing, server 1 vs 2 (other KINDS)", v1.left, v2.left)
		local l23 = compare("after the leader left the alcove, server 2 vs 3", v2.left, v3.left)
		T.check(#l12 + #l23 == 0,
			"view: after the leader leaves the alcove while the mate still owes a chest, the servers show both the same world and payloads (the leader's End message included) although the chests still closed hold other KINDS",
			(#l12 + #l23) .. " differences")
	end
	S.hc_chest_view = H.scenario("hc_chest_view", function(add)
		X.viewRun(add)
	end)
	-- (hc-small3) the same comparison with a Double Rewards start placed inside it (gate 4 critic's phase); the hour it
	-- starts is ended after, so later scenarios find the clock's Double Rewards as the list left it
	S.hc_chest_view_edge = H.scenario("hc_chest_view_edge", function(add)
		local okV, errV = pcall(X.viewRun, add, function()
			X.edgeAhead()
			-- (fix round 4) from wherever the list left the clock: once more with that start only 20 s ahead
			Mock.Advance(math.max(0, (X.drEdge() or 20) - 20), 0.5)
			local e = X.drEdge()
			T.check(e ~= nil and e < X.EDGE_AHEAD and not X.drOn(), "(setup) view edge: a Double Rewards start less than " .. X.EDGE_AHEAD .. " s ahead", tostring(e))
			X.edgeAhead()
		end)
		T.check(okV and (X.drDodged or 0) >= 1, "view edge: the comparison saw the Double Rewards start due inside it and ran past it first", tostring(X.drDodged))
		local ev = H.req("server/Services/EventService")
		if ev and X.drOn() then
			pcall(ev.EndNow, "DoubleRewards")
			advance(0.1)
		end
		if not okV then
			error(errV, 0)
		end
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_member_floors (hc-small3, gate 4 minor): a MEMBER's chest and floors 1, 2 and 5
	------------------------------------------------------------------------------------------------
	S.hc_chest_member_floors = H.scenario("hc_chest_member_floors", function(add)
		local real = H.spy.real
		local ds = H.DS()
		local L = add(H.player("FloorLead", 6))
		local Q = add(H.player("FloorMate", 0))
		local function wallet(p)
			return { Cash = ds.GetCash(p) or 0, Tokens = ds.GetTokens(p) or 0, Gems = ds.GetGems(p) or 0 }
		end
		-- (fix round 4) a Cash chest's amount to the coin: Seconds of the picker's income, at least the catalog's Amount, then the
		-- store's multiplier (none for these players). `income` = the income a leg below gives everybody (nil: the real one)
		local TS = H.St().deps.TycoonService
		local mult = H.St().deps.Multipliers
		local realIncome = TS.IncomePerSecond
		local function cashOf(p, drop)
			local a = math.max(drop.Amount, math.floor((TS.IncomePerSecond(p) or 0) * (drop.Seconds or 30)))
			return mult and mult.Cash(p, a, "Chest") or a
		end
		-- one chest: `p` picks chest `slot` by hand (the remote), or ("auto") leaves the run with a chest owed; returns
		-- rolled-right, paid-right, the line
		local function chestOf(run, p, other, slot, how)
			local w0, o0 = wallet(p), wallet(other)
			local from = #H.spy.list
			local markC = K.logSize()
			local msg
			if how == "auto" then
				H.DGS().Quit(p)
				advance(0.1)
				msg = H.dstates(p, "Chest", markC)[1]
			else
				msg = H.pickAt(run, p, slot)
				advance(0.05)
			end
			local call = H.spy.list[from + 1]
			local n = #H.spy.list - from
			local w1, o1 = wallet(p), wallet(other)
			local at = type(msg) == "table" and msg.Slot or nil
			local own = at and type(run.ChestIn) == "table" and run.ChestIn[at] or nil
			local okRoll = call ~= nil and n == 1 and own ~= nil and call.input == own and call.floor == run.Floor and (how == "auto" or at == slot)
			local okPay = false
			local line = fmt("floor %d %s chest %s (%s): %d rolls, rolled %s, its own %s", run.Floor, p.Name, tostring(at or slot), how or "hand", n, tostring(call and call.input), tostring(own))
			if okRoll then
				local want = real(call.floor, call.input)
				okPay = msg.Kind == want.Kind and #H.dstates(other, "Chest", markC) == 0
				for _, kind in ipairs({ "Cash", "Tokens", "Gems" }) do
					local d = w1[kind] - w0[kind]
					if kind == want.Kind then
						if kind == "Cash" then
							local exact = cashOf(p, want)
							okPay = okPay and msg.Amount == exact and d == exact
							line = line .. fmt(", Cash due %s", tostring(exact))
						else
							okPay = okPay and msg.Amount == want.Amount and d == want.Amount
						end
					else
						okPay = okPay and d == 0
					end
					okPay = okPay and o1[kind] == o0[kind]
				end
				local keys = {}
				for k in pairs(msg) do
					keys[#keys + 1] = tostring(k)
				end
				table.sort(keys)
				okPay = okPay and table.concat(keys, ",") == "Amount,Kind,Slot"
				line = line .. fmt(", %s %s (%s +%d, the other's wallet %s)", tostring(msg.Kind), tostring(msg.Amount), want.Kind, w1[want.Kind] - w0[want.Kind],
					(o1.Cash == o0.Cash and o1.Tokens == o0.Tokens and o1.Gems == o0.Gems) and "the same" or "CHANGED")
			end
			return okRoll, okPay, line
		end
		local plan = {
			{ floor = 1, steps = { { "Q", 3 }, { "L", 1 } } },
			{ floor = 2, steps = { { "L", 2 }, { "Q", 4 }, { "Q2", 1 } } },
			{ floor = 5, steps = { { "L", 4 }, { "Qauto" } } },
		}
		local rolls, pays, lines, runs = true, true, {}, {}
		local memberHand, memberAuto, second = 0, 0, nil
		for _, step in ipairs(plan) do
			local run = H.padRun({ L, Q }, step.floor)
			if not T.check(run ~= nil and run.Floor == step.floor and run.Members[Q.UserId] ~= nil, "(setup) member floors: a party of two (leader + member) on floor " .. step.floor) then
				return
			end
			runs[#runs + 1] = { floor = step.floor, seed = run.Seed, inputs = { unpack(run.ChestIn or {}) } }
			H.toTreasure(run)
			for _, st in ipairs(step.steps) do
				if st[1] == "L" then
					local r, pOk, line = chestOf(run, L, Q, st[2])
					rolls, pays = rolls and r, pays and pOk
					lines[#lines + 1] = line
				elseif st[1] == "Q" then
					local r, pOk, line = chestOf(run, Q, L, st[2])
					rolls, pays = rolls and r, pays and pOk
					lines[#lines + 1] = line
					memberHand = memberHand + ((r and pOk) and 1 or 0)
					T.check(run.Chests[L.UserId] == "Closed" or step.floor ~= 1, "member floors: a member's pick leaves the leader's own chest closed (floor 1)", tostring(run.Chests[L.UserId]))
				elseif st[1] == "Q2" then
					-- a second chest for the member who already picked: refused, nothing rolled, nothing paid
					local w0 = wallet(Q)
					local from = #H.spy.list
					local msg = H.pickAt(run, Q, st[2])
					advance(0.05)
					local w1 = wallet(Q)
					second = msg == nil and #H.spy.list == from and w1.Cash == w0.Cash and w1.Tokens == w0.Tokens and w1.Gems == w0.Gems
				elseif st[1] == "Qauto" then
					local r, pOk, line = chestOf(run, Q, L, nil, "auto")
					rolls, pays = rolls and r, pays and pOk
					lines[#lines + 1] = line
					memberAuto = memberAuto + ((r and pOk) and 1 or 0)
				end
			end
			for _, p in ipairs({ Q, L }) do
				if run.Members[p.UserId] and not run.Members[p.UserId].Left then
					if run.Chests[p.UserId] == "Closed" then
						run.Chests[p.UserId] = "Opened"
					end
					H.DGS().Quit(p)
				end
			end
			advance(0.1)
		end
		-- (fix round 4) one more run, floor 2, its four inputs pinned to Cash (server-only run table, as hc_chest_odds pins them): the
		-- member and the leader each pick by hand with no income (the catalog's Amount) and with an income that pays more
		local cashRun = H.padRun({ L, Q }, 2)
		if not T.check(cashRun ~= nil, "(setup) member floors: a party of two on floor 2, its chests pinned to Cash") then
			return
		end
		local pinned, x = {}, 0
		while x < 100000 and #pinned < SLOTS do
			x = x + 1
			if real(2, x).Kind == "Cash" then
				pinned[#pinned + 1] = x
			end
		end
		cashRun.ChestIn = pinned
		H.toTreasure(cashRun)
		local cash, cashLines, over = #pinned == SLOTS, {}, 0
		local okC, errC = pcall(function()
			for slot, st in ipairs({ { Q, L, 0 }, { L, Q, 0 }, { Q, L, 123.37 }, { L, Q, 77.7 } }) do
				local p, other, income = st[1], st[2], st[3]
				TS.IncomePerSecond = function()
					return income
				end
				cashRun.Chests[p.UserId] = "Closed"
				local r, pOk, line = chestOf(cashRun, p, other, slot)
				cash = cash and r and pOk
				over = over + (cashOf(p, real(2, pinned[slot])) > real(2, pinned[slot]).Amount and 1 or 0)
				cashLines[#cashLines + 1] = fmt("income %s: %s", tostring(income), line)
			end
		end)
		TS.IncomePerSecond = realIncome
		for _, p in ipairs({ Q, L }) do
			H.DGS().Quit(p)
		end
		advance(0.1)
		T.info("*hc_chest_member_floors, Cash: " .. table.concat(cashLines, " | "))
		T.check(okC and cash and #cashLines == SLOTS, "member floors: a Cash chest pays the member and the leader exactly Seconds of the picker's income, at least the catalog's Amount, to the coin (the message and the wallet)",
			tostring(errC) .. " " .. table.concat(cashLines, " | "))
		T.check(over == 2, "member floors: (setup) two of the four Cash chests paid by income, two by the catalog's Amount", tostring(over))
		T.info("*hc_chest_member_floors: " .. table.concat(lines, " | "))
		T.check(rolls, "member floors: every chest picked on floors 1, 2 and 5, by the leader and by the MEMBER (by hand, and the member's auto pick when leaving), rolls exactly its run's own input of that chest (run.ChestIn), once, on its own floor",
			table.concat(lines, " | "))
		T.check(pays, "member floors: ... and pays exactly the catalog's drop of that input to the player who picked it, the other player's wallet untouched, one Chest message (Kind, Amount, Slot) to the picker only",
			table.concat(lines, " | "))
		T.check(memberHand == 2 and memberAuto == 1, "member floors: (setup) the member picked by hand on floors 1 and 2 and was paid by the auto pick on floor 5", fmt("hand %d, auto %d", memberHand, memberAuto))
		T.check(second == true, "member floors: a member who already picked gets no second chest (nothing rolled, nothing paid)", tostring(second))
		local seen, dup, public, n = {}, {}, {}, 0
		for _, r in ipairs(runs) do
			for slot = 1, SLOTS do
				local v = r.inputs[slot]
				if v ~= nil then
					n = n + 1
					if seen[v] then
						dup[#dup + 1] = fmt("floor %d slot %d = %s", r.floor, slot, seen[v])
					end
					seen[v] = fmt("floor %d slot %d", r.floor, slot)
					if v == r.seed + slot * 7919 then
						public[#public + 1] = fmt("floor %d slot %d", r.floor, slot)
					end
				end
			end
		end
		T.check(n == 12 and #dup == 0 and #public == 0, "member floors: the 12 chest inputs of floors 1, 2 and 5 are all different and none is the public formula run.Seed + slot x 7919",
			fmt("%d inputs; shared %s; public %s", n, table.concat(dup, "; "), table.concat(public, "; ")))
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_props (hc-small3, gate 4 minor): the chests' pieces are read with a DERIVED property list
	------------------------------------------------------------------------------------------------
	S.hc_chest_props = H.scenario("hc_chest_props", function(add)
		local P = add(H.player("PropsLead", 3))
		local run = H.padRun({ P }, 3)
		if not T.check(run ~= nil, "(setup) props: a solo run on floor 3") then
			return
		end
		H.toTreasure(run)
		local part = H.chestPart(run, 2)
		if not T.check(part ~= nil and part.Parent ~= nil, "(setup) props: chest 2 stands in the alcove") then
			return
		end
		local fixed = {}
		for _, prop in ipairs(X.PROPS) do
			fixed[prop] = true
		end
		local extra, pieces = {}, 0
		local list = { part.Parent }
		for _, d in ipairs(part.Parent:GetDescendants()) do
			list[#list + 1] = d
		end
		for _, inst in ipairs(list) do
			pieces = pieces + 1
			for _, name in ipairs(X.derived(inst)) do
				if not fixed[name] then
					extra[name] = true
				end
			end
		end
		local names = {}
		for k in pairs(extra) do
			names[#names + 1] = k
		end
		table.sort(names)
		T.info(fmt("*hc_chest_props: %d pieces in chest 2's box; %d properties read past X.PROPS' %d: %s", pieces, #names, #X.PROPS, table.concat(names, ",")))
		T.check(#names >= 10, "props: the chests' pieces are read with every property the mock models for their classes (derived from its class tables), not only the fixed list X.PROPS",
			#names .. " more")
		local looks0 = X.chestLooks(run)
		local same0 = X.alike(looks0)
		-- the comparison can fail: a property OUTSIDE X.PROPS set on chest 2 alone
		local target, old, new = nil, nil, nil
		for _, name in ipairs({ "CastShadow", "Locked", "Massless", "CanTouch", "CanQuery" }) do
			if extra[name] then
				local okR, v = pcall(function()
					return part[name]
				end)
				if okR and type(v) == "boolean" then
					target, old, new = name, v, not v
					break
				end
			end
		end
		if not T.check(target ~= nil, "(setup) props: a boolean property outside X.PROPS on the chest body to set") then
			return
		end
		local mark = K.logSize()
		local view0 = X.snap(mark)
		part[target] = new
		local looks1 = X.chestLooks(run)
		local view1 = X.snap(mark)
		part[target] = old
		T.check(same0 and looks1[2] ~= looks1[1] and looks1[1] == looks0[1], "props: (the comparison can fail) " .. target .. " (outside X.PROPS) set on chest 2 alone makes chest 2 look different from chest 1",
			fmt("alike before %s", tostring(same0)))
		T.check(#X.differences(view0, view1) >= 1, "props: (the comparison can fail) ... and the whole-world view (hc_chest_view's snapshot) sees it under the ChestBox", #X.differences(view0, view1) .. " differences")
		H.DGS().Quit(P)
		advance(0.1)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_load (fix round 2): the secret a REAL server draws when the module loads
	------------------------------------------------------------------------------------------------
	S.hc_chest_load = H.scenario("hc_chest_load", function(add)
		local inst = K.moduleInstance("server/Services/DungeonService")
		if not T.check(inst ~= nil, "(setup) load: the DungeonService ModuleScript is there") then
			return
		end
		local firsts, lines = {}, {}
		local allOk = true
		local loadHits, keyReads = {}, 0
		for i = 1, 3 do
			-- a clone loads fresh (the mock's require caches by instance)
			local copy = inst:Clone()
			local mod = nil
			local markL = K.logSize()
			local okW, errW, calls, guids, watched = H.watchSource(function()
				mod = require(copy)
			end)
			-- fix round 3: the keys THIS load drew (the clone's own module-local Chest table) are nowhere a client reads,
			-- right after the load (what a real server holds before Init and before any player)
			if okW and type(mod) == "table" and type(mod.Dg) == "table" then
				local keys, okK = X.secretNow(mod.Dg.chestInput)
				if okK and X.count(keys) == 6 then
					keyReads = keyReads + 1
					for _, w in ipairs(X.scan(keys, markL)) do
						loadHits[#loadHits + 1] = "load " .. i .. ": " .. w
					end
				end
			end
			local seeded = 0
			for _, argc in ipairs(calls) do
				if argc ~= 0 then
					seeded = seeded + 1
				end
			end
			local first = nil
			if okW and type(mod) == "table" and type(mod.Dg) == "table" and type(mod.Dg.chestInput) == "function" then
				first = mod.Dg.chestInput({ Id = "D1", Floor = 3, Seed = 0 }, 1)
			end
			firsts[i] = first
			lines[i] = fmt("load %d: %s; %d Random.new calls (%d seeded), %d GUIDs, first input %s", i, tostring(errW or "ran"), #calls, seeded, guids, tostring(first))
			allOk = allOk and okW and watched and #calls >= 1 and seeded == 0 and guids >= 1 and first ~= nil
			copy:Destroy()
		end
		T.info("*hc_chest_load: " .. table.concat(lines, " | "))
		T.check(allOk, "load: LOADING the module (a real server's start, not the test hook) makes a chest generator from Random.new() with no argument and draws a GUID", table.concat(lines, " | "))
		T.check(firsts[1] ~= nil and firsts[1] ~= firsts[2] and firsts[2] ~= firsts[3] and firsts[1] ~= firsts[3], "load: three fresh loads of the module roll three different first chest inputs",
			table.concat(lines, " | "))
		T.check(keyReads == 3 and #loadHits == 0, "load: right after each load no attribute, Value or remote payload a client can read holds one of the six round keys that load drew",
			keyReads .. " key reads; " .. table.concat(loadHits, "; ", 1, math.min(#loadHits, 3)))
	end)

	------------------------------------------------------------------------------------------------
	-- hc_chest_pin (fix round 3): the secret's TEXT. The dynamic checks make their own secret through the hook after
	-- the world is up; what a real server does with its own secret between the load line and the first run (Init, a
	-- player's join, a message) is pinned here without running it: the module-local Chest table and run.ChestIn are
	-- named only inside the secret's own block ("local Chest = {" .. the end of Dg.chestInput); that block keeps its
	-- recorded bytes; the secret has exactly its known doors (Dg.chestServerStart called at two places: the lazy branch
	-- and the load line; Dg.chestInput at two: Dg.begin's draw and the payer's roll); and DungeonService sends through
	-- exactly its two remote sites (FireClient: DungeonState and Notify; no FireAllClients), the ones hc_chest_view
	-- compares. A legitimate change of the block updates PIN (bytes, sum) in the same commit, reviewed.
	-- Adopted from the gate-3 exploiter lens's probe (evidence/chest/h1_g3x_probe_scenarios.lua, hc_chest_g3x_pin).
	------------------------------------------------------------------------------------------------
	S.hc_chest_pin = H.scenario("hc_chest_pin", function()
		local PIN = { from = "local Chest = {", bytes = 1835, sum = 96876654, startCalls = 2, inputCalls = 2, fireClient = 2, fireAll = 0, remotes = "DungeonRequest,DungeonState,Notify" }
		local inst = K.moduleInstance("server/Services/DungeonService")
		local okS, src = pcall(function()
			return inst.Source
		end)
		if not T.check(okS and type(src) == "string" and #src > 1000, "(setup) pin: the DungeonService source can be read") then
			return
		end
		src = (src:gsub("\r", ""))
		local raw, code, n = {}, {}, 0
		for line in (src .. "\n"):gmatch("([^\n]*)\n") do
			n = n + 1
			raw[n] = line
			-- code only: the strings emptied, then the comment cut
			local c = line:gsub('"[^"]*"', '""')
			code[n] = (c:gsub("%-%-.*$", ""))
		end
		local from, to, heads = nil, nil, 0
		for i = 1, n do
			if raw[i]:sub(1, #PIN.from) == PIN.from then
				from = i
				heads = heads + 1
			end
			if raw[i]:find("^function Dg%.chestInput%(") then
				heads = heads + 1
				for j = i + 1, n do
					if raw[j] == "end" then
						to = j
						break
					end
				end
			end
		end
		if not T.check(heads == 2 and from ~= nil and to ~= nil and to > from, "(setup) pin: the secret's block is there once (local Chest = { .. the end of Dg.chestInput)",
			tostring(from) .. " .. " .. tostring(to) .. ", " .. heads .. " heads") then
			return
		end
		local function count(text, needle)
			local c, i = 0, 1
			while true do
				local at = text:find(needle, i, true)
				if not at then
					return c
				end
				c = c + 1
				i = at + 1
			end
		end
		-- the module-local table by its name: a whole word, not a field (m.Chest), not a key of a table constructor
		local function namesSecret(c)
			local at = 1
			while true do
				local a, b = c:find("Chest", at, true)
				if not a then
					return false
				end
				local before, after = c:sub(a - 1, a - 1), c:sub(b + 1, b + 1)
				if a == 1 then
					before = " "
				end
				if not before:find("[%w_%.:]") and not after:find("[%w_]") then
					local key = c:sub(b + 1):find("^%s*=[^=]") ~= nil and c:sub(1, a - 1):find("[{,]%s*$") ~= nil
					if not key then
						return true
					end
				end
				at = b + 1
			end
		end
		-- (hc-small3, gate 4 minor "the pin counts the literal call text only") every way to reach a function: its name as a
		-- whole word in the code (a call, pcall(Dg.chestServerStart), task.spawn(...), a local alias, Dg:name) and a string key
		-- holding the bare name (Dg["chestServerStart"])
		local function refs(codeLine, rawLine, name)
			local c = 0
			for _ in codeLine:gmatch("%f[%w_]" .. name .. "%f[^%w_]") do
				c = c + 1
			end
			for _ in rawLine:gmatch("[\"']" .. name .. "[\"']") do
				c = c + 1
			end
			return c
		end
		-- (fix round 4) what a line of code reaches: its literal calls and its references in any form. A definition's own line counts
		-- too, without the name it defines (a one-line `function Dg.x() Dg.chestServerStart() end` hid its call)
		local function reaches(codeLine, rawLine, name)
			local c = codeLine:gsub("^(%s*function )Dg[%.:]" .. name .. "(%s*%()", "%1%2")
			return count(c, "Dg." .. name .. "("), refs(c, rawLine, name)
		end
		local startRefs, inputRefs = 0, 0
		local outside, inside, startCalls, inputCalls, fireClient, fireAll = {}, 0, 0, 0, 0, 0
		local remoteNames = {}
		for i = 1, n do
			local c = code[i]
			local hit = namesSecret(c) or c:find("ChestIn", 1, true) ~= nil
			if hit and (i < from or i > to) then
				outside[#outside + 1] = i .. ": " .. (raw[i]:gsub("^%s+", "")):sub(1, 90)
			elseif hit then
				inside = inside + 1
			end
			local sc, sr = reaches(c, raw[i], "chestServerStart")
			local ic, ir = reaches(c, raw[i], "chestInput")
			startCalls, startRefs, inputCalls, inputRefs = startCalls + sc, startRefs + sr, inputCalls + ic, inputRefs + ir
			fireClient = fireClient + count(c, "FireClient") + count(c, "InvokeClient")
			fireAll = fireAll + count(c, "FireAllClients")
			if c:find("getRemote(", 1, true) or c:find("Remotes.Get", 1, true) then
				local name = raw[i]:match('getRemote%(%s*"([^"]*)"')
				if name then
					remoteNames[name] = true
				elseif not raw[i]:find("^local function getRemote%(") and not raw[i]:find("pcall%(Remotes%.Get, name%)") then
					remoteNames["<" .. (raw[i]:gsub("^%s+", "")):sub(1, 60) .. ">"] = true
				end
			end
		end
		local block = table.concat(raw, "\n", from, to)
		local function adler(text)
			local a, b = 1, 0
			for i = 1, #text do
				a = (a + text:byte(i)) % 65521
				b = (b + a) % 65521
			end
			return b * 65536 + a
		end
		local names = {}
		for k in pairs(remoteNames) do
			names[#names + 1] = k
		end
		table.sort(names)
		T.info(fmt("*hc_chest_pin: the block is lines %d .. %d, %d B, sum %d; %d lines inside name the secret; %d + %d call sites; FireClient %d, FireAllClients %d; remotes %s", from, to, #block, adler(block), inside,
			startCalls, inputCalls, fireClient, fireAll, table.concat(names, ",")))
		T.check(inside >= 10, "(setup) pin: the reader finds the secret's own lines inside its block (the comparison can see a line)", inside .. " lines")
		T.check(#outside == 0,
			"pin: the secret (the module-local Chest table: keys, counter, generator, permutation) and run.ChestIn are named nowhere outside the secret's own block (not in Init, not at the load line, not at a join, not in a message)",
			#outside .. " lines: " .. table.concat(outside, " | "):sub(1, 500))
		T.check(#block == PIN.bytes and adler(block) == PIN.sum, "pin: the secret's block (the permutation, Dg.chestServerStart, Dg.chestInput) keeps its recorded bytes",
			fmt("%d B, sum %d (the record: %d B, sum %d)", #block, adler(block), PIN.bytes, PIN.sum))
		T.check(#(block .. " ") ~= PIN.bytes and adler(block .. " ") ~= PIN.sum, "pin: (the pin can fail) one more byte in the block fails it")
		T.eq(startCalls, PIN.startCalls, "pin: Dg.chestServerStart is called at exactly two places (the lazy branch of Dg.chestInput, the module's load line)")
		T.eq(inputCalls, PIN.inputCalls, "pin: Dg.chestInput is called at exactly two places (Dg.begin's draw, the payer's roll)")
		T.eq(startRefs, PIN.startCalls, "pin: Dg.chestServerStart is reached at exactly those two places in ANY form (no pcall(Dg.chestServerStart), task.spawn, alias, method or string key elsewhere)")
		T.eq(inputRefs, PIN.inputCalls, "pin: Dg.chestInput is reached at exactly those two places in ANY form")
		local forms = { "pcall(Dg.chestServerStart)", "task.spawn(Dg.chestServerStart)", "local f = Dg.chestServerStart", "Dg:chestServerStart()", "Dg[\"chestServerStart\"]()" }
		local seenForms = 0
		for _, f in ipairs(forms) do
			local codeF = (f:gsub('"[^"]*"', '""'))
			if refs(codeF, f, "chestServerStart") == 1 and refs(codeF, f, "chestInput") == 0 then
				seenForms = seenForms + 1
			end
		end
		T.check(seenForms == #forms and refs("Dg.chestServerStarted()", "Dg.chestServerStarted()", "chestServerStart") == 0,
			"pin: (the count can fail) each of pcall(Dg.chestServerStart), task.spawn(...), an alias, Dg:chestServerStart(), Dg[\"chestServerStart\"] counts once; a longer name does not", seenForms .. " of " .. #forms)
		local oneC, oneR = reaches("function Dg.again() Dg.chestServerStart() end", "function Dg.again() Dg.chestServerStart() end", "chestServerStart")
		local twoC, twoR = reaches("function Dg.again() pcall(Dg.chestServerStart) end", "function Dg.again() pcall(Dg.chestServerStart) end", "chestServerStart")
		local defC, defR = reaches("function Dg.chestServerStart()", "function Dg.chestServerStart()", "chestServerStart")
		T.check(oneC == 1 and oneR == 1 and twoC == 0 and twoR == 1 and defC == 0 and defR == 0,
			"pin: (the count can fail) a one-line function that calls Dg.chestServerStart (or passes it to pcall) counts once, the function's own definition line does not",
			fmt("%d/%d, %d/%d, %d/%d", oneC, oneR, twoC, twoR, defC, defR))
		T.check(fireClient == PIN.fireClient and fireAll == PIN.fireAll and table.concat(names, ",") == PIN.remotes,
			"pin: DungeonService sends to clients at exactly its two FireClient sites (DungeonState, Notify: what hc_chest_view compares), never FireAllClients, and gets no remote but DungeonRequest, DungeonState and Notify",
			fmt("FireClient %d, FireAllClients %d, remotes %s", fireClient, fireAll, table.concat(names, ",")))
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
