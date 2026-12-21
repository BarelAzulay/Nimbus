--!nocheck
-- DungeonService (ARCHITECTURE_V3.md "Phase 5 build contract" 5.2-5.4, 5.7, 10.4 Y3-Y6; dungeon W3)
--
-- Parties, runs and loot of the Dungeon. Combat goes ONLY through BattleService's encounter API (4.6): one encounter
-- per room (a fresh BattleSim, full HP), KeepInBattle = true (the RUN owns the InBattle attribute: its id "D<n>" is
-- written before the teleport and released by Dg.endRun / Dg.removeMember). Every reward is paid by this service,
-- once per room per qualifying member (result.Fighters: >= Dungeon.MinShare of the room's damage), marked in
-- run.Paid[room][userId] BEFORE the payment; first clears are decided inside DataService.MutateDungeon (`first`).
--
--   DungeonService.Init(deps)   deps { DataService, PetCareService, TycoonService, BattleService, DungeonBuilder,
--                               DungeonInfo, LobbyInfo, PetService, TutorialService }: wires DungeonRequest, the 0.5 s loop, then LAST
--                               BattleService.SetRunProvider({ KeysInRun, GetRun }) (C16)
--   API: CreateParty(player, floor), JoinParty(player, leaderUserId), LeaveParty(player), SetReady(player, bool),
--        SetFloor(player, floor), KickMember(leader, userId), StartRun(party) -> ok, runId | reason,
--        StartSolo(player, floor), Quit(player), OpenChest(player, slot), GetRun(player) -> { RunId, Floor, Room, State, Wave }
--        | nil, KeysInRun(player) -> {[key] = true}, ListParties(), Shutdown(); RestartParty (held calls I2, D17:
--        false = a restart only for a run that had one member)
--   Signals: RunEnded(runId, result = { Floor, Cleared, Members, Winners, Loot, Reason }) after the payments;
--            FloorCleared(player, floor);
--            RoomCleared(player, floor, room) for every live member of a cleared room, before FloorCleared on room 4 (team balance)
--   Remotes: DungeonRequest(action, a, b) c->s (Open / Create / Join / Leave / Ready / SetFloor / Start / Solo / Quit /
--            Chest / Kick; held calls I2: Again / Next with a = the restart record's id, Stay with b = the id, a = true
--            (a member's ack) or a = false (a decline)), DungeonState(kind, payload) s->c (Lobby <= 1/s, Run, Loot,
--            Chest, End, Fade { Out, Hold, In, Room }, Enter { Cover, Reveal, Element, Floor, Name }, Restart (held
--            calls I2: { Id, Open, Role, Floor, Next }, the same with For = 30 when the window opens, { Id, Go, Floor,
--            In }, { Id, Off }; "The restart of a cleared run" below SetClosing)), the gate's attribute DungeonBoard,
--            the room models' DoorOpen / EntranceOpen attributes; the doors' EnterPrompt (DungeonAction "Enter")
--            arrives through ProximityPromptService.PromptTriggered
-- The treasure (bug batch 2, #14): every member owed a chest picks ONE of the alcove's chests with its E prompt (no GUI
-- button). The prompt's ChestSlot goes to Dg.openChest(run, m, slot): a real slot, free, the member within CHEST_RANGE,
-- the member's own chest still closed. The drop is rolled from Dg.chestInput(run, slot) (every chest its own roll), the
-- chest part is marked Opened / OpenedBy, its prompt disabled for everyone, a glow lit. A "Chest" request without a
-- slot opens nothing. The 45 s exit (and a member leaving in the alcove) gives the first free slot.
-- The chest secret (held calls, lane hc-chest: F15 + "the chest seed is computable"): a chest's input is a keyed
-- permutation of a server-only counter, the keys drawn per server from engine entropy (Util.NewRng) mixed with a GUID.
-- The keys and the counter live in the module-local Chest table: never on St / Dg, never an attribute, a Value or a
-- remote. So no two chests of one server's life share an input (any order of pad and restart starts), a server
-- restart draws new keys, and nothing a client sees (user ids, run ids, floors, time) computes a roll. run.Seed keeps
-- the base rule (pocket, waves, battle) and no longer reaches money. Dg.chestServerStart() draws a new secret (module
-- load; the checks use it to stand for a fresh server).
-- Wave 5 (bugs #15 / #26): a run starts with DungeonState("Enter") to every member; the members are teleported into
-- the hall ENTER.Cover seconds later (Dg.finishEnter, under the client's voxel cover; run.Transit holds the lock
-- meanwhile). A room's fight starts on the first Threshold crossing or WALK_IN_TIMEOUT (3 s) after enterRoom (the
-- client walks its character in under the fade); startFight moves only members outside the room's Zone box (onto the
-- Threshold line), nobody is yanked back. The player attribute InFight (Config.Attr.InFight) is true only while the
-- member's team fights a room (startFight -> onRoomEnd / removeMember / endRun / unbind): PetController shows the
-- followers the rest of the run (InBattle stays the run id for the whole run).
--
-- Run.State: "Hall" -> "Corridor" (Phase "Threshold": at the room's entrance until a member crosses the Threshold part;
-- Phase "Walk": the room is cleared, its exit bars open after Intermission) -> "Fight" -> ... -> "Treasure"
-- (TreasureSeconds, chests) -> "Ending" (End sent, Runs + 1, return teleport after RETURN_DELAY, InBattle released,
-- pocket freed, party removed, RunEnded once). Late joins while Hall / Corridor and Room <= LateJoinLastRoom.
-- Moving on (dungeon-fixes decision 2): NO timer ever moves the group to another room. In the Hall (the hall's exit ->
-- room 1) and after a clear once the bars are open (the NEXT room's closed Door_Entrance; the boss room's exit -> the
-- treasure) one EnterPrompt is enabled (Dg.nextDoor / Dg.syncPrompt). Its E press (ProximityPromptService, nothing new
-- from the client) is Dg.confirm: run.Confirm[userId] = true, idempotent (own pocket, State Hall / Corridor-Walk, a
-- member not Left, within CONFIRM_RANGE of the prompt, not during a transit). When every member still in the run
-- (Downed ones too) confirmed, Dg.transit: run.Transit lock, DungeonState("Fade", { Out, Hold, In, Room }) to the
-- members, after Out Dg.finishTransit (once per transit: TransitSeq + the state it started from) enters the next room
-- (Dg.enterRoom: Door_Entrance opened, members at its Entrance) or the treasure, and clears Confirm / Transit. A member
-- leaving re-checks the count; a late joiner must press too. The Run payload carries Confirmed { userId... },
-- NeedConfirm (presses still missing), EnterOpen (a door is waiting), Next (the room it leads to, 5 = the treasure).
-- Watchdog (the loop): a Fight whose encounter is gone for 15 s, or any run older than MaxRunSeconds(floor) -> endRun
-- "Error". MaxRunSeconds no longer counts DoorTime: it allows WAIT_ALLOWANCE seconds per door (5 doors) in total, so a
-- slow-walking group is never ended early while an AFK group still frees its pocket.
-- Held calls C21 (hc-fight stage S), "no toast in a fight: the cards say it": the room XP sends no level-up toast
-- (PetCareService.GrantXp is quiet for the source "Dungeon"; the Loot's LevelUps keeps the count for the loot chip) and
-- a first clear sends none (the End's FirstClear is the card's note). Each MEMBER keeps which of its pets levelled
-- (member.Ups, by pet key: Dg.grantXp) and its End says it: Ups = { { Name, Level, Ready = true | nil }... } on a
-- cleared / quit / left run, Ready = true on the rows of Pets on a lost floor (Wipe / Timeout), never both.
-- Rate limits: DungeonRequest burst 6 refill 2 / s + per-action cooldowns; the ladder type -> range -> permission ->
-- plausibility; refusals are throttled side toasts.
-- Plain Lua 5.1 syntax only (Luau subset); no per-frame loops, no server tweens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local FxSprites = require(Shared.FxSprites) -- the game's own particle sprites (kit B X1)

local DungeonService = {}
DungeonService.RunEnded = Util.Signal() -- Fire(runId, result) once per run, after the payments
DungeonService.FloorCleared = Util.Signal() -- Fire(player, floor)
DungeonService.RoomCleared = Util.Signal() -- Fire(player, floor, room): the tutorial's "Into the Dungeon!" (team balance)
DungeonService.MAX_DUNGEONS = 8 -- 12 only after the owner's MicroProfiler check (judge M6)

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local function copyList(list)
	local out = {}
	for i, v in ipairs(list) do
		out[i] = v
	end
	return out
end

local ATTR_IN_BATTLE = (Config.Attr and Config.Attr.InBattle) or "InBattle"
local ATTR_IN_MATCH = (Config.Attr and Config.Attr.InMatch) or "InMatch"
local ATTR_PORTAL_LOCKED = (Config.Attr and Config.Attr.PortalLocked) or "PortalLocked"
local ATTR_IN_FIGHT = (Config.Attr and Config.Attr.InFight) or "InFight"

local K = {
	MAX_PARTY = 4,
	RETURN_DELAY = 4,
	START_COUNTDOWN = 5, -- "Dungeon in 5..."
	WALK_IN_TIMEOUT = 3, -- bug #26: nobody crossed the Threshold 3 s after the room was entered (fade-in 0.45 + the
	-- 1.3 s walk-in + lag): the fight starts anyway. The old 30 s THRESHOLD_TIMEOUT was the dead wait.
	WATCHDOG_MISSING = 15,
	LEASH = 80, -- studs from the room centre
	LEASH_STRIKES = 2,
	JOIN_QUEUE = 20, -- a join during a fight waits this long for the corridor
	START_RANGE = 30, -- studs from the portal pad
	BOARD_MAX = 5,
	NEXT_WAVE = 1.5,
	LOOP = 0.5,
	LOBBY_GAP = 1, -- Lobby pushes per client
	TOAST_GAP = 3,
	FAR = 500, -- a member this far from the pocket respawned elsewhere
	BUCKET_BURST = 6,
	BUCKET_REFILL = 2,
	CONFIRM_RANGE = 14, -- studs from the EnterPrompt's part (the prompt itself shows within 10)
	WAIT_ALLOWANCE = 180, -- watchdog seconds per door wait (hall + 3 corridors + the boss exit = 5 waits, pooled)
	DOOR_WAITS = 5,
	CHEST_RANGE = 9, -- studs from the chest (its prompt shows within 7)
	-- held calls I2 (the End card's restart, lane note D13 / D22): the note's 3 s, the grace after it, the ack window,
	-- a record's window after its run's end
	RESTART_NOTE = 3,
	RESTART_GRACE = 0.5,
	RESTART_ACK = 1.0,
	RESTART_WINDOW = 30,
}
-- bug batch 2 #14: one pickable chest slot per possible member; Init asserts DungeonBuilder.CHEST_COUNT (the chests
-- Treasure_1 builds) >= this, so a full party never runs out of chests (the builder comes in through deps, no require)
K.CHEST_SLOTS = K.MAX_PARTY
-- (quick wins, review round 1) the party cap for the texts: DungeonBuilder's gate info ("up to MAX_PARTY - 1 friends")
-- reads it here, the client reads the Lobby payload's Max
DungeonService.MAX_PARTY = K.MAX_PARTY

-- the room change's fade (dungeon-fixes decision 2): the server enters the next room after Out
local FADE = { Out = 0.45, Hold = 0.35, In = 0.45 }
-- the dungeon entrance (bug #15): the client covers the screen in voxel blocks over Cover seconds, the server teleports
-- the members into the hall after Cover, the blocks fall away over Reveal (sent in the payload, never hard-coded there)
local ENTER = { Cover = 0.55, Reveal = 0.9 }
DungeonService.ENTER = ENTER

local COOLDOWN = { Create = 2, Join = 1, Ready = 0.3, SetFloor = 0.5, Start = 1.5, Quit = 1, Chest = 0.5, Open = 0.5, Kick = 1, Leave = 0.5, Solo = 1.5, Enter = 0.25, Again = 1.5, Next = 1.5 }
local ACTIONS = { Open = true, Create = true, Join = true, Leave = true, Ready = true, SetFloor = true, Start = true, Solo = true, Quit = true, Chest = true, Kick = true, Again = true, Next = true, Stay = true }

local St = {
	deps = {},
	parties = {}, -- leaderUserId -> Party
	partyOrder = {}, -- leaderUserIds in creation order (deterministic listings)
	partyOf = {}, -- Player -> Party
	runs = {}, -- runId -> Run
	runOrder = {}, -- runIds in creation order
	runOf = {}, -- Player -> Run
	runByBattle = {}, -- battleId -> Run
	pocketBusy = {}, -- index -> true
	buckets = {}, -- Player -> { tokens, last }
	cooldowns = {}, -- Player -> { [action] = clock }
	toasts = {}, -- Player -> { [text] = clock }
	lobbyDirty = {}, -- Player -> true (a Lobby push is owed)
	lobbySent = {}, -- Player -> clock of the last Lobby push
	joinQueue = {}, -- Player -> { Party, Deadline }
	strikes = {}, -- Player -> leash strikes
	board = {}, -- name -> best floor cleared on this server
	restarts = {}, -- held calls I2: ended run id -> its restart record (Dg.restartBirth)
	restartOf = {}, -- held calls I2: Player -> the restart record they are in (one at most)
	conns = {},
	remotes = {},
	seq = 0,
	closing = false,
	initialized = false,
	loop = nil,
}

local Dg = {} -- the run machinery (exported for tests: DungeonService.Dg)
DungeonService.Dg = Dg
DungeonService.St = St

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function now()
	return os.clock()
end

local function finite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function whole(n, lo, hi)
	if not finite(n) or n ~= floor(n) then
		return nil
	end
	if lo and n < lo then
		return nil
	end
	if hi and n > hi then
		return nil
	end
	return n
end

local function isPlayer(p)
	return typeof(p) == "Instance" and p:IsA("Player") and p.Parent ~= nil
end

local function hasFn(t, name)
	return type(t) == "table" and type(t[name]) == "function"
end

local function try(t, name, ...)
	if hasFn(t, name) then
		local ok, a, b, c = pcall(t[name], ...)
		if ok then
			return a, b, c
		end
		warn("[DungeonService] " .. tostring(name) .. " failed: " .. tostring(a))
	end
	return nil
end

local function catalog()
	local ok, BC = pcall(require, Shared:FindFirstChild("BattleCatalog"))
	if ok and type(BC) == "table" then
		return BC
	end
	return nil
end

local function D()
	local BC = catalog()
	local d = BC and BC.Dungeon
	return type(d) == "table" and d or {}
end

local function num(v, fallback)
	return finite(v) and v or fallback
end

local function getRemote(name)
	local cached = St.remotes[name]
	if cached ~= nil then
		return cached or nil
	end
	local ok, remote = pcall(Remotes.Get, name)
	if ok and remote then
		St.remotes[name] = remote
		return remote
	end
	St.remotes[name] = false
	return nil
end

local function notify(player, text, kind, duration)
	if not isPlayer(player) or type(text) ~= "string" or text == "" then
		return
	end
	local list = St.toasts[player]
	if not list then
		list = {}
		St.toasts[player] = list
	end
	local t = now()
	if list[text] and t - list[text] < K.TOAST_GAP then
		return
	end
	list[text] = t
	local remote = getRemote("Notify")
	if remote then
		if #text > 90 then
			text = text:sub(1, 89) .. "."
		end
		pcall(function()
			remote:FireClient(player, text, kind or "info", duration or 3)
		end)
	end
end

local function sendState(player, kind, payload)
	if not isPlayer(player) then
		return false
	end
	local remote = getRemote("DungeonState")
	if not remote then
		return false
	end
	local ok = pcall(function()
		remote:FireClient(player, kind, payload)
	end)
	return ok
end

local function rootOf(player)
	local char = isPlayer(player) and player.Character or nil
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function teleport(player, cf)
	local char = isPlayer(player) and player.Character or nil
	if not char or typeof(cf) ~= "CFrame" then
		return false
	end
	local ok = pcall(function()
		char:PivotTo(cf)
	end)
	if not ok then
		local root = rootOf(player)
		if root then
			root.CFrame = cf
		end
	end
	return true
end

local function setInBattle(player, value)
	if isPlayer(player) then
		pcall(function()
			player:SetAttribute(ATTR_IN_BATTLE, value)
		end)
	end
end

-- bug #26: InFight = true only while the member's team fights a room (the followers park then; nil = they follow)
local function setInFight(player, on)
	if isPlayer(player) then
		pcall(function()
			player:SetAttribute(ATTR_IN_FIGHT, on and true or nil)
		end)
	end
end

local function shortName(player)
	return isPlayer(player) and (player.DisplayName or player.Name) or "?"
end

local function countLive(run)
	local n = 0
	for _, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m and not m.Left then
			n = n + 1
		end
	end
	return n
end

local function liveMembers(run)
	local out = {}
	for _, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m and not m.Left then
			out[#out + 1] = m
		end
	end
	return out
end

local function partyCount(party)
	local n = 0
	for _, uid in ipairs(party.Order) do
		if party.Members[uid] then
			n = n + 1
		end
	end
	return n
end

-- a member out of a party: the record AND its Order entry (a later re-join appends once; partyCount stays exact)
local function dropPartyMember(party, uid)
	party.Members[uid] = nil
	for i = #party.Order, 1, -1 do
		if party.Order[i] == uid then
			table.remove(party.Order, i)
		end
	end
end

-- the member qualified (>= MinShare of the party's damage) in at least one room: the only ones the boss chest is for (5.2 / Y4)
local function qualifiedAnywhere(m)
	local q = type(m.Qualified) == "table" and m.Qualified or {}
	for room = 1, 4 do
		if q[room] == true then
			return true
		end
	end
	return false
end

-- the watchdog's limit of a run (5.4 + dungeon-fixes decision 2): Dungeon.RunMaxSeconds or, when longer, the floor's
-- own worst case: 4 rooms at the floor's room limit, 4 Threshold waits + Intermissions, the door waits (no DoorTime /
-- HallSeconds any more: the group walks at its own pace and presses E, so DOOR_WAITS x WAIT_ALLOWANCE seconds of
-- waiting are allowed in total, pooled over the hall, the corridors and the boss exit), the fades, the treasure and
-- 120 s of slack. Floor 2: 4 x 120 + 4 x 32 + 5 x 180 + 5 x 1.25 + 45 + 120 = 1679 s (28 min) instead of 703 s.
function DungeonService.MaxRunSeconds(floorIndex)
	local d = D()
	local roomTime = (floorIndex == 1) and num(d.Floor1RoomTime, 180) or num(d.RoomTime, 120)
	local fade = FADE.Out + FADE.Hold + FADE.In
	local worst = 4 * roomTime + 4 * (K.WALK_IN_TIMEOUT + num(d.Intermission, 2)) + K.DOOR_WAITS * (K.WAIT_ALLOWANCE + fade) + num(d.TreasureSeconds, 45) + 120
	return max(num(d.RunMaxSeconds, 700), worst)
end

local function markLobbyDirty()
	for _, p in ipairs(Players:GetPlayers()) do
		St.lobbyDirty[p] = true
	end
end

----------------------------------------------------------------------
-- Records (DataService.GetDungeon / MutateDungeon; nil while provisional)
----------------------------------------------------------------------
local function record(player)
	local rec = try(St.deps.DataService, "GetDungeon", player)
	if type(rec) == "table" then
		return rec
	end
	return { Best = 0, Cleared = {}, Runs = 0, Clears = 0 }
end

local function profileReady(player)
	local DS = St.deps.DataService
	local prof = try(DS, "GetProfile", player)
	if type(prof) ~= "table" then
		return false, "Your save is still loading"
	end
	local provisional = try(DS, "IsProvisional", player)
	if provisional == true then
		return false, "Your save is still loading"
	end
	return true, prof
end

local function ownsPet(player)
	local prof = try(St.deps.DataService, "GetProfile", player)
	if type(prof) == "table" and type(prof.Pets) == "table" then
		for _, n in pairs(prof.Pets) do
			if (tonumber(n) or 0) > 0 then
				return true
			end
		end
	end
	return false
end

-- ok, reason: the entry checks of 5.3 in order (pet, team, battle-free, distance, loaded, floor for the leader).
-- checkDistance: true = the pad's range test and the root test; "root" = the root test only (held calls I2: a restart
-- starts wherever its players are, D3). tolerated: the one run id the InBattle test lets pass (the restart's accept, D19)
local function canEnter(player, floorIndex, isLeader, checkDistance, tolerated)
	if not isPlayer(player) then
		return false, "That player is not here"
	end
	if not ownsPet(player) then
		return false, "You need a pet"
	end
	local spec, why = try(St.deps.BattleService, "TeamSpec", player)
	if type(spec) ~= "table" then
		return false, why or "You need a pet"
	end
	if St.closing then
		return false, "The server is restarting: the dungeon will be back in a moment"
	end
	if player:GetAttribute(ATTR_IN_MATCH) == true then
		return false, "Finish your obby match first"
	end
	local locked = player:GetAttribute(ATTR_PORTAL_LOCKED)
	if locked ~= nil and locked ~= false and locked ~= "" then
		return false, "Leave the portal party first"
	end
	local inBattle = player:GetAttribute(ATTR_IN_BATTLE)
	if (inBattle ~= nil and inBattle ~= false and inBattle ~= "" and inBattle ~= tolerated) or try(St.deps.BattleService, "IsInBattle", player) == true then
		if St.runOf[player] and St.runOf[player].Id ~= tolerated then
			return false, "Finish your dungeon run first"
		end
		return false, "Finish your battle first"
	end
	if checkDistance then
		local info = St.deps.DungeonInfo
		local pad = type(info) == "table" and (info.Pad or info.PromptPart) or nil
		local root = rootOf(player)
		if checkDistance ~= "root" and pad and root and (root.Position - pad.Position).Magnitude > K.START_RANGE then
			return false, "Walk to the Dungeon gate first"
		end
		if not root then
			return false, "Respawn first"
		end
	end
	local ok, why2 = profileReady(player)
	if not ok then
		return false, why2
	end
	if isLeader then
		local rec = record(player)
		if (tonumber(rec.Best) or 0) < floorIndex - 1 then
			return false, "Clear floor " .. tostring(floorIndex - 1) .. " first"
		end
	end
	return true, spec
end

local function powerOf(spec)
	local BC = catalog()
	if not BC or type(spec) ~= "table" or type(spec.Pets) ~= "table" then
		return 0
	end
	local list = {}
	for i, pet in ipairs(spec.Pets) do
		list[i] = { Def = pet.Def, Level = pet.Level, Tier = pet.Tier, Evo = pet.Evo, Train = pet.Train }
	end
	local ok, power = pcall(BC.TeamPower, list)
	if ok and finite(power) then
		return floor(power + 0.5)
	end
	return 0
end

local function keysOf(spec)
	local keys = {}
	for i, pet in ipairs(type(spec) == "table" and spec.Pets or {}) do
		keys[i] = pet.Key
	end
	return keys
end

----------------------------------------------------------------------
-- The Lobby payload (<= 1/s per client)
----------------------------------------------------------------------
local function lobbyPayload(player)
	local parties = {}
	for _, leaderId in ipairs(St.partyOrder) do
		local party = St.parties[leaderId]
		if party then
			local run = party.Run
			parties[#parties + 1] = {
				Leader = leaderId,
				LeaderName = shortName(party.Leader),
				Floor = party.Floor,
				Count = partyCount(party),
				Max = K.MAX_PARTY,
				Open = partyCount(party) < K.MAX_PARTY and (run == nil or run.Joinable == true or (run.State == "Fight" and run.Room <= num(D().LateJoinLastRoom, 2) and countLive(run) < K.MAX_PARTY)),
				InRun = run ~= nil,
				Room = run and run.Room or nil,
			}
		end
	end
	local mine = nil
	local party = St.partyOf[player]
	if party then
		local members = {}
		for _, uid in ipairs(party.Order) do
			local m = party.Members[uid]
			if m then
				members[#members + 1] = { UserId = uid, Name = shortName(m.Player), Ready = m.Ready == true or uid == party.Leader.UserId, Power = m.Power or 0 }
			end
		end
		mine = {
			Leader = party.Leader.UserId,
			Floor = party.Floor,
			Members = members,
			Countdown = party.StartAt and max(0, floor(party.StartAt - now() + 0.5)) or nil,
			InRun = party.Run ~= nil,
		}
	end
	local rec = record(player)
	local cleared = {}
	for f = 1, 12 do
		cleared[f] = rec.Cleared and rec.Cleared[f] == true or false
	end
	return {
		Max = K.MAX_PARTY, -- (quick wins, review round 1) the party cap: the window's "up to Max - 1 friends"
		Parties = parties,
		Mine = mine,
		Record = { Best = tonumber(rec.Best) or 0, Cleared = cleared, Runs = tonumber(rec.Runs) or 0, Clears = tonumber(rec.Clears) or 0 },
	}
end

local function pushLobby(player, force)
	if not isPlayer(player) then
		return
	end
	local t = now()
	local last = St.lobbySent[player]
	if last and t - last < K.LOBBY_GAP and not force then
		St.lobbyDirty[player] = true
		return
	end
	St.lobbySent[player] = t
	St.lobbyDirty[player] = nil
	sendState(player, "Lobby", lobbyPayload(player))
end

----------------------------------------------------------------------
-- Run payloads
----------------------------------------------------------------------
local function runPayload(run)
	local members = {}
	for _, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m then
			members[#members + 1] = { UserId = uid, Name = shortName(m.Player), Downed = m.Downed == true, Left = m.Left == true }
		end
	end
	-- the door wait: who pressed E at the open door, how many presses are still missing (every member still in)
	local door, target = Dg.nextDoor(run)
	local confirmed, need = {}, 0
	-- the treasure: who still has a chest to pick (the card says "Pick ONE chest!" to them only)
	local owed = nil
	if run.State == "Treasure" then
		owed = {}
		for _, m in ipairs(liveMembers(run)) do
			if run.Chests[m.Player.UserId] == "Closed" then
				owed[#owed + 1] = m.Player.UserId
			end
		end
	end
	if door then
		local mine = run.ConfirmFor == target and run.Confirm or {}
		for _, m in ipairs(liveMembers(run)) do
			if mine[m.Player.UserId] then
				confirmed[#confirmed + 1] = m.Player.UserId
			else
				need = need + 1
			end
		end
	end
	return {
		Confirmed = confirmed,
		NeedConfirm = need,
		EnterOpen = door ~= nil,
		Next = door and target or nil,
		Transit = run.Transit == true,
		RunId = run.Id,
		Floor = run.Floor,
		Name = run.Name,
		Element = run.Element,
		Room = run.Room,
		RoomCount = 4,
		Wave = run.Wave,
		Waves = run.Waves,
		State = run.State,
		Phase = run.Phase,
		Members = members,
		Joinable = run.Joinable == true,
		ChestOwed = owed,
	}
end

local function sendRun(run)
	Dg.syncPrompt(run)
	local payload = runPayload(run)
	for _, m in ipairs(liveMembers(run)) do
		sendState(m.Player, "Run", payload)
	end
end

local function lootOf(run, uid)
	local loot = run.Loot[uid]
	if not loot then
		loot = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 }
		run.Loot[uid] = loot
	end
	return loot
end

local function endPayload(run, member, reason)
	local uid = member.Player.UserId
	local loot = lootOf(run, uid)
	local payload = {
		Floor = run.Floor,
		Name = run.Name,
		Cleared = run.Cleared == true and member.ClearedFloor == true,
		Reason = reason or run.EndReason or "Ended",
		Room = run.Room,
		Totals = { Cash = loot.Cash, Tokens = loot.Tokens, Xp = loot.Xp, Gems = loot.Gems },
		FirstClear = member.FirstClear,
		Unlocked = member.Unlocked,
		NewBest = member.NewBest == true,
	}
	-- team balance (spec 2026-10-31 s.7): a lost floor's numbers for the loss screen (the client never computes levels).
	-- Held calls C21: the room XP sends no level-up toast any more, so this message says which pets levelled in the
	-- member's run (member.Ups, kept by Dg.grantXp): on a lost floor as Ready = true on the loss rows (a pet that
	-- levelled and can evolve now), on every other end as Ups = { { Name, Level, Ready }... }. ONE list an End, never
	-- both (DungeonState stays under 1 KB). Both are built by BattleService under pcall (`try` adds its own): whatever
	-- member.Ups holds, this function does not throw (it runs before the member is unbound).
	if payload.Reason == "Wipe" or payload.Reason == "Timeout" then
		payload.Pets = try(St.deps.BattleService, "LevelReport", member.Player, member.Keys, member.StartLevels, member.Ups)
		payload.Solo = (#run.Order == 1) and true or nil
	else
		payload.Ups = try(St.deps.BattleService, "UpsReport", member.Keys, member.Ups)
	end
	return payload
end

----------------------------------------------------------------------
-- Pockets
----------------------------------------------------------------------
local function freePocket()
	for i = 1, DungeonService.MAX_DUNGEONS do
		if not St.pocketBusy[i] then
			return i
		end
	end
	return nil
end

local function updateBoard()
	local info = St.deps.DungeonInfo
	local portal = type(info) == "table" and info.Portal or nil
	if not portal then
		return
	end
	local names = {}
	for name in pairs(St.board) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		if St.board[a] ~= St.board[b] then
			return St.board[a] > St.board[b]
		end
		return a < b
	end)
	local parts = {}
	for i = 1, min(K.BOARD_MAX, #names) do
		parts[#parts + 1] = names[i] .. "|" .. tostring(St.board[names[i]])
	end
	local text = table.concat(parts, ";")
	if portal:GetAttribute("DungeonBoard") ~= text then
		portal:SetAttribute("DungeonBoard", text)
		local tag = portal:FindFirstChild("GateTag", true)
		local pillLabel = tag and tag:FindFirstChild("Label", true)
		if pillLabel and pillLabel:IsA("TextLabel") then
			local line = {}
			for i = 1, min(2, #names) do
				line[#line + 1] = names[i] .. " - " .. tostring(St.board[names[i]])
			end
			pcall(function()
				pillLabel.Text = "Floors cleared here: " .. (#line > 0 and table.concat(line, ", ") or "-")
			end)
		end
	end
end

----------------------------------------------------------------------
-- Dg: the run machinery
----------------------------------------------------------------------
local function runSeed(party, floorIndex)
	return (party.Leader.UserId * 31 + St.seq * 7919 + floorIndex * 131) % 2147483647
end

local function roomInfo(run, room)
	return run.Pocket and run.Pocket.Rooms and run.Pocket.Rooms[room] or nil
end

local function wavesOf(run, room)
	local d = D()
	if room == 4 then
		return 2
	end
	local list = (run.Floor == 1) and d.Floor1Waves or d.Waves
	local w = type(list) == "table" and tonumber(list[room]) or nil
	return max(1, floor(w or 2))
end

-- the run id's attribute + the service's maps for a member
local function bindMember(run, player)
	setInBattle(player, run.Id)
	St.runOf[player] = run
	pcall(Dg.restartBind, run, player)
end

local function unbindMember(run, player)
	if St.runOf[player] == run then
		St.runOf[player] = nil
	end
	if isPlayer(player) and player:GetAttribute(ATTR_IN_BATTLE) == run.Id then
		setInBattle(player, nil)
	end
	setInFight(player, nil)
	St.strikes[player] = nil
end

local function returnHome(player)
	local info = St.deps.DungeonInfo
	local cf = type(info) == "table" and info.ReturnCFrame or nil
	if typeof(cf) ~= "CFrame" then
		cf = CFrame.new(Config.Lobby.Origin + Vector3.new(0, 4, 0))
	end
	teleport(player, cf)
end

local function newMember(run, player, spec, joinedRoom)
	local member = {
		Player = player,
		Keys = keysOf(spec),
		StartLevels = try(St.deps.BattleService, "LevelSnapshot", player, keysOf(spec)), -- the loss screen's "before"
		Spec = spec,
		Power = powerOf(spec),
		JoinedRoom = joinedRoom,
		Downed = false,
		Left = false,
		Qualified = {},
	}
	run.Members[player.UserId] = member
	run.Order[#run.Order + 1] = player.UserId
	member.Slot = #run.Order
	lootOf(run, player.UserId)
	return member
end

----------------------------------------------------------------------
-- The chest secret (lane hc-chest; the header's "The chest secret"): server-only, never sent
----------------------------------------------------------------------
local Chest = { keys = nil, n = 0, rng = nil, ROUNDS = 6, HALF = 32768 }

-- a keyed Feistel permutation of [0, 2^30) (two 15-bit halves, a squaring round function, addition mod 2^15): a
-- bijection, so distinct counters give distinct inputs; every step stays an exact integer in a double
function Chest.perm(u)
	local half = Chest.HALF
	local l, r = floor(u / half) % half, u % half
	for i = 1, Chest.ROUNDS do
		local k = Chest.keys[i]
		local a = (r + k) % 65521
		local b = (a * a + floor(k / 65536)) % 65521
		local f = (b * 40503 + k % half) % half
		l, r = r, (l + f) % half
	end
	return l * half + r
end

-- a new server's chest secret: a NEW generator from engine entropy (Util.NewRng() with no seed: never the clock, a
-- constant or a public value; never seed it, not even to steady a test), six 31-bit round keys from it mixed with a
-- GUID's hash; the counter at 0
function Dg.chestServerStart()
	Chest.rng = Util.NewRng()
	local mix = 0
	local okG, guid = pcall(function()
		return game:GetService("HttpService"):GenerateGUID(false)
	end)
	if okG and type(guid) == "string" then
		for i = 1, #guid do
			mix = (mix * 131 + string.byte(guid, i)) % 2147483647
		end
	end
	local keys = {}
	for i = 1, Chest.ROUNDS do
		keys[i] = (Chest.rng:Int(0, 2147483646) + mix * (2 * i + 1)) % 2147483647
	end
	Chest.keys, Chest.n = keys, 0
end

-- the chest input of a run's slot: drawn once (Dg.begin draws the four slots at the start), kept in the server-only
-- run table; a slot past CHEST_SLOTS (unreachable with MAX_PARTY <= CHEST_SLOTS) draws its own on first use
function Dg.chestInput(run, slot)
	run.ChestIn = run.ChestIn or {}
	local v = run.ChestIn[slot]
	if v == nil then
		if not Chest.keys then
			Dg.chestServerStart()
		end
		Chest.n = Chest.n + 1
		v = Chest.perm(Chest.n)
		run.ChestIn[slot] = v
	end
	return v
end

-- Dg.begin(party, readyOnly, restart) -> ok, runId | reason: reserves the pocket BEFORE any yield, builds the run, binds +
-- teleports the members. restart (held calls I2): the record being started: the range test off (the root test stays),
-- a refused member's one toast is the reason, the run counter moved past the ended run's chest slots (D11)
function Dg.begin(party, readyOnly, restart)
	local leader = party.Leader
	local floorIndex = party.Floor
	party.StartAt = nil
	party.WaitingReady = nil
	if party.Run then
		return false, "Your party is already in a run"
	end
	local index = freePocket()
	if not index then
		for _, uid in ipairs(party.Order) do
			local m = party.Members[uid]
			if m then
				notify(m.Player, "The dungeon is full, try again in a minute", "bad", 4)
			end
		end
		return false, "The dungeon is full, try again in a minute"
	end
	St.pocketBusy[index] = true
	if restart then
		St.seq = max(St.seq, (tonumber(restart.Seq) or 0) + K.CHEST_SLOTS - 1) + 1
	else
		St.seq = St.seq + 1
	end
	local run = {
		Id = "D" .. tostring(St.seq),
		Floor = floorIndex,
		Seed = runSeed(party, floorIndex),
		Pocket = nil,
		State = "Hall",
		Phase = nil,
		Room = 0,
		Wave = 0,
		Waves = 0,
		Members = {},
		Order = {},
		Battle = nil,
		Rooms = {},
		Paid = {},
		Loot = {},
		Started = now(),
		StateAt = now(),
		Joinable = true,
		Chests = {},
		ChestTaken = {}, -- slot -> userId: the alcove's chest that member picked (one chest, one member)
		Cleared = false,
		Party = party,
		PocketIndex = index,
		Confirm = {}, -- userId -> true: pressed E at the open door (for run.ConfirmFor = the room it leads to)
		ConfirmFor = nil,
		Transit = nil, -- true from the last press to the next room (the lock: later presses are ignored)
		TransitSeq = 0,
	}
	-- the four chests' inputs, drawn from the server-only secret at the start (lane hc-chest)
	for slot = 1, K.CHEST_SLOTS do
		Dg.chestInput(run, slot)
	end
	-- members in party order: the entry checks, the team spec fixed now
	local dropped = {}
	for _, uid in ipairs(party.Order) do
		local pm = party.Members[uid]
		if pm and isPlayer(pm.Player) then
			local isReady = pm.Ready == true or uid == leader.UserId
			if readyOnly and not isReady then
				dropped[#dropped + 1] = pm.Player
			else
				local ok, specOrWhy = canEnter(pm.Player, floorIndex, uid == leader.UserId, restart and "root" or true)
				if ok then
					newMember(run, pm.Player, specOrWhy, 1)
				else
					notify(pm.Player, tostring(specOrWhy), "bad", 4)
					dropped[#dropped + 1] = pm.Player
				end
			end
		end
	end
	for _, p in ipairs(dropped) do
		local uid = p.UserId
		if uid ~= leader.UserId then
			dropPartyMember(party, uid)
			St.partyOf[p] = nil
			if not restart then
				notify(p, "You were dropped from the party", "bad", 4)
			end
		end
	end
	if #run.Order == 0 or not run.Members[leader.UserId] then
		St.pocketBusy[index] = nil
		-- the leader could not enter: the party stays, nothing starts
		if #run.Order > 0 then
			for _, uid in ipairs(run.Order) do
				run.Members[uid] = nil
			end
		end
		markLobbyDirty()
		return false, "The leader could not enter"
	end
	-- team balance (spec 2026-10-31 s.7): room 1 of floor 1 is eased for a SOLO player on the tutorial's dungeon step; a party
	-- always gets the normal room (a late joiner drops the flag, Dg.lateJoin), so nobody farms it
	run.Eased = (#run.Order == 1 and try(St.deps.TutorialService, "IsOnStep", leader, "dungeon") == true) or nil
	local okB, pocket, whyB = pcall(St.deps.DungeonBuilder.BuildRun, index, floorIndex, run.Seed)
	if not okB or type(pocket) ~= "table" then
		St.pocketBusy[index] = nil
		warn("[DungeonService] BuildRun failed: " .. tostring(okB and whyB or pocket))
		notify(leader, "The dungeon could not open, try again", "bad", 4)
		return false, "The dungeon could not open"
	end
	run.Pocket = pocket
	run.Name = pocket.Name or ("Floor " .. tostring(floorIndex))
	run.Element = pocket.Element or "Earth"
	-- InBattle = the run id BEFORE the teleport (followers parked, portals / GoHome / obby refused)
	for _, uid in ipairs(run.Order) do
		bindMember(run, run.Members[uid].Player)
	end
	-- bug #15: the entrance cover first (the client's voxel blocks), the teleport into the hall after ENTER.Cover
	-- (Dg.finishEnter); the Transit lock holds the doors, the late joins and the confirms meanwhile
	run.Transit = true
	run.TransitSeq = (run.TransitSeq or 0) + 1
	local seq = run.TransitSeq
	local enter = { Cover = ENTER.Cover, Reveal = ENTER.Reveal, Element = run.Element, Floor = floorIndex, Name = run.Name }
	for _, m in ipairs(liveMembers(run)) do
		sendState(m.Player, "Enter", enter)
	end
	party.Run = run
	St.runs[run.Id] = run
	St.runOrder[#St.runOrder + 1] = run.Id
	run.State = "Hall"
	run.StateAt = now()
	markLobbyDirty()
	task.delay(ENTER.Cover, function()
		local ok, err = pcall(Dg.finishEnter, run, seq)
		if not ok then
			warn("[DungeonService] the dungeon entrance failed: " .. tostring(err))
			pcall(Dg.endRun, run, false, "Error")
		end
	end)
	return true, run.Id
end

-- Dg.finishEnter(run, seq) -> bool: the members into the hall under the entrance cover (once per begin)
function Dg.finishEnter(run, seq)
	if run.State ~= "Hall" or run.TransitSeq ~= seq or not run.Transit then
		return false
	end
	run.Transit = nil
	local hall = run.Pocket and run.Pocket.Hall
	for i, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m and not m.Left and isPlayer(m.Player) then
			m.Joined = now() -- (the FAR check's grace: the teleport replicates within it)
			local cf = hall and hall.Spawns and hall.Spawns[((i - 1) % 4) + 1] or CFrame.new(run.Pocket.Origin + Vector3.new(0, 4, 0))
			teleport(m.Player, cf)
		end
	end
	if countLive(run) == 0 then
		return false
	end
	sendRun(run)
	markLobbyDirty()
	return true
end

-- a late joiner enters the run in its Hall / Corridor (earlier rooms pay nothing: JoinedRoom = the next fight room)
function Dg.lateJoin(run, player)
	if run.State == "Ending" or not run.Joinable then
		return false, "That run is closed"
	end
	-- a member who LEFT keeps their record (Left, loot, Runs + 1): a second record would list them twice in run.Order and
	-- the next OpenEncounter refuses the whole party ("DuplicatePlayer")
	if run.Members[player.UserId] then
		return false, "You left this run"
	end
	if countLive(run) >= K.MAX_PARTY then
		return false, "That party is full"
	end
	local ok, spec = canEnter(player, run.Floor, false, true)
	if not ok then
		return false, spec
	end
	local joinedRoom = (run.State == "Hall") and 1 or (run.Room + ((run.Phase == "Threshold") and 0 or 1))
	local member = newMember(run, player, spec, max(1, joinedRoom))
	run.Eased = nil -- no longer solo: the normal room
	bindMember(run, player)
	local target
	if run.State == "Hall" then
		local hall = run.Pocket.Hall
		target = hall and hall.Spawns and hall.Spawns[((#run.Order - 1) % 4) + 1]
	else
		local info = roomInfo(run, run.Room)
		target = info and info.Entrance
		if run.Phase == "Walk" then
			local cleared = roomInfo(run, run.Room)
			target = cleared and cleared.Entrance or target
		end
	end
	teleport(player, target or CFrame.new(run.Pocket.Origin + Vector3.new(0, 4, 0)))
	member.Joined = now()
	sendRun(run)
	markLobbyDirty()
	return true, run.Id
end

-- Dg.enterRoom(run, room): members placed at the Entrance and the room's Run payload sent, THEN room + 1 (and its
-- corridor) built and room - 1 destroyed. (wave 6: Roblox replicates in one ordered stream, so the ~400-540 instances of
-- room + 1 built before sendRun went out AHEAD of the payload and could hold it past the client's fade: no walk-in)
function Dg.enterRoom(run, room)
	if run.State == "Ending" then
		return
	end
	local pocket = run.Pocket
	local DB = St.deps.DungeonBuilder
	if room >= 5 then
		return Dg.enterTreasure(run)
	end
	local info = DB.PlaceRoom(pocket, room)
	if not info then
		return Dg.endRun(run, false, "Error")
	end
	run.Room = room
	run.Wave = 0
	run.Waves = wavesOf(run, room)
	run.State = "Corridor"
	run.Phase = "Threshold"
	run.StateAt = now()
	run.DoorOpened = nil
	run.Joinable = room <= num(D().LateJoinLastRoom, 2) and countLive(run) < K.MAX_PARTY
	DB.SetDoor(info, "Entrance", true)
	for i, m in ipairs(liveMembers(run)) do
		m.Downed = false
		local cf = info.Entrance * CFrame.new(((i - 1) % 4) * 2.4 - 3.6, 0, 0)
		teleport(m.Player, cf)
	end
	sendRun(run)
	pcall(DB.PlaceRoom, pocket, room + 1)
	if room - 1 >= 1 then
		pcall(DB.RemoveRoom, pocket, room - 1)
	end
	markLobbyDirty()
end

-- the treasure alcove after the boss: chests closed per member, the exit after TreasureSeconds
function Dg.enterTreasure(run)
	if run.State == "Ending" then
		return
	end
	local pocket = run.Pocket
	local DB = St.deps.DungeonBuilder
	local info = DB.PlaceRoom(pocket, 5)
	if not info then
		return Dg.endRun(run, false, "Error")
	end
	run.Room = 4
	run.State = "Treasure"
	run.Phase = nil
	run.StateAt = now()
	run.Joinable = false
	-- one chest per member who qualified in at least one room (5.2: loot goes to QUALIFYING members; Y4: an AFK alt
	-- carried through the floor earns nothing, so no chest either)
	for _, m in ipairs(liveMembers(run)) do
		local uid = m.Player.UserId
		if run.Chests[uid] == nil and qualifiedAnywhere(m) then
			run.Chests[uid] = "Closed"
		end
	end
	if info then
		for i, m in ipairs(liveMembers(run)) do
			local cf = info.Spawns and info.Spawns[((i - 1) % 4) + 1] or info.Entrance
			teleport(m.Player, cf)
		end
	end
	sendRun(run)
	markLobbyDirty()
	pcall(Dg.restartBirth, run)
end

----------------------------------------------------------------------
-- Moving on: the door prompt, the per-member E, the fade, the next room (dungeon-fixes decision 2)
----------------------------------------------------------------------
-- the door the group walks to now -> prompt, targetRoom (5 = the treasure) | nil (fighting, bars still shut, a
-- transit running, the run over)
function Dg.nextDoor(run)
	if run.Transit or not run.Pocket then
		return nil
	end
	if run.State == "Hall" then
		local hall = run.Pocket.Hall
		local prompt = hall and hall.NextPrompt
		return prompt and prompt.Parent and prompt or nil, 1
	end
	if run.State == "Corridor" and run.Phase == "Walk" and run.DoorOpened then
		local prompt
		if run.Room >= 4 then
			local info = roomInfo(run, 4)
			prompt = info and info.NextPrompt
			if prompt and prompt.Parent then
				return prompt, 5
			end
			return nil
		end
		local info = roomInfo(run, run.Room + 1)
		prompt = info and info.EnterPrompt
		if prompt and prompt.Parent then
			return prompt, run.Room + 1
		end
	end
	return nil
end

-- exactly the current door's prompt is enabled (sendRun calls this at every state change)
function Dg.syncPrompt(run)
	local prompt = (run.State ~= "Ending") and Dg.nextDoor(run) or nil
	local old = run.ActivePrompt
	if old and old ~= prompt then
		pcall(function()
			old.Enabled = false
		end)
	end
	run.ActivePrompt = prompt
	if prompt and prompt.Enabled ~= true then
		pcall(function()
			prompt.Enabled = true
		end)
	end
end

-- Dg.confirm(run, player, prompt) -> ok, why: one member's E at the open door (idempotent)
function Dg.confirm(run, player, prompt)
	if run.Transit then
		return false, "Transit"
	end
	if run.State ~= "Hall" and run.State ~= "Corridor" then
		return false, "State"
	end
	local uid = player.UserId
	local m = run.Members[uid]
	if not m or m.Left then
		return false, "NotMember"
	end
	local door, target = Dg.nextDoor(run)
	if not door or door ~= prompt then
		return false, "NotNow"
	end
	local part = prompt.Parent
	local root = rootOf(player)
	if not root or typeof(part) ~= "Instance" or not part:IsA("BasePart") or (root.Position - part.Position).Magnitude > K.CONFIRM_RANGE then
		return false, "Far"
	end
	if run.ConfirmFor ~= target then
		run.Confirm = {}
		run.ConfirmFor = target
	end
	if run.Confirm[uid] then
		return true, "Already"
	end
	run.Confirm[uid] = true
	if not Dg.checkConfirm(run) then
		sendRun(run)
	end
	return true
end

-- every member still in the run (not Left; Downed ones too) pressed E -> the transit (true when it began)
function Dg.checkConfirm(run)
	if run.Transit or run.State == "Ending" then
		return false
	end
	local door, target = Dg.nextDoor(run)
	if not door or run.ConfirmFor ~= target then
		return false
	end
	local live = liveMembers(run)
	if #live == 0 then
		return false
	end
	for _, m in ipairs(live) do
		if not run.Confirm[m.Player.UserId] then
			return false
		end
	end
	return Dg.transit(run, target)
end

-- the lock, the fade to every member, the next room after FADE.Out (once: TransitSeq + the state it left from)
function Dg.transit(run, target)
	if run.Transit then
		return false
	end
	run.Transit = true
	run.TransitSeq = (run.TransitSeq or 0) + 1
	local seq = run.TransitSeq
	local from = tostring(run.State) .. ":" .. tostring(run.Room)
	local fade = { Out = FADE.Out, Hold = FADE.Hold, In = FADE.In, Room = target }
	for _, m in ipairs(liveMembers(run)) do
		sendState(m.Player, "Fade", fade)
	end
	sendRun(run)
	task.delay(FADE.Out, function()
		local ok, err = pcall(Dg.finishTransit, run, seq, target, from)
		if not ok then
			warn("[DungeonService] the room change failed: " .. tostring(err))
			pcall(Dg.endRun, run, false, "Error")
		end
	end)
	return true
end

function Dg.finishTransit(run, seq, target, from)
	if not run.Transit or run.TransitSeq ~= seq then
		return false
	end
	run.Transit = nil
	run.Confirm = {}
	run.ConfirmFor = nil
	if run.State == "Ending" or (tostring(run.State) .. ":" .. tostring(run.Room)) ~= from then
		sendRun(run)
		return false
	end
	if countLive(run) == 0 then
		return false
	end
	if target >= 5 then
		local info = roomInfo(run, 4)
		if info then
			St.deps.DungeonBuilder.SetDoor(info, "Exit", true)
		end
		Dg.enterTreasure(run)
	else
		Dg.enterRoom(run, target)
	end
	return true
end

local function spawnWave(run, wave)
	local BC = catalog()
	local BS = St.deps.BattleService
	if not BC or not run.Battle then
		return false
	end
	local n = countLive(run)
	local opts = (run.Eased == true and run.Floor == 1 and run.Room == 1) and { Eased = true } or nil
	local okW, plan = pcall(BC.DungeonWave, run.Floor, run.Room, wave, n, run.Seed, opts)
	if not okW or type(plan) ~= "table" or type(plan.Pets) ~= "table" or #plan.Pets == 0 then
		warn("[DungeonService] DungeonWave failed: " .. tostring(plan))
		return false
	end
	-- the room's spawn point when its template names one (the Throne: at the foot of the dais, not on the throne)
	local info = roomInfo(run, run.Room)
	local anchor = info and type(info.SpawnAnchor) == "table" and info.SpawnAnchor or nil
	local infos, why = BS.SpawnWave(run.Battle, plan.Pets, { Wave = wave, Name = plan.Name or ("Wave " .. tostring(wave)), Anchor = anchor })
	if not infos then
		warn("[DungeonService] SpawnWave refused: " .. tostring(why))
		return false
	end
	run.Wave = wave
	return true
end

-- Dg.startFight(run): the encounter of the current room
function Dg.startFight(run)
	if run.State ~= "Corridor" or run.Phase ~= "Threshold" then
		return false
	end
	local BS = St.deps.BattleService
	local room = run.Room
	local info = roomInfo(run, room)
	if not info or not info.Zone then
		return Dg.endRun(run, false, "Error")
	end
	local teams = {}
	for i, m in ipairs(liveMembers(run)) do
		local spec = try(BS, "TeamSpec", m.Player, m.Keys)
		if type(spec) ~= "table" then
			spec = m.Spec
		end
		m.Spec = spec
		m.Downed = false
		teams[#teams + 1] = { Player = m.Player, Spec = spec }
		-- bug #26: a member already inside the room (walked in) keeps their spot; anyone else (still in the corridor, no
		-- character, elsewhere) is placed on the Threshold line, never yanked back to the Entrance
		local root = rootOf(m.Player)
		if not (root and Dg.insideBox(info.Zone, root.Position)) then
			local line = info.Threshold and info.Threshold.Parent and (info.Threshold.CFrame * CFrame.new(((i - 1) % 4) * 2.4 - 3.6, -1, 0)) -- (the part is centred 2.5 up: a root 3 up, like the Entrance)
				or (info.Entrance * CFrame.new(((i - 1) % 4) * 2.4 - 3.6, 0, 0))
			teleport(m.Player, line)
		end
	end
	if #teams == 0 then
		return Dg.endRun(run, false, "Abandoned")
	end
	local d = D()
	local timeLimit = (run.Floor == 1) and num(d.Floor1RoomTime, 180) or num(d.RoomTime, 120)
	local waves = wavesOf(run, room)
	-- the encounter's centre is the room's FLOOR (RoomInfo.ZoneFloor; the zone part floats 6 studs above it and stays
	-- the presence box); a builder without ZoneFloor: the part's centre moved down to the floor top (FloorY)
	local floorCf = info.ZoneFloor
	if typeof(floorCf) ~= "CFrame" then
		local fy = info.Zone:GetAttribute("FloorY")
		floorCf = info.Zone.CFrame * CFrame.new(0, (finite(fy) and fy or (info.Zone.Position.Y - 6)) - info.Zone.Position.Y, 0)
	end
	-- bug #26: the followers park only now (BattleController draws the team from the Start it is about to send)
	for _, team in ipairs(teams) do
		setInFight(team.Player, true)
	end
	local id, why = BS.OpenEncounter({
		Mode = "Dungeon",
		Zone = { CFrame = floorCf, Size = info.Zone.Size, Part = info.Zone },
		Seed = run.Seed + room * 17,
		TimeLimit = timeLimit,
		Label = run.Name .. " room " .. tostring(room),
		Teams = teams,
		Extra = { Floor = run.Floor, Room = room, Wave = 1, Waves = waves, Name = run.Name, Element = run.Element, Boss = room == 4, RunId = run.Id },
		KeepInBattle = true,
		OnEnd = function(battleId, result)
			Dg.onRoomEnd(run, result, battleId)
		end,
		OnWave = function(battleId, waveIndex)
			Dg.onWave(run, waveIndex, battleId)
		end,
		OnBossHp = function(battleId, frac)
			Dg.onBossHp(run, frac, battleId)
		end,
		OnDown = function(battleId, player, livesLeft)
			Dg.onDown(run, player, livesLeft, battleId)
		end,
		OnLeave = function(battleId, player, leaveWhy)
			Dg.onLeave(run, player, leaveWhy, battleId)
		end,
	})
	if not id then
		warn("[DungeonService] OpenEncounter refused: " .. tostring(why))
		for _, m in ipairs(liveMembers(run)) do
			notify(m.Player, "The fight could not start: " .. tostring(why), "bad", 4)
		end
		return Dg.endRun(run, false, "Error")
	end
	run.Battle = id
	run.LastBattle = id
	St.runByBattle[id] = run
	run.State = "Fight"
	run.Phase = nil
	run.StateAt = now()
	run.FightAt = now()
	run.Waves = waves
	run.Wave = 1
	run.EscortSpawned = false
	run.BattleMissingSince = nil
	run.Joinable = false
	St.deps.DungeonBuilder.SetDoor(info, "Entrance", false)
	if not spawnWave(run, 1) then
		return Dg.endRun(run, false, "Error")
	end
	sendRun(run)
	markLobbyDirty()
	return true
end

function Dg.onWave(run, waveIndex, battleId)
	if run.State ~= "Fight" then
		return
	end
	if battleId and run.Battle ~= battleId then
		return
	end
	local BS = St.deps.BattleService
	-- BattleSim fires EnemiesDown per wave TEAM: the room is cleared only when no enemy at all is left (the boss room:
	-- boss AND escort down, 5.4; whichever falls last fires the EnemiesDown that clears)
	local status = try(BS, "EncounterStatus", run.Battle)
	local enemiesLeft = type(status) == "table" and tonumber(status.Enemies) or 0
	if run.Room == 4 then
		if not run.EscortSpawned then
			Dg.spawnEscort(run)
			return
		end
		if enemiesLeft > 0 then
			return
		end
		BS.FinishEncounter(run.Battle, "Cleared")
		return
	end
	if waveIndex < run.Waves then
		local id = run.Battle
		task.delay(K.NEXT_WAVE, function()
			if run.State == "Fight" and run.Battle == id then
				if spawnWave(run, waveIndex + 1) then
					sendRun(run)
				else
					BS.FinishEncounter(id, "Cleared")
				end
			end
		end)
	elseif enemiesLeft == 0 then
		BS.FinishEncounter(run.Battle, "Cleared")
	end
end

function Dg.spawnEscort(run)
	if run.State ~= "Fight" or run.EscortSpawned or run.Room ~= 4 then
		return
	end
	run.EscortSpawned = true
	if spawnWave(run, 2) then
		sendRun(run)
	end
end

function Dg.onBossHp(run, frac, battleId)
	if run.State ~= "Fight" then
		return
	end
	if battleId and run.Battle ~= battleId then
		return
	end
	if run.Room == 4 and finite(frac) and frac <= num(D().EscortAt, 0.5) then
		Dg.spawnEscort(run)
	end
end

function Dg.onDown(run, player, livesLeft, battleId)
	if run.State ~= "Fight" then
		return
	end
	if battleId and run.Battle ~= battleId then
		return
	end
	local m = isPlayer(player) and run.Members[player.UserId] or nil
	if m and not m.Left then
		m.Downed = true
		sendRun(run)
	end
end

function Dg.onLeave(run, player, why, battleId)
	if run.State ~= "Fight" then
		return
	end
	if battleId and run.Battle ~= battleId then
		return
	end
	Dg.removeMember(run, player, why or "Left")
end

-- (unguarded: Dg.grantXp calls it under pcall) one pet's level-up onto its member: member.Ups, a map by pet key of
-- { Name, Level, Ready = true | nil }, each pet once at its newest level. The MEMBER's map, never the run's: two members
-- hold the same pet keys.
function Dg.keepUp(m, key, name, level, ready)
	if type(name) ~= "string" or not finite(level) then
		return
	end
	if type(m.Ups) ~= "table" then
		m.Ups = {}
	end
	m.Ups[key] = { Name = name, Level = level, Ready = (ready == true) or nil }
end

-- Held calls C21: one pet's room XP (PetCareService.GrantXp, source "Dungeon": no level-up toast, the loot chip counts
-- them and the End names them). -> the levels gained. It runs inside payRoom / payLoss after the pay-once mark and
-- after run.Battle was cleared, so it never throws: like `try`, a missing GrantXp is 0 and a failing one is warned.
function Dg.grantXp(m, key, xp)
	local PC = St.deps.PetCareService
	if not hasFn(PC, "GrantXp") then
		return 0
	end
	local ok, given, levels, _, name, level, ready = pcall(PC.GrantXp, m.Player, key, xp, "Dungeon")
	if not ok then
		warn("[DungeonService] GrantXp failed: " .. tostring(given))
		return 0
	end
	levels = tonumber(levels) or 0
	if levels > 0 then
		pcall(Dg.keepUp, m, key, name, level, ready)
	end
	return levels
end

-- the loot of a cleared room: once per room per qualifying fighter (result.Fighters), marked before paying
function Dg.payRoom(run, room, result)
	local BC = catalog()
	local DS, TS, BS = St.deps.DataService, St.deps.TycoonService, St.deps.BattleService
	local mult = St.deps.Multipliers -- store: x2 Cash with the pass (Init deps only); Tokens and XP are not its business
	if not BC then
		return
	end
	run.Paid[room] = run.Paid[room] or {}
	local paid = run.Paid[room]
	local waves = (room == 4) and num(D().BossRoomWaves, 4) or run.Waves
	local double = try(BS, "IsDoubleRewards") == true
	for _, uid in ipairs(type(result.Fighters) == "table" and result.Fighters or {}) do
		local m = run.Members[uid]
		if m and not m.Left and (m.JoinedRoom or 1) <= room and not paid[uid] then
			paid[uid] = true
			m.Qualified[room] = true
			local income = try(TS, "IncomePerSecond", m.Player) or 0
			local okR, rewards = pcall(BC.DungeonRewards, run.Floor, room, waves, income, double)
			if okR and type(rewards) == "table" then
				local loot = lootOf(run, uid)
				local cash, tokens, xp = floor(num(rewards.Cash, 0)), floor(num(rewards.Tokens, 0)), floor(num(rewards.Xp, 0))
				cash = mult and mult.Cash(m.Player, cash, "Dungeon") or cash
				if cash > 0 then
					try(DS, "AddCash", m.Player, cash)
				end
				if tokens > 0 then
					try(DS, "AddTokens", m.Player, tokens)
				end
				local levelUps = 0
				if xp > 0 then
					for _, key in ipairs(m.Keys) do
						levelUps = levelUps + Dg.grantXp(m, key, xp)
					end
				end
				loot.Cash = loot.Cash + cash
				loot.Tokens = loot.Tokens + tokens
				loot.Xp = loot.Xp + xp
				sendState(m.Player, "Loot", { Room = room, Cash = cash, Tokens = tokens, Xp = xp, LevelUps = levelUps })
			end
		end
	end
end

-- the loss third of the room that ends a run (RealLoss: >= 20 s or >= 20% damage; never Quit / leave / disconnect / shutdown)
function Dg.payLoss(run, room, result)
	local BC = catalog()
	if not BC or type(result) ~= "table" then
		return
	end
	local dealt = 0
	if type(result.Hp) == "table" and finite(result.Hp[2]) then
		dealt = max(0, min(1, 1 - result.Hp[2]))
	end
	local okL, real = pcall(BC.RealLoss, num(result.Duration, 0), dealt)
	if not okL or not real then
		return
	end
	run.Paid[room] = run.Paid[room] or {}
	local paid = run.Paid[room]
	local waves = (room == 4) and num(D().BossRoomWaves, 4) or run.Waves
	local TS = St.deps.TycoonService
	for _, uid in ipairs(type(result.Fighters) == "table" and result.Fighters or {}) do
		local m = run.Members[uid]
		if m and not m.Left and (m.JoinedRoom or 1) <= room and not paid[uid] then
			paid[uid] = true
			local income = try(TS, "IncomePerSecond", m.Player) or 0
			local okR, rewards = pcall(BC.DungeonRewards, run.Floor, room, waves, income, false)
			local xp = okR and type(rewards) == "table" and floor(num(rewards.Xp, 0) / 3 + 0.5) or 0
			if xp > 0 then
				for _, key in ipairs(m.Keys) do
					Dg.grantXp(m, key, xp)
				end
				lootOf(run, uid).Xp = lootOf(run, uid).Xp + xp
				sendState(m.Player, "Loot", { Room = room, Cash = 0, Tokens = 0, Xp = xp, LevelUps = 0, Loss = true })
			end
		end
	end
end

-- the floor cleared: Best / Cleared / Clears inside MutateDungeon (first clears paid when it says so), chests, the board
function Dg.clearFloor(run)
	local BC = catalog()
	local DS = St.deps.DataService
	local floorIndex = run.Floor
	run.Cleared = true
	for _, m in ipairs(liveMembers(run)) do
		local qualifies = m.Qualified[4] == true and (m.Qualified[1] or m.Qualified[2] or m.Qualified[3]) == true
		local before = record(m.Player)
		local ok, first
		if qualifies then
			ok, first = try(DS, "MutateDungeon", m.Player, function(rec)
				rec.Best = max(tonumber(rec.Best) or 0, floorIndex)
				rec.Cleared = type(rec.Cleared) == "table" and rec.Cleared or {}
				rec.Cleared[floorIndex] = true
				rec.Clears = (tonumber(rec.Clears) or 0) + 1
			end)
			m.ClearedFloor = true
			m.Qualified.Floor = true
		else
			ok = try(DS, "MutateDungeon", m.Player, function(rec)
				rec.Best = max(tonumber(rec.Best) or 0, floorIndex)
			end)
		end
		m.NewBest = (tonumber(before.Best) or 0) < floorIndex
		m.Unlocked = (floorIndex < 12) and (floorIndex + 1) or nil
		if ok and first == true and qualifies and BC then
			local okF, reward = pcall(BC.DungeonFirstClear, floorIndex)
			if okF and type(reward) == "table" then
				local tokens, gems = floor(num(reward.Tokens, 0)), floor(num(reward.Gems, 0))
				if tokens > 0 then
					try(DS, "AddTokens", m.Player, tokens)
				end
				if gems > 0 then
					try(DS, "AddGems", m.Player, gems)
				end
				local loot = lootOf(run, m.Player.UserId)
				loot.Tokens = loot.Tokens + tokens
				loot.Gems = loot.Gems + gems
				m.FirstClear = { Tokens = tokens, Gems = gems } -- (held calls C21: no toast: the End card's "First clear!" note says it)
			end
		end
		if qualifies then
			local name = m.Player.Name
			if (St.board[name] or 0) < floorIndex then
				St.board[name] = floorIndex
			end
			pcall(DungeonService.FloorCleared.Fire, DungeonService.FloorCleared, m.Player, floorIndex)
		end
	end
	updateBoard()
end

-- Dg.onRoomEnd(run, result): Cleared -> loot + the bars; Wipe / Timeout -> the loss third and the end of the run
function Dg.onRoomEnd(run, result, battleId)
	if run.State ~= "Fight" then
		return
	end
	if battleId and run.Battle ~= battleId then
		return
	end
	-- bug #26: the fight is over (every reason): the followers come back
	for _, m in ipairs(liveMembers(run)) do
		setInFight(m.Player, nil)
	end
	result = type(result) == "table" and result or { Reason = "Error" }
	local room = run.Room
	local id = run.Battle
	run.Battle = nil
	if id then
		St.runByBattle[id] = nil
	end
	local reason = tostring(result.Reason or "Error")
	if reason == "Cleared" then
		Dg.payRoom(run, room, result)
		for _, m in ipairs(liveMembers(run)) do
			pcall(DungeonService.RoomCleared.Fire, DungeonService.RoomCleared, m.Player, run.Floor, room)
		end
		if room == 4 then
			Dg.clearFloor(run)
			run.LeaderAtClear = run.Party and run.Party.Leader
		end
		run.State = "Corridor"
		run.Phase = "Walk"
		run.StateAt = now()
		run.DoorOpened = false
		run.Joinable = room <= num(D().LateJoinLastRoom, 2) and countLive(run) < K.MAX_PARTY
		sendRun(run)
		markLobbyDirty()
	elseif reason == "Wipe" or reason == "Timeout" then
		Dg.payLoss(run, room, result)
		for _, m in ipairs(liveMembers(run)) do
			notify(m.Player, "Floor " .. tostring(run.Floor) .. ": the " .. tostring(run.Name) .. " got you in room " .. tostring(room) .. ". Train your team and try again!", "bad", 6)
		end
		Dg.endRun(run, false, reason)
	elseif reason == "Abandoned" then
		if countLive(run) > 0 then
			Dg.endRun(run, false, "Abandoned")
		end
	else
		Dg.endRun(run, false, reason)
	end
end

-- Dg.removeMember(run, player, why): that member only (Quit / Left / Leash / Disconnect / Kick); the last one out ends the run
function Dg.removeMember(run, player, why)
	local uid = isPlayer(player) and player.UserId or (type(player) == "number" and player) or nil
	local m = uid and run.Members[uid] or nil
	if not m or m.Left then
		return false
	end
	m.Left = true
	m.LeftWhy = why
	local BS = St.deps.BattleService
	if run.State == "Fight" and run.Battle then
		pcall(BS.RemoveEncounterTeam, run.Battle, m.Player)
	end
	if run.State == "Treasure" and run.Chests[uid] == "Closed" then
		pcall(Dg.openChest, run, m, nil, true)
	end
	pcall(function()
		try(St.deps.DataService, "MutateDungeon", m.Player, function(rec)
			rec.Runs = (tonumber(rec.Runs) or 0) + 1
		end)
	end)
	if run.State ~= "Ending" then
		sendState(m.Player, "End", endPayload(run, m, why))
	end
	unbindMember(run, m.Player)
	local party = run.Party
	if party then
		dropPartyMember(party, uid)
		-- the leader out while others fight on: the party record is re-keyed to the first live member, so the run stays
		-- listed / joinable under its new leader and the old leader may open or join another party at once
		if party.Leader == m.Player and run.State ~= "Ending" then
			local heir = nil
			for _, ouid in ipairs(run.Order) do
				local om = run.Members[ouid]
				if om and not om.Left and isPlayer(om.Player) then
					heir = om.Player
					break
				end
			end
			if heir and St.parties[uid] == party then
				St.parties[uid] = nil
				St.parties[heir.UserId] = party
				for i, id in ipairs(St.partyOrder) do
					if id == uid then
						St.partyOrder[i] = heir.UserId
					end
				end
				party.Leader = heir
				if not party.Members[heir.UserId] then
					local spec = try(St.deps.BattleService, "TeamSpec", heir)
					party.Members[heir.UserId] = { Player = heir, Ready = true, Keys = keysOf(spec), Power = powerOf(spec) }
					party.Order[#party.Order + 1] = heir.UserId
				end
				St.partyOf[heir] = party
			end
		end
	end
	if St.partyOf[m.Player] == party then
		St.partyOf[m.Player] = nil
	end
	if why ~= "Disconnect" and why ~= "Left" and isPlayer(m.Player) then
		returnHome(m.Player)
	end
	if run.State ~= "Ending" then
		run.Joinable = run.Joinable and countLive(run) < K.MAX_PARTY
		sendRun(run)
		markLobbyDirty()
		if countLive(run) == 0 then
			Dg.endRun(run, false, why == "Disconnect" and "Disconnect" or "Abandoned")
		else
			-- the others may all have pressed E at the door already: the leaver no longer holds them up
			Dg.checkConfirm(run)
		end
	end
	return true
end

-- the alcove's chest parts by slot ({} when the treasure room is not built)
local function chestParts(run)
	local info = roomInfo(run, 5)
	return info and type(info.Chests) == "table" and info.Chests or {}
end

-- the first chest nobody took (a built one first); past CHEST_SLOTS only if every chest is gone (never with
-- MAX_PARTY <= CHEST_SLOTS, but a member is never left without their drop)
function Dg.freeChest(run)
	local parts = chestParts(run)
	for slot = 1, K.CHEST_SLOTS do
		if not run.ChestTaken[slot] and parts[slot] and parts[slot].Parent then
			return slot
		end
	end
	local slot = 1
	while run.ChestTaken[slot] do
		slot = slot + 1
	end
	return slot
end

-- the picked chest: Opened / OpenedBy on the part, its prompt off for everyone, a warm glow and a burst of sparks (the
-- Blender chest is one closed mesh: an open-lid mesh is wanted, wave 3 art)
function Dg.markChest(run, slot, m)
	local part = chestParts(run)[slot]
	if not part or not part.Parent then
		return false
	end
	pcall(function()
		part:SetAttribute("Opened", true)
		part:SetAttribute("OpenedBy", m.Player.UserId)
		part:SetAttribute("OpenedByName", shortName(m.Player))
		local prompt = part:FindFirstChild("ChestPrompt")
		if prompt then
			prompt.Enabled = false
		end
		if not part:FindFirstChild("OpenGlow") then
			local glow = Instance.new("PointLight")
			glow.Name = "OpenGlow"
			glow.Color = Color3.fromRGB(255, 196, 80)
			glow.Brightness = 2
			glow.Range = 9
			glow.Shadows = false
			glow.Parent = part
			local burst = Instance.new("ParticleEmitter")
			burst.Name = "OpenBurst"
			FxSprites.Apply(burst, "Sparkle")
			burst.Color = ColorSequence.new(Color3.fromRGB(255, 214, 90))
			burst.LightEmission = 0.8
			burst.Rate = 0
			burst.Lifetime = NumberRange.new(0.6, 1.1)
			burst.Speed = NumberRange.new(6, 10)
			burst.SpreadAngle = Vector2.new(35, 35)
			burst.Size = NumberSequence.new(0.35, 0)
			burst.EmissionDirection = Enum.NormalId.Top
			burst.Parent = part
			burst:Emit(24)
		end
	end)
	return true
end

-- a member's boss chest (bug batch 2, #14): the member picks ONE of the alcove's chests; each chest is its own roll
-- (Dg.chestInput: the server-only secret, lane hc-chest), paid once (the marks are written first). auto = the 45 s exit / a member leaving: the first free
-- chest, no range check.
function Dg.openChest(run, m, slot, auto)
	local uid = m.Player.UserId
	if run.Chests[uid] ~= "Closed" then
		return false, "No chest"
	end
	run.ChestTaken = run.ChestTaken or {}
	if auto then
		slot = Dg.freeChest(run)
	else
		if not finite(slot) or slot ~= floor(slot) or slot < 1 or slot > K.CHEST_SLOTS then
			return false, "Pick a chest: walk to one and press E"
		end
		local part = chestParts(run)[slot]
		if not part or not part.Parent then
			return false, "That chest is not here"
		end
		if run.ChestTaken[slot] then
			return false, "That chest is taken, pick another one"
		end
		local root = rootOf(m.Player)
		if not root or (root.Position - part.Position).Magnitude > K.CHEST_RANGE then
			return false, "Walk to the chest first"
		end
	end
	run.Chests[uid] = "Opened"
	run.ChestTaken[slot] = uid
	m.ChestSlot = slot
	Dg.markChest(run, slot, m)
	local BC = catalog()
	local DS, TS = St.deps.DataService, St.deps.TycoonService
	local mult = St.deps.Multipliers -- store: x2 Cash with the pass on a Cash chest only
	if not BC then
		return false
	end
	local okC, chest = pcall(BC.DungeonChest, run.Floor, Dg.chestInput(run, slot))
	if not okC or type(chest) ~= "table" then
		return false
	end
	local loot = lootOf(run, uid)
	local amount = floor(num(chest.Amount, 0))
	if chest.Kind == "Cash" then
		local income = try(TS, "IncomePerSecond", m.Player) or 0
		amount = max(amount, floor(income * num(chest.Seconds, 30)))
		amount = mult and mult.Cash(m.Player, amount, "Chest") or amount
		if amount > 0 then
			try(DS, "AddCash", m.Player, amount)
		end
		loot.Cash = loot.Cash + amount
	elseif chest.Kind == "Tokens" then
		if amount > 0 then
			try(DS, "AddTokens", m.Player, amount)
		end
		loot.Tokens = loot.Tokens + amount
	elseif chest.Kind == "Gems" then
		if amount > 0 then
			try(DS, "AddGems", m.Player, amount)
		end
		loot.Gems = loot.Gems + amount
	end
	m.Chest = { Kind = chest.Kind, Amount = amount, Slot = slot }
	sendState(m.Player, "Chest", { Kind = chest.Kind, Amount = amount, Slot = slot })
	if not auto and run.State == "Treasure" then
		-- the others' cards: who still has a chest to pick
		sendRun(run)
	end
	return true, m.Chest
end

local function finishRun(run)
	if run.Finished then
		return
	end
	run.Finished = true
	for _, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m then
			pcall(function()
				if not m.Left and isPlayer(m.Player) and run.EndReason ~= "Shutdown" then
					returnHome(m.Player)
				end
			end)
			pcall(unbindMember, run, m.Player)
			pcall(function()
				-- a member who left earlier may already lead or sit in ANOTHER party: only this run's party link goes
				if St.partyOf[m.Player] == run.Party then
					St.partyOf[m.Player] = nil
				end
			end)
		end
	end
	pcall(function()
		St.deps.DungeonBuilder.FreeRun(run.PocketIndex)
	end)
	St.pocketBusy[run.PocketIndex] = nil
	St.runs[run.Id] = nil
	for i, id in ipairs(St.runOrder) do
		if id == run.Id then
			table.remove(St.runOrder, i)
			break
		end
	end
	if run.LastBattle then
		St.runByBattle[run.LastBattle] = nil
	end
	local party = run.Party
	if party and St.parties[party.Leader.UserId] == party then
		St.parties[party.Leader.UserId] = nil
		for i, id in ipairs(St.partyOrder) do
			if id == party.Leader.UserId then
				table.remove(St.partyOrder, i)
				break
			end
		end
		for _, uid in ipairs(party.Order) do
			local pm = party.Members[uid]
			if pm then
				St.partyOf[pm.Player] = nil
			end
		end
	end
	if not run.Fired then
		run.Fired = true
		local members, winners = {}, {}
		for _, uid in ipairs(run.Order) do
			members[#members + 1] = uid
			local m = run.Members[uid]
			if m and m.ClearedFloor then
				winners[#winners + 1] = uid
			end
		end
		pcall(DungeonService.RunEnded.Fire, DungeonService.RunEnded, run.Id, { Floor = run.Floor, Cleared = run.Cleared == true, Members = members, Winners = winners, Loot = run.Loot, Reason = run.EndReason })
	end
	markLobbyDirty()
end

-- Dg.endRun(run, cleared, reason, immediate): idempotent; every step in its own pcall; ALWAYS releases the members, the
-- pocket and fires RunEnded once
function Dg.endRun(run, cleared, reason, immediate)
	if run.State == "Ending" then
		return false
	end
	-- a run killed at the Treasure (the watchdog): the chests already earned open for their owners first (same mark,
	-- once); a Shutdown stays void
	if run.State == "Treasure" and reason ~= "Shutdown" then
		for _, m in ipairs(liveMembers(run)) do
			if run.Chests[m.Player.UserId] == "Closed" then
				pcall(Dg.openChest, run, m, nil, true)
			end
		end
	end
	run.State = "Ending"
	run.Phase = nil
	run.Joinable = false
	run.Transit = nil
	pcall(Dg.syncPrompt, run)
	run.EndReason = reason or (cleared and "Cleared" or "Ended")
	if cleared then
		run.Cleared = true
	end
	run.EndedAt = now()
	-- 1. the encounter, if one still runs (its OnEnd returns at once: the state is Ending)
	pcall(function()
		local id = run.Battle
		run.Battle = nil
		if id then
			St.runByBattle[id] = nil
			St.deps.BattleService.FinishEncounter(id, reason == "Shutdown" and "Shutdown" or "Abandoned")
		end
	end)
	-- 2. Runs + 1 and the End card for everyone still in
	for _, m in ipairs(liveMembers(run)) do
		setInFight(m.Player, nil)
		pcall(function()
			try(St.deps.DataService, "MutateDungeon", m.Player, function(rec)
				rec.Runs = (tonumber(rec.Runs) or 0) + 1
			end)
		end)
		pcall(function()
			sendState(m.Player, "End", endPayload(run, m, run.EndReason))
		end)
	end
	-- 3. the return after RETURN_DELAY (now on a shutdown or when nobody is left), then the release + RunEnded
	if immediate or countLive(run) == 0 or St.closing then
		pcall(finishRun, run)
	else
		task.delay(K.RETURN_DELAY, function()
			pcall(finishRun, run)
		end)
	end
	-- 4. held calls I2: this run's restart record opens its window or dies (D20)
	pcall(Dg.restartRunEnd, run)
	return true
end

----------------------------------------------------------------------
-- Parties
----------------------------------------------------------------------
local function partyOfLeader(leaderUserId)
	return St.parties[leaderUserId]
end

local function removeParty(party)
	St.parties[party.Leader.UserId] = nil
	for i, id in ipairs(St.partyOrder) do
		if id == party.Leader.UserId then
			table.remove(St.partyOrder, i)
			break
		end
	end
	for _, uid in ipairs(party.Order) do
		local pm = party.Members[uid]
		if pm and St.partyOf[pm.Player] == party then
			St.partyOf[pm.Player] = nil
		end
	end
	markLobbyDirty()
end

function DungeonService.CreateParty(player, floorIndex)
	if not isPlayer(player) then
		return false, "That player is not here"
	end
	floorIndex = whole(tonumber(floorIndex), 1, 12)
	if not floorIndex then
		return false, "Pick a floor"
	end
	if St.runOf[player] then
		return false, "Finish your dungeon run first"
	end
	if St.partyOf[player] then
		return false, "You are already in a party"
	end
	-- (safety net: the key is re-assigned to a live member when a leader leaves a run, so this never holds a running
	-- party; it is never overwritten while a run uses it)
	local old = St.parties[player.UserId]
	if old and old.Run and old.Run.State ~= "Ending" and not old.Run.Finished then
		return false, "Your old party is still in the dungeon"
	end
	if St.joinQueue[player] then
		St.joinQueue[player] = nil
	end
	local ok, why = profileReady(player)
	if not ok then
		return false, why
	end
	local rec = record(player)
	if (tonumber(rec.Best) or 0) < floorIndex - 1 then
		return false, "Clear floor " .. tostring(floorIndex - 1) .. " first"
	end
	local spec = try(St.deps.BattleService, "TeamSpec", player)
	local party = {
		Leader = player,
		Floor = floorIndex,
		Members = {},
		Order = {},
		Created = now(),
		Run = nil,
		StartAt = nil,
	}
	party.Members[player.UserId] = { Player = player, Ready = true, Keys = keysOf(spec), Power = powerOf(spec) }
	party.Order[1] = player.UserId
	St.parties[player.UserId] = party
	local listed = false
	for _, id in ipairs(St.partyOrder) do
		if id == player.UserId then
			listed = true
		end
	end
	if not listed then
		St.partyOrder[#St.partyOrder + 1] = player.UserId
	end
	St.partyOf[player] = party
	markLobbyDirty()
	return true, party
end

function DungeonService.JoinParty(player, leaderUserId)
	if not isPlayer(player) then
		return false, "That player is not here"
	end
	leaderUserId = whole(tonumber(leaderUserId), 1)
	if not leaderUserId then
		return false, "That party is gone"
	end
	if St.runOf[player] then
		return false, "Finish your dungeon run first"
	end
	local party = partyOfLeader(leaderUserId)
	if not party then
		return false, "That party is gone"
	end
	if St.partyOf[player] == party then
		return false, "You are already in that party"
	end
	if St.partyOf[player] then
		return false, "Leave your party first"
	end
	local ok, why = profileReady(player)
	if not ok then
		return false, why
	end
	if not ownsPet(player) then
		return false, "You need a pet"
	end
	-- a new JOIN replaces a pending queued join (one queue entry per player)
	St.joinQueue[player] = nil
	local run = party.Run
	if run then
		if run.State == "Ending" then
			return false, "That run is over"
		end
		local lastRoom = num(D().LateJoinLastRoom, 2)
		if run.Room > lastRoom or (run.State ~= "Hall" and run.State ~= "Corridor" and run.State ~= "Fight") then
			return false, "That party is past room " .. tostring(lastRoom)
		end
		if run.Members[player.UserId] then
			return false, "You left this run"
		end
		if countLive(run) >= K.MAX_PARTY then
			return false, "That party is full"
		end
		if run.State == "Fight" or run.Transit then
			-- 5.3: a join during a fight of room 1 / 2 (or a room change) waits (<= JOIN_QUEUE) for the corridor;
			-- tickQueue enters them there
			St.joinQueue[player] = { Party = party, Deadline = now() + K.JOIN_QUEUE }
			notify(player, "Joining when the room is cleared", "info", 4)
			markLobbyDirty()
			return true, "Queued"
		end
		local okJ, whyJ = Dg.lateJoin(run, player)
		if not okJ then
			return false, whyJ
		end
		local spec = try(St.deps.BattleService, "TeamSpec", player)
		party.Members[player.UserId] = { Player = player, Ready = true, Keys = keysOf(spec), Power = powerOf(spec) }
		party.Order[#party.Order + 1] = player.UserId
		St.partyOf[player] = party
		markLobbyDirty()
		return true, run.Id
	end
	if partyCount(party) >= K.MAX_PARTY then
		return false, "That party is full"
	end
	local spec = try(St.deps.BattleService, "TeamSpec", player)
	party.Members[player.UserId] = { Player = player, Ready = false, Keys = keysOf(spec), Power = powerOf(spec) }
	party.Order[#party.Order + 1] = player.UserId
	St.partyOf[player] = party
	notify(party.Leader, shortName(player) .. " joined your party", "info", 3)
	markLobbyDirty()
	return true, party
end

function DungeonService.LeaveParty(player)
	if St.joinQueue[player] then
		St.joinQueue[player] = nil
		markLobbyDirty()
		return true
	end
	local party = St.partyOf[player]
	if not party then
		return false, "You are not in a party"
	end
	if party.Run and St.runOf[player] then
		return false, "Use LEAVE in the run"
	end
	if party.Leader == player then
		for _, uid in ipairs(party.Order) do
			local pm = party.Members[uid]
			if pm and pm.Player ~= player then
				notify(pm.Player, "The party was disbanded", "info", 3)
			end
		end
		removeParty(party)
		return true
	end
	party.Members[player.UserId] = nil
	for i, uid in ipairs(party.Order) do
		if uid == player.UserId then
			table.remove(party.Order, i)
			break
		end
	end
	St.partyOf[player] = nil
	markLobbyDirty()
	return true
end

function DungeonService.SetReady(player, ready)
	local party = St.partyOf[player]
	if not party or party.Run then
		return false, "You are not in a party"
	end
	local pm = party.Members[player.UserId]
	if not pm then
		return false, "You are not in a party"
	end
	pm.Ready = ready == true or player == party.Leader
	markLobbyDirty()
	return true
end

function DungeonService.SetFloor(player, floorIndex)
	local party = St.partyOf[player]
	if not party or party.Leader ~= player then
		return false, "Only the leader picks the floor"
	end
	if party.Run then
		return false, "The run already started"
	end
	floorIndex = whole(tonumber(floorIndex), 1, 12)
	if not floorIndex then
		return false, "Pick a floor"
	end
	local rec = record(player)
	if (tonumber(rec.Best) or 0) < floorIndex - 1 then
		return false, "Clear floor " .. tostring(floorIndex - 1) .. " first"
	end
	party.Floor = floorIndex
	markLobbyDirty()
	return true
end

function DungeonService.KickMember(leader, userId)
	local party = St.partyOf[leader]
	if not party or party.Leader ~= leader then
		return false, "Only the leader can do that"
	end
	if party.Run then
		return false, "Not during a run"
	end
	userId = whole(tonumber(userId), 1)
	if not userId or userId == leader.UserId then
		return false, "That player is not in your party"
	end
	local pm = party.Members[userId]
	if not pm then
		return false, "That player is not in your party"
	end
	party.Members[userId] = nil
	for i, uid in ipairs(party.Order) do
		if uid == userId then
			table.remove(party.Order, i)
			break
		end
	end
	St.partyOf[pm.Player] = nil
	notify(pm.Player, "You were removed from the party", "bad", 4)
	markLobbyDirty()
	return true
end

-- StartRun(party) -> ok, runId | reason: now when everyone is ready, else the ReadyTimeout clock
function DungeonService.StartRun(party)
	if type(party) ~= "table" or not isPlayer(party.Leader) then
		return false, "That party is gone"
	end
	if party.Run then
		return false, "The run already started"
	end
	local okL, whyL = canEnter(party.Leader, party.Floor, true, true)
	if not okL then
		return false, whyL
	end
	local unready = 0
	for _, uid in ipairs(party.Order) do
		local pm = party.Members[uid]
		if pm and uid ~= party.Leader.UserId and not pm.Ready then
			unready = unready + 1
		end
	end
	if unready > 0 then
		if party.WaitingReady then
			return false, "Waiting for the party"
		end
		party.WaitingReady = true
		party.StartAt = now() + num(D().ReadyTimeout, 30)
		for _, uid in ipairs(party.Order) do
			local pm = party.Members[uid]
			if pm then
				notify(pm.Player, "Starting in " .. tostring(num(D().ReadyTimeout, 30)) .. " - press READY", "info", 4)
			end
		end
		markLobbyDirty()
		return true, "Waiting"
	end
	if party.StartAt and not party.WaitingReady then
		return false, "Starting"
	end
	party.WaitingReady = nil
	party.StartAt = now() + K.START_COUNTDOWN
	for _, uid in ipairs(party.Order) do
		local pm = party.Members[uid]
		if pm then
			notify(pm.Player, "Dungeon in " .. tostring(K.START_COUNTDOWN) .. "...", "info", 3)
		end
	end
	markLobbyDirty()
	return true, "Countdown"
end

function DungeonService.StartSolo(player, floorIndex)
	if St.runOf[player] then
		return false, "Finish your dungeon run first"
	end
	if St.partyOf[player] then
		return false, "Leave your party first"
	end
	floorIndex = whole(tonumber(floorIndex), 1, 12)
	if not floorIndex then
		return false, "Pick a floor"
	end
	local okE, whyE = canEnter(player, floorIndex, true, true)
	if not okE then
		return false, whyE
	end
	local okC, party = DungeonService.CreateParty(player, floorIndex)
	if not okC then
		return false, party
	end
	local ok, idOrWhy = Dg.begin(party)
	if not ok then
		removeParty(party)
		return false, idOrWhy
	end
	return true, idOrWhy
end

function DungeonService.Quit(player)
	local run = St.runOf[player]
	if not run then
		return false, "You are not in a run"
	end
	if run.State == "Ending" then
		return false, "The run is over"
	end
	Dg.removeMember(run, player, "Quit")
	return true
end

-- slot: the chest the member stands at (its prompt's ChestSlot); no slot opens nothing (bug batch 2, #14)
function DungeonService.OpenChest(player, slot)
	local run = St.runOf[player]
	if not run then
		return false, "You are not in a run"
	end
	if run.State ~= "Treasure" then
		return false, "No chest yet"
	end
	local m = run.Members[player.UserId]
	if not m or m.Left then
		return false, "No chest"
	end
	if run.Chests[player.UserId] == nil then
		return false, "No chest for you this run"
	end
	if run.Chests[player.UserId] ~= "Closed" then
		return false, "You already picked your chest"
	end
	return Dg.openChest(run, m, slot)
end

function DungeonService.GetRun(player)
	local run = isPlayer(player) and St.runOf[player] or nil
	if not run or run.State == "Ending" and run.Finished then
		return nil
	end
	return { RunId = run.Id, Floor = run.Floor, Room = run.Room, State = run.State, Wave = run.Wave }
end

function DungeonService.KeysInRun(player)
	local set = {}
	local run = isPlayer(player) and St.runOf[player] or nil
	local m = run and run.Members[player.UserId] or nil
	if m and not m.Left then
		for _, key in ipairs(m.Keys) do
			set[key] = true
		end
	end
	return set
end

function DungeonService.ListParties()
	local out = {}
	for _, leaderId in ipairs(St.partyOrder) do
		local party = St.parties[leaderId]
		if party then
			out[#out + 1] = { Leader = leaderId, Floor = party.Floor, Count = partyCount(party), InRun = party.Run ~= nil }
		end
	end
	return out
end

function DungeonService.ListRuns()
	local out = {}
	for _, id in ipairs(St.runOrder) do
		local run = St.runs[id]
		if run then
			out[#out + 1] = { RunId = id, Floor = run.Floor, Room = run.Room, State = run.State, Members = countLive(run), Pocket = run.PocketIndex }
		end
	end
	return out
end

function DungeonService.GetParty(player)
	return St.partyOf[player]
end

function DungeonService.RunById(runId)
	return St.runs[runId]
end

function DungeonService.Shutdown()
	St.closing = true
	pcall(Dg.restartShutdown)
	for _, id in ipairs(copyList(St.runOrder)) do
		local run = St.runs[id]
		if run then
			if run.State ~= "Ending" then
				Dg.endRun(run, false, "Shutdown", true)
			else
				pcall(finishRun, run)
			end
		end
	end
	for _, leaderId in ipairs(copyList(St.partyOrder)) do
		local party = St.parties[leaderId]
		if party then
			removeParty(party)
		end
	end
end

function DungeonService.SetClosing(flag)
	St.closing = flag == true
end

----------------------------------------------------------------------
-- The restart of a cleared run (held calls I2, lane note rev 3: "Again" / "Next" on the End card)
----------------------------------------------------------------------
-- One record per cleared run, born when the party enters the treasure room (Dg.restartBirth, the last line of
-- Dg.enterTreasure) and led by the party's leader at the clear as Dg.restartLeader names them: the one rule (D4), and
-- no heir, ever. Phases: "Wait" (the party is still inside: a tap is refused "Waiting for the party", D20), "Open" (the
-- run is over: the 30 s window and its 0.5 s grace, D22), "Pending" (the leader's tap passed the checks of 4.2: Used,
-- the floor and the start moment fixed), then dead: the new run exists, or the start failed, or the leader left the
-- game, declined or was bound to another run, or the run ended any other way, or a shutdown, or the window ended.
-- A record is a table of ids: Members (userId -> the Player object, D14), Order, Out (declined or left), Stay (userId ->
-- the time the ack was taken), Asked (sent the Go), OffSent. It holds no pocket and no party and pays nothing: the start
-- makes a party and calls Dg.begin in its restart mode (the range test off, one toast, the counter step of D11).
-- DungeonRequest: "Again" / "Next" (a = the record id; the floor comes from the record), "Stay" (b = the id; a = true:
-- a member's ack, a = false: a decline, taken before the bucket, D12). DungeonState "Restart" (4.3): { Id, Open, Role,
-- Floor, Next } at the birth, the same with For = 30 when the window opens, { Id, Go, Floor, In } at the accept,
-- { Id, Off } once to a member who is not coming. Every hook in a base path is one pcall'd call of a Dg. function.
-- RestartParty = false (D17): a record only for a run that had one member from start to end.
DungeonService.RestartParty = true

-- D21: the player's tutorial is done (TutorialService.GetState(p).Done == true; finished or skipped). No TutorialService
-- on this server = done (nobody is on it); no state yet (the save still loading) or an error = not done
function Dg.tutorialDone(p)
	local TS = St.deps.TutorialService
	if not TS then
		return true
	end
	local ok, state = pcall(function()
		return TS.GetState(p)
	end)
	return ok and type(state) == "table" and state.Done == true
end

-- D4, the whole leader rule: the leader at the clear, if they are still the same Player in the game, still in the run
-- (not Left), cleared the floor and are done with the tutorial; else nil (no record: every card is today's card)
function Dg.restartLeader(run)
	local p = run.LeaderAtClear
	if not isPlayer(p) then
		return nil
	end
	local m = type(run.Members) == "table" and run.Members[p.UserId] or nil
	if type(m) ~= "table" or m.Player ~= p or m.Left or m.ClearedFloor ~= true then
		return nil
	end
	if not Dg.tutorialDone(p) then
		return nil
	end
	return p
end

-- the birth (D20), called once in a pcall as the last line of Dg.enterTreasure: a record in phase "Wait" when the rule
-- names a leader, the server is not closing and RestartParty is on or the run had one member (D17). Its members: the
-- live members at the treasure entry who cleared the floor and are done with the tutorial; each gets the Open (no For)
function Dg.restartBirth(run)
	if St.restarts[run.Id] or St.closing then
		return nil
	end
	if DungeonService.RestartParty ~= true and #run.Order ~= 1 then
		return nil
	end
	local leader = Dg.restartLeader(run)
	if not leader then
		return nil
	end
	local rec = {
		Id = run.Id,
		Seq = tonumber(string.match(tostring(run.Id), "^D(%d+)$")) or St.seq,
		Run = run,
		Phase = "Wait",
		BornAt = now(),
		Leader = leader,
		Floor = run.Floor,
		Members = {},
		Order = {},
		Out = {},
		Stay = {},
		Asked = {},
		OffSent = {},
	}
	for _, uid in ipairs(run.Order) do
		local m = run.Members[uid]
		if m and not m.Left and isPlayer(m.Player) and m.ClearedFloor == true and (m.Player == leader or Dg.tutorialDone(m.Player)) then
			rec.Members[uid] = m.Player
			rec.Order[#rec.Order + 1] = uid
		end
	end
	St.restarts[rec.Id] = rec
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		local old = St.restartOf[p]
		if old and old ~= rec then
			-- a player holds one record: the newer one takes the link; the older one dies if they led it
			if old.Leader == p then
				Dg.restartKill(old)
			else
				Dg.restartDrop(old, p)
			end
		end
		St.restartOf[p] = rec
	end
	for _, uid in ipairs(rec.Order) do
		Dg.restartOpen(rec, rec.Members[uid], nil)
	end
	return rec
end

-- the members still in the record: the same Player in the game, not declined, not gone
function Dg.restartCount(rec)
	local n = 0
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if p and not rec.Out[uid] and isPlayer(p) then
			n = n + 1
		end
	end
	return n
end

-- the Open (4.3) to one member: forSeconds nil at the birth (the party is still inside), K.RESTART_WINDOW when the
-- window opens. Role "Solo" while one member is left; Next only for the leader, when floor + 1 exists and Best allows it
function Dg.restartOpen(rec, p, forSeconds)
	local role = (Dg.restartCount(rec) == 1 and "Solo") or (p == rec.Leader and "Leader") or "Member"
	local nextFloor = nil
	if p == rec.Leader and rec.Floor + 1 <= 12 and (tonumber(record(p).Best) or 0) >= rec.Floor then
		nextFloor = rec.Floor + 1
	end
	sendState(p, "Restart", { Id = rec.Id, Open = true, Role = role, Floor = rec.Floor, Next = nextFloor, For = forSeconds })
end

-- this member is not coming (4.3): one Off per member per record
function Dg.restartOff(rec, uid)
	if rec.OffSent[uid] then
		return
	end
	rec.OffSent[uid] = true
	local p = rec.Members[uid]
	if p and isPlayer(p) then
		sendState(p, "Restart", { Id = rec.Id, Off = true })
	end
end

-- a member out of a record that lives on (a newer record took them): out for good, their Off
function Dg.restartDrop(rec, p)
	local uid = p.UserId
	if rec.Members[uid] ~= p then
		return
	end
	rec.Out[uid] = true
	rec.Stay[uid] = nil
	Dg.restartOff(rec, uid)
end

-- the record dies (DEAD is final): an Off to every member who has not had one, except `kept` (userId -> Player: the new
-- run's members after a start), the links gone
function Dg.restartKill(rec, kept)
	if rec.Dead then
		return
	end
	rec.Dead = true
	rec.Phase = nil
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if not (kept and p and kept[uid] == p) then
			Dg.restartOff(rec, uid)
		end
	end
	if St.restarts[rec.Id] == rec then
		St.restarts[rec.Id] = nil
	end
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if p and St.restartOf[p] == rec then
			St.restartOf[p] = nil
		end
	end
end

-- the live records, oldest first
function Dg.restartList()
	local list = {}
	for _, rec in pairs(St.restarts) do
		list[#list + 1] = rec
	end
	table.sort(list, function(a, b)
		return a.Seq < b.Seq
	end)
	return list
end

-- the run's end (the hook after step 3 of Dg.endRun): a WAIT record opens its window when the run ended "Cleared",
-- "Abandoned" or "Disconnect", its leader still the same Player in the game and the server not closing; any other end
-- kills it (D20). The For goes to every member still in the record in this step, after the End cards
function Dg.restartRunEnd(run)
	local rec = St.restarts[run.Id]
	if not rec or rec.Run ~= run or rec.Phase ~= "Wait" then
		return
	end
	local why = run.EndReason
	local leader = rec.Leader
	if (why ~= "Cleared" and why ~= "Abandoned" and why ~= "Disconnect") or St.closing or not isPlayer(leader) or rec.Members[leader.UserId] ~= leader then
		Dg.restartKill(rec)
		return
	end
	rec.Phase = "Open"
	rec.EndedAt = run.EndedAt or now()
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if p and not rec.Out[uid] and isPlayer(p) then
			Dg.restartOpen(rec, p, K.RESTART_WINDOW)
		end
	end
	-- the window's end (the loop is the second net); on the timer path, a start that waits for this run's delayed
	-- finishRun is tried right after it (the same delay, scheduled after it)
	task.delay(max(0, rec.EndedAt + K.RESTART_WINDOW + K.RESTART_GRACE - now()), function()
		pcall(Dg.restartExpire, rec)
	end)
	if not run.Finished then
		task.delay(K.RETURN_DELAY, function()
			pcall(Dg.restartPoke, rec)
		end)
	end
end

-- the window ended (D22: EndedAt + 30 s + the grace): an OPEN record dies, an Off to everybody
function Dg.restartExpire(rec)
	if rec.Phase == "Open" and now() >= rec.EndedAt + K.RESTART_WINDOW + K.RESTART_GRACE - 1e-6 then
		Dg.restartKill(rec)
	end
end

-- 4.3: a member who cannot come now gets no Go: bound to a run, in a party or a join queue other than the record's own
-- ended run and its party (D19), in an obby match, a portal party or a ring battle
function Dg.restartBusy(rec, p)
	local run = St.runOf[p]
	if run and run ~= rec.Run then
		return true
	end
	local party = St.partyOf[p]
	if party and party ~= rec.Run.Party then
		return true
	end
	if St.joinQueue[p] or p:GetAttribute(ATTR_IN_MATCH) == true then
		return true
	end
	local locked = p:GetAttribute(ATTR_PORTAL_LOCKED)
	if locked ~= nil and locked ~= false and locked ~= "" then
		return true
	end
	local inBattle = p:GetAttribute(ATTR_IN_BATTLE)
	if inBattle ~= nil and inBattle ~= false and inBattle ~= "" and inBattle ~= rec.Id then
		return true
	end
	return try(St.deps.BattleService, "IsInBattle", p) == true
end

-- "Again" / "Next" (4.2): the checks in order, the first failure wins -> ok, why, silent (row 3a: no toast). Accepted:
-- Used, the Go to the leader and to every member who can come (4.3), the start moment (4.4)
function Dg.restartAccept(player, action, id)
	local t = now()
	local rec = St.restartOf[player]
	-- 2. a live record of this player, by its id (D16): waiting, pending, or open and inside the window with its grace
	if not rec or rec.Dead or type(id) ~= "string" or rec.Id ~= id or (rec.Phase == "Open" and t > rec.EndedAt + K.RESTART_WINDOW + K.RESTART_GRACE) then
		return false, "The run is over"
	end
	-- 3. that record's leader, the same Player object (D4)
	if rec.Leader ~= player then
		return false, "Only the leader starts the run"
	end
	-- 3a. the leader's tutorial is done (D21): silent, an honest client shows no plank
	if not Dg.tutorialDone(player) then
		return false, "tutorial", true
	end
	-- 3b. the party is out of the run (D20)
	if rec.Phase == "Wait" then
		return false, "Waiting for the party"
	end
	-- 4. one accepted request a record (D9)
	if rec.Used then
		return false, "Starting"
	end
	-- 5.
	if St.closing then
		return false, "The server is restarting: the dungeon will be back in a moment"
	end
	-- 6. no other run and no other party: the ended run's own binding is tolerated here, nothing else (D19); [r4] a
	-- place in another party's join queue is another party (LeaveParty takes it back)
	local bound = St.runOf[player]
	if bound and not (bound == rec.Run and bound.State == "Ending") then
		return false, "Finish your dungeon run first"
	end
	local party = St.partyOf[player]
	if (party and party ~= rec.Run.Party) or St.joinQueue[player] then
		return false, "Leave your party first"
	end
	-- 7. the floor comes from the record (a floor sent by the client is ignored)
	local target = rec.Floor + ((action == "Next") and 1 or 0)
	if not whole(target, 1, 12) then
		return false, "Pick a floor"
	end
	-- 8 to 10: pet, team, no match, no portal party, no battle (InBattle may be this record's id), the root (the range
	-- test off, D3), the save loaded, Best >= target - 1
	local ok, why = canEnter(player, target, true, "root", rec.Id)
	if not ok then
		return false, why
	end
	rec.Used = true
	rec.Phase = "Pending"
	rec.Target = target
	rec.AcceptAt = t
	-- FreeAt: the accept once the ended run let go, else the end of its RETURN_DELAY (the timer path's first 4 s)
	local freeAt = rec.Run.Finished and t or ((rec.Run.EndedAt or rec.EndedAt) + K.RETURN_DELAY)
	local others = {}
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if p and p ~= player and not rec.Out[uid] and isPlayer(p) and not Dg.restartBusy(rec, p) then
			rec.Asked[uid] = true
			others[#others + 1] = p
		end
	end
	-- In: whole seconds to the start (less the grace), counted from FreeAt (a hair of clock noise adds no second)
	local count = (freeAt - t > 1e-3) and math.ceil(freeAt - t - 1e-3) or 0
	if #others > 0 then
		count = max(K.RESTART_NOTE, count)
		rec.StartAt = max(t + K.RESTART_NOTE, freeAt) + K.RESTART_GRACE
	else
		rec.StartAt = max(t, freeAt)
	end
	sendState(player, "Restart", { Id = rec.Id, Go = true, Floor = target, In = count })
	for _, p in ipairs(others) do
		sendState(p, "Restart", { Id = rec.Id, Go = true, Floor = target, In = count })
	end
	Dg.restartArm(rec)
	return true
end

-- "Stay", false, id (the decline, D12): taken before the bucket when id is the sender's own live record; nil = it is
-- not (the request goes on through the bucket and is junk). A member's decline is final for them (one Off); the leader's
-- kills the record (one Off each); a second one changes nothing and sends nothing
function Dg.restartDecline(player, id)
	local rec = St.restartOf[player]
	if not rec or rec.Dead or type(id) ~= "string" or rec.Id ~= id then
		return nil
	end
	local uid = player.UserId
	if rec.Members[uid] ~= player then
		return nil
	end
	if rec.Leader == player then
		Dg.restartKill(rec)
		return true
	end
	if not rec.Out[uid] then
		rec.Out[uid] = true
		rec.Stay[uid] = nil
		Dg.restartOff(rec, uid)
	end
	return true
end

-- "Stay", true, id (the ack, D5 / D13): taken only while PENDING, from a member who was sent the Go (not the leader, not
-- declined), within K.RESTART_ACK of the accept; the start then waits 3.5 s from it. Too late: an Off at once, not in.
-- Anything else is junk, with no toast
function Dg.restartAck(player, id)
	local rec = St.restartOf[player]
	if not rec or rec.Dead or rec.Phase ~= "Pending" or type(id) ~= "string" or rec.Id ~= id then
		return false, "junk"
	end
	local uid = player.UserId
	if rec.Members[uid] ~= player or rec.Leader == player or rec.Out[uid] or not rec.Asked[uid] then
		return false, "junk"
	end
	if rec.Stay[uid] then
		return true
	end
	local t = now()
	if t > rec.AcceptAt + K.RESTART_ACK then
		Dg.restartOff(rec, uid)
		return false, "late"
	end
	rec.Stay[uid] = t
	if t + K.RESTART_NOTE + K.RESTART_GRACE > rec.StartAt then
		rec.StartAt = t + K.RESTART_NOTE + K.RESTART_GRACE
		Dg.restartArm(rec)
	end
	return true
end

-- the start is tried at its moment (a timer), by the 0.5 s loop, and in this very step when the moment is now
function Dg.restartArm(rec)
	local wait = rec.StartAt - now()
	if wait <= 0 then
		Dg.restartPoke(rec)
	else
		task.delay(wait, function()
			pcall(Dg.restartPoke, rec)
		end)
	end
end

-- the start moment (4.4): never before StartAt, never before the ended run let go (Finished); given up 1 s after the
-- ended run's watchdog (EndedAt + RETURN_DELAY + 3): the leader's "could not open" toast, an Off to everybody
function Dg.restartPoke(rec)
	if rec.Dead or rec.Phase ~= "Pending" then
		return false
	end
	local t = now()
	if not rec.Run.Finished then
		if t > (rec.Run.EndedAt or rec.EndedAt or t) + K.RETURN_DELAY + 3 then
			notify(rec.Leader, "The dungeon could not open, try again", "bad", 4)
			Dg.restartKill(rec)
		end
		return false
	end
	if t < rec.StartAt - 1e-6 then
		return false
	end
	-- one attempt: whatever happens in it, the record dies in it (a raise too: nothing tries again)
	rec.Phase = "Starting"
	local ok, started = pcall(Dg.restartStart, rec)
	if not ok then
		warn("[DungeonService] the restart of " .. tostring(rec.Id) .. " failed: " .. tostring(started))
		Dg.restartKill(rec)
		return false
	end
	return started == true
end

-- the leader at the start moment: the tutorial (3a, silent), then 5 to 10 of 4.2 with nothing tolerated (D19)
function Dg.restartReady(rec)
	local p = rec.Leader
	if not isPlayer(p) or not Dg.tutorialDone(p) then
		return false, nil
	end
	if St.closing then
		return false, "The server is restarting: the dungeon will be back in a moment"
	end
	if St.runOf[p] then
		return false, "Finish your dungeon run first"
	end
	if St.partyOf[p] or St.joinQueue[p] then
		return false, "Leave your party first"
	end
	if not whole(rec.Target, 1, 12) then
		return false, "Pick a floor"
	end
	return canEnter(p, rec.Target, true, "root")
end

-- forming the run (4.4): a member comes only with their ack taken, not declined, the same Player in the game, free (no
-- party, run or join queue), done with the tutorial and let in by canEnter (range off, root on). At most one toast a
-- player (4.5); the record dies in this step either way, with an Off to every member who is not in the new run
function Dg.restartStart(rec)
	local leader = rec.Leader
	local okL, whyL = Dg.restartReady(rec)
	if not okL then
		if whyL then
			notify(leader, tostring(whyL), "bad", 4)
		end
		Dg.restartKill(rec)
		return false
	end
	local members = {}
	for _, uid in ipairs(rec.Order) do
		local p = rec.Members[uid]
		if p and p ~= leader and rec.Stay[uid] and not rec.Out[uid] and isPlayer(p) and not (St.runOf[p] or St.partyOf[p] or St.joinQueue[p]) and Dg.tutorialDone(p) then
			local okE, whyE = canEnter(p, rec.Target, false, "root")
			if okE then
				members[#members + 1] = p
			else
				notify(p, tostring(whyE), "bad", 4)
			end
		end
	end
	local okC, party = DungeonService.CreateParty(leader, rec.Target)
	if not okC then
		notify(leader, tostring(party), "bad", 4)
		Dg.restartKill(rec)
		return false
	end
	-- [fix round 1] the members' rows and Dg.begin in one pcall: a raise in them must not leave this new party behind
	-- (4.4: "if Dg.begin fails for any reason, the new party is removed"); a run it registered before raising is the run
	local okCall, okB, idOrWhy = pcall(function()
		for _, p in ipairs(members) do
			local spec = try(St.deps.BattleService, "TeamSpec", p)
			party.Members[p.UserId] = { Player = p, Ready = true, Keys = keysOf(spec), Power = powerOf(spec) }
			party.Order[#party.Order + 1] = p.UserId
			St.partyOf[p] = party
		end
		return Dg.begin(party, false, rec)
	end)
	local run = (okCall and okB and St.runs[idOrWhy]) or nil
	if not run and party.Run and St.runs[party.Run.Id] == party.Run then
		run = party.Run
	end
	if not run then
		if not okCall then
			warn("[DungeonService] the restart of " .. tostring(rec.Id) .. ": Dg.begin failed: " .. tostring(okB))
		end
		-- Dg.begin toasted its reason (a raise: none); nobody stays in a party with no run (as StartSolo)
		removeParty(party)
		Dg.restartKill(rec)
		return false
	end
	local kept = {}
	for uid, m in pairs(run.Members) do
		kept[uid] = m.Player
	end
	Dg.restartKill(rec, kept)
	return true
end

-- a player leaves the game (the first line of onPlayerRemoving, D14): out of their record before anything else; the
-- leader's leaving kills it (no heir). A player who joins again is a stranger to it
function Dg.restartLeave(player)
	local rec = St.restartOf[player]
	if not rec then
		return
	end
	St.restartOf[player] = nil
	local uid = player.UserId
	if rec.Members[uid] ~= player then
		return
	end
	rec.OffSent[uid] = true -- (nothing to tell a player who is leaving)
	if rec.Leader == player then
		Dg.restartKill(rec)
		return
	end
	rec.Out[uid] = true
	rec.Stay[uid] = nil
	rec.Members[uid] = nil
end

-- every bind of a player to a run (the line in bindMember): the leader of a WAIT or OPEN record bound to another run
-- kills it (D20, 6.1). A member's bind kills nothing; the restart's own start binds a PENDING record's leader
function Dg.restartBind(run, player)
	local rec = St.restartOf[player]
	if rec and rec.Leader == player and (rec.Phase == "Wait" or rec.Phase == "Open") and rec.Run ~= run then
		Dg.restartKill(rec)
	end
end

-- the loop's part (the hook beside tickParties / tickQueue): a window that ended, a start whose moment came; a WAIT
-- record whose run let go without its run-end step (that hook raised) dies
function Dg.restartTick(t)
	for _, rec in ipairs(Dg.restartList()) do
		if rec.Phase == "Open" and t > rec.EndedAt + K.RESTART_WINDOW + K.RESTART_GRACE then
			Dg.restartKill(rec)
		elseif rec.Phase == "Pending" then
			Dg.restartPoke(rec)
		elseif rec.Phase == "Wait" and rec.Run.Finished then
			Dg.restartKill(rec)
		end
	end
end

-- a shutdown kills every record (the hook right after St.closing = true)
function Dg.restartShutdown()
	for _, rec in ipairs(Dg.restartList()) do
		Dg.restartKill(rec)
	end
end

----------------------------------------------------------------------
-- The remote ladder (type -> range -> permission -> plausibility)
----------------------------------------------------------------------
local function allow(player)
	local t = now()
	local b = St.buckets[player]
	if not b then
		b = { tokens = K.BUCKET_BURST, last = t }
		St.buckets[player] = b
	end
	b.tokens = min(K.BUCKET_BURST, b.tokens + (t - b.last) * K.BUCKET_REFILL)
	b.last = t
	if b.tokens < 1 then
		return false
	end
	b.tokens = b.tokens - 1
	return true
end

local function onCooldown(player, action)
	local cd = COOLDOWN[action]
	if not cd then
		return false
	end
	local list = St.cooldowns[player]
	if not list then
		list = {}
		St.cooldowns[player] = list
	end
	local t = now()
	if list[action] and t - list[action] < cd then
		return true
	end
	list[action] = t
	return false
end

local function refuse(player, why)
	if type(why) == "string" and why ~= "" then
		notify(player, why, "bad", 3)
	end
	return false, why
end

function DungeonService.Request(player, action, a, b)
	if not isPlayer(player) or type(action) ~= "string" or not ACTIONS[action] then
		return false, "junk"
	end
	-- held calls I2 (D12): a decline of the sender's own live restart record always lands, before the bucket
	if action == "Stay" and a == false and Dg.restartDecline(player, b) then
		return true
	end
	if not allow(player) then
		return false, "rate"
	end
	if onCooldown(player, action) then
		return false, "cooldown"
	end
	if action == "Open" then
		pushLobby(player, false)
		return true
	elseif action == "Create" then
		local ok, why = DungeonService.CreateParty(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Join" then
		local ok, why = DungeonService.JoinParty(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Leave" then
		local ok, why = DungeonService.LeaveParty(player)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Ready" then
		if type(a) ~= "boolean" then
			return false, "junk"
		end
		local ok, why = DungeonService.SetReady(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "SetFloor" then
		local ok, why = DungeonService.SetFloor(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Start" then
		local party = St.partyOf[player]
		if not party or party.Leader ~= player then
			return refuse(player, "Only the leader starts the run")
		end
		local ok, why = DungeonService.StartRun(party)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Solo" then
		local ok, why = DungeonService.StartSolo(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Quit" then
		local ok, why = DungeonService.Quit(player)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Chest" then
		-- a = the chest's slot (the prompt's ChestSlot); OpenChest checks it is free and the player stands at it
		local ok, why = DungeonService.OpenChest(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Kick" then
		local ok, why = DungeonService.KickMember(player, a)
		if not ok then
			return refuse(player, why)
		end
		return true
	elseif action == "Again" or action == "Next" then
		-- held calls I2: a = the restart record's id (lane note 4.2); the floor comes from the record
		local ok, why, silent = Dg.restartAccept(player, action, a)
		if not ok then
			if silent then
				return false, why
			end
			return refuse(player, why)
		end
		return true
	elseif action == "Stay" then
		-- held calls I2: a = true is a member's ack of record b; anything else that reaches here is junk
		if a == true then
			return Dg.restartAck(player, b)
		end
		return false, "junk"
	end
	return false, "junk"
end

----------------------------------------------------------------------
-- The 0.5 s loop: timers, the threshold, the leash, the watchdog, queued joins, countdowns, Lobby pushes
----------------------------------------------------------------------
local function insideBox(part, position)
	if not part or not part.Parent then
		return false
	end
	local rel = part.CFrame:PointToObjectSpace(position)
	local s = part.Size
	return abs(rel.X) <= s.X / 2 + 1 and abs(rel.Y) <= s.Y / 2 + 3 and abs(rel.Z) <= s.Z / 2 + 1
end
Dg.insideBox = insideBox -- (Dg.startFight: who already walked into the room)

local function tickRun(run, t)
	local d = D()
	if run.State == "Ending" then
		if not run.Finished and t - (run.EndedAt or t) > K.RETURN_DELAY + 2 then
			pcall(finishRun, run)
		end
		return
	end
	if t - run.Started > DungeonService.MaxRunSeconds(run.Floor) then
		return Dg.endRun(run, false, "Error")
	end
	-- members who left the pocket (a respawn elsewhere, an obby match)
	for _, m in ipairs(liveMembers(run)) do
		local p = m.Player
		if not isPlayer(p) then
			Dg.removeMember(run, p, "Disconnect")
		elseif p:GetAttribute(ATTR_IN_MATCH) == true then
			Dg.removeMember(run, p, "Left")
		else
			local root = rootOf(p)
			-- (wave 5: never while the entrance cover still holds the party at the gate: State Hall + Transit, before
			-- Dg.finishEnter; a late task.delay must not drop them as "Left")
			local covering = run.State == "Hall" and run.Transit and not m.Joined
			if root and run.Pocket and not covering and (root.Position - run.Pocket.Origin).Magnitude > K.FAR and t - (m.Joined or run.Started) > 1 then
				Dg.removeMember(run, p, "Left")
			end
		end
	end
	if run.State == "Ending" then
		return
	end
	if run.State == "Hall" then
		-- no HallSeconds timer: the group moves on when every member pressed E at the hall's exit (Dg.confirm)
		Dg.syncPrompt(run)
	elseif run.State == "Corridor" then
		local info = roomInfo(run, run.Room)
		if run.Phase == "Threshold" then
			local cross = false
			for _, m in ipairs(liveMembers(run)) do
				local root = rootOf(m.Player)
				if root and info and info.Threshold and insideBox(info.Threshold, root.Position) then
					cross = true
					break
				end
			end
			if cross or t - run.StateAt >= K.WALK_IN_TIMEOUT then
				Dg.startFight(run)
			end
		else
			-- after the clear: the exit bars open after Intermission (the boss room's stay shut: its exit IS the door to
			-- the treasure alcove, which has none) and the next door's EnterPrompt is enabled; no DoorTime: nobody is
			-- moved until every member pressed E there
			if not run.DoorOpened and t - run.StateAt >= num(d.Intermission, 2) then
				run.DoorOpened = true
				if info and run.Room < 4 then
					St.deps.DungeonBuilder.SetDoor(info, "Exit", true)
				end
				sendRun(run)
			end
		end
	elseif run.State == "Fight" then
		local status = run.Battle and try(St.deps.BattleService, "EncounterStatus", run.Battle) or nil
		if not status then
			run.BattleMissingSince = run.BattleMissingSince or t
			if t - run.BattleMissingSince > K.WATCHDOG_MISSING then
				return Dg.endRun(run, false, "Error")
			end
		else
			run.BattleMissingSince = nil
		end
		local info = roomInfo(run, run.Room)
		if info and info.Center then
			for _, m in ipairs(liveMembers(run)) do
				local root = rootOf(m.Player)
				if root then
					local dx, dz = root.Position.X - info.Center.X, root.Position.Z - info.Center.Z
					if math.sqrt(dx * dx + dz * dz) > K.LEASH then
						St.strikes[m.Player] = (St.strikes[m.Player] or 0) + 1
						if St.strikes[m.Player] >= K.LEASH_STRIKES then
							Dg.removeMember(run, m.Player, "Leash")
						end
					else
						St.strikes[m.Player] = nil
					end
				end
			end
		end
	elseif run.State == "Treasure" then
		if t - run.StateAt >= num(d.TreasureSeconds, 45) then
			for _, m in ipairs(liveMembers(run)) do
				if run.Chests[m.Player.UserId] == "Closed" then
					pcall(Dg.openChest, run, m, nil, true)
				end
			end
			Dg.endRun(run, true, "Cleared")
		end
	end
end

local function tickParties(t)
	for _, leaderId in ipairs(copyList(St.partyOrder)) do
		local party = St.parties[leaderId]
		if party and not party.Run and party.StartAt then
			if not isPlayer(party.Leader) then
				removeParty(party)
			else
				local allReady = true
				for _, uid in ipairs(party.Order) do
					local pm = party.Members[uid]
					if pm and uid ~= leaderId and not pm.Ready then
						allReady = false
					end
				end
				if party.WaitingReady and allReady then
					-- everyone pressed READY during the wait: the countdown proper
					party.WaitingReady = nil
					party.StartAt = t + K.START_COUNTDOWN
					markLobbyDirty()
				elseif t >= party.StartAt then
					local readyOnly = party.WaitingReady == true
					Dg.begin(party, readyOnly)
				end
			end
		end
	end
end

local function tickQueue(t)
	for player, q in pairs(St.joinQueue) do
		local party = q.Party
		local run = party and party.Run
		if not isPlayer(player) or not run or run.State == "Ending" or St.parties[party.Leader.UserId] ~= party then
			St.joinQueue[player] = nil
			if isPlayer(player) then
				notify(player, "That party moved on", "bad", 3)
			end
		elseif (run.State == "Hall" or run.State == "Corridor") and not run.Transit then
			St.joinQueue[player] = nil
			local ok, why = Dg.lateJoin(run, player)
			if ok then
				local spec = try(St.deps.BattleService, "TeamSpec", player)
				party.Members[player.UserId] = { Player = player, Ready = true, Keys = keysOf(spec), Power = powerOf(spec) }
				party.Order[#party.Order + 1] = player.UserId
				St.partyOf[player] = party
			else
				notify(player, tostring(why), "bad", 3)
			end
			markLobbyDirty()
		elseif t >= q.Deadline then
			St.joinQueue[player] = nil
			notify(player, "That party moved on", "bad", 3)
		end
	end
end

local function tick()
	local t = now()
	for _, id in ipairs(copyList(St.runOrder)) do
		local run = St.runs[id]
		if run then
			local ok, err = pcall(tickRun, run, t)
			if not ok then
				warn("[DungeonService] tick failed for " .. tostring(id) .. ": " .. tostring(err))
				pcall(Dg.endRun, run, false, "Error", true)
			end
		end
	end
	pcall(tickParties, t)
	pcall(tickQueue, t)
	pcall(Dg.restartTick, t)
	for _, p in ipairs(Players:GetPlayers()) do
		if St.lobbyDirty[p] then
			pushLobby(p, false)
		end
	end
end

----------------------------------------------------------------------
-- Init
----------------------------------------------------------------------
local function onPlayerRemoving(player)
	pcall(Dg.restartLeave, player)
	local run = St.runOf[player]
	if run then
		pcall(Dg.removeMember, run, player, "Disconnect")
	end
	local party = St.partyOf[player]
	if party then
		pcall(DungeonService.LeaveParty, player)
	end
	St.joinQueue[player] = nil
	St.buckets[player] = nil
	St.cooldowns[player] = nil
	St.toasts[player] = nil
	St.lobbyDirty[player] = nil
	St.lobbySent[player] = nil
	St.strikes[player] = nil
	St.runOf[player] = nil
	St.partyOf[player] = nil
end

local function onPromptTriggered(prompt, player)
	if typeof(prompt) ~= "Instance" or not isPlayer(player) then
		return
	end
	local action = prompt:GetAttribute("DungeonAction")
	if action ~= "Chest" and action ~= "Exit" and action ~= "Enter" then
		return
	end
	local run = St.runOf[player]
	if not run or not run.Pocket or not run.Pocket.Model or not prompt:IsDescendantOf(run.Pocket.Model) then
		return
	end
	if action == "Enter" then
		-- the door's E (decision 2): the shared bucket + a short cooldown, then Dg.confirm validates the rest
		if not allow(player) or onCooldown(player, "Enter") then
			return
		end
		Dg.confirm(run, player, prompt)
	elseif action == "Chest" then
		-- the chest's E (#14): its own slot, through the same bucket / cooldown as the remote
		DungeonService.Request(player, "Chest", prompt:GetAttribute("ChestSlot"))
	else
		DungeonService.Request(player, "Quit")
	end
end

Dg.chestServerStart() -- this server's chest secret (lane hc-chest), drawn once at load

function DungeonService.Init(deps)
	if St.initialized then
		return DungeonService
	end
	St.initialized = true
	St.deps = type(deps) == "table" and deps or {}
	local builtChests = type(St.deps.DungeonBuilder) == "table" and St.deps.DungeonBuilder.CHEST_COUNT or nil
	if builtChests ~= nil then
		assert(type(builtChests) == "number" and builtChests >= K.CHEST_SLOTS, "[DungeonService] DungeonBuilder.CHEST_COUNT ("
			.. tostring(builtChests) .. ") must be >= CHEST_SLOTS = MAX_PARTY (" .. K.CHEST_SLOTS .. "): one chest per member")
	end
	if not St.deps.DungeonInfo and hasFn(St.deps.DungeonBuilder, "GetInfo") then
		St.deps.DungeonInfo = St.deps.DungeonBuilder.GetInfo()
	end
	local remote = getRemote("DungeonRequest")
	if remote then
		St.conns[#St.conns + 1] = remote.OnServerEvent:Connect(function(player, action, a, b)
			local ok, err = pcall(DungeonService.Request, player, action, a, b)
			if not ok then
				warn("[DungeonService] request failed: " .. tostring(err))
			end
		end)
	else
		warn("[DungeonService] the DungeonRequest remote is missing (Config.Remotes)")
	end
	St.conns[#St.conns + 1] = Players.PlayerRemoving:Connect(onPlayerRemoving)
	St.conns[#St.conns + 1] = ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		pcall(onPromptTriggered, prompt, player)
	end)
	St.loop = task.spawn(function()
		while St.initialized do
			task.wait(K.LOOP)
			local ok, err = pcall(tick)
			if not ok then
				warn("[DungeonService] loop error: " .. tostring(err))
			end
		end
	end)
	pcall(function()
		game:BindToClose(function()
			DungeonService.Shutdown()
		end)
	end)
	updateBoard()
	-- LAST (C16): the run provider for BattleService's canBattle / KeysInBattle
	if hasFn(St.deps.BattleService, "SetRunProvider") then
		St.deps.BattleService.SetRunProvider({ KeysInRun = DungeonService.KeysInRun, GetRun = DungeonService.GetRun })
	end
	return DungeonService
end

return DungeonService
