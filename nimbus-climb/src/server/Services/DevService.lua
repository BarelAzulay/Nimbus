-- DevService: owner-only developer tools (Config.Dev). Lets the game's owner test everything: get every pet,
-- add tokens, restart / skip the tutorial and wipe their own data back to a brand-new player.
--
--   DevService.Init(deps)                          deps = { DataService, PetService, TutorialService, IndexService,
--                                                  BattleService, EventService, SkyService } (Phase 3: the raid
--                                                  command; the living sky: /sky)
--                                                  (pets are written into the profile the way PetService does it, and
--                                                  ProfileRebased refreshes its attributes; PetService.Refresh after
--                                                  /petlevel republishes EquippedInfo)
--   DevService.IsAllowed(player) -> bool           may yield ONCE per player for a group-owned game (group rank)
--   DevService.IsOwner(player) -> true | false | nil   the game's owner only (no Admins, no Studio rule): nil while a
--                                                  group game's rank could not be read (asked again next time); may
--                                                  yield like IsAllowed (lobby shop spec 16.6: LeaderboardService's
--                                                  Creator title; not reachable from a client)
--   DevService.Run(player, command, arg, source) -> ok, message
--                                                  the ONE entry point of the DevCommand remote and of chat:
--                                                  rate limit, permission check, validation, then the command
--   DevService.Commands                            the command names, in help order
--
-- Who is a developer (checked again on EVERY command; the client is never trusted):
--   Config.Dev.Enabled and (
--       (Config.Dev.AllowInStudio and RunService:IsStudio())          everyone while testing in Roblox Studio
--    or the game's owner: game.CreatorType == User and UserId == game.CreatorId,
--       or for a group-owned game the group's owner (GetRankInGroup(CreatorId) == 255, pcall, cached per player)
--    or player.UserId is listed in Config.Dev.Admins )
-- Allowed players get chat commands and two hints for their client, set on their PlayerGui (a PlayerGui only
-- replicates to its own player; an attribute on the Player itself would tell every client who the developers are):
--   NC_Dev = true            show the DEV button
--   NC_DevTutorial = true    show "Restart tutorial" (only when TutorialService has the Reload hook, see "tutorial")
-- They are only hints: the server checks the permission again on every command.
--
-- Commands (remote "DevCommand"(command, arg) or chat, case-insensitive):
--   allpets         one copy of every catalog pet the player does not own yet (Secret pets too), every pet marked
--                   discovered so the Pet Index fills up, then IndexService.Refresh
--   tokens [n]      DataService.AddTokens(n): n defaults to Config.Dev.GrantTokens, whole numbers only, clamped to
--                   1 .. Config.Dev.MaxTokensPerCommand (chat also takes "50,000", "50k", "1m")
--   reset           back to a brand-new player: tokens, pets, equipped pets, items, stats, Pet Index progress and
--                   rewards, Cash, Gems, home, pet levels, the battle teams (3 empty presets, preset 1 active),
--                   the battle record (trophies, trial clears, raid and PvP counters, event pets), the Phase 4 pet
--                   growth (evolution stages, training ranks and jobs), the Champion Ring record (Best 0, Runs 0),
--                   the Phase 5 Dungeon record (Best 0, no clears, Runs 0, Clears 0) and the berries (0; Settings
--                   stay: they are not progress; the Migrations markers stay: a reset player is not migrated
--                   again); the lobby spot
--                   stays assigned for this session. PetCareService.ClearSessions(player) (the live training /
--                   feeding sessions) and TycoonService.ClearCoins(player) (the coin piles) are called when those
--                   functions exist (PetCareService.ClearKitchen while the old Kitchen is still in the build).
--                   The tutorial starts again as a new player's (gift and finish
--                   reward included: the reset took those tokens) when TutorialService has the Reload hook. Without
--                   it a tutorial that already paid its gift is ended as skipped, because every step from "spin" on
--                   needs the tokens and pets the reset just took (it would wait forever); an earlier tutorial
--                   carries on. Then
--                   DataService.ProfileRebased fires so PetService republishes the equipped pets / perks and
--                   IndexService forgets the completed groups, and DataService.TeamsChanged fires for the battle
--                   services. Refused during a match and during a pet battle (player attribute InBattle).
--   tutorial        replay the tutorial from step 1. Needs the hook TutorialService.Reload(player, { Replay = true }):
--                   it drops the running tutorial and reads it again from the profile; Replay = true means the
--                   finish reward is not paid again. The stored progress goes back to step 1 with Gifted kept, so
--                   the "spin" gift is not paid again either (rewards are never paid twice). Without the hook the
--                   command is refused, nothing changes, and the panel hides the button (NC_DevTutorial).
--   skiptutorial    mark the tutorial done without the finish reward (TutorialService.HandleEvent(player, "Skip"))
--   raid [boss|end|open] boss raids: the next boss (or that boss) now, or when the running fights end (EventService.StartNow("BossRaid"));
--                   "end" ends the running fights (EventService.EndNow("BossRaid")). Touches no profile data. "open" (owner decision
--                   66) clears the developer's OWN win clock (Battle.RaidRewardAt, written over the store at the next save), so the
--                   raid closed by a win is open again at once; refused while the save is still loading.
--   berries [n]     Phase 5: DataService.AddBerries(n): n defaults to Config.Dev.GrantBerries (5000 without it),
--                   whole numbers only, clamped like tokens; the Berries attribute follows (allowed while provisional)
--   petlevel <n>    Phase 4: sets every EQUIPPED pet's level to n (1..the curve's max level, 100; XP 0) through
--                   DataService.SetPetLevel, to try "Ready to evolve!" / EVOLVE at 20 and 50 quickly. Refused with
--                   no pet equipped, a level out of range, a provisional profile. Levels only: evolution stages and
--                   training ranks are untouched.
--   sky [what]      the living sky (server/Services/SkyService; plan 2026-10-30-living-sky Task 4), for everyone in the
--                   server (the clock is Workspace attributes): /sky alone names the phase, /sky dawn|day|sunset|night
--                   starts that phase now, /sky speed <x> runs the loop x times faster (clamped 0.1..120, the loop keeps
--                   its position; not a number = refused), /sky raid <boss> previews a raid sky (a boss id or a unique
--                   start of one: "/sky raid frost"), /sky clear takes it down. Touches no profile data.
--   kick <player> [reason]   removes a player from this server (Player:Kick; the reason goes through the text filter, and a
--                   filter that fails drops it). <player> is a userId, a name or display name, a unique part is enough (exact names
--                   win); refuses yourself, an unknown or ambiguous name. Needs no profile.
--   ban <player> [reason]    a permanent ban (Players:BanAsync, Duration -1, the whole universe; the engine removes a player in
--                   the server). <player>: anyone by exact name or userId, or someone in the server by their exact display name; a
--                   part of a name only earns a hint, and a display name two players share is refused. Refuses yourself and any other developer (Config.Dev.Admins, the owner, IsAllowed for those in the
--                   server), online or offline. The API's own error is the toast; so is Players.BanningEnabled off. In Studio
--                   Roblox validates a ban but only runs it on live servers: the toast says nobody was banned.
--   unban <name|userId>      Players:UnbanAsync in the same scope, the same honest toasts.
--   evolvepets      every pet the player owns goes up one stage, free and with no level requirement (2nd evolution Epic+ only,
--                   PetCatalog.MaxEvolution): DataService.SetEvolution + PetCareService.Evolved through PetCareService.DevEvolve.
--                   The stage lives on the key, so keys, copies, teams, Equipped, Garden and running training jobs stay as they
--                   are; a stack shares its one stage. Refused in a battle like the real EVOLVE. Saved. (/evolve is the preview.)
--   levelall <n>    every pet the player owns (not only the equipped ones, unlike /petlevel) to level n (1..100, XP 0) through
--                   DataService.SetPetLevel. Refused in a battle.
--   maxpets         every pet the player owns: level 100 (the curve's top), its highest allowed evolution stage and rank 10 in all
--                   four training skills (Speed, Physique, Ability, Defense): all BattleCatalog.UnitStats reads from a pet's
--                   progress. A running training job finishes first through its real completion (the pet comes back, no refund).
--                   The tier (Golden / Rainbow) stays: it is another copy with another key. Refused in a battle. Saved.
--   speed           toggles 2x walking and running: the hint NC_DevSpeed on the developer's PlayerGui, which MovementController
--                   reads (off by default, not saved, survives a respawn, ends with the session; nothing on the server checks
--                   a character's speed outside a battle, where the client leaves it alone).
--   devhelp         three toasts listing the chat commands (the pet showcase ones, the new tools, then the others)
-- The pet showcase (nothing is saved; the pets are built on the developer's OWN client only, by
-- client/Controllers/DevPetShow.lua, through the server -> client remote DevPetShow(action, payload)):
--   pet <pet> [stage]       one pet in front of you, at stage 0 (normal, the default), 1 (evolved) or 2 (second
--                           evolution, Epic pets and up). <pet> is its name or id, spaces and case do not matter and
--                           a unique part is enough ("/pet cloudy 2"); stage words: normal, evolved, evolved2 / max.
--                           -> Spawn { PetId, Stage }
--   pets [stage]            every pet (that has the stage) lined up in front of you -> Lineup { Stage, PetIds }
--   evolve <pet|all> [stage]   the evolution animation: with no stage the whole line (normal -> evolved, then ->
--                           evolved II for Epic+), 1 = normal -> evolved, 2 = evolved -> evolved II; "all" plays
--                           every pet's evolutions one after another -> Evolve { Steps = { {PetId, From, To}, ... } }
--   fx <element> <attack> [kind|shape] [rarity] [stage]
--                           the pet attack VFX preview (plan docs/superpowers/plans/2026-10-23-pet-attack-vfx.md
--                           Task 7): a caster pet of that element (and rarity, when the catalog has one) and a dummy
--                           target 10 studs apart in front of you play client/Controllers/AttackFx. Words are
--                           shared/AttackFxCatalog's names in any case: <element> (Flame, Water...), <attack> (Melee,
--                           Ranged, Special, Element, Hurt, Ko, Victory), then in any order a special's kind (Blast,
--                           Beam...; none = the caster pet's own), an element attack's shape (Cone, Circle, Line), a
--                           rarity (default Common) and a stage (0-2 or the stage words, default 0)
--                           -> Fx { Element, Attack, Kind, Shape, Rarity, Stage }
--   clearpets               removes the showcase pets (and the fx pair) and stops an evolution -> Clear {}
-- They need no loaded profile and run while it is provisional; they change no data.
-- After every change: DataService.MarkDirty + Sync (the menu updates at once) and a side toast "DEV: ..." (kind
-- "good"); refusals get a "bad" toast. Rate limit: 4 commands per 2 seconds per player. Every command is logged with
-- print("[NimbusClimb][Dev] ...") including the UserId. Nothing yields between reading and writing the profile.
--
-- Chat: "/allpets", "/tokens 50000", "/reset", "/tutorial", "/skiptutorial", "/raid", "/sky sunset", "/petlevel 20", "/pet cloudy dragon 2",
-- "/pets 1", "/evolve all", "/fx flame ranged epic", "/clearpets", "/kick name reason", "/ban name reason", "/unban name", "/evolvepets",
-- "/levelall 50", "/maxpets", "/speed", "/devhelp", typed in the GAME's chat (not Studio's command bar). Two ways in, one
-- parser (onChatted): Player.Chatted of allowed players (the legacy chat), and one TextChatCommand per command
-- (PrimaryAlias "/<command>", children of TextChatService, made at Init when the place uses TextChatService):
-- the new chat only hands a "/" message to the game when a TextChatCommand claims it, and claimed commands stay
-- out of the public chat. Their Triggered event fires for every player; the permission check is the same.
-- The same text from the same player again within DUPLICATE_WINDOW seconds is dropped (both ways may fire).
-- Other "/" messages are left alone.
-- Studio auto grant: with Config.Dev.StudioAutoGrant in Studio, every allowed player gets allpets + tokens once per
-- server, right after their profile loads (a provisional profile waits until DataService.ProfileRebased says it
-- recovered).
-- The DevCommand listener is connected even when Config.Dev.Enabled is false (or DataService is missing): Roblox
-- queues every event fired at a RemoteEvent nobody listens to, so a switched-off build must still drop them at once
-- (Run rate-limits them and IsAllowed refuses everybody).
--
-- Persistence: DataService merges Discovered, IndexClaimed, Tutorial.Done / Gifted and best times so they only
-- ever grow (a gift can never be paid twice). reset and tutorial therefore call DataService.ResetFields for the
-- fields they rewind (reset: Discovered, IndexClaimed, best times, the rewound Tutorial, the Phase 2 Home / Tiers /
-- Hybrids / PetLevels, the Phase 3 Teams / Battle, whose cleared trials and event pets only grow, and the Phase 4
-- PetGrowth / Ring, whose stages, ranks and Best only rise in the merge; tutorial: Tutorial):
-- the next successful save writes the session's values over the stored ones, so the reset lasts with DataStores
-- on (the live game, Studio with API access) and a replay is not ended by the next autosave. Everything else
-- (tokens, pets, the old Items field, stats, ...) follows through the normal delta save.
-- While DataService.IsProvisional(player) (the profile's load failed during a DataStore outage and the real save
-- is still being read) only tokens and devhelp run: allpets, reset, tutorial and skiptutorial would work on stand-in
-- defaults, so they are refused with "your data is still loading".
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)

local DevService = {}

DevService.Commands = {
	"allpets", "tokens", "cash", "gems", "berries", "petlevel", "reset", "tutorial", "skiptutorial", "raid", "sky", "pet", "pets",
	"evolve", "fx", "clearpets", "kick", "ban", "unban", "evolvepets", "levelall", "maxpets", "speed", "devhelp",
}

local TAG = "[NimbusClimb][Dev] "
local ATTR = "NC_Dev" -- PlayerGui attribute: true for developers (a hint for the client's DEV button)
local ATTR_TUTORIAL = "NC_DevTutorial" -- PlayerGui attribute: true when "Restart tutorial" works in this build
local ATTR_SPEED = "NC_DevSpeed" -- PlayerGui attribute: true while /speed is on (MovementController reads it)
local PLAYER_GUI_WAIT = 10 -- seconds to wait for a joining player's PlayerGui
local RATE_COUNT = 4 -- commands ...
local RATE_WINDOW = 2 -- ... per this many seconds, per player
local MAX_COMMAND_LENGTH = 32
local MAX_CHAT_LENGTH = 200
local DUPLICATE_WINDOW = 0.35 -- seconds: one chat line seen twice (Player.Chatted + TextChatCommand) runs once
local GROUP_OWNER_RANK = 255
local TOAST_SECONDS = 4
local HELP_SECONDS = 8

local KNOWN = {}
for _, name in ipairs(DevService.Commands) do
	KNOWN[name] = true
end
-- the commands that still run while the profile is provisional (see the persistence note)
local PROVISIONAL_OK = {
	tokens = true, cash = true, gems = true, berries = true, raid = true, devhelp = true, pet = true, pets = true, evolve = true,
	fx = true, clearpets = true, sky = true, kick = true, ban = true, unban = true, speed = true,
}
-- the pet showcase (and the sky) never touches the profile, so it does not wait for it
local NO_PROFILE = { pet = true, pets = true, evolve = true, fx = true, clearpets = true, sky = true, kick = true, ban = true, unban = true, speed = true }
-- the commands that take a whole-number amount
local NUMERIC = { tokens = true, cash = true, gems = true, berries = true, petlevel = true, levelall = true }
-- the commands that take a value, and its type (tokens / cash / gems / berries / petlevel: a number; the showcase: the
-- rest of the chat line)
local ARG_KIND = { raid = "string", tokens = "number", cash = "number", gems = "number", berries = "number", petlevel = "number", levelall = "number", pet = "string", pets = "string", evolve = "string", fx = "string", sky = "string", kick = "string", ban = "string", unban = "string" }
-- the example value a refusal toast shows for a numeric command (50000 for the currencies), and for a text one
local ARG_EXAMPLE = { petlevel = "20", levelall = "50" }
local TEXT_EXAMPLE = { raid = "/raid lava", sky = "/sky sunset", kick = "/kick name reason", ban = "/ban name reason", unban = "/unban name" }
local MAX_ARG_LENGTH = 48
local MAX_REASON_ARG_LENGTH = 180 -- /kick and /ban: a name and a reason
local DEFAULT_MAX_PET_LEVEL = 100 -- /petlevel's cap when neither PetCatalog nor TycoonCatalog names one
local TRAINING_SKILLS = { "Speed", "Physique", "Ability", "Defense" } -- PetGrowth[key][skill] = rank (BattleCatalog.UnitStats reads them)
local DEFAULT_MAX_RANK = 10
local KICK_TEXT = "You were removed from this server by the game's developer."
local BAN_TEXT = "You are banned from this game."
local MAX_ERROR_TEXT = 70 -- an API error in a toast (they fit a side toast; the whole error goes to the output)
local MAX_USER_ID = 2 ^ 53
-- the commands that act on other players: their success is a "good" toast, though no data changed
local GOOD_TOAST = { kick = true, ban = true, unban = true }
local STAGE_NAMES = { [0] = "Normal", [1] = "Evolved", [2] = "Evolved II" }
local STAGE_WORDS = {
	["0"] = 0, normal = 0, base = 0,
	["1"] = 1, evolved = 1, evo = 1, e1 = 1,
	["2"] = 2, evolved2 = 2, evo2 = 2, e2 = 2, ii = 2, second = 2, max = 2,
}

----------------------------------------------------------------------
-- Collaborators (other engineers' modules: every use is guarded)
----------------------------------------------------------------------

local function loadModule(parent, name)
	local module = parent and parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	warn("[DevService] could not load " .. name .. ": " .. tostring(result))
	return nil
end

local PetCatalog = loadModule(Shared, "PetCatalog")
local PetBuilder = nil -- loaded on the first showcase command (MaxEvolution)
local AttackFxCatalog = nil -- loaded on the first /fx (its name lists validate the words)
local DataService = nil
local TutorialService = nil
local IndexService = nil
local EventService = nil -- Phase 3: /raid
local BattleService = nil
local PetService = nil -- Phase 4: /petlevel republishes EquippedInfo
local SkyService = nil -- the living sky: /sky

local function hasFunction(module, name)
	return type(module) == "table" and type(module[name]) == "function"
end

local function hasSignal(module, name)
	return type(module) == "table" and type(module[name]) == "table" and type(module[name].Connect) == "function"
end

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------

local rankCache = {} -- [player] = true / false: group owner (only successful GetRankInGroup answers are cached)
local devs = {} -- [player] = true: allowed when they joined (only decides who hears "slow down"; never a permission)
local recent = {} -- [player] = { os.clock() of the commands accepted in the current window }
local rateWarned = {} -- [player] = os.clock() of the last "slow down" toast
local chatConns = {} -- [player] = Chatted connection
local lastChat = {} -- [player] = { Text, At }: the last chat line handled (duplicates are dropped)
local chatCommandsMade = false
local autoGranted = {} -- [userId] = true once the Studio auto grant ran in this server
local initialized = false
local ready = false -- Init finished with the tools on (Config.Dev.Enabled and a DataService)

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------

local function isLivePlayer(player)
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players
end

local function devConfig()
	if type(Config.Dev) == "table" then
		return Config.Dev
	end
	return {}
end

local function isWhole(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

local function commas(n)
	local ok, text = pcall(Util.Commas, n)
	if ok and type(text) == "string" then
		return text
	end
	return tostring(n)
end

local function who(player)
	return "UserId " .. tostring(player.UserId) .. " (" .. tostring(player.Name) .. ")"
end

-- An untrusted command name made safe for the log.
local function printable(value)
	if type(value) ~= "string" then
		return "<" .. type(value) .. ">"
	end
	return (string.gsub(string.sub(value, 1, MAX_COMMAND_LENGTH), "[^%w_%-]", "?"))
end

local function log(player, source, command, arg, outcome)
	local argText = ""
	if arg ~= nil then
		if type(arg) == "number" then
			argText = " " .. tostring(arg)
		else
			argText = " <" .. type(arg) .. ">"
		end
	end
	print(TAG .. who(player) .. " via " .. tostring(source) .. ": " .. printable(command) .. argText .. " -> " .. outcome)
end

local function notify(player, text, kind, duration)
	if not isLivePlayer(player) then
		return
	end
	local ok, remote = pcall(Remotes.Get, "Notify")
	if ok and remote then
		local sent, err = pcall(function()
			remote:FireClient(player, text, kind or "info", duration or TOAST_SECONDS)
		end)
		if not sent then
			warn("[DevService] Notify failed: " .. tostring(err))
		end
	end
end

local function getProfile(player)
	if not hasFunction(DataService, "GetProfile") then
		return nil
	end
	local ok, profile = pcall(DataService.GetProfile, player)
	if ok and type(profile) == "table" then
		return profile
	end
	return nil
end

local function markDirtyAndSync(player)
	if hasFunction(DataService, "MarkDirty") then
		DataService.MarkDirty(player)
	end
	if hasFunction(DataService, "Sync") then
		DataService.Sync(player)
	end
end

-- true while the player's profile holds stand-in defaults (its load failed during a DataStore outage)
local function isProvisional(player)
	if not hasFunction(DataService, "IsProvisional") then
		return false
	end
	local ok, provisional = pcall(DataService.IsProvisional, player)
	return ok and provisional == true
end

-- Asks DataService to write the session's values of these fields over the stored ones at the next save (they are
-- merged so they only ever grow otherwise, which would undo the reset). See the persistence note in the header.
local function overwriteStored(player, fields)
	if not hasFunction(DataService, "ResetFields") then
		return
	end
	local ok, err = pcall(DataService.ResetFields, player, fields)
	if not ok then
		warn("[DevService] DataService.ResetFields failed: " .. tostring(err))
	end
end

-- Empties a table in place (other modules may hold a reference to it).
local function wipe(t)
	if type(t) ~= "table" then
		return
	end
	for key in pairs(t) do
		t[key] = nil
	end
end

-- The profile table at holder[field], created when missing.
local function tableField(holder, field)
	local t = holder[field]
	if type(t) ~= "table" then
		t = {}
		holder[field] = t
	end
	return t
end

----------------------------------------------------------------------
-- Who may use the tools
----------------------------------------------------------------------

-- Owner of a group-owned game: rank 255 in that group -> true | false | nil. GetRankInGroup is a web call, so it runs in
-- a pcall and only a real answer is cached; a failure answers nil (unknown: tried again on the next command or ask).
local function isGroupOwner(player, groupId)
	if type(groupId) ~= "number" or groupId <= 0 then
		return false
	end
	local cached = rankCache[player]
	if cached ~= nil then
		return cached
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(groupId)
	end)
	if not ok then
		print(TAG .. "could not read the group rank of " .. who(player) .. ": " .. tostring(rank))
		return nil
	end
	local owner = rank == GROUP_OWNER_RANK
	if player.Parent == Players then
		rankCache[player] = owner -- never cache a player who left while we asked
	end
	return owner
end

local function isOwner(player)
	local creatorType = game.CreatorType
	local creatorId = game.CreatorId
	if creatorType == Enum.CreatorType.User then
		return type(creatorId) == "number" and creatorId > 0 and player.UserId == creatorId
	elseif creatorType == Enum.CreatorType.Group then
		return isGroupOwner(player, creatorId)
	end
	return false
end

local function isAdminId(userId, admins)
	if type(admins) ~= "table" then
		return false
	end
	for key, value in pairs(admins) do
		-- a list of UserIds (numbers or digit strings), or a map { [UserId] = true }
		if tonumber(value) == userId or (value == true and tonumber(key) == userId) then
			return true
		end
	end
	return false
end

local function isAdmin(player, admins)
	return isAdminId(player.UserId, admins)
end

function DevService.IsAllowed(player)
	if not isLivePlayer(player) then
		return false
	end
	local dev = devConfig()
	if dev.Enabled ~= true then
		return false
	end
	if dev.AllowInStudio == true and RunService:IsStudio() then
		return true
	end
	if isAdmin(player, dev.Admins) then
		return true
	end
	return isOwner(player) == true -- a group rank that could not be read (nil) is "not allowed" for now
end

-- The game's owner only (lobby shop spec 16.6, the Creator title): a User game's creator, or rank 255 in the group that
-- owns a group game. Never Config.Dev.Admins, never Studio's AllowInStudio, works with the tools switched off.
function DevService.IsOwner(player)
	if not isLivePlayer(player) then
		return false
	end
	return isOwner(player)
end

-- Sliding window: true when another command fits into the last RATE_WINDOW seconds.
local function takeSlot(player)
	local now = os.clock()
	local kept = {}
	for _, at in ipairs(recent[player] or {}) do
		if now - at < RATE_WINDOW then
			kept[#kept + 1] = at
		end
	end
	if #kept >= RATE_COUNT then
		recent[player] = kept
		return false
	end
	kept[#kept + 1] = now
	recent[player] = kept
	return true
end

----------------------------------------------------------------------
-- Commands. Each one: (player, profile, arg) -> ok, message, changed. None of them yields.
----------------------------------------------------------------------

-- TutorialService.Reload(player, opts): drops the running tutorial and reads it again from the profile
-- (opts.Replay = true: do not pay the finish reward again). nil while TutorialService has no such hook.
local function tutorialReloader()
	if hasFunction(TutorialService, "Reload") then
		return TutorialService.Reload
	end
	return nil
end

-- Puts the stored tutorial back to step 1 and lets TutorialService read it again.
-- A reset is a brand-new player (the gift's tokens are gone, so the gift and the finish reward are paid again);
-- a restart is a replay: Gifted stays as it is and Replay asks TutorialService not to pay the finish reward again.
local function rewindTutorial(player, profile, reload, isReset)
	local tutorial = tableField(profile, "Tutorial")
	tutorial.Step = 1
	tutorial.Done = false
	if isReset then
		tutorial.Gifted = false
	end
	if reload then
		local ok, err = pcall(reload, player, { Replay = not isReset })
		if not ok then
			warn("[DevService] TutorialService.Reload failed: " .. tostring(err))
		end
	end
end

-- Reset without the Reload hook: a tutorial that already paid its gift is skipped (no finish reward), because
-- every step from "spin" on needs the tokens and pets the reset just took. Returns the note for the toast.
local function settleTutorialAfterReset(player, profile)
	local tutorial = profile.Tutorial
	if type(tutorial) ~= "table" or tutorial.Gifted ~= true or tutorial.Done == true then
		return "" -- not started on the gift yet (it carries on and pays the gift) or already finished
	end
	if not hasFunction(TutorialService, "HandleEvent") then
		return ""
	end
	local ok, skipped = pcall(TutorialService.HandleEvent, player, "Skip")
	if not ok then
		warn("[DevService] TutorialService.HandleEvent failed: " .. tostring(skipped))
		return ""
	end
	if skipped == true then
		return " (tutorial skipped)"
	end
	return ""
end

local function cmdAllPets(player, profile)
	if not PetCatalog or type(PetCatalog.Pets) ~= "table" then
		return false, "the pet catalog is missing"
	end
	local pets = tableField(profile, "Pets")
	local added, total = 0, 0
	for _, def in ipairs(PetCatalog.Pets) do
		if type(def) == "table" and type(def.Id) == "string" then
			total = total + 1
			local owned = pets[def.Id]
			if type(owned) ~= "number" or owned < 1 then
				pets[def.Id] = 1
				added = added + 1
			end
			if hasFunction(DataService, "MarkDiscovered") then
				DataService.MarkDiscovered(player, def.Id)
			end
		end
	end
	if hasFunction(IndexService, "Refresh") then
		local ok, err = pcall(IndexService.Refresh, player)
		if not ok then
			warn("[DevService] IndexService.Refresh failed: " .. tostring(err))
		end
	end
	if added == 0 then
		return true, "you already own all " .. total .. " pets", false
	end
	return true, "you got " .. added .. " new pets: all " .. total .. " are yours!", true
end

local function cmdTokens(player, profile, arg)
	local dev = devConfig()
	local amount = arg
	if amount == nil then
		amount = isWhole(dev.GrantTokens) and dev.GrantTokens or 1000000
	end
	if not isWhole(amount) then
		return false, "tokens needs a whole number, like /tokens 50000"
	end
	local maxAmount = isWhole(dev.MaxTokensPerCommand) and dev.MaxTokensPerCommand or 100000000
	amount = math.max(1, math.min(amount, math.max(1, maxAmount)))
	if not hasFunction(DataService, "AddTokens") then
		return false, "tokens are unavailable right now"
	end
	DataService.AddTokens(player, amount)
	return true, "+" .. commas(amount) .. " Cloud Tokens", true
end

-- Phase 2 currencies (tycoon Cash and premium Gems) for testing the homes, fusion and the gem roulettes.
local function grantCurrency(player, arg, label, configKey, fallback, adder)
	local dev = devConfig()
	local amount = arg
	if amount == nil then
		amount = isWhole(dev[configKey]) and dev[configKey] or fallback
	end
	if not isWhole(amount) then
		return false, label .. " needs a whole number, like /" .. string.lower(label) .. " 50000"
	end
	local maxAmount = isWhole(dev.MaxTokensPerCommand) and dev.MaxTokensPerCommand or 100000000
	amount = math.max(1, math.min(amount, math.max(1, maxAmount)))
	if not hasFunction(DataService, adder) then
		return false, label .. " is unavailable in this build"
	end
	DataService[adder](player, amount)
	return true, "+" .. commas(amount) .. " " .. label, true
end

local function cmdCash(player, profile, arg)
	return grantCurrency(player, arg, "Cash", "GrantCash", 1000000, "AddCash")
end

local function cmdGems(player, profile, arg)
	return grantCurrency(player, arg, "Gems", "GrantGems", 1000, "AddGems")
end

-- Phase 5: /berries <n> adds whole berries through DataService.AddBerries (Config.Dev.GrantBerries, else 5000)
local function cmdBerries(player, profile, arg)
	return grantCurrency(player, arg, "Berries", "GrantBerries", 5000, "AddBerries")
end

local function cmdReset(player, profile)
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return false, "leave the match first, then reset"
	end
	-- Phase 3: BattleService sets InBattle (the battle id) while the player's team fights
	local battleId = player:GetAttribute(Config.Attr.InBattle or "InBattle")
	if battleId ~= nil and battleId ~= false and battleId ~= "" and battleId ~= 0 then
		return false, "leave the battle first, then reset"
	end
	local reload = tutorialReloader()
	-- tokens through the public API so the HUD attribute and the leaderboard follow
	if hasFunction(DataService, "SpendTokens") and hasFunction(DataService, "GetTokens") then
		DataService.SpendTokens(player, DataService.GetTokens(player))
	end
	profile.Tokens = 0
	wipe(tableField(profile, "Pets"))
	wipe(tableField(profile, "Equipped"))
	wipe(tableField(profile, "Items")) -- HUD cleanup: the obby items are gone; the stored field stays empty (harmless)
	local stats = tableField(profile, "Stats")
	stats.Matches, stats.Wins, stats.TokensEarned, stats.Spins = 0, 0, 0, 0
	wipe(tableField(stats, "BestTimes"))
	wipe(tableField(profile, "Discovered"))
	wipe(tableField(profile, "IndexClaimed"))
	profile.Cash = 0
	profile.Gems = 0
	-- Phase 2: the tycoon home (stations, garden, gym, collector), fused copies, food and pet levels go too
	local home = tableField(profile, "Home")
	home.Level, home.Prestige = 0, 0
	home.CollectorCash = 0
	wipe(tableField(home, "Rooms"))
	wipe(tableField(home, "Stations"))
	wipe(tableField(home, "Garden"))
	wipe(tableField(home, "Gym"))
	wipe(tableField(profile, "PetLevels"))
	wipe(tableField(profile, "Tiers"))
	wipe(tableField(profile, "Hybrids"))
	wipe(tableField(profile, "Food"))
	-- Phase 4: evolution stages, training ranks and running jobs go; the Champion Ring record starts over; the
	-- Migrations markers stay (a reset player is not migrated a second time: there is nothing old to migrate)
	wipe(tableField(profile, "PetGrowth"))
	local ring = tableField(profile, "Ring")
	wipe(ring)
	ring.Best, ring.Runs = 0, 0
	-- lobby shop (spec 5.2 / 6; review round 1): the Secret Roulette pity starts over (7 spins to the next forced Secret)
	local pity = tableField(profile, "Pity")
	wipe(pity)
	pity.Secret = { Spins = 0, Hit = 0 }
	-- Phase 5: the Dungeon record starts over and the berries go (Settings stay: they are not progress)
	local dungeon = tableField(profile, "Dungeon")
	wipe(dungeon)
	dungeon.Best, dungeon.Cleared, dungeon.Runs, dungeon.Clears = 0, {}, 0, 0
	profile.Berries = 0
	-- Store build: the daily gifts (streak, play-day) and the Trove asks start over; Store (bought packs, passes seen,
	-- potion ends) is kept: Robux
	local daily = tableField(profile, "Daily")
	wipe(daily)
	daily.Streak, daily.Paid, daily.LastClaimAt, daily.Weeks, daily.Pet = 0, 0, 0, 0, false
	daily.PlayStart, daily.PlaySec, daily.PlayClaimed = 0, 0, {}
	wipe(tableField(profile, "Trove"))
	if Config.Attr.Berries and player:GetAttribute(Config.Attr.Berries) ~= nil then
		player:SetAttribute(Config.Attr.Berries, 0)
	end
	-- the live session state of the other services: training / feeding sessions (Phase 4 PetCareService.ClearSessions;
	-- the old Kitchen's ClearKitchen while that build is still here) and the coin piles (TycoonService.ClearCoins)
	local care = loadModule(script.Parent, "PetCareService")
	if hasFunction(care, "ClearSessions") then
		pcall(care.ClearSessions, player)
	elseif hasFunction(care, "ClearKitchen") then
		pcall(care.ClearKitchen, player)
	end
	local tycoon = loadModule(script.Parent, "TycoonService")
	if hasFunction(tycoon, "ClearCoins") then
		pcall(tycoon.ClearCoins, player)
	end
	-- Phase 3: the battle teams (3 empty presets, preset 1 active) and the battle record (trophies, trial clears, raid /
	-- PvP counters, event pets), in the shape DataService keeps them
	local teams = tableField(profile, "Teams")
	wipe(teams)
	teams.Presets = { {}, {}, {} }
	teams.Active = 1
	if hasFunction(DataService, "SyncEquipped") then
		DataService.SyncEquipped(player)
	end
	local battle = tableField(profile, "Battle")
	wipe(battle)
	for _, field in ipairs({ "Trophies", "TrialBest", "Raids", "RaidBestDamage", "PvPWins", "PvPLosses" }) do
		battle[field] = 0
	end
	battle.TrialCleared = {}
	battle.EventPets = {}
	for _, attr in ipairs({ Config.Attr.Cash, Config.Attr.Gems }) do
		if attr and player:GetAttribute(attr) ~= nil then
			player:SetAttribute(attr, 0)
		end
	end
	-- the tutorial: a new player's again when TutorialService can re-read it (or the build has none); otherwise
	-- it must not wait forever on a step that needs what was just wiped
	local tutorialNote = ""
	local rewound = reload ~= nil or not TutorialService
	-- the grow-only fields are written over the store at the next save (the store would merge them back otherwise)
	overwriteStored(player, {
		Discovered = true,
		IndexClaimed = true,
		BestTimes = true,
		Tutorial = rewound,
		-- Phase 2: a higher stored prestige would otherwise win the Home merge and bring the old home back
		Home = true,
		Tiers = true,
		Hybrids = true,
		PetLevels = true,
		-- Phase 3: cleared trials and event pets only grow and best values only rise in the merge
		Teams = true,
		Battle = true,
		-- Phase 4: evolution stages, training ranks and the ring record only rise in the merge (Migrations are kept)
		PetGrowth = true,
		Ring = true,
		-- Phase 5: Dungeon Best / Cleared only grow in the merge (Berries travel as a delta, Settings stay)
		Dungeon = true,
		-- Store build: the Daily pair / Play group merge as maxima and the Trove asks as a union (Store is kept)
		Daily = true,
		Trove = true,
		-- lobby shop: Pity.Secret.Hit merges as the maximum and would come back
		Pity = true,
	})
	if rewound then
		rewindTutorial(player, profile, reload, true)
	else
		tutorialNote = settleTutorialAfterReset(player, profile)
	end
	-- the profile changed underneath every other service: PetService republishes the equipped pets and perks,
	-- IndexService forgets the completed groups (execute() then marks it dirty and syncs it to the client)
	if hasSignal(DataService, "ProfileRebased") then
		DataService.ProfileRebased:Fire(player, profile)
	end
	-- Phase 3: the battle services re-read the (now empty) teams
	if hasSignal(DataService, "TeamsChanged") then
		DataService.TeamsChanged:Fire(player)
	end
	return true, "data reset: you are a brand-new player" .. tutorialNote, true
end

local function cmdTutorial(player, profile)
	local reload = tutorialReloader()
	if not reload then
		return false, "Restart tutorial is not in this build yet"
	end
	overwriteStored(player, { Tutorial = true }) -- Done would otherwise stick in the store and end the replay
	rewindTutorial(player, profile, reload, false)
	return true, "the tutorial starts again from step 1", true
end

local function cmdSkipTutorial(player, profile)
	if hasFunction(TutorialService, "HandleEvent") then
		local ok, success, reason = pcall(TutorialService.HandleEvent, player, "Skip")
		if not ok then
			warn("[DevService] TutorialService.HandleEvent failed: " .. tostring(success))
			return false, "the tutorial could not be skipped"
		end
		if success ~= true then
			return false, string.lower(tostring(reason or "the tutorial could not be skipped"))
		end
		return true, "tutorial skipped (no finish reward)", true
	end
	-- no TutorialService in this build: just store it as done
	local tutorial = tableField(profile, "Tutorial")
	if tutorial.Done == true then
		return false, "the tutorial is already finished"
	end
	tutorial.Done = true
	return true, "tutorial skipped (no finish reward)", true
end

-- Phase 4: the top of the pet XP curve (PetCatalog.MaxPetLevel, else TycoonCatalog.PetXp.MaxLevel, else 100)
local function maxPetLevel()
	if PetCatalog and hasFunction(PetCatalog, "MaxPetLevel") then
		local ok, top = pcall(PetCatalog.MaxPetLevel)
		if ok and isWhole(top) and top >= 1 then
			return top
		end
	end
	local tycoon = loadModule(Shared, "TycoonCatalog")
	local px = tycoon and type(tycoon.PetXp) == "table" and tycoon.PetXp or nil
	if px and isWhole(px.MaxLevel) and px.MaxLevel >= 1 then
		return px.MaxLevel
	end
	return DEFAULT_MAX_PET_LEVEL
end

-- Phase 4: every equipped pet to level n (XP 0) through DataService.SetPetLevel (the curve's cap; owned keys only).
local function cmdPetLevel(player, profile, arg)
	local top = maxPetLevel()
	if not isWhole(arg) then
		return false, "petlevel needs a whole number from 1 to " .. top .. ", like /petlevel 20"
	end
	if arg < 1 or arg > top then
		return false, "petlevel takes a level from 1 to " .. top
	end
	if not hasFunction(DataService, "SetPetLevel") then
		return false, "pet levels are unavailable in this build"
	end
	local equipped = type(profile.Equipped) == "table" and profile.Equipped or {}
	if #equipped == 0 then
		return false, "equip a pet first (Menu > Pets), then /petlevel " .. arg
	end
	local set, seen = 0, {}
	for _, key in ipairs(equipped) do
		if type(key) == "string" and not seen[key] then
			seen[key] = true
			local ok, done = pcall(DataService.SetPetLevel, player, key, arg)
			if ok and done == true then
				set = set + 1
			end
		end
	end
	if set == 0 then
		return false, "no equipped pet could be set to level " .. arg
	end
	if hasFunction(PetService, "Refresh") then
		pcall(PetService.Refresh, player) -- the pet cards (EquippedInfo) show the new level
	end
	return true, set .. (set == 1 and " equipped pet is" or " equipped pets are") .. " level " .. arg .. " now", true
end

-- Boss raids: /raid = the next boss, /raid <boss word> = that boss, /raid end = end the fights (events owner): nothing in the profile changes.
-- /raid open = my own raid, closed by a win, is open again (owner decision 66): only the win clock of the one who typed it goes back to 0
local function cmdRaid(player, profile, arg)
	if not hasFunction(EventService, "StartNow") then
		return false, "boss raids are not in this build", false
	end
	local word = string.match(string.lower(type(arg) == "string" and arg or ""), "%S+")
	if word == "open" then
		if isProvisional(player) then
			return false, "your data is still loading, try again", false
		end
		tableField(profile, "Battle").RaidRewardAt = 0
		overwriteStored(player, { Battle = true }) -- (the store keeps the later clock otherwise)
		return true, "your boss raid is open again", true
	end
	local fn, boss = EventService.StartNow, nil
	if word == "end" then
		fn = EventService.EndNow
	elseif word then
		boss = hasFunction(SkyService, "Find") and SkyService.Find(word) or nil
		if not boss then
			return false, "no boss starts with \"" .. word .. "\"", false
		end
	end
	local ok, started, message = pcall(fn, "BossRaid", boss)
	if not ok then
		warn("[DevService] /raid failed: " .. tostring(started))
		return false, "the boss could not change", false
	end
	return started == true, tostring(message or (started and "done" or "the boss could not change")), false
end

-- The living sky (SkyService): the clock and the raid sky are Workspace attributes, so this changes the sky of everyone
-- in the server. Nothing in the profile changes. "speed" takes one finite number (clamped by SkyService), "raid" one boss.
local SKY_USAGE = "try /sky dawn|day|sunset|night|speed <x>|raid <boss>|clear"

local function minutes(seconds)
	local s = math.max(0, math.floor(tonumber(seconds) or 0))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function cmdSky(_, _, arg)
	if not hasFunction(SkyService, "Status") then
		return false, "the living sky is not in this build", false
	end
	local words = {}
	for word in string.gmatch(string.lower(arg or ""), "%S+") do
		words[#words + 1] = word
	end
	local verb = words[1]
	if verb == nil then
		local s = SkyService.Status()
		local event = (s.Event ~= nil and s.Event ~= "") and (", raid sky " .. s.Event) or ""
		return true, "sky: " .. s.Phase .. " " .. minutes(s.Seconds) .. " of " .. minutes(s.Length) .. ", speed x" .. tostring(s.Speed) .. event, false
	end
	if verb == "speed" then
		local n = #words == 2 and tonumber(words[2]) or nil
		if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
			return false, "sky speed needs a number, like /sky speed 20", false
		end
		local ok, speed = SkyService.SetSpeed(n)
		if not ok then
			return false, "sky " .. tostring(speed), false
		end
		return true, "sky speed x" .. tostring(speed) .. (speed ~= n and " (clamped)" or ""), false
	end
	if verb == "raid" then
		local boss = #words == 2 and hasFunction(SkyService, "Find") and SkyService.Find(words[2]) or nil
		if not boss then
			local ids = {}
			for id in pairs((type(Config.Sky) == "table" and Config.Sky.RaidThemes) or {}) do
				ids[#ids + 1] = id
			end
			table.sort(ids)
			return false, "sky raid needs a boss: " .. table.concat(ids, ", "), false
		end
		SkyService.SetEvent(boss, "dev")
		return true, "raid sky " .. boss .. " (a preview; /sky clear ends it)", false
	end
	if verb == "clear" and #words == 1 then
		SkyService.ClearEvent()
		return true, "raid sky cleared, back to the cycle", false
	end
	if #words == 1 then
		local ok, phase = SkyService.SetPhase(verb)
		if ok then
			return true, "sky: " .. tostring(phase) .. " starts now", false
		end
	end
	return false, "sky: unknown '" .. printable(verb) .. "' (" .. SKY_USAGE .. ")", false
end

----------------------------------------------------------------------
-- The pet showcase (pet / pets / evolve / clearpets): validated here, built on the developer's own client
----------------------------------------------------------------------

-- 2 for Epic pets and up (PetBuilder.MaxEvolution; the same rule when PetBuilder cannot load)
local function maxEvolution(def)
	if PetBuilder == nil then
		PetBuilder = loadModule(Shared, "PetBuilder") or false
	end
	if PetBuilder and hasFunction(PetBuilder, "MaxEvolution") then
		local ok, top = pcall(PetBuilder.MaxEvolution, def)
		if ok and (top == 1 or top == 2) then
			return top
		end
	end
	local r = def.Rarity
	return (r == "Epic" or r == "Legendary" or r == "Mythic" or r == "Secret") and 2 or 1
end

local function squash(text)
	return (string.gsub(string.lower(tostring(text)), "[^%a%d]", ""))
end

-- "cloudy dragon 2" -> "cloudy dragon", 2 (nil when the last word is not a stage)
local function splitStage(text)
	text = tostring(text or "")
	local head, last = string.match(text, "^%s*(.-)%s*(%S+)%s*$")
	if last then
		local stage = STAGE_WORDS[string.lower(last)]
		if stage ~= nil then
			return head, stage
		end
	end
	return (string.match(text, "^%s*(.-)%s*$")), nil
end

-- A catalog pet by id or name: exact first, then the one pet whose id or name contains the text.
local function findPet(text)
	local key = squash(text)
	if key == "" then
		return nil, "which pet? like /pet cloudy dragon 2"
	end
	local partial = {}
	for _, def in ipairs(PetCatalog.Pets) do
		if type(def) == "table" and type(def.Id) == "string" then
			local id, name = squash(def.Id), squash(def.Name or def.Id)
			if id == key or name == key then
				return def
			end
			if string.find(id, key, 1, true) or string.find(name, key, 1, true) then
				partial[#partial + 1] = def
			end
		end
	end
	if #partial == 1 then
		return partial[1]
	end
	local shown = string.sub(tostring(text), 1, 24)
	if #partial == 0 then
		return nil, "no pet called '" .. shown .. "'"
	end
	local names = {}
	for i = 1, math.min(4, #partial) do
		names[i] = tostring(partial[i].Name or partial[i].Id)
	end
	return nil, "'" .. shown .. "' could be " .. table.concat(names, ", ") .. ((#partial > 4) and ", ..." or "")
end

local function nameOf(def)
	return tostring(def.Name or def.Id)
end

-- Sends the showcase action to the developer's own client.
local function showPets(player, action, payload)
	local okRemote, remote = pcall(Remotes.Get, "DevPetShow")
	if not (okRemote and remote) then
		return false
	end
	local sent = pcall(function()
		remote:FireClient(player, action, payload)
	end)
	return sent
end

local function needCatalog()
	return PetCatalog ~= nil and type(PetCatalog.Pets) == "table"
end

local function cmdPet(player, _, arg)
	if not needCatalog() then
		return false, "the pet catalog is missing"
	end
	local text, stage = splitStage(arg)
	local def, err = findPet(text)
	if not def then
		return false, err
	end
	stage = stage or 0
	if stage > maxEvolution(def) then
		return false, nameOf(def) .. " has no second evolution (Epic pets and up)"
	end
	if not showPets(player, "Spawn", { PetId = def.Id, Stage = stage }) then
		return false, "the DevPetShow remote is missing"
	end
	return true, nameOf(def) .. " (" .. STAGE_NAMES[stage] .. ") in front of you; /clearpets removes it", false
end

local function cmdPets(player, _, arg)
	if not needCatalog() then
		return false, "the pet catalog is missing"
	end
	local text, stage = splitStage(arg)
	if text ~= "" then
		return false, "/pets takes only a stage: /pets, /pets 1 or /pets 2"
	end
	stage = stage or 0
	local ids = {}
	for _, def in ipairs(PetCatalog.Pets) do
		if type(def) == "table" and type(def.Id) == "string" and maxEvolution(def) >= stage then
			ids[#ids + 1] = def.Id
		end
	end
	if not showPets(player, "Lineup", { Stage = stage, PetIds = ids }) then
		return false, "the DevPetShow remote is missing"
	end
	return true, #ids .. " pets (" .. STAGE_NAMES[stage] .. ") lined up in front of you; /clearpets removes them", false
end

-- The evolutions of one pet: no stage = its whole line, 1 = normal -> evolved, 2 = evolved -> evolved II.
local function stepsOf(def, stage, steps)
	local top = maxEvolution(def)
	local from, to = 0, top
	if stage == 1 then
		from, to = 0, 1
	elseif stage == 2 then
		from, to = 1, 2
	end
	for s = from + 1, math.min(to, top) do
		steps[#steps + 1] = { PetId = def.Id, From = s - 1, To = s }
	end
end

local function cmdEvolve(player, _, arg)
	if not needCatalog() then
		return false, "the pet catalog is missing"
	end
	local text, stage = splitStage(arg)
	if stage == 0 then
		return false, "evolve to 1 (Evolved) or 2 (Evolved II), like /evolve cloudy dragon 2"
	end
	local steps = {}
	local label
	if squash(text) == "all" then
		for _, def in ipairs(PetCatalog.Pets) do
			if type(def) == "table" and type(def.Id) == "string" then
				stepsOf(def, stage, steps)
			end
		end
		label = #steps .. " evolutions one after another"
	else
		if squash(text) == "" then
			return false, "which pet? like /evolve cloudy dragon, or /evolve all"
		end
		local def, err = findPet(text)
		if not def then
			return false, err
		end
		if stage == 2 and maxEvolution(def) < 2 then
			return false, nameOf(def) .. " has no second evolution (Epic pets and up)"
		end
		stepsOf(def, stage, steps)
		label = nameOf(def) .. " evolving"
		if #steps > 1 then
			label = label .. " twice (Evolved, then Evolved II)"
		else
			label = label .. " to " .. STAGE_NAMES[steps[1].To]
		end
	end
	if not showPets(player, "Evolve", { Steps = steps }) then
		return false, "the DevPetShow remote is missing"
	end
	return true, label .. "; /clearpets stops it", false
end

-- AttackFxCatalog name list -> { [lower name] = name }
local function namesOf(list)
	local out = {}
	for _, name in ipairs(type(list) == "table" and list or {}) do
		out[string.lower(name)] = name
	end
	return out
end

-- /fx <element> <attack> [kind|shape] [rarity] [stage] -> Fx { Element, Attack, Kind, Shape, Rarity, Stage }
local function cmdFx(player, _, arg)
	if AttackFxCatalog == nil then
		AttackFxCatalog = loadModule(Shared, "AttackFxCatalog") or false
	end
	local Cat = AttackFxCatalog
	if not (Cat and type(Cat.Elements) == "table" and type(Cat.AttackNames) == "table") then
		return false, "the attack effects catalog is missing"
	end
	local words = {}
	for w in string.gmatch(tostring(arg or ""), "%S+") do
		words[#words + 1] = w
	end
	if #words == 0 then
		return false, "which element? like /fx flame ranged epic"
	end
	local elements, order = {}, {}
	for name in pairs(Cat.Elements) do
		elements[string.lower(name)] = name
		order[#order + 1] = string.lower(name)
	end
	table.sort(order)
	local element = elements[string.lower(words[1])]
	if not element then
		return false, "no element '" .. string.sub(words[1], 1, 12) .. "' (" .. table.concat(order, " ") .. ")"
	end
	if not words[2] then
		return false, "which attack? like /fx " .. string.lower(element) .. " melee"
	end
	local attack = namesOf(Cat.AttackNames)[string.lower(words[2])]
	if not attack then
		return false, "no attack '" .. string.sub(words[2], 1, 12) .. "' (" .. string.lower(table.concat(Cat.AttackNames, " ")) .. ")"
	end
	local kinds, shapes, rarities = namesOf(Cat.KindNames), namesOf(Cat.ShapeNames), namesOf(Cat.Rarities)
	local payload = { Element = element, Attack = attack, Rarity = "Common", Stage = 0 }
	local given = {}
	for i = 3, #words do
		local w = string.lower(words[i])
		-- (each of kind / shape / rarity / stage at most once: "/fx flame ranged epic rare" is refused, never guessed)
		local field, value = nil, nil
		if kinds[w] then
			if attack ~= "Special" then
				return false, kinds[w] .. " is a special's kind: /fx " .. string.lower(element) .. " special " .. w
			end
			field, value = "Kind", kinds[w]
		elseif shapes[w] then
			if attack ~= "Element" then
				return false, shapes[w] .. " is an element attack's shape: /fx " .. string.lower(element) .. " element " .. w
			end
			field, value = "Shape", shapes[w]
		elseif rarities[w] then
			field, value = "Rarity", rarities[w]
		elseif STAGE_WORDS[w] ~= nil then
			field, value = "Stage", STAGE_WORDS[w]
		end
		if field then
			if given[field] then
				local plural = ({ Kind = "kinds", Shape = "shapes", Rarity = "rarities", Stage = "stages" })[field]
				return false, "two " .. plural .. ": " .. tostring(given[field]) .. " and " .. string.sub(words[i], 1, 12)
			end
			given[field] = words[i]
			payload[field] = value
		else
			return false, "'" .. string.sub(words[i], 1, 12) .. "' is no kind, shape, rarity or stage"
		end
	end
	if not showPets(player, "Fx", payload) then
		return false, "the DevPetShow remote is missing"
	end
	local label = element .. " " .. attack .. ((payload.Kind or payload.Shape) and (" " .. (payload.Kind or payload.Shape)) or "")
	return true, label .. " " .. payload.Rarity .. " stage " .. payload.Stage .. " in front of you; /clearpets ends it", false
end

local function cmdClearPets(player)
	if not showPets(player, "Clear", {}) then
		return false, "the DevPetShow remote is missing"
	end
	return true, "showcase pets removed", false
end

-- "name the rest of the line" -> the first word, the rest (nil when there is none)
local function splitTarget(text)
	local word, rest = string.match(tostring(text or ""), "^%s*(%S+)%s*(.-)%s*$")
	if rest == "" then
		rest = nil
	end
	return word, rest
end

-- A word that could mean several players, as a toast's text.
local function ambiguous(word, list)
	local names = {}
	for i = 1, math.min(4, #list) do
		names[i] = list[i].Name
	end
	return "'" .. string.sub(word, 1, 24) .. "' could be " .. table.concat(names, ", ") .. ((#list > 4) and ", ..." or "")
end

-- The one player in this server a word means: their userId (the panel sends it, so a player who just left is never
-- swapped for a similar name), an exact Name, the only exact DisplayName, else (unless exactOnly; never for digits) the
-- one whose Name or DisplayName contains it. -> player | nil, problem (a toast's text)
local function findOnline(word, exactOnly)
	local digits = string.match(word, "^%d+$") ~= nil
	if digits then
		local id = tonumber(word)
		if isWhole(id) and id >= 1 and id <= MAX_USER_ID then
			local byId = Players:GetPlayerByUserId(id)
			if byId then
				return byId
			end
		end
	end
	local key = string.lower(word)
	local exact, partial = {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		local name, display = string.lower(p.Name), string.lower(tostring(p.DisplayName or ""))
		if name == key then
			return p
		end
		if display == key then
			exact[#exact + 1] = p
		elseif string.find(name, key, 1, true) or string.find(display, key, 1, true) then
			partial[#partial + 1] = p
		end
	end
	if #exact > 1 then
		return nil, ambiguous(word, exact)
	end
	if #exact == 1 then
		return exact[1]
	end
	if #partial == 0 or exactOnly or digits then
		return nil, "nobody here is called '" .. string.sub(word, 1, 24) .. "'"
	end
	if #partial == 1 then
		return partial[1]
	end
	return nil, ambiguous(word, partial)
end

-- A developer's typed reason, as this player may read it. nil when the filter fails: the raw text is never shown.
local function filteredReason(reason, fromUserId, toUserId)
	local ok, text = pcall(function()
		return TextService:FilterStringAsync(reason, fromUserId):GetNonChatStringForUserAsync(toUserId)
	end)
	if ok and type(text) == "string" and text ~= "" then
		return text
	end
	warn("[DevService] the kick reason could not be filtered: " .. tostring(text))
	return nil
end

-- This one yields (the text filter).
local function cmdKick(player, _, arg)
	local word, reason = splitTarget(arg)
	if not word then
		return false, "kick who? like /kick name reason"
	end
	local target, problem = findOnline(word)
	if not target then
		return false, problem
	end
	if target == player then
		return false, "you cannot kick yourself"
	end
	local name = target.Name
	local message = KICK_TEXT
	if reason then
		local clean = filteredReason(reason, player.UserId, target.UserId)
		if clean then
			message = message .. " " .. clean
		end
	end
	if not isLivePlayer(target) then
		return false, name .. " already left"
	end
	target:Kick(message)
	return true, "kicked " .. name, false
end

-- An API failure as a toast's text: the engine's own words.
local function apiError(what, err)
	warn("[DevService] " .. what .. " failed: " .. tostring(err))
	local text = string.gsub(tostring(err), "^.-:%d+: ", "") -- without the "script:line: " in front
	return what .. " failed: " .. string.sub(text, 1, MAX_ERROR_TEXT)
end

local function banningOff()
	local ok, on = pcall(function()
		return Players.BanningEnabled
	end)
	return ok and on == false
end

-- A userId or an exact account name -> userId, label | nil, problem. The name lookup yields.
local function accountOf(word)
	if string.match(word, "^%d+$") then
		local id = tonumber(word)
		if not isWhole(id) or id < 1 or id > MAX_USER_ID then
			return nil, "'" .. string.sub(word, 1, 24) .. "' is no userId"
		end
		return id, "userId " .. word
	end
	if not string.match(word, "^[%w_]+$") or #word > 20 then
		return nil, "'" .. string.sub(word, 1, 24) .. "' is no player name or userId"
	end
	local ok, id = pcall(function()
		return Players:GetUserIdFromNameAsync(word)
	end)
	if not ok or not isWhole(id) or id < 1 then
		return nil, "no player called '" .. word .. "'"
	end
	return id, word
end

-- Is this account a developer, in the server or not? -> yes | nil when it cannot be told. Studio's "everyone is allowed"
-- counts for those in the server (IsAllowed); the rest is the owner and Config.Dev.Admins.
local function isDeveloperId(userId, online)
	if online and DevService.IsAllowed(online) then
		return true
	end
	if isAdminId(userId, devConfig().Admins) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return userId == game.CreatorId
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, info = pcall(function()
			return game:GetService("GroupService"):GetGroupInfoAsync(game.CreatorId)
		end)
		local owner = ok and type(info) == "table" and type(info.Owner) == "table" and info.Owner.Id or nil
		if type(owner) ~= "number" then
			return nil
		end
		return userId == owner
	end
	return false
end

-- These yield (the name lookup, the ban API).
local function cmdBan(player, _, arg)
	local word, reason = splitTarget(arg)
	if not word then
		return false, "ban who? like /ban name reason"
	end
	if banningOff() then
		return false, "bans are off here: turn on Players.BanningEnabled in Studio, then publish"
	end
	-- someone here by their exact name, otherwise any account by exact name or userId: a ban is forever, a part of a
	-- name only earns a hint
	local online = nil
	if not string.match(word, "^%d+$") then
		local found, problem = findOnline(word, true)
		if found then
			online = found
		elseif problem and not string.find(problem, "nobody here", 1, true) then
			return false, problem
		end
	end
	local userId, label = nil, nil
	if online then
		userId, label = online.UserId, online.Name
	else
		userId, label = accountOf(word)
		if not userId then
			local near = findOnline(word)
			return false, near and (label .. ": did you mean " .. near.Name .. "?") or label
		end
		online = Players:GetPlayerByUserId(userId)
	end
	if userId == player.UserId then
		return false, "you cannot ban yourself"
	end
	local developer = isDeveloperId(userId, online)
	if developer == nil then
		return false, "could not check whether " .. label .. " is a developer, nothing was done"
	end
	if developer then
		return false, label .. " is a developer and cannot be banned"
	end
	local ok, err = pcall(function()
		Players:BanAsync({
			UserIds = { userId },
			ApplyToUniverse = true,
			Duration = -1,
			DisplayReason = reason or BAN_TEXT,
			PrivateReason = "Banned with the dev tools by " .. who(player),
		})
	end)
	if not ok then
		return false, apiError("ban", err)
	end
	if RunService:IsStudio() then
		return false, "Studio only checks a ban: Roblox runs bans on live servers, nobody was banned"
	end
	return true, "banned " .. label .. " for good", false
end

local function cmdUnban(player, _, arg)
	local word = splitTarget(arg)
	if not word then
		return false, "unban who? like /unban name"
	end
	if banningOff() then
		return false, "bans are off here: turn on Players.BanningEnabled in Studio, then publish"
	end
	local userId, label = accountOf(word)
	if not userId then
		return false, label
	end
	local ok, err = pcall(function()
		Players:UnbanAsync({ UserIds = { userId }, ApplyToUniverse = true })
	end)
	if not ok then
		return false, apiError("unban", err)
	end
	if RunService:IsStudio() then
		return false, "Studio only checks an unban: Roblox runs them on live servers, nothing changed"
	end
	return true, "unbanned " .. label, false
end

-- Every key the player owns with its def, for the commands that change all pets. -> { { Key, Def } } | nil, problem
local function ownedPets(player, profile)
	if player:GetAttribute(Config.Attr.InBattle or "InBattle") ~= nil then
		return nil, "finish your battle first"
	end
	local keys = loadModule(Shared, "PetKeys")
	if not (keys and hasFunction(keys, "List") and hasFunction(keys, "DefOf")) then
		return nil, "the pet keys are missing"
	end
	local out = {}
	for _, key in ipairs(keys.List(profile)) do
		local def = keys.DefOf(key, profile)
		if type(def) == "table" then
			out[#out + 1] = { Key = key, Def = def }
		end
	end
	if #out == 0 then
		return nil, "you own no pets yet"
	end
	return out
end

local function refreshPets(player)
	if hasFunction(PetService, "Refresh") then
		pcall(PetService.Refresh, player) -- the pet cards and the followers (EquippedInfo) show the new level and stage
	end
end

local function petCare()
	local care = loadModule(script.Parent, "PetCareService")
	return hasFunction(care, "DevEvolve") and care or nil
end

local function cmdEvolvePets(player, profile)
	local care = petCare()
	if not care then
		return false, "pet care is not in this build"
	end
	local pets, problem = ownedPets(player, profile)
	if not pets then
		return false, problem
	end
	local done = 0
	for _, pet in ipairs(pets) do
		local stage = DataService.GetEvolution(player, pet.Key)
		if stage < maxEvolution(pet.Def) and care.DevEvolve(player, pet.Key, stage + 1) then
			done = done + 1
		end
	end
	if done == 0 then
		return true, "all your pets are already fully evolved", false
	end
	refreshPets(player)
	return true, done .. (done == 1 and " pet" or " pets") .. " evolved one stage, free", true
end

local function cmdLevelAll(player, profile, arg)
	local top = maxPetLevel()
	if not isWhole(arg) then
		return false, "levelall needs a whole number from 1 to " .. top .. ", like /levelall 50"
	end
	if arg < 1 or arg > top then
		return false, "levelall takes a level from 1 to " .. top
	end
	local pets, problem = ownedPets(player, profile)
	if not pets then
		return false, problem
	end
	local set = 0
	for _, pet in ipairs(pets) do
		local ok, done = pcall(DataService.SetPetLevel, player, pet.Key, arg)
		if ok and done == true then
			set = set + 1
		end
	end
	if set == 0 then
		return false, "no pet could be set to level " .. arg
	end
	refreshPets(player)
	return true, set .. (set == 1 and " pet is" or " pets are") .. " level " .. arg .. " now", true
end

local function cmdMaxPets(player, profile)
	local care = petCare()
	if not care then
		return false, "pet care is not in this build"
	end
	local pets, problem = ownedPets(player, profile)
	if not pets then
		return false, problem
	end
	local tycoon = loadModule(Shared, "TycoonCatalog")
	local training = tycoon and type(tycoon.Training) == "table" and tycoon.Training or nil
	local rank = (training and isWhole(training.MaxRank) and training.MaxRank) or DEFAULT_MAX_RANK
	local top = maxPetLevel()
	local changed = 0
	local keys = {}
	for _, pet in ipairs(pets) do
		local key = pet.Key
		keys[#keys + 1] = key
		local growth = DataService.GetGrowth(player, key)
		local different = DataService.GetPetLevel(player, key) ~= top or growth.Evo ~= maxEvolution(pet.Def)
		for _, skill in ipairs(TRAINING_SKILLS) do
			different = different or growth[skill] ~= rank
		end
		if different then
			changed = changed + 1
		end
		if growth.Job then
			care.DevFinishJob(player, key) -- the real completion: its rank, the pet comes back; maxing it now would leave it behind
		end
		if growth.Evo < maxEvolution(pet.Def) then
			care.DevEvolve(player, key, maxEvolution(pet.Def))
		end
		DataService.SetPetLevel(player, key, top)
	end
	if changed == 0 then
		return true, "all your pets are already at their maximum", false
	end
	local wrote = DataService.MutateGrowth(player, function(growth)
		for _, key in ipairs(keys) do
			local e = growth[key]
			if type(e) ~= "table" then
				e = {}
				growth[key] = e
			end
			for _, skill in ipairs(TRAINING_SKILLS) do
				e[skill] = rank
			end
		end
	end)
	if not wrote then
		return false, "the training ranks could not be written"
	end
	refreshPets(player)
	return true, changed .. (changed == 1 and " pet" or " pets") .. " maxed: level " .. top .. ", top evolution, every training rank " .. rank, true
end

-- The hint lives on the developer's PlayerGui like NC_Dev: it survives a respawn, is not saved and tells nobody else.
local function cmdSpeed(player)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return false, "your screen is still loading, try again"
	end
	if pg:GetAttribute(ATTR_SPEED) == true then
		pg:SetAttribute(ATTR_SPEED, nil)
		return true, "2x speed off", false
	end
	pg:SetAttribute(ATTR_SPEED, true)
	return true, "2x speed on", false
end

-- Three toasts (each fits a side toast, <= 90 characters with the "DEV: " prefix): the pet showcase commands first
-- (/fx among them since the pet attack VFX, /sky since the living sky: it took the room of /berries' "[n]"), then the
-- others (/petlevel among them since Phase 4; the numeric commands take a number, which their refusal toasts spell
-- out: "like /tokens 50000"); the second one is the tools that act on other players and on all your pets.
local function cmdHelp(player)
	notify(player, "DEV: /pet <name> [0-2] /pets [0-2] /evolve <name|all> [1-2] /fx /clearpets /berries /sky", "info", HELP_SECONDS)
	notify(player, "DEV: /kick /ban /unban /evolvepets /levelall <n> /maxpets /speed", "info", HELP_SECONDS)
	if tutorialReloader() then
		return true, "/allpets /tokens /cash /gems /petlevel /reset /tutorial /skiptutorial /raid /devhelp", false
	end
	return true, "/allpets /tokens /cash /gems /petlevel /reset /skiptutorial /raid /devhelp", false
end

local HANDLERS = {
	allpets = cmdAllPets,
	tokens = cmdTokens,
	cash = cmdCash,
	gems = cmdGems,
	berries = cmdBerries,
	petlevel = cmdPetLevel,
	reset = cmdReset,
	tutorial = cmdTutorial,
	skiptutorial = cmdSkipTutorial,
	raid = cmdRaid,
	sky = cmdSky,
	pet = cmdPet,
	pets = cmdPets,
	evolve = cmdEvolve,
	fx = cmdFx,
	clearpets = cmdClearPets,
	kick = cmdKick,
	ban = cmdBan,
	unban = cmdUnban,
	evolvepets = cmdEvolvePets,
	levelall = cmdLevelAll,
	maxpets = cmdMaxPets,
	speed = cmdSpeed,
	devhelp = cmdHelp,
}

-- Validates and runs one command for an allowed player. Returns ok, message.
local function execute(player, command, arg, source)
	if type(command) ~= "string" or #command == 0 or #command > MAX_COMMAND_LENGTH then
		log(player, source, command, arg, "refused: bad command")
		notify(player, "DEV: that is not a command", "bad")
		return false, "bad command"
	end
	local name = string.lower(command)
	local handler = HANDLERS[name]
	if not handler then
		log(player, source, command, arg, "refused: unknown command")
		notify(player, "DEV: unknown command '" .. printable(command) .. "' (try /devhelp)", "bad")
		return false, "unknown command"
	end
	-- tokens / cash / gems take a whole number, the showcase commands a short text, the rest no value
	local kind = ARG_KIND[name]
	local maxLength = (name == "kick" or name == "ban") and MAX_REASON_ARG_LENGTH or MAX_ARG_LENGTH
	if arg ~= nil and (type(arg) ~= kind or (kind == "string" and #arg > maxLength)) then
		log(player, source, name, arg, "refused: bad value")
		if NUMERIC[name] then
			notify(player, "DEV: " .. name .. " needs a whole number, like /" .. name .. " " .. (ARG_EXAMPLE[name] or "50000"), "bad")
		elseif kind == "string" then
			notify(player, "DEV: " .. name .. " needs a short text, like " .. (TEXT_EXAMPLE[name] or "/pet cloudy dragon 2"), "bad")
		else
			notify(player, "DEV: " .. name .. " takes no value", "bad")
		end
		return false, "bad value"
	end
	local profile = getProfile(player)
	if not profile and not NO_PROFILE[name] then
		log(player, source, name, arg, "refused: profile not loaded")
		notify(player, "DEV: your data is still loading, try again", "bad")
		return false, "profile not loaded"
	end
	-- a provisional profile holds stand-in defaults (failed load during an outage): only additive commands make sense
	if not PROVISIONAL_OK[name] and isProvisional(player) then
		log(player, source, name, arg, "refused: profile provisional")
		notify(player, "DEV: your data is still loading, try again", "bad")
		return false, "profile provisional"
	end
	local pok, ok, message, changed = pcall(handler, player, profile, arg)
	if not pok then
		warn("[DevService] " .. name .. " failed: " .. tostring(ok))
		log(player, source, name, arg, "error")
		notify(player, "DEV: " .. name .. " went wrong, see the output", "bad")
		return false, "error"
	end
	message = tostring(message or "")
	if not ok then
		log(player, source, name, arg, "refused: " .. message)
		notify(player, "DEV: " .. message, "bad")
		return false, message
	end
	if changed then
		markDirtyAndSync(player)
	end
	log(player, source, name, arg, "ok: " .. message)
	if name == "devhelp" then
		notify(player, "DEV: " .. message, "info", HELP_SECONDS)
	else
		notify(player, "DEV: " .. message, (changed or GOOD_TOAST[name]) and "good" or "info")
	end
	return true, message
end

-- The one entry point of the DevCommand remote and of chat.
function DevService.Run(player, command, arg, source)
	if not isLivePlayer(player) then
		return false, "player unavailable"
	end
	source = tostring(source or "remote")
	if not takeSlot(player) then
		-- a developer gets one "slow down" toast per window; nobody else hears anything
		local now = os.clock()
		if devs[player] and (rateWarned[player] == nil or now - rateWarned[player] >= RATE_WINDOW) then
			rateWarned[player] = now
			log(player, source, command, arg, "refused: rate limit")
			notify(player, "DEV: slow down (" .. RATE_COUNT .. " commands every " .. RATE_WINDOW .. " seconds)", "bad", 3)
		end
		return false, "rate limited"
	end
	if not ready then
		return false, "developer tools are off" -- switched off or no DataService: dropped without a word
	end
	local allowed = DevService.IsAllowed(player) -- may yield once for a group game; nothing is held meanwhile
	if not isLivePlayer(player) then
		return false, "player unavailable"
	end
	if not allowed then
		log(player, source, command, arg, "refused: not a developer")
		return false, "not allowed"
	end
	return execute(player, command, arg, source)
end

----------------------------------------------------------------------
-- Chat
----------------------------------------------------------------------

-- "50000", "50,000", "50k", "1.5m" -> number (nil when it is not a number)
local function parseAmount(text)
	local s = string.gsub(string.lower(text), "[,_%s]", "")
	local digits, suffix = string.match(s, "^(%-?[%d%.]+)([kmb]?)$")
	local n = tonumber(digits)
	if not n then
		return nil
	end
	if suffix == "k" then
		n = n * 1000
	elseif suffix == "m" then
		n = n * 1000000
	elseif suffix == "b" then
		n = n * 1000000000
	end
	return n
end

local function onChatted(player, message)
	if type(message) ~= "string" or #message > MAX_CHAT_LENGTH then
		return
	end
	local word, rest = string.match(message, "^%s*/(%S+)%s*(.-)%s*$")
	if not word then
		return
	end
	word = string.lower(word)
	if not KNOWN[word] then
		return -- not one of ours (/e dance, /w name ...): leave it alone
	end
	-- the same line through both ways in (Player.Chatted and a TextChatCommand) runs once
	local now = os.clock()
	local last = lastChat[player]
	if last and last.Text == message and now - last.At < DUPLICATE_WINDOW then
		return
	end
	lastChat[player] = { Text = message, At = now }
	local arg = nil
	if NUMERIC[word] and rest ~= "" then
		arg = parseAmount(rest)
		if arg == nil then
			arg = rest -- not a number: Run refuses it with a "bad" toast
		end
	elseif ARG_KIND[word] == "string" and rest ~= "" then
		arg = rest -- the showcase commands read the rest of the line (pet name and stage)
	end
	local ok, err = pcall(DevService.Run, player, word, arg, "chat")
	if not ok then
		warn("[DevService] chat command failed: " .. tostring(err))
	end
end

local function connectChat(player)
	if chatConns[player] then
		return
	end
	chatConns[player] = player.Chatted:Connect(function(message)
		onChatted(player, message)
	end)
end

-- The new chat (TextChatService) only hands a "/" message to the game when a TextChatCommand claims it: one per
-- command. Skipped for the legacy chat and wherever TextChatCommand cannot be made.
local function makeChatCommands()
	if chatCommandsMade then
		return
	end
	chatCommandsMade = true
	local okService, tcs = pcall(function()
		return game:GetService("TextChatService")
	end)
	if not okService or not tcs then
		return
	end
	local okVersion, version = pcall(function()
		return tcs.ChatVersion
	end)
	if okVersion and version ~= nil and version ~= Enum.ChatVersion.TextChatService then
		return -- the legacy chat: Player.Chatted sees every message
	end
	for _, name in ipairs(DevService.Commands) do
		local ok = pcall(function()
			local command = Instance.new("TextChatCommand")
			command.Name = "NimbusDev_" .. name
			command.PrimaryAlias = "/" .. name
			command.Triggered:Connect(function(source, text)
				local okPlayer, player = pcall(function()
					return Players:GetPlayerByUserId(source.UserId)
				end)
				if okPlayer and player then
					onChatted(player, text)
				end
			end)
			command.Parent = tcs
		end)
		if not ok then
			return -- no TextChatCommand here (an old engine, a test world): Player.Chatted still works
		end
	end
	print(TAG .. "chat commands registered with TextChatService")
end

----------------------------------------------------------------------
-- Players
----------------------------------------------------------------------

-- Studio auto grant: every pet + GrantTokens tokens once per server, after the profile loaded.
local function autoGrant(player)
	local dev = devConfig()
	if dev.StudioAutoGrant ~= true or not RunService:IsStudio() or not isLivePlayer(player) then
		return
	end
	-- a provisional profile (failed load during an outage) waits: ProfileRebased brings it back here once it recovered
	if autoGranted[player.UserId] or not getProfile(player) or isProvisional(player) then
		return
	end
	local allowed = DevService.IsAllowed(player)
	-- checked again after IsAllowed: the join handler, ProfileLoaded and ProfileRebased can all get here
	if not allowed or autoGranted[player.UserId] or not isLivePlayer(player) or not getProfile(player) or isProvisional(player) then
		return
	end
	autoGranted[player.UserId] = true
	execute(player, "allpets", nil, "studio auto grant")
	execute(player, "tokens", nil, "studio auto grant")
end

-- The hints for the developer's own client go on their PlayerGui, which replicates to that player only.
local function publishHints(player)
	-- (ATTR_SPEED is /speed's own: off until asked for)
	local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", PLAYER_GUI_WAIT)
	if not isLivePlayer(player) then
		return
	end
	if not playerGui then
		warn("[DevService] no PlayerGui for " .. who(player) .. ": the DEV button stays hidden (chat commands work)")
		return
	end
	playerGui:SetAttribute(ATTR, true)
	if tutorialReloader() then
		playerGui:SetAttribute(ATTR_TUTORIAL, true)
	else
		playerGui:SetAttribute(ATTR_TUTORIAL, nil)
	end
end

local function onPlayerAdded(player)
	task.spawn(function()
		local allowed = DevService.IsAllowed(player)
		if not allowed or not isLivePlayer(player) then
			return
		end
		devs[player] = true
		connectChat(player)
		print(TAG .. "developer tools on for " .. who(player) .. " (DEV button, /devhelp)")
		autoGrant(player)
		publishHints(player)
	end)
end

local function onPlayerRemoving(player)
	local conn = chatConns[player]
	if conn then
		pcall(function()
			conn:Disconnect()
		end)
	end
	chatConns[player] = nil
	lastChat[player] = nil
	rankCache[player] = nil
	devs[player] = nil
	recent[player] = nil
	rateWarned[player] = nil
end

----------------------------------------------------------------------
-- Init
----------------------------------------------------------------------

-- The DevCommand listener. Connected even when the tools are off: Roblox queues the events of a RemoteEvent
-- without a listener, so an exploiter could otherwise fill that queue in a switched-off build.
local function connectRemote()
	local okRemote, remote = pcall(Remotes.Get, "DevCommand")
	if not (okRemote and remote) then
		warn("[DevService] DevCommand remote is missing: " .. tostring(remote))
		return
	end
	remote.OnServerEvent:Connect(function(player, command, arg)
		local ok, err = pcall(DevService.Run, player, command, arg, "button")
		if not ok then
			warn("[DevService] DevCommand failed: " .. tostring(err))
		end
	end)
end

function DevService.Init(deps)
	if initialized then
		return
	end
	initialized = true
	deps = type(deps) == "table" and deps or {}
	local services = script.Parent
	DataService = deps.DataService or loadModule(services, "DataService")
	TutorialService = deps.TutorialService
	IndexService = deps.IndexService
	EventService = deps.EventService or loadModule(services, "EventService")
	BattleService = deps.BattleService or loadModule(services, "BattleService")
	PetService = deps.PetService
	SkyService = deps.SkyService or loadModule(services, "SkyService")
	if not PetCatalog then
		PetCatalog = loadModule(Shared, "PetCatalog")
	end
	connectRemote()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	if devConfig().Enabled ~= true then
		print(TAG .. "developer tools are switched off (Config.Dev.Enabled)")
		return
	end
	if not DataService then
		warn("[DevService] DataService is missing: developer tools are off")
		return
	end
	ready = true
	makeChatCommands()

	if hasSignal(DataService, "ProfileLoaded") then
		DataService.ProfileLoaded:Connect(function(player)
			autoGrant(player)
		end)
	end
	if hasSignal(DataService, "ProfileRebased") then
		DataService.ProfileRebased:Connect(function(player)
			autoGrant(player) -- a profile that loaded provisionally gets its Studio grant once it recovered
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
end

return DevService
