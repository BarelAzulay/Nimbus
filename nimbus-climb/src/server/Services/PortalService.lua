-- PortalService (v3 polish, Phase 5 6.3): forms the party on the ONE Sky Obby portal pad (Portal_Obby in the Gate
-- Court), locks the members in until launch and shows the party on the gate's readable tag.
--
-- Standing inside the portal Zone (the "ready pad") puts a player in the party. The first player starts a
-- countdown; a full party shortens it. When it reaches zero the party is handed to MatchService.StartMatch(level,
-- players, leaderId) (held calls I2, D2: leaderId = PortalService.LaunchLeader(party), the first player on the pad,
-- who leads the match's restart; nil = nobody). MatchService is passed in through Init (no require) so the two
-- services never form a circular dependency. ONE party slot keyed "Obby" (lobbyInfo.Portals.Obby); its level
-- (party.Diff, a Config.Difficulties entry) is mutable:
--   * the level picker (ObbyController, W4) fires Remotes.ObbyPick(levelId) -> PortalService.PickLevel(player,
--     levelId): a string <= 16 chars, a Config difficulty, 4/s burst 4, a loaded profile and ObbyLevels.IsUnlocked on
--     the SERVER copy of Stats.BestTimes -> the player's ObbyLevel attribute; refused: "Beat Medium to unlock Hard";
--     junk is dropped silently. The LEADER's pick before launch also changes the party's level (the countdown gets
--     at least 8 more seconds, the members get "Level: Hard").
--   * (held calls I2, lane note 5.1) ObbyPick(levelId, mode): mode nil is the pick above. "Restart" (the leader's
--     "Play again" / "Try <next>") and "Stay" (a member's ack) pass the same ladder (a player, a known level of
--     <= 16 chars, the one ObbyPick bucket) and go to MatchService.Restart / MatchService.Stay, which hold every rule
--     about the match; the ObbyLevel attribute is not touched. Any other mode is dropped.
--   * the first player on the empty pad picks the level: their ObbyLevel attribute if still unlocked, else their
--     highest unlocked level; anyone may JOIN whatever the level (friends carry friends).
--   * the gate's prompt "ObbyPrompt" (Pick level / Sky Obby, attribute OpenPanel = "Obby") opens the picker.
--
-- Lock-in (asked for after the playtest): a party member is LOCKED on the pad for the whole countdown.
--   * Their character parts move to the collision group NC_PortalLocked. Every pad has five invisible walls
--     (four sides + a ceiling) in NC_PortalWall, which collides ONLY with NC_PortalLocked: everybody else walks
--     straight through, and raycasts / overlap queries (Default group) never see the walls. Walking, jumping
--     and dashing (velocity based) all stop at the walls.
--   * Server safety net: the 5 Hz zone poll puts a locked player who is outside the zone anyway (flung,
--     teleported) back on the pad, with a side toast that explains the Leave button.
--   * The only way out is the Leave button of the party panel (Remotes.LeaveParty, validated + rate-limited):
--     unlock, LEAVE_LOCKOUT, and a step off the pad. Launch, a cancelled countdown, death, a match and leaving
--     the game unlock as well.
--   * While a countdown runs the side walls show a soft ForceField shimmer in the portal colour.
-- Billboard (World text rule, ARCHITECTURE_V3.md): a PIXEL-sized BillboardGui above each gate replaces the
-- studs-sized card LobbyBuilder made: difficulty name + stars, "2/4 players" and a status pill ("Step in to
-- play" / "Starting in 12"). It floats ~27 studs up and shows within 55 studs (the gate card range,
-- WorldStyle.TagRange; 2026-11-13 owner: 55, was 45; first 120).
-- Countdown face (eye level, for friends standing next to the portal): a SurfaceGui in the gate's swirl,
-- facing the plaza, ~11 studs above the pad: "Starting in", a 3.2-stud numeral on a square stone badge and the head
-- count. Shown only while the pad has a party.
-- The server writes a text only when it changes (at most once per second per line) and mirrors the numbers as
-- attributes on the portal model (PartyCount, PartyMax, Countdown).
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local PixelIcon = require(Shared.PixelIcon) -- (kit-b U7b) the difficulty stars on the gate cards
local WorldTag = require(Shared.WorldTag) -- (kit-b world signs, lane C) the stone card tier of the stand-in board and the face

local ObbyLevels = nil
do
	local inst = Shared:FindFirstChild("ObbyLevels")
	if inst then
		local ok, mod = pcall(require, inst)
		if ok and type(mod) == "table" then
			ObbyLevels = mod
		end
	end
end

local PortalService = {}

----------------------------------------------------------------------
-- Tunables local to this module
----------------------------------------------------------------------
local POLL = 0.2 -- zone poll period (5 Hz); also the safety-net reaction time
local STATE_INTERVAL = 1 -- PartyState refresh period
local LEAVE_LOCKOUT = 3 -- seconds a player cannot re-join after pressing Leave
local FAILED_LOCKOUT = 4 -- ... after a failed launch
local EJECT_DISTANCE = 12 -- studs the Leave button moves a player off the pad (outside the walls)
local ZONE_HYSTERESIS = 1.5 -- extra studs of tolerance for players already inside (no edge flicker)
local LEAVE_COOLDOWN = 0.5 -- LeaveParty rate limit per player
local PULL_TOAST_COOLDOWN = 5 -- seconds between two "press Leave" toasts after a safety-net pull
local PORTAL_ID = "Obby" -- the one portal (6.3)
local PICK_RATE, PICK_BURST = 4, 4 -- ObbyPick rate limit (per second, burst)
local PICK_EXTEND = 8 -- a leader's re-pick leaves the countdown at least this many seconds
local PICK_MAX_LEN = 16
local PROMPT_RANGE = 12

-- Lock-in walls. The inner faces sit ZONE_HYSTERESIS outside the zone, so a member's root always stays inside
-- the (hysteresis) zone and the safety net never fights the walls.
local LOCK_GROUP = "NC_PortalLocked"
local WALL_GROUP = "NC_PortalWall"
local WALL_THICKNESS = 2
local WALL_HEIGHT = 14 -- studs above the pad surface (a full jump tops out ~10 studs up)
local WALL_DEPTH = 2 -- studs the walls reach below the pad surface
local BARRIER_TRANSPARENCY = 0.55 -- side walls while a countdown runs (ForceField shimmer)
local PAD_ROOT_HEIGHT = 3.2 -- root height above the pad surface for a safety-net placement
local PAD_SPREAD = 2.5 -- members put back on the pad stand on a ring this wide

-- Billboard (pixels; World text rule: names >= 22 px, info lines >= 18 px, compact plate)
local BB = {
	Width = 380, -- transparent container; the plate inside is sized to its text
	Height = 150,
	MaxDistance = 55, -- studs: the gate card range (= WorldStyle.TagRange; 2026-11-13 owner: 55, was 45; first 120)
	Gap = 2.5, -- studs between the top of the gate and the bottom of the plate
	NameText = 32,
	InfoText = 21,
	StatusText = 25,
	PlateMinW = 190,
	-- (kit-b world signs, lane C) the stand-in board's stone card (NpcService's nameplate numbers): px inside the face, the
	-- status pill's wood edge, lip and side room
	PadX = 18,
	PadTop = 8,
	Gap = 3,
	PadBottom = 6,
	PillEdge = 2,
	PillLip = 4,
	PillPad = 14,
}

-- Countdown face (SurfaceGui, World text rule: 40-60 px per stud, titles >= 1 stud, info lines >= 0.6 stud).
-- Roblox caps TextSize at 100, so the numeral gets a UIScale: 100 px x 1.6 = 160 px = 3.2 studs at 50 px per stud.
local FACE = {
	Width = 8.4, -- studs; corners stay inside the gate ring's 6-stud hole
	Height = 7,
	Thickness = 0.2,
	PPS = 50,
	Lift = 11.2, -- studs above the pad surface when the gate has no SwirlCore
	WallGap = 0.3, -- studs in front of the back lock wall (no ForceField layer between the face and the plaza)
	SwirlGap = 0.6, -- studs in front of the swirl's centre plane
	Disc = 240, -- px: the round numeral badge (4.8 studs)
	TopY = 4, -- px: top of the "Starting in" ribbon (it overlaps the badge's rim)
	DiscY = 178, -- px: badge centre
	CountY = 312, -- px: centre of the head-count pill (it overlaps the badge's bottom)
	NumText = 100,
	NumScale = 1.6,
	TopText = 56, -- 1.12 studs
	CountText = 40, -- 0.8 stud
	-- (kit-b world signs, lane C) the badge is a square stone card (THE GATES board's 6 px wood edge, a 10 px lip in the
	-- portal's colour, gold while counting down); the ribbon and the head count are small square blocks (a 4 px wood edge)
	Edge = 6,
	Lip = 10,
	PillEdge = 4,
	PillLip = 6,
	PillPad = 32, -- side room each side (FredokaOne's capitals run wider than a quick measure: the world text audit's real widths)
}

local MAX_STARS = 5 -- a difficulty's rating: PixelIcon stars (kit-b U7b; they were the star glyphs)

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
local matchService = nil
local initialized = false
local running = false

local parties = {} -- portal id -> party
local order = {} -- portal ids in lobby order
local playerParty = {} -- Player -> portal id
local lockedUntil = {} -- Player -> clock deadline for re-joining
local mustExit = {} -- Player -> true until they have been seen outside every zone
local starting = {} -- Player -> true while a launched match is being built
local fullNotified = {} -- Player -> portal id they were told is full
local locks = {} -- Player -> { PortalId, Groups = { [BasePart] = previous group }, Conns }
local lastLeave = {} -- Player -> clock of the last accepted LeaveParty
local lastPullToast = {} -- Player -> clock of the last safety-net toast
local pickBuckets = {} -- Player -> { tokens, last } (ObbyPick rate limit)
local dataService = nil -- required lazily (PortalService never needs it at load time)
local groupsReady = false

local remoteCache = {}

-- forward declaration (the lock's Died handler leaves the party)
local removeFromParty

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function clock()
	return os.clock()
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

local function isPlayer(value)
	return typeof(value) == "Instance" and value:IsA("Player")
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

local function isInMatch(player)
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return true
	end
	-- 5.3 / Y12: a player in a battle or a dungeon run cannot take a pad seat
	local inBattle = player:GetAttribute(Config.Attr.InBattle or "InBattle")
	if inBattle ~= nil and inBattle ~= false and inBattle ~= "" then
		return true
	end
	if matchService and type(matchService.GetMatchOf) == "function" then
		local ok, match = pcall(matchService.GetMatchOf, player)
		if ok and match then
			return true
		end
	end
	return false
end

-- Root part of a living, non-downed character, or nil.
local function getAliveRoot(player)
	if player:GetAttribute(Config.Attr.Downed) == true then
		return nil
	end
	local char = player.Character
	if not char or not char.Parent then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil
	end
	return root
end

local function zoneAlive(zone)
	return zone ~= nil and zone.Parent ~= nil
end

-- Is `position` inside `zone` (grown by `pad` studs sideways)? The zone reaches a little below its floor and
-- up to the ceiling of the lock walls, so a jump never counts as leaving.
local function inZone(zone, position, pad)
	local rel = zone.CFrame:PointToObjectSpace(position)
	local hs = zone.Size * 0.5
	return math.abs(rel.X) <= hs.X + pad
		and math.abs(rel.Z) <= hs.Z + pad
		and rel.Y >= -hs.Y - 2
		and rel.Y <= hs.Y + 8
end

-- Which portal zone (if any) contains `position`. Players already in `hintId` get a slightly
-- larger zone so standing on the edge does not flicker in and out of the party.
local function zoneAt(position, hintId)
	for _, id in ipairs(order) do
		local zone = parties[id].Info.Zone
		if zoneAlive(zone) then
			local pad = 0
			if hintId == id then
				pad = ZONE_HYSTERESIS
			end
			if inZone(zone, position, pad) then
				return id
			end
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Obby levels (6.3): the server copy of BestTimes decides what a player may pick
----------------------------------------------------------------------
local function getDataService()
	if dataService == nil then
		dataService = false
		local inst = script.Parent:FindFirstChild("DataService")
		if inst then
			local ok, mod = pcall(require, inst)
			if ok and type(mod) == "table" then
				dataService = mod
			end
		end
	end
	return dataService or nil
end

-- The player's Stats.BestTimes from the server profile; nil while the profile is not loaded.
local function bestTimesOf(player)
	local ds = getDataService()
	if not ds or type(ds.GetProfile) ~= "function" then
		return nil
	end
	local ok, profile = pcall(ds.GetProfile, player)
	if not ok or type(profile) ~= "table" then
		return nil
	end
	local stats = profile.Stats
	if type(stats) == "table" and type(stats.BestTimes) == "table" then
		return stats.BestTimes
	end
	return {}
end

local function levelUnlocked(bestTimes, levelId)
	if ObbyLevels then
		return ObbyLevels.IsUnlocked(bestTimes, levelId) == true
	end
	local first = Config.Difficulties[1]
	return first ~= nil and first.Id == levelId
end

local function highestLevel(bestTimes)
	local index = ObbyLevels and ObbyLevels.HighestUnlocked(bestTimes) or 1
	return Config.Difficulties[index] or Config.Difficulties[1]
end

-- The level of a party the player starts on the empty pad: their pick (ObbyLevel) while it is still unlocked, else
-- their highest unlocked level.
local function levelForNewParty(player)
	local bestTimes = bestTimesOf(player) or {}
	local picked = player:GetAttribute(Config.Attr.ObbyLevel)
	if type(picked) == "string" and levelUnlocked(bestTimes, picked) then
		local d = Config.GetDifficulty(picked)
		if d then
			return d
		end
	end
	return highestLevel(bestTimes)
end

-- ObbyPick token bucket (PICK_RATE per second, PICK_BURST burst).
local function allowPick(player)
	local t = clock()
	local b = pickBuckets[player]
	if not b then
		b = { Tokens = PICK_BURST, Last = t }
		pickBuckets[player] = b
	end
	b.Tokens = math.min(PICK_BURST, b.Tokens + math.max(0, t - b.Last) * PICK_RATE)
	b.Last = t
	if b.Tokens < 1 then
		return false
	end
	b.Tokens = b.Tokens - 1
	return true
end

----------------------------------------------------------------------
-- Collision groups + lock walls
----------------------------------------------------------------------
-- NC_PortalWall collides with NC_PortalLocked only. Groups registered by other code later keep the engine
-- default (collidable), so this runs again whenever a pad gets locked (cheap, idempotent).
local function setupCollisionGroups()
	for _, name in ipairs({ LOCK_GROUP, WALL_GROUP }) do
		local registered = false
		pcall(function()
			registered = PhysicsService:IsCollisionGroupRegistered(name)
		end)
		if not registered then
			local ok, err = pcall(function()
				PhysicsService:RegisterCollisionGroup(name)
			end)
			if not ok and not groupsReady then
				warn("[PortalService] could not register collision group " .. name .. ": " .. tostring(err))
			end
		end
	end
	local names = { "Default" }
	pcall(function()
		for _, info in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
			if type(info) == "table" and type(info.name) == "string" and info.name ~= "Default" then
				table.insert(names, info.name)
			end
		end
	end)
	for _, name in ipairs(names) do
		if name ~= LOCK_GROUP then
			pcall(function()
				PhysicsService:CollisionGroupSetCollidable(WALL_GROUP, name, false)
			end)
		end
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(WALL_GROUP, LOCK_GROUP, true)
	end)
	groupsReady = true
end

-- Four side walls + a ceiling around the zone, in the zone's own frame.
local function buildWalls(party)
	local zone = party.Info.Zone
	local parent = party.Info.Model or zone.Parent
	local old = parent:FindFirstChild("LockWalls")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "LockWalls"

	local hs = zone.Size * 0.5
	local ix, iz = hs.X + ZONE_HYSTERESIS, hs.Z + ZONE_HYSTERESIS -- inner faces
	local t = WALL_THICKNESS
	local floorY = -hs.Y -- pad surface in zone space
	local h = WALL_HEIGHT + WALL_DEPTH
	local cy = floorY - WALL_DEPTH + h / 2
	local specs = {
		{ "WallFront", CFrame.new(0, cy, -(iz + t / 2)), Vector3.new(2 * (ix + t), h, t), true },
		{ "WallBack", CFrame.new(0, cy, iz + t / 2), Vector3.new(2 * (ix + t), h, t), true },
		{ "WallLeft", CFrame.new(-(ix + t / 2), cy, 0), Vector3.new(t, h, 2 * iz), true },
		{ "WallRight", CFrame.new(ix + t / 2, cy, 0), Vector3.new(t, h, 2 * iz), true },
		{ "Ceiling", CFrame.new(0, floorY + WALL_HEIGHT + t / 2, 0), Vector3.new(2 * (ix + t), t, 2 * (iz + t)), false },
	}
	local sides = {}
	for _, spec in ipairs(specs) do
		local wall = Instance.new("Part")
		wall.Name = spec[1]
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Size = spec[3]
		wall.CFrame = zone.CFrame * spec[2]
		wall.Material = Enum.Material.ForceField
		wall.Color = party.Diff.Color
		wall.Transparency = 1
		wall.TopSurface = Enum.SurfaceType.Smooth
		wall.BottomSurface = Enum.SurfaceType.Smooth
		pcall(function()
			wall.CollisionGroup = WALL_GROUP
		end)
		if wall.CollisionGroup ~= WALL_GROUP then
			wall.CanCollide = false -- no group: a Default wall would block everybody; the safety net still holds the lock
		end
		wall:SetAttribute("PortalId", party.Id)
		wall.Parent = folder
		if spec[4] then
			table.insert(sides, wall)
		end
	end
	folder.Parent = parent
	party.Walls = folder
	party.SideWalls = sides
	party.BarrierOn = false
end

-- Side-wall shimmer on while the pad has a party, off when it is empty.
local function setBarrier(party, on)
	if party.BarrierOn == on or not party.SideWalls then
		return
	end
	party.BarrierOn = on
	for _, wall in ipairs(party.SideWalls) do
		if wall.Parent then
			wall.Transparency = on and BARRIER_TRANSPARENCY or 1
		end
	end
end

----------------------------------------------------------------------
-- Locking players
----------------------------------------------------------------------
local function lockPart(rec, inst)
	if inst:IsA("BasePart") and rec.Groups[inst] == nil then
		rec.Groups[inst] = inst.CollisionGroup
		pcall(function()
			inst.CollisionGroup = LOCK_GROUP
		end)
	end
end

local function unlockPlayer(player)
	local rec = locks[player]
	if not rec then
		return
	end
	locks[player] = nil
	for _, conn in ipairs(rec.Conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	for part, group in pairs(rec.Groups) do
		if part.Parent ~= nil then
			pcall(function()
				if part.CollisionGroup == LOCK_GROUP then
					part.CollisionGroup = group
				end
			end)
		end
	end
	if player.Parent ~= nil then
		player:SetAttribute("PortalLocked", nil)
	end
end

local function lockPlayer(player, id)
	unlockPlayer(player)
	setupCollisionGroups()
	local rec = { PortalId = id, Groups = {}, Conns = {} }
	locks[player] = rec
	local char = player.Character
	if char then
		for _, d in ipairs(char:GetDescendants()) do
			lockPart(rec, d)
		end
		-- accessories / tools added while locked
		table.insert(rec.Conns, char.DescendantAdded:Connect(function(d)
			if locks[player] == rec then
				lockPart(rec, d)
			end
		end))
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(rec.Conns, hum.Died:Connect(function()
				if locks[player] == rec then
					removeFromParty(player)
				end
			end))
		end
	end
	table.insert(rec.Conns, player.CharacterRemoving:Connect(function()
		if locks[player] == rec then
			removeFromParty(player)
		end
	end))
	player:SetAttribute("PortalLocked", id)
end

-- A spot on the pad for member `player` (a small ring, so several pulls never stack players inside each other).
local function padCFrame(party, player)
	local zone = party.Info.Zone
	local hs = zone.Size * 0.5
	local index, count = 1, math.max(1, #party.Players)
	for i, p in ipairs(party.Players) do
		if p == player then
			index = i
		end
	end
	local radius = (count > 1) and PAD_SPREAD or 0
	local angle = (index - 1) / count * math.pi * 2
	local pos = zone.CFrame:PointToWorldSpace(Vector3.new(math.cos(angle) * radius, -hs.Y + PAD_ROOT_HEIGHT, math.sin(angle) * radius))
	local look = zone.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	return CFrame.new(pos, pos + flat.Unit)
end

-- Safety net: a locked player outside the zone goes straight back onto the pad.
local function returnToPad(player, party, t)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local cf = padCFrame(party, player)
	pcall(function()
		char:PivotTo(cf)
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	end)
	if t - (lastPullToast[player] or -1e9) >= PULL_TOAST_COOLDOWN then
		lastPullToast[player] = t
		notify(player, "You're locked in the portal. Press Leave to step out.", "info", 4)
	end
end

----------------------------------------------------------------------
-- Billboard (pixel-sized, World text rule)
----------------------------------------------------------------------
local GOLD = Theme.Colors.Gold or Theme.Colors.Token
-- (kit-b U7b) the rating on an empty label: `filled` gold PixelIcon stars of MAX_STARS, the rest dim
local function starRating(label, filled)
	filled = math.max(0, math.min(MAX_STARS, math.floor(tonumber(filled) or 1)))
	label.Text = ""
	label.TextXAlignment = Enum.TextXAlignment.Left
	PixelIcon.Lead(label, "star", { Count = filled, Of = MAX_STARS, Colour = Theme.Sign.GoldLip }) -- (the gate board's stars on stone)
end

local function listLayout(parent, direction, padding)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

-- World height of the gate's top (the star gems), or a sensible height above the zone.
local function gateTopY(info)
	local top = nil
	local model = info.Model
	if model then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "StarGem" or d.Name == "StarGemOff") then
				local y = d.Position.Y + 1.1
				if not top or y > top then
					top = y
				end
			end
		end
	end
	if not top and zoneAlive(info.Zone) then
		top = info.Zone.Position.Y + info.Zone.Size.Y * 0.5 + 10
	end
	return top
end

local function billboardAnchor(party)
	local info = party.Info
	local anchor = info.Model and info.Model:FindFirstChild("BillboardAnchor")
	if anchor and anchor:IsA("BasePart") then
		return anchor
	end
	anchor = Instance.new("Part")
	anchor.Name = "BillboardAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(info.Zone.Position + Vector3.new(0, 14, 0))
	anchor.Parent = info.Model or info.Zone.Parent
	return anchor
end

-- Phase 5: the gate already carries a pixel tag (WorldStyle.BuildGate's "GateTag": Title / Info / Pill.Label); the
-- party state is written into it (title "Sky Obby", info "Hard ★★★ - 2/4 players", the status pill). true when used.
local function useGateTag(party)
	local info = party.Info
	local tag = info.Billboard
	if typeof(tag) ~= "Instance" or not tag:IsA("BillboardGui") or tag.Name ~= "GateTag" then
		return false
	end
	if not info.StatusLabel or not info.StatusPill then
		return false
	end
	party.Billboard = tag
	party.Pill = info.StatusPill
	party.PillStroke = info.StatusPill:FindFirstChildOfClass("UIStroke")
	party.PillMode = nil
	info.StatusPill.Visible = true
	return true
end

local function buildBillboard(party)
	if useGateTag(party) then
		return
	end
	local info = party.Info
	local diff = party.Diff
	local color = diff.Color
	local anchor = billboardAnchor(party)
	local Sign, Z = Theme.Sign, WorldTag.Sizes

	-- the old studs-sized card (text shrank with distance) goes away
	local old = info.Billboard
	if old and old.Parent and old ~= party.Billboard then
		old:Destroy()
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalBillboard"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(BB.Width, BB.Height)
	gui.SizeOffset = Vector2.new(0, 0.5) -- the container's bottom edge sits on the anchor point
	local topY = gateTopY(info)
	local offsetY = 0
	if topY then
		offsetY = topY + BB.Gap - anchor.Position.Y
	end
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = BB.MaxDistance
	gui.ClipsDescendants = false
	gui.Adornee = anchor
	gui:SetAttribute("BaseWidth", BB.Width)
	gui:SetAttribute("BaseHeight", BB.Height)

	-- (kit-b world signs, lane C: the rounded gradient plate in the portal's colour went) the NPC nameplate's stone card:
	-- a 3 px mitred wood edge, a lip in the portal's colour, the name and the head count in the kit's brown ink, the stars
	-- in the dark gold, the status pill a small square block tinted in the portal's colour (setPillMode re-tints it gold
	-- while counting down). Every line is measured (the longest status and head count too), so the card never resizes
	local maxP = Config.Match.MaxPlayers
	local name = diff.DisplayName or diff.Id
	local function wide(text, role, px)
		return math.ceil(Theme.Measure(text, role, px).X)
	end
	local statusW = 0
	for _, t in ipairs({ "Step in to play", "Waiting for players...", string.format("Full! Starting in %d", 88) }) do
		statusW = math.max(statusW, wide(t, "Display", BB.StatusText))
	end
	local infoW = MAX_STARS * (BB.InfoText + 2) + 12 + wide(string.format("%d/%d players", maxP, maxP), "Heading", BB.InfoText)
	local faceW = math.max(BB.PlateMinW - 2 * Z.Edge, wide(name, "Title", BB.NameText) + 2 * BB.PadX, infoW + 2 * BB.PadX,
		statusW + 2 * (BB.PillPad + BB.PillEdge + BB.PadX))
	local pillH = BB.StatusText + 6 + BB.PillLip -- the pill's face, its lip included
	local y = BB.PadTop
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.Position = UDim2.new(0.5, 0, 1, -Z.Edge)
	plate.ZIndex = 2
	WorldTag.Block(plate, Sign.Stone, WorldTag.LipOf(color), Sign.Wood, Z.Edge, Z.Lip)
	plate.Parent = gui

	local title = WorldTag.Text(plate, "TitleLabel", name, "Title", BB.NameText, Sign.Text, {
		Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, BB.NameText + 4), TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 1, ZIndex = 3,
	})
	y = y + BB.NameText + 4 + BB.Gap

	local infoRow = Instance.new("Frame")
	infoRow.Name = "InfoRow"
	infoRow.BackgroundTransparency = 1
	infoRow.AnchorPoint = Vector2.new(0.5, 0)
	infoRow.Position = UDim2.new(0.5, 0, 0, y)
	infoRow.Size = UDim2.fromOffset(0, BB.InfoText + 4)
	infoRow.AutomaticSize = Enum.AutomaticSize.X
	infoRow.LayoutOrder = 2
	infoRow.ZIndex = 3
	listLayout(infoRow, Enum.FillDirection.Horizontal, 12)
	infoRow.Parent = plate
	local stars = WorldTag.Text(infoRow, "StarLabel", "", "Heading", BB.InfoText, Sign.Text, {
		Size = UDim2.fromOffset(0, BB.InfoText + 4), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 1, ZIndex = 3,
	})
	starRating(stars, diff.Stars)
	local count = WorldTag.Text(infoRow, "CountLabel", "0/" .. tostring(maxP) .. " players", "Heading", BB.InfoText, Sign.TextMuted, {
		Size = UDim2.fromOffset(0, BB.InfoText + 4), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2, ZIndex = 3,
	})
	y = y + BB.InfoText + 4 + BB.Gap

	local pill = Instance.new("Frame")
	pill.Name = "StatusPill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, y + BB.PillEdge)
	pill.Size = UDim2.fromOffset(faceW - 2 * (BB.PadX + BB.PillEdge), pillH)
	pill.LayoutOrder = 3
	pill.ZIndex = 3
	WorldTag.Block(pill, color, color, Sign.Wood, BB.PillEdge, BB.PillLip)
	pill.Parent = plate
	local status = WorldTag.Text(pill, "StatusLabel", "Step in to play", "Display", BB.StatusText, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -BB.PillLip), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1, ZIndex = 4,
	})
	WorldTag.Tint(pill, color)
	y = y + pillH + 2 * BB.PillEdge
	plate.Size = UDim2.fromOffset(faceW, y + BB.PadBottom + Z.Lip)

	gui.Parent = anchor

	party.Billboard = gui
	party.Pill = pill
	party.PillStroke = nil
	party.PillMode = nil
	-- keep the LobbyInfo contract (Billboard + labels) pointing at the live billboard
	info.Billboard = gui
	info.TitleLabel = title
	info.StarLabel = stars
	info.CountLabel = count
	info.StatusLabel = status
end

----------------------------------------------------------------------
-- Countdown face (eye level, SurfaceGui in the gate's swirl)
----------------------------------------------------------------------
-- In the zone's frame (-Z faces the plaza): the swirl's centre, pulled just in front of the back lock wall so
-- viewers on the plaza look through the front wall only. Without a SwirlCore: the back edge of the pad.
local function faceCFrame(party)
	local zone = party.Info.Zone
	local hs = zone.Size * 0.5
	local inner = hs.Z + ZONE_HYSTERESIS -- the back wall's inner face
	local model = party.Info.Model
	local swirl = model and model:FindFirstChild("SwirlCore") -- (the Phase 5 gate has none: the face stands at the back wall)
	local rel
	if swirl and swirl:IsA("BasePart") then
		rel = zone.CFrame:PointToObjectSpace(swirl.Position)
	else
		rel = Vector3.new(0, -hs.Y + FACE.Lift, inner)
	end
	local z = math.min(rel.Z - FACE.SwirlGap, inner - FACE.WallGap - FACE.Thickness / 2)
	return zone.CFrame * CFrame.new(rel.X, rel.Y, z)
end

local function buildFace(party)
	local info = party.Info
	local color = party.Diff.Color
	local parent = info.Model or info.Zone.Parent
	local Sign = Theme.Sign
	local old = parent:FindFirstChild("CountdownFace")
	if old then
		old:Destroy()
	end

	local part = Instance.new("Part")
	part.Name = "CountdownFace"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(FACE.Width, FACE.Height, FACE.Thickness)
	part.CFrame = faceCFrame(party)
	part:SetAttribute("PortalId", party.Id)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "CountdownGui"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = FACE.PPS
	gui.CanvasSize = Vector2.new(FACE.Width * FACE.PPS, FACE.Height * FACE.PPS)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Enabled = false -- shown while the pad has a party
	gui.Adornee = part
	local canvasW = FACE.Width * FACE.PPS

	-- (kit-b world signs, lane C: the round gradient badge with its gold rim, the gloss ring and the rounded ribbon and
	-- count pill went) the badge is a square stone card (THE GATES board's 6 px mitred wood edge, a FACE.Lip px lip in the
	-- portal's colour that turns gold while a countdown runs), the numeral in the kit's brown ink
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.new(0.5, 0, 0, FACE.DiscY)
	disc.Size = UDim2.fromOffset(FACE.Disc, FACE.Disc)
	local _, discLip = WorldTag.Block(disc, Sign.Stone, color, Sign.Wood, FACE.Edge, FACE.Lip)
	disc.Parent = gui

	-- the numeral fills the badge box above the lip (its UIScale grows it around the centre)
	local num = WorldTag.Text(disc, "NumeralLabel", "0", "Display", FACE.NumText, Sign.Text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -math.floor(FACE.Lip / 2)),
		Size = UDim2.new(1, 0, 1, -FACE.Lip),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 3,
	})
	local numScale = Instance.new("UIScale")
	numScale.Scale = FACE.NumScale
	numScale.Parent = num

	-- a measured block: as wide as the widest of `texts` plus its side room, inside the canvas (its edge too)
	local function blockW(texts, role, px)
		local w = 0
		for _, t in ipairs(texts) do
			w = math.max(w, math.ceil(Theme.Measure(t, role, px).X))
		end
		return math.min(w + 2 * FACE.PillPad, canvasW - 2 * FACE.PillEdge)
	end

	-- "Starting in" ribbon over the badge's top edge: a small square gold block (WorldTag.Tint; setPillMode re-tints it
	-- in the portal's colour while waiting)
	local top = Instance.new("Frame")
	top.Name = "TopPill"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, FACE.TopY + FACE.PillEdge)
	top.Size = UDim2.fromOffset(blockW({ "Starting in", "Waiting..." }, "Title", FACE.TopText), FACE.TopText + 8 + FACE.PillLip)
	top.ZIndex = 4
	WorldTag.Block(top, GOLD, GOLD, Sign.Wood, FACE.PillEdge, FACE.PillLip)
	top.Parent = gui
	local topLabel = WorldTag.Text(top, "TopLabel", "Starting in", "Title", FACE.TopText, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -FACE.PillLip), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5,
	})
	WorldTag.Tint(top, GOLD)

	-- head count under the badge: a small square stone block, its lip in the portal's colour
	local maxP = Config.Match.MaxPlayers
	local bottom = Instance.new("Frame")
	bottom.Name = "CountPill"
	bottom.AnchorPoint = Vector2.new(0.5, 0.5)
	bottom.Position = UDim2.new(0.5, 0, 0, FACE.CountY)
	bottom.Size = UDim2.fromOffset(blockW({ string.format("%d/%d players", maxP, maxP), string.format("Full! %d/%d", maxP, maxP) }, "Heading", FACE.CountText),
		FACE.CountText + 8 + FACE.PillLip)
	bottom.ZIndex = 4
	WorldTag.Block(bottom, Sign.Tile, WorldTag.LipOf(color), Sign.Wood, FACE.PillEdge, FACE.PillLip)
	bottom.Parent = gui
	local countLabel = WorldTag.Text(bottom, "CountLabel", "0/" .. tostring(maxP) .. " players", "Heading", FACE.CountText, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -FACE.PillLip), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5,
	})

	gui.Parent = part
	part.Parent = parent

	party.Face = {
		Part = part,
		Gui = gui,
		DiscLip = discLip,
		TopPill = top,
		Top = topLabel,
		Num = num,
		Count = countLabel,
		Shown = false,
	}
	info.CountdownFace = part
end

----------------------------------------------------------------------
-- Party bookkeeping
----------------------------------------------------------------------
-- Effective launch deadline: the normal timer, or the short "party is full" timer if sooner.
local function effectiveDeadline(party)
	local d = party.BaseDeadline
	if d and party.FullDeadline and party.FullDeadline < d then
		d = party.FullDeadline
	end
	return d
end

local function countdownOf(party, t)
	local d = effectiveDeadline(party)
	if not d then
		return nil
	end
	return math.max(0, math.ceil(d - (t or clock())))
end

local function isFull(party)
	return #party.Players >= Config.Match.MaxPlayers
end

-- Recompute the timers after a join/leave.
local function onMembershipChanged(party)
	local t = clock()
	local n = #party.Players
	setBarrier(party, n > 0)
	if n == 0 then
		party.BaseDeadline = nil
		party.FullDeadline = nil
		return
	end
	if not party.BaseDeadline then
		party.BaseDeadline = t + Config.Match.PartyCountdown
	end
	if isFull(party) then
		if not party.FullDeadline then
			party.FullDeadline = t + Config.Match.FullPartyCountdown
		end
	else
		party.FullDeadline = nil
	end
end

local function setText(label, text, cacheKey, party)
	if party[cacheKey] == text then
		return
	end
	party[cacheKey] = text
	if label then
		pcall(function()
			label.Text = text
		end)
	end
end

local function setModelAttr(party, name, value)
	local model = party.Info.Model
	if model and model.Parent and model:GetAttribute(name) ~= value then
		model:SetAttribute(name, value)
	end
end

-- Status pill colours: the portal colour while idle, gold while a countdown runs.
local function setPillMode(party, mode)
	if party.PillMode == mode or not party.Pill then
		return
	end
	party.PillMode = mode
	local base = (mode == "Countdown") and GOLD or Theme.Darken(party.Diff.Color, 0.2)
	if party.Pill:GetAttribute("WorldTag") == true then
		-- (look review r1, M5) the gate board's pill is a kit block: the face a light tint of the mode's colour, its lip
		-- that colour, the ink brown; the wood edge stays wood
		WorldTag.Tint(party.Pill, base)
	else
		party.Pill.BackgroundColor3 = base
		if party.PillStroke then
			party.PillStroke.Color = Theme.Darken(base, 0.7)
		end
	end
	local outline = party.Info.StatusLabel and party.Info.StatusLabel:FindFirstChild("TextOutline")
	if outline then
		outline.Color = Theme.Darken(base, 0.66)
	end
	-- the face's ribbon and badge lip follow (kit-b world signs, lane C: kit blocks, the wood edges stay wood): gold while
	-- counting down, the portal colour while waiting
	local face = party.Face
	if face then
		WorldTag.Tint(face.TopPill, base)
		if face.DiscLip then
			face.DiscLip.BackgroundColor3 = (mode == "Countdown") and GOLD or party.Diff.Color
		end
	end
end

-- The eye-level face: hidden on an empty pad, otherwise "Starting in" / the seconds / the head count.
local function refreshFace(party, n, seconds, mode)
	local face = party.Face
	if not face then
		return
	end
	local shown = n > 0
	if face.Shown ~= shown then
		face.Shown = shown
		pcall(function()
			face.Gui.Enabled = shown
		end)
	end
	if not shown then
		return
	end
	local max = Config.Match.MaxPlayers
	setText(face.Top, (mode == "Countdown") and "Starting in" or "Waiting...", "LastFaceTop", party)
	setText(face.Num, tostring(seconds or 0), "LastFaceNum", party)
	local count
	if isFull(party) then
		count = string.format("Full! %d/%d", n, max)
	else
		count = string.format("%d/%d players", n, max)
	end
	setText(face.Count, count, "LastFaceCount", party)
end

-- Billboard above the portal: "2/4 players" and the status pill.
local function refreshLabels(party)
	local info = party.Info
	local n = #party.Players
	local max = Config.Match.MaxPlayers
	setText(info.CountLabel, string.format("%d/%d players", n, max), "LastCount", party)
	if info.InfoLabel then
		local diff = party.Diff
		local stars = math.max(0, math.min(MAX_STARS, math.floor(tonumber(diff.Stars) or 1)))
		setText(info.InfoLabel, string.format("%s - %d/%d players", tostring(diff.DisplayName or diff.Id), n, max), "LastInfo", party)
		-- (kit-b U7b) the gate card's stars lead the line as PixelIcons ("<3 stars> Hard - 2/4 players"), redrawn on a change
		if party.LastInfoStars ~= stars then
			party.LastInfoStars = stars
			pcall(function()
				if stars > 0 then
					-- (look review fin0, minor) on the board's cream stone the kit's dark gold (Sign.GoldLip, as the HUD's
					-- stars on its stone cards): the light gold read at ~1.5:1 there
					PixelIcon.Lead(info.InfoLabel, "star", { Count = stars, Of = stars, Colour = Theme.Sign.GoldLip })
				else
					PixelIcon.Clear(info.InfoLabel)
				end
			end)
		end
	end

	local status, mode
	local seconds = countdownOf(party)
	if n == 0 then
		status, mode = "Step in to play", "Idle"
	elseif n < Config.Match.MinPlayers then
		status, mode = "Waiting for players...", "Idle"
	elseif isFull(party) then
		status, mode = string.format("Full! Starting in %d", seconds or 0), "Countdown"
	else
		status, mode = string.format("Starting in %d", seconds or 0), "Countdown"
	end
	setText(info.StatusLabel, status, "LastStatus", party)
	setPillMode(party, mode)
	refreshFace(party, n, seconds, mode)
	setModelAttr(party, "PartyCount", n)
	setModelAttr(party, "PartyMax", max)
	if n > 0 then
		setModelAttr(party, "Countdown", seconds)
	else
		setModelAttr(party, "Countdown", nil)
	end
end

local function buildPartyState(party)
	local list = {}
	for _, p in ipairs(party.Players) do
		list[#list + 1] = { UserId = p.UserId, Name = nameOf(p) }
	end
	local leader = party.Leader
	return {
		PortalId = party.Id,
		Level = party.Diff.Id, -- Phase 5 (6.3): the party's obby level, its stars and the leader (who may change it)
		Stars = party.Diff.Stars,
		LeaderUserId = leader and leader.UserId or nil,
		DifficultyName = party.Diff.DisplayName,
		Color = party.Diff.Color,
		Players = list,
		Max = Config.Match.MaxPlayers,
		Countdown = countdownOf(party),
		Locked = true, -- members stay on the pad until launch; Leave is the only way out
	}
end

local function sendPartyState(party)
	if #party.Players == 0 then
		return
	end
	local state = buildPartyState(party)
	for _, p in ipairs(party.Players) do
		fireClient("PartyState", p, state)
	end
	party.LastStateAt = clock()
end

-- The party's level changed (a new party, a leader's pick): the model attribute, the old billboard's stars, the pill.
local function applyLevel(party)
	setModelAttr(party, "PartyLevel", party.Diff.Id)
	local info = party.Info
	if info.StarLabel then
		pcall(function()
			starRating(info.StarLabel, party.Diff.Stars)
		end)
	end
	party.PillMode = nil
	party.LastInfo = nil
end

local function addToParty(player, id)
	local party = parties[id]
	if not party then
		return false
	end
	if #party.Players == 0 then
		-- the first player on the empty pad picks the level (their pick if still unlocked, else their highest)
		party.Diff = levelForNewParty(player)
		applyLevel(party)
	end
	if isFull(party) then
		if fullNotified[player] ~= id then
			fullNotified[player] = id
			notify(player, "Party is full", "bad", 3)
		end
		return false
	end
	table.insert(party.Players, player)
	party.Leader = party.Players[1]
	playerParty[player] = id
	fullNotified[player] = nil
	lockPlayer(player, id)
	onMembershipChanged(party)
	refreshLabels(party)
	sendPartyState(party) -- everybody's list changed
	notify(player, "You're in the " .. tostring(party.Diff.DisplayName) .. " climb! Press Leave to step out.", "info", 4)
	return true
end

-- Leave the party (no lockout, no teleport) and unlock.
removeFromParty = function(player)
	unlockPlayer(player)
	local id = playerParty[player]
	if not id then
		return
	end
	playerParty[player] = nil
	local party = parties[id]
	if not party then
		return
	end
	removeValue(party.Players, player)
	party.Leader = party.Players[1]
	onMembershipChanged(party)
	refreshLabels(party)
	fireClient("PartyState", player, nil)
	sendPartyState(party)
end

-- Cancel a countdown: everybody is unlocked and leaves; they step out before they can join again.
local function cancelParty(party, message)
	local members = copyList(party.Players)
	local t = clock()
	for _, p in ipairs(members) do
		removeFromParty(p)
		lockedUntil[p] = t + LEAVE_LOCKOUT
		mustExit[p] = true
		if message then
			notify(p, message, "info", 4)
		end
	end
	return #members
end

----------------------------------------------------------------------
-- Launching a match
----------------------------------------------------------------------
-- (held calls I2, D2) the user id of the party's leader at its launch (the first player on the pad): the leader of
-- the match it starts; nil = nobody
function PortalService.LaunchLeader(party)
	local leader = party.Leader
	if isPlayer(leader) then
		return leader.UserId
	end
	return nil
end

local function launch(party)
	local members = copyList(party.Players)
	-- (held calls I2, D2) read before the party is cleared below; pcall'd (a raise launches the match with no leader)
	local okLead, leaderId = pcall(PortalService.LaunchLeader, party)
	if not okLead then
		leaderId = nil
	end

	-- clear the party first: from here on these players belong to MatchService
	for _, p in ipairs(members) do
		playerParty[p] = nil
		unlockPlayer(p)
		starting[p] = true
		fireClient("PartyState", p, nil)
	end
	party.Players = {}
	party.Leader = nil
	local levelId = party.Diff.Id
	onMembershipChanged(party)
	refreshLabels(party)

	task.spawn(function()
		local match = nil
		if matchService and type(matchService.StartMatch) == "function" then
			local ok, result = pcall(matchService.StartMatch, levelId, members, leaderId)
			if ok then
				match = result
			else
				warn("[PortalService] StartMatch failed: " .. tostring(result))
			end
		else
			warn("[PortalService] MatchService unavailable")
		end

		local t = clock()
		for _, p in ipairs(members) do
			starting[p] = nil
			if not match and p.Parent ~= nil then
				notify(p, "All sky arenas are busy, try again soon", "bad", 4)
				-- stop the pad from instantly re-forming the same party
				lockedUntil[p] = t + FAILED_LOCKOUT
				mustExit[p] = true
			end
		end
	end)
end

-- Per-party timer: launch when the deadline passes.
local function updateParty(party, t)
	-- drop anybody who vanished without us noticing
	for _, p in ipairs(copyList(party.Players)) do
		if p.Parent == nil then
			removeFromParty(p)
		end
	end

	local n = #party.Players
	if n > 0 and not zoneAlive(party.Info.Zone) then
		cancelParty(party, nil) -- the pad itself is gone
		n = 0
	end
	if n == 0 then
		refreshLabels(party)
		return
	end

	local deadline = effectiveDeadline(party)
	if deadline and t >= deadline then
		if n >= Config.Match.MinPlayers then
			launch(party)
			return
		end
		-- not enough players: the countdown is cancelled (nobody stays locked in an endless wait)
		cancelParty(party, "Not enough players to start. Step in again!")
		refreshLabels(party)
		return
	end

	refreshLabels(party)
	if t - (party.LastStateAt or 0) >= STATE_INTERVAL then
		sendPartyState(party)
	end
end

----------------------------------------------------------------------
-- Poll loop
----------------------------------------------------------------------
local function pollPlayer(player, t)
	if starting[player] then
		return
	end
	local current = playerParty[player]
	local inMatch = isInMatch(player)
	local root = nil
	if not inMatch then
		root = getAliveRoot(player)
	end

	if current then
		local party = parties[current]
		if inMatch or not root or not party then
			-- died, downed, no character, or pulled into a match: the seat (and the lock) ends here
			removeFromParty(player)
			current = nil
		elseif not zoneAlive(party.Info.Zone) then
			return -- updateParty cancels this party
		elseif inZone(party.Info.Zone, root.Position, ZONE_HYSTERESIS) then
			if not locks[player] then
				lockPlayer(player, current) -- a fresh character mid-countdown (should not happen, but never leave a member unlocked)
			end
			return
		else
			-- safety net: locked members cannot walk, jump, dash or get flung out
			returnToPad(player, party, t)
			return
		end
	end

	local zoneId = nil
	if root then
		zoneId = zoneAt(root.Position, nil)
	end
	if zoneId == nil then
		mustExit[player] = nil
		fullNotified[player] = nil
		return
	end

	local until_ = lockedUntil[player]
	if until_ and t >= until_ then
		lockedUntil[player] = nil
		until_ = nil
	end
	if until_ == nil and not mustExit[player] then
		addToParty(player, zoneId)
	end
end

local function pollOnce()
	local t = clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local ok, err = pcall(pollPlayer, player, t)
		if not ok then
			warn("[PortalService] player poll failed: " .. tostring(err))
		end
	end
	for _, id in ipairs(order) do
		local ok, err = pcall(updateParty, parties[id], t)
		if not ok then
			warn("[PortalService] party update failed: " .. tostring(err))
		end
	end
end

local function pollLoop()
	while running do
		local ok, err = pcall(pollOnce)
		if not ok then
			warn("[PortalService] poll error: " .. tostring(err))
		end
		task.wait(POLL)
	end
end

----------------------------------------------------------------------
-- Leave button: unlock, remove from the party and step the player off the pad
----------------------------------------------------------------------
local function ejectFromPad(player, id)
	local party = parties[id]
	local root = Util.GetRoot(player)
	if not party or not root then
		return
	end
	local zone = party.Info.Zone
	local center = party.Info.Center
	if not center and zone then
		center = zone.Position
	end
	if not center then
		return
	end

	-- Move toward the plaza centre (the pads sit near the plaza rim, "outward" would be the void).
	local toPlaza = Vector3.new(Config.Lobby.Origin.X - center.X, 0, Config.Lobby.Origin.Z - center.Z)
	if toPlaza.Magnitude < 0.001 then
		toPlaza = Vector3.new(0, 0, 1)
	end
	local dir = toPlaza.Unit
	local target = center + dir * EJECT_DISTANCE

	local y = root.Position.Y
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character }
		local hit = Workspace:Raycast(Vector3.new(target.X, root.Position.Y + 6, target.Z), Vector3.new(0, -40, 0), params)
		if hit then
			y = hit.Position.Y + 3.2
		end
	end)

	local pos = Vector3.new(target.X, y, target.Z)
	pcall(function()
		player.Character:PivotTo(CFrame.new(pos, pos + dir))
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end)
end

local function onLeaveParty(player)
	if not isPlayer(player) then
		return
	end
	local id = playerParty[player]
	if not id then
		return
	end
	local t = clock()
	if t - (lastLeave[player] or -1e9) < LEAVE_COOLDOWN then
		return
	end
	lastLeave[player] = t
	removeFromParty(player) -- unlocks first, so the step off the pad never meets a wall
	lockedUntil[player] = t + LEAVE_LOCKOUT
	mustExit[player] = true
	ejectFromPad(player, id)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
-- lobbyInfo: LobbyBuilder.Build() result; matchServiceArg: the MatchService module.
function PortalService.Init(lobbyInfo, matchServiceArg)
	matchService = matchServiceArg or matchService
	if initialized then
		return
	end
	initialized = true

	local okGroups, errGroups = pcall(setupCollisionGroups)
	if not okGroups then
		warn("[PortalService] collision groups: " .. tostring(errGroups))
	end

	-- Phase 5 (6.3): ONE party slot, the Sky Obby portal (lobbyInfo.Portals.Obby)
	local portals = (lobbyInfo and lobbyInfo.Portals) or {}
	local info = portals[PORTAL_ID]
	if info and not info.Zone then
		warn("[PortalService] the Obby portal has no Zone")
		info = nil
	end
	if info then
		parties[PORTAL_ID] = {
			Id = PORTAL_ID,
			Info = info,
			Diff = Config.Difficulties[1],
			Players = {},
			Leader = nil,
			BaseDeadline = nil,
			FullDeadline = nil,
			LastStateAt = 0,
		}
		table.insert(order, PORTAL_ID)
	else
		warn("[PortalService] the lobby has no Obby portal")
	end
	for _, id in ipairs(order) do
		local party = parties[id]
		local okWalls, errWalls = pcall(buildWalls, party)
		if not okWalls then
			warn("[PortalService] lock walls for " .. id .. ": " .. tostring(errWalls))
		end
		local okBoard, errBoard = pcall(buildBillboard, party)
		if not okBoard then
			warn("[PortalService] billboard for " .. id .. ": " .. tostring(errBoard))
		end
		local okFace, errFace = pcall(buildFace, party)
		if not okFace then
			party.Face = nil
			warn("[PortalService] countdown face for " .. id .. ": " .. tostring(errFace))
		end
		applyLevel(party)
		refreshLabels(party)
		local okPrompt, errPrompt = pcall(PortalService._MakePrompt, party.Info)
		if not okPrompt then
			warn("[PortalService] ObbyPrompt: " .. tostring(errPrompt))
		end
	end

	local okPick, pickRemote = pcall(Remotes.Get, "ObbyPick")
	if okPick and pickRemote then
		pickRemote.OnServerEvent:Connect(function(player, levelId, mode)
			-- (held calls I2, lane note 5.1) mode nil: today's pick. "Restart" (the leader: play again / the next level)
			-- and "Stay" (a member's ack): the same ladder (a player, a string <= PICK_MAX_LEN, a known level, the one
			-- ObbyPick bucket), then MatchService holds every rule about the match; the ObbyLevel attribute is not touched.
			-- Any other mode is dropped
			local ok, err = true, nil
			if mode == nil then
				ok, err = pcall(PortalService.PickLevel, player, levelId)
			elseif (mode == "Restart" or mode == "Stay") and isPlayer(player) and type(levelId) == "string" and #levelId > 0
				and #levelId <= PICK_MAX_LEN and Config.GetDifficulty(levelId) ~= nil and allowPick(player) then
				local fn = matchService and matchService[mode]
				if type(fn) == "function" then
					ok, err = pcall(fn, player, levelId)
				end
			end
			if not ok then
				warn("[PortalService] ObbyPick: " .. tostring(err))
			end
		end)
	else
		warn("[PortalService] ObbyPick remote unavailable")
	end

	local okRemote, leaveRemote = pcall(Remotes.Get, "LeaveParty")
	if okRemote and leaveRemote then
		leaveRemote.OnServerEvent:Connect(onLeaveParty)
	else
		warn("[PortalService] LeaveParty remote unavailable")
	end

	Players.PlayerRemoving:Connect(function(player)
		removeFromParty(player)
		lockedUntil[player] = nil
		mustExit[player] = nil
		starting[player] = nil
		fullNotified[player] = nil
		lastLeave[player] = nil
		lastPullToast[player] = nil
		pickBuckets[player] = nil
	end)

	running = true
	task.spawn(pollLoop)
end

-- Leave the current party (no-op when not in one) and unlock. No lockout, no teleport.
function PortalService.RemovePlayer(player)
	removeFromParty(player)
end

function PortalService.GetParty(portalId)
	local party = parties[portalId or PORTAL_ID]
	if not party then
		return { Players = {}, Countdown = nil }
	end
	return { Players = copyList(party.Players), Countdown = countdownOf(party), Level = party.Diff.Id, Leader = party.Leader }
end

-- TESTS (kit-b world signs, lane C): builds the stand-in PortalBillboard and the countdown face for `info` ({ Model, Zone }:
-- a gate WITHOUT a GateTag, which today's world never has) as Init does, the labels filled for `n` players; `mode`
-- "Countdown" tints the pill and the face as a running countdown does. Not a live party (never polled) -> the party table
function PortalService._BuildCards(info, n, mode)
	local party = { Id = "Test", Info = info, Diff = Config.Difficulties[1], Players = {}, LastStateAt = 0 }
	buildBillboard(party)
	buildFace(party)
	setText(info.CountLabel, string.format("%d/%d players", n or 0, Config.Match.MaxPlayers), "LastCount", party)
	setPillMode(party, mode or "Idle")
	refreshFace(party, n or 0, 9, mode or "Idle")
	return party
end

-- The Obby gate's prompt (6.3): "Pick level" / "Sky Obby", OpenPanel = "Obby" (ObbyController opens the picker).
function PortalService._MakePrompt(info)
	local part = info and info.PromptPart
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return nil
	end
	local old = part:FindFirstChild("ObbyPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ObbyPrompt"
	prompt.ActionText = "Pick level"
	prompt.ObjectText = "Sky Obby"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OpenPanel", "Obby")
	prompt.Parent = part
	return prompt
end

-- ObbyPick (6.3, Y10): validates on the server copy of the profile and writes the player's ObbyLevel attribute; a
-- party LEADER's pick before launch also moves the party's level. Returns ok, reason ("junk" | "rate" | "profile" |
-- "locked"); junk is dropped silently, a locked level answers "Beat Medium to unlock Hard".
function PortalService.PickLevel(player, levelId)
	if not isPlayer(player) then
		return false, "junk"
	end
	if type(levelId) ~= "string" or #levelId == 0 or #levelId > PICK_MAX_LEN then
		return false, "junk"
	end
	local diff = Config.GetDifficulty(levelId)
	if not diff then
		return false, "junk"
	end
	if not allowPick(player) then
		return false, "rate"
	end
	local bestTimes = bestTimesOf(player)
	if not bestTimes then
		return false, "profile"
	end
	if not levelUnlocked(bestTimes, levelId) then
		local index = (ObbyLevels and ObbyLevels.IndexOf(levelId)) or 1
		local prev = Config.Difficulties[math.max(1, index - 1)] or diff
		notify(player, string.format("Beat %s to unlock %s", tostring(prev.DisplayName or prev.Id), tostring(diff.DisplayName or diff.Id)), "bad", 3)
		return false, "locked"
	end
	if player:GetAttribute(Config.Attr.ObbyLevel) ~= levelId then
		player:SetAttribute(Config.Attr.ObbyLevel, levelId)
	end
	local party = parties[playerParty[player] or ""]
	if party and party.Leader == player and #party.Players > 0 and not starting[player] and party.Diff.Id ~= levelId then
		party.Diff = diff
		local t = clock()
		party.BaseDeadline = math.max(party.BaseDeadline or t, t + PICK_EXTEND)
		if party.FullDeadline then
			party.FullDeadline = math.max(party.FullDeadline, t + PICK_EXTEND)
		end
		applyLevel(party)
		for _, p in ipairs(party.Players) do
			if p ~= player then
				notify(p, "Level: " .. tostring(diff.DisplayName or diff.Id), "info", 3)
			end
		end
		refreshLabels(party)
		sendPartyState(party)
	end
	return true
end

-- true, portalId while `player` is locked inside a portal pad (waiting for its countdown).
function PortalService.IsLocked(player)
	local rec = locks[player]
	if rec then
		return true, rec.PortalId
	end
	return false, nil
end

-- Cancels a running countdown: every member is unlocked and removed (they must step out before re-joining).
-- Returns how many players were in the party.
function PortalService.CancelParty(portalId, message)
	local party = parties[portalId]
	if not party then
		return 0
	end
	local n = cancelParty(party, message)
	refreshLabels(party)
	return n
end

-- Stops the poll loop and releases everybody (not needed in normal play; handy for tests / shutdown).
function PortalService.Stop()
	running = false
	for _, id in ipairs(order) do
		pcall(PortalService.CancelParty, id, nil)
	end
end

return PortalService
