-- tools/fixtures/c16_recommended.lua: WRITTEN BY tools/sim_battle.lua's opt-in ladder mode (SIM_BATTLE="ladder ..."); never by hand.
-- held-calls PLAN.md section 4, C16 step 1: per fight tier the candidate "Recommended power" N of each goal the owner's
-- question Q4 offers, the rung it was measured on and the seeds. Goal A = a full party of eight wins at least 70% on
-- every boss; goal B = three teams win at least half on every boss (false = no rung inside the tier; Closest says how
-- far the best rung is; EveryLevelFrom / To: every level in that range was run with Seeds and none met the goal).
-- N = the rung's BattleCatalog.TeamPower rounded UP to two significant digits. Wins are out of
-- Seeds fights (seeds 1..Seeds of SIM.raidCell) in a group of Players. Bottom = the picked rung is the tier's bottom;
-- SweepAllMeet = every rung of the sweep meets the goal (with Bottom: N is the tier's floor, not a threshold: the
-- ladder found no level inside the tier under which the group fails). Fights: three recorded fights for the drift
-- pin, one a group size (SIM.ladderFight(Boss, Tier, Players, Seed, SIM.ladderTeam(Tier, Top)) -> Won, Seconds). The
-- proof itself is the ladder's table (C16_recommended_table.txt) and its stamped log. A balance change: run the ladder again.
return {
	Command = "ladder out=../../../.superpowers/held-calls/evidence/hc-arena",
	Step = 4,
	Seeds = { Alone = 24, Three = 24, Eight = 12, Confirm = 48, First = 1 },
	Bosses = { "storm_titan", "lava_golem", "frost_wyrm", "shadow_hydra" },
	Goals = {
		A = { Players = 8, Pct = 70 },
		B = { Players = 3, Pct = 50 },
	},
	TierOrder = { "Starter", "Mid", "High", "Max" },
	Tiers = {
		Starter = {
			Level = { 1, 19 },
			Reference = { Top = 18, Levels = { 18, 17, 16 }, Power = 267 },
			A = {
				N = 55, Top = 1, Levels = { 1, 1, 1 }, Power = 55, Players = 8, Seeds = 48, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 },
				Bottom = true, SweepAllMeet = true,
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 1, Levels = { 1, 1, 1 }, Power = 55, Players = 3, Seeds = 48, WorstPct = 39, WorstBoss = "storm_titan", Wins = { storm_titan = 19, lava_golem = 28, frost_wyrm = 31, shadow_hydra = 40 } },
			},
		},
		Mid = {
			Level = { 20, 49 },
			Reference = { Top = 47, Levels = { 47, 46, 45 }, Power = 3259 },
			A = {
				N = 570, Top = 20, Levels = { 20, 20, 20 }, Power = 565, Players = 8, Seeds = 48, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 },
				Bottom = true, SweepAllMeet = true,
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 20, Levels = { 20, 20, 20 }, Power = 565, Players = 3, Seeds = 48, WorstPct = 43, WorstBoss = "frost_wyrm", Wins = { storm_titan = 33, lava_golem = 28, frost_wyrm = 21, shadow_hydra = 29 }, EveryLevelFrom = 20, EveryLevelTo = 49 },
			},
		},
		High = {
			Level = { 50, 79 },
			Reference = { Top = 77, Levels = { 77, 76, 75 }, Power = 28357 },
			A = {
				N = 9400, Top = 50, Levels = { 50, 50, 50 }, Power = 9395, Players = 8, Seeds = 48, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 },
				Bottom = true, SweepAllMeet = true,
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 69, Levels = { 69, 68, 67 }, Power = 21117, Players = 3, Seeds = 48, WorstPct = 31, WorstBoss = "storm_titan", Wins = { storm_titan = 15, lava_golem = 18, frost_wyrm = 16, shadow_hydra = 20 } },
			},
		},
		Max = {
			Level = { 80, 100 },
			Reference = { Top = 100, Levels = { 100, 100, 100 }, Power = 283928 },
			A = {
				N = 160000, Top = 80, Levels = { 80, 80, 80 }, Power = 153845, Players = 8, Seeds = 48, WorstPct = 95, WorstBoss = "storm_titan", Wins = { storm_titan = 46, lava_golem = 47, frost_wyrm = 48, shadow_hydra = 48 },
				Bottom = true, SweepAllMeet = true,
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 100, Levels = { 100, 100, 100 }, Power = 283928, Players = 3, Seeds = 48, WorstPct = 31, WorstBoss = "storm_titan", Wins = { storm_titan = 15, lava_golem = 16, frost_wyrm = 23, shadow_hydra = 22 } },
			},
		},
	},
	Fights = {
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 1, Boss = "storm_titan", Seed = 1, Won = false, Seconds = 290.2 },
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 3, Boss = "lava_golem", Seed = 2, Won = false, Seconds = 266.7 },
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 8, Boss = "frost_wyrm", Seed = 3, Won = true, Seconds = 204.7 },
	},
}
