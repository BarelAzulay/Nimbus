-- SpotService: the home plots on the outer lobby ring (one per player, claimed with E at the gate).
--
-- * Claiming (ARCHITECTURE_V3.md "Phase 2: Tycoon homes"; replaces the v2 auto-assignment): nobody gets a plot on
--   join. Each free plot's gate carries a "Claim Home" ProximityPrompt (HomeBuilder builds it, TycoonService handles
--   it and calls SpotService.Claim). One plot per player, refused during a match; the plot is the player's for the
--   session and is released when they leave (TycoonService clears the build, the gate reads "Claim Home" again).
--   The claimed index is mirrored on the player attribute Config.Attr.SpotIndex (absent while the player has no
--   plot) and remembered in Profile.SpotIndex as the player's LAST plot: a returning player whose last plot is free
--   gets the side toast "Welcome back! Press E at your gate", everyone else "Pick a free home: press E at its gate".
-- * Nameplate (LobbyBuilder builds it: a compact PIXEL-sized tag, World text rule): NameLabel = the owner's display
--   name, SubLabel = "Home Level 12 <bullet> 2 stars" (the Home Level and the Prestige stars in words; kit-b U7b: no
--   star glyph),
--   refreshed whenever the home changes; the avatar disc shows the owner's headshot (Players:GetUserThumbnailAsync in
--   pcall, cached per user; the silhouette built from frames is the fallback). Free plots read "Free home" /
--   "Claim it at the gate" with a "+" on the disc (held-calls TOUCHWORDS: one text on every device, it names no key;
--   the gate's prompt card shows E or TAP).
-- * Showcase podium: the owner's best pet (highest rarity, then the better tier: Rainbow > Golden > Normal, then an
--   equipped copy) stands on the podium by the gate with a small name / rarity tag. Pet keys (shared/PetKeys) are
--   understood: a Golden copy or a fused hybrid is built from PetKeys.DefOf. The model is rebuilt only when that
--   pet changes. Replication rule: the server builds it standing still (every part Anchored) and tags it
--   "NC_Showcase" (attributes PetId = the key, PetParts, HoverAmp, Ready); ShowcaseController on each CLIENT welds it
--   locally and hovers / sways / animates it. The server never moves it.
-- * Remotes.GoToSpot (rate limited, refused during a match and in a battle: Phase 4 safe zones): opens the player's
--   home portal (TycoonService.OpenHomePortal: it leads home when the player has a plot, otherwise to the gate of
--   their last plot when it is free, else of the nearest free plot); without TycoonService it teleports directly.
-- * Teleport(player) (TycoonService's portal, the Home tile): home when the player has a plot, otherwise in front of
--   the suggested free gate. Refused during a match, in a battle or ring run (the InBattle attribute) and while dead.
--
-- Public API: Init(lobbyInfo, deps)  GetSpot(player) -> SpotInfo|nil (the CLAIMED plot)  Teleport(player) -> boolean
-- Phase 2 (used by TycoonService; the plot data stays here):
--   Claim(player, index) -> ok, reason        validated: a known plot, free, the player has none, not in a match
--   Release(player) -> index|nil               frees the player's plot (also automatic on leave)
--   GetOwner(index) -> Player|nil, GetSpotByIndex(index) -> SpotInfo|nil, GetSpots() -> { [index] = SpotInfo }
--   FindFreeSpot(position|nil, preferIndex|nil) -> SpotInfo|nil   the preferred plot when free, else the free plot
--                                              nearest to `position` (the lowest index without one)
--   SuggestSpot(player) -> SpotInfo|nil, owned  the claimed plot, else the last plot when free, else the nearest free
--   GateCFrame(spotInfo) -> CFrame              the gate on the ground (LookVector = towards the street)
--   Signals Claimed (player, index), Released (player, index)
-- Extra: Refresh(player) (re-reads the profile now; normally automatic).
-- deps = { DataService = , PetService = }.
--
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)

local SpotService = {}
SpotService.Claimed = Util.Signal() -- Fire(player, index)
SpotService.Released = Util.Signal() -- Fire(player, index)

-- "\226\128\162" = bullet (escaped so the file stays plain ASCII).
local BULLET = "\226\128\162"

local FREE_NAME = "Free home"
local FREE_SUB = "Claim it at the gate" -- (held-calls TOUCHWORDS) was "Press E at the gate", re-worded per device

-- Showcase tag (World text rule): pixel-sized, names >= 22 px, info >= 18 px, a compact stone card (kit B).
local TAG_W, TAG_H = 300, 96
local TAG_NAME_PX = 26
local TAG_RARITY_PX = 18
-- (ring12) was 80: home 4 lies 70 studs beside the title screen's camera orbit now (112 on the old ring). A tall pet lifts its tag
-- towards the camera's height, so the range stays under that flat distance (smoke p5menu_orbit_cards)
local TAG_RANGE = 68
local TAG_LIFT = -1.2 -- studs: the plate's bottom edge sits ~0.7 stud over the highest point of the bob
local WorldTag = require(Shared.WorldTag) -- (Pitch 2 item 04 B) the podium tag as a kit B stone card
local Sign = Theme.Sign
-- the stone card (px at 1080p): its wood edge and lip, the paddings, the rarity block (its edge outside it)
local TAG = { Edge = 3, Lip = 5, PadX = 16, PadTop = 6, Gap = 3, PadBottom = 5, PillEdge = 2, PillLip = 3, PillPad = 10, MinW = 120 }

local SHOWCASE_SCALE = 1.4 -- the podium pet is a bit larger than a follower
local SHOWCASE_TAG = "NC_Showcase" -- ShowcaseController (client) hovers / sways / animates every model with this tag
local HOVER_HEIGHT = 0.9 -- studs between the podium top and the pet's lowest point (the client bobs it +/- HoverAmp)
local BOB_HEIGHT = 0.35 -- studs, +/-: the client's hover amplitude (attribute HoverAmp)
local TIER_ORDER = { Normal = 1, Golden = 2, Rainbow = 3 } -- a better tier wins a rarity tie on the podium
local REFRESH_INTERVAL = 1 -- seconds between profile signature checks
local PROFILE_WAIT = 20 -- give up waiting for a profile after this many seconds
local REMOTE_COOLDOWN = 0.25 -- per player per remote
local HEADSHOT_RETRY = 120 -- seconds before a failed headshot request may be tried again
local WELCOME_DELAY = 4 -- seconds after the profile loaded before the "press E at your gate" toast
-- (quick wins, review round 1) the welcome's "press E" lines are onboarding: a player still on the title screen keeps
-- them however long they wait (NotifyController's hold drops other toasts older than 60 s)
local WELCOME_OPTS = { Keep = true }
local GATE_OUTSIDE = 6 -- studs in front of the gate (street side) where GoToSpot puts a player without a plot
local GATE_LIFT = 3 -- studs above the ground for that placement (the character's root height)
local ATTR_IN_BATTLE = Config.Attr.InBattle or "InBattle" -- BattleService's player attribute (the battle id)
local BATTLE_TEXT = "Finish your battle first!" -- the Arena Gate's refusal text (Phase 4 safe zones)

local initialized = false
local running = false
local dataService = nil
local petService = nil
local spots = {} -- [index] = SpotInfo
local spotCount = 0
local owners = {} -- [index] = Player
local spotOf = {} -- [Player] = index
local conns = {} -- [Player] = { RBXScriptConnection... }
local shows = {} -- [index] = showcase record (see makeShow)
local lastSig = {} -- [index] = last nameplate signature
local lastGo = {} -- [Player] = os.clock() of the last GoToSpot
local welcomed = {} -- [Player] = true once the join toast was scheduled
local headshots = {} -- [userId] = content string : the GetUserThumbnailAsync cache
local headshotFailed = {} -- [userId] = os.clock() of the last failed request (retried after HEADSHOT_RETRY)
local headshotPending = {} -- [userId] = true while a request runs
local refreshQueued = {} -- [Player] = true while a deferred refresh is pending
local notifyRemote = nil
local departed = setmetatable({}, { __mode = "k" }) -- [Player] = true once PlayerRemoving ran

local rarityOrder = {}
local rarityColor = {}
for _, r in ipairs(Config.Rarities or {}) do
	rarityOrder[r.Id] = r.Order or 0
	rarityColor[r.Id] = r.Color
end

----------------------------------------------------------------------
-- Optional shared modules (PetBuilder / PetCatalog are written by other agents)
----------------------------------------------------------------------

local sharedCache = {} -- [name] = module | false

local function loadShared(name)
	local cached = sharedCache[name]
	if cached ~= nil then
		return cached or nil
	end
	sharedCache[name] = false
	local module = Shared:FindFirstChild(name)
	if module then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			sharedCache[name] = result
			return result
		end
		warn("[SpotService] could not load " .. name .. ": " .. tostring(result))
	end
	return nil
end

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------

-- opts (optional): the Notify remote's 4th argument (NotifyController: Keep = true survives the title screen's toast hold)
local function notify(player, text, kind, seconds, opts)
	if not player or not player.Parent then
		return
	end
	if not notifyRemote then
		local ok, remote = pcall(Remotes.Get, "Notify")
		if ok then
			notifyRemote = remote
		end
	end
	if notifyRemote then
		pcall(function()
			if opts ~= nil then
				notifyRemote:FireClient(player, text, kind or "info", seconds or 3, opts)
			else
				notifyRemote:FireClient(player, text, kind or "info", seconds or 3)
			end
		end)
	end
end

local function getProfile(player)
	if dataService and type(dataService.GetProfile) == "function" then
		local ok, profile = pcall(dataService.GetProfile, player)
		if ok and type(profile) == "table" then
			return profile
		end
	end
	return nil
end

-- Phase 4 safe zones: no teleport may pull a player out of a battle or a Champion Ring run (X18).
local function inBattle(player)
	local v = player:GetAttribute(ATTR_IN_BATTLE)
	return v ~= nil and v ~= false and v ~= ""
end

-- TycoonService (a sibling module; it may be absent in a trimmed build): the home portal.
local tycoonCache = nil
local function tycoonService()
	if tycoonCache ~= nil then
		return tycoonCache or nil
	end
	tycoonCache = false
	local module = script.Parent and script.Parent:FindFirstChild("TycoonService")
	if module then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			tycoonCache = result
			return result
		end
	end
	return nil
end

local function displayNameOf(player)
	local name = player.DisplayName
	if type(name) ~= "string" or name == "" then
		name = player.Name
	end
	return name
end

local function setText(label, text)
	if not label then
		return
	end
	pcall(function()
		label.Text = text
	end)
end

local function setLabels(index, name, sub)
	local info = spots[index]
	if not info then
		return
	end
	setText(info.NameLabel, name)
	setText(info.SubLabel, sub)
end

-- The nameplate's avatar disc (built by LobbyBuilder; a nameplate without one is simply left alone).
local function avatarOf(index)
	local info = spots[index]
	if not info then
		return nil
	end
	local gui = info.Nameplate
	if typeof(gui) ~= "Instance" and typeof(info.NameLabel) == "Instance" then
		gui = info.NameLabel:FindFirstAncestorOfClass("BillboardGui")
	end
	if typeof(gui) ~= "Instance" then
		return nil
	end
	local disc = gui:FindFirstChild("Avatar", true)
	if disc and disc:IsA("GuiObject") then
		return disc
	end
	return nil
end

-- mode: "Free" (the "+"), "Owned" (silhouette) or "Headshot" (image = the thumbnail content).
local function setAvatar(index, mode, image)
	local disc = avatarOf(index)
	if not disc then
		return
	end
	pcall(function()
		local color = disc:GetAttribute(mode == "Free" and "FreeColor" or "OwnedColor")
		if typeof(color) == "Color3" then
			disc.BackgroundColor3 = color
		end
		local shot = disc:FindFirstChild("Headshot")
		local silhouette = disc:FindFirstChild("Silhouette")
		local free = disc:FindFirstChild("FreeIcon")
		if free then
			free.Visible = mode == "Free"
		end
		if silhouette then
			silhouette.Visible = mode == "Owned"
		end
		if shot then
			shot.Image = (mode == "Headshot" and image) or ""
			shot.Visible = mode == "Headshot"
		end
	end)
end

-- Shows the owner's headshot on their nameplate: cached per user, fetched once in the background (the call
-- yields and fails for Studio test players, so the silhouette stays as the fallback).
local function loadHeadshot(player, index)
	local userId = player.UserId
	local cached = headshots[userId]
	if cached then
		setAvatar(index, "Headshot", cached)
		return
	end
	local failedAt = headshotFailed[userId]
	if headshotPending[userId] or (failedAt and os.clock() - failedAt < HEADSHOT_RETRY) then
		return
	end
	headshotPending[userId] = true
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		headshotPending[userId] = nil
		if ok and type(content) == "string" and content ~= "" then
			headshots[userId] = content
			headshotFailed[userId] = nil
		else
			headshotFailed[userId] = os.clock()
			return
		end
		-- wherever this user owns a home now: matched by UserId, so a player who left and rejoined while the
		-- request ran (a new Player object) still gets it; a home freed meanwhile keeps its "+"
		for index, owner in pairs(owners) do
			if owner.UserId == userId and owner.Parent then
				setAvatar(index, "Headshot", content)
			end
		end
	end)
end

-- Pivot a character somewhere and kill its momentum.
local function placeCharacter(char, cframe)
	if not char or not char.Parent then
		return false
	end
	local ok = pcall(function()
		char:PivotTo(cframe)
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

----------------------------------------------------------------------
-- Showcase podium
----------------------------------------------------------------------

-- The tag floating above the pet (World text rule): a PIXEL-sized BillboardGui, so it reads the same at any
-- distance. (Pitch 2 item 04_world_ui, the owner's pick B "Stone tags", modelled on WorldStyle.BuildTag: the navy gradient
-- capsule, its rounded rarity pill and the outlined letters went) ONE stone card (shared/WorldTag: the Stone face, a 3 px
-- mitred wood edge, a 5 px lip in the rarity's colour, WorldTag.LipOf) with the pet name in the kit's ink over a small
-- square rarity block tinted in the rarity's colour (WorldTag.Tint), sized from the measured texts (tag.Layout, called
-- after the texts are written). Its bottom edge sits just over the bobbing pet.
local function tagLabel(parent, name, text, role, size, z)
	local label = WorldTag.Text(parent, name, text, role, size, Sign.Text, {
		AnchorPoint = Vector2.new(0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = z,
	})
	label:SetAttribute("KitRole", role)
	return label
end

local function lineW(label)
	return math.ceil(Theme.Measure(label.Text, label:GetAttribute("KitRole") or "Body", label.TextSize).X)
end

local function buildTag(info)
	local anchor = Instance.new("Part")
	anchor.Name = "ShowcaseAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.4, 0.4, 0.4)
	anchor.CFrame = CFrame.new(info.PodiumCFrame.Position + Vector3.new(0, 6, 0))

	local gui = Instance.new("BillboardGui")
	gui.Name = "ShowcaseTag"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(TAG_W, TAG_H)
	gui.SizeOffset = Vector2.new(0, 0.5) -- the bottom edge sits on the anchor (+ TAG_LIFT)
	gui.StudsOffsetWorldSpace = Vector3.new(0, TAG_LIFT, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = TAG_RANGE
	gui.LightInfluence = 0
	gui.ClipsDescendants = false
	gui.Enabled = false

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -TAG.Edge) -- raised by its edge (a BillboardGui clips what lies outside it)
	card.Size = UDim2.fromOffset(TAG.MinW, 0)
	card.ZIndex = 2
	card.Parent = gui
	local _, lip = WorldTag.Block(card, Sign.Stone, Sign.StoneLip, Sign.Wood, TAG.Edge, TAG.Lip)

	local nameLabel = tagLabel(card, "PetName", "", "Title", TAG_NAME_PX, 3)

	local pill = Instance.new("Frame")
	pill.Name = "RarityPill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.ZIndex = 3
	pill.Parent = card
	WorldTag.Block(pill, Sign.Stone, Sign.StoneLip, Sign.Wood, TAG.PillEdge, TAG.PillLip)
	local rarityLabel = tagLabel(pill, "PetRarity", "", "Heading", TAG_RARITY_PX, 4)
	rarityLabel.AnchorPoint = Vector2.new(0, 0)
	rarityLabel.Position = UDim2.fromOffset(0, 0)
	rarityLabel.Size = UDim2.new(1, 0, 1, -TAG.PillLip)

	-- the name over the rarity block, the card as wide as the wider needs (never under MinW): minimum width a short hybrid
	-- name ("Draar" + "Mythic") still gets a card that hugs it
	local function layout()
		local nameH = TAG_NAME_PX + 4
		local nw = lineW(nameLabel)
		local pw = lineW(rarityLabel) + 2 * TAG.PillPad
		local ph = TAG_RARITY_PX + 4 + TAG.PillLip
		local w = math.max(TAG.MinW, nw + 2 * TAG.PadX, pw + 2 * TAG.PillEdge + 2 * TAG.PadX)
		local y = TAG.PadTop
		nameLabel.Position = UDim2.new(0.5, 0, 0, y)
		nameLabel.Size = UDim2.fromOffset(nw, nameH)
		y = y + nameH + TAG.Gap
		pill.Position = UDim2.new(0.5, 0, 0, y + TAG.PillEdge)
		pill.Size = UDim2.fromOffset(pw, ph)
		y = y + ph + 2 * TAG.PillEdge
		card.Size = UDim2.fromOffset(w, y + TAG.PadBottom + TAG.Lip)
	end
	-- (no Text listener: the tag is kept for the server's life and only showPet writes it, then calls Layout; final_checks
	-- allows the pet name's one caps listener per tag and no more)
	layout()

	anchor.Parent = info.Folder or workspace
	gui.Parent = anchor
	return {
		Anchor = anchor,
		Gui = gui,
		NameLabel = nameLabel,
		RarityLabel = rarityLabel,
		RarityPill = pill,
		Lip = lip,
		Layout = layout,
	}
end

-- the tag shows a pet: its name over its rarity, the rarity's colour on the card's lip (WorldTag.LipOf) and on the rarity
-- block (WorldTag.Tint: a light face of the colour, its lip the colour itself, the text kept in ink, so even the dark
-- Secret reads); the card hugs the new texts (tag.Layout)
local function paintTag(tag, def, key)
	local color = rarityColor[def.Rarity] or Sign.StoneLip
	tag.NameLabel.Text = tostring(def.DisplayName or def.Name or key)
	tag.RarityLabel.Text = tostring(def.Rarity or "")
	if tag.Layout then
		tag.Layout()
	end
	if tag.Lip then
		tag.Lip.BackgroundColor3 = WorldTag.LipOf(color)
	end
	WorldTag.Tint(tag.RarityPill, color)
	tag.Gui.Enabled = true
end
-- (tools/dump_gui.lua worldui:lobby renders the podium tag as the server builds and paints it)
SpotService._Tag = { Build = buildTag, Paint = paintTag }

local function makeShow(index)
	local info = spots[index]
	local show = {
		Index = index,
		PetId = nil, -- the pet key on the podium
		Model = nil,
		Tag = nil,
	}
	local ok, tag = pcall(buildTag, info)
	if ok then
		show.Tag = tag
	else
		warn("[SpotService] could not build the showcase tag: " .. tostring(tag))
	end
	return show
end

local function clearShowModel(show)
	if show.Model then
		pcall(function()
			show.Model:Destroy()
		end)
		show.Model = nil
	end
	if show.Tag and show.Tag.Gui then
		show.Tag.Gui.Enabled = false
	end
end

-- Builds + places the podium pet: `key` is the pet key (nil = empty podium), `def` its def (PetKeys.DefOf or the
-- catalog). The model stands still on the server; the client animates it (SHOWCASE_TAG, see the header).
local function setShowcasePet(index, key, def, stage)
	local show = shows[index]
	local info = spots[index]
	if not show or not info then
		return
	end
	stage = (type(stage) == "number" and stage == stage and stage >= 1) and math.floor(stage) or 0
	if show.PetId == key and (show.Stage or 0) == stage then
		return
	end
	clearShowModel(show)
	show.PetId = key
	show.Stage = stage
	if not key or type(def) ~= "table" then
		return
	end

	local builder = loadShared("PetBuilder")
	if not builder or type(builder.Build) ~= "function" then
		return
	end
	-- Phase 5 (3.7): the podium draws the pet's STORED evolution stage; an evolved model is always built at Low
	local opts = { Detail = "High", Scale = SHOWCASE_SCALE }
	if stage >= 1 then
		opts.Detail = "Low"
		opts.Evolved = (stage >= 2) and 2 or 1
	end
	local podium = info.PodiumCFrame
	-- the finished, placed podium pet (not parented) and its height, or nil
	local function buildShow()
		local okBuild, model = pcall(builder.Build, def, opts)
		if not okBuild or typeof(model) ~= "Instance" then
			warn("[SpotService] PetBuilder.Build failed for " .. tostring(key) .. ": " .. tostring(model))
			return nil, 3
		end

		-- Visual only: nothing may collide, be touched or be hit by raycasts; every part Anchored (the client welds).
		local parts = 0
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") then
				inst.Anchored = true
				inst.CanCollide = false
				inst.CanTouch = false
				inst.CanQuery = false
				parts = parts + 1
			end
		end

		-- Measure the model at the origin: how far its lowest point sits below the pivot, and its height.
		local bottomOffset = 1.2
		local height = 3
		local okBox = pcall(function()
			model:PivotTo(CFrame.new(0, 0, 0))
			local boxCf, boxSize = model:GetBoundingBox()
			local pivotY = model:GetPivot().Position.Y
			bottomOffset = pivotY - (boxCf.Position.Y - boxSize.Y * 0.5)
			height = boxSize.Y
		end)
		if not okBox and type(builder.GetHeight) == "function" then
			local okH, h = pcall(builder.GetHeight, def)
			if okH and type(h) == "number" then
				height = h * SHOWCASE_SCALE
				bottomOffset = height * 0.5
			end
		end

		-- facing the street like the podium, hovering a little over it (the client bobs it by HoverAmp)
		local rest = podium.Position + Vector3.new(0, HOVER_HEIGHT + bottomOffset, 0)
		model.Name = "ShowcasePet"
		model:PivotTo(CFrame.new(rest) * (podium - podium.Position))
		model:SetAttribute("PetId", key)
		model:SetAttribute("PetParts", parts)
		model:SetAttribute("PB_Evolved", stage)
		model:SetAttribute("HoverAmp", BOB_HEIGHT)
		model:SetAttribute("Ready", true)
		pcall(function()
			CollectionService:AddTag(model, SHOWCASE_TAG)
			CollectionService:AddTag(model, "NC_StyleExempt") -- a pet: WorldStyle.Tags.Exempt (the 6.4 material audit skips it)
		end)
		return model, height
	end
	local model, height = buildShow()
	if not model then
		return
	end
	show.Model = model
	model.Parent = info.Folder or workspace
	-- Phase 6: the mesh pet replaces this Part build once its keys load after boot (MeshLibrary.Swap: same name and
	-- place, re-tagged, so the clients' ShowcaseController picks it up); show.Model follows. Empty MeshIds = nothing.
	if type(builder.SwapWhenReady) == "function" then
		pcall(builder.SwapWhenReady, model, def, opts, function()
			return (buildShow())
		end, function(fresh, old)
			if show.Model == old then
				show.Model = fresh
			end
		end)
	end

	-- Tag: name + rarity, floating above the highest point of the bob.
	local tag = show.Tag
	if tag then
		tag.Anchor.CFrame = CFrame.new(podium.Position + Vector3.new(0, HOVER_HEIGHT + height + BOB_HEIGHT + 1.9, 0))
		paintTag(tag, def, key)
	end
end

----------------------------------------------------------------------
-- Nameplate + best pet
----------------------------------------------------------------------

-- Every owned pet copy as { Key, Def }: PetKeys (tiers + hybrids) when it is there, else the plain Pets counts.
local function ownedPets(profile)
	local out = {}
	if type(profile) ~= "table" then
		return out
	end
	local keys = loadShared("PetKeys")
	if keys and type(keys.List) == "function" and type(keys.DefOf) == "function" then
		local ok, list = pcall(keys.List, profile)
		if ok and type(list) == "table" then
			for _, key in ipairs(list) do
				local okDef, def = pcall(keys.DefOf, key, profile)
				if okDef and type(def) == "table" then
					out[#out + 1] = { Key = key, Def = def }
				end
			end
			return out
		end
	end
	local catalog = loadShared("PetCatalog")
	if not catalog or type(catalog.Get) ~= "function" or type(profile.Pets) ~= "table" then
		return out
	end
	for petId, count in pairs(profile.Pets) do
		if type(count) == "number" and count > 0 then
			local def = catalog.Get(petId)
			if def then
				out[#out + 1] = { Key = petId, Def = def }
			end
		end
	end
	return out
end

-- Highest rarity wins; ties prefer the better tier, then equipped copies, then the key (so the choice is stable).
-- Returns key, def (nil when the owner has no pet).
local function pickBestPet(profile)
	local equipped = {}
	if type(profile) == "table" and type(profile.Equipped) == "table" then
		for _, key in ipairs(profile.Equipped) do
			if type(key) == "string" then
				equipped[key] = true
			end
		end
	end
	local best, bestRank = nil, nil
	for _, entry in ipairs(ownedPets(profile)) do
		local def = entry.Def
		local rank = {
			rarityOrder[def.Rarity] or 0,
			TIER_ORDER[def.Tier] or 1,
			equipped[entry.Key] and 1 or 0,
		}
		local better = false
		if not bestRank then
			better = true
		else
			for i = 1, #rank do
				if rank[i] ~= bestRank[i] then
					better = rank[i] > bestRank[i]
					break
				end
				if i == #rank then
					better = tostring(entry.Key) < tostring(best.Key)
				end
			end
		end
		if better then
			best, bestRank = entry, rank
		end
	end
	if best then
		return best.Key, best.Def
	end
	return nil, nil
end

local function wholeNumber(v, maxValue)
	if type(v) ~= "number" or v ~= v or v < 0 then
		return 0
	end
	if v == math.huge then
		return maxValue
	end
	return math.min(math.floor(v), maxValue)
end

-- Home Level + Prestige stars of a profile's Home (the live table: read only).
local function homeStatsOf(profile)
	local home = profile and profile.Home
	if type(home) ~= "table" then
		return 0, 0
	end
	local level = nil
	local catalog = loadShared("TycoonCatalog")
	if catalog and type(catalog.HomeLevelOf) == "function" then
		local ok, value = pcall(catalog.HomeLevelOf, home)
		if ok and type(value) == "number" then
			level = value
		end
	end
	if level == nil then
		level = home.Level
	end
	return wholeNumber(level, 100000), wholeNumber(home.Prestige, 100000)
end

-- "Home Level 12" / "Home Level 12 <bullet> 1 star" / "Home Level 3 <bullet> 7 stars" (kit-b U7b: the Prestige stars
-- in words, no emoji on a world sign)
local function homeLine(level, stars)
	local text = "Home Level " .. tostring(level)
	if stars > 0 then
		text = text .. " " .. BULLET .. " " .. tostring(stars) .. (stars == 1 and " star" or " stars")
	end
	return text
end

-- Re-reads one owner's profile; touches the labels / podium only when something changed.
local function refreshSpot(index)
	local owner = owners[index]
	if not owner or not owner.Parent then
		return
	end
	local profile = getProfile(owner)
	local level, stars = homeStatsOf(profile)
	local bestKey, bestDef = pickBestPet(profile)
	local name = displayNameOf(owner)
	local stage = 0
	if bestKey and dataService and type(dataService.GetEvolution) == "function" then
		local okE, e = pcall(dataService.GetEvolution, owner, bestKey)
		if okE and type(e) == "number" and e == e and e >= 1 then
			stage = math.floor(e)
		end
	end

	local sig = name .. "|" .. tostring(level) .. "|" .. tostring(stars) .. "|" .. tostring(bestKey) .. "|" .. tostring(stage)
	if lastSig[index] == sig then
		return
	end
	lastSig[index] = sig
	setLabels(index, name, homeLine(level, stars))
	setShowcasePet(index, bestKey, bestDef, stage)
end

function SpotService.Refresh(player)
	local index = player and spotOf[player]
	if index then
		refreshSpot(index)
	end
end

-- Several changes in one frame produce a single refresh.
local function queueRefresh(player)
	if refreshQueued[player] then
		return
	end
	refreshQueued[player] = true
	task.defer(function()
		refreshQueued[player] = nil
		if player.Parent then
			SpotService.Refresh(player)
		end
	end)
end

local function refreshLoop()
	while running do
		task.wait(REFRESH_INTERVAL)
		if not running then
			break
		end
		for index = 1, spotCount do
			if owners[index] then
				local ok, err = pcall(refreshSpot, index)
				if not ok then
					warn("[SpotService] refresh failed: " .. tostring(err))
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Gates, free plots
----------------------------------------------------------------------

local function validIndex(index)
	return type(index) == "number" and index == index and index == math.floor(index) and spots[index] ~= nil
end

-- The gate on the ground (LookVector = towards the street): SpotInfo.GateCFrame, else derived from the plot.
function SpotService.GateCFrame(info)
	if type(info) ~= "table" then
		return nil
	end
	if typeof(info.GateCFrame) == "CFrame" then
		return info.GateCFrame
	end
	if typeof(info.PlotCFrame) == "CFrame" then
		local size = tonumber(info.PlotSize) or Config.Lobby.PlotSize or 72
		return info.PlotCFrame * CFrame.new(0, 0, -size / 2)
	end
	return nil
end

-- Where a player without a plot is put: just outside the gate (street side), facing into the yard.
local function gateArrivalCFrame(info)
	local gate = SpotService.GateCFrame(info)
	if not gate then
		return info and info.SpawnCFrame or nil
	end
	local pos = (gate * CFrame.new(0, GATE_LIFT, -GATE_OUTSIDE)).Position
	local inward = -gate.LookVector
	local flat = Vector3.new(inward.X, 0, inward.Z)
	if flat.Magnitude < 1e-3 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, pos + flat.Unit)
end

local function gatePosition(info)
	local gate = SpotService.GateCFrame(info)
	if gate then
		return gate.Position
	end
	if typeof(info.Center) == "Vector3" then
		return info.Center
	end
	if typeof(info.SpawnCFrame) == "CFrame" then
		return info.SpawnCFrame.Position
	end
	return nil
end

function SpotService.FindFreeSpot(position, preferIndex)
	if validIndex(preferIndex) and not owners[preferIndex] then
		return spots[preferIndex]
	end
	local best, bestDist = nil, math.huge
	for index = 1, spotCount do
		local info = spots[index]
		if info and not owners[index] then
			if typeof(position) ~= "Vector3" then
				return info -- the lowest free index
			end
			local at = gatePosition(info)
			local d = at and (at - position).Magnitude or math.huge
			if d < bestDist then
				best, bestDist = info, d
			end
		end
	end
	return best
end

local function lastSpotIndex(player)
	local profile = getProfile(player)
	local wanted = profile and profile.SpotIndex
	if validIndex(wanted) then
		return wanted
	end
	return nil
end

function SpotService.SuggestSpot(player)
	if not player then
		return nil, false
	end
	local index = spotOf[player]
	if index then
		return spots[index], true
	end
	local root = Util.GetRoot(player)
	return SpotService.FindFreeSpot(root and root.Position or nil, lastSpotIndex(player)), false
end

----------------------------------------------------------------------
-- Claim / release
----------------------------------------------------------------------

local function freeSpot(player)
	refreshQueued[player] = nil
	local list = conns[player]
	conns[player] = nil
	if list then
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
	end
	local index = spotOf[player]
	spotOf[player] = nil
	if not index then
		return nil
	end
	if owners[index] == player then
		owners[index] = nil
	end
	lastSig[index] = nil
	if player.Parent then
		pcall(function()
			player:SetAttribute(Config.Attr.SpotIndex, nil)
		end)
	end
	local info = spots[index]
	if info and info.Folder then
		pcall(function()
			info.Folder:SetAttribute("OwnerUserId", nil)
		end)
	end
	if shows[index] then
		setShowcasePet(index, nil)
	end
	setLabels(index, FREE_NAME, FREE_SUB)
	setAvatar(index, "Free")
	return index
end

function SpotService.Claim(player, index)
	if not initialized then
		return false, "Homes are not ready yet"
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent or departed[player] then
		return false, "Not in the game"
	end
	if not validIndex(index) then
		return false, "Unknown home"
	end
	if spotOf[player] then
		if spotOf[player] == index then
			return false, "This is already your home"
		end
		return false, "You already have a home"
	end
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return false, "Finish your match first"
	end
	local owner = owners[index]
	if owner then
		if owner.Parent then
			return false, "This home belongs to " .. displayNameOf(owner)
		end
		freeSpot(owner) -- a stale owner (left without PlayerRemoving): free it now
	end

	owners[index] = player
	spotOf[player] = index
	lastSig[index] = nil
	pcall(function()
		player:SetAttribute(Config.Attr.SpotIndex, index)
	end)
	local info = spots[index]
	if info and info.Folder then
		pcall(function()
			info.Folder:SetAttribute("OwnerUserId", player.UserId)
		end)
	end

	-- remember the LAST plot (the welcome-back toast offers it again next time)
	local profile = getProfile(player)
	if profile and profile.SpotIndex ~= index then
		profile.SpotIndex = index
		if dataService and type(dataService.MarkDirty) == "function" then
			pcall(dataService.MarkDirty, player)
		end
	end

	if not shows[index] then
		shows[index] = makeShow(index)
	end
	setAvatar(index, "Owned")
	loadHeadshot(player, index)

	local list = {}
	conns[player] = list
	table.insert(list, player:GetAttributeChangedSignal(Config.Attr.EquippedPets):Connect(function()
		queueRefresh(player)
	end))
	refreshSpot(index)
	SpotService.Claimed:Fire(player, index)
	return true, nil
end

function SpotService.Release(player)
	if not player then
		return nil
	end
	local index = freeSpot(player)
	if index then
		SpotService.Released:Fire(player, index)
	end
	return index
end

----------------------------------------------------------------------
-- Join / leave
----------------------------------------------------------------------

local function hasProfile(player)
	if not dataService or type(dataService.GetProfile) ~= "function" then
		return true -- nothing to wait for
	end
	return getProfile(player) ~= nil
end

-- The join toast (side toast, never centred): the last plot when it is still free, any free gate otherwise.
local function scheduleWelcome(player)
	if welcomed[player] or not player.Parent or departed[player] then
		return
	end
	welcomed[player] = true
	task.delay(WELCOME_DELAY, function()
		if not player.Parent or departed[player] or spotOf[player] then
			return
		end
		local last = lastSpotIndex(player)
		if last and not owners[last] then
			notify(player, "Welcome back! Press E at your gate (#" .. tostring(last) .. ").", "info", 6, WELCOME_OPTS)
		elseif SpotService.FindFreeSpot(nil, nil) then
			notify(player, "Pick a free home: press E at its gate!", "info", 6, WELCOME_OPTS)
		else
			notify(player, Config.Lobby.SpotsFullText, "info", 6)
		end
	end)
end

-- Waits (bounded) for the player's profile, then schedules the welcome toast. ProfileLoaded usually wins.
local function onPlayerAdded(player)
	task.spawn(function()
		local waited = 0
		while player.Parent and not hasProfile(player) and waited < PROFILE_WAIT do
			task.wait(0.25)
			waited = waited + 0.25
		end
		if player.Parent then
			scheduleWelcome(player)
		end
	end)
end

local function onPlayerRemoving(player)
	departed[player] = true
	lastGo[player] = nil
	welcomed[player] = nil
	SpotService.Release(player)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------

function SpotService.GetSpot(player)
	local index = player and spotOf[player]
	if index then
		return spots[index]
	end
	return nil
end

function SpotService.GetOwner(index)
	local owner = validIndex(index) and owners[index] or nil
	if owner and owner.Parent then
		return owner
	end
	return nil
end

function SpotService.GetSpotByIndex(index)
	if validIndex(index) then
		return spots[index]
	end
	return nil
end

function SpotService.GetSpots()
	return spots
end

-- Pivots the character home (claimed plot) or, without a plot, to the gate of the suggested free plot.
-- Ignored during a match, in a battle or ring run (Phase 4 safe zones) and while dead. Returns true when the
-- character was moved.
function SpotService.Teleport(player)
	if not player or not player.Parent then
		return false
	end
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return false
	end
	if inBattle(player) then
		return false
	end
	local humanoid = Util.GetHumanoid(player)
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	local info = SpotService.GetSpot(player)
	if info and typeof(info.SpawnCFrame) == "CFrame" then
		return placeCharacter(player.Character, info.SpawnCFrame)
	end
	local free = SpotService.SuggestSpot(player)
	local target = free and gateArrivalCFrame(free)
	if typeof(target) ~= "CFrame" then
		return false
	end
	return placeCharacter(player.Character, target)
end

local function onGoToSpot(player)
	local now = os.clock()
	local last = lastGo[player]
	if last and now - last < REMOTE_COOLDOWN then
		return
	end
	lastGo[player] = now
	if player:GetAttribute(Config.Attr.InMatch) == true then
		return
	end
	if inBattle(player) then
		notify(player, BATTLE_TEXT, "bad", 3)
		return
	end
	if not spotOf[player] and not SpotService.SuggestSpot(player) then
		notify(player, Config.Lobby.SpotsFullText, "bad", 4)
		return
	end
	-- Phase 4: the Home tile opens the home portal (home, or toward a free gate); it teleports only when the
	-- owner walks in (TycoonService's 0.2 s loop). Without TycoonService the old direct teleport stays.
	local tycoon = tycoonService()
	if tycoon and type(tycoon.OpenHomePortal) == "function" then
		local ok, opened = pcall(tycoon.OpenHomePortal, player)
		if ok and opened ~= nil then
			return
		end
	end
	local moved = SpotService.Teleport(player)
	if moved and not spotOf[player] then
		notify(player, "Press E at the gate to claim this home!", "info", 4)
	end
end

function SpotService.Init(lobbyInfo, deps)
	if initialized then
		return
	end
	initialized = true
	deps = deps or {}
	dataService = deps.DataService
	petService = deps.PetService

	local list = lobbyInfo and lobbyInfo.Spots
	if type(list) ~= "table" then
		warn("[SpotService] lobbyInfo.Spots is missing; spots are disabled")
		list = {}
	end
	for index, info in pairs(list) do
		if type(index) == "number" and type(info) == "table" and typeof(info.SpawnCFrame) == "CFrame"
			and typeof(info.PodiumCFrame) == "CFrame" then
			spots[index] = info
			if index > spotCount then
				spotCount = index
			end
		end
	end
	for index = 1, spotCount do
		if spots[index] then
			-- (held-calls TOUCHWORDS) the free line names no key, so it is not marked (DeviceWords.Mark): every device reads
			-- it as written and no client resizes the nameplate
			setLabels(index, FREE_NAME, FREE_SUB)
			setAvatar(index, "Free")
		end
	end

	-- Join toast once the profile is there (no auto-assignment: plots are claimed with E at the gate).
	if dataService and dataService.ProfileLoaded and type(dataService.ProfileLoaded.Connect) == "function" then
		dataService.ProfileLoaded:Connect(function(player)
			if player and player.Parent then
				scheduleWelcome(player)
			end
		end)
	end
	-- Pet changes show up on the podium immediately.
	if petService and petService.PerksChanged and type(petService.PerksChanged.Connect) == "function" then
		petService.PerksChanged:Connect(function(player)
			if player and player.Parent then
				queueRefresh(player)
			end
		end)
	end
	-- Phase 5 (3.7): an EVOLVE rebuilds the podium pet in its evolved look (PetCareService.Evolved; its signal exists at
	-- module load, so the require here is safe before its Init)
	local careModule = script.Parent and script.Parent:FindFirstChild("PetCareService")
	if careModule then
		local okCare, care = pcall(require, careModule)
		if okCare and type(care) == "table" and care.Evolved and type(care.Evolved.Connect) == "function" then
			care.Evolved:Connect(function(player)
				if player and player.Parent then
					queueRefresh(player)
				end
			end)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end

	local okRemote, goRemote = pcall(Remotes.Get, "GoToSpot")
	if okRemote and goRemote then
		goRemote.OnServerEvent:Connect(onGoToSpot)
	else
		warn("[SpotService] GoToSpot remote unavailable")
	end

	running = true
	task.spawn(refreshLoop)
	game:BindToClose(function()
		running = false
	end)
end

return SpotService
