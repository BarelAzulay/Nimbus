-- ArenaBuilder (Phase 3, arenaworld; Phase 5 worldlobby: the Trials are gone, the two Gate Court gates are built with
-- WorldStyle.BuildGate): the Battle Arena island, Portal_Ring + Portal_Arena in the plaza's Gate Court and the private
-- Champion Ring pockets in the sky, in the DETAILED VOXEL style (ARCHITECTURE_V3.md "Phase 3: Pet battles", "Phase 3 build contract"
-- and its "Interfaces between the Phase 3 modules"; ART DIRECTION; World text rule). A server module: Main calls
-- Build(lobbyInfo) once after the lobby; BattleService / EventService / TutorialService get the ArenaInfo it returns.
--
-- Contract API:
--   ArenaBuilder.Build(lobbyInfo) -> ArenaInfo    builds workspace.BattleArena (safe to call again: rebuilds)
--     ArenaInfo = {
--       Model        = workspace.BattleArena (Model)
--       Center       = CFrame   the colosseum floor centre on the walking surface, LookVector = towards the lobby (the
--                               main gate, the forum and the bridge are on that side)
--       Floor        = { CFrame, Size, Zone, Radius }   the boss stage (Mode "Raid"): CFrame on the floor surface at the
--                               colosseum centre (rotated like Center), Size = the battle floor (X, height, Z: studs; X / Z
--                               = BattleCatalog.Zones.Raid), Zone = its NC_BattleZone part, Radius = the fight area (bug batch 6:
--                               the sand with its podium wall, COL.PodiumR 74; BattleService warns a raider outside it, then takes
--                               them out of the raid)
--       Rings        = { { CFrame, Size, Pads = { BasePart... }, Zone, Index }... }   the duel rings (Mode "Duel"); the
--                               challenge pads carry the "Arena" prompts
--       Spawn        = CFrame   arrival point on the forum (the Arena Gate teleport lands here), looking at the gate
--       ReturnCFrame = CFrame   on the plaza in front of Portal_Ring, looking at the plaza (ring climbers come back)
--       RingPortal   = BasePart (Phase 4) the Champion Ring portal's pad (Portal_Ring in the Gate Court, prompt
--                               "RingPrompt" with OpenPanel = "Ring"; ring starts are accepted near it). RingSite = the
--                               gate centre (LobbyInfo.GateSites.Ring, LookVector = towards the plaza)
--       ArenaPortal  = BasePart (Phase 5) Portal_Arena's prompt part (ArenaPortalPrompt -> Spawn)
--       LobbyCFrame  = CFrame   (Phase 5) in front of Portal_Arena, looking at the plaza (the forum's Return gate)
--       Gate         = { CFrame, Size, Zone, Return, Prompt, Crest }   (boss raids) the boss gate beside the main entrance (the BossGate
--                               segment, k = COL.BossK = 1 since bug batch 6; the back k = 8 before): CFrame = the passage centre on
--                               the floor surface, -Z = towards the floor's centre,
--                               Size = what counts as walking through, Zone = the invisible part "RaidGate" (tagged NC_RaidGate), Return =
--                               on the floor in front of it, looking at the centre (raiders come back from a pocket), Prompt =
--                               "DarePrompt" (OpenPanel = "Dare") on the pillar beside it, Crest = the gold crest over the gate (tagged
--                               NC_RaidGateCrest: the client's gate tag stands on it; the segment's other gold is its outer wall's banner)
--       -- extras
--       Radius, Bounds = { CFrame, Size }   the island (InArena uses its real outline); Link = "Bridge" | "Portal"
--       EventBoard = { Model, Gui, Labels }, Leaderboard = { Model, Gui, Rows }   the SurfaceGuis (see ApplyArenaState)
--       ApplyArenaState = ArenaBuilder.ApplyArenaState, InArena = ArenaBuilder.InArena
--     }
--   ArenaBuilder.BuildPocket(index, kind) -> { Model, CFrame, Size, Spawn, Zone, Index, Kind, Radius (a "Raid" pocket: its fight area,
--       74 like the colosseum's: the sand's apothem 73 + its kerb) } | nil
--       a private battle pocket (index 1..MAX_POCKETS), cloned from one template, far out in the sky on its own grid
--       cell; CFrame = floor surface centre (axis aligned), Size = the battle floor (BattleCatalog.Zones.Ring), Spawn =
--       where the fighter stands (side 1, -Z, looking at the enemy side). "Ring" (nil and unknown kinds build it too;
--       the Trial pocket is deleted): the Champion Ring, a round ring (16-gon floor of
--       apothem 33: the 44 x 44 square fits at any rotation) with a gold rim, four crown posts, the compass-star emblem (RingEmblem) and the sky-sailor crowd (bug #11: one
--       RingCrowd Model per Ring.CAST cloud incl. Drizzle the drummer, the flag masts, the bell; RingCrowdFx animates
--       them on the client) on a stone bleacher behind the champion's side (<= 250 parts, zone Mode "Ring", ZoneId "Ring"). Building an index that exists returns it.
--       "Raid" (boss raids): a fight that found the real floor taken: a sand 16-gon of apothem 72 like the colosseum's (the 96 x 96
--       square fits at any rotation) on a cloud, a stone kerb, four unlit crown posts, no crowd (<= 160 parts, Size =
--       BattleCatalog.Zones.Raid, zone Mode "Raid", ZoneId "Raid", no mesh tag). The caller's pool keeps the two kinds off one index.
--   ArenaBuilder.FreePocket(zone)              removes that pocket (the table from BuildPocket, its index or Model)
--   ArenaBuilder.ApplyArenaState(state)        EventService: draws the ArenaState table (the same one it broadcasts:
--       { Next = { Kind, BossId, StartsIn }, Raid = BattleService.GetRaidStatus() + NextBossIn, Double = { Active,
--       EndsIn }, Leaderboard = { { UserId, Name, Trophies }... } }) on the event board and the trophy leaderboard: no floor
--       fight = the boss waits at the gate, the next boss's clock and a line per running tier fight; a floor fight = its live HP bar;
--       the countdowns tick down every second between two states. Without any state for a while the boards say the
--       boss waits and show the trophies of the players in the server (DataService) on their own.
--   ArenaBuilder.InArena(position) -> bool      on (or just above) the arena island
--   ArenaBuilder.ZoneAt(position) -> part|nil   the NC_BattleZone part that contains the position
--   ArenaBuilder.GetInfo() / GetPocket(index)   what was built
--   ArenaBuilder.Teleported                     Util.Signal: Fire(player, "Arena" | "Lobby", source) after a teleport
--
-- World (island-local frame: origin = colosseum floor centre on the walking surface, -Z = towards the lobby):
--   * placed beyond the home plots on the ray of LobbyInfo.ArenaAngle (the spoke just past the last portal), at the
--     first distance where nothing of the lobby (homes, gardens, the Storm Altar, sky clouds) comes near its outline;
--     the sky dragon flies 120+ studs higher. Linked to the plaza by a stone BRIDGE that leaves the street at
--     LobbyInfo.ArenaDock (the junction's outer rail is open there) and runs straight between the two plots, with an
--     entrance arch ("BATTLE ARENA") and torches in the element colours. Phase 5: Portal_Arena in the Gate Court and the
--     Return gate on the forum link it too, always (the bridge stays when its corridor is clear).
--   * Island: a big puffy voxel cloud; the forum in front (paving, the avenue with a crimson runner, torches, a golden
--     trophy statue, banners, planters) and the COLOSSEUM behind: a 16-sided stadium whose sand floor (apothem 72)
--     holds the raid zone at any rotation, an element wheel in its centre, a podium wall, four tiers of seats in the
--     eight element colours, an outer wall with blind arches, element banners and crenellations, pillars with
--     braziers; the main gate (sign "BATTLE ARENA", an "Arena" prompt), two side gates and the boss gate beside the main gate.
--   * Two DUEL RINGS on the forum (16-sided, apothem 33: the duel zone fits at any rotation) with a coloured curb,
--     torch posts, a crossed-swords emblem and two challenge pads each (prompt "Duel", attribute OpenPanel = "Arena").
--   * The EVENT BOARD and the TROPHY LEADERBOARD: free-standing stone frames flanking the avenue in front of the main
--     gate, SurfaceGuis at 50 px per stud (titles >= 1.1 studs, every line >= 0.6 stud).
--   * Battle zones: invisible parts tagged NC_BattleZone with the attributes Mode ("Raid" | "Duel" | "Ring"), Size
--     (Vector3, the battle floor: X, height, Z), ZoneId and Index; the part itself covers the floor plus a small margin
--     (where the controls work). CanCollide / CanTouch / CanQuery false: test membership with the part's CFrame + Size.
--   * The boss gate beside the main gate (ArenaInfo.Gate; bug batch 6, was the back): the BossGate segment with a portcullis
--     players walk through, 13+ studs from the main gate's passage; its RaidGate part takes
--     them into their tier's fight (BattleService), the prompt on the pillar beside it opens the dare panel (the client).
--   * The Gate Court gates (Phase 5, 6.1 / 6.2, C4 / C12): Portal_Ring and Portal_Arena are WorldStyle.BuildGate gates
--     at LobbyInfo.GateSites.Ring / .Arena, parented to LobbyInfo.GatesFolder (workspace.NimbusLobby.Gates; the arena
--     island's budget no longer holds them). Portal_Ring: gold, the crown glyph, a pad, two crowned pedestals, the
--     prompt "RingPrompt" (OpenPanel = "Ring") on the pad and the tag "Champion Ring" / "Beat the champion, meet a
--     stronger one" with the pill "Best in this server: Alex - Round 31" drawn from the RingBoard attribute
--     BattleService writes on the model (or its pad) when a run ends ("Alex|31;Sam|24;Kim|20"). Portal_Arena: red, the
--     swords glyph, two torches, "ArenaPortalPrompt" (Travel / Battle Arena) -> ArenaInfo.Spawn; the forum's Return
--     gate ("ArenaReturnPrompt") lands in front of it (ArenaInfo.LobbyCFrame). Each gate <= 120 parts.
--   * Safe zones (contract 3.11): battles start only inside NC_BattleZone parts (the raid floor, the duel rings, the
--     ring pockets); the plaza, the forum, the stands, the bridge and the gates have none.
--   * The home Arena Gate (HomeBuilder's ArenaGatePrompt) teleports its owner to ArenaInfo.Spawn: refused in a match
--     or a battle, only near the gate, rate limited; the Arena / Return gates use the same checks.
-- Look (Phase 6 A1: back to the Phase 4 look, 7aa0df2; the helper table `Art`): every world part SmoothPlastic (Neon
-- for glow, Glass / ForceField for water and shimmer), the P4 arena palette `C` (light cream stone colosseum walls,
-- white marble trims, golden sand floors, a lime lawn, cream paving, a crimson carpet, gold trim, seats and banners in
-- the full element colours), blocky voxel shapes only (square posts, no Cylinder / Ball), P4 white / light-blue voxel
-- clouds tagged NC_StyleExempt, warm lanterns (<= 1.5, range <= 16, no shadows), small parts cast no shadow, pure
-- decor tagged NC_Detail. Art.enforce is a safety net (the attribute ArtFixes counts what it had to fix: 0 when every
-- piece is built in the look). Budgets: the arena <= 2800 parts (10.3), a ring pocket <= 250. Portal_Ring /
-- Portal_Arena / Portal_Return are WorldStyle.BuildGate gates (the P4 hoop family, 6.0.3).
-- No server-side animation (Replication rule): torches, glows and particles only. Every text uses Theme roles.
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7b) the trophy board's trophies
local WorldTag = require(Shared:WaitForChild("WorldTag")) -- (kit-b world signs, lane C) the stone card tier of the tags and boards

local ArenaBuilder = {}
ArenaBuilder.Teleported = Util.Signal()

local function loadShared(name)
	local inst = Shared:FindFirstChild(name)
	if not inst then
		return nil
	end
	local ok, result = pcall(require, inst)
	if ok and type(result) == "table" then
		return result
	end
	warn("[ArenaBuilder] shared/" .. name .. " unavailable: " .. tostring(result))
	return nil
end

local Voxel = loadShared("Voxel")
local Remotes = loadShared("Remotes")
local WorldStyle = loadShared("WorldStyle") -- the Phase 5 art kit (Kerb, Chamfer, BuildGate, Tags)

-- other engineers' modules, resolved when first needed (a build may not have them yet)
local lazyCache = {}
local function lazy(key, find)
	local entry = lazyCache[key]
	if entry == nil then
		entry = false
		local inst = find()
		if inst then
			local ok, result = pcall(require, inst)
			if ok and type(result) == "table" then
				entry = result
			end
		end
		lazyCache[key] = entry
	end
	return entry or nil
end
local function battleCatalog()
	return lazy("BattleCatalog", function()
		return Shared:FindFirstChild("BattleCatalog")
	end)
end
local function dataService()
	return lazy("DataService", function()
		return script.Parent and script.Parent:FindFirstChild("DataService")
	end)
end

local floor, ceil, sqrt, abs, max, min = math.floor, math.ceil, math.sqrt, math.abs, math.max, math.min
local sin, cos, rad, pi = math.sin, math.cos, math.rad, math.pi

local function atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x)
end

----------------------------------------------------------------------
-- Constants
----------------------------------------------------------------------
local MAT = Enum.Material
local LOBBY = Config.Lobby
local ORIGIN = LOBBY.Origin
local TOP = ORIGIN.Y -- the lobby's walking height; the arena island's walking surface is at the same height
local ARENA_NAME = "BattleArena"
local ZONE_TAG = "NC_BattleZone"
local ATTR_IN_BATTLE = "InBattle" -- BattleService's player attribute (battle id) from the contract
local FxSprites = require(Shared:WaitForChild("FxSprites")) -- the game's own particle sprites (kit B X1)
local SEED = 20261011
local DEFAULT_ANGLE = 202.5 -- the arena's direction from the plaza when the lobby reserves none
local STEP16 = pi * 2 / 16
local TAN16 = math.tan(pi / 16) -- half width per stud of apothem of a 16-sided polygon (tan 11.25 degrees)
local PART_BUDGET = 2800 -- the island and its bridge (Phase 5 10.3: arena <= 2800; its gates stand in the Gate Court)
local POCKET_BUDGET = 250
local MAX_POCKETS = 64
local POCKET_ORIGIN = Vector3.new(-3600, 1500, -3600) -- far from the lobby, the obby match slots (+X) and each other
local POCKET_SPACING = 380
local POCKET_COLUMNS = 8
local ZONE_H = 30 -- studs: height of a battle zone part (from 4 under the floor)
local PROMPT_RANGE = 10
local TELEPORT_COOLDOWN = 2 -- seconds between two teleports of one player (Arena Gate / fallback portals)
local TELEPORT_SLACK = 8 -- studs beyond a prompt's range that still count as "at the gate" (latency)
local BOARD_SILENCE = 20 -- seconds without an ApplyArenaState before the boards fill themselves in
local FALLBACK_REFRESH = 10 -- seconds between two self-made leaderboards

-- Battle floor sizes (BattleCatalog.Zones; local defaults when the catalog is missing or odd). The floors are built
-- so that these squares fit at ANY rotation: the colosseum floor's apothem 72 holds a 96 x 96 square (half diagonal
-- 67.9), a duel ring's apothem 33 holds 44 x 44 (31.1), a pocket's 64 x 64 square floor holds 56 x 56.
local DEFAULT_ZONES = { Raid = { X = 96, Z = 96 }, Duel = { X = 44, Z = 44 }, Ring = { X = 44, Z = 44 } }
local MAX_ZONE = { Raid = 100, Duel = 45, Ring = 45 } -- the biggest square each floor can hold

-- Island layout (island-local studs; the colosseum centre is the origin, -Z points at the lobby)
local ISL = {
	FrontZ = -205, -- the forum's front edge (the bridge docks here)
	HalfW = 103, -- forum half width (Phase 5: = DiscR, so the forum's long sides run straight into the disc's side edges)
	BackZ = -20, -- the forum rectangle reaches into the colosseum disc up to here
	DiscR = 103, -- the colosseum disc: a 16-gon (apothem 103) around the stands, like the colosseum itself
	Corner = 30, -- forum corner radius
	Clearance = 14, -- studs kept between the island's cloud and anything of the lobby
}
local COL = {
	FloorR = 72, -- floor apothem
	PodiumR = 74, -- podium wall 72..74, cap on top (top at 6)
	Tier0 = 74, -- tiers: 4 x 4 studs deep, tops 7 / 9 / 11 / 13
	Tiers = 4,
	TierDepth = 4,
	WallIn = 90, -- outer wall 90..92, top 20, merlons to 22
	WallOut = 92,
	WallH = 20,
	PillarOut = 97,
	GateHalf = 6, -- passages are 13 studs wide (|x| <= 6.5)
	GateH = 13,
	BossK = 1, -- bug batch 6 (the owner: "make it at the main enterance"): the boss gate's segment, beside the main gate (k = 0)
}
local RING_A = 33 -- duel ring apothem
local RING_Y = 0.6 -- duel ring floor top above the forum
local RINGS = {
	{ X = -52, Z = -150, Accent = Color3.fromRGB(226, 84, 86), Name = "Duel Ring 1" },
	{ X = 52, Z = -150, Accent = Color3.fromRGB(84, 146, 232), Name = "Duel Ring 2" },
}
local BRIDGE_W = 12

----------------------------------------------------------------------
-- Palette: the lobby's calm stone and cloud colours, gold trim, battle crimson and the eight element colours
----------------------------------------------------------------------
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local C = {
	CloudLight = rgb(244, 247, 252),
	Cloud = rgb(232, 238, 249),
	CloudShade = rgb(212, 222, 241),
	Mist = rgb(194, 211, 240),
	MistDark = rgb(170, 190, 228),
	Stone = rgb(208, 202, 190),
	StoneLight = rgb(226, 221, 209),
	StoneDark = rgb(172, 164, 154),
	StoneEdge = rgb(146, 138, 132),
	Marble = rgb(236, 230, 218),
	Paving = rgb(214, 206, 192),
	PavingLight = rgb(228, 222, 208),
	PavingDark = rgb(192, 184, 170),
	PavingWorn = rgb(203, 195, 181),
	PavingWarm = rgb(224, 212, 190),
	Sand = rgb(234, 210, 160),
	SandDark = rgb(214, 186, 136),
	SandLight = rgb(242, 224, 182),
	SandDrift = rgb(222, 196, 146),
	Gold = rgb(244, 198, 84),
	GoldDark = rgb(206, 154, 62),
	Iron = rgb(64, 70, 92),
	IronLight = rgb(96, 104, 130),
	Crimson = rgb(204, 62, 72),
	CrimsonDark = rgb(150, 42, 54),
	Navy = rgb(34, 42, 76),
	Violet = rgb(68, 60, 118),
	Recess = rgb(70, 74, 104),
	Grass = rgb(108, 186, 86),
	GrassLight = rgb(132, 202, 98),
	GrassDark = rgb(86, 160, 76),
	Hedge = rgb(74, 146, 72),
	Soil = rgb(120, 86, 64),
	Steel = rgb(214, 222, 236),
	Lamp = rgb(255, 214, 140),
	Text = rgb(238, 243, 252),
	TextGold = rgb(246, 216, 132),
	TextDim = rgb(206, 216, 240),
	Ink = (Theme.Colors and Theme.Colors.TextStroke) or rgb(16, 22, 50),
}

local ELEMENTS = {} -- { { Id, Color } } in Config.Elements.Order
do
	local cfg = Config.Elements
	local order = (type(cfg) == "table" and type(cfg.Order) == "table") and cfg.Order or { "Water", "Flame", "Frost", "Nature", "Earth", "Storm", "Celestial", "Shadow" }
	for _, id in ipairs(order) do
		local info = type(cfg) == "table" and type(cfg.Info) == "table" and cfg.Info[id]
		ELEMENTS[#ELEMENTS + 1] = { Id = id, Color = (info and typeof(info.Color) == "Color3") and info.Color or C.Gold }
	end
end
local function elementColor(i)
	local e = ELEMENTS[((i - 1) % #ELEMENTS) + 1]
	return e and e.Color or C.Gold
end
local function flameColor(color)
	return color:Lerp(rgb(255, 250, 230), 0.18)
end

-- typography only (kit-b U7b: the trophy board draws its PixelIcon trophy; the emoji went)
local GLYPH = {
	Dot = "\194\183",
	Dash = "\226\128\147",
}

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	if parent then
		m.Parent = parent
	end
	return m
end

-- One anchored block. opts: Collide, Query, Material, Transparency, Shadow.
-- Phase 6 A1 (back to the P4 look): the only materials a part may use
local P4_MATS = { [MAT.SmoothPlastic] = true, [MAT.Neon] = true, [MAT.Glass] = true, [MAT.ForceField] = true }

local function box(parent, name, cf, size, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	local mat = opts.Material or MAT.SmoothPlastic
	if not P4_MATS[mat] then
		mat = MAT.SmoothPlastic -- Phase 6 A1: SmoothPlastic look (Glass / Neon / ForceField stay)
	end
	p.Material = mat
	p.Transparency = opts.Transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = opts.Collide == true
	p.CanQuery = opts.Collide == true or opts.Query == true
	p.CanTouch = false
	if opts.Shadow ~= nil then
		p.CastShadow = opts.Shadow == true
	else
		p.CastShadow = max(size.X, size.Y, size.Z) >= 4
	end
	p.Parent = parent
	return p
end

local function anchorPart(parent, name, cf, size)
	return box(parent, name, cf, size or Vector3.new(1, 1, 1), C.Cloud, { Transparency = 1, Shadow = false })
end

local FADE_IN_OUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.25, 0.2),
	NumberSequenceKeypoint.new(0.75, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})

local function popSize(maxSize)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, maxSize),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	FxSprites.Apply(e, props and props.Sprite or "Sparkle") -- props.Sprite: an FxSprites role
	e.Color = ColorSequence.new(C.TextGold)
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.Rate = 5
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(1, 2)
	e.Size = popSize(0.6)
	e.Transparency = FADE_IN_OUT
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	for k, v in pairs(props or {}) do
		if k ~= "Sprite" then
			e[k] = v
		end
	end
	e.Parent = parent
	return e
end

local function pointLight(parent, color, brightness, range)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = parent
	return l
end

local function countParts(root)
	local n = 0
	if not root then
		return 0
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n = n + 1
		end
	end
	return n
end

-- flat look: a CFrame at `pos` facing `target` horizontally
local function flatLook(pos, target)
	local d = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if d.Magnitude < 1e-3 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, pos + d)
end

local function polar(angleDeg, radius, y)
	local a = rad(angleDeg)
	return Vector3.new(ORIGIN.X + cos(a) * radius, y or TOP, ORIGIN.Z + sin(a) * radius)
end

-- Clones a template built around the origin to `cf` (every part moved; attachments ride their parts).
local function place(tpl, cf, parent, name)
	if not tpl then
		return nil
	end
	local m = tpl:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = cf * d.CFrame
		end
	end
	if m:IsA("BasePart") then
		m.CFrame = cf * m.CFrame
	end
	if name then
		m.Name = name
	end
	m.Parent = parent
	return m
end

local function recolor(root, name, color)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == name then
			d.Color = color
		end
	end
end

----------------------------------------------------------------------
-- Phase 6 (ARCHITECTURE_V3.md "## Phase 6" A7, owner art-arenadungeon): Blender mesh dressing. Every Part build in
-- this file stays exactly as it is (the fallback, the colliders, every name / prompt / zone / sign). The static
-- decoration subtrees are tagged with MeshLibrary.Tag(target, key, look, keep) and clients Dress them (Parts hidden
-- locally, Keep parts stay: Neon flames / glows and sign panels). Keys: blender/catalog/arenadungeon.json (baked by
-- blender/kit/props/arena.py from this very build). A key is tagged only once it has an uploaded id
-- (MeshLibrary.Status ~= "missing": the shipped empty MeshIds change nothing) and only while the live build still
-- matches the manifest's "LayoutSig" attachment (part count + position / size sums in origin space), so a layout
-- change can never show a stale mesh (scaled pieces, the trees, carry none). Targets never nest (one dress each).
----------------------------------------------------------------------
local Mesh = { Lib = nil, Placed = setmetatable({}, { __mode = "k" }) } -- Placed: target -> its Tag call (tests, the kit)

function Mesh.lib()
	if Mesh.Lib == nil then
		Mesh.Lib = false
		local module = Shared:FindFirstChild("MeshLibrary")
		if module then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" and type(result.Tag) == "function" then
				Mesh.Lib = result
			end
		end
	end
	return Mesh.Lib or nil
end

-- part count + weighted sums of every visible BasePart's position / size in `origin` space, divided by `scale`, the
-- keep names left out (blender/kit/props/arena.py stores the same numbers in the key's LayoutSig)
function Mesh.Signature(target, origin, scale, keep)
	local inv = origin:Inverse()
	local s = tonumber(scale) or 1
	local kept = {}
	for _, k in ipairs(keep or {}) do
		kept[k] = true
	end
	local n, a, b = 0, 0, 0
	local list = target:GetDescendants()
	list[#list + 1] = target
	for _, d in ipairs(list) do
		if d:IsA("BasePart") and d.Transparency < 0.99 and not kept[d.Name] then
			local p = inv * d.Position
			local z = d.Size
			n = n + 1
			a = a + (p.X + p.Y * 0.37 + p.Z * 0.61) / s
			b = b + (z.X + z.Y * 1.3 + z.Z * 1.7) / s
		end
	end
	return n, a, b
end

function Mesh.sigOk(ML, key, target, origin, scale, keep)
	local man = type(ML.Manifest) == "function" and ML.Manifest(key)
	if not man then
		return false
	end
	local att = man.Attachments and man.Attachments.LayoutSig
	if not att then
		return true -- a scaled piece (the trees): no layout to match
	end
	local pos = att.Pos or att.pos
	if type(pos) ~= "table" then
		return false
	end
	local n, a, b = Mesh.Signature(target, origin, scale, keep)
	local tol = 0.05 + n * 1e-4
	return n == pos[1] and math.abs(a - pos[2]) <= tol and math.abs(b - pos[3]) <= tol
end

-- target: Model subtree; key: mesh key; origin: world CFrame of the mesh pivot; look: { Primary, Secondary } (the tint
-- parts); keep: part names that stay visible; scale: uniform placement scale (nil = 1). Returns true when tagged.
function Mesh.tag(target, key, origin, look, keep, scale)
	if typeof(target) ~= "Instance" or typeof(origin) ~= "CFrame" then
		return false
	end
	Mesh.Placed[target] = { Key = key, Origin = origin, Look = look, Keep = keep, Scale = scale }
	local kit = ArenaBuilder._Kit
	if type(kit) == "table" and type(kit.Targets) == "table" then
		kit.Targets[#kit.Targets + 1] = { Key = key, Target = target, Origin = origin, Look = look, Keep = keep, Scale = scale }
	end
	local ML = Mesh.lib()
	if not ML or type(ML.Status) ~= "function" then
		return false
	end
	local okStatus, st = pcall(ML.Status, key)
	if not okStatus or st == "missing" or not Mesh.sigOk(ML, key, target, origin, scale, keep) then
		return false
	end
	local tagLook = {}
	for k, v in pairs(look or {}) do
		tagLook[k] = v
	end
	local pivot = target:IsA("BasePart") and target.CFrame or target:GetPivot() -- (a Part's pivot: PivotOffset is never set here)
	tagLook.Offset = pivot:Inverse() * origin
	if scale and scale ~= 1 then
		target:SetAttribute("ML_Scale", scale)
	end
	ML.Tag(target, key, tagLook, keep)
	return true
end

-- the first BasePart named `name` under root (the tint colour a mesh part takes)
function Mesh.colorOf(root, name)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == name then
			return d.Color
		end
	end
	return nil
end

-- keep lists (parts that stay visible over a dressed piece)
Mesh.Keep = {
	Flame = { "Flame" },
	Floor = { "ElementGem" },
	Ring = { "Flame", "CurbInlay", "PadGlow" },
	Board = { "Panel", "Flame" },
	Lantern = { "LanternLamp" },
	Trophy = { "TrophyStar", "Gem" },
	Bridge = { "Flame", "ArchSign" },
	-- (bug #11: the pads stay Parts over the bake, so they keep their height whichever way the floor is drawn)
	Pocket = { "RingRimInlay", "CrownGem", "SpawnGlow", "ChampionGlow", "SpawnPad", "ChampionPad" },
}
ArenaBuilder._Mesh = Mesh

----------------------------------------------------------------------
-- Voxel helpers
----------------------------------------------------------------------
local VX = {}

function VX.Fill(g, x0, x1, y0, y1, z0, z1, key)
	for y = y0, y1 do
		for x = x0, x1 do
			for z = z0, z1 do
				Voxel.Set(g, x, y, z, key)
			end
		end
	end
end

function VX.Disc(g, cx, cz, r, y0, y1, key, keep)
	local ri = ceil(r) + 1
	local r2 = r * r
	for y = y0, y1 do
		for x = floor(cx) - ri, ceil(cx) + ri do
			for z = floor(cz) - ri, ceil(cz) + ri do
				local dx, dz = x - cx, z - cz
				if dx * dx + dz * dz <= r2 and (not keep or Voxel.Get(g, x, y, z) == nil) then
					Voxel.Set(g, x, y, z, key)
				end
			end
		end
	end
end

function VX.RoundRect(g, cx, cz, sx, sz, round, y0, y1, key, keep)
	local hx, hz = sx / 2, sz / 2
	round = max(0, min(round, hx, hz))
	for y = y0, y1 do
		for x = floor(cx - hx) - 1, ceil(cx + hx) + 1 do
			for z = floor(cz - hz) - 1, ceil(cz + hz) + 1 do
				local qx, qz = abs(x - cx) - (hx - round), abs(z - cz) - (hz - round)
				local ox, oz = max(qx, 0), max(qz, 0)
				local d = sqrt(ox * ox + oz * oz) + min(max(qx, qz), 0)
				if d <= round and (not keep or Voxel.Get(g, x, y, z) == nil) then
					Voxel.Set(g, x, y, z, key)
				end
			end
		end
	end
end

-- Voxel.Build with this file's defaults. o: V, Pal, Name, CF (where voxel 0,0,0 sits), Parent, Collide, MaxParts,
-- Keep, Shadow.
function VX.Build(g, o)
	if not g or g.Count == 0 then
		return nil
	end
	local model = Voxel.Build(g, {
		VoxelSize = o.V or 1,
		Palette = o.Pal,
		Name = o.Name or "Voxels",
		CFrame = o.CF or CFrame.new(),
		CanCollide = o.Collide == true,
		CanQuery = o.Collide == true,
		MaxParts = o.MaxParts,
		Keep = o.Keep,
		CastShadow = o.Shadow,
	})
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and not P4_MATS[p.Material] then
			p.Material = MAT.SmoothPlastic -- Phase 6 A1 (palette entries may still name a Phase 5 material)
		end
	end
	if o.Parent then
		model.Parent = o.Parent
	end
	return model
end

-- hash noise in [0, 1) and smooth value noise (deterministic)
local function hash3(x, y, z, seed)
	local h = (x * 73856093 + y * 19349663 + z * 83492791 + (seed or 0) * 2654435761) % 2147483647
	h = (h * 16807) % 2147483647
	local a = h % 65521
	a = (a * a + (seed or 0) * 7919 + 12345) % 65521
	h = ((h + a * 32771) * 16807) % 2147483647
	return (h % 1000003) / 1000003
end

local function vnoise(x, z, scale, seed)
	local fx, fz = x / scale, z / scale
	local ix, iz = floor(fx), floor(fz)
	local tx, tz = fx - ix, fz - iz
	tx = tx * tx * (3 - 2 * tx)
	tz = tz * tz * (3 - 2 * tz)
	local a = hash3(ix, 0, iz, seed)
	local b = hash3(ix + 1, 0, iz, seed)
	local c = hash3(ix, 0, iz + 1, seed)
	local d = hash3(ix + 1, 0, iz + 1, seed)
	return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz
end

local TIER_KEYS = { "CloudLight", "Cloud", "CloudShade", "Mist", "MistDark" }
-- Phase 5 (6.4 rule 9): the voxel clouds are shaded for the pink sky (tops 250,244,252; sides 226,214,240;
-- undersides 186,172,222) and tagged NC_StyleExempt (they keep their voxel look on purpose)
local CLOUD_PAL = { -- P4 white / light-blue clouds (style.md 4)
	CloudLight = C.CloudLight,
	Cloud = C.Cloud,
	CloudShade = C.CloudShade,
	Mist = C.Mist,
	MistDark = C.MistDark,
}

-- A voxel cloud from a footprint signed distance. spec: V (studs per voxel), Sdf(x, z) -> studs (negative inside),
-- Bounds = { x0, x1, z0, z1 } studs, Tiers = { { Inset, H }... } from the top level (0) down, Puffs / Rim =
-- { { x, y, z, rx, ry, rz }... } studs (relative to the top centre), Carve(x, y, z) -> remove?, Seed.
local function cloudGrid(spec)
	local V = spec.V or 3
	local g = Voxel.NewGrid(16)
	local b = spec.Bounds
	for i = floor(b[1] / V), ceil(b[2] / V) do
		for k = floor(b[3] / V), ceil(b[4] / V) do
			local d = spec.Sdf(i * V, k * V)
			local y = 0
			for ti, t in ipairs(spec.Tiers) do
				local h = t.H or 1
				if d <= -(t.Inset or 0) then
					for yy = y - h + 1, y do
						Voxel.Set(g, i, yy, k, TIER_KEYS[min(ti, #TIER_KEYS)])
					end
				end
				y = y - h
			end
		end
	end
	for _, p in ipairs(spec.Puffs or {}) do
		Voxel.Shape(g, { Kind = "Ellipsoid", Center = { p[1] / V, p[2] / V, p[3] / V }, Radius = { p[4] / V, p[5] / V, p[6] / V }, Key = "Puff", KeepExisting = true })
	end
	for _, p in ipairs(spec.Rim or {}) do
		Voxel.Shape(g, { Kind = "Ellipsoid", Center = { p[1] / V, p[2] / V, p[3] / V }, Radius = { p[4] / V, p[5] / V, p[6] / V }, Key = "Rim", KeepExisting = true })
	end
	if spec.Carve then
		local remove = {}
		for key in pairs(g.Cells) do
			local x, yy, z = Voxel.Unpack(key)
			if spec.Carve(x * V, yy * V, z * V) then
				remove[#remove + 1] = key
			end
		end
		for _, key in ipairs(remove) do
			g.Cells[key] = nil
			g.Count = g.Count - 1
		end
	end
	Voxel.Shade(g, { Only = { Puff = true, Rim = true }, Smooth = 2, Seed = spec.Seed or 1 })
	Voxel.Remap(g, {
		Puff = "Cloud",
		Puff_Light = "CloudLight",
		Puff_Dark = "Mist",
		Rim = "Cloud",
		Rim_Light = "CloudLight",
		Rim_Dark = "CloudShade",
	})
	return g
end

-- A small puffy cloud (a support under a bridge), top at y = 0
local function puffTemplate(scale)
	local s = scale or 1
	local g = cloudGrid({
		V = 2,
		Sdf = function(x, z)
			return sqrt(x * x + z * z) - 6 * s
		end,
		Bounds = { -8 * s, 8 * s, -8 * s, 8 * s },
		Tiers = { { Inset = 0, H = 1 }, { Inset = 2, H = 1 } },
		Puffs = {
			{ 5 * s, -1.5, 2 * s, 5 * s, 3.5 * s, 4.5 * s },
			{ -5 * s, -2, -1.5 * s, 5.5 * s, 4 * s, 5 * s },
			{ 0, -4 * s, 0, 6 * s, 4.5 * s, 6 * s },
		},
		Seed = 3,
	})
	return VX.Build(g, { V = 2, Pal = CLOUD_PAL, Name = "CloudPuff", CF = CFrame.new(0, -1, 0), MaxParts = 16 })
end

----------------------------------------------------------------------
-- GUI helpers (World text rule: pixel-sized tags, signs at 50 px per stud; Theme font roles only)
----------------------------------------------------------------------
local SIGN_PPS = 50
local TAG_RANGE = 110

-- (kit-b world signs, lane C; the owner's "home gui's havent changed", 2026-11-27: the arena's tags and boards were still
-- the navy rounded gradient plates) no new look: the kit's stone card tier as the NPC nameplate (NpcService
-- buildNameplate) and THE GATES board (LobbyBuilder GuideBoard) draw it. A Sign.Stone face, a mitred wood edge (WorldTag's
-- SignEdge, drawn outside the face), a lip in the sign's role colour, the text in the kit's brown ink with no outline
-- (WorldTag.Text); a pill is a small square block tinted in its colour (WorldTag.Tint). No UICorner, no UIGradient, no navy.
local Sign = Theme.Sign
local WZ = WorldTag.Sizes
-- a tag card's px (PadX .. PillPadY); a SurfaceGui board's wood edge and lip (BoardEdge / BoardLip: THE GATES face's
-- numbers); the arena's role colour on a board's lip (Lip: THE GATES lists ARENA in red)
local TAG = {
	PadX = 16, PadTop = 6, Gap = 2, PadBottom = 6, PillEdge = 2, PillLip = 3, PillPadX = 12, PillPadY = 4,
	BoardEdge = 6, BoardLip = 8, Lip = Sign.Red,
}

-- a sign colour made readable on a stone face (`face`, default Sign.Stone): the old light-on-navy roles map to the kit's
-- ink (C.Text / C.TextGold the brown ink, C.TextDim the muted caption); any other colour (a boss's element, the raid gold)
-- is pulled toward the ink until it reads 4.5:1 (WCAG AA, the world text audit's rule for ink on a kit block)
local function inkOf(colour, face)
	face = typeof(face) == "Color3" and face or Sign.Stone
	local function same(a, b)
		return abs(a.R - b.R) < 0.002 and abs(a.G - b.G) < 0.002 and abs(a.B - b.B) < 0.002
	end
	local function lum(c)
		local function ch(v)
			if v <= 0.03928 then
				return v / 12.92
			end
			return ((v + 0.055) / 1.055) ^ 2.4
		end
		return 0.2126 * ch(c.R) + 0.7152 * ch(c.G) + 0.0722 * ch(c.B)
	end
	if typeof(colour) ~= "Color3" or same(colour, C.Text) or same(colour, C.TextGold) then
		return Sign.Text
	elseif same(colour, C.TextDim) then
		return Sign.TextMuted
	end
	local lf = lum(face)
	for k = 3, 10 do
		local c = colour:Lerp(Sign.Text, k / 10)
		local lc = lum(c)
		if (max(lc, lf) + 0.05) / (min(lc, lf) + 0.05) >= 4.5 then
			return c
		end
	end
	return Sign.Text
end

local function plainFrame(parent, name, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	f.Parent = parent
	return f
end

-- Pixel-sized tag on `adornee`: the transparent w x h container's BOTTOM edge sits `lift` studs over the adornee.
local function newTag(adornee, name, w, h, lift, maxDistance)
	local gui = Instance.new("BillboardGui")
	gui.Name = name or "Tag"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(w, h)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, lift or 0, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance or TAG_RANGE
	gui.ClipsDescendants = false
	gui.Adornee = adornee
	gui.Parent = adornee
	return gui
end

-- A tag's stone card in `gui` (bottom-centred, its wood edge kept inside the gui): `lines` stacked and centred, each
-- { Name, Text, Role, Px, Colour [, Pill = true, Fill = Color3, Label = name] [, Measure = { other texts }] }. Every line
-- is measured (Theme.Measure, its Measure texts too: what the line may say later), so the card hugs the widest and never
-- grows by AutomaticSize; a Pill line is a small square block tinted in Fill (WorldTag.Tint: the face a light tint, the
-- lip Fill, the ink brown), as wide as the card's inside. `lip`: the card's lip colour; `minW`: its least outer width.
-- -> the card (Frame "Plate"), { [name] = label }
local function kitPlate(gui, lines, lip, minW)
	local faceW = max(0, (minW or 0) - 2 * WZ.Edge)
	for _, l in ipairs(lines) do
		local w = 0
		local texts = { l.Text or "" }
		for _, t in ipairs(l.Measure or {}) do
			texts[#texts + 1] = t
		end
		for _, t in ipairs(texts) do
			w = max(w, ceil(Theme.Measure(t, l.Role, l.Px).X))
		end
		if l.Pill then
			w = w + 2 * (TAG.PillPadX + TAG.PillEdge)
		end
		faceW = max(faceW, w + 2 * TAG.PadX)
	end
	local card = plainFrame(gui, "Plate", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -WZ.Edge),
		ZIndex = 2,
	})
	WorldTag.Block(card, Sign.Stone, lip or Sign.StoneLip, Sign.Wood, WZ.Edge, WZ.Lip)
	local labels = {}
	local y = TAG.PadTop
	for i, l in ipairs(lines) do
		if i > 1 then
			y = y + TAG.Gap
		end
		if l.Pill then
			local fill = typeof(l.Fill) == "Color3" and l.Fill or Sign.Gold
			local innerH = l.Px + 2 * TAG.PillPadY + TAG.PillLip
			local pill = plainFrame(card, l.Name, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, y + TAG.PillEdge),
				Size = UDim2.fromOffset(faceW - 2 * TAG.PadX - 2 * TAG.PillEdge, innerH),
				LayoutOrder = i,
				ZIndex = 3,
			})
			WorldTag.Block(pill, fill, fill, Sign.Wood, TAG.PillEdge, TAG.PillLip)
			labels[l.Label or (l.Name .. "Label")] = WorldTag.Text(pill, l.Label or (l.Name .. "Label"), l.Text or "", l.Role, l.Px, Sign.Text, {
				Size = UDim2.new(1, 0, 1, -TAG.PillLip), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1, ZIndex = 4,
			})
			WorldTag.Tint(pill, fill)
			y = y + innerH + 2 * TAG.PillEdge
		else
			labels[l.Name] = WorldTag.Text(card, l.Name, l.Text or "", l.Role, l.Px, l.Colour or Sign.Text, {
				Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, l.Px + 4), TextXAlignment = Enum.TextXAlignment.Center,
				LayoutOrder = i, ZIndex = 3,
			})
			y = y + l.Px + 4
		end
	end
	card.Size = UDim2.fromOffset(faceW, y + TAG.PadBottom + WZ.Lip)
	return card, labels
end

local function surfaceGui(part, face)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN_PPS
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Adornee = part
	gui.Parent = part
	return gui
end

-- THE GATES board's stone card filling a SurfaceGui: inset TAG.BoardEdge px (the wood edge is drawn outside the face, so
-- the canvas keeps it), a TAG.BoardLip px lip in `lip` (the arena red by default)
local function signPanel(gui, lip)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(TAG.BoardEdge, TAG.BoardEdge)
	panel.Size = UDim2.new(1, -2 * TAG.BoardEdge, 1, -2 * TAG.BoardEdge)
	panel.Parent = gui
	WorldTag.Block(panel, Sign.Stone, lip or TAG.Lip, Sign.Wood, TAG.BoardEdge, TAG.BoardLip)
	return panel
end

-- the panel's px width on a board w studs wide (SurfaceGuis lay out on the client only, so the server works it out)
local function panelPx(studs)
	return studs * SIGN_PPS - 2 * TAG.BoardEdge
end

-- a thin StoneLip rule across the panel at `y` (a fraction of it), under a board's header (THE GATES' Rule)
local function signRule(panel, y)
	return plainFrame(panel, "Rule", {
		Position = UDim2.new(0.04, 0, y, 0),
		Size = UDim2.new(0.92, 0, 0, 4),
		BackgroundColor3 = Sign.StoneLip,
		BackgroundTransparency = 0,
	})
end

-- fixed-size sign text (px at SIGN_PPS) placed with fractions of its parent, in the kit's ink (inkOf: the old light
-- roles map to the brown ink, an accent is darkened until it reads on the stone); no outline on a panel (kit B)
local function signText(parent, name, text, role, size, color, x, y, w, h, align)
	return WorldTag.Text(parent, name, text, role, size, inkOf(color), {
		Position = UDim2.new(x, 0, y, 0),
		Size = UDim2.new(w, 0, h, 0),
		TextXAlignment = align or Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
	})
end

-- Fits a text into `widthPx` at `px` (the smoke audit's 0.5 em per character estimate): cuts it with "..." when needed.
local function fitText(text, px, widthPx)
	text = tostring(text or "")
	local maxChars = floor(widthPx / (0.5 * px))
	local n = 0
	for _ in text:gmatch("[^\128-\191]") do
		n = n + 1
	end
	if n <= maxChars then
		return text
	end
	local out, count = {}, 0
	for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		count = count + 1
		if count > maxChars - 3 then
			break
		end
		out[#out + 1] = ch
	end
	return table.concat(out) .. "..."
end

local function clockText(seconds)
	seconds = max(0, floor((tonumber(seconds) or 0) + 0.5))
	local h = floor(seconds / 3600)
	local m = floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

local function commas(n)
	if Util.Commas then
		local ok, text = pcall(Util.Commas, n)
		if ok and type(text) == "string" then
			return text
		end
	end
	return tostring(n)
end

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
local S = {
	info = nil, -- ArenaInfo
	model = nil, -- workspace.BattleArena
	A = nil, -- island frame
	lobby = nil,
	pockets = {}, -- [index] = pocket table
	gatePrompts = {}, -- the Arena / Return gates' prompts (Phase 5: Portal_Arena stands in the lobby's Gates folder)
	board = nil, -- event board labels
	leaders = nil, -- leaderboard rows
	external = nil, -- os.clock() of the last ApplyArenaState
	boardState = nil, -- { NextKind, NextBoss, NextAt, Raid = {...}, RaidAt, DoubleAt, DoubleActive }
	lastFallback = nil,
	promptConn = nil,
	lastTeleport = {},
	built = 0,
	tickRunning = false,
}

----------------------------------------------------------------------
-- Battle zones
----------------------------------------------------------------------
local function zoneFloorSize(mode)
	local bc = battleCatalog()
	local z = bc and type(bc.Zones) == "table" and bc.Zones[mode]
	local d = DEFAULT_ZONES[mode]
	local x = (type(z) == "table" and tonumber(z.X)) or d.X
	local zz = (type(z) == "table" and tonumber(z.Z)) or d.Z
	if x ~= x or x <= 0 then
		x = d.X
	end
	if zz ~= zz or zz <= 0 then
		zz = d.Z
	end
	-- never more than the floor can hold
	x = min(x, MAX_ZONE[mode])
	zz = min(zz, MAX_ZONE[mode])
	return Vector3.new(x, ZONE_H, zz)
end

-- An invisible zone part: covers the floor (`half` studs each way of `cf`) from 4 under the surface to ZONE_H - 4 above.
local function makeZone(parent, name, cf, half, mode, floorSize, zoneId, index)
	local size = Vector3.new(half * 2, ZONE_H, half * 2)
	local p = box(parent, name, cf * CFrame.new(0, ZONE_H / 2 - 4, 0), size, C.Crimson, { Transparency = 1, Shadow = false })
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p:SetAttribute("Mode", mode)
	p:SetAttribute("Size", floorSize)
	p:SetAttribute("ZoneId", zoneId)
	p:SetAttribute("Index", index or 1)
	p:SetAttribute("FloorY", cf.Position.Y)
	CollectionService:AddTag(p, ZONE_TAG)
	return p
end

local function insideZonePart(part, pos)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local s = part.Size
	return abs(rel.X) <= s.X / 2 and abs(rel.Y) <= s.Y / 2 and abs(rel.Z) <= s.Z / 2
end

----------------------------------------------------------------------
-- Island outline (island-local studs)
----------------------------------------------------------------------
-- the colosseum's 16-gon "radius" of a point (max over the edge normals), island-local
local NORMALS16 = {}
for k = 0, 15 do
	local a = k * STEP16
	-- segment k's outward axis: the template's -Z turned by k steps about +Y
	local v = CFrame.Angles(0, a, 0):VectorToWorldSpace(Vector3.new(0, 0, -1))
	NORMALS16[k + 1] = { v.X, v.Z }
end
local function polyR(x, z)
	local m = -math.huge
	for i = 1, 16 do
		local n = NORMALS16[i]
		local d = x * n[1] + z * n[2]
		if d > m then
			m = d
		end
	end
	return m
end

-- the island outline: the forum rectangle (its two front corners rounded) joined to the 16-gon disc around the stands
local function islandSdf(x, z)
	local dPoly = polyR(x, z) - ISL.DiscR
	local hx, r, ax = ISL.HalfW, ISL.Corner, abs(x)
	local dRect
	if z < ISL.FrontZ + r and ax > hx - r then
		local dx, dz = ax - (hx - r), z - (ISL.FrontZ + r)
		dRect = sqrt(dx * dx + dz * dz) - r
	else
		dRect = max(ax - hx, ISL.FrontZ - z, z - ISL.BackZ)
	end
	return min(dPoly, dRect)
end

----------------------------------------------------------------------
-- Phase 5 art pass (arenaart; ARCHITECTURE_V3.md 6.4): real materials (WorldStyle.Materials: stone, brick, wood,
-- grass), muted big surfaces (saturation <= 0.45, value 0.35..0.9), saturated colour only on small pieces and thin
-- Neon inlays, plinth + body + cap, kerbs + lips on the platform edges, round (or chamfered) tall corners, 4..6-stud
-- tiles with a +-0.05 height alternation and +-6 RGB jitter, a detail every ~12 studs of walkway, warm lanterns
-- (Brightness <= 1.5, Range <= 16), small parts cast no shadow, voxel clouds shaded for the pink sky and tagged
-- NC_StyleExempt, pure decor tagged NC_Detail. ONE helper table: the main chunk stays under the 200-locals limit.
----------------------------------------------------------------------
local Art = {
	P = { -- the Phase 4 arena palette (7aa0df2 ArenaBuilder `C`): cream stone, white marble, sand, gold, crimson
		Lawn = C.Grass,
		LawnLight = C.GrassLight,
		LawnDark = C.GrassDark,
		Hedge = C.Hedge,
		HedgeLight = rgb(98, 172, 90),
		Slate = C.PavingDark,
		SlateLight = C.Paving,
		SlateDark = C.StoneEdge,
		Cobble = C.Paving,
		CobbleLight = C.PavingLight,
		CobbleDark = C.PavingWorn,
		Marble = C.Marble,
		MarbleShade = C.StoneLight,
		Brick = C.StoneLight, -- the colosseum walls: P4 light cream stone
		BrickDark = C.Stone,
		Stone = C.StoneLight, -- the stands' tiers
		StoneDark = C.Stone,
		Sand = C.Sand,
		SandDark = C.SandDark,
		SandLight = C.SandLight,
		Wood = rgb(132, 92, 62),
		Planks = rgb(196, 146, 98),
		Brass = C.Gold,
		Gold = C.Gold,
		Iron = C.Iron,
		Steel = C.Steel,
		Carpet = C.Crimson, -- the avenue's red carpet
		Soil = C.Soil,
		Cloth = C.Crimson, -- banners
	},
	Light = C.Lamp,
}
-- the material of each palette key: SmoothPlastic everywhere (Phase 6 A1; the keys stay for the art code)
Art.M = setmetatable({}, { __index = function()
	return MAT.SmoothPlastic
end })

-- Phase 6 A1: colours stay as bright as P4 (the Phase 5 muting is gone); the signature stays for the callers.
function Art.tone(c)
	return c
end

-- +-6 RGB per tile (6.4 rule 2), deterministic
function Art.jit(c, seed)
	local d = (floor(hash3(floor(seed or 0), 5, 11, 61) * 13) - 6) / 255
	return Color3.new(min(1, max(0, c.R + d)), min(1, max(0, c.G + d)), min(1, max(0, c.B + d)))
end

-- One anchored block in a palette key's colour + material (key may be a Color3 with opts.Material).
-- opts: Collide, Query, Material, Transparency, Shadow, Jitter (seed).
function Art.part(parent, name, cf, size, key, opts)
	opts = opts or {}
	local color = key
	if type(key) == "string" then
		color = Art.P[key] or C.Stone
	end
	if opts.Jitter then
		color = Art.jit(color, opts.Jitter)
	end
	local mat = opts.Material or MAT.SmoothPlastic
	return box(parent, name, cf, size, color, { Collide = opts.Collide, Query = opts.Query, Material = mat, Transparency = opts.Transparency, Shadow = opts.Shadow })
end

-- A column standing on `cf` (its foot): h tall, d wide. Phase 6 A1: a square voxel post (no Cylinder parts).
function Art.cyl(parent, name, cf, h, d, key, opts)
	return Art.part(parent, name, cf * CFrame.new(0, h / 2, 0), Vector3.new(d, h, d), key, opts)
end

function Art.tag(inst, which)
	local tags = WorldStyle and type(WorldStyle.Tags) == "table" and WorldStyle.Tags or {}
	local name = tags[which] or ((which == "Exempt") and "NC_StyleExempt" or "NC_Detail")
	if inst and not CollectionService:HasTag(inst, name) then
		CollectionService:AddTag(inst, name)
	end
	return inst
end

-- A kerb + lip on a platform edge (WorldStyle.Kerb: cf = a point on the top surface at the edge, X along it,
-- LookVector outward).
function Art.kerb(parent, cf, length)
	Art.part(parent, "Kerb", cf * CFrame.new(0, 0.2, 0), Vector3.new(length, 0.4, 0.8), "Brick", { Collide = true })
	Art.part(parent, "KerbLip", cf * CFrame.new(0, -0.25, -0.3), Vector3.new(length + 0.2, 0.3, 1), "SlateDark")
end

-- Ring tiles: 16 sectors of a 16-gon band (apothem r0 .. r1) per course, top at `top` (+0.05 on every other
-- tile: the overlapping wedge ends never z-fight), jittered. opts: Courses (default 1), Seed, Keys = { key per course }.
function Art.ring(parent, name, cf, r0, r1, top, h, key, opts)
	opts = opts or {}
	local courses = opts.Courses or 1
	local step = (r1 - r0) / courses
	for c = 1, courses do
		local a0, a1 = r0 + (c - 1) * step, r0 + c * step
		local len = 2 * a1 * TAN16 + 0.15
		local k = (opts.Keys and opts.Keys[c]) or key
		for j = 0, 15 do
			local lift = ((j + c) % 2 == 0) and 0.05 or 0
			Art.part(parent, name, cf * CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, top + lift - h / 2, -(a0 + a1) / 2), Vector3.new(len, h, a1 - a0), k, {
				Collide = true,
				Shadow = false,
				Jitter = (opts.Seed or 0) + j * 7 + c * 131,
			})
		end
	end
end

-- The outline as a polygon (island-local), walked with the outward normal on the left of the travel direction:
-- the front edge (left to right), the front-right arc, the right side, the 16-gon's back edges, the left side, the
-- front-left arc. Each vertex carries the kind of the edge that starts there ("Front", "Arc", "Side", "Back").
function Art.outline()
	if Art.pts then
		return Art.pts
	end
	local pts = {}
	local hw, fz, r = ISL.HalfW, ISL.FrontZ, ISL.Corner
	local function add(x, z, kind)
		pts[#pts + 1] = { x, z, kind }
	end
	add(-(hw - r), fz, "Front")
	for i = 0, 5 do
		local t = rad(i * 15)
		add((hw - r) + r * sin(t), (fz + r) - r * cos(t), "Arc")
	end
	add(hw, fz + r, "Side")
	local R = ISL.DiscR / math.cos(pi / 16)
	for m = 11.5, 5.5, -1 do
		local a = m * STEP16
		add(-sin(a) * R, -cos(a) * R, "Back")
	end
	add(-hw, ISL.DiscR * TAN16, "Side")
	for i = 0, 5 do
		local u = rad(i * 15)
		add(-(hw - r) - r * cos(u), (fz + r) - r * sin(u), "Arc")
	end
	Art.pts = pts
	return pts
end

-- every outline edge: { x0, z0, x1, z1, kind, length, dx, dz (unit along), ox, oz (unit outward) }
function Art.edges()
	local pts = Art.outline()
	local out = {}
	for i = 1, #pts do
		local p, q = pts[i], pts[i % #pts + 1]
		local dx, dz = q[1] - p[1], q[2] - p[2]
		local len = sqrt(dx * dx + dz * dz)
		if len > 0.01 then
			dx, dz = dx / len, dz / len
			out[#out + 1] = { p[1], p[2], q[1], q[2], p[3], len, dx, dz, dz, -dx }
		end
	end
	return out
end

-- A small round-crowned tree (Wood trunk, three LeafyGrass tiers turned 45 degrees): 6 parts, tagged NC_Detail.
function Art.tree(parent, cf, s, seed)
	local m = newModel(parent, "Tree")
	s = s or 1
	Art.part(m, "TreeBed", cf * CFrame.new(0, 0.15, 0), Vector3.new(4.4 * s, 0.5, 4.4 * s), "Soil", { Collide = true, Shadow = false })
	Art.cyl(m, "Trunk", cf, 6 * s, 1.1 * s, "Wood", { Collide = true })
	local turn = CFrame.Angles(0, rad(45 + (hash3(seed or 1, 2, 3, 9) - 0.5) * 30), 0)
	local leaf = { { 0, 6.6, 7.4, 3.4, "Hedge" }, { 0.3, 9.4, 5.6, 3, "HedgeLight" }, { -0.2, 11.7, 3.4, 2.2, "HedgeLight" } }
	for i, l in ipairs(leaf) do
		Art.part(m, "Leaves", cf * CFrame.new(l[1] * s, l[2] * s, 0) * turn * CFrame.Angles(0, rad(i * 20), 0), Vector3.new(l[3] * s, l[4] * s, l[3] * s), l[5], { Collide = i == 1 })
	end
	return Art.tag(m, "Detail")
end

-- A lantern post (Slate foot, Wood post, a warm Neon lamp under a little iron roof): 4 parts.
function Art.lantern(parent, cf, lit)
	local m = newModel(parent, "Lantern")
	Art.part(m, "LanternFoot", cf * CFrame.new(0, 0.3, 0), Vector3.new(1.4, 0.6, 1.4), "Slate", { Collide = true })
	Art.cyl(m, "LanternPost", cf * CFrame.new(0, 0.6, 0), 4.6, 0.5, "Wood", { Collide = true })
	local lamp = Art.part(m, "LanternLamp", cf * CFrame.new(0, 5.85, 0), Vector3.new(0.85, 0.95, 0.85), Art.Light, { Material = MAT.Neon })
	Art.part(m, "LanternRoof", cf * CFrame.new(0, 6.45, 0) * CFrame.Angles(0, rad(45), 0), Vector3.new(1.2, 0.3, 1.2), "Iron")
	if lit then
		pointLight(lamp, Art.Light, 1.2, 14)
	end
	return Art.tag(m, "Detail")
end

-- A low hedge box (Brick planter, a LeafyGrass hedge, three small flowers in the element colours): 5 parts.
function Art.hedgeBox(parent, cf, w, seed)
	local m = newModel(parent, "HedgeBox")
	w = w or 4
	Art.part(m, "PlanterBox", cf * CFrame.new(0, 0.55, 0), Vector3.new(w, 1.1, 2.4), "Brick", { Collide = true })
	Art.part(m, "PlanterCap", cf * CFrame.new(0, 1.18, 0), Vector3.new(w + 0.3, 0.16, 2.7), "Marble")
	Art.part(m, "Hedge", cf * CFrame.new(0, 1.9, 0), Vector3.new(w - 0.5, 1.4, 1.9), "Hedge", { Collide = true })
	for i = 1, 2 do
		local e = floor(hash3(seed or 1, i, 5, 3) * 8) + 1
		Art.part(m, "Flower", cf * CFrame.new((i - 1.5) * (w * 0.45), 2.7, -0.3), Vector3.new(0.6, 0.6, 0.6), elementColor(e):Lerp(rgb(255, 255, 255), 0.2), { Material = MAT.SmoothPlastic, Shadow = false })
	end
	return Art.tag(m, "Detail")
end

-- Rule 9 by height: the voxel LOD merges a big cloud into few colours, so its parts are re-shaded by where they sit
-- under `cf` (the walking surface): light tops, lavender sides, violet undersides (CLOUD_PAL). Tagged NC_StyleExempt.
function Art.shadeCloud(model, cf, depth)
	if not model then
		return nil
	end
	depth = depth or 24
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local y = cf:PointToObjectSpace(p.Position).Y + p.Size.Y * 0.25
			local t = -y / depth -- 0 at the top .. 1 at the bottom
			local key = (t < 0.22 and "CloudLight") or (t < 0.45 and "Cloud") or (t < 0.68 and "CloudShade") or (t < 0.9 and "Mist") or "MistDark"
			p.Color = CLOUD_PAL[key]
		end
	end
	return Art.tag(model, "Exempt")
end

-- The safety net of Phase 6 A1 over a built model (the voxel clouds / the crowd are exempt by tag): every part is
-- SmoothPlastic unless it is Neon / Glass / ForceField, every Part is a Block (no Ball / Cylinder), Reflectance 0;
-- parts < 4 studs cast no shadow. Returns how many parts it had to fix (0 when every piece follows the rules).
function Art.enforce(root)
	local fixed = 0
	local exemptTag = (WorldStyle and type(WorldStyle.Tags) == "table" and WorldStyle.Tags.Exempt) or "NC_StyleExempt"
	local function exempt(p)
		local cur = p
		while cur and cur ~= root.Parent do
			if CollectionService:HasTag(cur, exemptTag) then
				return true
			end
			cur = cur.Parent
		end
		return false
	end
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") then
			local s = p.Size
			if max(s.X, s.Y, s.Z) < 4 and p.CastShadow then
				p.CastShadow = false
			end
			if not exempt(p) then
				local bad = false
				if not P4_MATS[p.Material] then
					p.Material = MAT.SmoothPlastic
					bad = true
				end
				if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then
					p.Shape = Enum.PartType.Block
					bad = true
				end
				if p.Reflectance ~= 0 and p.Material ~= MAT.Glass then
					p.Reflectance = 0
				end
				if bad then
					fixed = fixed + 1
				end
			end
		end
	end
	return fixed
end

----------------------------------------------------------------------
-- Island cloud body
----------------------------------------------------------------------
local function buildCloud(parent, A)
	local rng = Util.NewRng(SEED + 1)
	local puffs, rim = {}, {}
	-- walk the outline from a point inside it (the footprint is star-shaped around it)
	local cx, cz = 0, -70
	for deg = 0, 359, 18 do
		local a = rad(deg + rng:Float(-2, 2))
		local dx, dz = cos(a), sin(a)
		local r = 0
		while r < 320 and islandSdf(cx + dx * r, cz + dz * r) < 0 do
			r = r + 2
		end
		local bx, bz = cx + dx * r, cz + dz * r
		-- Phase 5: no rim puffs over the walking surface (the stone kerb is the edge now); the puffs bulge under it
		local s = rng:Float(12, 15)
		puffs[#puffs + 1] = { bx - dx * rng:Float(1, 3), rng:Float(-12.5, -10), bz - dz * rng:Float(1, 3), s, s * rng:Float(0.55, 0.7), s }
	end
	-- a hanging belly: big lumps under the middle, narrowing down
	for i = 1, 5 do
		local a = rng:Float(0, pi * 2)
		local d = rng:Float(10, 60)
		local s = rng:Float(28, 38)
		puffs[#puffs + 1] = { cos(a) * d, rng:Float(-34, -24), -60 + sin(a) * d * 1.4, s, rng:Float(10, 14), s }
	end
	local spec = {
		V = 4,
		Sdf = islandSdf,
		Bounds = { -ISL.HalfW - 12, ISL.HalfW + 12, ISL.FrontZ - 12, ISL.DiscR + 12 },
		Tiers = {
			{ Inset = 2, H = 1 }, -- 2 studs inside the outline: the stone edge overhangs the cloud like a cornice
			{ Inset = 10, H = 1 },
			{ Inset = 26, H = 2 },
			{ Inset = 50, H = 2 },
			{ Inset = 78, H = 2 },
		},
		Puffs = puffs,
		Rim = rim,
		-- nothing of the body rises above the ground inside the outline, nor over the bridge's landing
		Carve = function(x, y, z)
			if y <= 0 then
				return false
			end
			if islandSdf(x, z) < -5 then
				return true
			end
			if abs(x) < BRIDGE_W / 2 + 6 and z < ISL.FrontZ + 24 then
				return true
			end
			return false
		end,
		Seed = 7,
	}
	local g = cloudGrid(spec)
	-- the top tier's top face sits 1.2 under the walking surface (the ground layers lie on it)
	local cloud = Art.shadeCloud(VX.Build(g, { V = 4, Pal = CLOUD_PAL, Name = "IslandCloud", CF = A * CFrame.new(0, -1.2 - 2, 0), Collide = true, MaxParts = 340, Parent = parent }), A, 30)
	Mesh.tag(cloud, "arena_island", A)
	return cloud
end

-- the element of a stand segment (two neighbours share one) and the angle its section is centred on
local function segmentElement(k)
	return floor(k / 2) % 8 + 1
end
local function sectionAngle(e)
	return (2 * e - 1.5) * STEP16
end

-- Thin flat patches on a floor: cells = { { i, k, key }... } on a `cell`-stud grid around `cf` (cell i, k centred on
-- x = i * cell, z = k * cell), greedily merged per key into slabs `h` studs thick whose top is at `top`. A subtle
-- colour variation (sand drifts, worn paving) for a handful of parts.
local function flatPatches(parent, name, cells, cell, cf, top, h, pal, material)
	local g = Voxel.NewGrid(1)
	for _, c in ipairs(cells) do
		Voxel.Set(g, c[1], 0, c[2], c[3])
	end
	if g.Count == 0 then
		return nil
	end
	local m = newModel(parent, name)
	for _, b in ipairs(Voxel.Merge(g)) do
		local sx, sz = (b.X1 - b.X0 + 1) * cell, (b.Z1 - b.Z0 + 1) * cell
		local cx, cz = (b.X0 + b.X1) * 0.5 * cell, (b.Z0 + b.Z1) * 0.5 * cell
		box(m, b.Key, cf * CFrame.new(cx, top - h / 2, cz), Vector3.new(sx, h, sz), pal[b.Key] or C.Sand, { Collide = true, Material = material, Shadow = false })
	end
	return m
end

----------------------------------------------------------------------
-- Forum ground (Phase 5 art pass, 6.4 rules 3 + 5): a mown lawn (Grass rows in two shades, top -0.2) inside a
-- Cobblestone promenade along the island's edge with a Brick kerb + Slate lip; a Cobblestone apron round the
-- colosseum and round each duel ring; the avenue of Slate tiles (5 x ~5, +-0.05 alternation, jittered) between Marble
-- borders from the bridge to the main gate, its crimson Fabric runner, a Marble compass star where the bridge lands
-- and the round trophy plaza with element tiles. Tile tops -0.15 / -0.10, runner -0.04.
----------------------------------------------------------------------
local function buildGround(parent, A)
	local f = newModel(parent, "Forum")
	local TOP_T = -0.15 -- tile tops (+0.05 on every other tile)
	local TH = 1.1 -- tile thickness (down onto the cloud's top at -1.2)
	-- the lawn: 4-stud rows (mown stripes), ends tucked under the promenade and the colosseum's apron
	local lawn = newModel(f, "Lawn")
	local row = 0
	for z0 = ISL.FrontZ, ISL.BackZ, 4 do
		row = row + 1
		local z1 = min(z0 + 4, ISL.BackZ + 4)
		local x0 = nil
		for x = -ISL.HalfW, ISL.HalfW + 1 do
			local ok = x <= ISL.HalfW and islandSdf(x, z0) <= -3 and islandSdf(x, z1) <= -3 and polyR(x, z0) > 101 and polyR(x, z1) > 101
			if ok and not x0 then
				x0 = x
			elseif not ok and x0 then
				local w = (x - 1) - x0 + 1
				Art.part(lawn, "Lawn", A * CFrame.new((x0 + x - 1) / 2, -0.2 - 0.5, (z0 + z1) / 2), Vector3.new(w, 1, z1 - z0), (row % 2 == 0) and "LawnLight" or "Lawn", { Collide = true, Shadow = false, Jitter = row * 13 + x0 })
				x0 = nil
			end
		end
	end
	-- the promenade (5 wide, Cobblestone tiles ~6 long) and the kerb on every edge (open where the bridge lands)
	local prom = newModel(f, "Promenade")
	local kerbs = newModel(f, "Kerbs")
	for ei, e in ipairs(Art.edges()) do
		local x0, z0, len, dx, dz, ox, oz = e[1], e[2], e[6], e[7], e[8], e[9], e[10]
		local look = Vector3.new(ox, 0, oz)
		if e[5] ~= "Back" then
			local n = max(1, floor(len / 6 + 0.5))
			local tl = len / n
			for i = 1, n do
				local along = (i - 0.5) * tl
				local cx, cz = x0 + dx * along - ox * 2.5, z0 + dz * along - oz * 2.5
				if polyR(cx, cz) > 101 then
					local lift = ((i + ei) % 2 == 0) and 0.05 or 0
					local pos = Vector3.new(cx, TOP_T + lift - TH / 2, cz)
					Art.part(prom, "Promenade", A * CFrame.lookAt(pos, pos + look), Vector3.new(tl + ((e[5] == "Arc") and 0.8 or 0), TH, 5), ((i + ei) % 3 == 0) and "CobbleLight" or "Cobble", { Collide = true, Shadow = false, Jitter = ei * 97 + i })
				end
			end
		end
		local spans = { { 0, len } }
		if e[5] == "Front" then
			-- the bridge's landing: no kerb across the deck (x within +-(BRIDGE_W / 2 + 1))
			local gap = BRIDGE_W / 2 + 1
			spans = { { 0, (-gap) - x0 }, { gap - x0, len } }
		end
		for _, sp in ipairs(spans) do
			local l = sp[2] - sp[1]
			if l > 0.5 then
				local mid = (sp[1] + sp[2]) / 2
				local pos = Vector3.new(x0 + dx * mid, TOP_T, z0 + dz * mid)
				Art.kerb(kerbs, A * CFrame.lookAt(pos, pos + look), l)
			end
		end
	end
	-- the colosseum's apron (two courses round the stands, under the wall and the columns)
	Art.ring(f, "Apron", A, COL.WallIn - 1, ISL.DiscR, TOP_T + 0.01, TH, "Cobble", { Courses = 2, Keys = { "CobbleDark", "Cobble" }, Seed = 401 })
	-- the duel rings' aprons
	for i, spec in ipairs(RINGS) do
		Art.ring(f, "RingApron", A * CFrame.new(spec.X, 0, spec.Z), RING_A + 1.2, RING_A + 9.2, TOP_T, TH, "Cobble", { Seed = 503 + i * 50 })
	end
	-- the avenue: 4 columns of Slate tiles between Marble borders, the trophy plaza in its middle
	local av = newModel(f, "Avenue")
	local zA, zB = ISL.FrontZ + 5, -ISL.DiscR
	local rows = floor((zB - zA) / 5 + 0.5)
	local rl = (zB - zA) / rows
	local plazaZ, plazaR = -124, 17
	for k = 1, rows do
		local zc = zA + (k - 0.5) * rl
		if abs(zc - plazaZ) > plazaR - 4 then
			for c = 1, 4 do
				local lift = ((k + c) % 2 == 0) and 0.05 or 0
				Art.part(av, "AvenueTile", A * CFrame.new(-7.5 + (c - 1) * 5, TOP_T + lift - TH / 2, zc), Vector3.new(5, TH, rl), ((k + c) % 2 == 0) and "SlateLight" or "Slate", { Collide = true, Shadow = false, Jitter = k * 11 + c })
			end
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, seg in ipairs({ { zA, plazaZ - plazaR + 1 }, { plazaZ + plazaR - 1, zB } }) do
			Art.part(av, "AvenueBorder", A * CFrame.new(sx * 10.6, -0.02 - TH / 2, (seg[1] + seg[2]) / 2), Vector3.new(1.2, TH, seg[2] - seg[1]), "Marble", { Collide = true, Shadow = false })
		end
	end
	-- the runner: from the bridge's landing to the trophy plaza, and on from it to the main gate's passage
	for _, seg in ipairs({ { ISL.FrontZ + 1, plazaZ - plazaR + 0.5 }, { plazaZ + plazaR - 0.5, -(COL.WallOut + 1.5) } }) do
		Art.part(av, "Runner", A * CFrame.new(0, -0.04 - 0.2, (seg[1] + seg[2]) / 2), Vector3.new(4, 0.4, seg[2] - seg[1]), "Carpet", { Collide = true, Shadow = false })
	end
	-- a Marble compass star with a brass heart where the bridge lands
	local star = A * CFrame.new(0, 0, ISL.FrontZ + 22)
	for i, turn in ipairs({ 0, 45 }) do
		Art.part(av, "ArrivalStar", star * CFrame.new(0, 0.02 * i - 0.15, 0) * CFrame.Angles(0, rad(turn), 0), Vector3.new(8, 0.3, 8), (i == 1) and "Marble" or "MarbleShade", { Collide = true, Shadow = false })
	end
	Art.part(av, "ArrivalHeart", star * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, rad(45), 0), Vector3.new(3, 0.3, 3), "Brass", { Collide = true, Shadow = false })
	-- the trophy plaza: a round Slate court with a Cobblestone ring, element tiles round the statue's plinth
	local plaza = A * CFrame.new(0, 0, plazaZ)
	Art.ring(av, "PlazaTile", plaza, 0, 10, TOP_T + 0.06, TH, "SlateLight", { Seed = 611 })
	Art.ring(av, "PlazaRing", plaza, 10, plazaR, TOP_T + 0.03, TH, "Cobble", { Seed = 677 })
	for e = 1, 8 do
		local turn = plaza * CFrame.Angles(0, sectionAngle(e), 0)
		Art.part(av, "TrophyTile", turn * CFrame.new(0, -0.02, -7.6) * CFrame.Angles(0, rad(45), 0), Vector3.new(2, 0.3, 2), elementColor(e), { Material = MAT.Slate, Collide = true, Shadow = false })
	end
	Mesh.tag(f, "arena_forum", A)
	return f
end

----------------------------------------------------------------------
-- Colosseum
----------------------------------------------------------------------
local function hwOut(a)
	-- integer voxel half width whose cells reach the 16-gon's edge at apothem `a` (neighbours overlap a little)
	return ceil(a * TAN16 - 0.4)
end
local function hwIn(a)
	-- inset half width: never reaches a neighbour's cells (seats, banners)
	return floor(a * TAN16 - 1.3)
end

-- voxel (ix, iy, ia): x in [ix - 0.5, ix + 0.5], y in [iy, iy + 1], apothem in [ia, ia + 1] (outwards = -Z)
local function setA(g, ix, iy, ia, key)
	Voxel.Set(g, ix, iy, -ia, key)
end
local function fillA(g, a0, a1, y0, y1, hw, key, cond)
	for ia = a0, a1 - 1 do
		for iy = y0, y1 - 1 do
			for ix = -hw, hw do
				if not cond or cond(ix, iy, ia) then
					setA(g, ix, iy, ia, key)
				end
			end
		end
	end
end
local function getA(g, ix, iy, ia)
	return Voxel.Get(g, ix, iy, -ia)
end

-- inside an arch shape centred at cx: |x - cx| <= hw, y from y0 up to the crown (a half disc on top)
local function inArch(ix, iy, cx, hw, y0, y1)
	if iy < y0 or iy > y1 then
		return false
	end
	local dx = ix - cx
	if abs(dx) > hw then
		return false
	end
	local spring = y1 - hw -- where the round top starts
	if iy <= spring then
		return true
	end
	local dy = iy - spring
	return dx * dx + dy * dy <= (hw + 0.45) * (hw + 0.45)
end

-- kind: "Stand" | "Gate" | "BossGate"
local function segmentGrid(kind)
	local g = Voxel.NewGrid(24)
	local gate = kind == "Gate"
	local gh = COL.GateHalf
	local function open(ix, iy)
		-- the passage through the stands (gates)
		return gate and abs(ix) <= gh and iy >= 0 and iy < COL.GateH + 6
	end
	-- podium wall + its gold cap
	fillA(g, COL.FloorR, COL.PodiumR, -1, 5, hwOut(COL.PodiumR), "Podium", function(ix, iy)
		return not open(ix, iy)
	end)
	fillA(g, COL.FloorR, COL.PodiumR, 5, 6, hwOut(COL.PodiumR), "Cap", function(ix, iy)
		return not open(ix, iy)
	end)
	-- the four tiers (solid down to the ground) with their seat cushions
	for t = 1, COL.Tiers do
		local a0 = COL.Tier0 + (t - 1) * COL.TierDepth
		local a1 = a0 + COL.TierDepth
		local topY = 5 + 2 * t
		fillA(g, a0, a1, -1, topY, hwOut(a1), (t % 2 == 1) and "TierA" or "TierB", function(ix, iy)
			return not open(ix, iy)
		end)
		fillA(g, a0, a0 + 2, topY, topY + 1, hwIn(a0), "Seat", function(ix, iy)
			return not open(ix, iy) and not (gate and abs(ix) <= gh + 1)
		end)
	end
	-- outer wall, merlons
	local hwW = hwOut(COL.WallOut + 1)
	fillA(g, COL.WallIn, COL.WallOut, -1, COL.WallH, hwW, "Wall", function(ix, iy)
		if gate then
			return not inArch(ix, iy, 0, gh, -1, COL.GateH + 1)
		end
		return true
	end)
	-- Phase 5: a Marble coping course caps the wall (6.4 rule 3), the merlons stand on it
	fillA(g, COL.WallIn, COL.WallOut, COL.WallH, COL.WallH + 1, hwW, "Cornice")
	fillA(g, COL.WallIn, COL.WallOut, COL.WallH + 1, COL.WallH + 3, hwW, "Wall", function(ix)
		return floor((ix + hwW) / 4) % 2 == 0
	end)
	if gate then
		-- a gatehouse: the wall rises over the passage (the main gate's sign hangs on it), crowned by its own merlons
		local gw = gh + 5
		fillA(g, COL.WallIn, COL.WallOut, COL.WallH, COL.WallH + 6, gw, "Wall")
		fillA(g, COL.WallIn, COL.WallOut, COL.WallH + 6, COL.WallH + 7, gw, "Cornice")
		fillA(g, COL.WallIn, COL.WallOut, COL.WallH + 7, COL.WallH + 9, gw, "Wall", function(ix)
			return floor((ix + gw) / 3) % 2 == 0
		end)
		fillA(g, COL.WallOut, COL.WallOut + 1, COL.WallH + 5, COL.WallH + 6, gw, "Cornice")
	end
	-- facade: a plinth, two pilasters (three bays), a gold band, the cornice; dark arch panels in the bays (flush with
	-- the wall, framed by the protruding pilasters and bands: cheap and readable), the element banner in the middle bay
	local fa = COL.WallOut
	local function bayArch(ix, iy, cx, y0, y1)
		local dx = abs(ix - cx)
		if iy < y0 or iy > y1 then
			return false
		elseif iy < y1 then
			return dx <= 3
		end
		return dx <= 2
	end
	fillA(g, fa, fa + 1, COL.WallH - 1, COL.WallH, hwW, "Cornice")
	if not gate then
		fillA(g, fa, fa + 1, -1, 1, hwW, "Plinth")
		for _, px in ipairs({ -7, -6, 6, 7 }) do
			for ia = fa, fa + 1 do
				for iy = 1, 18 do
					setA(g, px, iy, ia, "Pilaster")
				end
			end
		end
		-- a Marble string course over the arches (the banner hangs in front of it)
		for ix = -16, 16 do
			if abs(ix) > 2 then
				setA(g, ix, 13, fa, "Cornice")
			end
		end
		for ix = -16, 16 do
			for iy = 2, 12 do
				local side = bayArch(ix, iy, -12, 2, 12) or bayArch(ix, iy, 12, 2, 12)
				local middle = bayArch(ix, iy, 0, 2, 9)
				if side or middle then
					setA(g, ix, iy, fa, "Recess")
				end
			end
		end
		-- an element banner hanging from the cornice in the middle bay, a gold diamond on it
		for ix = -2, 2 do
			for iy = 11, COL.WallH - 2 do
				setA(g, ix, iy, fa, (iy == COL.WallH - 2) and "Gold" or "Banner")
			end
		end
		setA(g, 0, 15, fa + 1, "Gold")
		setA(g, 0, 14, fa + 1, "Gold")
		setA(g, -1, 14, fa + 1, "Gold")
		setA(g, 1, 14, fa + 1, "Gold")
		setA(g, 0, 13, fa + 1, "Gold")
	else
		-- the gate's arch frame (protruding voussoirs + pilasters) and a raised portcullis in the opening's crown
		for ix = -gh - 2, gh + 2 do
			for iy = -1, COL.GateH + 3 do
				local inner = inArch(ix, iy, 0, gh, -1, COL.GateH + 1)
				local outer = inArch(ix, iy, 0, gh + 2, -1, COL.GateH + 3)
				if outer and not inner then
					setA(g, ix, iy, fa, (iy >= COL.GateH - 3) and "Gold" or "Cornice")
				end
			end
		end
		for ix = -gh, gh do
			if ix % 2 == 0 then
				for iy = COL.GateH - 2, COL.GateH + 1 do
					if inArch(ix, iy, 0, gh, -1, COL.GateH + 1) then
						setA(g, ix, iy, COL.WallIn, "Iron")
					end
				end
			end
		end
		-- the passage floor (top at 0, like the colosseum floor's stone band) and its side walls are the cut stands
		fillA(g, COL.FloorR - 1, COL.WallOut + 1, -1, 0, gh, "Passage")
	end
	if kind == "BossGate" then
		-- the boss gate: a big iron portcullis in the podium wall, a dark tunnel behind it, a gold crest above
		for ix = -5, 5 do
			for iy = -1, 4 do
				setA(g, ix, iy, COL.FloorR, "Recess")
			end
		end
		for ix = -4, 4, 2 do
			for iy = 0, 4 do
				setA(g, ix, iy, COL.FloorR - 1, "Iron")
			end
		end
		for ix = -5, 5 do
			setA(g, ix, 5, COL.FloorR - 1, "Iron")
		end
		for ix = -3, 3 do
			setA(g, ix, 6, COL.FloorR, "Gold")
		end
		setA(g, 0, 7, COL.FloorR, "Gold")
	end
	return g
end

-- Phase 5 (6.4): Brick walls on a Slate plinth with Marble pilasters, string course and cornice; warm limestone
-- tiers with Fabric seat cushions in the muted element colours; a Marble podium; brass trim; iron portcullises.
local SEG_PAL = { -- the Phase 4 colosseum palette (7aa0df2), SmoothPlastic (Cap kept for the P5 coping)
	Podium = C.Stone,
	Cap = C.Marble,
	TierA = C.StoneLight,
	TierB = C.Stone,
	Seat = C.Crimson, -- recoloured per segment
	Wall = C.StoneLight,
	Plinth = C.StoneDark,
	Cornice = C.Marble,
	Pilaster = C.Marble,
	Recess = C.Recess,
	Gold = C.Gold,
	Banner = C.Crimson, -- recoloured per segment
	Iron = C.Iron,
	Passage = C.Stone,
}

local segTemplates = {}
local function segmentTemplate(kind)
	if segTemplates[kind] then
		return segTemplates[kind]
	end
	local g = segmentGrid(kind)
	local m = VX.Build(g, {
		V = 1,
		Pal = SEG_PAL,
		Name = "Segment",
		CF = CFrame.new(0, 0.5, -0.5),
		Collide = true,
		MaxParts = 120, -- never reached: the colour clusters of the LOD would grey the stands out
		Keep = { "Seat", "Banner", "Gold", "Recess", "Passage", "Iron" },
	})
	for _, d in ipairs(m:GetDescendants()) do
		-- (the boss gate's portcullis: players walk through it into the fight; the grid and its bake stay as they are)
		if d:IsA("BasePart") and (d.Name == "Recess" or d.Name == "Banner" or (kind == "BossGate" and d.Name == "Iron")) then
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	segTemplates[kind] = m
	return m
end

-- A column between two segments (Phase 5: a round Marble column on a Slate plinth with a Marble band, a capital,
-- a brass abacus and an iron brazier with an element flame), segment-local: outward = -Z, on the apothem 94.
local pillarTemplate = nil
local function pillar()
	if pillarTemplate then
		return pillarTemplate
	end
	local m = newModel(nil, "Pillar")
	local at = CFrame.new(0, 0, -(COL.WallOut + 2))
	Art.part(m, "PillarBase", at * CFrame.new(0, 0, 0), Vector3.new(4.4, 2.2, 4.4), "Slate", { Collide = true })
	Art.cyl(m, "Pillar", at * CFrame.new(0, 1.4, 0), 19.8, 2.8, "Marble", { Collide = true })
	Art.part(m, "Capital", at * CFrame.new(0, 21.7, 0), Vector3.new(3.8, 1, 3.8), "Marble", { Collide = true })
	Art.part(m, "Abacus", at * CFrame.new(0, 22.4, 0), Vector3.new(4.3, 0.4, 4.3), "Brass", { Collide = true })
	Art.part(m, "Brazier", at * CFrame.new(0, 23.0, 0), Vector3.new(2.6, 0.8, 2.6), "Iron")
	local flame = Art.part(m, "Flame", at * CFrame.new(0, 24.0, 0) * CFrame.Angles(0, rad(45), 0), Vector3.new(1.3, 1.4, 1.3), C.Gold, { Material = MAT.Neon, Shadow = false })
	flame.CanCollide = false
	flame.CanQuery = false
	pillarTemplate = m
	return m
end

-- 16-sided shapes from boxes turned k x 22.5 degrees (the colosseum's faces, the rings, the wheel). Boxes of one colour
-- may overlap: their coplanar faces are identical, so nothing flickers. Edge j's normal is the segments' (NORMALS16).
local function disc16(parent, name, cf, apothem, topY, h, color, material, collide)
	local w = 2 * apothem * TAN16 + 0.2
	for j = 0, 7 do
		-- (each slab 0.004 higher than the last: textured materials never z-fight where the slabs overlap)
		box(parent, name, cf * CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, topY + j * 0.004 - h / 2, 0), Vector3.new(w, h, apothem * 2), color, { Collide = collide, Material = material, Shadow = false })
	end
end
local function ring16(parent, name, cf, r0, r1, topY, h, color, material, collide)
	local len = 2 * r1 * TAN16 + 0.15
	for j = 0, 15 do
		box(parent, name, cf * CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, topY + (j % 2) * 0.01 - h / 2, -(r0 + r1) / 2), Vector3.new(len, h, r1 - r0), color, { Collide = collide, Material = material, Shadow = false })
	end
end

-- The arena floor (apothem 72; the sand reaches under the podium wall): sand, a stone band and a gold line along the
-- wall, a pale ring at 40 studs, an element diamond per section, and the element wheel in the middle (8 petals in the
-- element colours between gold rays, a gold core and rim). Sand top -0.1, everything else on top at 0 / +0.1.
local function buildFloor(parent, A)
	local m = newModel(parent, "ArenaFloor")
	local P = Art.P
	disc16(m, "Sand", A, COL.FloorR + 1, -0.1, 1, P.Sand, MAT.Sand, true)
	ring16(m, "FloorBand", A, COL.FloorR - 8, COL.FloorR + 1, 0, 1, P.SlateLight, MAT.Slate, true)
	ring16(m, "FloorGold", A, COL.FloorR - 9.6, COL.FloorR - 8, 0.02, 1, P.Brass, MAT.Metal, true)
	ring16(m, "FloorLine", A, 40, 41.6, 0, 1, P.MarbleShade, MAT.Marble, true)
	-- raked sand: darker and paler drifts (4-stud cells, top -0.04) between the wheel and the gold line
	local cells = {}
	for i = -15, 15 do
		for k = -15, 15 do
			local x, z = i * 4, k * 4
			if polyR(x, z) <= COL.FloorR - 12.6 and sqrt(x * x + z * z) > 18.2 then
				local n = vnoise(x, z, 22, SEED + 11)
				if n < 0.33 then
					cells[#cells + 1] = { i, k, "SandDark" }
				elseif n > 0.7 then
					cells[#cells + 1] = { i, k, "SandLight" }
				end
			end
		end
	end
	flatPatches(m, "SandDrift", cells, 4, A, -0.04, 0.2, { SandDark = P.SandDark, SandLight = P.SandLight }, MAT.Sand)
	for e = 1, 8 do
		local turn = A * CFrame.Angles(0, sectionAngle(e), 0)
		box(m, "ElementFrame", turn * CFrame.new(0, -0.52, -54) * CFrame.Angles(0, rad(45), 0), Vector3.new(6.6, 1, 6.6), P.Brass, { Collide = true, Material = MAT.Metal, Shadow = false })
		box(m, "ElementMark", turn * CFrame.new(0, -0.45, -54) * CFrame.Angles(0, rad(45), 0), Vector3.new(5, 1, 5), Art.tone(elementColor(e), 0.44, 0.5, 0.82), { Collide = true, Material = MAT.Slate, Shadow = false })
		box(m, "ElementGem", turn * CFrame.new(0, 0.1, -54) * CFrame.Angles(0, rad(45), 0), Vector3.new(1.6, 0.2, 1.6), elementColor(e), { Material = MAT.Neon, Shadow = false })
		box(m, "WheelPetal", turn * CFrame.new(0, -0.5, -10), Vector3.new(4, 1, 7), Art.tone(elementColor(e), 0.44, 0.5, 0.82), { Collide = true, Material = MAT.Slate, Shadow = false })
		box(m, "WheelRay", A * CFrame.Angles(0, sectionAngle(e) + STEP16, 0) * CFrame.new(0, -0.5, -9.75), Vector3.new(0.7, 1, 8.5), P.Brass, { Collide = true, Material = MAT.Metal, Shadow = false })
	end
	ring16(m, "WheelRim", A, 14, 15.2, 0, 1, P.Brass, MAT.Metal, true)
	disc16(m, "WheelCore", A, 5.5, 0.1, 1, P.Brass, MAT.Metal, true)
	Mesh.tag(m, "arena_floor", A, nil, Mesh.Keep.Floor)
	return m
end

-- the main gate (k = 0, towards the lobby), the two side gates, the boss gate beside the main gate (COL.BossK; the back,
-- k = 8, is a stand since bug batch 6)
local function segmentKind(k)
	if k == COL.BossK then
		return "BossGate"
	elseif k == 0 or k == 4 or k == 12 then
		return "Gate"
	end
	return "Stand"
end

local function buildColosseum(parent, A)
	local m = newModel(parent, "Colosseum")
	buildFloor(m, A)
	local segs = newModel(m, "Stands")
	for k = 0, 15 do
		local kind = segmentKind(k)
		local cf = A * CFrame.Angles(0, k * STEP16, 0)
		local seg = place(segmentTemplate(kind), cf, segs, string.format("Segment_%02d", k))
		local e = segmentElement(k) -- two neighbouring segments share an element (the wheel's petals point at them)
		recolor(seg, "Seat", Art.tone(elementColor(e), 0.42, 0.5, 0.84))
		recolor(seg, "Banner", Art.tone(elementColor(e), 0.44, 0.45, 0.78))
		seg:SetAttribute("Element", ELEMENTS[e] and ELEMENTS[e].Id or "")
		seg:SetAttribute("Kind", kind)
		Mesh.tag(seg, "arena_seg_" .. string.lower(kind), cf, { Primary = Mesh.colorOf(seg, "Seat"), Secondary = Mesh.colorOf(seg, "Banner") })
	end
	local pillars = newModel(m, "Pillars")
	for k = 0, 15 do
		local cf = A * CFrame.Angles(0, (k + 0.5) * STEP16, 0)
		local p = place(pillar(), cf, pillars, string.format("Pillar_%02d", k))
		local e = segmentElement(k)
		recolor(p, "Flame", flameColor(elementColor(e)))
		if k % 2 == 0 then
			local flame = p:FindFirstChild("Flame")
			if flame then
				pointLight(flame, Art.Light, 1.2, 16)
			end
		end
		Mesh.tag(p, "arena_pillar", cf, nil, Mesh.Keep.Flame)
	end
	return m
end

----------------------------------------------------------------------
-- Duel rings
----------------------------------------------------------------------
local ringPostTemplate = nil
local function ringPost()
	if ringPostTemplate then
		return ringPostTemplate
	end
	local m = newModel(nil, "RingPost")
	Art.part(m, "PostBase", CFrame.new(0, 0.5, 0), Vector3.new(2.2, 1, 2.2), "Slate", { Collide = true, Shadow = false })
	Art.cyl(m, "Post", CFrame.new(0, 1, 0), 3.6, 1.3, "Marble", { Collide = true, Shadow = false })
	Art.part(m, "PostCap", CFrame.new(0, 4.85, 0), Vector3.new(1.9, 0.5, 1.9), "Brass", { Shadow = false })
	Art.part(m, "Flame", CFrame.new(0, 5.6, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(0.9, 1.1, 0.9), C.Gold, { Material = MAT.Neon, Shadow = false })
	ringPostTemplate = m
	return m
end

local emblemTemplates = {}
local function swordsEmblem(accent)
	local key = tostring(accent)
	if emblemTemplates[key] then
		return emblemTemplates[key]
	end
	local g = Voxel.NewGrid(1)
	for i = -7, 7 do
		for k = -7, 7 do
			local r = sqrt(i * i + k * k)
			if r >= 6 and r <= 7.4 then
				Voxel.Set(g, i, 0, k, "Accent")
			end
		end
	end
	-- two crossed swords: blades along the diagonals, gold guards and pommels
	for t = -4, 4 do
		Voxel.Set(g, t, 0, t, "Blade")
		Voxel.Set(g, t, 0, -t, "Blade")
	end
	for _, s in ipairs({ { 4, 4, 1, -1 }, { -4, 4, -1, -1 } }) do
		-- guards across each blade near its lower end, then grip + pommel
		local gx, gz = s[1], s[2]
		Voxel.Set(g, gx + s[3], 0, gz + s[4] * -1, "Guard")
		Voxel.Set(g, gx - s[3], 0, gz - s[4] * -1, "Guard")
		Voxel.Set(g, gx + (gx > 0 and 1 or -1), 0, gz + 1, "Guard")
		Voxel.Set(g, gx + (gx > 0 and 2 or -2), 0, gz + 2, "Guard")
	end
	local m = VX.Build(g, { V = 1, Pal = { Accent = { Color = accent, Material = MAT.Slate }, Blade = { Color = Art.P.Steel, Material = MAT.Metal }, Guard = { Color = Art.P.Gold, Material = MAT.Metal } }, Name = "Emblem", CF = CFrame.new(0, -0.5, 0), Collide = false, Shadow = false, MaxParts = 30 })
	emblemTemplates[key] = m
	return m
end

local function makePrompt(parent, name, action, object, panel, extra)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	if panel then
		prompt:SetAttribute("OpenPanel", panel)
	end
	for k, v in pairs(extra or {}) do
		prompt:SetAttribute(k, v)
	end
	prompt.Parent = parent
	return prompt
end

local function buildRing(parent, A, spec, index)
	local m = newModel(parent, "DuelRing_" .. index)
	m:SetAttribute("RingIndex", index)
	local cf = A * CFrame.new(spec.X, 0, spec.Z)
	local accent = spec.Accent
	-- the floor: eight long slabs turned 22.5 degrees apart make the 16-gon (same colour: the overlaps never show)
	local slabW = 2 * RING_A * TAN16 + 0.4
	for j = 0, 7 do
		box(m, "RingFloor", cf * CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, RING_Y + j * 0.004 - 0.5, 0), Vector3.new(slabW, 1, RING_A * 2), Art.P.SandLight, { Collide = true, Material = MAT.Sand, Shadow = false })
	end
	-- sand drifts (3-stud cells) between the emblem and the rim, different on every ring
	local cells = {}
	for i = -10, 10 do
		for k = -10, 10 do
			local x, z = i * 3, k * 3
			if polyR(x, z) <= RING_A - 5.4 and sqrt(x * x + z * z) > 9.8 then
				local n = vnoise(x + spec.X, z + spec.Z, 14, SEED + 17)
				if n < 0.36 then
					cells[#cells + 1] = { i, k, "SandDark" }
				elseif n > 0.8 then
					cells[#cells + 1] = { i, k, "SandPale" }
				end
			end
		end
	end
	flatPatches(m, "RingDrift", cells, 3, cf, RING_Y + 0.04, 0.12, { SandDark = Art.P.Sand, SandPale = Art.P.SandDark }, MAT.Sand)
	-- a painted circle (16 thin strips) where the two teams line up, and a darker sand rim inside the curb
	local lineA = 21
	local lineLen = 2 * lineA * TAN16 + 0.5
	for j = 0, 15 do
		local seg = cf * CFrame.Angles(0, j * STEP16, 0)
		box(m, "RingLine", seg * CFrame.new(0, RING_Y + 0.03 + (j % 2) * 0.01, -lineA), Vector3.new(lineLen, 0.1, 0.8), Art.P.Marble, { Material = MAT.Marble, Shadow = false })
		box(m, "RingRim", seg * CFrame.new(0, RING_Y + 0.02 + (j % 2) * 0.005, -(RING_A - 1.5)), Vector3.new(2 * (RING_A - 1.5) * TAN16 + 1.3, 0.08, 3), Art.P.SandDark, { Material = MAT.Sand, Shadow = false })
	end
	-- the curb: 16 stone blocks on the edges in the ring's (muted) colour under a Marble coping with a thin Neon
	-- inlay in the ring's colour (6.4 rule 2: saturated colour only as a thin inlay)
	local curbOut = RING_A + 1.6
	local curbLen = 2 * curbOut * TAN16 + 0.25
	local curbColor = Art.tone(accent, 0.4, 0.45, 0.66)
	for j = 0, 15 do
		local seg = cf * CFrame.Angles(0, j * STEP16, 0)
		local lift = (j % 2) * 0.01
		box(m, "Curb", seg * CFrame.new(0, RING_Y + 0.3 - 0.55 + lift, -(RING_A + 0.3)), Vector3.new(curbLen, 1.7, 2.6), curbColor, { Collide = true, Material = MAT.Slate, Shadow = false })
		box(m, "CurbCoping", seg * CFrame.new(0, RING_Y + 0.3 + 0.38 + lift, -(RING_A + 0.3)), Vector3.new(curbLen + 0.1, 0.36, 3), Art.P.Marble, { Collide = true, Material = MAT.Marble, Shadow = false })
		box(m, "CurbInlay", seg * CFrame.new(0, RING_Y + 0.3 + 0.58 + lift, -(RING_A + 0.3)), Vector3.new(curbLen - 0.6, 0.06, 0.4), accent, { Material = MAT.Neon, Shadow = false })
	end
	-- torch posts on every other vertex
	local postR = curbOut / math.cos(math.pi / 16) + 0.6
	local lit = 0
	for j = 0, 7 do
		local a = (2 * j + 0.5) * STEP16
		local post = place(ringPost(), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, RING_Y - 0.6, -postR), m, "TorchPost")
		recolor(post, "Flame", flameColor(elementColor(j + 1)))
		if j % 4 == 0 then
			local flame = post:FindFirstChild("Flame")
			if flame then
				pointLight(flame, Art.Light, 1.1, 14)
				lit = lit + 1
			end
		end
	end
	-- the crossed swords in the middle
	place(swordsEmblem(accent), cf * CFrame.new(0, RING_Y + 0.12, 0), m, "Emblem")
	-- two challenge pads on the ring's axis (the front one faces the avenue side)
	local pads = {}
	for p, side in ipairs({ -1, 1 }) do
		local pcf = cf * CFrame.new(0, RING_Y, side * (RING_A - 6))
		local base = box(m, "ChallengePad", pcf * CFrame.new(0, 0.1, 0), Vector3.new(5.4, 0.4, 5.4), Art.P.Brass, { Collide = true, Material = MAT.Metal, Shadow = false })
		box(m, "PadGlow", pcf * CFrame.new(0, 0.33, 0), Vector3.new(4.2, 0.2, 4.2), accent, { Material = MAT.Neon, Shadow = false })
		box(m, "PadMark", pcf * CFrame.new(0, 0.47, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(3.6, 0.12, 0.6), Art.P.Gold, { Material = MAT.Metal, Shadow = false })
		box(m, "PadMark", pcf * CFrame.new(0, 0.48, 0) * CFrame.Angles(0, math.rad(-45), 0), Vector3.new(3.6, 0.12, 0.6), Art.P.Gold, { Material = MAT.Metal, Shadow = false })
		base:SetAttribute("RingIndex", index)
		base:SetAttribute("PadIndex", p)
		makePrompt(base, "DuelPrompt", "Duel", spec.Name, "Arena", { RingIndex = index, PadIndex = p })
		-- a pixel tag over the pad: the NPC nameplate's stone card, its lip in the ring's accent
		local gui = newTag(base, "PadTag", 300, 110, 3.2, 60)
		kitPlate(gui, {
			{ Name = "RingName", Text = spec.Name, Role = "Title", Px = 26, Colour = Sign.Text },
			{ Name = "RingHint", Text = "Challenge a player", Role = "Heading", Px = 19, Colour = Sign.TextMuted },
		}, WorldTag.LipOf(accent), 150)
		pads[#pads + 1] = base
	end
	Mesh.tag(m, "arena_ring_" .. index, cf, { Primary = accent, Secondary = curbColor }, Mesh.Keep.Ring)
	return m, cf, pads
end

----------------------------------------------------------------------
-- Event board + trophy leaderboard
----------------------------------------------------------------------
local BOARD_W, BOARD_H = 15, 10
local LEADER_W, LEADER_H = 15, 12.5

-- a free-standing stone frame for a sign panel of w x h studs; returns the model and the panel part (Front face = sign)
local function boardFrame(parent, name, cf, w, h)
	local m = newModel(parent, name)
	local base = 2.2 -- panel bottom over the ground
	-- Phase 5: a Slate step + plinths, round Marble columns with brass caps and torches, a Marble lintel with a brass
	-- trim, a Slate back; the crest (a crimson shield with crossed swords) on top
	Art.part(m, "Step", cf * CFrame.new(0, 0.3, 0.6), Vector3.new(w + 4, 0.6, 4.2), "Slate", { Collide = true })
	for _, sx in ipairs({ -1, 1 }) do
		local foot = cf * CFrame.new(sx * (w / 2 + 0.9), 0.6, 0.6)
		Art.part(m, "PostPlinth", foot * CFrame.new(0, 0.6, 0), Vector3.new(2.2, 1.2, 2.4), "SlateDark", { Collide = true, Shadow = false })
		Art.cyl(m, "Post", foot * CFrame.new(0, 1.2, 0), base + h - 1.2, 1.6, "Marble", { Collide = true })
		Art.part(m, "PostCap", cf * CFrame.new(sx * (w / 2 + 0.9), base + h + 1.85, 0.6), Vector3.new(2.2, 0.5, 2.4), "Brass", { Shadow = false })
		Art.part(m, "Flame", cf * CFrame.new(sx * (w / 2 + 0.9), base + h + 2.6, 0.6) * CFrame.Angles(0, rad(45), 0), Vector3.new(0.9, 1, 0.9), C.Gold, { Material = MAT.Neon, Shadow = false })
	end
	Art.part(m, "Lintel", cf * CFrame.new(0, base + h + 0.9, 0.6), Vector3.new(w + 2.6, 1.4, 2), "Marble", { Collide = true })
	Art.part(m, "LintelTrim", cf * CFrame.new(0, base + h + 0.2, -0.45), Vector3.new(w + 1.6, 0.3, 0.2), "Brass", { Shadow = false })
	Art.part(m, "Back", cf * CFrame.new(0, base + h / 2, 0.85), Vector3.new(w + 0.4, h + 0.4, 0.8), "Slate", { Collide = true })
	local panel = Art.part(m, "Panel", cf * CFrame.new(0, base + h / 2, 0.25), Vector3.new(w, h, 0.4), "SlateDark", { Collide = true, Shadow = false })
	-- crest: a crimson shield in a brass rim with crossed swords on the lintel
	Art.part(m, "Crest", cf * CFrame.new(0, base + h + 2.4, 0.3), Vector3.new(2.6, 2.2, 0.6), C.Crimson, { Material = MAT.Fabric, Shadow = false })
	Art.part(m, "CrestRim", cf * CFrame.new(0, base + h + 2.4, 0.5), Vector3.new(3.1, 2.7, 0.4), "Brass", { Shadow = false })
	for _, sgn in ipairs({ -1, 1 }) do
		Art.part(m, "Sword", cf * CFrame.new(0, base + h + 2.6, -0.1) * CFrame.Angles(0, 0, rad(sgn * 40)), Vector3.new(0.35, 3.6, 0.2), "Steel", { Shadow = false })
	end
	Mesh.tag(m, (name == "EventBoard") and "arena_board_event" or "arena_board_leader", cf, nil, Mesh.Keep.Board)
	return m, panel
end

local function buildEventBoard(parent, cf)
	local m, panel = boardFrame(parent, "EventBoard", cf, BOARD_W, BOARD_H)
	local gui = surfaceGui(panel, Enum.NormalId.Front)
	gui.Name = "BoardGui"
	-- (kit-b world signs, lane C) THE GATES board's stone card with the arena's red lip, the lines in the kit's ink
	local p = signPanel(gui, TAG.Lip)
	local labels = {}
	labels.Header = signText(p, "Header", "ARENA EVENTS", "Title", 60, C.TextGold, 0.04, 0.03, 0.92, 0.15)
	signRule(p, 0.185)
	labels.Next = signText(p, "NextLabel", "NEXT EVENT", "Heading", 34, C.TextDim, 0.04, 0.2, 0.92, 0.1)
	labels.Boss = signText(p, "BossLabel", "Boss Raid", "Title", 46, C.Text, 0.04, 0.31, 0.92, 0.12)
	labels.Countdown = signText(p, "CountdownLabel", "--:--", "Display", 100, C.Text, 0.04, 0.44, 0.92, 0.27)
	labels.Status = signText(p, "StatusLabel", "", "Body", 30, C.Text, 0.04, 0.72, 0.92, 0.11)
	-- Double Rewards: a small square gold block (WorldTag.Tint: a light gold face, the gold lip, the ink brown)
	local pill = plainFrame(p, "DoublePill", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.845, 0),
		Size = UDim2.new(0.62, 0, 0.11, 0),
		Visible = false,
		ZIndex = 2,
	})
	WorldTag.Block(pill, Sign.Gold, Sign.Gold, Sign.Wood, 3, 5)
	WorldTag.Tint(pill, Sign.Gold)
	labels.Double = signText(pill, "DoubleLabel", "", "Heading", 30, C.Text, 0, 0, 1, 1)
	labels.Double.Size = UDim2.new(1, 0, 1, -5) -- over the lip
	labels.Double.ZIndex = 3
	labels.DoublePill = pill
	-- the live boss's HP bar (in the pill's slot while a raid runs): the board reads at a glance from the forum. A sunk
	-- stone well (the kit's Well, its wood edge), the fill a flat block of the boss's element colour
	local track = plainFrame(p, "RaidHpBar", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.855, 0),
		Size = UDim2.new(0.8, 0, 0.085, 0),
		Visible = false,
		ClipsDescendants = true,
		ZIndex = 2,
	})
	WorldTag.Block(track, Sign.Well, Sign.WellEdge, Sign.Wood, 3, 4)
	labels.RaidFill = plainFrame(track, "Fill", {
		Size = UDim2.new(1, 0, 1, -4), -- (over the well's lip)
		BackgroundColor3 = C.Crimson,
		BackgroundTransparency = 0,
		ZIndex = 3,
	})
	labels.RaidBar = track
	-- a line per running tier fight while the boss waits (the countdown shrinks to make room; at most 3: the fourth would have the floor)
	labels.Fights = {}
	for i = 1, 3 do
		labels.Fights[i] = signText(p, "FightLine" .. i, "", "Body", 30, C.Text, 0.04, 0.6 + (i - 1) * 0.08, 0.92, 0.08)
	end
	makePrompt(panel, "BoardPrompt", "Events", "Event Board", "Arena", { OpenPanelTab = "Events" })
	return { Model = m, Gui = gui, Panel = panel, Labels = labels }
end

local function buildLeaderboard(parent, cf)
	local m, panel = boardFrame(parent, "Leaderboard", cf, LEADER_W, LEADER_H)
	local gui = surfaceGui(panel, Enum.NormalId.Front)
	gui.Name = "LeaderGui"
	-- (kit-b world signs, lane C) THE GATES board's stone card with the trophy gold lip; the rows flat stripes on the
	-- stone (every other one a half StoneLip tint), the top three ranks in small square blocks tinted gold / iron / bronze
	local p = signPanel(gui, Sign.Gold)
	signText(p, "Header", "TROPHY LEADERS", "Title", 56, C.TextGold, 0.04, 0.025, 0.92, 0.11)
	signRule(p, 0.137)
	local rows = {}
	local top, rowH = 0.15, 0.073
	local medals = { Sign.Gold, Sign.Iron, Sign.Post }
	for i = 1, 10 do
		local row = plainFrame(p, "Row" .. i, {
			Position = UDim2.new(0.03, 0, top + (i - 1) * rowH, 0),
			Size = UDim2.new(0.94, 0, rowH * 0.92, 0),
			BackgroundColor3 = Sign.StoneLip,
			BackgroundTransparency = (i % 2 == 0) and 0.5 or 1,
			Visible = false,
			ZIndex = 2,
		})
		local rank
		if medals[i] then
			local medal = plainFrame(row, "RankBlock", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0.012, 0, 0.5, 0),
				Size = UDim2.fromOffset(40, 36),
				ZIndex = 3,
			})
			WorldTag.Block(medal, medals[i], medals[i], Sign.Wood, 2, 3)
			rank = WorldTag.Text(medal, "Rank", tostring(i), "Display", 32, Sign.Text, {
				Size = UDim2.new(1, 0, 1, -3), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4,
			})
			WorldTag.Tint(medal, medals[i])
		else
			rank = signText(row, "Rank", tostring(i), "Display", 32, C.TextDim, 0.01, 0, 0.1, 1)
			rank.ZIndex = 3
		end
		local name = signText(row, "PlayerName", "", "Heading", 32, C.Text, 0.12, 0, 0.6, 1, Enum.TextXAlignment.Left)
		local trophies = signText(row, "Trophies", "", "Display", 32, C.TextGold, 0.72, 0, 0.27, 1, Enum.TextXAlignment.Right)
		name.ZIndex, trophies.ZIndex = 3, 3
		PixelIcon.Lead(trophies, "trophy", { After = true }) -- (kit-b U7b) the trophy after the count, drawn
		rows[i] = { Frame = row, Rank = rank, Name = name, Trophies = trophies }
	end
	local empty = signText(p, "EmptyLabel", "No champions yet!", "Heading", 36, C.Text, 0.04, 0.42, 0.92, 0.1)
	local footer = signText(p, "Footer", "Win duels to earn trophies", "Body", 30, C.TextDim, 0.04, 0.895, 0.92, 0.08)
	makePrompt(panel, "BoardPrompt", "Leaders", "Trophy Leaders", "Arena", { OpenPanelTab = "Leaderboard" })
	return { Model = m, Gui = gui, Panel = panel, Rows = rows, Empty = empty, Footer = footer }
end

local function bossName(bossId)
	local bc = battleCatalog()
	local boss = bc and type(bc.Bosses) == "table" and bc.Bosses[bossId]
	if type(boss) == "table" and type(boss.Name) == "string" then
		return boss.Name, boss.Element
	end
	if type(bossId) == "string" and bossId ~= "" then
		local words = {}
		for w in bossId:gmatch("[^_]+") do
			words[#words + 1] = w:sub(1, 1):upper() .. w:sub(2)
		end
		return table.concat(words, " "), nil
	end
	return "Boss Raid", nil
end

local function elementColorById(id)
	for _, e in ipairs(ELEMENTS) do
		if e.Id == id then
			return e.Color
		end
	end
	return nil
end

-- GetRaidStatus().Fights -> the board's lines, in tier order: "Mid: 3 fighting, HP 50%"
local function raidFightLines(fights)
	local bc = battleCatalog()
	local lines = {}
	for _, tierId in ipairs(bc and type(bc.RaidTierOrder) == "table" and bc.RaidTierOrder or {}) do
		local fight = fights[tierId]
		if type(fight) == "table" then
			local hp, maxHp = tonumber(fight.Hp) or 0, tonumber(fight.MaxHp) or 0
			local pct = maxHp > 0 and floor(100 * max(0, hp) / maxHp + 0.5) or 0
			lines[#lines + 1] = string.format("%s: %d fighting, HP %d%%", tierId, floor(tonumber(fight.Players) or 0), pct)
		end
	end
	return lines
end

-- the label's width in px from its fractions of the board canvas (SurfaceGuis lay out on the client only)
local function setLabel(label, text, px, color)
	if not label then
		return
	end
	local width = panelPx(BOARD_W) * label.Size.X.Scale
	local face = Sign.Stone
	if label.Parent and label.Parent.Name == "DoublePill" then
		width = panelPx(BOARD_W) * 0.62 * label.Size.X.Scale
		face = label.Parent.BackgroundColor3
	end
	label.Text = fitText(text, px, width - 4)
	if color then
		label.TextColor3 = inkOf(color, face) -- (kit-b world signs, lane C) ink on the stone: the colour kept readable
	end
end

-- Draws the event board from S.boardState (seconds are counted down from the time the state arrived).
local function drawBoard()
	local b = S.board
	if not b then
		return
	end
	local L = b.Labels
	local st = S.boardState
	local now = os.clock()
	local lines = st and st.RaidWaiting and st.RaidLines or {}
	if st and st.RaidActive then
		setLabel(L.Next, "BOSS RAID LIVE!", 34, C.Gold)
		local name, element = bossName(st.RaidBoss)
		setLabel(L.Boss, st.RaidTier and (name .. " - " .. tostring(st.RaidTier)) or name, 46, elementColorById(element) or C.Text)
		setLabel(L.Countdown, clockText((st.RaidEndsAt or now) - now), 100, C.Text)
		local hpText = ""
		if tonumber(st.RaidHp) and tonumber(st.RaidMaxHp) and st.RaidMaxHp > 0 then
			hpText = string.format("HP %d%%", floor(100 * max(0, st.RaidHp) / st.RaidMaxHp + 0.5))
		end
		local players = tonumber(st.RaidPlayers) or 0
		setLabel(L.Status, hpText .. (hpText ~= "" and "  " .. GLYPH.Dot .. "  " or "") .. players .. (players == 1 and " fighter" or " fighters"), 30, C.Text)
	elseif st and st.RaidWaiting then
		local name, element = bossName(st.RaidBoss)
		setLabel(L.Next, name .. " waits at the gate", 34, elementColorById(element) or C.Text)
		setLabel(L.Boss, "Next boss in", 46, C.Text)
		setLabel(L.Countdown, st.NextBossAt and clockText(st.NextBossAt - now) or "--:--", 100, C.Text)
		setLabel(L.Status, "Walk through the gate to fight", 30, C.Text)
	elseif st and st.NextKind then
		if st.NextKind == "DoubleRewards" then
			setLabel(L.Next, "NEXT: DOUBLE REWARDS", 34, C.TextDim)
			setLabel(L.Boss, "x2 Tokens + XP", 46, C.Gold)
		else
			setLabel(L.Next, "NEXT BOSS", 34, C.TextDim)
			local name, element = bossName(st.NextBoss)
			setLabel(L.Boss, name, 46, elementColorById(element) or C.Text)
		end
		setLabel(L.Countdown, clockText((st.NextAt or now) - now), 100, C.Text)
		setLabel(L.Status, "Walk through the gate to fight", 30, C.Text)
	else
		setLabel(L.Next, "BOSS RAIDS", 34, C.TextDim)
		setLabel(L.Boss, "A boss waits at the gate", 46, C.Text)
		setLabel(L.Countdown, "--:--", 100, C.TextDim)
		setLabel(L.Status, "Walk through the gate to fight", 30, C.Text)
	end
	-- the fight lines take the status's slot and the lower half of the countdown's
	L.Status.Visible = #lines == 0
	L.Countdown.Size = UDim2.new(0.92, 0, #lines > 0 and 0.15 or 0.27, 0)
	L.Countdown.TextSize = #lines > 0 and 64 or 100
	for i, label in ipairs(L.Fights) do
		setLabel(label, lines[i] or "", 30, C.Text)
	end
	local doubleOn = st and st.DoubleActive and (st.DoubleAt or 0) > now
	-- the HP bar takes the pill's slot while a raid runs, unless Double Rewards needs it (the HP % stays in the text)
	local raidBar = not doubleOn and st and st.RaidActive and tonumber(st.RaidHp) and tonumber(st.RaidMaxHp) and st.RaidMaxHp > 0
	if L.RaidBar then
		L.RaidBar.Visible = raidBar and true or false
		if raidBar then
			local f = max(0, min(1, st.RaidHp / st.RaidMaxHp))
			L.RaidFill.Size = UDim2.new(f, 0, 1, -4)
			local _, element = bossName(st.RaidBoss)
			L.RaidFill.BackgroundColor3 = elementColorById(element) or C.Crimson
		end
	end
	-- (the boss's lines fill the board while it waits: the pill says when the next Double Rewards comes too)
	local doubleNext = not doubleOn and st and st.RaidWaiting and st.NextKind == "DoubleRewards"
	L.DoublePill.Visible = (doubleOn or doubleNext) and true or false
	if doubleOn then
		setLabel(L.Double, "x2 REWARDS  " .. clockText(st.DoubleAt - now), 30, C.Text)
	elseif doubleNext then
		setLabel(L.Double, "x2 REWARDS IN " .. clockText((st.NextAt or now) - now), 30, C.Text)
	else
		L.Double.Text = ""
	end
end

local function drawLeaders(list)
	local lb = S.leaders
	if not lb then
		return
	end
	local shown = 0
	for i = 1, 10 do
		local row = lb.Rows[i]
		local e = type(list) == "table" and list[i] or nil
		if type(e) == "table" and (type(e.Name) == "string" or type(e.UserId) == "number") then
			shown = shown + 1
			row.Frame.Visible = true
			local nameW = panelPx(LEADER_W) * 0.94 * 0.6
			row.Name.Text = fitText(tostring(e.Name or ("Player " .. tostring(e.UserId))), 32, nameW - 6)
			local t = max(0, floor(tonumber(e.Trophies) or 0))
			row.Trophies.Text = commas(t)
		else
			row.Frame.Visible = false
			row.Name.Text = ""
			row.Trophies.Text = ""
		end
	end
	lb.Empty.Visible = shown == 0
end

-- The trophies of the players in this server (when EventService sends nothing): DataService.GetBattle / GetProfile.
local function selfLeaders()
	local ds = dataService()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local trophies = nil
		if ds then
			if type(ds.GetBattle) == "function" then
				local ok, battle = pcall(ds.GetBattle, player)
				if ok and type(battle) == "table" then
					trophies = tonumber(battle.Trophies)
				end
			end
			if trophies == nil and type(ds.GetProfile) == "function" then
				local ok, prof = pcall(ds.GetProfile, player)
				if ok and type(prof) == "table" and type(prof.Battle) == "table" then
					trophies = tonumber(prof.Battle.Trophies)
				end
			end
		end
		if trophies and trophies > 0 then
			list[#list + 1] = { UserId = player.UserId, Name = player.DisplayName ~= "" and player.DisplayName or player.Name, Trophies = trophies }
		end
	end
	table.sort(list, function(a, b)
		if a.Trophies ~= b.Trophies then
			return a.Trophies > b.Trophies
		end
		return tostring(a.Name) < tostring(b.Name)
	end)
	while #list > 10 do
		table.remove(list)
	end
	return list
end

-- EventService: draws an ArenaState table on the boards (see the header).
function ArenaBuilder.ApplyArenaState(state)
	if type(state) ~= "table" then
		return false
	end
	S.external = os.clock()
	local now = os.clock()
	local st = {}
	local nxt = state.Next
	if type(nxt) == "table" and type(nxt.Kind) == "string" then
		st.NextKind = nxt.Kind
		st.NextBoss = nxt.BossId
		st.NextAt = now + max(0, tonumber(nxt.StartsIn) or 0)
	end
	local raid = state.Raid
	if type(raid) == "table" then
		local fights = type(raid.Fights) == "table" and raid.Fights or {}
		local floorFight = raid.Active and raid.FloorTier ~= nil and fights[raid.FloorTier]
		if type(floorFight) == "table" then
			st.RaidActive = true
			st.RaidBoss = raid.BossId
			st.RaidTier = raid.FloorTier
			st.RaidHp = tonumber(floorFight.Hp)
			st.RaidMaxHp = tonumber(floorFight.MaxHp)
			st.RaidPlayers = tonumber(floorFight.Players) or 0
			st.RaidEndsAt = now + max(0, tonumber(floorFight.EndsIn) or 0)
		elseif type(raid.BossId) == "string" then
			st.RaidWaiting = true
			st.RaidBoss = raid.BossId
			st.NextBossAt = tonumber(raid.NextBossIn) and now + max(0, tonumber(raid.NextBossIn)) or nil
			st.RaidLines = raidFightLines(fights)
		end
	end
	local double = state.Double
	if type(double) == "table" and double.Active then
		st.DoubleActive = true
		st.DoubleAt = now + max(0, tonumber(double.EndsIn) or 0)
	end
	S.boardState = st
	local ok, err = pcall(drawBoard)
	if not ok then
		warn("[ArenaBuilder] event board: " .. tostring(err))
	end
	if type(state.Leaderboard) == "table" then
		local okL, errL = pcall(drawLeaders, state.Leaderboard)
		if not okL then
			warn("[ArenaBuilder] leaderboard: " .. tostring(errL))
		end
	end
	return true
end

local function startBoardTicker()
	if S.tickRunning then
		return
	end
	S.tickRunning = true
	task.spawn(function()
		while S.model and S.model.Parent do
			task.wait(1)
			pcall(drawBoard)
			local now = os.clock()
			local silent = not S.external or now - S.external > BOARD_SILENCE
			if silent then
				if S.boardState and S.external then
					S.boardState = nil -- EventService went quiet: back to the schedule
				end
				if not S.lastFallback or now - S.lastFallback >= FALLBACK_REFRESH then
					S.lastFallback = now
					pcall(function()
						drawLeaders(selfLeaders())
					end)
				end
			end
		end
		S.tickRunning = false
	end)
end

----------------------------------------------------------------------
-- Forum decor: avenue torches, the trophy statue, banners, planters
----------------------------------------------------------------------
local torchTemplate = nil
local function torch()
	if torchTemplate then
		return torchTemplate
	end
	local m = newModel(nil, "Torch")
	Art.part(m, "TorchBase", CFrame.new(0, 0.4, 0), Vector3.new(1.8, 0.8, 1.8), "Slate", { Collide = true, Shadow = false })
	Art.cyl(m, "TorchPole", CFrame.new(0, 0.7, 0), 4.4, 0.6, "Iron", { Collide = true, Shadow = false })
	Art.part(m, "TorchBowl", CFrame.new(0, 5.3, 0), Vector3.new(1.6, 0.5, 1.6), "Brass", { Shadow = false })
	Art.part(m, "Flame", CFrame.new(0, 6.05, 0) * CFrame.Angles(0, rad(45), 0), Vector3.new(0.9, 1.1, 0.9), C.Gold, { Material = MAT.Neon, Shadow = false })
	torchTemplate = m
	return m
end

local function buildTrophy(parent, cf)
	local m = newModel(parent, "TrophyStatue")
	Art.part(m, "Plinth", cf * CFrame.new(0, 1.25, 0), Vector3.new(7, 2.5, 7), "Marble", { Collide = true })
	Art.part(m, "PlinthTrim", cf * CFrame.new(0, 2.6, 0), Vector3.new(7.6, 0.4, 7.6), "Brass", { Collide = true, Shadow = false })
	Art.part(m, "PlinthBase", cf * CFrame.new(0, 0.25, 0), Vector3.new(8.4, 0.5, 8.4), "Slate", { Collide = true, Shadow = false })
	local g = Voxel.NewGrid(20)
	-- a big gold cup (0.5-stud voxels): square foot, stem with a knot, two handles, a hollow bowl with a rim, a gem
	Voxel.Shape(g, { Kind = "RoundBox", Center = { 0, 1, 0 }, Size = { 10, 2, 10 }, Round = 1, Key = "Base" })
	Voxel.Shape(g, { Kind = "RoundBox", Center = { 0, 2.5, 0 }, Size = { 7, 1, 7 }, Round = 1, Key = "Gold" })
	Voxel.Shape(g, { Kind = "Capsule", A = { 0, 3, 0 }, B = { 0, 7.5, 0 }, Radius = 1.2, RadiusB = 0.9, Key = "Gold" })
	Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 0, 6, 0 }, Radius = { 1.8, 0.9, 1.8 }, Key = "Gold" })
	for _, s in ipairs({ -1, 1 }) do
		Voxel.Shape(g, { Kind = "Torus", Center = { s * 5.6, 11.5, 0 }, Radius = 2.2, Thickness = 0.65, Rotation = CFrame.Angles(math.pi / 2, 0, 0), Key = "Gold" })
	end
	Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 0, 12, 0 }, Radius = { 5.6, 5.2, 5.6 }, Key = "Gold" })
	Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 0, 13, 0 }, Radius = { 4.6, 4.6, 4.6 }, Op = "Carve" })
	Voxel.Shape(g, { Kind = "Box", Center = { 0, 18.5, 0 }, Size = { 20, 8, 20 }, Op = "Carve" })
	Voxel.Shape(g, { Kind = "Torus", Center = { 0, 14.2, 0 }, Radius = 5.2, Thickness = 0.7, Key = "Rim" })
	Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 0, 11, -5.4 }, Radius = { 1.2, 1.2, 0.6 }, Key = "Gem" })
	Voxel.Shade(g, { Only = { Gold = true, Rim = true }, Smooth = 1, Seed = 2 })
	local cup = VX.Build(g, {
		V = 0.5,
		Pal = {
			Base = { Color = Art.P.SlateDark, Material = MAT.Slate },
			Gold = { Color = Art.P.Gold, Material = MAT.Metal },
			Rim = { Color = rgb(250, 218, 130), Material = MAT.Metal },
			Gem = { Color = C.Crimson, Material = MAT.Neon },
		},
		Name = "Trophy",
		CF = cf * CFrame.new(0, 2.8, 0),
		Collide = false,
		MaxParts = 36,
	})
	if cup then
		cup.Parent = m
	end
	local star = Art.part(m, "TrophyStar", cf * CFrame.new(0, 2.8 + 8.8, 0) * CFrame.Angles(0, 0, rad(45)), Vector3.new(1.4, 1.4, 0.5), C.Gold, { Material = MAT.Neon, Shadow = false })
	emitter(star, { Rate = 3, Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(0.5, 1.2), SpreadAngle = Vector2.new(180, 180) })
	return m
end

local function bannerPole(parent, cf, color)
	local m = newModel(parent, "BannerPole")
	Art.part(m, "PoleBase", cf * CFrame.new(0, 0.5, 0), Vector3.new(1.6, 1, 1.6), "Slate", { Collide = true, Shadow = false })
	Art.cyl(m, "Pole", cf * CFrame.new(0, 0.5, 0), 13, 0.6, "Wood", { Collide = true })
	Art.part(m, "PoleTop", cf * CFrame.new(0, 13.8, 0), Vector3.new(1, 1, 1), "Gold", { Shadow = false })
	Art.part(m, "CrossBar", cf * CFrame.new(1.9, 12.6, 0), Vector3.new(4.2, 0.35, 0.35), "Iron", { Shadow = false })
	Art.part(m, "Banner", cf * CFrame.new(1.9, 9.6, 0), Vector3.new(3.4, 5.6, 0.2), Art.tone(color, 0.44, 0.45, 0.8), { Material = MAT.Fabric, Shadow = false })
	Art.part(m, "BannerTrim", cf * CFrame.new(1.9, 12.25, 0), Vector3.new(3.6, 0.4, 0.26), "Brass", { Shadow = false })
	Art.part(m, "BannerMark", cf * CFrame.new(1.9, 9.9, -0.05) * CFrame.Angles(0, 0, rad(45)), Vector3.new(1.3, 1.3, 0.22), "Gold", { Shadow = false })
	Art.tag(m, "Detail")
	return m
end

local planterTemplate = nil
local function planter()
	if planterTemplate then
		return planterTemplate
	end
	local g = Voxel.NewGrid(1)
	-- a 14 x 6 raised stone bed with grass, a hedge row and flowers in the element colours
	for x = -7, 6 do
		for z = -3, 2 do
			local edge = x == -7 or x == 6 or z == -3 or z == 2
			Voxel.Set(g, x, 0, z, edge and "Curb" or "Soil")
			if not edge then
				Voxel.Set(g, x, 1, z, "Grass")
				local h = hash3(x, 1, z, 11)
				if z == 0 or z == -1 then
					if x % 3 ~= 0 then
						Voxel.Set(g, x, 2, z, "Hedge")
					end
				elseif h < 0.55 then
					Voxel.Set(g, x, 2, z, "Fl" .. (floor(h * 8) % 8 + 1))
				end
			else
				Voxel.Set(g, x, 1, z, "CurbTop")
			end
		end
	end
	local pal = {
		Curb = { Color = Art.P.Brick, Material = MAT.Brick },
		CurbTop = { Color = Art.P.Marble, Material = MAT.Marble },
		Soil = { Color = Art.P.Soil, Material = MAT.Sand },
		Grass = { Color = Art.P.Lawn, Material = MAT.Grass },
		Hedge = { Color = Art.P.Hedge, Material = MAT.LeafyGrass },
	}
	for e = 1, 8 do
		pal["Fl" .. e] = elementColor(e):Lerp(rgb(255, 255, 255), 0.15)
	end
	planterTemplate = VX.Build(g, { V = 1, Pal = pal, Name = "Planter", CF = CFrame.new(0, 0.5 - 0.2, 0), Collide = true, MaxParts = 22 })
	return planterTemplate
end

local function buildForumDecor(parent, A)
	local m = newModel(parent, "ForumDecor")
	-- torches along the avenue, in the element colours, and between them hedge boxes (a detail every ~11 studs)
	local t = 0
	for _, z in ipairs({ -186, -164, -142 }) do
		for _, sx in ipairs({ -1, 1 }) do
			t = t + 1
			local tm = place(torch(), A * CFrame.new(sx * 12.6, -0.2, z), m, "AvenueTorch")
			recolor(tm, "Flame", flameColor(elementColor(t)))
			Art.tag(tm, "Detail")
			Mesh.tag(tm, "arena_torch", A * CFrame.new(sx * 12.6, -0.2, z), nil, Mesh.Keep.Flame)
			local flame = tm:FindFirstChild("Flame")
			if flame and z == -164 then
				pointLight(flame, Art.Light, 1.2, 16)
			end
		end
	end
	for i, z in ipairs({ -175, -153 }) do
		for _, sx in ipairs({ -1, 1 }) do
			local hcf = A * CFrame.new(sx * 13, -0.2, z) * CFrame.Angles(0, pi / 2, 0)
			Mesh.tag(Art.hedgeBox(m, hcf, 5, i * 7 + sx), "arena_hedge", hcf)
		end
	end
	-- banner poles at the arrival
	for _, bcf in ipairs({ A * CFrame.new(-18, -0.2, ISL.FrontZ + 10) * CFrame.Angles(0, pi, 0), A * CFrame.new(18, -0.2, ISL.FrontZ + 10) }) do
		Mesh.tag(bannerPole(m, bcf, C.Crimson), "arena_bannerpole", bcf)
	end
	-- planters between the rings and the colosseum
	for _, p in ipairs({ { -60, -102, 0 }, { 60, -102, 0 } }) do
		local pcf = A * CFrame.new(p[1], 0, p[2]) * CFrame.Angles(0, p[3], 0)
		Mesh.tag(Art.tag(place(planter(), pcf, m, "Planter"), "Detail"), "arena_planter", pcf)
	end
	-- trees on the lawns (the front corners, beside the stands) and lanterns along the promenade (every ~24 studs,
	-- alternating sides of a bench-free walk: a detail every ~12 studs along each side)
	local trees = { { -84, -100, 1.1 }, { 84, -100, 1.0 }, { -92, -66, 0.95 }, { 92, -66, 1.05 }, { -84, -190, 0.85 }, { 84, -190, 0.9 } }
	for i, tr in ipairs(trees) do
		Mesh.tag(Art.tree(m, A * CFrame.new(tr[1], -0.2, tr[2]), tr[3], i), "arena_tree", A * CFrame.new(tr[1], -0.2, tr[2]), nil, nil, tr[3])
	end
	local lit = 0
	for _, sx in ipairs({ -1, 1 }) do
		for i, z in ipairs({ -168, -144, -120, -84, -48 }) do
			lit = lit + 1
			Mesh.tag(Art.lantern(m, A * CFrame.new(sx * (ISL.HalfW - 4.6), -0.15, z), i % 2 == 1), "arena_lantern", A * CFrame.new(sx * (ISL.HalfW - 4.6), -0.15, z), nil, Mesh.Keep.Lantern)
		end
	end
	for _, x in ipairs({ -66, -40, 40, 66 }) do
		Mesh.tag(Art.lantern(m, A * CFrame.new(x, -0.15, ISL.FrontZ + 4.6), abs(x) == 40), "arena_lantern", A * CFrame.new(x, -0.15, ISL.FrontZ + 4.6), nil, Mesh.Keep.Lantern)
	end
	Mesh.tag(buildTrophy(m, A * CFrame.new(0, -0.2, -124)), "arena_trophy", A * CFrame.new(0, -0.2, -124), nil, Mesh.Keep.Trophy)
	return m
end

----------------------------------------------------------------------
-- Main gate sign
----------------------------------------------------------------------
local function buildGateSign(parent, A)
	local w, h = 11, 4.6
	local cf = A * CFrame.new(0, COL.WallH + 1.6, -(COL.WallOut + 1.5))
	local part = Art.part(parent, "GateSign", cf, Vector3.new(w, h, 0.6), "SlateDark", { Collide = true, Shadow = false })
	local frame = Art.part(parent, "GateSignFrame", cf * CFrame.new(0, 0, 0.35), Vector3.new(w + 0.8, h + 0.8, 0.4), "Brass", { Collide = true, Shadow = false })
	frame.CanQuery = false
	local gui = surfaceGui(part, Enum.NormalId.Front)
	-- (kit-b world signs, lane C) THE GATES board's stone card with the arena's red lip; the title in the kit's ink
	local p = signPanel(gui, TAG.Lip)
	-- (T0 review) 56 px: FredokaOne runs about 1.2 x as wide as the old LuckiestGuy, so BATTLE ARENA at 64 px (507 px + the
	-- outline) spilled past its 506 px box; at 56 px it is about 449 px with the outline, still 1.12 stud tall
	signText(p, "Title", "BATTLE ARENA", "Title", 56, C.TextGold, 0.04, 0.08, 0.92, 0.48)
	signText(p, "Subtitle", "Duels and boss raids", "Heading", 30, C.TextDim, 0.04, 0.6, 0.92, 0.3)
	-- the main gate's own prompt: the arena panel (raids, duels, the queue)
	local anchor = anchorPart(parent, "GatePromptAnchor", A * CFrame.new(0, 3, -(COL.WallOut + 2)), Vector3.new(1, 1, 1))
	makePrompt(anchor, "ArenaPrompt", "Arena", "Battle Arena", "Arena", { OpenPanelTab = "Raid" })
	return part
end

----------------------------------------------------------------------
-- The bridge (stone, torches, an entrance arch at the street) from the lobby's dock to the forum
----------------------------------------------------------------------
local function archSign(part, face, title, sub)
	local gui = surfaceGui(part, face)
	local p = signPanel(gui, TAG.Lip) -- (kit-b world signs, lane C) the stone card, the arena's red lip
	signText(p, "Title", title, "Title", 62, C.TextGold, 0.04, 0.06, 0.92, 0.5)
	signText(p, "Subtitle", sub, "Heading", 30, C.TextDim, 0.04, 0.6, 0.92, 0.32)
	return gui
end

local function buildBridge(parent, A, startZ, endZ)
	local m = newModel(parent, "ArenaBridge")
	local len = endZ - startZ -- island-local z grows towards the island
	local mid = (startZ + endZ) / 2
	local hw = BRIDGE_W / 2
	-- Phase 5 (6.4): a stone bridge: Cobblestone deck slabs (~7.5 long, +-0.05 alternation, jittered) between Slate edge
	-- beams, the crimson Fabric runner, Brick parapets with Marble copings between Slate piers (one every ~15 studs:
	-- the walkway's detail rhythm with the deck joints), a torch on every fourth pier
	local slabs = max(4, floor(len / 7.5 + 0.5))
	local sl = len / slabs
	for i = 1, slabs do
		local z = startZ + (i - 0.5) * sl
		Art.part(m, "Deck", A * CFrame.new(0, -0.3 - 0.5 + (i % 2) * 0.05, z), Vector3.new(BRIDGE_W - 1.6, 1, sl), (i % 3 == 0) and "CobbleLight" or "Cobble", { Collide = true, Shadow = false, Jitter = i * 17 })
	end
	for _, sx in ipairs({ -1, 1 }) do
		Art.part(m, "DeckEdge", A * CFrame.new(sx * (hw - 0.4), -0.3 - 0.6, mid), Vector3.new(0.8, 1.2, len), "Slate", { Collide = true, Shadow = false })
	end
	Art.part(m, "Runner", A * CFrame.new(0, -0.3 + 0.12, mid), Vector3.new(3.6, 0.1, len - 1), "Carpet", { Collide = true, Shadow = false })
	Art.part(m, "Underside", A * CFrame.new(0, -1.8, mid), Vector3.new(BRIDGE_W - 2, 1, len), "SlateDark", { Shadow = false })
	-- piers every ~11 studs (gaps at both ends: the street and the forum), parapets between them
	local posts = {}
	local p0, p1 = startZ + 6, endZ - 4
	local nPosts = max(2, floor((p1 - p0) / 15 + 0.5) + 1)
	for i = 0, nPosts - 1 do
		posts[#posts + 1] = p0 + (p1 - p0) * i / (nPosts - 1)
	end
	for _, sx in ipairs({ -1, 1 }) do
		for i = 1, #posts - 1 do
			local a, b = posts[i] + 0.8, posts[i + 1] - 0.8
			if b > a then
				Art.part(m, "Parapet", A * CFrame.new(sx * (hw - 0.4), 0.4, (a + b) / 2), Vector3.new(0.8, 1.4, b - a), "Brick", { Collide = true })
				Art.part(m, "ParapetCap", A * CFrame.new(sx * (hw - 0.4), 1.25, (a + b) / 2), Vector3.new(1.1, 0.3, b - a + 0.2), "Marble", { Collide = true, Shadow = false })
			end
		end
		for i, z in ipairs(posts) do
			if i % 4 == 1 then
				local tm = place(torch(), A * CFrame.new(sx * (hw - 0.4), -0.3, z), m, "BridgeTorch")
				local e = (i + (sx > 0 and 4 or 0)) % 8 + 1
				recolor(tm, "Flame", flameColor(elementColor(e)))
				local flame = tm:FindFirstChild("Flame")
				if flame and i % 2 == 1 and sx < 0 then
					pointLight(flame, Art.Light, 1.2, 16)
				end
			else
				Art.part(m, "Pier", A * CFrame.new(sx * (hw - 0.4), 0.65, z), Vector3.new(1.5, 2.1, 1.5), "Slate", { Collide = true, Shadow = false })
			end
		end
	end
	-- the entrance arch over the bridge's foot, facing the street; its back says the way home (round Marble columns on
	-- Slate plinths, brass capitals with torches, a Marble lintel)
	local az = startZ + 3
	for _, sx in ipairs({ -1, 1 }) do
		local foot = A * CFrame.new(sx * (hw + 1.6), -0.3, az)
		Art.part(m, "ArchPillarBase", foot * CFrame.new(0, 0, 0), Vector3.new(2.8, 1.4, 2.8), "Slate", { Collide = true, Shadow = false })
		Art.part(m, "ArchPillarBand", foot * CFrame.new(0, 0.8, 0), Vector3.new(3, 0.25, 3), "MarbleShade", { Shadow = false })
		Art.cyl(m, "ArchPillar", foot * CFrame.new(0, 0.9, 0), 14.4, 2.1, "Marble", { Collide = true })
		Art.part(m, "ArchCap", A * CFrame.new(sx * (hw + 1.6), 15.5, az), Vector3.new(2.6, 0.6, 2.6), "Brass", { Shadow = false })
		local fl = Art.part(m, "Flame", A * CFrame.new(sx * (hw + 1.6), 16.4, az) * CFrame.Angles(0, rad(45), 0), Vector3.new(1, 1.2, 1), flameColor(C.Crimson), { Material = MAT.Neon, Shadow = false })
		emitter(fl, { Sprite = "Ember", Color = ColorSequence.new(rgb(255, 220, 160), C.Crimson), Rate = 3, Speed = NumberRange.new(1, 2), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(15, 15) })
	end
	Art.part(m, "ArchLintel", A * CFrame.new(0, 14.6, az), Vector3.new(BRIDGE_W + 6, 1.2, 2.4), "Marble", { Collide = true })
	local sign = Art.part(m, "ArchSign", A * CFrame.new(0, 11.5, az), Vector3.new(12, 4, 0.6), "SlateDark", { Collide = true, Shadow = false })
	Art.part(m, "ArchSignTrim", A * CFrame.new(0, 13.75, az), Vector3.new(12.6, 0.4, 0.9), "Brass", { Shadow = false })
	-- the arch's local frame: Front (-Z) faces the street (the lobby)
	archSign(sign, Enum.NormalId.Front, "BATTLE ARENA", "Duels " .. GLYPH.Dot .. " Boss Raids " .. GLYPH.Dot .. " Trophies")
	archSign(sign, Enum.NormalId.Back, "TO THE PLAZA", "Homes " .. GLYPH.Dot .. " Portals " .. GLYPH.Dot .. " Shop")
	-- puffs under the open stretch next to the island
	local puff = Art.shadeCloud(puffTemplate(1.3), CFrame.new(), 13)
	for _, z in ipairs({ endZ - 14, endZ - 34 }) do
		if z > startZ + 20 then
			Art.tag(place(puff, A * CFrame.new(0, -1.6, z), m, "BridgePuff"), "Exempt")
		end
	end
	Mesh.tag(m, "arena_bridge", A, nil, Mesh.Keep.Bridge)
	return m
end

----------------------------------------------------------------------
-- The Gate Court gates (Phase 5, 6.2): Portal_Ring and Portal_Arena via WorldStyle.BuildGate, parented to
-- LobbyInfo.GatesFolder; the forum's Return gate. ONE helper table keeps the main chunk under the 200-locals limit.
----------------------------------------------------------------------

-- Phase 4: the Champion Ring (Portal_Ring in the Gate Court, the ring pockets).
local Ring = {
	Color = rgb(250, 190, 56), -- champion gold (trim, crown)
	Accent = rgb(156, 96, 238), -- royal violet (glows, gems)
	PortalBudget = 120, -- Portal_Ring parts (6.2: every gate <= 120)
	PocketBudget = 250, -- Phase 5 art pass (stone deck + kerb): 10.3 counts up to 600 per pocket in the client total
	Title = "Champion Ring",
	Info = "Beat the champion, meet a stronger one",
	EmptyBoard = "No record yet: be the first!",
	PromptRange = 12,
	NameChars = 12, -- the record holder's name in the pill (longer names end in "...")
	TagWidth = 600, -- px: the pill "Best in this server: <12 letters> - Round 123" fits at PillSize
	PillSize = 22,
}

local Gates = {
	Budget = 120,
	ArenaTitle = "Battle Arena",
	ArenaInfo = "Duels and boss raids",
}

-- A Gate Court gate: WorldStyle.BuildGate (or a plain stand-in when WorldStyle is missing / throws) -> model, pad,
-- promptPart, the tag's pill label. spec = { Id, Title, Info, Color, Glyph, Pad, Pill, Scale (WorldStyle's gate only),
-- TagRange (studs, optional: the GateTag's MaxDistance; default the gate card range 55 = WorldStyle.TagRange;
-- 2026-11-13 owner: 55, was 45) }
function Gates.build(parent, site, spec)
	local model, pad, prompt = nil, nil, nil
	if WorldStyle and type(WorldStyle.BuildGate) == "function" then
		local ok, m, p, pp = pcall(WorldStyle.BuildGate, parent, site, {
			Id = spec.Id,
			Title = spec.Title,
			Info = spec.Info,
			Color = spec.Color,
			Glyph = spec.Glyph,
			Pad = spec.Pad,
			Pill = spec.Pill,
			Scale = spec.Scale,
			TagRange = spec.TagRange,
			Name = "Portal_" .. spec.Id,
		})
		if ok then
			model, pad, prompt = m, p, pp
		else
			warn("[ArenaBuilder] gate " .. spec.Id .. " failed: " .. tostring(m))
			local broken = parent:FindFirstChild("Portal_" .. spec.Id)
			if broken then
				broken:Destroy()
			end
		end
	end
	if not model then
		model = newModel(parent, "Portal_" .. spec.Id)
		model:SetAttribute("GateId", spec.Id)
		for _, sx in ipairs({ -1, 1 }) do
			box(model, "Column", site * CFrame.new(sx * 8.2, 8, 0), Vector3.new(2.4, 16, 2.4), C.StoneLight, { Collide = true })
		end
		model.PrimaryPart = box(model, "Lintel", site * CFrame.new(0, 17.4, 0), Vector3.new(21.4, 2.4, 3), C.Stone, { Collide = true })
		if spec.Pad then
			pad = box(model, "Pad", site * CFrame.new(0, 0.3, -14), Vector3.new(14, 0.6, 14), C.Stone, { Collide = true })
		else
			pad = box(model, "Step", site * CFrame.new(0, 0.15, -6), Vector3.new(10, 0.3, 6), C.Stone, { Collide = true })
		end
		prompt = box(model, "PromptAnchor", site * CFrame.new(0, 3, -2.2), Vector3.new(2, 2, 1), C.Stone, { Transparency = 1, Shadow = false })
		local anchor = anchorPart(model, "TagAnchor", site * CFrame.new(0, 27, 0))
		local gui = newTag(anchor, "GateTag", spec.TagWidth or 420, 150, 0, spec.TagRange or 55) -- 55: the gate card range (2026-11-13 owner: 55, was 45; first 120)
		-- (kit-b world signs, lane C) WorldStyle.BuildTag's look in one card: the stone face with the gate's colour on the
		-- lip, the title and info in the kit's ink, the status pill a small square block tinted in the gate's colour (its
		-- width measured for the longest status the services write into it: "Pill.Label", as WorldStyle's board)
		local fill = spec.Color
		if typeof(fill) ~= "Color3" then
			local key = ({ Green = "Grass", Blue = "Sky" })[fill] or fill
			fill = type(key) == "string" and typeof(Sign[key]) == "Color3" and Sign[key] or Sign.Gold
		end
		kitPlate(gui, {
			{ Name = "Title", Text = spec.Title, Role = "Heading", Px = 28, Colour = Sign.Text },
			{ Name = "Info", Text = spec.Info, Role = "Body", Px = 20, Colour = Sign.TextMuted },
			{ Name = "Pill", Label = "Label", Text = spec.Pill or "", Role = "Label", Px = 18, Pill = true, Fill = fill,
				Measure = { "Waiting for players...", "Full! Starting in 10" } },
		}, fill, 260)
	end
	local tag = model:FindFirstChild("GateTag", true)
	local pill = tag and tag:FindFirstChild("Pill", true)
	local label = pill and (pill:FindFirstChild("Label") or pill:FindFirstChild("PillLabel"))
	-- (look review r1, M5) WorldStyle's hanging gate board measures itself (BaseWidth) whenever a line changes: only the
	-- stand-in tag above takes the fixed TagWidth
	if spec.TagWidth and tag and tag:IsA("BillboardGui") and tag:GetAttribute("BaseWidth") == nil then
		tag.Size = UDim2.fromOffset(spec.TagWidth, tag.Size.Y.Offset)
	end
	return model, pad, prompt, label
end

-- A crowned pedestal (Portal_Ring's extras): a Slate plinth, a Marble post, a gold crown with violet Neon gems.
function Gates.crownPedestal(parent, cf)
	box(parent, "PedestalBase", cf * CFrame.new(0, 0.6, 0), Vector3.new(2.6, 1.2, 2.6), C.Stone, { Collide = true, Material = MAT.Slate })
	box(parent, "PedestalPost", cf * CFrame.new(0, 2.4, 0), Vector3.new(1.8, 2.4, 1.8), C.StoneLight, { Collide = true, Material = MAT.Marble })
	box(parent, "PedestalCap", cf * CFrame.new(0, 3.75, 0), Vector3.new(2.3, 0.3, 2.3), C.StoneLight, { Material = MAT.Marble })
	box(parent, "CrownBand", cf * CFrame.new(0, 4.3, 0), Vector3.new(1.9, 0.8, 1.9), Ring.Color, { Material = MAT.Metal, Shadow = false })
	for _, o in ipairs({ { -0.7, -0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 }, { 0.7, 0.7 } }) do
		box(parent, "CrownPoint", cf * CFrame.new(o[1], 5.05, o[2]), Vector3.new(0.45, 0.7, 0.45), Ring.Color, { Material = MAT.Metal, Shadow = false })
	end
	box(parent, "CrownGem", cf * CFrame.new(0, 4.3, -0.98), Vector3.new(0.5, 0.5, 0.12), Ring.Accent, { Material = MAT.Neon, Shadow = false })
end

-- A torch (Portal_Arena's extras): a Slate foot, a wooden post, an iron bowl and a warm Neon flame with a light.
function Gates.torch(parent, cf, flame)
	box(parent, "TorchFoot", cf * CFrame.new(0, 0.5, 0), Vector3.new(1.8, 1, 1.8), C.Stone, { Collide = true, Material = MAT.Slate })
	box(parent, "TorchPost", cf * CFrame.new(0, 3, 0), Vector3.new(0.7, 4, 0.7), C.Wood or C.StoneDark, { Collide = true, Material = MAT.Wood })
	box(parent, "TorchBowl", cf * CFrame.new(0, 5.25, 0), Vector3.new(1.5, 0.5, 1.5), C.Iron or C.StoneDark, { Material = MAT.Metal, Shadow = false })
	local f = box(parent, "TorchFlame", cf * CFrame.new(0, 5.95, 0), Vector3.new(0.8, 0.9, 0.8), flame, { Material = MAT.Neon, Shadow = false })
	f.CanCollide = false
	pointLight(f, rgb(255, 214, 170), 1.2, 12)
end

-- The gate site from the lobby (GateSites first; RingSite for Ring) or nil.
function Gates.site(lobbyInfo, id)
	local sites = type(lobbyInfo.GateSites) == "table" and lobbyInfo.GateSites or {}
	local site = sites[id]
	if typeof(site) ~= "CFrame" and id == "Ring" then
		site = lobbyInfo.RingSite
	end
	return typeof(site) == "CFrame" and site or nil
end

function Gates.folder(lobbyInfo, fallback)
	local f = lobbyInfo.GatesFolder
	if typeof(f) == "Instance" and f.Parent ~= nil then
		return f
	end
	return fallback
end

-- Portal_Arena (always built, 6.2): -> prompt part, the lobby landing (in front of the gate, looking at the plaza).
function Gates.buildArena(lobbyInfo, fallbackParent)
	local site = Gates.site(lobbyInfo, "Arena")
	if not site then
		return nil, nil
	end
	local parent = Gates.folder(lobbyInfo, fallbackParent)
	local model, _, prompt = Gates.build(parent, site, { Id = "Arena", Title = Gates.ArenaTitle, Info = Gates.ArenaInfo, Color = "Red", Glyph = "swords", Pad = false })
	for _, sx in ipairs({ -1, 1 }) do
		Gates.torch(model, site * CFrame.new(sx * 13.2, 0, -1.5), rgb(255, 150, 70))
	end
	local p = makePrompt(prompt, "ArenaPortalPrompt", "Travel", Gates.ArenaTitle)
	p.MaxActivationDistance = PROMPT_RANGE + 2
	S.gatePrompts[p] = true
	local n = countParts(model)
	if n > Gates.Budget then
		warn(string.format("[ArenaBuilder] Portal_Arena has %d parts (budget %d)", n, Gates.Budget))
	end
	local front = site.Position + site.LookVector * 10
	local landing = CFrame.lookAt(front + Vector3.new(0, 3, 0), front + site.LookVector * 20 + Vector3.new(0, 3, 0))
	return prompt, landing
end

-- The Return gate on the forum (always built): lands in front of Portal_Arena (ArenaInfo.LobbyCFrame). Bug batch 6 (the
-- owner: "too interupting, make it smaller and on the side"): 0.6 size on the lawn 30 studs beside the arrival (island x = -30:
-- on the right as you face the colosseum), out of the avenue and off the front promenade, its front turned to the avenue
-- beside the arrival star (where everyone lands)
function Gates.buildReturn(model, A)
	local rSite = CFrame.lookAt((A * CFrame.new(-30, 0, ISL.FrontZ + 12)).Position, (A * CFrame.new(0, 0, ISL.FrontZ + 30)).Position)
	-- TagRange 110: a documented exception to the 55-stud gate card range (2026-11-12; 2026-11-13 owner: 55, was 45): the
	-- forum's lone way home stands about 100 studs from the colosseum's main gate, so its card stays readable from there.
	-- Delete the field for 55.
	local gate, _, prompt = Gates.build(model, rSite, { Id = "Return", Title = "To the Plaza", Info = "Homes, gates, shop", Color = "Green", Glyph = "house", Pad = false, Scale = 0.6, TagRange = 110 })
	local p = makePrompt(prompt, "ArenaReturnPrompt", "Travel", "Plaza")
	p.MaxActivationDistance = PROMPT_RANGE + 2
	S.gatePrompts[p] = true
	return gate
end

-- The boss gate (boss raids, ArenaInfo.Gate): the BossGate segment's art is untouched (its portcullis just lets players through, see
-- segmentTemplate). Added here: the invisible walk-through (BattleService polls who stands in it) and the small pillar with the dare
-- prompt, beside it so that walking up to the prompt never takes anyone in. The prompt keeps the arena's PROMPT_RANGE: from
-- anywhere it shows, a dare is within BattleService's C.RAID_DARE_RANGE of the gate. Bug batch 6: the gate is the segment beside
-- the main gate (COL.BossK = 1; k = 8 gave today's frame exactly), its walk-through 13+ studs from the main gate's passage and
-- the pillar on its far side from it, so walking in and out of the colosseum never starts a raid.
function Gates.buildBoss(model, A)
	local m = newModel(model, "BossGateSite")
	-- the passage centre in the podium wall; -Z looks at the floor's centre
	local cf = A * CFrame.Angles(0, COL.BossK * STEP16, 0) * CFrame.new(0, 0, -(COL.FloorR - 2)) * CFrame.Angles(0, pi, 0)
	local size = Vector3.new(11, 8, 8)
	local zone = box(m, "RaidGate", cf * CFrame.new(0, size.Y / 2, 0), size, C.Crimson, { Transparency = 1, Shadow = false })
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	CollectionService:AddTag(zone, "NC_RaidGate")
	local side = (COL.BossK < 8) and 1 or -1 -- the pillar's side: away from the main gate
	local pillar = Art.part(m, "DarePillar", cf * CFrame.new(side * 8, 4, -2), Vector3.new(2, 8, 2), "Marble", { Collide = true })
	local prompt = makePrompt(pillar, "DarePrompt", "Dare a higher tier", "Boss gate", "Dare")
	-- the crest: the gold over the gate (the segment has more Gold, its banner on the outer wall stands higher)
	local crest, best = nil, math.huge
	local crestAt = (cf * CFrame.new(0, 6.5, 2)).Position
	local colosseum = model:FindFirstChild("Colosseum")
	local seg = colosseum and colosseum:FindFirstChild(string.format("Segment_%02d", COL.BossK), true)
	for _, d in ipairs(seg and seg:GetDescendants() or {}) do
		if d:IsA("BasePart") and d.Name == "Gold" and (d.Position - crestAt).Magnitude < best then
			crest, best = d, (d.Position - crestAt).Magnitude
		end
	end
	if crest then
		CollectionService:AddTag(crest, "NC_RaidGateCrest")
	end
	return { CFrame = cf, Size = size, Zone = zone, Return = cf * CFrame.new(0, 3, -10), Prompt = prompt, Crest = crest }
end

-- The status pill of Portal_Ring from its RingBoard attribute ("Alex|31;Sam|24;Kim|20", written by BattleService when
-- a run ends): "Best in this server: Alex - Round 31" (the highest round of the list), else an invitation.
function Ring.boardText(board)
	local bestName, bestRound = nil, 0
	if type(board) == "string" then
		for entry in board:gmatch("[^;]+") do
			local name, round = entry:match("^%s*(.-)%s*|%s*(%d+)%s*$")
			round = tonumber(round)
			if name and name ~= "" and round and round > bestRound then
				bestName, bestRound = name, round
			end
		end
	end
	if not bestName then
		return Ring.EmptyBoard
	end
	bestName = fitText((bestName:gsub("[%c<>]", "")), 24, Ring.NameChars * 12)
	if bestName == "" then
		bestName = "a champion"
	end
	return "Best in this server: " .. bestName .. " - Round " .. tostring(math.min(bestRound, 99999))
end

-- keeps the pill in step with the RingBoard attribute (on the Portal_Ring model and on its pad: BattleService writes
-- both); the text changes only when a run ends (no per-frame work)
function Ring.watchBoard(model, pad, label)
	local function refresh(inst)
		if label and label.Parent then
			label.Text = Ring.boardText(inst:GetAttribute("RingBoard"))
		end
	end
	for _, inst in ipairs({ model, pad }) do
		if typeof(inst) == "Instance" then
			inst:GetAttributeChangedSignal("RingBoard"):Connect(function()
				refresh(inst)
			end)
		end
	end
	local start = model:GetAttribute("RingBoard") ~= nil and model or pad
	refresh(start)
end

-- Portal_Ring: the Gate Court's Ring gate (LobbyInfo.GateSites.Ring, = LobbyInfo.RingSite; C12) in the GatesFolder
-- -> pad part (ArenaInfo.RingPortal), site. Without a site nothing is built: nil.
function Ring.buildPortal(model, lobbyInfo)
	local site = Gates.site(lobbyInfo, "Ring")
	if not site then
		return nil, nil
	end
	local parent = Gates.folder(lobbyInfo, model)
	local portal, pad, _, pill = Gates.build(parent, site, {
		Id = "Ring",
		Title = Ring.Title,
		Info = Ring.Info,
		Color = "Gold",
		Glyph = "crown",
		Pad = true,
		Pill = Ring.EmptyBoard,
		TagWidth = Ring.TagWidth,
	})
	for _, sx in ipairs({ -1, 1 }) do
		Gates.crownPedestal(portal, site * CFrame.new(sx * 9.4, 0, -21.2))
	end
	local prompt = makePrompt(pad, "RingPrompt", Ring.Title, "Portal", "Ring")
	prompt.MaxActivationDistance = Ring.PromptRange
	Ring.watchBoard(portal, pad, pill)
	local n = countParts(portal)
	if n > Ring.PortalBudget then
		warn(string.format("[ArenaBuilder] Portal_Ring has %d parts (budget %d)", n, Ring.PortalBudget))
	end
	return pad, site
end

----------------------------------------------------------------------
-- Pockets: the private Champion Ring arenas (one template, cloned onto a grid far out in the sky)
----------------------------------------------------------------------

----------------------------------------------------------------------
-- Phase 4: the Champion Ring pocket (BuildPocket(index, "Ring")): a round ring on its own cloud, built from one template
----------------------------------------------------------------------
Ring.FloorA = 33 -- the ring floor's apothem (16-gon): the 44 x 44 battle square fits at any rotation (half diagonal 31.1)
Ring.RimOut = 35.6 -- the gold rim around it

-- the front-most voxel of a column (the face looking at -Z): paints a face detail onto a rounded body
function Ring.paintFront(g, x, y, key)
	x, y = floor(x + 0.5), floor(y + 0.5)
	for z = -40, 40 do
		if Voxel.Get(g, x, y, z) then
			Voxel.Set(g, x, y, z, key)
			return
		end
	end
end

-- Bug #11 (art wave, the player's pick: option A "Sky-Sailors' Ring" + "add a drummer like in option b"). The sky-ship
-- crews built this ring so their ships' pets could spar between voyages; the old weather clouds that pushed those ships
-- sit in the stands in sailor caps, and Drizzle, the smallest, is the ship's drummer boy in the middle of the back row.
-- Every spectator is its own Model of separate ROOT parts (Body, ArmL, ArmR, Cap, Drum), each a Mesh.tag target of
-- its own Blender key (blender/kit/props/arena_crowd.py mirrors Ring.CAST / Ring.RIG) with ML_Weld, so the client
-- RingCrowdFx can move them (the old 56 puff parts shared one static model baked into arena_pocket: nothing could
-- move). The stone bleacher stays in the pocket bake. Stand-local studs: x across, y up from the deck, the front edge
-- at z = 0 facing -Z (the ring); the step tops are at y 1.75 / 3.75 (the stand sits at y Ring.StandY = -0.1875, so
-- they land on the pocket bake's voxel boundaries: arena_pocket args.offy).
Ring.StandY = -0.1875
Ring.CrowdTag = "RingCrowd"
-- the audio branch's hooks (client RingAmbience; no sound code here): the crowd stand Model and the drummer's Model
Ring.SoundCrowdTag = "NC_RingCrowd"
Ring.SoundDrummerTag = "NC_RingDrummer"
-- { Name, Seat = { x, y, z } (stand-local), Body = { w, h, d }, Tint, Cap ("sailor" | "captain" | nil), Tilt (cap roll),
--   Arms = { L, R } (arm | stick | spyglass), Mood, Drummer }
Ring.CAST = {
	{ Name = "rain", Seat = { -12, 1.75, 1.9 }, Body = { 3.2, 2.8, 2.4 }, Tint = rgb(176, 196, 222), Cap = "sailor", Tilt = -0.14, Arms = { "arm", "arm" }, Mood = "smile" },
	{ Name = "captain", Seat = { -4, 1.75, 1.9 }, Body = { 3.8, 3.2, 2.6 }, Tint = rgb(118, 124, 150), Cap = "captain", Tilt = -0.06, Arms = { "arm", "arm" }, Mood = "grump" },
	{ Name = "sun", Seat = { 4, 1.75, 1.9 }, Body = { 3.2, 2.8, 2.4 }, Tint = rgb(255, 228, 150), Cap = "sailor", Tilt = 0.14, Arms = { "arm", "arm" }, Mood = "smile" },
	{ Name = "snow", Seat = { 12, 1.75, 1.9 }, Body = { 3.0, 2.7, 2.3 }, Tint = rgb(246, 250, 255), Cap = "sailor", Tilt = 0.12, Arms = { "arm", "arm" }, Mood = "smile" },
	{ Name = "breeze", Seat = { -8, 3.75, 5.7 }, Body = { 3.0, 2.7, 2.3 }, Tint = rgb(204, 244, 216), Cap = "sailor", Tilt = 0.16, Arms = { "arm", "arm" }, Mood = "whistle" },
	{ Name = "drizzle", Seat = { 0, 3.75, 5.7 }, Body = { 2.8, 2.5, 2.2 }, Tint = rgb(196, 222, 246), Cap = "sailor", Tilt = -0.1, Arms = { "stick", "stick" }, Mood = "focus", Drummer = true },
	{ Name = "fog", Seat = { 8, 3.75, 5.7 }, Body = { 3.4, 2.9, 2.4 }, Tint = rgb(226, 216, 246), Cap = nil, Tilt = 0, Arms = { "arm", "spyglass" }, Mood = "sleepy" },
}
Ring.ARM_REST = 1.2 -- radians: a cloud arm's rest roll out from hanging (the stubby arms stand out at the sides)
Ring.STICK_YAW = 0.74 -- each stick arm turns this far in toward the drum (L -, R +, about Y)
Ring.DRUM = { At = Vector3.new(0, 0.44, -1.41), Tilt = -0.35, R = 0.72, H = 0.64 } -- body-local: the drum's centre, tilted toward him
Ring.RIG = {
	MastX = 15.0,
	MastZ = 5.0,
	MastTop = 11.0,
	Bell = Vector3.new(-15.0, 6.8, 3.65),
	Life = Vector3.new(-15.0, 4.1, 4.5),
	Coil = Vector3.new(15.4, 1.75, 1.7),
}
Ring.CrowdInk = rgb(42, 46, 70)

-- a spectator's body frame (stand-local): -Z faces the ring centre (the stand origin is FloorA + 4.6 behind it)
function Ring.seatFrame(spec)
	local s = spec.Seat
	local pos = Vector3.new(s[1], s[2], s[3])
	local centre = Vector3.new(0, s[2], -(Ring.FloorA + 4.6))
	return CFrame.lookAt(pos, centre)
end

-- the Blender body key's attachments (arena_crowd.py body_frame): cap point, shoulders L / R (body-local)
function Ring.bodyFrame(spec)
	local w, h = spec.Body[1], spec.Body[2]
	local function r3(v)
		return floor(v * 1000 + 0.5) / 1000
	end
	local sh = r3(h * (spec.Drummer and 0.57 or 0.5))
	return Vector3.new(0.05, r3(h * 0.96), 0), Vector3.new(r3(-w / 2 + 0.1), sh, -0.05), Vector3.new(r3(w / 2 - 0.1), sh, -0.05)
end

-- one moving root part (a Mesh.tag target of `key` whose mesh pivot is `origin`): BuildPocket tags it from these
-- attributes (CrowdKey, CrowdOff = the pivot in the part's frame, CrowdTint = the ML_Primary look)
function Ring.crowdRoot(parent, name, key, origin, size, centre, color, tint)
	local p = box(parent, name, centre, size, color, { Shadow = false })
	p.CanQuery = false
	p:SetAttribute("ML_Weld", true) -- a moving root: the dressed mesh is welded to it (MeshLibrary.Dress)
	p:SetAttribute("CrowdKey", key)
	p:SetAttribute("CrowdOff", centre:Inverse() * origin)
	if tint then
		p:SetAttribute("CrowdTint", tint)
	end
	return p
end

-- the Part build of one spectator (what players see until the keys are uploaded; nothing in the crowd collides)
function Ring.spectator(parent, spec, standLocal)
	local m = newModel(parent, "Spectator_" .. spec.Name)
	m:SetAttribute("Spectator", spec.Name)
	m:SetAttribute("Mood", spec.Mood)
	if spec.Drummer then
		m:SetAttribute("Drummer", true)
		CollectionService:AddTag(m, Ring.SoundDrummerTag) -- the drum loop plays from him (audio branch)
	end
	CollectionService:AddTag(m, Ring.CrowdTag)
	local w, h, d = spec.Body[1], spec.Body[2], spec.Body[3]
	local seat = standLocal * Ring.seatFrame(spec)
	local tint = spec.Tint
	local body = Ring.crowdRoot(m, "Body", "arena_crowd_" .. spec.Name, seat, Vector3.new(w * 0.86, h * 0.94, d * 0.86), seat * CFrame.new(0, h * 0.47, 0), tint, tint)
	-- (the Part build stays lean: the pocket keeps its 250-part budget; the meshes carry the detail)
	local fz = -d * 0.43 - 0.05
	local ey = h * (spec.Drummer and 0.5 or ((spec.Name == "snow") and 0.55 or 0.45))
	local ex = 0.42 * w / 3.2 + 0.12
	for _, sx in ipairs({ -1, 1 }) do
		local eyeH = (spec.Mood == "sleepy") and 0.14 or ((spec.Mood == "focus") and 0.45 or 0.62)
		box(body, "PuffEye", seat * CFrame.new(sx * ex, ey, fz), Vector3.new(0.42, eyeH, 0.1), Ring.CrowdInk, { Shadow = false })
	end
	local cap, shL, shR = Ring.bodyFrame(spec)
	local armTint = tint:Lerp(rgb(0, 0, 0), 0.08)
	for i, sh in ipairs({ shL, shR }) do
		local side = (i == 1) and -1 or 1
		local kind = spec.Arms[i]
		local rest
		if kind == "stick" then
			rest = CFrame.Angles(0, side * Ring.STICK_YAW, 0)
		elseif kind == "spyglass" then
			rest = CFrame.new()
		else
			rest = CFrame.Angles(0, 0, side * Ring.ARM_REST)
		end
		local origin = seat * CFrame.new(sh) * rest
		local centre = (kind == "arm") and origin * CFrame.new(0, -0.4, 0) or origin * CFrame.new(0, -0.18, -0.35)
		local arm = Ring.crowdRoot(m, (i == 1) and "ArmL" or "ArmR", "arena_crowd_" .. kind, origin, Vector3.new(0.55, 0.9, 0.55), centre, armTint, armTint)
		if kind == "stick" then
			box(arm, "Drumstick", origin * CFrame.new(0, -0.55, -1.1) * CFrame.Angles(rad(-21), 0, 0), Vector3.new(0.14, 0.14, 1.0), rgb(150, 98, 58), { Shadow = false })
		elseif kind == "spyglass" then
			box(arm, "Spyglass", origin * CFrame.new(-1.0, 0.13, -1.68) * CFrame.Angles(rad(9), 0, 0), Vector3.new(0.34, 0.34, 1.4), rgb(206, 160, 80), { Shadow = false })
		end
	end
	if spec.Cap then
		local origin = seat * CFrame.new(cap) * CFrame.Angles(0, 0, spec.Tilt)
		if spec.Cap == "captain" then
			local c = Ring.crowdRoot(m, "Cap", "arena_crowd_captaincap", origin, Vector3.new(1.8, 0.6, 1.8), origin * CFrame.new(0, 0.3, 0), rgb(40, 54, 110))
			box(c, "CapVisor", origin * CFrame.new(0, 0.08, -0.85), Vector3.new(1.2, 0.12, 0.6), rgb(30, 32, 44), { Shadow = false })
		else
			local c = Ring.crowdRoot(m, "Cap", "arena_crowd_cap", origin, Vector3.new(1.5, 0.45, 1.5), origin * CFrame.new(0, 0.2, 0), rgb(246, 248, 252))
		end
	end
	if spec.Drummer then
		local origin = seat * CFrame.new(Ring.DRUM.At) * CFrame.Angles(Ring.DRUM.Tilt, 0, 0)
		local drum = Ring.crowdRoot(m, "Drum", "arena_crowd_drum", origin, Vector3.new(1.44, 0.64, 1.44), origin, rgb(44, 60, 122))
		box(drum, "DrumHoop", origin * CFrame.new(0, 0.27, 0), Vector3.new(1.56, 0.14, 1.56), rgb(214, 62, 66), { Shadow = false })
	end
	-- (Rain's drips and Snow's flakes are client particles: RingCrowdFx, on the body root, off on Low graphics)
	return m
end

-- the rigging (flag masts, bell bracket, life ring, rope coil), the signal-flag line and the ship's bell
function Ring.rigging(parent, standLocal)
	local R = Ring.RIG
	local wood = rgb(150, 104, 66)
	local rig = newModel(parent, "Rigging")
	rig:SetAttribute("CrowdKey", "arena_crowd_rig")
	for _, sx in ipairs({ -1, 1 }) do
		local x = sx * R.MastX
		box(rig, "Mast", standLocal * CFrame.new(x, R.MastTop / 2 + 0.2, R.MastZ), Vector3.new(0.45, R.MastTop + 0.4, 0.45), wood, { Shadow = false })
	end
	box(rig, "BellArm", standLocal * CFrame.new(R.Bell.X, R.Bell.Y + 0.12, (R.Bell.Z + R.MastZ) / 2), Vector3.new(0.14, 0.14, R.MastZ - R.Bell.Z + 0.25), rgb(70, 74, 92), { Shadow = false })
	box(rig, "LifeRing", standLocal * CFrame.new(R.Life), Vector3.new(1.5, 1.5, 0.4), rgb(232, 70, 66), { Shadow = false })
	-- the flag line: one straight root (the rope) with flags under it (the mesh has 12 code flags, NIMBUS NIMBUS; the
	-- Part build hangs two)
	local lineOrigin = standLocal * CFrame.new(0, R.MastTop, R.MastZ)
	local line = Ring.crowdRoot(parent, "FlagLine", "arena_crowd_flags", lineOrigin, Vector3.new(2 * R.MastX, 0.12, 0.12), lineOrigin * CFrame.new(0, -1.2, 0), rgb(96, 74, 52))
	local cols = { N = rgb(40, 86, 190), I = rgb(250, 204, 56), M = rgb(40, 86, 190), B = rgb(226, 62, 62), U = rgb(226, 62, 62), S = rgb(248, 248, 250) }
	local word = "NIMBUSNIMBUS"
	for i = 3, #word, 6 do
		local x = R.MastX - 2 * R.MastX * i / (#word + 1)
		local s = (x + R.MastX) / (2 * R.MastX)
		local y = -0.25 - 1.6 * sin(pi * s)
		box(line, "Flag", lineOrigin * CFrame.new(x, y - 0.9, 0), Vector3.new(1.5, 1.5, 0.12), cols[word:sub(i, i)], { Shadow = false })
	end
	local bellOrigin = standLocal * CFrame.new(R.Bell)
	Ring.crowdRoot(parent, "Bell", "arena_crowd_bell", bellOrigin, Vector3.new(1.0, 0.95, 1.0), bellOrigin * CFrame.new(0, -0.7, 0), rgb(226, 178, 76))
	return rig
end

-- the stone bleacher (in the pocket bake): two Slate steps with Marble nosings, tops at 1.75 / 3.75 (stand-local)
function Ring.crowdStand()
	if Ring.standTpl then
		return Ring.standTpl
	end
	local m = newModel(nil, "CrowdStand")
	Art.part(m, "StandStep", CFrame.new(0, 0.875, 1.9), Vector3.new(34, 1.75, 3.8), "Stone", { Collide = true, Shadow = false })
	Art.part(m, "StandStep", CFrame.new(0, 1.875, 5.7), Vector3.new(28, 3.75, 3.8), "StoneDark", { Collide = true, Shadow = false })
	Art.part(m, "StandNosing", CFrame.new(0, 1.8, 0.15), Vector3.new(34.2, 0.18, 0.5), "Marble", { Shadow = false })
	Art.part(m, "StandNosing", CFrame.new(0, 3.8, 3.95), Vector3.new(28.2, 0.18, 0.5), "Marble", { Shadow = false })
	Ring.standTpl = m
	return m
end

-- the crowd + rigging template (stand-local), tagged exempt: characters and props keep their own look
function Ring.crowdTemplate()
	if Ring.crowdTpl then
		return Ring.crowdTpl
	end
	local m = newModel(nil, "Crowd")
	Art.tag(m, "Exempt")
	CollectionService:AddTag(m, Ring.SoundCrowdTag) -- the crowd cheer loop plays from the stand (audio branch)
	for _, spec in ipairs(Ring.CAST) do
		Ring.spectator(m, spec, CFrame.new())
	end
	Ring.rigging(m, CFrame.new())
	Ring.crowdTpl = m
	return m
end

-- the compass star's Part build (what players see until arena_emblem is uploaded). Every top is ABOVE the canvas
-- (0.10 .. 0.30; the canvas tops end at 0.068): the old disc z-fought the canvas near its rim.
function Ring.emblem(parent)
	local m = newModel(parent, "RingEmblem")
	-- a violet octagon (4 slabs, 0.004 apart; P6 A1 allows no Cylinder parts) under the 8-point compass rose: the 4 gold
	-- points over 4 cream diagonal points (one cream bar per diagonal, 2 parts: the 250-part budget). The brass rim and
	-- the rope coil are left to the mesh
	for j = 0, 3 do
		box(m, "EmblemDisc", CFrame.Angles(0, j * pi / 4, 0) * CFrame.new(0, 0.12 + j * 0.004 - 0.1, 0), Vector3.new(2 * 7.0 * math.tan(pi / 8), 0.2, 14), Ring.Accent, { Shadow = false })
	end
	local gold, goldDark = rgb(250, 190, 56), rgb(206, 132, 34)
	for q = 0, 1 do
		box(m, "EmblemStar", CFrame.Angles(0, pi / 4 + q * pi / 2, 0) * CFrame.new(0, 0.15, 0), Vector3.new(1.2, 0.1, 8.6), rgb(252, 240, 210), { Shadow = false })
	end
	for q = 0, 3 do
		local a = CFrame.Angles(0, q * pi / 2, 0)
		local len = 5.85 -- all four alike (option A)
		-- a long point: its wide root, then its narrow tip (all gold, as in the approved option A)
		box(m, "EmblemStar", a * CFrame.new(0, 0.17, len * 0.3), Vector3.new(1.1, 0.1, len * 0.6), (q % 2 == 0) and gold or goldDark, { Shadow = false })
		box(m, "EmblemStar", a * CFrame.new(0, 0.18, len * 0.78), Vector3.new(0.5, 0.1, len * 0.36), gold, { Shadow = false })
	end
	box(m, "EmblemHub", CFrame.Angles(0, pi / 4, 0) * CFrame.new(0, 0.2, 0), Vector3.new(1.7, 0.16, 1.7), gold, { Shadow = false })
	box(m, "EmblemPlate", CFrame.new(2.35, 0.19, -2.35) * CFrame.Angles(0, pi / 4, 0), Vector3.new(1.7, 0.1, 1.7), rgb(150, 154, 168), { Shadow = false })
	return m
end

-- a crown post (four on the diagonals): a stone post on a dark base, a gold crown with four points and a violet gem
function Ring.crownPost(m, cf, lit)
	Art.part(m, "PostBase", cf * CFrame.new(0, 0.6, 0), Vector3.new(3.4, 1.2, 3.4), "Slate", { Collide = true, Shadow = false })
	Art.cyl(m, "Post", cf * CFrame.new(0, 1.2, 0), 5.6, 2, "Marble", { Collide = true })
	Art.part(m, "CrownBand", cf * CFrame.new(0, 7.3, 0), Vector3.new(3.2, 1.1, 3.2), Ring.Color, { Material = MAT.Metal, Collide = true, Shadow = false })
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		Art.part(m, "CrownPoint", cf * CFrame.new(c[1] * 1.25, 8.35, c[2] * 1.25), Vector3.new(0.7, 1, 0.7), Ring.Color, { Material = MAT.Metal, Shadow = false })
	end
	local gem = Art.part(m, "CrownGem", cf * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, rad(45), 0), Vector3.new(1.2, 1.2, 1.2), Ring.Accent, { Material = MAT.Neon, Shadow = false })
	if lit then
		pointLight(gem, Art.Light, 1.2, 16)
	end
end

-- the ring pocket template (centre = the floor surface, axis aligned; -Z = the fighter's side, +Z = the champion's)
function Ring.pocketTemplate()
	if Ring.tpl then
		return Ring.tpl
	end
	local root = newModel(nil, "RingPocket")
	-- bug #11: everything static lives in RingBase (the arena_pocket bake); the emblem (arena_emblem) and the crowd
	-- (one Model per spectator, the rigging) are its siblings, so each is its own dress target (targets never nest)
	local m = newModel(root, "RingBase")
	-- the cloud: round, a little wider than the rim, the crowd stands on its top
	local rng = Util.NewRng(SEED + 41)
	local puffs = {}
	for deg = 45, 359, 90 do
		local a = rad(deg)
		local sz = rng:Float(11, 14)
		puffs[#puffs + 1] = { cos(a) * 43, rng:Float(-9, -6), sin(a) * 43, sz, sz * 0.6, sz }
	end
	puffs[#puffs + 1] = { 0, -18, 0, 28, 9, 28 }
	local function sdf(x, z)
		return sqrt(x * x + z * z) - 46
	end
	local g = cloudGrid({
		V = 6,
		Sdf = sdf,
		Bounds = { -50, 50, -50, 50 },
		Tiers = { { Inset = 0, H = 1 }, { Inset = 12, H = 1 } },
		Puffs = puffs,
		Carve = function(x, y, z)
			return y > 0 and sdf(x, z) < -3
		end,
		Seed = 14,
	})
	Art.shadeCloud(VX.Build(g, { V = 6, Pal = CLOUD_PAL, Name = "RingCloud", CF = CFrame.new(0, -1.2 - 3, 0), Collide = true, MaxParts = 40, Parent = m }), CFrame.new(), 26)
	-- Phase 5 (6.4): a stone deck round the ring (Cobblestone apron with a kerb on its 16 edges) on the cloud
	Art.ring(m, "PocketApron", CFrame.new(), Ring.RimOut - 0.5, 45.5, -0.15, 1.1, "Cobble", { Seed = 707 })
	for j = 0, 15 do
		local seg = CFrame.Angles(0, j * STEP16, 0)
		Art.kerb(m, seg * CFrame.new(0, -0.15, -45.5), 2 * 45.5 * TAN16)
	end
	-- the floor: eight long slabs turned 22.5 degrees apart (the 16-gon), warm sand
	local slabW = 2 * Ring.FloorA * TAN16 + 0.4
	for j = 0, 7 do
		box(m, "RingFloor", CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, j * 0.004 - 0.5, 0), Vector3.new(slabW, 1, Ring.FloorA * 2), Art.P.Sand, { Collide = true, Material = MAT.Sand, Shadow = false })
	end
	-- a paler canvas in the middle (the fighters' lanes stay warm sand)
	disc16(m, "RingCanvas", CFrame.new(), 23, 0.04, 0.3, Art.P.SandLight, MAT.Sand, false)
	-- the rim: a Marble curb with a thin champion-gold Neon inlay all around
	-- (bug #11: the rim top sits on a bake voxel boundary, 0.5625, so the kept Neon inlay lies on the baked rim)
	ring16(m, "RingRim", CFrame.new(), Ring.FloorA - 0.4, Ring.RimOut, 0.5625, 1.9, Art.P.Marble, MAT.Marble, true)
	ring16(m, "RingRimInlay", CFrame.new(), Ring.FloorA + 0.9, Ring.FloorA + 1.4, 0.6, 0.06, Ring.Color, MAT.Neon, false)
	-- bug #11: the compass star (its own Model and key; the old "crown" of four boxes read as a giant letter E, the 0.5
	-- bake made its disc jagged and buried its three Neon gems under the baked floor)
	Ring.emblem(root)
	-- four crown posts on the diagonals, two of them lit
	local postR = Ring.RimOut + 2
	for j = 0, 3 do
		local a = rad(45 + 90 * j)
		Ring.crownPost(m, CFrame.new(cos(a) * postR, -0.15, sin(a) * postR), j % 2 == 0)
	end
	-- the cheering crowd on its stone bleacher behind the champion's side (+Z): the steps in the bake, the sky-sailor
	-- clouds and their rigging beside it (bug #11)
	local standCF = CFrame.new(0, Ring.StandY, Ring.FloorA + 4.6)
	place(Ring.crowdStand(), standCF, m, "Stand")
	place(Ring.crowdTemplate(), standCF, root, "Crowd")
	-- confetti over the crowd (particles only: no server animation)
	local confetti = box(m, "Confetti", CFrame.new(0, 14, 0), Vector3.new(80, 1, 80), Ring.Color, { Transparency = 1, Shadow = false })
	confetti.CanQuery = false
	emitter(confetti, {
		Color = ColorSequence.new(Ring.Color, Ring.Accent),
		Rate = 6,
		Lifetime = NumberRange.new(2.5, 3.5),
		Speed = NumberRange.new(1, 2),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(20, 20),
		Size = popSize(0.6),
	})
	-- the fighter's pad (-Z) and the champion's pad (+Z, gold with a violet glow)
	local hf = Ring.FloorA
	box(m, "SpawnPad", CFrame.new(0, 0.1, -(hf - 7)), Vector3.new(7, 0.4, 7), Art.P.Brass, { Collide = true, Material = MAT.Metal, Shadow = false })
	box(m, "SpawnGlow", CFrame.new(0, 0.32, -(hf - 7)), Vector3.new(5.6, 0.2, 5.6), rgb(96, 196, 108), { Material = MAT.Neon, Shadow = false })
	box(m, "ChampionPad", CFrame.new(0, 0.1, hf - 7), Vector3.new(7, 0.4, 7), Art.P.Brass, { Collide = true, Material = MAT.Metal, Shadow = false })
	box(m, "ChampionGlow", CFrame.new(0, 0.32, hf - 7), Vector3.new(5.6, 0.2, 5.6), Ring.Accent, { Material = MAT.Neon, Shadow = false })
	root:SetAttribute("ArtFixes", Art.enforce(root))
	Ring.tpl = root
	return root
end

-- the Raid pocket template (centre = the floor surface, axis aligned, no mesh key): the colosseum's floor without its stands, for a
-- fight that found the real floor taken. The apothem is the floor's: the raid zone and the fighters' rim stand exactly as they do there.
function Ring.raidPocketTemplate()
	if Ring.raidTpl then
		return Ring.raidTpl
	end
	local hf = COL.FloorR
	local root = newModel(nil, "RaidPocket")
	local rng = Util.NewRng(SEED + 43)
	local puffs = {}
	for deg = 45, 359, 90 do
		local a = rad(deg)
		local sz = rng:Float(16, 20)
		puffs[#puffs + 1] = { cos(a) * (hf + 2), rng:Float(-11, -8), sin(a) * (hf + 2), sz, sz * 0.6, sz }
	end
	puffs[#puffs + 1] = { 0, -20, 0, 44, 12, 44 }
	local function sdf(x, z)
		return sqrt(x * x + z * z) - (hf + 6)
	end
	local g = cloudGrid({
		V = 8,
		Sdf = sdf,
		Bounds = { -(hf + 12), hf + 12, -(hf + 12), hf + 12 },
		Tiers = { { Inset = 0, H = 1 }, { Inset = 16, H = 1 } },
		Puffs = puffs,
		Carve = function(x, y, z)
			return y > 0 and sdf(x, z) < -4
		end,
		Seed = 15,
	})
	Art.shadeCloud(VX.Build(g, { V = 8, Pal = CLOUD_PAL, Name = "RaidCloud", CF = CFrame.new(0, -1.2 - 4, 0), Collide = true, MaxParts = 40, Parent = root }), CFrame.new(), 30)
	-- the floor: as the colosseum's (buildFloor): sand, a stone band and a gold line along the edge
	disc16(root, "RaidFloor", CFrame.new(), hf + 1, -0.1, 1, Art.P.Sand, MAT.Sand, true)
	ring16(root, "RaidBand", CFrame.new(), hf - 8, hf + 1, 0, 1, Art.P.SlateLight, MAT.Slate, true)
	ring16(root, "RaidGold", CFrame.new(), hf - 9.6, hf - 8, 0.02, 1, Art.P.Brass, MAT.Metal, true)
	for j = 0, 15 do
		Art.kerb(root, CFrame.Angles(0, j * STEP16, 0) * CFrame.new(0, 0, -(hf + 1)), 2 * (hf + 1) * TAN16)
	end
	-- four unlit crown posts on the diagonals, just outside the 96 x 96 square's corners
	for j = 0, 3 do
		local a = rad(45 + 90 * j)
		Ring.crownPost(root, CFrame.new(cos(a) * (hf - 1), 0, sin(a) * (hf - 1)), false)
	end
	root:SetAttribute("ArtFixes", Art.enforce(root))
	Ring.raidTpl = root
	return root
end

-- the pocket's dress targets (bug #11): RingBase = arena_pocket, RingEmblem = arena_emblem, the rigging, and every crowd
-- root (its CrowdKey / CrowdOff / CrowdTint attributes); siblings, never nested
function Ring.tagPocket(model, cf)
	local base = model:FindFirstChild("RingBase")
	if base then
		Mesh.tag(base, "arena_pocket", cf, nil, Mesh.Keep.Pocket)
	end
	local emblem = model:FindFirstChild("RingEmblem")
	if emblem then
		Mesh.tag(emblem, "arena_emblem", cf)
	end
	local crowd = model:FindFirstChild("Crowd")
	if not crowd then
		return
	end
	local standCF = cf * CFrame.new(0, Ring.StandY, Ring.FloorA + 4.6)
	local rig = crowd:FindFirstChild("Rigging")
	if rig then
		Mesh.tag(rig, "arena_crowd_rig", standCF)
	end
	for _, d in ipairs(crowd:GetDescendants()) do
		if d:IsA("BasePart") then
			local key, off = d:GetAttribute("CrowdKey"), d:GetAttribute("CrowdOff")
			if type(key) == "string" and typeof(off) == "CFrame" then
				local tint = d:GetAttribute("CrowdTint")
				Mesh.tag(d, key, d.CFrame * off, typeof(tint) == "Color3" and { Primary = tint } or nil)
			end
		end
	end
end

function ArenaBuilder.GetPocket(index)
	return S.pockets[index]
end

-- "Raid" builds the boss raids' pocket; "Ring", nil and unknown kinds the Champion Ring's (the Trial pocket is deleted). An index
-- that is already built returns that pocket.
function ArenaBuilder.BuildPocket(index, kind)
	index = tonumber(index)
	if not index or index ~= index or index < 1 or index > MAX_POCKETS or index ~= floor(index) then
		return nil
	end
	local existing = S.pockets[index]
	if existing and existing.Model and existing.Model.Parent then
		return existing
	end
	if not Voxel then
		return nil
	end
	local raid = kind == "Raid"
	local okT, tpl = pcall(raid and Ring.raidPocketTemplate or Ring.pocketTemplate)
	if not okT or not tpl then
		warn("[ArenaBuilder] " .. (raid and "raid" or "ring") .. " pocket template failed: " .. tostring(tpl))
		return nil
	end
	local col = (index - 1) % POCKET_COLUMNS
	local row = floor((index - 1) / POCKET_COLUMNS)
	local pos = POCKET_ORIGIN + Vector3.new(col * POCKET_SPACING, 0, row * POCKET_SPACING)
	local cf = CFrame.new(pos)
	local holder = Workspace:FindFirstChild("BattlePockets")
	if not holder then
		holder = Instance.new("Folder")
		holder.Name = "BattlePockets"
		holder.Parent = Workspace
	end
	local pocketKind = raid and "Raid" or "Ring"
	local model = place(tpl, cf, holder, pocketKind .. "Pocket_" .. index)
	model:SetAttribute("PocketIndex", index)
	model:SetAttribute("PocketKind", pocketKind)
	local floorSize = zoneFloorSize(pocketKind)
	local zone, spawn = nil, nil
	if raid then
		zone = makeZone(model, "BattleZone_Raid", cf, COL.FloorR + 3, "Raid", floorSize, "Raid", index)
		spawn = CFrame.lookAt(pos + Vector3.new(0, 3, -(COL.FloorR - 8)), pos + Vector3.new(0, 3, COL.FloorR))
	else
		Ring.tagPocket(model, cf)
		local hf = Ring.FloorA
		zone = makeZone(model, "BattleZone_Ring", cf, Ring.RimOut, "Ring", floorSize, "Ring", index)
		spawn = CFrame.lookAt(pos + Vector3.new(0, 3, -(hf - 7)), pos + Vector3.new(0, 3, hf))
	end
	local info = { Model = model, CFrame = cf, Size = floorSize, Spawn = spawn, Zone = zone, Index = index, Kind = pocketKind, Radius = raid and COL.PodiumR or nil }
	S.pockets[index] = info
	return info
end

function ArenaBuilder.FreePocket(zone)
	local index = nil
	if type(zone) == "number" then
		index = zone
	elseif type(zone) == "table" then
		index = tonumber(zone.Index)
		if not index and zone.Model then
			for i, p in pairs(S.pockets) do
				if p.Model == zone.Model then
					index = i
				end
			end
		end
	elseif typeof(zone) == "Instance" then
		for i, p in pairs(S.pockets) do
			if p.Model == zone or p.Zone == zone then
				index = i
			end
		end
	end
	local info = index and S.pockets[index]
	if not info then
		return false
	end
	S.pockets[index] = nil
	if info.Model then
		info.Model:Destroy()
	end
	-- the holder goes away with the last pocket (the workspace stays as tidy as before the first run)
	local holder = Workspace:FindFirstChild("BattlePockets")
	if holder and next(S.pockets) == nil and #holder:GetChildren() == 0 then
		holder:Destroy()
	end
	return true
end

----------------------------------------------------------------------
-- Teleports: the home Arena Gate (HomeBuilder's ArenaGatePrompt) and the fallback portals
----------------------------------------------------------------------
local function notify(player, text, kind)
	if not Remotes then
		return
	end
	local ok, remote = pcall(Remotes.Get, "Notify")
	if ok and remote then
		pcall(function()
			remote:FireClient(player, text, kind or "info", 3)
		end)
	end
end

local function placeCharacter(char, cf)
	if not char or not char.Parent then
		return false
	end
	local ok = pcall(function()
		char:PivotTo(cf)
	end)
	if not ok then
		return false
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	end
	return true
end

local function promptPosition(prompt)
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent and parent:IsA("BasePart") then
		return parent.Position
	end
	return nil
end

local function teleport(player, prompt, target, where, source)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return false
	end
	if typeof(target) ~= "CFrame" then
		return false
	end
	local now = os.clock()
	local last = S.lastTeleport[player]
	if last and now - last < TELEPORT_COOLDOWN then
		return false
	end
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return false
	end
	local inBattle = player:GetAttribute(ATTR_IN_BATTLE)
	if inBattle ~= nil and inBattle ~= false and inBattle ~= "" and inBattle ~= 0 then
		notify(player, "Finish your battle first!", "bad")
		S.lastTeleport[player] = now
		return false
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return false
	end
	-- only from the gate (never trust the client): the character must stand near the prompt
	local at = promptPosition(prompt)
	local range = (tonumber(prompt.MaxActivationDistance) or PROMPT_RANGE) + TELEPORT_SLACK
	if not at or (root.Position - at).Magnitude > range then
		return false
	end
	S.lastTeleport[player] = now
	-- a little spread so friends arriving together do not stack
	local rng = Random.new(player.UserId + floor(now * 10))
	local cf = target * CFrame.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-2, 2))
	if not placeCharacter(char, cf) then
		return false
	end
	if where == "Arena" then
		notify(player, "Welcome to the Battle Arena!", "info")
	end
	ArenaBuilder.Teleported:Fire(player, where, source)
	return true
end

local function onPromptTriggered(prompt, player)
	if typeof(prompt) ~= "Instance" or not S.info then
		return
	end
	local name = prompt.Name
	if name == "ArenaGatePrompt" then
		-- the home Arena Gate: only its owner (HomeBuilder writes OwnerUserId on every station prompt)
		if prompt:GetAttribute("Teleport") ~= "Arena" and prompt:GetAttribute("StationId") ~= "ArenaGate" then
			return
		end
		local owner = tonumber(prompt:GetAttribute("OwnerUserId"))
		if not owner or owner == 0 or owner ~= player.UserId then
			return
		end
		teleport(player, prompt, S.info.Spawn, "Arena", "ArenaGate")
	elseif name == "ArenaPortalPrompt" and S.gatePrompts[prompt] then
		teleport(player, prompt, S.info.Spawn, "Arena", "Portal")
	elseif name == "ArenaReturnPrompt" and S.gatePrompts[prompt] then
		teleport(player, prompt, S.info.LobbyCFrame or S.info.ReturnCFrame, "Lobby", "Portal")
	end
end

local function connectPrompts()
	if S.promptConn then
		return
	end
	S.promptConn = ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local ok, err = pcall(onPromptTriggered, prompt, player)
		if not ok then
			warn("[ArenaBuilder] prompt: " .. tostring(err))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		S.lastTeleport[player] = nil
	end)
end

----------------------------------------------------------------------
-- Placement: on the arena ray, just beyond everything of the lobby
----------------------------------------------------------------------
local function lobbyReach(folder, dir, side, halfW, y0, y1)
	local best = 0
	if not folder then
		return best
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			local s = d.Size / 2
			local cf = d.CFrame
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local p = (cf * CFrame.new(sx * s.X, sy * s.Y, sz * s.Z)).Position
						if p.Y >= y0 and p.Y <= y1 then
							local rel = p - ORIGIN
							local lat = rel.X * side.X + rel.Z * side.Z
							if abs(lat) <= halfW then
								local along = rel.X * dir.X + rel.Z * dir.Z
								if along > best then
									best = along
								end
							end
						end
					end
				end
			end
		end
	end
	return best
end

-- the corridor of the bridge: anything of the lobby above the deck between the dock and the island?
local function corridorBlocked(folder, dir, side, from, to)
	if not folder then
		return nil
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "StormfangShowcase" then
			local s = d.Size / 2
			local cf = d.CFrame
			local minA, maxA, minL, maxL, minY, maxY = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local p = (cf * CFrame.new(sx * s.X, sy * s.Y, sz * s.Z)).Position - ORIGIN
						local along = p.X * dir.X + p.Z * dir.Z
						local lat = p.X * side.X + p.Z * side.Z
						minA, maxA = min(minA, along), max(maxA, along)
						minL, maxL = min(minL, lat), max(maxL, lat)
						minY, maxY = min(minY, p.Y + ORIGIN.Y), max(maxY, p.Y + ORIGIN.Y)
					end
				end
			end
			if maxA > from and minA < to and maxY > TOP - 1.1 and minY < TOP + 12 and maxL > -(BRIDGE_W / 2 + 3) and minL < BRIDGE_W / 2 + 3 then
				return d
			end
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function section(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		warn("[ArenaBuilder] " .. name .. " failed: " .. tostring(err))
	end
	return ok
end

function ArenaBuilder.Build(lobbyInfo)
	lobbyInfo = type(lobbyInfo) == "table" and lobbyInfo or {}
	segTemplates = {}
	pillarTemplate = nil
	ringPostTemplate = nil
	emblemTemplates = {}
	torchTemplate = nil
	planterTemplate = nil

	local old = Workspace:FindFirstChild(ARENA_NAME)
	if old then
		old:Destroy()
	end
	if not Voxel then
		warn("[ArenaBuilder] shared/Voxel is missing: no arena in this build")
		return nil
	end

	local model = Instance.new("Model")
	model.Name = ARENA_NAME
	S.model = model

	-- where: the arena ray (the spoke just past the last portal), beyond the homes
	local angle = tonumber(lobbyInfo.ArenaAngle) or DEFAULT_ANGLE
	local dir = Vector3.new(cos(rad(angle)), 0, sin(rad(angle)))
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local folder = typeof(lobbyInfo.Folder) == "Instance" and lobbyInfo.Folder or nil
	local reach = lobbyReach(folder, dir, side, ISL.HalfW + ISL.Clearance + 6, TOP - 60, TOP + 50)
	local front = max(reach + ISL.Clearance + 8, (LOBBY.SpotRingRadius or 300) + 40)
	local centre = Vector3.new(ORIGIN.X, TOP, ORIGIN.Z) + dir * (front - ISL.FrontZ)
	local A = CFrame.lookAt(centre, centre - dir)
	S.A = A
	S.lobby = lobbyInfo

	-- how it links to the plaza: a bridge from the lobby's dock, unless something blocks its corridor
	local dock = typeof(lobbyInfo.ArenaDock) == "Vector3" and lobbyInfo.ArenaDock or nil
	local link = "Portal"
	local dockAlong = nil
	if dock then
		local rel = dock - ORIGIN
		dockAlong = rel.X * dir.X + rel.Z * dir.Z
		local lat = rel.X * side.X + rel.Z * side.Z
		local blocker = nil
		if abs(lat) > 1 or dockAlong >= front then
			blocker = "the dock is off the arena ray"
		else
			blocker = corridorBlocked(folder, dir, side, dockAlong + 1.5, front + 1)
		end
		if blocker == nil then
			link = "Bridge"
		else
			warn("[ArenaBuilder] no bridge (" .. (typeof(blocker) == "Instance" and blocker:GetFullName() or tostring(blocker)) .. "): linking the arena with portals")
		end
	end

	section("cloud", function()
		buildCloud(model, A)
	end)
	section("ground", function()
		buildGround(model, A)
	end)
	section("colosseum", function()
		buildColosseum(model, A)
	end)
	section("gate sign", function()
		buildGateSign(model, A)
	end)
	local bossGate = nil
	section("boss gate", function()
		bossGate = Gates.buildBoss(model, A)
	end)

	-- the battle floor (raid)
	local zones = newModel(model, "BattleZones")
	local floorCF = A
	local floorSize = zoneFloorSize("Raid")
	local floorZone = makeZone(zones, "BattleZone_Arena", floorCF, COL.FloorR + 3, "Raid", floorSize, "Arena", 1)

	-- duel rings
	local rings = {}
	for i, spec in ipairs(RINGS) do
		local okR, ringModel, ringCF, pads = pcall(buildRing, model, A, spec, i)
		if not okR then
			warn("[ArenaBuilder] duel ring " .. i .. " failed: " .. tostring(ringModel))
			ringCF = A * CFrame.new(spec.X, 0, spec.Z)
			pads = {}
		end
		local surface = ringCF * CFrame.new(0, RING_Y, 0)
		local ringSize = zoneFloorSize("Duel")
		local zone = makeZone(zones, "BattleZone_Ring" .. i, surface, RING_A + 2.5, "Duel", ringSize, "Ring" .. i, i)
		rings[i] = { CFrame = surface, Size = ringSize, Pads = pads or {}, Zone = zone, Index = i, Name = spec.Name }
	end

	-- boards
	local eventBoard, leaderboard = nil, nil
	section("event board", function()
		local cf = A * CFrame.new(-30, -0.2, -106) * CFrame.Angles(0, math.rad(-16), 0)
		eventBoard = buildEventBoard(model, cf)
	end)
	section("leaderboard", function()
		local cf = A * CFrame.new(30, -0.2, -106) * CFrame.Angles(0, math.rad(16), 0)
		leaderboard = buildLeaderboard(model, cf)
	end)
	S.board = eventBoard
	S.leaders = leaderboard

	section("forum decor", function()
		buildForumDecor(model, A)
	end)

	-- the link
	if link == "Bridge" then
		local startZ = -(front - dockAlong) + ISL.FrontZ
		local okB = section("bridge", function()
			buildBridge(model, A, startZ - 0.6, ISL.FrontZ + 2)
		end)
		if not okB then
			link = "Portal"
		end
	end

	-- Phase 5 (6.2, C12): the Gate Court's Portal_Ring and Portal_Arena (in LobbyInfo.GatesFolder) and the forum's
	-- Return gate; the Trials and the fallback portal pair are gone
	S.gatePrompts = {}
	local ringPad, ringSite = nil, nil
	section("ring portal", function()
		ringPad, ringSite = Ring.buildPortal(model, lobbyInfo)
	end)
	local arenaPrompt, lobbyCF = nil, nil
	section("arena portal", function()
		arenaPrompt, lobbyCF = Gates.buildArena(lobbyInfo, model)
	end)
	section("return gate", function()
		Gates.buildReturn(model, A)
	end)
	-- ring climbers come back in front of Portal_Ring (BattleService builds the same point from RingSite)
	local returnCF = nil
	if ringSite then
		local front = ringSite.Position + ringSite.LookVector * 12
		returnCF = CFrame.lookAt(front + Vector3.new(0, 3, 0), front + ringSite.LookVector * 30 + Vector3.new(0, 3, 0))
	end

	-- the arrival point on the forum, looking at the main gate
	local spawnPos = (A * CFrame.new(0, 3, ISL.FrontZ + 20)).Position
	local spawn = CFrame.lookAt(spawnPos, (A * CFrame.new(0, 3, 0)).Position)
	lobbyCF = lobbyCF or returnCF
	returnCF = returnCF or lobbyCF

	-- the 6.4 safety net (big SmoothPlastic, saturation / value of big faces, small-part shadows); 0 when every
	-- piece above follows the rules (the art audit of smoke_p3_arenaworld checks the result)
	model:SetAttribute("ArtFixes", Art.enforce(model))
	model.Parent = Workspace
	connectPrompts()

	local parts = countParts(model)
	local info = {
		Model = model,
		Center = A,
		Floor = { CFrame = floorCF, Size = floorSize, Zone = floorZone, Radius = COL.PodiumR }, -- Radius: the raid's fight area (bug batch 6)
		Rings = rings,
		Spawn = spawn,
		ReturnCFrame = returnCF,
		RingPortal = ringPad, -- Phase 4: Portal_Ring's pad (RingPrompt, OpenPanel = "Ring"; ring starts are accepted near it)
		RingSite = ringSite,
		ArenaPortal = arenaPrompt, -- Phase 5: Portal_Arena's prompt part (ArenaPortalPrompt)
		Radius = sqrt(ISL.HalfW * ISL.HalfW + ISL.FrontZ * ISL.FrontZ),
		Bounds = { CFrame = A * CFrame.new(0, 20, (ISL.FrontZ + ISL.DiscR) / 2), Size = Vector3.new(ISL.HalfW * 2 + 24, 90, ISL.DiscR - ISL.FrontZ + 24) },
		Link = link,
		LobbyCFrame = lobbyCF,
		Gate = bossGate,
		EventBoard = eventBoard,
		Leaderboard = leaderboard,
		Parts = parts,
		ApplyArenaState = ArenaBuilder.ApplyArenaState,
		InArena = ArenaBuilder.InArena,
	}
	S.info = info
	S.external = nil
	S.boardState = nil
	S.lastFallback = nil
	pcall(drawBoard)
	pcall(drawLeaders, {})
	startBoardTicker()
	if parts > PART_BUDGET then
		warn(string.format("[ArenaBuilder] the arena has %d parts (budget %d)", parts, PART_BUDGET))
	end
	print(string.format("[ArenaBuilder] Battle Arena built (%d parts, %s link, %.0f studs out at %.1f degrees)", parts, link, front, angle))
	return info
end

function ArenaBuilder.GetInfo()
	return S.info
end

-- On (or just above) the arena island: inside its outline (island-local) and within its height band.
function ArenaBuilder.InArena(position)
	if typeof(position) ~= "Vector3" or not S.A then
		return false
	end
	local rel = S.A:PointToObjectSpace(position)
	if rel.Y < -20 or rel.Y > 70 then
		return false
	end
	return islandSdf(rel.X, rel.Z) <= 2
end

-- The NC_BattleZone part (arena floor, a duel ring or a pocket: Mode "Raid" | "Duel" | "Ring") that
-- contains the position.
function ArenaBuilder.ZoneAt(position)
	if typeof(position) ~= "Vector3" then
		return nil
	end
	for _, part in ipairs(CollectionService:GetTagged(ZONE_TAG)) do
		if part:IsA("BasePart") and part:IsDescendantOf(Workspace) and insideZonePart(part, position) then
			return part
		end
	end
	return nil
end

ArenaBuilder._Ring = Ring -- TESTS / the kit (bug #11: Ring.CAST, Ring.RIG, Ring.DRUM, Ring.tagPocket)

return ArenaBuilder
