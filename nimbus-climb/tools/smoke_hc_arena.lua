-- smoke_hc_arena.lua: the held-calls lane `hc-arena` (C52, C16, I9; wave 1b, .superpowers/held-calls/PLAN.md section 4).
-- Both worlds (ARGS.context picks the half; the phone world loads the client half); registered on its own hc(...) line in
-- tools/smoke.py. The lane edits only this file, that line and its tools/README.md row.
--
-- Step 1 of C16, the ladder table (tools only: the opt-in mode SIM_BATTLE="ladder" of tools/sim_battle.lua, PLAN.md C16
-- step 1; route BALANCE: one check per knob). All five are pure (server world, no boot) and load the sim as a library:
--   hc_c16_ladder_optin   the knob `ladder` (and its word `cost`): the mode is opt-in and never a section. SIM.order is
--                         the 14 sections of the report and none of them is the ladder; SIM.parseArgs leaves the mode off
--                         for every option string the report takes today; SIM.main("only=roster") still prints the report
--                         (header, the Roster section, SUMMARY) and not one ladder line; SIM.main("ladder cost ...") runs
--                         the ladder alone (no report header, no section, no TARGET line). The byte-for-byte proof that
--                         the report's output did not move is tools/sim_battle_same.py (a diff against the base file).
--                         (fix round 1) From the command line (SIM.cli, the file's last statement) a REFUSED ladder run
--                         (no out=, an unknown tier or boss) ends in an error = a non-zero exit, so hc_run.py never stamps
--                         a run that fought nothing "ok"; `ladder cost` and the report end as before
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
--                         tier and every boss (confirm under 48, or fewer sweep seeds, is a trial run: no fixture).
--                         (fix round 1) "EVERY rung of the sweep meets the goal" is said only after each sweep rung at or
--                         above the pick that is under a full score with the sweep's seeds was run with 48 (it passes: it
--                         is named with its 48-seed counts; it fails: NOT MONOTONE, and the claim is not made); `none` is
--                         "at any rung of the ladder" and names the levels run with 48 seeds (never "no level of the
--                         tier" unless every level was run); the fixture says how many cells came from the cells log
--   hc_c16_ladder_cells   the knobs `seeds1=` / `seeds3=` / `seeds8=`, `bosses=`, `out=` / `fixture=` and `cost` (real
--                         fights, a few): a cell is SIM.raidCell's own result for that rung's team (alone, in three and in
--                         eight, with the seeds asked); every finished cell is appended to the cells log, so a run that is
--                         killed resumes (the second run fights nothing, a log cut to three cells runs the rest); the table
--                         names each rung's levels and TeamPower; a recorded fight (SIM.ladderFight) is one seed of
--                         SIM.raidCell; `cost` times one cell a group size, prints the run's expected length, writes nothing.
--                         (fix round 1) The cells log's key carries the boss's own numbers and BossRules: a cell logged
--                         under another HpTier / attack damage / MinionDamage is fought again, never reused
--   hc_c16_ladder_gameteams (fix round 1; the review's major) the ladder's rungs hold the SPECIES fixed, so its N is a
--                         number for the reference species. The table and the fixture carry a block of the game's own
--                         teams (SIM.Stages, each in the fight tier of its highest pet, and SIM.RaidBottom): power and the
--                         wins per boss with 48 seeds in each goal's group size. A goal's pick is flagged when a game team
--                         at or above N fails it (GameTeamsHold = false, the teams named; the table says N DOES NOT HOLD);
--                         a `none` is flagged when a game team meets it. SIM.ladderNHolds(fixture, tier, goal) is the one
--                         question C16's step 3 asks before it takes N (false for a flagged pick, a `none`, or a fixture
--                         without the block). A game-team cell is SIM.raidCell's own result, is logged and resumes; and
--                         the COMMITTED fixture (tools/fixtures/c16_recommended.lua) holds the block, 48 seeds a cell, its
--                         flags agreeing with its rows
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
--                         advance table, as dump_gui's renders do). (Fix round 1, Opus stand-in for Fable, owner decision
--                         16) On the phones the form is held, not "either": the long form wherever it fits beside the fold
--                         at the 20 px caption (Counter.long's own rule; every step at 844x390 and 640x360), the short one
--                         only where it does not (568x320, added: every step); the block row is this chapter's (its count,
--                         its current block) and the tag keeps clear of the portrait too; folded at 1280x720 the strip's
--                         cells are one width (each block as wide as its own cells), the row filling its room
--   hc_c52_tier_legend    C52 (pick A): the dare panel and the Raid page's "Your tier" tile each show one muted legend row
--                         (crown "Boss level", sword "Boss hits", coin "Rewards", each word led by its icon) above the chips
--                         (under the dare panel's intro; under the tile's caption), whole on one line inside its box, every
--                         word >= 14 screen px, at 1280x720 and 844x390 (the 66% dock: the long words), 640x360 and 390x844
--                         (touch: a row too narrow for the long words may show "Level", "Hits", "Rewards"); the dare
--                         panel's rows (a Starter team's three; on the phones a Mid team's two too) and their Dare buttons
--                         stay inside the panel's body (not asked at 640x360: the base already ran the third row past it),
--                         and its intro line stays where the panel has the room (PC, a Mid team on the phones):
--                         must-not-change parts, green on the base. (Fix round 1) A turn or a shorter window with the
--                         panel left open (1280x720 -> 1280x400, 390x844 -> 844x390) decides the intro again: the rows and
--                         their Dare buttons stay inside the body, one legend row.
--                         (Fable gate round 1) The check runs with the renderer's font metrics (the mock's AutomaticSize
--                         measure swapped for SmokeCommon.RealWidth, as dump_gui's installMetrics swaps it; PLAN.md
--                         section 0). The words' form is held, not "either": the legend shows the FIRST of "Boss level /
--                         Boss hits / Rewards" with 16 px gaps, the same with 8 px gaps, "Level / Hits / Rewards" whose row
--                         fits, as the row is laid out (a word's box: its Size offset, or with an automatic width the
--                         wider of that and its text at real width plus its icon's inset; the long boxes read where the
--                         long words show). Sizes 667x375, 736x414 and 568x320 join the four: the Raid tile reads the
--                         long words at 667x375 and 736x414, the dare panel at 568x320; the tile keeps the short words at
--                         568x320 and 390x844 (the long row does not fit there). The turn cases ask exactly one legend row
--                         with its three words and icons, under the intro where one shows and above the rows, and turn
--                         back (1280x400 -> 1280x720, 844x390 -> 390x844) with the intro line asked again
--                         (pitch4 dare A, owner decision 23; Opus stand-in for Fable, owner decision 19; red on held-calls
--                         59e0ab36) A Starter team's three rows and their Dare blocks inside the panel's body at 640x360,
--                         667x375, 780x360 and 800x360 (tight rows there), each Dare block 77x45 screen px; where the rows
--                         fit as built every shown part's box and words equal the base record tools/fixtures/hc_dare_base.txt
--                         (1280x720, 844x390, 390x844 Starter; a Mid team at 640x360, 667x375, 780x360, 800x360, 844x390;
--                         a Max team's empty panel at 640x360, 667x375, 844x390;
--                         record mode NC_HC_DARE_RECORD=1 writes only the scratch <record>.new and FAILS); at 568x320 (not a
--                         gate size, decision 25) the rows in the kit's wood-bar scrolling view inside the body, whole rows
--                         only at rest, the Max row fitting the view whole; a turn 640x360 -> 844x390 -> 640x360 with the
--                         panel open lands on the fresh open's boxes, the rows not built again on the next ticks
--   hc_guide_here_words   (fix round 1; the hc-signs handover, PLAN.md section 4 lane hc-arena and section 13) at the Storm
--                         Altar gate the travel guide's chip reads "You're here" over "tap Enter" on touch (the gate
--                         prompt's action, as the touch prompt card names it under its TAP cap; was the bare "tap"), at
--                         844x390, 640x360, 390x844, 360x640 and a 1024x768 tablet; "press E" on a keyboard and "press X"
--                         on a gamepad unchanged; both lines whole, the touch line no wider than "You're here"
-- Plain Lua 5.1 syntax only. Deterministic: seeded fights only, an in-memory file table (no disk writes but the dare record mode's scratch file); the client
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
	local function readTool(name)
		for _, candidate in ipairs({ "tools/" .. name, name, "../tools/" .. name }) do
			local fh = io.open(candidate, "r")
			if fh then
				local text = fh:read("*a")
				fh:close()
				return text
			end
		end
		return nil
	end

	local function simSource()
		return readTool("sim_battle.lua")
	end

	local function loadSim()
		local src = simSource()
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
		-- (fix round 1) ... and from the command line that refusal is an ERROR (a non-zero exit): hc_run.py must never stamp
		-- a ladder run that fought nothing "exit=0 status=ok". SIM.cli is what the file's last statement runs
		if T.check(type(SIM.cli) == "function", "ladder optin: the sim has its command-line entry SIM.cli (what the file runs when it is not loaded as a library)") then
			local okNoOut, errNoOut = pcall(SIM.cli, "ladder tiers=Starter")
			T.check(okNoOut == false and tostring(errNoOut):find("refused", 1, true) ~= nil, "ladder optin: from the command line `ladder` without out=DIR ends in an error (a non-zero exit), never exit 0", fmt("ok %s: %s", tostring(okNoOut), tostring(errNoOut)))
			local okTier, errTier = pcall(SIM.cli, "ladder out=mem tiers=Nowhere")
			local okBoss, errBoss = pcall(SIM.cli, "ladder out=mem bosses=nobody")
			T.check(okTier == false and tostring(errTier):find("refused", 1, true) ~= nil and okBoss == false and tostring(errBoss):find("refused", 1, true) ~= nil, "ladder optin: an unknown tier or boss ends in an error too", fmt("tier %s, boss %s", tostring(okTier), tostring(okBoss)))
			local okCost, costOk = pcall(SIM.cli, "ladder cost tiers=Starter")
			T.check(okCost == true and costOk == true, "ladder optin: `ladder cost` (a run that did what it was asked) ends without an error", fmt("%s %s", tostring(okCost), tostring(costOk)))
			local okReport, reportOk = pcall(SIM.cli, "only=roster")
			T.check(okReport == true and reportOk == true, "ladder optin: the report through SIM.cli ends as SIM.main does (no error, its own verdict)", fmt("%s %s", tostring(okReport), tostring(reportOk)))
			local src = simSource() or ""
			local tail = src:gsub("%s+$", ""):match("([^\n]*)$") or ""
			T.check(tail:find("return SIM.cli(", 1, true) == 1, "ladder optin: the file's last statement is `return SIM.cli(...)`", tail)
		end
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

		-- (fix round 1) Case 7: "EVERY rung of the sweep meets the goal" may not rest on 12 seeds a cell. Eight teams win
		-- everything, but at L10 against the Lava Golem 10 of the sweep's 12 (83%: "meets", and no proof of 70%). That rung
		-- is run with 48 seeds before the claim is made: 45 of 48, so the claim stands and names the 48-seed counts
		local LAVA = "lava_golem"
		local function noTeams()
			return {}
		end
		local run8, calls8 = fakeRun(function(tierId, top, players, seeds, boss)
			if players ~= 8 then
				return 0
			end
			if top == 10 and boss == LAVA then
				return seeds >= 48 and 45 or (seeds - 2)
			end
			return seeds
		end)
		local r8 = SIM.raidLadder({ tiers = { "Starter" }, run = run8, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true, gameTeams = noTeams })
		local p8 = type(r8) == "table" and r8.tiers.Starter.picks.A or nil
		local ran48 = false
		for _, c in ipairs(calls8.seen) do
			ran48 = ran48 or (c.top == 10 and c.players == 8 and c.seeds == 48 and c.boss == LAVA)
		end
		local checked = type(p8) == "table" and p8.SweepChecked or nil
		T.check(type(p8) == "table" and p8.Top == 1 and p8.SweepAllMeet == true and ran48 and type(checked) == "table" and #checked == 1 and checked[1].Top == 10 and checked[1].Seeds == 48 and checked[1].Wins[LAVA] == 45 and checked[1].Meets == true, "ladder pick: a sweep rung under a full score with the sweep's seeds (L10: 10 of 12 against the Lava Golem) is run with 48 seeds before `every rung of the sweep meets the goal` is said", type(p8) == "table" and fmt("top %s all %s ran48 %s checked %s", tostring(p8.Top), tostring(p8.SweepAllMeet), tostring(ran48), type(checked) == "table" and #checked or "?") or tostring(p8))
		T.check(type(r8) == "table" and type(r8.table) == "string" and r8.table:find("EVERY rung of the sweep meets the goal", 1, true) ~= nil and r8.table:find("L10/9/8: st 48/48  lg 45/48", 1, true) ~= nil, "ladder pick: the table then makes the claim and names that rung's 48-seed counts (L10/9/8: lg 45/48)")
		-- Case 8: the same rung fails with 48 seeds (30 of 48 = 62%): the claim is NOT made and the rung is named
		local run9 = fakeRun(function(tierId, top, players, seeds, boss)
			if players ~= 8 then
				return 0
			end
			if top == 10 and boss == LAVA then
				return seeds >= 48 and 30 or (seeds - 2)
			end
			return seeds
		end)
		local r9 = SIM.raidLadder({ tiers = { "Starter" }, run = run9, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true, gameTeams = noTeams })
		local p9 = type(r9) == "table" and r9.tiers.Starter.picks.A or nil
		T.check(type(p9) == "table" and p9.Top == 1 and p9.SweepAllMeet == false and type(p9.Holes) == "table" and #p9.Holes == 1 and p9.Holes[1].Top == 10 and p9.Holes[1].Seeds == 48 and p9.Holes[1].Wins[LAVA] == 30 and type(r9.table) == "string" and r9.table:find("NOT MONOTONE", 1, true) ~= nil and r9.table:find("EVERY rung of the sweep meets the goal", 1, true) == nil and r9.table:find("NO level inside the tier", 1, true) == nil, "ladder pick: a sweep rung that passes with 12 seeds (10 of 12) and fails with 48 (30 of 48) is a hole (NOT MONOTONE): no `every rung meets`, no `floor`", type(p9) == "table" and fmt("all %s holes %s", tostring(p9.SweepAllMeet), type(p9.Holes) == "table" and #p9.Holes or "?") or tostring(p9))

		-- (fix round 1) `none` is "at any rung of the ladder", and it names the levels run with 48 seeds: never "no level"
		T.check(r1.table:find("NONE at any rung of the ladder", 1, true) ~= nil and r1.table:find("NONE inside the tier", 1, true) == nil, "ladder pick: a goal no rung meets reads `NONE at any rung of the ladder`, not `NONE inside the tier` (the levels between the rungs were not fought)")
		T.check(type(sB) == "table" and type(sB.Confirmed) == "table" and joined(sB.Confirmed) == "19" and r1.table:find("levels run with 48 seeds in three: L19 (1 of the tier's 19 levels)", 1, true) ~= nil, "ladder pick: `none` names the levels that were run with 48 seeds in the goal's group size (Starter goal B: L19, 1 of the tier's 19 levels)", type(sB) == "table" and joined(sB.Confirmed or {}) or "?")
		T.check(type(p6) == "table" and type(p6.Confirmed) == "table" and #p6.Confirmed == 19 and r6b.table:find("levels run with 48 seeds in three: every level of the tier (19)", 1, true) ~= nil, "ladder pick: where every level was run with 48 seeds the table says so (19 of 19)")
		if fx then
			local cb = fx.Tiers.Starter.Closest and fx.Tiers.Starter.Closest.B or nil
			T.check(type(cb) == "table" and type(cb.Confirmed) == "table" and joined(cb.Confirmed) == "19", "ladder pick: the fixture's Closest names the levels run with 48 seeds (Confirmed = { 19 })")
			-- the fixture says how many of its cells were fought in this run and how many came from the cells log
			T.check(type(fx.Cells) == "table" and fx.Cells.Fought == r1.cellsRun and fx.Cells.FromLog == 0 and r1.cellsRun > 0 and fixtureText:find("cells read from the log: 0", 1, true) ~= nil, "ladder pick: the fixture's header and its Cells field say how many cells were fought and how many were read from the log (a fresh run: 0)", type(fx.Cells) == "table" and fmt("fought %s from log %s", tostring(fx.Cells.Fought), tostring(fx.Cells.FromLog)) or "no Cells")
			local rAgain = SIM.raidLadder({ run = run1, fs = fs1, out = "mem", fixture = "mem/fixture.lua", quiet = true, args = "ladder out=mem (faked fights)" })
			local againText = fs1.files["mem/fixture.lua"] or ""
			T.check(type(rAgain) == "table" and rAgain.cellsRun == 0 and rAgain.cellsReused == r1.cellsRun and againText:find(fmt("cells read from the log: %d", r1.cellsRun), 1, true) ~= nil and againText:find(fmt("FromLog = %d", r1.cellsRun), 1, true) ~= nil, "ladder pick: a fixture rewritten from the cells log says so (every cell read from the log, none fought)", type(rAgain) == "table" and fmt("%d run, %d reused", rAgain.cellsRun, rAgain.cellsReused) or tostring(rAgain))
		end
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
		-- (fix round 1) ... and the same for the game's own teams' lines (`cell t1 <tier> <team> <its pets> <TeamPower>`)
		local teamLines = 0
		fsStale.files[CELLS] = (fsStale.files[CELLS]:gsub("(\ncell t1 Starter %S+ %S+ )(%d+)", function(head, power)
			teamLines = teamLines + 1
			return head .. tostring(tonumber(power) + 1)
		end))
		T.check(teamLines == 6 * 2, "ladder cells: the small real run logged the game's own Starter teams too (six teams, in eight and in three, one boss: 12 `cell t1` lines)", fmt("%d lines", teamLines))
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

		-- (fix round 1) the cells log's key carries the boss's own numbers and BossRules. A change to a boss's HpTier /
		-- HpFactor / attack damage or to BossRules moves no tier number, no level and no TeamPower, so before the fix a
		-- re-run read every logged cell and rewrote the table from stale wins. Fights faked (the key is what is read);
		-- the sim reads the same BattleCatalog table this check changes and puts back
		local LAVA = "lava_golem"
		local runK = fakeRun(function(tierId, top, players, seeds)
			return players == 8 and seeds or 0
		end)
		local fsK = memFs()
		local optsK = { tiers = { "Starter" }, bosses = { STORM, LAVA }, step = 8, seeds1 = 1, seeds3 = 1, seeds8 = 1, confirm = 1, run = runK, fs = fsK, out = "mem", fixture = FIXTURE, quiet = true }
		local k1 = SIM.raidLadder(optsK)
		local allK = type(k1) == "table" and k1.cellsRun or 0
		local lavaK = 0
		for line in tostring(fsK.files[CELLS] or ""):gmatch("[^\n]+") do
			if line:sub(1, 5) == "cell " and line:find(" " .. LAVA .. " ", 1, true) then
				lavaK = lavaK + 1
			end
		end
		local k2 = SIM.raidLadder(optsK)
		T.check(allK > 0 and lavaK > 0 and lavaK < allK and type(k2) == "table" and k2.cellsRun == 0 and k2.cellsReused == allK, "ladder cells: (control) with nothing changed the second run reads every cell from the log", fmt("%d cells, %d against the Lava Golem; second run %s run", allK, lavaK, type(k2) == "table" and tostring(k2.cellsRun) or "?"))
		local lava = BC.Bosses[LAVA]
		local function with(tbl, key, value, fn)
			local keep = tbl[key]
			tbl[key] = value
			local ok, result = pcall(fn)
			tbl[key] = keep
			return ok and result or nil
		end
		local function again()
			return SIM.raidLadder(optsK)
		end
		-- one boss's share of the tier's HP: that boss's cells are fought again, the other boss's are read
		local k3 = with(lava.HpTier, "Starter", lava.HpTier.Starter + 0.01, again)
		T.check(type(k3) == "table" and k3.cellsRun == lavaK and k3.cellsReused == allK - lavaK, "ladder cells: a logged cell is NOT reused after its boss's HpTier moved (the Lava Golem's cells are fought again, the Storm Titan's are read)", type(k3) == "table" and fmt("%d run, %d reused; expected %d and %d", k3.cellsRun, k3.cellsReused, lavaK, allK - lavaK) or "the run failed")
		-- a boss attack's damage
		local k4 = with(lava.Attacks[1], "Damage", lava.Attacks[1].Damage + 0.01, again)
		T.check(type(k4) == "table" and k4.cellsRun == lavaK and k4.cellsReused == allK - lavaK, "ladder cells: ... nor after one of its attacks' Damage moved", type(k4) == "table" and fmt("%d run, %d reused", k4.cellsRun, k4.cellsReused) or "the run failed")
		-- BossRules: every boss's cells
		local k5 = with(BC.BossRules, "MinionDamage", BC.BossRules.MinionDamage + 0.01, again)
		T.check(type(k5) == "table" and k5.cellsRun == allK and k5.cellsReused == 0, "ladder cells: after BossRules.MinionDamage moved no logged cell is reused", type(k5) == "table" and fmt("%d run, %d reused of %d", k5.cellsRun, k5.cellsReused, allK) or "the run failed")
		local k6 = with(BC.BossRules.DamageGroup, "Min", BC.BossRules.DamageGroup.Min + 0.1, again)
		T.check(type(k6) == "table" and k6.cellsRun == allK and k6.cellsReused == 0, "ladder cells: ... nor after BossRules.DamageGroup.Min moved", type(k6) == "table" and fmt("%d run, %d reused of %d", k6.cellsRun, k6.cellsReused, allK) or "the run failed")
		-- the numbers put back: the first run's lines are still in the log and are read again
		local k7 = SIM.raidLadder(optsK)
		T.check(type(k7) == "table" and k7.cellsRun == 0 and k7.cellsReused == allK and k7.table == k1.table, "ladder cells: with the numbers put back the first run's cells are read again and give the same table", type(k7) == "table" and fmt("%d run, %d reused", k7.cellsRun, k7.cellsReused) or tostring(k7))
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (fix round 1; the review's major) the game's own teams beside the reference species
	S.hc_c16_ladder_gameteams = guarded("hc_c16_ladder_gameteams", function()
		local SIM = ladderSim("ladder gameteams")
		if not SIM then
			return
		end
		local BC = loadModule("BattleCatalog")
		if not T.check(BC ~= nil, "ladder gameteams: BattleCatalog loads") then
			return
		end
		if not T.check(type(SIM.ladderGameTeams) == "function" and type(SIM.ladderNHolds) == "function", "ladder gameteams: the sim has SIM.ladderGameTeams(tier) and SIM.ladderNHolds(fixture, tier, goal)") then
			return
		end
		local STORM, LAVA, FROST = "storm_titan", "lava_golem", "frost_wyrm"
		local function sigOf(pets)
			local parts = {}
			for i, p in ipairs(pets) do
				parts[i] = fmt("%s:%d:%s:%d", tostring(p.Key), p.Level, tostring(p.Tier or "Normal"), p.Evo or 0)
			end
			return table.concat(parts, ",")
		end
		local function ids(list)
			local out = {}
			for i, t in ipairs(list or {}) do
				out[i] = tostring(type(t) == "table" and t.Id or t)
			end
			return table.concat(out, " ")
		end

		-- 1. who the game's teams are: every SIM.Stages team in the fight tier of its highest pet, then SIM.RaidBottom
		local expect = { Starter = "S1 S2 S3 S4 S5 S6", Mid = "S7 S8 S9 Bottom", High = "S10 Bottom", Max = "Bottom" }
		local gameBySig, stageSeen = {}, 0
		local listOk = T.tally("ladder gameteams: every team is in the fight tier of its highest pet, its power is BattleCatalog.TeamPower")
		for _, tierId in ipairs(BC.RaidTierOrder) do
			local list = SIM.ladderGameTeams(tierId)
			T.eq(ids(list), expect[tierId], "ladder gameteams: " .. tierId .. "'s teams (SIM.Stages by the tier of the highest pet, then the tier's SIM.RaidBottom team)")
			for _, gt in ipairs(list) do
				local okTeam = type(gt.Pets) == "table" and BC.RaidTierOfTeam(gt.Pets).Id == tierId and gt.Power == BC.TeamPower(gt.Pets) and (gt.Kind == "stage" or gt.Kind == "bottom")
				listOk:case(okTeam, fmt("%s %s", tierId, tostring(gt.Id)))
				gameBySig[sigOf(gt.Pets)] = { Id = gt.Id, Tier = tierId }
				if gt.Kind == "stage" then
					stageSeen = stageSeen + 1
				end
			end
		end
		listOk:report()
		T.eq(stageSeen, #SIM.Stages, "ladder gameteams: every SIM.Stages team is in exactly one tier's list")
		local s1 = SIM.ladderGameTeams("Starter")[1]
		T.check(type(s1) == "table" and s1.Id == "S1" and s1.AlsoBottom == true, "ladder gameteams: Starter's bottom-edge team is the Day 1 team itself (S1 is marked, not listed twice)")
		-- no game team is a rung of the ladder (the fake below tells them apart by their pets)
		local clash = false
		for _, tierId in ipairs(BC.RaidTierOrder) do
			local tier = BC.RaidTierById(tierId)
			for top = tier.Level[1], tier.Level[2] do
				clash = clash or gameBySig[sigOf(SIM.ladderTeam(tierId, top))] ~= nil
			end
		end
		T.check(not clash, "ladder gameteams: (the check's own ground) no game team is a rung of the ladder")

		-- 2. the rule, fights faked. The reference species: eight teams win everything, three and one nothing (so goal A
		-- picks every tier's bottom rung and goal B is `none`). The game's teams in eight: S3 (power 50, UNDER Starter's N)
		-- wins half against the Frost Wyrm, S4 21 of 48 against the Frost Wyrm, S5 nothing against the Lava Golem, all the
		-- others everything. In three: High's bottom-edge team wins everything, nobody else anything.
		local seen = { n = 0, bySize = {}, seeds = {} }
		local function gameRule(tierId, id, players, seeds, boss)
			if players == 8 then
				if id == "S3" and boss == FROST then
					return floor(seeds / 2)
				elseif id == "S4" and boss == FROST then
					return floor(seeds * 21 / 48)
				elseif id == "S5" and boss == LAVA then
					return 0
				end
				return seeds
			elseif players == 3 then
				return (tierId == "High" and id == "Bottom") and seeds or 0
			end
			return 0
		end
		local function makeRun(rule)
			return function(boss, tierId, players, seeds, pets)
				local game = gameBySig[sigOf(pets)]
				local wins
				if game then
					seen.n = seen.n + 1
					seen.bySize[players] = (seen.bySize[players] or 0) + 1
					seen.seeds[seeds] = true
					wins = rule(tierId, game.Id, players, seeds, boss)
				else
					wins = players == 8 and seeds or 0
				end
				return { n = seeds, wins = { [1] = wins, [2] = seeds - wins }, winPct = floor(100 * wins / seeds + 0.5), avgDur = 150, avgWonDur = wins > 0 and 140 or 0, timeouts = 0 }
			end
		end
		local fs = memFs()
		local opts = { run = makeRun(gameRule), fs = fs, out = "mem", fixture = "mem/fixture.lua", quiet = true, args = "ladder out=mem (faked fights)" }
		local r = SIM.raidLadder(opts)
		if not T.check(type(r) == "table" and r.ok == true and r.official == true and type(r.tiers.Starter) == "table" and type(r.tiers.Starter.teams) == "table", "ladder gameteams: an official run returns each tier's game-team rows (tiers[id].teams)") then
			return
		end
		-- every game team was fought with the picked rungs' seeds (48), in eight and in three, on every boss
		local teamsAll = 6 + 4 + 2 + 1
		T.check(seen.n == teamsAll * 4 * 2 and seen.bySize[8] == teamsAll * 4 and seen.bySize[3] == teamsAll * 4 and seen.bySize[1] == nil and seen.seeds[48] == true and next(seen.seeds, 48) == nil and next(seen.seeds) == 48, "ladder gameteams: each of the 13 game teams is fought with 48 seeds on every boss in eight and in three (104 cells), never with fewer", fmt("%d cells, in eight %s, in three %s", seen.n, tostring(seen.bySize[8]), tostring(seen.bySize[3])))
		local sA = r.tiers.Starter.picks.A
		local nStarter = SIM.ladderRoundUp(BC.TeamPower(SIM.ladderTeam("Starter", 1)))
		local p3, p4, p5 = BC.TeamPower(SIM.Stages[3].Pets), BC.TeamPower(SIM.Stages[4].Pets), BC.TeamPower(SIM.Stages[5].Pets)
		T.check(type(sA) == "table" and sA.Top == 1 and sA.N == nStarter and sA.N > p3 and sA.N <= p4 and p4 <= p5, "ladder gameteams: (ground) Starter goal A picks the tier's bottom rung; its N sits over S3's power and at or under S4's and S5's", type(sA) == "table" and fmt("N %s; S3 %d, S4 %d, S5 %d", tostring(sA.N), p3, p4, p5) or "?")
		T.check(type(sA) == "table" and sA.GameHold == false and ids(sA.GameFail) == "S4 S5" and sA.GameAtOrAbove == 3, "ladder gameteams: Starter goal A is FLAGGED: of the three game teams at or above N, S4 and S5 fail it (S3 fails too but is under N: not a broken promise, not flagged)", type(sA) == "table" and fmt("hold %s fail [%s] at or above %s", tostring(sA.GameHold), ids(sA.GameFail), tostring(sA.GameAtOrAbove)) or "?")
		local mA, hA, xA = r.tiers.Mid.picks.A, r.tiers.High.picks.A, r.tiers.Max.picks.A
		T.check(type(mA) == "table" and mA.GameHold == true and #mA.GameFail == 0 and mA.GameAtOrAbove == 2 and type(hA) == "table" and hA.GameHold == true and hA.GameAtOrAbove == 1, "ladder gameteams: Mid and High goal A are not flagged (their game teams at or above N all win: 2 and 1 of them)", type(mA) == "table" and fmt("Mid hold %s at or above %s", tostring(mA.GameHold), tostring(mA.GameAtOrAbove)) or "?")
		T.check(type(xA) == "table" and xA.GameHold == true and xA.GameAtOrAbove == 0, "ladder gameteams: Max goal A: no game team is at or above its N, and the pick says so (GameAtOrAbove = 0: not tried, not `holds`)", type(xA) == "table" and fmt("hold %s at or above %s", tostring(xA.GameHold), tostring(xA.GameAtOrAbove)) or "?")
		local hB, sB = r.tiers.High.picks.B, r.tiers.Starter.picks.B
		T.check(type(hB) == "table" and hB.None == true and ids(hB.GameMeet) == "Bottom" and type(sB) == "table" and sB.None == true and ids(sB.GameMeet) == "", "ladder gameteams: a `none` is flagged the other way: High's bottom-edge team MEETS goal B (three teams), no Starter game team does", type(hB) == "table" and fmt("High [%s] Starter [%s]", ids(hB.GameMeet), ids(type(sB) == "table" and sB.GameMeet or {})) or "?")
		-- the rows: the wins as the fights gave them
		local rowS4 = nil
		for _, row in ipairs(r.tiers.Starter.teams) do
			if row.Team.Id == "S4" then
				rowS4 = row
			end
		end
		T.check(type(rowS4) == "table" and rowS4.Team.Power == BC.TeamPower(SIM.Stages[4].Pets) and rowS4.Goals.A.Seeds == 48 and rowS4.Goals.A.Players == 8 and rowS4.Goals.A.Wins[FROST] == 21 and rowS4.Goals.A.Wins[STORM] == 48 and rowS4.Goals.A.Meets == false and rowS4.Goals.A.WorstPct == 43 and rowS4.Goals.A.WorstBoss == FROST and rowS4.Goals.B.Players == 3 and rowS4.Goals.B.Wins[STORM] == 0, "ladder gameteams: a row holds the team's power and, per goal, the wins per boss, the seeds and the worst boss (S4 in eight: 21 of 48 against the Frost Wyrm = 43%)")
		-- the table says it, where a reader of N looks
		local tbl = r.table or ""
		T.check(tbl:find("N DOES NOT HOLD for the game's own teams", 1, true) ~= nil and tbl:find(fmt("S4 Early+ (power %d) worst 43%% (frost_wyrm)", p4), 1, true) ~= nil and tbl:find(fmt("S5 Mid (power %d) worst 0%% (lava_golem)", p5), 1, true) ~= nil, "ladder gameteams: the table says under Starter's goal A that N DOES NOT HOLD for the game's own teams and names S4 and S5 with their worst boss")
		T.check(tbl:find("The game's own teams in this tier", 1, true) ~= nil and tbl:find("S6 Mid+", 1, true) ~= nil and tbl:find("S10 Maxed", 1, true) ~= nil, "ladder gameteams: the table has the game-team rows of every tier (S6 Mid+, S10 Maxed)")
		T.check(tbl:find("the game's bottom-edge team (power " .. tostring(BC.TeamPower(SIM.RaidBottom.High)) .. ") MEETS goal B", 1, true) ~= nil, "ladder gameteams: the table says under High's goal B that a game team meets it (`none` is true of the reference species only)")
		local candS = tbl:match("\n  Starter [^\n]*")
		T.check(type(candS) == "string" and candS:find("reference species only: S4, S5 at or above N fail", 1, true) ~= nil, "ladder gameteams: the Candidates line carries the flag beside Starter's N", tostring(candS))
		T.check(tbl:find("of the reference species fail", 1, true) ~= nil and tbl:find("N is the tier's floor, not a threshold.", 1, true) == nil, "ladder gameteams: the `floor` sentence is about the reference species (no bare `N is the tier's floor, not a threshold.`)")

		-- the fixture carries the block and the flags, and SIM.ladderNHolds reads them
		local fx = nil
		local chunk = (loadstring or load)(fs.files["mem/fixture.lua"] or "return nil", "=fixture")
		if chunk then
			local okFx, value = pcall(chunk)
			fx = (okFx and type(value) == "table") and value or nil
		end
		if T.check(fx ~= nil and type(fx.Tiers) == "table" and type(fx.Tiers.Starter.GameTeams) == "table", "ladder gameteams: the fixture has a GameTeams block a tier") then
			local st = fx.Tiers.Starter
			local row4 = st.GameTeams[4]
			T.check(#st.GameTeams == 6 and #fx.Tiers.Mid.GameTeams == 4 and #fx.Tiers.High.GameTeams == 2 and #fx.Tiers.Max.GameTeams == 1, "ladder gameteams: fixture: 6 / 4 / 2 / 1 game teams a tier")
			T.check(type(row4) == "table" and row4.Id == "S4" and row4.Kind == "stage" and row4.Power == p4 and type(row4.Pets) == "string" and row4.Pets:find("storm_tabby L8", 1, true) ~= nil and type(row4.A) == "table" and row4.A.Players == 8 and row4.A.Seeds == 48 and row4.A.Meets == false and row4.A.WorstPct == 43 and row4.A.Wins[FROST] == 21 and type(row4.B) == "table" and row4.B.Players == 3 and row4.B.Seeds == 48 and row4.B.Meets == false, "ladder gameteams: fixture: a row names the team, its pets and power and, per goal, the party size, seeds, wins and whether it meets the goal")
			T.check(st.A.GameTeamsHold == false and ids(st.A.GameTeamsFail) == "S4 S5" and st.A.GameTeamsAtOrAbove == 3 and fx.Tiers.Mid.A.GameTeamsHold == true and #fx.Tiers.Mid.A.GameTeamsFail == 0 and fx.Tiers.Max.A.GameTeamsAtOrAbove == 0, "ladder gameteams: fixture: Starter.A.GameTeamsHold = false with GameTeamsFail = { S4, S5 }; Mid's holds; Max's says no game team was at or above N")
			T.check(fx.Tiers.High.B == false and type(fx.Tiers.High.Closest.B) == "table" and ids(fx.Tiers.High.Closest.B.GameTeamsMeet) == "Bottom" and ids(st.Closest.B.GameTeamsMeet) == "", "ladder gameteams: fixture: High's `B = false` carries GameTeamsMeet = { Bottom }")
			local okS, whyS = SIM.ladderNHolds(fx, "Starter", "A")
			local okM = SIM.ladderNHolds(fx, "Mid", "A")
			local okB, whyB = SIM.ladderNHolds(fx, "High", "B")
			T.check(okS == false and tostring(whyS):find("S4", 1, true) ~= nil and tostring(whyS):find("S5", 1, true) ~= nil and okM == true and okB == false and type(whyB) == "string", "ladder gameteams: SIM.ladderNHolds: Starter A does not hold (it names S4 and S5), Mid A holds, a `none` never holds", fmt("Starter %s (%s); Mid %s; High B %s (%s)", tostring(okS), tostring(whyS), tostring(okM), tostring(okB), tostring(whyB)))
			-- it reads the rows, not only the flag: a fixture whose flag was set by hand still fails
			st.A.GameTeamsHold = true
			st.A.GameTeamsFail = {}
			local okHand = SIM.ladderNHolds(fx, "Starter", "A")
			st.GameTeams = nil
			local okOld, whyOld = SIM.ladderNHolds(fx, "Starter", "A")
			T.check(okHand == false and okOld == false and tostring(whyOld):find("GameTeams", 1, true) ~= nil, "ladder gameteams: SIM.ladderNHolds reads the rows (a flag turned by hand does not pass) and refuses a fixture without the block (made before this rule)", fmt("hand %s old %s (%s)", tostring(okHand), tostring(okOld), tostring(whyOld)))
		end

		-- 3. the cells of the block are logged like any other: the same run again fights nothing
		local before = seen.n
		local again = SIM.raidLadder(opts)
		T.check(type(again) == "table" and again.cellsRun == 0 and seen.n == before and again.table == r.table, "ladder gameteams: a second run reads the game teams' cells from the cells log too (nothing fought, the same table)", type(again) == "table" and fmt("%d run, %d more game cells", again.cellsRun, seen.n - before) or tostring(again))
		-- (positive control) with every game team winning in eight nothing is flagged: the flag is the fights' doing
		local rOk = SIM.raidLadder({ run = makeRun(function(tierId, id, players, seeds)
			return players == 8 and seeds or 0
		end), fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local okA = type(rOk) == "table" and rOk.tiers.Starter.picks.A or nil
		T.check(type(okA) == "table" and okA.GameHold == true and #okA.GameFail == 0 and okA.GameAtOrAbove == 3 and rOk.table:find("DOES NOT HOLD", 1, true) == nil and rOk.table:find("all meet goal A", 1, true) ~= nil and ids(rOk.tiers.High.picks.B.GameMeet) == "", "ladder gameteams: (control) when every game team wins in eight no pick is flagged and the table says the teams at or above N all meet goal A")
		-- a run with the game teams replaced (the checks' own option) is never an official one
		local fsT = memFs()
		local rT = SIM.raidLadder({ run = makeRun(gameRule), fs = fsT, out = "mem", fixture = "mem/fixture.lua", quiet = true, gameTeams = function()
			return {}
		end })
		T.check(type(rT) == "table" and rT.official == false and fsT.files["mem/fixture.lua"] == nil and rT.table:find("TRIAL", 1, true) ~= nil, "ladder gameteams: a run without the game's own teams is a trial run (no fixture)")

		-- 4. a game-team cell IS SIM.raidCell's own result for that team in its tier (real fights, a few: High, one boss,
		-- one seed; the ladder's own rungs faked)
		local realCalls = 0
		local function realForGame(boss, tierId, players, seeds, pets)
			if gameBySig[sigOf(pets)] then
				realCalls = realCalls + 1
				return SIM.raidCell(boss, tierId, players, seeds, pets)
			end
			local wins = players == 8 and seeds or 0
			return { n = seeds, wins = { [1] = wins, [2] = seeds - wins }, winPct = 0, avgDur = 150, avgWonDur = 140, timeouts = 0 }
		end
		local rReal = SIM.raidLadder({ tiers = { "High" }, bosses = { STORM }, confirm = 1, run = realForGame, fs = memFs(), out = "mem", fixture = "mem/fixture.lua", quiet = true })
		local ref8 = SIM.raidCell(STORM, "High", 8, 1, SIM.Stages[10].Pets)
		local ref3 = SIM.raidCell(STORM, "High", 3, 1, SIM.RaidBottom.High)
		local same = type(rReal) == "table" and type(rReal.tiers.High) == "table" and type(rReal.tiers.High.teams) == "table" and #rReal.tiers.High.teams == 2
		if same then
			local s10, bottom = rReal.tiers.High.teams[1], rReal.tiers.High.teams[2]
			same = s10.Team.Id == "S10" and bottom.Team.Id == "Bottom" and s10.Goals.A.Wins[STORM] == ref8.wins[1] and s10.Goals.A.Seeds == 1 and bottom.Goals.B.Wins[STORM] == ref3.wins[1]
		end
		T.check(same and realCalls == 4, "ladder gameteams: a game-team cell is SIM.raidCell(boss, the team's tier, party, seeds, the team's pets) itself (S10 in eight, High's bottom-edge team in three; real fights)", fmt("%d real cells", realCalls))

		-- 5. the COMMITTED fixture: the block is there for every tier, 48 seeds a cell, and its flags agree with its rows.
		-- Red until the official ladder run of this fix round is committed. It pins no balance result: after a balance
		-- change the ladder is run again and whatever the fights give is what must agree
		local text = readTool("fixtures/c16_recommended.lua")
		local committed = nil
		if text then
			local cchunk = (loadstring or load)(text, "=tools/fixtures/c16_recommended.lua")
			if cchunk then
				local okC, value = pcall(cchunk)
				committed = (okC and type(value) == "table") and value or nil
			end
		end
		if T.check(committed ~= nil and type(committed.Tiers) == "table", "ladder gameteams: tools/fixtures/c16_recommended.lua loads") then
			local blockOk = T.tally("ladder gameteams: the committed fixture has every tier's game teams, 48 seeds a boss in eight and in three")
			local flagOk = T.tally("ladder gameteams: the committed fixture's flags agree with its rows (GameTeamsHold / GameTeamsFail / GameTeamsMeet), and SIM.ladderNHolds with them")
			for _, tierId in ipairs(BC.RaidTierOrder) do
				local t = committed.Tiers[tierId] or {}
				local rows = type(t.GameTeams) == "table" and t.GameTeams or nil
				local want = SIM.ladderGameTeams(tierId)
				local okRows = rows ~= nil and #rows == #want
				if okRows then
					for i, row in ipairs(rows) do
						okRows = okRows and row.Id == want[i].Id and row.Power == want[i].Power
						for _, goal in ipairs(SIM.Ladder.Goals) do
							local g = row[goal.Id]
							okRows = okRows and type(g) == "table" and g.Players == goal.Players and g.Seeds == 48 and type(g.Wins) == "table"
							if okRows then
								local meets = true
								for _, boss in ipairs(BC.BossOrder) do
									okRows = okRows and type(g.Wins[boss]) == "number"
									meets = meets and (g.Wins[boss] or 0) * 100 >= goal.Pct * g.Seeds
								end
								okRows = okRows and g.Meets == meets
							end
						end
					end
				end
				blockOk:case(okRows, tierId)
				if okRows then
					for _, goal in ipairs(SIM.Ladder.Goals) do
						local entry = t[goal.Id]
						if type(entry) == "table" then
							local fail = {}
							for _, row in ipairs(rows) do
								if row.Power >= entry.N and not row[goal.Id].Meets then
									fail[#fail + 1] = row.Id
								end
							end
							local holds = SIM.ladderNHolds(committed, tierId, goal.Id)
							flagOk:case(entry.GameTeamsHold == (#fail == 0) and ids(entry.GameTeamsFail) == table.concat(fail, " ") and holds == (#fail == 0), fmt("%s %s: rows say [%s], the fixture says hold = %s [%s]", tierId, goal.Id, table.concat(fail, " "), tostring(entry.GameTeamsHold), ids(entry.GameTeamsFail)))
						else
							local meet = {}
							for _, row in ipairs(rows) do
								if row[goal.Id].Meets then
									meet[#meet + 1] = row.Id
								end
							end
							local closest = type(t.Closest) == "table" and t.Closest[goal.Id] or nil
							flagOk:case(entry == false and type(closest) == "table" and ids(closest.GameTeamsMeet) == table.concat(meet, " ") and SIM.ladderNHolds(committed, tierId, goal.Id) == false, fmt("%s %s: rows say [%s] meet", tierId, goal.Id, table.concat(meet, " ")))
						end
					end
				end
			end
			blockOk:report()
			flagOk:report()
			T.check(type(committed.Cells) == "table" and type(committed.Cells.Fought) == "number" and type(committed.Cells.FromLog) == "number", "ladder gameteams: the committed fixture says how many of its cells were fought and how many were read from the cells log")
		end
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
		-- (hc-dock-o2: the hc-fight merge's run-order finding) the wallet as the booted client has it: the Tokens strip
		-- alone, Cash and Gems unset (HudController shows those once their attribute exists). client_p3flow replays Ava's
		-- Cash and Gems attributes and leaves them set: three strips stacked top-right put the Gifts tile left of them at
		-- 640x360 (the HUD's TopRightLeft 435, the booted 486), and the card the player opens at the four Menu steps (5, 6,
		-- 16, 21, beside the pointer) stood 347 design px wide, not 411: the short form there, red only in that order.
		-- The card widths this scenario's rules name (411-440 design px at 844x390 and 640x360) are the booted HUD's; the
		-- two attributes are put back after
		local Cfg = shared("Config")
		local WALLET = { Cfg.Attr.Cash, Cfg.Attr.Gems }
		local keptWallet = {}
		for i, a in ipairs(WALLET) do
			keptWallet[i] = lp:GetAttribute(a)
			lp:SetAttribute(a, nil)
		end
		KC.advance(0.6)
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
							-- (fix round 1, the review's minor "uneven cells") one cell width for the whole row: each block as
							-- wide as its own cells (chapter 3's four steps: a block of three and a block of one, a third as
							-- wide), no two cells more than 1 px apart, the row filling the strip's steps. Red on 075f176f:
							-- every block took one width, so chapter 3's fourth cell drew about 110 px beside three of 36
							local stepsBox = strip:FindFirstChild("QuestSteps")
							local widths, lo, hi, rowR = {}, math.huge, 0, 0
							for _, d in ipairs(stepsBox and stepsBox:GetDescendants() or {}) do
								if d:IsA("GuiObject") and d:GetAttribute("Step") then
									local w = d.AbsoluteSize.X
									lo, hi = math.min(lo, w), math.max(hi, w)
									widths[#widths + 1] = fmt("%.0f", w)
								elseif d:IsA("GuiObject") and d.Name:match("^Chapter%d+$") then
									rowR = math.max(rowR, d.AbsolutePosition.X + d.AbsoluteSize.X)
								end
							end
							local roomR = stepsBox and (stepsBox.AbsolutePosition.X + stepsBox.AbsoluteSize.X) or -1
							T.check(#widths == n and hi - lo <= 1.01 and math.abs(rowR - roomR) <= 1.01,
								tag .. ": the strip's cells are one width (no two more than 1 px apart, each block as wide as its cells) and the row fills the steps' room",
								fmt("cells %s px; the row ends at %.1f, the room at %.1f", table.concat(widths, " "), rowR, roomR))
						end
					end
				end
			end)
			-- the phones: the card the player opens keeps its counter, whole: the long form wherever it fits beside the fold,
			-- the short "s/n" only where it does not (the plan's I9 rule), never dropped.
			-- (fix round 1, the review's major) The form is held, not "either one": the long form is due where the card's
			-- header holds its tag at the largest caption size a card gets (20 design px, the 0.7 floor: Counter.long's own
			-- rule, the builder's held item 2) beside the fold - headRoom = the card's design width - (PAD 15 + PORTRAIT 95 +
			-- 12) - PAD 15 >= max(COUNTER_MIN_W 50, the text's width + OUTLINE_ROOM 6 + 2 x COUNTER_PAD 9) + 6 + FOLD_W 35, the
			-- width measured by the guide's own hook (the renderer's advance table, installed above). Was: either text passed
			-- at every step, so a change that took the chapter off every phone card stayed green (the review's mutations
			-- MI1 / MI10: 0 failures here). 844x390 and 640x360 hold the long form at every step whatever the measure
			-- (cards 411-440 design px: headRoom 274-303 against at most 259 needed); 568x320 (the smallest landscape phone,
			-- U1_EXTRA / PLAN 4b) holds the short one (headRoom 196). The block row is checked as on PC (this chapter's
			-- count, one block a step or groups of three, the current one), and the tag keeps clear of the portrait too
			local LONG_EVERYWHERE = { ["844x390"] = true, ["640x360"] = true }
			for _, size in ipairs({ { 844, 390 }, { 640, 360 }, { 390, 844 }, { 360, 640 }, { 568, 320 } }) do
				at(size[1], size[2], true, function(sz)
					-- (568x320: the card the player taps stays folded at steps 5, 6, 16 and 21, on dab6f662 too - the
					-- screen too short for those cards; they are counted, not failed, and the size must open the rest)
					local stayedFolded = {}
					for _, case in ipairs(EVERY) do
						local g, c, s, n = case[1], case[2], case[3], case[4]
						local tag = fmt("hc i9 %s step %d", sz, g)
						local long, short = "Chapter " .. c .. " " .. DOT .. " " .. s .. "/" .. n, s .. "/" .. n
						local root = tutorial(g, true)
						local main = find(root, "Main")
						local opened = main ~= nil and shown(main)
						if sz == "568x320" and not opened then
							stayedFolded[#stayedFolded + 1] = tostring(g)
						elseif T.check(opened, tag .. ": (setup) the card opens") then
							local pill = find(main, "Counter")
							local label = pill and pill:FindFirstChild("Text")
							local text = label and tostring(label.Text) or ""
							T.check(label ~= nil and shown(pill) and (text == long or text == short), tag .. ": the counter shows, '" .. long .. "' or '" .. short .. "' (never dropped)",
								label and ("'" .. text .. "'" .. (shown(pill) and "" or " (hidden)")) or "no counter")
							local width = root.Size.X.Offset
							local headRoom = width - (15 + 95 + 12) - 15
							local okM, m = pcall(TC.Metrics.MEASURE, long, 20, "Heading")
							local need = (okM and typeof(m) == "Vector2") and (math.max(50, ceil(m.X) + 6 + 18) + 6 + 35) or nil
							if T.check(need ~= nil, tag .. ": (setup) the long form measured at 20 design px", tostring(m)) then
								local wantLong = headRoom >= need
								local want = wantLong and long or short
								T.check(text == want, tag .. ": the counter reads '" .. want .. "': the " .. (wantLong and "long form fits" or "long form does not fit") .. " beside the fold",
									fmt("'%s'; the card %d design px, headRoom %d, the long form needs %d", text, width, headRoom, need))
							end
							if LONG_EVERYWHERE[sz] then
								T.check(text == long, tag .. ": the long form '" .. long .. "' (this phone's card holds it at every step)", "'" .. text .. "'")
							end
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
								-- (fix round 1) Nimbus' portrait on the card's left (a tag pushed left would land on it first)
								local portrait = find(root, "Portrait")
								if portrait and shown(portrait) and overlap(pr, rect(portrait)) then
									clash[#clash + 1] = "the portrait " .. show(rect(portrait))
								end
								T.check(inside(pr, cr) and #clash == 0, tag .. ": the counter tag lies inside the card, clear of the fold, the name plank, the title, the block row and the portrait",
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
								-- (fix round 1) and it is this chapter's row: n blocks one a step, or ceil(n / 3) groups of three, the
								-- current one the step's (or its group's)
								local per = tonumber(row:GetAttribute("PerBlock")) or 1
								T.check(((per == 1 and count == n) or (per == 3 and count == ceil(n / 3))) and row:GetAttribute("Current") == ceil(s / per),
									tag .. ": the block row is this chapter's " .. n .. " steps (one block a step, or groups of three), the current block the step's",
									fmt("%d blocks of %d, current %s (want %d)", count, per, tostring(row:GetAttribute("Current")), ceil(s / per)))
							end
						end
					end
					if sz == "568x320" then
						T.check(#stayedFolded <= 4, "hc i9 568x320: (setup) the card opens at 17 or more of the 21 steps (dab6f662 keeps 5, 6, 16 and 21 folded there too)",
							"stayed folded at steps " .. table.concat(stayedFolded, ", "))
						T.info("hc i9 568x320: the tapped card stayed folded at steps " .. (#stayedFolded > 0 and table.concat(stayedFolded, ", ") or "none"))
					end
				end)
			end
		end)
		T.check(ok, "hc i9: the cases ran", tostring(err))
		restoreMeasure()
		for i, a in ipairs(WALLET) do
			lp:SetAttribute(a, keptWallet[i])
		end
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

	-- (Fable gate round 1) the renderer's font metrics for the mock's layout: its AutomaticSize measure (resolveSize ->
	-- measureContent -> textExtent, one shared upvalue) and Mock.TextExtent (TextBounds) take SmokeCommon.RealWidth, as
	-- dump_gui's installMetrics swaps them for the renders (PLAN.md section 0: never the mock's flat 0.5 em). Same contract
	-- as the mock's own textExtent: the width and height at the label's TextSize, wrapped on spaces at `limit`. Returns the
	-- function that puts the mock's own measure back (nil + the reason when the measure was not found)
	local function realMetrics()
		local Theme = shared("Theme")
		local function up(fn, name)
			if type(fn) ~= "function" or type(debug) ~= "table" or not debug.getupvalue then
				return nil
			end
			local i = 1
			while true do
				local n, v = debug.getupvalue(fn, i)
				if n == nil then
					return nil
				end
				if n == name then
					return v, i
				end
				i = i + 1
			end
		end
		local function flush()
			local j = rawget(_G, "jit")
			if type(j) == "table" and type(j.flush) == "function" then
				pcall(j.flush)
			end
		end
		local function realExtent(inst, limit)
			local text = tostring(inst.Text or "")
			if inst.RichText then
				text = text:gsub("<[^>]*>", "")
			end
			local size = tonumber(inst.TextSize) or 14
			local font = (Theme and type(Theme.FontOf) == "function" and Theme.FontOf(inst)) or inst.Font
			local function width(s)
				return SmokeCommon.RealWidth(s, size, font) or (#s * size * 0.5)
			end
			local space = width(" ")
			local maxW, lines = 0, 0
			for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
				local full = width(raw)
				if limit and limit > 0 and full > limit + 0.01 then
					local cur, rows = 0, 1
					for word in raw:gmatch("%S+") do
						local wl = width(word)
						if cur > 0 and cur + space + wl > limit then
							rows = rows + 1
							maxW = math.max(maxW, cur)
							cur = 0
						end
						cur = (cur > 0) and (cur + space + wl) or wl
					end
					maxW = math.max(maxW, cur)
					lines = lines + rows
				else
					maxW = math.max(maxW, full)
					lines = lines + 1
				end
			end
			return maxW, lines * size * (tonumber(inst.LineHeight) or 1)
		end
		local computeBox = up(Mock.GuiBox, "computeBox")
		local placeIn = up(computeBox, "placeIn")
		local resolveSize = up(placeIn, "resolveSize")
		local measureContent = up(resolveSize, "measureContent")
		local original, index = up(measureContent, "textExtent")
		if not index then
			return nil, "the mock's text measure (textExtent) was not found"
		end
		local originalPublic = Mock.TextExtent
		debug.setupvalue(measureContent, index, realExtent)
		Mock.TextExtent = realExtent
		Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
		flush()
		return function()
			debug.setupvalue(measureContent, index, original)
			Mock.TextExtent = originalPublic
			Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
			flush()
		end
	end

	-- (Fable gate round 1) a legend word's box in design px as Roblox lays it out: its Size offset; with an automatic width
	-- the wider of that and its text at the renderer's real width plus its padding (the lead icon's inset). Roblox sizes an
	-- automatic box in the label's own (pre-UIScale) space; the mock adds the text unscaled to the scaled padding, so its
	-- AbsoluteSize under a UIScale under 1 is no measure of what Roblox lays out
	local function designBox(l)
		local w = l.Size.X.Offset
		local auto = l.AutomaticSize
		if auto == Enum.AutomaticSize.X or auto == Enum.AutomaticSize.XY then
			local pad = l:FindFirstChildOfClass("UIPadding")
			local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
			local real = SmokeCommon.RealWidth(tostring(l.Text), l.TextSize, l.Font) or 0
			w = math.max(w, real + inset)
		end
		return w
	end
	local FORM_WORDS = { "'Boss level', 'Boss hits', 'Rewards' 16 px apart", "'Boss level', 'Boss hits', 'Rewards' 8 px apart", "'Level', 'Hits', 'Rewards'" }
	-- (Fable gate round 1) the legend shows the FIRST form whose row, as it is laid out, fits the legend row's width (in
	-- design px: the row's width over its scale): the long words 16 px apart, the long words 8 px apart, the short words.
	-- `long` (a table the scenario keeps): the long words' boxes, read off the first legend that shows them (a box is design
	-- px, so it is the same on every screen). `want` ("long" / "short" / nil): the words this size must show, named by the
	-- gate (the rule decides them too; a named size says it in words)
	local function formRule(tag, legend, labels, long, want)
		local layout = legend and legend:FindFirstChildOfClass("UIListLayout")
		if not T.check(layout ~= nil and #labels == 3, tag .. ": (setup) the legend row has its list layout and three words") then
			return
		end
		local k = scaleOf(legend)
		local room = legend.AbsoluteSize.X / k
		local gap = layout.Padding.Offset
		local isLong = labels[1].Text == LEGEND[1][1]
		local boxes, used = {}, gap * (#labels - 1)
		for i, l in ipairs(labels) do
			boxes[i] = designBox(l)
			used = used + boxes[i]
		end
		if isLong and not long.boxes then
			long.boxes, long.from = boxes, tag
		end
		local shown = isLong and (gap >= 16 and 1 or 2) or 3
		local how = fmt("shown %s (gaps %d); the row %.1f design px (%.1f px at scale %.3f); its words and gaps as laid out %.1f (%.1f + %.1f + %.1f)",
			FORM_WORDS[shown], gap, room, legend.AbsoluteSize.X, k, used, boxes[1], boxes[2], boxes[3])
		T.check(used <= room + 0.5, tag .. ": the shown words and gaps fit the legend row as it is laid out", how)
		if not T.check(long.boxes ~= nil, tag .. ": (setup) the long words' boxes were read where they show", how) then
			return
		end
		local sum = long.boxes[1] + long.boxes[2] + long.boxes[3]
		local expect = (sum + 32 <= room + 0.5) and 1 or ((sum + 16 <= room + 0.5) and 2 or 3)
		T.check(shown == expect, tag .. ": the legend shows the first form whose row fits: " .. FORM_WORDS[expect],
			how .. fmt("; the long words' boxes %.1f + %.1f + %.1f (read at %s): %.1f with 16 px gaps, %.1f with 8", long.boxes[1], long.boxes[2], long.boxes[3],
				tostring(long.from), sum + 32, sum + 16))
		if want then
			T.check((want == "long") == isLong, tag .. ": the legend reads " .. (want == "long" and "'Boss level', 'Boss hits', 'Rewards'" or "'Level', 'Hits', 'Rewards' (the long row does not fit)"), how)
		end
	end

	-- the dare panel `win`'s legend: exactly one row with its three words and icons in the muted ink, under the intro
	-- where one shows and above the tier rows, one line, whole, inside the panel's list, in the form the rule picks.
	-- -> the intro label shown (or nil)
	local function dareLegend(dtag, win, MUTED, long, want)
		local rows = find(win, "Rows")
		local legend, labels, bad = readLegend(win, MUTED, true)
		T.check(legend ~= nil and #bad == 0, dtag .. ": one legend row: crown 'Boss level', sword 'Boss hits', coin 'Rewards' in the muted ink (or 'Level', 'Hits', 'Rewards' where the row is too narrow)",
			table.concat(bad, "; "))
		local intro = find(rows, "Intro")
		intro = (intro and shown(intro)) and intro or nil
		local firstRow = nil
		-- (pitch4 dare A) the rows may sit in the scrolling view under the list (568x320): every row under it counts
		for _, d in ipairs(rows and rows:GetDescendants() or {}) do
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
			formRule(dtag, legend, labels, long, want)
		end
		return intro
	end
	-- the dare panel's rows `ids` and their Dare buttons inside the panel's body: -> ok, how
	local function rowsInside(win, ids)
		local content = find(win, "Content")
		local box = content and rect(content)
		local out, n = {}, 0
		for _, id in ipairs(ids) do
			local row, dare = find(win, "Row_" .. id), find(win, "Dare_" .. id)
			if row and dare then
				n = n + 1
				if not (box and inside(rect(row), box) and inside(rect(dare), box)) then
					out[#out + 1] = fmt("%s row %s, Dare %s", id, show(rect(row)), show(rect(dare)))
				end
			end
		end
		return n == #ids and #out == 0, fmt("%d rows in %s; %s", n, show(box), table.concat(out, "; "))
	end
	-- (pitch4 dare, owner decision 23 A) the dare panel's Dare blocks `ids` each at least `minW` x `minH` screen px: -> ok, how
	local function dareBlocks(win, ids, minW, minH)
		local out, bad = {}, 0
		for _, id in ipairs(ids) do
			local dare = find(win, "Dare_" .. id)
			if dare then
				local r = rect(dare)
				out[#out + 1] = fmt("%s %.1fx%.1f", id, r.R - r.X, r.B - r.Y)
				if r.R - r.X < minW or r.B - r.Y < minH then
					bad = bad + 1
				end
			else
				out[#out + 1] = id .. " missing"
				bad = bad + 1
			end
		end
		return bad == 0, table.concat(out, ", ")
	end
	-- (pitch4 dare, owner decision 23 A) the record of the dare panel's rectangles where the tight rows must not show (PC,
	-- 844x390, portrait, a Mid team's two rows on the short phones), taken on the lane's base (held-calls 59e0ab36) by record
	-- mode: NC_HC_DARE_RECORD=1 for one command makes hc_c52_tier_legend write the scratch file <record>.new and FAIL; the
	-- builder moves the scratch onto the record by hand, on the base only. No check ever writes the record
	local DARE_RECORD = "tools/fixtures/hc_dare_base.txt"
	local function dareRecordMode()
		return type(os) == "table" and type(os.getenv) == "function" and os.getenv("NC_HC_DARE_RECORD") == "1"
	end
	local function dareReadLines(path)
		local fh = io.open(path, "rb")
		if not fh then
			return nil
		end
		local text = (fh:read("*a") or ""):gsub("\r\n", "\n")
		fh:close()
		local out = {}
		for line in text:gmatch("([^\n]+)") do
			out[#out + 1] = line
		end
		return out
	end
	-- the file's one writing open: record mode writes the scratch file beside the record, never the record
	local function dareWriteScratch(lines)
		if not dareRecordMode() then
			return false, "record mode is off"
		end
		local path = DARE_RECORD .. ".new"
		local fh = io.open(path, "wb")
		if not fh then
			return false, "could not write " .. path
		end
		fh:write(table.concat(lines, "\n") .. "\n")
		fh:close()
		return true, path
	end
	-- every shown GuiObject of the dare panel (the Dare holder and all under it): its path under the holder, its screen box
	-- to 0.1 px and a text's words, as sorted lines `case | path x,y wxh 'text'` (the order the parts were made in does not
	-- count; what is drawn where does)
	local function dareRects(case, win)
		local out, all = {}, { win }
		for _, d in ipairs(win and win:GetDescendants() or {}) do
			all[#all + 1] = d
		end
		for _, d in ipairs(win and all or {}) do
			if d:IsA("GuiObject") and shown(d) then
				local names, cur = {}, d
				while cur and cur ~= win do
					table.insert(names, 1, cur.Name)
					cur = cur.Parent
				end
				local r = rect(d)
				local text = (d:IsA("TextLabel") or d:IsA("TextButton")) and (" '" .. tostring(d.Text) .. "'") or ""
				out[#out + 1] = fmt("%s | %s %.1f,%.1f %.1fx%.1f%s", case, d == win and "(holder)" or table.concat(names, "/"), r.X, r.Y, r.R - r.X, r.B - r.Y, text)
			end
		end
		table.sort(out)
		return out
	end
	-- two sets of dareRects lines alike: -> ok, how (the count and the first differences)
	local function sameRects(want, got)
		local diffs = {}
		for i = 1, math.max(#want, #got) do
			if want[i] ~= got[i] then
				diffs[#diffs + 1] = fmt("#%d want [%s] got [%s]", i, tostring(want[i]), tostring(got[i]))
				if #diffs >= 3 then
					break
				end
			end
		end
		return #want > 0 and #diffs == 0, fmt("%d parts (want %d)%s", #got, #want, #diffs > 0 and ("; " .. table.concat(diffs, "; ")) or "")
	end

	-- hc_c52_tier_legend: the dare panel and the Raid page's "Your tier" tile each show ONE muted legend row - crown "Boss
	-- level", sword "Boss hits", coin "Rewards", each word led by its icon - above the chips (the dare panel: under the intro;
	-- the tile: under its caption), whole on one line inside its box; the dare panel's rows (a Starter team: Mid, High, Max;
	-- on the phones a Mid team too: High, Max) and their Dare buttons stay inside the panel, and its intro line stays where
	-- the panel has the room (PC; a Mid team's two rows on the short landscape phones). Red on held-calls dab6f662 (no
	-- legend); the rows inside the panel and the intro line are must-not-change parts (green there too, but for 640x360's
	-- rows, which the base already ran past the panel's body: not asked there).
	-- (Fable gate round 1, the gate's major) With the renderer's font metrics (realMetrics). The words' form is the first
	-- whose row, as laid out, fits (formRule), at every size: 7a821b2a learned a growth ratio from the mock's automatic
	-- widths while the window popped open (scale 0.688) and dropped "Boss" on landscape phones up to 736 px wide (the Raid
	-- tile at 640x360, 667x375, 736x414; the dare panel at 568x320) where the long row fits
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
		local restoreMetrics, why = realMetrics()
		if not T.check(restoreMetrics ~= nil, "hc c52: (setup) the mock lays text out at the renderer's font metrics", tostring(why)) then
			return
		end
		pcall(RG.Init)
		pcall(AC.Init)
		local long = {} -- the long words' boxes (formRule)
		local ok, err = pcall(function()
			-- PC and the 66% dock of a short landscape phone (the long words: the pitched form); the landscape phones 736x414,
			-- 667x375, 640x360 and 568x320 (Fable gate round 1: the tile's row fits the long words at 640x360 and wider, the
			-- dare panel's at 568x320, the tile's not at 568x320); a portrait phone (its narrow "Your tier" tile: the short
			-- words). rows: the rows-inside pin (not asked at 640x360: a Starter team's three rows already ran past the panel's
			-- body at dab6f662, nor at the sizes this round added, which the legend brought here; pitch4 dare A asks them at
			-- 640x360, 667x375, 780x360 and 800x360 in its own block below); intro: a Mid team's intro
			-- line pinned on the phone; dare / tile: the words the gate named for that size (the rule holds every size)
			local SIZES = {
				{ w = 1280, h = 720, touch = false, rows = true, intro = true, dare = "long", tile = "long" },
				{ w = 844, h = 390, touch = true, rows = true, intro = true, dare = "long", tile = "long" },
				{ w = 736, h = 414, touch = true, rows = false, intro = false, tile = "long" },
				{ w = 667, h = 375, touch = true, rows = false, intro = false, tile = "long" },
				{ w = 640, h = 360, touch = true, rows = false, intro = true },
				{ w = 568, h = 320, touch = true, rows = false, intro = false, dare = "long", tile = "short" },
				{ w = 390, h = 844, touch = true, rows = true, intro = true, tile = "short" },
			}
			for _, size in ipairs(SIZES) do
				at(size.w, size.h, size.touch, function(sz)
					local tag = "hc c52 " .. sz
					lp:SetAttribute("InBattle", nil)
					KC.toClient("ArenaState", { Raid = { BossId = "frost_wyrm", Name = "Frost Wyrm", Active = false, FloorHiddenIn = 0, Fights = {}, Closed = {}, NextBossIn = 300 },
						Double = { Active = false }, Leaderboard = {} })
					KC.advance(0.3)
					-- the dare panel: a Starter team dares Mid, High and Max (the longest list); on the phones also a Mid team
					-- (High and Max), where the intro line has the room it needs and must stay
					local teams = { { "Starter", { ember_phoenix = 5, biscuit_bear = 3, sunbeam_bear = 1 }, { "Mid", "High", "Max" } } }
					if size.touch then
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
							local intro = dareLegend(dtag, win, MUTED, long, size.dare)
							-- the intro line stays wherever the panel has the room for it: on PC, and beside a Mid team's two rows on
							-- the short phone (only a Starter team's three rows there take its place: the plan's "rows inside")
							if not size.touch or (team[1] == "Mid" and size.intro) then
								T.check(intro ~= nil and intro.Text == "Winning a dare pays that tier's rewards.", dtag .. ": the intro line shows", intro and intro.Text or "none")
							end
							-- (must not change: green on the base too) the rows and their Dare buttons stay inside the panel's body
							if size.rows then
								local okRows, how = rowsInside(win, team[3])
								T.check(okRows, dtag .. ": (must not change) the " .. #team[3] .. " tier rows and their Dare buttons stay inside the panel's body", how)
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
						local legend, labels, bad = readLegend(tile, MUTED, true)
						T.check(legend ~= nil and #bad == 0, tag .. " raid: one legend row in the 'Your tier' tile: crown 'Boss level', sword 'Boss hits', coin 'Rewards' in the muted ink (or 'Level', 'Hits', 'Rewards' where the row is too narrow)",
							table.concat(bad, "; "))
						local head, facts = tile:FindFirstChild("Head"), tile:FindFirstChild("Facts")
						if legend then
							local lr = rect(legend)
							T.check(head ~= nil and facts ~= nil and rect(head).B <= lr.Y + 0.5 and lr.B <= rect(facts).Y + 0.5,
								tag .. " raid: the legend lies under the caption and above the chips",
								fmt("head %s, legend %s, chips %s", head and show(rect(head)) or "-", show(lr), facts and show(rect(facts)) or "-"))
							legendFits(tag .. " raid", labels, rect(tile))
							formRule(tag .. " raid", legend, labels, long, size.tile)
							-- (Fable gate round 1) a word's width follows its icon's inset at once: PixelIcon.Lead insets a lead again on
							-- a new rest scale (PixelIcon.Whole: 24 design px at 1, 30 at 0.8), so the row keeps laying out what FitLegend
							-- counts whichever signal comes first (6 px more inset: 6 px wider; back again)
							local pad = (size.w == 844 and labels[3]) and labels[3]:FindFirstChildOfClass("UIPadding") or nil
							if size.w == 844 and T.check(pad ~= nil, tag .. " raid: (setup) the 'Rewards' word has its icon's inset") then
								local word, old = labels[3], pad.PaddingLeft
								local before = word.Size.X.Offset
								pad.PaddingLeft = UDim.new(old.Scale, old.Offset + 6)
								local grown = word.Size.X.Offset
								pad.PaddingLeft = old
								local back = word.Size.X.Offset
								T.check(math.abs(grown - before - 6) < 0.5 and math.abs(back - before) < 0.5,
									tag .. " raid: a legend word's width follows its icon's inset at once (6 px more inset, 6 px wider; back again)",
									fmt("width %.1f, with 6 px more inset %.1f, back %.1f", before, grown, back))
							end
						end
					end
					pcall(AC.Close)
					KC.advance(0.6)
				end)
			end
			-- (pitch4 dare, owner decision 23 A: tight rows only where the rows do not fit; Opus stand-in for Fable, owner decision
			-- 19) A Starter team's three rows on the 360-375 px tall gate phones (640x360, 667x375, 780x360, 800x360): every row
			-- and its Dare block inside the panel's body (the base ran the Max row past it), each Dare block still 77x45 screen
			-- px (whole px; 76.8x44.8 as built). Where the rows fit as built the panel is pixel-for-pixel today's: every shown
			-- part's box and words equal the base record (PC 1280x720, 844x390 and portrait 390x844 with a Starter team; a Mid
			-- team's two rows at 640x360, 667x375, 780x360, 800x360 and 844x390; a Max team's empty panel, Review Focus 3, at
			-- 640x360, 667x375 and 844x390). 568x320 (not a gate size, decision 25): the
			-- last resort, the rows in the kit's wood-bar scrolling view that ends after the last whole row. A turn 640x360 ->
			-- 844x390 -> 640x360 with the panel open lands on the fresh open's boxes, decided once (the rows not built again on
			-- every tick)
			local P4_STARTER = { ember_phoenix = 5, biscuit_bear = 3, sunbeam_bear = 1 }
			local P4_MID = { ember_phoenix = 30, biscuit_bear = 20, sunbeam_bear = 10 }
			local P4_MAX = { ember_phoenix = 90, biscuit_bear = 85, sunbeam_bear = 80 } -- (Review Focus 3) no tier to dare: no rows
			local THREE = { "Mid", "High", "Max" }
			local function openDare(team)
				lp:SetAttribute("InBattle", nil)
				KC.toClient("ArenaState", { Raid = { BossId = "frost_wyrm", Name = "Frost Wyrm", Active = false, FloorHiddenIn = 0, Fights = {}, Closed = {}, NextBossIn = 300 },
					Double = { Active = false }, Leaderboard = {} })
				KC.advance(0.3)
				KC.toClient("ProfileSync", snapshot(team))
				KC.advance(0.3)
				RG.OpenDare()
				KC.advance(1)
				local gui = pg():FindFirstChild("NimbusRaidGate")
				local win = gui and gui:FindFirstChild("Dare")
				return (win and shown(win) and RG.IsOpen()) and win or nil
			end
			local function openWin()
				local gui = pg():FindFirstChild("NimbusRaidGate")
				local win = gui and gui:FindFirstChild("Dare")
				return (win and shown(win) and RG.IsOpen()) and win or nil
			end
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 800, 360 } }) do
				at(size[1], size[2], true, function(sz)
					local dtag = "hc c52 dare A " .. sz .. " (Starter team)"
					local win = openDare(P4_STARTER)
					if T.check(win ~= nil, dtag .. ": (setup) the dare panel opens") then
						local okRows, how = rowsInside(win, THREE)
						T.check(okRows, dtag .. ": all three tier rows (Mid, High, Max) and their Dare blocks inside the panel's body (the Max row's foot on or above the body's)", how)
						local okDare, dhow = dareBlocks(win, THREE, 76.5, 44.5)
						T.check(okDare, dtag .. ": each Dare block is at least 77x45 screen px (whole px)", dhow)
					end
					pcall(RG.Close)
					KC.advance(0.6)
				end)
			end
			local same = {}
			for _, case in ipairs({ { 1280, 720, false, "Starter" }, { 844, 390, true, "Starter" }, { 390, 844, true, "Starter" }, { 844, 390, true, "Mid" },
				{ 667, 375, true, "Mid" }, { 640, 360, true, "Mid" }, { 780, 360, true, "Mid" }, { 800, 360, true, "Mid" },
				{ 640, 360, true, "Max" }, { 667, 375, true, "Max" }, { 844, 390, true, "Max" } }) do
				at(case[1], case[2], case[3], function(sz)
					local name = sz .. " " .. case[4]
					local win = openDare(case[4] == "Mid" and P4_MID or case[4] == "Max" and P4_MAX or P4_STARTER)
					if T.check(win ~= nil, "hc c52 dare A " .. name .. " team: (setup) the dare panel opens") then
						local lines = dareRects(name, win)
						T.check(#lines >= 20, "hc c52 dare A " .. name .. " team: (setup) the panel's parts are read", tostring(#lines))
						same[#same + 1] = { name = name, lines = lines }
					end
					pcall(RG.Close)
					KC.advance(0.6)
				end)
			end
			if dareRecordMode() then
				local all = {}
				for _, c in ipairs(same) do
					for _, line in ipairs(c.lines) do
						all[#all + 1] = line
					end
				end
				local okW, how = dareWriteScratch(all)
				T.check(false, "hc c52 dare A: " .. (okW and ("recorded to " .. how .. ", not compared") or how), fmt("%d lines", #all))
			else
				local want = dareReadLines(DARE_RECORD)
				if T.check(want ~= nil and #want > 0, "hc c52 dare A: (same as today) the base record " .. DARE_RECORD .. " exists", "taken on the lane's base by record mode, never by a check") then
					for _, c in ipairs(same) do
						local mine = {}
						for _, line in ipairs(want) do
							if line:sub(1, #c.name + 3) == c.name .. " | " then
								mine[#mine + 1] = line
							end
						end
						local okSame, how = sameRects(mine, c.lines)
						T.check(okSame, "hc c52 dare A " .. c.name .. " team: (same as today) every shown part of the dare panel where its rows fit as built is where it was on the base, with the same words", how)
					end
					-- (the pin can fail) the record's first case with one box moved 3 px reads as different
					local copy = {}
					for i, line in ipairs(same[1] and same[1].lines or {}) do
						local a, x, b = line:match("^(.- )(%-?%d+%.%d)(,.*)$")
						copy[i] = (i == 1 and a) and (a .. fmt("%.1f", tonumber(x) + 3) .. b) or line
					end
					T.check(#copy > 0 and not (sameRects(copy, same[1].lines)), "hc c52 dare A: (the pin can fail) a copy of a case with one box moved 3 px reads as different")
				end
			end
			-- 568x320 (not a gate size, decision 25): even tight rows do not fit; the rows scroll in the kit's wood-bar view
			at(568, 320, true, function(sz)
				local dtag = "hc c52 dare A " .. sz .. " (Starter team; not a gate size, decision 25)"
				local win = openDare(P4_STARTER)
				if T.check(win ~= nil, dtag .. ": (setup) the dare panel opens") then
					local content = find(win, "Content")
					local view = nil
					for _, d in ipairs(win:GetDescendants()) do
						if d:IsA("ScrollingFrame") and shown(d) and find(d, "Row_Mid") and find(d, "Row_High") and find(d, "Row_Max") then
							view = d
						end
					end
					T.check(view ~= nil and view:GetAttribute("SignBar") == true and view.ScrollingDirection == Enum.ScrollingDirection.Y and view.AutomaticCanvasSize == Enum.AutomaticSize.Y,
						dtag .. ": the three rows sit in one scrolling view with the kit's wood bar (SignKit.ScrollBar), scrolling down, its canvas as tall as its rows",
						view and fmt("bar %s, direction %s, canvas %s", tostring(view:GetAttribute("SignBar")), tostring(view.ScrollingDirection), tostring(view.AutomaticCanvasSize)) or "no scrolling view holds the three rows")
					if view then
						local vr = rect(view)
						local k = scaleOf(view)
						T.check(content ~= nil and inside(vr, rect(content)), dtag .. ": the view lies inside the panel's body", fmt("view %s, body %s", show(vr), content and show(rect(content)) or "-"))
						local whole, cut, last = {}, {}, nil
						for _, id in ipairs(THREE) do
							local rr = rect(find(view, "Row_" .. id))
							if inside(rr, vr) then
								whole[#whole + 1] = id
								last = rr
							elseif overlap(rr, vr) then
								cut[#cut + 1] = id .. " " .. show(rr)
							end
						end
						T.check(#whole >= 1 and #cut == 0 and last ~= nil and vr.B - last.B <= 4 * k + 0.5,
							dtag .. ": at rest the view shows whole rows only and ends after the last whole one (its 4 px lip room)",
							fmt("view %s; whole %s; cut %s; last row's foot %s", show(vr), table.concat(whole, ","), table.concat(cut, "; "), last and fmt("%.1f", last.B) or "-"))
						local okDare, dhow = dareBlocks(win, whole, 76.5, 44.5)
						T.check(#whole >= 1 and okDare, dtag .. ": each Dare block in view is at least 77x45 screen px", dhow)
						local mr = rect(find(view, "Row_Max"))
						T.check(mr.B - mr.Y <= vr.B - vr.Y + 0.5, dtag .. ": the Max row, scrolled to, fits the view whole", fmt("row %s, view %s", show(mr), show(vr)))
					end
				end
				pcall(RG.Close)
				KC.advance(0.6)
			end)
			-- the turn: 640x360 -> 844x390 (the panel left open) -> 640x360 (the panel left open)
			at(640, 360, true, function(tagA)
				local ttag = "hc c52 dare A turn " .. tagA .. " -> 844x390 -> " .. tagA .. " (Starter team)"
				local win = openDare(P4_STARTER)
				local freshA = win and dareRects("turn", win) or {}
				local turnedB, freshB, keptB = {}, {}, false
				at(844, 390, true, function()
					local w = openWin()
					if T.check(w ~= nil, ttag .. ": (setup) the panel is still open at 844x390") then
						turnedB = dareRects("turn", w)
						local maxRow = find(w, "Row_Max")
						KC.advance(1)
						keptB = maxRow ~= nil and find(w, "Row_Max") == maxRow
						pcall(RG.Close)
						KC.advance(0.6)
						local w2 = openDare(P4_STARTER)
						freshB = w2 and dareRects("turn", w2) or {}
					end
				end)
				local MC = client("Controllers/MovementController")
				if MC and type(MC._TouchButtons) == "function" then
					MC._TouchButtons(true)
				end
				KC.advance(1)
				local w3 = openWin()
				local backA, keptA = {}, false
				if T.check(w3 ~= nil, ttag .. ": (setup) the panel is still open after the turn back") then
					backA = dareRects("turn", w3)
					local maxRow = find(w3, "Row_Max")
					KC.advance(1)
					keptA = maxRow ~= nil and find(w3, "Row_Max") == maxRow
				end
				local okB, howB = sameRects(freshB, turnedB)
				T.check(okB, ttag .. ": turned to 844x390 with the panel open, every part lands where a fresh open at 844x390 puts it", howB)
				local okA, howA = sameRects(freshA, backA)
				T.check(okA, ttag .. ": turned back to " .. tagA .. " with the panel open, every part lands where the fresh open at " .. tagA .. " put it", howA)
				T.check(keptB and keptA, ttag .. ": after each turn the layout is decided once: the rows are not built again on the next ticks", fmt("844x390 %s, back %s", tostring(keptB), tostring(keptA)))
				pcall(RG.Close)
				KC.advance(0.6)
			end)
			-- (fix round 1, the review's minor) a screen turned, or a window made shorter, with the dare panel left open (no
			-- new open): whether the intro gives way is decided again, so a Starter team's three rows and their Dare buttons
			-- stay inside the panel's body. Red on 075f176f (decided only at the open: 1280x720 -> 1280x400 left the Max row
			-- 6.4 px past the body, 390x844 -> 844x390 its Dare button too); green on dab6f662 (no legend: its 386 design px fit).
			-- (Fable gate round 1, minor) After the turn exactly one legend row with its three words and icons, under the intro
			-- where one shows and above the rows, in the form its new width takes (was "at most one legend row": a panel that
			-- lost its legend on a turn passed); then the screen turns back (1280x400 -> 1280x720, 844x390 -> 390x844), the
			-- panel still open: the rows inside, the legend as before, and the intro line back where it showed at the open
			local STARTER = { "Starter", { ember_phoenix = 5, biscuit_bear = 3, sunbeam_bear = 1 }, { "Mid", "High", "Max" } }
			for _, turn in ipairs({ { { 1280, 720, false }, { 1280, 400, false } }, { { 390, 844, true }, { 844, 390, true } } }) do
				local a, b = turn[1], turn[2]
				at(a[1], a[2], a[3], function(tagA)
					lp:SetAttribute("InBattle", nil)
					KC.toClient("ArenaState", { Raid = { BossId = "frost_wyrm", Name = "Frost Wyrm", Active = false, FloorHiddenIn = 0, Fights = {}, Closed = {}, NextBossIn = 300 },
						Double = { Active = false }, Leaderboard = {} })
					KC.advance(0.3)
					KC.toClient("ProfileSync", snapshot(STARTER[2]))
					KC.advance(0.3)
					RG.OpenDare()
					KC.advance(1)
					local otag = fmt("hc c52 turn: the dare panel opened at %s (Starter team)", tagA)
					local winA = find(pg(), "Dare")
					local introAtOpen = nil
					if T.check(winA ~= nil and shown(winA) and RG.IsOpen(), otag .. ": (setup) the panel opens") then
						introAtOpen = dareLegend(otag, winA, MUTED, long, nil) ~= nil
						T.check(introAtOpen, otag .. ": the intro line shows at the open (the panel has the room for it here)")
					end
					local tagB = nil
					at(b[1], b[2], b[3], function(sz)
						tagB = sz
						local ttag = fmt("hc c52 turn %s -> %s, the dare panel left open (Starter team)", tagA, sz)
						local win = find(pg(), "Dare")
						if T.check(win ~= nil and shown(win) and RG.IsOpen(), ttag .. ": (setup) the panel is still open") then
							local okRows, how = rowsInside(win, STARTER[3])
							T.check(okRows, ttag .. ": the three tier rows and their Dare buttons stay inside the panel's body", how)
							dareLegend(ttag, win, MUTED, long, nil)
						end
					end)
					-- the turn back: the inner case put the first screen back (its touch keys too, as the outer case set them)
					local MC = a[3] and client("Controllers/MovementController") or nil
					if MC and type(MC._TouchButtons) == "function" then
						MC._TouchButtons(true)
					end
					KC.advance(1)
					local btag = fmt("hc c52 turn back %s -> %s, the dare panel left open (Starter team)", tostring(tagB), tagA)
					local win = find(pg(), "Dare")
					if T.check(win ~= nil and shown(win) and RG.IsOpen(), btag .. ": (setup) the panel is still open") then
						local okRows, how = rowsInside(win, STARTER[3])
						T.check(okRows, btag .. ": the three tier rows and their Dare buttons stay inside the panel's body", how)
						local intro = dareLegend(btag, win, MUTED, long, nil)
						T.check(introAtOpen == true and intro ~= nil and intro.Text == "Winning a dare pays that tier's rewards.",
							btag .. ": the intro line shows again, as it did at the open", intro and intro.Text or "none")
					end
					pcall(RG.Close)
					KC.advance(0.6)
				end)
			end
		end)
		T.check(ok, "hc c52: the cases ran", tostring(err))
		pcall(RG.Close)
		pcall(AC.Close)
		restoreMetrics()
		if saved then
			KC.toClient("ProfileSync", saved)
			KC.advance(0.3)
		end
		KC.flushErrors("hc_c52_tier_legend")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the hc-signs handover (PLAN.md section 4, lane hc-arena; section 13): the travel guide's chip at the gate
	------------------------------------------------------------------------------------------------------------------
	-- hc_guide_here_words (fix round 1): at the Storm Altar gate the travel guide's chip reads "You're here" over the
	-- words for using the gate's prompt. On touch the bare "tap" named nothing (the PC line names its key, "press E"), so
	-- the line names the prompt's action, as the touch prompt card shows it under its TAP cap: "tap Enter" (the gate's
	-- AltarGatePrompt, ActionText "Enter": GateService PROMPTS). Keyboard "press E" and gamepad "press X" do not change.
	-- Both lines whole at real widths, and on touch the second line no wider than "You're here", so the ticket stays as
	-- wide as before (its width is the wider line's). Red on dab6f662 and 075f176f (touch: "tap")
	S.hc_guide_here_words = guarded("hc_guide_here_words", function()
		local TC = client("Controllers/TutorialController")
		local Config = shared("Config")
		local Theme = shared("Theme")
		local Guide = TC and TC.Guide
		if not T.check(type(Guide) == "table" and type(Guide.Start) == "function" and type(Guide.Stop) == "function" and Config ~= nil and type(Config.Lobby) == "table"
			and Theme ~= nil and type(TC.Metrics) == "table" and KC ~= nil and type(KC.root) == "function" and KC.root() ~= nil,
			"hc guide: (setup) TutorialController.Guide, Config.Lobby, Theme, the guide's Metrics hook and my root load") then
			return
		end
		local origin = Config.Lobby.Origin
		-- (the client world has no server lobby) the Altar gate as the lobby replicates it: NimbusLobby > its prompt part >
		-- ProximityPrompt "AltarGatePrompt", 'Enter' (travel_shows_way's and dump_gui's startTravel's stand-in)
		local lobby = workspace:FindFirstChild("NimbusLobby")
		local madeLobby = lobby == nil
		if madeLobby then
			lobby = Instance.new("Model")
			lobby.Name = "NimbusLobby"
			lobby.Parent = workspace
		end
		local gatePart = Instance.new("Part")
		gatePart.Name = "AltarGatePromptPart"
		gatePart.Anchored = true
		gatePart.Size = Vector3.new(4, 4, 4)
		gatePart.CFrame = CFrame.new(origin + Vector3.new(60, 4, 100))
		gatePart.Parent = lobby
		local gatePrompt = Instance.new("ProximityPrompt")
		gatePrompt.Name = "AltarGatePrompt"
		gatePrompt.ActionText = "Enter"
		gatePrompt.ObjectText = "Storm Altar"
		gatePrompt.Parent = gatePart
		local padWas = UIS.GamepadEnabled
		local rootWas = KC.root().CFrame
		local restoreMeasure = tutorialMetrics(TC)
		-- the chip's two lines (Place over Info) as shown
		local function chipLines()
			local g = pg():FindFirstChild("NimbusGuide")
			local chip = g and g.Enabled and g:FindFirstChild("Chip", true)
			if not (chip and chip.Visible) then
				return nil, nil, nil
			end
			return chip:FindFirstChild("Place", true), chip:FindFirstChild("Info", true), chip
		end
		local ok, err = pcall(function()
			-- { w, h, touch, gamepad, the words }: a PC (its one-line bar), a gamepad, and touch at the plan's five chip sizes
			-- (two landscape phones: the ticket in the top band; three portrait ones: the ticket on the vitals stack)
			local CASES = {
				{ 1280, 720, false, false, "press E" },
				{ 1280, 720, false, true, "press X" },
				{ 844, 390, true, false, "tap Enter" },
				{ 640, 360, true, false, "tap Enter" },
				{ 390, 844, true, false, "tap Enter" },
				{ 360, 640, true, false, "tap Enter" },
				{ 1024, 768, true, false, "tap Enter" },
			}
			for _, case in ipairs(CASES) do
				at(case[1], case[2], case[3], function(sz)
					local device = case[3] and "touch" or (case[4] and "gamepad" or "keyboard")
					local tag = fmt("hc guide %s %s", sz, device)
					if case[4] then
						UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = false, false, true
					else
						UIS.GamepadEnabled = false
					end
					KC.advance(0.3)
					-- at the gate, the guide started there (dump_gui's guidechip:here): the "You're here" phase at once
					Mock.Teleport(lp, CFrame.new(gatePart.Position + Vector3.new(0, 0, 4)))
					KC.advance(0.3)
					local started = Guide.Start("StormAltar")
					KC.advance(0.6)
					local place, info = chipLines()
					if T.check(started == true and Guide.Phase and Guide.Phase() == "Here" and place ~= nil and info ~= nil, tag .. ": (setup) at the gate the chip shows its 'You're here' phase",
						fmt("started %s, phase %s", tostring(started), tostring(Guide.Phase and Guide.Phase()))) then
						T.check(place.Text == "You're here" and info.Text == case[5], tag .. ": the chip reads 'You're here' / '" .. case[5] .. "'",
							fmt("'%s' / '%s'", tostring(place.Text), tostring(info.Text)))
						for _, l in ipairs({ place, info }) do
							local okW, how = whole(l)
							T.check(okW, tag .. ": '" .. tostring(l.Text) .. "' reads whole", how)
						end
						if case[3] then
							local k = scaleOf(info)
							local iw = SmokeCommon.RealWidth(tostring(info.Text), info.TextSize * k, info.Font, true) or 0
							local nw = SmokeCommon.RealWidth(tostring(place.Text), place.TextSize * scaleOf(place), place.Font, true) or 0
							T.check(iw > 0 and iw <= nw, tag .. ": the second line is no wider than 'You're here' (the ticket keeps its width: the wider line sets it)",
								fmt("'%s' %.1f px, 'You're here' %.1f px", tostring(info.Text), iw, nw))
						end
					end
					pcall(Guide.Stop)
					KC.advance(0.5)
					UIS.GamepadEnabled = false
				end)
			end
		end)
		T.check(ok, "hc guide: the cases ran", tostring(err))
		pcall(Guide.Stop)
		restoreMeasure()
		UIS.GamepadEnabled = padWas
		gatePart:Destroy()
		if madeLobby then
			lobby:Destroy()
		end
		Mock.Teleport(lp, rootWas)
		KC.advance(0.5)
		KC.flushErrors("hc_guide_here_words")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
