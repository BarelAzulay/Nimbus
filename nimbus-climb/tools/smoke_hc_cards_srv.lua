-- smoke_hc_cards_srv.lua: the held-calls lane `hc-cards`, item I2, SERVER stage (the win cards' "Leave / Again / Next
-- floor" and "Play again / Try <next>"; built on the sister branch hc-cards-srv; the lane note:
-- .superpowers/held-calls/evidence/cards/lane_note_I2.md, revision 2, sections 4 to 11). Both worlds load this file
-- (ARGS.context picks the half; the client half is empty: the cards stage owns the client checks, in smoke_hc_cards.lua);
-- registered on its own hc(...) line in tools/smoke.py.
--
-- The nineteen server checks of the note's section 11. On the base (held-calls e0e040b0) sixteen are red and three
-- are green by design, each of the three with a logged red proof:
--   hc_i2_dungeon_next     "Next" / "Again" on DungeonRequest: the Open, Go and Off messages, the run that starts
--   hc_i2_exploits         X5 to X12, X23, X31 to X33: every refusal beside its positive control
--   hc_i2_restart_timing   X4, X26, X30, X32: when a run may start, and never two runs
--   hc_i2_unlucky          X10, X11, X15, X17, X18, X22: who is left out, with which one toast
--   hc_i2_pay_same         GREEN ON THE BASE: a second run pays what a fresh run pays, exactly once (PAY_RECORD, made on
--                          e0e040b0 record-first; its red proof: NC_HC_I2_TAMPER=<case.key>)
--   hc_i2_pay_path         the second run of hc_i2_pay_same went through the restart, not the pad
--   hc_i2_seed_fresh       a restarted run shares no chest roll with the run it restarts (D11)
--   hc_i2_staggered        X1 to X3: who leads when the members walk out one by one
--   hc_i2_ack              X13 to X16, X24, X27 to X29, X31: the ack, the decline, their windows
--   hc_i2_begin_fail       X19 to X21: a start that fails leaves no party behind
--   hc_i2_messages         X34, O18: the three Restart payloads, `In`, and the obby's new fields
--   hc_i2_obby_again       ObbyPick(level, "Restart"): play again, try the next level, the finish guard (O12)
--   hc_i2_obby_exploits    O1 to O5, O13, O14, O17
--   hc_i2_obby_unlucky     O6 to O9, O16
--   hc_i2_obby_step        O6, O10, O11, O15: one real frame between the cleanup and the new match
--   hc_i2_handoff          match.LeaderUserId: the pad's first player, a solo player, nil without the argument
--   hc_i2_solo_only        X35, O19: the RestartParty switches, both settings
--   hc_i2_pad_kept         GREEN ON THE BASE: the pad keeps its 30 stud range test (X25; red proof: a mutation run)
--   hc_i2_kept_bytes       GREEN ON THE BASE: the payers the stage must not edit keep their bytes (KEPT_BYTES; red proof:
--                          NC_HC_I2_TAMPER=kept.<n>)
-- White-box reads (tests only): DungeonService.St / .Dg, the record tables St.restarts / St.restartOf (fields Run, Leader,
-- Used, StartAt), match.LeaderUserId / match.Restart.
-- Plain Lua 5.1 syntax only.

local TAMPER_VAR = "NC_HC_I2_TAMPER"

local function serverScenarios()
	local K = _G.K
	local T = K.T
	local guarded = K.guarded
	local advance = K.advance
	local fmt = string.format
	local S = {}
	local H = {} -- the helpers (one table, so no scenario runs out of upvalues)
	local X = {} -- the cases, one function each

	local ALLOWED_WARNINGS = { "[BattleService]", "[DataService]", "[TycoonService]", "[PetCareService]", "[MeshLibrary]", "[DungeonService]", "[EventService]", "[MatchService]", "[PortalService]", "[TutorialService]" }
	local PETS = { "pebble_pup", "honey_bunny", "puddle_frog" }
	-- the note's numbers (the checks pin these, not whatever the service holds)
	local NOTE, GRACE, ACK, WINDOW, LOOP, RETURN = 3, 0.5, 1.0, 30, 0.5, 4
	local FRAME = 1 / 30
	local OVER, CLOSING = "The run is over", "The server is restarting: the dungeon will be back in a moment"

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
	function H.BS() return H.req("server/Services/BattleService") end
	function H.MSv() return H.req("server/Services/MatchService") end
	function H.PS() return H.req("server/Services/PortalService") end
	function H.CARE() return H.req("server/Services/PetCareService") end
	function H.TSv() return H.req("server/Services/TutorialService") end
	function H.CB() return H.req("server/Services/CourseBuilder") end
	function H.OL() return H.req("shared/ObbyLevels") end
	function H.St() return H.DGS().St end
	function H.now() return Mock.Clock.now end
	function H.tamper()
		local v = type(os) == "table" and type(os.getenv) == "function" and os.getenv(TAMPER_VAR) or nil
		return (type(v) == "string" and v ~= "") and v or nil
	end

	function H.ready(label)
		if not K.needBoot() then
			return false
		end
		if not H.DGS() or not H.DGB() or not H.DS() or not H.BS() or not H.MSv() or not H.PS() or not H.CARE() or not H.TSv() or not H.CB() or not H.OL() then
			T.fail(label .. ": skipped, a service or a shared module did not load")
			return false
		end
		if type(H.DGS().St) ~= "table" or type(H.DGS().Dg) ~= "table" or not H.DGB().GetInfo() then
			T.fail(label .. ": skipped, no dungeon in this build (DungeonService.St / .Dg, DungeonBuilder.GetInfo)")
			return false
		end
		return true
	end

	-- the first frame at or after `t`
	function H.at(t)
		while H.now() < t - 1e-6 do
			advance(FRAME)
		end
	end

	------------------------------------------------------------------------------------------------
	-- players
	------------------------------------------------------------------------------------------------
	H.seq = 0
	function H.best(p, n)
		return H.DS().MutateDungeon(p, function(rec)
			rec.Best = n
			rec.Cleared = type(rec.Cleared) == "table" and rec.Cleared or {}
			for i = 1, n do
				rec.Cleared[i] = true
			end
		end)
	end

	-- a player with three level 5 pets on team 1; `best` = the dungeon floors already cleared
	function H.playerId(name, userId, best)
		local p = Mock.AddPlayer(name, userId)
		advance(1.0)
		local prof = H.DS().GetProfile(p)
		for _, id in ipairs(PETS) do
			prof.Pets[id] = prof.Pets[id] or 1
			prof.PetLevels[id] = { Level = 5, Xp = 0 }
		end
		H.DS().MarkDirty(p)
		local ok, why = H.DS().SetTeam(p, 1, PETS)
		if not ok then
			T.fail("(setup) SetTeam for " .. name .. " failed", tostring(why))
		end
		if best and best > 0 then
			H.best(p, best)
		end
		return p
	end
	function H.player(name, best)
		H.seq = H.seq + 1
		return H.playerId(name .. H.seq, 993000 + H.seq, best)
	end
	-- `n` players, the first one may start floor 3 (Best 2)
	function H.team(add, n, tag, best)
		local out = {}
		for i = 1, n do
			out[i] = add(H.player(tag, i == 1 and (best or 2) or 0))
		end
		return out
	end

	------------------------------------------------------------------------------------------------
	-- traffic
	------------------------------------------------------------------------------------------------
	function H.mark() return K.logSize() end
	function H.remote(name) return K.remoteFolder():FindFirstChild(name) end
	-- the real remote path (no return value) and the same call with its answer
	function H.fire(p, action, a, b) Mock.FromClient(H.remote("DungeonRequest"), p, action, a, b) end
	function H.ask(p, action, a, b) return H.DGS().Request(p, action, a, b) end
	function H.pick(p, level, mode) Mock.FromClient(H.remote("ObbyPick"), p, level, mode) end

	-- the "Restart" messages `p` got after `mark`; `field` = "Open" / "Go" / "Off" (nil: all); `id`: of that record only
	function H.restart(p, field, mark, id)
		local out = {}
		for _, e in ipairs(K.remotesFor("DungeonState", p.UserId, mark or 0)) do
			local pl = e.args[2]
			if e.args[1] == "Restart" and type(pl) == "table" and (field == nil or pl[field] == true) and (id == nil or pl.Id == id) then
				out[#out + 1] = { payload = pl, time = e.time }
			end
		end
		return out
	end
	function H.lastRestart(p, field, mark, id)
		local list = H.restart(p, field, mark, id)
		local e = list[#list]
		return e and e.payload or nil, e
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
	function H.toasts(p, mark)
		local out = {}
		for _, e in ipairs(K.remotesFor("Notify", p.UserId, mark or 0)) do
			out[#out + 1] = tostring(e.args[1])
		end
		return out
	end
	function H.toasted(p, needle, mark)
		local n = 0
		for _, text in ipairs(H.toasts(p, mark)) do
			if text:find(needle, 1, true) then
				n = n + 1
			end
		end
		return n
	end
	function H.result(p, mark)
		local e = K.lastRemote("MatchResult", p.UserId, mark)
		return e and e.args[1] or nil
	end
	-- the MatchState tables `p` got after `mark` (a nil payload, "you are out", is kept as false)
	function H.mstates(p, mark)
		local out = {}
		for _, e in ipairs(K.remotesFor("MatchState", p.UserId, mark or 0)) do
			out[#out + 1] = { state = e.args[1] or false, time = e.time }
		end
		return out
	end
	function H.memberOf(state, p)
		for _, m in ipairs(type(state) == "table" and type(state.Members) == "table" and state.Members or {}) do
			if m.UserId == p.UserId then
				return m
			end
		end
		return nil
	end
	-- a payload's size as JSON would carry it (the note: each Restart table is under 100 bytes)
	function H.bytes(t)
		local n = 2
		for k, v in pairs(t) do
			n = n + #tostring(k) + 3 + (type(v) == "string" and #v + 2 or #tostring(v)) + 1
		end
		return n
	end

	------------------------------------------------------------------------------------------------
	-- the payers' own calls (the note, section 9 step 2): call-through spies, on for every scenario
	------------------------------------------------------------------------------------------------
	H.spy = { list = {}, saved = {} }
	function H.spyOn()
		local sp = H.spy
		sp.list, sp.saved = {}, {}
		local function wrap(m, key, name, at)
			local real = m[key]
			if type(real) ~= "function" then
				return
			end
			sp.saved[#sp.saved + 1] = { m, key, real }
			m[key] = function(player, ...)
				local args = { ... }
				sp.list[#sp.list + 1] = { fn = name, uid = typeof(player) == "Instance" and player.UserId or 0, n = at and tonumber(args[at]) or 1 }
				return real(player, ...)
			end
		end
		wrap(H.DS(), "AddCash", "Cash", 1)
		wrap(H.DS(), "AddTokens", "Tokens", 1)
		wrap(H.DS(), "AddGems", "Gems", 1)
		wrap(H.CARE(), "GrantXp", "Xp", 2)
		wrap(H.DS(), "RecordMatch", "Match", nil)
	end
	function H.spyOff()
		local sp = H.spy
		for i = #sp.saved, 1, -1 do
			local row = sp.saved[i]
			row[1][row[2]] = row[3]
		end
		sp.saved = {}
	end
	-- the sum the payer `name` gave `uid` after spy index `from` (for "Match": the calls), and the calls
	function H.paid(uid, name, from)
		local sum, calls = 0, 0
		for i = (from or 0) + 1, #H.spy.list do
			local e = H.spy.list[i]
			if e.uid == uid and e.fn == name then
				sum = sum + e.n
				calls = calls + 1
			end
		end
		return sum, calls
	end
	function H.spyCalls(uid, from)
		local n = 0
		for i = (from or 0) + 1, #H.spy.list do
			if H.spy.list[i].uid == uid then
				n = n + 1
			end
		end
		return n
	end

	-- the profile numbers a reward can move, as one text
	function H.numbers(p)
		local ds = H.DS()
		local d = ds.GetDungeon(p) or {}
		local prof = ds.GetProfile(p) or {}
		local st = type(prof.Stats) == "table" and prof.Stats or {}
		local bt = type(st.BestTimes) == "table" and st.BestTimes or {}
		return table.concat({ "cash " .. tostring(ds.GetCash(p)), "tokens " .. tostring(ds.GetTokens(p)), "gems " .. tostring(ds.GetGems(p)), "best " .. tostring(d.Best),
			"runs " .. tostring(d.Runs), "clears " .. tostring(d.Clears), "matches " .. tostring(st.Matches), "wins " .. tostring(st.Wins), "easy " .. tostring(bt.Easy), "medium " .. tostring(bt.Medium) }, ", ")
	end

	------------------------------------------------------------------------------------------------
	-- one activity a player (the note, section 10): a match, a dungeon run, a battle, a pad party
	------------------------------------------------------------------------------------------------
	function H.activities(p)
		local what = {}
		if H.MSv().GetMatchOf(p) then
			what[#what + 1] = "match"
		end
		if H.St().runOf[p] then
			what[#what + 1] = "run"
		elseif H.BS().IsInBattle(p) then
			what[#what + 1] = "battle"
		end
		local okL, locked = pcall(H.PS().IsLocked, p)
		if okL and locked then
			what[#what + 1] = "pad"
		end
		return #what, table.concat(what, "+")
	end
	function H.oneActivity(players)
		for _, p in ipairs(players) do
			if p.Parent then
				local n, what = H.activities(p)
				if n > 1 then
					return false, p.Name .. " is in " .. what
				end
				-- nobody is left in a dungeon party whose run is over
				local party = H.St().partyOf[p]
				if party and party.Run and party.Run.Finished then
					return false, p.Name .. " is in the party of a finished run"
				end
			end
		end
		return true
	end
	-- frame by frame for `seconds`: one activity a player on every step
	function H.watch(label, players, seconds)
		local stop = H.now() + seconds
		local ok, why = true, nil
		while H.now() < stop - 1e-6 do
			advance(FRAME)
			if ok then
				ok, why = H.oneActivity(players)
			end
		end
		T.check(ok, label .. ": one activity a player on every server step", why)
	end

	-- what a refusal must leave alone: no run or match starts, no reward moves, one activity a player
	function H.snapshot(players)
		local snap = { spies = #H.spy.list, rows = {} }
		for _, p in ipairs(players) do
			if p.Parent then
				snap.rows[p] = { run = H.St().runOf[p], match = H.MSv().GetMatchOf(p), text = H.numbers(p) }
			end
		end
		return snap
	end
	function H.untouched(label, players, snap)
		local bad = nil
		if #H.spy.list ~= snap.spies then
			bad = "a payer was called: " .. tostring(H.spy.list[#H.spy.list].fn)
		end
		for p, row in pairs(snap.rows) do
			if p.Parent and not bad then
				if H.St().runOf[p] ~= row.run then
					bad = p.Name .. ": the dungeon run changed"
				elseif H.MSv().GetMatchOf(p) ~= row.match then
					bad = p.Name .. ": the match changed"
				elseif H.numbers(p) ~= row.text then
					bad = p.Name .. ": " .. row.text .. " -> " .. H.numbers(p)
				end
			end
		end
		if not bad then
			local ok, why = H.oneActivity(players)
			if not ok then
				bad = why
			end
		end
		return T.check(bad == nil, label .. ": nothing starts, no reward moves, one activity a player", bad)
	end

	------------------------------------------------------------------------------------------------
	-- the dungeon (white-box room ends, as tools/smoke_hc_fight.lua pays them)
	------------------------------------------------------------------------------------------------
	function H.pad()
		local info = H.DGB().GetInfo()
		return info and (info.Pad or info.PromptPart)
	end
	function H.toPad(p, dx, dz)
		Mock.Teleport(p, CFrame.new(H.pad().Position + Vector3.new(dx or 0, 3.5, dz or 0)))
	end
	function H.bound(p)
		local a = p:GetAttribute("InBattle")
		return H.St().runOf[p] ~= nil or (a ~= nil and a ~= false and a ~= "")
	end
	-- a run right after it appears: through the entrance cover, two waves a room
	function H.prep(run)
		advance(0.7)
		run.Waves = 2
		return run
	end
	-- a fresh run from the pad: one player through StartSolo, more through a party and Dg.begin (the countdown's last step)
	function H.floorRun(players, floorIndex)
		local dgs = H.DGS()
		for i, p in ipairs(players) do
			H.toPad(p, (i - 1) * 3, 0)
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
	function H.roomEnds(run, room)
		run.Room = room
		run.State = "Fight"
		run.Battle = nil
		H.DGS().Dg.onRoomEnd(run, { Reason = "Cleared", Duration = 30, Fighters = H.live(run), Damage = {}, Hp = { [2] = 0 } }, nil)
		advance(0.1)
	end
	-- the four rooms cleared by everybody, then the treasure alcove
	function H.toTreasure(run)
		for room = 1, 4 do
			H.roomEnds(run, room)
		end
		H.DGS().Dg.enterTreasure(run)
		advance(0.1)
	end
	-- a cleared floor behind `players` (the leader first). how = "timer": the End for everybody, the run lets go 4 s later
	-- (what the loop does at TreasureSeconds); "exit": everybody walks out through the Exit prompt, the leader last, in one
	-- step (the run is finished at once). Returns the ended run, the log mark before its End, the End's time.
	function H.cleared(players, floorIndex, how)
		local run, why = H.floorRun(players, floorIndex)
		if not run then
			T.fail("(setup) no run on floor " .. tostring(floorIndex), tostring(why))
			return nil
		end
		H.toTreasure(run)
		local mark = H.mark()
		if how == "exit" then
			for i = #players, 1, -1 do
				H.DGS().Quit(players[i])
			end
		else
			H.DGS().Dg.endRun(run, true, "Cleared")
		end
		return run, mark, H.now()
	end
	-- every run ended without a record (an "Error" end opens none), the ones already ending let go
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
		advance(waiting and (RETURN + 0.3) or 0.1)
	end
	function H.endDungeons()
		H.settle()
		H.DGS().SetClosing(false)
		advance(0.1)
	end
	function H.runCount()
		local n = 0
		for _ in pairs(H.St().runs) do
			n = n + 1
		end
		return n
	end
	function H.busyPockets()
		local n = 0
		for _ in pairs(H.St().pocketBusy) do
			n = n + 1
		end
		return n
	end
	-- the record of the ended run `id` (white-box), or nil
	function H.record(id)
		local map = H.St().restarts
		return type(map) == "table" and map[id] or nil
	end
	function H.holds(p)
		local map = H.St().restartOf
		return type(map) == "table" and map[p] ~= nil
	end

	------------------------------------------------------------------------------------------------
	-- the obby
	------------------------------------------------------------------------------------------------
	-- a match straight from StartMatch; `leader`: the player who leads it (nil: nobody, as today's callers)
	function H.obby(players, level, leader)
		local m = H.MSv().StartMatch(level, players, leader and leader.UserId or nil)
		advance(0.2)
		return m
	end
	-- everybody runs the course and wins it honestly; opts.tokens: the first player picks that many up on the way;
	-- opts.finish: only these players step on the finish (the others are downed first, so the team still wins)
	function H.win(m, players, opts)
		K.toPlaying(m)
		advance(0.3)
		if opts and opts.tokens then
			local _, tokens = K.firstToken(m)
			for i = 1, math.min(opts.tokens, #(tokens or {})) do
				Mock.Teleport(players[1], tokens[i].Position)
				advance(0.5)
			end
		end
		local stages = K.config().GetDifficulty(m.DifficultyId).Stages
		for i = 1, stages do
			local cp = m.Course.Checkpoints[i]
			if cp then
				for _, p in ipairs(players) do
					Mock.Teleport(p, cp.Part.Position + Vector3.new(0, 3.5, 0))
				end
				advance(0.6)
			end
		end
		m.StartedAt = m.StartedAt - 120 -- (C22) a teleport run is under the course's shortest honest time
		local fin = m.Course.Finish
		for _, p in ipairs(players) do
			Mock.Teleport(p, fin.Position + Vector3.new(0, fin.Size.Y / 2 + 3.5, 0))
		end
		advance(1.0)
		return m.State == "Ended" and m.Won == true
	end
	-- a won match of `players` on `level`, led by `leader`: the match, the log mark before the win, the end's time
	function H.won(players, level, leader, opts)
		local m = H.obby(players, level, leader)
		if not m then
			T.fail("(setup) no match on " .. tostring(level))
			return nil
		end
		local mark = H.mark()
		H.win(m, players, opts)
		if not (m.State == "Ended" and m.Won == true) then
			T.fail("(setup) the match on " .. tostring(level) .. " was not won", tostring(m.State) .. " / " .. tostring(m.Reason))
			return nil
		end
		return m, mark, m.EndedAt
	end
	function H.matchOf(p) return H.MSv().GetMatchOf(p) end
	function H.inLobby(p)
		return H.matchOf(p) == nil and p:GetAttribute("InMatch") ~= true
	end
	function H.level(p) return p:GetAttribute(K.config().Attr.ObbyLevel) end
	-- a win on `level` in the server profile (what unlocks the next one)
	function H.beat(p, level)
		local prof = H.DS().GetProfile(p)
		prof.Stats.BestTimes[level] = prof.Stats.BestTimes[level] or 999
	end

	------------------------------------------------------------------------------------------------
	-- every scenario: its players out again, the services as they were, whatever failed
	------------------------------------------------------------------------------------------------
	-- the BattleState traffic stays out of the client replay log, as the dungeon's smoke files keep theirs; the new
	-- "Restart" messages and the new match fields DO reach the replay (the note's A1: today's client meets them there)
	function H.quiet()
		if H.savedHook == nil and Mock._onRemote then
			H.savedHook = Mock._onRemote
			Mock._onRemote = function(entry)
				if entry.remote ~= "BattleState" then
					H.savedHook(entry)
				end
			end
		end
	end
	function H.loud()
		if H.savedHook then
			Mock._onRemote = H.savedHook
			H.savedHook = nil
		end
	end
	-- something the scenario swapped out comes back whatever fails
	function H.swap(tbl, key, value)
		local old = tbl[key]
		H.undo[#H.undo + 1] = function()
			tbl[key] = old
		end
		tbl[key] = value
		return old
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
			H.undo = {}
			H.quiet()
			H.spyOn()
			local ok, err = pcall(fn, add)
			H.spyOff()
			for i = #H.undo, 1, -1 do
				pcall(H.undo[i])
			end
			H.undo = {}
			pcall(H.endDungeons)
			pcall(K.endAllMatches, players)
			K.removePlayers(players)
			advance(5)
			H.loud()
			if not ok then
				error(err, 0)
			end
			K.flushErrors(name)
			K.flushWarnings(name, ALLOWED_WARNINGS)
		end)
	end

	-- a table with no key outside `allowed` (and something in it)
	function H.only(t, allowed)
		if type(t) ~= "table" or next(t) == nil then
			return false
		end
		for k in pairs(t) do
			local known = false
			for _, a in ipairs(allowed) do
				if a == k then
					known = true
				end
			end
			if not known then
				return false
			end
		end
		return true
	end
	function H.show(t)
		if type(t) ~= "table" then
			return tostring(t)
		end
		local parts = {}
		for k, v in pairs(t) do
			parts[#parts + 1] = tostring(k) .. "=" .. tostring(v)
		end
		table.sort(parts)
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	-- the toasts of kind "bad" `p` got after `mark` (a refusal's toast; a new match's welcome is "info")
	function H.bad(p, mark)
		local n = 0
		for _, e in ipairs(K.remotesFor("Notify", p.UserId, mark or 0)) do
			if e.args[2] == "bad" then
				n = n + 1
			end
		end
		return n
	end

	------------------------------------------------------------------------------------------------
	-- hc_i2_dungeon_next
	------------------------------------------------------------------------------------------------
	S.hc_i2_dungeon_next = H.scenario("hc_i2_dungeon_next", function(add)
		local L = add(H.player("NextSolo", 2))
		-- 1. solo, the timer path: the Open, "Next" 1.5 s after the End, the run when the ended one lets go
		local run, mark, e = H.cleared({ L }, 3, "timer")
		if not run then
			return
		end
		local id = run.Id
		advance(0.1)
		local open = H.lastRestart(L, "Open", mark) or {}
		T.check(open.Id == id and open.Open == true and open.Role == "Solo" and open.Floor == 3 and open.Next == 4 and open.For == WINDOW,
			"dungeon next: a cleared solo floor 3 opens the record: { Id, Open, Role = Solo, Floor = 3, Next = 4, For = 30 }", H.show(open))
		T.eq(#H.dstates(L, "End", mark), 1, "dungeon next: the End card is sent once, as today")
		H.at(e + 1.5)
		local markA = H.mark()
		local spies = #H.spy.list
		local ok, why = H.ask(L, "Next", id)
		T.check(ok == true, "dungeon next: the leader's \"Next\" with the record id is accepted", tostring(why))
		local go = H.lastRestart(L, "Go", markA) or {}
		T.check(go.Id == id and go.Go == true and go.Floor == 4 and go.In == 3, "dungeon next: ... and answered in the same step: { Id, Go, Floor = 4, In = 3 }", H.show(go))
		H.at(e + RETURN - 0.2)
		T.check(ok == true and (H.St().runOf[L] == run or H.St().runOf[L] == nil) and #H.toasts(L, markA) == 0, "dungeon next: no new run before the ended one lets go, and no toast (the note is the announcement)")
		H.at(e + RETURN + 0.15)
		local run2 = H.St().runOf[L]
		T.check(run2 ~= nil and run2 ~= run and run2.Floor == 4 and run2.State == "Hall" and run.Finished == true,
			"dungeon next: at End + 4 s the leader is in a new run on floor 4, the ended one finished", run2 and (tostring(run2.Floor) .. " " .. tostring(run2.State)) or "no run")
		T.check(run2 ~= nil and run2 ~= run and L:GetAttribute("InBattle") == run2.Id and #H.dstates(L, "Enter", markA) == 1, "dungeon next: ... bound to it, with the entrance cover of a normal start")
		T.eq(H.spyCalls(L.UserId, spies), 0, "dungeon next: the restart itself pays nothing")
		-- 2. "Again" on the new run's own record, after it let go: in the same step
		if run2 and run2 ~= run then
			H.prep(run2)
			H.toTreasure(run2)
			local mark2 = H.mark()
			H.DGS().Dg.endRun(run2, true, "Cleared")
			local e2 = H.now()
			H.at(e2 + 5)
			local okA, whyA = H.ask(L, "Again", run2.Id)
			local run3 = H.St().runOf[L]
			T.check(okA == true and run3 ~= nil and run3 ~= run2 and run3.Floor == 4, "dungeon next: \"Again\" 5 s after the restarted run's End starts floor 4 again in the same step", tostring(whyA))
			local go2 = H.lastRestart(L, "Go", mark2) or {}
			T.check(go2.Go == true and go2.In == 0 and go2.Floor == 4 and go2.Id == run2.Id, "dungeon next: ... its Go says In = 0", H.show(go2))
		end
		H.settle()
		-- 3. a party of two: the roles, the member's ack, the 3.5 s
		local M = add(H.player("NextMate", 0))
		local runP, markP, eP = H.cleared({ L, M }, 3, "timer")
		if not runP then
			return
		end
		advance(0.1)
		local oL, oM = H.lastRestart(L, "Open", markP) or {}, H.lastRestart(M, "Open", markP) or {}
		T.check(oL.Role == "Leader" and oL.Next == 4 and oM.Role == "Member" and oM.Next == nil and oM.Floor == 3 and oM.Id == runP.Id,
			"dungeon next: a party's record: the leader's Open says Leader and Next, the member's says Member and no Next", H.show(oL) .. " / " .. H.show(oM))
		H.at(eP + 1.5)
		local markG = H.mark()
		local okN, whyN = H.ask(L, "Next", runP.Id)
		local gL, gM = H.lastRestart(L, "Go", markG) or {}, H.lastRestart(M, "Go", markG) or {}
		T.check(okN == true and gL.In == 3 and gM.In == 3 and gM.Floor == 4 and gM.Id == runP.Id, "dungeon next: the accept sends the Go to the leader and to the member (floor 4, In = 3)", tostring(whyN) .. " " .. H.show(gM))
		advance(0.2)
		local ackAt = H.now()
		local okS = H.ask(M, "Stay", true, runP.Id)
		H.at(ackAt + NOTE + GRACE - 0.1)
		T.check(okN == true and okS == true and H.St().runOf[L] == nil and H.St().runOf[M] == nil, "dungeon next: the member's ack is taken; 3.4 s after it no run exists yet")
		H.at(ackAt + NOTE + GRACE + LOOP + 0.1)
		local runQ = H.St().runOf[L]
		T.check(runQ ~= nil and runQ.Floor == 4 and H.St().runOf[M] == runQ and #runQ.Order == 2, "dungeon next: the acked member is in the leader's new run on floor 4")
		T.check(#H.restart(M, "Off", markG) == 0 and #H.toasts(M, markG) == 0 and #H.toasts(L, markG) == 0, "dungeon next: ... no Off and no toast for anybody who came")
		local okAll, whyAll = H.oneActivity({ L, M })
		T.check(okAll, "dungeon next: one activity a player", whyAll)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_exploits (every refusal beside its positive control)
	------------------------------------------------------------------------------------------------
	function X.control(L)
		local run, _, e = H.cleared({ L }, 3, "timer")
		if not run then
			return nil
		end
		H.at(e + RETURN + 1)
		local ok, why = H.ask(L, "Next", run.Id)
		local run2 = H.St().runOf[L]
		T.check(ok == true and run2 ~= nil and run2.Floor == 4, "exploits (control): the same request with nothing wrong is accepted: \"Next\" after floor 3 starts floor 4", tostring(why))
		H.settle()
		return run
	end

	function X.wrongId(L, oldId)
		local run, mark = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		for _, case in ipairs({ { "no id", nil }, { "a wrong id", "D0" }, { "a number", 7 }, { "the id of an older record", oldId } }) do
			advance(1.6)
			local snap = H.snapshot({ L })
			local ok, why = H.ask(L, "Next", case[2])
			T.check(ok == false and why == OVER, "exploits X33: \"Next\" with " .. case[1] .. " is refused \"The run is over\"", tostring(why))
			H.untouched("exploits X33 (" .. case[1] .. ")", { L }, snap)
		end
		T.check(H.toasted(L, OVER, mark) >= 1, "exploits X33: ... with that toast")
		advance(1.6)
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok2 == true and H.St().runOf[L] ~= nil and H.St().runOf[L].Floor == 4, "exploits X33 (control): after four refusals the right id is still accepted", tostring(why2))
		H.settle()
	end

	function X.extraArg(L)
		local run = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local ok, why = H.ask(L, "Next", run.Id, 12)
		local r = H.St().runOf[L]
		T.check(ok == true and r ~= nil and r.Floor == 4, "exploits X7: \"Next\" with a floor of the client's (12) after floor 3 starts floor 4: the floor comes from the record", tostring(why) .. " " .. tostring(r and r.Floor))
		H.settle()
	end

	function X.sameFrame(L)
		local run, _, e = H.cleared({ L }, 3, "timer")
		if not run then
			return
		end
		H.at(e + 1)
		local ok1, why1 = H.ask(L, "Again", run.Id)
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok1 == true and ok2 == false and why2 == "Starting", "exploits X6: \"Again\" and \"Next\" in one frame: the first is accepted, the second refused \"Starting\"", tostring(why1) .. " / " .. tostring(why2))
		H.at(e + RETURN + 0.3)
		local r = H.St().runOf[L]
		T.check(r ~= nil and r ~= run and r.Floor == 3 and H.runCount() == 1, "exploits X6: ... one run, of the first request's floor (3)", tostring(r and r.Floor))
		H.settle()
		-- the Exit path: the run is formed in the accept's own step, so the second request finds the record used up
		local runB = H.cleared({ L }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		local okB1 = H.ask(L, "Next", runB.Id)
		local snap = H.snapshot({ L })
		local okB2, whyB2 = H.ask(L, "Again", runB.Id)
		local rB = H.St().runOf[L]
		T.check(okB1 == true and okB2 == false and whyB2 == OVER and H.runCount() == 1 and rB ~= nil and rB.Floor == 4,
			"exploits X6: the same on the Exit path: one run, of the first request's floor (4); the second finds the record used up", tostring(whyB2))
		H.untouched("exploits X6", { L }, snap)
		H.settle()
	end

	function X.lastFloor(add)
		local P = add(H.player("NextTop", 11))
		local run, mark = H.cleared({ P }, 12, "exit")
		if not run then
			return
		end
		advance(0.2)
		local open = H.lastRestart(P, "Open", mark)
		T.check(open ~= nil and open.Floor == 12 and open.Next == nil, "exploits X8: the Open after floor 12 carries no Next", H.show(open))
		local snap = H.snapshot({ P })
		local ok, why = H.ask(P, "Next", run.Id)
		T.check(ok == false and why == "Pick a floor", "exploits X8: \"Next\" after floor 12 is refused \"Pick a floor\"", tostring(why))
		H.untouched("exploits X8", { P }, snap)
		local ok2, why2 = H.ask(P, "Again", run.Id)
		T.check(ok2 == true and H.St().runOf[P] ~= nil and H.St().runOf[P].Floor == 12, "exploits X8 (control): \"Again\" on floor 12 is accepted", tostring(why2))
		H.settle()
	end

	function X.provisional(L)
		local run = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local ds = H.DS()
		local realP, realD = ds.IsProvisional, ds.GetDungeon
		H.swap(ds, "IsProvisional", function(p)
			if p == L then
				return true
			end
			return realP(p)
		end)
		local snap = H.snapshot({ L })
		local ok, why = H.ask(L, "Next", run.Id)
		T.check(ok == false and why == "Your save is still loading", "exploits X9: \"Next\" while the save is provisional is refused \"Your save is still loading\"", tostring(why))
		H.untouched("exploits X9", { L }, snap)
		ds.IsProvisional = realP
		-- Best did not move (what a provisional clear leaves): the floor rule of the pad holds for a restart
		H.swap(ds, "GetDungeon", function(p)
			if p == L then
				return { Best = 2, Cleared = {}, Runs = 0, Clears = 0 }
			end
			return realD(p)
		end)
		advance(1.6)
		local snap2 = H.snapshot({ L })
		local okB, whyB = H.ask(L, "Next", run.Id)
		T.check(okB == false and whyB == "Clear floor 3 first", "exploits X9: \"Next\" to floor 4 with Best 2 is refused \"Clear floor 3 first\"", tostring(whyB))
		H.untouched("exploits X9 (Best did not move)", { L }, snap2)
		ds.GetDungeon = realD
		advance(1.6)
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok2 == true and H.St().runOf[L] ~= nil and H.St().runOf[L].Floor == 4, "exploits X9 (control): with the save loaded the same tap is accepted (a refused request leaves the record usable)", tostring(why2))
		H.settle()
	end

	function X.otherParty(L)
		local run = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(0.2)
		H.toPad(L)
		local okC, whyC = H.DGS().CreateParty(L, 1)
		T.check(okC == true, "(setup) X10: the leader opens a lobby party in the window", tostring(whyC))
		advance(1.6)
		local snap = H.snapshot({ L })
		local ok, why = H.ask(L, "Next", run.Id)
		T.check(ok == false and why == "Leave your party first" and H.record(run.Id) ~= nil, "exploits X10: a leader who sits in another party is refused \"Leave your party first\", the record still open", tostring(why))
		H.untouched("exploits X10", { L }, snap)
		H.DGS().LeaveParty(L)
		advance(1.6)
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok2 == true and H.St().runOf[L] ~= nil and H.St().runOf[L].Floor == 4, "exploits X10: ... and after leaving that party the tap is accepted", tostring(why2))
		H.settle()
		-- a pad run in the window: the record is dead at that bind
		local runB = H.cleared({ L }, 3, "exit")
		if not runB then
			return
		end
		advance(0.2)
		local held = H.holds(L)
		local runC = H.floorRun({ L }, 1)
		T.check(held and runC ~= nil, "(setup) X10: the leader holds a record and starts a pad run in its window")
		H.settle()
		advance(1.6)
		local snap3 = H.snapshot({ L })
		local ok3, why3 = H.ask(L, "Again", runB.Id)
		T.check(ok3 == false and why3 == OVER, "exploits X10: a leader who started a pad run in the window: the record died at that bind", tostring(why3))
		H.untouched("exploits X10 (pad run)", { L }, snap3)
	end

	function X.closing(L)
		-- the closing flag while the record is open
		local run = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		H.DGS().SetClosing(true)
		local snap = H.snapshot({ L })
		local ok, why = H.ask(L, "Next", run.Id)
		T.check(ok == false and why == CLOSING, "exploits X12: \"Next\" while the server is closing is refused with the closing words", tostring(why))
		H.untouched("exploits X12", { L }, snap)
		H.DGS().SetClosing(false)
		advance(1.6)
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok2 == true and H.St().runOf[L] ~= nil, "exploits X12 (control): not closing, the same tap is accepted", tostring(why2))
		H.settle()
		-- a shutdown while the record is open
		local runB = H.cleared({ L }, 3, "exit")
		if not runB then
			return
		end
		advance(0.2)
		local held = H.holds(L)
		H.DGS().Shutdown()
		H.DGS().SetClosing(false)
		advance(1.6)
		local okB, whyB = H.ask(L, "Again", runB.Id)
		T.check(held and okB == false and whyB == OVER and not H.holds(L), "exploits X12: a shutdown kills an open record (\"The run is over\" afterwards)", tostring(whyB))
		-- a shutdown while a restart is pending
		local runC, _, eC = H.cleared({ L }, 3, "timer")
		if not runC then
			return
		end
		H.at(eC + 1)
		local okC, whyC = H.ask(L, "Next", runC.Id)
		H.at(eC + 2)
		H.DGS().Shutdown()
		H.DGS().SetClosing(false)
		H.at(eC + RETURN + 1.5)
		T.check(okC == true and H.St().runOf[L] == nil and H.runCount() == 0, "exploits X12: a shutdown while a restart is pending: nothing starts", tostring(whyC))
	end

	function X.flood(L)
		local run = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local markF = H.mark()
		local errors0 = #Mock.Errors
		for _ = 1, 20 do
			H.fire(L, "Again", run.Id)
			advance(FRAME)
		end
		advance(0.5)
		T.check(H.St().runOf[L] ~= nil and H.runCount() == 1 and H.busyPockets() == 1, "exploits X23: 20 \"Again\" in a second start one run")
		T.check(#H.toasts(L, markF) == 0 and #Mock.Errors == errors0, "exploits X23: ... the rest are dropped silently (no toast, no error)", table.concat(H.toasts(L, markF), " | "))
		H.settle()
	end

	function X.boundElsewhere(L)
		local run, _, e = H.cleared({ L }, 3, "timer")
		if not run then
			return
		end
		H.at(e + 2)
		T.check(H.St().runOf[L] == run and L:GetAttribute("InBattle") == run.Id, "(setup) X32: 2 s after a timer-path End the leader is still bound to the ended run")
		-- a ring battle's id on the attribute
		L:SetAttribute("InBattle", "B77")
		local snap = H.snapshot({ L })
		local ok, why = H.ask(L, "Again", run.Id)
		H.untouched("exploits X32 (a ring battle)", { L }, snap)
		L:SetAttribute("InBattle", run.Id)
		T.check(ok == false and why == "Finish your battle first", "exploits X32: bound to a ring battle at the accept: refused \"Finish your battle first\"", tostring(why))
		-- bound to a different run
		local other = { Id = "D0", State = "Fight", Members = {}, Order = {} }
		H.St().runOf[L] = other
		local snap2 = H.snapshot({ L })
		local ok2, why2 = H.ask(L, "Next", run.Id)
		H.untouched("exploits X32 (another run)", { L }, snap2)
		H.St().runOf[L] = run
		T.check(ok2 == false and why2 == "Finish your dungeon run first", "exploits X32: bound to a different run at the accept: refused \"Finish your dungeon run first\"", tostring(why2))
		-- the control: exactly the ended run's own binding is tolerated
		H.at(e + 3.7)
		local ok3, why3 = H.ask(L, "Again", run.Id)
		T.check(H.St().runOf[L] == run and ok3 == true, "exploits X32 (control): still bound to the ended run itself, the same tap is accepted", tostring(why3))
		H.at(e + RETURN + 0.3)
		T.check(H.St().runOf[L] ~= nil and H.St().runOf[L] ~= run, "exploits X32 (control): ... and its run starts when the ended one lets go")
		H.settle()
	end

	function X.errorEnd(L)
		local run = H.floorRun({ L }, 3)
		if not run then
			return
		end
		H.toTreasure(run)
		local mark = H.mark()
		H.DGS().Dg.endRun(run, false, "Error") -- the watchdog's end, after the clear
		advance(RETURN + 0.5)
		T.check(run.Cleared == true and run.EndReason == "Error", "(setup) X5: the floor was cleared before the Error end")
		T.eq(#H.restart(L, nil, mark), 0, "exploits X5: a run that ends \"Error\" after the clear opens no record (no Restart message)")
		local snap = H.snapshot({ L })
		local ok, why = H.ask(L, "Again", run.Id)
		T.check(ok == false and why == OVER, "exploits X5: ... and \"Again\" for it is refused \"The run is over\"", tostring(why))
		H.untouched("exploits X5", { L }, snap)
	end

	function X.rejoinLeader(add)
		local P = add(H.player("NextBack", 2))
		local run = H.cleared({ P }, 3, "exit")
		if not run then
			return
		end
		advance(0.5)
		local held = H.holds(P)
		local name, uid = P.Name, P.UserId
		Mock.RemovePlayer(P)
		advance(1.5)
		local P2 = add(H.playerId(name, uid, 0))
		advance(0.5)
		local snap = H.snapshot({ P2 })
		local ok, why = H.ask(P2, "Again", run.Id)
		T.check(held and ok == false and why == OVER and H.St().runOf[P2] == nil, "exploits X31: a leader who left the game and joined again (the same UserId) is a stranger to the record: \"The run is over\"", tostring(why))
		H.untouched("exploits X31", { P2 }, snap)
	end

	S.hc_i2_exploits = H.scenario("hc_i2_exploits", function(add)
		local L = add(H.player("NextCheat", 2))
		local first = X.control(L)
		if not first then
			return
		end
		X.wrongId(L, first.Id)
		X.extraArg(L)
		X.sameFrame(L)
		X.lastFloor(add)
		X.provisional(L)
		X.otherParty(L)
		X.closing(L)
		X.flood(L)
		X.boundElsewhere(L)
		X.errorEnd(L)
		X.rejoinLeader(add)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_restart_timing
	------------------------------------------------------------------------------------------------
	S.hc_i2_restart_timing = H.scenario("hc_i2_restart_timing", function(add)
		local L = add(H.player("NextTime", 2))
		-- 1. the accept 2 s after a timer-path End (X32: the leader is still bound to the ended run)
		local run, mark, e = H.cleared({ L }, 3, "timer")
		if not run then
			return
		end
		H.at(e + 2)
		local bound = H.St().runOf[L] == run
		local ok, why = H.ask(L, "Again", run.Id)
		T.check(bound and ok == true, "restart timing X32: \"Again\" 2 s after the End is accepted while the leader is still bound to the ended run", tostring(why))
		T.eq((H.lastRestart(L, "Go", mark) or {}).In, 2, "restart timing: its Go counts the 2 s the ended run still holds")
		local startedAt, early, two = nil, false, false
		while H.now() < e + RETURN + 0.6 do
			advance(FRAME)
			local r = H.St().runOf[L]
			if r and r ~= run then
				startedAt = startedAt or H.now()
				if not run.Finished then
					early = true
				end
			end
			if H.runCount() > 1 or H.busyPockets() > 1 then
				two = true
			end
		end
		T.check(startedAt ~= nil and startedAt >= e + RETURN - 1e-6 and startedAt <= e + RETURN + 2 * FRAME, "restart timing: the run starts when the ended one lets go: at End + 4 s, not before, not a loop later",
			startedAt and fmt("%.3f s after the End", startedAt - e) or "no run")
		T.check(startedAt ~= nil and not early and not two, "restart timing: never two runs, never a new run before the ended one finished, never a pocket in use twice")
		H.settle()
		-- 2. 10 s after the End: at once
		local runB, markB, eB = H.cleared({ L }, 3, "timer")
		if not runB then
			return
		end
		H.at(eB + 10)
		local okB, whyB = H.ask(L, "Again", runB.Id)
		local rB = H.St().runOf[L]
		T.check(okB == true and rB ~= nil and rB ~= runB and rB.Floor == 3, "restart timing: \"Again\" 10 s after the End starts the run in the same step", tostring(whyB))
		T.eq((H.lastRestart(L, "Go", markB) or {}).In, 0, "restart timing: ... its Go says In = 0")
		H.settle()
		-- 3. X4: solo, out through the Exit prompt, "Next" at once
		local runC, markC = H.cleared({ L }, 3, "exit")
		if not runC then
			return
		end
		advance(FRAME)
		local okC, whyC = H.ask(L, "Next", runC.Id)
		local rC = H.St().runOf[L]
		local goC = H.lastRestart(L, "Go", markC) or {}
		T.check(runC.Finished == true and okC == true and rC ~= nil and rC.Floor == 4, "restart timing X4: out through the Exit prompt, \"Next\": floor 4 starts in the same step", tostring(whyC))
		T.check(goC.Go == true and goC.In == 0 and goC.Floor == 4, "restart timing X4: ... with Go, In = 0", H.show(goC))
		H.settle()
		-- 4. X26: the record is gone after 30 s
		local runD, _, eD = H.cleared({ L }, 3, "timer")
		if not runD then
			return
		end
		H.at(eD + 29)
		T.check(H.holds(L) and H.record(runD.Id) ~= nil, "restart timing X26 (control): 29 s after the End the record is there")
		H.at(eD + 31)
		local snap = H.snapshot({ L })
		local okD, whyD = H.ask(L, "Again", runD.Id)
		T.check(okD == false and whyD == OVER, "restart timing X26: 31 s after the End \"Again\" is refused \"The run is over\"", tostring(whyD))
		T.check(not H.holds(L) and H.record(runD.Id) == nil, "restart timing X26: ... and the player holds no record")
		H.untouched("restart timing X26", { L }, snap)
		-- 5. X30: the consent window of a party restart
		local M = add(H.player("NextTimeMate", 0))
		local runE, _, eE = H.cleared({ L, M }, 3, "timer")
		if not runE then
			return
		end
		H.at(eE + 5)
		local posL, posM = K.root(L).Position, K.root(M).Position
		local a = H.now()
		local okE, whyE = H.ask(L, "Again", runE.Id)
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, runE.Id)
		local startAt = ackAt + NOTE + GRACE
		for _, at in ipairs({ 2.9, 3.4 }) do
			H.at(a + at)
			T.check(okE == true and not H.bound(L) and not H.bound(M) and H.runCount() == 0 and (K.root(L).Position - posL).Magnitude < 0.5 and (K.root(M).Position - posM).Magnitude < 0.5,
				fmt("restart timing X30: %.1f s after the accept: no new run, nobody bound, nobody moved", at), tostring(whyE))
		end
		H.at(startAt + LOOP + 2 * FRAME)
		local rE = H.St().runOf[L]
		T.check(rE ~= nil and H.St().runOf[M] == rE, "restart timing X30 (control): by the start moment + one loop the run exists, with both")
		T.check(rE ~= nil and rE.Started >= startAt - 1e-6, "restart timing X30: ... formed no earlier than 3.5 s after the member's ack", rE and fmt("%.3f s after the ack", rE.Started - ackAt) or "no run")
		H.settle()
		-- 6. the ended run kept from finishing (X32): nothing starts at the start moment, and the wait is given up
		local runF, markF, eF = H.cleared({ L }, 3, "timer")
		if not runF then
			return
		end
		H.at(eF + 2)
		local okF = H.ask(L, "Next", runF.Id)
		local rec = H.record(runF.Id)
		if T.check(okF == true and type(rec) == "table" and rec.Run == runF, "(setup) X32: a pending record that holds its ended run") then
			rec.Run = { Id = runF.Id, State = "Ending", Finished = false, EndedAt = eF, Party = runF.Party } -- a stand-in that never finishes
			H.at(eF + RETURN + 1.5)
			T.check(H.St().runOf[L] == nil and H.runCount() == 0, "restart timing X32: with the ended run kept from finishing nothing starts at the start moment")
			H.at(eF + RETURN + 2.4)
			T.check(H.record(runF.Id) ~= nil and H.runCount() == 0 and #H.toasts(L, markF) == 0, "restart timing X32: ... and the start still waits at End + 6.4 s (the ended run's watchdog is at 6 s)")
			H.at(eF + RETURN + 3 + LOOP + 0.2)
			T.check(H.runCount() == 0 and H.toasted(L, "The dungeon could not open, try again", markF) == 1 and #H.restart(L, "Off", markF) == 1 and H.record(runF.Id) == nil,
				"restart timing X32: 1 s after the ended run's watchdog (End + 7 s) the start is given up: the leader's one toast, an Off, the record dead")
		end
		H.settle()
		-- 7. X26: after the leader leaves the game the record is gone
		advance(1.6)
		local runG, markG = H.cleared({ L, M }, 3, "exit")
		if not runG then
			return
		end
		advance(0.5)
		local there = H.record(runG.Id) ~= nil and H.holds(M)
		Mock.RemovePlayer(L)
		advance(0.5)
		T.check(there and H.record(runG.Id) == nil and not H.holds(M) and #H.restart(M, "Off", markG) == 1, "restart timing X26: after the leader leaves the game the record is gone and the member's card is told (one Off)")
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_unlucky
	------------------------------------------------------------------------------------------------
	function X.farAndSilent(L, M1, M2)
		local run, _, e = H.cleared({ L, M1, M2 }, 3, "timer")
		if not run then
			return
		end
		H.at(e + RETURN + 1)
		Mock.Teleport(M1, CFrame.new(H.pad().Position + Vector3.new(80, 3.5, 0)))
		advance(0.1)
		local markA = H.mark()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		H.ask(M1, "Stay", true, run.Id) -- M2 never acks (an old client, a closed card, the Shop open, frozen)
		H.watch("unlucky", { L, M1, M2 }, NOTE + GRACE + LOOP + 0.3)
		local r = H.St().runOf[L]
		T.check(ok == true and r ~= nil and H.St().runOf[M1] == r, "unlucky: the member 80 studs from the gate who acked is in the run (the range test is off for a restart)", tostring(why))
		T.check(r ~= nil and H.St().runOf[M2] == nil and not H.bound(M2) and r.Members[M2.UserId] == nil, "unlucky X15: the member who never acked is not in the run, never bound")
		T.check(#H.restart(M2, "Off", markA) == 1 and #H.toasts(M2, markA) == 0, "unlucky X15: ... gets one Off and no toast")
		T.check(r ~= nil and #H.restart(M1, "Off", markA) == 0, "unlucky: the member who came gets no Off")
		local own = H.floorRun({ M2 }, 1)
		T.check(r ~= nil and own ~= nil and own ~= r, "unlucky X15: ... and can start a run of their own at once")
		H.settle()
	end

	function X.noCharacter(L, M)
		local run = H.cleared({ L, M }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local markA = H.mark()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		H.ask(M, "Stay", true, run.Id)
		advance(1.0)
		local hrp = K.root(M)
		local parent = hrp and hrp.Parent
		if hrp then
			hrp.Parent = nil -- respawning: no character root at the start moment
		end
		local gone = Mock.GetRoot(M) == nil or Mock.GetRoot(M).Parent == nil
		advance(NOTE + GRACE + LOOP - 0.8)
		if hrp and hrp.Parent == nil then
			hrp.Parent = parent
		end
		local r = H.St().runOf[L]
		T.check(ok == true and gone and r ~= nil and #r.Order == 1, "unlucky X17: a member has no character at the start moment: the run starts with the rest", tostring(why))
		T.check(H.St().runOf[M] == nil and not H.bound(M) and H.St().partyOf[M] == nil, "unlucky X17: ... that member is not bound, in no party")
		T.check(H.toasted(M, "Respawn first", markA) == 1 and #H.toasts(M, markA) == 1, "unlucky X17: ... with \"Respawn first\" as the one toast (not \"You were dropped from the party\")", table.concat(H.toasts(M, markA), " | "))
		T.eq(#H.restart(M, "Off", markA), 1, "unlucky X17: ... and one Off")
		H.settle()
	end

	function X.queued(add, L, M)
		local O = add(H.player("UnluckyHost", 0))
		local run = H.cleared({ L, M }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		-- another party's run, in a room change: M's join waits in its queue
		local host = H.floorRun({ O }, 1)
		if not host then
			T.fail("(setup) X18: no host run")
			return
		end
		host.Transit = true
		H.toPad(M)
		local okJ, whyJ = H.DGS().JoinParty(M, O.UserId)
		T.check(okJ == true and H.St().joinQueue[M] ~= nil, "(setup) X18: the member waits in another party's join queue", tostring(whyJ))
		local markA = H.mark()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		H.ask(M, "Stay", true, run.Id)
		advance(NOTE + GRACE + LOOP + 0.2)
		local r = H.St().runOf[L]
		T.check(ok == true and r ~= nil and r ~= host and r.Members[M.UserId] == nil and H.St().runOf[M] == nil, "unlucky X18: a member waiting in another party's join queue is skipped", tostring(why))
		T.check(#H.toasts(M, markA) == 0 and #H.restart(M, "Off", markA) == 1, "unlucky X18: ... with no toast, and one Off", table.concat(H.toasts(M, markA), " | "))
		T.check(H.St().joinQueue[M] ~= nil, "unlucky X18: ... and their place in that queue is kept")
		H.St().joinQueue[M] = nil
		H.settle()
	end

	function X.allOut(L, M)
		-- the member declines before the tap: the leader runs solo, with no grace
		local run = H.cleared({ L, M }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		H.ask(M, "Stay", false, run.Id)
		advance(0.2)
		local ok, why = H.ask(L, "Again", run.Id)
		local r = H.St().runOf[L]
		T.check(ok == true and r ~= nil and #r.Order == 1 and H.St().runOf[M] == nil, "unlucky X22: every other member out: the leader's \"Again\" starts a solo run at once", tostring(why))
		H.settle()
		-- the member is asked and never answers: the run starts with the rest at its time
		local runB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		local a = H.now()
		local okB = H.ask(L, "Again", runB.Id)
		H.at(a + NOTE + GRACE - 0.1)
		local none = H.St().runOf[L] == nil
		H.at(a + NOTE + GRACE + LOOP + 0.1)
		local rB = H.St().runOf[L]
		T.check(okB == true and none and rB ~= nil and #rB.Order == 1 and not H.bound(M), "unlucky X22: nobody acked: after the 3.5 s the run starts with the rest (the leader alone)")
		H.settle()
	end

	function X.leaderBusy(L, M)
		local cases = {
			{ "X10 (a lobby party opened during the 3 s)", "Leave your party first", function()
				H.toPad(L)
				return H.DGS().CreateParty(L, 1) == true
			end, function()
				H.DGS().LeaveParty(L)
			end },
			{ "X11 (a ring battle entered during the 3 s)", "Finish your battle first", function()
				L:SetAttribute("InBattle", "B77")
				return true
			end, function()
				L:SetAttribute("InBattle", nil)
			end },
			{ "X11 (an obby pad stepped on during the 3 s)", "Leave the portal party first", function()
				K.enterPortal(L)
				advance(0.5)
				return select(1, H.PS().IsLocked(L)) == true
			end, function()
				Mock.FromClient(H.remote("LeaveParty"), L)
				advance(0.3)
				K.leavePortalArea(L)
			end },
		}
		for _, case in ipairs(cases) do
			local run = H.cleared({ L, M }, 3, "exit")
			if not run then
				return
			end
			advance(1.6)
			local markA = H.mark()
			local a = H.now()
			local ok, why = H.ask(L, "Again", run.Id)
			advance(0.1)
			H.ask(M, "Stay", true, run.Id)
			advance(1.0)
			local set = case[3]()
			H.at(a + 0.1 + NOTE + GRACE + LOOP + 0.3)
			T.check(ok == true and set and H.St().runOf[L] == nil and H.St().runOf[M] == nil and H.runCount() == 0, "unlucky " .. case[1] .. ": nothing starts", tostring(why))
			T.check(H.toasted(L, case[2], markA) == 1 and H.bad(L, markA) == 1, "unlucky " .. case[1] .. ": the leader gets the one reason toast (" .. case[2] .. ")", table.concat(H.toasts(L, markA), " | "))
			T.check(#H.restart(M, "Off", markA) == 1 and #H.toasts(M, markA) == 0, "unlucky " .. case[1] .. ": the member gets Off and no toast")
			T.check(ok == true and H.record(run.Id) == nil and H.St().partyOf[M] == nil, "unlucky " .. case[1] .. ": the record is dead, the member in no party")
			case[4]()
			advance(0.5)
			H.settle()
		end
	end

	S.hc_i2_unlucky = H.scenario("hc_i2_unlucky", function(add)
		local t = H.team(add, 3, "Unlucky")
		local L, M1, M2 = t[1], t[2], t[3]
		X.farAndSilent(L, M1, M2)
		X.noCharacter(L, M1)
		X.queued(add, L, M1)
		X.allOut(L, M1)
		X.leaderBusy(L, M1)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_staggered
	------------------------------------------------------------------------------------------------
	S.hc_i2_staggered = H.scenario("hc_i2_staggered", function(add)
		local t = H.team(add, 3, "Stagger")
		local A, B, C = t[1], t[2], t[3]
		-- X1: the first leader walks out first, the heir last (12 s later)
		local run = H.floorRun({ A, B, C }, 3)
		if not run then
			T.fail("(setup) staggered: no run")
			return
		end
		H.toTreasure(run)
		local mark = H.mark()
		H.DGS().Quit(A)
		advance(0.5)
		T.eq(#H.restart(A, nil, mark), 0, "staggered: the first one out has no record yet (their End is today's card)")
		advance(11.5)
		H.DGS().Quit(C)
		advance(0.5)
		H.DGS().Quit(B)
		local e = H.now()
		advance(0.1)
		local oA, oB, oC = H.lastRestart(A, "Open", mark) or {}, H.lastRestart(B, "Open", mark) or {}, H.lastRestart(C, "Open", mark) or {}
		T.check(oB.Role == "Leader" and oA.Role == "Member" and oC.Role == "Member" and oA.Id == run.Id and oB.Next == 4 and oA.Next == nil,
			"staggered X1: the heir who walked out last leads the record; the first leader is a member of it", H.show(oA) .. " / " .. H.show(oB))
		advance(1.6)
		local snap = H.snapshot({ A, B, C })
		local okA, whyA = H.ask(A, "Next", run.Id)
		T.check(okA == false and whyA == "Only the leader starts the run", "staggered X1: the first leader's \"Next\" is refused \"Only the leader starts the run\"", tostring(whyA))
		H.untouched("staggered X1", { A, B, C }, snap)
		H.at(e + 20)
		local okB, whyB = H.ask(B, "Next", run.Id)
		T.check(okB == true, "staggered X2: the heir's \"Next\" 20 s after the last exit (32 s after the first End) is accepted: the 30 s count from the last one out", tostring(whyB))
		advance(0.1)
		H.ask(C, "Stay", true, run.Id)
		advance(NOTE + GRACE + LOOP + 0.2)
		local r = H.St().runOf[B]
		T.check(r ~= nil and r.Floor == 4 and H.St().runOf[C] == r and H.St().runOf[A] == nil, "staggered X1: the heir's run starts (floor 4) with the member who acked")
		H.settle()
		-- X2: real times. A walks out, B 6 s later, C (last) 15 s after A; C taps 1 s later; B acks, A's card is gone
		advance(1.6)
		local run2 = H.floorRun({ A, B, C }, 3)
		if not run2 then
			T.fail("(setup) staggered X2: no run")
			return
		end
		H.toTreasure(run2)
		local mark2 = H.mark()
		local t0 = H.now()
		H.DGS().Quit(A)
		H.at(t0 + 6)
		H.DGS().Quit(B)
		H.at(t0 + 15)
		H.DGS().Quit(C)
		local e2 = H.now()
		advance(FRAME)
		local oC2, eOpen = H.lastRestart(C, "Open", mark2)
		T.check(oC2 ~= nil and oC2.Role == "Leader" and oC2.For == WINDOW and math.abs(eOpen.time - e2) < 0.05 and #H.restart(A, "Open", mark2) == 1,
			"staggered X2: the record opens at the last one's exit, for 30 s from there, led by the last one out; the first one out is told then", H.show(oC2))
		H.at(e2 + 1)
		local markT = H.mark()
		local okC, whyC = H.ask(C, "Again", run2.Id)
		local gA, gB = H.lastRestart(A, "Go", markT), H.lastRestart(B, "Go", markT)
		T.check(okC == true and gA ~= nil and gB ~= nil and gB.In == 3, "staggered X2: the Go goes to every member who can still come, In = 3", tostring(whyC))
		advance(0.2)
		H.ask(B, "Stay", true, run2.Id) -- B's card is 10 s old and still up; A's is 16 s old and gone: no ack
		advance(NOTE + GRACE + LOOP + 0.2)
		local r2 = H.St().runOf[C]
		T.check(r2 ~= nil and H.St().runOf[B] == r2 and H.St().runOf[A] == nil and not H.bound(A), "staggered X2: B and C are in the run, A is not")
		T.check(#H.restart(A, "Off", markT) == 1 and #H.toasts(A, markT) == 0, "staggered X2: A gets Off and no toast")
		local own = H.floorRun({ A }, 1)
		T.check(r2 ~= nil and own ~= nil, "staggered X2: ... and A is free at once")
		H.settle()
		-- X3: the last one out disconnects
		advance(1.6)
		local D = add(H.player("StaggerGone", 0))
		local run3 = H.floorRun({ A, D }, 3)
		if not run3 then
			T.fail("(setup) staggered X3: no run")
			return
		end
		H.toTreasure(run3)
		local mark3 = H.mark()
		H.DGS().Quit(A)
		advance(0.5)
		Mock.RemovePlayer(D)
		advance(0.5)
		T.check(run3.EndReason == "Disconnect" and run3.Cleared == true, "(setup) X3: the cleared run ended \"Disconnect\"", tostring(run3.EndReason))
		T.eq(#H.restart(A, nil, mark3), 0, "staggered X3: the last one out disconnected: no record, no message")
		local snap3 = H.snapshot({ A })
		local ok3, why3 = H.ask(A, "Next", run3.Id)
		T.check(ok3 == false and why3 == OVER, "staggered X3: ... and nobody restarts (\"The run is over\")", tostring(why3))
		H.untouched("staggered X3", { A }, snap3)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_ack
	------------------------------------------------------------------------------------------------
	-- a party record of `players` (the leader first), out through the Exit prompt, the leader's "Again" accepted:
	-- the ended run, the mark before the accept, the accept's time
	function H.pending(players, action)
		local run = H.cleared(players, 3, "exit")
		if not run then
			return nil
		end
		advance(1.6)
		local mark = H.mark()
		local a = H.now()
		local ok, why = H.ask(players[1], action or "Again", run.Id)
		if not T.check(ok == true, "(setup) the leader's \"" .. (action or "Again") .. "\" is accepted", tostring(why)) then
			H.settle()
			return nil
		end
		return run, mark, a
	end
	-- the run the leader is in after the start moment of a restart whose last ack was taken at `ackAt` (nil: none)
	function H.started(L, a, ackAt)
		H.at(math.max(a, ackAt or a) + NOTE + GRACE + LOOP + 2 * FRAME)
		return H.St().runOf[L]
	end

	function X.ackControl(add, L, M)
		local Z = add(H.player("AckStranger", 0))
		-- the control: an acked member is in the run
		local run, mark, a = H.pending({ L, M })
		if not run then
			return
		end
		advance(0.1)
		local ackAt = H.now()
		local okS, whyS = H.ask(M, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(okS == true and r ~= nil and H.St().runOf[M] == r, "ack (control): a member whose ack was taken is in the leader's run", tostring(whyS))
		T.check(#H.restart(M, "Off", mark) == 0 and #H.toasts(M, mark) == 0, "ack (control): ... with no Off and no toast")
		H.settle()
		-- X13: the forged acks
		local runB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		local markB = H.mark()
		local early = H.ask(M, "Stay", true, runB.Id) -- before the accept
		advance(0.2)
		local aB = H.now()
		local okB, whyB = H.ask(L, "Again", runB.Id)
		advance(0.1)
		local stranger = H.ask(Z, "Stay", true, runB.Id)
		local wrongId = H.ask(M, "Stay", true, "D0")
		local notBool = H.ask(M, "Stay", "yes", runB.Id)
		local number = H.ask(M, "Stay", 1, runB.Id)
		local leader = H.ask(L, "Stay", true, runB.Id)
		T.check(okB == true and early ~= true and stranger ~= true and wrongId ~= true and notBool ~= true and number ~= true and leader ~= true,
			"ack X13: an ack before the accept, from a stranger, with a wrong id, with a non-boolean, from the leader: none is taken", tostring(whyB))
		local rB = H.started(L, aB, nil)
		T.check(rB ~= nil and #rB.Order == 1 and H.St().runOf[M] == nil and not H.bound(M) and not H.bound(Z), "ack X13: ... the run starts with the leader alone, nobody else bound")
		T.check(#H.toasts(M, markB) == 0 and #H.toasts(Z, markB) == 0 and #H.restart(Z, nil, markB) == 0, "ack X13: ... no toast for the member, no toast and no message for the stranger",
			table.concat(H.toasts(M, markB), " | "))
		T.eq(#H.restart(M, "Off", markB), 1, "ack X13: ... the member who was not in gets one Off")
		H.settle()
	end

	function X.outStaysOut(L, M)
		-- X14: a decline, then an ack
		local run, mark, a = H.pending({ L, M })
		if not run then
			return
		end
		advance(0.1)
		H.ask(M, "Stay", false, run.Id)
		local offNow = #H.restart(M, "Off", mark)
		advance(0.1)
		local again = H.ask(M, "Stay", true, run.Id)
		local r = H.started(L, a, nil)
		T.check(offNow == 1, "ack X14: a decline is answered with Off in its own step")
		T.check(again ~= true and r ~= nil and #r.Order == 1 and H.St().runOf[M] == nil and not H.bound(M), "ack X14: \"Stay\" false then \"Stay\" true: out stays out")
		T.check(#H.restart(M, "Off", mark) == 1 and #H.toasts(M, mark) == 0, "ack X14: ... one Off in all, no toast")
		H.settle()
		-- X27: the client acks and the member taps Leave 0.05 s later
		local runB, markB, aB = H.pending({ L, M })
		if not runB then
			return
		end
		advance(0.1)
		local ackAt = H.now()
		local okS = H.ask(M, "Stay", true, runB.Id)
		advance(0.05)
		H.ask(M, "Stay", false, runB.Id)
		local rB = H.started(L, aB, ackAt)
		T.check(okS == true and rB ~= nil and #rB.Order == 1 and H.St().runOf[M] == nil and not H.bound(M), "ack X27: an ack and a Leave 0.05 s later: the decline is taken, the member is not bound")
		T.eq(#H.restart(M, "Off", markB), 1, "ack X27: ... with one Off")
		H.settle()
	end

	function X.lastMoment(L, M)
		local run, mark, a = H.pending({ L, M })
		if not run then
			return
		end
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		H.at(ackAt + NOTE + 0.2) -- the count on screen is at zero, the grace still runs
		local before = H.St().runOf[L] == nil and H.St().runOf[M] == nil
		H.ask(M, "Stay", false, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(before and r ~= nil and #r.Order == 1 and H.St().runOf[M] == nil and not H.bound(M), "ack X16: a Leave inside the 0.5 s grace: the member is not bound, the run starts with the rest")
		T.check(#H.restart(M, "Off", mark) == 1 and #H.toasts(M, mark) == 0, "ack X16: ... one Off, no toast")
		H.settle()
	end

	function X.ackFlood(L, M)
		-- 20 acks a second
		local run, mark, a = H.pending({ L, M })
		if not run then
			return
		end
		local errors0 = #Mock.Errors
		advance(0.1)
		local ackAt = H.now()
		for _ = 1, 20 do
			H.fire(M, "Stay", true, run.Id)
			advance(FRAME)
		end
		local r = H.started(L, a, H.now())
		T.check(r ~= nil and H.St().runOf[M] == r and r.Started <= ackAt + NOTE + GRACE + LOOP + 2 * FRAME, "ack X24: 20 \"Stay\" true a second: the same result as one (the member is in, the start is where the first ack put it)",
			r and fmt("started %.2f s after the first ack", r.Started - ackAt) or "no run")
		T.check(#H.toasts(M, mark) == 0 and #H.restart(M, "Off", mark) == 0 and #Mock.Errors == errors0, "ack X24: ... no error, no toast, no Off")
		H.settle()
		-- 20 declines a second
		local runB, markB, aB = H.pending({ L, M })
		if not runB then
			return
		end
		advance(0.1)
		for _ = 1, 20 do
			H.fire(M, "Stay", false, runB.Id)
			advance(FRAME)
		end
		local rB = H.started(L, aB, nil)
		T.check(rB ~= nil and #rB.Order == 1 and H.St().runOf[M] == nil and not H.bound(M), "ack X24: 20 \"Stay\" false a second: the member is out, the run starts with the rest")
		T.check(#H.restart(M, "Off", markB) == 1 and #H.toasts(M, markB) == 0 and #Mock.Errors == errors0, "ack X24: ... exactly one Off, no toast, no error")
		H.settle()
	end

	function X.declineLands(L, M)
		-- the bucket drained first
		local run, mark, a = H.pending({ L, M })
		if not run then
			return
		end
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		local rate = nil
		for _ = 1, 12 do
			local _, why = H.ask(M, "Open")
			if why == "rate" then
				rate = true
			end
		end
		local okD = H.ask(M, "Stay", false, run.Id)
		local offNow = #H.restart(M, "Off", mark)
		local r = H.started(L, a, ackAt)
		T.check(rate == true, "(setup) X28: the member's request bucket is empty")
		T.check(okD == true and offNow == 1, "ack X28: a decline with the bucket drained is taken, and answered with Off in its own step")
		T.check(r ~= nil and #r.Order == 1 and H.St().runOf[M] == nil and not H.bound(M), "ack X28: ... the member is not bound")
		H.settle()
		-- right after a junk "Stay"
		local runB, markB, aB = H.pending({ L, M })
		if not runB then
			return
		end
		advance(0.1)
		local ackAt2 = H.now()
		H.ask(M, "Stay", true, runB.Id)
		H.ask(M, "Stay", "junk", runB.Id)
		H.ask(M, "Stay", false, runB.Id)
		local rB = H.started(L, aB, ackAt2)
		T.check(rB ~= nil and #rB.Order == 1 and H.St().runOf[M] == nil and #H.restart(M, "Off", markB) == 1, "ack X28: a decline right after a junk \"Stay\" is taken: not bound, one Off")
		H.settle()
	end

	function X.ackWindow(L, M1, M2)
		local run, mark, a = H.pending({ L, M1, M2 })
		if not run then
			return
		end
		H.at(a + 0.9)
		local ackAt = H.now()
		local ok1 = H.ask(M1, "Stay", true, run.Id)
		H.at(a + 1.1)
		local ok2 = H.ask(M2, "Stay", true, run.Id)
		local offNow = #H.restart(M2, "Off", mark)
		T.check(ok1 == true, "ack X29: an ack 0.9 s after the accept is taken")
		T.check(ok2 ~= true and offNow == 1, "ack X29: an ack 1.1 s after the accept is refused, with Off at once")
		local early = false
		while H.now() < ackAt + NOTE + GRACE - FRAME do
			advance(FRAME)
			if H.St().runOf[L] ~= nil or H.St().runOf[M1] ~= nil then
				early = true
			end
		end
		H.at(ackAt + NOTE + GRACE + LOOP + 2 * FRAME)
		local r = H.St().runOf[L]
		T.check(not early and r ~= nil and H.St().runOf[M1] == r and r.Started >= ackAt + NOTE + GRACE - 1e-6, "ack X29: no run exists before the 0.9 s ack + 3.5 s; then the run, with that member",
			r and fmt("started %.3f s after the ack", r.Started - ackAt) or "no run")
		T.check(r ~= nil and H.St().runOf[M2] == nil and not H.bound(M2) and #H.restart(M2, "Off", mark) == 1 and #H.toasts(M2, mark) == 0, "ack X29: the late member is not bound: one Off, no toast; the run started with the rest at its time")
		H.settle()
	end

	function X.rejoinMember(add, L, M1, M2)
		local run = H.cleared({ L, M1, M2 }, 3, "exit")
		if not run then
			return nil
		end
		advance(0.5)
		local name, uid = M1.Name, M1.UserId
		Mock.RemovePlayer(M1)
		advance(1.5)
		local back = add(H.playerId(name, uid, 0))
		advance(0.5)
		local mark = H.mark()
		local a = H.now()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		local ackAt = H.now()
		local forged = H.ask(back, "Stay", true, run.Id)
		H.ask(M2, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(ok == true and r ~= nil and H.St().runOf[M2] == r, "ack X31 (control): the member who stayed in the game and acked is in the run", tostring(why))
		T.check(forged ~= true and H.St().runOf[back] == nil and not H.bound(back) and #H.toasts(back, mark) == 0 and #H.restart(back, "Go", mark) == 0,
			"ack X31: a member who left the game and joined again (the same UserId) is not a member: no Go, the ack ignored, not bound, no toast")
		H.settle()
		return back
	end

	S.hc_i2_ack = H.scenario("hc_i2_ack", function(add)
		local t = H.team(add, 3, "Ack")
		local L, M1, M2 = t[1], t[2], t[3]
		X.ackControl(add, L, M1)
		X.outStaysOut(L, M1)
		X.lastMoment(L, M1)
		X.ackFlood(L, M1)
		X.declineLands(L, M1)
		X.ackWindow(L, M1, M2)
		X.rejoinMember(add, L, M1, M2)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_begin_fail
	------------------------------------------------------------------------------------------------
	-- a pending party restart whose start is broken by `breakIt` (installed 1 s after the accept, mended by its return
	-- value right after the start moment): the ended run, the mark, the leader's run afterwards
	function H.broken(L, M, breakIt)
		local run, mark, a = H.pending({ L, M })
		if not run then
			return nil
		end
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		advance(1.0)
		local mend = breakIt and breakIt() or nil
		local r = H.started(L, a, ackAt)
		if mend then
			mend()
		end
		return run, mark, r
	end

	S.hc_i2_begin_fail = H.scenario("hc_i2_begin_fail", function(add)
		local t = H.team(add, 2, "BeginFail")
		local L, M = t[1], t[2]
		local St = H.St()
		-- the control: nothing broken, the run starts with both
		local run0, mark0, r0 = H.broken(L, M, nil)
		if not run0 then
			return
		end
		T.check(r0 ~= nil and St.runOf[M] == r0 and #H.toasts(L, mark0) == 0 and #H.toasts(M, mark0) == 0, "begin fail (control): with nothing broken the restart starts the run with both, no toast")
		H.settle()
		-- X19: no free pocket at the start moment
		local FULL = "The dungeon is full, try again in a minute"
		local run1, mark1, r1 = H.broken(L, M, function()
			local set = {}
			for i = 1, H.DGS().MAX_DUNGEONS do
				if not St.pocketBusy[i] then
					St.pocketBusy[i] = true
					set[#set + 1] = i
				end
			end
			local function mend()
				for _, i in ipairs(set) do
					St.pocketBusy[i] = nil
				end
				set = {}
			end
			H.undo[#H.undo + 1] = mend
			return mend
		end)
		if not run1 then
			return
		end
		T.check(r1 == nil and St.runOf[M] == nil and H.runCount() == 0, "begin fail X19: no free pocket at the start moment: nothing starts")
		T.check(H.toasted(L, FULL, mark1) == 1 and #H.toasts(L, mark1) == 1 and H.toasted(M, FULL, mark1) == 1 and #H.toasts(M, mark1) == 1, "begin fail X19: ... one toast each (\"The dungeon is full, try again in a minute\")",
			table.concat(H.toasts(L, mark1), " | ") .. " / " .. table.concat(H.toasts(M, mark1), " | "))
		T.check(St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil and H.record(run1.Id) == nil and not H.bound(L) and not H.bound(M),
			"begin fail X19: ... no party left behind, nobody bound, the record dead")
		T.eq(#H.restart(M, "Off", mark1), 1, "begin fail X19: ... the member's note goes away (one Off)")
		H.settle()
		-- X20: the build fails at the start moment
		local OPEN = "The dungeon could not open, try again"
		local builder = St.deps.DungeonBuilder
		local run2, mark2, r2 = H.broken(L, M, function()
			local real = builder.BuildRun
			builder.BuildRun = function()
				error("hc_i2_begin_fail: an injected build failure")
			end
			local function mend()
				builder.BuildRun = real
			end
			H.undo[#H.undo + 1] = mend
			return mend
		end)
		if not run2 then
			return
		end
		T.check(r2 == nil and St.runOf[M] == nil and H.runCount() == 0, "begin fail X20: BuildRun fails at the start moment: nothing starts")
		T.check(H.toasted(L, OPEN, mark2) == 1 and #H.toasts(L, mark2) == 1, "begin fail X20: ... the leader's one toast (\"The dungeon could not open, try again\")", table.concat(H.toasts(L, mark2), " | "))
		T.check(#H.restart(M, "Off", mark2) == 1 and #H.toasts(M, mark2) == 0, "begin fail X20: ... the member gets Off and no toast", table.concat(H.toasts(M, mark2), " | "))
		T.check(St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil and H.busyPockets() == 0 and H.record(run2.Id) == nil and not H.bound(L) and not H.bound(M),
			"begin fail X20: ... no party left behind, the pocket flag released, the record dead")
		H.settle()
		-- X21: Dg.begin's refused-leader path (the leader loses the team between the party and the entry check)
		local battle = St.deps.BattleService
		local run3, mark3, r3 = H.broken(L, M, function()
			local real = battle.TeamSpec
			battle.TeamSpec = function(p, ...)
				if p == L and St.partyOf[L] ~= nil then
					return nil, "You need a pet"
				end
				return real(p, ...)
			end
			local function mend()
				battle.TeamSpec = real
			end
			H.undo[#H.undo + 1] = mend
			return mend
		end)
		if not run3 then
			return
		end
		T.check(r3 == nil and St.runOf[M] == nil and H.runCount() == 0, "begin fail X21: the leader is refused inside Dg.begin: nothing starts")
		T.check(St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil and H.busyPockets() == 0, "begin fail X21: ... the new party is removed: every member's partyOf is nil, no pocket held")
		T.check(H.toasted(L, "You need a pet", mark3) == 1 and #H.toasts(L, mark3) == 1, "begin fail X21: ... the leader gets the one reason toast", table.concat(H.toasts(L, mark3), " | "))
		T.check(#H.restart(M, "Off", mark3) == 1 and #H.toasts(M, mark3) == 0 and H.record(run3.Id) == nil, "begin fail X21: ... the member gets Off and no toast, the record dead", table.concat(H.toasts(M, mark3), " | "))
		local okAll, whyAll = H.oneActivity({ L, M })
		T.check(okAll, "begin fail: one activity a player, nobody in a party without a run", whyAll)
		-- and the pad works again for both
		local own = H.floorRun({ L, M }, 3)
		T.check(own ~= nil and #own.Order == 2, "begin fail (control): after three failed starts the same two start a run at the pad")
		H.settle()
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_messages
	------------------------------------------------------------------------------------------------
	-- every Restart message `p` got for record `id`: the contract's keys only, under 100 bytes, at most three
	function X.shape(label, p, id, mark)
		local list = H.restart(p, nil, mark, id)
		local bad = nil
		for _, e in ipairs(list) do
			local pl = e.payload
			local good
			if pl.Open == true then
				good = H.only(pl, { "Id", "Open", "Role", "Floor", "Next", "For" }) and (pl.Role == "Solo" or pl.Role == "Leader" or pl.Role == "Member")
					and type(pl.Floor) == "number" and type(pl.For) == "number" and (pl.Next == nil or pl.Next == pl.Floor + 1)
			elseif pl.Go == true then
				good = H.only(pl, { "Id", "Go", "Floor", "In" }) and type(pl.Floor) == "number" and type(pl.In) == "number" and pl.In == math.floor(pl.In) and pl.In >= 0
			elseif pl.Off == true then
				good = H.only(pl, { "Id", "Off" })
			else
				good = false
			end
			if not good or type(pl.Id) ~= "string" or H.bytes(pl) >= 100 then
				bad = bad or H.show(pl)
			end
		end
		T.check(#list >= 1 and bad == nil, label .. ": every Restart payload has the contract's keys only and is under 100 bytes", bad or (#list .. " messages"))
		T.check(#list <= 3, label .. ": at most three Restart messages for one player and one record", #list .. " messages")
	end

	function X.dungeonMessages(add)
		local L = add(H.player("MsgLead", 2))
		local M = add(H.player("MsgMate", 0))
		-- solo, the Exit path: Go, In = 0
		local run, mark = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local ok, why = H.ask(L, "Next", run.Id)
		local go = H.lastRestart(L, "Go", mark, run.Id) or {}
		T.check(ok == true and go.In == 0 and go.Floor == 4, "messages X34: solo on the Exit path: Go, In = 0", tostring(why) .. " " .. H.show(go))
		advance(0.2)
		X.shape("messages (solo, the Exit path)", L, run.Id, mark)
		H.settle()
		-- solo, 1 s after a timer-path End: Go, In = 3, the run at End + 4 s
		local runB, markB, eB = H.cleared({ L }, 3, "timer")
		if not runB then
			return
		end
		H.at(eB + 1 + 2 * FRAME)
		local okB = H.ask(L, "Again", runB.Id)
		local goB = H.lastRestart(L, "Go", markB, runB.Id) or {}
		H.at(eB + RETURN - 3 * FRAME)
		local notYet = H.St().runOf[L] == runB or H.St().runOf[L] == nil
		H.at(eB + RETURN + 0.15)
		local rB = H.St().runOf[L]
		T.check(okB == true and goB.In == 3 and goB.Floor == 3, "messages X34: solo 1 s after a timer-path End: Go, In = 3", H.show(goB))
		T.check(notYet and rB ~= nil and rB ~= runB, "messages X34: ... and the run at End + 4 s")
		X.shape("messages (solo, the timer path)", L, runB.Id, markB)
		H.settle()
		-- a party whose members all declined: Go to the leader with the solo In, the start with no grace
		local runC, markC = H.cleared({ L, M }, 3, "exit")
		if not runC then
			return
		end
		advance(1.6)
		H.ask(M, "Stay", false, runC.Id)
		advance(0.1)
		local markGo = H.mark()
		local okC = H.ask(L, "Again", runC.Id)
		local goC = H.lastRestart(L, "Go", markGo, runC.Id) or {}
		local rC = H.St().runOf[L]
		T.check(okC == true and goC.In == 0 and rC ~= nil and #rC.Order == 1, "messages X34: a party whose members all declined: Go to the leader with the solo In (0), the start with no grace", H.show(goC))
		T.check(#H.restart(M, "Go", markGo) == 0 and #H.restart(M, "Off", markC, runC.Id) == 1, "messages X34: ... the member who declined gets no Go (one Off, at the decline)")
		advance(0.2)
		X.shape("messages (the leader of a declined party)", L, runC.Id, markC)
		X.shape("messages (a member who declined)", M, runC.Id, markC)
		H.settle()
		-- a party: In is 4 in the timer path's first second, 3 after it
		for _, case in ipairs({ { 0.5, 4 }, { 1.5, 3 } }) do
			local runD, markD, eD = H.cleared({ L, M }, 3, "timer")
			if not runD then
				return
			end
			H.at(eD + case[1])
			local a = H.now()
			local okD = H.ask(L, "Again", runD.Id)
			local gL, gM = H.lastRestart(L, "Go", markD, runD.Id) or {}, H.lastRestart(M, "Go", markD, runD.Id) or {}
			T.check(okD == true and gL.In == case[2] and gM.In == case[2], fmt("messages X34: a party %.1f s after a timer-path End: Go to both, In = %d", case[1], case[2]), H.show(gL) .. " / " .. H.show(gM))
			advance(0.2)
			local ackAt = H.now()
			H.ask(M, "Stay", true, runD.Id)
			H.at(math.max(math.max(a + NOTE, eD + RETURN) + GRACE, ackAt + NOTE + GRACE) + LOOP + 2 * FRAME)
			local rD = H.St().runOf[L]
			T.check(rD ~= nil and rD ~= runD and H.St().runOf[M] == rD, "messages X34: ... and the run starts with both")
			T.check(#H.restart(L, "Go", markD, runD.Id) == 1 and #H.restart(M, "Go", markD, runD.Id) == 1, "messages: a later ack sends no second Go")
			X.shape("messages (a party's leader)", L, runD.Id, markD)
			X.shape("messages (a party's member)", M, runD.Id, markD)
			H.settle()
		end
	end

	function X.obbyMessages(add)
		local P = add(H.player("MsgClimb", 0))
		local Q = add(H.player("MsgClimbMate", 0))
		local V = K.V
		-- a solo win: Lead, Next, the accept's broadcast with In = 0
		local m, mark, e = H.won({ P }, "Easy", P)
		if not m then
			return
		end
		local res = H.result(P, mark) or {}
		T.check(res.Lead == P.UserId and res.Next == "Medium", "messages O18: the leader's MatchResult carries Lead and, for a win that unlocked the next level, Next", "Lead " .. tostring(res.Lead) .. ", Next " .. tostring(res.Next))
		T.eq(#V.matchResult(res), 0, "messages: that MatchResult still passes today's validator")
		advance(0.6)
		local states = H.mstates(P, mark)
		local last = states[#states] and states[#states].state or {}
		T.check(type(last) == "table" and last.Phase == "Ended" and last.Lead == P.UserId and last.Restart == nil, "messages O18: the Ended MatchState carries Lead, and no Restart before an accept")
		H.at(e + 1)
		local markA = H.mark()
		H.pick(P, "Easy", "Restart")
		local first = H.mstates(P, markA)[1]
		local st = first and first.state or {}
		T.check(type(st) == "table" and type(st.Restart) == "table" and st.Restart.Level == "Easy" and st.Restart.In == 0 and H.only(st.Restart, { "Level", "In" }),
			"messages O18: a solo accept is broadcast in its own step: Restart = { Level, In = 0 }", type(st) == "table" and H.show(st.Restart) or "no MatchState")
		T.eq(type(st) == "table" and #V.matchState(st) or -1, 0, "messages: that MatchState still passes today's validator")
		advance(1.0)
		K.endAllMatches({ P })
		-- a party win: the member's payload, the accept's broadcast, In counted again in every broadcast
		local m2, mark2, e2 = H.won({ P, Q }, "Easy", P)
		if not m2 then
			return
		end
		local resP, resQ = H.result(P, mark2) or {}, H.result(Q, mark2) or {}
		T.check(resP.Lead == P.UserId and resQ.Lead == P.UserId and resP.Next == nil and resQ.Next == nil, "messages O18: every member's MatchResult names the leader; Next only for the leader, only for a new unlock",
			"Lead " .. tostring(resP.Lead) .. " / " .. tostring(resQ.Lead) .. ", Next " .. tostring(resP.Next) .. " / " .. tostring(resQ.Next))
		H.at(e2 + 1)
		local markB = H.mark()
		local a = H.now()
		H.pick(P, "Easy", "Restart")
		local firstQ = H.mstates(Q, markB)[1]
		local stQ = firstQ and firstQ.state or {}
		local meP, meQ = H.memberOf(stQ, P) or {}, H.memberOf(stQ, Q) or {}
		T.check(firstQ ~= nil and math.abs(firstQ.time - a) < 1e-6 and type(stQ) == "table" and type(stQ.Restart) == "table" and stQ.Restart.Level == "Easy" and stQ.Restart.In == 3,
			"messages O18: a party accept is broadcast to the member in its own step: Restart = { Level, In = 3 }", type(stQ) == "table" and H.show(stQ.Restart) or "no MatchState")
		T.check(meP.Stay == true and meQ.Stay == nil and type(stQ) == "table" and stQ.Lead == P.UserId, "messages O18: ... the leader's entry carries Stay from the accept, the member's not yet")
		advance(0.2)
		local markS = H.mark()
		local ackAt = H.now()
		H.pick(Q, "Easy", "Stay")
		local afterAck = H.mstates(Q, markS)[1]
		local stS = afterAck and afterAck.state or {}
		T.check(afterAck ~= nil and math.abs(afterAck.time - ackAt) < 1e-6 and (H.memberOf(stS, Q) or {}).Stay == true, "messages O18: an ack that was taken is broadcast in its own step, with Stay on that member's entry")
		local startAt = type(m2.Restart) == "table" and m2.Restart.StartAt or nil
		T.check(type(startAt) == "number" and math.abs(startAt - (ackAt + NOTE + GRACE)) < 1e-6, "messages: (white-box) the start moment is the ack + 3.5 s", tostring(startAt))
		-- every broadcast until the start: In = max(0, ceil(StartAt - 0.5 - now)), on the StartAt of its moment
		H.at((startAt or (ackAt + NOTE + GRACE)) - 2 * FRAME)
		local wrong, seen, least = nil, 0, nil
		for _, entry in ipairs(H.mstates(Q, markB)) do
			local s = entry.state
			if type(s) == "table" and type(s.Restart) == "table" then
				seen = seen + 1
				local start = (entry.time < ackAt - 1e-6) and (a + NOTE + GRACE) or (ackAt + NOTE + GRACE)
				local x = start - GRACE - entry.time
				local lo, hi = math.max(0, math.ceil(x - 1e-3)), math.max(0, math.ceil(x + 1e-3))
				if s.Restart.In ~= lo and s.Restart.In ~= hi then
					wrong = wrong or fmt("In = %s at %.3f s before the start (want %d)", tostring(s.Restart.In), start - entry.time, lo)
				end
				if #V.matchState(s) > 0 then
					wrong = wrong or ("the validator: " .. tostring(V.matchState(s)[1]))
				end
				least = math.min(least or s.Restart.In, s.Restart.In)
			end
		end
		T.check(seen >= 4 and wrong == nil and least ~= nil and least <= 1, "messages O18: In = ceil(StartAt - 0.5 - now) in every broadcast until the start, down to the last second", wrong or (seen .. " broadcasts, least In " .. tostring(least)))
		local okNew = K.waitFor(function()
			return H.matchOf(P) ~= nil and H.matchOf(P) ~= m2
		end, 2)
		T.check(okNew and H.matchOf(Q) == H.matchOf(P), "messages (control): the restart then starts the new match with both")
	end

	S.hc_i2_messages = H.scenario("hc_i2_messages", function(add)
		X.dungeonMessages(add)
		H.settle()
		X.obbyMessages(add)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_solo_only (the RestartParty switches, both settings)
	------------------------------------------------------------------------------------------------
	function X.soloOnlyDungeon(L, M)
		local dgs = H.DGS()
		-- switched on (the control): the party path works
		H.swap(dgs, "RestartParty", true)
		local run, mark, a = H.pending({ L, M }, "Next")
		if not run then
			return
		end
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(r ~= nil and r.Floor == 4 and H.St().runOf[M] == r, "solo only X35 (control): RestartParty on: a party's leader restarts with the member who acked")
		H.settle()
		-- switched off: a party run opens nothing
		dgs.RestartParty = false
		local runB, markB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		T.check(#H.restart(L, nil, markB) == 0 and #H.restart(M, nil, markB) == 0, "solo only X35: RestartParty off: a party run's end sends nobody a Restart message")
		local snap = H.snapshot({ L, M })
		local okB, whyB = H.ask(L, "Next", runB.Id)
		T.check(okB == false and whyB == OVER, "solo only X35: ... and the leader's \"Next\" is refused \"The run is over\"", tostring(whyB))
		H.untouched("solo only X35", { L, M }, snap)
		-- a run that began with two and ended with one is a party run all the same
		advance(1.6)
		local runC = H.floorRun({ L, M }, 3)
		if not runC then
			T.fail("(setup) solo only: no run")
			return
		end
		H.DGS().Quit(M)
		advance(0.2)
		H.toTreasure(runC)
		local markC = H.mark()
		H.DGS().Quit(L)
		advance(0.2)
		local okC, whyC = H.ask(L, "Again", runC.Id)
		T.check(#H.restart(L, nil, markC) == 0 and okC == false and whyC == OVER, "solo only X35: RestartParty off: a run that began with two members opens no record for the one who finished it", tostring(whyC))
		H.settle()
		-- a solo run restarts as always
		advance(1.6)
		local runD, markD = H.cleared({ L }, 3, "exit")
		if not runD then
			return
		end
		advance(0.1)
		local open = H.lastRestart(L, "Open", markD) or {}
		local okD, whyD = H.ask(L, "Again", runD.Id)
		T.check(open.Role == "Solo" and okD == true and H.St().runOf[L] ~= nil, "solo only X35: RestartParty off: a solo run restarts as always", tostring(whyD))
		H.settle()
		dgs.RestartParty = true
	end

	function X.soloOnlyObby(L, M)
		local ms = H.MSv()
		-- switched on (the control): the party path works
		H.swap(ms, "RestartParty", true)
		local m, mark, e = H.won({ L, M }, "Easy", L)
		if not m then
			return
		end
		local res = H.result(M, mark) or {}
		H.at(e + 1)
		H.pick(L, "Easy", "Restart")
		advance(0.2)
		H.pick(M, "Easy", "Stay")
		local okNew = K.waitFor(function()
			return H.matchOf(L) ~= nil and H.matchOf(L) ~= m
		end, NOTE + GRACE + 1.5)
		T.check(res.Lead == L.UserId and okNew and H.matchOf(M) == H.matchOf(L), "solo only O19 (control): RestartParty on: Lead is sent and the leader restarts with the member who acked", "Lead " .. tostring(res.Lead))
		K.endAllMatches({ L, M })
		-- switched off: a two-player match names no leader and cannot be restarted
		ms.RestartParty = false
		local m2, mark2, e2 = H.won({ L, M }, "Easy", L)
		if not m2 then
			return
		end
		local resL, resM = H.result(L, mark2) or {}, H.result(M, mark2) or {}
		advance(0.6)
		local states = H.mstates(L, mark2)
		local last = states[#states] and states[#states].state or {}
		T.check(resL.Lead == nil and resM.Lead == nil and type(last) == "table" and last.Phase == "Ended" and last.Lead == nil, "solo only O19: RestartParty off: a two-player match sends no Lead")
		H.at(e2 + 1)
		local level = H.level(L)
		local snap = H.snapshot({ L, M })
		H.pick(L, "Easy", "Restart")
		advance(1.0)
		T.check(H.matchOf(L) == m2 and H.matchOf(M) == m2 and m2.Restart == nil and H.level(L) == level, "solo only O19: ... and its leader's \"Restart\" does nothing")
		H.untouched("solo only O19", { L, M }, snap)
		K.endAllMatches({ L, M })
		-- a match that began with two players is a party match all the same
		local m3 = H.obby({ L, M }, "Easy", L)
		if not m3 then
			T.fail("(setup) solo only: no match")
			return
		end
		K.toPlaying(m3)
		ms.LeaveMatch(M)
		advance(0.2)
		local mark3 = H.mark()
		H.win(m3, { L })
		local res3 = H.result(L, mark3) or {}
		H.pick(L, "Easy", "Restart")
		advance(1.0)
		T.check(m3.State == "Ended" and m3.Won == true and res3.Lead == nil and H.matchOf(L) == m3, "solo only O19: RestartParty off: a match that began with two players names no leader for the one who finished it")
		K.endAllMatches({ L, M })
		-- a one-player match restarts
		local m4, mark4, e4 = H.won({ L }, "Easy", L)
		if not m4 then
			return
		end
		local res4 = H.result(L, mark4) or {}
		H.at(e4 + 1)
		H.pick(L, "Easy", "Restart")
		local okSolo = K.waitFor(function()
			return H.matchOf(L) ~= nil and H.matchOf(L) ~= m4
		end, 1)
		T.check(res4.Lead == L.UserId and okSolo, "solo only O19: RestartParty off: a one-player match restarts", "Lead " .. tostring(res4.Lead))
		K.endAllMatches({ L, M })
		ms.RestartParty = true
	end

	S.hc_i2_solo_only = H.scenario("hc_i2_solo_only", function(add)
		local L = add(H.player("SoloOnlyLead", 2))
		local M = add(H.player("SoloOnlyMate", 0))
		T.check(H.DGS().RestartParty == true and H.MSv().RestartParty == true, "solo only: both RestartParty switches exist and ship switched on", tostring(H.DGS().RestartParty) .. " / " .. tostring(H.MSv().RestartParty))
		X.soloOnlyDungeon(L, M)
		H.settle()
		X.soloOnlyObby(L, M)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_pad_kept (X25; green on the base: its red proof is the mutation run, the range test taken out of canEnter)
	------------------------------------------------------------------------------------------------
	S.hc_i2_pad_kept = H.scenario("hc_i2_pad_kept", function(add)
		local dgs = H.DGS()
		local WALK = "Walk to the Dungeon gate first"
		local P = add(H.player("PadKeptLead", 0))
		local Q = add(H.player("PadKeptMate", 0))
		local pad = H.pad()
		-- `d` studs from the pad, measured the way canEnter measures it (root to the pad's centre)
		local function stand(p, d)
			Mock.Teleport(p, CFrame.new(pad.Position + Vector3.new(math.sqrt(d * d - 3.5 * 3.5), 3.5, 0)))
			advance(0.05)
			local root = K.root(p)
			return root ~= nil and math.abs((root.Position - pad.Position).Magnitude - d) < 0.3
		end

		-- Solo
		local at29 = stand(P, 29)
		local okS, whyS = H.ask(P, "Solo", 1)
		T.check(at29 and okS == true and H.St().runOf[P] ~= nil, "pad kept X25: Solo from 29 studs is accepted", tostring(whyS))
		H.settle()
		advance(1.6)
		local at31 = stand(P, 31)
		local okS2, whyS2 = H.ask(P, "Solo", 1)
		T.check(at31 and okS2 == false and whyS2 == WALK and H.St().runOf[P] == nil, "pad kept X25: Solo from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyS2))
		H.settle()
		-- Start (the party leader)
		advance(1.6)
		stand(P, 29)
		local okC = dgs.CreateParty(P, 1)
		local okT, whyT = H.ask(P, "Start")
		T.check(okC == true and okT == true, "pad kept X25: Start from 29 studs is accepted (the countdown runs)", tostring(whyT))
		dgs.LeaveParty(P)
		advance(1.6)
		stand(P, 31)
		local okC2 = dgs.CreateParty(P, 1)
		local okT2, whyT2 = H.ask(P, "Start")
		T.check(okC2 == true and okT2 == false and whyT2 == WALK, "pad kept X25: Start from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyT2))
		dgs.LeaveParty(P)
		-- the countdown's end: a READY member's own distance
		advance(0.5)
		stand(P, 10)
		stand(Q, 29)
		local okP, party = dgs.CreateParty(P, 1)
		dgs.JoinParty(Q, P.UserId)
		dgs.SetReady(Q, true)
		local okB, idB = dgs.Dg.begin(party)
		local runB = okB and H.St().runs[idB] or nil
		T.check(okP == true and runB ~= nil and runB.Members[Q.UserId] ~= nil, "pad kept X25: a READY member 29 studs away goes in at the countdown's end", tostring(idB))
		H.settle()
		advance(0.5)
		stand(P, 10)
		stand(Q, 31)
		local markQ = H.mark()
		local okP2, party2 = dgs.CreateParty(P, 1)
		dgs.JoinParty(Q, P.UserId)
		dgs.SetReady(Q, true)
		local okB2, idB2 = dgs.Dg.begin(party2)
		local runB2 = okB2 and H.St().runs[idB2] or nil
		T.check(okP2 == true and runB2 ~= nil and runB2.Members[Q.UserId] == nil and H.toasted(Q, WALK, markQ) == 1 and H.St().runOf[Q] == nil,
			"pad kept X25: a READY member 31 studs away is dropped at the countdown's end with \"Walk to the Dungeon gate first\"", tostring(idB2))
		H.settle()
		-- a late join
		advance(1.6)
		local host = H.floorRun({ P }, 1)
		if not host then
			T.fail("(setup) pad kept: no host run")
			return
		end
		stand(Q, 29)
		local okJ, whyJ = H.ask(Q, "Join", P.UserId)
		T.check(okJ == true and H.St().runOf[Q] == host, "pad kept X25: a late join from 29 studs is accepted", tostring(whyJ))
		H.settle()
		advance(1.6)
		local host2 = H.floorRun({ P }, 1)
		if not host2 then
			T.fail("(setup) pad kept: no second host run")
			return
		end
		stand(Q, 31)
		local okJ2, whyJ2 = H.ask(Q, "Join", P.UserId)
		T.check(okJ2 == false and whyJ2 == WALK and H.St().runOf[Q] == nil, "pad kept X25: a late join from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyJ2))
		H.settle()
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_seed_fresh (D11: a restarted run shares no chest roll with the run it restarts)
	------------------------------------------------------------------------------------------------
	-- the chest inputs two runs share: a chest is rolled from (floor, seed + slot * 7919), slot 1..CHEST_SLOTS
	function X.sharedChests(floorA, seedA, floorB, seedB)
		local n = 0
		if floorA == floorB then
			for s = 1, 4 do
				for t = 1, 4 do
					if seedA + s * 7919 == seedB + t * 7919 then
						n = n + 1
					end
				end
			end
		end
		return n
	end
	function X.counter(run)
		return tonumber(tostring(run.Id):match("^D(%d+)$"))
	end
	-- the restarted run against the run it came from
	function X.seedPair(label, old, new, leader)
		local nOld, nNew = X.counter(old), X.counter(new)
		T.eq(X.sharedChests(old.Floor, old.Seed, new.Floor, new.Seed), 0, "seed fresh: " .. label .. ": no chest input is shared with the run it restarts")
		T.check(nOld ~= nil and nNew ~= nil and nNew - nOld >= 4, "seed fresh: " .. label .. ": the run counter moved by at least CHEST_SLOTS", tostring(nOld) .. " -> " .. tostring(nNew))
		T.eq(new.Seed, (leader.UserId * 31 + (nNew or 0) * 7919 + new.Floor * 131) % 2147483647, "seed fresh: " .. label .. ": the seed still follows the base rule (runSeed at the new counter)")
	end

	S.hc_i2_seed_fresh = H.scenario("hc_i2_seed_fresh", function(add)
		-- the comparison can fail: two runs one counter step apart share three of four chests (what the pad does today)
		T.eq(X.sharedChests(3, 1000, 3, 1000 + 7919), 3, "seed fresh: (the comparison can fail) a made-up pair one step apart shares three chest inputs")
		T.eq(X.sharedChests(3, 1000, 3, 1000 + 4 * 7919), 0, "seed fresh: (the comparison can pass) a made-up pair four steps apart shares none")
		local L = add(H.player("SeedLead", 2))
		local runs = {}
		runs[1] = H.cleared({ L }, 3, "exit")
		if not runs[1] then
			return
		end
		-- "Again", "Again" (a chain of two), then "Next"
		for i, action in ipairs({ "Again", "Again", "Next" }) do
			advance(1.6)
			local ok, why = H.ask(L, action, runs[i].Id)
			local new = H.St().runOf[L]
			if not T.check(ok == true and new ~= nil and new ~= runs[i], "seed fresh: \"" .. action .. "\" starts a restarted run to read", tostring(why)) then
				return
			end
			runs[i + 1] = { Id = new.Id, Floor = new.Floor, Seed = new.Seed }
			X.seedPair("\"" .. action .. "\" #" .. i, runs[i], runs[i + 1], L)
			H.prep(new)
			H.toTreasure(new)
			H.DGS().Quit(L)
			advance(0.1)
		end
		T.eq(X.sharedChests(runs[1].Floor, runs[1].Seed, runs[3].Floor, runs[3].Seed), 0, "seed fresh: a chain of two \"Again\": the third run shares no chest input with the first")
		T.check(runs[4].Floor == 4 and runs[3].Floor == 3, "seed fresh: (setup) the last restart was a \"Next\" to floor 4")
	end)

	------------------------------------------------------------------------------------------------
	-- the obby: shared pieces
	------------------------------------------------------------------------------------------------
	-- waits (at most `seconds`) for `p` to be in a match that is not `old`
	function H.newMatch(p, old, seconds)
		local ok = K.waitFor(function()
			return H.matchOf(p) ~= nil and H.matchOf(p) ~= old
		end, seconds or (NOTE + GRACE + 1.5))
		return ok and H.matchOf(p) or nil
	end
	-- the last MatchState table `p` got after `mark` ({} when none)
	function H.lastState(p, mark)
		local list = H.mstates(p, mark)
		for i = #list, 1, -1 do
			if type(list[i].state) == "table" then
				return list[i].state
			end
		end
		return {}
	end
	function H.pending2(m)
		return type(m.Restart) == "table"
	end
	-- a won match with a restart pending: the leader's tap 1 s into the end screen. Returns the match, the mark before
	-- the tap, the tap's time
	function H.tapped(players, level, leader, again)
		local m, _, e = H.won(players, level, leader)
		if not m then
			return nil
		end
		H.at(e + 1)
		local mark = H.mark()
		local a = H.now()
		H.pick(leader, again or level, "Restart")
		return m, mark, a
	end
	function H.endScreen()
		return K.config().Match.EndScreenSeconds
	end

	------------------------------------------------------------------------------------------------
	-- hc_i2_obby_again
	------------------------------------------------------------------------------------------------
	S.hc_i2_obby_again = H.scenario("hc_i2_obby_again", function(add)
		local P = add(H.player("AgainClimb", 0))
		-- 1. solo: play again
		local m, mark, e = H.won({ P }, "Easy", P)
		if not m then
			return
		end
		local res = H.result(P, mark) or {}
		T.check(res.Lead == P.UserId and res.Next == "Medium", "obby again: the solo winner's result names them the leader and offers the level the win unlocked", "Lead " .. tostring(res.Lead) .. ", Next " .. tostring(res.Next))
		local level = H.level(P)
		H.at(e + 1)
		local markA = H.mark()
		local spies = #H.spy.list
		H.pick(P, "Easy", "Restart")
		local m2 = H.newMatch(P, m, 1)
		T.check(m2 ~= nil and m2.DifficultyId == "Easy" and m.CleanedUp == true, "obby again: ObbyPick(level, \"Restart\") from the leader of a won solo match starts the same level again, the old match cleaned up first")
		T.check(H.level(P) == level and H.bad(P, markA) == 0, "obby again: ... the ObbyLevel attribute is unchanged, no refusal toast", tostring(level) .. " -> " .. tostring(H.level(P)))
		T.check(m2 ~= nil and m2.LeaderUserId == P.UserId and P:GetAttribute("InMatch") == true, "obby again: ... the new match is led by the same player")
		T.eq(H.spyCalls(P.UserId, spies), 0, "obby again: the restart itself pays nothing")
		if not m2 then
			return
		end
		-- 2. O12: the finish guard holds in the restarted match
		K.toPlaying(m2)
		advance(0.3)
		local fin = m2.Course.Finish
		Mock.Teleport(P, fin.Position + Vector3.new(0, fin.Size.Y / 2 + 3.5, 0))
		advance(1.0)
		T.check(m2.State == "Playing" and m2.Finished[P] ~= true, "obby again O12: a teleport onto the finish of the restarted match is refused")
		local mark2 = H.mark()
		local won2 = H.win(m2, { P })
		local res2 = H.result(P, mark2) or {}
		T.check(won2 and res2.Won == true and res2.Lead == P.UserId and res2.Next == nil, "obby again O12: an honest run of the restarted match wins; its result offers no new level (the next one was unlocked before)",
			"Won " .. tostring(res2.Won) .. ", Lead " .. tostring(res2.Lead) .. ", Next " .. tostring(res2.Next))
		if not won2 then
			return
		end
		-- 3. try the next level
		H.at(m2.EndedAt + 1)
		H.pick(P, "Medium", "Restart")
		local m3 = H.newMatch(P, m2, 1)
		T.check(m3 ~= nil and m3.DifficultyId == "Medium" and m3.LeaderUserId == P.UserId, "obby again: \"Restart\" for the next level (unlocked on the server's copy) starts that level")
		T.check(H.level(P) == level, "obby again: ... and still does not move the ObbyLevel attribute", tostring(level) .. " -> " .. tostring(H.level(P)))
		K.endAllMatches({ P })
		-- 4. a party of two: the leader's tap, the member's ack, both in the new match
		local Q = add(H.player("AgainClimbMate", 0))
		local m4 = H.tapped({ P, Q }, "Easy", P)
		if not m4 then
			return
		end
		advance(0.2)
		local ackAt = H.now()
		H.pick(Q, "Easy", "Stay")
		H.at(ackAt + NOTE + GRACE - 0.1)
		T.check(H.matchOf(P) == m4 and H.matchOf(Q) == m4 and m4.CleanedUp ~= true, "obby again: a party restart: 3.4 s after the member's ack the old match still stands")
		local m5 = H.newMatch(P, m4, 1)
		T.check(m5 ~= nil and H.matchOf(Q) == m5 and m5.DifficultyId == "Easy" and m5.LeaderUserId == P.UserId and #m5.Players == 2, "obby again: ... then the leader and the member who acked are in the new match, led by the same leader")
		local okAll, whyAll = H.oneActivity({ P, Q })
		T.check(okAll, "obby again: one activity a player", whyAll)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_obby_exploits (every refusal beside its positive control)
	------------------------------------------------------------------------------------------------
	function X.obbyControl(L, M)
		local m = H.tapped({ L, M }, "Easy", L)
		if not m then
			return false
		end
		advance(0.2)
		H.pick(M, "Easy", "Stay")
		local m2 = H.newMatch(L, m)
		local ok = T.check(m2 ~= nil and H.matchOf(M) == m2, "obby exploits (control): the leader's \"Restart\" with nothing wrong starts the new match, with the member who acked")
		K.endAllMatches({ L, M })
		return ok
	end

	function X.notTheLeader(L, M, Z)
		local m, _, e = H.won({ L, M }, "Easy", L)
		if not m then
			return
		end
		H.at(e + 1)
		local snap = H.snapshot({ L, M, Z })
		local lvM, lvZ = H.level(M), H.level(Z)
		H.pick(M, "Medium", "Restart")
		advance(0.3)
		H.pick(Z, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == m and H.matchOf(M) == m and not H.pending2(m) and H.matchOf(Z) == nil, "obby exploits O1: \"Restart\" from a member and from a stranger: nothing is pending, nothing starts")
		T.check(H.level(M) == lvM and H.level(Z) == lvZ, "obby exploits O1: ... and their ObbyLevel attributes are unchanged (on the base the call is a pick)",
			tostring(lvM) .. " -> " .. tostring(H.level(M)) .. ", " .. tostring(lvZ) .. " -> " .. tostring(H.level(Z)))
		H.untouched("obby exploits O1 (a member, a stranger)", { L, M, Z }, snap)
		-- their junk used nothing up: the leader's own tap still lands
		H.pick(L, "Easy", "Restart")
		advance(0.1)
		T.check(H.pending2(m) and m.Restart.Level == "Easy", "obby exploits O1 (control): in the same match the leader's own \"Restart\" is accepted")
		K.endAllMatches({ L, M })
	end

	function X.notWon(L, M)
		-- a playing match, then its timeout, then after the cleanup
		local m = H.obby({ L, M }, "Easy", L)
		if not m then
			T.fail("(setup) obby exploits: no match")
			return
		end
		K.toPlaying(m)
		advance(0.3)
		local lv = H.level(L)
		local snap = H.snapshot({ L, M })
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(m.State == "Playing" and not H.pending2(m) and H.matchOf(L) == m and H.level(L) == lv, "obby exploits O1: \"Restart\" in a playing match: nothing, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		H.untouched("obby exploits O1 (a playing match)", { L, M }, snap)
		local markT = H.mark()
		m.StartedAt = m.StartedAt - m.Difficulty.TimeLimit - 1
		advance(0.6)
		local res = H.result(L, markT) or {}
		T.check(m.State == "Ended" and m.Won ~= true and m.Reason == "timeout", "(setup) O1: the match timed out", tostring(m.Reason))
		T.check(res.Won == false and res.Lead == nil and H.lastState(L, markT).Lead == nil, "obby exploits O1: a lost match names no leader (no Lead in its result or its state)")
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == m and not H.pending2(m) and H.level(L) == lv, "obby exploits O1: \"Restart\" after a timeout: nothing, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		advance(H.endScreen() + 0.5)
		T.check(H.matchOf(L) == nil and H.inLobby(L), "(setup) O1: the lost match was cleaned up at its deadline")
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == nil and H.level(L) == lv, "obby exploits O1: \"Restart\" after the cleanup: no match, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		-- a defeat
		local m2 = H.obby({ L, M }, "Easy", L)
		if not m2 then
			T.fail("(setup) obby exploits: no second match")
			return
		end
		K.toPlaying(m2)
		K.waitNotInvulnerable(L)
		K.waitNotInvulnerable(M)
		K.DS().Damage(L, 999, "Other", { IgnoreIFrames = true })
		K.DS().Damage(M, 999, "Other", { IgnoreIFrames = true })
		advance(0.6)
		T.check(m2.State == "Ended" and m2.Won ~= true, "(setup) O1: the match was lost", tostring(m2.Reason))
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == m2 and not H.pending2(m2) and H.level(L) == lv, "obby exploits O1: \"Restart\" after a defeat: nothing, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		K.endAllMatches({ L, M })
	end

	function X.unknownModes(L)
		advance(0.5)
		local lv = H.level(L)
		for _, mode in ipairs({ "restart", "Again", "", 1, true }) do
			H.pick(L, "Medium", mode)
			advance(0.3)
		end
		H.pick(L, "Medium", {})
		advance(0.3)
		T.check(H.level(L) == lv and H.matchOf(L) == nil, "obby exploits O2: a mode that is neither nil, \"Restart\" nor \"Stay\" is dropped: not a pick", tostring(lv) .. " -> " .. tostring(H.level(L)))
		-- the control: today's pick, with one argument, is unchanged
		local other = (H.level(L) == "Medium") and "Easy" or "Medium"
		H.pick(L, other)
		advance(0.3)
		T.check(H.level(L) == other, "obby exploits O2 (control): ObbyPick(level) with no mode is today's pick", tostring(H.level(L)))
	end

	function X.wrongLevel(L, M)
		-- every level asked for is unlocked for the leader: only the restart's own rule can refuse
		H.beat(L, "Medium")
		H.beat(L, "Hard")
		local m, _, e = H.won({ L, M }, "Medium", L)
		if not m then
			return
		end
		H.at(e + 1)
		local lv = H.level(L)
		local snap = H.snapshot({ L, M })
		H.pick(L, "Extreme", "Restart") -- two levels up
		advance(0.3)
		H.pick(L, "Easy", "Restart") -- a lower level
		advance(0.3)
		T.check(H.matchOf(L) == m and not H.pending2(m) and H.level(L) == lv, "obby exploits O3: \"Restart\" for a level two steps up, or for a lower one: refused, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		H.untouched("obby exploits O3", { L, M }, snap)
		H.pick(L, "Hard", "Restart")
		advance(0.1)
		T.check(H.pending2(m) and m.Restart.Level == "Hard", "obby exploits O3 (control): the next level, unlocked for the leader, is accepted after those two refusals")
		K.endAllMatches({ L, M })
	end

	function X.downedLeader(add)
		local L = add(H.player("ExploitDown", 0))
		local M = add(H.player("ExploitDownMate", 0))
		local m = H.obby({ L, M }, "Easy", L)
		if not m then
			T.fail("(setup) O4: no match")
			return
		end
		K.toPlaying(m)
		advance(0.3)
		for i = 1, K.config().GetDifficulty("Easy").Stages do
			local cp = m.Course.Checkpoints[i]
			if cp then
				Mock.Teleport(L, cp.Part.Position + Vector3.new(0, 3.5, 0))
				Mock.Teleport(M, cp.Part.Position + Vector3.new(0, 3.5, 0))
				advance(0.6)
			end
		end
		m.StartedAt = m.StartedAt - 120
		K.DS().Damage(L, 999, "Other", { IgnoreIFrames = true })
		advance(0.5)
		local mark = H.mark()
		local fin = m.Course.Finish
		Mock.Teleport(M, fin.Position + Vector3.new(0, fin.Size.Y / 2 + 3.5, 0))
		advance(1.0)
		if not T.check(m.State == "Ended" and m.Won == true and m.Finished[L] ~= true, "(setup) O4: the team won with the leader downed, never at the finish", tostring(m.State) .. " / " .. tostring(m.Reason)) then
			K.endAllMatches({ L, M })
			return
		end
		local res = H.result(L, mark) or {}
		advance(1.0)
		local markA = H.mark()
		local lv = H.level(L)
		local snap = H.snapshot({ L, M })
		H.pick(L, "Medium", "Restart")
		advance(0.3)
		T.check(res.Lead == L.UserId and res.Next == nil, "obby exploits O4: a leader who won without finishing still leads, and is offered no next level (their own best times did not move)",
			"Lead " .. tostring(res.Lead) .. ", Next " .. tostring(res.Next))
		T.check(H.toasted(L, "Beat Easy to unlock Medium", markA) == 1 and not H.pending2(m) and H.matchOf(L) == m and H.level(L) == lv, "obby exploits O4: ... asking for it is refused with \"Beat Easy to unlock Medium\"",
			table.concat(H.toasts(L, markA), " | "))
		H.untouched("obby exploits O4", { L, M }, snap)
		H.pick(L, "Easy", "Restart")
		advance(0.1)
		T.check(H.pending2(m) and m.Restart.Level == "Easy", "obby exploits O4 (control): the same leader's \"Restart\" for the level they are on is accepted")
		K.endAllMatches({ L, M })
	end

	function X.twice(L, M)
		local m = H.tapped({ L, M }, "Easy", L)
		if not m then
			return
		end
		advance(0.3)
		local startAt = H.pending2(m) and m.Restart.StartAt or nil
		H.pick(L, "Medium", "Restart")
		advance(0.3)
		T.check(startAt ~= nil and H.pending2(m) and m.Restart.Level == "Easy" and m.Restart.StartAt == startAt, "obby exploits O5: a second \"Restart\" changes nothing: the first one's level and start moment stand")
		H.pick(M, "Easy", "Stay")
		local m2 = H.newMatch(L, m)
		advance(0.5)
		T.check(m2 ~= nil and m2.DifficultyId == "Easy" and H.matchOf(M) == m2 and #K.courseFolders() == 1, "obby exploits O5: ... one match, of the first request's level", #K.courseFolders() .. " course folders")
		K.endAllMatches({ L, M })
		-- a cancel (the leader leaves), then the member tries
		local m3 = H.tapped({ L, M }, "Easy", L)
		if not m3 then
			return
		end
		advance(0.5)
		local was = H.pending2(m3)
		local markC = H.mark()
		Mock.FromClient(H.remote("LeaveMatch"), L)
		advance(0.3)
		local lvM = H.level(M)
		H.pick(M, "Easy", "Restart")
		advance(0.5)
		local st = H.lastState(M, markC)
		T.check(was and not H.pending2(m3) and H.matchOf(M) == m3 and H.level(M) == lvM, "obby exploits O5: after the leader cancels by leaving nobody can restart: the member's \"Restart\" does nothing")
		T.check(st.Phase == "Ended" and st.Restart == nil and st.Lead == nil, "obby exploits O5: ... the member's card is today's card again (no Restart, no Lead)")
		H.at(m3.EndedAt + H.endScreen() + 0.4)
		T.check(H.matchOf(M) == nil and H.inLobby(M) and H.matchOf(L) == nil and #K.courseFolders() == 0, "obby exploits O5: ... the member goes home at the match's own deadline; no new match")
	end

	function X.padParty(L, M, Z)
		local m = H.tapped({ L, M }, "Easy", L, "Medium")
		if not m then
			return
		end
		-- a pad party forms while the restart is pending
		K.enterPortal(Z)
		advance(0.2)
		H.pick(M, "Medium", "Stay")
		advance(0.8)
		local before = H.PS().GetParty("Obby")
		T.check(type(before) == "table" and #before.Players == 1 and before.Players[1] == Z and before.Leader == Z, "(setup) O13: a pad party is forming while the restart is pending")
		local m2 = H.newMatch(L, m)
		local after = H.PS().GetParty("Obby")
		T.check(m2 ~= nil and m2.DifficultyId == "Medium" and H.matchOf(M) == m2 and after.Level == before.Level and #after.Players == 1 and after.Players[1] == Z and after.Leader == Z and H.matchOf(Z) == nil,
			"obby exploits O13: a restart (to another level) changes no pad party's level or members", tostring(before.Level) .. " -> " .. tostring(after.Level) .. ", " .. #after.Players .. " on the pad")
		Mock.FromClient(H.remote("LeaveParty"), Z)
		advance(0.3)
		K.leavePortalArea(Z)
		K.endAllMatches({ L, M, Z })
	end

	function X.obbyFlood(L, M)
		local m, _, e = H.won({ L, M }, "Easy", L)
		if not m then
			return
		end
		H.at(e + 1)
		local errors0 = #Mock.Errors
		local markA = H.mark()
		local a = H.now()
		local lvL, lvM = H.level(L), H.level(M)
		for _ = 1, 20 do
			H.pick(L, "Easy", "Restart")
			H.pick(M, "Easy", "Stay")
			advance(FRAME)
		end
		local startAt = H.pending2(m) and m.Restart.StartAt or nil
		local m2 = H.newMatch(L, m)
		advance(0.5)
		T.check(m2 ~= nil and H.matchOf(M) == m2 and #K.courseFolders() == 1, "obby exploits O14: 20 \"Restart\" and 20 \"Stay\" a second: one match, with both", #K.courseFolders() .. " course folders")
		T.check(startAt ~= nil and math.abs(startAt - (a + NOTE + GRACE)) < 1e-6, "obby exploits O14: ... the same result as one call each (the start moment is the first ack + 3.5 s)", tostring(startAt and (startAt - a)))
		T.check(#Mock.Errors == errors0 and H.bad(L, markA) == 0 and H.bad(M, markA) == 0 and H.level(L) == lvL and H.level(M) == lvM, "obby exploits O14: ... no error, no refusal toast, the ObbyLevel attributes unchanged")
		K.endAllMatches({ L, M })
	end

	function X.obbyRejoin(add)
		local A = add(H.player("ExploitBack", 0))
		local B = add(H.player("ExploitBackMate", 0))
		local C = add(H.player("ExploitStayed", 0))
		-- a member leaves the game in the end screen, joins again and sends "Stay"
		local m, _, e = H.won({ A, B, C }, "Easy", A)
		if not m then
			return
		end
		H.at(e + 0.5)
		local nameB, uidB = B.Name, B.UserId
		Mock.RemovePlayer(B)
		advance(0.5)
		local B2 = add(H.playerId(nameB, uidB, 0))
		local lvB = H.level(B2)
		H.pick(A, "Easy", "Restart")
		advance(0.2)
		H.pick(B2, "Easy", "Stay")
		H.pick(C, "Easy", "Stay")
		local m2 = H.newMatch(A, m)
		T.check(m2 ~= nil and H.matchOf(C) == m2, "obby exploits O17 (control): the member who stayed in the game and acked is in the new match")
		T.check(m2 ~= nil and H.matchOf(B2) == nil and H.inLobby(B2) and H.level(B2) == lvB, "obby exploits O17: a member who left the game and joined again is not in the match: the \"Stay\" does nothing, the attribute unchanged",
			tostring(lvB) .. " -> " .. tostring(H.level(B2)))
		K.endAllMatches({ A, B2, C })
		-- the leader does the same and sends "Restart"
		local m3, _, e3 = H.won({ A, C }, "Easy", A)
		if not m3 then
			return
		end
		H.at(e3 + 0.5)
		local nameA, uidA = A.Name, A.UserId
		local markR = H.mark()
		Mock.RemovePlayer(A)
		advance(0.5)
		local A2 = add(H.playerId(nameA, uidA, 0))
		local lvA = H.level(A2)
		local lvC = H.level(C)
		H.pick(A2, "Medium", "Restart")
		advance(0.3)
		H.pick(C, "Medium", "Stay")
		advance(0.5)
		T.check(not H.pending2(m3) and H.matchOf(A2) == nil and H.matchOf(C) == m3 and H.level(A2) == lvA and H.level(C) == lvC,
			"obby exploits O17: a leader who left the game in the end screen and joined again: \"Restart\" does nothing, the attributes unchanged", tostring(lvA) .. " -> " .. tostring(H.level(A2)))
		T.eq(H.lastState(C, markR).Lead, nil, "obby exploits O17: ... and the member's card names no leader any more")
		K.endAllMatches({ A2, C })
	end

	S.hc_i2_obby_exploits = H.scenario("hc_i2_obby_exploits", function(add)
		local L = add(H.player("ExploitClimb", 0))
		local M = add(H.player("ExploitClimbMate", 0))
		local Z = add(H.player("ExploitStranger", 0))
		H.beat(Z, "Easy")
		-- (every case below runs on the base too, the control red or not: each refusal line shows its own colour there)
		X.obbyControl(L, M)
		X.notTheLeader(L, M, Z)
		X.notWon(L, M)
		X.unknownModes(L)
		X.wrongLevel(L, M)
		X.downedLeader(add)
		X.twice(L, M)
		X.padParty(L, M, Z)
		X.obbyFlood(L, M)
		X.obbyRejoin(add)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_obby_unlucky
	------------------------------------------------------------------------------------------------
	S.hc_i2_obby_unlucky = H.scenario("hc_i2_obby_unlucky", function(add)
		local L = add(H.player("UnluckyClimb", 0))
		local M1 = add(H.player("UnluckyClimbA", 0))
		local M2 = add(H.player("UnluckyClimbB", 0))
		local BUSY = "All sky arenas are busy, try again soon"
		-- O8's control and O7: the leader restarts; one member acks, one never does
		local m, mark, a = H.tapped({ L, M1, M2 }, "Easy", L)
		if not m then
			return
		end
		advance(0.2)
		local ackAt = H.now()
		H.pick(M1, "Easy", "Stay")
		H.at(ackAt + NOTE + GRACE - 0.1)
		local still = H.matchOf(M2) == m
		local m2 = H.newMatch(L, m, 1)
		local startedAt = H.now()
		T.check(m2 ~= nil and H.matchOf(M1) == m2 and #m2.Players == 2, "obby unlucky O8 (control): with the leader present the leader restarts, the member who acked comes along")
		T.check(still and m2 ~= nil and H.matchOf(M2) == nil and H.inLobby(M2) and H.bad(M2, mark) == 0, "obby unlucky O7: the member who never acked is in the lobby at the start moment, free, with no toast")
		T.check(m2 ~= nil and startedAt < m.EndedAt + H.endScreen() - 1, "obby unlucky O7: ... which is earlier than the match's own deadline (the stated behaviour)", fmt("%.2f s after the tap", startedAt - a))
		local own = H.obby({ M2 }, "Easy", M2)
		T.check(m2 ~= nil and own ~= nil and H.matchOf(M2) == own, "obby unlucky O7: ... and can start a match of their own at once")
		K.endAllMatches({ L, M1, M2 })
		-- O7: one member taps Leave in the 3 s (after their ack), one disconnects, one stays
		local G = add(H.player("UnluckyClimbGone", 0))
		local m3 = H.tapped({ L, M1, M2, G }, "Easy", L)
		if not m3 then
			return
		end
		advance(0.2)
		H.pick(M1, "Easy", "Stay")
		H.pick(M2, "Easy", "Stay")
		H.pick(G, "Easy", "Stay")
		advance(0.5)
		Mock.FromClient(H.remote("LeaveMatch"), M1)
		Mock.RemovePlayer(G)
		advance(0.1)
		local home = H.inLobby(M1) and H.matchOf(M1) == nil
		local m4 = H.newMatch(L, m3)
		T.check(home, "obby unlucky O7: a member who taps Leave during the 3 s is in the lobby at once")
		T.check(m4 ~= nil and H.matchOf(M2) == m4 and H.matchOf(M1) == nil and #m4.Players == 2, "obby unlucky O7: the new match has the leader and the member who stayed; not the one who left, not the one who disconnected",
			m4 and (#m4.Players .. " players") or "no match")
		K.endAllMatches({ L, M1, M2 })
		-- O6: the leader leaves during the 3 s
		local m5, mark5 = H.tapped({ L, M1 }, "Easy", L)
		if not m5 then
			return
		end
		local deadline = m5.EndedAt + H.endScreen()
		advance(0.2)
		H.pick(M1, "Easy", "Stay")
		advance(1.0)
		local was = H.pending2(m5)
		local markL = H.mark()
		Mock.FromClient(H.remote("LeaveMatch"), L)
		advance(0.1)
		local st = H.lastState(M1, markL)
		T.check(was and not H.pending2(m5) and H.matchOf(M1) == m5 and math.abs((m5.EndDeadline or 0) - deadline) < 1e-6, "obby unlucky O6: the leader leaves during the 3 s: the restart is cancelled, the match's deadline is the original one again",
			fmt("deadline %.2f, original %.2f", m5.EndDeadline or 0, deadline))
		T.check(st.Phase == "Ended" and st.Restart == nil and st.Lead == nil, "obby unlucky O6: ... the member's card is today's card again, told in the leave's own step (no Restart, no Lead)")
		H.at(deadline - 0.3)
		local stays = H.matchOf(M1) == m5
		H.at(deadline + 0.4)
		T.check(stays and H.matchOf(M1) == nil and H.inLobby(M1) and H.matchOf(L) == nil and H.bad(M1, mark5) == 0, "obby unlucky O6: ... the member goes to the lobby at that deadline; no match, no toast")
		-- O6: the leader leaves the GAME during the 3 s
		local T2 = add(H.player("UnluckyClimbLead", 0))
		local m6 = H.tapped({ T2, M1 }, "Easy", T2)
		if not m6 then
			return
		end
		advance(0.2)
		H.pick(M1, "Easy", "Stay")
		advance(1.0)
		local was6 = H.pending2(m6)
		local mark6 = H.mark()
		Mock.RemovePlayer(T2)
		advance(0.1)
		local st6 = H.lastState(M1, mark6)
		T.check(was6 and not H.pending2(m6) and H.matchOf(M1) == m6 and st6.Phase == "Ended" and st6.Restart == nil and st6.Lead == nil, "obby unlucky O6: the leader leaves the game during the 3 s: cancelled, and the member is told in that step")
		H.at(m6.EndedAt + H.endScreen() + 0.4)
		T.check(H.matchOf(M1) == nil and H.inLobby(M1), "obby unlucky O6: ... the member goes to the lobby at the match's own deadline")
		-- O8: the match's leader left mid-match
		local m7 = H.obby({ L, M1 }, "Easy", L)
		if not m7 then
			T.fail("(setup) O8: no match")
			return
		end
		K.toPlaying(m7)
		H.MSv().LeaveMatch(L)
		advance(0.2)
		local mark7 = H.mark()
		H.win(m7, { M1 })
		local res7 = H.result(M1, mark7) or {}
		local lv7 = H.level(M1)
		advance(1.0)
		H.pick(M1, "Easy", "Restart")
		advance(0.5)
		T.check(m7.State == "Ended" and m7.Won == true and res7.Won == true and res7.Lead == nil and H.lastState(M1, mark7).Lead == nil, "obby unlucky O8: the match's leader left mid-match: no Lead in the result or the state")
		T.check(not H.pending2(m7) and H.matchOf(M1) == m7 and H.level(M1) == lv7, "obby unlucky O8: ... and nobody restarts (no promotion)")
		K.endAllMatches({ L, M1 })
		-- O9: StartMatch fails at the start moment (an injected build error)
		local m8, mark8 = H.tapped({ L, M1 }, "Easy", L)
		if not m8 then
			return
		end
		local slot = m8.Slot
		advance(0.2)
		local ack8 = H.now()
		H.pick(M1, "Easy", "Stay")
		local cb = H.CB()
		local realBuild = H.swap(cb, "Build", function()
			error("hc_i2_obby_unlucky: an injected build failure")
		end)
		H.at(ack8 + NOTE + GRACE + 0.25 + 0.4)
		cb.Build = realBuild
		T.check(m8.CleanedUp == true and H.matchOf(L) == nil and H.matchOf(M1) == nil and H.inLobby(L) and H.inLobby(M1), "obby unlucky O9: StartMatch fails at the start moment: the roster is in the lobby, InMatch false")
		T.check(H.toasted(L, BUSY, mark8) == 1 and H.bad(L, mark8) == 1 and H.toasted(M1, BUSY, mark8) == 1 and H.bad(M1, mark8) == 1, "obby unlucky O9: ... one toast each (\"All sky arenas are busy, try again soon\")",
			table.concat(H.toasts(L, mark8), " | "))
		local again = H.obby({ L, M1 }, "Easy", L)
		T.check(again ~= nil and again.Slot == slot and #K.courseFolders() == 1, "obby unlucky O9: ... the slot is free: the same players start a match on it")
		K.endAllMatches({ L, M1 })
		-- O16: an ack 0.9 s after the accept, an ack 1.1 s after it
		local m9, _, a9 = H.tapped({ L, M1, M2 }, "Easy", L)
		if not m9 then
			return
		end
		H.at(a9 + 0.9)
		local ack9 = H.now()
		H.pick(M1, "Easy", "Stay")
		H.at(a9 + 1.1)
		local markLate = H.mark()
		H.pick(M2, "Easy", "Stay")
		advance(0.6)
		local st9 = H.lastState(M2, markLate)
		T.check((H.memberOf(st9, M1) or {}).Stay == true and (H.memberOf(st9, M2) or {}).Stay == nil and (H.memberOf(st9, L) or {}).Stay == true,
			"obby unlucky O16: an ack 0.9 s after the accept is taken (Stay on that member's entry); one 1.1 s after it is not")
		local early = false
		while H.now() < ack9 + NOTE + GRACE - FRAME do
			advance(FRAME)
			if m9.CleanedUp or H.matchOf(L) ~= m9 then
				early = true
			end
		end
		local m10 = H.newMatch(L, m9, 1)
		T.check(not early and m10 ~= nil and H.matchOf(M1) == m10, "obby unlucky O16: the start is no earlier than the 0.9 s ack + 3.5 s; then the new match, with that member")
		T.check(m10 ~= nil and H.matchOf(M2) == nil and H.inLobby(M2), "obby unlucky O16: the late member goes to the lobby at the start")
		local okAll, whyAll = H.oneActivity({ L, M1, M2 })
		T.check(okAll, "obby unlucky: one activity a player", whyAll)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_obby_step (D8: one real frame between the old match's cleanup and the new match)
	------------------------------------------------------------------------------------------------
	-- frame by frame from a pending restart to `stop`: the step the old match was cleaned up in, what that step
	-- looked like, and (a call-through spy) the steps StartMatch was entered in
	function H.stepThrough(m, players, stop, atCleanup)
		local ms = H.MSv()
		local out = { calls = {} }
		local real = ms.StartMatch
		ms.StartMatch = function(...)
			out.calls[#out.calls + 1] = H.now()
			return real(...)
		end
		local undo = function()
			ms.StartMatch = real
		end
		H.undo[#H.undo + 1] = undo
		while H.now() < stop do
			advance(FRAME)
			if not out.cleanupAt and m.CleanedUp then
				out.cleanupAt = H.now()
				out.free = true
				for _, p in ipairs(players) do
					if p.Parent and (H.matchOf(p) ~= nil or p:GetAttribute("InMatch") == true) then
						out.free = false
					end
				end
				out.callsAtCleanup = #out.calls
				if atCleanup then
					atCleanup()
				end
			end
		end
		undo()
		return out
	end

	S.hc_i2_obby_step = H.scenario("hc_i2_obby_step", function(add)
		local L = add(H.player("StepClimb", 0))
		local M = add(H.player("StepClimbMate", 0))
		-- O15 and O10: the consent window, the cleanup at the start moment, the new match one frame later
		local m, _, a = H.tapped({ L, M }, "Easy", L)
		if not m then
			return
		end
		advance(0.2)
		local ackAt = H.now()
		H.pick(M, "Easy", "Stay")
		local startAt = ackAt + NOTE + GRACE
		H.at(a + 3.4)
		T.check(H.pending2(m) and m.CleanedUp ~= true and H.matchOf(L) == m and H.matchOf(M) == m and not H.inLobby(L) and not H.inLobby(M),
			"obby step O15: at accept + 3.4 s the old match still exists, nobody is in the lobby, no new match")
		local seen = H.stepThrough(m, { L, M }, startAt + 1.0)
		T.check(seen.cleanupAt ~= nil and seen.cleanupAt >= startAt - 1e-6 and seen.cleanupAt <= startAt + 0.25 + FRAME, "obby step O15: the old match is cleaned up at the start moment (the first match tick at or after the last ack + 3.5 s)",
			seen.cleanupAt and fmt("%.3f s after the ack", seen.cleanupAt - ackAt) or "never")
		T.check(seen.free == true and seen.callsAtCleanup == 0, "obby step O10: in the cleanup's own step: InMatch false, no match, StartMatch not called yet")
		T.check(#seen.calls == 1 and seen.cleanupAt ~= nil and math.abs(seen.calls[1] - (seen.cleanupAt + FRAME)) < 1e-6, "obby step O10: one frame later: StartMatch, once",
			#seen.calls .. " calls" .. (seen.calls[1] and seen.cleanupAt and fmt(", the first %.3f s after the cleanup", seen.calls[1] - seen.cleanupAt) or ""))
		local m2 = H.matchOf(L)
		T.check(m2 ~= nil and m2 ~= m and H.matchOf(M) == m2, "obby step O10 (control): ... and the new match, with both")
		K.endAllMatches({ L, M })
		-- O6: the leader leaves the game in the one frame between the cleanup and the build
		local T2 = add(H.player("StepClimbGone", 0))
		local m3 = H.tapped({ T2, M }, "Easy", T2)
		if not m3 then
			return
		end
		advance(0.2)
		local ack3 = H.now()
		H.pick(M, "Easy", "Stay")
		local markC = nil
		local seen3 = H.stepThrough(m3, { T2, M }, ack3 + NOTE + GRACE + 1.0, function()
			markC = H.mark()
			Mock.RemovePlayer(T2)
		end)
		T.check(seen3.cleanupAt ~= nil and #seen3.calls == 0 and H.matchOf(M) == nil and H.inLobby(M) and #K.courseFolders() == 0, "obby step O6: the leader leaves in the one frame between the cleanup and the build: nothing starts, the member is in the lobby",
			#seen3.calls .. " StartMatch calls")
		T.check(markC ~= nil and H.bad(M, markC) == 0, "obby step O6: ... with no toast")
		local own = H.obby({ M }, "Easy", M)
		T.check(own ~= nil and H.matchOf(M) == own, "obby step O6: ... and free at once (starts a match of their own)")
		K.endAllMatches({ M })
		-- a member who fails the re-check in that frame is left out without a toast; the leader's match starts
		local m5 = H.tapped({ L, M }, "Easy", L)
		if not m5 then
			return
		end
		advance(0.2)
		local ack5 = H.now()
		H.pick(M, "Easy", "Stay")
		local markB = nil
		local seen5 = H.stepThrough(m5, { L, M }, ack5 + NOTE + GRACE + 1.0, function()
			markB = H.mark()
			M:SetAttribute("InBattle", "B77") -- into a ring battle in that frame
		end)
		local m6 = H.matchOf(L)
		M:SetAttribute("InBattle", nil)
		T.check(#seen5.calls == 1 and m6 ~= nil and m6 ~= m5 and #m6.Players == 1 and H.matchOf(M) == nil, "obby step: a member who is in a battle one frame after the cleanup is left out; the leader's match starts without them")
		T.check(markB ~= nil and H.bad(M, markB) == 0, "obby step: ... with no toast for that member")
		K.endAllMatches({ L, M })
		-- O11: a first-timer on the tutorial's "finish" step taps "Play again"
		local N = add(H.player("StepNewbie", 0))
		H.DS().SetTutorial(N, { Step = 7, Done = false, Gifted = true })
		H.TSv().Reload(N)
		advance(0.4)
		local onPortal = H.TSv().IsOnStep(N, "portal")
		local m7, _, e7 = H.won({ N }, "Easy", N)
		if not m7 then
			return
		end
		H.at(e7 + 1)
		local onFinish = H.TSv().IsOnStep(N, "finish")
		T.check(onPortal and onFinish, "(setup) O11: a first-timer on the tutorial's \"finish\" step, on the results card")
		H.pick(N, "Easy", "Restart")
		local m8 = H.newMatch(N, m7, 1)
		advance(0.3)
		T.check(m8 ~= nil and not H.TSv().IsOnStep(N, "finish"), "obby step O11: \"Play again\" on the tutorial's \"finish\" step: the step completes (the frame with InMatch false is seen)")
		K.endAllMatches({ N })
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_handoff (D2: the pad's first player leads the match)
	------------------------------------------------------------------------------------------------
	S.hc_i2_handoff = H.scenario("hc_i2_handoff", function(add)
		local A = add(H.player("HandoffFirst", 0))
		local B = add(H.player("HandoffSecond", 0))
		-- a pad party of two: the first one on the pad leads the match
		K.enterPortal(A)
		advance(0.8)
		K.enterPortal(B)
		advance(0.8)
		local party = H.PS().GetParty("Obby")
		local okPad = T.check(type(party) == "table" and #party.Players == 2 and party.Leader == A, "(setup) handoff: a pad party of two, led by the first player on the pad")
		local okMatch = K.waitFor(function()
			return H.matchOf(A) ~= nil and H.matchOf(B) ~= nil
		end, K.config().Match.PartyCountdown + 6)
		local m = H.matchOf(A)
		T.check(okPad and okMatch and m ~= nil and H.matchOf(B) == m, "(setup) handoff: the pad launched one match for both")
		T.check(m ~= nil and m.LeaderUserId == A.UserId, "handoff: match.LeaderUserId after a pad launch is the pad's first player", tostring(m and m.LeaderUserId))
		K.endAllMatches({ A, B })
		K.leavePortalArea(A)
		K.leavePortalArea(B)
		advance(5)
		-- a solo player is their own leader
		K.enterPortal(B)
		local okSolo = K.waitFor(function()
			return H.matchOf(B) ~= nil
		end, K.config().Match.PartyCountdown + 6)
		local mS = H.matchOf(B)
		T.check(okSolo and mS ~= nil and #mS.Players == 1 and mS.LeaderUserId == B.UserId, "handoff: a solo player is their own leader", tostring(mS and mS.LeaderUserId))
		K.endAllMatches({ A, B })
		K.leavePortalArea(B)
		advance(1)
		-- without the argument (today's callers, the test helpers): nobody leads, nobody restarts
		local mN = H.MSv().StartMatch("Easy", { A })
		advance(0.2)
		T.check(mN ~= nil and mN.LeaderUserId == nil, "handoff: StartMatch without the third argument records no leader")
		if mN then
			local markN = H.mark()
			H.win(mN, { A })
			local resN = H.result(A, markN) or {}
			advance(1.0)
			H.pick(A, "Easy", "Restart")
			advance(0.5)
			T.check(mN.Won == true and resN.Lead == nil and not H.pending2(mN) and H.matchOf(A) == mN, "handoff: ... its win names no leader and nobody can restart it")
		end
		K.endAllMatches({ A, B })
		-- a leader id that is not among the match's players is not recorded
		local mX = H.MSv().StartMatch("Easy", { A }, B.UserId)
		advance(0.2)
		T.check(mX ~= nil and mX.LeaderUserId == nil, "handoff: a leader who is not among the match's players is not recorded")
		K.endAllMatches({ A, B })
		local mY = H.MSv().StartMatch("Easy", { A, B }, B.UserId)
		advance(0.2)
		T.check(mY ~= nil and mY.LeaderUserId == B.UserId, "handoff (control): StartMatch with a leader among its players records that leader")
		K.endAllMatches({ A, B })
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_pay_same / hc_i2_pay_path / hc_i2_kept_bytes (the note, sections 8 and 9)
	------------------------------------------------------------------------------------------------
	-- What a FRESH run pays, read from the payers' own calls on the lane's base (held-calls e0e040b0): made record-first
	-- (an empty table prints the lines below and fails "no record yet"; the lines were pasted in unchanged). The second
	-- run of every case went through the pad there; after the build it goes through the restart and must pay these same
	-- numbers. Never edited by hand: its red proof is the switch NC_HC_I2_TAMPER=<case.key>.
	local PAY_RECORD = {
		["dg.party2.f3.again.leader.best"] = 3,
		["dg.party2.f3.again.leader.between"] = 0,
		["dg.party2.f3.again.leader.calls"] = 21,
		["dg.party2.f3.again.leader.cash"] = 250,
		["dg.party2.f3.again.leader.clears"] = 1,
		["dg.party2.f3.again.leader.end.cash"] = 250,
		["dg.party2.f3.again.leader.end.count"] = 1,
		["dg.party2.f3.again.leader.end.gems"] = 0,
		["dg.party2.f3.again.leader.end.tokens"] = 90,
		["dg.party2.f3.again.leader.end.xp"] = 550,
		["dg.party2.f3.again.leader.gems"] = 0,
		["dg.party2.f3.again.leader.runs"] = 1,
		["dg.party2.f3.again.leader.tokens"] = 90,
		["dg.party2.f3.again.leader.xp"] = 1650,
		["dg.party2.f3.again.member.best"] = 3,
		["dg.party2.f3.again.member.between"] = 0,
		["dg.party2.f3.again.member.calls"] = 21,
		["dg.party2.f3.again.member.cash"] = 250,
		["dg.party2.f3.again.member.clears"] = 1,
		["dg.party2.f3.again.member.end.cash"] = 250,
		["dg.party2.f3.again.member.end.count"] = 1,
		["dg.party2.f3.again.member.end.gems"] = 0,
		["dg.party2.f3.again.member.end.tokens"] = 90,
		["dg.party2.f3.again.member.end.xp"] = 550,
		["dg.party2.f3.again.member.gems"] = 0,
		["dg.party2.f3.again.member.runs"] = 1,
		["dg.party2.f3.again.member.tokens"] = 90,
		["dg.party2.f3.again.member.xp"] = 1650,
		["dg.party2.f3.leader.saved.best"] = 3,
		["dg.party2.f3.leader.saved.clears"] = 2,
		["dg.party2.f3.leader.saved.gems"] = 5,
		["dg.party2.f3.leader.saved.matches"] = 0,
		["dg.party2.f3.leader.saved.runs"] = 2,
		["dg.party2.f3.leader.saved.tokens"] = 1080,
		["dg.party2.f3.leader.saved.wins"] = 0,
		["dg.party2.f3.leader.total.clears"] = 2,
		["dg.party2.f3.leader.total.gems"] = 5,
		["dg.party2.f3.leader.total.matches"] = 0,
		["dg.party2.f3.leader.total.runs"] = 2,
		["dg.party2.f3.leader.total.tokens"] = 1080,
		["dg.party2.f3.leader.total.wins"] = 0,
		["dg.party2.f3.member.saved.best"] = 3,
		["dg.party2.f3.member.saved.clears"] = 2,
		["dg.party2.f3.member.saved.gems"] = 5,
		["dg.party2.f3.member.saved.matches"] = 0,
		["dg.party2.f3.member.saved.runs"] = 2,
		["dg.party2.f3.member.saved.tokens"] = 1080,
		["dg.party2.f3.member.saved.wins"] = 0,
		["dg.party2.f3.member.total.clears"] = 2,
		["dg.party2.f3.member.total.gems"] = 5,
		["dg.party2.f3.member.total.matches"] = 0,
		["dg.party2.f3.member.total.runs"] = 2,
		["dg.party2.f3.member.total.tokens"] = 1080,
		["dg.party2.f3.member.total.wins"] = 0,
		["dg.solo.f3.again.best"] = 3,
		["dg.solo.f3.again.between"] = 0,
		["dg.solo.f3.again.calls"] = 21,
		["dg.solo.f3.again.cash"] = 250,
		["dg.solo.f3.again.clears"] = 1,
		["dg.solo.f3.again.end.cash"] = 250,
		["dg.solo.f3.again.end.count"] = 1,
		["dg.solo.f3.again.end.gems"] = 0,
		["dg.solo.f3.again.end.tokens"] = 90,
		["dg.solo.f3.again.end.xp"] = 550,
		["dg.solo.f3.again.gems"] = 0,
		["dg.solo.f3.again.runs"] = 1,
		["dg.solo.f3.again.tokens"] = 90,
		["dg.solo.f3.again.xp"] = 1650,
		["dg.solo.f3.first.best"] = 3,
		["dg.solo.f3.first.calls"] = 23,
		["dg.solo.f3.first.cash"] = 250,
		["dg.solo.f3.first.clears"] = 1,
		["dg.solo.f3.first.end.cash"] = 250,
		["dg.solo.f3.first.end.count"] = 1,
		["dg.solo.f3.first.end.gems"] = 5,
		["dg.solo.f3.first.end.tokens"] = 990,
		["dg.solo.f3.first.end.xp"] = 550,
		["dg.solo.f3.first.gems"] = 5,
		["dg.solo.f3.first.runs"] = 1,
		["dg.solo.f3.first.tokens"] = 990,
		["dg.solo.f3.first.xp"] = 1650,
		["dg.solo.f3.saved.best"] = 3,
		["dg.solo.f3.saved.clears"] = 2,
		["dg.solo.f3.saved.gems"] = 5,
		["dg.solo.f3.saved.matches"] = 0,
		["dg.solo.f3.saved.runs"] = 2,
		["dg.solo.f3.saved.tokens"] = 1080,
		["dg.solo.f3.saved.wins"] = 0,
		["dg.solo.f3.total.clears"] = 2,
		["dg.solo.f3.total.gems"] = 5,
		["dg.solo.f3.total.matches"] = 0,
		["dg.solo.f3.total.runs"] = 2,
		["dg.solo.f3.total.tokens"] = 1080,
		["dg.solo.f3.total.wins"] = 0,
		["dg.solo.f4.next.best"] = 4,
		["dg.solo.f4.next.between"] = 0,
		["dg.solo.f4.next.calls"] = 23,
		["dg.solo.f4.next.cash"] = 290,
		["dg.solo.f4.next.clears"] = 1,
		["dg.solo.f4.next.end.cash"] = 290,
		["dg.solo.f4.next.end.count"] = 1,
		["dg.solo.f4.next.end.gems"] = 6,
		["dg.solo.f4.next.end.tokens"] = 1310,
		["dg.solo.f4.next.end.xp"] = 650,
		["dg.solo.f4.next.gems"] = 6,
		["dg.solo.f4.next.runs"] = 1,
		["dg.solo.f4.next.tokens"] = 1310,
		["dg.solo.f4.next.xp"] = 1950,
		["ob.party2.easy.again.leader.between"] = 0,
		["ob.party2.easy.again.leader.cash"] = 0,
		["ob.party2.easy.again.leader.gems"] = 0,
		["ob.party2.easy.again.leader.matches"] = 1,
		["ob.party2.easy.again.leader.res.bonus"] = 10,
		["ob.party2.easy.again.leader.res.tokens"] = 6,
		["ob.party2.easy.again.leader.res.total"] = 42,
		["ob.party2.easy.again.leader.stats"] = 1,
		["ob.party2.easy.again.leader.tokens"] = 16,
		["ob.party2.easy.again.leader.wins"] = 1,
		["ob.party2.easy.again.member.between"] = 0,
		["ob.party2.easy.again.member.cash"] = 0,
		["ob.party2.easy.again.member.gems"] = 0,
		["ob.party2.easy.again.member.matches"] = 1,
		["ob.party2.easy.again.member.res.bonus"] = 10,
		["ob.party2.easy.again.member.res.tokens"] = 0,
		["ob.party2.easy.again.member.res.total"] = 42,
		["ob.party2.easy.again.member.stats"] = 1,
		["ob.party2.easy.again.member.tokens"] = 10,
		["ob.party2.easy.again.member.wins"] = 1,
		["ob.party2.easy.leader.saved.best"] = 0,
		["ob.party2.easy.leader.saved.clears"] = 0,
		["ob.party2.easy.leader.saved.gems"] = 0,
		["ob.party2.easy.leader.saved.matches"] = 2,
		["ob.party2.easy.leader.saved.runs"] = 0,
		["ob.party2.easy.leader.saved.tokens"] = 32,
		["ob.party2.easy.leader.saved.wins"] = 2,
		["ob.party2.easy.leader.total.clears"] = 0,
		["ob.party2.easy.leader.total.gems"] = 0,
		["ob.party2.easy.leader.total.matches"] = 2,
		["ob.party2.easy.leader.total.runs"] = 0,
		["ob.party2.easy.leader.total.tokens"] = 32,
		["ob.party2.easy.leader.total.wins"] = 2,
		["ob.party2.easy.member.saved.best"] = 0,
		["ob.party2.easy.member.saved.clears"] = 0,
		["ob.party2.easy.member.saved.gems"] = 0,
		["ob.party2.easy.member.saved.matches"] = 2,
		["ob.party2.easy.member.saved.runs"] = 0,
		["ob.party2.easy.member.saved.tokens"] = 20,
		["ob.party2.easy.member.saved.wins"] = 2,
		["ob.party2.easy.member.total.clears"] = 0,
		["ob.party2.easy.member.total.gems"] = 0,
		["ob.party2.easy.member.total.matches"] = 2,
		["ob.party2.easy.member.total.runs"] = 0,
		["ob.party2.easy.member.total.tokens"] = 20,
		["ob.party2.easy.member.total.wins"] = 2,
		["ob.solo.easy.again.between"] = 0,
		["ob.solo.easy.again.cash"] = 0,
		["ob.solo.easy.again.gems"] = 0,
		["ob.solo.easy.again.matches"] = 1,
		["ob.solo.easy.again.res.bonus"] = 10,
		["ob.solo.easy.again.res.tokens"] = 6,
		["ob.solo.easy.again.res.total"] = 42,
		["ob.solo.easy.again.stats"] = 1,
		["ob.solo.easy.again.tokens"] = 16,
		["ob.solo.easy.again.wins"] = 1,
		["ob.solo.easy.first.cash"] = 0,
		["ob.solo.easy.first.gems"] = 0,
		["ob.solo.easy.first.matches"] = 1,
		["ob.solo.easy.first.res.bonus"] = 10,
		["ob.solo.easy.first.res.tokens"] = 6,
		["ob.solo.easy.first.res.total"] = 42,
		["ob.solo.easy.first.stats"] = 1,
		["ob.solo.easy.first.tokens"] = 16,
		["ob.solo.easy.first.wins"] = 1,
		["ob.solo.easy.saved.best"] = 0,
		["ob.solo.easy.saved.clears"] = 0,
		["ob.solo.easy.saved.gems"] = 0,
		["ob.solo.easy.saved.matches"] = 2,
		["ob.solo.easy.saved.runs"] = 0,
		["ob.solo.easy.saved.tokens"] = 32,
		["ob.solo.easy.saved.wins"] = 2,
		["ob.solo.easy.total.clears"] = 0,
		["ob.solo.easy.total.gems"] = 0,
		["ob.solo.easy.total.matches"] = 2,
		["ob.solo.easy.total.runs"] = 0,
		["ob.solo.easy.total.tokens"] = 32,
		["ob.solo.easy.total.wins"] = 2,
		["ob.solo.medium.next.between"] = 0,
		["ob.solo.medium.next.cash"] = 0,
		["ob.solo.medium.next.gems"] = 0,
		["ob.solo.medium.next.matches"] = 1,
		["ob.solo.medium.next.res.bonus"] = 20,
		["ob.solo.medium.next.res.tokens"] = 7,
		["ob.solo.medium.next.res.total"] = 71,
		["ob.solo.medium.next.stats"] = 1,
		["ob.solo.medium.next.tokens"] = 27,
		["ob.solo.medium.next.wins"] = 1,
	}

	-- The bytes of the payers the stage must not edit (length, adler32), in KEPT_BLOCKS order, recorded the same way.
	-- Its red proof: NC_HC_I2_TAMPER=kept.<n>.
	local KEPT_BYTES = {
		{ 434, 2003995288 }, -- server/Services/DungeonService: function Dg.grantXp(
		{ 1653, 2997158631 }, -- server/Services/DungeonService: function Dg.payRoom(
		{ 1251, 781485718 }, -- server/Services/DungeonService: function Dg.payLoss(
		{ 1839, 1819950628 }, -- server/Services/DungeonService: function Dg.clearFloor(
		{ 2446, 4245949781 }, -- server/Services/DungeonService: function Dg.removeMember(
		{ 278, 3461045077 }, -- server/Services/DungeonService: function Dg.freeChest(
		{ 2175, 3426335132 }, -- server/Services/DungeonService: function Dg.openChest(
		{ 1768, 412431328 }, -- server/Services/DungeonService: local function finishRun(run)
		{ 1580, 1347354712 }, -- server/Services/DungeonService: local function endPayload(
		{ 130, 1345136575 }, -- server/Services/DungeonService: local function runSeed(
		{ 360, 3015144700 }, -- server/Services/DungeonService: -- a run killed at the Treasure (the watchdog)
		{ 368, 454062661 }, -- server/Services/DungeonService: -- 2. Runs + 1 and the End card for everyone still in
		{ 579, 4188977831 }, -- server/Services/MatchService: local function creditTokens(
		{ 881, 12130876 }, -- server/Services/MatchService: local function addTokens(
		{ 425, 3472722015 }, -- server/Services/MatchService: local function recordStats(
		{ 354, 3929241144 }, -- server/Services/MatchService: -- victory bonus goes to everybody who made it to the finish
		{ 950, 407321031 }, -- server/Services/MatchService: local function finishRefusal(
		{ 2044, 1996400640 }, -- server/Services/MatchService: markFinished = function(match, player)
		{ 582, 3022701154 }, -- server/Services/MatchService: local function onFinishTouched(match, hit)
		{ 662, 85775156 }, -- server/Services/DataService: function DataService.RecordMatch(
		{ 927, 3927450719 }, -- shared/BattleCatalog: function BattleCatalog.DungeonRewards(
		{ 210, 1383286406 }, -- shared/BattleCatalog: function BattleCatalog.DungeonFirstClear(
		{ 901, 3847621693 }, -- shared/BattleCatalog: function BattleCatalog.DungeonChest(
		{ 564, 1711915486 }, -- shared/Config: Config.Remotes = {
	}

	local KEPT_BLOCKS = {
		{ "server/Services/DungeonService", "function Dg.grantXp(", "-- the loot of a cleared room: once per room per qualifying fighter" },
		{ "server/Services/DungeonService", "function Dg.payRoom(", "-- the loss third of the room that ends a run" },
		{ "server/Services/DungeonService", "function Dg.payLoss(", "-- the floor cleared: Best / Cleared / Clears inside MutateDungeon" },
		{ "server/Services/DungeonService", "function Dg.clearFloor(", "-- Dg.onRoomEnd(run, result): Cleared -> loot + the bars" },
		{ "server/Services/DungeonService", "function Dg.removeMember(", "-- the alcove's chest parts by slot" },
		{ "server/Services/DungeonService", "function Dg.freeChest(", "-- the picked chest: Opened / OpenedBy on the part" },
		{ "server/Services/DungeonService", "function Dg.openChest(", "local function finishRun(run)" },
		{ "server/Services/DungeonService", "local function finishRun(run)", "-- Dg.endRun(run, cleared, reason, immediate): idempotent" },
		{ "server/Services/DungeonService", "local function endPayload(", "-- Pockets" },
		{ "server/Services/DungeonService", "local function runSeed(", "local function roomInfo(run, room)" },
		{ "server/Services/DungeonService", "-- a run killed at the Treasure (the watchdog)", "run.State = \"Ending\"" },
		{ "server/Services/DungeonService", "-- 2. Runs + 1 and the End card for everyone still in", "-- 3. the return after RETURN_DELAY" },
		{ "server/Services/MatchService", "local function creditTokens(", "-- Several pickups within TOKEN_TOAST_WINDOW share one toast" },
		{ "server/Services/MatchService", "local function addTokens(", "-- Checkpoints, finish, void" },
		{ "server/Services/MatchService", "local function recordStats(", "endMatch = function(match, won, reason)" },
		{ "server/Services/MatchService", "-- victory bonus goes to everybody who made it to the finish", "recordStats(match, copyList(match.Players), won, Util.Round(playSeconds, 1))" },
		{ "server/Services/MatchService", "local function finishRefusal(", "-- (C22 review) how far a footprint reaches along the horizontal vector w" },
		{ "server/Services/MatchService", "markFinished = function(match, player)", "local function onFinishTouched(match, hit)" },
		{ "server/Services/MatchService", "local function onFinishTouched(match, hit)", "-- Player fell below the course. Damage them" },
		{ "server/Services/DataService", "function DataService.RecordMatch(", "-- Autosave + shutdown" },
		{ "shared/BattleCatalog", "function BattleCatalog.DungeonRewards(", "function BattleCatalog.DungeonFirstClear(floorIndex)" },
		{ "shared/BattleCatalog", "function BattleCatalog.DungeonFirstClear(", "-- the boss chest of a run, rolled from (floor, seed)" },
		{ "shared/BattleCatalog", "function BattleCatalog.DungeonChest(", "-- Self-check" },
		-- the remote list itself, its comments and its spacing taken out (section 13: the comment text may change, never a value)
		{ "shared/Config", "Config.Remotes = {", "\n}", true },
	}

	function H.adler32(text)
		local a, b = 1, 0
		for i = 1, #text do
			a = (a + text:byte(i)) % 65521
			b = (b + a) % 65521
		end
		return b * 65536 + a
	end
	function H.sourceOf(path)
		local inst = K.moduleInstance(path)
		local ok, src = pcall(function()
			return inst.Source
		end)
		if ok and type(src) == "string" and #src > 0 then
			return (src:gsub("\r", ""))
		end
		return nil
	end
	-- the text from the row's first words (which must be there once) to the first later place of its last words
	function H.blockOf(row)
		local src = H.sourceOf(row[1])
		if not src then
			return nil, "no source for " .. row[1]
		end
		local from = src:find(row[2], 1, true)
		if not from then
			return nil, "block not found in " .. row[1] .. ": " .. row[2]
		end
		if src:find(row[2], from + 1, true) then
			return nil, "the block's first words are there twice in " .. row[1] .. ": " .. row[2]
		end
		local to = src:find(row[3], from + #row[2], true)
		if not to then
			return nil, "the block's end was not found in " .. row[1] .. ": " .. row[3]
		end
		local text = src:sub(from, to - 1)
		if row[4] then
			text = text:gsub("%-%-[^\n]*", ""):gsub("%s+", "")
		end
		return text
	end
	-- the keys of `want` and `got` that differ, as text
	function H.recordDiff(want, got)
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
	function H.dump(label, map)
		local keys = {}
		for k in pairs(map) do
			keys[#keys + 1] = k
		end
		table.sort(keys)
		for _, k in ipairs(keys) do
			T.info("*" .. label .. " [" .. fmt("%q", k) .. "] = " .. tostring(map[k]) .. ",")
		end
	end

	-- what the payers gave `p` after spy index `from`
	function H.payOf(p, from)
		local cash, nC = H.paid(p.UserId, "Cash", from)
		local tokens, nT = H.paid(p.UserId, "Tokens", from)
		local gems, nG = H.paid(p.UserId, "Gems", from)
		local xp, nX = H.paid(p.UserId, "Xp", from)
		local _, nM = H.paid(p.UserId, "Match", from)
		return { cash = cash, tokens = tokens, gems = gems, xp = xp, match = nM, calls = nC + nT + nG + nX + nM }
	end
	-- the profile numbers a run or a match writes (the wallet's Cash moves with the home's income: not here)
	function H.profileOf(p)
		local ds = H.DS()
		local d = ds.GetDungeon(p) or {}
		local st = (ds.GetProfile(p) or {}).Stats or {}
		return { tokens = ds.GetTokens(p) or 0, gems = ds.GetGems(p) or 0, runs = tonumber(d.Runs) or 0, clears = tonumber(d.Clears) or 0, best = tonumber(d.Best) or 0,
			matches = tonumber(st.Matches) or 0, wins = tonumber(st.Wins) or 0 }
	end
	-- the same numbers from the STORED blob (DataService.Save first)
	function H.storedOf(p)
		H.DS().Save(p)
		advance(0.5)
		local blob = Mock.DataStore.Data[K.config().Tokens.DataStoreName .. "/u_" .. p.UserId]
		blob = type(blob) == "table" and blob or {}
		local d = type(blob.Dungeon) == "table" and blob.Dungeon or {}
		local st = type(blob.Stats) == "table" and blob.Stats or {}
		return { tokens = tonumber(blob.Tokens) or 0, gems = tonumber(blob.Gems) or 0, runs = tonumber(d.Runs) or 0, clears = tonumber(d.Clears) or 0, best = tonumber(d.Best) or 0,
			matches = tonumber(st.Matches) or 0, wins = tonumber(st.Wins) or 0 }, blob.Tokens ~= nil
	end
	function H.same(a, b)
		for k, v in pairs(a) do
			if b[k] ~= v then
				return false, k .. " " .. tostring(v) .. " -> " .. tostring(b[k])
			end
		end
		return true
	end

	-- one whole dungeon run of `players` (already in `run`, the leader first): the fixed seed, four rooms, the chests by
	-- hand (member i opens slot i), everybody out through the Exit prompt. got[labels[i] .. ".<number>"] per player.
	function H.payRun(run, players, labels, got, quiet)
		run.Seed = 7001 + run.Floor
		local from = #H.spy.list
		local before = {}
		for i, p in ipairs(players) do
			before[i] = H.profileOf(p)
		end
		-- "between": from the run before to this run's first payout every payer is silent, every number where it was
		if quiet then
			for i, p in ipairs(players) do
				local calls = H.spyCalls(p.UserId, quiet.from)
				local same, why = H.same(quiet.profiles[i], before[i])
				got[labels[i] .. ".between"] = calls + (same and 0 or 1)
				T.check(calls == 0 and same, "pay same: " .. labels[i] .. ": between the two runs every payer is silent and no profile number moves", why or (calls .. " payer calls"))
			end
		end
		local mark = H.mark()
		H.toTreasure(run)
		local info = run.Pocket and run.Pocket.Rooms and run.Pocket.Rooms[5]
		for i, p in ipairs(players) do
			local part = info and type(info.Chests) == "table" and info.Chests[i]
			if part then
				Mock.Teleport(p, CFrame.new(part.Position + Vector3.new(0, 3, 0)))
			end
		end
		advance(0.1)
		local chests = true
		for i, p in ipairs(players) do
			chests = (H.DGS().OpenChest(p, i) == true) and chests
		end
		advance(0.1)
		for i = #players, 1, -1 do
			H.DGS().Quit(players[i])
		end
		advance(0.1)
		T.check(run.Eased == nil and chests and run.Finished == true and run.Cleared == true, "(setup) pay same: " .. labels[1] .. ": a normal run (not eased), every chest opened by hand, everybody out")
		local profiles = {}
		for i, p in ipairs(players) do
			local key = labels[i]
			local pay = H.payOf(p, from)
			local ends = H.dstates(p, "End", mark)
			local totals = ends[1] and type(ends[1].Totals) == "table" and ends[1].Totals or {}
			local after = H.profileOf(p)
			profiles[i] = after
			got[key .. ".cash"] = pay.cash
			got[key .. ".tokens"] = pay.tokens
			got[key .. ".gems"] = pay.gems
			got[key .. ".xp"] = pay.xp
			got[key .. ".calls"] = pay.calls
			got[key .. ".end.cash"] = totals.Cash
			got[key .. ".end.tokens"] = totals.Tokens
			got[key .. ".end.gems"] = totals.Gems
			got[key .. ".end.xp"] = totals.Xp
			got[key .. ".end.count"] = #ends
			got[key .. ".runs"] = after.runs - before[i].runs
			got[key .. ".clears"] = after.clears - before[i].clears
			got[key .. ".best"] = after.best
			-- exactly once: the wallet moved by what the payers were asked to give, the End card says the same (its Xp is
			-- the figure for one pet, the payers' the sum over the team: both are in the record, not compared here)
			T.check(after.tokens - before[i].tokens == pay.tokens and after.gems - before[i].gems == pay.gems and totals.Tokens == pay.tokens and totals.Gems == pay.gems and totals.Cash == pay.cash,
				"pay same: " .. key .. ": the profile and the End card hold exactly what the payers gave", fmt("tokens %s / %s / %s, gems %s / %s / %s", tostring(after.tokens - before[i].tokens), tostring(pay.tokens), tostring(totals.Tokens),
					tostring(after.gems - before[i].gems), tostring(pay.gems), tostring(totals.Gems)))
		end
		return { from = #H.spy.list, profiles = profiles }
	end

	-- one whole won match of `players` (the first one picks two tokens up on the way)
	function H.payMatch(m, players, labels, got, quiet)
		local from = #H.spy.list
		local before = {}
		for i, p in ipairs(players) do
			before[i] = H.profileOf(p)
		end
		if quiet then
			for i, p in ipairs(players) do
				local calls = H.spyCalls(p.UserId, quiet.from)
				local same, why = H.same(quiet.profiles[i], before[i])
				got[labels[i] .. ".between"] = calls + (same and 0 or 1)
				T.check(calls == 0 and same, "pay same: " .. labels[i] .. ": between the two matches every payer is silent and no profile number moves", why or (calls .. " payer calls"))
			end
		end
		local mark = H.mark()
		local won = H.win(m, players, { tokens = 2 })
		advance(0.3)
		T.check(won, "(setup) pay same: " .. labels[1] .. ": the match was won", tostring(m.State) .. " / " .. tostring(m.Reason))
		local profiles = {}
		for i, p in ipairs(players) do
			local key = labels[i]
			local pay = H.payOf(p, from)
			local res = H.result(p, mark) or {}
			local after = H.profileOf(p)
			profiles[i] = after
			got[key .. ".tokens"] = pay.tokens
			got[key .. ".cash"] = pay.cash
			got[key .. ".gems"] = pay.gems
			got[key .. ".stats"] = pay.match
			got[key .. ".res.tokens"] = res.MatchTokens
			got[key .. ".res.bonus"] = res.Bonus
			got[key .. ".res.total"] = res.TotalTokens
			got[key .. ".matches"] = after.matches - before[i].matches
			got[key .. ".wins"] = after.wins - before[i].wins
			T.check(after.tokens - before[i].tokens == pay.tokens and type(res.MatchTokens) == "number" and res.MatchTokens + (res.Bonus or 0) == pay.tokens,
				"pay same: " .. key .. ": the profile and the results card hold exactly what the payers gave", fmt("tokens %s / %s / %s + %s", tostring(after.tokens - before[i].tokens), tostring(pay.tokens), tostring(res.MatchTokens), tostring(res.Bonus)))
		end
		return { from = #H.spy.list, profiles = profiles }
	end

	-- "total" and "saved": after both runs, each run's numbers are in the profile, and in the stored blob, exactly once
	function H.payTotals(key, p, profile0, stored0, sums, got)
		local now = H.profileOf(p)
		local stored, there = H.storedOf(p)
		for _, field in ipairs({ "tokens", "gems", "runs", "clears", "matches", "wins" }) do
			got[key .. ".total." .. field] = now[field] - profile0[field]
			got[key .. ".saved." .. field] = stored[field] - stored0[field]
		end
		got[key .. ".saved.best"] = stored.best
		T.check(there and now.tokens - profile0.tokens == sums.tokens and now.gems - profile0.gems == sums.gems and stored.tokens - stored0.tokens == sums.tokens and stored.gems - stored0.gems == sums.gems,
			"pay same: " .. key .. ": after both runs the profile and the save hold each run's tokens and gems exactly once",
			fmt("tokens: profile %s, save %s, paid %s; gems: profile %s, save %s, paid %s", tostring(now.tokens - profile0.tokens), tostring(stored.tokens - stored0.tokens), tostring(sums.tokens),
				tostring(now.gems - profile0.gems), tostring(stored.gems - stored0.gems), tostring(sums.gems)))
	end

	-- the dungeon half, into got. The second run goes through the restart when the restart is there ("Again" is not
	-- junk), and then it MUST start that way: no silent fallback to the pad. Returns ok, went through the restart.
	function X.payDungeon(add, got)
		local dgs = H.DGS()
		-- solo: floor 3, floor 3 again, the next floor
		local P = add(H.playerId("PaySoloDungeon", 995101, 2))
		local profile0, stored0 = H.profileOf(P), H.storedOf(P)
		local run1 = H.floorRun({ P }, 3)
		if not run1 then
			T.fail("(setup) pay same: no first run")
			return false
		end
		local spy0 = #H.spy.list
		local quiet = H.payRun(run1, { P }, { "dg.solo.f3.first" }, got)
		advance(1.6)
		local okA, whyA = H.ask(P, "Again", run1.Id)
		local byRestart = whyA ~= "junk"
		local run2
		if byRestart then
			run2 = H.St().runOf[P]
			if not T.check(okA == true and run2 ~= nil and run2 ~= run1, "pay same: the second run goes through the restart (\"Again\"), no silent fallback to the pad", tostring(whyA)) then
				return false, true
			end
			H.prep(run2)
		else
			run2 = H.floorRun({ P }, 3)
		end
		if not run2 then
			T.fail("(setup) pay same: no second run")
			return false
		end
		quiet = H.payRun(run2, { P }, { "dg.solo.f3.again" }, got, quiet)
		local sums = H.payOf(P, spy0)
		H.payTotals("dg.solo.f3", P, profile0, stored0, sums, got)
		advance(1.6)
		local run3
		if byRestart then
			local ok, why = H.ask(P, "Next", run2.Id)
			run3 = H.St().runOf[P]
			if not T.check(ok == true and run3 ~= nil and run3 ~= run2 and run3.Floor == 4, "pay same: the next floor goes through the restart (\"Next\")", tostring(why)) then
				return false, true
			end
			H.prep(run3)
		else
			run3 = H.floorRun({ P }, 4)
		end
		if not run3 then
			T.fail("(setup) pay same: no run on the next floor")
			return false
		end
		H.payRun(run3, { P }, { "dg.solo.f4.next" }, got, quiet)
		H.settle()
		-- a party of two: floor 3, then floor 3 again
		local L = add(H.playerId("PayLeadDungeon", 995102, 2))
		local M = add(H.playerId("PayMateDungeon", 995103, 0))
		local pL, sL, pM, sM = H.profileOf(L), H.storedOf(L), H.profileOf(M), H.storedOf(M)
		local runA = H.floorRun({ L, M }, 3)
		if not runA then
			T.fail("(setup) pay same: no party run")
			return false
		end
		local spyA = #H.spy.list
		local scratch = {}
		local quietP = H.payRun(runA, { L, M }, { "dg.party2.f3.first.leader", "dg.party2.f3.first.member" }, scratch)
		advance(1.6)
		local runB
		if byRestart then
			local a = H.now()
			local ok, why = H.ask(L, "Again", runA.Id)
			advance(0.1)
			local ackAt = H.now()
			H.ask(M, "Stay", true, runA.Id)
			runB = H.started(L, a, ackAt)
			if not T.check(ok == true and runB ~= nil and runB ~= runA and H.St().runOf[M] == runB, "pay same: the party's second run goes through the restart (the leader's \"Again\", the member's ack)", tostring(why)) then
				return false, true
			end
			H.prep(runB)
		else
			runB = H.floorRun({ L, M }, 3)
		end
		if not runB then
			T.fail("(setup) pay same: no second party run")
			return false
		end
		H.payRun(runB, { L, M }, { "dg.party2.f3.again.leader", "dg.party2.f3.again.member" }, got, quietP)
		H.payTotals("dg.party2.f3.leader", L, pL, sL, H.payOf(L, spyA), got)
		H.payTotals("dg.party2.f3.member", M, pM, sM, H.payOf(M, spyA), got)
		H.settle()
		return true, byRestart
	end

	-- the obby half (the restart is there when MatchService.Restart is)
	function X.payObby(add, got)
		local cb = H.CB()
		local byRestart = type(H.MSv().Restart) == "function"
		-- what a fresh match draws, fixed: one layout seed a level
		local SEEDS = { Easy = 424201, Medium = 424202 }
		local realLayout = cb.GenerateLayout
		H.swap(cb, "GenerateLayout", function(levelId, _)
			return realLayout(levelId, SEEDS[levelId] or 424200)
		end)
		local P = add(H.playerId("PaySoloObby", 995111, 0))
		local profile0, stored0 = H.profileOf(P), H.storedOf(P)
		local m1 = H.obby({ P }, "Easy", P)
		if not m1 then
			T.fail("(setup) pay same: no first match")
			return false
		end
		local spy0 = #H.spy.list
		local quiet = H.payMatch(m1, { P }, { "ob.solo.easy.first" }, got)
		advance(0.7)
		local m2
		if byRestart then
			H.pick(P, "Easy", "Restart")
			m2 = H.newMatch(P, m1, 1)
			if not T.check(m2 ~= nil, "pay same: the second match goes through the restart (ObbyPick(level, \"Restart\")), no silent fallback to the pad") then
				return false
			end
		else
			K.endAllMatches({ P })
			m2 = H.obby({ P }, "Easy", P)
		end
		if not m2 then
			T.fail("(setup) pay same: no second match")
			return false
		end
		T.check(m1.Seed == SEEDS.Easy and m2.Seed == SEEDS.Easy, "(setup) pay same: both matches were built from the one fixed layout seed", tostring(m1.Seed) .. " / " .. tostring(m2.Seed))
		quiet = H.payMatch(m2, { P }, { "ob.solo.easy.again" }, got, quiet)
		H.payTotals("ob.solo.easy", P, profile0, stored0, H.payOf(P, spy0), got)
		advance(0.7)
		local m3
		if byRestart then
			H.pick(P, "Medium", "Restart")
			m3 = H.newMatch(P, m2, 1)
			if not T.check(m3 ~= nil and m3.DifficultyId == "Medium", "pay same: the next level goes through the restart") then
				return false
			end
		else
			K.endAllMatches({ P })
			m3 = H.obby({ P }, "Medium", P)
		end
		if not m3 then
			T.fail("(setup) pay same: no match on the next level")
			return false
		end
		H.payMatch(m3, { P }, { "ob.solo.medium.next" }, got, quiet)
		K.endAllMatches({ P })
		-- a party of two
		local L = add(H.playerId("PayLeadObby", 995112, 0))
		local M = add(H.playerId("PayMateObby", 995113, 0))
		local pL, sL, pM, sM = H.profileOf(L), H.storedOf(L), H.profileOf(M), H.storedOf(M)
		local mA = H.obby({ L, M }, "Easy", L)
		if not mA then
			T.fail("(setup) pay same: no party match")
			return false
		end
		local spyA = #H.spy.list
		local scratch = {}
		local quietP = H.payMatch(mA, { L, M }, { "ob.party2.easy.first.leader", "ob.party2.easy.first.member" }, scratch)
		advance(0.7)
		local mB
		if byRestart then
			H.pick(L, "Easy", "Restart")
			advance(0.2)
			H.pick(M, "Easy", "Stay")
			mB = H.newMatch(L, mA)
			if not T.check(mB ~= nil and H.matchOf(M) == mB, "pay same: the party's second match goes through the restart (the leader's tap, the member's ack)") then
				return false
			end
		else
			K.endAllMatches({ L, M })
			mB = H.obby({ L, M }, "Easy", L)
		end
		if not mB then
			T.fail("(setup) pay same: no second party match")
			return false
		end
		H.payMatch(mB, { L, M }, { "ob.party2.easy.again.leader", "ob.party2.easy.again.member" }, got, quietP)
		H.payTotals("ob.party2.easy.leader", L, pL, sL, H.payOf(L, spyA), got)
		H.payTotals("ob.party2.easy.member", M, pM, sM, H.payOf(M, spyA), got)
		K.endAllMatches({ L, M })
		cb.GenerateLayout = realLayout
		return true, byRestart
	end

	S.hc_i2_pay_same = H.scenario("hc_i2_pay_same", function(add)
		local got = {}
		local okD, dungeon = X.payDungeon(add, got)
		H.settle()
		local okO, obby = false, false
		if okD then
			okO, obby = X.payObby(add, got)
		end
		H.payPath = (dungeon and obby) and "restart" or ((dungeon or obby) and "mixed" or "pad")
		T.info("*I2.PATH = " .. H.payPath .. " (the second run of every case: dungeon " .. (dungeon and "restart" or "pad") .. ", obby " .. (obby and "restart" or "pad") .. ")")
		if not (okD and okO) then
			T.fail("pay same: the cases did not all run, nothing was compared")
			return
		end
		if next(PAY_RECORD) == nil then
			H.dump("I2.PAY_RECORD", got)
			T.fail("pay same: no record yet (PAY_RECORD is empty: the lines above are what a fresh run pays on this checkout)")
			return
		end
		-- the comparison, on a copy the switch may tamper with
		local want = {}
		for k, v in pairs(PAY_RECORD) do
			want[k] = v
		end
		local tamper = H.tamper()
		if tamper and not tamper:find("^kept%.") then
			if want[tamper] == nil then
				T.fail("pay same: " .. TAMPER_VAR .. " names no key of the record", tamper)
			else
				want[tamper] = want[tamper] + 1
				T.info("*I2.TAMPER: the record's copy holds " .. tamper .. " + 1 for this run (" .. TAMPER_VAR .. ")")
			end
		end
		local bad = H.recordDiff(want, got)
		T.check(#bad == 0, "pay same: every case pays what a fresh run paid on the base (the record), each number once", table.concat(bad, "; "))
		-- the comparison can fail (every run): one number + 1 is reported, alone, by its key
		local probe, key = {}, nil
		for k, v in pairs(PAY_RECORD) do
			probe[k] = v
			if key == nil or k < key then
				key = k
			end
		end
		probe[key] = probe[key] + 1
		local found = H.recordDiff(probe, PAY_RECORD)
		T.check(#found == 1 and found[1]:find(key, 1, true) == 1, "pay same: (the comparison can fail) one number + 1 in a copy of the record is reported, alone, by its key", table.concat(found, "; "))
	end)

	S.hc_i2_pay_path = H.scenario("hc_i2_pay_path", function(add)
		T.check(H.payPath == nil or H.payPath == "restart", "pay path: hc_i2_pay_same's second runs went through the restart, not the pad", tostring(H.payPath))
		-- the restart is there, and it is what starts the second run: one solo run, one solo match
		local P = add(H.player("PayPath", 2))
		local run = H.cleared({ P }, 3, "exit")
		if run then
			advance(1.6)
			local ok, why = H.ask(P, "Again", run.Id)
			local run2 = H.St().runOf[P]
			T.check(why ~= "junk", "pay path: the dungeon's \"Again\" is an action of DungeonRequest (not junk)", tostring(why))
			T.check(ok == true and run2 ~= nil and run2 ~= run, "pay path: \"Again\" starts the second run with no pad step in between", tostring(why))
			H.settle()
		end
		T.check(type(H.MSv().Restart) == "function", "pay path: the obby has MatchService.Restart")
		local m, _, e = H.won({ P }, "Easy", P)
		if m then
			H.at(e + 1)
			H.pick(P, "Easy", "Restart")
			local m2 = H.newMatch(P, m, 1)
			T.check(m2 ~= nil and m.CleanedUp == true, "pay path: ObbyPick(level, \"Restart\") starts the second match with no pad step in between")
		end
	end)

	S.hc_i2_kept_bytes = H.scenario("hc_i2_kept_bytes", function()
		if next(KEPT_BYTES) == nil then
			for i, row in ipairs(KEPT_BLOCKS) do
				local text, why = H.blockOf(row)
				T.info("*I2.KEPT_BYTES [" .. i .. "] = { " .. (text and (#text .. ", " .. H.adler32(text)) or ("nil --[[ " .. tostring(why) .. " ]]")) .. " }, -- " .. row[1] .. ": " .. row[2])
			end
			T.fail("kept bytes: no byte record yet for the " .. #KEPT_BLOCKS .. " blocks that must keep their bytes")
			return
		end
		local tamper = H.tamper()
		local n = tamper and tonumber(tamper:match("^kept%.(%d+)$")) or nil
		if tamper and tamper:find("^kept%.") and not (n and KEPT_BYTES[n]) then
			T.fail("kept bytes: " .. TAMPER_VAR .. " names no row of the record", tamper)
		end
		if n and KEPT_BYTES[n] then
			T.info("*I2.TAMPER: row " .. n .. " of the byte record is read with its length + 1 for this run (" .. TAMPER_VAR .. ")")
		end
		T.eq(#KEPT_BYTES, #KEPT_BLOCKS, "kept bytes: one recorded row a block")
		for i, row in ipairs(KEPT_BLOCKS) do
			local text, why = H.blockOf(row)
			local want = KEPT_BYTES[i] or {}
			local length = (want[1] or -1) + ((n == i) and 1 or 0)
			T.check(text ~= nil and #text == length and H.adler32(text) == want[2], "kept bytes: [" .. i .. "] " .. row[1] .. " '" .. row[2] .. "' is the base's text",
				text and fmt("%d B, sum %d (the record: %s B, sum %s)", #text, H.adler32(text), tostring(length), tostring(want[2])) or tostring(why))
		end
		-- the pin can fail (every run): one more byte in a pinned block changes its length and its sum
		local text = H.blockOf(KEPT_BLOCKS[2])
		T.check(text ~= nil and #(text .. " ") ~= KEPT_BYTES[2][1] and H.adler32(text .. " ") ~= KEPT_BYTES[2][2], "kept bytes: (the pin can fail) one more byte in Dg.payRoom fails its pin")
		-- and the remote list is the base's list (a comment may change, a value never)
		local remotes = H.blockOf(KEPT_BLOCKS[#KEPT_BLOCKS])
		T.check(remotes ~= nil and remotes:find("\"DungeonRequest\",", 1, true) ~= nil and remotes:find("\"ObbyPick\",", 1, true) ~= nil and remotes:find("--", 1, true) == nil,
			"kept bytes: the Config.Remotes row is read without its comments and holds the two remotes the stage speaks on")
	end)

	return S
end

-- the cards stage owns the client checks (tools/smoke_hc_cards.lua); this file has none
local function clientScenarios()
	return {}
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
