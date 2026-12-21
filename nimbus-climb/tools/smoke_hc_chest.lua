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
--   hc_chest_odds           odds and amounts unchanged: (a) floors 1..7, 20 000 new inputs a floor from five fresh
--                           secrets against 20 000 base-formula inputs and the catalog's odds (kinds, chi-square), the
--                           roll 1..100 uniform, the same amounts per (floor, kind); (b) the payer pays exactly the
--                           catalog's drop of the input it used, the run's four inputs pinned to one Cash, one Tokens,
--                           one 2 Gems and one 5 Gems chest so every payout branch is paid (the comparison can fail:
--                           NC_HC_CHEST_TAMPER=pay reads the expected amount + 1)
-- The statistical legs (chi-square at p = 1e-4) read the mock's deterministic streams (Random.new() auto-seeds from a
-- counter and the mock clock; the mock GUID reads math.random), so their numbers depend on which scenarios ran before
-- and in what order; each list is repeatable. A red on a new suite order is about 1 in 10 000 a test: re-check it with
-- another order before reading it as a fault. NEVER seed Chest.rng (or Random.new) "to make this stable": a seeded
-- chest generator is the exact hole leg (e) exists to catch.
-- White-box reads (tests only): DungeonService.St / .Dg (St.seq, St.runOf, St.runs, Dg.begin, Dg.openChest,
-- Dg.onRoomEnd, Dg.enterTreasure), the lane's Dg.chestServerStart() (what a server restart does to the chest secret)
-- and Dg.chestInput(run, slot). BattleCatalog.DungeonChest is wrapped call-through to read each roll's input.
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

	-- all four slots of `run` read through the real payer: `p` opens the first free chest four times (the auto pick, the
	-- way the 45 s exit opens one), its own chest set back to "Closed" between. Returns { [slot] = { input, state } }
	-- afterFirst (optional): called once, right after the first chest is opened
	function H.harvest(run, p, label, afterFirst)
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
			local ok, got = dg.openChest(run, m, nil, true)
			local call = H.spy.list[from + 1]
			local slot = type(got) == "table" and got.Slot or nil
			if ok and call and slot then
				local _, state = X.roll(call.floor, call.input)
				out[slot] = { input = call.input, state = state, floor = call.floor }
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
	function H.clearRun(run, players, label)
		H.toTreasure(run)
		local got = H.harvest(run, players[1], label)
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
			local slots = H.clearRun(run, players, label)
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
		-- F15's own pair, named: the second pad run against the first
		local pair = X.replays({ runs[1], runs[2] })
		T.eq(#pair, 0, "never replays: F15: the same leader's second pad run of floor 3 on a quiet server replays none of the first run's chests")
		local after = X.replays({ runs[1], runs[9] })
		T.eq(#after, 0, "never replays: after a server restart the leader's first run of the floor replays none of the chests of the first server's first run")
		T.info(fmt("*hc_chest_never_replays: %d runs, %d chests, %d replayed", #runs, #runs * SLOTS, #hits))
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

	-- what a client sees of each of the run's four chests (the chest's ChestBox and everything in it): every attribute
	-- but ChestSlot, every Value, the prompts' and labels' texts; one sorted line a slot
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
				for _, inst in ipairs(list) do
					local path = inst == box and "<box>" or inst.Name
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
		local got = H.harvest(run, players[1], label, function()
			at("after one pick")
		end)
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
		local live = { n = 0, inputs = 0, hits = {}, planted = {}, looks = {} }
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
			dg.chestServerStart()
			local seq = {}
			for r = 1, 5000 do
				local fake = { Id = "F" .. r, Floor = 3, Seed = 0 }
				for slot = 1, SLOTS do
					seq[#seq + 1] = dg.chestInput(fake, slot)
				end
			end
			dg.chestServerStart()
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
				paidKinds[X.kindKey(want)] = (paidKinds[X.kindKey(want)] or 0) + 1
				viaChestIn = viaChestIn and call.input == dg.chestInput(run, got.Slot)
				shown[#shown + 1] = fmt("slot %d %s %s (paid %s)", got.Slot, tostring(msg.Kind), tostring(msg.Amount), tostring(delta))
			end
		end
		T.check(paidOk, "odds (b): each of the four chests pays exactly the catalog's drop of the input the payer rolled (kind, amount, wallet, the Chest message)", table.concat(shown, "; "))
		T.check(viaChestIn, "odds (b): the payer rolled the run's own chest input in every slot (Dg.chestInput)")
		local every = true
		for _, k in ipairs(order) do
			every = every and paidKinds[k] == 1
		end
		T.check(every, "odds (b): the four paid chests were one Cash, one Tokens, one 2 Gems and one 5 Gems (every payout branch paid and compared)", table.concat(shown, "; "))
		H.DGS().Quit(P)
		advance(0.1)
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
