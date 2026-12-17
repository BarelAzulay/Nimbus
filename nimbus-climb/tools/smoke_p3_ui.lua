-- smoke_p3_ui.lua: Phase 3 UI (ARCHITECTURE_V3.md "Phase 3 build contract": "ArenaController + Team screen (ui)" and the
-- "Interfaces between the Phase 3 modules"): the Team window + trophies of client/Controllers/MenuController.lua, the
-- Trial window / Arena panel / side cards of client/Controllers/ArenaController.lua, tutorial chapter 3
-- (shared/TutorialSteps.lua, server/Services/TutorialService.lua) and the battle tips of shared/NpcDialog.lua. Loaded by
-- tools/smoke.py in BOTH worlds; ARGS.context picks the half:
--   (Phase 5, owner tutorial W4: step 17 "trial" became "dungeon", DungeonRoom (team balance), the Dungeon gate's pad; the Arena step
--   points at the Gate Court's Arena gate; the NPC needles follow the Phase 5 lines: DASH instead of RETREAT, the Dungeon)
--   p3ui_content        (server, content) chapter 3 is appended after the home chapter (arena, team, dungeon, raid; chapter
--                       3 up to ChapterStart[4] - 1, the raid step ends it, known CompleteOn, Arena targets with a Place, short texts, no
--                       placeholder left); NPC tips: every NPC keeps 3-5 lines that fit the dialog, and the battle
--                       controls (Sparky Fox), Boss Raids at the main entrance (Captain Penguin; bug batch 6), the Trial Portal,
--                       battle teams and trophies (Coach Corgi), elements and synergy in battle (Professor Axolotl) are
--                       explained with the numbers of BattleCatalog
--   p3ui_tutorial       (server, booted) a player who finished the home chapter resumes at "arena": the arrow points at
--                       the arena's forum (ArenaInfo.Spawn); walking in -> "team" (the Pets menu tile); a battle team ->
--                       "trial" (the arrow at the Trial Portal, none while fighting); Trial 1 cleared -> "raid" (the arrow at
--                       the boss gate, the hint says walk through it); somebody else's fight changes nothing; walking through the
--                       gate ends the chapter: on to chapter 4 (Phase 4), the token reward paid once; a BattleEnded trial win
--                       completes "trial" by itself
--   client_p3ui         (client) the team in the Pets window (Open("Team"), team balance): slots (name, level, power), three of
--                       them before and after Prestige 1, the team power and what it is made of, the cards (every owned copy,
--                       busy ones labelled); remove / add / swap
--                       send BattleRequest TeamSet (preset, keys) after a short pause, Use Team N sends TeamSelect, a full
--                       team or a busy pet sends nothing; the Stats window's battle record; ArenaController: OpenPanel /
--                       prompts (OpenPanel + OpenPanelTab / RingIndex) open the Trial window (30 levels: cleared checks,
--                       locks, BOSS tags; START only for an open level: BattleRequest Trial) and the Arena panel (Duels:
--                       Queue / Challenge; Raid: no Join, my tier; Leaders: ArenaState.Leaderboard with the player's row), one
--                       window at a time with the menu; side cards: a duel invite (Accept -> ChallengeReply), the queue
--                       (Leave -> Unqueue), no raid card, the Double Rewards countdown; hidden while
--                       fighting; every text >= 18 design px; no script errors
--   client_p3ui_mobile  (phone 390x844) the Pets window, the Trial window and the Arena tabs keep every text >= 14 px;
--                       (844x390) the seven-tile menu stays two labelled columns above the thumbstick
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"

-- this file's folder ("tools/") from the chunk name smoke.py gives it ("=tools/smoke_p3_ui.lua")
local HERE = (debug.getinfo(1, "S").source or ""):match("^=(.*)smoke_p3_ui%.lua$") or ""

-- a source file of the project as text (nil when it cannot be read)
local function sourceOf(key)
	local rel = "src/" .. key .. ".lua"
	for _, path in ipairs({ rel, HERE .. "../" .. rel, "../" .. rel }) do
		local fh = io.open(path, "r")
		if fh then
			local src = fh:read("*a")
			fh:close()
			return src
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local advance, config, mod, waitFor = K.advance, K.config, K.mod, K.waitFor

	local function requireAt(key)
		local inst = K.moduleInstance(key)
		if not inst then
			return nil
		end
		local ok, result = pcall(require, inst)
		if ok and type(result) == "table" then
			return result
		end
		return nil
	end

	------------------------------------------------------------------------------------------------
	-- p3ui_content
	------------------------------------------------------------------------------------------------
	S.p3ui_content = guarded("p3ui_content", function()
		local Steps = requireAt("shared/TutorialSteps")
		local ND = requireAt("shared/NpcDialog")
		local BC = requireAt("shared/BattleCatalog")
		local Config = config()
		if not T.check(type(Steps) == "table" and type(Steps.Steps) == "table" and type(ND) == "table", "p3ui: TutorialSteps and NpcDialog load") then
			return
		end
		-- chapter 3
		local start = Steps.ChapterStart and Steps.ChapterStart[3]
		local home = Steps.ChapterStart and Steps.ChapterStart[2]
		if not T.check(type(start) == "number" and type(home) == "number" and start > home, "p3ui: chapter 3 (pet battles) is appended after the home chapter", tostring(start)) then
			return
		end
		-- (Phase 4 appends chapter 4 after chapter 3: it ends at ChapterStart[4] - 1; smoke_p4_ui checks chapter 4)
		local last = (Steps.ChapterStart[4] and Steps.ChapterStart[4] - 1) or #Steps.Steps
		local ids = {}
		for i = start, last do
			ids[#ids + 1] = Steps.Steps[i].Id
		end
		T.eq(table.concat(ids, ","), "arena,team,dungeon,raid", "p3ui: chapter 3 = go to the Arena, set your team, clear Dungeon floor 1, see a Boss Raid")
		local byId = {}
		for _, step in ipairs(Steps.Steps) do
			byId[step.Id] = step
		end
		local bad = {}
		local placed = { Gate = true, Dungeon = true, BossGate = true }
		for i = start, last do
			local step = Steps.Steps[i]
			if step.Chapter ~= 3 then
				bad[#bad + 1] = step.Id .. " chapter " .. tostring(step.Chapter)
			end
			if type(step.Text) ~= "string" or #step.Text < 20 or #step.Text > 200 or step.Text:find("[<>&]") then
				bad[#bad + 1] = step.Id .. " text"
			end
			if type(step.Title) ~= "string" or step.Title == "" or type(step.Hint) ~= "string" then
				bad[#bad + 1] = step.Id .. " title / hint"
			end
			local t = step.Target
			if t and t.Kind == "Arena" and not placed[t.Place] then
				bad[#bad + 1] = step.Id .. " arena target without a Place"
			end
		end
		T.check(#bad == 0, "p3ui: every chapter 3 step has chapter 3, a title, a hint and a short plain text", table.concat(bad, "; "))
		T.check(byId.arena and byId.arena.CompleteOn == "ArenaReached" and byId.arena.Target and byId.arena.Target.Kind == "Arena"
			and byId.arena.Target.Place == "Gate", "p3ui: 'arena' points at the arena (Place Gate) and completes on ArenaReached")
		T.check(byId.team and byId.team.CompleteOn == "TeamSet" and byId.team.Target and byId.team.Target.Kind == "Menu" and byId.team.Target.Id == "Pets",
			"p3ui: 'team' rings the Pets menu tile (HUD cleanup: Pets > Team) and completes on TeamSet")
		T.check(byId.trial == nil and byId.dungeon and byId.dungeon.CompleteOn == "DungeonRoom" and byId.dungeon.Target
			and byId.dungeon.Target.Place == "Dungeon" and Steps.IndexOf.dungeon == 17,
			"p3ui: step 17 'trial' became 'dungeon': the Dungeon portal, completes on DungeonRoom")
		-- (bug batch 2 #24: informational; boss raids: the boss is always there. held-calls C16, the owner's answer Q4: the
		-- step only shows the gate: beside it (RaidGateSeen) or "Got it!" completes it, and the card no longer sends a new team in)
		T.check(byId.raid and byId.raid.CompleteOn == "RaidGateSeen" and byId.raid.AlsoNext == true and byId.raid.ChapterEnd == true and byId.raid.Target and byId.raid.Target.Place == "BossGate"
			and tostring(byId.raid.Text):find("always waits behind this iron gate", 1, true) ~= nil and not tostring(byId.raid.Text):find("back gate", 1, true) and not tostring(byId.raid.Text):find("{", 1, true),
			"p3ui: 'raid' ends the chapter (ChapterEnd), points at the boss gate, completes beside the gate or on Next and says the boss always waits")
		T.check(#tostring(byId.raid.Text) >= 97 and #tostring(byId.raid.Text) <= 125, "p3ui: the raid step's text is 97-125 bytes", tostring(#tostring(byId.raid.Text)))
		local ends = 0
		for i = start, last do
			if Steps.Steps[i].ChapterEnd then
				ends = ends + 1
			end
		end
		T.eq(ends, 1, "p3ui: chapter 3 has exactly one ChapterEnd step")
		local src = sourceOf("server/Services/TutorialService")
		if type(src) == "string" then
			for _, kind in ipairs({ "ArenaReached", "TeamSet", "DungeonRoom", "RaidGate", "RaidGateSeen", "RaidSeen", "RaidFloor" }) do
				T.check(src:find(kind .. " = true", 1, true) ~= nil, "p3ui: TutorialService knows CompleteOn " .. kind)
			end
		end

		-- NPC tips
		T.eq(#ND.Npcs, 6, "p3ui: still six NPCs")
		local long, counts, all = {}, {}, {}
		for _, npc in ipairs(ND.Npcs) do
			local n = #(npc.Lines or {})
			if n < 3 or n > 5 then
				counts[#counts + 1] = npc.Id .. "=" .. n
			end
			for i, line in ipairs(npc.Lines or {}) do
				if #line > 125 or line:find("[<>&]") then
					long[#long + 1] = npc.Id .. "#" .. i .. " (" .. #line .. ")"
				end
				all[npc.Id] = (all[npc.Id] or "") .. " " .. line
			end
		end
		T.check(#counts == 0, "p3ui: every NPC keeps 3-5 lines", table.concat(counts, ", "))
		T.check(#long == 0, "p3ui: every NPC line fits the dialog (<= 125 bytes, no rich-text characters)", table.concat(long, ", "))
		local function says(id, ...)
			local text = all[id] or ""
			for _, needle in ipairs({ ... }) do
				if not text:find(needle, 1, true) then
					return false
				end
			end
			return true
		end
		local floors = BC and BC.Dungeon and BC.Dungeon.Floors or 12
		local win = BC and BC.Trophies and BC.Trophies.Win or 20
		T.check(says("sparky_fox", "SWITCH TARGET", "ELEMENT", "SPECIAL", "DASH", "F = ", "E = ", "Q = ") and not says("sparky_fox", "RETREAT"),
			"p3ui: Sparky Fox explains the battle keys (F SWITCH TARGET, E ELEMENT, Q SPECIAL, DASH; no RETREAT)")
		T.check(says("captain_penguin", "always waits by the colosseum's main entrance", "DASH") and not says("captain_penguin", "RETREAT", "minutes in the arena") and not says("captain_penguin", "back gate"),
			"p3ui: Captain Penguin explains the boss by the main entrance (bug batch 6; no schedule) and dashing out of telegraphs")
		T.check(type(ND.Get) == "function" and ND.Get("captain_penguin") and table.concat(ND.Get("captain_penguin").Keywords or {}, ","):find("Boss Raid", 1, true) ~= nil,
			"p3ui: Captain Penguin's keywords keep 'Boss Raid'")
		T.check(says("coach_corgi", "Dungeon", tostring(floors) .. " floors", "Open Pets", "+" .. tostring(win) .. " trophies", "fighter", "two helpers"),
			"p3ui: Coach Corgi explains the Dungeon (" .. tostring(floors) .. " floors), the team of a fighter + 2 helpers and trophies (+" .. tostring(win) .. ")")
		local strong = Config.Elements and Config.Elements.StrongMultiplier or 1.5
		T.check(says("professor_axolotl", "battles", "x" .. tostring(strong), "Power"), "p3ui: Professor Axolotl explains elements and synergy in battle")
		-- the home tips (Phase 4 names: the Training Place, the Food Machine) and the Phase 2 Fusion / Gems tips stay
		T.check(says("coach_corgi", "Training Place", "Dungeon") and says("granny_owl", "Food Machine", "Feed", "Gems")
			and says("professor_axolotl", "Fusion Machine", "Storm Altar"),
			"p3ui: the home tips (Training Place, Food Machine, Fusion, Storm Altar) are still there")
	end)

	------------------------------------------------------------------------------------------------
	-- p3ui_tutorial
	------------------------------------------------------------------------------------------------
	local userSeq = 0
	local function join(prefix)
		userSeq = userSeq + 1
		local p = Mock.AddPlayer(prefix .. userSeq, 968000 + userSeq)
		advance(1.0)
		return p
	end

	local function leave(p)
		if p and p.Parent then
			Mock.RemovePlayer(p)
		end
		advance(0.6)
	end

	S.p3ui_tutorial = guarded("p3ui_tutorial", function()
		if not K.needBoot() then
			return
		end
		local TSv = mod("TutorialService")
		local DataS = mod("DataService")
		local BS = requireAt("server/Services/BattleService")
		local AB = requireAt("server/Services/ArenaBuilder")
		local Steps = requireAt("shared/TutorialSteps")
		local info = AB and AB.GetInfo and AB.GetInfo() or nil
		if not T.check(TSv and DataS and BS and info and Steps and type(TSv.Reload) == "function",
			"p3ui tutorial: TutorialService, DataService, BattleService and the arena (ArenaBuilder.GetInfo) are there") then
			return
		end
		local errors0 = #Mock.Errors
		local start = Steps.ChapterStart[3]
		local function state(p)
			return TSv.GetState(p)
		end
		local function stepId(p)
			local st = state(p)
			return st and not st.Done and st.Id or (st and st.Done and "done!") or nil
		end
		local function near(a, b, d)
			return typeof(a) == "Vector3" and typeof(b) == "Vector3" and (a - b).Magnitude <= (d or 1)
		end

		local p = join("ArenaTut")
		local prof = DataS.GetProfile(p)
		prof.Pets.pebble_pup = (prof.Pets.pebble_pup or 0) + 1
		prof.Pets.honey_bunny = (prof.Pets.honey_bunny or 0) + 1
		DataS.MarkDirty(p)
		DataS.SetTeam(p, 1, {})
		T.check(DataS.SetTutorial(p, { Step = start, Done = true, Gifted = true }) == true, "p3ui tutorial: a finished home chapter is stored (Step " .. start .. ", Done)")
		Mock.Teleport(p, CFrame.new(config().Lobby.Origin + Vector3.new(12, 4, 12)))
		TSv.Reload(p)
		advance(0.6)
		T.eq(stepId(p), "arena", "p3ui tutorial: a finished home chapter resumes at 'arena'")
		local st = state(p)
		T.check(st and st.Chapter == 3 and st.Step == start and st.Total == #Steps.Steps, "p3ui tutorial: ...as chapter 3, step " .. start .. "/" .. #Steps.Steps)
		local arenaGate = info.ArenaPortal and info.ArenaPortal.Position or info.Spawn.Position
		T.check(st and st.Target and st.Target.Kind == "Spot" and near(st.Target.Position, arenaGate),
			"p3ui tutorial: the 'arena' arrow points at the Arena gate of the Gate Court (ArenaInfo.ArenaPortal, sent as a Spot target)")

		-- walking in
		Mock.Teleport(p, info.Spawn * CFrame.new(0, 3, 0))
		waitFor(function()
			return stepId(p) ~= "arena"
		end, 3)
		T.eq(stepId(p), "team", "p3ui tutorial: walking into the Battle Arena completes 'arena'")
		st = state(p)
		T.check(st and st.Target and st.Target.Kind == "Menu" and st.Target.Id == "Pets", "p3ui tutorial: 'team' rings the Pets tile (Menu Pets; HUD cleanup: Pets > Team)")
		advance(1)
		T.eq(stepId(p), "team", "p3ui tutorial: an empty team keeps 'team' waiting")

		-- a team
		local okTeam = DataS.SetTeam(p, 1, { "pebble_pup", "honey_bunny" })
		advance(0.6)
		T.check(okTeam == true, "p3ui tutorial: (setup) the team is saved")
		T.eq(stepId(p), "dungeon", "p3ui tutorial: a battle team completes 'team' (DataService.TeamsChanged)")
		st = state(p)
		local DB = requireAt("server/Services/DungeonBuilder")
		local dInfo = DB and DB.GetInfo and DB.GetInfo() or nil
		local padPart = type(dInfo) == "table" and dInfo.Pad or nil
		if not padPart then
			local gates = workspace:FindFirstChild("NimbusLobby") and workspace.NimbusLobby:FindFirstChild("Gates", true)
			local portal = gates and gates:FindFirstChild("Portal_Dungeon")
			padPart = portal and portal:FindFirstChild("Pad", true)
		end
		T.check(st and st.Target and st.Target.Kind == "Spot" and padPart ~= nil and near(st.Target.Position, padPart.Position),
			"p3ui tutorial: 'dungeon' points at the Dungeon gate's pad (DungeonInfo.Pad)", tostring(DB ~= nil))
		p:SetAttribute("InBattle", "test-battle")
		advance(1.2)
		st = state(p)
		T.check(st and st.Id == "dungeon" and st.Target == nil, "p3ui tutorial: no guide arrow while the player fights (InBattle)")
		p:SetAttribute("InBattle", nil)
		advance(1.2)
		st = state(p)
		T.check(st and st.Target ~= nil, "p3ui tutorial: ...and it comes back after the battle")

		-- Dungeon floor 1 cleared (the saved record, as DungeonService writes it before FloorCleared)
		local okFirst = DataS.MutateDungeon(p, function(d)
			d.Cleared = d.Cleared or {}
			d.Cleared[1] = true
			if (d.Best or 0) < 1 then
				d.Best = 1
			end
		end)
		T.check(okFirst == true, "p3ui tutorial: (setup) floor 1 is stored as cleared")
		waitFor(function()
			return stepId(p) ~= "dungeon"
		end, 3)
		T.eq(stepId(p), "raid", "p3ui tutorial: clearing Dungeon floor 1 completes 'dungeon'")
		st = state(p)
		T.check(st and st.Target and near(st.Target.Position, info.Gate.CFrame.Position), "p3ui tutorial: 'raid' points at the boss gate")
		T.check(st and tostring(st.Hint):find("boss gate", 1, true) ~= nil and not tostring(st.Hint):find(" min", 1, true),
			"p3ui tutorial: 'raid' hints at the boss gate, no countdown (bug batch 2 #24)", st and tostring(st.Hint))
		T.check(st and not tostring(st.Text):find("{", 1, true), "p3ui tutorial: the raid text has no placeholder left", st and tostring(st.Text))
		advance(1)
		T.eq(stepId(p), "raid", "p3ui tutorial: away from the gate: 'raid' waits")

		-- walking through the boss gate
		local tokens0 = DataS.GetTokens(p)
		Mock.Teleport(p, info.Gate.CFrame)
		waitFor(function()
			return stepId(p) ~= "raid"
		end, 3)
		advance(1)
		T.check(BS.GetBattle(p) ~= nil and BS.GetBattle(p).Mode == "Raid", "p3ui tutorial: (the gate puts the player in the fight)", BS.GetBattle(p) and tostring(BS.GetBattle(p).Mode))
		st = state(p)
		-- (Phase 4: chapter 4 follows, so the tutorial goes on at its first step instead of being Done)
		local chapter4 = Steps.ChapterStart[4]
		T.check(st and ((chapter4 and st.Done ~= true and st.Step == chapter4 and st.Chapter == 4) or (not chapter4 and st.Done == true and st.Completed == true)),
			"p3ui tutorial: walking through the boss gate ends the battle chapter (on to chapter 4)", st and tostring(st.Id))
		local paid = DataS.GetTokens(p) - tokens0
		local src = sourceOf("server/Services/TutorialService")
		local reward = type(src) == "string" and tonumber(src:match("local ARENA_FINISH_TOKENS = (%d+)")) or 500
		T.eq(paid, reward, "p3ui tutorial: ...and pays its token reward (" .. tostring(reward) .. ") once")
		TSv.HandleEvent(p, "Next")
		advance(0.6)
		T.eq(DataS.GetTokens(p) - tokens0, reward, "p3ui tutorial: nothing is paid twice")
		T.eq(DataS.GetTutorial(p).Step, chapter4 or (#Steps.Steps + 1), "p3ui tutorial: the stored Step is one past the battle chapter (ChapterStart[4])")
		BS.EndRaids("Ended")
		advance(0.3)
		leave(p)

		-- a cleared floor reported by DungeonService completes 'dungeon' even before the record is read
		local q = join("DungeonTut")
		DataS.SetTeam(q, 1, {})
		DataS.SetTutorial(q, { Step = Steps.IndexOf.dungeon, Done = true, Gifted = true })
		TSv.Reload(q)
		advance(0.4)
		T.eq(stepId(q), "dungeon", "p3ui tutorial: (setup) a player on 'dungeon'")
		BS.BattleEnded:Fire("ui-test", { Mode = "Trial", Winners = { q.UserId }, Losers = {}, Level = 1 })
		advance(0.6)
		T.eq(stepId(q), "dungeon", "p3ui tutorial: an old Mode 'Trial' BattleEnded no longer completes anything")
		local DGS = requireAt("server/Services/DungeonService")
		if DGS and DGS.FloorCleared then
			DGS.FloorCleared:Fire(q, 1)
		end
		advance(0.6)
		T.eq(stepId(q), "raid", "p3ui tutorial: DungeonService.FloorCleared(player, 1) completes 'dungeon'")
		BS.BattleEnded:Fire("ui-test-2", { Mode = "Raid", Winners = {}, Losers = {}, Participants = { q.UserId } })
		advance(0.6)
		T.eq(stepId(q), Steps.ChapterStart[4] and Steps.Steps[Steps.ChapterStart[4]].Id or "done!", "p3ui tutorial: a raid the player fought in completes 'raid'")
		leave(q)

		local mine = 0
		for i = errors0 + 1, #Mock.Errors do
			if tostring(Mock.Errors[i].msg):find("Tutorial", 1, true) then
				mine = mine + 1
			end
		end
		T.eq(mine, 0, "p3ui tutorial: no script errors from TutorialService")
	end)

	-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract" 8 / 11, C18): the chapter-3 half of this file belongs to the
	-- tutorial owner (W4): p3ui_content / p3ui_tutorial above (team -> dungeon -> raid, the Dungeon pad arrow, the NPC
	-- needles from the catalogs) and any new server scenario, written INSIDE this block (own block only; re-read the file
	-- right before each edit).
	-- [owner: tutorial] begin
	-- [owner: tutorial] end

	return S
end

----------------------------------------------------------------------------------------------------
-- client half
----------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local LocalPlayer = Players.LocalPlayer
	local advance = KC and KC.advance or function(s)
		Mock.Advance(s)
	end

	local function moduleAt(top, rest)
		local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
		if not inst then
			return nil
		end
		local ok, result = pcall(require, inst)
		return ok and type(result) == "table" and result or nil
	end

	local function pg()
		return LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end

	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end

	local function shown(obj)
		local cur = obj
		while cur and cur ~= game do
			if cur:IsA("LayerCollector") then
				if cur.Enabled == false then
					return false
				end
			elseif cur:IsA("GuiObject") and cur.Visible == false then
				return false
			end
			cur = cur.Parent
		end
		return true
	end

	local function toClient(name, ...)
		Mock.ToClient(ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild(name), ...)
	end

	local function bootIfNeeded()
		if not ReplicatedStorage:FindFirstChild("Remotes") then
			local Config = moduleAt("shared", "Config")
			local folder = Instance.new("Folder")
			folder.Name = "Remotes"
			for _, n in ipairs(Config.Remotes) do
				local r = Instance.new("RemoteEvent")
				r.Name = n
				r.Parent = folder
			end
			folder.Parent = ReplicatedStorage
		end
		if not (pg() and pg():FindFirstChild("NimbusMenu")) then
			Mock.RunScript(Mock.GetPath(ROOTS["client"] .. "/Main"))
			advance(3)
		end
	end

	-- BattleRequest sends since `mark`: { {action, a, b}... }
	local function requests(mark)
		local out = {}
		for i = (mark or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == "BattleRequest" then
				local args = e.args or {}
				out[#out + 1] = { args[1], args[2], args[3] }
			end
		end
		return out
	end

	local function lastRequest(mark, action)
		local found = nil
		for _, r in ipairs(requests(mark)) do
			if r[1] == action then
				found = r
			end
		end
		return found
	end

	local function disabled(button)
		return button == nil or button:GetAttribute("Disabled") == true or button.Active == false
	end

	-- (P2 fix round C, the reasoned exception smoke_p2_ui carries since fix round B r1, e31f10c) a Pets grid card's busy band
	-- word ("Gardening" / "Training") is the approved F0 A mock's small band tag, 16 design px on PC (finish_windows.busy_band
	-- small=True), as the look review asked: at 18 the word and its mark fill the band edge to edge (0 px to spare at
	-- 1280x720, 2.1 at 1920x1080; pets_gate_fixes wants 3 at each end). It is held at 16, never under (checked where it is
	-- skipped); every other text keeps the floor. (Open for the owner: F0 A's rule says labels never under 17 px.)
	local function cardBand(d)
		return d.Name == "Busy" and d.Parent ~= nil and d.Parent.Name:match("^Card_") ~= nil and not d.TextScaled
	end
	local function smallTexts(root, floorPx, bandsOk)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and shown(d) then
				local size = d.TextSize
				if d.TextScaled then
					local c = d:FindFirstChildOfClass("UITextSizeConstraint")
					size = c and c.MinTextSize or size
				end
				if bandsOk and cardBand(d) then
					T.check(size >= 16 - 0.01, "p3ui: a card's busy band word is the F0 A mock's 16 px tag, never smaller", d.Parent.Name .. " " .. tostring(size))
				elseif size < floorPx - 0.01 then
					out[#out + 1] = d.Name .. "=" .. tostring(size)
				end
			end
		end
		return out
	end

	local function smallOnScreen(root, floorPx)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and shown(d) then
				local box = Mock.GuiBox(d)
				local scale = (box and box.scale) or 1
				local size = d.TextSize
				if d.TextScaled then
					local c = d:FindFirstChildOfClass("UITextSizeConstraint")
					size = c and c.MinTextSize or ((box and scale > 0) and box.h / scale or 0)
				end
				if size * scale < floorPx - 0.05 then
					out[#out + 1] = string.format("%s=%.1f", d.Name, size * scale)
				end
			end
		end
		return out
	end

	-- a profile with pets, levels, a 3-pet team (two Earth pets: a synergy), trophies and trials 1-6 cleared
	local TEAM = { "biscuit_bear", "ember_phoenix", "sunbeam_bear" }
	local OWNED = { "biscuit_bear", "ember_phoenix", "sunbeam_bear", "pebble_pup", "honey_bunny", "cloudy_dragon", "bubble_axolotl" }
	local function snapshot(prestige, presets)
		local pets, levels, discovered = {}, {}, {}
		for i, id in ipairs(OWNED) do
			pets[id] = 1
			levels[id] = { Level = 2 + i, Xp = 0 }
			discovered[id] = true
		end
		local cleared = {}
		for level = 1, 6 do
			cleared[level] = true
		end
		return {
			Tokens = 900,
			Pets = pets,
			Equipped = presets and presets[1] or TEAM, -- (the active preset: the server's invariant, no pet of it is busy)
			Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered,
			IndexClaimed = {},
			Tutorial = { Step = 1000, Done = true, Gifted = true },
			Cash = 0, Gems = 0,
			Home = { Level = 5, Prestige = prestige or 0, Stations = {}, Garden = { "bubble_axolotl" }, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = {}, Hybrids = {},
			PetLevels = levels,
			Teams = { Presets = presets or { TEAM, { "pebble_pup" }, {} }, Active = 1, Slots = (prestige or 0) >= 1 and 4 or 3 },
			Battle = { Trophies = 340, TrialBest = 6, TrialCleared = cleared, Raids = 1, RaidBestDamage = 100, PvPWins = 9, PvPLosses = 4, EventPets = {} },
			-- Phase 4: a pet in training is the only busy pet (garden pets fight)
			PetGrowth = { honey_bunny = { Job = { Stat = "Physique", Ends = os.time() + 3600, Rank = 1, Slot = 1, From = "Free", Paid = 0 } } },
			Ring = { Best = 12, Runs = 4 },
		}
	end

	local function arenaState(over)
		local s = {
			Next = { Kind = "BossRaid", BossId = "storm_titan", Name = "Storm Titan", StartsIn = 90 },
			Raid = nil,
			Double = { Active = false },
			Leaderboard = {
				{ UserId = 501, Name = "StormChaser", Trophies = 1210 },
				{ UserId = LocalPlayer.UserId, Name = LocalPlayer.Name, Trophies = 340 },
				{ UserId = 503, Name = "PuddleFan", Trophies = 220 },
			},
		}
		for k, v in pairs(over or {}) do
			s[k] = v
		end
		return s
	end

	S.client_p3ui = guarded("client_p3ui", function()
		bootIfNeeded()
		local MC = (KC and KC.M and KC.M.MenuController) or moduleAt("client", "Controllers/MenuController")
		local AC = (KC and KC.M and KC.M.ArenaController) or moduleAt("client", "Controllers/ArenaController")
		local Config = moduleAt("shared", "Config")
		local PC = moduleAt("shared", "PetCatalog")
		if not T.check(type(MC) == "table" and type(MC.Open) == "function" and type(AC) == "table" and type(AC.OpenRing) == "function",
			"p3ui: MenuController and ArenaController (OpenRing / OpenArena / Close) load") then
			return
		end
		MC.Init()
		AC.Init()
		local errors0 = #Mock.Errors
		LocalPlayer:SetAttribute(Config.Attr.InMatch, false)
		LocalPlayer:SetAttribute("InBattle", nil)
		toClient("ProfileSync", snapshot(0))
		advance(0.5)

		------------------------------------------------------------ the team in the Pets window (team balance: no Team tab)
		MC.Open("Team", {})
		advance(0.8)
		local menu = pg():FindFirstChild("NimbusMenu")
		local petsGui = pg():FindFirstChild("NimbusPets")
		local win = petsGui and petsGui:FindFirstChild("Window_Pets")
		if not T.check(win ~= nil and shown(win), "p3ui team: Open('Team') opens the Pets window") then
			return
		end
		local slots = {}
		for i = 1, 4 do
			slots[i] = find(win, "Slot" .. i)
		end
		local first = PC and PC.Get(TEAM[1])
		local name1 = slots[1] and slots[1]:FindFirstChild("PetName")
		T.check(name1 and first and name1.Text == first.Name and shown(name1), "p3ui team: slot 1 shows the first team pet's name", name1 and name1.Text)
		local info1 = slots[1] and slots[1]:FindFirstChild("Level")
		T.check(info1 and info1.Text == "L3", "p3ui team: ...its level", info1 and info1.Text)
		local stats1 = slots[1] and slots[1]:FindFirstChild("Power")
		T.check(stats1 and stats1.Text:find("%d") ~= nil, "p3ui team: ...and its battle power", stats1 and stats1.Text)
		-- Phase 5 (4.8): the Team has 3 slots and no Prestige unlock
		T.check(slots[1] ~= nil and slots[2] ~= nil and slots[3] ~= nil and slots[4] == nil, "p3ui team: the Team has three slots (no 4th, no Prestige unlock)")
		local power = find(win, "TeamPower")
		T.check(power and power.Text:find("^Team power %d"), "p3ui team: the team power is shown", power and power.Text)
		local breakdown = find(win, "TeamBreakdown")
		T.check(breakdown and breakdown.Text:find("team bonus", 1, true), "p3ui team: ...with what it is made of (the live Earth pair is the team bonus)", breakdown and breakdown.Text)
		local grid = find(win, "Grid")
		local picks = {}
		for _, c in ipairs(grid and grid:GetChildren() or {}) do
			-- (playtest 2026-11-28 C53) the empty "+" wells are buttons too (they open the Shop's Eggs), not pet copies
			if c:IsA("TextButton") and c:GetAttribute("Slot") ~= "Empty" then
				picks[c.Name] = c
			end
		end
		local n = 0
		for _ in pairs(picks) do
			n = n + 1
		end
		T.eq(n, #OWNED, "p3ui team: the grid lists every owned pet copy")
		-- bug batch 2 #18 ("Remote recall"): a pet working in the Garden is busy gardening (it cannot fight): its card says
		-- "Gardening"; a tap in pick mode asks to take it out (checked below)
		local garden = picks.Card_bubble_axolotl
		local gardenBusy = garden and garden:FindFirstChild("Busy")
		T.check(gardenBusy and shown(gardenBusy) and gardenBusy.Text:find("Gardening", 1, true) ~= nil,
			"p3ui team: a pet working in the Garden says 'Gardening' (bug batch 2 #18)", gardenBusy and gardenBusy.Text)
		local busy = picks.Card_honey_bunny
		T.check(busy and shown(busy:FindFirstChild("Busy")) and busy:FindFirstChild("Busy").Text:find("Training", 1, true), "p3ui team: a pet in training says 'Training'")
		local inTeam = picks["Card_" .. TEAM[2]]
		T.check(inTeam and shown(inTeam:FindFirstChild("Number")) and inTeam:FindFirstChild("Number").Text == "2", "p3ui team: team pets carry their slot number on their cards")
		local small = smallTexts(win, 18, true) -- (a card's busy band: cardBand above)
		T.check(#small == 0, "p3ui team: every text of the window is >= 18 design px", table.concat(small, ", "))

		-- editing: a tap on a card only selects; a slot then a pet = TeamSet; remove keeps the others; busy refuses
		local mark = #Mock.RemoteLog
		Mock.Click(picks.Card_pebble_pup)
		advance(0.8)
		T.check(lastRequest(mark, "TeamSet") == nil, "p3ui team: tapping a pet outside pick mode sends nothing")
		Mock.Click(picks["Card_" .. TEAM[3]])
		advance(0.1)
		mark = #Mock.RemoteLog
		Mock.Click(find(win, "ActRemove"))
		advance(0.8)
		local r = lastRequest(mark, "TeamSet")
		T.check(r and r[2] == 1 and type(r[3]) == "table" and #r[3] == 2 and r[3][1] == TEAM[1] and r[3][2] == TEAM[2],
			"p3ui team: Remove on slot 3 sends BattleRequest('TeamSet', 1, {the other two})", r and tostring(r[3] and #r[3]))
		T.check(slots[3]:FindFirstChild("Empty") and shown(slots[3]:FindFirstChild("Empty")), "p3ui team: ...and slot 3 shows empty at once")
		mark = #Mock.RemoteLog
		Mock.Click(slots[3])
		advance(0.1)
		Mock.Click(picks.Card_pebble_pup)
		advance(0.8)
		r = lastRequest(mark, "TeamSet")
		T.check(r and r[2] == 1 and #r[3] == 3 and r[3][3] == "pebble_pup", "p3ui team: a slot, then a pet, adds it (TeamSet with 3 keys)")
		mark = #Mock.RemoteLog
		Mock.Click(slots[1])
		advance(0.1)
		Mock.Click(busy)
		advance(0.8)
		T.check(lastRequest(mark, "TeamSet") == nil, "p3ui team: a pet in training is not added")
		-- swap: slot 1 (still armed), then a pet
		mark = #Mock.RemoteLog
		Mock.Click(picks.Card_cloudy_dragon)
		advance(0.8)
		r = lastRequest(mark, "TeamSet")
		T.check(r and r[3][1] == "cloudy_dragon" and #r[3] == 3, "p3ui team: tapping a slot, then a pet, swaps it in")
		-- the server's answer arrives
		toClient("ProfileSync", snapshot(0))
		advance(5)
		-- presets: B is the team you fight with
		mark = #Mock.RemoteLog
		Mock.Click(find(win, "PresetB"))
		advance(0.3)
		local name2 = slots[1]:FindFirstChild("PetName")
		T.check(name2 and name2.Text == ((PC.Get("pebble_pup") or {}).Name or "?"), "p3ui team: B shows preset 2", name2 and name2.Text)
		r = lastRequest(mark, "TeamSelect")
		T.check(r and r[2] == 2, "p3ui team: ...and sends BattleRequest('TeamSelect', 2)")
		-- Prestige 1: still three slots (Phase 5: no slot-4 unlock)
		toClient("ProfileSync", snapshot(1))
		advance(4.5)
		T.check(find(win, "Slot4") == nil, "p3ui team: at Prestige 1 the Team still has three slots")
		MC.Close()
		advance(0.4)

		-- the Stats window's battle record
		MC.Open("Stats")
		advance(0.6)
		local stats = menu:FindFirstChild("Window_Stats")
		local record = stats and find(stats, "Battle")
		local lines = record and find(record, "Lines")
		T.check(lines and lines.Text:find("340", 1, true) and lines.Text:find("Dungeon: floor", 1, true), "p3ui stats: the Stats window shows trophies and the dungeon floor", lines and lines.Text)
		MC.Close()
		advance(0.4)

		------------------------------------------------------------ bug batch 2 #18: the garden recall question
		-- HomeAction sends since `mark`: { {action, arg}... }
		local function homeActions(m)
			local out = {}
			for i = (m or 0) + 1, #Mock.RemoteLog do
				local e = Mock.RemoteLog[i]
				if e.kind == "server" and e.remote == "HomeAction" then
					out[#out + 1] = { (e.args or {})[1], (e.args or {})[2] }
				end
			end
			return out
		end
		local function recallBox()
			local box = petsGui:FindFirstChild("GardenRecall")
			return box ~= nil and shown(box) and box or nil
		end
		toClient("ProfileSync", snapshot(0))
		advance(4.5)
		MC.Open("Team", { Preset = 3, Pick = 1 })
		advance(0.6)
		local axo = find(win, "Card_bubble_axolotl")
		mark = #Mock.RemoteLog
		Mock.Click(axo)
		advance(0.4)
		local box = recallBox()
		local title = box and find(box, "Title")
		local body = box and find(box, "Body")
		-- (playtest 2026-11-28 C58) the question names the pet ('Bubble Axolotl is gardening!'; it said 'This pet')
		T.check(box and title and title.Text:upper():find("BUBBLE AXOLOTL IS GARDENING!", 1, true) and body and body.Text:find("Take it out of the garden", 1, true) and body.Text:find("put it in your team?", 1, true),
			"p3ui recall: picking a gardening pet opens NimbusPets.GardenRecall ('Bubble Axolotl is gardening! Take it out of the garden and put it in your team?')", (title and title.Text or "-") .. " / " .. tostring(body and body.Text))
		T.check(box and find(box, "RecallYes") and find(box, "RecallNo"), "p3ui recall: ...with Yes and No")
		-- (kit-b gate U9 round 3) the question is a kit B notice: square (no corner, no gradient), a mitred wood edge and a
		-- lip, Yes the one green Sign plank and No a stone one
		do
			local card = box and box:FindFirstChild("Box")
			local round, grad = 0, 0
			for _, d in ipairs(card and card:GetDescendants() or {}) do
				round = round + (d:IsA("UICorner") and 1 or 0)
				grad = grad + (d:IsA("UIGradient") and 1 or 0)
			end
			local edge = card and card:FindFirstChild("SignEdge")
			local yes, no = box and find(box, "RecallYes"), box and find(box, "RecallNo")
			T.check(card ~= nil and round == 0 and grad == 0 and edge ~= nil and edge.LineJoinMode == Enum.LineJoinMode.Miter and card:FindFirstChild("Lip") ~= nil,
				"p3ui recall: ...a square kit B notice (wood SignEdge, lip, no corner, no gradient)", string.format("corners %d, gradients %d, edge %s", round, grad, tostring(edge)))
			T.check(yes and no and yes:GetAttribute("Skin") == "Sign" and no:GetAttribute("Skin") == "Sign" and yes.BackgroundColor3.G > yes.BackgroundColor3.R + 0.1 and not (no.BackgroundColor3.G > no.BackgroundColor3.R + 0.1),
				"p3ui recall: ...Yes the one green Sign plank, No a Sign plank too", yes and no and (tostring(yes:GetAttribute("Skin")) .. "/" .. tostring(no:GetAttribute("Skin")) .. " " .. tostring(yes.BackgroundColor3) .. "/" .. tostring(no.BackgroundColor3)) or "")
		end
		T.check(lastRequest(mark, "TeamSet") == nil and #homeActions(mark) == 0, "p3ui recall: ...and sends nothing yet")
		local small6 = box and smallTexts(box, 18) or {}
		T.check(#small6 == 0, "p3ui recall: every text of the question is >= 18 design px", table.concat(small6, ", "))
		Mock.Click(box and find(box, "RecallNo"))
		advance(0.4)
		T.check(recallBox() == nil and #homeActions(mark) == 0 and lastRequest(mark, "TeamSet") == nil, "p3ui recall: No closes it and sends nothing")
		Mock.Click(axo)
		advance(0.4)
		box = recallBox()
		mark = #Mock.RemoteLog
		Mock.Click(box and find(box, "RecallYes"))
		advance(0.4)
		local sent = homeActions(mark)
		local arg = sent[1] and sent[1][2]
		T.check(#sent == 1 and sent[1][1] == "GardenRecall" and type(arg) == "table" and arg.Key == "bubble_axolotl" and arg.To == "Team" and arg.Preset == 3
			and type(arg.Keys) == "table" and #arg.Keys == 1 and arg.Keys[1] == "bubble_axolotl",
			"p3ui recall: Yes sends ONE HomeAction('GardenRecall', { Key, To = 'Team', Preset = 3, Keys = the new team })", arg and (tostring(arg.To) .. "/" .. tostring(arg.Preset)) or tostring(#sent))
		T.check(recallBox() == nil and lastRequest(mark, "TeamSet") == nil, "p3ui recall: ...closes the question and sends no TeamSet (the server stores the team)")
		MC.Close()
		advance(0.4)
		-- Put in team on a gardening pet asks the same question
		toClient("ProfileSync", snapshot(0))
		advance(3)
		MC.Open("Pets", { Key = "bubble_axolotl", Preset = 3 })
		advance(0.6)
		-- its card carries the seedling "Gardening" label; a pet that is not gardening has none
		-- (P2 fix round C: the label is the card's busy band, the F0 A mock's 16 px tag on PC, cardBand above; was >= 18)
		local axoText = axo:FindFirstChild("Busy")
		T.check(axoText and shown(axoText) and axoText.Text:find("Gardening", 1, true) and SmokeCommon.IconOn(axoText) == "sprout" and axoText.TextSize >= 16 - 0.01,
			"p3ui recall: a gardening pet's card has the sprout 'Gardening' label (bug batch 2 #18; kit-b U7b: a PixelIcon)", axoText and axoText.Text)
		local pupCard = find(win, "Card_pebble_pup")
		T.check(pupCard ~= nil and not shown(pupCard:FindFirstChild("Busy")), "p3ui recall: ...a pet that is not gardening has no label")
		local putBtn = find(win, "ActPut")
		T.check(putBtn and shown(putBtn) and not disabled(putBtn), "p3ui recall: a gardening pet keeps Put in team pressable (the press asks)")
		mark = #Mock.RemoteLog
		Mock.Click(putBtn)
		advance(0.4)
		box = recallBox()
		T.check(box and #homeActions(mark) == 0, "p3ui recall: Put in team on a gardening pet asks first")
		-- closing the window closes the question
		MC.Close()
		advance(0.4)
		T.check(recallBox() == nil, "p3ui recall: closing the window closes the question")

		------------------------------------------------------------ the Trial window is gone (Phase 5 10.5; dungeonclient W4)
		local arena = pg():FindFirstChild("NimbusArena")
		T.check(arena ~= nil, "p3ui arena: ArenaController builds the ScreenGui NimbusArena")
		toClient("OpenPanel", "Trials", { Level = 3 })
		advance(0.8)
		T.check(arena and arena:FindFirstChild("Window_Trials") == nil and type(AC.OpenTrials) ~= "function" and not AC.IsOpen(),
			"p3ui arena (Phase 5): no Trial window any more (OpenPanel('Trials') opens nothing, no OpenTrials)")
		T.check(arena and arena:FindFirstChild("Backdrop") == nil, "p3ui arena (Phase 5): no full-screen Backdrop in NimbusArena")
		-- one window at a time (the Ring window and a menu window)
		AC.OpenRing()
		advance(0.6)
		T.check(AC.IsOpen(), "p3ui arena: OpenRing opens the Champion Ring window")
		MC.Open("Team")
		advance(0.5)
		T.check(not AC.IsOpen(), "p3ui arena: a menu window closes the Ring window")
		MC.Close()
		advance(0.4)

		------------------------------------------------------------ prompts + the Arena panel
		toClient("ArenaState", arenaState())
		advance(0.2)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BoardPrompt"
		prompt:SetAttribute("OpenPanel", "Arena")
		prompt:SetAttribute("OpenPanelTab", "Leaderboard")
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.Parent = workspace
		prompt.Parent = holder
		Mock.Trigger(prompt, LocalPlayer)
		advance(0.8)
		local arenaWin = arena:FindFirstChild("Window_Arena")
		T.check(arenaWin and shown(arenaWin) and AC.GetState().Tab == "Leaderboard", "p3ui arena: a board prompt (OpenPanel Arena, OpenPanelTab Leaderboard) opens the leaders tab")
		local rows = 0
		local mine = nil
		for i = 1, 10 do
			local row = find(arenaWin, "Rank" .. i)
			if row then
				rows = rows + 1
				-- (U9-7 look) the player's own row carries a YOU chip before the trophies (the "(you)" suffix got cut)
				local you = row:FindFirstChild("You")
				local word = you and you:FindFirstChild("Word")
				if word and shown(you) and word.Text == "YOU" then
					mine = i
				end
			end
		end
		T.eq(rows, 3, "p3ui arena: one leaderboard row per ArenaState.Leaderboard entry")
		T.eq(mine, 2, "p3ui arena: the player's own row is marked with its YOU chip")
		local small3 = smallTexts(arenaWin, 18)
		T.check(#small3 == 0, "p3ui arena: every text of the leaders tab is >= 18 design px", table.concat(small3, ", "))
		-- a duel pad prompt (RingIndex) opens the Duels tab
		local pad = Instance.new("ProximityPrompt")
		pad.Name = "DuelPrompt"
		pad:SetAttribute("OpenPanel", "Arena")
		pad:SetAttribute("RingIndex", 1)
		pad:SetAttribute("PadIndex", 1)
		pad.Parent = holder
		Mock.Trigger(pad, LocalPlayer)
		advance(0.6)
		T.eq(AC.GetState().Tab, "Duels", "p3ui arena: a duel pad prompt opens the Duels tab")
		mark = #Mock.RemoteLog
		Mock.Click(find(arenaWin, "Queue"))
		advance(0.3)
		T.check(lastRequest(mark, "Queue") ~= nil, "p3ui arena: 'Find a match' sends BattleRequest('Queue')")
		local small4 = smallTexts(arenaWin, 18)
		T.check(#small4 == 0, "p3ui arena: every text of the Duels tab is >= 18 design px", table.concat(small4, ", "))
		AC.OpenArena("Raid")
		toClient("ArenaState", arenaState({ Raid = { Active = true, BossId = "lava_golem", Name = "Lava Golem", BattleId = "raid-1", FloorTier = "Starter", FloorHiddenIn = 0, NextBossIn = 600, NextBoss = "frost_wyrm", Closed = {},
			Fights = { Starter = { Tier = "Starter", Floor = true, Players = 2, Hp = 500, MaxHp = 1000, EndsIn = 200 } } } }))
		advance(0.5)
		T.check(find(arenaWin, "JoinRaid") == nil and find(arenaWin, "Why") == nil, "p3ui arena: the Raid tab has no JOIN RAID: walking through the gate is the whole step")
		-- (U9-7 look) my tier is a tile of tags: its caption and the tier's chip
		local tierLine = find(arenaWin, "TierLine")
		local caption, chip = tierLine and find(tierLine, "Caption"), tierLine and find(tierLine, "Tier")
		T.check(tierLine and shown(tierLine) and caption and caption.Text:upper() == "YOUR TIER" and chip and chip.Text:upper() == "STARTER", "p3ui arena: ...it says my tier instead",
			chip and chip.Text)
		local small5 = smallTexts(arenaWin, 18)
		T.check(#small5 == 0, "p3ui arena: every text of the Raid tab is >= 18 design px", table.concat(small5, ", "))
		AC.Close()
		advance(0.4)

		------------------------------------------------------------ side cards
		local side = pg():FindFirstChild("NimbusArenaSide")
		toClient("BattleState", "Lobby", {
			Queue = { Queued = true, Waiting = 2, Seconds = 5 },
			Invites = { { FromUserId = 501, FromName = "StormChaser", Trophies = 1210, Power = 900, ExpiresIn = 25 } },
		})
		advance(0.6)
		local stack = side and side:FindFirstChild("SideStack")
		local invite = stack and stack:FindFirstChild("Invite1")
		T.check(invite and shown(invite), "p3ui side: a duel invite shows as a side card")
		if stack then
			local cx = stack.AbsolutePosition.X + stack.AbsoluteSize.X / 2
			T.check(cx > Mock.Viewport.X * 0.6, "p3ui side: the side cards sit at the right edge, never in the screen centre", tostring(cx))
		end
		mark = #Mock.RemoteLog
		Mock.Click(invite and find(invite, "Accept"))
		advance(0.3)
		r = lastRequest(mark, "ChallengeReply")
		T.check(r and r[2] == 501 and r[3] == true, "p3ui side: Accept sends BattleRequest('ChallengeReply', 501, true)")
		local queue = stack and stack:FindFirstChild("Queue")
		mark = #Mock.RemoteLog
		Mock.Click(queue and find(queue, "Leave"))
		advance(0.3)
		T.check(lastRequest(mark, "Unqueue") ~= nil, "p3ui side: the queue card's Leave sends BattleRequest('Unqueue')")
		T.check(stack and stack:FindFirstChild("Raid") == nil, "p3ui side: a running raid shows no side card")
		toClient("ArenaState", arenaState({ Next = { Kind = "DoubleRewards", StartsIn = 75 } }))
		toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 }, Invites = {} })
		advance(0.6)
		local chip = stack and stack:FindFirstChild("Countdown")
		local clock = chip and find(chip, "Clock")
		T.check(chip and shown(chip) and clock and clock.Text:match("^1:1%d$"), "p3ui side: Double Rewards on its way shows the countdown chip (1:1x)", clock and clock.Text)
		local small6 = smallTexts(side, 18)
		T.check(#small6 == 0, "p3ui side: every side card text is >= 18 design px", table.concat(small6, ", "))
		LocalPlayer:SetAttribute("InBattle", "some-battle")
		advance(0.6)
		T.check(stack and not shown(stack), "p3ui side: the side cards hide while the player fights")
		LocalPlayer:SetAttribute("InBattle", nil)
		advance(0.6)
		T.check(stack and shown(stack), "p3ui side: ...and come back afterwards")
		holder:Destroy()

		local errs = {}
		for i = errors0 + 1, #Mock.Errors do
			local msg = tostring(Mock.Errors[i].msg)
			if msg:find("ArenaController", 1, true) or msg:find("MenuController", 1, true) then
				errs[#errs + 1] = msg:sub(1, 160)
			end
		end
		T.check(#errs == 0, "p3ui: no script errors from ArenaController / MenuController", table.concat(errs, " | "))
		if KC and KC.flushErrors then
			KC.flushErrors("client_p3ui")
		end
	end)

	S.client_p3ui_mobile = guarded("client_p3ui_mobile", function()
		bootIfNeeded()
		local MC = moduleAt("client", "Controllers/MenuController")
		local AC = moduleAt("client", "Controllers/ArenaController")
		if not T.check(type(MC) == "table" and type(AC) == "table", "p3ui phone: MenuController and ArenaController load") then
			return
		end
		MC.Init()
		AC.Init()
		toClient("ProfileSync", snapshot(1))
		toClient("ArenaState", arenaState({ Raid = { Active = true, BossId = "storm_titan", Name = "Storm Titan", BattleId = "raid-1", FloorTier = "High", FloorHiddenIn = 0, NextBossIn = 120, NextBoss = "frost_wyrm", Closed = { Mid = 30 },
			Fights = { High = { Tier = "High", Floor = true, Players = 3, Hp = 900, MaxHp = 1000, EndsIn = 120 } } } }))
		advance(0.5)
		local function check(label, root)
			local small = smallOnScreen(root, 14)
			T.check(root ~= nil and #small == 0, "p3ui phone 390x844: every text of " .. label .. " is >= 14 px on screen", table.concat(small, ", "))
		end
		MC.Open("Team")
		advance(0.8)
		check("the Pets window", pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets"))
		MC.Close()
		advance(0.3)
		AC.OpenRing()
		advance(0.8)
		local arena = pg():FindFirstChild("NimbusArena")
		check("the Champion Ring window", arena and arena:FindFirstChild("Window_Ring"))
		for _, tab in ipairs({ "Duels", "Raid", "Leaderboard" }) do
			AC.OpenArena(tab)
			advance(0.6)
			check("the Arena panel (" .. tab .. ")", arena and arena:FindFirstChild("Window_Arena"))
		end
		AC.Close()
		advance(0.4)
		toClient("BattleState", "Lobby", { Queue = { Queued = true, Waiting = 1, Seconds = 3 }, Invites = { { FromUserId = 9, FromName = "Buddy", Trophies = 10, Power = 50, ExpiresIn = 20 } } })
		advance(0.6)
		check("the side cards", pg():FindFirstChild("NimbusArenaSide"))
		toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 }, Invites = {} })
		advance(0.3)

		-- the four-tile menu (HUD cleanup: Pets, Index, Home, Stats; Team / Shop / Settings / Items left the column) on a
		-- landscape phone: one labelled column above Roblox's thumbstick (labels >= 14 px), one tile + its fold tab wide
		-- at touch scale (the HUD's party panel, the tutorial card and the home pad signs lay out around it)
		Mock.SetViewport(844, 390)
		advance(0.8)
		local column = pg():FindFirstChild("NimbusMenu") and pg().NimbusMenu:FindFirstChild("MenuColumn")
		if T.check(column ~= nil and shown(column), "p3ui phone 844x390: the menu column is shown") then
			local xs, labels, small, entries = {}, 0, {}, 0
			for _, entry in ipairs(column:GetChildren()) do
				if entry:IsA("GuiObject") and entry.Name:find("^Entry_") then
					entries = entries + 1
					local box = Mock.GuiBox(entry)
					if box then
						xs[math.floor(box.x + 0.5)] = true
					end
					local label = entry:FindFirstChild("Label", true)
					if label and shown(label) then
						labels = labels + 1
						local c = label:FindFirstChildOfClass("UITextSizeConstraint")
						local lb = Mock.GuiBox(label)
						local px = (c and c.MaxTextSize or label.TextSize) * ((lb and lb.scale) or 1)
						if px < 14 - 0.05 then
							small[#small + 1] = string.format("%s %.1f px", entry.Name, px)
						end
					end
				end
			end
			local cols = 0
			for _ in pairs(xs) do
				cols = cols + 1
			end
			local cb = Mock.GuiBox(column)
			T.check(entries == 4 and cols == 1, "p3ui phone 844x390: four tiles in one column", entries .. " tiles, " .. cols .. " columns")
			T.check(labels == 4 and #small == 0, "p3ui phone 844x390: every tile keeps its label, >= 14 px", labels .. " labels; " .. table.concat(small, ", "))
			-- (bug batch 2 #1: the column frame also holds the fold tab beside its last row; a 44-50 px tile + tab)
			T.check(cb ~= nil and cb.w >= 65 and cb.w <= 85, "p3ui phone 844x390: the column is one tile + its fold tab at touch scale (65-85 px)", cb and string.format("%.0f px", cb.w) or "no box")
			-- gui-area pixels, like MenuController's own band (the classic stick's top is 96 px above the area's bottom)
			local area = Mock.GuiLayerSize(column)
			local bottom = column.AbsolutePosition.Y + column.AbsoluteSize.Y
			T.check(area ~= nil and bottom <= area.Y - 96 + 0.5, "p3ui phone 844x390: the column ends above Roblox's thumbstick",
				area and string.format("bottom %.0f vs stick top %.0f", bottom, area.Y - 96) or "?")
		end
		Mock.SetViewport(390, 844)
		advance(0.6)
	end)

	-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract" 10.5 / 11, C18): the arena / ring windows half of this file
	-- belongs to the dungeonclient owner (W4): the Trial window checks of client_p3ui / client_p3ui_mobile above go
	-- (the Dungeon prompt hand-off, Practice invite flag, Ring card stage and Dock take their place) and any new client
	-- scenario is written INSIDE this block (own block only; re-read the file right before each edit).
	-- [owner: dungeonclient] begin
	-- Phase 5 arena / ring windows (dungeonclient W4): after client_p3ui's own checks the same booted client runs these:
	-- the Dungeon prompt hand-off (OpenPanel = "Dungeon" -> DungeonController's side panel), the Dock (Side on a
	-- 1920x1080 screen right of the middle, a bottom Sheet on a 390x844 phone; no Backdrop), the Practice invite flag
	-- (side card + Duels tab) and the Ring fighter cards drawing the stored evolution stage (Stage + EVO badge).
	local P5A = {}
	function P5A.sends(mark, remote)
		local out = {}
		for i = (mark or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == remote then
				out[#out + 1] = e.args or {}
			end
		end
		return out
	end
	function P5A.run()
		local AC = (KC and KC.M and KC.M.ArenaController) or moduleAt("client", "Controllers/ArenaController")
		local DC = (KC and KC.M and KC.M.DungeonController) or moduleAt("client", "Controllers/DungeonController")
		local MC = (KC and KC.M and KC.M.MenuController) or moduleAt("client", "Controllers/MenuController")
		if not T.check(type(AC) == "table" and type(DC) == "table" and type(DC.Open) == "function", "p5arena: ArenaController and DungeonController load") then
			return
		end
		pcall(DC.Init)
		pcall(MC.Close)
		-- (earlier scenarios of a full run may leave a match / battle attribute behind)
		LocalPlayer:SetAttribute("InMatch", false)
		LocalPlayer:SetAttribute("InBattle", nil)
		Mock.SetViewport(1920, 1080)
		advance(0.6)
		-- the Dungeon prompt hand-off (contract 5.3: handled next to "Ring" in ArenaController's onPromptTriggered)
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.Name = "DungeonPadTest"
		-- next to the character: the window closes 40 studs away from the gate it was opened at
		local charRoot = Mock.GetRoot and Mock.GetRoot(LocalPlayer)
		if charRoot then
			holder.CFrame = charRoot.CFrame * CFrame.new(0, 0, -6)
		end
		holder.Parent = workspace
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DungeonPrompt"
		prompt:SetAttribute("OpenPanel", "Dungeon")
		prompt.Parent = holder
		local mark = #Mock.RemoteLog
		Mock.Trigger(prompt, LocalPlayer)
		advance(0.8)
		local dgui = pg():FindFirstChild("NimbusDungeon")
		local dwin = dgui and dgui:FindFirstChild("Window_Dungeon")
		T.check(DC.IsOpen() and dwin and shown(dwin) and not AC.IsOpen(), "p5arena: the DungeonPrompt (OpenPanel 'Dungeon') opens DungeonController's window, not an Arena window",
			string.format("open=%s win=%s shown=%s arena=%s gui=%s", tostring(DC.IsOpen()), tostring(dwin ~= nil), tostring(dwin and shown(dwin)), tostring(AC.IsOpen()), tostring(dgui and dgui.Enabled)))
		local opens = 0
		for _, args in ipairs(P5A.sends(mark, "DungeonRequest")) do
			if args[1] == "Open" then
				opens = opens + 1
			end
		end
		T.eq(opens, 1, "p5arena: opening the Dungeon window asks the server once for the Lobby payload (DungeonRequest 'Open')")
		AC.OpenRing()
		advance(0.6)
		T.check(AC.IsOpen() and not DC.IsOpen(), "p5arena: one side panel at a time (the Ring window closes the Dungeon window)")
		-- the Dock: 1920x1080 -> Side, right of the middle
		local arena = pg():FindFirstChild("NimbusArena")
		local ring = arena and arena:FindFirstChild("Window_Ring")
		T.check(ring and ring:GetAttribute("DockMode") == "Side" and (ring:GetAttribute("DockLeft") or 0) >= 0.5 * 1920,
			"p5arena dock: the Ring window docks right on 1920x1080 (DockMode Side, left edge >= 0.5 W)", ring and tostring(ring:GetAttribute("DockLeft")))
		T.check(arena and arena:FindFirstChild("Backdrop") == nil, "p5arena dock: no Backdrop behind the window")
		-- the Ring's faces draw the stored stage (3.7): an Evolved II team fighter
		local snap = snapshot(0)
		snap.PetLevels.biscuit_bear = { Level = 60, Xp = 0 }
		snap.PetGrowth.biscuit_bear = { Evo = 2 }
		toClient("ProfileSync", snap)
		advance(0.8)
		AC.OpenRing()
		advance(0.6)
		local staged, badge = nil, nil
		for _, d in ipairs(ring and ring:GetDescendants() or {}) do
			if d.Name:match("^Face%d") and d:GetAttribute("Stage") ~= nil then
				if (d:GetAttribute("Stage") or 0) >= 1 then
					staged = d
					badge = d:FindFirstChild("StageBadge")
				end
			end
		end
		local St = moduleAt("client", "State")
		local want = St and St.PetStage and St.PetStage("biscuit_bear") or 0
		T.check(want >= 1 and staged ~= nil and staged:GetAttribute("Stage") == want and badge ~= nil and badge.Text == ((want >= 2) and "EVO II" or "EVO I"),
			"p5arena ring: the evolved fighter's face carries its stored stage (State.PetStage) and an EVO badge", staged and tostring(staged:GetAttribute("Stage")) .. " vs " .. tostring(want))
		-- the Arena panel docks too
		AC.OpenArena("Duels")
		advance(0.6)
		local arenaWin = arena and arena:FindFirstChild("Window_Arena")
		T.check(arenaWin and arenaWin:GetAttribute("DockMode") == "Side", "p5arena dock: the Arena panel is a docked side panel")
		-- the Practice invite flag (4.2): in the Duels tab and on the side card
		toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 },
			Invites = { { FromUserId = 501, FromName = "StormChaser", Trophies = 1210, Power = 2400, ExpiresIn = 25, Practice = true } } })
		advance(0.6)
		local row = arenaWin and find(arenaWin, "Invite1")
		T.check(row and row:GetAttribute("Practice") == true and find(row, "PracticeFlag") ~= nil and shown(find(row, "PracticeFlag")),
			"p5arena practice: the Duels tab flags a practice invite ('Practice duel - no trophies or rewards')")
		AC.Close()
		advance(0.6)
		local side = pg():FindFirstChild("NimbusArenaSide")
		local stack = side and side:FindFirstChild("SideStack")
		local card = stack and stack:FindFirstChild("Invite1")
		local flag = card and find(card, "PracticeFlag")
		T.check(card and card:GetAttribute("Practice") == true and flag and shown(flag) and find(card, "Title").Text:find("Practice", 1, true),
			"p5arena practice: the side card reads 'Practice duel' + 'No trophies or rewards'")
		toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 },
			Invites = { { FromUserId = 502, FromName = "Mochi", Trophies = 300, Power = 320, ExpiresIn = 25 } } })
		advance(0.6)
		card = stack and stack:FindFirstChild("Invite1")
		T.check(card and card:GetAttribute("Practice") == false and find(card, "PracticeFlag") == nil, "p5arena practice: a fair invite has no practice flag")
		toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 }, Invites = {} })
		-- a portrait phone: the Ring window is a bottom sheet
		Mock.SetViewport(390, 844)
		advance(0.6)
		AC.OpenRing()
		advance(0.8)
		local okInset, inset = pcall(function()
			return game:GetService("GuiService"):GetGuiInset().Y
		end)
		local top = (ring and ring.AbsolutePosition.Y or 0) + ((okInset and tonumber(inset)) or 0)
		T.check(ring and ring:GetAttribute("DockMode") == "Sheet" and top >= 0.44 * 844 - 1, "p5arena dock: on 390x844 the Ring window is a bottom sheet (top >= 0.44 H)", tostring(top))
		AC.Close()
		Mock.SetViewport(1920, 1080)
		advance(0.6)
		holder:Destroy()
		if KC and KC.flushErrors then
			KC.flushErrors("client_p3ui p5arena")
		end
	end
	do
		local base = S.client_p3ui
		S.client_p3ui = function(...)
			if base then
				base(...)
			end
			guarded("client_p3ui p5arena", P5A.run)()
		end
	end
	-- [owner: dungeonclient] end

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
