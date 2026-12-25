-- smoke_hc_cards_srv.lua: the held-calls lane `hc-cards`, item I2, SERVER stage (the win cards' "Leave / Again / Next
-- floor" and "Play again / Try <next>"; built on the sister branch hc-cards-srv; the lane note:
-- .superpowers/held-calls/evidence/cards/lane_note_I2.md, revision 4, sections 4 to 11). Both worlds load this file
-- (ARGS.context picks the half); registered on its own hc(...) line in tools/smoke.py.
--
-- The twenty-two server checks of the note's section 11 [r3] and its one client check. On the base (held-calls
-- e0e040b0) nineteen server checks and the client check are red and three server checks are green by design, each of
-- the three with a logged red proof:
--   hc_i2_dungeon_next     "Next" / "Again" on DungeonRequest: the birth Open, the For Open, Go, Off, the run that
--                          starts; a party through the wait (the treasure entry, the exits, then the tap), V4's leavers
--   hc_i2_exploits         X5 to X12, X23, X31 to X33: every refusal beside its positive control; [fix round 1] a lost
--                          run ("Wipe", "Timeout": no record) and a stranger's tap
--   hc_i2_restart_timing   X4, X26 (with the wait's bound), X30, X32, W13: when a run may start, and never two runs;
--                          [fix round 1] 6.1's decline edges (OPEN and PENDING -> DEAD on the leader's "Stay" false)
--   hc_i2_unlucky          X10, X11, X15, X17, X18, X22: who is left out, with which one toast; [fix round 1] R4.1 /
--                          R4.3 (a leader in a join queue: [r4] row 6), (a) the leader leaves in the 3 s (6.1 PENDING),
--                          (b) to (e): a member who acked and then left, made plans of their own, or is refused;
--                          [fix round 2] (e) in every case: each member left out keeps the ended run's rewards and
--                          nothing more (from its end), holds no pocket and has a run (or their own plan) at once
--   hc_i2_pay_same         GREEN ON THE BASE: a second run pays what a fresh run pays, exactly once (PAY_RECORD, made on
--                          e0e040b0 record-first with r3's setup; its red proof: NC_HC_I2_TAMPER=<case.key>)
--   hc_i2_pay_path         the second run of hc_i2_pay_same went through the restart, not the pad
--   hc_i2_seed_fresh       a restarted run shares no chest roll with the run it restarts (D11): its real chest inputs
--                          (run.ChestIn, lane hc-chest) and the public seeds' spacing
--   hc_i2_staggered        X1 to X3 [r3]: the leader at the clear keeps the lead (D4); the window opens at the last exit
--   hc_i2_ack              X13 to X16, X24, X27 to X29, X31: the ack, the decline, their windows (OPEN and PENDING)
--   hc_i2_begin_fail       X19 to X21: a start that fails leaves no party behind
--   hc_i2_messages         X34, O18, W8: the four Restart payloads (the birth Open, the For Open, Go, Off), `In`, the
--                          obby's new fields, `Lead` per player (D23)
--   hc_i2_obby_again       ObbyPick(level, "Restart"): play again, try the next level, the finish guard (O12)
--   hc_i2_obby_solo_note   (lane hc-obbypay, the owner 2026-12-22) a player alone in the match waits the party's 3.5 s
--                          note too: the server's start moment, the same count, Leave / a disconnect in it, a late tap
--   hc_i2_obby_again_pay   (lane hc-obbypay2, owner decision 53) the win bonus by how the match was started: the pad and
--                          "Try <next>" 10 / 20 / 35 / 60 / 100, "Play again" 0 / 5 / 20 / 45 / 85, the coins the same
--   hc_i2_obby_exploits    O1 to O5, O13, O14, O17
--   hc_i2_obby_unlucky     O6 to O9, O16, W17's obby hooks
--   hc_i2_obby_step        O6, O10, O15: one real frame between the cleanup and the new match (O11 is T5 now)
--   hc_i2_handoff          match.LeaderUserId: the pad's first player, a solo player, nil without the argument
--   hc_i2_solo_only        X35, O19: the RestartParty switches, both settings
--   hc_i2_pad_kept         GREEN ON THE BASE: the pad keeps its 30 stud range test (X25; red proof: a mutation run)
--   hc_i2_kept_bytes       GREEN ON THE BASE: the payers the stage must not edit keep their bytes (KEPT_BYTES), and
--                          Dg.onRoomEnd / Dg.enterTreasure are the base's with their one line out (red proof:
--                          NC_HC_I2_TAMPER=kept.<n> / kept.onRoomEnd / kept.enterTreasure)
--   hc_i2_wait             W1 to W17 [r3]: the "waiting for your party" state (D20), W17's dungeon hooks
--   hc_i2_tutorial         T0 to T5 [r3]: no restart for a player whose tutorial is not done (D21)
--   hc_i2_leader_rule      L1, L2 [r3]: the leader rule in one place (D4, D23)
--   hc_i2_cards_replay     (client world, in the same smoke.py call; the I2 cards stage, replacing hc_i2_today_client)
--                          the server run's traffic replayed into the client with the cards: the same players, warm-up
--                          and control; outside the row the texts are the control's, each player's row is the one their
--                          messages call for, the only sends are the CL4 acks (once per record)
-- Every player the factory makes has the tutorial done (the note, section 9 step 1: SetTutorial Step 99 + Reload,
-- asserted); `fresh` opts out. White-box reads (tests only): DungeonService.St / .Dg, the record tables
-- St.restarts / St.restartOf (fields Run, Phase, Leader, Members, Used, EndedAt, StartAt), match.LeaderUserId /
-- match.Restart, the hooks Dg.restartBirth / restartRunEnd / restartLeave / restartBind / restartTick /
-- restartShutdown, Dg.restartLeader / tutorialDone, MatchService.RestartLeader / TutorialDone / TutorialOverride /
-- RestartEnded / RestartTick / RestartDetach, PortalService.LaunchLeader (the obby's hooks, W17).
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

	-- (the note, section 9 step 1 [r3]) the tutorial done, the tools' own way (smoke_bug2_tutset.lua 92-94; Step 99 is
	-- past every step, so the track resumes no chapter), asserted: without it D21 refuses every restart for the wrong
	-- reason. One-way (F26): a player who had it is set back only by H.tutorialBack
	function H.tutorialDone(p)
		H.DS().SetTutorial(p, { Step = 99, Done = true, Gifted = true })
		H.TSv().Reload(p)
		advance(0.3)
		local st = H.TSv().GetState(p)
		return T.check(type(st) == "table" and st.Done == true, "(setup) " .. p.Name .. ": the tutorial is done (SetTutorial Step 99 + Reload)", type(st) == "table" and ("Done " .. tostring(st.Done) .. ", step " .. tostring(st.Id)) or "no state")
	end
	-- (T1's written set-back, F26) a done player back on the tutorial: step 20 "ring" (RingWon, which a test player with
	-- Ring Best 0 does not meet); asserted: not done, on "ring", no chapter reward slipped in. Never step 17 "dungeon"
	-- (it eases a solo run's room 1)
	function H.tutorialBack(p)
		local tokens0 = H.DS().GetTokens(p)
		H.DS().SetTutorial(p, { Step = 20, Done = true, Gifted = true })
		H.TSv().Reload(p)
		advance(0.3)
		local st = H.TSv().GetState(p)
		return T.check(type(st) == "table" and st.Done == false and st.Id == "ring" and H.DS().GetTokens(p) == tokens0,
			"(setup) " .. p.Name .. ": set back on the tutorial (step \"ring\", not done, Tokens unchanged)",
			type(st) == "table" and ("Done " .. tostring(st.Done) .. ", step " .. tostring(st.Id) .. ", tokens " .. tostring(tokens0) .. " -> " .. tostring(H.DS().GetTokens(p))) or "no state")
	end

	-- a player with three level 5 pets on team 1; `best` = the dungeon floors already cleared; the tutorial done unless
	-- `fresh` (a player who never had Done = true: T5's newcomer)
	function H.playerId(name, userId, best, fresh)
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
		if fresh then
			local st = H.TSv().GetState(p)
			T.check(type(st) == "table" and st.Done == false, "(setup) " .. name .. ": a fresh player, the tutorial not done", type(st) == "table" and tostring(st.Done) or "no state")
		else
			H.tutorialDone(p)
		end
		return p
	end
	function H.player(name, best, fresh)
		H.seq = H.seq + 1
		return H.playerId(name .. H.seq, 993000 + H.seq, best, fresh)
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
	-- [fix round 1] the test of H.untouched without its check: nil, or what moved (W12 sums it over a loop of taps)
	function H.untouchedWhy(players, snap)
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
		return bad
	end
	function H.untouched(label, players, snap)
		local bad = H.untouchedWhy(players, snap)
		return T.check(bad == nil, label .. ": nothing starts, no reward moves, one activity a player", bad)
	end
	-- [fix round 1, review F6 (e)] nobody is stuck in a pocket: every busy pocket belongs to a run that exists
	function H.pocketsOwned()
		for i in pairs(H.St().pocketBusy) do
			local owned = false
			for _, run in pairs(H.St().runs) do
				if run.PocketIndex == i then
					owned = true
				end
			end
			if not owned then
				return false, "pocket " .. tostring(i) .. " is busy with no run"
			end
		end
		return true
	end
	-- [fix round 1, review F6 (b)] the messages sent to user `uid` alone after `mark`, on every remote (a FireAllClients
	-- is not counted)
	function H.sentTo(uid, mark)
		local n = 0
		for i = (mark or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind ~= "server" and e.kind ~= "all" and e.userId == uid then
				n = n + 1
			end
		end
		return n
	end
	-- [fix round 2] the money half of H.untouched, player by player: no payer call for them and no profile number moved
	-- since `snap` (for a player whose run or match changed by their own choice, or by design: H.untouched would count
	-- that change). nil, or what moved
	function H.unpaidWhy(players, snap)
		for _, p in ipairs(players) do
			local row = snap.rows[p]
			local calls, last = 0, nil
			for i = snap.spies + 1, #H.spy.list do
				if H.spy.list[i].uid == p.UserId then
					calls = calls + 1
					last = H.spy.list[i].fn
				end
			end
			if not row then
				return p.Name .. ": not in the snapshot"
			elseif calls ~= 0 then
				return p.Name .. fmt(": %d payer calls (the last: %s)", calls, tostring(last))
			elseif p.Parent and H.numbers(p) ~= row.text then
				return p.Name .. ": " .. row.text .. " -> " .. H.numbers(p)
			end
		end
		return nil
	end
	function H.unpaid(label, players, snap)
		local bad = H.unpaidWhy(players, snap)
		return T.check(bad == nil, label .. ": no payer call for them, no profile number moves", bad)
	end
	-- [fix round 1, review F6 (e)] a member the restart `r` left out: not in it, keeps the ended run's rewards and nothing
	-- more (the untouched triple from `snap`, taken after the ended run's last payout), no pocket held by nobody.
	-- [fix round 2] `fromEnd` (optional): a snapshot taken at the ended run's end, for a case whose `snap` comes after the
	-- member's own step (their own party, queue, run or match): the money half from the ended run's end too
	function H.leftOut(label, p, r, snap, fromEnd)
		T.check(r ~= nil and r.Members[p.UserId] == nil and H.St().runOf[p] ~= r, label .. ": not in the restarted run")
		H.untouched(label .. " (the member left out)", { p }, snap)
		if fromEnd then
			H.unpaid(label .. " (the member left out, from the ended run's end)", { p }, fromEnd)
		end
		local okP, whyP = H.pocketsOwned()
		T.check(okP, label .. ": every busy pocket belongs to a run (nobody stuck in a pocket)", whyP)
	end
	-- [fix round 2, review F6 (e)] a member left out by a restart that started nothing (the leader refused or gone):
	-- the money half from the ended run's end (`fromEnd`), not bound, no pocket held by nobody, and a run of their own
	-- at once (a solo floor 1 from the pad). `accepted`: the leader's tap was taken (a record lived; false on the base,
	-- where the last line is then red on its own). Returns that run
	function H.freeAfter(label, p, fromEnd, accepted)
		H.unpaid(label .. " (the member left out, from the ended run's end)", { p }, fromEnd)
		local okP, whyP = H.pocketsOwned()
		T.check(not H.bound(p) and okP, label .. ": the member left out is not bound; every busy pocket belongs to a run", whyP)
		local own, why = H.floorRun({ p }, 1)
		T.check(accepted == true and own ~= nil and H.St().runOf[p] == own, label .. ": ... and the member left out starts a run of their own at once", tostring(why))
		return own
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
	-- step (the run is finished at once). Returns the ended run, the log mark before its End, the End's time, and [r3]
	-- the log mark before the treasure entry (the record's birth Open comes there, D20)
	function H.cleared(players, floorIndex, how)
		local run, why = H.floorRun(players, floorIndex)
		if not run then
			T.fail("(setup) no run on floor " .. tostring(floorIndex), tostring(why))
			return nil
		end
		local markT = H.mark()
		H.toTreasure(run)
		local mark = H.mark()
		if how == "exit" then
			for i = #players, 1, -1 do
				H.DGS().Quit(players[i])
			end
		else
			H.DGS().Dg.endRun(run, true, "Cleared")
		end
		return run, mark, H.now(), markT
	end
	-- the record's phase ("Wait" / "Open" / "Pending"), or nil when there is none
	function H.phase(id)
		local rec = H.record(id)
		return type(rec) == "table" and rec.Phase or nil
	end
	-- `p` walks out of the treasure room through the Exit prompt
	function H.out(p)
		return H.DGS().Quit(p)
	end
	-- the "Restart" messages of every kind `p` got for record `id` after `mark`, as one line ("Open", "For", "Go", "Off")
	function H.kinds(p, mark, id)
		local out = {}
		for _, e in ipairs(H.restart(p, nil, mark, id)) do
			local pl = e.payload
			out[#out + 1] = (pl.Open == true and (pl.For ~= nil and "For" or "Open")) or (pl.Go == true and "Go") or (pl.Off == true and "Off") or "?"
		end
		return table.concat(out, ",")
	end
	-- a hook of the restart, swapped for one that raises (W17); returns the function that puts it back (the scenario's
	-- undo list puts it back too, whatever fails), or nil when the hook is not there (asserted: red on the base)
	function H.raising(tbl, key, label)
		if not T.check(type(tbl) == "table" and type(tbl[key]) == "function", label .. ": the hook " .. key .. " exists") then
			return nil
		end
		local real = tbl[key]
		H.swap(tbl, key, function()
			error("hc_i2 W17: " .. key .. " raises on purpose")
		end)
		return function()
			tbl[key] = real
		end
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
	function H.has(list, v)
		for _, x in ipairs(list) do
			if x == v then
				return true
			end
		end
		return false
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
		local up = opts and opts.finish or players
		if up ~= players then
			for _, p in ipairs(players) do
				if not H.has(up, p) then
					K.DS().Damage(p, 999, "Other", { IgnoreIFrames = true })
				end
			end
			advance(0.5)
		end
		for _, p in ipairs(up) do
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
		local run, mark, e, markT = H.cleared({ L }, 3, "timer")
		if not run then
			return
		end
		local id = run.Id
		advance(0.1)
		-- [r3] the birth at the treasure entry (an Open without For), then the For Open in the End's own step, after it
		local born = H.restart(L, "Open", markT, id)
		local birth = born[1] and born[1].payload or {}
		T.check(#born >= 1 and born[1].time < e - 1e-6 and birth.Role == "Solo" and birth.Floor == 3 and birth.Next == 4 and birth.For == nil,
			"dungeon next: the treasure entry births the record: an Open without For ({ Id, Open, Role = Solo, Floor = 3, Next = 4 }) before the End", H.show(birth))
		local open = H.lastRestart(L, "Open", mark) or {}
		T.check(open.Id == id and open.Open == true and open.Role == "Solo" and open.Floor == 3 and open.Next == 4 and open.For == WINDOW,
			"dungeon next: the run's end opens the window: { Id, Open, Role = Solo, Floor = 3, Next = 4, For = 30 }", H.show(open))
		T.eq(H.kinds(L, markT, id), "Open,For", "dungeon next: the solo player's Restart messages so far: the birth Open, then the For Open")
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
		local runP, markP, eP, markPT = H.cleared({ L, M }, 3, "timer")
		if not runP then
			return
		end
		advance(0.1)
		local bL, bM = (H.restart(L, "Open", markPT, runP.Id)[1] or {}).payload or {}, (H.restart(M, "Open", markPT, runP.Id)[1] or {}).payload or {}
		T.check(bL.Role == "Leader" and bL.For == nil and bL.Next == 4 and bM.Role == "Member" and bM.For == nil and bM.Next == nil,
			"dungeon next: a party's birth Opens at the treasure entry: Leader with Next, Member without, neither with For", H.show(bL) .. " / " .. H.show(bM))
		local oL, oM = H.lastRestart(L, "Open", markP) or {}, H.lastRestart(M, "Open", markP) or {}
		T.check(oL.Role == "Leader" and oL.Next == 4 and oL.For == WINDOW and oM.Role == "Member" and oM.Next == nil and oM.Floor == 3 and oM.Id == runP.Id and oM.For == WINDOW,
			"dungeon next: a party's window (the timer path): the leader's For Open says Leader and Next, the member's says Member and no Next", H.show(oL) .. " / " .. H.show(oM))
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
		H.settle()
		-- 4. [r3] a party through the wait: the treasure entry, the exits (the leader at the clear first), then the tap.
		-- V4's leavers in r3's form: O left before the treasure room (out, never told); M walked out of the treasure room
		-- and acked (in); N walked out last and never acked (out, one Off)
		local N = add(H.player("NextThird", 0))
		local O = add(H.player("NextGone", 0))
		advance(1.6)
		local runW = H.floorRun({ L, M, N, O }, 3)
		if not runW then
			T.fail("(setup) dungeon next: no party run of four")
			return
		end
		local markW = H.mark()
		for room = 1, 3 do
			H.roomEnds(runW, room)
		end
		H.out(O) -- before the clear
		advance(0.2)
		H.roomEnds(runW, 4)
		H.DGS().Dg.enterTreasure(runW)
		advance(0.1)
		local wL, wM, wN = H.lastRestart(L, "Open", markW, runW.Id) or {}, H.lastRestart(M, "Open", markW, runW.Id) or {}, H.lastRestart(N, "Open", markW, runW.Id) or {}
		T.check(wL.Role == "Leader" and wL.For == nil and wL.Next == 4 and wM.Role == "Member" and wM.For == nil and wN.Role == "Member" and wN.For == nil and H.phase(runW.Id) == "Wait",
			"dungeon next: the treasure entry births the record in WAIT: an Open without For to the leader at the clear and to each member inside", H.show(wL) .. " / " .. H.show(wM) .. " / " .. H.show(wN))
		T.eq(#H.restart(O, nil, markW), 0, "dungeon next V4: the member who left before the treasure room gets no Restart message")
		H.out(L) -- the leader at the clear walks out first
		advance(0.2)
		local snapW = H.snapshot({ L, M, N })
		local okW, whyW = H.ask(L, "Next", runW.Id)
		T.check(okW == false and whyW == "Waiting for the party" and H.phase(runW.Id) == "Wait", "dungeon next: the leader's tap while the party is still inside is refused \"Waiting for the party\"; the record still waits", tostring(whyW))
		H.untouched("dungeon next (the tap in the wait)", { L, M, N }, snapW)
		H.out(M)
		advance(1.0)
		local markF = H.mark()
		H.out(N) -- the last one inside: the run ends, the window opens
		local eW = H.now()
		local fL, fM, fN = H.lastRestart(L, "Open", markF, runW.Id) or {}, H.lastRestart(M, "Open", markF, runW.Id) or {}, H.lastRestart(N, "Open", markF, runW.Id) or {}
		T.check(fL.For == WINDOW and fM.For == WINDOW and fN.For == WINDOW and fL.Role == "Leader" and H.phase(runW.Id) == "Open", "dungeon next: the last exit opens the window: the For Open (For = 30) to all three, in that step",
			H.show(fL) .. " / " .. H.show(fM) .. " / " .. H.show(fN))
		H.at(eW + 1)
		local markG2 = H.mark()
		local a = H.now()
		local okG, whyG = H.ask(L, "Next", runW.Id)
		local gM2, gN2 = H.lastRestart(M, "Go", markG2, runW.Id) or {}, H.lastRestart(N, "Go", markG2, runW.Id) or {}
		T.check(okG == true and gM2.In == NOTE and gN2.In == NOTE and gM2.Floor == 4 and gN2.Floor == 4, "dungeon next: after the last exit the leader's tap is accepted; the Go reaches both members who walked out (floor 4, In = 3)",
			tostring(whyG) .. " " .. H.show(gM2) .. " / " .. H.show(gN2))
		advance(0.2)
		local ackW = H.now()
		H.ask(M, "Stay", true, runW.Id) -- N never acks
		local rW = H.started(L, a, ackW)
		T.check(rW ~= nil and rW.Floor == 4 and H.St().runOf[M] == rW and #rW.Order == 2, "dungeon next V4: the member who walked out of the treasure room and acked is in the new run on floor 4")
		T.check(rW ~= nil and H.St().runOf[N] == nil and not H.bound(N) and #H.restart(N, "Off", markG2, runW.Id) == 1 and #H.toasts(N, markG2) == 0, "dungeon next V4: the member who walked out and never acked is out: one Off, no toast")
		T.check(rW ~= nil and H.St().runOf[O] == nil and #H.restart(O, nil, markW) == 0, "dungeon next V4: the member who left before the treasure room is not in it and was never told")
		local okW2, whyW2 = H.oneActivity({ L, M, N, O })
		T.check(okW2, "dungeon next: one activity a player (the four)", whyW2)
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
		local snap0 = H.snapshot({ L }) -- [fix round 1, review F10] what the second request alone may move: nothing
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok1 == true and ok2 == false and why2 == "Starting", "exploits X6: \"Again\" and \"Next\" in one frame: the first is accepted, the second refused \"Starting\"", tostring(why1) .. " / " .. tostring(why2))
		H.untouched("exploits X6 (the second request, \"Starting\")", { L }, snap0)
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
		-- [fix round 1, review F10] the shutdown let the ended run go (its rewards were paid at its End): from here nothing moves
		local snapC = H.snapshot({ L })
		H.at(eC + RETURN + 1.5)
		T.check(okC == true and H.St().runOf[L] == nil and H.runCount() == 0, "exploits X12: a shutdown while a restart is pending: nothing starts", tostring(whyC))
		H.untouched("exploits X12 (a shutdown while pending)", { L }, snapC)
	end

	-- X12 [r3, critic 11]: SetClosing (no Shutdown) while the record waits, then the last member walks out: the run's
	-- end opens nothing; the control (closing off) gets the For. Then a Shutdown while the record waits
	function X.closingWait(add, L)
		local M = add(H.player("NextCloseMate", 0))
		for pass = 1, 2 do
			advance(1.6)
			local run = H.floorRun({ L, M }, 3)
			if not run then
				T.fail("(setup) X12: no run")
				return
			end
			local markT = H.mark()
			H.toTreasure(run)
			H.out(L)
			advance(0.2)
			local waiting = H.phase(run.Id) == "Wait"
			if pass == 2 then
				H.DGS().SetClosing(true)
			end
			local markE = H.mark()
			H.out(M) -- the last one inside
			advance(0.2)
			if pass == 1 then
				local f = H.lastRestart(L, "Open", markE, run.Id) or {}
				T.check(waiting and f.For == WINDOW and (H.lastRestart(M, "Open", markE, run.Id) or {}).For == WINDOW and H.phase(run.Id) == "Open",
					"exploits X12 (control): closing off, the last exit opens the window (the For arrives)", H.kinds(L, markT, run.Id))
			else
				H.DGS().SetClosing(false)
				T.check(waiting and H.record(run.Id) == nil and #H.restart(L, "Open", markE, run.Id) == 0 and #H.restart(M, "Open", markE, run.Id) == 0
					and #H.restart(L, "Off", markE, run.Id) == 1 and #H.restart(M, "Off", markE, run.Id) == 1,
					"exploits X12: SetClosing while the record waits, then the last exit: the run's end opens nothing (no For), one Off each", H.kinds(L, markT, run.Id) .. " / " .. H.kinds(M, markT, run.Id))
				advance(1.6)
				local snap = H.snapshot({ L, M })
				local ok, why = H.ask(L, "Again", run.Id)
				T.check(ok == false and why == OVER, "exploits X12: ... and the leader's tap afterwards: \"The run is over\"", tostring(why))
				H.untouched("exploits X12 (closing in the wait)", { L, M }, snap)
			end
			H.settle()
		end
		-- a Shutdown while the record waits: dead, one Off each, nothing starts
		advance(1.6)
		local runS = H.floorRun({ L, M }, 3)
		if not runS then
			T.fail("(setup) X12: no run for the shutdown")
			return
		end
		local markS = H.mark()
		H.toTreasure(runS)
		local waitingS = H.phase(runS.Id) == "Wait"
		local markD = H.mark()
		H.DGS().Shutdown()
		H.DGS().SetClosing(false)
		advance(0.5)
		T.check(waitingS and H.record(runS.Id) == nil and #H.restart(L, "Off", markD, runS.Id) == 1 and #H.restart(M, "Off", markD, runS.Id) == 1 and #H.restart(L, "Open", markD, runS.Id) == 0,
			"exploits X12: a Shutdown while the record waits: dead, one Off each, never a For", H.kinds(L, markS, runS.Id))
		advance(1.6)
		local snapS = H.snapshot({ L, M })
		local okS, whyS = H.ask(L, "Again", runS.Id)
		T.check(okS == false and whyS == OVER and H.runCount() == 0, "exploits X12: ... nothing starts afterwards (\"The run is over\")", tostring(whyS))
		H.untouched("exploits X12 (a shutdown in the wait)", { L, M }, snapS)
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

	-- X5 [r3]: a run that ends "Error" after the clear: once in the walk to the boss room's door (no record was ever
	-- born), once in the treasure room (the WAIT record dies: one Off to each member, never a For)
	function X.errorEnd(add, L)
		local M = add(H.player("NextErrMate", 0))
		advance(1.6)
		local run = H.floorRun({ L, M }, 3)
		if not run then
			T.fail("(setup) X5: no run")
			return
		end
		local mark = H.mark()
		for room = 1, 4 do
			H.roomEnds(run, room)
		end
		H.DGS().Dg.endRun(run, false, "Error") -- the watchdog's end, in the walk to the treasure room's door
		advance(RETURN + 0.5)
		T.check(run.Cleared == true and run.EndReason == "Error" and run.State == "Ending", "(setup) X5: the floor was cleared, then the run ended \"Error\" before the treasure room")
		T.check(#H.restart(L, nil, mark) == 0 and #H.restart(M, nil, mark) == 0 and H.record(run.Id) == nil, "exploits X5: before the treasure room no record was born: no Restart message to anybody")
		local snap = H.snapshot({ L, M })
		local ok, why = H.ask(L, "Again", run.Id)
		T.check(ok == false and why == OVER, "exploits X5: ... and \"Again\" for it is refused \"The run is over\"", tostring(why))
		H.untouched("exploits X5 (before the treasure)", { L, M }, snap)
		-- in the treasure room: the control first (the record is born), then the Error end
		advance(1.6)
		local run2 = H.floorRun({ L, M }, 3)
		if not run2 then
			T.fail("(setup) X5: no second run")
			return
		end
		local markT = H.mark()
		H.toTreasure(run2)
		local born = H.phase(run2.Id) == "Wait" and #H.restart(L, "Open", markT, run2.Id) == 1 and #H.restart(M, "Open", markT, run2.Id) == 1
		T.check(born, "exploits X5 (control): the treasure entry births the record (a birth Open to each member)")
		local markE = H.mark()
		H.DGS().Dg.endRun(run2, false, "Error")
		advance(RETURN + 0.5)
		T.check(run2.EndReason == "Error", "(setup) X5: the run ended \"Error\" in the treasure room", tostring(run2.EndReason))
		T.check(H.record(run2.Id) == nil and #H.restart(L, "Off", markE, run2.Id) == 1 and #H.restart(M, "Off", markE, run2.Id) == 1 and #H.restart(L, "Open", markE, run2.Id) == 0 and #H.restart(M, "Open", markE, run2.Id) == 0,
			"exploits X5: in the treasure room the WAIT record dies with the Error end: one Off to each member, never a For", H.kinds(L, markT, run2.Id) .. " / " .. H.kinds(M, markT, run2.Id))
		T.check(#H.toasts(L, markE) == 0 and #H.toasts(M, markE) == 0, "exploits X5: ... and no toast to anybody (4.5: a record that dies in the wait)", table.concat(H.toasts(L, markE), " | "))
		local snap2 = H.snapshot({ L, M })
		local ok2, why2 = H.ask(L, "Again", run2.Id)
		T.check(ok2 == false and why2 == OVER, "exploits X5: ... and \"Again\" for it is refused \"The run is over\"", tostring(why2))
		H.untouched("exploits X5 (in the treasure)", { L, M }, snap2)
	end

	-- [fix round 1, review F8, PLAN "Next after a lost run"; lane note 6.1 "no record ever after Wipe or Timeout"] a run
	-- lost in room 4 ("Wipe") and a run out of time in room 2 ("Timeout") never reach the treasure room: no record, no
	-- Restart message to anybody; the leader's "Next" and "Again" with that run's id are refused "The run is over" and
	-- move nothing. The control first: the same party clears the floor, and the leader's tap is accepted
	function X.lostRun(add, L)
		local St = H.St()
		local M = add(H.player("NextLostMate", 0))
		advance(1.6)
		local run0 = H.cleared({ L, M }, 3, "exit")
		if not run0 then
			return
		end
		advance(1.6)
		local a0 = H.now()
		local ok0, why0 = H.ask(L, "Again", run0.Id)
		T.check(ok0 == true, "exploits (lost run) (control): after a cleared floor the leader's \"Again\" is accepted", tostring(why0))
		H.at(a0 + NOTE + GRACE + LOOP + 0.2)
		H.settle()
		for _, case in ipairs({ { "Wipe", 4 }, { "Timeout", 2 } }) do
			local reason, room = case[1], case[2]
			local label = "exploits (lost run, \"" .. reason .. "\" in room " .. room .. ")"
			advance(1.6)
			local run = H.floorRun({ L, M }, 3)
			if not run then
				T.fail("(setup) " .. label .. ": no run")
				return
			end
			local mark = H.mark()
			for r = 1, room - 1 do
				H.roomEnds(run, r)
			end
			run.Room = room
			run.State = "Fight"
			run.Battle = nil
			H.DGS().Dg.onRoomEnd(run, { Reason = reason, Duration = 30, Fighters = H.live(run), Damage = {}, Hp = { [2] = 0.5 } }, nil)
			advance(RETURN + 0.5)
			T.check(run.EndReason == reason and run.Finished == true and run.Cleared ~= true and St.runOf[L] == nil and St.runOf[M] == nil, "(setup) " .. label .. ": the run was lost and let go", tostring(run.EndReason))
			T.check(#H.restart(L, nil, mark) == 0 and #H.restart(M, nil, mark) == 0 and H.record(run.Id) == nil and not H.holds(L) and not H.holds(M),
				label .. ": no record, no Restart message to anybody", H.kinds(L, mark) .. " / " .. H.kinds(M, mark))
			for _, action in ipairs({ "Next", "Again" }) do
				local snap = H.snapshot({ L, M })
				local ok, why = H.ask(L, action, run.Id)
				T.check(ok == false and why == OVER, label .. ": the leader's \"" .. action .. "\" with that run's id is refused \"The run is over\"", tostring(why))
				H.untouched(label .. " (" .. action .. ")", { L, M }, snap)
				advance(1.6)
			end
		end
	end

	-- [fix round 1, review F8, PLAN "Next from a stranger"] a player who was never in the run sends "Again" and "Next"
	-- with a live OPEN record's id: refused "The run is over", the record still OPEN and unused, no Go to anybody; the
	-- control: the leader's own "Next" afterwards is accepted
	function X.stranger(add, L)
		local Z = add(H.player("NextStranger", 2))
		local run, mark = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		for _, action in ipairs({ "Again", "Next" }) do
			local snap = H.snapshot({ L, Z })
			local ok, why = H.ask(Z, action, run.Id)
			T.check(ok == false and why == OVER and H.phase(run.Id) == "Open" and (H.record(run.Id) or {}).Used ~= true,
				"exploits (a stranger): \"" .. action .. "\" with a live OPEN record's id from a player who was never in the run is refused \"The run is over\"; the record stays OPEN, unused", tostring(why))
			H.untouched("exploits (a stranger, " .. action .. ")", { L, Z }, snap)
			advance(1.6)
		end
		T.check(#H.restart(Z, nil, mark) == 0 and #H.restart(L, "Go", mark) == 0, "exploits (a stranger): ... no Restart message to the stranger, no Go to anybody")
		local ok2, why2 = H.ask(L, "Next", run.Id)
		T.check(ok2 == true and H.St().runOf[L] ~= nil and H.St().runOf[L].Floor == 4 and H.St().runOf[Z] == nil, "exploits (a stranger) (control): the leader's \"Next\" after it is accepted", tostring(why2))
		H.settle()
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
		X.closingWait(add, L)
		X.flood(L)
		X.boundElsewhere(L)
		X.errorEnd(add, L)
		X.lostRun(add, L)
		X.stranger(add, L)
		X.rejoinLeader(add)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_restart_timing
	------------------------------------------------------------------------------------------------
	-- [fix round 1, review F7, lane note 6.1] the leader's decline kills the record in OPEN (with the bucket full and with
	-- it drained, D12) and in PENDING (after a member's ack): one Off each in that step, nothing starts, no toast, a later
	-- tap "The run is over", everybody free. (6.1's third edge, PENDING -> DEAD when the leader leaves the game, is
	-- hc_i2_unlucky's (a).) The control first: no decline, the tap is taken and the run starts with the member
	function X.leaderDeclines(add, M)
		local St = H.St()
		local L = add(H.player("NextDecline", 2))
		local run0, _, a0 = H.pending({ L, M })
		if not run0 then
			return
		end
		advance(0.1)
		local ack0 = H.now()
		H.ask(M, "Stay", true, run0.Id)
		local r0 = H.started(L, a0, ack0)
		T.check(r0 ~= nil and St.runOf[M] == r0, "restart timing 6.1 (control): with no decline the leader's tap in OPEN is accepted and the run starts with the member")
		H.settle()
		for _, drain in ipairs({ false, true }) do
			local label = "restart timing 6.1 OPEN, the leader's decline (" .. (drain and "the bucket drained" or "the bucket full") .. ")"
			advance(1.6)
			local run = H.cleared({ L, M }, 3, "exit")
			if not run then
				return
			end
			advance(1.6)
			local open = H.phase(run.Id) == "Open"
			local drained = (not drain) or H.drain(L)
			local snap = H.snapshot({ L, M })
			local markD = H.mark()
			local okD = H.ask(L, "Stay", false, run.Id)
			local offL, offM = #H.restart(L, "Off", markD, run.Id), #H.restart(M, "Off", markD, run.Id)
			T.check(open and drained, "(setup) " .. label .. ": the record is OPEN" .. (drain and ", the leader's request bucket empty" or ""))
			T.check(okD == true and H.record(run.Id) == nil and not H.holds(L) and not H.holds(M) and offL == 1 and offM == 1, label .. ": taken: the record dies, one Off each, in that step",
				H.kinds(L, markD, run.Id) .. " / " .. H.kinds(M, markD, run.Id))
			advance(1.6)
			local okA, whyA = H.ask(L, "Again", run.Id)
			T.check(okA == false and whyA == OVER, label .. ": ... a later \"Again\" is refused \"The run is over\"", tostring(whyA))
			T.check(#H.toasts(M, markD) == 0 and #H.restart(M, nil, markD, run.Id) == 1 and #H.restart(L, nil, markD, run.Id) == 1, label .. ": ... no toast for the member, nothing more for either",
				H.kinds(L, markD, run.Id) .. " / " .. H.kinds(M, markD, run.Id))
			H.untouched(label, { L, M }, snap)
			H.settle()
		end
		-- PENDING: the leader's decline after the member's ack
		advance(1.6)
		local run2, mark2, a2 = H.pending({ L, M })
		if not run2 then
			return
		end
		advance(0.1)
		local ack2 = H.now()
		H.ask(M, "Stay", true, run2.Id)
		advance(0.5)
		local snap2 = H.snapshot({ L, M })
		local markD2 = H.mark()
		local okD2 = H.ask(L, "Stay", false, run2.Id)
		local offNow = #H.restart(L, "Off", markD2, run2.Id) + #H.restart(M, "Off", markD2, run2.Id)
		H.at(math.max(a2, ack2) + NOTE + GRACE + LOOP + 0.3)
		T.check(okD2 == true and offNow == 2 and H.record(run2.Id) == nil and not H.holds(L) and not H.holds(M), "restart timing 6.1 PENDING, the leader's decline after the member's ack: taken, the record dies, one Off each in that step")
		T.check(H.runCount() == 0 and St.runOf[L] == nil and St.runOf[M] == nil and not H.bound(L) and not H.bound(M), "restart timing 6.1 PENDING decline: ... nothing starts by the start moment + one loop")
		T.check(#H.restart(L, "Off", mark2, run2.Id) == 1 and #H.restart(M, "Off", mark2, run2.Id) == 1 and #H.toasts(L, mark2) == 0 and #H.toasts(M, mark2) == 0,
			"restart timing 6.1 PENDING decline: ... one Off each in all, no toast", H.kinds(L, mark2, run2.Id) .. " / " .. H.kinds(M, mark2, run2.Id))
		H.untouched("restart timing 6.1 PENDING decline", { L, M }, snap2)
		T.check(St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil and H.busyPockets() == 0, "restart timing 6.1 PENDING decline: ... nobody in a party, no pocket held")
		local own = H.floorRun({ L, M }, 3)
		T.check(own ~= nil and #own.Order == 2, "restart timing 6.1 PENDING decline: ... everybody free: the two start a run at the pad at once")
		H.settle()
	end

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
			-- [fix round 1, review F10] the real ended run let go at End + 4 s (its rewards paid at its End)
			H.at(eF + RETURN + 0.3)
			local snapF = H.snapshot({ L })
			H.at(eF + RETURN + 1.5)
			T.check(H.St().runOf[L] == nil and H.runCount() == 0, "restart timing X32: with the ended run kept from finishing nothing starts at the start moment")
			H.at(eF + RETURN + 2.4)
			T.check(H.record(runF.Id) ~= nil and H.runCount() == 0 and #H.toasts(L, markF) == 0, "restart timing X32: ... and the start still waits at End + 6.4 s (the ended run's watchdog is at 6 s)")
			H.at(eF + RETURN + 3 + LOOP + 0.2)
			T.check(H.runCount() == 0 and H.toasted(L, "The dungeon could not open, try again", markF) == 1 and #H.restart(L, "Off", markF) == 1 and H.record(runF.Id) == nil,
				"restart timing X32: 1 s after the ended run's watchdog (End + 7 s) the start is given up: the leader's one toast, an Off, the record dead")
			H.untouched("restart timing X32 (the start given up)", { L }, snapF)
		end
		H.settle()
		-- 7. [r3] W13: the window's edge (D22), in three runs of the case
		advance(1.6)
		local runW1, _, eW1 = H.cleared({ L }, 3, "exit")
		if not runW1 then
			return
		end
		H.at(eW1 + WINDOW + 0.4)
		local okW1, whyW1 = H.ask(L, "Again", runW1.Id)
		local rW1 = H.St().runOf[L]
		T.check(okW1 == true and rW1 ~= nil and rW1 ~= runW1, "restart timing W13: a tap at EndedAt + 30.4 s is accepted (and starts the run)", tostring(whyW1))
		H.settle()
		advance(1.6)
		local runW2, _, eW2 = H.cleared({ L }, 3, "exit")
		if not runW2 then
			return
		end
		-- the tick's own cleanup held back: the refusal must come from the accept's own test of the time
		local dg = H.DGS().Dg
		if T.check(type(dg.restartTick) == "function", "restart timing W13: the restart's tick hook (Dg.restartTick) exists") then
			H.at(eW2 + WINDOW + 0.3)
			local realTick = H.swap(dg, "restartTick", function() end)
			H.at(eW2 + WINDOW + 0.6)
			local snapW2 = H.snapshot({ L })
			local okW2, whyW2 = H.ask(L, "Again", runW2.Id)
			dg.restartTick = realTick
			T.check(okW2 == false and whyW2 == OVER, "restart timing W13: a tap at EndedAt + 30.6 s is refused \"The run is over\" by the accept itself (the tick's cleanup held back)", tostring(whyW2))
			H.untouched("restart timing W13 (30.6 s)", { L }, snapW2)
		end
		H.settle()
		advance(1.6)
		local runW3, markW3, eW3 = H.cleared({ L, M }, 3, "exit")
		if not runW3 then
			return
		end
		H.at(eW3 + WINDOW + 0.4)
		local liveAt = H.record(runW3.Id) ~= nil
		H.at(eW3 + WINDOW + 1.0)
		T.check(liveAt and H.record(runW3.Id) == nil and not H.holds(L) and not H.holds(M), "restart timing W13: the record lives to EndedAt + 30.5 s and is gone by + 31 s")
		T.check(#H.restart(L, "Off", markW3, runW3.Id) == 1 and #H.restart(M, "Off", markW3, runW3.Id) == 1 and #H.toasts(L, markW3) == 0 and #H.toasts(M, markW3) == 0,
			"restart timing W13: ... and every member had one Off by then, no toast", H.kinds(L, markW3, runW3.Id) .. " / " .. H.kinds(M, markW3, runW3.Id))
		-- 8. [r3] X26: a WAIT record never outlives its run (the treasure timer ends it), and the For comes in that step
		advance(1.6)
		local runX = H.floorRun({ L, M }, 3)
		if not runX then
			T.fail("(setup) restart timing: no run for the wait's bound")
			return
		end
		for room = 1, 4 do
			H.roomEnds(runX, room)
		end
		local tEntry = H.now()
		local markX = H.mark()
		H.DGS().Dg.enterTreasure(runX)
		local bc = H.req("shared/BattleCatalog")
		local ts = (bc and type(bc.Dungeon) == "table" and tonumber(bc.Dungeon.TreasureSeconds)) or 45
		H.at(tEntry + ts - 0.5)
		local waiting = H.phase(runX.Id) == "Wait" and runX.State == "Treasure" and #H.restart(M, "Open", markX, runX.Id) == 1
		H.at(tEntry + ts + LOOP + 0.1)
		local ph = H.phase(runX.Id)
		T.check(waiting, "restart timing X26 (control): half a second before the treasure timer the record still waits (one birth Open, no For)")
		T.check(runX.State == "Ending" and runX.EndReason == "Cleared" and (ph == "Open" or ph == nil), "restart timing X26: 45 s after the treasure entry plus one loop the WAIT record is OPEN or dead", tostring(ph) .. ", run " .. tostring(runX.State))
		T.check(#H.restart(L, "Open", markX, runX.Id) == 2 and (H.lastRestart(M, "Open", markX, runX.Id) or {}).For == WINDOW, "restart timing X26: ... the timer's End brought the For Open to everybody still inside")
		H.settle()
		-- 9. X26: after the leader leaves the game the record is gone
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
		-- 10. [fix round 1, review F7] the leader's decline in OPEN and in PENDING
		X.leaderDeclines(add, M)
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
		local snap = H.snapshot({ M2 }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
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
		H.leftOut("unlucky X15", M2, r, snap)
		local own = H.floorRun({ M2 }, 1)
		T.check(r ~= nil and own ~= nil and own ~= r and H.St().runOf[M2] == own, "unlucky X15: ... and can start a run of their own at once")
		H.settle()
	end

	function X.noCharacter(L, M)
		local run = H.cleared({ L, M }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local snap = H.snapshot({ M }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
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
		H.leftOut("unlucky X17", M, r, snap)
		-- the root is back (put back above, after the start moment)
		local own = H.floorRun({ M }, 1)
		T.check(r ~= nil and own ~= nil and own ~= r and H.St().runOf[M] == own, "unlucky X17: ... and, respawned, a run of their own at once")
		H.settle()
	end

	function X.queued(add, L, M, M2)
		local O = add(H.player("UnluckyHost", 0))
		local run = H.cleared({ L, M, M2 }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local snap = H.snapshot({ M }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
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
		local a = H.now()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		-- [r3, critic 8] busy at the accept: no Go, so no note; an ack sent anyway is not taken. M2 (free) is asked
		local goNow, offNow, go2 = #H.restart(M, "Go", markA), #H.restart(M, "Off", markA), #H.restart(M2, "Go", markA)
		local ackAt = H.now()
		H.ask(M2, "Stay", true, run.Id)
		H.ask(M, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(ok == true and goNow == 0 and offNow == 0 and go2 == 1, "unlucky X18: a member waiting in another party's join queue at the accept gets no Go (busy) and no Off yet; the free member gets the Go", tostring(why))
		T.check(ok == true and r ~= nil and r ~= host and r.Members[M.UserId] == nil and H.St().runOf[M] == nil and H.St().runOf[M2] == r, "unlucky X18: ... is skipped at the start; the run starts with the rest", tostring(why))
		local offs = H.restart(M, "Off", markA)
		T.check(r ~= nil and #H.toasts(M, markA) == 0 and #offs == 1 and offs[1].time >= r.Started - 1e-6 and #H.restart(M, "Go", markA) == 0, "unlucky X18: ... with no toast, and exactly one Off, at the start",
			table.concat(H.toasts(M, markA), " | ") .. " / " .. H.kinds(M, markA, run.Id))
		T.check(H.St().joinQueue[M] ~= nil, "unlucky X18: ... and their place in that queue is kept")
		-- [fix round 2, review F6 (e)] left out: untouched from the ended run's end (a queue place binds nothing), no
		-- pocket held by nobody; the kept queue place is the member's own plan, and it goes on at once
		H.leftOut("unlucky X18", M, r, snap)
		host.Transit = nil
		advance(LOOP + 0.1)
		T.check(r ~= nil and H.St().runOf[M] == host and H.St().joinQueue[M] == nil, "unlucky X18: ... and the kept queue place goes on as their own plan at once (they join that party's run)")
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
		local snap = H.snapshot({ M }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
		H.ask(M, "Stay", false, run.Id)
		advance(0.2)
		local ok, why = H.ask(L, "Again", run.Id)
		local r = H.St().runOf[L]
		T.check(ok == true and r ~= nil and #r.Order == 1 and H.St().runOf[M] == nil, "unlucky X22: every other member out: the leader's \"Again\" starts a solo run at once", tostring(why))
		-- [fix round 2, review F6 (e)] the member who declined: left out, untouched, a run of their own at once
		H.leftOut("unlucky X22 (the member who declined)", M, r, snap)
		local own = H.floorRun({ M }, 1)
		T.check(r ~= nil and own ~= nil and own ~= r and H.St().runOf[M] == own, "unlucky X22: ... and the member who declined starts a run of their own at once")
		H.settle()
		-- the member is asked and never answers: the run starts with the rest at its time
		local runB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		local snapB = H.snapshot({ M }) -- [fix round 2, review F6 (e)]
		local a = H.now()
		local okB = H.ask(L, "Again", runB.Id)
		H.at(a + NOTE + GRACE - 0.1)
		local none = H.St().runOf[L] == nil
		H.at(a + NOTE + GRACE + LOOP + 0.1)
		local rB = H.St().runOf[L]
		T.check(okB == true and none and rB ~= nil and #rB.Order == 1 and not H.bound(M), "unlucky X22: nobody acked: after the 3.5 s the run starts with the rest (the leader alone)")
		-- [fix round 2, review F6 (e)] the member who never answered: left out, untouched, a run of their own at once
		H.leftOut("unlucky X22 (the member who never answered)", M, rB, snapB)
		local ownB = H.floorRun({ M }, 1)
		T.check(rB ~= nil and ownB ~= nil and ownB ~= rB and H.St().runOf[M] == ownB, "unlucky X22: ... and the member who never answered starts a run of their own at once")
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
			local fromEnd = H.snapshot({ M }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
			local markA = H.mark()
			local a = H.now()
			local ok, why = H.ask(L, "Again", run.Id)
			advance(0.1)
			H.ask(M, "Stay", true, run.Id)
			advance(1.0)
			local set = case[3]()
			local snap = H.snapshot({ L, M }) -- [fix round 1, review F10] after the leader's own step, before the start moment
			H.at(a + 0.1 + NOTE + GRACE + LOOP + 0.3)
			T.check(ok == true and set and H.St().runOf[L] == nil and H.St().runOf[M] == nil and H.runCount() == 0, "unlucky " .. case[1] .. ": nothing starts", tostring(why))
			T.check(H.toasted(L, case[2], markA) == 1 and H.bad(L, markA) == 1, "unlucky " .. case[1] .. ": the leader gets the one reason toast (" .. case[2] .. ")", table.concat(H.toasts(L, markA), " | "))
			T.check(#H.restart(M, "Off", markA) == 1 and #H.toasts(M, markA) == 0, "unlucky " .. case[1] .. ": the member gets Off and no toast")
			T.check(ok == true and H.record(run.Id) == nil and H.St().partyOf[M] == nil, "unlucky " .. case[1] .. ": the record is dead, the member in no party")
			H.untouched("unlucky " .. case[1], { L, M }, snap)
			case[4]()
			advance(0.5)
			-- [fix round 2, review F6 (e)] the member the dead record left out: unpaid since the ended run's end, not bound,
			-- no pocket held by nobody, a run of their own at once (after the leader's own step is undone: the obby pad's
			-- countdown must not run on into a match)
			H.freeAfter("unlucky " .. case[1], M, fromEnd, ok == true)
			H.settle()
		end
	end

	-- [fix round 1, review F1 / F4, lane note 4.2 row 6 [r4]] a leader waiting in another party's join queue is in another
	-- party: refused "Leave your party first" at the accept (R4.1) and at the start moment (R4.3); the queue place is
	-- kept; the control: out of the queue (LeaveParty), the same tap is accepted
	function X.leaderQueued(add, L, M)
		local St = H.St()
		local O = add(H.player("UnluckyQueueHost", 0))
		local run = H.cleared({ L, M }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local host = H.floorRun({ O }, 1)
		if not host then
			T.fail("(setup) R4.1: no host run")
			return
		end
		host.Transit = true
		H.toPad(L)
		advance(0.05)
		local okJ, whyJ = H.DGS().JoinParty(L, O.UserId)
		T.check(okJ == true and St.joinQueue[L] ~= nil, "(setup) unlucky R4.1: the leader waits in another party's join queue", tostring(whyJ))
		local mark = H.mark()
		local snap = H.snapshot({ L, M })
		local ok, why = H.ask(L, "Again", run.Id)
		T.check(ok == false and why == "Leave your party first" and H.phase(run.Id) == "Open" and #H.restart(L, "Go", mark) == 0 and #H.restart(M, "Go", mark) == 0,
			"unlucky R4.1: a leader waiting in another party's join queue is refused \"Leave your party first\"; the record stays OPEN, no Go", tostring(why))
		H.untouched("unlucky R4.1", { L, M }, snap)
		T.check(St.joinQueue[L] ~= nil, "unlucky R4.1: ... and the leader's place in that queue is kept")
		H.DGS().LeaveParty(L)
		advance(1.6)
		local a = H.now()
		local ok2, why2 = H.ask(L, "Again", run.Id)
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(St.joinQueue[L] == nil and ok2 == true and r ~= nil and r ~= host and St.runOf[M] == r, "unlucky R4.1 (control): out of the queue, the same tap is accepted and the run starts with both", tostring(why2))
		H.settle()
		-- R4.3: the tap, the member's ack, then the leader joins another party's queue in the 3 s
		local runB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		local fromEnd = H.snapshot({ M }) -- [fix round 2, review F6 (e)] the ended run let go: its rewards all paid
		local hostB = H.floorRun({ O }, 1)
		if not hostB then
			T.fail("(setup) R4.3: no host run")
			return
		end
		hostB.Transit = true
		local markA = H.mark()
		local aB = H.now()
		local okA, whyA = H.ask(L, "Again", runB.Id)
		advance(0.1)
		local ackB = H.now()
		H.ask(M, "Stay", true, runB.Id)
		advance(1.0)
		H.toPad(L)
		advance(0.05)
		local okQ, whyQ = H.DGS().JoinParty(L, O.UserId)
		local markQ = H.mark()
		local snapB = H.snapshot({ L, M })
		H.at(math.max(aB, ackB) + NOTE + GRACE + LOOP + 0.3)
		T.check(okA == true and okQ == true and St.runOf[L] == nil and St.runOf[M] == nil and St.joinQueue[L] ~= nil, "unlucky R4.3: the leader joined another party's join queue in the 3 s: nothing starts; the queue place is kept",
			tostring(whyA) .. " / " .. tostring(whyQ))
		T.check(H.toasted(L, "Leave your party first", markQ) == 1 and H.bad(L, markQ) == 1, "unlucky R4.3: ... the leader gets the one reason toast (\"Leave your party first\")", table.concat(H.toasts(L, markQ), " | "))
		T.check(#H.restart(M, "Off", markA) == 1 and #H.toasts(M, markA) == 0, "unlucky R4.3: ... the member gets one Off and no toast", H.kinds(M, markA, runB.Id))
		T.check(H.record(runB.Id) == nil and St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil, "unlucky R4.3: ... the record dead, no party left behind")
		H.untouched("unlucky R4.3", { L, M }, snapB)
		-- [fix round 2, review F6 (e)] the member the dead record left out: no pocket held by nobody, a run of their own
		H.freeAfter("unlucky R4.3", M, fromEnd, okA == true)
		H.DGS().LeaveParty(L)
		H.settle()
	end

	-- [fix round 1, review F6 (a) and F7 (3), lane note 6.1: PENDING -> DEAD, the leader leaves the game] the leader leaves
	-- the game in the 3 s after the members' acks: nothing starts for anybody, one Off a member in that step, no toast, the
	-- record dead, every member free (no party, no pocket, a run of their own at once). The control first: the leader stays
	function X.leaderGone(add, M1, M2)
		local St = H.St()
		for pass = 1, 2 do
			local L = add(H.player("UnluckyLeadGone", 2))
			local uid = L.UserId
			local run, mark, a, fromEnd = H.pending({ L, M1, M2 })
			if not run then
				return
			end
			advance(0.1)
			local ackAt = H.now()
			H.ask(M1, "Stay", true, run.Id)
			H.ask(M2, "Stay", true, run.Id)
			advance(1.0)
			if pass == 1 then
				local r = H.started(L, a, ackAt)
				T.check(r ~= nil and St.runOf[M1] == r and St.runOf[M2] == r, "unlucky (a) (control): the leader stays in the game: the run starts with both members who acked")
				H.settle()
			else
				local snap = H.snapshot({ M1, M2 })
				local markR = H.mark()
				Mock.RemovePlayer(L)
				local off1, off2 = #H.restart(M1, "Off", markR, run.Id), #H.restart(M2, "Off", markR, run.Id)
				H.at(ackAt + NOTE + GRACE + LOOP + 0.3)
				T.check(off1 == 1 and off2 == 1 and H.record(run.Id) == nil and not H.holds(M1) and not H.holds(M2),
					"unlucky (a) / 6.1 PENDING: the leader leaves the game after the members' acks: the record dies at once, one Off each in that step")
				T.check(H.runCount() == 0 and St.runOf[M1] == nil and St.runOf[M2] == nil and not H.bound(M1) and not H.bound(M2), "unlucky (a): ... nothing starts for anybody by the start moment + one loop")
				T.check(#H.restart(M1, "Off", mark, run.Id) == 1 and #H.restart(M2, "Off", mark, run.Id) == 1 and #H.toasts(M1, mark) == 0 and #H.toasts(M2, mark) == 0,
					"unlucky (a): ... one Off a member in all, no toast", H.kinds(M1, mark, run.Id) .. " / " .. H.kinds(M2, mark, run.Id))
				T.check(St.partyOf[M1] == nil and St.partyOf[M2] == nil and St.parties[uid] == nil and H.busyPockets() == 0, "unlucky (a): ... nobody in a party, no pocket held")
				H.untouched("unlucky (a) (the members keep the ended run's rewards and nothing more)", { M1, M2 }, snap)
				H.unpaid("unlucky (a) (the members left out, from the ended run's end)", { M1, M2 }, fromEnd) -- [fix round 2]
				local own = H.floorRun({ M1, M2 }, 1)
				T.check(own ~= nil and St.runOf[M1] == own and St.runOf[M2] == own, "unlucky (a): ... and the two members start a run of their own at once")
				H.settle()
			end
		end
	end

	-- [fix round 1, review F6 (b)] a member acks, then leaves the game in the 3 s: the run starts with the rest, no error,
	-- nothing is sent to the gone player. The control first: the member stays (in the run)
	function X.memberGone(add, L, M)
		local St = H.St()
		for pass = 1, 2 do
			local G = add(H.player("UnluckyMateGone", 0))
			local uid = G.UserId
			local run, _, a, fromEnd = H.pending({ L, M, G })
			if not run then
				return
			end
			advance(0.1)
			local ackAt = H.now()
			H.ask(M, "Stay", true, run.Id)
			H.ask(G, "Stay", true, run.Id)
			advance(1.0)
			if pass == 1 then
				local r = H.started(L, a, ackAt)
				T.check(r ~= nil and St.runOf[M] == r and St.runOf[G] == r and #r.Order == 3, "unlucky (b) (control): the member who acked and stayed in the game is in the run")
				H.settle()
			else
				local errors0 = #Mock.Errors
				local name = G.Name
				Mock.RemovePlayer(G)
				local markR = H.mark()
				local r = H.started(L, a, ackAt)
				T.check(r ~= nil and St.runOf[M] == r and #r.Order == 2 and r.Members[uid] == nil, "unlucky (b): a member acks, then leaves the game in the 3 s: the run starts with the rest")
				T.check(#Mock.Errors == errors0 and H.sentTo(uid, markR) == 0, "unlucky (b): ... no error, nothing sent to the gone player", fmt("%d errors, %d messages", #Mock.Errors - errors0, H.sentTo(uid, markR)))
				-- [fix round 2, review F6 (e)] the gone member: no payer call for them after the ended run's end, no pocket
				-- held by nobody; back in the game (the same UserId), the save holds the ended run's rewards and nothing
				-- more, and a run of their own starts at once
				local okP, whyP = H.pocketsOwned()
				T.check(r ~= nil and H.spyCalls(uid, fromEnd.spies) == 0 and okP, "unlucky (b): ... no payer call for the gone member after the ended run's end; every busy pocket belongs to a run", whyP)
				local back = add(H.playerId(name, uid, 0))
				local had = fromEnd.rows[G] and fromEnd.rows[G].text or "?"
				T.check(r ~= nil and back.Parent ~= nil and H.numbers(back) == had and H.spyCalls(uid, fromEnd.spies) == 0, "unlucky (b): ... back in the game (the same UserId): the ended run's rewards kept, nothing more",
					had .. " -> " .. H.numbers(back))
				local own = H.floorRun({ back }, 1)
				T.check(r ~= nil and own ~= nil and own ~= r and St.runOf[back] == own, "unlucky (b): ... and a run of their own at once")
				H.settle()
			end
		end
	end

	-- [fix round 1, review F6 (c) and (e), lane note 4.4 / 4.5] a member acks, then makes plans of their own in the 3 s: a
	-- lobby party (c1), another party's join queue (c2), a pad Solo (c3). Each is skipped at the start with no toast and
	-- one Off, never bound to the restarted run, their party / queue place / run kept; the run starts with the rest (the
	-- control is X.ackControl's: an acked member with no plans of their own is in the run)
	function X.memberBusy(add, L, M)
		local St = H.St()
		local O = add(H.player("UnluckyBusyHost", 0))
		local cases = {
			{ "c1 (a lobby party of their own)", function()
				H.toPad(M)
				advance(0.05)
				local ok, party = H.DGS().CreateParty(M, 1)
				return ok == true and St.partyOf[M] == party, party
			end, function(kept)
				return St.partyOf[M] == kept and St.parties[M.UserId] == kept and kept.Run == nil
			end, function(kept)
				local okB, idB = H.DGS().Dg.begin(kept)
				return okB == true and St.runOf[M] == St.runs[idB]
			end },
			{ "c2 (another party's join queue)", function()
				local host = H.floorRun({ O }, 1)
				if not host then
					return false
				end
				host.Transit = true
				H.toPad(M)
				advance(0.05)
				local ok = H.DGS().JoinParty(M, O.UserId)
				return ok == true and St.joinQueue[M] ~= nil, St.joinQueue[M]
			end, function(kept)
				return kept ~= nil and St.joinQueue[M] == kept
			end, function(kept)
				local host = kept.Party.Run
				host.Transit = nil
				advance(LOOP + 0.1)
				return St.runOf[M] == host
			end },
			{ "c3 (a pad Solo)", function()
				H.toPad(M)
				advance(0.05)
				local ok, id = H.DGS().StartSolo(M, 1)
				local own = ok and St.runs[id] or nil
				return own ~= nil and St.runOf[M] == own, own
			end, function(kept)
				return kept ~= nil and St.runOf[M] == kept and St.runs[kept.Id] == kept
			end, function(kept)
				return St.runOf[M] == kept
			end },
		}
		for _, case in ipairs(cases) do
			local label = "unlucky (c) " .. case[1]
			local run, mark, a, fromEnd = H.pending({ L, M })
			if not run then
				return
			end
			advance(0.1)
			local ackAt = H.now()
			local okS = H.ask(M, "Stay", true, run.Id)
			advance(1.0)
			local set, kept = case[2]()
			local markB = H.mark()
			local snap = H.snapshot({ M })
			local r = H.started(L, a, ackAt)
			T.check(okS == true and set and r ~= nil and r.Members[M.UserId] == nil and #r.Order == 1, label .. ": the member who acked and then did this is skipped; the run starts with the rest")
			local offs = H.restart(M, "Off", mark, run.Id)
			T.check(r ~= nil and #offs == 1 and offs[1].time >= r.Started - 1e-6 and #H.toasts(M, markB) == 0, label .. ": ... with no toast and exactly one Off, at the start",
				H.kinds(M, mark, run.Id) .. " / " .. table.concat(H.toasts(M, markB), " | "))
			T.check(set and case[3](kept), label .. ": ... and what they chose is kept")
			H.leftOut(label, M, r, snap, fromEnd) -- [fix round 2] the money half from the ended run's end too
			T.check(set and case[4](kept), label .. ": ... and it goes on as their own at once (their own run)")
			H.settle()
		end
	end

	-- [fix round 1, review F6 (d) and (e), PLAN "a member refused by canEnter for a real reason (no team any more, in an
	-- obby match) is dropped with that reason as one toast"] a member acks, then canEnter refuses them at the start: the
	-- run starts with the rest, that reason is the member's one toast (not "You were dropped from the party"), one Off
	function X.memberRefused(L, M)
		local St = H.St()
		local cases = {
			-- no team any more: the team emptied through DataService.SetTeam; canEnter's reason is TeamSpec's
			{ "no team any more", H.BS().TEAM_REFUSALS.Empty, function()
				local ok, why = H.DS().SetTeam(M, 1, {})
				return ok == true and select(1, H.BS().TeamSpec(M)) == nil, why
			end, function()
				H.DS().SetTeam(M, 1, PETS)
			end },
			{ "in an obby match", "Finish your obby match first", function()
				local m = H.obby({ M }, "Easy", M)
				return m ~= nil and M:GetAttribute("InMatch") == true
			end, function()
				K.endAllMatches({ M })
				advance(0.5)
			end },
		}
		for _, case in ipairs(cases) do
			local label = "unlucky (d) " .. case[1]
			local run, mark, a, fromEnd = H.pending({ L, M })
			if not run then
				return
			end
			advance(0.1)
			local ackAt = H.now()
			local okS = H.ask(M, "Stay", true, run.Id)
			advance(1.0)
			local set, whySet = case[3]()
			local markB = H.mark()
			local snap = H.snapshot({ M })
			local r = H.started(L, a, ackAt)
			T.check(okS == true and set and r ~= nil and r.Members[M.UserId] == nil and #r.Order == 1 and not H.bound(M), label .. ": the member canEnter refuses at the start is left out; the run starts with the rest", tostring(whySet))
			T.check(type(case[2]) == "string" and H.toasted(M, case[2], markB) == 1 and H.bad(M, markB) == 1 and H.toasted(M, "You were dropped from the party", mark) == 0,
				label .. ": ... with that reason as the one toast (" .. tostring(case[2]) .. ")", table.concat(H.toasts(M, markB), " | "))
			T.eq(#H.restart(M, "Off", mark, run.Id), 1, label .. ": ... and one Off")
			H.leftOut(label, M, r, snap, fromEnd) -- [fix round 2] the money half from the ended run's end too
			case[4]()
			local own = H.floorRun({ M }, 1)
			T.check(own ~= nil and St.runOf[M] == own, label .. ": ... and, that fixed, a run of their own at once")
			H.settle()
		end
	end

	S.hc_i2_unlucky = H.scenario("hc_i2_unlucky", function(add)
		local t = H.team(add, 3, "Unlucky")
		local L, M1, M2 = t[1], t[2], t[3]
		X.farAndSilent(L, M1, M2)
		X.noCharacter(L, M1)
		X.queued(add, L, M1, M2)
		X.allOut(L, M1)
		X.leaderBusy(L, M1)
		-- [fix round 1]
		X.leaderQueued(add, L, M1)
		X.memberGone(add, L, M1)
		X.memberBusy(add, L, M1)
		X.memberRefused(L, M1)
		X.leaderGone(add, M1, M2)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_staggered
	------------------------------------------------------------------------------------------------
	S.hc_i2_staggered = H.scenario("hc_i2_staggered", function(add)
		local t = H.team(add, 3, "Stagger")
		local A, B, C = t[1], t[2], t[3]
		-- X1 [r3]: the leader at the clear (A) walks out first; the heir (B, the base's re-key) walks out last
		local run = H.floorRun({ A, B, C }, 3)
		if not run then
			T.fail("(setup) staggered: no run")
			return
		end
		local markT = H.mark()
		H.toTreasure(run)
		local bA, bB = H.lastRestart(A, "Open", markT, run.Id) or {}, H.lastRestart(B, "Open", markT, run.Id) or {}
		T.check(bA.Role == "Leader" and bA.Next == 4 and bB.Role == "Member" and bB.Next == nil, "staggered X1: at the treasure entry the leader at the clear is the record's leader", H.show(bA) .. " / " .. H.show(bB))
		H.out(A)
		advance(0.5)
		local party = H.St().partyOf[B]
		T.check(party ~= nil and party.Leader == B, "(setup) staggered X1: the base re-keyed the party to the heir B")
		local snap = H.snapshot({ A, B, C })
		local okA1, whyA1 = H.ask(A, "Next", run.Id)
		local okB1, whyB1 = H.ask(B, "Next", run.Id)
		T.check(okA1 == false and whyA1 == "Waiting for the party", "staggered X1: the leader at the clear taps while the heir is inside: \"Waiting for the party\"", tostring(whyA1))
		T.check(okB1 == false and whyB1 == "Only the leader starts the run", "staggered X1: the heir's \"Next\" while inside: \"Only the leader starts the run\" (no heir leads a restart)", tostring(whyB1))
		H.untouched("staggered X1 (the wait)", { A, B, C }, snap)
		H.out(C)
		advance(0.5)
		H.out(B)
		local e = H.now()
		advance(0.1)
		local oA, oB, oC = H.lastRestart(A, "Open", markT, run.Id) or {}, H.lastRestart(B, "Open", markT, run.Id) or {}, H.lastRestart(C, "Open", markT, run.Id) or {}
		T.check(oA.Role == "Leader" and oA.For == WINDOW and oB.Role == "Member" and oB.For == WINDOW and oC.Role == "Member" and oC.For == WINDOW and oA.Next == 4 and oB.Next == nil,
			"staggered X1: the heir's exit opens the window, still led by the leader at the clear", H.show(oA) .. " / " .. H.show(oB))
		H.at(e + 1.6)
		local snapB = H.snapshot({ A, B, C })
		local okB2, whyB2 = H.ask(B, "Next", run.Id)
		T.check(okB2 == false and whyB2 == "Only the leader starts the run", "staggered X1: the heir's \"Next\" after their exit: \"Only the leader starts the run\"", tostring(whyB2))
		H.untouched("staggered X1 (the heir)", { A, B, C }, snapB)
		local markG = H.mark()
		local a = H.now()
		local okA2, whyA2 = H.ask(A, "Next", run.Id)
		advance(0.1)
		local ackAt = H.now()
		H.ask(B, "Stay", true, run.Id)
		local r = H.started(A, a, ackAt)
		T.check(okA2 == true and r ~= nil and r.Floor == 4 and H.St().runOf[B] == r and H.St().runOf[C] == nil, "staggered X1: the leader at the clear's tap after the last exit starts floor 4, the heir in it (acked)", tostring(whyA2))
		T.check(#H.restart(C, "Off", markG, run.Id) == 1 and #H.toasts(C, markG) == 0, "staggered X1: ... the member who did not ack gets one Off, no toast")
		H.settle()
		-- X2 [r3]: real times. A walks out, B 6 s later, C (last) 15 s after A; A taps 1 s after C's exit; B and C ack
		for pass = 1, 2 do
			advance(1.6)
			local run2 = H.floorRun({ A, B, C }, 3)
			if not run2 then
				T.fail("(setup) staggered X2: no run")
				return
			end
			H.toTreasure(run2)
			local mark2 = H.mark()
			local t0 = H.now()
			H.out(A)
			H.at(t0 + 6)
			H.out(B)
			H.at(t0 + 15)
			H.out(C)
			local e2 = H.now()
			local fA, evA = H.lastRestart(A, "Open", mark2, run2.Id)
			local fB, evB = H.lastRestart(B, "Open", mark2, run2.Id)
			local fC, evC = H.lastRestart(C, "Open", mark2, run2.Id)
			local rec = H.record(run2.Id)
			local inStep = evA and evB and evC and math.abs(evA.time - e2) < 1e-6 and math.abs(evB.time - e2) < 1e-6 and math.abs(evC.time - e2) < 1e-6
			T.check(fA ~= nil and fA.For == WINDOW and fB ~= nil and fB.For == WINDOW and fC ~= nil and fC.For == WINDOW and inStep,
				"staggered X2 (run " .. pass .. "): the For reaches A, B and C in C's exit step", H.show(fA) .. " / " .. H.show(fC))
			T.check(type(rec) == "table" and type(rec.EndedAt) == "number" and math.abs(rec.EndedAt - e2) < 0.05, "staggered X2 (run " .. pass .. "): EndedAt is the last exit (15 s after A's End), the 30 s count from there",
				type(rec) == "table" and tostring(rec.EndedAt and (rec.EndedAt - t0)) or "no record")
			H.at(e2 + 1)
			local markT2 = H.mark()
			local a2 = H.now()
			local okT, whyT = H.ask(A, "Again", run2.Id)
			local gB, gC = H.lastRestart(B, "Go", markT2), H.lastRestart(C, "Go", markT2)
			T.check(okT == true and gB ~= nil and gC ~= nil and gB.In == NOTE and gC.In == NOTE, "staggered X2 (run " .. pass .. "): A's tap 1 s after the last exit: the Go to B and C, In = 3", tostring(whyT))
			advance(0.2)
			local ack2 = H.now()
			if pass == 1 then
				H.ask(B, "Stay", true, run2.Id)
			end
			H.ask(C, "Stay", true, run2.Id)
			local r2 = H.started(A, a2, ack2)
			if pass == 1 then
				T.check(r2 ~= nil and r2 ~= run2 and H.St().runOf[B] == r2 and H.St().runOf[C] == r2 and #r2.Order == 3, "staggered X2: all three in the run (B's and C's cards were up: both acked)")
			else
				T.check(r2 ~= nil and H.St().runOf[C] == r2 and H.St().runOf[B] == nil and not H.bound(B) and #r2.Order == 2, "staggered X2 (B's note covered): A and C in the run, B not")
				T.check(#H.restart(B, "Off", markT2, run2.Id) == 1 and #H.toasts(B, markT2) == 0, "staggered X2 (B's note covered): B gets one Off and no toast")
				local own = H.floorRun({ B }, 1)
				T.check(r2 ~= nil and own ~= nil, "staggered X2 (B's note covered): ... and B is free at once")
			end
			H.settle()
		end
		-- X3 [r3] (W10): the last one inside is a member who leaves the game: out of the record first, the window opens for
		-- the leader, whose tap starts a run (solo, the "nobody else" In)
		advance(1.6)
		local D = add(H.player("StaggerGone", 0))
		local run3 = H.floorRun({ A, D }, 3)
		if not run3 then
			T.fail("(setup) staggered X3: no run")
			return
		end
		H.toTreasure(run3)
		H.out(A)
		advance(0.5)
		local mark3 = H.mark()
		Mock.RemovePlayer(D)
		local e3 = H.now()
		advance(0.1)
		T.check(run3.EndReason == "Disconnect" and run3.Cleared == true, "(setup) staggered X3: the cleared run ended \"Disconnect\"", tostring(run3.EndReason))
		local f3, ev3 = H.lastRestart(A, "Open", mark3, run3.Id)
		T.check(f3 ~= nil and f3.For == WINDOW and f3.Role == "Solo" and ev3 and math.abs(ev3.time - e3) < 1e-6, "staggered X3 (W10): the member who was last inside left the game: the For goes to the leader in that step (Role Solo: the only one left)", H.show(f3))
		advance(1.6)
		local markA3 = H.mark()
		local ok3, why3 = H.ask(A, "Next", run3.Id)
		local r3 = H.St().runOf[A]
		local go3 = H.lastRestart(A, "Go", markA3, run3.Id) or {}
		T.check(ok3 == true and r3 ~= nil and r3.Floor == 4 and #r3.Order == 1 and go3.In == 0, "staggered X3 (W10): ... and the leader's tap starts the run at once (In = 0)", tostring(why3) .. " " .. H.show(go3))
		H.settle()
		-- X3 [r3]: the last one inside is the leader at the clear, who leaves the game: the record dies first (one Off to
		-- each member, never a For), nobody restarts, no heir
		advance(1.6)
		local E = add(H.player("StaggerLeadGone", 2))
		local run4 = H.floorRun({ E, B }, 3)
		if not run4 then
			T.fail("(setup) staggered X3: no second run")
			return
		end
		local mark4T = H.mark()
		H.toTreasure(run4)
		local bornB = #H.restart(B, "Open", mark4T, run4.Id)
		H.out(B)
		advance(0.5)
		local mark4 = H.mark()
		Mock.RemovePlayer(E)
		advance(0.1)
		T.check(bornB == 1 and run4.EndReason == "Disconnect", "(setup) staggered X3: a record was born; the leader at the clear was last inside and left the game", tostring(run4.EndReason))
		T.check(#H.restart(B, "Off", mark4, run4.Id) == 1 and #H.restart(B, "Open", mark4, run4.Id) == 0 and H.record(run4.Id) == nil, "staggered X3: the leader's leaving killed the record first: one Off to the member, never a For", H.kinds(B, mark4T, run4.Id))
		advance(1.6)
		local snap4 = H.snapshot({ B })
		local ok4, why4 = H.ask(B, "Next", run4.Id)
		T.check(ok4 == false and why4 == OVER, "staggered X3: ... nobody restarts, no heir (the member's tap: \"The run is over\")", tostring(why4))
		H.untouched("staggered X3", { B }, snap4)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_wait [r3] (D20: the "waiting for your party" state; W1 to W17, W13 in hc_i2_restart_timing, W17's obby
	-- hooks in hc_i2_obby_unlucky)
	------------------------------------------------------------------------------------------------
	-- a run of `players` (the leader first) on `floorIndex`, in its treasure room: the run and the mark before the entry
	function H.waitRun(players, floorIndex)
		local run, why = H.floorRun(players, floorIndex or 3)
		if not run then
			T.fail("(setup) wait: no run", tostring(why))
			return nil
		end
		local markT = H.mark()
		H.toTreasure(run)
		return run, markT
	end
	-- how many For Opens of record `id` `p` got after `mark`, and the time of the last one
	function H.fors(p, mark, id)
		local n, at = 0, nil
		for _, e in ipairs(H.restart(p, "Open", mark, id)) do
			if e.payload.For ~= nil then
				n = n + 1
				at = e.time
			end
		end
		return n, at
	end
	-- drains `p`'s request bucket in one step the way X28 does it (twelve "Open" requests; K.BUCKET_BURST is 6): true when
	-- one of them came back "rate"
	function H.drain(p)
		local rate = false
		for _ = 1, 12 do
			local _, why = H.ask(p, "Open")
			if why == "rate" then
				rate = true
			end
		end
		return rate
	end
	-- the treasure timer of the catalog (BattleCatalog.Dungeon.TreasureSeconds; 45 when it has none)
	function H.treasureSeconds()
		local bc = H.req("shared/BattleCatalog")
		return (bc and type(bc.Dungeon) == "table" and tonumber(bc.Dungeon.TreasureSeconds)) or 45
	end

	-- W1: the early taps, the For at the last exit, the control
	function X.w1(A, B)
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		H.out(A)
		local m1 = H.mark()
		local snap1 = H.snapshot({ A, B }) -- [fix round 1, review F10] (B waits in the treasure room: no chest opened, no timer)
		local ok1, why1 = H.ask(A, "Again", run.Id)
		advance(2)
		local ok2, why2 = H.ask(A, "Again", run.Id)
		local rec = H.record(run.Id)
		T.check(ok1 == false and why1 == "Waiting for the party" and ok2 == false and why2 == "Waiting for the party", "wait W1: the leader at the clear walked out first: both early taps (2 s apart) are refused \"Waiting for the party\"",
			tostring(why1) .. " / " .. tostring(why2))
		H.untouched("wait W1 (the two taps in the wait)", { A, B }, snap1)
		T.check(H.phase(run.Id) == "Wait" and type(rec) == "table" and rec.Used ~= true and #H.restart(A, "Go", m1) == 0 and #H.restart(B, "Go", m1) == 0 and H.St().runOf[B] == run and H.runCount() == 1,
			"wait W1: ... the record stays WAIT: no Go, not Used, no run")
		T.eq(H.toasted(A, "Waiting for the party", m1), 1, "wait W1: ... one toast for the two taps (notify drops the same text to one player within 3 s)")
		local markE = H.mark()
		H.out(B)
		local e = H.now()
		local nA, atA = H.fors(A, markE, run.Id)
		local nB, atB = H.fors(B, markE, run.Id)
		T.check(nA == 1 and nB == 1 and atA ~= nil and atB ~= nil and math.abs(atA - e) < 1e-6 and math.abs(atB - e) < 1e-6, "wait W1: B's exit sends the For (30) to both in that step",
			H.kinds(A, markT, run.Id) .. " / " .. H.kinds(B, markT, run.Id))
		H.at(e + 2)
		local a = H.now()
		local ok3, why3 = H.ask(A, "Again", run.Id)
		advance(0.1)
		local ackAt = H.now()
		H.ask(B, "Stay", true, run.Id)
		local r = H.started(A, a, ackAt)
		T.check(ok3 == true and r ~= nil and r ~= run and H.St().runOf[B] == r, "wait W1 (control): the tap 2 s after the last exit is accepted and starts the run with B (acked)", tostring(why3))
		X.shape("wait W8 (the leader)", A, run.Id, markT)
		X.shape("wait W8 (the member)", B, run.Id, markT)
		H.settle()
	end

	-- W2: the leader at the clear leaves the game in the wait (the control first: the leader stays)
	function X.w2(add, B)
		local A0 = add(H.player("WaitLeadStays", 2))
		local run0, mark0 = H.waitRun({ A0, B })
		if not run0 then
			return
		end
		H.out(B)
		local n0 = H.fors(A0, mark0, run0.Id)
		T.check(n0 == 0 and H.phase(run0.Id) == "Wait", "(setup) wait W2: B walked out first, the leader still inside: no For yet")
		H.out(A0)
		advance(0.1)
		T.check(H.fors(B, mark0, run0.Id) == 1 and H.phase(run0.Id) == "Open", "wait W2 (control): the leader stays: the last exit opens the window (the For to B)", H.kinds(B, mark0, run0.Id))
		H.settle()
		advance(1.6)
		local A = add(H.player("WaitLeadGone", 2))
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		H.out(A)
		advance(0.2)
		local markL = H.mark()
		Mock.RemovePlayer(A)
		local offs = H.restart(B, "Off", markL, run.Id)
		T.check(#offs == 1 and math.abs(offs[1].time - H.now()) < 1e-6 and H.St().runOf[B] == run and H.record(run.Id) == nil,
			"wait W2: the leader at the clear leaves the game in the wait: the record dies at once, one Off to B while B is still in the run", H.kinds(B, markT, run.Id))
		advance(0.5)
		local markE = H.mark()
		H.out(B)
		advance(0.2)
		T.check(#H.restart(B, nil, markE) == 0 and H.fors(B, markT, run.Id) == 0, "wait W2: ... never a For: B's later exit sends nothing", H.kinds(B, markT, run.Id))
		advance(1.6)
		local snap = H.snapshot({ B })
		local ok, why = H.ask(B, "Again", run.Id)
		T.check(ok == false and why == OVER, "wait W2: nobody leads (no heir): B's \"Again\" is refused \"The run is over\"", tostring(why))
		H.untouched("wait W2", { B }, snap)
		H.settle()
	end

	-- W3: the leader's decline in the wait (their bucket drained first): dead, one Off each; a second one sends nothing
	function X.w3(A, B)
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		H.out(A)
		advance(0.2)
		local drained = H.drain(A)
		local markD = H.mark()
		local okD = H.ask(A, "Stay", false, run.Id)
		local offA, offB = #H.restart(A, "Off", markD, run.Id), #H.restart(B, "Off", markD, run.Id)
		H.ask(A, "Stay", false, run.Id)
		T.check(drained, "(setup) wait W3: the leader's request bucket is empty")
		T.check(okD == true and offA == 1 and offB == 1 and H.record(run.Id) == nil, "wait W3: the leader's decline in the wait (the bucket drained) is taken: the record dies, one Off each, in that step",
			H.kinds(A, markT, run.Id) .. " / " .. H.kinds(B, markT, run.Id))
		T.check(#H.restart(A, nil, markD, run.Id) == 1 and #H.restart(B, nil, markD, run.Id) == 1, "wait W3: ... a second decline sends nothing")
		local markE = H.mark()
		H.out(B)
		advance(0.2)
		T.check(#H.restart(B, nil, markE) == 0 and #H.restart(A, nil, markE) == 0 and #H.toasts(B, markD) == 0, "wait W3: ... no For at the last exit, no toast")
		H.settle()
	end

	-- W4: the leader at the clear quits in the walk to the boss room's door (the control first: no quit)
	function X.w4(A, B)
		for pass = 1, 2 do
			advance(1.6)
			local run = H.floorRun({ A, B }, 3)
			if not run then
				T.fail("(setup) wait W4: no run")
				return
			end
			local mark = H.mark()
			for room = 1, 4 do
				H.roomEnds(run, room)
			end
			if pass == 2 then
				H.out(A) -- between the clear and the treasure room
				advance(0.2)
			end
			H.DGS().Dg.enterTreasure(run)
			advance(0.1)
			if pass == 1 then
				T.check(H.phase(run.Id) == "Wait" and #H.restart(B, "Open", mark, run.Id) == 1, "wait W4 (control): without the quit the record is born at the treasure entry")
				H.out(B)
				H.out(A)
			else
				T.check(H.record(run.Id) == nil and #H.restart(B, nil, mark) == 0 and #H.restart(A, nil, mark) == 0, "wait W4: the leader at the clear quit before the treasure room: no record is born, B gets no Restart message")
				local party = H.St().partyOf[B]
				T.check(party ~= nil and party.Leader == B, "(setup) wait W4: B is the party's leader now (the base's re-key)")
				H.out(B)
				advance(1.6)
				local snap = H.snapshot({ A, B })
				local ok, why = H.ask(B, "Again", run.Id)
				T.check(ok == false and why == OVER, "wait W4: ... and B (the party's leader now) is refused \"The run is over\"", tostring(why))
				H.untouched("wait W4", { A, B }, snap)
			end
			H.settle()
		end
	end

	-- W5: the leader at the clear qualified in no room (the control first: rooms 1 and 4, the least that clears the
	-- floor); W8's non-qualifier: a member who fought room 1 only (a chest, no ClearedFloor) is not in the record
	function X.w5(A, B, N)
		for pass = 1, 3 do
			advance(1.6)
			local players = pass == 3 and { A, B, N } or { A, B }
			local run = H.floorRun(players, 3)
			if not run then
				T.fail("(setup) wait W5: no run")
				return
			end
			local mark = H.mark()
			for room = 1, 4 do
				local fighters = { B.UserId }
				if pass ~= 2 then
					fighters[#fighters + 1] = A.UserId
				end
				if pass == 3 and room == 1 then
					fighters[#fighters + 1] = N.UserId
				end
				if pass == 1 and room ~= 1 and room ~= 4 then
					fighters = { B.UserId }
				end
				run.Room = room
				run.State = "Fight"
				run.Battle = nil
				H.DGS().Dg.onRoomEnd(run, { Reason = "Cleared", Duration = 30, Fighters = fighters, Damage = {}, Hp = { [2] = 0 } }, nil)
				advance(0.1)
			end
			H.DGS().Dg.enterTreasure(run)
			advance(0.1)
			local mA = run.Members[A.UserId]
			if pass == 1 then
				T.check(mA ~= nil and mA.ClearedFloor == true and H.phase(run.Id) == "Wait" and #H.restart(A, "Open", mark, run.Id) == 1, "wait W5 (control): the leader qualifying (rooms 1 and 4): the record is born")
			elseif pass == 2 then
				T.check(mA ~= nil and mA.ClearedFloor ~= true and H.record(run.Id) == nil and #H.restart(A, nil, mark) == 0 and #H.restart(B, nil, mark) == 0,
					"wait W5: the leader at the clear qualified in no room (ClearedFloor not true): no record, no Restart message to anyone")
			else
				local mN = run.Members[N.UserId]
				T.check(mN ~= nil and mN.ClearedFloor ~= true and run.Chests[N.UserId] == "Closed", "(setup) wait W8: N fought room 1 only: a chest, no ClearedFloor")
				T.check(#H.restart(A, "Open", mark, run.Id) == 1 and #H.restart(B, "Open", mark, run.Id) == 1 and #H.restart(N, nil, mark) == 0,
					"wait W8: A and B are the record; N (no ClearedFloor) gets no Restart message")
			end
			for i = #players, 1, -1 do
				H.out(players[i])
			end
			advance(0.2)
			if pass == 3 then
				advance(1.4)
				local a = H.now()
				local ok, why = H.ask(A, "Again", run.Id)
				advance(0.1)
				local snapN = H.snapshot({ N }) -- [fix round 2, review minor 4] the refused request's untouched triple
				local stray = H.ask(N, "Stay", true, run.Id)
				local ackAt = H.now()
				H.ask(B, "Stay", true, run.Id)
				local r = H.started(A, a, ackAt)
				T.check(ok == true and r ~= nil and H.St().runOf[B] == r and stray ~= true and H.St().runOf[N] == nil and not H.bound(N), "wait W8: ... the restart starts with A and B; N's \"Stay\" is a stranger's (not taken, not bound)", tostring(why))
				H.untouched("wait W8 (N's \"Stay\")", { N }, snapN)
				T.eq(#H.restart(N, nil, mark), 0, "wait W8: N gets no Restart message for this run, ever")
			end
			H.settle()
		end
	end

	-- W6: member C quits in the walk to the boss room's door; A and B are the record
	function X.w6(A, B, C)
		advance(1.6)
		local run = H.floorRun({ A, B, C }, 3)
		if not run then
			T.fail("(setup) wait W6: no run")
			return
		end
		local mark = H.mark()
		for room = 1, 4 do
			H.roomEnds(run, room)
		end
		H.out(C)
		advance(0.2)
		H.DGS().Dg.enterTreasure(run)
		advance(0.1)
		T.check(#H.restart(A, "Open", mark, run.Id) == 1 and #H.restart(B, "Open", mark, run.Id) == 1 and #H.restart(C, nil, mark) == 0, "wait W6: A and B get the birth Open; C, who quit before the treasure room, gets nothing")
		H.out(B)
		H.out(A)
		advance(1.6)
		local a = H.now()
		local ok, why = H.ask(A, "Again", run.Id)
		advance(0.1)
		local snapC = H.snapshot({ C }) -- [fix round 2, review minor 4] the refused request's untouched triple
		local stay = H.ask(C, "Stay", true, run.Id)
		local ackAt = H.now()
		H.ask(B, "Stay", true, run.Id)
		local r = H.started(A, a, ackAt)
		T.check(ok == true and r ~= nil and H.St().runOf[B] == r and stay ~= true and H.St().runOf[C] == nil and not H.bound(C), "wait W6: the restart starts with A and B; C's \"Stay\" is a stranger's (not taken, not bound)", tostring(why))
		H.untouched("wait W6 (C's \"Stay\")", { C }, snapC)
		T.eq(#H.restart(C, nil, mark), 0, "wait W6 (W8): C gets no Restart message for this run, ever")
		H.settle()
	end

	-- W7: record member B walks out first and starts a pad Solo run in the wait: left out at the start, no toast
	function X.w7(A, B, C)
		local run, markT = H.waitRun({ A, B, C })
		if not run then
			return
		end
		H.out(B)
		advance(0.3)
		local own = H.floorRun({ B }, 1)
		T.check(own ~= nil and H.phase(run.Id) == "Wait", "wait W7: a member's bind (B's pad Solo) kills nothing: the record still waits")
		H.out(C)
		H.out(A)
		advance(1.6)
		local markA = H.mark()
		local a = H.now()
		local ok, why = H.ask(A, "Again", run.Id)
		advance(0.1)
		local goB, goC = #H.restart(B, "Go", markA, run.Id), #H.restart(C, "Go", markA, run.Id)
		local ackAt = H.now()
		H.ask(C, "Stay", true, run.Id)
		H.ask(B, "Stay", true, run.Id)
		local r = H.started(A, a, ackAt)
		T.check(ok == true and goB == 0 and goC == 1, "wait W7: the leader's tap after the last exit is accepted; B, busy in a run at the accept, gets no Go", tostring(why))
		T.check(r ~= nil and H.St().runOf[C] == r and own ~= nil and H.St().runOf[B] == own and r.Members[B.UserId] == nil, "wait W7: B is not in the restarted run (still in their own)")
		local offs = H.restart(B, "Off", markA, run.Id)
		T.check(r ~= nil and #offs == 1 and offs[1].time >= r.Started - 1e-6 and #H.toasts(B, markA) == 0, "wait W7: ... one Off at the start, no toast", H.kinds(B, markT, run.Id))
		H.settle()
	end

	-- W9: the leader at the clear is bound to another run: a pad Solo, a late join at once, a queued late join (all in
	-- WAIT), a late join in OPEN. The control: a member's late join kills nothing
	function X.w9(add, A, B)
		local O = add(H.player("WaitHost", 0))
		local labels = { "a pad Solo", "a late join at once", "a queued late join (tickQueue)", "a late join in OPEN" }
		for variant = 1, 4 do
			local label = labels[variant]
			local run, markT = H.waitRun({ A, B })
			if not run then
				return
			end
			H.out(A)
			advance(0.3)
			if variant == 4 then
				H.out(B) -- the window opens first
				advance(0.2)
			end
			local phase = H.phase(run.Id)
			local host, bindAt, markB
			if variant == 1 then
				H.toPad(A)
				advance(0.05)
				markB = H.mark()
				bindAt = H.now()
				local okS, idS = H.DGS().StartSolo(A, 1)
				host = okS and H.St().runs[idS] or nil
			else
				host = H.floorRun({ O }, 1)
				if host then
					H.toPad(A)
					advance(0.05)
					if variant == 3 then
						host.Transit = true
					end
					markB = H.mark()
					bindAt = H.now()
					local okJ, whyJ = H.DGS().JoinParty(A, O.UserId)
					if variant == 3 then
						T.check(okJ == true and H.St().joinQueue[A] ~= nil and H.phase(run.Id) == "Wait", "(setup) wait W9: the leader waits in the host's join queue; the record still waits", tostring(whyJ))
						host.Transit = nil
						local stop = H.now() + 2
						while H.St().runOf[A] ~= host and H.now() < stop do
							advance(FRAME)
						end
						bindAt = H.now()
					else
						T.check(okJ == true, "(setup) wait W9 (" .. label .. "): the join is taken", tostring(whyJ))
					end
				end
			end
			T.check(host ~= nil and H.St().runOf[A] == host and phase == (variant == 4 and "Open" or "Wait"), "(setup) wait W9 (" .. label .. "): the leader at the clear is bound to another run", tostring(phase))
			local offs = markB and H.restart(B, "Off", markB, run.Id) or {}
			local inStep = #offs == 1 and offs[1].time > bindAt - FRAME - 1e-6 and offs[1].time <= bindAt + 1e-6
			T.check(H.record(run.Id) == nil and inStep and markB ~= nil and #H.restart(A, "Off", markB, run.Id) == 1,
				"wait W9 (" .. label .. "): the record dies at that bind: one Off to each member, in the bind's step", H.kinds(B, markT, run.Id) .. " / " .. H.kinds(A, markT, run.Id))
			if variant ~= 4 then
				local markE = H.mark()
				H.out(B)
				advance(0.2)
				T.eq(#H.restart(B, nil, markE) + #H.restart(A, nil, markE), 0, "wait W9 (" .. label .. "): no For later")
			end
			H.settle()
			advance(1.6)
			local snap = H.snapshot({ A, B })
			local ok, why = H.ask(A, "Again", run.Id)
			T.check(ok == false and why == OVER, "wait W9 (" .. label .. "): no tap is taken later (\"The run is over\"); nothing starts for them", tostring(why))
			H.untouched("wait W9 (" .. label .. ")", { A, B }, snap)
		end
		-- the control: a member's late join in the wait kills nothing
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		H.out(B)
		advance(0.3)
		local host = H.floorRun({ O }, 1)
		H.toPad(B)
		advance(0.05)
		local okJ = host ~= nil and H.DGS().JoinParty(B, O.UserId)
		T.check(okJ == true and H.St().runOf[B] == host and H.phase(run.Id) == "Wait", "wait W9 (control): a member's late join in the wait kills nothing")
		H.out(A)
		advance(1.6)
		local ok, why = H.ask(A, "Again", run.Id)
		T.check(ok == true, "wait W9 (control): ... the leader's tap after the last exit is accepted", tostring(why) .. " / " .. H.kinds(A, markT, run.Id))
		advance(NOTE + GRACE + LOOP + 0.2)
		H.settle()
	end

	-- W10: member B is the last one inside and leaves the game (also hc_i2_staggered X3)
	function X.w10(add, A)
		local B = add(H.player("WaitLastGone", 0))
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		H.out(A)
		advance(0.3)
		local markE = H.mark()
		Mock.RemovePlayer(B)
		local e = H.now()
		local n, at = H.fors(A, markE, run.Id)
		T.check(run.EndReason == "Disconnect" and n == 1 and at ~= nil and math.abs(at - e) < 1e-6, "wait W10: the last one inside leaves the game: EndReason \"Disconnect\", the For to A in that step",
			tostring(run.EndReason) .. " / " .. H.kinds(A, markT, run.Id))
		advance(1.6)
		local markA = H.mark()
		local ok, why = H.ask(A, "Again", run.Id)
		local r = H.St().runOf[A]
		local go = H.lastRestart(A, "Go", markA, run.Id) or {}
		T.check(ok == true and r ~= nil and r ~= run and #r.Order == 1 and go.In == 0, "wait W10: A's tap starts A's run (solo, the \"nobody else\" In = 0)", tostring(why) .. " " .. H.show(go))
		H.settle()
	end

	-- W11 (and W16's timer variant): everybody waits out the treasure timer
	function X.w11(A, B, C)
		local run, markT = H.waitRun({ A, B, C })
		if not run then
			return
		end
		local tEntry = run.StateAt or H.now()
		local ts = H.treasureSeconds()
		local early = false
		while run.State == "Treasure" and H.now() < tEntry + ts + 2 do
			advance(LOOP / 2)
			if run.State == "Treasure" and (H.fors(A, markT, run.Id) > 0 or H.phase(run.Id) ~= "Wait") then
				early = true
			end
		end
		local e = run.EndedAt
		T.check(run.EndReason == "Cleared" and not early and type(e) == "number" and e >= tEntry + ts - 1e-6, "wait W11: the record was WAIT for the whole treasure time (no For before the timer's End)", tostring(run.EndReason))
		local okOrder, why = true, nil
		for _, p in ipairs({ A, B, C }) do
			local ends, fors, endAt, forAt = 0, 0, nil, nil
			for i, ev in ipairs(K.remotesFor("DungeonState", p.UserId, markT)) do
				if ev.args[1] == "End" then
					ends = ends + 1
					endAt = i
				elseif ev.args[1] == "Restart" and type(ev.args[2]) == "table" and ev.args[2].For ~= nil then
					fors = fors + 1
					forAt = i
					if type(e) ~= "number" or math.abs(ev.time - e) > 1e-6 then
						okOrder, why = false, p.Name .. ": the For is not in the End's step"
					end
				end
			end
			if not (ends == 1 and fors == 1 and forAt > endAt) then
				okOrder, why = false, p.Name .. fmt(": %d End, %d For", ends, fors)
			end
		end
		T.check(okOrder, "wait W11: one End each and, in the same step after them, one For to each", why)
		if type(e) ~= "number" then
			H.settle()
			return
		end
		-- the leader's tap in the first 4 s: r2's timer path (FreeAt = End + 4); every member still bound to the ended run gets the Go
		H.at(e + 1)
		local markA = H.mark()
		local a = H.now()
		local ok, whyA = H.ask(A, "Again", run.Id)
		local gB, gC = H.lastRestart(B, "Go", markA, run.Id) or {}, H.lastRestart(C, "Go", markA, run.Id) or {}
		T.check(ok == true and H.St().runOf[B] == run and gB.In == NOTE and gC.In == NOTE, "wait W16 (the timer variant): the tap 1 s after the timer's End: every member still bound to the ended run gets the Go (D19's tolerance), In = 3",
			tostring(whyA) .. " " .. H.show(gB))
		advance(0.1)
		local ackAt = H.now()
		H.ask(B, "Stay", true, run.Id)
		H.ask(C, "Stay", true, run.Id)
		local r = H.started(A, a, ackAt)
		T.check(r ~= nil and r ~= run and H.St().runOf[B] == r and H.St().runOf[C] == r and r.Started >= e + RETURN - 1e-6, "wait W11: ... the run starts with all three, never before the ended run let go (End + 4 s)",
			r and fmt("%.2f s after the End", r.Started - e) or "no run")
		H.settle()
	end

	-- W12: the leader walks out first; B stays inside until the treasure timer
	function X.w12(A, B)
		local run, markT = H.waitRun({ A, B })
		if not run then
			return
		end
		local tEntry = run.StateAt or H.now()
		advance(1.0)
		H.out(A)
		local refused, other, tries, moved = 0, nil, 0, nil
		while run.State == "Treasure" and tries < 40 do
			advance(2)
			tries = tries + 1
			if run.State == "Treasure" then
				-- [fix round 1, review F10] each refused tap moves nothing (the snapshot of its own step: the treasure
				-- timer's End pays the chests later, which is the run's, not the tap's)
				local snapT = H.snapshot({ A, B })
				local ok, why = H.ask(A, "Again", run.Id)
				if ok == false and why == "Waiting for the party" then
					refused = refused + 1
				else
					other = other or (tostring(ok) .. " " .. tostring(why))
				end
				moved = moved or H.untouchedWhy({ A, B }, snapT)
			end
		end
		local ts = H.treasureSeconds()
		T.check(refused >= 15 and other == nil and run.EndReason == "Cleared" and type(run.EndedAt) == "number" and run.EndedAt <= tEntry + ts + LOOP + 1e-6,
			"wait W12: every tap (one each 2 s) is refused \"Waiting for the party\" until the timer's End, 45 s after the entry (plus at most one loop)",
			refused .. " refusals, other " .. tostring(other) .. ", end " .. tostring(run.EndedAt and (run.EndedAt - tEntry)))
		T.check(refused >= 15 and moved == nil, "wait W12: ... every refused tap: nothing starts, no reward moves, one activity a player", moved)
		T.check(H.fors(A, markT, run.Id) == 1 and H.fors(B, markT, run.Id) == 1, "wait W12: ... then the For to both")
		if type(run.EndedAt) == "number" then
			H.at(run.EndedAt + 1.6)
		end
		local ok, why = H.ask(A, "Again", run.Id)
		T.check(ok == true, "wait W12: ... and the leader's next tap is accepted", tostring(why))
		advance(RETURN + 1)
		H.settle()
	end

	-- W14: a member's own rules in the wait: (a) the decline, with and without the bucket drained, (c) a decline sent while
	-- still inside, (b) the ack in the wait is not stored; the controls
	function X.w14(A, B)
		-- the control: the same run without B's decline puts B (acked after the Go) in the run
		local run0 = H.waitRun({ A, B })
		if not run0 then
			return
		end
		H.out(B)
		H.out(A)
		advance(1.6)
		local a0 = H.now()
		H.ask(A, "Again", run0.Id)
		advance(0.1)
		local ack0 = H.now()
		H.ask(B, "Stay", true, run0.Id)
		local r0 = H.started(A, a0, ack0)
		T.check(r0 ~= nil and H.St().runOf[B] == r0, "wait W14 (control): without B's decline, B (acked after the Go) is in the run")
		H.settle()
		-- (a) twice, and (c)
		for _, case in ipairs({ { "a, the bucket drained", true, false }, { "a", false, false }, { "c, still inside", false, true } }) do
			advance(1.6)
			local run, markT = H.waitRun({ A, B })
			if not run then
				return
			end
			if not case[3] then
				H.out(B)
				advance(0.2)
			end
			local drained = case[2] and H.drain(B) or nil
			local markD = H.mark()
			local okD = H.ask(B, "Stay", false, run.Id)
			local offNow = #H.restart(B, "Off", markD, run.Id)
			H.ask(B, "Stay", false, run.Id)
			if case[2] then
				T.check(drained == true, "(setup) wait W14 (" .. case[1] .. "): B's request bucket is empty")
			end
			T.check(okD == true and offNow == 1 and #H.toasts(B, markD) == 0 and H.phase(run.Id) == "Wait", "wait W14 (" .. case[1] .. "): B's decline in the wait is taken: one Off in its step, no toast, the record still waits")
			T.check(#H.restart(B, nil, markD, run.Id) == 1, "wait W14 (" .. case[1] .. "): a second decline sends nothing")
			if case[3] then
				local markIn = H.mark()
				H.out(B)
				advance(0.1)
				T.eq(#H.dstates(B, "End", markIn), 1, "wait W14 (c): B's End still arrives after the Off")
			end
			local markE = H.mark()
			H.out(A) -- the leader at the clear, last inside
			advance(0.1)
			T.check(H.fors(A, markE, run.Id) == 1 and H.fors(B, markE, run.Id) == 0, "wait W14 (" .. case[1] .. "): the last exit's For goes to the leader and not to B")
			advance(1.6)
			local markA = H.mark()
			local a = H.now()
			local ok, why = H.ask(A, "Again", run.Id)
			advance(0.1)
			local snapB = H.snapshot({ B }) -- [fix round 2, review minor 4] the refused request's untouched triple
			local late = H.ask(B, "Stay", true, run.Id)
			local r = H.started(A, a, nil)
			T.check(ok == true and #H.restart(B, "Go", markA, run.Id) == 0 and late ~= true and r ~= nil and H.St().runOf[B] == nil and not H.bound(B) and #r.Order == 1,
				"wait W14 (" .. case[1] .. "): the leader's tap sends no Go to B; B's later \"Stay\", true is not taken; B is not bound, not in the run", tostring(why))
			H.untouched("wait W14 (" .. case[1] .. ", B's later \"Stay\")", { B }, snapB)
			T.eq(#H.restart(B, "Off", markT, run.Id), 1, "wait W14 (" .. case[1] .. "): one Off for B in all")
			H.settle()
		end
		-- (b) B's ack in the wait is not stored; the control: B acking after the Go is in
		for pass = 1, 2 do
			advance(1.6)
			local run, markT = H.waitRun({ A, B })
			if not run then
				return
			end
			H.out(B)
			advance(0.2)
			local markW = H.mark()
			local snapW = H.snapshot({ A, B }) -- [fix round 2, review minor 4] the refused request's untouched triple
			local okW = H.ask(B, "Stay", true, run.Id)
			T.check(okW ~= true and #H.restart(B, nil, markW) == 0 and #H.toasts(B, markW) == 0, "wait W14 (b): B's ack in the wait is not taken: no Off, no toast")
			H.untouched("wait W14 (b) (B's ack in the wait)", { A, B }, snapW)
			H.out(A)
			advance(1.6)
			local a = H.now()
			H.ask(A, "Again", run.Id)
			local ackAt = nil
			if pass == 2 then
				advance(0.1)
				ackAt = H.now()
				H.ask(B, "Stay", true, run.Id)
			end
			local r = H.started(A, a, ackAt)
			if pass == 1 then
				local offs = H.restart(B, "Off", markT, run.Id)
				T.check(r ~= nil and H.St().runOf[B] == nil and #offs == 1 and offs[1].time >= r.Started - 1e-6, "wait W14 (b): B's wait ack was not stored: B is not in the run, one Off for the record, at the start",
					H.kinds(B, markT, run.Id))
			else
				T.check(r ~= nil and H.St().runOf[B] == r, "wait W14 (b, control): B acking after the Go is in")
			end
			H.settle()
		end
	end

	-- W15: the Deferred order. The leader's Player loses its Parent before DungeonService's PlayerRemoving handler runs
	-- (by hand: Parent = nil, PlayerRemoving fired later by Mock.RemovePlayer). The base's tick cannot take such a
	-- player out (Dg.removeMember finds no user id for a Player without a Parent), so the run's end that meets the gone
	-- leader is the treasure timer's, forced here; with a future tick that does take them out it is that one's
	function X.w15(add, B, C)
		for pass = 0, 2 do
			advance(1.6)
			local A = add(H.player("WaitDeferred", 2))
			H.undo[#H.undo + 1] = function()
				Mock.RemovePlayer(A) -- the late handler, whatever fails (a destroyed player is skipped)
			end
			local run, markT = H.waitRun({ A, B, C })
			if not run then
				return
			end
			H.out(B)
			if pass ~= 2 then
				H.out(C)
			end
			advance(0.2)
			local markG = H.mark()
			if pass == 0 then
				-- the control: the Parent kept; the run's end (the timer, forced) opens the window
				run.StateAt = H.now() - 60
				advance(LOOP + 0.2)
				T.check(run.State == "Ending" and H.fors(B, markG, run.Id) == 1 and H.fors(C, markG, run.Id) == 1 and H.phase(run.Id) == "Open",
					"wait W15 (control): the leader's Parent kept: the run's end opens the window (the For to B and C)", H.kinds(B, markT, run.Id))
				H.settle()
			else
				A.Parent = nil -- gone; DungeonService's PlayerRemoving handler has not run yet
				advance(LOOP + 0.1)
				if pass == 1 then
					if run.State ~= "Ending" then
						run.StateAt = H.now() - 60 -- the treasure timer, due now
						advance(LOOP + 0.1)
					end
					T.check(run.State == "Ending", "(setup) wait W15: the run ended with the gone leader not handled yet", tostring(run.EndReason))
					T.check(H.record(run.Id) == nil and #H.restart(B, "Off", markG, run.Id) == 1 and #H.restart(C, "Off", markG, run.Id) == 1 and H.fors(B, markT, run.Id) == 0 and H.fors(C, markT, run.Id) == 0,
						"wait W15: the run's end found the leader gone (not the same Player in the game): DEAD in that step, one Off each, never a For", H.kinds(B, markT, run.Id) .. " / " .. H.kinds(C, markT, run.Id))
				end
				local markH = H.mark()
				Mock.RemovePlayer(A) -- the late handler
				advance(0.1)
				if pass == 2 then
					H.out(C)
					advance(0.3)
					T.check(H.record(run.Id) == nil and #H.restart(B, "Off", markG, run.Id) == 1 and #H.restart(C, "Off", markG, run.Id) == 1 and H.fors(B, markT, run.Id) == 0 and H.fors(C, markT, run.Id) == 0,
						"wait W15 (C still inside): dead at the late handler (or at C's exit): one Off each, never a For", H.kinds(B, markT, run.Id) .. " / " .. H.kinds(C, markT, run.Id))
				else
					T.check(#H.restart(B, nil, markH) == 0 and #H.restart(C, nil, markH) == 0, "wait W15: the late handler sends nothing more")
				end
				advance(1.6)
				local snap = H.snapshot({ B, C })
				local ok, why = H.ask(B, "Again", run.Id)
				T.check(ok == false and why == OVER, "wait W15: B's \"Again\" is refused \"The run is over\"", tostring(why))
				H.untouched("wait W15", { B, C }, snap)
				H.settle()
			end
		end
	end

	-- W16: busy at the accept: B in another pad party, C in another party's join queue, D free (the control: both freed
	-- before the tap)
	function X.w16(add, A, B, C, D)
		local O = add(H.player("WaitBusyHost", 0))
		for pass = 1, 2 do
			advance(1.6)
			local run = H.waitRun({ A, B, C, D })
			if not run then
				return
			end
			H.out(B)
			H.out(C)
			H.out(D)
			advance(0.2)
			H.toPad(B)
			local okP = H.DGS().CreateParty(B, 1)
			local host = H.floorRun({ O }, 1)
			if host then
				host.Transit = true
			end
			H.toPad(C)
			advance(0.05)
			local okJ = host ~= nil and H.DGS().JoinParty(C, O.UserId)
			T.check(okP == true and okJ == true and H.St().joinQueue[C] ~= nil, "(setup) wait W16: B sits in another pad party, C in another party's join queue")
			H.out(A)
			advance(1.6)
			if pass == 2 then
				H.DGS().LeaveParty(B)
				H.DGS().LeaveParty(C)
				advance(0.1)
				T.check(H.St().partyOf[B] == nil and H.St().joinQueue[C] == nil, "(setup) wait W16 (control): B left that party, C's queue entry ended")
			end
			local markA = H.mark()
			local a = H.now()
			local ok, why = H.ask(A, "Again", run.Id)
			advance(0.1)
			local gB, gC, gD = #H.restart(B, "Go", markA, run.Id), #H.restart(C, "Go", markA, run.Id), #H.restart(D, "Go", markA, run.Id)
			local ackAt = H.now()
			for _, p in ipairs({ B, C, D }) do
				H.ask(p, "Stay", true, run.Id)
			end
			local r = H.started(A, a, ackAt)
			if pass == 1 then
				T.check(ok == true and gB == 0 and gC == 0 and gD == 1, "wait W16: B and C, busy at the accept, get no Go; D gets it", tostring(why))
				T.check(r ~= nil and H.St().runOf[D] == r and r.Members[B.UserId] == nil and r.Members[C.UserId] == nil, "wait W16: D (acked) is in; B and C are not")
				T.check(r ~= nil and #H.restart(B, "Off", markA, run.Id) == 1 and #H.restart(C, "Off", markA, run.Id) == 1 and #H.toasts(B, markA) == 0 and #H.toasts(C, markA) == 0,
					"wait W16: ... B and C get one Off each at the start, no toast")
				H.DGS().LeaveParty(B)
				H.DGS().LeaveParty(C)
			else
				T.check(ok == true and gB == 1 and gC == 1 and gD == 1 and r ~= nil and H.St().runOf[B] == r and H.St().runOf[C] == r and H.St().runOf[D] == r, "wait W16 (control): B and C freed before the tap: both get the Go, ack and are in", tostring(why))
			end
			H.settle()
		end
	end

	-- W17 (the dungeon's hooks): each swapped for one that raises, the base path whole; the controls are the cases above
	-- (W1: the birth and the run's end; W2: the leave; W9: the bind; W13 in hc_i2_restart_timing: the tick; X12 in
	-- hc_i2_exploits: the shutdown)
	function X.w17(add, A, B)
		local dg = H.DGS().Dg
		local St = H.St()
		-- the birth raising: the treasure as on the base, no record, no Restart message
		local back = H.raising(dg, "restartBirth", "wait W17 (the birth)")
		if back then
			local run, markT = H.waitRun({ A, B })
			if run then
				local closed = run.Chests[A.UserId] == "Closed" and run.Chests[B.UserId] == "Closed"
				run.StateAt = H.now() - 60 -- the treasure timer, due at the next loop
				advance(LOOP + 0.2)
				T.check(closed and run.EndReason == "Cleared" and #H.dstates(A, "End", markT) == 1 and #H.dstates(B, "End", markT) == 1,
					"wait W17 (the birth raises): the treasure works as on the base (a Closed chest each, the timer ends it \"Cleared\", every End sent)")
				T.check(H.record(run.Id) == nil and #H.restart(A, nil, markT) == 0 and #H.restart(B, nil, markT) == 0, "wait W17 (the birth raises): ... no record, no Restart message")
			end
			back()
			H.settle()
		end
		-- the run's end raising: endRun returns true, every End sent, Finished by EndedAt + RETURN_DELAY + a loop, RunEnded once
		back = H.raising(dg, "restartRunEnd", "wait W17 (the run's end)")
		if back then
			local run, markT = H.waitRun({ A, B })
			if run then
				local fired = 0
				local conn = H.DGS().RunEnded:Connect(function(id)
					if id == run.Id then
						fired = fired + 1
					end
				end)
				local markE = H.mark()
				local okE = H.DGS().Dg.endRun(run, true, "Cleared")
				local e = H.now()
				-- [fix round 1, review F14] the hook raised: nothing opened the window, the record still waits
				local stillWait = H.phase(run.Id) == "Wait"
				H.at(e + RETURN + LOOP + 0.1)
				conn:Disconnect()
				T.check(okE == true and #H.dstates(A, "End", markT) == 1 and #H.dstates(B, "End", markT) == 1 and run.Finished == true and fired == 1,
					"wait W17 (the run's end raises): endRun returns true, every End sent, the run Finished in time, RunEnded fired once", tostring(okE) .. ", fired " .. fired)
				-- [fix round 1, review F14, lane note 6.1 [r4]] which path ends that record: the loop's safety net (Dg.restartTick:
				-- a WAIT record whose run let go), at most one loop after Finished; never a For, one Off each, no toast
				T.check(stillWait and H.record(run.Id) == nil and not H.holds(A) and not H.holds(B) and #H.restart(A, "Off", markT, run.Id) == 1 and #H.restart(B, "Off", markT, run.Id) == 1
					and H.fors(A, markT, run.Id) == 0 and H.fors(B, markT, run.Id) == 0 and #H.toasts(A, markE) == 0 and #H.toasts(B, markE) == 0,
					"wait W17 (the run's end raises): the record stays WAIT (no For); once its run let go the loop's net kills it: one Off each, no toast",
					tostring(stillWait) .. " / " .. H.kinds(A, markT, run.Id) .. " / " .. H.kinds(B, markT, run.Id))
			end
			back()
			H.settle()
		end
		-- the leave raising: the leaver is out of their pad party and of every St table (a member of a party, then a leader)
		back = H.raising(dg, "restartLeave", "wait W17 (the leave)")
		if back then
			for _, leads in ipairs({ false, true }) do
				local P = add(H.player("WaitLeaveRaise", 0))
				local Q = add(H.player("WaitLeaveMate", 0))
				H.toPad(P)
				H.toPad(Q, 3, 0)
				advance(0.05)
				local host, guest = Q, P
				if leads then
					host, guest = P, Q
				end
				local okC, party = H.DGS().CreateParty(host, 1)
				local okJ = H.DGS().JoinParty(guest, host.UserId)
				H.ask(P, "Open")
				local uid = P.UserId
				Mock.RemovePlayer(P)
				advance(0.2)
				local left = nil
				for _, name in ipairs({ "joinQueue", "buckets", "cooldowns", "toasts", "lobbyDirty", "lobbySent", "strikes", "runOf", "partyOf" }) do
					if type(St[name]) == "table" and St[name][P] ~= nil then
						left = left or name
					end
				end
				local inParty = type(party) == "table" and party.Members[uid] ~= nil
				for _, id in ipairs(type(party) == "table" and party.Order or {}) do
					inParty = inParty or id == uid
				end
				local out
				if leads then
					out = St.parties[uid] == nil and St.partyOf[Q] == nil
				else
					out = not inParty and St.partyOf[Q] == party
				end
				T.check(okC == true and okJ == true and out and left == nil, "wait W17 (the leave raises, the leaver " .. (leads and "leads" or "is a member") .. "): out of the pad party (" .. (leads and "removed" or "not in its Members / Order") .. "), nothing of them left in St",
					tostring(left))
				H.DGS().LeaveParty(Q)
			end
			back()
		end
		-- the bind raising: Dg.begin and a late join bind and start as on the base
		back = H.raising(dg, "restartBind", "wait W17 (the bind)")
		if back then
			local run = H.floorRun({ A, B }, 1)
			local R = add(H.player("WaitBindJoin", 0))
			H.toPad(R)
			advance(0.05)
			local okJ = run ~= nil and H.DGS().JoinParty(R, A.UserId)
			T.check(run ~= nil and St.runOf[A] == run and St.runOf[B] == run and okJ == true and St.runOf[R] == run, "wait W17 (the bind raises): Dg.begin and a late join bind and start as on the base")
			back()
			H.settle()
		end
		-- the tick raising: another run's treasure timer still ends it
		back = H.raising(dg, "restartTick", "wait W17 (the tick)")
		if back then
			local run = H.waitRun({ A, B })
			if run then
				run.StateAt = H.now() - 60
				advance(LOOP + 0.2)
				T.check(run.State == "Ending" and run.EndReason == "Cleared", "wait W17 (the tick raises): the treasure timer still ends the run", tostring(run.EndReason))
			end
			back()
			H.settle()
		end
		-- the shutdown raising: every run ends "Shutdown", every party is removed
		back = H.raising(dg, "restartShutdown", "wait W17 (the shutdown)")
		if back then
			local run = H.floorRun({ A }, 1)
			local Z = add(H.player("WaitShutParty", 0))
			H.toPad(Z)
			local okZ = H.DGS().CreateParty(Z, 1)
			H.DGS().Shutdown()
			H.DGS().SetClosing(false)
			advance(0.3)
			T.check(run ~= nil and run.EndReason == "Shutdown" and okZ == true and St.partyOf[Z] == nil and next(St.parties) == nil, "wait W17 (the shutdown raises): every run ends \"Shutdown\", every party is removed")
			back()
			H.settle()
		end
	end

	S.hc_i2_wait = H.scenario("hc_i2_wait", function(add)
		local t = H.team(add, 4, "Wait")
		local A, B, C, D = t[1], t[2], t[3], t[4]
		X.w1(A, B)
		X.w2(add, B)
		X.w3(A, B)
		X.w4(A, B)
		X.w5(A, B, C)
		X.w6(A, B, C)
		X.w7(A, B, C)
		X.w9(add, A, B)
		X.w10(add, A)
		X.w14(A, B)
		X.w15(add, B, C)
		X.w16(add, A, B, C, D)
		X.w11(A, B, C)
		X.w12(A, B)
		X.w17(add, A, B)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_ack
	------------------------------------------------------------------------------------------------
	-- a party record of `players` (the leader first), out through the Exit prompt, the leader's "Again" accepted:
	-- the ended run, the mark before the accept, the accept's time, and [fix round 2] a snapshot of `players` at the ended
	-- run's end (it let go, its rewards all paid; before the accept)
	function H.pending(players, action)
		local run = H.cleared(players, 3, "exit")
		if not run then
			return nil
		end
		advance(1.6)
		local fromEnd = H.snapshot(players)
		local mark = H.mark()
		local a = H.now()
		local ok, why = H.ask(players[1], action or "Again", run.Id)
		if not T.check(ok == true, "(setup) the leader's \"" .. (action or "Again") .. "\" is accepted", tostring(why)) then
			H.settle()
			return nil
		end
		return run, mark, a, fromEnd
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
		local snapX = H.snapshot({ M, Z }) -- [fix round 2] the refused requests' untouched triple (the scan beside minor 4)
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
		H.untouched("ack X13 (the member's and the stranger's refused acks)", { M, Z }, snapX)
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
		local snap2 = H.snapshot({ M2 }) -- [fix round 1, review F10]
		local ok2 = H.ask(M2, "Stay", true, run.Id)
		local offNow = #H.restart(M2, "Off", mark)
		T.check(ok1 == true, "ack X29: an ack 0.9 s after the accept is taken")
		T.check(ok2 ~= true and offNow == 1, "ack X29: an ack 1.1 s after the accept is refused, with Off at once")
		H.untouched("ack X29 (the late ack)", { M2 }, snap2)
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
		local joined = H.mark()
		local back = add(H.playerId(name, uid, 0))
		-- the join's own welcome toast (SpotService, WELCOME_DELAY = 4 s after the profile: "Welcome back! ..." / "Pick a
		-- free home ..." / "Every home is taken ...") is the join's, not the record's: it comes before the mark, so the
		-- "no toast" below still counts every toast after the mark
		local waited = 0
		while #H.toasts(back, joined) == 0 and waited < 6 do
			advance(0.25)
			waited = waited + 0.25
		end
		local welcome = H.toasted(back, "Welcome back! Press E at your gate", joined) + H.toasted(back, "Pick a free home: press E at its gate!", joined) + H.toasted(back, "Every home is taken right now.", joined)
		T.check(welcome == 1 and #H.toasts(back, joined) == 1, "(setup) ack X31: the rejoined player's one toast before the mark is the join's welcome", table.concat(H.toasts(back, joined), " | "))
		advance(0.5)
		local mark = H.mark()
		local a = H.now()
		local ok, why = H.ask(L, "Again", run.Id)
		advance(0.1)
		local ackAt = H.now()
		local snapB = H.snapshot({ back }) -- [fix round 2, review minor 4] the refused request's untouched triple
		local forged = H.ask(back, "Stay", true, run.Id)
		H.ask(M2, "Stay", true, run.Id)
		local r = H.started(L, a, ackAt)
		T.check(ok == true and r ~= nil and H.St().runOf[M2] == r, "ack X31 (control): the member who stayed in the game and acked is in the run", tostring(why))
		T.check(forged ~= true and H.St().runOf[back] == nil and not H.bound(back) and #H.toasts(back, mark) == 0 and #H.restart(back, "Go", mark) == 0,
			"ack X31: a member who left the game and joined again (the same UserId) is not a member: no Go, the ack ignored, not bound, no toast")
		H.untouched("ack X31 (the rejoined member's \"Stay\")", { back }, snapB)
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
	-- value right after the start moment): the ended run, the mark, the leader's run afterwards, and [fix round 1] the
	-- snapshot of both players taken just before `breakIt` (the ended run's rewards all paid: it ended on the Exit path)
	function H.broken(L, M, breakIt)
		local run, mark, a = H.pending({ L, M })
		if not run then
			return nil
		end
		advance(0.1)
		local ackAt = H.now()
		H.ask(M, "Stay", true, run.Id)
		advance(1.0)
		local snap = H.snapshot({ L, M })
		local mend = breakIt and breakIt() or nil
		local r = H.started(L, a, ackAt)
		if mend then
			mend()
		end
		return run, mark, r, snap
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
		local run1, mark1, r1, snap1 = H.broken(L, M, function()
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
		H.untouched("begin fail X19", { L, M }, snap1) -- [fix round 1, review F10]
		H.settle()
		-- X20: the build fails at the start moment
		local OPEN = "The dungeon could not open, try again"
		local builder = St.deps.DungeonBuilder
		local run2, mark2, r2, snap2 = H.broken(L, M, function()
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
		H.untouched("begin fail X20", { L, M }, snap2) -- [fix round 1, review F10]
		H.settle()
		-- X20b [fix round 1, review F3 (R5)]: Dg.begin itself raises inside the restart's start. Lane note 4.4: "If Dg.begin
		-- fails for any reason, the new party is removed, nobody stays in a party without a run, the record is dead"; the
		-- member whose card says Off is free at once (a Solo of their own)
		local dgb = H.DGS().Dg
		local run2b, mark2b, r2b, snap2b = H.broken(L, M, function()
			local real = dgb.begin
			dgb.begin = function(party, readyOnly, restart, ...)
				if restart ~= nil then
					error("hc_i2_begin_fail X20b: Dg.begin raises on purpose")
				end
				return real(party, readyOnly, restart, ...)
			end
			local function mend()
				dgb.begin = real
			end
			H.undo[#H.undo + 1] = mend
			return mend
		end)
		if not run2b then
			return
		end
		local okP, whyP = H.pocketsOwned()
		T.check(r2b == nil and St.runOf[L] == nil and St.runOf[M] == nil and H.runCount() == 0 and not H.bound(L) and not H.bound(M), "begin fail X20b: Dg.begin raises at the start moment: nothing starts, nobody bound")
		T.check(St.partyOf[L] == nil and St.partyOf[M] == nil and St.parties[L.UserId] == nil and H.busyPockets() == 0 and okP,
			"begin fail X20b: ... the new party is removed (no partyOf, no party under the leader), no pocket held", tostring(whyP) .. fmt(", partyOf[L] %s, partyOf[M] %s, parties[L] %s", tostring(St.partyOf[L] ~= nil), tostring(St.partyOf[M] ~= nil), tostring(St.parties[L.UserId] ~= nil)))
		T.check(#H.restart(M, "Off", mark2b) == 1 and #H.toasts(M, mark2b) == 0 and #H.toasts(L, mark2b) <= 1 and H.record(run2b.Id) == nil, "begin fail X20b: ... the member gets one Off and no toast, the record dead",
			table.concat(H.toasts(M, mark2b), " | "))
		H.untouched("begin fail X20b", { L, M }, snap2b)
		local solo = H.floorRun({ M }, 1)
		T.check(solo ~= nil and St.runOf[M] == solo, "begin fail X20b: ... and the member starts a Solo of their own at once")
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
		T.check(own ~= nil and #own.Order == 2, "begin fail (control): after four failed starts the same two start a run at the pad")
		H.settle()
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_messages
	------------------------------------------------------------------------------------------------
	-- [r3] every Restart message `p` got for record `id` after `mark` (a mark before the treasure entry): the four shapes
	-- of 4.3 (the birth Open without For, the For Open with For = 30, Go, Off), the contract's keys only, under 100
	-- bytes, at most one of each and four in all; W8's order on the one remote: the birth Open before any End of that
	-- run, the For Open after the last one
	function X.shape(label, p, id, mark)
		local bad, n, count = nil, 0, { Open = 0, For = 0, Go = 0, Off = 0 }
		local birthAt, forAt, firstEnd, lastEnd, goAt = nil, nil, nil, nil, nil
		-- (the End payload carries no run id: the Ends of this run are the ones after the mark and before its Go)
		for i, e in ipairs(K.remotesFor("DungeonState", p.UserId, mark or 0)) do
			local kind, pl = e.args[1], e.args[2]
			if kind == "End" and type(pl) == "table" and goAt == nil then
				firstEnd = firstEnd or i
				lastEnd = i
			elseif kind == "Restart" and type(pl) == "table" and pl.Id == id then
				n = n + 1
				local good, which
				if pl.Open == true and pl.For == nil then
					which = "Open"
					good = H.only(pl, { "Id", "Open", "Role", "Floor", "Next" })
					birthAt = birthAt or i
				elseif pl.Open == true then
					which = "For"
					good = H.only(pl, { "Id", "Open", "Role", "Floor", "Next", "For" }) and pl.For == WINDOW
					forAt = forAt or i
				elseif pl.Go == true then
					which = "Go"
					goAt = goAt or i
					good = H.only(pl, { "Id", "Go", "Floor", "In" }) and type(pl.Floor) == "number" and type(pl.In) == "number" and pl.In == math.floor(pl.In) and pl.In >= 0
				elseif pl.Off == true then
					which = "Off"
					good = H.only(pl, { "Id", "Off" })
				end
				if which == "Open" or which == "For" then
					good = good and (pl.Role == "Solo" or pl.Role == "Leader" or pl.Role == "Member") and type(pl.Floor) == "number" and (pl.Next == nil or pl.Next == pl.Floor + 1)
				end
				if which then
					count[which] = count[which] + 1
				end
				if not good or type(pl.Id) ~= "string" or H.bytes(pl) >= 100 then
					bad = bad or H.show(pl)
				end
			end
		end
		T.check(n >= 1 and bad == nil, label .. ": every Restart payload is one of the four shapes, the contract's keys only, under 100 bytes", bad or (n .. " messages"))
		T.check(n <= 4 and count.Open <= 1 and count.For <= 1 and count.Go <= 1 and count.Off <= 1, label .. ": at most one of each and four Restart messages for one player and one record",
			fmt("%d messages: %d birth Open, %d For, %d Go, %d Off", n, count.Open, count.For, count.Go, count.Off))
		T.check(birthAt ~= nil and (firstEnd == nil or birthAt < firstEnd), label .. ": (W8) the birth Open came before any End of the run", tostring(birthAt) .. " / first End " .. tostring(firstEnd))
		T.check(forAt == nil or (birthAt ~= nil and forAt > birthAt and (lastEnd == nil or forAt > lastEnd)), label .. ": (W8) the For Open came after the birth Open and after the last End", tostring(forAt) .. " / last End " .. tostring(lastEnd))
	end

	function X.dungeonMessages(add)
		local L = add(H.player("MsgLead", 2))
		local M = add(H.player("MsgMate", 0))
		-- solo, the Exit path: Go, In = 0
		local run, mark, _, markT = H.cleared({ L }, 3, "exit")
		if not run then
			return
		end
		advance(1.6)
		local ok, why = H.ask(L, "Next", run.Id)
		local go = H.lastRestart(L, "Go", mark, run.Id) or {}
		T.check(ok == true and go.In == 0 and go.Floor == 4, "messages X34: solo on the Exit path: Go, In = 0", tostring(why) .. " " .. H.show(go))
		advance(0.2)
		X.shape("messages (solo, the Exit path)", L, run.Id, markT)
		H.settle()
		-- solo, 1 s after a timer-path End: Go, In = 3, the run at End + 4 s
		local runB, markB, eB, markBT = H.cleared({ L }, 3, "timer")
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
		X.shape("messages (solo, the timer path)", L, runB.Id, markBT)
		H.settle()
		-- a party whose members all declined: Go to the leader with the solo In, the start with no grace
		local runC, markC, _, markCT = H.cleared({ L, M }, 3, "exit")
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
		X.shape("messages (the leader of a declined party)", L, runC.Id, markCT)
		X.shape("messages (a member who declined)", M, runC.Id, markCT)
		H.settle()
		-- a party: In is 4 in the timer path's first second, 3 after it
		for _, case in ipairs({ { 0.5, 4 }, { 1.5, 3 } }) do
			local runD, markD, eD, markDT = H.cleared({ L, M }, 3, "timer")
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
			X.shape("messages (a party's leader)", L, runD.Id, markDT)
			X.shape("messages (a party's member)", M, runD.Id, markDT)
			H.settle()
		end
	end

	function X.obbyMessages(add)
		local P = add(H.player("MsgClimb", 0))
		local Q = add(H.player("MsgClimbMate", 0))
		local V = K.V
		-- a solo win: Lead, Next, the accept's broadcast with In = 3 (the party's note, lane hc-obbypay; it was 0)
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
		T.check(first ~= nil and math.abs(first.time - H.now()) < 1e-6 and type(st) == "table" and type(st.Restart) == "table" and st.Restart.Level == "Easy" and st.Restart.In == 3 and H.only(st.Restart, { "Level", "In" }),
			"messages O18: a solo accept is broadcast in its own step: Restart = { Level, In = 3 }", type(st) == "table" and H.show(st.Restart) or "no MatchState")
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
		local runB, _, _, markB = H.cleared({ L, M }, 3, "exit")
		if not runB then
			return
		end
		advance(1.6)
		T.check(#H.restart(L, nil, markB) == 0 and #H.restart(M, nil, markB) == 0, "solo only X35: RestartParty off: a party run's treasure entry and end send nobody a Restart message")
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
		local markC = H.mark()
		H.toTreasure(runC)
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
		end, NOTE + GRACE + 1.5)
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
		local snapS = H.snapshot({ P }) -- [fix round 1, review F10]
		local okS2, whyS2 = H.ask(P, "Solo", 1)
		T.check(at31 and okS2 == false and whyS2 == WALK and H.St().runOf[P] == nil, "pad kept X25: Solo from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyS2))
		H.untouched("pad kept X25 (Solo from 31 studs)", { P }, snapS)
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
		local snapT = H.snapshot({ P })
		local okT2, whyT2 = H.ask(P, "Start")
		T.check(okC2 == true and okT2 == false and whyT2 == WALK, "pad kept X25: Start from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyT2))
		H.untouched("pad kept X25 (Start from 31 studs)", { P }, snapT)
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
		local snapJ = H.snapshot({ P, Q })
		local okJ2, whyJ2 = H.ask(Q, "Join", P.UserId)
		T.check(okJ2 == false and whyJ2 == WALK and H.St().runOf[Q] == nil, "pad kept X25: a late join from 31 studs is refused \"Walk to the Dungeon gate first\"", tostring(whyJ2))
		H.untouched("pad kept X25 (a late join from 31 studs)", { P, Q }, snapJ)
		H.settle()
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_seed_fresh (D11: a restarted run shares no chest roll with the run it restarts)
	------------------------------------------------------------------------------------------------
	-- the base formula's chest inputs two runs share, (floor, seed + slot * 7919), slot 1..CHEST_SLOTS. Since lane hc-chest
	-- no chest reads run.Seed (the roll reads the server-only Dg.chestInput); this pins D11's spacing of the public seeds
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
	-- the real chest inputs two runs share (run.ChestIn, copied at the start; any floor: a kept input on the next floor
	-- rolls a known neighbour)
	function X.sharedInputs(a, b)
		local n = 0
		for s = 1, 4 do
			for t = 1, 4 do
				if a[s] ~= nil and a[s] == b[t] then
					n = n + 1
				end
			end
		end
		return n
	end
	function X.chestIn(run)
		local out = {}
		for s = 1, 4 do
			out[s] = type(run.ChestIn) == "table" and run.ChestIn[s] or nil
		end
		return out
	end
	function X.counter(run)
		return tonumber(tostring(run.Id):match("^D(%d+)$"))
	end
	-- the restarted run against the run it came from
	function X.seedPair(label, old, new, leader)
		local nOld, nNew = X.counter(old), X.counter(new)
		T.eq(X.sharedChests(old.Floor, old.Seed, new.Floor, new.Seed), 0, "seed fresh: " .. label .. ": the public seeds share no base-formula chest input (D11's spacing; run.Seed no longer feeds a chest)")
		local inA, inB = old.In or {}, new.In or {}
		T.check(inA[4] ~= nil and inB[4] ~= nil and X.sharedInputs(inA, inB) == 0, "seed fresh: " .. label .. ": the run's four real chest inputs (run.ChestIn) share none with the run it restarts",
			tostring(X.sharedInputs(inA, inB)) .. " shared")
		T.check(nOld ~= nil and nNew ~= nil and nNew - nOld >= 4, "seed fresh: " .. label .. ": the run counter moved by at least CHEST_SLOTS", tostring(nOld) .. " -> " .. tostring(nNew))
		T.eq(new.Seed, (leader.UserId * 31 + (nNew or 0) * 7919 + new.Floor * 131) % 2147483647, "seed fresh: " .. label .. ": the seed still follows the base rule (runSeed at the new counter)")
	end

	S.hc_i2_seed_fresh = H.scenario("hc_i2_seed_fresh", function(add)
		-- the comparison can fail: two runs one counter step apart share three of four chests (what the pad does today)
		T.eq(X.sharedChests(3, 1000, 3, 1000 + 7919), 3, "seed fresh: (the comparison can fail) a made-up pair one step apart shares three chest inputs")
		T.eq(X.sharedChests(3, 1000, 3, 1000 + 4 * 7919), 0, "seed fresh: (the comparison can pass) a made-up pair four steps apart shares none")
		T.eq(X.sharedInputs({ 11, 12, 13, 14 }, { 21, 22, 23, 11 }), 1, "seed fresh: (the input comparison can fail) a made-up pair sharing one real input is seen")
		local L = add(H.player("SeedLead", 2))
		local runs = {}
		runs[1] = H.cleared({ L }, 3, "exit")
		if not runs[1] then
			return
		end
		runs[1] = { Id = runs[1].Id, Floor = runs[1].Floor, Seed = runs[1].Seed, In = X.chestIn(runs[1]) }
		-- "Again", "Again" (a chain of two), then "Next"
		for i, action in ipairs({ "Again", "Again", "Next" }) do
			advance(1.6)
			local ok, why = H.ask(L, action, runs[i].Id)
			local new = H.St().runOf[L]
			if not T.check(ok == true and new ~= nil and new ~= runs[i], "seed fresh: \"" .. action .. "\" starts a restarted run to read", tostring(why)) then
				return
			end
			runs[i + 1] = { Id = new.Id, Floor = new.Floor, Seed = new.Seed, In = X.chestIn(new) }
			X.seedPair("\"" .. action .. "\" #" .. i, runs[i], runs[i + 1], L)
			H.prep(new)
			H.toTreasure(new)
			H.DGS().Quit(L)
			advance(0.1)
		end
		T.eq(X.sharedChests(runs[1].Floor, runs[1].Seed, runs[3].Floor, runs[3].Seed), 0, "seed fresh: a chain of two \"Again\": the third run's public seed shares no base-formula chest input with the first's")
		T.eq(X.sharedInputs(runs[1].In, runs[3].In), 0, "seed fresh: a chain of two \"Again\": the third run's real chest inputs share none with the first's")
		T.eq(X.sharedInputs(runs[1].In, runs[4].In), 0, "seed fresh: the \"Next\" run's real chest inputs share none with the first run's")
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
		local m2 = H.newMatch(P, m)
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
		local m3 = H.newMatch(P, m2)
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
	-- hc_i2_obby_solo_note (lane hc-obbypay, the owner 2026-12-22, "obby money: fix before live"): alone in the match the
	-- restart waits the party's 3 s note and 0.5 s grace (it started the next frame, so a chain of solo wins paid faster)
	------------------------------------------------------------------------------------------------
	-- the In of every MatchState with a Restart `p` got after `mark`, in order
	function X.counts(p, mark)
		local out = {}
		for _, entry in ipairs(H.mstates(p, mark)) do
			local r = type(entry.state) == "table" and entry.state.Restart
			if type(r) == "table" then
				out[#out + 1] = fmt("%d", r.In)
			end
		end
		return table.concat(out, ",")
	end
	-- `p` restarts the ended match `m` now: is it still up 3.4 s later, and the match that then starts (nil: none)
	function X.afterNote(p, m)
		local a = H.now()
		H.pick(p, "Easy", "Restart")
		H.at(a + NOTE + GRACE - 0.1)
		local stood = H.matchOf(p) == m and m.CleanedUp ~= true and not H.inLobby(p)
		return stood, H.newMatch(p, m, 1)
	end

	S.hc_i2_obby_solo_note = H.scenario("hc_i2_obby_solo_note", function(add)
		local P = add(H.player("SoloNote", 0))
		local Q = add(H.player("SoloNoteMate", 0))
		-- 1. the start is the server's, whatever the client sends in the note
		local m, _, e = H.won({ P }, "Easy", P)
		if not m then
			return
		end
		H.at(e + 1)
		local mark, spies, a = H.mark(), #H.spy.list, H.now()
		H.pick(P, "Easy", "Restart")
		local startAt = a + NOTE + GRACE
		local at = H.pending2(m) and m.Restart.StartAt or nil
		T.check(at ~= nil and math.abs(at - startAt) < 1e-6, "solo note: alone, \"Restart\" sets the start 3.5 s after the tap", at and fmt("%.2f s", at - a) or "nothing is pending")
		local stood = true
		while H.now() < startAt - FRAME - 1e-6 do
			H.pick(P, "Easy", "Restart")
			H.pick(P, "Easy", "Stay")
			advance(FRAME)
			stood = stood and H.matchOf(P) == m and m.CleanedUp ~= true and not H.inLobby(P)
		end
		T.check(stood and H.pending2(m) and m.Restart.StartAt == at, "solo note: 30 \"Restart\" and 30 \"Stay\" a second for the whole note change nothing: the old match stands, the start moment too")
		local seen = H.stepThrough(m, { P }, startAt + 1.0)
		T.check(stood and seen.cleanupAt ~= nil and seen.cleanupAt >= startAt - 1e-6 and seen.cleanupAt <= startAt + 0.25 + FRAME, "solo note: the old match is cleaned up at the start moment (the first match tick at or after it)",
			(stood and seen.cleanupAt) and fmt("%.3f s after the tap", seen.cleanupAt - a) or "before the note was over")
		T.check(#seen.calls == 1 and seen.cleanupAt ~= nil and math.abs(seen.calls[1] - (seen.cleanupAt + FRAME)) < 1e-6, "solo note: ... and one frame later one new match", #seen.calls .. " calls")
		local m2 = H.matchOf(P)
		T.check(m2 ~= nil and m2 ~= m and m2.DifficultyId == "Easy" and #m2.Players == 1 and m2.LeaderUserId == P.UserId and #K.courseFolders() == 1, "solo note (control): the same level again, led by the same player, one course",
			#K.courseFolders() .. " course folders")
		T.check(H.spyCalls(P.UserId, spies) == 0 and H.bad(P, mark) == 0, "solo note: the note pays nothing and shows no refusal")
		local solo = X.counts(P, mark)
		K.endAllMatches({ P })
		-- 2. the count is the one a party's leader gets (a party of two, the member never acks)
		local m3, mark3 = H.tapped({ P, Q }, "Easy", P)
		if not m3 then
			return
		end
		H.newMatch(P, m3)
		local party = X.counts(P, mark3)
		T.check(solo == party and party:sub(1, 1) == "3", "solo note: a solo player gets the same count as a party's leader", solo .. " / " .. party)
		K.endAllMatches({ P, Q })
		-- 3. Leave in the note: home at once, nothing starts, nothing is paid
		local m4, mark4, a4 = H.tapped({ P }, "Easy", P)
		if not m4 then
			return
		end
		advance(1.0)
		local was4 = H.pending2(m4) and H.matchOf(P) == m4
		local spies4 = #H.spy.list
		Mock.FromClient(H.remote("LeaveMatch"), P)
		advance(0.1)
		local home = H.inLobby(P)
		H.at(a4 + NOTE + GRACE + 1.0)
		T.check(was4 and home and H.matchOf(P) == nil and #K.courseFolders() == 0 and H.spyCalls(P.UserId, spies4) == 0 and H.bad(P, mark4) == 0, "solo note: Leave in the note: the lobby at once, no match starts, nothing paid, no toast",
			#K.courseFolders() .. " course folders")
		-- 4. a tap 0.2 s before the end screen ends: the match stays up for the note
		local m5, _, e5 = H.won({ P }, "Easy", P)
		if not m5 then
			return
		end
		H.at(e5 + H.endScreen() - 0.2)
		local stood5, m6 = X.afterNote(P, m5)
		T.check(stood5 and m6 ~= nil, "solo note: a tap 0.2 s before the end screen ends waits the note too, past the match's own deadline")
		K.endAllMatches({ P })
		-- 5. a party whose other member left before the tap is alone: the same note
		local m7, _, e7 = H.won({ P, Q }, "Easy", P)
		if not m7 then
			return
		end
		Mock.FromClient(H.remote("LeaveMatch"), Q)
		H.at(e7 + 1.5)
		local stood7, m8 = X.afterNote(P, m7)
		T.check(stood7 and m8 ~= nil and #m8.Players == 1, "solo note: the last player of a party, alone at the tap, waits the note too")
		K.endAllMatches({ P, Q })
		-- 6. the player leaves the game in the note: nothing starts, no course is left behind
		local G = add(H.player("SoloNoteGone", 0))
		local m9, _, a9 = H.tapped({ G }, "Easy", G)
		if not m9 then
			return
		end
		advance(1.0)
		local was9 = H.pending2(m9) and H.matchOf(G) == m9
		Mock.RemovePlayer(G)
		H.at(a9 + NOTE + GRACE + 1.0)
		T.check(was9 and m9.CleanedUp == true and #K.courseFolders() == 0, "solo note: the player leaves the game in the note: the match is cleaned up, nothing starts", #K.courseFolders() .. " course folders")
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_obby_again_pay (lane hc-obbypay2, owner decision 53, 2026-12-25): a win of a "Play again" match (the same level
	-- again) pays its coins and a smaller win bonus; the pad and "Try <next>" (a new level) keep the full one
	------------------------------------------------------------------------------------------------
	-- the owner's numbers, typed here (never read from Config)
	X.BONUS = {
		full = { Easy = 10, Medium = 20, Hard = 35, Extreme = 60, Saint = 100 },
		again = { Easy = 0, Medium = 5, Hard = 20, Extreme = 45, Saint = 85 },
	}
	-- what the two pickups of each level's course are worth (the course is the same in every match here)
	X.coins = {}
	-- `players` win `m`: the first one picks two tokens up on the way, only `finish` (nil: all) step on the finish, the
	-- others are down. The coins are the course's, never cut (a pet may add to them), and each finisher gets the bonus of
	-- `kind` ("full" / "again") on top, a downed one none: in the payers' calls, in the profile and on the results card
	-- alike. Returns the first player's result, nil when the match was not won
	function X.winPays(label, m, players, kind, finish)
		local id = m.DifficultyId
		label = "again pay: " .. label .. " (" .. id .. ")"
		local from, mark, before = #H.spy.list, H.mark(), {}
		for i, p in ipairs(players) do
			before[i] = H.DS().GetTokens(p)
		end
		local won = H.win(m, players, { tokens = 2, finish = finish })
		advance(0.3)
		if not T.check(won, "(setup) " .. label .. ": the match was won", tostring(m.State) .. " / " .. tostring(m.Reason)) then
			return nil
		end
		X.coins[id] = X.coins[id] or m.TeamTokens
		local picked = m.Tokens[players[1]] or 0
		T.check(X.coins[id] > 0 and m.TeamTokens == X.coins[id] and picked >= m.TeamTokens, label .. ": the two pickups pay what they are worth on this course, not less",
			fmt("worth %s, now %s, paid %s", tostring(X.coins[id]), tostring(m.TeamTokens), tostring(picked)))
		for i, p in ipairs(players) do
			local want = (finish == nil or H.has(finish, p)) and X.BONUS[kind][id] or 0
			local coins, paid, res = m.Tokens[p] or 0, H.paid(p.UserId, "Tokens", from), H.result(p, mark) or {}
			T.check(paid == coins + want and H.DS().GetTokens(p) - before[i] == paid and res.MatchTokens == coins and res.Bonus == want,
				label .. ": " .. p.Name:gsub("%d+$", "") .. " is paid the coins and a win bonus of " .. want .. ", and the card says so",
				fmt("%s coins; paid %s, profile %+d, card %s + %s", tostring(coins), tostring(paid), H.DS().GetTokens(p) - before[i], tostring(res.MatchTokens), tostring(res.Bonus)))
		end
		return H.result(players[1], mark)
	end
	-- the leader's tap on the results card, through the real remote ("Restart" + whatever a modified client adds) -> the
	-- new match on `level`
	function X.tapTo(p, m, level, ...)
		advance(0.7)
		Mock.FromClient(H.remote("ObbyPick"), p, level, "Restart", ...)
		local m2 = H.newMatch(p, m)
		return T.check(m2 ~= nil and m2.DifficultyId == level, "(setup) again pay: the tap starts a match on " .. level, tostring(m2 and m2.DifficultyId)) and m2 or nil
	end
	-- `p` alone on the obby pad, its countdown out -> the match
	function X.fromPad(p, level)
		K.enterPortal(p, level)
		K.waitFor(function()
			return H.matchOf(p) ~= nil
		end, K.config().Match.PartyCountdown + 6)
		local m = H.matchOf(p)
		return T.check(m ~= nil and m.DifficultyId == level, "(setup) again pay: the pad starts a match on " .. level, tostring(m and m.DifficultyId)) and m or nil
	end

	S.hc_i2_obby_again_pay = H.scenario("hc_i2_obby_again_pay", function(add)
		local cb = H.CB()
		local seeds = { Easy = 424201, Medium = 424202, Hard = 424203, Extreme = 424204, Saint = 424205 }
		local realLayout = cb.GenerateLayout
		H.swap(cb, "GenerateLayout", function(levelId, _)
			return realLayout(levelId, seeds[levelId])
		end)
		X.coins = {}
		-- 1. one player's way up: the pad, then "Try <next>" on each level its win opens: the full bonus on all five
		local P = add(H.player("AgainPay", 0))
		local m = X.fromPad(P, "Easy")
		local res = m and X.winPays("from the pad", m, { P }, "full")
		for _, level in ipairs({ "Medium", "Hard", "Extreme", "Saint" }) do
			if not res then
				return
			end
			T.check(res.Next == level, "(setup) again pay: the win opens " .. level .. " and offers it", tostring(res.Next))
			m = X.tapTo(P, m, level)
			res = m and X.winPays("Try " .. level .. ", a new level", m, { P }, "full")
		end
		-- 2. Play again there: the smaller bonus, whatever a modified client writes behind the mode
		m = res and X.tapTo(P, m, "Saint", "portal", { Again = false, Bonus = 100 })
		res = m and X.winPays("Play again", m, { P }, "again")
		-- 3. a match from outside with the full bonus, then Play again (Medium: the party below)
		for _, level in ipairs({ "Extreme", "Hard", "Easy" }) do
			if not res then
				return
			end
			K.endAllMatches({ P })
			m = H.obby({ P }, level, P)
			res = m and X.winPays("a fresh match", m, { P }, "full")
			m = res and X.tapTo(P, m, level)
			res = m and X.winPays("Play again", m, { P }, "again")
		end
		-- 4. a chain stays on the smaller bonus; back through the pad the full one is there again
		m = res and X.tapTo(P, m, "Easy")
		res = m and X.winPays("Play again once more", m, { P }, "again")
		K.endAllMatches({ P })
		K.leavePortalArea(P)
		advance(5)
		m = res and X.fromPad(P, "Easy")
		res = m and X.winPays("from the pad after two Play again wins", m, { P }, "full")
		K.endAllMatches({ P })
		K.leavePortalArea(P)
		-- 5. a party of two: the same rule for the leader and the member; who is down at the finish gets none, as before
		local L = add(H.player("AgainPayLead", 0))
		local M = add(H.player("AgainPayMate", 0))
		m = H.obby({ L, M }, "Medium", L)
		res = m and X.winPays("a party's first match", m, { L, M }, "full")
		for _, up in ipairs({ { L, M }, { L } }) do
			if not res then
				return
			end
			advance(0.7)
			H.pick(L, "Medium", "Restart")
			advance(0.2)
			H.pick(M, "Medium", "Stay")
			local m2 = H.newMatch(L, m)
			if not T.check(m2 ~= nil and H.matchOf(M) == m2, "(setup) again pay: the party's Play again takes both along") then
				return
			end
			m = m2
			res = X.winPays((#up == 2) and "a party's Play again" or "a party's Play again, the member down at the finish", m, { L, M }, "again", up)
		end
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
		local snapT = H.snapshot({ L, M }) -- [fix round 1, review F10] after the lost match's own end
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == m and not H.pending2(m) and H.level(L) == lv, "obby exploits O1: \"Restart\" after a timeout: nothing, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		H.untouched("obby exploits O1 (after a timeout)", { L, M }, snapT)
		advance(H.endScreen() + 0.5)
		T.check(H.matchOf(L) == nil and H.inLobby(L), "(setup) O1: the lost match was cleaned up at its deadline")
		local snapC = H.snapshot({ L, M })
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == nil and H.level(L) == lv, "obby exploits O1: \"Restart\" after the cleanup: no match, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		H.untouched("obby exploits O1 (after the cleanup)", { L, M }, snapC)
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
		local snapD = H.snapshot({ L, M }) -- [fix round 1, review F10]
		H.pick(L, "Medium", "Restart")
		advance(0.5)
		T.check(H.matchOf(L) == m2 and not H.pending2(m2) and H.level(L) == lv, "obby exploits O1: \"Restart\" after a defeat: nothing, the attribute unchanged", tostring(lv) .. " -> " .. tostring(H.level(L)))
		H.untouched("obby exploits O1 (after a defeat)", { L, M }, snapD)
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
		local snap2 = H.snapshot({ L, M }) -- [fix round 2, review minor 4] the refused request's untouched triple
		H.pick(L, "Medium", "Restart")
		advance(0.3)
		T.check(startAt ~= nil and H.pending2(m) and m.Restart.Level == "Easy" and m.Restart.StartAt == startAt, "obby exploits O5: a second \"Restart\" changes nothing: the first one's level and start moment stand")
		H.untouched("obby exploits O5 (a second \"Restart\")", { L, M }, snap2)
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
		local snapM = H.snapshot({ L, M }) -- [fix round 2, review minor 4] the refused request's untouched triple
		H.pick(M, "Easy", "Restart")
		advance(0.5)
		local st = H.lastState(M, markC)
		T.check(was and not H.pending2(m3) and H.matchOf(M) == m3 and H.level(M) == lvM, "obby exploits O5: after the leader cancels by leaving nobody can restart: the member's \"Restart\" does nothing")
		H.untouched("obby exploits O5 (the member's \"Restart\" after the cancel)", { L, M }, snapM)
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
		local snapB = H.snapshot({ B2 }) -- [fix round 2, review minor 4] the refused request's untouched triple
		H.pick(B2, "Easy", "Stay")
		H.pick(C, "Easy", "Stay")
		local m2 = H.newMatch(A, m)
		T.check(m2 ~= nil and H.matchOf(C) == m2, "obby exploits O17 (control): the member who stayed in the game and acked is in the new match")
		T.check(m2 ~= nil and H.matchOf(B2) == nil and H.inLobby(B2) and H.level(B2) == lvB, "obby exploits O17: a member who left the game and joined again is not in the match: the \"Stay\" does nothing, the attribute unchanged",
			tostring(lvB) .. " -> " .. tostring(H.level(B2)))
		H.untouched("obby exploits O17 (the rejoined member's \"Stay\")", { B2 }, snapB)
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
		local snapA = H.snapshot({ A2, C }) -- [fix round 2, review minor 4] the refused request's untouched triple
		H.pick(A2, "Medium", "Restart")
		advance(0.3)
		H.pick(C, "Medium", "Stay")
		advance(0.5)
		T.check(not H.pending2(m3) and H.matchOf(A2) == nil and H.matchOf(C) == m3 and H.level(A2) == lvA and H.level(C) == lvC,
			"obby exploits O17: a leader who left the game in the end screen and joined again: \"Restart\" does nothing, the attributes unchanged", tostring(lvA) .. " -> " .. tostring(H.level(A2)))
		H.untouched("obby exploits O17 (the rejoined leader's \"Restart\")", { A2, C }, snapA)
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
		K.endAllMatches({ L, M1, M2 })
		-- W17 [r3, critic 5] (the obby's hooks): each swapped for one that raises, the base path whole. The controls are
		-- the cases above (the result names the leader, the restart starts, the leave is a decline) and hc_i2_handoff (a
		-- pad launch records its leader). On the base the hooks are not there: each is asserted present first
		local ms, ps = H.MSv(), H.PS()
		local back = H.raising(ms, "RestartEnded", "obby unlucky W17 (the end)")
		if back then
			local mE, markE = H.won({ L, M1 }, "Easy", L)
			if mE then
				local rL, rM = H.result(L, markE), H.result(M1, markE)
				T.check(type(rL) == "table" and type(rM) == "table" and rL.Won == true and rM.Won == true and rL.Lead == nil and rM.Lead == nil and rL.Next == nil,
					"obby unlucky W17 (the end's part raises): MatchResult reaches every player, without the new fields")
				T.check(type(mE.EndDeadline) == "number" and math.abs(mE.EndDeadline - (mE.EndedAt + H.endScreen())) < 1e-6, "obby unlucky W17 (the end's part raises): ... EndDeadline is set (the end screen lasts its seconds)")
				H.at(mE.EndedAt + H.endScreen() - 0.3)
				local still = H.matchOf(L) == mE and H.matchOf(M1) == mE
				H.at(mE.EndedAt + H.endScreen() + 0.4)
				T.check(still and mE.CleanedUp == true and H.inLobby(L) and H.inLobby(M1), "obby unlucky W17 (the end's part raises): ... the match is cleaned up at its deadline")
			end
			back()
			K.endAllMatches({ L, M1, M2 })
		end
		back = H.raising(ms, "RestartTick", "obby unlucky W17 (the tick)")
		if back then
			local mT, _, aT = H.tapped({ L, M1 }, "Easy", L)
			if mT then
				advance(0.2)
				H.pick(M1, "Easy", "Stay")
				H.at(mT.EndedAt + H.endScreen() + 0.4)
				T.check(mT.CleanedUp == true and H.inLobby(L) and H.inLobby(M1) and H.matchOf(L) == nil, "obby unlucky W17 (the tick's part raises): the ended match is still cleaned up by its deadline, everybody in the lobby",
					fmt("tapped %.2f s after the end", aT - mT.EndedAt))
			end
			back()
			K.endAllMatches({ L, M1, M2 })
		end
		back = H.raising(ms, "RestartDetach", "obby unlucky W17 (the leave)")
		if back then
			local mD, _, aD = H.tapped({ L, M1, M2 }, "Easy", L)
			if mD then
				advance(0.2)
				H.pick(M1, "Easy", "Stay")
				local markD = H.mark()
				Mock.FromClient(H.remote("LeaveMatch"), M2)
				advance(0.1)
				local gotNil = false
				for _, st in ipairs(H.mstates(M2, markD)) do
					if st.state == false then
						gotNil = true
					end
				end
				T.check(H.matchOf(M2) == nil and H.inLobby(M2) and gotNil, "obby unlucky W17 (the leave's part raises): a leaver leaves as today (out of the match, InMatch false, MatchState nil)", fmt("%.2f s after the tap", H.now() - aD))
			end
			back()
			K.endAllMatches({ L, M1, M2 })
		end
		back = H.raising(ps, "LaunchLeader", "obby unlucky W17 (the pad launch)")
		if back then
			K.enterPortal(M2)
			local okLaunch = K.waitFor(function()
				return H.matchOf(M2) ~= nil
			end, K.config().Match.PartyCountdown + 6)
			local mL = H.matchOf(M2)
			T.check(okLaunch and mL ~= nil and mL.LeaderUserId == nil, "obby unlucky W17 (the launch's part raises): a pad launch starts its match, with no leader", tostring(mL and mL.LeaderUserId))
			back()
			K.endAllMatches({ L, M1, M2 })
			K.leavePortalArea(M2)
			advance(1)
		end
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
		local markC, snapC = nil, nil
		local seen3 = H.stepThrough(m3, { T2, M }, ack3 + NOTE + GRACE + 1.0, function()
			markC = H.mark()
			snapC = H.snapshot({ M }) -- [fix round 1, review F10] the won match is paid and cleaned up by now
			Mock.RemovePlayer(T2)
		end)
		T.check(seen3.cleanupAt ~= nil and #seen3.calls == 0 and H.matchOf(M) == nil and H.inLobby(M) and #K.courseFolders() == 0, "obby step O6: the leader leaves in the one frame between the cleanup and the build: nothing starts, the member is in the lobby",
			#seen3.calls .. " StartMatch calls")
		T.check(markC ~= nil and H.bad(M, markC) == 0, "obby step O6: ... with no toast")
		if T.check(snapC ~= nil, "(setup) obby step O6: the cleanup's step was seen") then
			H.untouched("obby step O6", { M }, snapC)
		end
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
		-- (O11 moved to T5 in hc_i2_tutorial [r3]: a player on the tutorial is never restarted, D21)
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
	-- hc_i2_tutorial [r3] (D21: no restart for a player whose tutorial is not done; T0 to T5)
	------------------------------------------------------------------------------------------------
	-- T0: the two helpers through their seams (St.deps.TutorialService; MatchService.TutorialOverride), restored after a
	-- pcall of the body; the control on the real module; MatchService's lookup does not cache a miss
	function X.t0(add)
		local dg, ms, St = H.DGS().Dg, H.MSv(), H.St()
		local okD = T.check(type(dg.tutorialDone) == "function", "tutorial T0: Dg.tutorialDone exists")
		local okM = T.check(type(ms.TutorialDone) == "function", "tutorial T0: MatchService.TutorialDone exists (the obby's helper, exported for the smoke)")
		local P = add(H.player("TutSeam", 0))
		local R = add(H.player("TutSeamBack", 0))
		H.tutorialBack(R)
		if not (okD and okM) then
			H.tutorialDone(R)
			return
		end
		local rows = {
			{ "GetState gives nil", { GetState = function() return nil end }, false },
			{ "GetState gives Done = false", { GetState = function() return { Done = false } end }, false },
			{ "GetState gives Done = true", { GetState = function() return { Done = true } end }, true },
			{ "GetState raises", { GetState = function() error("hc_i2 T0: GetState raises on purpose") end }, false },
			{ "no service", nil, true },
		}
		local realDep, realOverride = St.deps.TutorialService, ms.TutorialOverride
		local okBody, err = pcall(function()
			for i = 1, 5 do
				local row = rows[i]
				St.deps.TutorialService = row[2]
				local okA, d = pcall(dg.tutorialDone, P)
				St.deps.TutorialService = realDep
				if row[2] == nil then
					ms.TutorialOverride = false
				else
					ms.TutorialOverride = row[2]
				end
				local okB, m = pcall(ms.TutorialDone, P)
				ms.TutorialOverride = realOverride
				T.check(okA and okB and d == row[3] and m == row[3], "tutorial T0: " .. row[1] .. ": " .. tostring(row[3]) .. " from both helpers (no error)", "Dg " .. tostring(d) .. ", MatchService " .. tostring(m))
			end
		end)
		St.deps.TutorialService = realDep
		ms.TutorialOverride = realOverride
		T.check(okBody, "tutorial T0: the seams' table ran", tostring(err))
		-- the control on the real module: the set-back player reads not done, the done one done, through both helpers
		T.check(dg.tutorialDone(R) == false and ms.TutorialDone(R) == false and dg.tutorialDone(P) == true and ms.TutorialDone(P) == true,
			"tutorial T0 (control): the real module answers again: set back reads not done, done reads done (both helpers)")
		-- MatchService's lookup does not cache a miss: the module hidden for one call (whatever it answers), then visible
		local inst = K.moduleInstance("server/Services/TutorialService")
		local parent = inst and inst.Parent
		local okHide = inst ~= nil and pcall(function()
			ms.TutorialOverride = nil
			inst.Parent = nil
			ms.TutorialDone(R)
		end)
		if inst then
			inst.Parent = parent
		end
		ms.TutorialOverride = realOverride
		T.check(okHide and ms.TutorialDone(R) == false and ms.TutorialDone(P) == true, "tutorial T0: MatchService's lookup does not cache a miss: hidden for one call, then visible, the next call finds the module (set back reads not done)")
		H.tutorialDone(R)
	end

	-- T1: the dungeon's leader at the clear on the tutorial (set back before the run; then after the birth)
	function X.t1(add)
		local L = add(H.player("TutLead", 2))
		local M = add(H.player("TutLeadMate", 0))
		-- the control: the tutorial done, the record and the restart work
		local run0, markT0 = H.waitRun({ L, M })
		if not run0 then
			return
		end
		H.out(M)
		H.out(L)
		advance(1.6)
		local a0 = H.now()
		local ok0, why0 = H.ask(L, "Again", run0.Id)
		advance(0.1)
		local ack0 = H.now()
		H.ask(M, "Stay", true, run0.Id)
		local r0 = H.started(L, a0, ack0)
		T.check(#H.restart(L, "Open", markT0, run0.Id) >= 1 and ok0 == true and r0 ~= nil and H.St().runOf[M] == r0, "tutorial T1 (control): the leader's tutorial done: the record and the restart work", tostring(why0))
		H.settle()
		-- set back before the run
		advance(1.6)
		H.tutorialBack(L)
		local run, markT = H.waitRun({ L, M })
		if run then
			H.out(M)
			H.out(L)
			advance(1.6)
			local snap = H.snapshot({ L, M })
			local ok, why = H.ask(L, "Again", run.Id)
			T.check(H.record(run.Id) == nil and #H.restart(L, nil, markT) == 0 and #H.restart(M, nil, markT) == 0, "tutorial T1: the leader at the clear on the tutorial: no record, no Restart message to anyone")
			T.check(ok == false and why == OVER, "tutorial T1: ... the leader's \"Again\" is refused \"The run is over\"", tostring(why))
			H.untouched("tutorial T1", { L, M }, snap)
			H.settle()
		end
		-- done again; set back after the birth: the tap refused, no toast, no Go (4.2 row 3a)
		advance(1.6)
		H.tutorialDone(L)
		local run2 = H.waitRun({ L, M })
		if run2 then
			local born = H.phase(run2.Id) == "Wait"
			H.out(M)
			H.out(L)
			H.tutorialBack(L)
			advance(1.3)
			local markA = H.mark()
			local snap = H.snapshot({ L, M })
			local ok, why = H.ask(L, "Again", run2.Id)
			advance(0.2)
			T.check(born and ok == false and #H.toasts(L, markA) == 0 and #H.restart(L, "Go", markA) == 0 and #H.restart(M, "Go", markA) == 0,
				"tutorial T1: set back after the birth: the leader's tap is refused with no toast and no Go (row 3a)", tostring(ok) .. " " .. tostring(why))
			H.untouched("tutorial T1 (after the birth)", { L, M }, snap)
			H.tutorialDone(L)
			H.settle()
		end
	end

	-- T2: a dungeon member on the tutorial (the control first: the member done)
	function X.t2(add)
		local L = add(H.player("TutMemberLead", 2))
		local M = add(H.player("TutMember", 0))
		for pass = 1, 2 do
			advance(1.6)
			if pass == 2 then
				H.tutorialBack(M)
			end
			local run, markT = H.waitRun({ L, M })
			if not run then
				return
			end
			H.out(M)
			H.out(L)
			advance(1.6)
			local markA = H.mark()
			local a = H.now()
			local ok, why = H.ask(L, "Again", run.Id)
			advance(0.1)
			local ackAt = H.now()
			local snapM = H.snapshot({ M }) -- [fix round 2, review minor 4] the refused request's untouched triple (pass 2)
			local stay = H.ask(M, "Stay", true, run.Id)
			local r = H.started(L, a, ackAt)
			if pass == 1 then
				T.check(ok == true and r ~= nil and H.St().runOf[M] == r, "tutorial T2 (control): the member's tutorial done: the member is in", tostring(why))
			else
				T.check(#H.restart(M, nil, markT) == 0, "tutorial T2: the member on the tutorial gets no Restart message", H.kinds(M, markT, run.Id))
				T.check(ok == true and stay ~= true and r ~= nil and H.St().runOf[M] == nil and not H.bound(M) and #H.toasts(M, markA) == 0,
					"tutorial T2: ... their \"Stay\" is not taken, not bound; the restart starts without them, no toast", tostring(why))
				H.untouched("tutorial T2 (the member's \"Stay\")", { M }, snapM)
			end
			H.settle()
		end
		H.tutorialDone(M)
	end

	-- T3: the obby's leader on the tutorial (the control first: done)
	function X.t3(add)
		local L = add(H.player("TutObbyLead", 0))
		local M = add(H.player("TutObbyMate", 0))
		local m0, mark0, e0 = H.won({ L, M }, "Easy", L)
		if not m0 then
			return
		end
		local r0 = H.result(L, mark0) or {}
		H.at(e0 + 1)
		H.pick(L, "Easy", "Restart")
		advance(0.2)
		H.pick(M, "Easy", "Stay")
		local m1 = H.newMatch(L, m0)
		T.check(r0.Lead == L.UserId and m1 ~= nil and H.matchOf(M) == m1, "tutorial T3 (control): the leader's tutorial done: Lead present, the restart works", "Lead " .. tostring(r0.Lead))
		K.endAllMatches({ L, M })
		H.tutorialBack(L)
		local m, mark, e = H.won({ L, M }, "Easy", L)
		if m then
			local rL, rM = H.result(L, mark) or {}, H.result(M, mark) or {}
			local anyLead = rL.Lead ~= nil or rM.Lead ~= nil
			for _, p in ipairs({ L, M }) do
				for _, st in ipairs(H.mstates(p, mark)) do
					if type(st.state) == "table" and st.state.Lead ~= nil then
						anyLead = true
					end
				end
			end
			local level = H.level(L)
			H.at(e + 1)
			local snap = H.snapshot({ L, M }) -- [fix round 2, review minor 4] the refused request's untouched triple
			H.pick(L, "Easy", "Restart")
			advance(0.5)
			T.check(rL.Won == true and not anyLead, "tutorial T3: the leader on the tutorial: no Lead in any MatchResult or MatchState")
			T.check(not H.pending2(m) and H.matchOf(L) == m and H.level(L) == level, "tutorial T3: ... \"Restart\" does nothing; the ObbyLevel attribute is unchanged", tostring(level) .. " -> " .. tostring(H.level(L)))
			H.untouched("tutorial T3 (the leader's \"Restart\")", { L, M }, snap)
			K.endAllMatches({ L, M })
		end
		H.tutorialDone(L)
	end

	-- T4: an obby member on the tutorial (the control first: done)
	function X.t4(add)
		local L = add(H.player("TutObbyLead2", 0))
		local M = add(H.player("TutObbyMember", 0))
		for pass = 1, 2 do
			if pass == 2 then
				H.tutorialBack(M)
			end
			local m, mark, e = H.won({ L, M }, "Easy", L)
			if not m then
				return
			end
			local rL, rM = H.result(L, mark) or {}, H.result(M, mark) or {}
			H.at(e + 1)
			local markA = H.mark()
			H.pick(L, "Easy", "Restart")
			advance(0.2)
			local snapM = H.snapshot({ M }) -- [fix round 2, review minor 4] the refused request's untouched triple (pass 2)
			H.pick(M, "Easy", "Stay")
			advance(0.2)
			if pass == 2 then
				-- right after the request: at the start moment the member goes to the lobby (a change by design)
				H.untouched("tutorial T4 (the member's \"Stay\")", { M }, snapM)
			end
			local st = H.lastState(L, markA)
			local entry = H.memberOf(st, M)
			local m2 = H.newMatch(L, m)
			if pass == 1 then
				T.check(rM.Lead == L.UserId and entry ~= nil and entry.Stay == true and m2 ~= nil and H.matchOf(M) == m2, "tutorial T4 (control): the member's tutorial done: Lead in their result, their Stay taken, in the new match")
			else
				T.check(rL.Lead == L.UserId and rM.Won == true and rM.Lead == nil, "tutorial T4: the member on the tutorial: no Lead in their MatchResult (the leader's has it)", "Lead " .. tostring(rL.Lead) .. " / " .. tostring(rM.Lead))
				T.check(st.Phase == "Ended" and entry ~= nil and entry.Stay == nil and m2 ~= nil and H.matchOf(M) == nil and H.inLobby(M),
					"tutorial T4: ... their \"Stay\" is not taken (no Stay on their entry); they go to the lobby at the start, not in the new match")
			end
			K.endAllMatches({ L, M })
		end
		H.tutorialDone(M)
	end

	-- T5 (r2's O11 in D21's form): B, a fresh player on the tutorial's obby "finish" step, in a two-player match
	function X.t5(add)
		local L = add(H.player("TutFinishLead", 0))
		local B = add(H.player("TutFinishNew", 0, true)) -- never had Done = true (asserted by the factory)
		H.DS().SetTutorial(B, { Step = 7, Done = false, Gifted = true })
		H.TSv().Reload(B)
		advance(0.4)
		local onPortal = H.TSv().IsOnStep(B, "portal")
		local m, _, e = H.won({ L, B }, "Easy", L)
		if not m then
			return
		end
		H.at(e + 1)
		local onFinish = H.TSv().IsOnStep(B, "finish")
		T.check(onPortal and onFinish, "(setup) tutorial T5: B, a first-timer, is on the tutorial's \"finish\" step, on the results card")
		H.pick(L, "Easy", "Restart")
		advance(0.2)
		H.pick(B, "Easy", "Stay")
		local m2 = H.newMatch(L, m, NOTE + GRACE + 1.5)
		advance(0.3)
		T.check(m2 ~= nil and H.matchOf(B) == nil and H.inLobby(B) and #m2.Players == 1, "tutorial T5: the leader's \"Play again\": B is not in the roster and is in the lobby from the start moment")
		T.check(m2 ~= nil and not H.TSv().IsOnStep(B, "finish"), "tutorial T5: ... and B's tutorial step \"finish\" completes (the frame with InMatch false is seen)")
		K.endAllMatches({ L, B })
	end

	S.hc_i2_tutorial = H.scenario("hc_i2_tutorial", function(add)
		X.t0(add)
		X.t1(add)
		X.t2(add)
		X.t3(add)
		X.t4(add)
		X.t5(add)
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_leader_rule [r3] (D4, D23: the leader rule in one place; L1 the table, L2 the source)
	------------------------------------------------------------------------------------------------
	-- the byte range of a function: from the line that starts with `header` (there once) to its closing line "end"
	function H.fnRange(src, header)
		local from = src:find("\n" .. header, 1, true)
		if not from or src:find("\n" .. header, from + 1, true) then
			return nil
		end
		from = from + 1
		local close = src:find("\nend\n", from, true)
		if not close then
			return nil
		end
		return from, close + 3
	end
	-- the positions of a Lua pattern's first capture `()` in `src`
	function H.places(src, pattern)
		local out = {}
		for at in src:gmatch(pattern) do
			out[#out + 1] = at
		end
		return out
	end
	function H.inside(at, from, to)
		return from ~= nil and at >= from and at <= to
	end

	S.hc_i2_leader_rule = H.scenario("hc_i2_leader_rule", function(add)
		local dg = H.DGS().Dg
		local P = add(H.player("RuleLead", 0))
		local Q = add(H.player("RuleOther", 0))
		local R = add(H.player("RuleBack", 0))
		local G = add(H.player("RuleGone", 0))
		H.tutorialBack(R)
		Mock.RemovePlayer(G)
		advance(0.3)
		-- L1: Dg.restartLeader's table
		if T.check(type(dg.restartLeader) == "function", "leader rule L1: Dg.restartLeader exists") then
			local function runOf(leader, member)
				local uid = typeof(leader) == "Instance" and leader.UserId or 0
				return { Id = "D0", Floor = 3, LeaderAtClear = leader, Members = { [uid] = member }, Order = { uid } }
			end
			local rows = {
				{ "LeaderAtClear nil", runOf(nil, nil), nil },
				{ "not a Player in the game", runOf(G, { Player = G, ClearedFloor = true }), nil },
				{ "its member row holds another Player object (as after a rejoin)", runOf(P, { Player = Q, ClearedFloor = true }), nil },
				{ "Left", runOf(P, { Player = P, ClearedFloor = true, Left = true }), nil },
				{ "not ClearedFloor", runOf(P, { Player = P, ClearedFloor = false }), nil },
				{ "on the tutorial", runOf(R, { Player = R, ClearedFloor = true }), nil },
				{ "all well", runOf(P, { Player = P, ClearedFloor = true }), P },
			}
			for _, row in ipairs(rows) do
				local ok, got = pcall(dg.restartLeader, row[2])
				T.check(ok and got == row[3], "leader rule L1: " .. row[1] .. ": " .. (row[3] and "the leader" or "nil"), tostring(got))
			end
		end
		H.tutorialDone(R)
		-- L2: the source. LeaderAtClear: one writer (that line, in Dg.onRoomEnd right after Dg.clearFloor(run)), read only in
		-- Dg.restartLeader. A record's Leader: set only in Dg.restartBirth (the base's own five Leader writes, all party
		-- tables, by reading e0e040b0: 522, 544, 1690, 2035, 2370, stay where they are). match.LeaderUserId: written only in
		-- StartMatch, read only in MatchService's restartLeader
		local src = H.sourceOf("server/Services/DungeonService") or ""
		local WRITE = "\t\t\tDg.clearFloor(run)\n\t\t\trun.LeaderAtClear = run.Party and run.Party.Leader\n"
		local rFrom, rTo = H.fnRange(src, "function Dg.onRoomEnd(")
		local lFrom, lTo = H.fnRange(src, "function Dg.restartLeader(")
		local bFrom, bTo = H.fnRange(src, "function Dg.restartBirth(")
		local writes = H.places(src, "()LeaderAtClear%s*=[^=]")
		local all = H.places(src, "()LeaderAtClear")
		local wAt = src:find(WRITE, 1, true)
		local writeOk = #writes == 1 and wAt ~= nil and src:find(WRITE, wAt + 1, true) == nil and H.inside(wAt, rFrom, rTo) and writes[1] == wAt + #"\t\t\tDg.clearFloor(run)\n\t\t\trun."
		local reads, stray = 0, 0
		for _, at in ipairs(all) do
			if at ~= writes[1] then
				if H.inside(at, lFrom, lTo) then
					reads = reads + 1
				else
					stray = stray + 1
				end
			end
		end
		T.check(writeOk, "leader rule L2: run.LeaderAtClear is written on one line, in Dg.onRoomEnd right after Dg.clearFloor(run)", #writes .. " writes")
		T.check(lFrom ~= nil and reads >= 1 and stray == 0, "leader rule L2: ... and read only inside function Dg.restartLeader", fmt("%d reads there, %d elsewhere", reads, stray))
		local inBirth, outside = 0, 0
		for _, at in ipairs(H.places(src, "[^%w_]()Leader%s*=[^=]")) do
			if H.inside(at, bFrom, bTo) then
				inBirth = inBirth + 1
			else
				outside = outside + 1
			end
		end
		T.check(bFrom ~= nil and inBirth >= 1 and outside == 5, "leader rule L2: a record's Leader is set only in Dg.restartBirth (the base's five party Leader writes unchanged)", fmt("%d in Dg.restartBirth, %d elsewhere (the base has 5)", inBirth, outside))
		local calls, callsIn = 0, 0
		for _, at in ipairs(H.places(src, "()Dg%.restartLeader%(")) do
			if not (lFrom and at == lFrom + #"function ") then
				calls = calls + 1
				if H.inside(at, bFrom, bTo) then
					callsIn = callsIn + 1
				end
			end
		end
		T.check(calls >= 1 and calls == callsIn, "leader rule L2: Dg.restartLeader is called only by Dg.restartBirth (the record's Leader comes from it)", fmt("%d calls, %d in Dg.restartBirth", calls, callsIn))
		local msrc = H.sourceOf("server/Services/MatchService") or ""
		local sFrom, sTo = H.fnRange(msrc, "function MatchService.StartMatch(")
		local mFrom, mTo = H.fnRange(msrc, "local function restartLeader(")
		local mWrites = H.places(msrc, "()LeaderUserId%s*=[^=]")
		local wIn, wOut = 0, 0
		local isWrite = {}
		for _, at in ipairs(mWrites) do
			isWrite[at] = true
			if H.inside(at, sFrom, sTo) then
				wIn = wIn + 1
			else
				wOut = wOut + 1
			end
		end
		local rIn, rOut = 0, 0
		for _, at in ipairs(H.places(msrc, "()LeaderUserId")) do
			if not isWrite[at] then
				if H.inside(at, mFrom, mTo) then
					rIn = rIn + 1
				else
					rOut = rOut + 1
				end
			end
		end
		T.check(sFrom ~= nil and wIn >= 1 and wOut == 0, "leader rule L2: match.LeaderUserId is written only in StartMatch", fmt("%d writes there, %d elsewhere", wIn, wOut))
		T.check(mFrom ~= nil and rIn >= 1 and rOut == 0, "leader rule L2: ... and read only inside MatchService's restartLeader", fmt("%d reads there, %d elsewhere", rIn, rOut))
		-- the counts can fail: a second writer in a copy of the source is counted
		local copy = src:gsub("function Dg%.restartLeader%(", "run.LeaderAtClear = nil\nfunction Dg.restartLeader(", 1)
		T.check(#H.places(copy, "()LeaderAtClear%s*=[^=]") == #writes + 1, "leader rule L2: (the count can fail) a second writer in a copy of the source is counted")
	end)

	------------------------------------------------------------------------------------------------
	-- hc_i2_pay_same / hc_i2_pay_path / hc_i2_kept_bytes (the note, sections 8 and 9)
	------------------------------------------------------------------------------------------------
	-- What a FRESH run pays, read from the payers' own calls on the lane's base (held-calls e0e040b0): made record-first
	-- (an empty table prints the lines below and fails "no record yet"; the lines were pasted in unchanged; [r3] taken
	-- again with r3's setup: evidence\cards\srv\o_I2_pay_record_empty_e0e040b0.log; [fix round 1] taken again with the
	-- two "Next" runs' total and saved: o_I2_pay_record_empty_fr1_e0e040b0.log, its 240 earlier lines unchanged, 26 new,
	-- the table emptied and every printed line pasted back, nothing typed). The second
	-- run of every case went through the pad there; after the build it goes through the restart and must pay these same
	-- numbers (since lane hc-obbypay2 less the Play again bonus: X.AGAIN_LESS). Never edited by hand: its red proof is
	-- the switch NC_HC_I2_TAMPER=<case.key>.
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
		["dg.party2.f3.first.leader.best"] = 3,
		["dg.party2.f3.first.leader.calls"] = 23,
		["dg.party2.f3.first.leader.cash"] = 250,
		["dg.party2.f3.first.leader.clears"] = 1,
		["dg.party2.f3.first.leader.end.cash"] = 250,
		["dg.party2.f3.first.leader.end.count"] = 1,
		["dg.party2.f3.first.leader.end.gems"] = 5,
		["dg.party2.f3.first.leader.end.tokens"] = 990,
		["dg.party2.f3.first.leader.end.xp"] = 550,
		["dg.party2.f3.first.leader.gems"] = 5,
		["dg.party2.f3.first.leader.runs"] = 1,
		["dg.party2.f3.first.leader.tokens"] = 990,
		["dg.party2.f3.first.leader.xp"] = 1650,
		["dg.party2.f3.first.member.best"] = 3,
		["dg.party2.f3.first.member.calls"] = 23,
		["dg.party2.f3.first.member.cash"] = 250,
		["dg.party2.f3.first.member.clears"] = 1,
		["dg.party2.f3.first.member.end.cash"] = 250,
		["dg.party2.f3.first.member.end.count"] = 1,
		["dg.party2.f3.first.member.end.gems"] = 5,
		["dg.party2.f3.first.member.end.tokens"] = 990,
		["dg.party2.f3.first.member.end.xp"] = 550,
		["dg.party2.f3.first.member.gems"] = 5,
		["dg.party2.f3.first.member.runs"] = 1,
		["dg.party2.f3.first.member.tokens"] = 990,
		["dg.party2.f3.first.member.xp"] = 1650,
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
		["dg.solo.f4.next.saved.best"] = 4,
		["dg.solo.f4.next.saved.clears"] = 3,
		["dg.solo.f4.next.saved.gems"] = 11,
		["dg.solo.f4.next.saved.matches"] = 0,
		["dg.solo.f4.next.saved.runs"] = 3,
		["dg.solo.f4.next.saved.tokens"] = 2390,
		["dg.solo.f4.next.saved.wins"] = 0,
		["dg.solo.f4.next.tokens"] = 1310,
		["dg.solo.f4.next.total.clears"] = 3,
		["dg.solo.f4.next.total.gems"] = 11,
		["dg.solo.f4.next.total.matches"] = 0,
		["dg.solo.f4.next.total.runs"] = 3,
		["dg.solo.f4.next.total.tokens"] = 2390,
		["dg.solo.f4.next.total.wins"] = 0,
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
		["ob.party2.easy.first.leader.cash"] = 0,
		["ob.party2.easy.first.leader.gems"] = 0,
		["ob.party2.easy.first.leader.matches"] = 1,
		["ob.party2.easy.first.leader.res.bonus"] = 10,
		["ob.party2.easy.first.leader.res.tokens"] = 6,
		["ob.party2.easy.first.leader.res.total"] = 42,
		["ob.party2.easy.first.leader.stats"] = 1,
		["ob.party2.easy.first.leader.tokens"] = 16,
		["ob.party2.easy.first.leader.wins"] = 1,
		["ob.party2.easy.first.member.cash"] = 0,
		["ob.party2.easy.first.member.gems"] = 0,
		["ob.party2.easy.first.member.matches"] = 1,
		["ob.party2.easy.first.member.res.bonus"] = 10,
		["ob.party2.easy.first.member.res.tokens"] = 0,
		["ob.party2.easy.first.member.res.total"] = 42,
		["ob.party2.easy.first.member.stats"] = 1,
		["ob.party2.easy.first.member.tokens"] = 10,
		["ob.party2.easy.first.member.wins"] = 1,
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
		["ob.solo.medium.next.saved.best"] = 0,
		["ob.solo.medium.next.saved.clears"] = 0,
		["ob.solo.medium.next.saved.gems"] = 0,
		["ob.solo.medium.next.saved.matches"] = 3,
		["ob.solo.medium.next.saved.runs"] = 0,
		["ob.solo.medium.next.saved.tokens"] = 59,
		["ob.solo.medium.next.saved.wins"] = 3,
		["ob.solo.medium.next.stats"] = 1,
		["ob.solo.medium.next.tokens"] = 27,
		["ob.solo.medium.next.total.clears"] = 0,
		["ob.solo.medium.next.total.gems"] = 0,
		["ob.solo.medium.next.total.matches"] = 3,
		["ob.solo.medium.next.total.runs"] = 0,
		["ob.solo.medium.next.total.tokens"] = 59,
		["ob.solo.medium.next.total.wins"] = 3,
		["ob.solo.medium.next.wins"] = 1,
	}

	-- (lane hc-obbypay2, owner decision 53) the one difference a restart makes: a win of an Easy "Play again" match has no
	-- win bonus, so each of these rows (that win, and the sums that hold it) is 10 under the record; every other row is
	-- the base's
	X.AGAIN_LESS = { "ob.solo.easy.again.res.bonus", "ob.solo.easy.again.tokens", "ob.solo.easy.total.tokens", "ob.solo.easy.saved.tokens",
		"ob.solo.medium.next.total.tokens", "ob.solo.medium.next.saved.tokens",
		"ob.party2.easy.again.leader.res.bonus", "ob.party2.easy.again.leader.tokens", "ob.party2.easy.leader.total.tokens", "ob.party2.easy.leader.saved.tokens",
		"ob.party2.easy.again.member.res.bonus", "ob.party2.easy.again.member.tokens", "ob.party2.easy.member.total.tokens", "ob.party2.easy.member.saved.tokens" }

	-- The bytes of the payers the stage must not edit (length, adler32), in KEPT_BLOCKS order, recorded the same way.
	-- Its red proof: NC_HC_I2_TAMPER=kept.<n>.
	local KEPT_BYTES = {
		{ 434, 2003995288 }, -- server/Services/DungeonService: function Dg.grantXp(
		{ 1653, 2997158631 }, -- server/Services/DungeonService: function Dg.payRoom(
		{ 1251, 781485718 }, -- server/Services/DungeonService: function Dg.payLoss(
		{ 1839, 1819950628 }, -- server/Services/DungeonService: function Dg.clearFloor(
		{ 2446, 4245949781 }, -- server/Services/DungeonService: function Dg.removeMember(
		{ 278, 3461045077 }, -- server/Services/DungeonService: function Dg.freeChest(
		{ 2177, 3533290459 }, -- server/Services/DungeonService: function Dg.openChest( [lane hc-chest: re-recorded from a run with the table empty (evidence/chest/h1_kept_record_run.log); its one roll line reads Dg.chestInput(run, slot); the other 23 rows came out the same]
		{ 1768, 412431328 }, -- server/Services/DungeonService: local function finishRun(run)
		{ 1580, 1347354712 }, -- server/Services/DungeonService: local function endPayload(
		{ 130, 1345136575 }, -- server/Services/DungeonService: local function runSeed(
		{ 360, 3015144700 }, -- server/Services/DungeonService: -- a run killed at the Treasure (the watchdog)
		{ 368, 454062661 }, -- server/Services/DungeonService: -- 2. Runs + 1 and the End card for everyone still in
		{ 579, 4188977831 }, -- server/Services/MatchService: local function creditTokens(
		{ 881, 12130876 }, -- server/Services/MatchService: local function addTokens(
		{ 425, 3472722015 }, -- server/Services/MatchService: local function recordStats(
		{ 515, 3477712112 }, -- server/Services/MatchService: -- victory bonus goes to everybody who made it to the finish [lane hc-obbypay2, owner decision 53: re-recorded from a run with the table empty (evidence/obbypay2/p2_kept_record_run.log); it reads TokenBonusOnAgain for a "Play again" match; the other 23 rows came out the same]
		{ 950, 407321031 }, -- server/Services/MatchService: local function finishRefusal(
		{ 2044, 1996400640 }, -- server/Services/MatchService: markFinished = function(match, player)
		{ 779, 3498312703 }, -- server/Services/MatchService: local function onFinishTouched(match, hit) [lane hc-lagpad, owner decision 59: re-recorded (evidence/lagpad/head_L5.log; it was 582, 3022701154; and for the clean-up of decision 61, clean_L5.log: 773, 3090350579 before TRAIL.look was told it is a touch, ", true"): one look at the player's trail (TRAIL.look) before markFinished, so a touch that comes before the next look does not refuse a stall's last pad; markFinished and finishRefusal keep their bytes]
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

	-- [r3, section 8] the two paying functions that get one restart line each, pinned WHOLE: { path, the function's first
	-- words, the line before the restart's line, the restart's line (exact bytes), its tamper key, the line must be the
	-- last one before the closing end }. KEPT_FUNC_BYTES is recorded from the base like KEPT_BYTES (the whole function
	-- there, which has no restart line); red proof: NC_HC_I2_TAMPER=kept.onRoomEnd / kept.enterTreasure
	local KEPT_FUNCS = {
		{ "server/Services/DungeonService", "function Dg.onRoomEnd(", "\t\t\tDg.clearFloor(run)\n", "\t\t\trun.LeaderAtClear = run.Party and run.Party.Leader\n", "kept.onRoomEnd", false },
		{ "server/Services/DungeonService", "function Dg.enterTreasure(", "\tmarkLobbyDirty()\n", "\tpcall(Dg.restartBirth, run)\n", "kept.enterTreasure", true },
	}
	local KEPT_FUNC_BYTES = {
		{ 1484, 2075646256 }, -- server/Services/DungeonService: function Dg.onRoomEnd(
		{ 892, 3911196399 }, -- server/Services/DungeonService: function Dg.enterTreasure(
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
	-- a function's text, from its first line to its closing line "end" (H.fnRange), or nil and why
	function H.funcOf(path, header)
		local src = H.sourceOf(path)
		if not src then
			return nil, "no source for " .. path
		end
		local from, to = H.fnRange(src, header)
		if not from then
			return nil, "the function is not there once in " .. path .. ": " .. header
		end
		return src:sub(from, to)
	end
	function H.count(text, needle)
		local n, i = 0, 1
		while true do
			local at = text:find(needle, i, true)
			if not at then
				return n
			end
			n = n + 1
			i = at + 1
		end
	end
	-- the restart's line of KEPT_FUNCS row `row`, found as written at its place in `text` and taken out: the rest, or nil
	-- and why. "As written" = the exact bytes, directly after the exact line before it (both whole lines), there once
	-- (and, for row[6], the last line before the closing end)
	function H.takeLine(text, row)
		local pair = "\n" .. row[3] .. row[4]
		local at = text:find(pair, 1, true)
		if not at or H.count(text, pair) ~= 1 or H.count(text, "\n" .. row[4]) ~= 1 then
			return nil, "the restart line is not there as written: " .. row[4]:gsub("[\t\n]", "")
		end
		if row[6] and text:sub(at + #pair) ~= "end" then
			return nil, "the restart line is not there as written (not the last line before the closing end)"
		end
		return text:sub(1, at + #row[3]) .. text:sub(at + #pair)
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
		-- (lane hc-chest) the chests rolled from the base formula's inputs of that seed, so PAY_RECORD stays the base's
		-- record (the chest input is a server-only secret now: Dg.chestInput)
		run.ChestIn = {}
		for slot = 1, 4 do
			run.ChestIn[slot] = run.Seed + slot * 7919
		end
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
		-- [r3] the leader walks out first, the member last (the usual path, F1): with the restart there the record waits
		-- in between (D20). The same steps on the base, so the record is taken with this order. No payer in the wait
		local waitQuiet = true
		for i = 1, #players do
			H.DGS().Quit(players[i])
			if i < #players then
				local spyW = #H.spy.list
				advance(1.0)
				waitQuiet = waitQuiet and #H.spy.list == spyW
			end
		end
		advance(0.1)
		T.check(waitQuiet, "pay same: " .. labels[1] .. ": no payer is called while the party walks out of the treasure room (the wait)")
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
		-- [fix round 1, review F9] the "Next" run's total and saved: the three runs' numbers in the profile and in the
		-- stored blob exactly once (from before the first run)
		H.payTotals("dg.solo.f4.next", P, profile0, stored0, H.payOf(P, spy0), got)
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
		-- [r3] the party's first run is in the record too: on the branch it passes the record's birth and the wait
		local quietP = H.payRun(runA, { L, M }, { "dg.party2.f3.first.leader", "dg.party2.f3.first.member" }, got)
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
			m2 = H.newMatch(P, m1)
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
			m3 = H.newMatch(P, m2)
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
		-- [fix round 1, review F9] the "Next" match's total and saved, as for the dungeon
		H.payTotals("ob.solo.medium.next", P, profile0, stored0, H.payOf(P, spy0), got)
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
		-- [r3] the party's first match is in the record too: on the branch its result carries the new fields
		local quietP = H.payMatch(mA, { L, M }, { "ob.party2.easy.first.leader", "ob.party2.easy.first.member" }, got)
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
		for _, k in ipairs(X.AGAIN_LESS) do
			want[k] = want[k] - 10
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
		T.check(#bad == 0, "pay same: every case pays what a fresh run paid on the base (the record), each number once, an Easy Play again win 10 less (no win bonus)", table.concat(bad, "; "))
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
		-- [fix round 1, review F12] no pass by default: hc_i2_pay_same must have run first in the same smoke.py call (the
		-- suite's order puts it first); alone, this check is red ("nil")
		T.check(H.payPath == "restart", "pay path: hc_i2_pay_same (run first, in the same call) took its second runs through the restart, not the pad", tostring(H.payPath))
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
			local m2 = H.newMatch(P, m)
			T.check(m2 ~= nil and m.CleanedUp == true, "pay path: ObbyPick(level, \"Restart\") starts the second match with no pad step in between")
		end
	end)

	S.hc_i2_kept_bytes = H.scenario("hc_i2_kept_bytes", function()
		local tamper = H.tamper()
		local n = tamper and tonumber(tamper:match("^kept%.(%d+)$")) or nil
		local funcKey = false
		for _, row in ipairs(KEPT_FUNCS) do
			funcKey = funcKey or tamper == row[5]
		end
		if tamper and tamper:find("^kept%.") and not (n and KEPT_BYTES[n]) and not funcKey then
			T.fail("kept bytes: " .. TAMPER_VAR .. " names no row of the record", tamper)
		end
		-- the blocks
		if next(KEPT_BYTES) == nil then
			for i, row in ipairs(KEPT_BLOCKS) do
				local text, why = H.blockOf(row)
				T.info("*I2.KEPT_BYTES [" .. i .. "] = { " .. (text and (#text .. ", " .. H.adler32(text)) or ("nil --[[ " .. tostring(why) .. " ]]")) .. " }, -- " .. row[1] .. ": " .. row[2])
			end
			T.fail("kept bytes: no byte record yet for the " .. #KEPT_BLOCKS .. " blocks that must keep their bytes")
		else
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
		end
		-- [r3] the two whole functions: with the restart there, each one line at its exact place, taken out, the rest the
		-- base's function; without it (the base), the whole function the base's
		local dg = H.DGS().Dg
		local restartThere = type(dg.restartBirth) == "function" or type(dg.restartLeader) == "function"
		if next(KEPT_FUNC_BYTES) == nil then
			for i, row in ipairs(KEPT_FUNCS) do
				local text, why = H.funcOf(row[1], row[2])
				if text and restartThere then
					text, why = H.takeLine(text, row)
				end
				T.info("*I2.KEPT_FUNCS [" .. i .. "] = { " .. (text and (#text .. ", " .. H.adler32(text)) or ("nil --[[ " .. tostring(why) .. " ]]")) .. " }, -- " .. row[1] .. ": " .. row[2])
			end
			T.fail("kept bytes: no byte record yet for the two whole functions (Dg.onRoomEnd, Dg.enterTreasure)")
		else
			for i, row in ipairs(KEPT_FUNCS) do
				local text, why = H.funcOf(row[1], row[2])
				if text and restartThere then
					text, why = H.takeLine(text, row)
				end
				if text and tamper == row[5] then
					text = text:sub(1, -2)
					T.info("*I2.TAMPER: " .. row[2] .. " is read with one more character taken out for this run (" .. TAMPER_VAR .. ")")
				end
				local want = KEPT_FUNC_BYTES[i] or {}
				T.check(text ~= nil and #text == want[1] and H.adler32(text) == want[2],
					"kept bytes: " .. row[2] .. " is the base's function" .. (restartThere and ", with exactly its one restart line taken out (that text at that place)" or " (no restart in this build: the whole function)"),
					text and fmt("%d B, sum %d (the record: %s B, sum %s)", #text, H.adler32(text), tostring(want[1]), tostring(want[2])) or tostring(why))
			end
		end
		-- the finder can fail (every run): in a copy of Dg.enterTreasure with the birth line written without its pcall the
		-- line is reported missing; with the line as written it is found and taken out to the base's shape
		local row = KEPT_FUNCS[2]
		local text = H.funcOf(row[1], row[2])
		local bare = text and (H.takeLine(text, row) or text)
		local tail = row[3] .. "end"
		local okShape = bare ~= nil and bare:sub(-#tail) == tail
		local missing, found = nil, nil
		if okShape then
			local head = bare:sub(1, -#tail - 1)
			local _, whyBare = H.takeLine(head .. row[3] .. "\tDg.restartBirth(run)\nend", row)
			missing = whyBare
			found = H.takeLine(head .. row[3] .. row[4] .. "end", row)
		end
		T.check(okShape and missing ~= nil and found == bare, "kept bytes: (the finder can fail) a bare Dg.restartBirth(run) is reported missing; the line as written is found and taken out", tostring(missing))
	end)

	return S
end

-- [r3, critic 4] the client half: today's client meets the new traffic (A1). It pins TODAY's client: the cards stage,
-- which changes the cards on purpose, replaces it with its own checks of the same messages (CL1 to CL12,
-- hc_i2_cards*) in its own reviewed commit, never by deleting it silently (the note, risk 23)
local function clientScenarios()
	local S = {}
	local T = SmokeCommon.T
	local guarded = SmokeCommon.guarded
	local KC = _G.KC
	local fmt = string.format
	local LocalPlayer = game:GetService("Players").LocalPlayer

	local KINDS = {
		{ "birthOpen", "a birth Open (DungeonState \"Restart\", Open without For)" },
		{ "forOpen", "a For Open (DungeonState \"Restart\", Open with For)" },
		{ "go", "a Go (DungeonState \"Restart\")" },
		{ "off", "an Off (DungeonState \"Restart\")" },
		{ "resultLead", "a MatchResult with Lead" },
		{ "resultNext", "a MatchResult with Next" },
		{ "stateLead", "an \"Ended\" MatchState with Lead" },
		{ "stateRestart", "an \"Ended\" MatchState with Restart" },
		{ "stateStay", "an \"Ended\" MatchState whose Members carry Stay" },
	}
	-- which of the nine kinds one replication entry is (a list of keys)
	local function kindsOf(remote, args)
		local out = {}
		local a1, a2 = args[1], args[2]
		if remote == "DungeonState" and a1 == "Restart" and type(a2) == "table" then
			if a2.Open == true and a2.For == nil then
				out[#out + 1] = "birthOpen"
			elseif a2.Open == true then
				out[#out + 1] = "forOpen"
			elseif a2.Go == true then
				out[#out + 1] = "go"
			elseif a2.Off == true then
				out[#out + 1] = "off"
			end
		elseif remote == "MatchResult" and type(a1) == "table" then
			if a1.Lead ~= nil then
				out[#out + 1] = "resultLead"
			end
			if a1.Next ~= nil then
				out[#out + 1] = "resultNext"
			end
		elseif remote == "MatchState" and type(a1) == "table" and a1.Phase == "Ended" then
			if a1.Lead ~= nil then
				out[#out + 1] = "stateLead"
			end
			if a1.Restart ~= nil then
				out[#out + 1] = "stateRestart"
			end
			for _, m in ipairs(type(a1.Members) == "table" and a1.Members or {}) do
				if type(m) == "table" and m.Stay ~= nil then
					out[#out + 1] = "stateStay"
					break
				end
			end
		end
		return out
	end
	-- the args of an entry with every new field taken out (the control copy); nil = drop the message (a Restart)
	local function stripped(remote, args)
		if remote == "DungeonState" and args[1] == "Restart" then
			return nil
		end
		if (remote == "MatchResult" or remote == "MatchState") and type(args[1]) == "table" then
			local t = {}
			for k, v in pairs(args[1]) do
				if k ~= "Lead" and k ~= "Next" and k ~= "Restart" then
					t[k] = v
				end
			end
			if type(t.Members) == "table" then
				local members = {}
				for i, m in ipairs(t.Members) do
					local c = {}
					for k, v in pairs(type(m) == "table" and m or {}) do
						if k ~= "Stay" then
							c[k] = v
						end
					end
					members[i] = c
				end
				t.Members = members
			end
			local copy = { n = args.n }
			for i = 1, args.n do
				copy[i] = args[i]
			end
			copy[1] = t
			return copy
		end
		return args
	end
	local function packArgs(args)
		local parts = {}
		for i = 1, args.n do
			parts[i] = "[" .. i .. "]=" .. Mock.Serialize(args[i])
		end
		return "{n=" .. args.n .. (args.n > 0 and ("," .. table.concat(parts, ",")) or "") .. "}"
	end

	-- (held-calls I2 cards stage, PLAN_hc-cards_I2cards.md 5.2) the lane's real server traffic replayed into the client
	-- with the cards: the same players, warm-up and control as hc_i2_today_client (which it replaced in task 8). Now the
	-- rows come: outside the row (the Actions frame, OK, the footer) the texts are the control's; each player's row is
	-- the one their messages call for; the only sends are the CL4 acks, once per record
	local function outsideTexts(kind)
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local out = {}
		for _, d in ipairs(pg and pg:GetDescendants() or {}) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and tostring(d.Text) ~= "" then
				local ok, cur = true, d
				while cur and not cur:IsA("LayerCollector") do
					if (cur:IsA("GuiObject") and not cur.Visible) or cur.Name == "Actions" or cur.Name == "OkButton" or cur.Name == "Footer" then
						ok = false
						break
					end
					cur = cur.Parent
				end
				if ok and cur and (not cur:IsA("ScreenGui") or cur.Enabled) then
					out[#out + 1] = tostring(d.Text)
				end
			end
		end
		table.sort(out)
		return kind .. ": " .. table.concat(out, " | ")
	end
	local function rowNow(kind)
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local name = (kind == "MatchResult") and "ResultCard" or "EndCard"
		local card = pg and pg:FindFirstChild(name, true)
		local ok = card and card:FindFirstChild("OkButton", true)
		local shown = card ~= nil and card.Visible
		return card and card:GetAttribute("RestartRow") or "none", ok ~= nil and ok.Visible, shown
	end

	S.hc_i2_cards_replay = guarded("hc_i2_cards_replay", function()
		if REPLICATION == nil then
			T.fail("hc_i2_cards_replay: no replication log: run it in one call with the lane's server checks")
			return
		end
		if KC.gui() == nil or KC.gui():FindFirstChild("NimbusHud") == nil then
			T.fail("hc_i2_cards_replay: there is no NimbusHud (HudController failed to start, see client_load)")
			return
		end
		local first, ownRow = {}, {}
		for i = 1, #REPLICATION do
			local e = REPLICATION[i]
			if e.kind == "remote" and e.target == "client" and e.userId and (e.remote == "DungeonState" or e.remote == "MatchResult" or e.remote == "MatchState") then
				local ok, args = pcall(Mock.Deserialize, e.args)
				if ok and type(args) == "table" then
					for _, k in ipairs(kindsOf(e.remote, args)) do
						first[k] = first[k] or e.userId
						if k == "birthOpen" or k == "resultLead" then
							ownRow[e.userId] = true
						end
					end
				end
			end
		end
		local users, seen, missing = {}, {}, 0
		for _, k in ipairs(KINDS) do
			local uid = first[k[1]]
			if not T.check(uid ~= nil, "the cards' replay: the lane's server run sent " .. k[2]) then
				missing = missing + 1
			elseif not seen[uid] then
				seen[uid] = true
				users[#users + 1] = uid
			end
		end
		if missing > 0 then
			return
		end
		local me = LocalPlayer.UserId
		local function entriesFor(uid, control)
			local from, to = math.huge, -math.huge
			for i = 1, #REPLICATION do
				local e = REPLICATION[i]
				if e.userId == uid and (e.kind == "remote" or e.kind == "attr") then
					from, to = math.min(from, e.time), math.max(to, e.time)
				end
			end
			local out = {}
			for i = 1, #REPLICATION do
				local e = REPLICATION[i]
				if e.time >= from and e.time <= to then
					local copy = nil
					if e.kind == "remote" and (e.userId == uid or (e.target == "all" and e.remote ~= "ArenaState")) then
						copy = { time = e.time, kind = "remote", remote = e.remote, target = e.target, userId = (e.userId == uid) and me or e.userId, args = e.args }
						if control and e.userId == uid then
							local args = Mock.Deserialize(e.args)
							local s = stripped(e.remote, args)
							if s == nil then
								copy = { time = e.time, kind = "pause" }
							elseif s ~= args then
								copy.args = packArgs(s)
							end
						end
					elseif (e.kind == "attr" or e.kind == "health") and e.userId == uid then
						copy = {}
						for k, v in pairs(e) do
							copy[k] = v
						end
						copy.userId = me
					end
					if copy then
						out[#out + 1] = copy
					end
				end
			end
			return out
		end
		local function reset()
			LocalPlayer:SetAttribute("InMatch", false)
			KC.toClient("MatchState", nil)
			KC.toClient("PartyState", nil)
			KC.advance(60) -- (a held End card, its hold and its repeats run out)
		end
		local function replay(uid, control, label)
			local entries = entriesFor(uid, control)
			reset()
			local shots, rows, oks, marks, wants = {}, {}, {}, {}, {}
			local runId, opens, offs = nil, {}, {}
			local logFrom = #Mock.RemoteLog
			Mock.RunReplay(entries, nil, function(e)
				if e.kind == "remote" and e.userId == me and e.remote == "MatchResult" then
					marks[#marks + 1] = #Mock.RemoteLog -- (an obby record is one MatchResult: its ack is keyed by it)
				end
				if e.kind == "remote" and e.userId == me then
					local isEnd, want = false, false
					local ok, args = pcall(Mock.Deserialize, e.args)
					args = (ok and type(args) == "table") and args or {}
					if e.remote == "DungeonState" then
						local p = type(args[2]) == "table" and args[2] or {}
						if args[1] == "Run" and type(p.RunId) == "string" then
							runId = p.RunId
						elseif args[1] == "Restart" and type(p.Id) == "string" then
							opens[p.Id] = opens[p.Id] or (p.Open == true)
							offs[p.Id] = offs[p.Id] or (p.Off == true)
						end
						isEnd = args[1] == "End"
						-- (the row this End calls for: its run's birth Open came and no Off before it, and the card is a
						-- clear's card, not the loss screen)
						want = isEnd and runId ~= nil and opens[runId] == true and not offs[runId] and p.Cleared == true
					elseif e.remote == "MatchResult" then
						local r = type(args[1]) == "table" and args[1] or {}
						want = r.Won == true and r.Lead ~= nil
					end
					if isEnd or e.remote == "MatchResult" then
						KC.advance(1.0)
						shots[#shots + 1] = outsideTexts(e.remote)
						local row, okShown, shown = rowNow(e.remote)
						rows[#rows + 1] = e.remote .. " " .. tostring(row) .. (shown and "" or " (hidden)") .. (want and " (a row due)" or "")
						oks[#oks + 1] = (e.remote == "MatchResult") or okShown == true
						wants[#wants + 1] = want and (row == nil or row == "none") and (e.remote .. " " .. #shots) or nil
					end
				end
			end, 4)
			KC.advance(16)
			KC.flushWarnings("hc_i2_cards_replay (" .. label .. ")")
			KC.flushErrors("hc_i2_cards_replay (" .. label .. ")")
			local sends, other = {}, nil
			for i = logFrom + 1, #Mock.RemoteLog do
				local r = Mock.RemoteLog[i]
				if r.kind == "server" and type(r.args) == "table" then
					local a1, a2, a3 = r.args[1], r.args[2], r.args[3]
					if r.remote == "DungeonRequest" and a1 == "Stay" and a2 == true then
						local key = "D" .. tostring(a3)
						sends[key] = (sends[key] or 0) + 1
					elseif r.remote == "ObbyPick" and (r.args.n or 0) >= 2 and a2 == "Stay" then
						local rec = 0
						for _, m in ipairs(marks) do
							rec = rec + ((m < i) and 1 or 0)
						end
						local key = "O" .. tostring(a1) .. "#" .. rec
						sends[key] = (sends[key] or 0) + 1
					elseif (r.remote == "DungeonRequest" and (a1 == "Again" or a1 == "Next" or a1 == "Stay")) or (r.remote == "ObbyPick" and (r.args.n or 0) >= 2 and a2 ~= nil) or r.remote == "LeaveMatch" then
						other = other or (r.remote .. " " .. tostring(a1) .. ", " .. tostring(a2))
					end
				end
			end
			reset()
			local missed, due = {}, 0
			for _, r in ipairs(rows) do
				due = due + (r:find("a row due") and 1 or 0)
			end
			for _, w in pairs(wants) do
				missed[#missed + 1] = w
			end
			return shots, rows, oks, sends, other, #entries, due, missed
		end
		local total, dueAll = 0, 0
		for _, uid in ipairs(users) do
			local label = "player " .. tostring(uid)
			replay(uid, true, label .. ", the warm-up")
			local shotsC, rowsC, oksC, sendsC, otherC, nC = replay(uid, true, label .. ", the control")
			local shotsR, rowsR, _, sendsR, otherR, nR, due, missed = replay(uid, false, label .. ", the real traffic")
			dueAll = dueAll + due
			total = total + nC + nR
			local same, why = #shotsC == #shotsR and #shotsR > 0, fmt("%d / %d End and result cards", #shotsC, #shotsR)
			if same then
				for i = 1, #shotsR do
					if shotsC[i] ~= shotsR[i] then
						same, why = false, "card " .. i .. ": control \"" .. shotsC[i]:sub(1, 300) .. "\" / real \"" .. shotsR[i]:sub(1, 300) .. "\""
						break
					end
				end
			end
			T.check(same, "the cards' replay (" .. label .. "): outside the row (Actions, OK, the footer) the texts after every End and MatchResult are the control's", why)
			local allOk, rowsCtl = true, table.concat(rowsC, ", ")
			for _, v in ipairs(oksC) do
				allOk = allOk and v
			end
			T.check(allOk and not rowsCtl:find("leader") and not rowsCtl:find("member") and not rowsCtl:find("planks"), "the cards' replay (" .. label .. "): the control is today's cards (OK on every End, no row)", rowsCtl)
			T.check(#missed == 0, "the cards' replay (" .. label .. "): every card that calls for a row shows one (a clear whose run's birth Open came with no Off before it; a won result with an own Lead)", table.concat(missed, ", ") .. " | " .. table.concat(rowsR, ", "))
			local twice = nil
			for key, n in pairs(sendsR) do
				if n > 1 then
					twice = key .. " x" .. n
				end
			end
			T.check(otherC == nil and next(sendsC) == nil, "the cards' replay (" .. label .. "): the control sends nothing", tostring(otherC))
			T.check(otherR == nil and twice == nil, "the cards' replay (" .. label .. "): the only sends are the CL4 acks, once per record (no Again, Next, Restart, decline)", tostring(otherR or twice))
			T.info(fmt("*hc_i2_cards_replay %s: rows %s; the control's %s", label, table.concat(rowsR, ", "), rowsCtl))
		end
		T.check(dueAll > 0, "the cards' replay: the server run's traffic calls for rows (the check never passes empty)", tostring(dueAll))
		T.info(fmt("*hc_i2_cards_replay: %d players replayed (a warm-up, the control, the real traffic; %d entries compared; %d cards called for a row)", #users, total, dueAll))
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
