-- smoke_hc_arena.lua: the held-calls lane `hc-arena` (C52, C16, I9; wave 1b, .superpowers/held-calls/PLAN.md section 4).
-- Both worlds (ARGS.context picks the half; the phone world loads the client half); registered on its own hc(...) line in
-- tools/smoke.py. The lane edits only this file, that line and its tools/README.md row.
--
-- Step 1 of C16, the ladder table (tools only: the opt-in mode SIM_BATTLE="ladder" of tools/sim_battle.lua, PLAN.md C16
-- step 1; route BALANCE: one check per knob). All four are pure (server world, no boot) and load the sim as a library:
--   hc_c16_ladder_optin   the knob `ladder` (and its word `cost`): the mode is opt-in and never a section. SIM.order is
--                         the 14 sections of the report and none of them is the ladder; SIM.parseArgs leaves the mode off
--                         for every option string the report takes today; SIM.main("only=roster") still prints the report
--                         (header, the Roster section, SUMMARY) and not one ladder line; SIM.main("ladder cost ...") runs
--                         the ladder alone (no report header, no section, no TARGET line). The byte-for-byte proof that
--                         the report's output did not move is tools/sim_battle_same.py (a diff against the base file)
--   hc_c16_ladder_rungs   the knobs `step=` and `tiers=`: per tier the rungs by the highest pet's level are the plan's
--                         (Starter 19 18 14 10 6 2 1; Mid 49 47 43 .. 23 20; High 79 77 73 .. 53 50; Max 100 96 .. 80: 31
--                         rungs); every rung is the reference team SIM.RaidTeams[tier] with only Level moved (the same
--                         species, Tier, Evo and Train; all three pets by the same number of levels, each held inside the
--                         tier's own Level range), its highest pet at the rung's level, the team still in its tier and no
--                         evolved pet under the level its stage needs; step=8 widens the rungs; tiers= runs those tiers only
--   hc_c16_ladder_pick    the knob `confirm=` and the goals (fights faked by level, so the rule itself is read): goal A =
--                         BattleCatalog.Raid.MaxRaiders teams win at least SIM.Targets.Raid.Eight % on EVERY boss, goal B =
--                         three teams win at least half on every boss; the levels between the lowest sweep rung that meets
--                         a goal and the rung under it are run one by one; the picked rung and the rung under it are run
--                         with 48 seeds in the goal's group size; a pick that fails at 48 seeds moves up, one whose lower
--                         neighbour passes at 48 moves down; 33 of 48 is not 70% (34 is); a goal no rung meets is "none"
--                         and that rests on 48 seeds at the tier's top rung; N = the rung's BattleCatalog.TeamPower rounded
--                         UP to two significant digits; `none` names the rungs it ran with 48 seeds (the top, the sweep's
--                         best); a bottom pick says when every sweep rung meets the goal (N is then the tier's floor, not a
--                         threshold); the drift pin's three fights are one a group size; the fixture is written only by a run with the plan's seeds, every
--                         tier and every boss (confirm under 48, or fewer sweep seeds, is a trial run: no fixture)
--   hc_c16_ladder_cells   the knobs `seeds1=` / `seeds3=` / `seeds8=`, `bosses=`, `out=` / `fixture=` and `cost` (real
--                         fights, a few): a cell is SIM.raidCell's own result for that rung's team (alone, in three and in
--                         eight, with the seeds asked); every finished cell is appended to the cells log, so a run that is
--                         killed resumes (the second run fights nothing, a log cut to three cells runs the rest); the table
--                         names each rung's levels and TeamPower; a recorded fight (SIM.ladderFight) is one seed of
--                         SIM.raidCell; `cost` times one cell a group size, prints the run's expected length, writes nothing
--
-- The client world (I9 and C52; the lane's checks of those two items, run red on held-calls dab6f662, the lane's cut, with
-- this file and the lane's tools against a clean checkout: PLAN.md section 1, rule 2):
--   hc_i9_chapter_counter I9 (pick A): at global steps 1, 5, 9, 10, 14, 15, 18, 19, 21 the card's counter reads "Chapter 1 ·
--                         1/9" .. "Chapter 4 · 3/3" (the step inside its chapter over the chapter's steps: 9, 5, 4, 3), whole
--                         in its tag at real widths; the block row is that chapter's steps (one block a step, the current
--                         gold, the ones before it grass, the rest the sunk well); folded, the strip reads "5/9" over the
--                         chapter's cells in groups of three. On the phones (844x390, 640x360, 390x844, 360x640: touch, the
--                         game's RUN and DASH keys on screen, which the card steps round) the card the player opens keeps
--                         its counter at every step - the long form or the short "5/9", never dropped - whole, inside the
--                         card and clear of the fold, the name plank, the title and the block row, and a shown block row has
--                         no sliver blocks (each 10 px or more: where groups of three would be thinner the row gives way).
--                         The guide measures at real widths there (TutorialController.Metrics.MEASURE: smoke_common's
--                         advance table, as dump_gui's renders do)
--   hc_c52_tier_legend    C52 (pick A): the dare panel and the Raid page's "Your tier" tile each show one muted legend row
--                         (crown "Boss level", sword "Boss hits", coin "Rewards", each word led by its icon) above the chips
--                         (under the dare panel's intro; under the tile's caption), whole on one line inside its box, every
--                         word >= 14 screen px, at 1280x720 and 844x390 (the 66% dock: the long words), 640x360 and 390x844
--                         (touch: a row too narrow for the long words may show "Level", "Hits", "Rewards"); the dare
--                         panel's rows (a Starter team's three; on the phones a Mid team's two too) and their Dare buttons
--                         stay inside the panel's body (not asked at 640x360: the base already ran the third row past it),
--                         and its intro line stays where the panel has the room (PC, a Mid team on the phones):
--                         must-not-change parts, green on the base
-- Plain Lua 5.1 syntax only. Deterministic: seeded fights only, an in-memory file table (no disk writes); the client
-- world on the mock clock, the viewport, the input, the tutorial state and the profile put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format
local floor, ceil = math.floor, math.ceil

----------------------------------------------------------------------------------------------------------------------
-- server world (pure: the ladder mode of tools/sim_battle.lua)
----------------------------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K

	local function loadModule(name)
		local inst = K.moduleInstance("shared/" .. name)
		if not inst then
			return nil
		end
		local ok, result = pcall(require, inst)
		return (ok and type(result) == "table") and result or nil
	end

	-- a fresh copy of the sim library (SIM.main keeps its lines and targets per load), its prints collected
	local function loadSim()
		local src = nil
		for _, candidate in ipairs({ "tools/sim_battle.lua", "sim_battle.lua", "../tools/sim_battle.lua" }) do
			local fh = io.open(candidate, "r")
			if fh then
				src = fh:read("*a")
				fh:close()
				break
			end
		end
		if not src then
			return nil, "tools/sim_battle.lua not found from the working directory"
		end
		local chunk, err = (loadstring or load)(src, "=tools/sim_battle.lua")
		if not chunk then
			return nil, err
		end
		_G.SIM_BATTLE_LIBRARY = true
		local ok, SIM = pcall(chunk)
		_G.SIM_BATTLE_LIBRARY = nil
		if not ok or type(SIM) ~= "table" then
			return nil, tostring(SIM)
		end
		local printed = {}
		SIM.print = function(s)
			printed[#printed + 1] = tostring(s)
		end
		return SIM, printed
	end

	-- the sim with the ladder mode, or nil after one failing line (the red on a base without the mode)
	local function ladderSim(label)
		local SIM, printed = loadSim()
		if not T.check(SIM ~= nil, label .. ": tools/sim_battle.lua loads as a library", tostring(printed)) then
			return nil
		end
		local has = type(SIM.raidLadder) == "function" and type(SIM.ladderRungs) == "function" and type(SIM.ladderTeam) == "function" and type(SIM.ladderRoundUp) == "function" and type(SIM.ladderFight) == "function" and type(SIM.parseArgs) == "function" and type(SIM.Ladder) == "table"
		if not T.check(has, label .. ": the sim has the opt-in ladder mode (SIM.raidLadder, ladderRungs, ladderTeam, ladderRoundUp, ladderFight, parseArgs, SIM.Ladder)") then
			return nil
		end
		return SIM, printed
	end

	-- an in-memory file table for the mode's opts.fs (read / append / write)
	local function memFs()
		local fs = { files = {}, appends = 0, writes = 0 }
		function fs.read(path)
			return fs.files[path]
		end
		function fs.append(path, text)
			fs.files[path] = (fs.files[path] or "") .. text
			fs.appends = fs.appends + 1
		end
		function fs.write(path, text)
			fs.files[path] = text
			fs.writes = fs.writes + 1
		end
		return fs
	end

	local function countLines(text, prefix)
		local n = 0
		for line in tostring(text or ""):gmatch("[^\n]+") do
			if line:sub(1, #prefix) == prefix then
				n = n + 1
			end
		end
		return n
	end

	local function joined(list)
		local parts = {}
		for i, v in ipairs(list or {}) do
			parts[i] = tostring(v)
		end
		return table.concat(parts, " ")
	end

	-- a faked cell runner for opts.run: `rule(tierId, top, players, seeds, boss)` -> wins; counts its calls
	local function fakeRun(rule)
		local calls = { n = 0, fights = 0, seen = {} }
		local function run(boss, tierId, players, seeds, pets)
			local top = 0
			for _, p in ipairs(pets) do
				if p.Level > top then
					top = p.Level
				end
			end
			calls.n = calls.n + 1
			calls.fights = calls.fights + seeds
			calls.seen[#calls.seen + 1] = { boss = boss, tier = tierId, players = players, seeds = seeds, top = top }
			local wins = rule(tierId, top, players, seeds, boss)
			return { n = seeds, wins = { [1] = wins, [2] = seeds - wins }, winPct = floor(100 * wins / seeds + 0.5), avgDur = 150, avgWonDur = wins > 0 and 140 or 0, timeouts = 0 }
		end
		return run, calls
	end

	local PLAN_RUNGS = {
		Starter = { 19, 18, 14, 10, 6, 2, 1 },
		Mid = { 49, 47, 43, 39, 35, 31, 27, 23, 20 },
		High = { 79, 77, 73, 69, 65, 61, 57, 53, 50 },
		Max = { 100, 96, 92, 88, 84, 80 },
	}
	local SECTIONS = { "roster", "fighter", "support", "levels", "duels", "raids", "ring", "dungeon", "progress", "training", "forms", "move", "perf", "progression" }

	------------------------------------------------------------------------------------------------------------------
	S.hc_c16_ladder_optin = guarded("hc_c16_ladder_optin", function()
		local SIM, printed = ladderSim("ladder optin")
		if not SIM then
			return
		end
		-- never a section: the report's order is what it was
		T.eq(joined(SIM.order), joined(SECTIONS), "ladder optin: SIM.order is the report's 14 sections, the ladder is not one of them")
		T.check(SIM.sections.ladder == nil and SIM.sections.raidLadder == nil and SIM.sections.raidladder == nil, "ladder optin: no section is named after the ladder (SIM_BATTLE=full and only=... cannot reach it)")
		-- off unless the word is there
		local offAll = true
		for _, args in ipairs({ "", "quick", "full", "quick xpmult=2", "quick only=duels,raids", "seeds=8 verbose", "--quick --only=raids" }) do
			local o = SIM.parseArgs(args)
			if o.ladder or o.cost then
				offAll = false
			end
		end
		T.check(offAll, "ladder optin: the mode is off for every option string the report takes today (\"\", quick, full, xpmult=, only=, seeds=, verbose)")
		local on = SIM.parseArgs("ladder tiers=Starter,Mid step=8 seeds1=2 seeds3=3 seeds8=4 confirm=5 bosses=storm_titan out=a/b fixture=c/d.lua")
		T.check(on.ladder == true and on.cost ~= true and on.step == 8 and on.seeds1 == 2 and on.seeds3 == 3 and on.seeds8 == 4 and on.confirm == 5 and on.out == "a/b" and on.fixture == "c/d.lua" and joined(on.tiers) == "Starter Mid" and joined(on.bosses) == "storm_titan", "ladder optin: the word `ladder` turns the mode on and its knobs are read (tiers, step, seeds1 / 3 / 8, confirm, bosses, out, fixture)")
		T.check(SIM.parseArgs("ladder cost").cost == true, "ladder optin: `ladder cost` asks for the cost estimate")
		-- the report without the word: still the report, no ladder line
		local okMain = SIM.main("only=roster")
		local header, roster, summary, ladderLines = false, false, false, 0
		for _, line in ipairs(printed) do
			header = header or line:find("Nimbus Climb battle balance report (full, 64 seeds per matchup)", 1, true) ~= nil
			roster = roster or line:find("== Roster", 1, true) ~= nil
			summary = summary or line:find("SUMMARY:", 1, true) ~= nil
			if line:lower():find("ladder", 1, true) then
				ladderLines = ladderLines + 1
			end
		end
		T.check(okMain == true and header and roster and summary and ladderLines == 0, "ladder optin: SIM.main(\"only=roster\") prints the report (header, Roster, SUMMARY) and not one ladder line", fmt("ok %s header %s roster %s summary %s ladder lines %d", tostring(okMain), tostring(header), tostring(roster), tostring(summary), ladderLines))
		-- the word alone runs the ladder and nothing else (cost: three timed cells of one tier, nothing written)
		local before = #printed
		local okLadder, res = SIM.main("ladder cost tiers=Starter")
		local reportLines, ladderSaid = 0, 0
		for i = before + 1, #printed do
			local line = printed[i]
			if line:find("battle balance report", 1, true) or line:find("TARGET", 1, true) or line:find("SUMMARY:", 1, true) or line:find("== Roster", 1, true) or line:find("== Raids per boss", 1, true) then
				reportLines = reportLines + 1
			end
			if line:lower():find("ladder", 1, true) then
				ladderSaid = ladderSaid + 1
			end
		end
		T.check(okLadder == true and type(res) == "table" and type(res.cost) == "table" and reportLines == 0 and ladderSaid >= 1, "ladder optin: SIM.main(\"ladder cost tiers=Starter\") runs the ladder alone (no report header, no section, no TARGET / SUMMARY line)", fmt("ok %s report lines %d ladder lines %d", tostring(okLadder), reportLines, ladderSaid))
		-- a real run needs to be told where its cells log and table go
		local okBare, bare = SIM.main("ladder tiers=Starter")
		T.check(okBare == false and type(bare) == "table" and bare.fights == 0, "ladder optin: `ladder` without out=DIR (and without cost) refuses and fights nothing", fmt("ok %s fights %s", tostring(okBare), type(bare) == "table" and tostring(bare.fights) or "?"))
	end)

	------------------------------------------------------------------------------------------------------------------
	S.hc_c16_ladder_rungs = guarded("hc_c16_ladder_rungs", function()
		local SIM = ladderSim("ladder rungs")
		if not SIM then
			return
		end
		local BC, PC = loadModule("BattleCatalog"), loadModule("PetCatalog")
		if not T.check(BC ~= nil and PC ~= nil, "ladder rungs: BattleCatalog and PetCatalog load") then
			return
		end
		T.check(SIM.Ladder.Step == 4 and SIM.Ladder.Seeds[1] == 24 and SIM.Ladder.Seeds[3] == 24 and SIM.Ladder.Seeds[8] == 12 and SIM.Ladder.Confirm == 48, "ladder rungs: the plan's defaults (a rung every 4 levels; 24 seeds alone, 24 in three, 12 in eight; 48 at the picked rungs)")
		local total = 0
		local teams = T.tally("ladder rungs: every rung is the reference team with only Level moved, inside the tier, its highest pet at the rung")
		for _, tierId in ipairs(BC.RaidTierOrder) do
			local tier = BC.RaidTierById(tierId)
			local lo, hi = tier.Level[1], tier.Level[2]
			local rungs = SIM.ladderRungs(tierId)
			T.eq(joined(rungs), joined(PLAN_RUNGS[tierId]), "ladder rungs: " .. tierId .. " = the plan's rungs by the highest pet's level")
			total = total + #rungs
			local ref = SIM.RaidTeams[tierId]
			local refTop = 0
			for _, p in ipairs(ref) do
				refTop = math.max(refTop, p.Level)
			end
			-- every level of the tier is a rung the refinement may ask for
			for top = lo, hi do
				local pets = SIM.ladderTeam(tierId, top)
				local ok, why = type(pets) == "table" and #pets == #ref, "no team"
				if ok then
					local highest = 0
					for i, p in ipairs(pets) do
						local r = ref[i]
						local want = math.max(lo, math.min(hi, r.Level + (top - refTop)))
						if p.Key ~= r.Key or p.Tier ~= r.Tier or p.Evo ~= r.Evo or p.Train ~= r.Train then
							ok, why = false, fmt("pet %d is not the reference pet", i)
						elseif p.Level ~= want or p.Level < lo or p.Level > hi then
							ok, why = false, fmt("pet %d level %s, expected %d", i, tostring(p.Level), want)
						elseif (p.Evo or 0) > 0 and p.Level < PC.EvolutionLevels[p.Evo] then
							ok, why = false, fmt("pet %d is stage %d under level %d", i, p.Evo, PC.EvolutionLevels[p.Evo])
						end
						highest = math.max(highest, p.Level)
					end
					if ok and highest ~= top then
						ok, why = false, fmt("highest %d", highest)
					end
					if ok and BC.RaidTierOfTeam(pets).Id ~= tierId then
						ok, why = false, "the team left its tier"
					end
				end
				teams:case(ok, fmt("%s L%d: %s", tierId, top, why))
			end
			T.check(SIM.ladderTeam(tierId, lo - 1) == nil and SIM.ladderTeam(tierId, hi + 1) == nil, "ladder rungs: " .. tierId .. " has no rung outside its Level range")
			T.eq(SIM.powerOf(SIM.ladderTeam(tierId, refTop)), SIM.powerOf(ref), "ladder rungs: " .. tierId .. "'s reference rung is SIM.RaidTeams." .. tierId .. " itself (the same TeamPower)")
		end
		teams:report()
		T.eq(total, 31, "ladder rungs: 31 rungs in all")
		-- the knob step=: the rungs widen, the top, the reference and the bottom stay
		T.eq(joined(SIM.ladderRungs("Starter", 8)), "19 18 10 2 1", "ladder rungs: step=8 widens Starter's rungs to 19 18 10 2 1")
		T.eq(joined(SIM.ladderRungs("Mid", 10)), "49 47 37 27 20", "ladder rungs: step=10 widens Mid's rungs to 49 47 37 27 20")
		T.eq(joined(SIM.ladderRungs("Max", 1)), joined({ 100, 99, 98, 97, 96, 95, 94, 93, 92, 91, 90, 89, 88, 87, 86, 85, 84, 83, 82, 81, 80 }), "ladder rungs: step=1 is every level of the tier, none twice")
		-- the knob tiers=: only those tiers are run (fights faked: nobody wins)
		local run, calls = fakeRun(function()
			return 0
		end)
		local fs = memFs()
		local res = SIM.raidLadder({ tiers = { "Mid" }, step = 10, run = run, fs = fs, out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local onlyMid = type(res) == "table" and type(res.tiers) == "table" and res.tiers.Mid ~= nil and res.tiers.Starter == nil and res.tiers.High == nil and res.tiers.Max == nil
		for _, c in ipairs(calls.seen) do
			onlyMid = onlyMid and c.tier == "Mid"
		end
		T.check(onlyMid and calls.n > 0, "ladder rungs: tiers=Mid runs Mid's cells and no other tier's", fmt("%d cells", calls.n))
		local sweepTops = {}
		if type(res) == "table" and res.tiers and res.tiers.Mid then
			for _, rung in ipairs(res.tiers.Mid.rungs) do
				if rung.Sweep then
					sweepTops[#sweepTops + 1] = rung.Top
				end
			end
		end
		T.eq(joined(sweepTops), "49 47 37 27 20", "ladder rungs: the run's sweep uses the step it was given (step=10, Mid)")
		T.check(type(res) == "table" and res.official == false and fs.files["mem/fixture.lua"] == nil, "ladder rungs: one tier at a wider step is a trial run (no fixture written)")
	end)

	------------------------------------------------------------------------------------------------------------------
	S.hc_c16_ladder_pick = guarded("hc_c16_ladder_pick", function()
		local SIM = ladderSim("ladder pick")
		if not SIM then
			return
		end
		local BC = loadModule("BattleCatalog")
		if not T.check(BC ~= nil, "ladder pick: BattleCatalog loads") then
			return
		end
		-- the goals come from the game's own numbers
		local A, B = SIM.Ladder.Goals[1], SIM.Ladder.Goals[2]
		T.check(A.Id == "A" and A.Players == BC.Raid.MaxRaiders and A.Players == 8 and A.Pct == SIM.Targets.Raid.Eight and A.Pct == 70, "ladder pick: goal A = a full party (BattleCatalog.Raid.MaxRaiders = 8) wins at least SIM.Targets.Raid.Eight = 70% on every boss")
		T.check(B.Id == "B" and B.Players == 3 and B.Pct == 50 and #SIM.Ladder.Goals == 2, "ladder pick: goal B = three teams win at least half on every boss")
		-- N: the rung's power rounded UP to two significant digits
		local roundOk = true
		for _, pair in ipairs({ { 1, 1 }, { 9, 9 }, { 87, 87 }, { 99, 99 }, { 100, 100 }, { 101, 110 }, { 121, 130 }, { 130, 130 }, { 999, 1000 }, { 1000, 1000 }, { 1001, 1100 }, { 1234, 1300 }, { 12345, 13000 }, { 98001, 99000 }, { 99001, 100000 } }) do
			if SIM.ladderRoundUp(pair[1]) ~= pair[2] then
				roundOk = false
				T.fail("ladder pick: ladderRoundUp(" .. pair[1] .. ")", fmt("expected %d, got %s", pair[2], tostring(SIM.ladderRoundUp(pair[1]))))
			end
		end
		T.check(roundOk, "ladder pick: N is the power rounded UP to two significant digits (121 -> 130, 1,234 -> 1,300, 99 -> 99, 1,000 -> 1,000)")

		local function need(pct, seeds)
			return ceil(pct * seeds / 100)
		end
		local STORM = "storm_titan"
		-- Case 1 (the plain path). Starter: eight teams win everything from L13 up, nothing under it; three teams never
		-- win. Mid: eight teams win EXACTLY the least count that is 70% from L35 up and one fight fewer at L31-L34 (33 of
		-- 48, 8 of 12: not 70%); three teams win exactly half from L44 up on every boss but the Storm Titan, which they
		-- never beat (one boss under the goal = no rung). High, Max: everybody wins everything (the tier's bottom is picked,
		-- it has no rung under it).
		local run1, calls1 = fakeRun(function(tierId, top, players, seeds, boss)
			if tierId == "Starter" then
				return (players == 8 and top >= 13) and seeds or 0
			elseif tierId == "Mid" then
				if players == 8 then
					return top >= 35 and need(70, seeds) or (top >= 31 and need(70, seeds) - 1 or 0)
				elseif players == 3 then
					return (top >= 44 and boss ~= STORM) and need(50, seeds) or 0
				end
				return 0
			end
			return players == 1 and 0 or seeds
		end)
		local fs1 = memFs()
		local r1 = SIM.raidLadder({ run = run1, fs = fs1, out = "mem", fixture = "mem/fixture.lua", quiet = true, args = "ladder out=mem (faked fights)" })
		if not T.check(type(r1) == "table" and type(r1.tiers) == "table" and r1.tiers.Starter ~= nil and type(r1.tiers.Starter.picks) == "table", "ladder pick: the run returns its tiers and picks") then
			return
		end
		local function powerAt(tierId, top)
			return BC.TeamPower(SIM.ladderTeam(tierId, top))
		end
		local sA = r1.tiers.Starter.picks.A
		T.check(type(sA) == "table" and sA.Top == 13 and sA.Seeds == 48 and sA.Players == 8 and sA.Power == powerAt("Starter", 13) and sA.N == SIM.ladderRoundUp(powerAt("Starter", 13)) and joined(sA.Levels) == "13 12 11", "ladder pick: Starter goal A = L13 (the sweep finds L14, the levels 11 to 13 are run one by one, 48 seeds confirm L13), N = its TeamPower rounded up", type(sA) == "table" and fmt("top %s seeds %s power %s N %s", tostring(sA.Top), tostring(sA.Seeds), tostring(sA.Power), tostring(sA.N)) or tostring(sA))
		T.check(type(sA) == "table" and type(sA.Under) == "table" and sA.Under.Top == 12 and sA.Under.Seeds == 48 and sA.Under.Meets == false and sA.Meets == true and sA.WorstPct == 100 and sA.Under.WorstPct == 0, "ladder pick: the rung under the pick (L12) was run with 48 seeds too and does not meet the goal")
		-- the levels the refinement and the confirm asked for
		local refine, confirmTops = {}, {}
		for _, c in ipairs(calls1.seen) do
			if c.tier == "Starter" and c.players == 8 and c.boss == STORM then
				if c.seeds == 48 then
					confirmTops[#confirmTops + 1] = c.top
				elseif c.top == 11 or c.top == 12 or c.top == 13 then
					refine[#refine + 1] = c.top
				end
			end
		end
		table.sort(refine)
		table.sort(confirmTops)
		T.eq(joined(refine), "11 12 13", "ladder pick: the levels between the lowest sweep rung that meets goal A (L14) and the rung under it (L10) are run one level at a time")
		T.check(#confirmTops >= 2 and confirmTops[#confirmTops] ~= nil, "ladder pick: the picked rung and the rung under it are run with 48 seeds in the goal's group size", joined(confirmTops))
		local sB = r1.tiers.Starter.picks.B
		T.check(type(sB) == "table" and sB.None == true and sB.Top == nil and sB.N == nil and type(sB.Best) == "table" and sB.Best.Top == 19 and sB.Best.Seeds == 48 and sB.Best.Players == 3, "ladder pick: a goal no rung meets is `none`, and that rests on 48 seeds at the tier's top rung (Starter goal B)", type(sB) == "table" and fmt("none %s best %s", tostring(sB.None), type(sB.Best) == "table" and tostring(sB.Best.Top) .. "@" .. tostring(sB.Best.Seeds) or "?") or tostring(sB))
		T.check(type(sB) == "table" and type(sB.Tried) == "table" and #sB.Tried == 1 and sB.Tried[1].Top == 19 and sB.Tried[1].Seeds == 48 and r1.table:find("the tier's top rung", 1, true) ~= nil, "ladder pick: `none` names every rung it ran with 48 seeds (here the tier's top rung alone)")
		T.check(type(sA) == "table" and sA.SweepAllMeet == false, "ladder pick: a pick above the tier's bottom does not claim the whole sweep (Starter goal A: the rungs under L13 fail)")
		local mA = r1.tiers.Mid.picks.A
		T.check(type(mA) == "table" and mA.Top == 35 and mA.Wins[STORM] == 34 and mA.Seeds == 48 and type(mA.Under) == "table" and mA.Under.Top == 34 and mA.Under.Wins[STORM] == 33 and mA.Under.Meets == false, "ladder pick: 34 of 48 is 70% and 33 of 48 is not (Mid goal A = L35, the rung under it L34 fails)", type(mA) == "table" and fmt("top %s wins %s", tostring(mA.Top), tostring(mA.Wins and mA.Wins[STORM])) or tostring(mA))
		local mB = r1.tiers.Mid.picks.B
		T.check(type(mB) == "table" and mB.None == true, "ladder pick: one boss under the goal is no rung (Mid goal B: three teams never beat the Storm Titan)")
		local hA, hB = r1.tiers.High.picks.A, r1.tiers.High.picks.B
		T.check(type(hA) == "table" and hA.Top == 50 and hA.Under == false and type(hB) == "table" and hB.Top == 50 and hB.Players == 3 and hB.Under == false, "ladder pick: a goal the tier's bottom rung meets picks the bottom, which has no rung under it (High, both goals)")
		T.check(type(hA) == "table" and hA.SweepAllMeet == true and r1.table:find("NO level inside the tier", 1, true) ~= nil, "ladder pick: a bottom pick whose every sweep rung meets the goal says so (the ladder found NO level inside the tier under which the group fails: N is the tier's floor, not a threshold)")
		-- an official run (the plan's seeds, every tier, every boss) writes the fixture, and the fixture is a Lua table
		T.check(r1.official == true, "ladder pick: the plan's seeds on every tier and boss is an official run")
		local fixtureText = fs1.files["mem/fixture.lua"]
		local fx = nil
		if T.check(type(fixtureText) == "string" and #fixtureText > 0, "ladder pick: an official run writes the fixture where fixture= says") then
			local chunk, err = (loadstring or load)(fixtureText, "=fixture")
			local okFx, value = false, err
			if chunk then
				okFx, value = pcall(chunk)
			end
			if T.check(okFx and type(value) == "table", "ladder pick: the fixture is a Lua file that returns a table", tostring(value)) then
				fx = value
			end
		end
		if fx then
			local t = fx.Tiers or {}
			T.check(type(t.Starter) == "table" and type(t.Starter.A) == "table" and t.Starter.A.N == sA.N and t.Starter.A.Top == 13 and t.Starter.A.Power == sA.Power and t.Starter.A.Seeds == 48 and t.Starter.A.Players == 8 and joined(t.Starter.A.Levels) == "13 12 11" and t.Starter.B == false, "ladder pick: the fixture holds per tier the candidate N of each goal, its rung, power, party size and seeds (Starter A = L13; B = false: no rung)")
			T.check(type(t.Mid) == "table" and t.Mid.A.Top == 35 and t.Mid.B == false and t.High.A.Top == 50 and t.High.B.Top == 50 and t.Max.A.Top == 80, "ladder pick: every tier is in the fixture (Mid, High, Max)")
			T.check(type(fx.Seeds) == "table" and fx.Seeds.Alone == 24 and fx.Seeds.Three == 24 and fx.Seeds.Eight == 12 and fx.Seeds.Confirm == 48 and fx.Step == 4, "ladder pick: the fixture names the seeds and the step it was made with")
			local fights = fx.Fights or {}
			local fightsOk = #fights == 3
			for i, f in ipairs(fights) do
				fightsOk = fightsOk and f.Tier == "Starter" and f.Top == 13 and f.Players == SIM.Ladder.Sizes[i] and f.Boss == BC.BossOrder[i] and f.Seed == i and type(f.Won) == "boolean" and type(f.Seconds) == "number" and f.Seconds > 0
			end
			T.check(fightsOk, "ladder pick: the fixture records three Starter fights at goal A's rung for the drift pin, one a group size (alone, in three, in eight: boss, seed, won or lost, seconds)", fmt("%d fights", #fights))
			-- a recorded fight is a real one: run again it gives the recorded result
			local f1 = fights[1]
			if fightsOk and f1 then
				local won, seconds = SIM.ladderFight(f1.Boss, f1.Tier, f1.Players, f1.Seed, SIM.ladderTeam(f1.Tier, f1.Top))
				T.check(won == f1.Won and math.abs(seconds - f1.Seconds) < 0.051, "ladder pick: a recorded fight run again with its seed gives the recorded result", fmt("%s %.1f s against %s %.1f s", tostring(won), seconds, tostring(f1.Won), f1.Seconds))
			end
		end
		T.check(type(r1.table) == "string" and r1.table:find("TRIAL", 1, true) == nil and fs1.files["mem/C16_recommended_table.txt"] == r1.table, "ladder pick: an official run's table carries no TRIAL mark and is written to out=")

		-- Case 2 (the pick fails at 48 seeds and moves up). Starter, eight teams: with the sweep's 12 seeds they win from
		-- L13 up, with 48 seeds only from L15 up
		local run2 = fakeRun(function(tierId, top, players, seeds)
			if tierId == "Starter" and players == 8 then
				return (top >= (seeds >= 48 and 15 or 13)) and seeds or 0
			end
			return 0
		end)
		local r2 = SIM.raidLadder({ tiers = { "Starter" }, run = run2, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local p2 = type(r2) == "table" and r2.tiers.Starter.picks.A or nil
		T.check(type(p2) == "table" and p2.Top == 15 and p2.Meets == true and type(p2.Under) == "table" and p2.Under.Top == 14 and p2.Under.Meets == false, "ladder pick: a pick that fails with 48 seeds moves up until one passes (L13 -> L15, L14 under it fails)", type(p2) == "table" and tostring(p2.Top) or tostring(p2))
		-- Case 3 (the rung under the pick passes at 48 seeds: the pick moves down). 12 seeds: from L13; 48 seeds: from L11
		local run3 = fakeRun(function(tierId, top, players, seeds)
			if tierId == "Starter" and players == 8 then
				return (top >= (seeds >= 48 and 11 or 13)) and seeds or 0
			end
			return 0
		end)
		local r3 = SIM.raidLadder({ tiers = { "Starter" }, run = run3, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local p3 = type(r3) == "table" and r3.tiers.Starter.picks.A or nil
		T.check(type(p3) == "table" and p3.Top == 11 and type(p3.Under) == "table" and p3.Under.Top == 10 and p3.Under.Meets == false, "ladder pick: a pick whose lower neighbour passes with 48 seeds moves down until the rung under it fails (L13 -> L11)", type(p3) == "table" and tostring(p3.Top) or tostring(p3))
		-- Case 4 (a rung above the pick that fails): it is named, never hidden. Eight teams win from L6 up, but not at L14
		local run4 = fakeRun(function(tierId, top, players, seeds)
			if tierId == "Starter" and players == 8 then
				return (top >= 6 and top ~= 14) and seeds or 0
			end
			return 0
		end)
		local r4 = SIM.raidLadder({ tiers = { "Starter" }, run = run4, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local p4 = type(r4) == "table" and r4.tiers.Starter.picks.A or nil
		T.check(type(p4) == "table" and p4.Top == 6 and type(p4.Holes) == "table" and #p4.Holes == 1 and p4.Holes[1].Top == 14 and p4.Holes[1].Seeds == 48 and type(r4.table) == "string" and r4.table:find("NOT MONOTONE", 1, true) ~= nil, "ladder pick: a rung above the pick that fails the goal is run with 48 seeds and named in the table (NOT MONOTONE)", type(p4) == "table" and fmt("top %s holes %s", tostring(p4.Top), type(p4.Holes) == "table" and #p4.Holes or "?") or tostring(p4))
		-- Case 5 (no rung meets, and the sweep's best rung is not the top): both are run with 48 seeds and named. Three
		-- teams win 40% at L6 and nothing anywhere else
		local run4b = fakeRun(function(tierId, top, players, seeds)
			return (players == 3 and top == 6) and floor(0.4 * seeds) or 0
		end)
		local r4b = SIM.raidLadder({ tiers = { "Starter" }, run = run4b, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local p4b = type(r4b) == "table" and r4b.tiers.Starter.picks.B or nil
		T.check(type(p4b) == "table" and p4b.None == true and type(p4b.Tried) == "table" and #p4b.Tried == 2 and p4b.Tried[1].Top == 19 and p4b.Tried[2].Top == 6 and p4b.Tried[1].Seeds == 48 and p4b.Tried[2].Seeds == 48 and p4b.Best.Top == 6 and p4b.Best.WorstPct == 39 and r4b.table:find("the sweep's best rung", 1, true) ~= nil and r4b.table:find("the tier's top rung", 1, true) ~= nil, "ladder pick: `none` after 48 seeds at the tier's top rung AND at the sweep's best rung, both named; the closest is the better of the two", type(p4b) == "table" and fmt("tried %s best %s", type(p4b.Tried) == "table" and #p4b.Tried or "?", type(p4b.Best) == "table" and tostring(p4b.Best.Top) or "?") or tostring(p4b))
		-- Case 6 (a sweep rung meets the goal with the sweep's seeds, then no level does with 48): the pick walks up to the
		-- tier's top and ends in `none`; every level it ran is counted, the closest one is the best of ALL of them (not the
		-- top rung by default) and the sweep's lucky rung is named. Three teams: 24 seeds, half at L1 only; 48 seeds, 21 of
		-- 48 at L7 and nothing anywhere else
		local run6 = fakeRun(function(tierId, top, players, seeds)
			if players ~= 3 then
				return 0
			end
			if seeds >= 48 then
				return top == 7 and 21 or 0
			end
			return top == 1 and need(50, seeds) or 0
		end)
		local r6b = SIM.raidLadder({ tiers = { "Starter" }, run = run6, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local p6 = type(r6b) == "table" and r6b.tiers.Starter.picks.B or nil
		local walked = type(p6) == "table" and p6.Walked or nil
		T.check(type(p6) == "table" and p6.None == true and type(walked) == "table" and walked.From == 1 and walked.To == 19 and walked.Count == 19 and p6.Best.Top == 7 and p6.Best.WorstPct == 43 and p6.Best.Seeds == 48, "ladder pick: a sweep rung that passes with the sweep's seeds and no level that passes with 48: `none`, every level from the rung to the tier's top counted (L1 to L19: 19 levels), the closest = the best of all of them", type(p6) == "table" and fmt("walked %s best %s", type(walked) == "table" and (tostring(walked.From) .. ".." .. tostring(walked.To) .. " x" .. tostring(walked.Count)) or "?", type(p6.Best) == "table" and (tostring(p6.Best.Top) .. " " .. tostring(p6.Best.WorstPct) .. "%") or "?") or tostring(p6))
		T.check(type(r6b) == "table" and type(r6b.table) == "string" and r6b.table:find("every level from L1 to L19 (19 levels)", 1, true) ~= nil and r6b.table:find("the lowest sweep rung that met it with 24 seeds", 1, true) ~= nil, "ladder pick: the table says that every level was run with 48 seeds and names the sweep rung that had passed with fewer")
		-- the knob confirm=: the picked rungs take that many seeds; under 48 the run is a trial and writes no fixture
		local run5, calls5 = fakeRun(function(tierId, top, players, seeds)
			return (players == 8 and top >= 13) and seeds or 0
		end)
		local fs5 = memFs()
		local r5 = SIM.raidLadder({ confirm = 47, run = run5, fs = fs5, out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local seen47, seen48 = false, false
		for _, c in ipairs(calls5.seen) do
			seen47 = seen47 or c.seeds == 47
			seen48 = seen48 or c.seeds == 48
		end
		T.check(type(r5) == "table" and seen47 and not seen48 and r5.tiers.Starter.picks.A.Seeds == 47, "ladder pick: confirm=47 runs the picked rungs with 47 seeds")
		T.check(type(r5) == "table" and r5.official == false and fs5.files["mem/fixture.lua"] == nil and type(r5.table) == "string" and r5.table:find("TRIAL", 1, true) ~= nil, "ladder pick: the 48 seeds at the picked rungs never shrink: confirm under 48 is a trial run (TRIAL in the table, no fixture)")
		local fs6 = memFs()
		local r6 = SIM.raidLadder({ seeds8 = 11, run = fakeRun(function()
			return 0
		end), fs = fs6, out = "mem", fixture = "mem/fixture.lua", quiet = true })
		T.check(type(r6) == "table" and r6.official == false and fs6.files["mem/fixture.lua"] == nil, "ladder pick: fewer sweep seeds than the plan's (seeds8=11) is a trial run too")
		local fs7 = memFs()
		local r7 = SIM.raidLadder({ bosses = { STORM, "lava_golem", "frost_wyrm" }, run = fakeRun(function()
			return 0
		end), fs = fs7, out = "mem", fixture = "mem/fixture.lua", quiet = true })
		T.check(type(r7) == "table" and r7.official == false and fs7.files["mem/fixture.lua"] == nil, "ladder pick: a run without every boss is a trial run (\"on every boss\" is the goal)")
	end)

	------------------------------------------------------------------------------------------------------------------
	S.hc_c16_ladder_cells = guarded("hc_c16_ladder_cells", function()
		local SIM, printed = ladderSim("ladder cells")
		if not SIM then
			return
		end
		local BC = loadModule("BattleCatalog")
		if not T.check(BC ~= nil, "ladder cells: BattleCatalog loads") then
			return
		end
		local STORM = "storm_titan"
		local CELLS, TABLE, FIXTURE = "mem/C16_recommended_cells.txt", "mem/C16_recommended_table.txt", "mem/fixture.lua"
		local fs = memFs()
		local opts = { tiers = { "Starter" }, bosses = { STORM }, step = 8, seeds1 = 2, seeds3 = 1, seeds8 = 1, confirm = 2, fs = fs, out = "mem", fixture = FIXTURE, quiet = true }
		local r = SIM.raidLadder(opts)
		if not T.check(type(r) == "table" and type(r.tiers) == "table" and r.tiers.Starter ~= nil and r.fights > 0, "ladder cells: a small real run (Starter, the Storm Titan, step 8, 2 / 1 / 1 seeds) fights") then
			return
		end
		-- the knobs seeds1= / seeds3= / seeds8= and bosses=: each sweep cell has the seeds asked, only that boss
		local rungs = r.tiers.Starter.rungs
		local byTop = {}
		for _, rung in ipairs(rungs) do
			byTop[rung.Top] = rung
		end
		local seedsOk, bossOk, sweepN = true, true, 0
		for _, rung in ipairs(rungs) do
			if rung.Sweep then
				sweepN = sweepN + 1
				for boss, bySize in pairs(rung.Cells) do
					bossOk = bossOk and boss == STORM
					seedsOk = seedsOk and bySize[1] and bySize[1].n == 2 and bySize[3] and bySize[3].n == 1 and bySize[8] and bySize[8].n == 1
				end
			end
		end
		T.check(sweepN == 5 and seedsOk, "ladder cells: seeds1=2 seeds3=1 seeds8=1: every sweep cell ran alone with 2 seeds, in three with 1, in eight with 1 (5 rungs at step 8)", fmt("%d sweep rungs", sweepN))
		T.check(bossOk, "ladder cells: bosses=storm_titan: no other boss was fought")
		-- a cell IS the sim's own raid cell for that rung's team
		local ref8 = SIM.raidCell(STORM, "Starter", 8, 1)
		local ref1 = SIM.raidCell(STORM, "Starter", 1, 2)
		local low3 = SIM.raidCell(STORM, "Starter", 3, 1, SIM.ladderTeam("Starter", 10))
		local c18, c10 = byTop[18], byTop[10]
		local same = c18 ~= nil and c10 ~= nil
		if same then
			local a, b, c = c18.Cells[STORM][8], c18.Cells[STORM][1], c10.Cells[STORM][3]
			same = a.wins == ref8.wins[1] and math.abs(a.avgDur - ref8.avgDur) < 0.051 and b.wins == ref1.wins[1] and math.abs(b.avgDur - ref1.avgDur) < 0.051 and c.wins == low3.wins[1] and math.abs(c.avgDur - low3.avgDur) < 0.051
		end
		T.check(same, "ladder cells: a cell is SIM.raidCell's own result (the reference rung = the tier's reference team alone and in eight; L10 in three = SIM.ladderTeam(\"Starter\", 10))")
		-- power: the table names each rung's levels and BattleCatalog.TeamPower
		local powerOk = true
		for _, rung in ipairs(rungs) do
			local pets = SIM.ladderTeam("Starter", rung.Top)
			local row = fmt("L%d/%d/%d", pets[1].Level, pets[2].Level, pets[3].Level)
			powerOk = powerOk and rung.Power == BC.TeamPower(pets) and r.table:find(row, 1, true) ~= nil and r.table:find(" " .. tostring(rung.Power) .. " ", 1, true) ~= nil
		end
		T.check(powerOk, "ladder cells: every rung's power is BattleCatalog.TeamPower of its team, and the table names the three levels and the power")
		T.check(r.table:find("alone", 1, true) ~= nil and r.table:find("in three", 1, true) ~= nil and r.table:find("in eight", 1, true) ~= nil and r.table:find("worst", 1, true) ~= nil, "ladder cells: the table has the three group sizes and the worst boss")
		-- the knobs out= / fixture=: the cells log and the table go where out= says; a trial run writes no fixture
		T.check(type(fs.files[CELLS]) == "string" and fs.files[TABLE] == r.table and r.official == false and fs.files[FIXTURE] == nil and r.table:find("TRIAL", 1, true) ~= nil, "ladder cells: out=mem holds the cells log and the table; this trial run (TRIAL in the table) wrote no fixture")
		local cellLines = countLines(fs.files[CELLS], "cell ")
		T.check(cellLines == r.cellsRun and r.cellsRun > 0 and r.cellsReused == 0, "ladder cells: every finished cell is one line of the cells log", fmt("%d lines, %d cells run, %d reused", cellLines, r.cellsRun, r.cellsReused))
		-- a killed run resumes: the same run again fights nothing and prints the same table
		local again = SIM.raidLadder(opts)
		T.check(type(again) == "table" and again.fights == 0 and again.cellsRun == 0 and again.cellsReused == r.cellsRun and again.table == r.table and countLines(fs.files[CELLS], "cell ") == cellLines, "ladder cells: the same run again reads the log, fights nothing and gives the same table", type(again) == "table" and fmt("%d fights, %d reused", again.fights, again.cellsReused) or tostring(again))
		-- ... and a log cut after three cells runs the rest only
		local kept, n = {}, 0
		for line in fs.files[CELLS]:gmatch("[^\n]+") do
			if line:sub(1, 5) ~= "cell " or n < 3 then
				kept[#kept + 1] = line
				if line:sub(1, 5) == "cell " then
					n = n + 1
				end
			end
		end
		local fsCut = memFs()
		fsCut.files[CELLS] = table.concat(kept, "\n") .. "\n"
		local cutOpts = {}
		for k, v in pairs(opts) do
			cutOpts[k] = v
		end
		cutOpts.fs = fsCut
		local resumed = SIM.raidLadder(cutOpts)
		T.check(type(resumed) == "table" and resumed.cellsReused == 3 and resumed.cellsRun == r.cellsRun - 3 and resumed.table == r.table, "ladder cells: a log cut after three cells (a killed run) runs the other cells only and ends in the same table", type(resumed) == "table" and fmt("%d reused, %d run of %d", resumed.cellsReused, resumed.cellsRun, r.cellsRun) or tostring(resumed))
		-- a cell of another team power (the balance moved) is not reused
		local fsStale = memFs()
		fsStale.files[CELLS] = (fs.files[CELLS]:gsub("(\ncell v1 Starter %d+ [%d/]+ )(%d+)", function(head, power)
			return head .. tostring(tonumber(power) + 1)
		end))
		local staleOpts = {}
		for k, v in pairs(opts) do
			staleOpts[k] = v
		end
		staleOpts.fs = fsStale
		local stale = SIM.raidLadder(staleOpts)
		T.check(type(stale) == "table" and stale.cellsReused <= 1 and stale.cellsRun >= r.cellsRun - 1, "ladder cells: a logged cell whose team power is not today's is not reused (the catalog moved: it is fought again)", type(stale) == "table" and fmt("%d reused, %d run", stale.cellsReused, stale.cellsRun) or tostring(stale))
		-- a recorded fight is one seed of the cell
		local wins = 0
		for seed = 1, 2 do
			local won = SIM.ladderFight(STORM, "Starter", 1, seed, SIM.ladderTeam("Starter", 18))
			wins = wins + (won and 1 or 0)
		end
		local won8, seconds8 = SIM.ladderFight(STORM, "Starter", 8, 1, SIM.ladderTeam("Starter", 18))
		T.check(wins == ref1.wins[1] and (won8 and 1 or 0) == ref8.wins[1] and math.abs(seconds8 - ref8.avgDur) < 0.051, "ladder cells: SIM.ladderFight is one seed of SIM.raidCell (the same winner, the same seconds)", fmt("%d of 2 against %d; eight: %.1f s against %.1f s", wins, ref1.wins[1], seconds8, ref8.avgDur))
		-- the knob cost: one timed cell a group size, the expected length, nothing written
		local fsCost = memFs()
		local before = #printed
		local cost = SIM.raidLadder({ cost = true, tiers = { "Starter" }, fs = fsCost, out = "mem", fixture = FIXTURE })
		local said = false
		for i = before + 1, #printed do
			said = said or (printed[i]:lower():find("expected", 1, true) ~= nil)
		end
		local c = type(cost) == "table" and cost.cost or nil
		T.check(type(c) == "table" and c.sweepFights == 7 * 4 * (24 + 24 + 12) and type(c.expectedSeconds) == "number" and c.expectedSeconds >= 0 and cost.fights == 3 and said, "ladder cells: `cost` times one fight alone, one in three and one in eight a tier and prints the run's expected length (Starter: 7 rungs x 4 bosses x 60 fights in the sweep)", type(c) == "table" and fmt("%s sweep fights, %s fights timed", tostring(c.sweepFights), tostring(cost.fights)) or tostring(cost))
		T.check(next(fsCost.files) == nil and fsCost.appends == 0 and fsCost.writes == 0, "ladder cells: `cost` writes nothing (no cells log, no table, no fixture)")
	end)

	return S
end

----------------------------------------------------------------------------------------------------------------------
-- client world (I9: the tutorial's chapter counter; C52: the tier chips' legend)
----------------------------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local lp = game:GetService("Players").LocalPlayer
	local DOT = "\194\183"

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
		return (KC and KC.M and KC.M[path:match("[^/]+$")]) or req(ROOTS.client .. "/" .. path)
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
	local function inside(a, b)
		return a.X >= b.X - 0.5 and a.R <= b.R + 0.5 and a.Y >= b.Y - 0.5 and a.B <= b.B + 0.5
	end
	local function sameColor(a, b)
		return typeof(a) == "Color3" and typeof(b) == "Color3" and math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004 and math.abs(a.B - b.B) < 0.004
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
	-- a one-line label reads whole at its real width (the renderer's advance table: smoke_common RealWidth) in its box, its
	-- padding (a lead icon's inset) counted. -> ok, how
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local text = tostring(label.Text)
		local w = SmokeCommon.RealWidth(text, label.TextSize * k, label.Font, true) or label.TextBounds.X
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", text, w, inner)
	end
	-- the screen size and input of a case, put back afterwards
	local function at(w, h, touch, fn)
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		-- a touch screen is the phone world: the game's RUN and DASH keys on it (MovementController's MobileControls, as
		-- smoke_kitb_ui's U99.atPhone brings them up), so a card that steps round them lays out as on a phone
		local MC = touch and client("Controllers/MovementController") or nil
		local keys = MC and type(MC._TouchButtons) == "function" and MC._TouchButtons(true) or nil
		KC.advance(1.2) -- the HUD's layout poll and the guide's relayout
		local tag = fmt("%dx%d", w, h)
		if touch then
			local mobile = pg():FindFirstChild("MobileControls")
			T.check(keys ~= nil and mobile ~= nil and mobile.Enabled and find(mobile, "RunButton") ~= nil and find(mobile, "DashButton") ~= nil,
				tag .. ": (setup) the game's RUN and DASH keys are on the screen (the phone world)")
		end
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		if keys ~= nil then
			MC._TouchButtons(false)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	------------------------------------------------------------------------------------------------------------------
	-- I9: the chapter-relative tutorial counter
	------------------------------------------------------------------------------------------------------------------
	-- dump_gui's TutorialState payload for global step `index` (its placeholders filled; the chapter from the step)
	local function tutorialPayload(index)
		local Steps = shared("TutorialSteps")
		local Config = shared("Config")
		local list = Steps.Steps
		index = math.max(1, math.min(#list, index))
		local step = list[index]
		local cfg = Config.Tutorial or {}
		local text = tostring(step.Text or "")
		text = (text:gsub("{GiftTokens}", tostring(cfg.GiftTokens or 0)))
		text = (text:gsub("{FinishTokens}", tostring((cfg.FinishReward or {}).Tokens or 0)))
		return { Step = index, Total = #list, Id = step.Id, Title = step.Title, Text = text, Target = step.Target, Chapter = step.Chapter or 1,
			CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, AlsoNext = step.AlsoNext == true, Gift = step.Gift == true,
			Done = false, Completed = false, Skipped = false, Reward = 0 }
	end
	local function tutorialOff()
		local n = #shared("TutorialSteps").Steps
		KC.toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		KC.advance(1)
	end
	-- the tutorial on global step `index` as smoke_kitb_ui's U99.tutorial shows it (a card an earlier case opened is folded
	-- first, then the tutorial is off and the step arrives); open: the card tapped open where the screen folded it
	local function tutorial(index, open)
		local g0 = pg():FindFirstChild("NimbusTutorial")
		local fold, main0 = find(g0, "Fold"), find(g0, "Main")
		if fold and main0 and shown(main0) then
			Mock.Click(fold)
			KC.advance(0.5)
		end
		tutorialOff()
		KC.toClient("TutorialState", tutorialPayload(index))
		KC.advance(3)
		local gui = pg():FindFirstChild("NimbusTutorial")
		local root = gui and gui:FindFirstChild("TutorialPanel")
		local main, toggle = find(root, "Main"), find(root, "Toggle")
		if open and main and not main.Visible and toggle then
			Mock.Click(toggle)
			KC.advance(1)
		end
		return root
	end
	-- the guide measures its one-line texts at the renderer's real widths (dump_gui's tutorialMetrics: the mock's TextService is
	-- a flat 0.5 em a letter), as Roblox measures them; returns the function that puts the old hook back
	local function tutorialMetrics(TC)
		local Theme = shared("Theme")
		local old = TC.Metrics.MEASURE
		TC.Metrics.MEASURE = function(text, size, role)
			text = tostring(text or "")
			if Theme.CapsRoles and Theme.CapsRoles[role] then
				text = Theme.Caps(text)
			end
			local w = SmokeCommon.RealWidth(text, size, Theme.Fonts[role] or Theme.Fonts.Body, true)
			if w then
				return Vector2.new(math.ceil(w), size)
			end
			return Theme.Measure(text, role, size, 10000)
		end
		return function()
			TC.Metrics.MEASURE = old
		end
	end

	-- hc_i9_chapter_counter: the counter reads "Chapter c · s/n" (the step inside its chapter over the chapter's steps: 9, 5, 4
	-- and 3), the block row is this chapter's steps (one block a step: done grass, the current gold, the rest the sunk well),
	-- the folded strip reads "s/n" over this chapter's cells; on a narrow card the counter takes its short form "s/n" and is
	-- never dropped. Red on held-calls dab6f662 ("Step 5/21", 7 chapter blocks of 3, "5/21" on the strip, no tag on a narrow
	-- card)
	S.hc_i9_chapter_counter = guarded("hc_i9_chapter_counter", function()
		local Steps = shared("TutorialSteps")
		local TC = client("Controllers/TutorialController")
		local SIGN = (shared("Theme") or {}).Sign
		if not T.check(Steps ~= nil and TC ~= nil and type(TC.Metrics) == "table" and SIGN ~= nil and KC ~= nil, "hc i9: (setup) TutorialSteps, TutorialController and its Metrics hook, Theme.Sign, the client helpers load") then
			return
		end
		-- the chapters as the data holds them: 9, 5, 4 and 3 steps (the expectations below are this data's)
		local counts, first = {}, {}
		for i, st in ipairs(Steps.Steps) do
			local c = st.Chapter or 1
			counts[c] = (counts[c] or 0) + 1
			first[c] = first[c] or i
		end
		T.check(#Steps.Steps == 21 and counts[1] == 9 and counts[2] == 5 and counts[3] == 4 and counts[4] == 3,
			"hc i9: (setup) the tutorial is 21 steps in four chapters of 9, 5, 4 and 3", fmt("%d steps: %s %s %s %s", #Steps.Steps, tostring(counts[1]), tostring(counts[2]), tostring(counts[3]), tostring(counts[4])))
		local CASES = { { 1, 1, 1, 9 }, { 5, 1, 5, 9 }, { 9, 1, 9, 9 }, { 10, 2, 1, 5 }, { 14, 2, 5, 5 }, { 15, 3, 1, 4 }, { 18, 3, 4, 4 }, { 19, 4, 1, 3 }, { 21, 4, 3, 3 } }
		-- the narrow cards: every step (a long title wraps there and moves the block row up beside the tag and the fold)
		local EVERY = {}
		for i, st in ipairs(Steps.Steps) do
			local c = st.Chapter or 1
			EVERY[#EVERY + 1] = { i, c, i - first[c] + 1, counts[c] }
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = tutorialMetrics(TC)
		local ok, err = pcall(function()
			-- the PC card (1280x720): the counter, the block row and the folded strip at every case
			at(1280, 720, false, function(size)
				for _, case in ipairs(CASES) do
					local g, c, s, n = case[1], case[2], case[3], case[4]
					local tag = fmt("hc i9 %s step %d", size, g)
					local want = "Chapter " .. c .. " " .. DOT .. " " .. s .. "/" .. n
					local root = tutorial(g, true)
					local main = find(root, "Main")
					if T.check(main ~= nil and shown(main), tag .. ": (setup) the card shows") then
						local pill = find(main, "Counter")
						local label = pill and pill:FindFirstChild("Text")
						T.check(label ~= nil and shown(pill) and label.Text == want, tag .. ": the counter reads '" .. want .. "'", label and ("'" .. tostring(label.Text) .. "'" .. (shown(pill) and "" or " (hidden)")) or "no counter")
						if label and shown(pill) then
							local okW, how = whole(label)
							T.check(okW, tag .. ": the counter reads whole in its tag", how)
						end
						local row = find(find(main, "Progress"), "BlockRow")
						local blocks, wrong = 0, {}
						for i = 1, 30 do
							local b = row and row:FindFirstChild("Block" .. i)
							if b then
								blocks = blocks + 1
								local stateWant = i < s and "Done" or (i == s and "Current" or "Open")
								local face = b:FindFirstChild("Face")
								local colour = ({ Done = SIGN.Grass, Current = SIGN.Gold, Open = SIGN.Well })[stateWant]
								if not (b:GetAttribute("State") == stateWant and face and sameColor(face.BackgroundColor3, colour)) then
									wrong[#wrong + 1] = "Block" .. i .. " " .. tostring(b:GetAttribute("State"))
								end
							end
						end
						T.check(row ~= nil and blocks == n and (row:GetAttribute("PerBlock") or 1) == 1 and row:GetAttribute("Current") == s and #wrong == 0,
							tag .. ": the block row is this chapter's " .. n .. " steps, one block a step, block " .. s .. " gold, the ones before it grass",
							fmt("%d blocks, %s a block, current %s; %s", blocks, tostring(row and row:GetAttribute("PerBlock")), tostring(row and row:GetAttribute("Current")), table.concat(wrong, ", ")))
						-- folded: the quest strip's count and its cells
						local foldB = find(main, "Fold")
						if foldB then
							Mock.Click(foldB)
							KC.advance(1)
						end
						local strip = find(root, "QuestStrip")
						if T.check(strip ~= nil and shown(strip), tag .. ": (setup) folded, the quest strip shows") then
							local count = strip:FindFirstChild("QuestCount")
							T.check(count ~= nil and shown(count) and count.Text == s .. "/" .. n, tag .. ": the folded strip reads '" .. s .. "/" .. n .. "'", count and ("'" .. tostring(count.Text) .. "'") or "none")
							local cells, current, chapters = 0, nil, 0
							for _, d in ipairs(strip:GetDescendants()) do
								if d:GetAttribute("Step") then
									cells = cells + 1
									if d:GetAttribute("State") == "Current" then
										current = d:GetAttribute("Step")
									end
								elseif d.Name:match("^Chapter%d+$") then
									chapters = chapters + 1
								end
							end
							T.check(cells == n and current == s and chapters == ceil(n / 3), tag .. ": the strip shows this chapter's " .. n .. " cells in groups of three, cell " .. s .. " gold",
								fmt("%d cells, %d groups, current %s", cells, chapters, tostring(current)))
						end
					end
				end
			end)
			-- the phones: the card the player opens keeps its counter, whole, in the long form or the short "s/n"
			for _, size in ipairs({ { 844, 390 }, { 640, 360 }, { 390, 844 }, { 360, 640 } }) do
				at(size[1], size[2], true, function(sz)
					for _, case in ipairs(EVERY) do
						local g, c, s, n = case[1], case[2], case[3], case[4]
						local tag = fmt("hc i9 %s step %d", sz, g)
						local long, short = "Chapter " .. c .. " " .. DOT .. " " .. s .. "/" .. n, s .. "/" .. n
						local root = tutorial(g, true)
						local main = find(root, "Main")
						if T.check(main ~= nil and shown(main), tag .. ": (setup) the card opens") then
							local pill = find(main, "Counter")
							local label = pill and pill:FindFirstChild("Text")
							local text = label and tostring(label.Text) or ""
							T.check(label ~= nil and shown(pill) and (text == long or text == short), tag .. ": the counter shows, '" .. long .. "' or '" .. short .. "' (never dropped)",
								label and ("'" .. text .. "'" .. (shown(pill) and "" or " (hidden)")) or "no counter")
							if label and shown(pill) then
								local okW, how = whole(label)
								T.check(okW, tag .. ": the counter reads whole in its tag", how)
								local pr, fr, cr = rect(pill), rect(find(main, "Fold")), rect(main)
								local plank = find(main, "NameTab")
								local clash = {}
								if overlap(pr, fr) then
									clash[#clash + 1] = "the fold " .. show(fr)
								end
								if plank and overlap(pr, rect(plank)) then
									clash[#clash + 1] = "the name plank " .. show(rect(plank))
								end
								local row = find(find(main, "Progress"), "BlockRow")
								if row and shown(row) and overlap(pr, rect(row)) then
									clash[#clash + 1] = "the block row " .. show(rect(row))
								end
								local title = find(main, "StepTitle")
								if title and shown(title) and overlap(pr, rect(title)) then
									clash[#clash + 1] = "the title " .. show(rect(title))
								end
								T.check(inside(pr, cr) and #clash == 0, tag .. ": the counter tag lies inside the card, clear of the fold, the name plank, the title and the block row",
									show(pr) .. " in " .. show(cr) .. "; " .. table.concat(clash, "; "))
							end
							-- a narrow card's header holds the portrait, the counter tag and the fold: what room is left may be too
							-- small for blocks; then the row gives way (the tag says the count), never slivers a few px wide (the
							-- first after picture showed three 3 px slivers beside "2/9" at 360x640)
							local row = find(find(main, "Progress"), "BlockRow")
							if row and shown(row) then
								local thin, count = {}, tonumber(row:GetAttribute("Count")) or 0
								for i = 1, count do
									local b = row:FindFirstChild("Block" .. i)
									local w = b and b.AbsoluteSize.X or 0
									if w < 10 then
										thin[#thin + 1] = fmt("Block%d %.1f px", i, w)
									end
								end
								T.check(count > 0 and #thin == 0, tag .. ": a shown block row has no sliver blocks: each 10 px or more wide (else the row gives way)",
									count .. " blocks; " .. table.concat(thin, ", "))
							end
						end
					end
				end)
			end
		end)
		T.check(ok, "hc i9: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_i9_chapter_counter")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C52: one legend line for the tier chips
	------------------------------------------------------------------------------------------------------------------
	-- a ProfileSync snapshot whose whole active team is `pets` ({ key = level }: smoke_raid_client's snapshot)
	local function snapshot(pets)
		local owned, levels, discovered, team = {}, {}, {}, {}
		for key, level in pairs(pets) do
			owned[key] = 1
			levels[key] = { Level = level, Xp = 0 }
			discovered[key] = true
			team[#team + 1] = key
		end
		table.sort(team)
		return {
			Tokens = 900, Pets = owned, Equipped = team, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered, IndexClaimed = {}, Tutorial = { Step = 1000, Done = true, Gifted = true },
			Cash = 0, Gems = 0, Home = { Level = 5, Prestige = 0, Stations = {}, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = {}, Hybrids = {}, PetLevels = levels,
			Teams = { Presets = { team, {}, {} }, Active = 1, Slots = 3, Busy = {} },
			Battle = { Trophies = 120, TrialBest = 0, TrialCleared = {}, Raids = 0, RaidBestDamage = 0, PvPWins = 0, PvPLosses = 0, EventPets = {} },
			PetGrowth = {}, Ring = { Best = 0, Runs = 0 },
		}
	end
	-- the words, their icons and (a row too narrow for the long words: a portrait phone's tile) the short words
	local LEGEND = { { "Boss level", "crown", "Level" }, { "Boss hits", "sword", "Hits" }, { "Rewards", "coin", "Rewards" } }
	-- the legend row under `parent` (one frame named Legend, shown): -> legend, its three labels in order, problems.
	-- `short`: the short words may show (all three of one form)
	local function readLegend(parent, MUTED, short)
		local legends = {}
		for _, d in ipairs(parent and parent:GetDescendants() or {}) do
			if d.Name == "Legend" and d:IsA("GuiObject") and shown(d) then
				legends[#legends + 1] = d
			end
		end
		if #legends ~= 1 then
			return nil, {}, { fmt("%d legend rows", #legends) }
		end
		local legend = legends[1]
		local labels, bad = {}, {}
		for _, c in ipairs(legend:GetChildren()) do
			if c:IsA("TextLabel") and shown(c) then
				labels[#labels + 1] = c
			end
		end
		table.sort(labels, function(a, b)
			return a.AbsolutePosition.X < b.AbsolutePosition.X
		end)
		if #labels ~= #LEGEND then
			bad[#bad + 1] = fmt("%d words", #labels)
		end
		local form = (short and labels[1] and labels[1].Text == LEGEND[1][3]) and 3 or 1
		for i, want in ipairs(LEGEND) do
			local l = labels[i]
			local icon = l and l:FindFirstChild("LeadIcon")
			if not (l and l.Text == want[form] and icon and icon:GetAttribute("PixelIcon") == want[2]) then
				bad[#bad + 1] = fmt("word %d '%s' icon %s (want %s %s)", i, l and tostring(l.Text) or "-", tostring(icon and icon:GetAttribute("PixelIcon")), want[2], want[form])
			elseif MUTED and not sameColor(l.TextColor3, MUTED) then
				bad[#bad + 1] = want[1] .. " not in the muted ink"
			end
		end
		return legend, labels, bad
	end
	-- the legend reads on one line, whole, each word at least 14 screen px, inside `box` (a row too narrow for the long
	-- words takes the short ones: one line still)
	local function legendFits(tag, labels, box)
		local cut, line, size = {}, true, {}
		for i, l in ipairs(labels) do
			local okW, how = whole(l)
			if not okW then
				cut[#cut + 1] = how
			end
			local r = rect(l)
			if not inside(r, box) then
				cut[#cut + 1] = fmt("'%s' %s outside %s", l.Text, show(r), show(box))
			end
			local px = l.TextSize * scaleOf(l)
			if px < 14 - 0.05 then
				size[#size + 1] = fmt("'%s' %.1f px", l.Text, px)
			end
			local prev = labels[i - 1]
			if prev then
				local a = rect(prev)
				line = line and math.abs((a.Y + a.B) / 2 - (r.Y + r.B) / 2) < 1 and a.R <= r.X + 0.5
			end
		end
		T.check(#labels == 3 and line, tag .. ": the three words stand on one line, apart")
		T.check(#cut == 0, tag .. ": every word reads whole inside its box", table.concat(cut, "; "))
		T.check(#size == 0, tag .. ": every word is 14 screen px or more", table.concat(size, "; "))
	end

	-- hc_c52_tier_legend: the dare panel and the Raid page's "Your tier" tile each show ONE muted legend row - crown "Boss
	-- level", sword "Boss hits", coin "Rewards", each word led by its icon - above the chips (the dare panel: under the intro;
	-- the tile: under its caption), whole on one line inside its box at 1280x720 and 844x390 (the 66% dock), 640x360 and
	-- 390x844 (there the short words may show: the first after picture cut "Rewar" at the portrait tile's edge); the dare
	-- panel's rows (a Starter team: Mid, High, Max; on the phones a Mid team too: High, Max) and their Dare buttons stay
	-- inside the panel, and its intro line stays where the panel has the room (PC; a Mid team's two rows on the phones). Red
	-- on held-calls dab6f662 (no legend); the rows inside the panel and the intro line are must-not-change parts (green there
	-- too, but for 640x360's rows, which the base already ran past the panel's body: not asked there)
	S.hc_c52_tier_legend = guarded("hc_c52_tier_legend", function()
		local AC = client("Controllers/ArenaController")
		local RG = client("Controllers/RaidGateController")
		local St = client("State")
		local Theme = shared("Theme")
		if not T.check(AC ~= nil and RG ~= nil and type(RG.OpenDare) == "function" and type(AC.OpenArena) == "function" and Theme ~= nil and KC ~= nil,
			"hc c52: (setup) ArenaController, RaidGateController, Theme and the client helpers load") then
			return
		end
		local MUTED = Theme.Sign.TextMuted
		local saved = St and type(St.Get) == "function" and St.Get() or nil
		pcall(RG.Init)
		pcall(AC.Init)
		local ok, err = pcall(function()
			-- { w, h, touch, the rows-inside pin, the short words allowed }: PC and the 66% dock of a short landscape phone (the
			-- long words: the pitched form), the shortest landscape phone (640x360: a Starter team's three rows already ran
			-- past the panel's body at dab6f662, so the rows pin is not asked there; the legend still is) and a portrait phone
			-- (its narrow "Your tier" tile: the short words may show, still on one line, whole)
			for _, size in ipairs({ { 1280, 720, false, true, false }, { 844, 390, true, true, false }, { 640, 360, true, false, true }, { 390, 844, true, true, true } }) do
				at(size[1], size[2], size[3], function(sz)
					local tag = "hc c52 " .. sz
					lp:SetAttribute("InBattle", nil)
					KC.toClient("ArenaState", { Raid = { BossId = "frost_wyrm", Name = "Frost Wyrm", Active = false, FloorHiddenIn = 0, Fights = {}, Closed = {}, NextBossIn = 300 },
						Double = { Active = false }, Leaderboard = {} })
					KC.advance(0.3)
					-- the dare panel: a Starter team dares Mid, High and Max (the longest list); on the short landscape phone also
					-- a Mid team (High and Max), where the intro line has the room it needs and must stay
					local teams = { { "Starter", { ember_phoenix = 5, biscuit_bear = 3, sunbeam_bear = 1 }, { "Mid", "High", "Max" } } }
					if size[3] then
						teams[2] = { "Mid", { ember_phoenix = 30, biscuit_bear = 20, sunbeam_bear = 10 }, { "High", "Max" } }
					end
					for _, team in ipairs(teams) do
						local dtag = tag .. " dare (" .. team[1] .. " team)"
						KC.toClient("ProfileSync", snapshot(team[2]))
						KC.advance(0.3)
						RG.OpenDare()
						KC.advance(1)
						local win = find(pg(), "Dare")
						if T.check(win ~= nil and shown(win) and RG.IsOpen(), dtag .. ": (setup) the dare panel opens") then
							local rows = find(win, "Rows")
							local legend, labels, bad = readLegend(win, MUTED, size[5])
							T.check(legend ~= nil and #bad == 0, dtag .. ": one legend row: crown 'Boss level', sword 'Boss hits', coin 'Rewards' in the muted ink"
								.. (size[5] and " (or 'Level', 'Hits', 'Rewards' where the row is too narrow)" or ""), table.concat(bad, "; "))
							local intro = find(rows, "Intro")
							intro = (intro and shown(intro)) and intro or nil
							local firstRow = nil
							for _, d in ipairs(rows and rows:GetChildren() or {}) do
								if d.Name:match("^Row_") and shown(d) and (not firstRow or d.AbsolutePosition.Y < firstRow.AbsolutePosition.Y) then
									firstRow = d
								end
							end
							if legend then
								local lr = rect(legend)
								T.check(firstRow ~= nil and lr.B <= rect(firstRow).Y + 0.5 and (intro == nil or rect(intro).B <= lr.Y + 0.5),
									dtag .. ": the legend lies above the tier rows (and under the intro where it shows)",
									fmt("intro %s, legend %s, first row %s", intro and show(rect(intro)) or "-", show(lr), firstRow and show(rect(firstRow)) or "-"))
								legendFits(dtag, labels, rect(rows))
							end
							-- the intro line stays wherever the panel has the room for it: on PC, and beside a Mid team's two rows on
							-- the short phone (only a Starter team's three rows there take its place: the plan's "rows inside")
							if not size[3] or team[1] == "Mid" then
								T.check(intro ~= nil and intro.Text == "Winning a dare pays that tier's rewards.", dtag .. ": the intro line shows", intro and intro.Text or "none")
							end
							-- (must not change: green on the base too) the rows and their Dare buttons stay inside the panel's body
							local content = find(win, "Content")
							local box = content and rect(content)
							local out, n = {}, 0
							for _, id in ipairs(team[3]) do
								local row, dare = find(win, "Row_" .. id), find(win, "Dare_" .. id)
								if row and dare then
									n = n + 1
									if not (box and inside(rect(row), box) and inside(rect(dare), box)) then
										out[#out + 1] = fmt("%s row %s, Dare %s", id, show(rect(row)), show(rect(dare)))
									end
								end
							end
							if size[4] then
								T.check(n == #team[3] and #out == 0, dtag .. ": (must not change) the " .. #team[3] .. " tier rows and their Dare buttons stay inside the panel's body",
									fmt("%d rows in %s; %s", n, show(box), table.concat(out, "; ")))
							end
						end
						pcall(RG.Close)
						KC.advance(0.6)
					end
					-- the Raid page's "Your tier" tile
					AC.OpenArena("Raid")
					KC.advance(1.5)
					local arena = find(pg(), "Window_Arena")
					local tile = find(find(arena, "Page_Raid"), "TierLine")
					if T.check(tile ~= nil and shown(tile), tag .. " raid: (setup) the Raid page shows the 'Your tier' tile") then
						local legend, labels, bad = readLegend(tile, MUTED, size[5])
						T.check(legend ~= nil and #bad == 0, tag .. " raid: one legend row in the 'Your tier' tile: crown 'Boss level', sword 'Boss hits', coin 'Rewards' in the muted ink"
							.. (size[5] and " (or 'Level', 'Hits', 'Rewards' where the row is too narrow)" or ""), table.concat(bad, "; "))
						local head, facts = tile:FindFirstChild("Head"), tile:FindFirstChild("Facts")
						if legend then
							local lr = rect(legend)
							T.check(head ~= nil and facts ~= nil and rect(head).B <= lr.Y + 0.5 and lr.B <= rect(facts).Y + 0.5,
								tag .. " raid: the legend lies under the caption and above the chips",
								fmt("head %s, legend %s, chips %s", head and show(rect(head)) or "-", show(lr), facts and show(rect(facts)) or "-"))
							legendFits(tag .. " raid", labels, rect(tile))
						end
					end
					pcall(AC.Close)
					KC.advance(0.6)
				end)
			end
		end)
		T.check(ok, "hc c52: the cases ran", tostring(err))
		pcall(RG.Close)
		pcall(AC.Close)
		if saved then
			KC.toClient("ProfileSync", saved)
			KC.advance(0.3)
		end
		KC.flushErrors("hc_c52_tier_legend")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
