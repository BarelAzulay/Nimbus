-- tools/fixtures/c16_recommended.lua: WRITTEN BY tools/sim_battle.lua's opt-in ladder mode (SIM_BATTLE="ladder ..."); never by hand.
-- held-calls PLAN.md section 4, C16 step 1: per fight tier the candidate "Recommended power" N of each goal the owner's
-- question Q4 offers, the rung it was measured on and the seeds. Goal A = a full party of eight wins at least 70% on
-- every boss; goal B = three teams win at least half on every boss (false = no RUNG OF THE LADDER meets it; Closest
-- says how far the best rung is; Confirmed = the levels that were run with Seeds, highest first: the other levels of
-- the tier were not; EveryLevelFrom / To: every level in that range was run with Seeds and none met the goal).
-- N = the rung's BattleCatalog.TeamPower rounded UP to two significant digits. Wins are out of
-- Seeds fights (seeds 1..Seeds of SIM.raidCell) in a group of Players. Bottom = the picked rung is the tier's bottom;
-- SweepAllMeet = every rung of the sweep meets the goal (with Bottom: for the reference species N is the tier's floor,
-- not a threshold); SweepChecked = the sweep rungs that were under a full score with the sweep's seeds and were run
-- with Seeds before that was said.
-- THE RUNGS HOLD THE SPECIES FIXED (the tier's reference team, only Level moved), so N is a number for those species.
-- GameTeams = the game's own teams of the tier (SIM.Stages in the fight tier of their highest pet; Kind "bottom" =
-- SIM.RaidBottom): their power and, per goal, the wins in that goal's group size. On a goal: GameTeamsHold = false
-- when a game team AT OR ABOVE N fails it (GameTeamsFail names them; GameTeamsAtOrAbove = how many were at or above
-- N, 0 = N was not tried on a game team). On a goal that is false: Closest.<goal>.GameTeamsMeet = the game teams that
-- DO meet it. ASK SIM.ladderNHolds(fixture, tier, goal) BEFORE TAKING AN N (hc_c16_recommended must): an N whose
-- GameTeamsHold is false is not a power at which the group the words name wins.
-- Fights: three recorded fights for the drift
-- pin, one a group size (SIM.ladderFight(Boss, Tier, Players, Seed, SIM.ladderTeam(Tier, Top)) -> Won, Seconds). The
-- proof itself is the ladder's table (C16_recommended_table.txt) and its stamped log. A balance change: run the ladder again.
-- This file's cells: fought in the run that wrote it: 644; cells read from the log: 0 (a log line is read only
-- under the same tier numbers, BossRules and boss numbers; after any other balance change delete the log first).
return {
	Command = "ladder out=../../../.superpowers/held-calls/evidence/hc-arena",
	Step = 4,
	Seeds = { Alone = 24, Three = 24, Eight = 12, Confirm = 48, First = 1 },
	Cells = { Fought = 644, FromLog = 0 },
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
				GameTeamsHold = false, GameTeamsAtOrAbove = 3, GameTeamsFail = { "S4", "S5" },
				Bottom = true, SweepAllMeet = true,
				SweepChecked = {
					{ Top = 14, Levels = { 14, 13, 12 }, Power = 190, Players = 8, Seeds = 48, WorstPct = 93, WorstBoss = "lava_golem", Wins = { storm_titan = 48, lava_golem = 45, frost_wyrm = 48, shadow_hydra = 48 } },
					{ Top = 10, Levels = { 10, 9, 8 }, Power = 132, Players = 8, Seeds = 48, WorstPct = 93, WorstBoss = "lava_golem", Wins = { storm_titan = 48, lava_golem = 45, frost_wyrm = 48, shadow_hydra = 48 } },
					{ Top = 2, Levels = { 2, 1, 1 }, Power = 60, Players = 8, Seeds = 48, WorstPct = 95, WorstBoss = "lava_golem", Wins = { storm_titan = 48, lava_golem = 46, frost_wyrm = 48, shadow_hydra = 48 } },
				},
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 1, Levels = { 1, 1, 1 }, Power = 55, Players = 3, Seeds = 48, WorstPct = 39, WorstBoss = "storm_titan", Wins = { storm_titan = 19, lava_golem = 28, frost_wyrm = 31, shadow_hydra = 40 }, Confirmed = { 19, 1 }, GameTeamsMeet = {  } },
			},
			GameTeams = {
				{ Id = "S1", Name = "Day 1", Kind = "stage", AlsoBottom = true, Power = 20, Pets = "mallow_kitten L1, puddle_frog L1, pebble_pup L1",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "lava_golem", Wins = { storm_titan = 1, lava_golem = 0, frost_wyrm = 0, shadow_hydra = 0 } },
				},
				{ Id = "S2", Name = "First week", Kind = "stage", AlsoBottom = false, Power = 30, Pets = "mallow_kitten L4, biscuit_bear L3, maple_fox L3",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 4, WorstBoss = "lava_golem", Wins = { storm_titan = 25, lava_golem = 2, frost_wyrm = 33, shadow_hydra = 3 } },
				},
				{ Id = "S3", Name = "Early", Kind = "stage", AlsoBottom = false, Power = 50, Pets = "maple_fox L6, bubble_axolotl L5, storm_tabby L4",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 97, WorstBoss = "storm_titan", Wins = { storm_titan = 47, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 20, WorstBoss = "storm_titan", Wins = { storm_titan = 10, lava_golem = 31, frost_wyrm = 39, shadow_hydra = 26 } },
				},
				{ Id = "S4", Name = "Early+", Kind = "stage", AlsoBottom = false, Power = 73, Pets = "storm_tabby L8, frostling_penguin L7, bamboo_panda L8",
					A = { Players = 8, Seeds = 48, Meets = false, WorstPct = 43, WorstBoss = "frost_wyrm", Wins = { storm_titan = 35, lava_golem = 27, frost_wyrm = 21, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "lava_golem", Wins = { storm_titan = 2, lava_golem = 0, frost_wyrm = 0, shadow_hydra = 2 } },
				},
				{ Id = "S5", Name = "Mid", Kind = "stage", AlsoBottom = false, Power = 150, Pets = "aurora_fox L12, storm_tabby L14, frostling_penguin L12",
					A = { Players = 8, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "lava_golem", Wins = { storm_titan = 28, lava_golem = 0, frost_wyrm = 20, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "storm_titan", Wins = { storm_titan = 0, lava_golem = 0, frost_wyrm = 0, shadow_hydra = 0 } },
				},
				{ Id = "S6", Name = "Mid+", Kind = "stage", AlsoBottom = false, Power = 251, Pets = "aurora_fox L18, moonlit_owl L16, ember_phoenix L12",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 75, WorstBoss = "lava_golem", Wins = { storm_titan = 48, lava_golem = 36, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "shadow_hydra", Wins = { storm_titan = 3, lava_golem = 1, frost_wyrm = 6, shadow_hydra = 0 } },
				},
			},
		},
		Mid = {
			Level = { 20, 49 },
			Reference = { Top = 47, Levels = { 47, 46, 45 }, Power = 3259 },
			A = {
				N = 570, Top = 20, Levels = { 20, 20, 20 }, Power = 565, Players = 8, Seeds = 48, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 },
				GameTeamsHold = true, GameTeamsAtOrAbove = 2, GameTeamsFail = {  },
				Bottom = true, SweepAllMeet = true,
				SweepChecked = {},
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 20, Levels = { 20, 20, 20 }, Power = 565, Players = 3, Seeds = 48, WorstPct = 43, WorstBoss = "frost_wyrm", Wins = { storm_titan = 33, lava_golem = 28, frost_wyrm = 21, shadow_hydra = 29 }, EveryLevelFrom = 20, EveryLevelTo = 49, Confirmed = { 49, 48, 47, 46, 45, 44, 43, 42, 41, 40, 39, 38, 37, 36, 35, 34, 33, 32, 31, 30, 29, 28, 27, 26, 25, 24, 23, 22, 21, 20 }, GameTeamsMeet = { "S8" } },
			},
			GameTeams = {
				{ Id = "S7", Name = "Prestige 1", Kind = "stage", AlsoBottom = false, Power = 505, Pets = "ember_phoenix L24, twilight_dragon L22, aurora_fox L20 Golden",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 6, WorstBoss = "lava_golem", Wins = { storm_titan = 11, lava_golem = 3, frost_wyrm = 9, shadow_hydra = 10 } },
				},
				{ Id = "S8", Name = "Prestige 2", Kind = "stage", AlsoBottom = false, Power = 747, Pets = "cloudy_dragon L25, twilight_dragon L28, ember_phoenix L26 Golden",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = true, WorstPct = 52, WorstBoss = "frost_wyrm", Wins = { storm_titan = 30, lava_golem = 39, frost_wyrm = 25, shadow_hydra = 43 } },
				},
				{ Id = "S9", Name = "Endgame", Kind = "stage", AlsoBottom = false, Power = 2727, Pets = "cloudy_dragon L40 Golden, stormfang L35, eclipse_dragon L35",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "frost_wyrm", Wins = { storm_titan = 25, lava_golem = 33, frost_wyrm = 0, shadow_hydra = 28 } },
				},
				{ Id = "Bottom", Name = "bottom edge", Kind = "bottom", AlsoBottom = false, Power = 172, Pets = "mallow_kitten L20 stage 1, puddle_frog L20 stage 1, pebble_pup L20 stage 1",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 97, WorstBoss = "frost_wyrm", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 47, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "storm_titan", Wins = { storm_titan = 0, lava_golem = 0, frost_wyrm = 0, shadow_hydra = 0 } },
				},
			},
		},
		High = {
			Level = { 50, 79 },
			Reference = { Top = 77, Levels = { 77, 76, 75 }, Power = 28357 },
			A = {
				N = 9400, Top = 50, Levels = { 50, 50, 50 }, Power = 9395, Players = 8, Seeds = 48, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 },
				GameTeamsHold = true, GameTeamsAtOrAbove = 1, GameTeamsFail = {  },
				Bottom = true, SweepAllMeet = true,
				SweepChecked = {},
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 69, Levels = { 69, 68, 67 }, Power = 21117, Players = 3, Seeds = 48, WorstPct = 31, WorstBoss = "storm_titan", Wins = { storm_titan = 15, lava_golem = 18, frost_wyrm = 16, shadow_hydra = 20 }, Confirmed = { 79, 69 }, GameTeamsMeet = { "Bottom" } },
			},
			GameTeams = {
				{ Id = "S10", Name = "Maxed", Kind = "stage", AlsoBottom = false, Power = 13801, Pets = "stormfang L50 Rainbow, cloudy_dragon L45 Rainbow, eclipse_dragon L50 Rainbow",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 4, WorstBoss = "lava_golem", Wins = { storm_titan = 8, lava_golem = 2, frost_wyrm = 2, shadow_hydra = 6 } },
				},
				{ Id = "Bottom", Name = "bottom edge", Kind = "bottom", AlsoBottom = false, Power = 4505, Pets = "ember_phoenix L50 stage 2, twilight_dragon L50 stage 2, sunbeam_bear L50 stage 2",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 100, WorstBoss = "storm_titan", Wins = { storm_titan = 48, lava_golem = 48, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = true, WorstPct = 83, WorstBoss = "lava_golem", Wins = { storm_titan = 47, lava_golem = 40, frost_wyrm = 48, shadow_hydra = 46 } },
				},
			},
		},
		Max = {
			Level = { 80, 100 },
			Reference = { Top = 100, Levels = { 100, 100, 100 }, Power = 283928 },
			A = {
				N = 160000, Top = 80, Levels = { 80, 80, 80 }, Power = 153845, Players = 8, Seeds = 48, WorstPct = 95, WorstBoss = "storm_titan", Wins = { storm_titan = 46, lava_golem = 47, frost_wyrm = 48, shadow_hydra = 48 },
				GameTeamsHold = true, GameTeamsAtOrAbove = 0, GameTeamsFail = {  },
				Bottom = true, SweepAllMeet = true,
				SweepChecked = {},
				Under = false,
				Holes = {},
			},
			B = false,
			Closest = {
				B = { Top = 100, Levels = { 100, 100, 100 }, Power = 283928, Players = 3, Seeds = 48, WorstPct = 31, WorstBoss = "storm_titan", Wins = { storm_titan = 15, lava_golem = 16, frost_wyrm = 23, shadow_hydra = 22 }, Confirmed = { 100 }, GameTeamsMeet = {  } },
			},
			GameTeams = {
				{ Id = "Bottom", Name = "bottom edge", Kind = "bottom", AlsoBottom = false, Power = 37321, Pets = "stormfang L80 stage 2, eclipse_dragon L80 stage 2, obsidian_phoenix L80 stage 2",
					A = { Players = 8, Seeds = 48, Meets = true, WorstPct = 85, WorstBoss = "lava_golem", Wins = { storm_titan = 46, lava_golem = 41, frost_wyrm = 48, shadow_hydra = 48 } },
					B = { Players = 3, Seeds = 48, Meets = false, WorstPct = 0, WorstBoss = "storm_titan", Wins = { storm_titan = 0, lava_golem = 0, frost_wyrm = 1, shadow_hydra = 0 } },
				},
			},
		},
	},
	Fights = {
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 1, Boss = "storm_titan", Seed = 1, Won = false, Seconds = 290.2 },
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 3, Boss = "lava_golem", Seed = 2, Won = false, Seconds = 266.7 },
		{ Tier = "Starter", Top = 1, Levels = { 1, 1, 1 }, Players = 8, Boss = "frost_wyrm", Seed = 3, Won = true, Seconds = 204.7 },
	},
}
