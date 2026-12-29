-- StormAltar (server): the Storm Altar lobby landmark from the player's own Stormfang art
-- (ARCHITECTURE_V3.md section 10, branding/stormfang-concept.webp: the crystal altar ring on dark storm clouds).
--
--   StormAltar.Build(lobbyInfo) -> CFrame   builds Model "StormAltar" under the lobby folder and returns the
--                                           altar CFrame (centre of the dais on the island's walking surface,
--                                           LookVector = towards the plaza). Safe to call again (rebuilds).
--   StormAltar.GetModel() -> Model | nil
--   StormAltar.GetCFrame() -> CFrame | nil
--   StormAltar.GetLanding() -> CFrame | nil  Phase 5 (6.2): where the Gate Court's Altar gate (GateService) puts a
--                                           player: on the island deck at the bridge end, 3 studs up, facing the altar
--   StormAltar.GetReturnPad() -> BasePart | nil  bug batch 2 #4: the invisible prompt anchor over the small return
--                                           portal beside the landing (GateService puts its "Travel" / "Plaza" prompt
--                                           on it: gate id "Plaza", back to the Gate Court)
--   StormAltar.Built                        Util.Signal; Fire() after every Build (GateService re-binds the return pad)
--   StormAltar.Used                        Util.Signal; Fire(player) when a player uses the altar's prompt
--
-- What it builds (all static; the client animates the showcase, ShowcaseController):
--   Island     a dark navy storm cloud sculpted with shared/Voxel.lua, as in the art: a storm-blue walking top
--              (DECK studs above the lobby) ringed by overlapping 2-stud-voxel billows (a lower outer row, a main
--              row and a bank piled up behind the dais; open towards the bridge) with lighter blue-grey tops and
--              pale grey-white highlights on a few crowns, over a hanging cumulus belly of 3-stud voxels (tiers of
--              lumps narrowing downwards), navy, darker underneath.
--   Dais       a ring of charcoal stone blocks (radius ~12) with bevelled lighter tops, stepped clusters and
--              stacked mounts by the crystals, scattered rubble; a segmented inner rim around a dark navy portal
--              disc with a softer heart and dim glowing runes.
--   Crystals   as in the art seen from its front (the plaza): the head crystal, the biggest (a stepped diamond with
--              two small side shards), rises at the far side behind the showcase, a medium pair flanks it, a
--              smaller pair stands at the near sides and a low diamond gem is set into the near stone. Every shard
--              is a pale Glass shell around an electric-cyan Neon core.
--   Showcase   StormfangShowcase: PetBuilder.Build(stormfang, { Detail = "High", Scale = 3 }), anchored, hovering
--              over the portal on its storm cloud, leaning forward (prowling) towards the plaza; tagged
--              "NC_Showcase" with the attributes PetId, PetParts, HoverAmp and Ready. An invisible collider keeps
--              players out of the big (non-colliding) pet.
--   Bridge     a stone bridge from the island to LobbyInfo.AltarDock (the street junction, whose inner rail
--              LobbyBuilder leaves open for it): a short level deck over the island edge, then a gentle ramp down
--              to the street height (no steps into the street). Low parapets with crystal lanterns, a storm
--              puff underneath.
--   Sign       Model StormAltarSign: a stone entrance gate standing on the street over the bridge's foot, its
--              12 x 6.4-stud poster facing the street (SurfaceGui at 50 px per stud in the cloud UI style: the
--              player's art Config.Art.StormfangImage in a 5.7-stud well, "STORM ALTAR" in 1.1-stud letters,
--              "Secret pets" and "Awakens soon" in 0.64-stud letters: readable from ~30 studs), low walls between
--              the bridge and the pillars, and a pixel-sized "STORM ALTAR" / "Secret pets" title tag above the
--              altar, readable from the plaza.
--   Prompt     ProximityPrompt "Storm Altar" (ActionText "Secret Roll", shop-area 16.17.3: the Secret roll happens here
--              only; was "Summon"). Phase 2 (gems): it opens the Shop on the
--              gems-only Secret roulette (OpenPanel("Shop", { RouletteId = Config.Gems.SecretRoulette.Id,
--              Currency = "Gems", FromAltar = true }), rate-limited per player; FromAltar only unlocks the client's card,
--              PetService checks the distance itself) when GemService.SecretRouletteState says "Open";
--              an account where PolicyService restricts paid random items gets a side toast that the Secret
--              Roulette is not available there; while the gem system is missing or still checking the account the
--              phase 1 side toast "The Storm Altar awakens soon: summon Secret pets with Gems!" is sent (toasts:
--              Notify, rate-limited per player).
--   Glow       lobby-shop (spec 5.11 b): Model PortalGlow beside the untouched Portal model (its prop_altar_portal
--              LayoutSig still matches): a crystal-cyan Neon GlowDisc (a 16-gon inside the rim, union radius <= 6.0,
--              its top 0.06 over the old disc top) with a lighter GlowHeart, GlowRing (16 cyan Neon segments on a ring of
--              centre radius 6.0, 0.35 over the disc top, pivot = the disc centre on the disc top: the layout of the
--              Blender key portal_altar_ring, whose Part fallback it is) tagged Config.Tags.Spin (SpinSeconds 6: the
--              client turns it), rising sparkles, a PointLight 1.5 / 24 and a sky beam (a Beam from 0.5 to 160 studs
--              up, FaceCamera, no texture, cyan to white, fading with height) so the altar is found from the plaza.
--   Return     bug batch 2 #4, lobby-shop (spec 5.11 c): Model ReturnPortal, RETURN_AHEAD studs out along the bridge
--              bearing and RETURN_SIDE to its side, facing the walk from the dais: beside the landing, clear of the
--              arrival spot, the 8-stud bridge lane and the island's rim clouds. Two flat navy Pad octagons (4 studs across, 0.2 high: the only colliding parts)
--              and a standing ring in the Return-gate green (Model Ring, Blender key portal_ring with its plinth top
--              0.05 under the octagons' top; its Part fallback: 13 green Neon segments on a ring 4.5 up over the pad and
--              two stone feet), never colliding or touching. Once the ring is dressed "Plaza" stands on a stone card (its
--              capitals 0.82 stud) on the mesh's SignFace (a SurfaceGui at 60 px per stud on a SignFace part), else a pixel
--              BillboardGui "To the Plaza" over the ring. Its "ReturnPrompt" anchor carries GateService's
--              prompt (no panel) and a PointLight 1.3 / 14. Spec 16.16: a PortalFx gate (GateId "Plaza") whose client vortex sits on the invisible VortexCenter part (the Part
--              ring's opening) or, once the client dressed the Ring (VortexMeshChild = "Ring"), VortexCenter x
--              VortexMeshOffset (the mesh's PortalCenter), sized VortexRadius / VortexMeshRadius, coloured VortexColor
--              (the ring's green).
--   Gem        lobby-shop (spec 5.7): Model WorldGem, "gems are spent here": a cut gem (Blender key gem_world, pivot the
--              girdle centre). shop-area (spec 16.17.4, spot 2 "Side crystal"): its centre 15 studs over the deck
--              straight above the medium crystal on the side away from the return ring (ahead 8.0 / side -9.2 in the
--              bridge frame at the default bearing), facing the walk, >= 2 studs of air over the crystal's tip: off the
--              deck where players stand, in view on arrival, >= 12 studs from both prompts, outside the
--              8-stud bridge lane. Part fallback Gem: one 4x4x4 Glass cube in rgb(84,196,246) turned 45 degrees on X and
--              Z, non-colliding, with a cyan PointLight 1.0 / 12. Tagged Config.Tags.Spin (SpinSeconds 8, BobStuds 0.6,
--              BobSeconds 3): the client turns and bobs it.
--   Lights     a few soft electric-blue PointLights with small ranges (portal, glow, return ring, gem, head crystal, gate).
-- No AltarSite: a free spot between the plaza and the plot ring road is searched (away from lobby parts, NPC spots
-- and the spawn), and the dock is found by raycasting for the street. Collision only on walkable parts (island
-- top and billows, dais stones, rim, disc, bridge, steps, gate, the return pads) plus the invisible showcase
-- collider. Part budget <= 500 without the showcase pet (tools/contract.json stormAltar). Plain Lua 5.1-compatible
-- syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldTag = require(Shared:WaitForChild("WorldTag")) -- (Pitch 2 item 04) the hanging header's stone board

local function optional(name)
	local module = Shared:FindFirstChild(name) or Shared:WaitForChild(name, 5)
	if not module then
		warn("[StormAltar] shared module missing: " .. name)
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	warn("[StormAltar] failed to load " .. name .. ": " .. tostring(result))
	return nil
end

local Voxel = optional("Voxel")
local PetBuilder = optional("PetBuilder")
local PetCatalog = optional("PetCatalog")
local WorldStyle = optional("WorldStyle")

local StormAltar = {}
StormAltar.Used = Util.Signal()
StormAltar.Built = Util.Signal() -- bug batch 2 #4: a (re)built altar has a new return pad

----------------------------------------------------------------------
-- Constants (studs; altar-local frame: origin = dais centre on the walking surface, -Z = front = the plaza)
----------------------------------------------------------------------
local MODEL_NAME = "StormAltar"
local SHOWCASE_TAG = "NC_Showcase"
local PET_ID = "stormfang"
local TOAST = "The Storm Altar awakens soon: summon Secret pets with Gems!"
local TOAST_RESTRICTED = "The Storm Altar's Secret Roulette is not available on your account."
local TOAST_COOLDOWN = 3 -- seconds between two toasts for the same player
local OPEN_COOLDOWN = 0.5 -- seconds between two "open the Secret roulette" for the same player
local SECRET_ROULETTE_ID = (type(Config.Gems) == "table" and type(Config.Gems.SecretRoulette) == "table"
	and type(Config.Gems.SecretRoulette.Id) == "string" and Config.Gems.SecretRoulette.Id) or "Secret"

local DECK = 3 -- the island's walking surface above the lobby walking height
local R_TOP = 23 -- walkable top radius
local RING_C, RING_D = 12.2, 3.2 -- stone ring: centre radius and radial depth (11 = 10.6 .. 13.8)
local RING_N = 22 -- stones around (one centred on the front, one on the back)
local RIM_R, RIM_D, RIM_H, RIM_N = 6.9, 1.6, 1.2, 14 -- inner portal rim
local DISC_S = 10.3 -- side of the four turned squares of the portal disc (union radius 6.2 .. 7.3)
local HOVER = 3.2 -- gap between the walking surface and the showcase's lowest point
local PROWL = math.rad(-8) -- forward lean of the showcase (nose down)
local BRIDGE_W = 8
local RAMP_LEVEL = 5 -- studs of level deck over the island edge before the ramp slopes down to the street
local GAP_HALF = 26 -- degrees kept free of rim billows around the bridge
local MAX_PARTS = 500
-- bug batch 2 #4: the return portal's centre in the bridge frame (studs out along the bridge bearing from the altar
-- centre, studs to the side); the stone ring ends at 13.8, the landing arrives at ~17 on the centre line. lobby-shop
-- (spec 5.11 c): the standing ring (9 x 9.5 x 3) needs room the old pad did not. Beside the landing the island's rim
-- clouds rise from ~11 studs off the centre line (the bridge gap is only ~26 degrees wide), so a ring facing the altar
-- (the spec's side 9) would stand in a billow. It stands at 16.5 / 8 instead and faces the walk from the dais
-- (RETURN_FACE: the centre line 14 studs out, just past the stone ring): its opening and sign turn to the path, its
-- bounds stay >= 5 studs off the centre line, inside the deck (r <= 22.8) and clear of the clouds and the stones.
local RETURN_AHEAD, RETURN_SIDE, RETURN_FACE, RETURN_PAD = 16.5, 8, 14, 4
-- lobby-shop (spec 5.11): the portal glow and the standing return ring
local PORTAL = {
	DiscTop = 0.1 + 0.2 / 2 + 3 * 0.004 + 0.06, -- the glow disc's top: 0.06 over the old DiscHeart's highest layer
	GlowSide = 8.4, -- the glow disc's squares (16-gon union radius 0.707 x 8.4 = 5.94 <= 6.0: inside the rim)
	HeartSide = 4.4,
	RingR = 6.0, -- the summon ring (Blender portal_altar_ring shares it): centre radius, height over the disc top, count
	RingUp = 0.35,
	RingN = 16,
	SpinSeconds = 6,
	BeamTop = 160, -- the sky beam's top (studs over the disc)
	ReturnUp = 4.5, -- the return ring's Part fallback: the opening's centre over the deck, its radius and count
	ReturnR = 3.8, -- (segments 0.7 x 0.7: the ring tops out 8.65 over the deck, the mesh's own top)
	ReturnN = 13,
	MeshDrop = 0.85, -- the portal_ring mesh pivot under the deck: its plinth top (1.0 up) ends 0.05 under the octagons
	SignFace = Vector3.new(0, 8.25, -1.25), -- the portal_ring manifest's SignFace attachment (the board's front; the card covers it)
	-- spec 16.16: the return ring's client vortex (PortalFxController's Fixed path). The Part fallback's segments have
	-- their inner faces 3.8 - 0.35 = 3.45 out; the mesh's opening (its PortalCenter attachment, 4.5 over its pivot) ends
	-- at the Neon rim's inner edge 2.5 out (blender/kit/props/lobby_shop.py RING_RIM). Both radii stay a little inside.
	MeshCenter = Vector3.new(0, 4.5, 0),
	VortexR = 3.3,
	VortexMeshR = 2.25,
}
-- lobby-shop (spec 5.7): the world gem. shop-area (spec 16.17.4, spot 2 "Side crystal"; the owner: "move it to other
-- location not where the players might stand"): no longer over the open deck beside the walk (15 out / 7.5 side, 3 studs
-- up) but Up studs over the deck straight above the medium crystal (CRYSTALS[HEAD +- CrystalStep] on the stone ring's
-- centre radius RING_C) on the side away from the return ring: at the default bearing 180 ring index 8, ahead 8.0 / side
-- -9.2 in the bridge frame. The crystal's tip is ~9.05 over the deck, so the turned cube's lowest corner (15 - 3.41)
-- clears it by ~2.5 (TipClear 2; ~1.9 at the bob's bottom, BobClear 1.4); 9.2 off the bridge's centre line (the lane 4
-- + the turning cube 3.46); >= 12 studs from both prompts; straight below it the stone ring and the crystal, no deck.
local GEM = {
	Up = 15, -- the gem's centre over the deck
	CrystalStep = 3, -- the medium crystals are HEAD - 3 and HEAD + 3
	TipClear = 2, -- the turned cube's lowest corner over the crystal's tip (the numbers above; tools/smoke checks it)
	BobClear = 1.4, -- ...at the bob's bottom
	Size = 4, -- the Part fallback: one Glass cube turned 45 degrees on X and Z
	SpinSeconds = 8,
	BobStuds = 0.6,
	BobSeconds = 3,
}
-- the entrance gate's poster (World text rule: a SurfaceGui at 50 px per stud, titles >= 1 stud, lines >= 0.6 stud; the
-- rule counts TextSize, which is the whole line in the engine: FredokaOne's capitals are 0.6 of it)
local POSTER_PPS = 50
local PANEL_W, PANEL_H = 12, 6.4 -- studs = 600 x 320 px
local PANEL_BOTTOM = 8.3 -- studs above the street: everyone walks under it
local GATE_HALF = 5.6 -- pillar centres from the bridge's centre line (the junction wedge is ~13.8 studs wide
-- at the street's inner edge: the pillars stand clear of the neighbouring plots' street slabs)
local PILLAR_W = 1.3
local PILLAR_TOP = 15.2
local PANEL_Z = -(PILLAR_W / 2 + 0.2) -- centre of the poster's stone frame, on the street face of the pillars

local MAT = Enum.Material
local FxSprites = require(Shared:WaitForChild("FxSprites")) -- the game's own particle sprites (kit B X1)

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local C = {
	-- storm cloud (ARCHITECTURE_V3.md section 10: navy #2e3a66 / #44507f / lighter #6b77a8 tops, white puffs)
	StormDeep = rgb(34, 43, 78),
	Storm = rgb(46, 58, 102),
	StormMid = rgb(68, 80, 127),
	StormTop = rgb(107, 119, 168),
	Walk = rgb(86, 98, 143),
	Floor = rgb(36, 44, 80),
	Puff = rgb(222, 228, 242),
	PuffLight = rgb(242, 244, 250),
	PuffDark = rgb(186, 194, 220),
	-- charcoal stone (the armour greys of the art)
	StoneDeep = rgb(42, 44, 51),
	Stone = rgb(75, 77, 87),
	StoneB = rgb(66, 68, 78),
	StoneC = rgb(84, 87, 98),
	StoneLight = rgb(112, 115, 126),
	Bevel = rgb(163, 166, 174),
	RimSide = rgb(58, 66, 102),
	RimTop = rgb(104, 112, 146),
	Disc = rgb(26, 32, 64),
	DiscInner = rgb(33, 42, 84),
	-- crystals and glow
	CrystalCore = rgb(63, 200, 255),
	GlowHeart = rgb(186, 236, 255), -- lobby-shop (spec 5.11 b): the summon glow's lighter heart
	Gem = rgb(84, 196, 246), -- lobby-shop (spec 5.7): the GUI gem's mid tone (Theme.Currency.Gems), the world gem
	-- lobby-shop (spec 5.11 c): the return ring in the Arena Return-gate green
	ReturnGreen = (WorldStyle and WorldStyle.Palette and WorldStyle.Palette.Accent and WorldStyle.Palette.Accent.Green) or rgb(96, 190, 140),
	CrystalGlass = rgb(70, 172, 252),
	Rune = rgb(64, 150, 236),
	Electric = rgb(70, 170, 255),
	Violet = rgb(122, 60, 255),
	White = rgb(255, 255, 255),
	Cyan = rgb(150, 224, 255),
}

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
local altarModel = nil
local altarCFrame = nil
local altarLanding = nil -- Phase 5: GetLanding()
local returnPad = nil -- bug batch 2 #4: GetReturnPad()
local lastToast = {} -- [player] = os.clock() of the last toast
local lastOpen = {} -- [player] = os.clock() of the last OpenPanel (Secret roulette)
local playersHooked = false

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x)
end

local function hash(a, b, seed)
	local h = (a * 73856093 + b * 19349663 + seed * 83492791) % 2147483647
	h = (h * 16807) % 2147483647
	h = (h * 16807) % 2147483647
	return h / 2147483647
end

local function angleDiff(a, b)
	local d = math.abs((a - b) % 360)
	if d > 180 then
		d = 360 - d
	end
	return d
end

-- Flat CFrame at pos looking (horizontally) at target.
local function flatLook(pos, target)
	local d = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if d.Magnitude < 1e-3 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, pos + d.Unit)
end

-- Altar-local polar placement: deg 0 = front (-Z), 90 = right (+X).
local function polarCF(A, deg, r, y)
	return A * CFrame.Angles(0, -math.rad(deg), 0) * CFrame.new(0, y or 0, -r)
end

local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- One anchored block. opts: Material, Collide, Transparency, Shadow, Query.
local function block(parent, name, cf, size, color, opts)
	opts = opts or {}
	local part
	if Voxel and Voxel.Box then
		part = Voxel.Box(nil, cf, size, color, opts.Material or MAT.SmoothPlastic)
	else
		part = Instance.new("Part")
		part.Anchored = true
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = opts.Material or MAT.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanTouch = false
	end
	part.Name = name
	part.CanCollide = opts.Collide == true
	part.CanQuery = opts.Collide == true or opts.Query == true
	part.CanTouch = false
	part.Transparency = opts.Transparency or 0
	if opts.Shadow ~= nil then
		part.CastShadow = opts.Shadow == true
	else
		part.CastShadow = math.max(size.X, size.Y, size.Z) >= 4
	end
	part.Parent = parent
	return part
end

local function invisible(parent, name, cf, size)
	return block(parent, name, cf, size or Vector3.new(1, 1, 1), C.Storm, { Transparency = 1, Shadow = false })
end

local function pointLight(parent, brightness, range)
	local l = Instance.new("PointLight")
	l.Name = "StormGlow"
	l.Color = C.Electric
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = parent
	return l
end

local function sparkles(parent, rate, speed, size)
	local e = Instance.new("ParticleEmitter")
	e.Name = "StormSparkles"
	FxSprites.Apply(e, "Sparkle")
	e.Color = ColorSequence.new(C.CrystalCore, C.Violet)
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Rate = rate
	e.Lifetime = NumberRange.new(1.6, 2.8)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(30, 30)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = parent
	return e
end

local function section(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		warn("[StormAltar] " .. name .. " failed: " .. tostring(err))
	end
	return ok
end

----------------------------------------------------------------------
-- Phase 6 (ARCHITECTURE_V3.md "## Phase 6" A7, owner art-lobby): Blender mesh dressing, exactly like LobbyBuilder's
-- Mesh.tag: the Part build stays (fallback + colliders + every name / prompt / sign); static subtrees are tagged with
-- MeshLibrary.Tag once their key has an uploaded id (empty MeshIds = nothing changes). Keys baked from this build carry
-- a manifest "LayoutSig" (part count + position / size sums relative to the altar CFrame) and are tagged only while
-- the live build matches it (the island's bridge gap follows the dock bearing).
----------------------------------------------------------------------
local Mesh = {
	Lib = nil,
	PuffParts = { "Body", "BodyLight", "Body_Light", "Cloud" }, -- a dressed storm puff's parts (kept by the bridge)
}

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

-- the same numbers as LobbyBuilder._Mesh.Signature (blender/kit/props/lobby_world.py computes them too)
function Mesh.Signature(target, origin)
	local inv = origin:Inverse()
	local n, a, b = 0, 0, 0
	local list = target:GetDescendants()
	list[#list + 1] = target
	for _, d in ipairs(list) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local p = inv * d.Position
			local sz = d.Size
			n = n + 1
			a = a + p.X + p.Y * 0.37 + p.Z * 0.61
			b = b + sz.X + sz.Y * 1.3 + sz.Z * 1.7
		end
	end
	return n, a, b
end

function Mesh.tag(target, key, origin, look, keep)
	if typeof(target) ~= "Instance" or typeof(origin) ~= "CFrame" then
		return false
	end
	local kit = StormAltar._Kit
	if type(kit) == "table" and type(kit.Targets) == "table" then
		kit.Targets[#kit.Targets + 1] = { Key = key, Target = target, Origin = origin, Look = look, Keep = keep }
	end
	local ML = Mesh.lib()
	if not ML or type(ML.Status) ~= "function" then
		return false
	end
	local okStatus, st = pcall(ML.Status, key)
	if not okStatus or st == "missing" then
		return false
	end
	local man = type(ML.Manifest) == "function" and ML.Manifest(key)
	local att = man and man.Attachments and man.Attachments.LayoutSig
	if att then
		local pos = att.Pos or att.pos
		if type(pos) ~= "table" then
			return false
		end
		local n, a, b = Mesh.Signature(target, origin)
		local tol = 0.05 + n * 1e-4
		if n ~= pos[1] or math.abs(a - pos[2]) > tol or math.abs(b - pos[3]) > tol then
			return false
		end
	end
	local tagLook = {}
	for k, v in pairs(look or {}) do
		tagLook[k] = v
	end
	tagLook.Offset = target:GetPivot():Inverse() * origin
	ML.Tag(target, key, tagLook, keep)
	return true
end

----------------------------------------------------------------------
-- Site: LobbyInfo.AltarSite / AltarDock, or a free spot at the lobby edge
----------------------------------------------------------------------
-- Every visible part of the lobby near the walking height as an oriented box (for the free-spot search).
local function obstacleBoxes(folder, top)
	local list = {}
	if typeof(folder) ~= "Instance" then
		return list
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local half = d.Size * 0.5
			local y = d.Position.Y
			if y + half.Magnitude > top - 30 and y - half.Magnitude < top + 40 then
				list[#list + 1] = { CF = d.CFrame, Half = half }
			end
		end
	end
	return list
end

-- Horizontal distance from p to the nearest obstacle box (capped at `cap`).
local function clearance(p, boxes, cap)
	local best = cap
	for i = 1, #boxes do
		local b = boxes[i]
		local q = b.CF:PointToObjectSpace(p)
		local dx = math.max(math.abs(q.X) - b.Half.X, 0)
		local dz = math.max(math.abs(q.Z) - b.Half.Z, 0)
		local d = math.sqrt(dx * dx + dz * dz)
		if d < best then
			best = d
			if best <= 0 then
				return 0
			end
		end
	end
	return best
end

-- A free spot between the plaza and the plot ring road, away from portals, machines, NPC spots and the spawn.
local function fallbackSite(lobbyInfo)
	local lobby = Config.Lobby or {}
	local origin = lobby.Origin or Vector3.new(0, 300, 0)
	local top = origin.Y
	local plazaR = (lobby.PlazaRadius or 110) + 6
	local streetIn = (lobby.SpotRingRadius or 300) - ((lobby.PlotSize or 72) / 2 + 4 + 14)
	local need = R_TOP + 6
	local r0 = math.max(plazaR + need + 8, (plazaR + streetIn) / 2)
	local shop = lobby.ShopOffset or Vector3.new(0, 0, -150)
	local prefer = math.deg(atan2(shop.Z, shop.X)) + 45
	local boxes = obstacleBoxes(lobbyInfo and lobbyInfo.Folder, top)
	local avoid = {}
	if type(lobbyInfo) == "table" then
		if type(lobbyInfo.NpcSpots) == "table" then
			for _, cf in ipairs(lobbyInfo.NpcSpots) do
				if typeof(cf) == "CFrame" then
					avoid[#avoid + 1] = cf.Position
				end
			end
		end
		if typeof(lobbyInfo.SpawnCFrame) == "CFrame" then
			avoid[#avoid + 1] = lobbyInfo.SpawnCFrame.Position
		end
	end
	local best, bestScore = nil, -math.huge
	for step = 0, 47 do
		local k = math.floor((step + 1) / 2) * ((step % 2 == 0) and 1 or -1)
		local deg = prefer + k * 7.5
		for _, r in ipairs({ r0, r0 - 10, r0 + 10 }) do
			if r - need > plazaR and r + need < streetIn - 4 then
				local a = math.rad(deg)
				local p = Vector3.new(origin.X + math.cos(a) * r, top, origin.Z + math.sin(a) * r)
				local score = clearance(p, boxes, need * 2)
				for _, q in ipairs(avoid) do
					local d = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Magnitude
					score = math.min(score, d - 12)
				end
				if score >= need then
					return flatLook(p, Vector3.new(origin.X, top, origin.Z))
				end
				if score > bestScore then
					best, bestScore = p, score
				end
			end
		end
	end
	if not best then
		local a = math.rad(prefer)
		best = Vector3.new(origin.X + math.cos(a) * r0, top, origin.Z + math.sin(a) * r0)
	end
	return flatLook(best, Vector3.new(origin.X, top, origin.Z))
end

-- Walkable ground (a collidable, upward-facing surface at the lobby height) under p, or nil.
local function groundAt(p, top, exclude)
	local ok, hit = pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		return Workspace:Raycast(Vector3.new(p.X, top + 12, p.Z), Vector3.new(0, -30, 0), params)
	end)
	if ok and hit and hit.Instance and hit.Instance.CanCollide and math.abs(hit.Position.Y - top) <= 1.5 then
		return hit.Position
	end
	return nil
end

-- Where a bridge can dock: the nearest walkable ground along the site's radial line, outwards first.
local function findDock(site, top, exclude)
	local centre = site.Position
	local back = -site.LookVector
	for _, dir in ipairs({ back, site.LookVector }) do
		for s = R_TOP + 4, R_TOP + 96, 2 do
			local hit = groundAt(centre + dir * s, top, exclude)
			if hit then
				return Vector3.new(hit.X, top, hit.Z)
			end
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Island: a dark navy voxel storm cloud
----------------------------------------------------------------------
local ISLAND_PALETTE = {
	Body = C.Storm,
	Body_Light = C.StormMid,
	Body_Dark = C.StormDeep,
	Billow = C.StormMid,
	Billow_Light = C.StormTop,
	Billow_Dark = C.Storm,
	Puff = C.PuffDark,
	PuffTop = C.Puff,
}

-- Four squares turned 22.5 degrees apart: a 16-gon (union radius 0.601 .. 0.707 x side) in four parts.
local function polygon16(parent, name, cf, side, height, color, opts)
	for k = 0, 3 do
		block(parent, name, cf * CFrame.new(0, k * 0.004, 0) * CFrame.Angles(0, math.rad(k * 22.5), 0), Vector3.new(side, height, side), color, opts)
	end
end

local function ellipsoid(g, x, y, z, rx, ry, rz, key, keep)
	Voxel.Shape(g, { Kind = "Ellipsoid", Center = { x, y, z }, Radius = { rx, ry, rz }, Key = key, KeepExisting = keep })
end

-- Puffy rim billows (studs / BV voxels), open towards the bridge. Three overlapping rows make one continuous
-- cauliflower ring (no separate "teeth"): a lower outer row that bulges out over the belly, the main row on the
-- edge of the walking top and a bank piled up behind the dais (the front stays low: the view from the plaza
-- stays open). Lighter blue-grey tops, navy undersides, pale highlights painted onto a few crowns.
local BV = 2
local function sculptRim(gapDeg, bv)
	local BV = bv or BV -- (the kit re-voxels the rim finer: StormAltar._Blueprint)
	local g = Voxel.NewGrid(16)
	local function billow(deg, r, y, rx, ry, key)
		local a = math.rad(deg)
		ellipsoid(g, math.sin(a) * r / BV, y / BV, -math.cos(a) * r / BV, rx / BV, ry / BV, rx / BV, key or "Billow", true)
	end
	-- main row: overlapping billows on the edge of the walking top
	local count = 17
	for i = 1, count do
		local deg = (i - 0.5) * 360 / count + (hash(i, 3, 9) - 0.5) * 8
		if angleDiff(deg, gapDeg) > GAP_HALF then
			local front = angleDiff(deg, 0) < 55
			local rx = 3.3 + hash(i, 5, 9) * 1.3
			local ry = front and (1.5 + hash(i, 6, 9) * 0.4) or (2.3 + hash(i, 6, 9) * 1.3)
			billow(deg, R_TOP - 0.9 + (hash(i, 4, 9) - 0.5) * 1.2, -0.7 + (hash(i, 7, 9) - 0.5) * 0.6, rx, ry)
		end
	end
	-- lower outer row: smaller bulges that round the island's side off into the belly
	for i = 1, 12 do
		local deg = (i - 0.25) * 360 / 12 + (hash(i, 13, 9) - 0.5) * 10
		if angleDiff(deg, gapDeg) > GAP_HALF - 6 then
			billow(deg, R_TOP + 0.9, -2.3 - hash(i, 14, 9) * 0.6, 2.9 + hash(i, 15, 9) * 0.8, 1.8 + hash(i, 16, 9) * 0.5)
		end
	end
	-- the bank behind the dais (the art's cloud wall behind the ring)
	for i = 1, 8 do
		local deg = 180 + (i - 4.5) * 17 + (hash(i, 8, 9) - 0.5) * 6
		if angleDiff(deg, gapDeg) > GAP_HALF + 6 then
			billow(deg, R_TOP - 0.2, 1.5 + hash(i, 10, 9) * 1.1, 2.4 + hash(i, 11, 9) * 0.9, 2.0 + hash(i, 12, 9) * 0.8)
		end
	end
	Voxel.Shade(g, { Only = { Billow = true }, Smooth = 3, Seed = 11, LightAt = 0.5, Dark = false })
	-- pale grey-white highlights on a few crowns (the art's lit cloud tops): a grey-blue cap, whiter on top
	for i, deg in ipairs({ -42, 38, 96, 140, 180, 222, 262, -96 }) do
		if angleDiff(deg, gapDeg) > GAP_HALF + 4 then
			local a = math.rad(deg)
			local r = R_TOP - 0.8
			local x, z = math.sin(a) * r / BV, -math.cos(a) * r / BV
			local y = (angleDiff(deg, 180) < 60) and 4.2 or 2.4
			Voxel.Shape(g, { Kind = "Ellipsoid", Center = { x, y / BV, z }, Radius = { 3.0 / BV, 2.4 / BV, 3.0 / BV }, Op = "Paint", OnlyKeys = { Billow_Light = true }, Key = "Puff" })
			Voxel.Shape(g, { Kind = "Ellipsoid", Center = { x, (y + 1.2) / BV, z }, Radius = { 1.8 / BV, 1.6 / BV, 1.8 / BV }, Op = "Paint", OnlyKeys = { Puff = true }, Key = "PuffTop" })
		end
	end
	return g
end

-- The belly under the walking top (3-stud voxels, top layer just under the walking surface): a hanging
-- cumulus, as wide as the rim at the top, then tiers of lumps that narrow downwards (a rounded, bumpy
-- underside instead of a flat slab); lighter where it faces up, navy, darker underneath.
local function sculptBelly(f)
	f = f or 1 -- the kit's finer grain: f voxels per 3-stud game voxel (StormAltar._Blueprint)
	local g = Voxel.NewGrid(8)
	local function ellipsoid(grid, x, y, z, rx, ry, rz, key, keep)
		Voxel.Shape(grid, { Kind = "Ellipsoid", Center = { x * f, y * f, z * f }, Radius = { rx * f, ry * f, rz * f }, Key = key, KeepExisting = keep })
	end
	ellipsoid(g, 0, -0.6, 0, 7.4, 1.2, 7.4, "Body")
	local function ring(n, r, y, rx, ry, seed, turn)
		for i = 1, n do
			local a = (i - 1) / n * math.pi * 2 + (turn or 0) + (hash(i, seed, 5) - 0.5) * 0.4
			local s = rx * (0.85 + hash(i, seed + 1, 5) * 0.3)
			ellipsoid(g, math.sin(a) * r, y + (hash(i, seed + 2, 5) - 0.5) * 0.5, -math.cos(a) * r, s, ry, s, "Body", true)
		end
	end
	ring(9, 6.3, -1.2, 2.4, 1.5, 20, 0.2) -- the bumpy outer silhouette under the rim
	ellipsoid(g, 0.3, -2.3, -0.2, 5.4, 1.4, 5.2, "Body", true)
	ring(7, 4.6, -2.8, 2.0, 1.3, 30, 0.6)
	ellipsoid(g, -0.2, -3.8, 0.4, 3.4, 1.3, 3.2, "Body", true)
	ring(4, 2.6, -4.3, 1.6, 1.1, 40, 1.1)
	ellipsoid(g, 0.4, -5.1, -0.2, 1.7, 1.0, 1.6, "Body", true)
	-- never above the walking surface
	local remove = {}
	for k in pairs(g.Cells) do
		local _, y = Voxel.Unpack(k)
		if y > 0 then
			remove[#remove + 1] = k
		end
	end
	for _, k in ipairs(remove) do
		g.Cells[k] = nil
		g.Count = g.Count - 1
	end
	Voxel.Shade(g, { Smooth = 2, Seed = 5, LightAt = 0.5, DarkAt = -0.25 })
	return g
end

-- Parts whose top reaches the walking surface collide; everything below is decoration.
local function collideTops(model, A)
	local inv = A:Inverse()
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local topY = (inv * part.CFrame).Position.Y + part.Size.Y / 2
			if topY >= -0.05 then
				part.CanCollide = true
				part.CanQuery = true
			end
		end
	end
end

local function buildIsland(parent, A, gapDeg)
	local m = newModel(parent, "Island")
	-- walking top: a 16-gon of storm blue (its points hide in the rim billows), the dark floor inside the ring
	polygon16(m, "WalkTop", A * CFrame.new(0, -1, 0), 32, 2, C.Walk, { Collide = true })
	polygon16(m, "Floor", A * CFrame.new(0, 0.01, 0), 19.4, 0.04, C.Floor, { Collide = true, Shadow = false })
	if not Voxel then
		-- no voxel kit: two plain navy slabs under the top
		block(m, "IslandBody", A * CFrame.new(0, -4, 0), Vector3.new(R_TOP * 1.7, 4, R_TOP * 1.7), C.Storm)
		block(m, "IslandBelly", A * CFrame.new(0, -8, 0), Vector3.new(R_TOP, 4, R_TOP), C.StormDeep)
		return m
	end
	local rim = Voxel.Build(sculptRim(gapDeg), {
		VoxelSize = BV,
		Palette = ISLAND_PALETTE,
		Name = "RimClouds",
		CFrame = A,
		MaxParts = 150,
		Keep = { "Puff", "PuffTop" },
	})
	collideTops(rim, A)
	rim.Parent = m
	local belly = Voxel.Build(sculptBelly(), {
		VoxelSize = 3,
		Palette = ISLAND_PALETTE,
		Name = "Belly",
		CFrame = A * CFrame.new(0, -2.55, 0), -- (0.05 under the rim's voxel layers: no flush faces)
		MaxParts = 52,
	})
	belly.Parent = m
	return m
end

----------------------------------------------------------------------
-- Crystals: square prisms turned 45 degrees (a diamond from the front), stepped pyramid tips,
-- a pale Glass shell around an electric-cyan Neon core
----------------------------------------------------------------------
local function crystalBlock(parent, cf, w, h)
	block(parent, "CrystalGlass", cf, Vector3.new(w, h, w), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.25, Shadow = false })
	if w > 0.5 then
		block(parent, "CrystalCore", cf, Vector3.new(w * 0.56, h * 0.98, w * 0.56), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
	end
end

-- base: bottom centre of the body, Y = the shard's axis. Returns the model and the tip height above base.
local function crystal(parent, base, w, h, tipSteps, tipH, footSteps, footH)
	local m = newModel(parent, "Crystal")
	local axis = base * CFrame.Angles(0, math.rad(45), 0)
	crystalBlock(m, axis * CFrame.new(0, h / 2, 0), w, h)
	local y = h
	for i = 1, tipSteps do
		local s = w * (1 - i / (tipSteps + 1))
		local sh = tipH / tipSteps
		crystalBlock(m, axis * CFrame.new(0, y + sh / 2, 0), s, sh)
		y = y + sh
	end
	local yb = 0
	for i = 1, footSteps or 0 do
		local s = w * (1 - i / ((footSteps or 0) + 1))
		local sh = (footH or 0) / footSteps
		crystalBlock(m, axis * CFrame.new(0, yb - sh / 2, 0), s, sh)
		yb = yb - sh
	end
	return m, y
end

----------------------------------------------------------------------
-- Dais: stone ring, mounts + crystals, inner rim, portal disc
----------------------------------------------------------------------
local STONE_COLORS = { C.Stone, C.StoneB, C.StoneC }

-- Crystal stones (ring index -> shard). As in the art seen from its front (the plaza): the head crystal, the
-- biggest (a diamond), rises at the far side behind the showcase, a medium pair flanks it, a smaller pair stands
-- at the near sides and a low diamond gem is set into the near stone (index 0, facing the plaza).
-- W = width, H = body height, Steps / Tip = stepped point, FootSteps / Foot = stepped lower point,
-- Lean = degrees outwards, Mount = height of the stacked mount stone.
local HEAD = RING_N / 2
local CRYSTALS = {
	[HEAD] = { W = 3.6, H = 5.8, Steps = 4, Tip = 3.9, FootSteps = 2, Foot = 1.4, Lean = 3, Mount = 2.6 },
	[HEAD - 3] = { W = 2.4, H = 3.4, Steps = 3, Tip = 2.4, Lean = 9, Mount = 3.2 },
	[HEAD + 3] = { W = 2.4, H = 3.4, Steps = 3, Tip = 2.4, Lean = 9, Mount = 3.2 },
	[HEAD - 7] = { W = 2.1, H = 2.6, Steps = 3, Tip = 1.8, Lean = 11, Mount = 2.8 },
	[HEAD + 7] = { W = 2.1, H = 2.6, Steps = 3, Tip = 1.8, Lean = 11, Mount = 2.8 },
}

local function buildRing(parent, A)
	local m = newModel(parent, "Ring")
	local step = 360 / RING_N
	local width = 2 * math.pi * RING_C / RING_N - 0.22
	local tops = {}
	for i = 0, RING_N - 1 do
		local deg = i * step
		local key = i
		local spec = CRYSTALS[key]
		local h = 1.6 + math.floor(hash(i, 1, 21) * 4) * 0.4
		if spec then
			h = spec.Mount - 0.9
		elseif key == 0 then
			h = 2.8 -- the near stone carries the gem
		end
		local color = STONE_COLORS[(i % #STONE_COLORS) + 1]
		-- neighbours overlap at the ring's inner edge: alternate stones sit 0.06 higher (no flush tops)
		h = h + (i % 2) * 0.06
		local cf = polarCF(A, deg, RING_C, h / 2)
		block(m, "Stone", cf, Vector3.new(width, h, RING_D), color, { Collide = true })
		-- bevelled top: a lighter inset cap
		block(m, "StoneCap", cf * CFrame.new(0, h / 2 + 0.1, 0), Vector3.new(width - 0.5, 0.2, RING_D - 0.5), C.StoneLight, { Collide = true, Shadow = false })
		local topY = h + 0.2
		if spec then
			-- stacked mount block for the crystal
			local mh = 0.9
			local mcf = polarCF(A, deg, RING_C, h + 0.2 + mh / 2)
			block(m, "Mount", mcf, Vector3.new(width * 0.74, mh, RING_D * 0.74), C.StoneB, { Collide = true })
			block(m, "MountCap", mcf * CFrame.new(0, mh / 2 + 0.08, 0), Vector3.new(width * 0.74 - 0.4, 0.16, RING_D * 0.74 - 0.4), C.Bevel, { Collide = true, Shadow = false })
			topY = h + 0.2 + mh + 0.16
		elseif hash(i, 2, 21) < 0.4 and not (CRYSTALS[(i + 1) % RING_N] or CRYSTALS[(i - 1) % RING_N]) then
			-- a smaller stone stacked off-centre (the broken, stepped silhouette of the art)
			local sh = 0.8
			local off = (hash(i, 3, 21) < 0.5) and -0.55 or 0.55
			local scf = polarCF(A, deg + off * 4, RING_C + 0.4, h + 0.2 + sh / 2)
			block(m, "StoneStack", scf, Vector3.new(width * 0.48, sh, RING_D * 0.56), C.StoneC, { Collide = true, Shadow = false })
		end
		tops[key] = topY
		-- the stones beside a crystal step up towards it (the clustered blocks of the art)
		if CRYSTALS[(i + 1) % RING_N] or CRYSTALS[(i - 1) % RING_N] then
			local toward = CRYSTALS[(i + 1) % RING_N] and 1 or -1
			local sh = 0.7 + hash(i, 4, 21) * 0.6
			local scf = polarCF(A, deg + toward * step * 0.22, RING_C - 0.3, h + 0.2 + sh / 2)
			block(m, "StoneStack", scf, Vector3.new(width * 0.5, sh, RING_D * 0.62), C.StoneC, { Collide = true, Shadow = false })
		end
	end
	-- scattered rubble around the outer foot of the ring
	for i = 1, 3 do
		local deg = i * 120 + 25 + hash(i, 7, 21) * 14
		local s = 0.7 + hash(i, 8, 21) * 0.5
		local cf = polarCF(A, deg, RING_C + RING_D / 2 + 0.9 + hash(i, 9, 21) * 0.8, s / 2) * CFrame.Angles(0, hash(i, 10, 21) * 1.2, 0)
		block(m, "Rubble", cf, Vector3.new(s, s, s), (i % 2 == 0) and C.StoneC or C.StoneB, { Shadow = false })
	end
	return m, tops
end

local function buildCrystals(parent, A, tops)
	local m = newModel(parent, "Crystals")
	local step = 360 / RING_N
	local headTip = nil
	for key, spec in pairs(CRYSTALS) do
		local deg = key * step
		local baseY = (tops[key] or (spec.Mount + 0.2)) - 0.25
		if spec.FootSteps then
			baseY = baseY + (spec.Foot or 0) -- a diamond: its lower point rests on the mount
		end
		-- lean outwards a little (-Z of the polar frame points away from the centre)
		local base = polarCF(A, deg, RING_C, baseY) * CFrame.Angles(-math.rad(spec.Lean), 0, 0)
		local _, tip = crystal(m, base, spec.W, spec.H, spec.Steps, spec.Tip, spec.FootSteps, spec.Foot)
		if key == HEAD then
			headTip = baseY + tip
			-- two small side shards leaning away from the big one
			local mountTop = tops[key] or (spec.Mount + 0.2)
			for _, s in ipairs({ -1, 1 }) do
				local side = polarCF(A, deg, RING_C + 0.3, mountTop - 0.3) * CFrame.new(s * 1.6, 0, 0) * CFrame.Angles(0, 0, -s * math.rad(26))
				crystal(m, side, 0.9, 1.0, 2, 0.9)
			end
		end
	end
	-- the low diamond gem set into the outer face of the near stone: a dark setting, a Glass rim, a Neon core
	local near = polarCF(A, 0, RING_C + RING_D / 2 + 0.05, 1.6) * CFrame.Angles(0, 0, math.rad(45))
	block(m, "GemSetting", near * CFrame.new(0, 0, 0.06), Vector3.new(2.3, 2.3, 0.4), C.StoneDeep, { Shadow = false })
	block(m, "GemRim", near * CFrame.new(0, 0, -0.12), Vector3.new(1.8, 1.8, 0.4), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.25, Shadow = false })
	block(m, "GemCore", near * CFrame.new(0, 0, -0.2), Vector3.new(1.1, 1.1, 0.4), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
	return m, headTip
end

local function buildPortal(parent, A)
	local m = newModel(parent, "Portal")
	-- inner rim: segmented stone band with lighter tops
	local width = 2 * math.pi * RIM_R / RIM_N + 0.12
	for i = 0, RIM_N - 1 do
		local deg = (i + 0.5) * 360 / RIM_N
		local cf = polarCF(A, deg, RIM_R, RIM_H / 2)
		block(m, "Rim", cf, Vector3.new(width, RIM_H, RIM_D), C.RimSide, { Collide = true, Shadow = false })
		block(m, "RimTop", cf * CFrame.new(0, RIM_H / 2 + 0.06, 0), Vector3.new(width - 0.1, 0.12, RIM_D - 0.36), C.RimTop, { Collide = true, Shadow = false })
	end
	-- the dark navy disc (four turned squares: a 16-gon whose corners hide under the rim) with a lighter heart
	polygon16(m, "Disc", A * CFrame.new(0, 0.08, 0), DISC_S, 0.2, C.Disc, { Collide = true, Shadow = false })
	polygon16(m, "DiscHeart", A * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, math.rad(11.25), 0), 6.2, 0.2, C.DiscInner, { Shadow = false })
	-- dim glowing runes around the heart and a small diamond in the middle
	for i = 0, 7 do
		local cf = polarCF(A, i * 45 + 22.5, 5.05, 0.22)
		block(m, "Rune", cf, Vector3.new(0.9, 0.06, 0.36), C.Rune, { Material = MAT.Neon, Transparency = 0.35, Shadow = false })
	end
	block(m, "Rune", A * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(1.3, 0.06, 1.3), C.Rune, { Material = MAT.Neon, Transparency = 0.25, Shadow = false })
	return m
end

-- lobby-shop (spec 5.11 b): the summon portal lights up. A sibling of the Portal model (which stays as it is, so its
-- prop_altar_portal LayoutSig still matches): a cyan Neon disc just over the old one with a lighter heart, the spinning
-- ring of 16 Neon segments around the rim (the Part fallback of Blender portal_altar_ring), sparkles, a light and a
-- sky beam. Nothing here collides (players stand on the old disc).
local function buildPortalGlow(parent, A)
	local m = newModel(parent, "PortalGlow")
	local top, h = PORTAL.DiscTop, 0.1
	local glow = { Material = MAT.Neon, Shadow = false }
	-- four turned squares whose highest layer tops out at DiscTop (polygon16 lifts each layer 0.004)
	polygon16(m, "GlowDisc", A * CFrame.new(0, top - h / 2 - 3 * 0.004, 0), PORTAL.GlowSide, h, C.CrystalCore, glow)
	for k = 0, 1 do
		local cf = A * CFrame.new(0, top + 0.016 + k * 0.004 - h / 2, 0) * CFrame.Angles(0, math.rad(11.25 + k * 45), 0)
		block(m, "GlowHeart", cf, Vector3.new(PORTAL.HeartSide, h, PORTAL.HeartSide), C.GlowHeart, glow)
	end
	-- the ring: pivot = the disc centre on the disc top (what the client turns it about and the mesh is placed on)
	local pivot = A * CFrame.new(0, top, 0)
	local ring = newModel(m, "GlowRing")
	local seg = Vector3.new(2 * PORTAL.RingR * math.tan(math.rad(180 / PORTAL.RingN)) + 0.08, 0.5, 0.3)
	for i = 0, PORTAL.RingN - 1 do
		local cf = pivot * CFrame.Angles(0, math.rad(i * 360 / PORTAL.RingN), 0) * CFrame.new(0, PORTAL.RingUp, -PORTAL.RingR)
		block(ring, "GlowSegment", cf, seg, C.CrystalCore, glow)
	end
	ring.WorldPivot = pivot
	ring:SetAttribute("SpinSeconds", PORTAL.SpinSeconds)
	if type(Config.Tags) == "table" and type(Config.Tags.Spin) == "string" then
		CollectionService:AddTag(ring, Config.Tags.Spin)
	end
	Mesh.tag(ring, "portal_altar_ring", pivot)
	-- one invisible anchor: the light, the sparkles and the sky beam (cyan at the disc, white and fading at the top)
	local core = invisible(m, "GlowCore", pivot)
	local light = pointLight(core, 1.5, 24)
	light.Name = "PortalGlowLight"
	light.Color = C.CrystalCore
	local rise = Instance.new("Attachment")
	rise.Name = "GlowSparkles"
	rise.CFrame = CFrame.new(0, 0.3, 0)
	rise.Parent = core
	sparkles(rise, 5, 3, 0.5)
	local base = Instance.new("Attachment")
	base.Name = "BeamBase"
	base.CFrame = CFrame.new(0, 0.5, 0)
	base.Parent = core
	local sky = Instance.new("Attachment")
	sky.Name = "BeamTop"
	sky.CFrame = CFrame.new(0, PORTAL.BeamTop, 0)
	sky.Parent = core
	local beam = Instance.new("Beam")
	beam.Name = "SkyBeam"
	beam.Attachment0 = base
	beam.Attachment1 = sky
	beam.FaceCamera = true
	beam.Texture = ""
	beam.Segments = 1
	beam.Color = ColorSequence.new(C.CrystalCore, C.White)
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	beam.Width0 = 3
	beam.Width1 = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Parent = core
	return m
end

----------------------------------------------------------------------
-- Bridge: island -> dock, deck at the island height over the junction rail, steps down onto the street
----------------------------------------------------------------------
local puffTemplate = nil

local function stormPuff()
	if puffTemplate ~= nil then
		return puffTemplate or nil
	end
	puffTemplate = false
	if not Voxel then
		return nil
	end
	local ok, model = pcall(function()
		local g = Voxel.NewGrid(8)
		Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 0, 0, 0 }, Radius = { 3.2, 1.5, 2.3 }, Key = "Body" })
		Voxel.Shape(g, { Kind = "Ellipsoid", Center = { 2.3, -0.5, 0.6 }, Radius = { 1.9, 1.3, 1.7 }, Key = "Body", KeepExisting = true })
		Voxel.Shade(g, { Smooth = 2, Seed = 4, Dark = false })
		return Voxel.Build(g, { VoxelSize = 1.4, Palette = ISLAND_PALETTE, Name = "StormPuff", MaxParts = 7 })
	end)
	if ok and model then
		puffTemplate = model
	else
		warn("[StormAltar] storm puff failed: " .. tostring(model))
	end
	return puffTemplate or nil
end

local function placePuff(parent, cf)
	local tpl = stormPuff()
	if not tpl then
		return
	end
	local m = tpl:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = cf * d.CFrame
		end
	end
	m.Parent = parent
	Mesh.tag(m, "cloud_storm_puff", cf) -- Phase 6
end

-- a stone post with a small crystal on top
local function lantern(parent, cf)
	block(parent, "LanternPost", cf * CFrame.new(0, 1.1, 0), Vector3.new(1.1, 2.2, 1.1), C.StoneB, { Collide = true, Shadow = false })
	local top = cf * CFrame.new(0, 2.2 + 0.45, 0) * CFrame.Angles(0, math.rad(45), 0)
	block(parent, "LanternGlass", top, Vector3.new(0.75, 0.9, 0.75), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.3, Shadow = false })
	block(parent, "LanternCore", top, Vector3.new(0.42, 0.86, 0.42), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
end

-- landing: island edge point, dock: street point (both world, any height). Returns the bridge model and the
-- ground CFrame of the entrance gate (on the street, just past the dock; LookVector = towards the street).
-- Profile: RAMP_LEVEL studs level at the island height, then a straight ramp down to the street height at the
-- dock, then a short level lip that rests on the junction (the junction's inner rail is left open for it).
local function buildBridge(parent, A, landing, dock)
	local deckTop = A.Position.Y + 0.1
	local street = dock.Y
	local endTop = street + 0.06
	local flatA = Vector3.new(landing.X, 0, landing.Z)
	local span = Vector3.new(dock.X, 0, dock.Z) - flatA
	local len = span.Magnitude
	if len < 10 then
		return nil
	end
	local dir = span.Unit
	local m = newModel(parent, "Bridge")
	local over = 1.2 -- the lip past the dock, resting on the street junction
	local level = math.min(RAMP_LEVEL, len * 0.3)
	local function topAt(s)
		if s <= level then
			return deckTop
		elseif s >= len then
			return endTop
		end
		return deckTop + (endTop - deckTop) * (s - level) / (len - level)
	end
	local function pointAt(s)
		local p = flatA + dir * s
		return Vector3.new(p.X, topAt(s), p.Z)
	end
	-- a segment frame: origin on the deck top at s0, -Z down the segment (tilted with the ramp)
	local function segFrame(s0, s1)
		return CFrame.lookAt(pointAt(s0), pointAt(s1))
	end
	local function segLen(s0, s1)
		return (pointAt(s1) - pointAt(s0)).Magnitude
	end

	-- deck: stone slabs with thin seams over a dark beam, per segment
	local slabIndex = 0
	for _, seg in ipairs({ { 0, level }, { level, len }, { len, len + over } }) do
		local cf = segFrame(seg[1], seg[2])
		local sLen = segLen(seg[1], seg[2])
		local slabs = math.max(1, math.floor(sLen / 7 + 0.5))
		local sl = sLen / slabs
		for i = 1, slabs do
			slabIndex = slabIndex + 1
			block(m, "Deck", cf * CFrame.new(0, -0.5, -(i - 0.5) * sl), Vector3.new(BRIDGE_W, 1, sl - 0.14), (slabIndex % 2 == 0) and C.StoneC or C.Stone, { Collide = true })
		end
		if sLen > 2 then
			block(m, "Beam", cf * CFrame.new(0, -1.4, -sLen / 2), Vector3.new(BRIDGE_W - 1.6, 0.9, sLen - 0.4), C.StoneDeep, { Shadow = false })
		end
	end

	-- low parapets (tilted with the deck) with upright crystal lanterns; they stop before the gate's walls
	local mid = (level + len) / 2
	local pieces = { { 1.75, level }, { level, mid - 0.55 }, { mid + 0.55, len - 1.2 } }
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (BRIDGE_W / 2 - 0.35)
		for _, p in ipairs(pieces) do
			local sa, sb = p[1], p[2]
			if sb - sa > 1 then
				local cf = segFrame(sa, sb)
				local l = segLen(sa, sb)
				local c = cf * CFrame.new(x, 0.55, -l / 2)
				block(m, "Parapet", c, Vector3.new(0.7, 1.1, l), C.StoneB, { Collide = true })
				block(m, "ParapetCap", c * CFrame.new(0, 0.62, 0), Vector3.new(0.9, 0.14, l), C.StoneLight, { Collide = true, Shadow = false })
			end
		end
		for _, s in ipairs({ mid }) do
			local p = pointAt(s) + CFrame.lookAt(Vector3.new(), dir).RightVector * x
			lantern(m, CFrame.lookAt(p, p + dir) * CFrame.new(0, -0.4, 0))
		end
	end

	-- a storm puff carries the ramp (under the deck: nothing pokes through it)
	for _, t in ipairs({ 0.55 }) do
		local p = pointAt(len * t)
		placePuff(m, CFrame.lookAt(p, p + dir) * CFrame.new(0, -2.8, 0) * CFrame.Angles(0, t * 5, 0))
	end
	-- the entrance gate stands on the street over the bridge's foot, its poster facing the street
	local g = flatA + dir * (len + 0.85)
	local gate = Vector3.new(g.X, street, g.Z)
	return m, CFrame.lookAt(gate, gate + dir)
end

----------------------------------------------------------------------
-- Sign: the entrance gate with its art panel (SurfaceGui) + a title tag above the altar
----------------------------------------------------------------------
local function frame(parent, name, pos, size, color)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color or C.White
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- Gate poster: a SurfaceGui of 600 x 320 px (PANEL_W x PANEL_H studs at 50 px per stud). World text rule: "STORM ALTAR"
-- in two 56 px lines (1.12 studs), "Secret pets" 34 px (0.68 stud) and "Awakens soon" 32 px (0.64 stud), so every line
-- reads from ~30 studs; the player's art fills a 284 px (5.7-stud) square well on the left.
-- (look review r1, M5; Pitch 2 item 04_world_ui B "Stone tags": the rounded navy gradient card, the blue gloss title bar
-- and the violet gloss pill went) the HUD's card tier on the gate: a stone card (a 6 px mitred wood edge, an 8 px violet lip:
-- the altar's role colour), the art in a sunk pet well (3 px wood edge), the title in the kit's brown ink on the stone, the
-- violet "Secret pets" plank and the muted caption. No outline on a panel (kit B): the ink reads on its own face.
local function panelGui(board)
	local Sign = Theme.Sign
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PosterGui"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = POSTER_PPS
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Adornee = board

	local card = frame(gui, "Card", UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12), Sign.Stone)
	WorldTag.Block(card, Sign.Stone, Sign.Violet, Sign.Wood, 6, 8)

	-- the player's art in a sunk pet well (left)
	local well = frame(card, "ArtWell", UDim2.fromOffset(12, 12), UDim2.fromOffset(284, 280), Sign.PetWell)
	WorldTag.Block(well, Sign.PetWell, Sign.StoneLip, Sign.Wood, 3, 5)
	well.ZIndex = 2
	local art = Instance.new("ImageLabel")
	art.Name = "StormfangArt"
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.new(0.5, 0, 0.5, -2)
	art.Size = UDim2.new(1, -12, 1, -17)
	art.Image = Config.Art and Config.Art.StormfangImage or ""
	art.ScaleType = Enum.ScaleType.Fit
	art.ZIndex = 3
	art.Parent = well

	-- right column (x 308..572): the title on the stone, the "Secret pets" plank, the phase 1 caption
	local colX, colW = 308, 264
	local bar = frame(card, "TitleBar", UDim2.fromOffset(colX, 12), UDim2.fromOffset(colW, 140), Sign.Stone)
	bar.BackgroundTransparency = 1
	local title = WorldTag.Text(bar, "Title", "STORM\nALTAR", "Title", 56, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -10), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3,
	})
	title.LineHeight = 0.9

	local pill = frame(card, "SecretPill", UDim2.fromOffset(colX + 3, 164 + 3), UDim2.fromOffset(colW - 6, 58 - 6), Sign.Violet)
	WorldTag.Block(pill, Sign.Violet, Sign.VioletLip, Sign.Wood, 3, 5)
	pill.ZIndex = 2
	WorldTag.Text(pill, "Subtitle", "Secret pets", "Title", 34, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -5), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
	})
	WorldTag.Text(card, "Caption", "Awakens soon", "Body", 32, Sign.TextMuted, {
		Position = UDim2.fromOffset(colX, 232), Size = UDim2.fromOffset(colW, 48), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
	})

	gui.Parent = board
	return gui
end

-- Title tag above the altar (readable from the plaza and the street). World text rule: a PIXEL-sized billboard,
-- so its lines keep their on-screen size at any distance.
-- (Pitch 2 item 04_world_ui: the owner's pick B "Stone tags" with A's hanging board for the place headers; the navy glass
-- card with the electric edge, the gloss and the gradient went) a wood beam (TAG.Beam px, its lit top and dark bottom
-- lines) with two ropes down to the stone board (a TAG.Edge px wood edge, the stone lip, two nail heads), "STORM ALTAR"
-- (Title, TAG_TITLE px) over "Secret pets" (Heading, TAG_SUB px, muted) in the kit's brown ink, and under the board on two
-- thin ropes the violet "Secret Roulette" plank (the altar's role colour, TAG_PILL px). Every size is the mock-up's
-- (pitch_04_world_ui.py header_board "A"); the board is as wide as the measured title plus its margins.
local TAG_TITLE, TAG_SUB, TAG_PILL = 44, 22, 18
local TAG = { Beam = 14, Drop = 16, Margin = 31, Edge = 5, Lip = 5, BoardH = 103, PillGap = 8, PillH = 30, PillEdge = 2, PillLip = 4, Rope = 6, PillRope = 3, Nail = 8 }
local function titleTag(anchor)
	local Sign = Theme.Sign
	local titleW = Theme.Measure("STORM ALTAR", "Title", TAG_TITLE).X
	local w = math.ceil(titleW + 2 * TAG.Margin) -- the board, its edges included
	local pw = math.ceil(Theme.Measure("Secret Roulette", "Heading", TAG_PILL).X + 22)
	local beamW = w + 44
	local boardY = TAG.Beam + TAG.Drop
	local pillY = boardY + TAG.BoardH + TAG.PillGap
	local H = pillY + TAG.PillH
	local gui = Instance.new("BillboardGui")
	gui.Name = "TitleTag"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(beamW, H)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = 140 -- (ring12) was 150: the island floats beside the plaza now, 144 studs from the title screen's camera
	gui.ClipsDescendants = false
	gui.Adornee = anchor
	-- (look review r1, M4: 429 px was wider than a 390 px phone) the content sits in Root; the client fits it to each
	-- screen (WorldTag.MarkFit / WorldTag.Fit: the screen factor, less on a narrow phone)
	local root = frame(gui, "Root", UDim2.fromOffset(0, 0), UDim2.fromOffset(beamW, H), Sign.Stone)
	root.BackgroundTransparency = 1

	local function box(parent, name, x, y, bw, bh, colour, z)
		local f = frame(parent, name, UDim2.fromOffset(x, y), UDim2.fromOffset(bw, bh), colour)
		f.BackgroundTransparency = 0
		f.ZIndex = z or 1
		return f
	end
	-- the beam
	local beam = box(root, "Beam", 0, 0, beamW, TAG.Beam, Sign.Wood, 2)
	box(beam, "Lit", 0, 0, beamW, 2, Sign.WoodLight, 2)
	box(beam, "Shade", 0, TAG.Beam - 3, beamW, 3, Sign.WoodDark, 2)
	-- the ropes (behind the board)
	local bx = math.floor((beamW - w) / 2)
	for _, rx in ipairs({ bx + 22, bx + w - 22 - TAG.Rope }) do
		box(root, "Rope", rx, TAG.Beam, TAG.Rope, TAG.Drop + 8, Sign.Post, 1)
	end
	-- the stone board (the face inside its wood edge)
	local board = box(root, "Board", bx + TAG.Edge, boardY + TAG.Edge, w - 2 * TAG.Edge, TAG.BoardH - 2 * TAG.Edge, Sign.Stone, 3)
	WorldTag.Block(board, Sign.Stone, Sign.StoneLip, Sign.Wood, TAG.Edge, TAG.Lip)
	for _, nx in ipairs({ 4, w - 2 * TAG.Edge - 4 - TAG.Nail }) do
		box(board, "Nail", nx, 4, TAG.Nail, TAG.Nail, Sign.WoodDark, 4)
	end
	WorldTag.Text(board, "Title", "STORM ALTAR", "Title", TAG_TITLE, Sign.Text, {
		Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 46), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4,
	})
	WorldTag.Text(board, "Subtitle", "Secret pets", "Heading", TAG_SUB, Sign.TextMuted, {
		Position = UDim2.fromOffset(0, 8 + 46), Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4,
	})
	-- the violet plank on two thin ropes
	local px = bx + math.floor((w - pw) / 2)
	for _, rx in ipairs({ px + 10, px + pw - 10 - TAG.PillRope }) do
		box(root, "Rope", rx, boardY + TAG.BoardH, TAG.PillRope, TAG.PillGap + 2, Sign.Post, 1)
	end
	local pill = box(root, "Pill", px + TAG.PillEdge, pillY + TAG.PillEdge, pw - 2 * TAG.PillEdge, TAG.PillH - 2 * TAG.PillEdge, Sign.Violet, 3)
	WorldTag.Block(pill, Sign.Violet, Sign.VioletLip, Sign.Wood, TAG.PillEdge, TAG.PillLip)
	WorldTag.Text(pill, "Label", "Secret Roulette", "Heading", TAG_PILL, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -TAG.PillLip), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4,
	})
	WorldTag.MarkFit(gui, root, beamW, H)
	gui.Parent = anchor
	return gui
end

-- The stone entrance gate on the street, over the bridge's foot. cf: ground centre (the street surface),
-- LookVector = towards the street (the poster's face). Two charcoal pillars with crystal tips carry a lintel;
-- the poster hangs between them PANEL_BOTTOM studs up, in a light stone frame; low walls close the gaps between
-- the bridge and the pillars (the junction's inner rail is open here).
local function buildGate(parent, cf)
	local m = newModel(parent, "Gate")
	local px = GATE_HALF
	local pillarH = PILLAR_TOP + 0.6 -- from 0.6 under the street surface (rests in the junction planks)
	for _, side in ipairs({ -1, 1 }) do
		block(m, "GatePillar", cf * CFrame.new(side * px, PILLAR_TOP - pillarH / 2, 0), Vector3.new(PILLAR_W, pillarH, PILLAR_W), C.Stone, { Collide = true })
		block(m, "GatePlinth", cf * CFrame.new(side * px, 0.28, 0), Vector3.new(PILLAR_W + 0.6, 1.86, PILLAR_W + 0.6), C.StoneDeep, { Collide = true })
		-- a low wall from the bridge's edge to the pillar
		local wallW = px - PILLAR_W / 2 - BRIDGE_W / 2
		if wallW > 0.3 then
			local wcf = cf * CFrame.new(side * (BRIDGE_W / 2 + wallW / 2), 0.35, 0)
			block(m, "GateWall", wcf, Vector3.new(wallW, 1.9, 1), C.StoneB, { Collide = true })
			block(m, "GateWallCap", wcf * CFrame.new(0, 1.02, 0), Vector3.new(wallW, 0.16, 1.2), C.StoneLight, { Collide = true, Shadow = false })
		end
		-- a crystal on the lintel above each pillar
		local tip = cf * CFrame.new(side * px, PILLAR_TOP + 1.45, 0) * CFrame.Angles(0, math.rad(45), 0)
		block(m, "GateGemGlass", tip, Vector3.new(0.9, 1.6, 0.9), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.25, Shadow = false })
		local core = block(m, "GateGemCore", tip, Vector3.new(0.52, 1.5, 0.52), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
		pointLight(core, 0.8, 9)
	end
	local panelY = PANEL_BOTTOM + PANEL_H / 2
	-- lintel across the pillar tops; the poster's stone frame hangs from it on the street face of the pillars
	block(m, "GateLintel", cf * CFrame.new(0, PILLAR_TOP + 0.35, PANEL_Z / 2), Vector3.new(2 * px + PILLAR_W + 0.8, 0.7, PILLAR_W - PANEL_Z + 0.2), C.StoneLight, { Collide = true })
	local frameH = PILLAR_TOP - PANEL_BOTTOM + 0.4
	block(m, "GateFrame", cf * CFrame.new(0, PILLAR_TOP - frameH / 2, PANEL_Z), Vector3.new(PANEL_W + 0.6, frameH, 0.4), C.StoneLight, { Shadow = false })
	-- the back of the frame between the pillars, with a diamond emblem (seen from the island)
	block(m, "GateBack", cf * CFrame.new(0, panelY, PANEL_Z + 0.25), Vector3.new(2 * px - PILLAR_W, PANEL_H - 0.4, 0.1), C.StoneB, { Shadow = false })
	local emblem = cf * CFrame.new(0, panelY, PANEL_Z + 0.4) * CFrame.Angles(0, 0, math.rad(45))
	block(m, "GateGemGlass", emblem, Vector3.new(1.8, 1.8, 0.3), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.25, Shadow = false })
	block(m, "GateGemCore", emblem * CFrame.new(0, 0, 0.06), Vector3.new(1.1, 1.1, 0.3), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
	local gem = cf * CFrame.new(0, PILLAR_TOP + 1.25, PANEL_Z) * CFrame.Angles(0, 0, math.rad(45))
	block(m, "GateGemGlass", gem, Vector3.new(1.3, 1.3, 0.6), C.CrystalGlass, { Material = MAT.Glass, Transparency = 0.25, Shadow = false })
	block(m, "GateGemCore", gem * CFrame.new(0, 0, -0.08), Vector3.new(0.8, 0.8, 0.6), C.CrystalCore, { Material = MAT.Neon, Shadow = false })
	local board = block(m, "GatePanel", cf * CFrame.new(0, panelY, PANEL_Z - 0.25), Vector3.new(PANEL_W, PANEL_H, 0.3), C.Storm, { Shadow = false })
	panelGui(board)
	return m
end

-- gateCF: ground centre of the entrance gate (LookVector = towards the street), or nil.
local function buildSign(parent, A, gateCF, titleY)
	local m = newModel(parent, "StormAltarSign")
	if not gateCF then
		-- no bridge: a free-standing gate at the island's back edge
		local back = -A.LookVector
		local p = A.Position + back * (R_TOP - 5)
		gateCF = flatLook(p, p + back)
	end
	buildGate(m, gateCF)
	-- title tag above the showcase
	local anchor = invisible(m, "TitleAnchor", A * CFrame.new(0, titleY, 0))
	titleTag(anchor)
	return m
end

----------------------------------------------------------------------
-- Showcase: the big Stormfang
----------------------------------------------------------------------
local function stormfangDef()
	local def = nil
	if PetCatalog and type(PetCatalog.Get) == "function" then
		local ok, result = pcall(PetCatalog.Get, PET_ID)
		if ok and type(result) == "table" then
			def = result
		end
	end
	if not def then
		-- the catalog entry is not there (yet): a neutral look of the species
		def = { Id = PET_ID, Name = "Stormfang", Rarity = "Secret", Look = { Species = "Stormfang", WingStyle = "StormCloud" } }
	end
	return def
end

-- Lowest / highest point and horizontal reach of a model's parts relative to `origin`.
local function extents(model, origin)
	local lo, hi, reach = math.huge, -math.huge, 0
	local inv = origin:Inverse()
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local cf = inv * d.CFrame
			local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
			local s = d.Size
			local hy = (math.abs(r10) * s.X + math.abs(r11) * s.Y + math.abs(r12) * s.Z) / 2
			local hx = (math.abs(r00) * s.X + math.abs(r01) * s.Y + math.abs(r02) * s.Z) / 2
			local hz = (math.abs(r20) * s.X + math.abs(r21) * s.Y + math.abs(r22) * s.Z) / 2
			local p = cf.Position
			lo = math.min(lo, p.Y - hy)
			hi = math.max(hi, p.Y + hy)
			reach = math.max(reach, math.abs(p.X) + hx, math.abs(p.Z) + hz)
		end
	end
	if lo == math.huge then
		return nil
	end
	return lo, hi, reach
end

-- The finished, placed Stormfang showcase pet (not parented) and its extents, or nil.
local function makeShowcasePet(A)
	local def = stormfangDef()
	local ok, pet = pcall(PetBuilder.Build, def, { Detail = "High", Scale = 3 })
	if not ok or typeof(pet) ~= "Instance" then
		warn("[StormAltar] Stormfang showcase failed: " .. tostring(pet))
		return nil
	end
	pet.Name = "StormfangShowcase"
	pet:PivotTo(CFrame.new())
	local lo, hi, reach = extents(pet, CFrame.new())
	lo, hi, reach = lo or -4, hi or 5, reach or 4.5
	-- hover over the portal, leaning forward (prowling) about the bottom centre
	local pose = A * CFrame.new(0, HOVER, 0) * CFrame.Angles(PROWL, 0, 0) * CFrame.new(0, -lo, 0)
	pet:PivotTo(pose)
	local parts = 0
	for _, d in ipairs(pet:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			parts = parts + 1
		end
	end
	pet:SetAttribute("PetId", def.Id or PET_ID)
	pet:SetAttribute("PetParts", parts)
	pet:SetAttribute("HoverAmp", 0.45)
	pet:SetAttribute("Ready", true)
	CollectionService:AddTag(pet, SHOWCASE_TAG)
	return pet, lo, hi, reach
end

-- Returns the showcase model (or nil) and the height of its top above the walking surface.
local function buildShowcase(parent, A)
	if not PetBuilder or type(PetBuilder.Build) ~= "function" then
		warn("[StormAltar] PetBuilder is unavailable: no Stormfang showcase")
		return nil, HOVER + 10
	end
	local pet, lo, hi, reach = makeShowcasePet(A)
	if not pet then
		return nil, HOVER + 10
	end
	pet.Parent = parent
	-- Phase 6: the mesh Stormfang replaces this Part build once its keys load after boot (same name, same place;
	-- the clients' ShowcaseController picks the new tagged model up). Empty MeshIds = nothing.
	if type(PetBuilder.SwapWhenReady) == "function" then
		pcall(PetBuilder.SwapWhenReady, pet, stormfangDef(), { Detail = "High", Scale = 3 }, function()
			return (makeShowcasePet(A))
		end)
	end

	-- one invisible collider keeps players out of the big (non-colliding) pet
	local height = HOVER + (hi - lo)
	local radius = math.min(math.max(reach * 0.8, 3.5), RIM_R - 0.6)
	local col = block(parent, "ShowcaseCollider", A * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, radius * 2, radius * 2), C.Storm, { Collide = true, Transparency = 1, Shadow = false })
	col.Shape = Enum.PartType.Cylinder
	col.CanQuery = false
	return pet, height
end

----------------------------------------------------------------------
-- Prompt, lights, sparkles
----------------------------------------------------------------------
-- A side toast for that player (rate-limited per player: TOAST_COOLDOWN).
local function notify(player, text)
	local now = os.clock()
	local last = lastToast[player]
	if last and now - last < TOAST_COOLDOWN then
		return
	end
	lastToast[player] = now
	local ok, remote = pcall(Remotes.Get, "Notify")
	if ok and remote and player.Parent then
		remote:FireClient(player, text or TOAST, "info", 5)
	end
end

-- GemService (Phase 2) is optional and loaded after this module: looked up when the prompt is used.
local gemModule = nil
local function gemService()
	if gemModule then
		return gemModule
	end
	local inst = script.Parent and script.Parent:FindFirstChild("GemService")
	if not inst then
		return nil
	end
	local ok, result = pcall(require, inst)
	if ok and type(result) == "table" then
		gemModule = result
		return result
	end
	return nil
end

-- "Open" | "Restricted" | "Checking" | "Unavailable" (no GemService: the phase 1 behaviour)
local function secretState(player)
	local gems = gemService()
	if not gems or type(gems.SecretRouletteState) ~= "function" then
		return "Unavailable"
	end
	local ok, state = pcall(gems.SecretRouletteState, player)
	if ok and type(state) == "string" then
		return state
	end
	return "Unavailable"
end

-- Opens the Shop on the gems-only Secret roulette (no Tab: the Shop picks the tab that holds that roulette). shop-area
-- (spec 16.17.3): FromAltar = true unlocks the Shop's Secret card on the client; the server never reads it
-- (PetService.BuyRoulette checks the player's own character against Config.AtAltar).
local function openSecretRoulette(player)
	local now = os.clock()
	local last = lastOpen[player]
	if last and now - last < OPEN_COOLDOWN then
		return
	end
	lastOpen[player] = now
	local ok, remote = pcall(Remotes.Get, "OpenPanel")
	if ok and remote and player.Parent then
		remote:FireClient(player, "Shop", { RouletteId = SECRET_ROULETTE_ID, Currency = "Gems", FromAltar = true })
	end
end

local function onAltarUsed(player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
		return
	end
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return
	end
	local state = secretState(player)
	if state == "Open" then
		openSecretRoulette(player)
	elseif state == "Restricted" then
		notify(player, TOAST_RESTRICTED)
	else
		notify(player, TOAST) -- the gem system is missing or still checking this account
	end
	StormAltar.Used:Fire(player)
end

-- lobby-shop (spec 5.11 c): the return ring's sign (World text rule). Dressed with the portal_ring mesh: a SurfaceGui on
-- an invisible SignFace part whose front face sits 0.02 proud of the mesh's SignFace attachment. (hc-playbugs1, the owner's
-- pick A of 2026-12-26: "PLAZA" in outlined white on the mesh's navy board was hard to read, its capitals 0.58 stud and
-- the outline gluing them together) the kit's stone card fills the whole opening of the mesh's stone frame, 4.5 x 1.5
-- studs, over the navy board and its trim line: 270 x 90 px at 60 px per stud, a 5 px wood edge, a 7 px lip in the ring's
-- green, the destination in brown ink with no outline. TextSize is the whole line in the engine and FredokaOne's capitals are
-- 0.6 of it: 82 px = capitals of 49 px, 0.82 stud. The Part fallback: a pixel BillboardGui "To the Plaza" over the ring.
local function plazaSign(parent, anchor, origin, dressed)
	local Sign = Theme.Sign
	if dressed then
		local face = block(parent, "SignFace", origin * CFrame.new(PORTAL.SignFace) * CFrame.new(0, 0, -0.02 + 0.05), Vector3.new(4.5, 1.5, 0.1), Sign.Stone, { Transparency = 1, Shadow = false })
		local board = Instance.new("SurfaceGui")
		board.Name = "PlazaSign"
		board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		board.Face = Enum.NormalId.Front
		board.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		board.PixelsPerStud = 60
		board.LightInfluence = 0
		board.Adornee = face
		local plate = frame(board, "Plate", UDim2.fromOffset(5, 5), UDim2.new(1, -10, 1, -10), Sign.Stone)
		WorldTag.Block(plate, Sign.Stone, C.ReturnGreen, Sign.Wood, 5, 7)
		-- centred over the lip; the label is bigger than the plate (room for its whole line, nothing is drawn out there)
		WorldTag.Text(plate, "Text", "Plaza", "Title", 82, Sign.Text, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -3.5), Size = UDim2.new(1, 48, 0, 82),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
		})
		board.Parent = face
		return board
	end
	-- (look review r1, M5: the navy gradient capsule with the green stroke went) a stone tag: a 3 px mitred wood edge, a
	-- 5 px lip in the return ring's green, "To the Plaza" in the kit's brown ink (no outline on a panel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlazaSign"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- 16 px of stone each side of the measured line, inside the 3 px edge (200 px left the words touching the wood)
	local okM, textW = pcall(function()
		return Theme.Measure("To the Plaza", "Title", 26).X
	end)
	gui.Size = UDim2.fromOffset(math.max(200, math.ceil(okM and textW or 0) + 2 * 16 + 6), 50)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 7.2, 0) -- 9.7 over the deck: above the ring's top (8.6)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	gui.Adornee = anchor
	local plate = frame(gui, "Plate", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Sign.Stone)
	WorldTag.Block(plate, Sign.Stone, C.ReturnGreen, Sign.Wood, 3, 5)
	WorldTag.Text(plate, "Text", "To the Plaza", "Title", 26, Sign.Text, {
		Size = UDim2.new(1, 0, 1, -5), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
	})
	gui.Parent = anchor
	return gui
end

-- bug batch 2 #4 (the player: "add also a small portal from storm altar to lobby"): the return portal beside the
-- landing. gapDeg = the bridge bearing (altar-local degrees). The floor is a navy octagon (two turned squares, the only
-- colliding parts: 0.2 high, walked over, never in the way) with a darker heart. lobby-shop (spec 5.11 c): over it
-- stands a ring in the Return-gate green facing the path (Model Ring: Blender key portal_ring, sunk MeshDrop under
-- the deck; its Part fallback 13 Neon segments on two stone feet), nothing of it colliding or touching. Returns the
-- invisible prompt anchor (GateService adds the prompt).
local function buildReturnPortal(parent, A, gapDeg)
	local m = newModel(parent, "ReturnPortal")
	local spot = (polarCF(A, gapDeg, RETURN_AHEAD) * CFrame.new(RETURN_SIDE, 0, 0)).Position
	-- flat on the walking surface, facing the walk from the dais (the bridge's centre line RETURN_FACE studs out)
	local cf = flatLook(spot, polarCF(A, gapDeg, RETURN_FACE).Position)
	local size = Vector3.new(RETURN_PAD / 1.0824, 0.2, RETURN_PAD / 1.0824) -- the octagon's corners are RETURN_PAD apart
	block(m, "Pad", cf * CFrame.new(0, 0.1, 0), size, C.Disc, { Collide = true, Shadow = false })
	block(m, "Pad", cf * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, math.rad(45), 0), size, C.Disc, { Collide = true, Shadow = false })
	block(m, "Heart", cf * CFrame.new(0, 0.205, 0) * CFrame.Angles(0, math.rad(22.5), 0), Vector3.new(1.9, 0.02, 1.9), C.DiscInner, { Shadow = false })
	-- the standing ring's Part fallback: segments round the opening's centre in the ring's plane (cf's XY plane)
	local ring = newModel(m, "Ring")
	local n, rr = PORTAL.ReturnN, PORTAL.ReturnR
	local seg = Vector3.new(2 * rr * math.tan(math.rad(180 / n)) + 0.08, 0.7, 0.7)
	local mid = cf * CFrame.new(0, PORTAL.ReturnUp, 0)
	for k = 0, n - 1 do
		block(ring, "RingSegment", mid * CFrame.Angles(0, 0, -math.rad(k * 360 / n)) * CFrame.new(0, rr, 0), seg, C.ReturnGreen, { Material = MAT.Neon, Shadow = false })
	end
	-- two stone feet under the ring's sides, outside the 4x6x4 box over the pad (inner faces 2.9 studs out)
	for _, s in ipairs({ -1, 1 }) do
		block(ring, "PortalFoot", cf * CFrame.new(s * 3.5, 1.45, 0), Vector3.new(1.2, 2.9, 1.2), C.StoneB, { Shadow = false })
	end
	local origin = cf * CFrame.new(0, -PORTAL.MeshDrop, 0)
	ring.WorldPivot = origin
	local dressed = Mesh.tag(ring, "portal_ring", origin, { Primary = C.ReturnGreen })
	-- spec 16.16 (owner 2026-11-08: "the gate at the storm altar doesnt have a vortex animated circle inside"): the
	-- client's PortalFxController draws a vortex in the opening. GateId makes it a tracked gate (only PortalFx and
	-- DungeonController's "Dungeon" lookup read GateId); VortexCenter (invisible, nothing collides, queries or touches)
	-- is the Part ring's opening, front = the walk. The mesh dress happens on each client (and can fail there), so the
	-- client picks the mesh's opening (VortexMeshOffset / VortexMeshRadius) only while the Ring holds an ML_Mesh
	-- (VortexMeshChild names that child: an ML_Mesh under any other child, the Pad say, never moves the vortex).
	m:SetAttribute("GateId", "Plaza")
	m:SetAttribute("VortexMeshChild", ring.Name)
	local vc = invisible(m, "VortexCenter", mid, Vector3.new(0.2, 0.2, 0.2))
	m:SetAttribute("VortexRadius", PORTAL.VortexR)
	m:SetAttribute("VortexColor", C.ReturnGreen)
	m:SetAttribute("VortexMeshOffset", vc.CFrame:Inverse() * (origin * CFrame.new(PORTAL.MeshCenter)))
	m:SetAttribute("VortexMeshRadius", PORTAL.VortexMeshR)
	local anchor = invisible(m, "ReturnPrompt", cf * CFrame.new(0, 2.5, 0), Vector3.new(2, 2, 2))
	plazaSign(m, anchor, origin, dressed)
	local glow = Instance.new("PointLight")
	glow.Name = "ReturnLight"
	glow.Color = C.CrystalCore
	glow.Brightness = 1.3
	glow.Range = 14
	glow.Shadows = false
	glow.Parent = anchor
	local rise = Instance.new("Attachment")
	rise.Name = "ReturnSparkles"
	rise.CFrame = CFrame.new(0, -2.3, 0)
	rise.Parent = anchor
	sparkles(rise, 2, 1.6, 0.3)
	return anchor
end

-- lobby-shop (spec 5.7): the world gem marks "gems are spent here". shop-area (spec 16.17.4, spot 2): it floats GEM.Up
-- studs over the deck straight above the medium crystal on the side away from the return ring (of HEAD +- CrystalStep, the
-- one lying furthest that way in the bridge frame: ring index 8 at the default bearing 180), facing the walk (the bridge's
-- centre line 12 studs out), clear of the crystal's tip, the stones, the rim clouds and both prompts; nobody stands under
-- it. Blender key gem_world (pivot = the girdle centre = gemCF, upright); its Part fallback is one 4x4x4 Glass cube
-- turned 45 degrees on X and Z, so it still reads as a gem. Tagged Config.Tags.Spin: the client turns and bobs it about
-- gemCF (the server never animates). Nothing collides; a soft cyan light (1.0 / 12) sits in it.
local function buildWorldGem(parent, A, gapDeg)
	local m = newModel(parent, "WorldGem")
	local turn = CFrame.Angles(math.rad(45), 0, math.rad(45))
	local side = RETURN_SIDE >= 0 and -1 or 1 -- the return ring stands at +RETURN_SIDE in the bridge frame
	local bridge = polarCF(A, gapDeg, 0)
	local step = 360 / RING_N
	local k, best = HEAD + GEM.CrystalStep, -math.huge
	for _, key in ipairs({ HEAD - GEM.CrystalStep, HEAD + GEM.CrystalStep }) do
		local away = bridge:PointToObjectSpace(polarCF(A, key * step, RING_C).Position).X * side
		if away > best then
			k, best = key, away
		end
	end
	local gemCF = flatLook(polarCF(A, k * step, RING_C, GEM.Up).Position, polarCF(A, gapDeg, 12).Position)
	local gem = block(m, "Gem", gemCF * turn, Vector3.new(GEM.Size, GEM.Size, GEM.Size), C.Gem, { Material = MAT.Glass, Transparency = 0.15 })
	local light = pointLight(gem, 1, 12)
	light.Name = "GemLight"
	light.Color = C.Gem
	m.WorldPivot = gemCF
	m:SetAttribute("SpinSeconds", GEM.SpinSeconds)
	m:SetAttribute("BobStuds", GEM.BobStuds)
	m:SetAttribute("BobSeconds", GEM.BobSeconds)
	if type(Config.Tags) == "table" and type(Config.Tags.Spin) == "string" then
		CollectionService:AddTag(m, Config.Tags.Spin)
	end
	Mesh.tag(m, "gem_world", gemCF)
	return m
end

local function buildPrompt(parent, A)
	local part = invisible(parent, "AltarPrompt", A * CFrame.new(0, 2.4, 0))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StormAltarPrompt"
	prompt.ActionText = "Secret Roll" -- shop-area (spec 16.17.3): the Secret roll happens here only (was "Summon")
	prompt.ObjectText = "Storm Altar"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 21
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(onAltarUsed)
	-- the portal's soft glow and a few sparkles rising from it
	pointLight(part, 1.3, 14)
	local rise = Instance.new("Attachment")
	rise.Name = "PortalSparkles"
	rise.CFrame = CFrame.new(0, -2.1, 0)
	rise.Parent = part
	sparkles(rise, 4, 2.2, 0.5)
	return prompt
end

local function hookPlayers()
	if playersHooked then
		return
	end
	playersHooked = true
	Players.PlayerRemoving:Connect(function(player)
		lastToast[player] = nil
		lastOpen[player] = nil
	end)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
local function containerOf(lobbyInfo)
	local folder = type(lobbyInfo) == "table" and lobbyInfo.Folder or nil
	if typeof(folder) == "Instance" and (folder:IsA("Folder") or folder:IsA("Model")) and folder:IsDescendantOf(Workspace) then
		return folder
	end
	return Workspace
end

function StormAltar.Build(lobbyInfo)
	hookPlayers()
	local container = containerOf(lobbyInfo)
	-- rebuild: replace an older altar
	local old = container:FindFirstChild(MODEL_NAME) or Workspace:FindFirstChild(MODEL_NAME, true)
	if old and old:IsA("Model") then
		old:Destroy()
	end
	altarModel, altarCFrame, altarLanding, returnPad = nil, nil, nil, nil

	local info = type(lobbyInfo) == "table" and lobbyInfo or {}
	local site = typeof(info.AltarSite) == "CFrame" and info.AltarSite or nil
	if not site then
		site = fallbackSite(info)
	end
	site = flatLook(site.Position, site.Position + site.LookVector) -- yaw only
	local top = site.Position.Y -- the lobby's walking height
	local A = site * CFrame.new(0, DECK, 0)
	workspace:SetAttribute(Config.Lobby.ZoneAltarAttr, site.Position) -- the island is no lobby (Config.InLobbyZone: stamina)

	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	model:SetAttribute("Phase", 1)
	local core = invisible(model, "AltarCore", A)
	model.PrimaryPart = core

	local dock = typeof(info.AltarDock) == "Vector3" and info.AltarDock or nil
	if not dock then
		dock = findDock(site, top, { model })
	end
	-- bridge direction (altar-local angle) and the landing on the island's edge
	local gapDeg, landing = 180, nil
	if dock then
		local dl = A:PointToObjectSpace(dock)
		gapDeg = math.deg(atan2(dl.X, -dl.Z)) % 360
		local flat = Vector3.new(dock.X - A.Position.X, 0, dock.Z - A.Position.Z)
		if flat.Magnitude > R_TOP + 2 then
			landing = A.Position + flat.Unit * (R_TOP - 4)
		end
	end

	section("island", function()
		buildIsland(model, A, gapDeg)
	end)
	local tops = {}
	section("stone ring", function()
		local _, t = buildRing(model, A)
		tops = t or {}
	end)
	section("portal", function()
		buildPortal(model, A)
	end)
	section("portal glow", function()
		buildPortalGlow(model, A)
	end)
	local headTip = 0
	section("crystals", function()
		local _, tip = buildCrystals(model, A, tops)
		headTip = tip or 0
	end)
	local gateCF = nil
	if landing and dock then
		section("bridge", function()
			local _, g = buildBridge(model, A, landing, Vector3.new(dock.X, top, dock.Z))
			gateCF = g
		end)
	end
	local showTop = HOVER + 10
	section("showcase", function()
		local _, h = buildShowcase(model, A)
		showTop = h or showTop
	end)
	section("sign", function()
		-- the title tag floats clear of the showcase and the head crystal
		buildSign(model, A, gateCF, math.max(showTop, headTip) + 4.6)
	end)
	section("prompt", function()
		buildPrompt(model, A)
	end)
	local padAnchor = nil
	section("return portal", function()
		padAnchor = buildReturnPortal(model, A, gapDeg)
	end)
	section("world gem", function()
		buildWorldGem(model, A, gapDeg)
	end)
	section("lights", function()
		-- the head crystal glows softly onto the stones and the cloud
		local glow = invisible(model, "CrystalGlow", polarCF(A, 180, RING_C - 1.5, 7))
		pointLight(glow, 1, 10)
		sparkles(glow, 1.5, 1, 0.35)
	end)

	-- Phase 6: mesh dressing of the static pieces (origin = the altar CFrame A; the bridge keeps its puffs' parts,
	-- the sign keeps its poster board)
	local meshTargets = {
		{ "Island", "cloud_altar" },
		{ "Ring", "prop_altar_ring" },
		{ "Portal", "prop_altar_portal" },
		{ "Crystals", "prop_altar_crystals" },
		{ "Bridge", "floor_altar_bridge", Mesh.PuffParts },
		{ "StormAltarSign", "prop_altar_sign", { "GatePanel" } },
	}
	for _, t in ipairs(meshTargets) do
		local target = model:FindFirstChild(t[1])
		if target then
			Mesh.tag(target, t[2], A, nil, t[3])
		end
	end

	-- part budget (the showcase pet is excluded)
	local parts = 0
	local showcase = model:FindFirstChild("StormfangShowcase")
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and not (showcase and d:IsDescendantOf(showcase)) then
			parts = parts + 1
		end
	end
	if parts > MAX_PARTS then
		warn(string.format("[StormAltar] %d parts (budget %d)", parts, MAX_PARTS))
	end

	model.Parent = container -- parented last: the whole altar replicates in one step
	altarModel = model
	altarCFrame = A
	returnPad = padAnchor
	-- the Altar gate's arrival point: the island end of the bridge (else the front of the deck), facing the altar
	local arrive = landing or (A * CFrame.new(0, 0, -(R_TOP - 6))).Position
	arrive = Vector3.new(arrive.X, A.Position.Y, arrive.Z) + (Vector3.new(A.Position.X, arrive.Y, A.Position.Z) - Vector3.new(arrive.X, arrive.Y, arrive.Z)).Unit * 2
	altarLanding = flatLook(arrive + Vector3.new(0, 3, 0), A.Position + Vector3.new(0, 3, 0))
	print(string.format("[StormAltar] built (%d parts + showcase)", parts))
	StormAltar.Built:Fire()
	return A
end

function StormAltar.GetModel()
	if altarModel and altarModel.Parent then
		return altarModel
	end
	return nil
end

function StormAltar.GetCFrame()
	return altarCFrame
end

function StormAltar.GetLanding()
	if altarModel and altarModel.Parent then
		return altarLanding
	end
	return nil
end

-- bug batch 2 #4: the return portal's prompt anchor (nil before Build, after a failed section or once the altar is gone)
function StormAltar.GetReturnPad()
	if returnPad and returnPad.Parent and altarModel and altarModel.Parent then
		return returnPad
	end
	return nil
end

----------------------------------------------------------------------
-- Phase 6 kit hooks (read-only; the game never calls them): blender/kit/props/lobby_world.py sets
-- StormAltar._Kit = { Targets = {} } before Build() to list the mesh targets, and re-voxels the island's rim and belly
-- finer with _Blueprint. Tests use _Mesh.
----------------------------------------------------------------------
StormAltar._Kit = nil
StormAltar._Mesh = Mesh
StormAltar._PlazaSign = plazaSign -- (tests: the Part fallback's "To the Plaza" tag, which the default run dresses away)

-- rim: the billow grid at `bv` studs per voxel (game: 2), belly: f voxels per 3-stud game voxel (game: 1)
function StormAltar._Blueprint(gapDeg, bv, f)
	if not Voxel then
		return nil
	end
	return {
		Rim = sculptRim(gapDeg or 180, bv or BV),
		Belly = sculptBelly(f or 1),
		RimVoxel = bv or BV,
		BellyVoxel = 3 / (f or 1),
		Palette = ISLAND_PALETTE,
		RTop = R_TOP,
	}
end

return StormAltar
