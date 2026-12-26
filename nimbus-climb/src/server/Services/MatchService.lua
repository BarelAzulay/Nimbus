-- MatchService (v2): match lifecycle + team rules for Nimbus Climb.
--
-- One match = one procedurally generated sky course in its own arena slot, a party of 1-4 players,
-- and a single worker loop (task.spawn + task.wait(0.25)) that drives the state machine:
--
--   Setup -> Countdown (frozen on the start platform) -> Playing -> Ended (results) -> cleanup
--
-- Server-authoritative: checkpoints, revives, void handling, tokens, victory/defeat/timeout.
-- Everything a match creates (course, hazard loops, token watcher, event connections, player
-- attributes) is torn down in cleanupMatch(), always in the same order, every step in a pcall so a
-- single failure can never leak a slot.
--
-- v2 additions:
--   * five difficulties (everything is looked up through Config.GetDifficulty / per-id Config tables)
--   * pet perks through deps.PetService: token pickups are multiplied by GetTokenMultiplier with a
--     per-player fractional carry (rounding stays fair over time), checkpoint heals are scaled by
--     the CheckpointHeal perk
--   * DataService.RecordMatch for every member at the end of a match, lifetime TokensEarned
--   * MatchResult.Stars
--   * courses are no longer a line toward +Z: all positions come from CourseInfo (StartCFrame,
--     Checkpoints[i].SpawnCFrame, Finish part, KillY), so spirals / zigzags / any heading work
--   * laps are stacked above each other (Spiral, overlapping lanes), so a missed jump often lands on a
--     LOWER lap long before the KillY plane. Besides the KillY plane there is a per-player fall rule:
--     a player who lands more than FALL_DROP studs below the last place they stood is treated exactly
--     like a void fall (VoidDamage + back to the team checkpoint). See landedOnLowerLap().
--
-- Held calls I2 (lane note rev 3): the restart of a won match ("Play again" / "Try <next>" on the results card).
-- StartMatch(difficultyId, players, leaderId) takes the launching leader's user id (PortalService.LaunchLeader);
-- MatchService.Restart(player, levelId) (the leader) and MatchService.Stay(player, levelId) (a member's ack) are
-- reached through PortalService's ObbyPick(levelId, "Restart" | "Stay"). The new match is an ordinary match: nothing
-- in the restart pays. The new fields (MatchResult's Lead / Next; MatchState's Lead, Restart { Level, In } and the
-- members' Stay) and every rule: "The restart of a won match" below.
-- (lane hc-obbypay2, owner decision 53) one difference: the same level again ("Play again") is recorded on the new match
-- (match.Again), and its win pays Config.Match.TokenBonusOnAgain instead of TokenBonusOnWin; "Try <next>" pays in full.
--
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)

local MatchService = {}
MatchService.MatchEnded = Util.Signal() -- Fire(match, won:boolean)

----------------------------------------------------------------------
-- Tunables local to this module
----------------------------------------------------------------------
local TICK = 0.25 -- worker loop period (also the void / checkpoint / finish poll rate)
local STATE_INTERVAL = 0.5 -- MatchState broadcast period while counting down / playing (2 Hz)
local START_SPREAD = 4 -- scatter radius on the start platform (platform is >= 24x24)
local CHECKPOINT_SPREAD = 3.5 -- scatter radius on a checkpoint pad (pads are >= 14x14)
local FINISH_SPREAD = 7.5 -- scatter radius on the finish pad (pad is >= 28x28)
local RESPAWN_FIX_DELAY = 0.4 -- let PlayerService place + stat a fresh character before we adjust it
local MAX_TICK_ERRORS = 40 -- consecutive worker errors before a match is force-closed
local SHORT_RESPAWN_TIME = 1.5 -- Players.RespawnTime cap, so reset-button deaths are quick
local LAYOUT_ATTEMPTS = 4 -- tries to get a layout that passes ValidateLayout
local TOKEN_TOAST_WINDOW = 0.6 -- pickups inside this window share one "+n cloud tokens" toast
local PAD_BELOW = 2 -- studs below a pad's underside that still count as "on" it (poll fallback)
local DEFAULT_KILL_DROP = 60 -- CourseInfo.KillY fallback: origin.Y - this

-- Fall-to-a-lower-lap rule (stacked laps, see landedOnLowerLap). The numbers come from the layout rules:
--   * a legitimate link never drops more than 4 studs (CourseLayout: "drop: rise >= -4 always", cannon
--     landings >= -3 below the pad) and the poll samples every 0.25 s, so two links cannot fit between
--     two samples: honest play never changes the standing height by more than ~4 per sample;
--   * hazard geometry (storm cloud, pendulum, lightning rods ...) is at most 12 studs above its step;
--   * two overlapping steps are always >= Config.Course.Clearance + 2 (step thickness) = 15 studs apart
--     top to top (the generator keeps the underside >= Clearance + 0.3 above the lower top); over the
--     ~55000 overlapping step pairs of 1500 generated layouts (5 difficulties x 300 seeds) the closest
--     was 15.3 and none was closer than 15, so stacked laps clear the 12 stud limit by about 3 studs.
-- So landing more than 12 studs below the last standing height is always a fall, never a link.
local FALL_DROP = 12
-- Ground probe: a standing root is ~3 studs over the floor (HipHeight 2 + half the root, up to ~4.5 on
-- tall avatars). 6 studs reaches the floor under a standing player and the first metres of a jump, but
-- not from the top of a full jump (~7 studs up, root ~10 over the floor).
local GROUND_REACH = 6
-- Vertical speeds (studs/s, downward) used to recognise a fall in progress. A standing player is at 0,
-- a fall reaches 30 after 0.15 s and 60 after 0.3 s (gravity 196):
--   * FALLING_SPEED: this fast is a fall even right above a floor (the player is about to land on it)
--   * DESCENT_SPEED: any clear downward motion; with no floor under the root it also marks a fall.
-- A poll in the air WITHOUT downward motion (jump apex, rising, or a position that was just moved) is
-- ignored: it proves nothing about a fall and must not count as one.
local FALLING_SPEED = 30
local DESCENT_SPEED = 4
local groundParams = nil -- RaycastParams, created on first use

-- A player standing on a pad has the root ~3 studs over its top surface. Anything higher than the
-- course headroom guarantee cannot be a player standing on the pad itself (it would be on a step
-- above it), so the poll fallback never fires from the floor above.
local PAD_ABOVE = 9
if type(Config.Course) == "table" and type(Config.Course.Clearance) == "number" then
	PAD_ABOVE = math.max(6, math.min(12, Config.Course.Clearance + 1))
end

-- (playtest 2026-11-28 C22) the finish is accepted only from a player who went the way: a client teleport onto the
-- finish pad won Easy in 0:59. Each member keeps their OWN trail (rec.Checkpoint: the last checkpoint they were at, in
-- order, like the team's), and the finish needs the trail complete plus the match older than the course's shortest
-- honest time. The trail must never refuse an honest player, so a pad counts when the player is anywhere NEAR it
-- (TRAIL.PAD studs past its edge, TRAIL.ABOVE over its top: a dash-jump across a 14-stud pad at 85 studs/s still has a
-- 0.25 s poll inside that window, and Touched counts too) and every place the SERVER puts a player (a void rescue, a
-- revive, a respawn: all at the team checkpoint) counts as that checkpoint. A refusal is logged once per player.
-- (lane hc-lagpad, owner decision 59) A pad also counts when the player went over it while the server saw nothing of them:
-- a stalled connection leaves the root where it was last seen, then it is suddenly far on, and a pad's window is only
-- 0.6-1.5 s of running (mock, a stall just before, on or after a pad lost it in 3 % of 1.0 s stalls, 22 % of 1.25 s, 32 %
-- of 1.5 s, 93 % of 3 s; with this rule under 0.1 % up to 4 s, 9 % at 5 s). TRAIL.look and TRAIL.passed want all of it:
--   * a stall: the root was seen at one place (within STILL studs) for more than LATE seconds, or no look came for that
--     long, and then it moved further in one look than a run and a dash take anybody (TRAIL.LOOK). A player who only stood
--     still and walks on does not get there, so without a stall nothing changes
--   * the pad is on the way: the step under the place they were last seen at comes before the pad, the step under the place
--     they are at now comes after it, both between the pad before it and the pad after it (never over a whole stage more)
--   * at a real speed: the way over the course's own steps between the two is no longer than FLOOR_PACE allows since they
--     were first seen there, plus one look and one dash. The way is TRAIL.length, the LEAST anybody has to go over those
--     steps (every corner cut as far as a touch reaches), so a real way is as long or longer and a corner does not count in
--     full. At most STALL seconds count (161 studs of that least way), however long they stood there before: an honest
--     player waits for a pendulum, then the stall comes
-- One stall gives one pad (crossing two takes 3.38 s at least, 3.8 s or more for all but 3 of 25,200 pairs), only the next
-- one, only on their own trail: the TEAM's checkpoint (heals, revives, where a fall puts everybody) still needs somebody
-- seen on the pad. For a teleporting client it is three times slower than touching pad after pad (one look each), which was
-- always possible; the clock floor below holds for both. One table, so the main chunk's locals do not grow; its functions
-- are at "Checkpoints, finish, void".
local TRAIL = {
	PAD = 12,
	ABOVE = 20,
	STILL = 1, -- studs: less than this between two looks is standing still (a walk is 4 or more a look)
	LATE = TICK * 1.5, -- seconds: more than one look at the same place, or a late look
	STALL = 3.5, -- seconds of a stall that count at most: a stall of 3 s and the two looks around it
}
-- (C22 review) A Touched event counts only with the toucher's root AT the part (TOUCH_SLACK studs past its edge: a foot or
-- a hand on the rim, never a touch reported from across the course: an exploit client can fire touches for its own parts
-- from anywhere). The trail takes a touch inside nearPad like the poll does.
local TOUCH_SLACK = 4
-- The shortest honest time (match.MinSeconds), from honest pace instead of 1.5 x DashSpeed (review: the old floor was
-- 3.6-4.9 s on Easy, a pad-by-pad teleport won after 4.3 s). The path: the horizontal chain start -> each checkpoint pad ->
-- the finish pad, less what touching each pad anywhere in its touch window can cut at a turn (minFinishSeconds), so it
-- is a LOWER bound on any honest path. The pace: run + a dash every cooldown, the best average a climber can hold
-- (Config.Physics: 27 run, 85 for 0.18 s of every 1.6 s = 33.5 studs/s, and stamina makes it lower), x FLOOR_PACE_MARGIN
-- for a moving cloud's carry (<= 4.2), a hazard's knock and the first dash. A cannon leg counts as its flight time
-- (CourseLayout: 25-60 studs in 1.0-2.2 s). A refusal only makes the player wait on the pad, so an honest record run is
-- delayed at worst, never lost. Floors over 200 seeds: Easy 8.8-12.9 s, Medium 8.4-16.1, Hard 8.7-18.3, Extreme
-- 11.6-25.9, Saint 13.1-32.7 (about 1-2 % of each time limit).
local FLOOR_PACE_MARGIN = 1.2
local HONEST_PACE = 33.5 -- recomputed from Config.Physics below
do
	local ph = Config.Physics
	local run, dash = ph.RunSpeed or 27, ph.DashSpeed or 85
	local burst, cooldown = ph.DashDuration or 0.18, math.max(ph.DashCooldown or 1.6, ph.DashDuration or 0.18, 0.1)
	HONEST_PACE = ((cooldown - burst) * run + burst * dash) / cooldown
	TRAIL.DASH = math.max(0, dash - run) * burst -- studs one dash adds (10.4)
	TRAIL.LOOK = run * TICK + TRAIL.DASH -- studs a run and a dash make between two looks (17.2; a cannon's flight 15)
end
local FLOOR_PACE = HONEST_PACE * FLOOR_PACE_MARGIN
-- an accepted finish under this x the floor is logged (for review, nothing is refused): a waited-out teleport run lands
-- right at the floor, a stand-in at the honest pace on the straight chain at 1.39 x or more (200 seeds a difficulty)
local FAST_FINISH_LOG = 1.25
local REFUSAL_TOAST_EVERY = 4 -- seconds between two refusal toasts while a player keeps standing on the finish
-- (held calls I2) the restart of a won match, one table (risk 11: no new main-chunk locals beside it and
-- restartLeader): the twins of DungeonService's K.RESTART_* (the note's 3 s, the grace after it, the ack window), the
-- two modules it finds lazily, its small helpers (the section "The restart of a won match")
local RESTART = { NOTE = 3, GRACE = 0.5, ACK = 1.0 }

----------------------------------------------------------------------
-- Module state
----------------------------------------------------------------------
local deps = {}
local initialized = false
local slots = {} -- slot number -> match
local matches = {} -- match id -> match
local playerMatch = {} -- Player -> match
local nextMatchId = 0
local random = Random.new()
local remoteCache = {}
local tokenCarry = {} -- Player -> fractional pet-bonus tokens not yet paid out (0 <= x < 1)
local tokenToast = {} -- Player -> pending coalesced "+n cloud tokens" toast

-- forward declarations (functions that reference each other)
local endMatch
local cleanupMatch
local detachPlayer
local reachCheckpoint
local markFinished
local broadcastState

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function clock()
	return os.clock()
end

local function numberOr(v, default)
	if type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
		return v
	end
	return default
end

local function copyList(list)
	local out = {}
	for i, v in ipairs(list) do
		out[i] = v
	end
	return out
end

local function removeValue(list, value)
	for i = #list, 1, -1 do
		if list[i] == value then
			table.remove(list, i)
		end
	end
end

local function nameOf(player)
	local n = player.DisplayName
	if type(n) ~= "string" or n == "" then
		n = player.Name
	end
	return n
end

-- Call deps[name][fnName](...) defensively. Returns ok, result1, result2.
local function callDep(name, fnName, ...)
	local dep = deps[name]
	if not dep then
		return false
	end
	local fn = dep[fnName]
	if type(fn) ~= "function" then
		return false
	end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		warn("[MatchService] " .. name .. "." .. fnName .. " failed: " .. tostring(a))
		return false
	end
	return true, a, b
end

local function setAttr(player, name, value)
	pcall(function()
		player:SetAttribute(name, value)
	end)
end

local function isDowned(player)
	return player:GetAttribute(Config.Attr.Downed) == true
end

local function getRemote(name)
	local cached = remoteCache[name]
	if cached then
		return cached
	end
	local ok, remote = pcall(Remotes.Get, name)
	if ok and remote then
		remoteCache[name] = remote
		return remote
	end
	return nil
end

local function fireClient(name, player, ...)
	if not player or player.Parent == nil then
		return
	end
	local remote = getRemote(name)
	if not remote then
		return
	end
	pcall(remote.FireClient, remote, player, ...)
end

local function notify(player, text, kind, duration)
	fireClient("Notify", player, text, kind or "info", duration or 3)
end

local function notifyAll(match, text, kind, duration, except)
	for _, p in ipairs(match.Players) do
		if p ~= except then
			notify(p, text, kind, duration)
		end
	end
end

local function isMember(match, player)
	return playerMatch[player] == match
end

-- Humanoid + root of a living character, or nil, nil.
local function getLive(player)
	local char = player.Character
	if not char or not char.Parent then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil
	end
	return hum, root
end

local function teleportTo(player, cf)
	local char = player.Character
	if not char or not char.Parent then
		return false
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local ok = pcall(function()
		char:PivotTo(cf)
	end)
	if not ok then
		return false
	end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	end)
	-- a deliberate move (spawn, revive, void rescue, finish pad): forget where the player last stood, so
	-- the new height is never mistaken for a fall from the old one (see landedOnLowerLap), and where they
	-- were last seen, so the move is never read as their own way over a pad (TRAIL.look)
	local match = playerMatch[player]
	local rec = match and match.Recs and match.Recs[player]
	if rec then
		rec.LastGroundY = nil
		rec.Airborne = false
		rec.Look = nil
	end
	return true
end

-- Place player `index` of `count` on a ring around `base` (in base's local space, so it follows
-- the pad's heading), with a little random jitter.
local function spreadCFrame(base, index, count, radius)
	count = math.max(count or 1, 1)
	local angle = ((index - 1) / count) * math.pi * 2 + math.pi / 4
	local x = math.cos(angle) * radius * 0.8 + random:NextNumber(-1, 1) * radius * 0.2
	local z = math.sin(angle) * radius * 0.8 + random:NextNumber(-1, 1) * radius * 0.2
	return base * CFrame.new(x, 0, z)
end

-- Random scatter around `base` (respawns).
local function jitterCFrame(base, radius)
	return base * CFrame.new(random:NextNumber(-radius, radius), 0, random:NextNumber(-radius, radius))
end

-- Freeze / unfreeze a character: zero speed + jump AND anchored root (the client may fight a
-- WalkSpeed change by itself while sprinting, an anchored root cannot be argued with).
local function setFrozen(player, frozen)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum then
		pcall(function()
			hum.UseJumpPower = true
			if frozen then
				hum.WalkSpeed = 0
				hum.JumpPower = 0
			elseif not isDowned(player) then
				hum.WalkSpeed = Config.Physics.WalkSpeed
				hum.JumpPower = Config.Physics.JumpPower
			end
		end)
	end
	if root then
		pcall(function()
			root.Anchored = frozen
		end)
	end
end

-- Is `pos` above/inside the footprint of a block `part` (used instead of Touched for reliability)?
-- The test runs in the part's own space, so it works for pads rotated to any heading.
local function isOverPart(part, pos, padXZ, below, above)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local hs = part.Size * 0.5
	return math.abs(rel.X) <= hs.X + padXZ
		and math.abs(rel.Z) <= hs.Z + padXZ
		and rel.Y >= -(hs.Y + below)
		and rel.Y <= hs.Y + above
end

-- Void height of a match's course (CourseInfo.KillY, else origin.Y - 60).
local function killYOf(match)
	local course = match.Course
	local y = course and course.KillY
	if type(y) == "number" and y == y then
		return y
	end
	if match.Origin then
		return match.Origin.Y - DEFAULT_KILL_DROP
	end
	return -1e9
end

local function teamSpawnCFrame(match)
	local course = match.Course
	if match.Checkpoint >= 1 then
		local cp = course.Checkpoints[match.Checkpoint]
		if cp and cp.SpawnCFrame then
			return cp.SpawnCFrame
		end
	end
	return course.StartCFrame
end

-- Standing spot at the centre of the finish pad, facing the pad's direction of travel (the pad's
-- local +Z). Follows the pad's heading so spiral / zigzag finishes spread correctly.
local function finishCFrame(match)
	local pad = match.Course and match.Course.Finish
	if pad and pad.Parent then
		local top = (pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 3.5, 0)).Position
		local look = pad.CFrame.LookVector
		local fwd = Vector3.new(-look.X, 0, -look.Z)
		if fwd.Magnitude < 0.01 then
			fwd = Vector3.new(0, 0, 1)
		end
		return CFrame.new(top, top + fwd.Unit)
	end
	return teamSpawnCFrame(match)
end

local function secondsLeft(match, t)
	t = t or clock()
	if match.State == "Countdown" then
		return math.max(0, math.ceil(match.CountdownEnd - t))
	elseif match.State == "Playing" then
		return math.max(0, math.ceil(match.Difficulty.TimeLimit - (t - match.StartedAt)))
	elseif match.State == "Ended" then
		return math.max(0, math.ceil((match.EndDeadline or t) - t))
	end
	return 0
end

----------------------------------------------------------------------
-- Pet perks (deps.PetService). Every call is guarded: no PetService => no bonus.
----------------------------------------------------------------------
local function perkCap(key, default)
	local caps = Config.Pets and Config.Pets.PerkCaps
	return numberOr(caps and caps[key], default)
end

-- Summed perk value (a fraction, 0.2 = +20%) for `key`, capped like PetCatalog.SumPerks.
local function perkOf(player, key)
	local pets = deps.PetService
	if not pets or type(pets.GetPerks) ~= "function" then
		return 0
	end
	local ok, perks = pcall(pets.GetPerks, player)
	if not ok or type(perks) ~= "table" then
		return 0
	end
	local value = numberOr(perks[key], 0)
	if value < 0 then
		value = 0
	end
	local cap = perkCap(key, nil)
	if cap and value > cap then
		value = cap
	end
	return value
end

-- >= 1. Never trusts the PetService to stay inside the configured cap.
local function tokenMultiplier(player)
	local pets = deps.PetService
	if pets and type(pets.GetTokenMultiplier) == "function" then
		local ok, mult = pcall(pets.GetTokenMultiplier, player)
		if ok then
			return Util.Clamp(numberOr(mult, 1), 1, 1 + perkCap("TokenBonus", 1))
		end
	end
	return 1
end

----------------------------------------------------------------------
-- The restart of a won match (held calls I2, lane note rev 3: "Play again" / "Try <next>" on the results card)
----------------------------------------------------------------------
-- ObbyPick(levelId, "Restart") from the match's leader and ObbyPick(levelId, "Stay") from a member reach
-- MatchService.Restart / MatchService.Stay through PortalService's ladder (type, length, a known level, the one
-- ObbyPick bucket); every rule about the match is here. An accept fixes the level and the start moment
-- (match.Restart); at that moment the match is cleaned up (everybody home), and one real frame later the players who
-- were still in it with their ack taken are checked again and StartMatch makes an ordinary match of them. Nothing
-- here pays. Each part inside a base path (the end, the end screen's tick, a player's leaving) is one pcall'd call of
-- a MatchService field, so a raise costs the restart only.
MatchService.RestartParty = true -- D17: false = only a match that started with one player can be restarted
MatchService.TutorialOverride = nil -- D21, the smoke's seam: nil = the lookup below, false = no service, a table = that service

-- D21: the player's tutorial is done (TutorialService.GetState(p).Done == true: finished or skipped). The sibling
-- module is found the way PortalService finds DataService, except that only a module found and required is kept (a
-- miss is looked up again on the next call). No service = done; no state yet (the save still loading) or an error =
-- not done
function MatchService.TutorialDone(p)
	local service = MatchService.TutorialOverride
	if service == nil then
		service = RESTART.tutorial
		if service == nil then
			local inst = script.Parent and script.Parent:FindFirstChild("TutorialService")
			if inst then
				local ok, mod = pcall(require, inst)
				if ok and type(mod) == "table" then
					RESTART.tutorial = mod
					service = mod
				end
			end
		end
	end
	if not service then
		return true
	end
	local ok, state = pcall(function()
		return service.GetState(p)
	end)
	return ok and type(state) == "table" and state.Done == true
end

-- shared/ObbyLevels (which level comes next, what a player's best times unlock), found once; nil while missing
function RESTART.levels()
	if RESTART.levelsModule == nil then
		local inst = Shared:FindFirstChild("ObbyLevels")
		if inst then
			local ok, mod = pcall(require, inst)
			if ok and type(mod) == "table" then
				RESTART.levelsModule = mod
			end
		end
	end
	return RESTART.levelsModule
end

-- the server copy of the player's Stats.BestTimes ({} when it has none; nil while the profile is not loaded)
function RESTART.bestTimes(player)
	local ok, profile = callDep("DataService", "GetProfile", player)
	if not ok or type(profile) ~= "table" then
		return nil
	end
	local stats = profile.Stats
	if type(stats) == "table" and type(stats.BestTimes) == "table" then
		return stats.BestTimes
	end
	return {}
end

-- D2 / D4 / D23, the obby's whole leader rule and the one reader of the leader StartMatch recorded: the player in
-- match.Players with that user id, still in this match and in the game, when the match ended in a victory, their
-- tutorial is done and RestartParty is on or the match started with one player; else nil (nobody, no heir)
local function restartLeader(match)
	if type(match) ~= "table" or match.State ~= "Ended" or match.Won ~= true or match.Reason ~= "victory" then
		return nil
	end
	if MatchService.RestartParty ~= true and match.StartCount ~= 1 then
		return nil
	end
	local uid = match.LeaderUserId
	if type(uid) ~= "number" then
		return nil
	end
	for _, p in ipairs(match.Players) do
		if p.UserId == uid then
			if playerMatch[p] == match and p.Parent ~= nil and MatchService.TutorialDone(p) then
				return p
			end
			return nil
		end
	end
	return nil
end
MatchService.RestartLeader = restartLeader

-- the end's first part (pcall'd in endMatch, above the win bonus): the leader's highest unlocked level BEFORE
-- recordStats (the obby's Next, 5.3); nil when the rule names nobody
function MatchService.RestartBefore(match)
	local leader = restartLeader(match)
	local levels = RESTART.levels()
	local times = leader and RESTART.bestTimes(leader)
	if not (levels and times) then
		return nil
	end
	return levels.HighestUnlocked(times)
end

-- the end's second part (pcall'd in endMatch once recordStats ran): each player's own MatchResult fields, Player ->
-- { Lead, Next } (5.3, D23). Lead when the rule names a leader and that player may take part (their tutorial is done;
-- the leader's is); Next in the leader's own payload when this win unlocked the level after this one. The restart
-- opens only once this part ran
function MatchService.RestartEnded(match, before)
	local fields = {}
	local leader = restartLeader(match)
	if not leader then
		return fields
	end
	for _, p in ipairs(match.Players) do
		if p == leader or MatchService.TutorialDone(p) then
			fields[p] = { Lead = leader.UserId }
		end
	end
	local levels = RESTART.levels()
	local times = levels and RESTART.bestTimes(leader)
	local nextId = levels and levels.NextAfter(match.DifficultyId)
	if type(before) == "number" and times and nextId and levels.HighestUnlocked(times) > before and levels.IsUnlocked(times, nextId) then
		fields[leader].Next = nextId
	end
	match.RestartOpen = true
	return fields
end

-- ObbyPick(levelId, "Restart") (5.2): accepted only when all of 1 to 5 hold; 1 to 4 refuse silently (an honest client
-- shows no plank then), a locked next level gets PickLevel's own toast. Never touches the ObbyLevel attribute or a pad
-- party. Accepted: Used, the level, the start moment (5.4), broadcast in this step. Returns ok, reason
function MatchService.Restart(player, levelId)
	local match = playerMatch[player]
	-- 1. a match that ended in a victory, still standing, its end's restart part done
	if not match or match.CleanedUp or match.State ~= "Ended" or match.Won ~= true or match.Reason ~= "victory" or match.RestartOpen ~= true then
		return false, "match"
	end
	-- 2, 2b. its leader: the rule names this same Player (their tutorial done)
	if restartLeader(match) ~= player then
		return false, "leader"
	end
	-- 3. one accepted restart a match
	if match.RestartUsed then
		return false, "used"
	end
	-- 4. inside the original end screen
	local t = clock()
	if not (t < (match.EndDeadline or t)) then
		return false, "late"
	end
	-- 5. this level again, or the next one when the leader's server copy of BestTimes unlocks it; nothing else
	if levelId ~= match.DifficultyId then
		local levels = RESTART.levels()
		local nextId = levels and levels.NextAfter(match.DifficultyId)
		if not nextId or levelId ~= nextId then
			return false, "level"
		end
		local times = RESTART.bestTimes(player)
		if not times then
			return false, "profile"
		end
		if not levels.IsUnlocked(times, levelId) then
			local diff = Config.GetDifficulty(levelId)
			local prev = Config.Difficulties[math.max(1, (levels.IndexOf(levelId) or 1) - 1)] or diff
			notify(player, string.format("Beat %s to unlock %s", tostring(prev.DisplayName or prev.Id), tostring(diff.DisplayName or diff.Id)), "bad", 3)
			return false, "locked"
		end
	end
	match.RestartUsed = true
	match.Restart = {
		Level = levelId,
		Leader = player,
		AcceptAt = t,
		-- the note's 3 s and the grace, moved by every ack taken; the same for a player alone (the owner, 2026-12-22: a
		-- start at once let a chain of solo wins pay faster)
		StartAt = t + RESTART.NOTE + RESTART.GRACE,
		Deadline = match.EndDeadline, -- the original end of the end screen, back after a cancel
		Stay = { [player] = true }, -- the acks taken (the leader's is the tap)
	}
	match.EndDeadline = match.Restart.StartAt
	broadcastState(match)
	return true
end

-- ObbyPick(levelId, "Stay") (5.1, D13): a member's ack that the note is on their screen. Taken only while a restart is
-- pending, for its level, from a player in the match (not its leader) whose tutorial is done, within RESTART.ACK of the
-- accept; the start then waits RESTART.NOTE + RESTART.GRACE from it, broadcast in this step. A second ack changes
-- nothing. Returns ok, reason
function MatchService.Stay(player, levelId)
	local match = playerMatch[player]
	local pending = match and match.Restart
	if type(pending) ~= "table" or match.CleanedUp or pending.Started or levelId ~= pending.Level or player == pending.Leader then
		return false, "junk"
	end
	if pending.Stay[player] then
		return true
	end
	local t = clock()
	if t > pending.AcceptAt + RESTART.ACK or not MatchService.TutorialDone(player) then
		return false, "late"
	end
	pending.Stay[player] = true
	pending.StartAt = math.max(pending.StartAt, t + RESTART.NOTE + RESTART.GRACE)
	match.EndDeadline = pending.StartAt
	broadcastState(match)
	return true
end

-- a pending restart is cancelled: the original end screen again (never shorter than now), told in this step
function RESTART.cancel(match)
	local pending = match.Restart
	if type(pending) ~= "table" then
		return
	end
	match.Restart = nil
	match.EndDeadline = math.max(clock(), pending.Deadline or 0)
	broadcastState(match)
end

-- a player out of the match (pcall'd in detachPlayer, D14): their ack goes with them; the leader's leaving cancels a
-- pending restart (nobody leads then)
function MatchService.RestartDetach(match, player)
	local pending = match.Restart
	if type(pending) ~= "table" or match.CleanedUp or pending.Started then
		return
	end
	pending.Stay[player] = nil
	if pending.Leader == player then
		RESTART.cancel(match)
	end
end

-- the end screen's tick (pcall'd in tickEnded, before its deadline test): a pending restart is cancelled once the rule
-- no longer names its leader (D23), and started at its moment (5.4): the players still in the match whose ack was
-- taken, the match cleaned up here (everybody home), then one real frame (D8) before the new match. true = cleaned up
function MatchService.RestartTick(match, t)
	local pending = match.Restart
	if type(pending) ~= "table" or match.CleanedUp or pending.Started then
		return false
	end
	if restartLeader(match) ~= pending.Leader then
		RESTART.cancel(match)
		return false
	end
	if t < pending.StartAt then
		return false
	end
	pending.Started = true
	local roster = {}
	for _, p in ipairs(match.Players) do
		if pending.Stay[p] then
			roster[#roster + 1] = p
		end
	end
	cleanupMatch(match)
	task.spawn(function()
		task.wait()
		local ok, err = pcall(RESTART.launch, pending.Level, roster, pending.Leader, pending.Level == match.DifficultyId)
		if not ok then
			warn("[MatchService] the restart failed: " .. tostring(err))
		end
	end)
	return true
end

-- one real frame after the cleanup (5.4): each roster player checked again (the same Player in the game, in no match,
-- no battle or dungeon run, no portal party, the tutorial done). A leader who fails starts nothing for anyone; a
-- member who fails is left out; neither gets a toast. StartMatch's nil (no slot, the build failed): the busy toast,
-- once each. again: the level just won ("Play again"). Returns the new match or nil
function RESTART.launch(levelId, roster, leader, again)
	local function free(p)
		if p.Parent == nil or playerMatch[p] ~= nil or p:GetAttribute(Config.Attr.InMatch) == true then
			return false
		end
		local inBattle = p:GetAttribute(Config.Attr.InBattle)
		if inBattle ~= nil and inBattle ~= false and inBattle ~= "" then
			return false
		end
		local locked = p:GetAttribute("PortalLocked")
		if locked ~= nil and locked ~= false and locked ~= "" then
			return false
		end
		return MatchService.TutorialDone(p)
	end
	if not free(leader) then
		return nil
	end
	local ready = {}
	for _, p in ipairs(roster) do
		if p == leader or free(p) then
			ready[#ready + 1] = p
		end
	end
	local newMatch = MatchService.StartMatch(levelId, ready, leader.UserId, again)
	if not newMatch then
		for _, p in ipairs(ready) do
			if p.Parent ~= nil then
				notify(p, "All sky arenas are busy, try again soon", "bad", 4)
			end
		end
	end
	return newMatch
end

----------------------------------------------------------------------
-- MatchState broadcast
----------------------------------------------------------------------
local function buildState(match, phase)
	local diff = match.Difficulty
	-- (held calls I2, 5.3) a pending restart: Stay on the entries whose ack was taken (the leader's from the tap)
	local pending = (phase == "Ended" and type(match.Restart) == "table") and match.Restart or nil
	local members = {}
	for _, p in ipairs(match.Players) do
		local fraction = 0
		local hum = Util.GetHumanoid(p)
		if hum and hum.MaxHealth > 0 then
			fraction = Util.Clamp(hum.Health / hum.MaxHealth, 0, 1)
		end
		members[#members + 1] = {
			UserId = p.UserId,
			Name = nameOf(p),
			Health = fraction,
			Downed = isDowned(p),
			Finished = match.Finished[p] == true,
			Tokens = match.Tokens[p] or 0,
			Stay = (pending and pending.Stay[p]) or nil,
		}
	end
	local state = {
		Phase = phase,
		DifficultyId = diff.Id,
		DifficultyName = diff.DisplayName,
		Color = diff.Color,
		Seconds = secondsLeft(match),
		Checkpoint = match.Checkpoint,
		TotalCheckpoints = match.TotalCheckpoints,
		TokensCollected = match.TeamTokens,
		TotalTokens = (match.Course and match.Course.TotalTokens) or 0,
		Members = members,
	}
	-- (held calls I2, 5.3) the Ended phase: Lead while the rule names the leader (the restart is open: its end part
	-- ran), Restart = { Level, In } while one is pending (In: whole seconds to the start, less the grace)
	if phase == "Ended" then
		local leader = match.RestartOpen and restartLeader(match) or nil
		state.Lead = leader and leader.UserId or nil
		if pending then
			state.Restart = { Level = pending.Level, In = math.max(0, math.ceil(pending.StartAt - RESTART.GRACE - clock() - 1e-3)) }
		end
	end
	return state
end

broadcastState = function(match)
	if match.State == "Setup" then
		return
	end
	local state = buildState(match, match.State)
	for _, p in ipairs(match.Players) do
		fireClient("MatchState", p, state)
	end
	match.LastStateAt = clock()
end

----------------------------------------------------------------------
-- Stop helpers (idempotent)
----------------------------------------------------------------------
local function stopHazards(match)
	local fn = match.StopHazards
	match.StopHazards = nil
	if fn then
		local ok, err = pcall(fn)
		if not ok then
			warn("[MatchService] hazard stop failed: " .. tostring(err))
		end
	end
end

local function stopTokens(match)
	local fn = match.StopTokens
	match.StopTokens = nil
	if fn then
		local ok, err = pcall(fn)
		if not ok then
			warn("[MatchService] token stop failed: " .. tostring(err))
		end
	end
end

local function destroyCourse(match)
	local course = match.Course
	if course and course.Folder then
		pcall(function()
			course.Folder:Destroy()
		end)
	elseif match.Seed then
		-- belt and braces: a Build() that threw after parenting could leave an orphan folder.
		-- Sweep it by name, but never touch a folder that belongs to another live match.
		local name = "Course_" .. tostring(match.Seed)
		local claimed = {}
		for _, m in pairs(matches) do
			if m ~= match and m.Course and m.Course.Folder then
				claimed[m.Course.Folder] = true
			end
		end
		for _, child in ipairs(Workspace:GetChildren()) do
			if child.Name == name and not claimed[child] then
				pcall(function()
					child:Destroy()
				end)
			end
		end
	end
end

----------------------------------------------------------------------
-- Tokens
----------------------------------------------------------------------
-- Pay `n` tokens into the persistent wallet. Also keeps Stats.TokensEarned (lifetime) correct:
-- if DataService.AddTokens already counts it we leave it alone, otherwise we add it here, so the
-- stat is right whichever way DataService is written (and never double counted).
local function creditTokens(player, n)
	local ds = deps.DataService
	if not ds then
		return
	end
	local profile = nil
	local before = 0
	if type(ds.GetProfile) == "function" then
		local ok, p = pcall(ds.GetProfile, player)
		if ok and type(p) == "table" and type(p.Stats) == "table" then
			profile = p
			before = numberOr(p.Stats.TokensEarned, 0)
		end
	end
	callDep("DataService", "AddTokens", player, n)
	if profile and numberOr(profile.Stats.TokensEarned, 0) == before then
		profile.Stats.TokensEarned = before + n
		callDep("DataService", "MarkDirty", player)
	end
end

-- Several pickups within TOKEN_TOAST_WINDOW share one toast, so the (max 4) toast stack on the
-- right edge is not flooded by a row of tokens.
local function queueTokenToast(match, player, gained, base)
	local pending = tokenToast[player]
	if pending then
		pending.Gained = pending.Gained + gained
		pending.Base = pending.Base + base
		return
	end
	pending = { Gained = gained, Base = base }
	tokenToast[player] = pending
	task.delay(TOKEN_TOAST_WINDOW, function()
		if tokenToast[player] == pending then
			tokenToast[player] = nil
		end
		if player.Parent == nil or playerMatch[player] ~= match then
			return
		end
		local text = "+" .. pending.Gained .. " Cloud Token" -- (playtest 2026-11-28 C20: the Theme.Currency name's case)
		if pending.Gained ~= 1 then
			text = text .. "s"
		end
		local extra = pending.Gained - pending.Base
		if extra > 0 then
			text = text .. " (pets +" .. extra .. ")"
		end
		notify(player, text, "token", 2)
	end)
end

-- TokenService calls this (through the match handle) with the pickup's base value.
-- Pets multiply the payout; a per-player carry keeps the rounding fair over time:
--   exact = base * multiplier + carry ; paid = floor(exact) ; carry = exact - paid
local function addTokens(match, player, n)
	if match.State ~= "Playing" or match.Stopped then
		return
	end
	if not isMember(match, player) then
		return
	end
	local base = math.floor(numberOr(n, 0) + 0.5)
	if base < 1 then
		return
	end
	local exact = base * tokenMultiplier(player) + (tokenCarry[player] or 0)
	local paid = math.floor(exact + 1e-6)
	if paid < base then
		paid = base -- the multiplier is >= 1, never pay less than the pickup is worth
	end
	tokenCarry[player] = math.max(0, exact - paid)

	local total = (match.Tokens[player] or 0) + paid
	match.Tokens[player] = total
	match.TeamTokens = match.TeamTokens + base -- team progress counts the course's own token value
	setAttr(player, Config.Attr.MatchTokens, total)
	creditTokens(player, paid)
	queueTokenToast(match, player, paid, base)
end

----------------------------------------------------------------------
-- Checkpoints, finish, void
----------------------------------------------------------------------
-- The checkpoint taken next after `from`: the lowest usable index above it (nil after the last).
-- Checkpoints count in order only, so a cannon flight or a lucky jump onto a later stage never skips one (bug #8).
local function nextCheckpointFrom(match, from)
	local checkpoints = match.Course.Checkpoints
	for index = from + 1, match.MaxCheckpoint do
		if checkpoints[index] then
			return index
		end
	end
	return nil
end

local function nextCheckpointIndex(match)
	return nextCheckpointFrom(match, match.Checkpoint)
end

-- (C22) the player's own trail: `index` is the checkpoint they are at now (reached by them, or the server put them
-- there); it only ever moves forward
local function markTrail(match, player, index)
	local rec = match.Recs[player]
	if rec and type(index) == "number" and index > (rec.Checkpoint or 0) then
		rec.Checkpoint = index
	end
end

-- (C22) the server placed the player at the team checkpoint (void rescue, revive, respawn): their trail is there
local function placedAtTeamCheckpoint(match, player)
	markTrail(match, player, match.Checkpoint)
end

-- (C22) is the player near this checkpoint pad (standing on it, or passing it within TRAIL.PAD / TRAIL.ABOVE)?
local function nearPad(cp, pos)
	local part = cp and cp.Part
	return part ~= nil and part.Parent ~= nil and isOverPart(part, pos, TRAIL.PAD, PAD_BELOW, TRAIL.ABOVE)
end

-- (C22) why the finish does not count for this player yet -> log text, toast text | nil when it does
local function finishRefusal(match, player, t)
	local rec = match.Recs[player]
	local at = rec and rec.Checkpoint or 0
	local missing = nextCheckpointFrom(match, at)
	if missing then
		return string.format("their trail ends at checkpoint %d of %d (next %d)", at, match.MaxCheckpoint, missing),
			string.format("Checkpoint %d first!", missing) -- (C22 review) the pad they missed, also when the team has it
	end
	local played = match.StartedAt and ((t or clock()) - match.StartedAt) or 0
	if type(match.MinSeconds) == "number" and played < match.MinSeconds then
		-- the wait as a clock ("0:12", like BattleService's waits): one short line, no lone "s" wrapped onto a second one
		local wait = math.max(1, math.ceil(match.MinSeconds - played))
		return string.format("%.1f s played, the course cannot be run under %.1f s", played, match.MinSeconds),
			string.format("Finish opens in %d:%02d", math.floor(wait / 60), wait % 60)
	end
	return nil
end

-- (C22 review) how far a footprint reaches along the horizontal vector w: the part's top rectangle grown `slack` studs
-- past each edge (the window isOverPart tests), in the part's own axes so a pad at any heading works
local function footprintReach(part, w, slack)
	local cf, hs = part.CFrame, part.Size * 0.5
	return math.abs(w:Dot(cf.RightVector)) * (hs.X + slack) + math.abs(w:Dot(cf.LookVector)) * (hs.Z + slack)
end

local function flatOf(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- (C22) the shortest way (studs, horizontal) through a chain of nodes { Pos, Part (nil = a spot), Slack }: a path that
-- visits node i at c_i + d_i is at least sum u_k . (p_{k+1} - p_k) long (u_k the unit direction of chain link k), which is
-- the chain's length plus sum d_i . (u_{i-1} - u_i): so the chain less each node's reach along its turn u_{i-1} - u_i is a
-- lower bound (exact on a straight chain, no guess at the real route).
function TRAIL.length(nodes)
	local zero = Vector3.new(0, 0, 0)
	local dirs = {}
	local length = 0
	for i = 2, #nodes do
		local d = nodes[i].Pos - nodes[i - 1].Pos
		local m = d.Magnitude
		length = length + m
		dirs[i - 1] = (m > 1e-6) and (d / m) or zero
	end
	for i, node in ipairs(nodes) do
		local turn = (dirs[i - 1] or zero) - (dirs[i] or zero)
		if node.Part then
			length = length - footprintReach(node.Part, turn, node.Slack)
		else
			length = length - node.Slack * turn.Magnitude
		end
	end
	return length
end

-- (C22) the shortest honest time to the finish of this course (seconds), see FLOOR_PACE. The chain's nodes are the start
-- spot (players start within START_SPREAD of it), every checkpoint pad and the finish pad (each within TOUCH_SLACK of
-- its edge).
local function minFinishSeconds(match)
	local course = match.Course
	local nodes = { { Pos = flatOf(course.StartCFrame.Position), Part = nil, Slack = START_SPREAD } }
	for index = 1, match.MaxCheckpoint do
		local cp = course.Checkpoints[index]
		if cp and cp.Part then
			nodes[#nodes + 1] = { Pos = flatOf(cp.Part.Position), Part = cp.Part, Slack = TOUCH_SLACK }
		end
	end
	if course.Finish then
		nodes[#nodes + 1] = { Pos = flatOf(course.Finish.Position), Part = course.Finish, Slack = TOUCH_SLACK }
	end
	local length = TRAIL.length(nodes)
	-- cannon legs: a flight carries its rider at most `carried` studs (pad centre to Target, plus the pad, a touch and the
	-- launch spot's drift) in FlightTime seconds; the 0.35 s charge is not counted
	local carried, flights = 0, 0
	local layout = match.Layout
	if type(layout) == "table" and type(layout.Steps) == "table" then
		for _, step in ipairs(layout.Steps) do
			local h = step.Hazard
			if step.Kind == "CannonPad" and type(h) == "table" and typeof(h.Pos) == "Vector3" and typeof(h.Target) == "Vector3" then
				carried = carried + flatOf(h.Target - h.Pos).Magnitude + numberOr(h.PadRadius, 3) * 1.5 + TOUCH_SLACK
				flights = flights + math.max(0, numberOr(h.FlightTime, 0))
			end
		end
	end
	return math.max(0, length - carried) / FLOOR_PACE + flights
end

-- (decision 59) a layout step's top in the world, as footprintReach reads a part
function TRAIL.top(match, step)
	return { CFrame = CFrame.new(match.Origin + step.Pos) * CFrame.Angles(0, math.rad(step.Yaw or 0), 0), Size = step.Size }
end

-- (decision 59) which of the steps first..last is under `pos` (the nearest one that is not above it) -> index | nil, also
-- nil when they stand on a step of another stage (laps are stacked, so one of first..last can still be near)
function TRAIL.stepUnder(match, pos, first, last)
	local best, least = nil, math.huge
	for i, step in ipairs(match.Layout.Steps) do
		local top = TRAIL.top(match, step)
		local rel = top.CFrame:PointToObjectSpace(pos)
		if rel.Y >= -PAD_BELOW then
			local gap = Vector3.new(math.max(0, math.abs(rel.X) - top.Size.X / 2), math.max(0, rel.Y - PAD_ABOVE), math.max(0, math.abs(rel.Z) - top.Size.Z / 2)).Magnitude
			if i < first or i > last then
				if gap == 0 and rel.Y <= GROUND_REACH then
					return nil
				end
			elseif gap < least then
				best, least = i, gap
			end
		end
	end
	return best
end

-- (decision 59) can the player have gone from `from` over checkpoint pad `index` to `to` in `seconds`? The rule is at TRAIL.
-- A pad whose part is gone is never given (as nearPad). It goes over every step twice: see `touch` at TRAIL.look
function TRAIL.passed(match, index, from, to, seconds)
	local layout = match.Layout
	local steps = type(layout) == "table" and layout.Steps
	local pads = steps and layout.Checkpoints
	local at = pads and pads[index]
	local cp = match.Course.Checkpoints[index]
	if not at or not (cp and cp.Part and cp.Part.Parent) then
		return false
	end
	local first, last = pads[index - 1] or 1, pads[index + 1] or #steps -- from the pad before it to the pad after it
	local a, b = TRAIL.stepUnder(match, from, first, last), TRAIL.stepUnder(match, to, first, last)
	if not a or not b or a > at or b <= at then
		return false
	end
	local nodes = { { Pos = flatOf(from), Slack = 0 } }
	for i = math.min(a + 1, at), b - 1 do
		nodes[#nodes + 1] = { Pos = flatOf(match.Origin + steps[i].Pos), Part = TRAIL.top(match, steps[i]), Slack = TOUCH_SLACK }
	end
	nodes[#nodes + 1] = { Pos = flatOf(to), Slack = 0 }
	return TRAIL.length(nodes) <= FLOOR_PACE * (math.min(seconds, TRAIL.STALL) + TICK) + TRAIL.DASH
end

-- (C22) one look at the player: their own trail takes their next pad when they are near it, or (decision 59) when they went
-- over it during a stall. rec.Look = { Root, Pos, At: the place the root is at and since when; From, FromAt: the place it
-- was at before the stall; BackAt: when it moved again; Jumped }. The stall's start is kept for one look more: the server
-- may show the way they went meanwhile as a quick slide, with a look in the middle of it. Nobody looks at a downed player,
-- and every move the server makes (teleportTo: a revive too) or a new character starts a new Look.
-- `touch`: the look comes from a touch on the finish, not from the server's own 4 Hz. A client can send any number of those,
-- so only the first between two looks of the server runs TRAIL.passed (look.Tried); of the later ones the last leaves its
-- place and time (look.Owed) and the server's next look runs that test: such a pad comes one look later.
function TRAIL.look(match, player, root, t, touch)
	local rec = match.Recs[player]
	if not rec then
		return
	end
	local pos = root.Position
	local look = rec.Look
	local mine = nextCheckpointFrom(match, rec.Checkpoint or 0)
	if look and not touch then
		local owed = look.Owed
		look.Tried, look.Owed = nil, nil
		if owed and owed.Pad == mine and TRAIL.passed(match, mine, owed.From, owed.To, owed.Seconds) then
			markTrail(match, player, mine)
			look.From = nil
			mine = nextCheckpointFrom(match, mine)
		end
	end
	if not look or look.Root ~= root then
		rec.Look = { Root = root, Pos = pos, At = t }
	elseif (pos - look.Pos).Magnitude > TRAIL.STILL then
		if t - look.At > TRAIL.LATE then
			look.From, look.FromAt, look.BackAt, look.Jumped = look.Pos, look.At, t, false
		elseif look.From and t - look.BackAt > TRAIL.LATE then
			look.From = nil
		end
		if look.From and flatOf(pos - look.Pos).Magnitude > TRAIL.LOOK then
			look.Jumped = true
		end
		look.Pos, look.At = pos, t
		if mine and look.From and look.Jumped then
			if touch and look.Tried then
				look.Owed = { Pad = mine, From = look.From, To = pos, Seconds = t - look.FromAt }
			elseif TRAIL.passed(match, mine, look.From, pos, t - look.FromAt) then
				markTrail(match, player, mine)
				look.From = nil -- one stall, one pad
				mine = nextCheckpointFrom(match, mine)
			end
			look.Tried = touch
		end
	end
	if mine and nearPad(match.Course.Checkpoints[mine], pos) then
		markTrail(match, player, mine)
	end
end

reachCheckpoint = function(match, index, byPlayer)
	if match.State ~= "Playing" or match.Stopped then
		return
	end
	if index ~= nextCheckpointIndex(match) then
		return -- an older one, or a later one before the one in between: ignored, never a skip
	end
	local cp = match.Course.Checkpoints[index]
	if not cp then
		return
	end
	match.Checkpoint = index
	if byPlayer then
		markTrail(match, byPlayer, index) -- (C22) the one who took it is there
	end
	notifyAll(match, string.format("Checkpoint %d/%d reached!", index, match.TotalCheckpoints), "good", 3.5)

	-- heal everyone who is up (pets can boost their owner's heal), collect the downed
	local downedList = {}
	for _, p in ipairs(copyList(match.Players)) do
		if isMember(match, p) then
			if isDowned(p) then
				table.insert(downedList, p)
			else
				local fraction = Config.Damage.CheckpointHealFraction * (1 + perkOf(p, "CheckpointHeal"))
				callDep("DamageService", "HealFraction", p, Util.Clamp(fraction, 0, 1))
			end
		end
	end

	-- lift up the downed teammates right here
	for i, p in ipairs(downedList) do
		teleportTo(p, spreadCFrame(cp.SpawnCFrame, i, #downedList, CHECKPOINT_SPREAD))
		placedAtTeamCheckpoint(match, p) -- (C22)
		callDep("DamageService", "Revive", p)
		local who = "your team"
		if byPlayer and byPlayer ~= p then
			who = nameOf(byPlayer)
		end
		notify(p, "Revived by " .. who .. "!", "good", 3)
	end
	if #downedList > 0 then
		notifyAll(match, "Team is back on its feet!", "good", 3)
	end
	broadcastState(match)
end

local function onCheckpointTouched(match, index, hit)
	if match.State ~= "Playing" or match.Stopped then
		return
	end
	local player = Util.PlayerFromPart(hit)
	if not player or not isMember(match, player) then
		return
	end
	if isDowned(player) or match.Finished[player] then
		return
	end
	local hum, root = getLive(player)
	if not hum or not root then
		return
	end
	-- (C22 review) the touch counts only with the player AT the pad (the poll's windows): an exploit client can fire
	-- touches for its own parts from anywhere on the course
	local cp = match.Course.Checkpoints[index]
	local pos = root.Position
	-- (C22) the player's own trail: this pad, when it is the next one on it
	local rec = match.Recs[player]
	if rec and index == nextCheckpointFrom(match, rec.Checkpoint or 0) and nearPad(cp, pos) then
		markTrail(match, player, index)
	end
	if cp and cp.Part and cp.Part.Parent and isOverPart(cp.Part, pos, TOUCH_SLACK, PAD_BELOW, PAD_ABOVE) then
		reachCheckpoint(match, index, player)
	end
end

markFinished = function(match, player)
	if match.State ~= "Playing" or match.Finished[player] then
		return
	end
	if isDowned(player) or not isMember(match, player) then
		return
	end
	-- (C22) the finish counts only after the player's own trail (every checkpoint, in order, or the server placing
	-- them at the team's) and never before the course's shortest honest time; a refusal is logged once per player and
	-- (review) told every REFUSAL_TOAST_EVERY seconds while they stay on the pad: the missing pad, or the wait
	local now = clock()
	local why, toast = finishRefusal(match, player, now)
	if why then
		local rec = match.Recs[player]
		if rec then
			if not rec.FinishRefused then
				rec.FinishRefused = true
				warn(string.format("[MatchService] finish refused for %s (match %d, %s): %s", nameOf(player), match.Id, tostring(match.DifficultyId), why))
			end
			if not rec.RefusalToastAt or now - rec.RefusalToastAt >= REFUSAL_TOAST_EVERY then
				rec.RefusalToastAt = now
				notify(player, toast, "bad", 3)
			end
		end
		return
	end
	-- (C22 review) a finish close to the floor is accepted and logged: a waited-out teleport run looks like this
	local played = match.StartedAt and (now - match.StartedAt) or 0
	if type(match.MinSeconds) == "number" and match.MinSeconds > 0 and played < match.MinSeconds * FAST_FINISH_LOG then
		warn(string.format("[MatchService] fast finish by %s (match %d, %s): %.1f s played, the floor is %.1f s", nameOf(player), match.Id, tostring(match.DifficultyId), played, match.MinSeconds))
	end
	match.Finished[player] = true
	match.FinishCount = match.FinishCount + 1
	-- park them safely on the pad and keep them out of harm's way
	teleportTo(player, spreadCFrame(finishCFrame(match), match.FinishCount, Config.Match.MaxPlayers, FINISH_SPREAD))
	setFrozen(player, true)
	callDep("DamageService", "GrantInvulnerability", player, 3)
	notify(player, "You made it! Wait for your team.", "good", 4)
	notifyAll(match, nameOf(player) .. " reached the finish!", "good", 3, player)
	broadcastState(match)
end

local function onFinishTouched(match, hit)
	if match.State ~= "Playing" or match.Stopped then
		return
	end
	local player = Util.PlayerFromPart(hit)
	if not player or not isMember(match, player) then
		return
	end
	local hum, root = getLive(player)
	if not hum or not root then
		return
	end
	-- (C22 review) only with the player AT the finish pad (a reported touch from anywhere else is ignored)
	local pad = match.Course.Finish
	if not (pad and pad.Parent and isOverPart(pad, root.Position, TOUCH_SLACK, PAD_BELOW, PAD_ABOVE)) then
		return
	end
	-- (decision 59) the touch can come before the next look: a stall that ended on the finish has its last pad now
	if not isDowned(player) then
		TRAIL.look(match, player, root, clock(), true)
	end
	markFinished(match, player)
end

-- Player fell below the course. Damage them (unless downed / finished), then bring them back.
local function handleVoid(match, player, wasDowned, finished)
	if finished then
		teleportTo(player, finishCFrame(match))
		return
	end
	if not wasDowned then
		local dmg = Config.Damage.VoidDamage[match.DifficultyId] or 20
		callDep("DamageService", "Damage", player, dmg, "Void", { IgnoreIFrames = true })
	end
	teleportTo(player, jitterCFrame(teamSpawnCFrame(match), CHECKPOINT_SPREAD))
	placedAtTeamCheckpoint(match, player) -- (C22)
	if not isDowned(player) then
		callDep("DamageService", "GrantInvulnerability", player, 1.5)
	end
end

-- Is the player standing on (or a step above) something solid? Humanoid.FloorMaterial answers that on
-- the peer that simulates the character; this runs on the server, so a short ray down from the root
-- backs it up and the rule keeps working even where the server never sees a floor material.
-- CanCollide = false parts (tokens, storm / wind volumes, faded clouds) are ignored like physics does.
local function isGrounded(hum, root)
	local okFloor, floor = pcall(function()
		return hum.FloorMaterial
	end)
	if okFloor and floor ~= nil and floor ~= Enum.Material.Air then
		return true
	end
	local okRay, hit = pcall(function()
		if not groundParams then
			groundParams = RaycastParams.new()
			groundParams.FilterType = Enum.RaycastFilterType.Exclude
			groundParams.RespectCanCollide = true
		end
		groundParams.FilterDescendantsInstances = { root.Parent }
		return Workspace:Raycast(root.Position, Vector3.new(0, -GROUND_REACH, 0), groundParams)
	end)
	return okRay and hit ~= nil
end

-- Laps are stacked: a missed jump on a Spiral (or any overlapping layout) usually lands on a lower lap
-- 15-40 studs down, long before KillY, so the plane alone never punishes it and the player is stranded
-- behind the team. Per player we remember the height they last stood at (rec.LastGroundY) and whether
-- they have been in the air since (rec.Airborne). Touching ground again more than FALL_DROP studs below
-- that height is a fall: this returns true ONCE, then the caller rescues the player (handleVoid /
-- teleport), which also clears the memory.
--   * only a settled poll (on the ground, not falling fast) is judged and may move the reference, so a
--     cannon flight, bounce, dash or the last metres of a fall can neither trigger nor corrupt it; the
--     legitimate landings after a launch are at most 4 studs below the take-off (see FALL_DROP)
--   * a real fall always has a poll that is moving down in the air before the landing (>= 0.35 s in the
--     air against a 0.25 s poll), so a position that merely jumps (teleport, respawn, lag) with no such
--     poll in between is never read as a fall
--   * the reference is the player's OWN last standing height, not the team checkpoint: stragglers on the
--     previous stage can be ~15 studs below the new checkpoint and are not falling
--   * a new character (respawn) and every teleportTo() start with a clean slate
-- Call it only for live members who are neither downed nor finished.
local function landedOnLowerLap(match, player, hum, root)
	local rec = match.Recs[player]
	if not rec then
		return false
	end
	if rec.GroundRoot ~= root then
		rec.GroundRoot = root
		rec.LastGroundY = nil
		rec.Airborne = false
	end
	local vy = numberOr(root.AssemblyLinearVelocity.Y, 0)
	if vy < -FALLING_SPEED then
		rec.Airborne = true
		return false
	end
	if not isGrounded(hum, root) then
		if vy < -DESCENT_SPEED then
			rec.Airborne = true
		end
		return false
	end
	local y = root.Position.Y
	local last = rec.LastGroundY
	local flew = rec.Airborne == true
	rec.Airborne = false
	if flew and last and y < last - FALL_DROP then
		rec.LastGroundY = nil
		return true
	end
	rec.LastGroundY = y
	return false
end

----------------------------------------------------------------------
-- Per-player hooks: character respawn + death
----------------------------------------------------------------------
local function attachDied(match, player, hum)
	local rec = match.Recs[player]
	if not rec then
		return
	end
	if rec.DiedConn then
		rec.DiedConn:Disconnect()
		rec.DiedConn = nil
	end
	rec.DiedConn = hum.Died:Connect(function()
		if match.Stopped or not isMember(match, player) then
			return
		end
		-- a KO'd character that dies for real (reset button) comes back healthy at the checkpoint
		setAttr(player, Config.Attr.Downed, false)
		broadcastState(match)
	end)
end

local function onCharacterAdded(match, player, char)
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		local root = char:WaitForChild("HumanoidRootPart", 10)
		if not hum or not root then
			return
		end
		if not isMember(match, player) or match.Stopped then
			return
		end
		attachDied(match, player, hum)

		task.wait(RESPAWN_FIX_DELAY)
		if match.Stopped or not isMember(match, player) then
			return
		end
		if player.Character ~= char or hum.Parent == nil or hum.Health <= 0 then
			return
		end

		-- PlayerService normally already placed us via GetRespawnCFrame; make sure.
		local finished = match.Finished[player] == true
		local target = teamSpawnCFrame(match)
		if finished then
			target = finishCFrame(match)
		end
		if (root.Position - target.Position).Magnitude > 80 then
			if finished then
				teleportTo(player, spreadCFrame(target, 1, Config.Match.MaxPlayers, FINISH_SPREAD))
			else
				teleportTo(player, jitterCFrame(target, CHECKPOINT_SPREAD))
			end
		end
		if not finished then
			placedAtTeamCheckpoint(match, player) -- (C22) a respawn comes back at the team checkpoint
		end

		-- respawn rule: back at the checkpoint immediately, 50% health, no penalty
		setAttr(player, Config.Attr.Downed, false)
		callDep("DamageService", "SetHealthFraction", player, Config.Damage.ReviveHealthFraction)
		callDep("DamageService", "GrantInvulnerability", player, 2)
		if match.State == "Countdown" or finished then
			setFrozen(player, true)
		end
	end)
end

local function hookPlayer(match, player)
	local rec = match.Recs[player]
	if not rec then
		return
	end
	table.insert(rec.Conns, player.CharacterAdded:Connect(function(char)
		onCharacterAdded(match, player, char)
	end))
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			attachDied(match, player, hum)
		end
	end
end

----------------------------------------------------------------------
-- Membership
----------------------------------------------------------------------
local function enrollPlayer(match, player, index, count)
	playerMatch[player] = match
	match.Tokens[player] = 0
	match.Recs[player] = { Conns = {}, Checkpoint = 0 }
	-- InMatch first: the lobby watchdog would otherwise yank a player standing at y=800 home
	setAttr(player, Config.Attr.InMatch, true)
	setAttr(player, Config.Attr.Downed, false)
	setAttr(player, Config.Attr.MatchTokens, 0)
	callDep("DamageService", "SetHealthFraction", player, 1)
	callDep("DamageService", "GrantInvulnerability", player, Config.Match.IntroCountdown + 2)
	teleportTo(player, spreadCFrame(match.Course.StartCFrame, index, count, START_SPREAD))
	setFrozen(player, true)
	hookPlayer(match, player)
end

-- Remove a player from a match and (optionally) send them home. Does not end the match.
detachPlayer = function(match, player, toLobby)
	if playerMatch[player] ~= match then
		return
	end
	playerMatch[player] = nil
	removeValue(match.Players, player)
	match.Alive[player] = nil
	-- (held calls I2, D14) the restart's bookkeeping: the leaver's ack goes; the leader's leaving cancels a pending one
	pcall(MatchService.RestartDetach, match, player)
	local rec = match.Recs[player]
	match.Recs[player] = nil
	if rec then
		for _, conn in ipairs(rec.Conns) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		if rec.DiedConn then
			pcall(function()
				rec.DiedConn:Disconnect()
			end)
		end
	end
	-- a rider leaving mid cannon flight gets the steering (WalkSpeed / AutoRotate) back now, not at the touchdown
	callDep("HazardService", "ReleaseFlight", player)
	if player.Parent == nil then
		return -- they left the game, nothing to restore
	end

	local wasDowned = isDowned(player)
	setFrozen(player, false)
	if wasDowned then
		-- silently leave the downed state (restores look + walk speed); fall back to a full Revive
		local cleared = callDep("DamageService", "ClearDowned", player)
		if not cleared then
			callDep("DamageService", "Revive", player)
		end
	end
	setAttr(player, Config.Attr.InMatch, false)
	setAttr(player, Config.Attr.Downed, false)
	setAttr(player, Config.Attr.MatchTokens, 0)
	fireClient("MatchState", player, nil)
	if toLobby then
		callDep("PlayerService", "ApplyHumanoidStats", player)
		callDep("PlayerService", "SendToLobby", player)
	end
end

----------------------------------------------------------------------
-- Cleanup
----------------------------------------------------------------------
cleanupMatch = function(match)
	if match.CleanedUp then
		return
	end
	match.CleanedUp = true
	match.Stopped = true
	if match.State ~= "Ended" then
		match.State = "Ended"
	end
	if not match.Reason then
		match.Reason = "abandoned"
	end

	-- 1. stop everything that runs inside the course
	stopHazards(match)
	stopTokens(match)

	-- 2. event connections owned by the match
	for _, conn in ipairs(match.Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	match.Connections = {}

	-- 3. players home (each in its own pcall so one bad character cannot strand the rest)
	for _, p in ipairs(copyList(match.Players)) do
		local ok, err = pcall(detachPlayer, match, p, true)
		if not ok then
			warn("[MatchService] detach failed: " .. tostring(err))
			playerMatch[p] = nil
		end
	end
	match.Players = {}
	match.Alive = {}

	-- 4. the course itself
	destroyCourse(match)

	-- 5. free the slot
	if slots[match.Slot] == match then
		slots[match.Slot] = nil
	end
	matches[match.Id] = nil

	-- 6. tell the world
	MatchService.MatchEnded:Fire(match, match.Won == true)
end

----------------------------------------------------------------------
-- Ending a match (victory / defeat / timeout / abandoned)
----------------------------------------------------------------------
-- Stats for every member: Matches always, Wins + BestTimes only for finishers of a won match.
-- Runs off the worker thread so a slow DataService can never stall the match state machine.
local function recordStats(match, roster, won, seconds)
	local diffId = match.DifficultyId
	local finished = {}
	for _, p in ipairs(roster) do
		finished[p] = won and match.Finished[p] == true
	end
	task.spawn(function()
		for _, p in ipairs(roster) do
			if p.Parent ~= nil then
				callDep("DataService", "RecordMatch", p, diffId, finished[p] == true, seconds)
				callDep("DataService", "Sync", p)
			end
		end
	end)
end

endMatch = function(match, won, reason)
	if match.Stopped or match.State == "Ended" then
		return
	end
	local t = clock()
	local playSeconds = 0
	if match.StartedAt then
		playSeconds = t - match.StartedAt
	end
	if reason == "timeout" then
		playSeconds = match.Difficulty.TimeLimit
	end
	match.State = "Ended"
	match.Won = won
	match.Reason = reason
	match.EndedAt = t
	stopTokens(match)

	if reason == "abandoned" or #match.Players == 0 then
		cleanupMatch(match)
		return
	end

	-- (held calls I2) the restart's first part, above the bonus: the leader's highest unlocked level before recordStats
	-- (the obby's Next). It and the second part below are pcall'd: a raise costs the restart only, never the bonus, the
	-- stats, the results or the end screen
	local okBefore, restartBefore = pcall(MatchService.RestartBefore, match)

	-- victory bonus goes to everybody who made it to the finish
	local bonusValue = 0
	if won then
		-- (owner decision 53) the smaller one when this match was started by "Play again"
		local bonusOf = match.Again and Config.Match.TokenBonusOnAgain or Config.Match.TokenBonusOnWin
		bonusValue = bonusOf[match.DifficultyId] or 0
	end
	local bonuses = {}
	for _, p in ipairs(match.Players) do
		if won and bonusValue > 0 and match.Finished[p] then
			bonuses[p] = bonusValue
			creditTokens(p, bonusValue)
		end
	end

	recordStats(match, copyList(match.Players), won, Util.Round(playSeconds, 1))

	-- (held calls I2) the restart's second part: each player's own MatchResult fields (Lead; the leader's Next)
	local okFields, restartFields = pcall(MatchService.RestartEnded, match, okBefore and restartBefore or nil)
	if not okFields or type(restartFields) ~= "table" then
		restartFields = {}
	end

	local members = {}
	for _, p in ipairs(match.Players) do
		members[#members + 1] = {
			Name = nameOf(p),
			MatchTokens = match.Tokens[p] or 0,
			Finished = match.Finished[p] == true,
			Downed = isDowned(p),
		}
	end
	local diff = match.Difficulty
	for _, p in ipairs(match.Players) do
		local extra = restartFields[p] or {}
		fireClient("MatchResult", p, {
			Won = won,
			Reason = reason,
			Seconds = math.floor(playSeconds + 0.5),
			MatchTokens = match.Tokens[p] or 0,
			Bonus = bonuses[p] or 0,
			DifficultyId = diff.Id,
			DifficultyName = diff.DisplayName,
			Stars = diff.Stars,
			TotalTokens = (match.Course and match.Course.TotalTokens) or 0,
			Members = members,
			Lead = extra.Lead, -- (held calls I2) the leader's user id, when this player may take part in a restart
			Next = extra.Next, -- (held calls I2) the leader's own: the level this win unlocked
		})
		callDep("DamageService", "GrantInvulnerability", p, 2)
	end

	match.EndDeadline = t + Config.Match.EndScreenSeconds
	broadcastState(match)
end

----------------------------------------------------------------------
-- The worker loop
----------------------------------------------------------------------
local function refreshAlive(match)
	local alive = {}
	for _, p in ipairs(match.Players) do
		if not isDowned(p) then
			alive[p] = true
		end
	end
	match.Alive = alive
end

local function beginPlaying(match, t)
	match.State = "Playing"
	match.StartedAt = t
	match.LastStateAt = 0
	for _, p in ipairs(copyList(match.Players)) do
		if isMember(match, p) and not match.Finished[p] then
			setFrozen(p, false)
		end
	end
	notifyAll(match, "Go! Climb together.", "good", 3.5)
	broadcastState(match)
end

local function processPlayerPlaying(match, player)
	local hum, root = getLive(player)
	if not hum or not root then
		return
	end
	local course = match.Course
	local downed = isDowned(player)
	local finished = match.Finished[player] == true

	if root.Position.Y < killYOf(match) then
		handleVoid(match, player, downed, finished)
		return
	end
	if downed or finished then
		return
	end

	-- missed jump onto a lower lap of a stacked course: same penalty as falling into the void
	if landedOnLowerLap(match, player, hum, root) then
		handleVoid(match, player, false, false)
		return
	end

	-- checkpoints: only the NEXT one counts (in order, bug #8); standing on a later one does nothing until then
	local pos = root.Position
	local nextIndex = nextCheckpointIndex(match)
	local cp = nextIndex and course.Checkpoints[nextIndex]
	if cp and cp.Part and cp.Part.Parent and isOverPart(cp.Part, pos, 2, PAD_BELOW, PAD_ABOVE) then
		reachCheckpoint(match, nextIndex, player)
	end
	-- (C22) the player's own trail: their next pad, when they are near it (looser than the team's test on purpose) or went
	-- over it during a stall (decision 59)
	TRAIL.look(match, player, root, clock())

	local pad = course.Finish
	if pad and pad.Parent and isOverPart(pad, pos, 1, PAD_BELOW, PAD_ABOVE) then
		markFinished(match, player)
	end
end

local function tickPlaying(match, t)
	for _, player in ipairs(copyList(match.Players)) do
		if isMember(match, player) and match.State == "Playing" and not match.Stopped then
			local ok, err = pcall(processPlayerPlaying, match, player)
			if not ok then
				warn("[MatchService] player tick failed: " .. tostring(err))
			end
			if match.Finished[player] then
				callDep("DamageService", "GrantInvulnerability", player, 1)
			end
		end
	end
	if match.State ~= "Playing" or match.Stopped then
		return
	end

	refreshAlive(match)
	local aliveCount = 0
	local finishedAlive = 0
	for p in pairs(match.Alive) do
		aliveCount = aliveCount + 1
		if match.Finished[p] then
			finishedAlive = finishedAlive + 1
		end
	end

	if aliveCount > 0 and finishedAlive == aliveCount then
		endMatch(match, true, "victory")
		return
	end
	if aliveCount == 0 then
		endMatch(match, false, "defeat")
		return
	end

	local limit = match.Difficulty.TimeLimit
	local left = limit - (t - match.StartedAt)
	if left <= 0 then
		endMatch(match, false, "timeout")
		return
	end
	if limit > 150 and left <= 60 and not match.Warned60 then
		match.Warned60 = true
		notifyAll(match, "One minute left!", "bad", 4)
	end

	if t - match.LastStateAt >= STATE_INTERVAL then
		broadcastState(match)
	end
end

local function tickEnded(match, t)
	local killY = killYOf(match)
	for _, player in ipairs(copyList(match.Players)) do
		if isMember(match, player) then
			callDep("DamageService", "GrantInvulnerability", player, 1)
			local hum, root = getLive(player)
			if hum and root then
				-- no damage on the results screen, just bring them back
				if root.Position.Y < killY then
					if match.Finished[player] then
						teleportTo(player, finishCFrame(match))
					else
						teleportTo(player, jitterCFrame(teamSpawnCFrame(match), CHECKPOINT_SPREAD))
					end
				elseif not match.Finished[player] and not isDowned(player) and landedOnLowerLap(match, player, hum, root) then
					-- missed jump onto a lower lap: same free rescue
					teleportTo(player, jitterCFrame(teamSpawnCFrame(match), CHECKPOINT_SPREAD))
				end
			end
		end
	end
	-- (held calls I2) the restart's part (pcall'd: a raise costs the restart only): a cancel, or the start at its
	-- moment, which cleans this match up
	local okRestart, restarted = pcall(MatchService.RestartTick, match, t)
	if okRestart and restarted then
		return
	end
	if t >= (match.EndDeadline or t) then
		cleanupMatch(match)
		return
	end
	if t - match.LastStateAt >= STATE_INTERVAL then
		broadcastState(match)
	end
end

local function tickMatch(match)
	local t = clock()
	if #match.Players == 0 then
		if match.State ~= "Ended" then
			match.State = "Ended"
			match.Won = false
			match.Reason = "abandoned"
		end
		cleanupMatch(match)
		return
	end
	refreshAlive(match)

	if match.State == "Countdown" then
		if t >= match.CountdownEnd then
			beginPlaying(match, t)
		else
			local remaining = math.ceil(match.CountdownEnd - t)
			if remaining ~= match.LastCountdown then
				match.LastCountdown = remaining
				broadcastState(match)
			end
		end
	elseif match.State == "Playing" then
		tickPlaying(match, t)
	elseif match.State == "Ended" then
		tickEnded(match, t)
	end
end

local function runMatch(match)
	local errors = 0
	while not match.Stopped do
		local ok, err = pcall(tickMatch, match)
		if ok then
			errors = 0
		else
			errors = errors + 1
			warn("[MatchService] tick error (match " .. tostring(match.Id) .. "): " .. tostring(err))
			if errors >= MAX_TICK_ERRORS then
				warn("[MatchService] closing broken match " .. tostring(match.Id))
				pcall(cleanupMatch, match)
				break
			end
		end
		task.wait(TICK)
	end
end

----------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------
local function allocateSlot()
	for s = 1, Config.Match.MaxConcurrent do
		if slots[s] == nil then
			return s
		end
	end
	return nil
end

-- True when another live match already uses this layout seed (course folders are named after it).
local function seedInUse(match, seed)
	for _, m in pairs(matches) do
		if m ~= match and m.Seed == seed then
			return true
		end
	end
	return false
end

-- Keep only checkpoints the match can actually use: a table with a numeric index and a spawn
-- CFrame (derived from the pad when the builder did not supply one).
local function cleanCheckpoints(raw)
	local clean = {}
	local count = 0
	local maxIndex = 0
	for index, cp in pairs(raw or {}) do
		if type(index) == "number" and type(cp) == "table" then
			if typeof(cp.SpawnCFrame) ~= "CFrame" and cp.Part then
				cp.SpawnCFrame = cp.Part.CFrame * CFrame.new(0, cp.Part.Size.Y / 2 + 3.5, 0)
			end
			if typeof(cp.SpawnCFrame) == "CFrame" then
				clean[index] = cp
				count = count + 1
				if index > maxIndex then
					maxIndex = index
				end
			end
		end
	end
	return clean, count, maxIndex
end

-- Generate (and validate) a layout, build the course, attach hazards + token pickup, and hook the
-- checkpoint / finish touch events. Errors propagate to the caller (StartMatch cleans up).
local function setupCourse(match)
	local CB = deps.CourseBuilder
	if not CB or type(CB.GenerateLayout) ~= "function" or type(CB.Build) ~= "function" then
		error("CourseBuilder dependency missing")
	end
	match.Origin = Config.Match.ArenaOrigin + Vector3.new((match.Slot - 1) * Config.Match.SlotSpacing, 0, 0)

	local layout = nil
	for attempt = 1, LAYOUT_ATTEMPTS do
		-- match ids are unique per server, so ids far apart in seed space keep concurrent matches
		-- from sharing a seed (and thus a Course_<seed> folder name); bump past any live collision
		local seed = os.time() + match.Id * 100003 + attempt
		while seedInUse(match, seed) do
			seed = seed + 1
		end
		local okLayout, result = pcall(CB.GenerateLayout, match.DifficultyId, seed)
		if okLayout and type(result) == "table" then
			layout = result
			match.Seed = result.Seed or seed
			local valid = true
			if type(CB.ValidateLayout) == "function" then
				local okValid, isValid, problems = pcall(CB.ValidateLayout, result)
				if okValid and isValid == false then
					valid = false
					local first = "?"
					if type(problems) == "table" and problems[1] then
						first = tostring(problems[1])
					end
					warn("[MatchService] layout seed " .. tostring(seed) .. " failed validation: " .. first)
				end
			end
			if valid then
				break
			end
		else
			warn("[MatchService] GenerateLayout failed: " .. tostring(result))
		end
	end
	if not layout then
		error("could not generate a course layout")
	end

	local okBuild, info = pcall(CB.Build, layout, match.Origin, Workspace)
	if not okBuild or type(info) ~= "table" then
		error("course build failed: " .. tostring(info))
	end
	match.Layout = layout
	match.Course = info
	if typeof(info.StartCFrame) ~= "CFrame" or not info.Finish then
		error("course is missing its start or finish")
	end
	match.Archetype = info.Archetype or layout.Archetype

	local clean, count, maxIndex = cleanCheckpoints(info.Checkpoints)
	info.Checkpoints = clean
	match.TotalCheckpoints = count
	match.MaxCheckpoint = maxIndex
	match.MinSeconds = minFinishSeconds(match) -- (C22)

	-- hazards pause unless the match is actually being played
	local hazardHandle = {
		IsActive = function()
			return match.State == "Playing" and not match.Stopped
		end,
	}
	local HS = deps.HazardService
	if HS and type(HS.Attach) == "function" then
		local okH, stopH = pcall(HS.Attach, info.Folder, hazardHandle)
		if okH and type(stopH) == "function" then
			match.StopHazards = stopH
		elseif not okH then
			warn("[MatchService] HazardService.Attach failed: " .. tostring(stopH))
		end
	end

	local TS = deps.TokenService
	if TS and type(TS.Watch) == "function" then
		local tokenHandle = {
			AddTokens = function(player, n)
				addTokens(match, player, n)
			end,
		}
		local okT, stopT = pcall(TS.Watch, info.Folder, tokenHandle)
		if okT and type(stopT) == "function" then
			match.StopTokens = stopT
		elseif not okT then
			warn("[MatchService] TokenService.Watch failed: " .. tostring(stopT))
		end
	end

	-- Touched gives instant feedback, the 4 Hz proximity poll in the worker loop is the backup.
	for index, cp in pairs(info.Checkpoints) do
		if cp.Part then
			table.insert(match.Connections, cp.Part.Touched:Connect(function(hit)
				onCheckpointTouched(match, index, hit)
			end))
		end
	end
	table.insert(match.Connections, info.Finish.Touched:Connect(function(hit)
		onFinishTouched(match, hit)
	end))
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
-- deps = { PlayerService, DamageService, DataService, HazardService, TokenService, CourseBuilder,
--          PetService }
function MatchService.Init(d)
	deps = d or deps or {}
	if initialized then
		return
	end
	initialized = true

	-- Reset-button deaths should respawn quickly (the match rule is "back at the checkpoint").
	pcall(function()
		if Players.RespawnTime > SHORT_RESPAWN_TIME then
			Players.RespawnTime = SHORT_RESPAWN_TIME
		end
	end)

	local okRemote, leaveRemote = pcall(Remotes.Get, "LeaveMatch")
	if okRemote and leaveRemote then
		leaveRemote.OnServerEvent:Connect(function(player)
			MatchService.LeaveMatch(player)
		end)
	else
		warn("[MatchService] LeaveMatch remote unavailable")
	end

	Players.PlayerRemoving:Connect(function(player)
		local match = playerMatch[player]
		if match then
			detachPlayer(match, player, false)
			if #match.Players == 0 and not match.CleanedUp then
				if match.State ~= "Ended" then
					match.State = "Ended"
					match.Won = false
					match.Reason = "abandoned"
				end
				cleanupMatch(match)
			end
		end
		tokenCarry[player] = nil
		tokenToast[player] = nil
	end)

	local dmg = deps.DamageService
	if dmg and dmg.PlayerDowned and type(dmg.PlayerDowned.Connect) == "function" then
		dmg.PlayerDowned:Connect(function(player)
			local match = playerMatch[player]
			if not match or match.State ~= "Playing" or match.Stopped then
				return
			end
			notifyAll(match, nameOf(player) .. " is down! Next flag revives.", "bad", 4, player)
			broadcastState(match)
		end)
	end
end

-- Start a match for `players` on the lowest free slot. Returns the match, or nil when no arena
-- slot is free / the course could not be built.
-- (held calls I2, D2) leaderId: the user id of the player who leads the match (the pad's first player, a restart's
-- leader); recorded only when that player is in the match; nil = nobody leads it (nobody can restart it)
-- (owner decision 53) again: true only from RESTART.launch, the same level again; its win pays TokenBonusOnAgain
function MatchService.StartMatch(difficultyId, players, leaderId, again)
	if not initialized then
		warn("[MatchService] StartMatch before Init")
		return nil
	end
	local diff = Config.GetDifficulty(difficultyId)
	if not diff then
		warn("[MatchService] unknown difficulty " .. tostring(difficultyId))
		return nil
	end

	local candidates = {}
	local seen = {}
	for _, p in ipairs(players or {}) do
		if p and p.Parent ~= nil and not seen[p] and not playerMatch[p] and #candidates < Config.Match.MaxPlayers then
			seen[p] = true
			table.insert(candidates, p)
		end
	end
	if #candidates == 0 then
		return nil
	end

	local slot = allocateSlot()
	if not slot then
		return nil
	end

	nextMatchId = nextMatchId + 1
	local match = {
		Id = nextMatchId,
		DifficultyId = diff.Id,
		Difficulty = diff,
		Slot = slot,
		Players = {},
		Alive = {},
		State = "Setup",
		Checkpoint = 0,
		TotalCheckpoints = 0,
		MaxCheckpoint = 0,
		StartedAt = nil,
		Course = nil,
		Won = false,
		Reason = nil,
		TeamTokens = 0, -- course token value collected by the team (pet bonus not included)
		FinishCount = 0,
		LastStateAt = 0,
		Tokens = {}, -- Player -> tokens paid out this match (pet bonus included)
		Finished = {}, -- Player -> true
		Recs = {}, -- Player -> { Conns, DiedConn, Checkpoint (C22: the player's own trail), Look (TRAIL.look), FinishRefused, RefusalToastAt }
		MinSeconds = 0, -- (C22) the course's shortest honest time, set by setupCourse
		Again = again == true, -- (owner decision 53) started by "Play again": the smaller win bonus
		Connections = {}, -- match-level connections (checkpoint / finish Touched)
		Stopped = false,
		CleanedUp = false,
	}
	slots[slot] = match -- reserve the slot before anything can yield
	matches[match.Id] = match

	local okSetup, errSetup = pcall(setupCourse, match)
	if not okSetup then
		warn("[MatchService] setup failed: " .. tostring(errSetup))
		match.Stopped = true
		stopHazards(match)
		stopTokens(match)
		for _, conn in ipairs(match.Connections) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		destroyCourse(match)
		slots[slot] = nil
		matches[match.Id] = nil
		return nil
	end

	-- players may have left while the course was being built
	local present = {}
	for _, p in ipairs(candidates) do
		if p.Parent ~= nil and not playerMatch[p] then
			table.insert(present, p)
		end
	end
	if #present == 0 then
		match.Won = false
		match.Reason = "abandoned"
		cleanupMatch(match)
		return nil
	end

	match.Players = present
	-- (held calls I2, D2 / D17) the match's leader, and how many players it started with
	for _, p in ipairs(present) do
		if leaderId ~= nil and p.UserId == leaderId then
			match.LeaderUserId = leaderId
		end
	end
	match.StartCount = #present
	for i, p in ipairs(present) do
		local ok, err = pcall(enrollPlayer, match, p, i, #present)
		if not ok then
			warn("[MatchService] enroll failed for " .. tostring(p.Name) .. ": " .. tostring(err))
		end
	end
	refreshAlive(match)

	match.State = "Countdown"
	match.CountdownEnd = clock() + Config.Match.IntroCountdown
	match.LastCountdown = math.ceil(Config.Match.IntroCountdown)
	broadcastState(match)

	local welcome = "Welcome to " .. diff.DisplayName .. "!"
	if type(match.Archetype) == "string" and match.Archetype ~= "" then
		welcome = diff.DisplayName .. ": " .. match.Archetype .. " course"
	end
	for _, p in ipairs(present) do
		notify(p, welcome, "info", 3)
	end

	task.spawn(runMatch, match)
	return match
end

function MatchService.GetMatchOf(player)
	return playerMatch[player]
end

-- SpawnProvider for PlayerService: team checkpoint spawn (scattered), nil => lobby spawn.
function MatchService.GetRespawnCFrame(player)
	local match = playerMatch[player]
	if not match or match.Stopped or not match.Course then
		return nil
	end
	if match.Finished[player] then
		return spreadCFrame(finishCFrame(match), random:NextInteger(1, 4), 4, FINISH_SPREAD)
	end
	local spread = CHECKPOINT_SPREAD
	if match.Checkpoint < 1 then
		spread = START_SPREAD
	end
	placedAtTeamCheckpoint(match, player) -- (C22) PlayerService spawns them at the team checkpoint
	return jitterCFrame(teamSpawnCFrame(match), spread)
end

-- Player goes back to the lobby; the match carries on without them (or closes if they were last).
function MatchService.LeaveMatch(player)
	local match = playerMatch[player]
	if not match then
		return
	end
	local name = nameOf(player)
	detachPlayer(match, player, true)
	if #match.Players == 0 then
		if match.State ~= "Ended" then
			match.State = "Ended"
			match.Won = false
			match.Reason = "abandoned"
		end
		cleanupMatch(match)
	else
		notifyAll(match, name .. " left the match.", "info", 3)
		broadcastState(match)
	end
end

return MatchService
