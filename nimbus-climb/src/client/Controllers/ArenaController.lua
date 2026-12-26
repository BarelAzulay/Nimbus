-- ArenaController (client, Phase 3, ui; Phase 5 dungeonclient W4): the battle windows and side cards of the Battle Arena
-- (ARCHITECTURE_V3.md "Phase 3: Pet battles", the "Phase 3 build contract", Phase 4 3.8 and the "Phase 5 build contract"
-- 3.7, 4.2, 5.3, 6.6, 10.5).
--
--   ArenaController.Init()
--   ArenaController.OpenArena(tab|nil)        the Arena panel: tab "Duels" | "Raid" | "Leaderboard" (OpenPanel("Arena",
--                                             {Tab}), the duel pads, the event board, the trophy board, the main gate)
--   ArenaController.OpenRing(start|nil, portal|nil)  Phase 4: the Champion Ring window; no start = the highest unlocked one the team should beat (Portal_Ring's RingPrompt,
--                                             OpenPanel("Ring", {Start}))
--   ArenaController.Close()
--   Extras: ArenaController.IsOpen() -> bool, ArenaController.GetState() -> { Arena = last ArenaState, Lobby = last
--           BattleState "Lobby", Window = "Arena" | "Ring" | nil, Tab, RingStart }, ArenaController.Opened / Closed
--           (Util.Signal), ArenaController.Request(action, a, b) (sends BattleRequest like the buttons do: client-side
--           spacing, the server validates everything), ArenaController.StartRing() (the ring window's START),
--           ArenaController.RingInfo() -> { Best, Runs, Start, Starts, Board, Fighters, Preview, Why }
--
-- Phase 5: the Trial window is gone (the Dungeon replaced it). Portal_Dungeon's DungeonPrompt (OpenPanel = "Dungeon") is
-- handed over to DungeonController.Open here, next to "Ring". Both windows are NeonKit side panels (640 x 860 design px,
-- NeonKit.Dock: docked right on landscape screens, a bottom sheet on portrait phones, no full-screen dimming). A
-- challenge more than Duel.PracticeInvite apart carries
-- Practice = true: the invite says "Practice duel - no trophies or rewards". The Ring's faces draw each pet's
-- stored evolution stage (TeamFaces: CloudUI.PetViewport { Evolved }, an EVO badge).
--
-- What the player sees
--   * Arena panel (OpenPanel = "Arena", OpenPanelTab = "Events" | "Leaderboard" | "Raid"; the duel pads carry
--     RingIndex / PadIndex): DUELS (the quick queue: Queue / Unqueue + the wait; challenge a player in the server:
--     Challenge(userId); incoming invites with Accept / Decline (the practice flag); the player's trophies and duel
--     record), BOSS RAID (no button: the boss waits by the main entrance and walking through its gate is the whole step. The boss, its
--     element, my fight tier and what it means, the reward clock, the fights running per tier, the next boss; Double Rewards;
--     which elements beat the boss; the medals at my tier's numbers) and LEADERS (ArenaState.Leaderboard,
--     top 10, the player's own row highlighted). Team balance: the Duels page's quick match box and the Raid page's boss
--     card start with UI/TeamFaces (the three faces, Edit team); Find a match, Challenge and a duel's Accept (the
--     side card's too) with an empty team open the Pets window in pick mode and send nothing (TeamFaces.Ensure, no silent
--     auto-fill).
--   * Champion Ring window (Portal_Ring's prompt, OpenPanel = "Ring"): the record "Best: Round N" and the runs, the best
--     of this server (Portal_Ring's RingBoard attribute, top 3), the start picker (round 1 or a boss round 10, 20 ...
--     already beaten), the start round's champion, "Next win: +$X +Y XP", the TeamFaces row (the team the server will field;
--     pinned above the buttons, on a landscape phone in the right column; the champion's power against the team's rides
--     in it, U9-7 look) with Edit team (back here at the same start)
--     and START / CONTINUE -> BattleRequest("Ring", start), straight in; an empty team opens the Pets window instead. The
--     server's refusal toasts also show in the footer. A side toast when the player crosses the arena's edge: "Battle
--     Arena: pets can battle here" / "Safe zone: no pet battles here".
--   * Side cards (right edge, above the hotbar, never in the screen centre; ScreenGui "NimbusArenaSide"): a duel
--     invite (BattleState "Lobby".Invites) with Accept / Decline and a draining timer, the invite the player sent,
--     the quick-queue status with Leave and the Double Rewards countdown chip ("2x Rewards in 1:45", "2x Rewards 29:12").
--     Countdowns tick locally between two ArenaState messages. All of it hides in an obby match and while the player fights
--     (attribute InBattle).
--   * The boss gate's DarePrompt (OpenPanel = "Dare") is handed to RaidGateController.OpenDare, next to "Ring" and "Dungeon".
-- Remotes: BattleState ("Lobby" in), ArenaState (in), OpenPanel (in), Notify (in: ring refusals), BattleRequest (out:
-- Ring, Challenge, ChallengeReply, Queue, Unqueue, RaidDare, LeaveRaid). Every request is spaced on the client too (K.FIRE_GAP).
-- One side panel at a time: opening one closes the menu windows, the Pet Index, the Fusion / Care windows, the Dungeon
-- window and the obby picker, and their opening closes this one. Esc / gamepad B / the red X close it; walking away from
-- the Ring portal closes the Ring window. Readability rule: everything is designed in 1080p pixels (body 19, captions
-- >= 18, buttons 22, titles 26-34) under ONE UIScale, so phones keep >= 14 px.
-- Plain Lua 5.1-compatible syntax only. All fonts come from Theme roles; no asset ids.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7b) the trophies, swords and crowns
local SignKit = require(Shared:WaitForChild("SignKit")) -- (kit-b U9-7) the nails, the timer's block row
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local NeonKit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit"))
local TeamFaces = require(Client:WaitForChild("UI"):WaitForChild("TeamFaces"))
local State = require(Client:WaitForChild("State"))

-- other engineers' shared modules: optional, every use is guarded
local function optionalShared(name)
	local module = Shared:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	warn("[ArenaController] " .. name .. " is unavailable: " .. tostring(result))
	return nil
end

local PetCatalog = optionalShared("PetCatalog")
local PetKeys = optionalShared("PetKeys")
local BattleCatalog = nil -- resolved on first use (see catalog())

local ArenaController = {}
ArenaController.Opened = Util.Signal()
ArenaController.Closed = Util.Signal()

----------------------------------------------------------------------
-- Tunables (design pixels of a 1080p screen unless noted)
----------------------------------------------------------------------
local K = {
	DISPLAY_ORDER = 23, -- above NimbusMenu (20), the Pet Index (21) and the Fusion window (22)
	SIDE_ORDER = 12, -- side cards: above the HUD (10) and the hotbar (11), below the windows
	PREF_W = 640, -- Phase 5 (6.6): the Arena / Ring windows are NeonKit side panels of 640 x 860 design px
	PREF_H = 860,
	TALL = 760, -- windows narrower than this use the single-column layout (every docked window)
	NARROW = 1000,
	SHORT = 560, -- docked lower than this (landscape phones): the compact rows
	DUELS_ONE_H = 700, -- (U9-7 look) a docked window lower than this (a portrait sheet, a landscape phone) shows Duels as one list
	FACES_NARROW = 560, -- a window narrower than this (phones) shows the team's faces in the Compact row
	LOW = 640, -- a Ring window lower than this (a portrait phone) keeps only a thin record under the detail
	INSET_X = 24, -- the panel frame around Panel.Content (CloudUI.ContentInset)
	INSET_Y = 82,
	FIRE_GAP = 0.5, -- seconds between two sends of the same request
	RING_RANGE = 28, -- studs from the Champion Ring portal where START works (the server allows 30)
	WALK_AWAY = 70, -- studs from the portal that close a Ring window opened there
	ARENA_SLACK = 12, -- studs around the arena's bounding box that still count as "in the arena"
	SIDE_W = 340, -- side cards
	SIDE_CLOCK_W = 76, -- an invite card's countdown (hourglass + "0:28"), right-aligned in its own label
	SIDE_BOTTOM = 112, -- design px above the bottom edge (clear of the hotbar's corner and the HUD)
	SIDE_BOTTOM_TOUCH = 210, -- touch screens: above Roblox's jump button
	SIDE_BOTTOM_PORTRAIT = 340, -- portrait phones: above the HUD's raised bottom-left block (vitals + currency)
	SIDE_MAX_CARDS = 3,
	SIDE_MAX_CARDS_SHORT = 1,
	SIDE_RIGHT_SHORT = 72, -- (kit-b U9-7) screen px from the right edge on a landscape phone: clear of the HUD's gift dock
	TIMER_BLOCKS = 12, -- (kit-b U9-7) an invite card's draining timer: 12 gold blocks
	ANNOUNCE = 120, -- seconds before Double Rewards when the countdown chip appears (BattleCatalog.Events.Schedule's AnnounceSeconds)
	BACK_ACTION = "NimbusArenaBack",
	TICK = 0.25, -- seconds between two refreshes of the live numbers
	ATTR_IN_BATTLE = "InBattle", -- BattleService's attribute (the battle id while the player fights)
}

-- (kit-b U9-7) the Signboard palette (the pitch's kit B, one colour by role; the Index's U8 helpers): brown ink on stone, the
-- muted brown for captions, sunk stone wells for the sections, raised stone tiles for the rows, square tags in a role's
-- colour with the ink that reads on it; coloured text is darkened until it reads 4.5:1 on a well (#F3E6C8): green good,
-- burnt orange a warning, the red lip bad, a deep blue practice, a deep violet Double Rewards
local Colors = Theme.Colors
local SIGN = Theme.Sign
local INK = SIGN.Text
local MUTED = SIGN.TextMuted
local C = {
	Arena = SIGN.Red, -- the panels' accent (the invite side card's stripe)
	Practice = Color3.fromRGB(31, 95, 150), -- #1F5F96, a practice duel (no trophies, no rewards): 5.4:1 on a well
	PracticeTag = SIGN.Sky,
	Power = INK, -- numbers read in ink, their icon says what they are
	GoodText = Color3.fromRGB(37, 107, 41), -- #256B29: 5.3:1 on a well
	WarnText = Color3.fromRGB(148, 86, 10), -- #94560A: 4.7:1 on a well
	BadText = SIGN.RedLip, -- 4.6:1 on a well
	Boss = SIGN.Red,
	Next = SIGN.Sky,
	Band = SIGN.Sky,
	Double = Color3.fromRGB(94, 63, 174), -- #5E3FAE: 6.1:1 on a well
	Waiting = SIGN.Gold,
	Down = SIGN.Sky,
	Sent = SIGN.Well,
	Medal = { SIGN.Gold, Color3.fromRGB(200, 210, 226), Color3.fromRGB(214, 146, 92) }, -- gold, silver, bronze (brown ink on each)
	-- (U9-7 look) a raid tier's chip, rising in heat (the Raid page's rows and the dare panel: ArenaController.TierColor)
	Tier = { Starter = SIGN.Grass, Mid = SIGN.Sky, High = SIGN.Gold, Max = SIGN.Red },
}

-- typography as UTF-8 escapes (the source stays ASCII). kit-b U7b: the trophies, swords and crowns are PixelIcons
-- (lead(): the icon in front of a label's text), a sentence says the word ("+20 trophies", "200 tokens"); the emoji went
local G = {
	-- (no gem glyph: lobby-shop Task 15, spec 5.7: text-only lines say "gems" in words)
	Bullet = "\194\183",
	Double = "\195\151", -- the multiplication sign (x2 rewards), a Latin-1 sign every UI font has
}
local ICON = { Trophy = "trophy", Swords = "sword", Crown = "crown" }

-- (kit-b U9-7) a label sized to its text (the U9-6 fitPill rule): at least its measured width with its padding (a lead
-- icon's inset too) and 4 px to spare, refitted when its text changes; AutomaticSize X on top lets the engine, which knows
-- the face's real widths, grow it further where the guess is short. (U9-7 review) FITS holds `true` only: Luau has no
-- ephemerons, so a value that closed over its label would keep every destroyed label alive; the Text connection (the
-- label's own, dropped on Destroy) holds the only closure, as Theme.keepCaps does
local FITS = setmetatable({}, { __mode = "k" })
-- a rough width of `text` at `size` px in the rounded face (capitals and digits 0.68 em, small letters 0.58, a space
-- 0.3, a sign 0.4): the floor under the measured width, so a label built before the font's metrics are known is never short
local function roughWidth(text, size)
	local em = 0
	for ch in tostring(text):gmatch(".") do
		if ch:match("[%u%d]") then
			em = em + 0.68
		elseif ch:match("%l") then
			em = em + 0.58
		elseif ch == " " then
			em = em + 0.3
		else
			em = em + 0.4
		end
	end
	return em * size
end
-- the design width fit() gives `label` for `text` (its own text when nil): the measured width, its padding, 4 px
local function fitW(label, text)
	text = text or label.Text
	local pad = label:FindFirstChildOfClass("UIPadding")
	local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
	local role = label:GetAttribute("FontRole") or "Body"
	local shown = Theme.CapsRoles[role] and Theme.Caps(text) or text
	local ok, size = pcall(Theme.Measure, text, role, label.TextSize)
	local tw = math.max((ok and typeof(size) == "Vector2") and size.X or 0, roughWidth(shown, label.TextSize))
	return math.ceil(tw) + inset + 4
end
local function fit(label)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.new(0, fitW(label), label.Size.Y.Scale, label.Size.Y.Offset)
end
local function fitWidth(label)
	FITS[label] = true
	fit(label)
	label:GetPropertyChangedSignal("Text"):Connect(function()
		fit(label)
	end)
	return label
end

-- (kit-b U7b) the PixelIcon `icon` in front of `label`'s text (set once: the text may change after); returns the label
local function lead(label, icon)
	PixelIcon.Lead(label, ICON[icon] or icon)
	if FITS[label] then
		fit(label) -- the icon's inset came after the fit
	end
	return label
end

----------------------------------------------------------------------
-- Module state
----------------------------------------------------------------------
local LocalPlayer = nil
local initialized = false
local U = {} -- gui references
local S = {
	Open = nil, -- "Arena" | "Ring" | nil
	Token = 0,
	Tab = "Duels",
	Arena = nil, -- last ArenaState
	ArenaAt = 0, -- os.clock() when it arrived
	Lobby = nil, -- last BattleState "Lobby"
	LobbyAt = 0,
	RingAt = nil, -- the portal part when the Champion Ring window was opened there
	BackBound = false,
	LastFire = {},
	Built = {},
	Tall = false,
	Narrow = false,
	Short = false,
	Warned = {},
	ArenaBox = nil, -- { CFrame, Size } of workspace.BattleArena (static, measured once)
}
local Win = {} -- per-window widget tables: Win.Arena, Win.Ring
local PAGE_PAD = CloudUI.Metrics.SignPagePad -- (U9-7 look) the dock family's one page inset

local refreshOpen, refreshSide, screenFactor -- forward declarations

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function warnOnce(key, err)
	if not S.Warned[key] then
		S.Warned[key] = true
		warn("[ArenaController] " .. key .. ": " .. tostring(err))
	end
end

local function safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warnOnce(key, err)
	end
	return ok
end

local function catalog()
	if not BattleCatalog then
		BattleCatalog = optionalShared("BattleCatalog")
	end
	return BattleCatalog
end

local function makeFrame(parent, name, props)
	local p = props or {}
	p.Name = name
	if p.BackgroundTransparency == nil then
		p.BackgroundTransparency = 1
	end
	p.BorderSizePixel = 0
	p.Parent = parent
	return Util.Create("Frame", p)
end

local function makeText(parent, name, text, role, size, color, props)
	local p = { Name = name }
	if props then
		for key, value in pairs(props) do
			p[key] = value
		end
	end
	local label = Theme.Label(tostring(text), role, {
		Size = size,
		Color = color or INK,
		Props = p,
	})
	label.Parent = parent
	return label
end

local function stroke(parent, color, thickness, transparency)
	return Theme.Stroke(parent, color or SIGN.Wood, thickness or 3, transparency or 0)
end

-- (kit-b U9-7) a square edge with mitred corners (kit B has no rounded blocks; the Index's edge())
local function edge(parent, color, thickness)
	local s = stroke(parent, color, thickness, 0)
	s.Name = "SignEdge"
	s.LineJoinMode = Enum.LineJoinMode.Miter
	return s
end

local function pad(parent, left, top, right, bottom)
	return Util.Create("UIPadding", {
		PaddingLeft = UDim.new(0, left or 0),
		PaddingTop = UDim.new(0, top or 0),
		PaddingRight = UDim.new(0, right or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
		Parent = parent,
	})
end

local function listLayout(parent, direction, gap, hAlign, vAlign)
	return Util.Create("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 0),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

local function scroller(parent, name, props)
	local p = props or {}
	p.Name = name
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.ScrollingDirection = Enum.ScrollingDirection.Y
	p.Parent = parent
	return SignKit.ScrollBar(Util.Create("ScrollingFrame", p)) -- (U9-7 look) the kit's wood bar, square ends
end

-- (U9-7 look) the design px of a list's viewport that ends after its last WHOLE card: its top pad, the cards and the gaps
-- between them, `edge` px for the last card's outer edge (a stroke draws outside its box); the whole content (its bottom
-- pad too) when it all fits; `avail` when fewer than `minCards` (default 1) fit (that list scrolls). Measured from the
-- cards' own heights (a list's viewport never changes them), `s` = the window's scale. -> design px, whole cards shown
local function wholeCards(scroll, avail, padTop, padBottom, gap, edgePx, s, minCards)
	local cards = {}
	for _, c in ipairs(scroll:GetChildren()) do
		if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.Y > 0 then
			cards[#cards + 1] = c
		end
	end
	table.sort(cards, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local y, last, n = padTop, nil, 0
	for _, c in ipairs(cards) do
		local bottom = y + c.AbsoluteSize.Y / s
		if bottom + edgePx > avail then
			break
		end
		last, n = bottom, n + 1
		y = bottom + gap
	end
	if not last or n < (minCards or 1) then
		return avail, n
	end
	if n == #cards then
		return math.min(avail, math.ceil(math.max(last + edgePx, last + padBottom))), n
	end
	return math.ceil(last + edgePx), n
end

-- (kit-b U9-7) a sunk stone well (the pitch's .wl): flat, its own darker edge
local function inset(parent, name, props)
	local p = props or {}
	p.BackgroundColor3 = SIGN.Well
	p.BackgroundTransparency = 0
	local frame = makeFrame(parent, name, p)
	edge(frame, SIGN.WellEdge, 2)
	return frame
end

-- (kit-b U9-7) a raised stone tile (a row or a card inside a well): the tile face, a wood edge, the stone lip along its
-- bottom (lipPx; 0 for a tile whose children a UIListLayout places, where the lip frame would be laid out as a row)
local function tile(parent, name, props, lipPx)
	local frame = makeFrame(parent, name, props or {})
	CloudUI.SignBlock(frame, "Stone", { EdgePx = 2, LipPx = lipPx or 4 })
	return frame
end

local function autoText(parent, name, text, role, size, color, order)
	return fitWidth(makeText(parent, name, text, role, size, color, {
		Size = UDim2.fromOffset(0, size + 8),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order or 0,
	}))
end

local function wrapText(parent, name, text, role, size, color, order)
	return makeText(parent, name, text, role, size, color, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order or 0,
	})
end

local function clearChildren(frame)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- (kit-b U9-7) the colour a tag paints: a mid-tone that no ink reads 4.5:1 on is lightened until brown does
local function readable(color)
	for _ = 1, 6 do
		if Theme.Contrast(Theme.TextOn(color), color) >= 4.6 then
			break
		end
		color = Theme.Lighten(color, 0.08)
	end
	return color
end

-- (kit-b U9-7) a small square tag (the pitch's .chp, the Index's signPill): the colour, the ink that reads on it, a wood edge
local function colorPill(parent, name, text, color, size, order)
	color = readable(color)
	local textSize = size or 18
	local pill = Theme.Label(text, "Heading", {
		Size = textSize,
		Color = Theme.TextOn(color),
		Props = {
			Name = name,
			BackgroundTransparency = 0,
			BackgroundColor3 = color,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, textSize + 10),
			LayoutOrder = order or 0,
		},
	})
	edge(pill, SIGN.Wood, 2)
	pad(pill, 9, 0, 9, 1)
	pill.Parent = parent
	return fitWidth(pill)
end

-- repaints a colorPill in a new colour (the boss state's LIVE / CLEARED)
local function paintPill(pill, color)
	color = readable(color)
	pill.BackgroundColor3 = color
	pill.TextColor3 = Theme.TextOn(color)
end

local function elementColor(element)
	local info = Config.Elements and Config.Elements.Info and Config.Elements.Info[element]
	return info and info.Color or SIGN.Stone
end

-- (kit-b U9-7) the element's square chip with its drawn icon and its name (CloudUI.ElementChip, as on the Pets cards and
-- in the Index; was a rounded glossy pill)
local function elementPill(parent, element, size, order)
	local chip = CloudUI.ElementChip(parent, element, (size or 18) + 10, {
		Label = element,
		TextSize = size or 18,
		Role = "Heading",
		Name = "Element_" .. tostring(element),
		LayoutOrder = order or 0,
	})
	if not chip then
		chip = colorPill(parent, "Element_" .. tostring(element), tostring(element), elementColor(element), size, order)
	elseif chip:FindFirstChild("Label") then
		fitWidth(chip.Label)
	end
	return chip
end

local function commas(n)
	return Util.Commas(math.floor(tonumber(n) or 0))
end

local function clock(seconds)
	seconds = math.max(0, math.floor((tonumber(seconds) or 0) + 0.5))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

local function tween(inst, seconds, goal, style, direction)
	return Util.Tween(inst, seconds, goal, style, direction)
end

local function rarityColor(def)
	return CloudUI.RarityColor(def and def.Rarity)
end

local function rarityText(def)
	if def and def.Rarity == "Secret" then
		return Color3.fromRGB(196, 168, 255)
	end
	return Theme.Lighten(rarityColor(def), 0.3)
end

local function elementsOf(def)
	if type(def) ~= "table" then
		return {}
	end
	if PetCatalog and type(PetCatalog.ElementsOf) == "function" then
		local ok, list = pcall(PetCatalog.ElementsOf, def)
		if ok and type(list) == "table" then
			return list
		end
	end
	if type(def.Element) == "string" then
		return { def.Element }
	end
	return {}
end

----------------------------------------------------------------------
-- Game state readers
----------------------------------------------------------------------
local function attr(name)
	return LocalPlayer and LocalPlayer:GetAttribute(name) or nil
end

local function inMatch()
	return attr(Config.Attr.InMatch) == true
end

local function battleId()
	local id = attr((Config.Attr and Config.Attr.InBattle) or K.ATTR_IN_BATTLE)
	if type(id) == "string" and id ~= "" then
		return id
	end
	return nil
end

local function battleData()
	if type(State.Battle) == "function" then
		local ok, b = pcall(State.Battle)
		if ok and type(b) == "table" then
			return b
		end
	end
	return { Trophies = 0, PvPWins = 0, PvPLosses = 0, Raids = 0 }
end

local function teamPower(entries)
	local BC = catalog()
	if not BC or type(BC.TeamPower) ~= "function" then
		return 0
	end
	local ok, p = pcall(BC.TeamPower, entries)
	return ok and tonumber(p) or 0
end

local function petDef(petId, tier)
	if PetKeys and type(PetKeys.DefOf) == "function" and type(PetKeys.Make) == "function" and tier and tier ~= "Normal" then
		local ok, def = pcall(function()
			return PetKeys.DefOf(PetKeys.Make(petId, tier), nil)
		end)
		if ok and type(def) == "table" then
			return def
		end
	end
	if PetCatalog and type(PetCatalog.Get) == "function" then
		return PetCatalog.Get(petId)
	end
	return nil
end

-- seconds left of a countdown field of the last ArenaState, ticking locally
local function arenaSeconds(value)
	local n = tonumber(value)
	if not n then
		return nil
	end
	return math.max(0, n - (os.clock() - S.ArenaAt))
end

local function lobbySeconds(value)
	local n = tonumber(value)
	if not n then
		return nil
	end
	return math.max(0, n - (os.clock() - S.LobbyAt))
end

local function rootPosition()
	local character = LocalPlayer and LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function arenaModel()
	return Workspace:FindFirstChild("BattleArena")
end

local function positionOf(inst)
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetBoundingBox()
		end)
		if ok and cf then
			return cf.Position
		end
	end
	local part = inst:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

-- true / false when the arena is known, nil when it cannot be told (the server decides then)
local function inArena()
	local pos = rootPosition()
	local arena = arenaModel()
	if not pos or not arena or not arena:IsA("Model") then
		return nil
	end
	if not S.ArenaBox then
		local ok, cf, size = pcall(function()
			return arena:GetBoundingBox()
		end)
		if not ok or not cf then
			return nil
		end
		S.ArenaBox = { CFrame = cf, Size = size }
	end
	local rel = S.ArenaBox.CFrame:PointToObjectSpace(pos)
	local half = S.ArenaBox.Size / 2
	local m = K.ARENA_SLACK
	return math.abs(rel.X) <= half.X + m and math.abs(rel.Z) <= half.Z + m and rel.Y <= half.Y + 40 and rel.Y >= -half.Y - 40
end

----------------------------------------------------------------------
-- Requests (BattleRequest; spaced here, validated on the server)
----------------------------------------------------------------------
local requestRemote = nil

local function request(action, a, b)
	local now = os.clock()
	local key = action .. "|" .. tostring(a)
	if S.LastFire[key] and now - S.LastFire[key] < K.FIRE_GAP then
		return false
	end
	if not requestRemote then
		local ok, remote = pcall(Remotes.Get, "BattleRequest")
		if ok and remote then
			requestRemote = remote
		end
	end
	if not requestRemote then
		return false
	end
	S.LastFire[key] = now
	local ok, err = pcall(function()
		requestRemote:FireServer(action, a, b)
	end)
	if not ok then
		warnOnce("BattleRequest " .. action, err)
	end
	return ok
end

-- a short hint at the right edge (never in the screen centre), e.g. "Walk into the Battle Arena to duel!"
local function toast(text, kind)
	if not U.HintGui then
		return
	end
	S.HintToken = (S.HintToken or 0) + 1
	local mine = S.HintToken
	U.HintLabel.Text = tostring(text)
	U.HintFrame.BackgroundColor3 = (kind == "bad") and SIGN.Red or SIGN.Tile -- (kit-b U9-7) a stone notice, red when refused
	U.HintFrame.Visible = true
	U.HintScale.Scale = screenFactor and screenFactor() or 1
	task.delay(2.8, function()
		if S.HintToken == mine and U.HintFrame then
			U.HintFrame.Visible = false
		end
	end)
end

local function otherController(name)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, mod = pcall(require, module)
	if ok and type(mod) == "table" then
		return mod
	end
	return nil
end

----------------------------------------------------------------------
-- Window frame (one CloudUI panel per window, both in the ScreenGui NimbusArena)
----------------------------------------------------------------------
local function guiArea()
	local size = U.Gui and U.Gui.AbsoluteSize or Vector2.new(1280, 720)
	if size.X < 2 or size.Y < 2 then
		return Vector2.new(1280, 720)
	end
	return size
end

function screenFactor()
	local camera = Workspace.CurrentCamera
	local vp = camera and camera.ViewportSize
	if vp and vp.Y > 2 then
		return Theme.ScreenFactor(vp.Y)
	end
	return Theme.ScreenFactor(guiArea().Y)
end

local function newWindow(id, title)
	local win = { Id = id }
	win.Holder = makeFrame(U.Gui, "Window_" .. id, {
		Size = UDim2.fromOffset(K.PREF_W, K.PREF_H),
		Visible = false,
		ZIndex = 3,
	})
	win.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = win.Holder })
	-- Phase 5 (6.6): docked right on landscape screens, a bottom sheet on portrait phones (NeonKit.Dock), no dimming
	win.Dock = NeonKit.Dock(win.Holder, win.Fit, K.PREF_W, K.PREF_H)
	win.Panel = CloudUI.Panel({
		Name = id .. "Panel",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Title = title,
		Closable = true,
		Skin = "Signboard", -- (kit-b U9-7) roof, navy header with the trophy / crown, wood frame, stone body
		Icon = (id == "Ring") and Config.Icons.Ring or Config.Icons.Arena,
		OnClose = function()
			ArenaController.Close()
		end,
		Parent = win.Holder,
	})
	-- (U9-7 look) a docked window's band stays inside the frame, no tails (its right tail ran off the screen edge): the
	-- header shape Index and the Food Machine wear on the same dock
	SignKit.HeaderOverhang(win.Panel.TitleBar, false)
	win.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = win.Panel.Root })
	Win[id] = win
	return win
end

-- the docked size (design px) -> the window's own layout: every docked window is narrow ("tall" = one column);
-- "short" = a landscape phone (the window is lower than K.SHORT)
local function layoutWindow(win)
	if win.Dock and win.Dock.Refresh then
		win.Dock.Refresh()
	end
	local rect = win.Dock and win.Dock.Rect
	local w = rect and math.floor(rect.designW + 0.5) or K.PREF_W
	local h = rect and math.floor(rect.designH + 0.5) or K.PREF_H
	local tall = w < K.TALL
	S.Tall = tall
	S.Narrow = w < K.NARROW
	S.Short = h < K.SHORT
	if win.OnLayout and (win.W ~= w or win.H ~= h) then
		win.W, win.H = w, h
		safe("layout " .. win.Id, win.OnLayout, w, h, S.Narrow, S.Short, tall)
	end
end

----------------------------------------------------------------------
-- Champion Ring window (Phase 4, "Phase 4 build contract" 3.8): the record ("Best: Round N"), the best of this server
-- (Portal_Ring's RingBoard attribute), the start picker (round 1 or a boss round already beaten), the next round's
-- champion, the fighters with their power, "Next win: +$X +Y XP" and START -> BattleRequest("Ring", start). The
-- server decides everything again (StartRing); its refusal toasts also show in the window's footer. Every helper of
-- the ring lives in this one table (the file stays far under the 200-locals limit).
----------------------------------------------------------------------
local Ring = {
	Start = 1, -- the picked start round
	Pending = false, -- START was sent, no Start / refusal yet
	PendingAt = 0,
	Refusal = nil, -- the last ring refusal toast of the server (shown in the footer for a few seconds)
	RefusalAt = 0,
	LastZone = nil, -- safe-zone toast: true in the Battle Arena, false outside, nil unknown
	BattleAt = -100, -- os.clock() when the player last fought (no zone toast right after a battle's return teleport)
	TILE_H = 66, -- design px of a start picker tile
	BUTTON_H = 56, -- design px of START: >= 44 px under the 0.8 touch scale
	VS_H = 56, -- (U9-7 look) the champion vs your team in the team row: caption over number (beside Edit team, a column's line)
	VS_LINE_H = 30, -- ...caption and number on one line under the faces of a Compact row (a portrait phone)
}

-- where the Pets window comes back to when the team is edited from an open panel (spec s.2: the same tab and start round)
local function panelReturn()
	if S.Open == "Ring" then
		return { Window = "Ring", Start = Ring.Start, Portal = S.RingAt }
	elseif S.Open == "Arena" then
		return { Window = "Arena", Tab = S.Tab }
	end
	return nil
end

-- runs fn when the player has a battle team; without one the Pets window opens in pick mode and nothing is sent
local function withTeam(fn)
	TeamFaces.Ensure(function()
		safe("team portal", fn)
	end, panelReturn())
end

-- the server's entry refusals (BattleService.StartRing; prefixes of its Notify texts)
Ring.REFUSALS = {
	"Claim your home first", "You need a pet", "Your team is empty", "Your whole team is busy", "Walk to the Champion Ring portal",
	"Your save is still loading", "Start from round 1 or a boss round", "Every ring is busy", "Finish your obby match",
	"Leave the portal party", "You are already in a battle", "Wait until you respawn", "The server is restarting",
}

function Ring.cfg()
	local BC = catalog()
	return BC and type(BC.Ring) == "table" and BC.Ring or {}
end

function Ring.bossEvery()
	return math.max(1, math.floor(tonumber(Ring.cfg().BossEvery) or 10))
end

-- the record { Best, Runs } (State.Ring, synced by ProfileSync)
function Ring.record()
	local ok, r = pcall(function()
		return State.Ring()
	end)
	r = (ok and type(r) == "table") and r or {}
	return math.max(0, math.floor(tonumber(r.Best) or 0)), math.max(0, math.floor(tonumber(r.Runs) or 0))
end

function Ring.portal()
	local arena = arenaModel()
	local model = arena and arena:FindFirstChild("Portal_Ring", true) or nil
	if not model then
		model = Workspace:FindFirstChild("Portal_Ring", true)
	end
	return model
end

-- where the distance is measured to: the part the prompt sat on, else Portal_Ring's PortalPad (or the model)
function Ring.anchor()
	if S.RingAt and S.RingAt.Parent then
		return S.RingAt
	end
	local model = Ring.portal()
	return model and (model:FindFirstChild("PortalPad", true) or model) or nil
end

function Ring.distance()
	local pos = rootPosition()
	local at = positionOf(Ring.anchor())
	if not pos or not at then
		return nil
	end
	local d = pos - at
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- "Alex|31;Sam|24;Kim|20" (written by BattleService on Portal_Ring and its pad) -> { { Name, Round }... } best first
function Ring.board()
	local model = Ring.portal()
	local text = model and model:GetAttribute("RingBoard") or nil
	if type(text) ~= "string" or text == "" then
		local pad = model and model:FindFirstChild("PortalPad", true)
		text = pad and pad:GetAttribute("RingBoard") or nil
	end
	local list = {}
	if type(text) == "string" then
		for entry in text:gmatch("[^;]+") do
			local name, round = entry:match("^(.-)|(%d+)$")
			round = tonumber(round)
			if name and name ~= "" and round and round > 0 then
				list[#list + 1] = { Name = name:gsub("[%c<>&]", ""), Round = math.floor(round) }
			end
		end
	end
	table.sort(list, function(a, b)
		if a.Round ~= b.Round then
			return a.Round > b.Round
		end
		return a.Name < b.Name
	end)
	while #list > 3 do
		table.remove(list)
	end
	return list
end

-- the start rounds the server accepts: 1 and every boss round already beaten (the latest seven of them)
function Ring.starts(best)
	local every = Ring.bossEvery()
	local out = { 1 }
	local top = math.floor(best / every)
	for k = math.max(1, top - 6), top do
		out[#out + 1] = k * every
	end
	return out
end

-- the start a fresh visit opens on: the highest unlocked one the fighters should beat (BattleCatalog.RingPickStart)
function Ring.pickStart(starts)
	local BC = catalog()
	if BC and type(BC.RingPickStart) == "function" then
		local ok, round = pcall(BC.RingPickStart, Ring.fighters(), starts)
		if ok and type(round) == "number" then
			return round
		end
	end
	return starts[1]
end

function Ring.ownedKeys()
	local ok, keys = pcall(State.Keys)
	return (ok and type(keys) == "table") and keys or {}
end

-- the fighters the server will field: the team, minus busy pets (no equipped / strongest sources: an empty team is refused)
function Ring.fighters()
	return TeamFaces.Entries()
end

-- the garden's coins per second (the plot attribute IncomePerSecond): ring Cash is a few seconds of it
function Ring.income()
	local index = attr(Config.Attr.SpotIndex)
	if type(index) ~= "number" then
		return 0
	end
	local folder = Ring.Folder
	if not (folder and folder.Parent and folder:GetAttribute("SpotIndex") == index) then
		local lobby = Workspace:FindFirstChild("NimbusLobby")
		folder = lobby and lobby:FindFirstChild(string.format("Spot_%02d", index), true) or nil
		Ring.Folder = folder
	end
	local value = folder and folder:GetAttribute("IncomePerSecond")
	return type(value) == "number" and value or 0
end

-- "Common", "Uncommon or Rare"
function Ring.bandText(round)
	local cfg = Ring.cfg()
	if round <= #(cfg.EasyRounds or {}) then
		return "Common"
	end
	for _, band in ipairs(cfg.Bands or {}) do
		if round >= (tonumber(band.From) or 0) and (band.To == nil or round <= band.To) then
			local names = band.Rarities or {}
			if #names <= 1 then
				return tostring(names[1] or "")
			end
			return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
		end
	end
	return ""
end

-- the round `round`: { Boss, Power (about: the run's seed picks the species), Band, Cash, Xp, Tokens, Record }
function Ring.preview(round, best)
	local BC = catalog()
	local out = { Round = round, Boss = round % Ring.bossEvery() == 0, Power = 0, Band = Ring.bandText(round), Cash = 0, Xp = 0,
		Tokens = 0, Record = round > best }
	if BC and type(BC.RingPower) == "function" then
		local ok, p = pcall(BC.RingPower, round, 1)
		out.Power = ok and tonumber(p) or 0
	end
	if BC and type(BC.RingRewards) == "function" then
		local ok, r = pcall(BC.RingRewards, round, Ring.income(), out.Record)
		if ok and type(r) == "table" then
			out.Cash, out.Xp, out.Tokens = tonumber(r.Cash) or 0, tonumber(r.Xp) or 0, tonumber(r.Tokens) or 0
		end
	end
	return out
end

-- why START cannot work right now (the server's checks, in its order), or nil. An empty team is not a reason: START then
-- leads to the Pets window (ArenaController.StartRing).
function Ring.why()
	if type(attr(Config.Attr.SpotIndex)) ~= "number" then
		return "Claim your home first: " .. CloudUI.PromptWords() .. " at a free gate."
	end
	if #Ring.ownedKeys() == 0 then
		return "You need a pet: spin a roulette in the Cloud Shop."
	end
	if inMatch() then
		return "Finish your obby match first."
	end
	if battleId() then
		return "You are already in a battle."
	end
	local d = Ring.distance()
	if d and d > K.RING_RANGE then
		return "Walk to the Champion Ring portal."
	end
	if Ring.Refusal and os.clock() - Ring.RefusalAt < 6 then
		return Ring.Refusal
	end
	return nil
end

function Ring.money(n)
	return "$" .. commas(n)
end

-- the start picker tile of `round`
function Ring.startTile(ui, round, order)
	local boss = round > 1
	local tile = {}
	-- (kit-b U9-7) a stone block, gold when picked (Ring.refresh): its labels ride a PressFace, so a press sinks them onto
	-- the lip with the face; a boss round carries the crown in the red lip's colour
	tile.Button = CloudUI.Button({
		Name = "Start" .. round,
		Text = "",
		Style = "Gray",
		Skin = "Sign",
		LayoutOrder = order,
		Parent = ui.Picker,
	})
	local face = makeFrame(tile.Button, "PressFace", { Size = UDim2.new(1, 0, 1, -CloudUI.SignMetrics.Lip), ZIndex = 3 })
	-- (playtest 2026-11-28 C32) caption and number stacked in the 50 px face: the caption 1..20, the number 20..50 (were a
	-- 4..26 caption over a 36 px number from 12: the ROUND / BOSS glyphs sat on the round's digits at every size)
	local caption = makeText(face, "Caption", boss and "BOSS" or "ROUND", "Heading", 18, boss and INK or MUTED, {
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, 0, 0, 19),
		ZIndex = 3,
	})
	if boss then
		PixelIcon.Lead(caption, ICON.Crown, { Colour = SIGN.RedLip })
	end
	tile.Caption = caption
	makeText(face, "Number", tostring(round), "Display", 28, INK, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 30),
		ZIndex = 3,
	})
	tile.Button.Activated:Connect(function()
		Ring.Start = round
		Ring.Refusal = nil
		refreshOpen()
	end)
	CloudUI.Tooltip(tile.Button, function()
		if round <= 1 then
			return "Start a new run at round 1"
		end
		return "Continue from boss round " .. round .. " (you beat it)"
	end)
	ui.Tiles[round] = tile
	return tile
end

-- (U9-7 look) the champion against your team, pinned in the team row's slot (TeamFaces props.SlotH) so the reason to press
-- START is never under the detail's fold: beside Edit team in a Card row, under it in a Column, under the faces in a
-- Compact row. Ring.refresh writes the numbers (the team's in the verdict's colour)
function Ring.buildVs(ui, slot)
	ui.VsPairs = {}
	for i, spec in ipairs({ { "Champ", "Champion (about)", C.Power }, { "Team", "Your team", INK } }) do
		local caption = fitWidth(makeText(slot, spec[1] .. "Caption", spec[2], "Heading", 19, MUTED, { Size = UDim2.fromOffset(0, 24) }))
		local value = lead(fitWidth(makeText(slot, spec[1] .. "Value", "", "Display", 26, spec[3], { Size = UDim2.fromOffset(0, 32) })), "Swords")
		ui[spec[1] .. "Caption"] = caption
		ui[spec[1] == "Champ" and "ChampPower" or "TeamPower"] = value
		ui.VsPairs[i] = { Caption = caption, Value = value }
	end
end

-- the champion's pair, then the team's: caption over number side by side (a Card row, beside Edit team), caption left and
-- number right on a line each (a Column: the right column of a landscape phone), or on one line, the champion's at the
-- left end and the team's at the right end (a Compact row). Placed from the fitted widths (Ring.refresh calls it again
-- after the numbers change)
function Ring.layoutVs(ui)
	local mode = ui.Faces.Mode()
	ui.ChampCaption.Text = (mode == "Card") and "Champion (about)" or "Champion"
	for i, pair in ipairs(ui.VsPairs) do
		local cap, val = pair.Caption, pair.Value
		-- one line on a portrait phone: 18 / 20 px (14.4 / 16 on the screen) so both pairs fit with room between them
		cap.TextSize = (mode == "Card") and 19 or 18
		-- a number held at the right end is right-aligned in its box (the box is fitted from a generous measure, so a
		-- left-aligned number would start short of the end, on its caption)
		local atRight = mode == "Column" or (mode == "Compact" and i == 2)
		local align = atRight and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		cap.TextXAlignment = (mode == "Compact" and i == 2) and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		local size = (mode == "Card") and 26 or 20
		if val.TextSize ~= size or val.TextXAlignment ~= align then
			val.TextSize = size
			val.TextXAlignment = align
			PixelIcon.Clear(val) -- the sword follows the number's size and side (Lead reads both once)
			lead(val, "Swords")
		end
		fit(cap)
		fit(val)
		local capW, valW = cap.Size.X.Offset, val.Size.X.Offset
		-- a right-aligned number's sword stands left of its box (Lead insets only a left-aligned text)
		local px = PixelIcon.Snap(size * 0.9)
		local swordW = atRight and (px + math.max(3, math.floor(px / 4))) or 0
		local left, right = Vector2.new(0, 0), Vector2.new(1, 0)
		if mode == "Compact" then
			local h = Ring.VS_LINE_H
			cap.Size, val.Size = UDim2.fromOffset(capW, h), UDim2.fromOffset(valW, h)
			cap.AnchorPoint, val.AnchorPoint = (i == 1) and left or right, (i == 1) and left or right
			cap.Position = (i == 1) and UDim2.fromOffset(0, 0) or UDim2.new(1, -(valW + swordW + 6), 0, 0)
			val.Position = (i == 1) and UDim2.fromOffset(capW + 4, 0) or UDim2.new(1, 0, 0, 0)
		elseif mode == "Column" then
			local y = (i - 1) * 28
			cap.Size, val.Size = UDim2.fromOffset(capW, 28), UDim2.fromOffset(valW, 28)
			cap.AnchorPoint, val.AnchorPoint = left, right
			cap.Position, val.Position = UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, y)
		else
			local x = (i - 1) * 0.5
			cap.Size, val.Size = UDim2.fromOffset(capW, 24), UDim2.fromOffset(valW, 32)
			cap.AnchorPoint, val.AnchorPoint = left, left
			cap.Position, val.Position = UDim2.new(x, 0, 0, 0), UDim2.new(x, 0, 0, 24)
		end
	end
end

function Ring.build()
	local win = newWindow("Ring", "Champion Ring")
	local content = win.Panel.Content
	local ui = { Tiles = {}, Handles = {}, Board = {} }
	win.Ui = ui

	-- side column: the record, the best of this server, how it works
	ui.Side = scroller(content, "Side", {})
	pad(ui.Side, 4, 4, 14, 8)
	listLayout(ui.Side, Enum.FillDirection.Vertical, 10)
	local rec = inset(ui.Side, "Record", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	pad(rec, 14, 8, 14, 10)
	listLayout(rec, Enum.FillDirection.Vertical, 2)
	makeText(rec, "Caption", "Your record", "Heading", 19, MUTED, {
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	ui.BestLabel = makeText(rec, "Best", "", "Display", 34, C.Power, {
		Size = UDim2.new(1, 0, 0, 42),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 2,
	})
	ui.RunsLabel = wrapText(rec, "Runs", "", "Body", 19, INK, 3)

	local board = inset(ui.Side, "ServerBest", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
	pad(board, 14, 8, 14, 10)
	listLayout(board, Enum.FillDirection.Vertical, 4)
	lead(makeText(board, "Caption", "Best in this server", "Heading", 20, INK, {
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
	}), "Trophy")
	for i = 1, 3 do
		local row = makeFrame(board, "Row" .. i, { Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 1 + i })
		local name = makeText(row, "Name", "", "Body", 19, INK, {
			Size = UDim2.new(1, -96, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local round = makeText(row, "Round", "", "Heading", 19, INK, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.fromOffset(96, 28),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		ui.Board[i] = { Row = row, Name = name, Round = round }
	end
	ui.BoardEmpty = wrapText(board, "Empty", "No record yet: be the first!", "Body", 19, MUTED, 9)

	local how = inset(ui.Side, "How", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 })
	pad(how, 14, 8, 14, 10)
	listLayout(how, Enum.FillDirection.Vertical, 4)
	local every = Ring.bossEvery()
	local tokens = math.floor(tonumber(Ring.cfg().BossTokens) or 100)
	wrapText(how, "Text", "Beat the champion, meet a stronger one! Every " .. every .. "th round is a BOSS round (first win: +"
		.. tokens .. " Tokens). A loss ends the run, but every win pays at once."
		.. " Your pets keep their HP from round to round, and a fainted pet sits out the rest of the run.", "Body", 19, INK, 1)
	ui.CashNote = wrapText(how, "CashNote", "", "Body", 18, MUTED, 2)

	-- detail: the start picker, the champion, the rewards, the fighters
	ui.Detail = inset(content, "Detail", {})
	ui.DetailScroll = scroller(ui.Detail, "Scroll", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) })
	pad(ui.DetailScroll, 14, 10, 16, 12)
	listLayout(ui.DetailScroll, Enum.FillDirection.Vertical, 10)
	local d = ui.DetailScroll
	makeText(d, "PickTitle", "Start from", "Heading", 20, MUTED, {
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	ui.Picker = makeFrame(d, "Picker", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
	ui.PickerLayout = Util.Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(104, Ring.TILE_H),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = ui.Picker,
	})

	local champ = tile(d, "Champion", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 }, 0)
	pad(champ, 14, 8, 14, 10)
	ui.Champ = champ
	listLayout(champ, Enum.FillDirection.Vertical, 6)
	-- the title row (wide windows also carry the tags in it; narrow ones show them on their own row)
	ui.ChampHead = makeFrame(champ, "Head", { Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 1 })
	listLayout(ui.ChampHead, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ui.ChampTitle = Theme.StyleTitle(autoText(ui.ChampHead, "Title", "", "Title", 26, INK, 0), "Section") -- (T0) a section head
	ui.ChampTitle.TextXAlignment = Enum.TextXAlignment.Left
	ui.ChampTags = makeFrame(champ, "Tags", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2 })
	listLayout(ui.ChampTags, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	-- (U9-7 look) the two powers are pinned in the team row (Ring.buildVs): the card keeps the title, the tags and the verdict
	ui.Verdict = wrapText(champ, "Verdict", "", "Body", 19, C.GoodText, 4)

	local rewards = tile(d, "Rewards", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4 }, 0)
	pad(rewards, 14, 8, 14, 10)
	ui.Rewards = rewards
	listLayout(rewards, Enum.FillDirection.Vertical, 4)
	ui.NextWin = wrapText(rewards, "NextWin", "", "Heading", 22, INK, 1)
	ui.RecordLine = wrapText(rewards, "Record", "", "Body", 19, C.Power, 2)

	-- a window too low for the side column keeps the record in the detail
	ui.BestInline = makeText(d, "BestInline", "", "Heading", 20, C.Power, {
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Visible = false,
		LayoutOrder = 5,
	})

	-- the team, pinned outside the scroller so it is never cut off: above the footer, in the right column on a landscape phone
	ui.FacesBox = makeFrame(ui.Detail, "FacesBox", {})
	ui.Faces = TeamFaces.New(ui.FacesBox, { ReturnTo = panelReturn, SlotH = { Compact = Ring.VS_LINE_H, Column = Ring.VS_H } })
	Ring.buildVs(ui, ui.Faces.Slot)

	-- footer (always in view): why START is off, START
	ui.Footer = makeFrame(ui.Detail, "Footer", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -10),
		Size = UDim2.new(1, -28, 0, Ring.BUTTON_H),
	})
	local actions = makeFrame(ui.Footer, "Actions", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, Ring.BUTTON_H),
	})
	ui.StartButton = CloudUI.Button({
		Name = "Start",
		Text = "Start", -- (playtest 2026-11-28 C47) the kit's buttons read in sentence case (was START / CONTINUE)
		Size = UDim2.new(1, 0, 0, Ring.BUTTON_H),
		Style = "Green",
		Skin = "Sign", -- (kit-b U9-7) THE green action of the window
		TextSize = 24,
		Parent = actions,
		Callback = function()
			safe("start ring", ArenaController.StartRing)
		end,
	})
	ui.Why = makeText(ui.Footer, "Why", "", "Body", 19, C.WarnText, {
		Size = UDim2.new(1, 0, 0, 44),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	})

	win.OnLayout = function(w, h, narrow, short, tall)
		local cw = w - K.INSET_X
		local sideW = narrow and 300 or 340
		local detailW
		ui.Short = short
		if tall then
			-- one column (every docked window): the detail first, the record and the board below it (on a portrait phone the
			-- thumbstick and jump button sit over them, not over START); a landscape phone's short window shows the
			-- detail only, the record inside it
			local sideH = short and 0 or (h < K.LOW and 72 or math.min(150, math.floor((h - K.INSET_Y) * 0.3)))
			local detailH = h - K.INSET_Y - 20 - (short and 0 or (sideH + 10))
			ui.Side.Visible = not short
			ui.BestInline.Visible = short
			ui.Detail.Position = UDim2.fromOffset(PAGE_PAD, 10)
			ui.Detail.Size = UDim2.new(1, -2 * PAGE_PAD, 0, detailH)
			ui.Side.Position = UDim2.fromOffset(PAGE_PAD, 10 + detailH + 10)
			ui.Side.Size = UDim2.new(1, -2 * PAGE_PAD, 0, sideH)
			-- (U9-7 look) Ring.live ends the detail after its last whole card and hands what it saves to the side
			ui.Stack = (not short) and { DetailH = detailH, SideH = sideH } or nil
			detailW = cw - 2 * PAGE_PAD
		else
			ui.Side.Visible = true
			ui.BestInline.Visible = false
			ui.Stack = nil
			ui.Side.Position = UDim2.fromOffset(PAGE_PAD, 10)
			ui.Side.Size = UDim2.new(0, sideW, 1, -20)
			ui.Detail.Position = UDim2.fromOffset(PAGE_PAD + sideW + 12, 10)
			ui.Detail.Size = UDim2.new(1, -(sideW + 12 + 2 * PAGE_PAD), 1, -20)
			detailW = cw - sideW - 12 - 2 * PAGE_PAD
		end
		-- a landscape phone: two columns, the split on the window's middle (the panel's frame + the detail's margin = 24 px of its
		-- left side): the scroller and START on the left, the team on the right, above Roblox's jump button
		ui.ColumnX = short and (math.ceil(w / 2) - 22) or nil
		ui.Faces.SetMode(short and "Column" or (w < K.FACES_NARROW and "Compact" or "Card"))
		local inner = (ui.ColumnX and (ui.ColumnX - 8) or detailW) - 8 - 30
		ui.TagsInline = inner >= 640
		local tileCols = math.max(short and 2 or 3, math.min(8, math.floor((inner + 8) / (96 + 8))))
		local tileW = math.min(112, math.floor((inner - (tileCols - 1) * 8) / tileCols))
		ui.PickerLayout.CellSize = UDim2.fromOffset(tileW, Ring.TILE_H)
		ui.WhyH = short and 72 or 44
		ui.Why.Size = UDim2.new(1, 0, 0, ui.WhyH)
		-- landscape phones: "Next win" comes right under the picker
		ui.Rewards.LayoutOrder = short and 3 or 4
		ui.Champ.LayoutOrder = short and 4 or 3
		Ring.layoutVs(ui)
		ui.FooterInset = ui.ColumnX and (detailW - ui.ColumnX + 20) or 28
	end

	win.Refresh = function()
		Ring.refresh(win, ui)
	end
	win.Live = function()
		Ring.live(win, ui)
	end
	return win
end

function Ring.verdict(mine, champ)
	if champ <= 0 then
		return "", C.GoodText
	end
	if mine <= 0 then
		return "Put pets in your team first!", C.WarnText
	end
	local ratio = mine / champ
	if ratio >= (Ring.cfg().ReadyRatio or 1.15) then
		return "Your pets look ready: go for it!", C.GoodText
	elseif ratio >= 0.9 then
		return "A close fight: tap SPECIAL when it is ready.", C.WarnText
	end
	return "A strong champion! Feed, train or EVOLVE your pets.", C.BadText
end

function Ring.refresh(win, ui)
	local best, runs = Ring.record()
	local starts = Ring.starts(best)
	local valid = false
	for _, r in ipairs(starts) do
		valid = valid or r == Ring.Start
	end
	if not valid then
		Ring.Start = 1
	end
	local start = Ring.Start
	-- record + the server's best
	ui.BestLabel.Text = best > 0 and ("Best: Round " .. best) or "Best: none yet"
	ui.BestInline.Text = ui.BestLabel.Text
	ui.RunsLabel.Text = best > 0 and (commas(runs) .. (runs == 1 and " run so far" or " runs so far")) or "Win round 1 to set your first record!"
	local board = Ring.board()
	for i, row in ipairs(ui.Board) do
		local entry = board[i]
		row.Row.Visible = entry ~= nil
		if entry then
			local mine = LocalPlayer and entry.Name == LocalPlayer.Name
			row.Name.Text = i .. ". " .. entry.Name .. (mine and " (you)" or "")
			row.Name.TextColor3 = mine and C.GoodText or INK
			row.Round.Text = "Round " .. entry.Round
		end
	end
	ui.BoardEmpty.Visible = #board == 0
	-- the start picker (rebuilt when the beaten boss rounds change)
	local sig = table.concat(starts, ",")
	if ui.PickerSig ~= sig then
		ui.PickerSig = sig
		clearChildren(ui.Picker)
		ui.Tiles = {}
		for i, round in ipairs(starts) do
			Ring.startTile(ui, round, i)
		end
	end
	for round, tile in pairs(ui.Tiles) do
		local selected = round == start
		CloudUI.SetStyle(tile.Button, selected and "Gold" or "Gray") -- (kit-b U9-7) gold is the picked one
		tile.Caption.TextColor3 = (selected or round > 1) and INK or MUTED
	end
	-- the champion of the start round
	local p = Ring.preview(start, best)
	ui.ChampTitle.Text = "Round " .. start .. " champion"
	clearChildren(ui.ChampTags)
	for _, child in ipairs(ui.ChampHead:GetChildren()) do
		if child:IsA("GuiObject") and child ~= ui.ChampTitle then
			child:Destroy()
		end
	end
	local tagParent = ui.TagsInline and ui.ChampHead or ui.ChampTags
	ui.ChampTags.Visible = not ui.TagsInline
	if p.Boss then
		lead(colorPill(tagParent, "Boss", "BOSS", C.Boss, 18, 1), "Crown")
	end
	if p.Band ~= "" then
		colorPill(tagParent, "Band", p.Band, C.Band, 18, 2)
	end
	-- the fighters (their row redrawn after Ring.live has sized its box: TeamFaces lays the faces out in whole px)
	local mine = teamPower(Ring.fighters())
	ui.ChampPower.Text = commas(p.Power)
	ui.TeamPower.Text = commas(mine)
	local ratio = p.Power > 0 and mine / p.Power or 1
	ui.TeamPower.TextColor3 = ratio >= 1 and C.GoodText or (ratio >= 0.9 and C.WarnText or C.BadText)
	Ring.layoutVs(ui) -- (U9-7 look) the pinned pairs placed from their new widths
	local verdict, color = Ring.verdict(mine, p.Power)
	ui.Verdict.Text = verdict
	ui.Verdict.TextColor3 = color
	-- rewards of the next win
	ui.NextWin.Text = "Next win: +" .. Ring.money(p.Cash) .. "  +" .. commas(p.Xp) .. " XP"
	local recordText
	if p.Record then
		recordText = "New record: x" .. tostring(Ring.cfg().RecordMult or 3) .. " Cash!"
		if p.Boss and p.Tokens > 0 then
			recordText = recordText .. "  +" .. commas(p.Tokens) .. " Tokens for the boss"
		end
	else
		recordText = "Beat round " .. (best + 1) .. " for a new record: x" .. tostring(Ring.cfg().RecordMult or 3) .. " Cash!"
	end
	ui.RecordLine.Text = recordText
	ui.CashNote.Text = Ring.income() > 0 and "Each win pays a few seconds of your garden's Cash (more every round) and XP to every fighter."
		or "Put pets in your Pet Garden: ring wins pay more when your garden makes Cash!" -- (playtest 2026-11-28 C20)
	Ring.live(win, ui)
	ui.Faces.Refresh()
end

-- the footer only (4 times a second while the window is open: the walk to the portal, the server's answer)
function Ring.live(_win, ui)
	if Ring.Pending and os.clock() - Ring.PendingAt > 4 then
		Ring.Pending = false
	end
	local why = Ring.why()
	local start = Ring.Start
	CloudUI.SetDisabled(ui.StartButton, why ~= nil or Ring.Pending)
	if Ring.Pending then
		ui.StartButton.Text = "Starting..."
	else
		ui.StartButton.Text = start > 1 and "Continue" or "Start"
	end
	ui.Why.Text = why or ""
	ui.Why.Visible = why ~= nil
	local footerH = why and (Ring.BUTTON_H + 4 + (ui.WhyH or 44)) or Ring.BUTTON_H
	ui.Footer.Size = UDim2.new(1, -(ui.FooterInset or 28), 0, footerH)
	local rowH = ui.Faces.Height()
	-- (U9-7 look) the detail's viewport ends after its last WHOLE card (3 px for its outer edge), never inside one and never
	-- taller than its cards (a portrait phone cut the champion card through its tags, 1280x720 the Next win card after its
	-- first line, 1080p left a 40 px blank band above the team): the start picker at least stays whole. The team row and
	-- START move up by what that saves and the side column under them gets it, with the same whole-card rule
	local win = Win.Ring
	local s = (win and win.Fit and win.Fit.Scale > 0) and win.Fit.Scale or 1
	if ui.ColumnX then
		ui.FacesBox.AnchorPoint = Vector2.new(0, 0)
		ui.FacesBox.Position = UDim2.fromOffset(ui.ColumnX, 4)
		ui.FacesBox.Size = UDim2.new(1, -(ui.ColumnX + 6), 0, rowH)
		local avail = (ui.Detail.Size.Y.Offset > 0 and ui.Detail.Size.Y.Offset or math.floor(ui.Detail.AbsoluteSize.Y / s)) - 8 - (footerH + 22)
		local viewH = wholeCards(ui.DetailScroll, avail, 10, 12, 10, 3, s, 2)
		ui.DetailScroll.Size = UDim2.new(0, ui.ColumnX - 8, 0, viewH)
	else
		ui.FacesBox.AnchorPoint = Vector2.new(0, 1)
		ui.FacesBox.Position = UDim2.new(0, 10, 1, -(footerH + 16))
		ui.FacesBox.Size = UDim2.new(1, -20, 0, rowH)
		local cutH = footerH + rowH + 26
		local stack = ui.Stack
		if stack then
			local avail = stack.DetailH - 8 - cutH
			local viewH = wholeCards(ui.DetailScroll, avail, 10, 12, 10, 3, s, 2)
			local saved = math.max(0, avail - viewH)
			ui.DetailScroll.Size = UDim2.new(1, -8, 0, viewH)
			ui.Detail.Size = UDim2.new(1, -2 * PAGE_PAD, 0, stack.DetailH - saved)
			ui.Side.Position = UDim2.fromOffset(PAGE_PAD, 10 + stack.DetailH - saved + 10)
			ui.Side.Size = UDim2.new(1, -2 * PAGE_PAD, 0, wholeCards(ui.Side, stack.SideH + saved, 4, 8, 10, 3, s))
		else
			ui.DetailScroll.Size = UDim2.new(1, -8, 1, -cutH)
		end
	end
end

function ArenaController.StartRing()
	local why = Ring.why()
	if why then
		toast(why, "info")
		return false
	end
	-- never a silent auto-fill: an empty team opens the Pets window and the player presses START again
	if not TeamFaces.Ensure(nil, panelReturn()) then
		return false
	end
	if request("Ring", Ring.Start) then
		Ring.Pending = true
		Ring.PendingAt = os.clock()
		Ring.Refusal = nil
		local win = Win.Ring
		if win and win.Ui then
			Ring.live(win, win.Ui)
		end
		return true
	end
	return false
end

-- a server toast: a ring refusal answers the START just sent (shown in the footer, START works again)
function Ring.onNotify(text)
	if type(text) ~= "string" or S.Open ~= "Ring" then
		return
	end
	for _, prefix in ipairs(Ring.REFUSALS) do
		if text:sub(1, #prefix) == prefix then
			Ring.Pending = false
			Ring.Refusal = text
			Ring.RefusalAt = os.clock()
			local win = Win.Ring
			if win and win.Ui then
				Ring.live(win, win.Ui)
			end
			return
		end
	end
end

-- the safe-zone side toast (contract 3.11): crossing the Battle Arena's edge, never right after a battle's teleport
function Ring.zoneTick()
	if battleId() or inMatch() then
		Ring.BattleAt = os.clock()
	end
	local inside = inArena()
	if inside == nil then
		return
	end
	local was = Ring.LastZone
	Ring.LastZone = inside
	if was == nil or was == inside or os.clock() - Ring.BattleAt < 6 then
		return
	end
	if inside then
		toast("Battle Arena: pets can battle here", "info")
	else
		toast("Safe zone: no pet battles here", "good")
	end
end

-- the Champion Ring board in the Arena panel's Leaders tab: the best of this server (Portal_Ring's RingBoard) + the
-- player's own record
function Ring.leaderSection(parent, order)
	local box = inset(parent, "RingBoard", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
	pad(box, 14, 10, 14, 12)
	listLayout(box, Enum.FillDirection.Vertical, 4)
	lead(wrapText(box, "Title", "Champion Ring: best in this server", "Heading", 21, INK, 1), "Crown")
	local board = Ring.board()
	for i, entry in ipairs(board) do
		local mine = LocalPlayer and entry.Name == LocalPlayer.Name
		wrapText(box, "Row" .. i, i .. ". " .. entry.Name .. (mine and " (you)" or "") .. ": Round " .. entry.Round,
			"Body", 19, mine and C.GoodText or INK, 1 + i)
	end
	if #board == 0 then
		wrapText(box, "Empty", "No ring record in this server yet: be the first!", "Body", 19, MUTED, 2)
	end
	local best = Ring.record()
	wrapText(box, "Mine", best > 0 and ("Your best: Round " .. best .. ". Beat it for triple Cash!")
		or (CloudUI.PromptWords(true) .. " at the Champion Ring portal on the plaza to set your record."), "Body", 19, C.Power, 9)
	return box
end

-- the Champion Ring numbers the window shows (tests / other controllers)
function ArenaController.RingInfo()
	local best, runs = Ring.record()
	return {
		Best = best,
		Runs = runs,
		Start = Ring.Start,
		Starts = Ring.starts(best),
		Board = Ring.board(),
		Fighters = Ring.fighters(),
		Preview = Ring.preview(Ring.Start, best),
		Why = Ring.why(),
	}
end

----------------------------------------------------------------------
-- Arena panel: Duels | Boss Raid | Leaders
----------------------------------------------------------------------
local TABS = {
	{ Id = "Duels", Label = "Duels", Short = "Duels" },
	{ Id = "Raid", Label = "Boss Raid", Short = "Raid" },
	{ Id = "Leaderboard", Label = "Leaders", Short = "Leaders" },
}

local function normalizeTab(tab)
	if type(tab) ~= "string" then
		return nil
	end
	local t = tab:lower()
	if t:find("duel", 1, true) or t:find("pvp", 1, true) or t:find("queue", 1, true) then
		return "Duels"
	elseif t:find("raid", 1, true) or t:find("event", 1, true) or t:find("boss", 1, true) then
		return "Raid"
	elseif t:find("leader", 1, true) or t:find("troph", 1, true) or t:find("rank", 1, true) then
		return "Leaderboard"
	end
	return nil
end

local function leaderboard()
	local list = S.Arena and S.Arena.Leaderboard
	return type(list) == "table" and list or {}
end

local function trophiesOf(userId)
	for _, row in ipairs(leaderboard()) do
		if type(row) == "table" and row.UserId == userId then
			return tonumber(row.Trophies)
		end
	end
	return nil
end

local function bossInfo(bossId)
	local BC = catalog()
	local boss = BC and type(BC.Bosses) == "table" and BC.Bosses[bossId]
	return type(boss) == "table" and boss or nil
end

-- the elements that hit `element` hard (Config.Elements.Strong)
local function countersOf(element)
	local out = {}
	local strong = (Config.Elements and Config.Elements.Strong) or {}
	for _, attacker in ipairs((Config.Elements and Config.Elements.Order) or {}) do
		for _, target in ipairs(strong[attacker] or {}) do
			if target == element then
				out[#out + 1] = attacker
			end
		end
	end
	return out
end

-- ArenaState.Raid: the boss always waits, so it is there whether a fight runs or not
local function raidStatus()
	local raid = S.Arena and S.Arena.Raid
	if type(raid) == "table" then
		return raid
	end
	return nil
end

-- my fight tier and the reward clock: RaidGateController owns them (the gate tag shows the same)
local function myRaidTier()
	local gate = otherController("RaidGateController")
	if gate and type(gate.Tier) == "function" then
		local ok, tier = pcall(gate.Tier)
		return ok and type(tier) == "table" and tier or nil
	end
	return nil
end

-- (hc-battle1, owner decision 66) seconds the raid is closed for me after a win (0 = open)
local function raidWinIn()
	local gate = otherController("RaidGateController")
	if gate and type(gate.WinIn) == "function" then
		local ok, left = pcall(gate.WinIn)
		return ok and tonumber(left) or 0
	end
	return 0
end

local function raidRewardLine()
	local gate = otherController("RaidGateController")
	if gate and type(gate.RewardLine) == "function" then
		local ok, line = pcall(gate.RewardLine)
		return ok and line or ""
	end
	return ""
end

-- (U9-7 look) a raid tier's chip colour (the Raid page and the dare panel); a stone tile for an unknown tier
function ArenaController.TierColor(id)
	return C.Tier[tostring(id)] or SIGN.Tile
end

-- (U9-7 look) a fact tag: a stone tag with its pixel icon before a short value ("crown L40", "sword x0.8", "coin x0.7")
local function factTag(parent, name, icon, text, order)
	return lead(colorPill(parent, name, text, SIGN.Tile, 18, order), icon)
end

-- (U9-7 look) a tier's facts in `parent` (a horizontal list): its chip (in chipParent when given: the caption's line),
-- the boss's level, its hits and the rewards
function ArenaController.TierFacts(parent, tier, chipParent)
	colorPill(chipParent or parent, "Tier", tostring(tier.Id), ArenaController.TierColor(tier.Id), 18, 1)
	factTag(parent, "BossLevel", "crown", "L" .. tostring(tier.BossLevel), 2)
	factTag(parent, "Hits", "sword", "x" .. tostring(tier.Hit), 3)
	factTag(parent, "Rewards", "coin", "x" .. tostring(tier.Reward), 4)
end

-- (held-calls C52, the owner's pick A "One legend line above the rows") the tier facts' three icons named once: a muted row,
-- crown "Boss level", sword "Boss hits", coin "Rewards", each word led by its icon (the chips' own: factTag's), 18 design px
-- (14.4 on a phone; 17 would be 13.6), 16 px between them. The dare panel shows it under its intro, the Raid page's
-- "Your tier" tile under its caption; the chips stay as short as they are. LEGEND_H: its row's height. A row too narrow for
-- that closes the gaps to 8 px, then drops "Boss" ("Level", "Hits", "Rewards"): always one line, every word whole at its
-- size (FitLegend). (held-calls C52, Fable gate round 1) Each word's box is exactly its text's fitW (the measured width,
-- the rough floor, its icon's inset, 4 px), never an automatic width, so the row lays out what FitLegend counts in Roblox,
-- the smoke mock and the renderer alike: under a window's UIScale the mock sizes an automatic width otherwise than Roblox,
-- and the growth ratio 7a821b2a learned from it (while the window popped open) dropped "Boss" on landscape phones up to 736
-- px wide, where the long row fits. Where "Boss" really goes: the portrait "Your tier" tile and a 568x320 one
ArenaController.LEGEND_H = 26
local LEGEND = {
	{ "crown", "Boss level", "Level" },
	{ "sword", "Boss hits", "Hits" },
	{ "coin", "Rewards", "Rewards" },
	Forms = { { 16, 2 }, { 8, 2 }, { 8, 3 } }, -- tried in turn: the gap, the word (2 the long one, 3 the short)
}
-- (Fable gate round 1) a legend word's box: as wide as fitW of its text (its icon's inset as it is now), LEGEND_H tall,
-- no automatic size; written only when it changes
function LEGEND.Size(word)
	local w = fitW(word)
	if word.AutomaticSize ~= Enum.AutomaticSize.None then
		word.AutomaticSize = Enum.AutomaticSize.None
	end
	local s = word.Size
	if s.X.Scale ~= 0 or s.X.Offset ~= w or s.Y.Scale ~= 0 or s.Y.Offset ~= ArenaController.LEGEND_H then
		word.Size = UDim2.fromOffset(w, ArenaController.LEGEND_H)
	end
end
function ArenaController.TierLegend(parent, order)
	local row = makeFrame(parent, "Legend", { Size = UDim2.new(1, 0, 0, ArenaController.LEGEND_H), LayoutOrder = order or 0 })
	listLayout(row, Enum.FillDirection.Horizontal, LEGEND.Forms[1][1], Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, key in ipairs(LEGEND) do
		local word = makeText(row, "Key" .. i, key[2], "Heading", 18, MUTED, { Size = UDim2.fromOffset(0, ArenaController.LEGEND_H), LayoutOrder = i })
		word.TextXAlignment = Enum.TextXAlignment.Left -- (before its icon: PixelIcon.Lead reads the alignment once)
		lead(word, key[1])
		LEGEND.Size(word) -- (after its icon: its inset counts)
		-- (Fable gate round 1) the icon's inset follows the window's rest scale (PixelIcon.Whole: 24 design px at 1, 30 at a
		-- phone's 0.8): the words' widths and the form are decided again with it
		local pad = word:FindFirstChildOfClass("UIPadding")
		if pad then
			pad:GetPropertyChangedSignal("PaddingLeft"):Connect(function()
				ArenaController.FitLegend(row)
			end)
		end
	end
	row:SetAttribute("Form", 1)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		ArenaController.FitLegend(row)
	end)
	ArenaController.FitLegend(row)
	return row
end

-- (held-calls C52) the first of LEGEND.Forms whose words and gaps fit the legend row's width, the last when none does,
-- in design px (the row's width over the words' scale, read off their height). Called on the row's size, on a word's
-- icon inset, after the dare panel's dock is made and on each Raid page refresh. (Fable gate round 1) A form's need is
-- its gaps plus the three words' fitW, which is exactly the boxes the row lays out (LEGEND.Size): no ratio learned from
-- an automatic width, so the form follows the row's width both ways and never depends on the window's scale or its
-- entrance tween. Each word's width is written again whenever its text or its inset changed
function ArenaController.FitLegend(row)
	local layout = row and row:FindFirstChildOfClass("UIListLayout")
	local first = row and row:FindFirstChild("Key1")
	if not (layout and first) then
		return
	end
	local pick = tonumber(row:GetAttribute("Form")) or 1
	if first.AbsoluteSize.Y > 0 and row.AbsoluteSize.X > 0 then
		local k = first.AbsoluteSize.Y / first.Size.Y.Offset
		local room = row.AbsoluteSize.X / k
		pick = #LEGEND.Forms
		for f, form in ipairs(LEGEND.Forms) do
			local need = form[1] * (#LEGEND - 1)
			for i, key in ipairs(LEGEND) do
				local word = row:FindFirstChild("Key" .. i)
				need = need + (word and fitW(word, key[form[2]]) or 0)
			end
			if need <= room then
				pick = f
				break
			end
		end
	end
	if row:GetAttribute("Form") ~= pick then
		row:SetAttribute("Form", pick)
	end
	local form = LEGEND.Forms[pick]
	if layout.Padding.Scale ~= 0 or layout.Padding.Offset ~= form[1] then
		layout.Padding = UDim.new(0, form[1])
	end
	for i, key in ipairs(LEGEND) do
		local word = row:FindFirstChild("Key" .. i)
		if word then
			if word.Text ~= key[form[2]] then
				word.Text = key[form[2]]
			end
			LEGEND.Size(word)
		end
	end
end

-- (held-calls C16, the owner's answer Q4 = C with both fixes) the "Your tier" tile's last row, under the chips: what the
-- tier's boss asks for, read from the catalog's row (BattleCatalog.RaidTiers: RecommendedParty, Recommended; display
-- only). A tier with a tested power: sword "Recommended power 570 . party of 8", muted while the team's power is under it
-- and in the good ink from it up. A tier without one (Starter, Max): sword "Recommended: a party of 8" in the normal ink.
-- Heading 18 as the legend (14.4 px on a phone), left-aligned, never wrapped, cut or shrunk: the row "Recommended" holds
-- the label "Line" and, only where the long line's box does not fit the tile (a portrait phone), a second label "More"
-- under it: "Recommended power 570" over "party of 8", the second on the first's text edge. As the legend (C52), each
-- box is exactly its text's fitW, never an automatic width, so Roblox, the smoke mock and the renderer lay out one thing
ArenaController.REC_H = 26
-- (lane hc-small, owner answer G2 of 2026-12-17) a met number gets the kit's check after it, so the met state does not
-- rest on the green alone: "Recommended power 570" + check, then "· party of 8" beside it on the same row, its text REC_GAP
-- design px after the check's drawn box (4.8 screen px at a phone's 0.8, 6 at 1: about a word space, the bullet's own side
-- bearing on top); where that row does not fit, today's two rows with the check after the first. Under N, Starter and Max:
-- exactly as before (no mark, no attribute)
ArenaController.REC_GAP = 6
function ArenaController.TierRecommended(parent, order)
	local row = makeFrame(parent, "Recommended", { Size = UDim2.new(1, 0, 0, ArenaController.REC_H), LayoutOrder = order or 0 })
	local line = makeText(row, "Line", "", "Heading", 18, INK, { Size = UDim2.fromOffset(0, ArenaController.REC_H) })
	line.TextXAlignment = Enum.TextXAlignment.Left -- (before its icon: PixelIcon.Lead reads the alignment once)
	lead(line, "sword")
	local more = makeText(row, "More", "", "Heading", 18, INK, { Size = UDim2.fromOffset(0, ArenaController.REC_H), Visible = false })
	more.TextXAlignment = Enum.TextXAlignment.Left
	-- the icon's inset follows the window's rest scale (24 design px at 1, 30 on a phone's 0.8): the boxes and the form with it
	local inset = line:FindFirstChildOfClass("UIPadding")
	if inset then
		inset:GetPropertyChangedSignal("PaddingLeft"):Connect(function()
			ArenaController.FitRecommended(row)
		end)
		-- (hc-small) the met check's room (PaddingRight) follows the rest scale as the sword's inset does
		inset:GetPropertyChangedSignal("PaddingRight"):Connect(function()
			ArenaController.FitRecommended(row)
		end)
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		ArenaController.FitRecommended(row)
	end)
	return row
end

-- what `tier`'s row says for a team of `power`: kept on the row (the one-row text, the two rows' texts, the ink), then laid
-- out. A tier that names neither a party nor a power shows no row
function ArenaController.SetRecommended(row, tier, power)
	if not row then
		return
	end
	local party = tier and tonumber(tier.RecommendedParty) or nil
	local n = tier and tonumber(tier.Recommended) or nil
	local one, first, second, ink, met = "", "", "", INK, nil
	if n then
		first = "Recommended power " .. commas(n)
		second = party and ("party of " .. tostring(party)) or ""
		one = second ~= "" and (first .. " " .. G.Bullet .. " " .. second) or first
		ink = (tonumber(power) or 0) >= n and C.GoodText or MUTED
		met = (tonumber(power) or 0) >= n or nil -- (hc-small G2) true or no attribute at all
	elseif party then
		one = "Recommended: a party of " .. tostring(party)
	end
	if row:GetAttribute("One") ~= one then
		row:SetAttribute("One", one)
	end
	if row:GetAttribute("First") ~= first then
		row:SetAttribute("First", first)
	end
	if row:GetAttribute("Second") ~= second then
		row:SetAttribute("Second", second)
	end
	if row:GetAttribute("Met") ~= met then
		row:SetAttribute("Met", met)
	end
	for _, name in ipairs({ "Line", "More" }) do
		local label = row:FindFirstChild(name)
		if label and label.TextColor3 ~= ink then
			label.TextColor3 = ink
		end
	end
	if row.Visible ~= (one ~= "") then
		row.Visible = one ~= ""
	end
	ArenaController.FitRecommended(row)
end

-- one row wherever the whole line's box (fitW: the measured width, the rough floor, the icon's inset, 4 px) fits the
-- row's width in design px; two rows only where it does not and the line has two halves. Called when the row is written,
-- on its size and on its icon's inset; everything is written only when it changes
function ArenaController.FitRecommended(row)
	local line = row and row:FindFirstChild("Line")
	local more = row and row:FindFirstChild("More")
	if not (line and more) then
		return
	end
	local one = tostring(row:GetAttribute("One") or "")
	local first = tostring(row:GetAttribute("First") or "")
	local second = tostring(row:GetAttribute("Second") or "")
	local met = row:GetAttribute("Met") == true and first ~= ""
	-- (hc-small G2) the check after the met number (one-ink: the line's green); cleared only where it was ever set, so a
	-- row never met has today's tree
	if met then
		PixelIcon.Mark(line, "check", { After = true, Room = true })
	elseif (line:GetAttribute("Mark_TrailIcon") or "") ~= "" then
		PixelIcon.Mark(line, nil, { After = true })
	end
	local after = met and second ~= "" and (G.Bullet .. " " .. second) or "" -- More beside a met Line
	-- where More starts beside a met Line: REC_GAP after the check as Lead placed it (from the text's laid-out end), never
	-- inside Line's box; the check moves when the text's bounds do, so its place re-lays the row
	local trail = met and line:FindFirstChild("TrailIcon") or nil
	if trail and not trail:GetAttribute("RecHooked") then
		trail:SetAttribute("RecHooked", true)
		trail:GetPropertyChangedSignal("Position"):Connect(function()
			ArenaController.FitRecommended(row)
		end)
	end
	local function besideX(w)
		local inset = line:FindFirstChildOfClass("UIPadding")
		local right = trail and ((inset and inset.PaddingLeft.Offset or 0) + trail.Position.X.Offset + trail.Size.X.Offset) or w
		return math.ceil(math.max(right, w - 4) + ArenaController.REC_GAP)
	end
	local two = row:GetAttribute("Rows") == 2
	if line.AbsoluteSize.Y > 0 and row.AbsoluteSize.X > 0 then
		local k = line.AbsoluteSize.Y / line.Size.Y.Offset
		if met then
			two = second ~= "" and besideX(fitW(line, first)) + fitW(more, after) > row.AbsoluteSize.X / k
		else
			two = second ~= "" and fitW(line, one) > row.AbsoluteSize.X / k
		end
	end
	two = two and second ~= ""
	local rows = two and 2 or 1
	if row:GetAttribute("Rows") ~= rows then
		row:SetAttribute("Rows", rows)
	end
	local h = ArenaController.REC_H
	local text = (two or met) and first or one
	if line.Text ~= text then
		line.Text = text
	end
	local w = fitW(line)
	if line.Size.X.Scale ~= 0 or line.Size.X.Offset ~= w or line.Size.Y.Offset ~= h then
		line.Size = UDim2.fromOffset(w, h)
	end
	local beside = met and not two and after ~= ""
	if more.Visible ~= (two or beside) then
		more.Visible = two or beside
	end
	if beside then
		if more.Text ~= after then
			more.Text = after
		end
		local mw = fitW(more)
		if more.Size.X.Offset ~= mw or more.Size.Y.Offset ~= h then
			more.Size = UDim2.fromOffset(mw, h)
		end
		local x = besideX(w)
		if more.Position.X.Offset ~= x or more.Position.Y.Offset ~= 0 then
			more.Position = UDim2.fromOffset(x, 0)
		end
	end
	if two then
		if more.Text ~= second then
			more.Text = second
		end
		local inset = line:FindFirstChildOfClass("UIPadding")
		local x = inset and inset.PaddingLeft.Offset or 0
		local mw = fitW(more)
		if more.Size.X.Offset ~= mw or more.Size.Y.Offset ~= h then
			more.Size = UDim2.fromOffset(mw, h)
		end
		if more.Position.X.Offset ~= x or more.Position.Y.Offset ~= h then
			more.Position = UDim2.fromOffset(x, h)
		end
	end
	if row.Size.Y.Offset ~= rows * h then
		row.Size = UDim2.new(1, 0, 0, rows * h)
	end
end

-- (U9-7 look) one live raid fight on the Raid page: a stone tile, its tier chip, the fighters and the floor tag on top, the
-- boss's health under them as a block bar (10 red blocks on a 3 px lip) with the percent. The fight was one sentence
function ArenaController.FightRow(parent, id, order)
	local root = tile(parent, "Fight_" .. tostring(id), { Size = UDim2.new(1, 0, 0, 64), LayoutOrder = order })
	local line = makeFrame(root, "Line", { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28) })
	listLayout(line, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	colorPill(line, "Tier", tostring(id), ArenaController.TierColor(id), 18, 1)
	local players = autoText(line, "Players", "", "Heading", 18, INK, 2)
	players.TextXAlignment = Enum.TextXAlignment.Left -- (before its icon: PixelIcon.Lead reads the alignment once)
	lead(players, "people")
	local floor = colorPill(line, "Floor", "Floor", SIGN.Well, 18, 3)
	local bar = SignKit.BlockRow(root, { Count = 10, BlockW = 16, BlockH = 14, Gap = 3, LipPx = 3, Fill = SIGN.Red, FillLip = SIGN.RedLip })
	bar.Name = "Health"
	bar.Position = UDim2.fromOffset(10, 40)
	local percent = makeText(root, "Percent", "", "Heading", 18, INK, {
		Position = UDim2.fromOffset(10 + 10 * 16 + 9 * 3 + 10, 36),
		Size = UDim2.fromOffset(90, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	return { Root = root, Players = players, Floor = floor, Bar = bar, Percent = percent }
end

local function buildArena()
	local win = newWindow("Arena", "Battle Arena")
	local content = win.Panel.Content
	local ui = { Pages = {}, TabButtons = {}, Rows = {} }
	win.Ui = ui

	-- tab bar + trophies
	ui.Bar = makeFrame(content, "TabBar", { Position = UDim2.fromOffset(PAGE_PAD, 10), Size = UDim2.new(1, -2 * PAGE_PAD, 0, 50) })
	local tabRow = makeFrame(ui.Bar, "Tabs", { Size = UDim2.new(1, -180, 1, 0) })
	listLayout(tabRow, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, tab in ipairs(TABS) do
		ui.TabButtons[tab.Id] = CloudUI.Button({
			Name = "Tab_" .. tab.Id,
			Text = tab.Label,
			Size = UDim2.fromOffset(200, 46),
			Style = "Gray",
			Skin = "Sign", -- (kit-b U9-7) stone tabs, the open one gold (win.Refresh)
			TextSize = 22,
			LayoutOrder = i,
			Parent = tabRow,
			Callback = function()
				S.Tab = tab.Id
				refreshOpen()
			end,
		})
	end
	ui.TabRow = tabRow

	local function page(id)
		local frame = makeFrame(content, "Page_" .. id, { Visible = false })
		ui.Pages[id] = frame
		return frame
	end

	------------------------------------------------------------ Duels
	local duels = page("Duels")
	ui.DuelLeft = scroller(duels, "Left", {})
	pad(ui.DuelLeft, 2, 2, 12, 6)
	listLayout(ui.DuelLeft, Enum.FillDirection.Vertical, 10)
	local quick = inset(ui.DuelLeft, "Quick", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	pad(quick, 14, 10, 14, 14)
	listLayout(quick, Enum.FillDirection.Vertical, 8)
	ui.DuelFaces = TeamFaces.New(quick, { LayoutOrder = 0, ReturnTo = panelReturn })
	-- (U9-7 look) the section title with the trophies on its right (they set who you are paired with; the chip had a row
	-- of its own under the tabs on every page), then the page's one green action, then the words: Find a match stays in
	-- the first view at every size
	ui.QuickHead = makeFrame(quick, "Head", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1 })
	Theme.StyleTitle(makeText(ui.QuickHead, "Title", "Quick match", "Title", 26, INK, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, -170, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}), "Section")
	-- (kit-b U9-7) the trophies on a navy plate in gold (the header's colours: a counter, not a button)
	local chip = makeFrame(ui.QuickHead, "Trophies", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
	})
	CloudUI.SignBlock(chip, "Navy", { EdgePx = 2, LipPx = 0 })
	pad(chip, 10, 0, 12, 0)
	listLayout(chip, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ui.Trophies = lead(autoText(chip, "Value", "0", "Display", 24, SIGN.Gold, 1), "Trophy")
	ui.Chip = chip
	local queueRow = makeFrame(quick, "Buttons", { Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 2 })
	ui.QueueStatus = wrapText(quick, "Status", "", "Heading", 20, C.Power, 3)
	ui.QuickText = wrapText(quick, "Text", "Get paired with a player near your trophies. Both of you stay in the arena: the duel runs on a free ring.", "Body", 19, MUTED, 4)
	ui.QueueButton = CloudUI.Button({
		Name = "Queue",
		Text = "Find a match",
		Size = UDim2.fromOffset(240, 56),
		Style = "Green",
		Skin = "Sign", -- (kit-b U9-7) THE green action of the Duels page
		TextSize = 24,
		Parent = queueRow,
		Callback = function()
			local lobby = S.Lobby
			local queued = lobby and type(lobby.Queue) == "table" and lobby.Queue.Queued == true
			if queued then
				request("Unqueue")
			else
				if inArena() == false then
					toast("Walk into the Battle Arena to duel!", "info")
					return
				end
				withTeam(function()
					request("Queue")
				end)
			end
		end,
	})
	local record = inset(ui.DuelLeft, "Record", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 })
	pad(record, 14, 10, 14, 12)
	listLayout(record, Enum.FillDirection.Vertical, 4)
	makeText(record, "Title", "Your record", "Heading", 22, INK, {
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	ui.RecordText = wrapText(record, "Lines", "", "Body", 19, INK, 2)
	wrapText(record, "Rules", "Win: +20 trophies   Loss: -10 trophies   Nobody ever loses a pet!", "Body", 18, MUTED, 3)
	ui.RecordRules = record:FindFirstChild("Rules")
	ui.InviteBox = inset(ui.DuelLeft, "Invites", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4 })
	pad(ui.InviteBox, 14, 10, 14, 12)
	listLayout(ui.InviteBox, Enum.FillDirection.Vertical, 8)

	-- the players to challenge: their own pane under the left one (a tall window), or (U9-7 look) a card in the left list
	-- itself on a short one (a portrait sheet, a landscape phone): one scroller, one bar, one fold (OnLayout picks)
	ui.Challenge = inset(duels, "Challenge", {})
	ui.ChallengePane = scroller(ui.Challenge, "List", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) })
	pad(ui.ChallengePane, 12, 8, 14, 10)
	listLayout(ui.ChallengePane, Enum.FillDirection.Vertical, 8)
	ui.ChallengeCard = inset(ui.DuelLeft, "ChallengeCard", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = false })
	pad(ui.ChallengeCard, 12, 8, 14, 10)
	listLayout(ui.ChallengeCard, Enum.FillDirection.Vertical, 8)
	ui.ChallengeList = ui.ChallengePane

	------------------------------------------------------------ Boss Raid
	local raid = page("Raid")
	ui.RaidScroll = scroller(raid, "Scroll", {})
	pad(ui.RaidScroll, 2, 2, 12, 6)
	listLayout(ui.RaidScroll, Enum.FillDirection.Vertical, 10)
	ui.BossCard = inset(ui.RaidScroll, "Boss", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	pad(ui.BossCard, 16, 10, 16, 14)
	listLayout(ui.BossCard, Enum.FillDirection.Vertical, 8)
	ui.RaidFaces = TeamFaces.New(ui.BossCard, { LayoutOrder = 0, ReturnTo = panelReturn })
	local bossHead = makeFrame(ui.BossCard, "Head", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1 })
	listLayout(bossHead, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ui.BossState = colorPill(bossHead, "State", "LIVE", C.Boss, 18, 1)
	ui.BossName = autoText(bossHead, "Name", "", "Title", 30, INK, 2)
	ui.BossName.TextXAlignment = Enum.TextXAlignment.Left -- (U9-7 look) the name 8 px after the chip (centred, its fitted box left a hole)
	-- (kit-b U9-7) the element chip on its own row under the name (beside it, a phone's docked window cut "Flame" off)
	ui.BossElement = makeFrame(ui.BossCard, "Element", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2 })
	listLayout(ui.BossElement, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ui.BossBlurb = wrapText(ui.BossCard, "Blurb", "", "Body", 19, MUTED, 3)
	-- (U9-7 look) my tier as a stone tile of facts: the tier's chip, the boss's level, its hits and the rewards, each a
	-- pixel icon and a number (was one sentence)
	ui.TierLine = tile(ui.BossCard, "TierLine", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4 }, 0)
	pad(ui.TierLine, 12, 8, 12, 10)
	listLayout(ui.TierLine, Enum.FillDirection.Vertical, 6)
	ui.TierHead = makeFrame(ui.TierLine, "Head", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1 })
	listLayout(ui.TierHead, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local caption = autoText(ui.TierHead, "Caption", "Your tier", "Heading", 18, MUTED, 0)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	-- (held-calls C52) the legend line under the caption names the chips' icons
	ui.TierLegend = ArenaController.TierLegend(ui.TierLine, 2)
	ui.TierFacts = makeFrame(ui.TierLine, "Facts", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 3 })
	listLayout(ui.TierFacts, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	-- (held-calls C16) under the chips: the party, and the power where one was tested, the tier's boss asks for
	ui.TierRec = ArenaController.TierRecommended(ui.TierLine, 4)
	ui.RewardLine = wrapText(ui.BossCard, "RewardLine", "", "Heading", 20, C.Power, 5)
	ui.BossLine = wrapText(ui.BossCard, "Line", "", "Body", 19, INK, 6)
	ui.FightList = makeFrame(ui.BossCard, "Fights", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 7 })
	listLayout(ui.FightList, Enum.FillDirection.Vertical, 6)
	ui.FightRows = {}
	-- (U9-7 look) the next boss on a navy timer plate, the time in gold (the side cards' x2 Rewards chip)
	-- (U9-7 look) as wide as the card (sized to its words it ran 16 px out of a phone's Boss card, under the scroll bar):
	-- the words fill the plate left of the clock and cut at their end, the clock right-aligned
	ui.NextBoss = makeFrame(ui.BossCard, "NextBoss", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 8 })
	CloudUI.SignBlock(ui.NextBoss, "Navy", { EdgePx = 2, LipPx = 0 })
	pad(ui.NextBoss, 12, 0, 14, 0)
	ui.NextBossClock = fitWidth(makeText(ui.NextBoss, "Clock", "", "Display", 22, SIGN.Gold, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(0, 30),
		TextXAlignment = Enum.TextXAlignment.Right,
	}))
	ui.NextBossName = lead(makeText(ui.NextBoss, "Label", "", "Heading", 18, SIGN.Stone, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, -90, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}), "hourglass")

	ui.NextCard = inset(ui.RaidScroll, "Next", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
	pad(ui.NextCard, 16, 10, 16, 12)
	listLayout(ui.NextCard, Enum.FillDirection.Vertical, 4)
	makeText(ui.NextCard, "Title", "Next event", "Heading", 20, MUTED, {
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	ui.NextName = wrapText(ui.NextCard, "Name", "", "Title", 24, INK, 2)
	ui.NextClock = makeText(ui.NextCard, "Clock", "--:--", "Display", 36, C.Power, {
		Size = UDim2.new(1, 0, 0, 42),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 3,
	})
	ui.DoubleLine = wrapText(ui.NextCard, "Double", "", "Heading", 20, C.Double, 4)

	ui.Tips = inset(ui.RaidScroll, "Tips", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 })
	pad(ui.Tips, 16, 10, 16, 12)
	listLayout(ui.Tips, Enum.FillDirection.Vertical, 6)

	------------------------------------------------------------ Leaders
	local leaders = page("Leaderboard")
	ui.LeaderScroll = scroller(leaders, "Scroll", {})
	pad(ui.LeaderScroll, 2, 2, 12, 6)
	listLayout(ui.LeaderScroll, Enum.FillDirection.Vertical, 8)

	win.OnLayout = function(w, h, narrow, short, tall)
		local cw = w - K.INSET_X
		-- (U9-7 look) the tabs alone: the trophy chip moved into the Quick match title row
		local barH = 60
		ui.Bar.Size = UDim2.new(1, -2 * PAGE_PAD, 0, barH)
		local tabW = tall and math.floor((cw - 28 - 16) / 3) or (narrow and 180 or 200)
		for _, tab in ipairs(TABS) do
			local button = ui.TabButtons[tab.Id]
			button.Size = UDim2.fromOffset(tabW, 56) -- (>= 44 px under the 0.8 touch scale)
			button.TextSize = tall and 20 or 22
			button.Text = tall and (tab.Short or tab.Label) or tab.Label
		end
		ui.TabRow.Size = tall and UDim2.new(1, 0, 0, 58) or UDim2.new(1, 0, 1, 0)
		local top = 10 + barH + 12
		for _, frame in pairs(ui.Pages) do
			frame.Position = UDim2.fromOffset(PAGE_PAD, top)
			frame.Size = UDim2.new(1, -2 * PAGE_PAD, 1, -(top + 10))
		end
		ui.RaidScroll.Size = UDim2.new(1, 0, 1, 0)
		ui.LeaderScroll.Size = UDim2.new(1, 0, 1, 0)
		-- (held-calls C11) a landscape phone keeps the Compact row in its wider (66%) dock too: at 844 x 390 the Card row's
		-- faces pushed Find a match under the list's fold
		local mode = (w < K.FACES_NARROW or short) and "Compact" or "Card"
		ui.DuelFaces.SetMode(mode)
		ui.RaidFaces.SetMode(mode)
		-- (U9-7 look) a landscape phone keeps the team and Find a match: the title row (the Record box says the
		-- trophies) and the blurb go
		ui.QuickHead.Visible = not short
		if tall then
			-- (U9-7 look) a window under K.DUELS_ONE_H (a portrait sheet, a landscape phone) shows the Duels page as ONE list;
			-- a taller one splits it in two panes from the cards' real heights (ui.FitDuels, after every refresh too)
			local pageH = h - K.INSET_Y - (top + 10)
			local one = h < K.DUELS_ONE_H
			ui.DuelPageH = pageH
			if ui.DuelOne ~= one then
				ui.DuelOne = one
				clearChildren(ui.ChallengeList)
				ui.ChallengeList = one and ui.ChallengeCard or ui.ChallengePane
				ui.ChallengeCard.Visible = one
				ui.Challenge.Visible = not one
			end
			-- the blurb only in a split page where it shows whole (the fold cut it mid-line); never in the one list (it
			-- pushed the players down)
			local share = math.floor(pageH * 0.58) - 6
			local need = 2 + 10 + ui.DuelFaces.Height() + 8 + 48 + 56 + 6 + 8 + 28
			local lines = math.ceil(roughWidth(ui.QuickText.Text, 19) / math.max(1, cw - 28 - 28 - 16))
			ui.QuickText.Visible = not one and share >= need + 8 + lines * 26 + 14
			ui.DuelLeft.Position = UDim2.fromOffset(0, 0)
			ui.DuelLeft.Size = UDim2.new(1, 0, 1, 0)
			ui.Challenge.Position = UDim2.fromOffset(0, 0)
			if not one then
				ui.FitDuels()
			end
		else
			if ui.DuelOne then
				ui.DuelOne = false
				clearChildren(ui.ChallengeList)
				ui.ChallengeList = ui.ChallengePane
				ui.ChallengeCard.Visible = false
				ui.Challenge.Visible = true
			end
			local leftW = math.floor((cw - 28) * 0.48)
			ui.DuelLeft.Position = UDim2.fromOffset(0, 0)
			ui.DuelLeft.Size = UDim2.new(0, leftW, 1, 0)
			ui.Challenge.Position = UDim2.fromOffset(leftW + 12, 0)
			ui.Challenge.Size = UDim2.new(1, -(leftW + 12), 1, 0)
		end
		ui.BossName.TextSize = tall and 24 or 30
	end

	-- (U9-7 look) a tall window's two panes from the cards' real heights (the hand-summed need fell about 28 px short of the
	-- Quick card: the fold cut its status line and the well's bottom edge). Each pane gets what its cards need when both
	-- fit; else the players' pane keeps its title and two whole rows (or all of them, when fewer) and the left pane the
	-- rest, ending after its last whole card (the Quick card at least)
	function ui.FitDuels()
		local win = Win.Arena
		if ui.DuelOne ~= false or not win or not ui.DuelPageH then
			return
		end
		local s = (win.Fit and win.Fit.Scale > 0) and win.Fit.Scale or 1
		local pageH = ui.DuelPageH
		-- the players' list: its 4 px inset each side, its pads 8 / 10, 8 px between rows
		local _, nAll = wholeCards(ui.ChallengePane, math.huge, 8, 10, 8, 2, s)
		local chAll = select(1, wholeCards(ui.ChallengePane, math.huge, 8, 10, 8, 2, s)) + 8
		local chMin = chAll
		do
			local kids = {}
			for _, c in ipairs(ui.ChallengePane:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.Y > 0 then
					kids[#kids + 1] = c
				end
			end
			table.sort(kids, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			if #kids > 3 then
				local y = 8
				for i = 1, 3 do
					y = y + kids[i].AbsoluteSize.Y / s + (i < 3 and 8 or 0)
				end
				chMin = math.ceil(y + 10) + 8
			end
		end
		local leftAll = wholeCards(ui.DuelLeft, math.huge, 2, 6, 10, 2, s)
		local leftH
		if leftAll + 12 + chAll <= pageH or nAll == 0 then
			leftH = math.min(leftAll, pageH - 12 - math.min(chAll, chMin))
		else
			leftH = wholeCards(ui.DuelLeft, pageH - 12 - chMin, 2, 6, 10, 2, s)
		end
		local quick = ui.DuelLeft:FindFirstChild("Quick")
		local quickH = quick and math.ceil(2 + quick.AbsoluteSize.Y / s + 2) or 0
		leftH = math.max(leftH, math.min(quickH, pageH - 12 - 44)) -- Find a match whole; the players' pane keeps its heading
		-- (kit-b) the players' pane ends after its last whole row too when not all of them fit (a full server: the row under
		-- the rest of the page was cut by its fold); its well keeps the 4 px inset round the list
		local chSize = UDim2.new(1, 0, 1, -(leftH + 12))
		local chRoom = pageH - leftH - 12 - 8
		local listH, nList = wholeCards(ui.ChallengePane, chRoom, 8, 10, 8, 2, s)
		if nAll > 0 and nList < nAll and listH < chRoom then
			chSize = UDim2.new(1, 0, 0, listH + 8)
		end
		if ui.DuelLeft.Size.Y.Offset ~= leftH or ui.DuelLeft.Size.Y.Scale ~= 0 or ui.Challenge.Size ~= chSize then
			ui.DuelLeft.Size = UDim2.new(1, 0, 0, leftH)
			ui.Challenge.Position = UDim2.fromOffset(0, leftH + 12)
			ui.Challenge.Size = chSize
		end
	end

	local function inviteRow(parent, invite, order)
		-- (kit-b U9-7) a stone tile in the well; the only green of the page stays Find a match, so Accept is a stone block
		local row = tile(parent, "Invite" .. order, {
			Size = UDim2.new(1, 0, 0, 124),
			LayoutOrder = order,
		})
		local practice = invite.Practice == true
		row:SetAttribute("Practice", practice)
		lead(makeText(row, "Name", tostring(invite.FromName or "Someone") .. (practice and " wants a practice duel" or " challenges you!"), "Heading", 20, INK, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}), "Swords")
		if practice then
			-- Phase 5 (4.2): the two teams are far apart in power: the duel is practice (no trophies, no rewards)
			row.Size = UDim2.new(1, 0, 0, 150)
			makeText(row, "PracticeFlag", "Practice duel - no trophies or rewards", "Heading", 18, C.Practice, {
				Position = UDim2.fromOffset(12, 116),
				Size = UDim2.new(1, -24, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
		end
		-- (kit-b U9-7) the challenger's trophies and power as icon + value, the time left in its own right-hand label (the side
		-- card's U7b fix: the line in words ran past a phone's row and cut its end)
		local info = makeFrame(row, "Info", {
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(1, -24, 0, 24),
		})
		local stats = makeFrame(info, "Stats", { Size = UDim2.new(1, -K.SIDE_CLOCK_W, 1, 0) })
		listLayout(stats, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		lead(autoText(stats, "Trophies", commas(invite.Trophies or 0), "Heading", 18, INK, 1), "Trophy")
		lead(autoText(stats, "Power", commas(invite.Power or 0), "Heading", 18, INK, 2), "Swords")
		lead(makeText(info, "Clock", clock(lobbySeconds(invite.ExpiresIn) or 0), "Heading", 18, INK, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, K.SIDE_CLOCK_W, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
		}), "hourglass")
		CloudUI.Button({
			Name = "Accept",
			Text = "Accept",
			Position = UDim2.fromOffset(12, 60),
			Size = UDim2.fromOffset(140, 56),
			Style = "Gray",
			Skin = "Sign",
			TextSize = 20,
			Parent = row,
			Callback = function()
				withTeam(function()
					request("ChallengeReply", invite.FromUserId, true)
				end)
			end,
		})
		CloudUI.Button({
			Name = "Decline",
			Text = "Decline",
			Position = UDim2.fromOffset(160, 60),
			Size = UDim2.fromOffset(140, 56),
			Style = "Gray",
			Skin = "Sign",
			TextSize = 20,
			Parent = row,
			Callback = function()
				request("ChallengeReply", invite.FromUserId, false)
			end,
		})
		return row
	end

	local function playerRow(player, order, sent)
		local row = tile(ui.ChallengeList, "Player_" .. player.UserId, {
			Size = UDim2.new(1, 0, 0, 66),
			LayoutOrder = order,
		})
		makeText(row, "Name", player.DisplayName ~= "" and player.DisplayName or player.Name, "Title", 22, INK, {
			Position = UDim2.fromOffset(12, 4),
			Size = UDim2.new(1, -190, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local trophies = trophiesOf(player.UserId)
		lead(makeText(row, "Trophies", trophies and commas(trophies) or "?", "Heading", 18, C.Power, {
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(1, -190, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		}), "Trophy")
		if sent then
			local pill = colorPill(row, "Sent", "Sent " .. clock(lobbySeconds(sent.ExpiresIn) or 0), C.Sent, 18, 0)
			pill.AnchorPoint = Vector2.new(1, 0.5)
			pill.Position = UDim2.new(1, -12, 0.5, 0)
		else
			local button = CloudUI.Button({
				Name = "Challenge",
				Text = "Challenge",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(160, 56),
				Style = "Gray",
				Skin = "Sign", -- (kit-b U9-7) a stone block: a challenge is not danger, and Find a match is the page's one green
				TextSize = 21,
				Parent = row,
				Callback = function()
					if inArena() == false then
						toast("Walk into the Battle Arena to duel!", "info")
						return
					end
					withTeam(function()
						request("Challenge", player.UserId)
					end)
				end,
			})
			CloudUI.SetDisabled(button, S.Lobby ~= nil and S.Lobby.Sent ~= nil)
		end
		return row
	end

	local function refreshDuels()
		local lobby = S.Lobby or {}
		local queue = type(lobby.Queue) == "table" and lobby.Queue or {}
		if queue.Queued then
			local seconds = (tonumber(queue.Seconds) or 0) + (os.clock() - S.LobbyAt)
			ui.QueueStatus.Text = "Searching... " .. clock(seconds) .. "   (" .. commas(queue.Waiting or 1) .. " in the queue)"
			ui.QueueButton.Text = "Leave queue"
			CloudUI.SetStyle(ui.QueueButton, "Gray")
		else
			local waiting = tonumber(queue.Waiting) or 0
			ui.QueueStatus.Text = waiting > 0 and (commas(waiting) .. " waiting for a match right now") or "Nobody is queued yet: be the first!"
			ui.QueueButton.Text = "Find a match"
			CloudUI.SetStyle(ui.QueueButton, "Green")
		end
		CloudUI.SetDisabled(ui.QueueButton, battleId() ~= nil)
		local b = battleData()
		ui.RecordText.Text = commas(b.Trophies or 0) .. " trophies     " .. commas(b.PvPWins or 0) .. " won " .. G.Bullet .. " "
			.. commas(b.PvPLosses or 0) .. " lost"
		local BC = catalog()
		local rules = BC and type(BC.Trophies) == "table" and BC.Trophies or nil
		if rules and ui.RecordRules then
			ui.RecordRules.Text = "Win: +" .. commas(rules.Win or 0) .. " trophies   Loss: " .. tostring(rules.Loss or 0) .. " trophies   Nobody ever loses a pet!"
		end
		-- incoming invites
		clearChildren(ui.InviteBox)
		local invites = type(lobby.Invites) == "table" and lobby.Invites or {}
		ui.InviteBox.Visible = #invites > 0
		if #invites > 0 then
			makeText(ui.InviteBox, "Title", "Challenges for you", "Heading", 22, INK, {
				Size = UDim2.new(1, 0, 0, 28),
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
			})
			for i, invite in ipairs(invites) do
				if type(invite) == "table" then
					inviteRow(ui.InviteBox, invite, i)
				end
			end
		end
		-- players to challenge
		clearChildren(ui.ChallengeList)
		Theme.StyleTitle(makeText(ui.ChallengeList, "Title", "Challenge a player", "Title", 26, INK, {
			Size = UDim2.new(1, 0, 0, 32),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 0,
		}), "Section")
		local others = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				others[#others + 1] = p
			end
		end
		table.sort(others, function(x, y)
			return (trophiesOf(x.UserId) or 0) > (trophiesOf(y.UserId) or 0)
		end)
		local sent = type(lobby.Sent) == "table" and lobby.Sent or nil
		for i, p in ipairs(others) do
			playerRow(p, i, sent and sent.ToUserId == p.UserId and sent or nil)
		end
		if #others == 0 then
			wrapText(ui.ChallengeList, "Empty", "Nobody else is in this server yet. Invite a friend, or try the Dungeon meanwhile!", "Body", 19, MUTED, 1)
		end
		ui.FitDuels() -- (U9-7 look) the panes follow the cards
	end

	local function tierLine(parent, tier, order)
		local row = makeFrame(parent, "Tier_" .. tostring(tier.Id), {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
		})
		listLayout(row, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
		local colors = { Gold = C.Medal[1], Silver = C.Medal[2], Bronze = C.Medal[3], Helper = SIGN.Sky }
		colorPill(row, "Name", tostring(tier.Id), colors[tier.Id] or SIGN.Sky, 18, 1)
		local share = math.floor((tonumber(tier.MinShare) or 0) * 100 + 0.5)
		local text = (share > 0 and (share .. "%+ damage: ") or "Any damage: ") .. commas(tier.Tokens or 0) .. " tokens"
		if (tonumber(tier.Gems) or 0) > 0 then
			text = text .. ", " .. math.floor((tonumber(tier.GemChance) or 0) * 100 + 0.5) .. "% for " .. commas(tier.Gems) .. (tonumber(tier.Gems) == 1 and " gem" or " gems") -- (playtest 2026-11-28 C45: "1 gem")
		end
		makeText(row, "Text", text, "Body", 19, INK, {
			Size = UDim2.new(1, -96, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 2,
		})
	end

	local function refreshRaid()
		local raid = raidStatus()
		local bossId = raid and raid.BossId
		local boss = bossInfo(bossId)
		local element = boss and boss.Element
		if ui.BossElementSig ~= tostring(element) then
			ui.BossElementSig = tostring(element)
			clearChildren(ui.BossElement)
			ui.BossElement.Visible = element ~= nil
			if element then
				elementPill(ui.BossElement, element, 18, 1)
			end
		end
		ui.BossName.Text = (raid and raid.Name) or (boss and boss.Name) or "Boss Raid"
		ui.BossBlurb.Text = boss and tostring(boss.Blurb or "") or "A boss always waits by the colosseum's main entrance."
		local tier = myRaidTier()
		local fights = raid and type(raid.Fights) == "table" and raid.Fights or {}
		local closed = (raid and tier and type(raid.Closed) == "table" and arenaSeconds(raid.Closed[tier.Id])) or 0
		local mine = tier and type(fights[tier.Id]) == "table" and fights[tier.Id] or nil
		if raidWinIn() > 0 then
			-- closed after my win: the reward line right above says when to come back; a friends' fight on my tier still reads LIVE.
			-- CLOSED, not "beaten": the boss named beside the chip rotates while I wait, so it can be one I never fought
			PixelIcon.Mark(ui.BossLine, nil)
			ui.BossState.Text = mine and (mine.Enraged and "ENRAGED" or "LIVE") or "CLOSED"
			paintPill(ui.BossState, mine and C.Boss or C.Down)
			ui.BossLine.Text = "You can still watch the fights from the stands."
		elseif closed > 0 then
			ui.BossState.Text = "DOWN"
			paintPill(ui.BossState, C.Down)
			ui.BossLine.Text = tostring(tier.Id) .. " boss back in " .. tostring(math.ceil(closed)) .. " s"
			PixelIcon.Mark(ui.BossLine, "hourglass")
		else
			PixelIcon.Mark(ui.BossLine, nil)
			ui.BossState.Text = mine and (mine.Enraged and "ENRAGED" or "LIVE") or "WAITING"
			paintPill(ui.BossState, mine and C.Boss or C.Waiting)
			ui.BossLine.Text = "Walk through the iron boss gate beside the colosseum's main entrance to fight. Its pillar lets you dare a higher tier."
		end
		ui.TierLine.Visible = tier ~= nil
		if ui.TierLegend then
			ArenaController.FitLegend(ui.TierLegend) -- (held-calls C52: its words for the tile's width)
		end
		local tierSig = tier and table.concat({ tostring(tier.Id), tostring(tier.BossLevel), tostring(tier.Hit), tostring(tier.Reward) }, "|") or ""
		if ui.TierSig ~= tierSig then
			ui.TierSig = tierSig
			clearChildren(ui.TierFacts)
			local oldChip = ui.TierHead:FindFirstChild("Tier")
			if oldChip then
				oldChip:Destroy()
			end
			if tier then
				ArenaController.TierFacts(ui.TierFacts, tier, ui.TierHead)
			end
		end
		-- (held-calls C16) the row under the chips, in the pass that writes the chip: the catalog's row and the team's power now
		ArenaController.SetRecommended(ui.TierRec, tier, TeamFaces.Power())
		ui.RewardLine.Text = raidRewardLine()
		-- the fights running now, one row per tier
		local anyFight = false
		local BC = catalog()
		for i, id in ipairs(BC and BC.RaidTierOrder or {}) do
			local fight = fights[id]
			local row = ui.FightRows[id]
			if type(fight) == "table" then
				anyFight = true
				if not row then
					row = ArenaController.FightRow(ui.FightList, id, i)
					ui.FightRows[id] = row
				end
				local maxHp = tonumber(fight.MaxHp) or 0
				local share = maxHp > 0 and Util.Clamp((tonumber(fight.Hp) or 0) / maxHp, 0, 1) or 0
				row.Players.Text = commas(fight.Players or 0) .. " fighting"
				row.Floor.Visible = fight.Floor == true
				SignKit.FillBlocks(row.Bar, math.ceil(share * 10 - 0.001))
				row.Percent.Text = "HP " .. math.floor(share * 100 + 0.5) .. "%"
				row.Root.Visible = true
			elseif row then
				row.Root.Visible = false
			end
		end
		ui.FightList.Visible = anyFight
		local nextIn = raid and arenaSeconds(raid.NextBossIn)
		local nextInfo = raid and bossInfo(raid.NextBoss)
		ui.NextBoss.Visible = nextIn ~= nil
		if nextIn then
			ui.NextBossName.Text = "Next boss " .. tostring(nextInfo and nextInfo.Name or "?") .. " in"
			ui.NextBossClock.Text = clock(nextIn)
			ui.NextBossName.Size = UDim2.new(1, -(ui.NextBossClock.Size.X.Offset + 10), 0, 26) -- (the clock's fitted width)
		end
		-- Double Rewards: on its way or running (the boss rotation is the line above, not an event)
		local nextEvent = S.Arena and type(S.Arena.Next) == "table" and S.Arena.Next.Kind == "DoubleRewards" and S.Arena.Next or nil
		local double = S.Arena and type(S.Arena.Double) == "table" and S.Arena.Double or nil
		local doubleOn = double ~= nil and double.Active == true
		ui.NextCard.Visible = nextEvent ~= nil or doubleOn
		ui.NextName.Visible = nextEvent ~= nil
		ui.NextClock.Visible = nextEvent ~= nil
		if nextEvent then
			ui.NextClock.Text = clock(arenaSeconds(nextEvent.StartsIn) or 0)
			ui.NextName.Text = "Double Rewards hour"
		end
		ui.DoubleLine.Visible = doubleOn
		if doubleOn then
			ui.DoubleLine.Text = G.Double .. "2 Double Rewards for " .. clock(arenaSeconds(double.EndsIn) or 0) .. ": every battle pays twice the tokens!"
		end
		-- tips: elements that beat the boss + the reward tiers
		local sig = tostring(bossId) .. "|" .. tostring(tier and tier.Id)
		if ui.TipsSig ~= sig then
			ui.TipsSig = sig
			clearChildren(ui.Tips)
			makeText(ui.Tips, "Title", "How to win", "Heading", 22, INK, {
				Size = UDim2.new(1, 0, 0, 28),
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
			})
			if element then
				local counters = countersOf(element)
				if #counters > 0 then
					wrapText(ui.Tips, "CountersText", "Bring these pets: they hit " .. tostring(element) .. " hard.", "Body", 19, INK, 2)
					local row = makeFrame(ui.Tips, "Counters", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2 })
					row.LayoutOrder = 3
					listLayout(row, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
					for i, e in ipairs(counters) do
						elementPill(row, e, 18, i)
					end
				end
			end
			wrapText(ui.Tips, "Dash", "Glowing circles and lines on the floor mean a big hit is coming: DASH out of them! Below 30% health the boss enrages, and its huge attack knocks out whatever still stands in it.", "Body", 19, MUTED, 4)
			local BC = catalog()
			local tiers = BC and BC.Raid and BC.Raid.Tiers
			if type(tiers) == "table" then
				wrapText(ui.Tips, "TiersTitle", "Rewards by damage dealt" .. (tier and (" (" .. tostring(tier.Id) .. " tier)") or ""), "Heading", 20, INK, 5)
				for i, medal in ipairs(tiers) do
					-- the medal at my tier's numbers (the share that earns it: Helper has none of its own)
					tierLine(ui.Tips, BC.RaidTier(math.max(tonumber(medal.MinShare) or 0, 0.001), true, tier and tier.Id) or medal, 5 + i)
				end
			end
		end
	end

	local function refreshLeaders()
		clearChildren(ui.LeaderScroll)
		Theme.StyleTitle(makeText(ui.LeaderScroll, "Title", "Trophy leaders", "Title", 26, INK, {
			Size = UDim2.new(1, 0, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 0,
		}), "Section")
		local list = leaderboard()
		local meShown = false
		for i, row in ipairs(list) do
			if i > 10 then
				break
			end
			if type(row) == "table" then
				local me = LocalPlayer and row.UserId == LocalPlayer.UserId
				meShown = meShown or me
				-- (kit-b U9-7) a stone tile per rank, my own row gold (selected); the top three carry a gold / silver / bronze square
				local frame = makeFrame(ui.LeaderScroll, "Rank" .. i, {
					Size = UDim2.new(1, 0, 0, 58),
					LayoutOrder = i,
				})
				CloudUI.SignBlock(frame, me and "Selected" or "Stone", { EdgePx = 2, LipPx = 4 })
				local medal = makeFrame(frame, "Medal", {
					BackgroundTransparency = 0,
					BackgroundColor3 = C.Medal[i] or SIGN.Well,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, -2),
					Size = UDim2.fromOffset(40, 40),
				})
				edge(medal, SIGN.Wood, 2)
				makeText(medal, "Rank", tostring(i), "Display", 24, INK, { Size = UDim2.new(1, 0, 1, 0) })
				-- (U9-7 look) the value sized to its digits and my own row's YOU chip before it (the trophies chip's navy and gold):
				-- the name takes the rest whole ("SKYCLIMBER (Y..." cut its "(you)" suffix with 35 px free before the value)
				-- (left-aligned in its fitted box, so the trophy sits inside it: a right-aligned number's icon stands outside)
				local value = lead(fitWidth(makeText(frame, "Trophies", commas(row.Trophies or 0), "Display", 26, C.Power, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -14, 0, 0),
					Size = UDim2.new(0, 0, 1, -4),
					TextXAlignment = Enum.TextXAlignment.Left,
				})), "Trophy")
				local right = 14 + value.Size.X.Offset + 8
				if me then
					local you = makeFrame(frame, "You", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -right, 0.5, -2),
						Size = UDim2.fromOffset(0, 30),
						AutomaticSize = Enum.AutomaticSize.X,
					})
					CloudUI.SignBlock(you, "Navy", { EdgePx = 2, LipPx = 0 })
					pad(you, 8, 0, 8, 0)
					local word = autoText(you, "Word", "YOU", "Display", 18, SIGN.Gold, 1)
					word.Size = UDim2.fromOffset(word.Size.X.Offset, 30)
					right = right + 16 + word.Size.X.Offset + 8
				end
				makeText(frame, "Name", tostring(row.Name or "?"), "Title", 23, INK, {
					Position = UDim2.fromOffset(62, 0),
					Size = UDim2.new(1, -(62 + right), 1, -4),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
			end
		end
		if #list == 0 then
			wrapText(ui.LeaderScroll, "Empty", "The leaderboard fills up as soon as the arena reports in.", "Body", 19, MUTED, 1)
		end
		if not meShown and LocalPlayer then
			wrapText(ui.LeaderScroll, "Mine", "You: " .. commas(battleData().Trophies or 0) .. " trophies. Win duels to climb the board!", "Heading", 20, C.Power, 20)
		end
		Ring.leaderSection(ui.LeaderScroll, 25)
		local BC = catalog()
		local rules = BC and type(BC.Trophies) == "table" and BC.Trophies or { Win = 20, Loss = -10 }
		local note = inset(ui.LeaderScroll, "HowTo", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 30 })
		pad(note, 14, 10, 14, 12)
		listLayout(note, Enum.FillDirection.Vertical, 4)
		wrapText(note, "Title", "How trophies work", "Heading", 20, INK, 1)
		wrapText(note, "Text", "Win a duel: +" .. commas(rules.Win or 20) .. " trophies   Lose one: " .. tostring(rules.Loss or -10) .. " trophies"
			.. " (never below 0). Duel on the rings in front of the colosseum, or join the quick queue!", "Body", 19, MUTED, 2)
	end

	win.Refresh = function()
		local tab = S.Tab
		if not ui.Pages[tab] then
			tab = "Duels"
			S.Tab = tab
		end
		for id, frame in pairs(ui.Pages) do
			frame.Visible = id == tab
		end
		for id, button in pairs(ui.TabButtons) do
			CloudUI.SetStyle(button, id == tab and "Gold" or "Gray") -- (kit-b U9-7) gold is the selected one
		end
		if tab == "Duels" then
			ui.DuelFaces.Refresh()
		elseif tab == "Raid" then
			ui.RaidFaces.Refresh()
		end
		ui.Trophies.Text = commas(battleData().Trophies or 0)
		if tab == "Duels" then
			refreshDuels()
		elseif tab == "Raid" then
			refreshRaid()
		else
			refreshLeaders()
		end
	end
	-- the live numbers (countdowns) without rebuilding the lists
	win.Live = function()
		if S.Tab == "Raid" then
			refreshRaid()
		elseif S.Tab == "Duels" then
			local lobby = S.Lobby or {}
			local queue = type(lobby.Queue) == "table" and lobby.Queue or {}
			if queue.Queued then
				local seconds = (tonumber(queue.Seconds) or 0) + (os.clock() - S.LobbyAt)
				ui.QueueStatus.Text = "Searching... " .. clock(seconds) .. "   (" .. commas(queue.Waiting or 1) .. " in the queue)"
			end
			ui.FitDuels() -- (U9-7 look) again once the cards' automatic sizes have settled (a frame after a rebuild)
		end
	end
	return win
end

----------------------------------------------------------------------
-- Side cards (right edge): duel invites, the sent invite, the queue, the Double Rewards countdown
----------------------------------------------------------------------
-- (kit-b U9-7) a hanging notice: a stone board with its wood edge and lip, nailed up at its top corners, a square stripe
-- in the card's role colour down its left side (red a duel, sky a practice duel or the queue, the well's edge a sent
-- invite). Returns the body (its list) and the card
local function sideCard(name, accent, order)
	local card = makeFrame(U.Side, name, {
		Size = UDim2.fromOffset(K.SIDE_W, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
	})
	CloudUI.SignBlock(card, "Stone", { LipPx = 5 })
	SignKit.Nails(card, { Inset = 5 })
	local inner = makeFrame(card, "Inner", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	pad(inner, 22, 10, 12, 12)
	-- the stripe sits in the left padding (the body beside it holds the card's list)
	makeFrame(inner, "Accent", {
		BackgroundTransparency = 0,
		BackgroundColor3 = accent,
		Position = UDim2.new(0, -14, 0, 0),
		Size = UDim2.new(0, 6, 1, 0),
	})
	local body = makeFrame(inner, "Body", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	listLayout(body, Enum.FillDirection.Vertical, 4)
	return body, card
end

local function buildSide()
	local gui = CloudUI.NewScreenGui("NimbusArenaSide", K.SIDE_ORDER)
	U.SideGui = gui
	U.Side = makeFrame(gui, "SideStack", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -K.SIDE_BOTTOM),
		Size = UDim2.fromOffset(K.SIDE_W, 10),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	U.SideScale = Util.Create("UIScale", { Name = "ReadScale", Scale = 1, Parent = U.Side })
	listLayout(U.Side, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	U.SideCards = {}
end

-- (playtest 2026-11-28 C13) `part` of the ScreenGui `g` as { X, Y, R, B } in the px of the ScreenGui `side`.
-- (C13 review) measured as HomeFx.measureHud does: a gui that ignores the inset from its own AbsolutePosition, one that
-- keeps it from below the top bar, so it is right whether Roblox counts an IgnoreGuiInset gui from the screen's top (as
-- the mock does) or from below the top bar (the engine keeps that for old games: its top reads -inset; subtracting the
-- inset as well put the pill's foot at -63 instead of -5 at 640x360, and the stack never stepped). Smoke: _SideRect
local function sideRect(g, part, side)
	local ix, iy = 0, 0
	pcall(function()
		local inset = game:GetService("GuiService"):GetGuiInset()
		if typeof(inset) == "Vector2" then
			ix, iy = inset.X, inset.Y
		end
	end)
	local ox, oy = ix, iy -- to screen px
	if g.IgnoreGuiInset then
		local origin = g.AbsolutePosition
		ox, oy = -origin.X, -origin.Y
	end
	if not side.IgnoreGuiInset then -- to our gui's px (below the top bar)
		ox, oy = ox - ix, oy - iy
	end
	local p, z = part.AbsolutePosition, part.AbsoluteSize
	return { X = p.X + ox, Y = p.Y + oy, R = p.X + ox + z.X, B = p.Y + oy + z.Y }
end
ArenaController._SideRect = sideRect

-- (playtest 2026-11-28 C13) a shown part of another ScreenGui as { X, Y, R, B } in our side gui's px; nil while hidden
local function sideNeighbour(guiName, partName)
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local g = pg and pg:FindFirstChild(guiName)
	if not (g and g:IsA("ScreenGui") and g.Enabled and U.SideGui) then
		return nil
	end
	local part = g:FindFirstChild(partName, true)
	if not (part and part:IsA("GuiObject") and part.AbsoluteSize.X > 0) then
		return nil
	end
	local cur = part
	while cur and cur ~= g do
		if cur:IsA("GuiObject") and not cur.Visible then
			return nil
		end
		cur = cur.Parent
	end
	return sideRect(g, part, U.SideGui)
end

-- (C13) the menu tiles step aside while the shown stack lies on them (a portrait phone: NimbusMenu draws over the stack,
-- "uel challenge!" / "mChaser wants to battle" at 360x640), as they do for a window (MenuController.SetColumnCovered)
local function sideCoverMenu(left)
	if (U.SideCover ~= nil) == (left ~= nil) and (left == nil or math.abs(U.SideCover - left) < 1) then
		return
	end
	U.SideCover = left
	local menu = otherController("MenuController")
	if menu and type(menu.SetColumnCovered) == "function" then
		pcall(menu.SetColumnCovered, left, "ArenaSide")
	end
end

local function relayoutSide()
	if not U.Side then
		return
	end
	local factor = screenFactor()
	U.SideScale.Scale = factor
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local area = guiArea()
	local bottom = (touch and K.SIDE_BOTTOM_TOUCH or K.SIDE_BOTTOM) * factor
	if area.X < area.Y then
		bottom = K.SIDE_BOTTOM_PORTRAIT * factor
	end
	-- (kit-b U9-7) a landscape phone: the stack steps left of the HUD's gift dock (under the currency strips at the right
	-- edge, where an invite's Decline sat under it at 844x390); (U9-7 look) and left of the strips themselves: the HUD's
	-- whole top-right block (TopRightLeft, gui px) reaches down beside a card on a screen this low
	local right = 12
	if area.Y < 500 and area.X > area.Y then
		right = K.SIDE_RIGHT_SHORT
		local hud = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		hud = hud and hud:FindFirstChild("NimbusHud")
		local left = hud and hud:GetAttribute("CurrencyMode") == "TopRight" and tonumber(hud:GetAttribute("TopRightLeft"))
		if left and left > 0 and left < area.X then
			right = math.max(right, math.ceil(area.X - left + 8))
		end
	end
	-- (playtest 2026-11-28 C13, review) the stack keeps clear of the top bar's pill above it (the pill draws over it:
	-- "Practice duel" half under it at 640x360) and of the vitals card's name tab below it (the stack draws over that: the
	-- player's name and trophies). Only where one really covers it (their boxes overlap, not only the edges' strokes) and
	-- the stack fits between them, 6 px off each and under Roblox's band, it moves the least that clears both (667x375 and
	-- 844x390: its foot was on the tab). Where it does not fit it keeps its place: stepping down only put it on the name
	-- tab. (held-calls C13, the owner's pick A: with the slim vitals bar of C10 the card fits on every short phone; a duel
	-- challenge's own place at 640x360 was 1 px under the pill) it steps wherever it fits and lies within the 6 px of either,
	-- not only where a box really lies on it. Where it lies on the menu tiles, they step aside (sideCoverMenu). Nothing to
	-- look up while the stack holds no card (its 10 px minimum)
	local size = U.Side.AbsoluteSize
	local cards = #U.SideCards > 0 and size.Y > 0
	local gap = 6
	local foot = area.Y - bottom
	local x0, x1 = area.X - right - size.X, area.X - right
	local function across(r)
		return (r and r.R > x0 and r.X < x1) and r or nil
	end
	local pill = cards and across(sideNeighbour("NimbusTopBar", "Pill"))
	local tab = cards and across(sideNeighbour("NimbusHud", "NameTab"))
	if tab and tab.Y <= foot - size.Y then
		tab = nil -- (above the stack's top: no floor)
	end
	if pill or tab then
		local lo = math.max(0, pill and (pill.B + gap) or 0) -- the stack's highest top
		local hi = tab and (tab.Y - gap) or area.Y -- its lowest foot
		local covered = (pill and foot - size.Y < pill.B + gap) or (tab and foot > tab.Y - gap)
		if covered and lo + size.Y <= hi then
			foot = math.min(math.max(foot, lo + size.Y), hi)
			bottom = area.Y - foot
		end
	end
	local top = foot - size.Y
	U.Side.Position = UDim2.new(1, -right, 1, -math.floor(bottom + 0.5))
	local column = cards and U.Side.Visible and sideNeighbour("NimbusMenu", "MenuColumn")
	local covers = column and column.R + gap > x0 and column.X < x1 and column.B > top and column.Y < top + size.Y
	sideCoverMenu(covers and x0 or nil)
end

-- true while a menu window, the Pet Index or the Fusion window covers the screen (the side cards step back)
local function otherWindowOpen()
	for _, name in ipairs({ "MenuController", "IndexController", "FusionController", "CareController", "DungeonController", "ObbyController", "RaidGateController" }) do
		local mod = otherController(name)
		if mod and type(mod.IsOpen) == "function" then
			local ok, open = pcall(mod.IsOpen)
			if ok and open == true then
				return true
			end
		end
	end
	return false
end

-- rebuilds the side cards (cheap: a handful of frames, only when something changed; the clocks tick in place)
local function sideSignature()
	local parts = {}
	local lobby = S.Lobby or {}
	for _, inv in ipairs(type(lobby.Invites) == "table" and lobby.Invites or {}) do
		if type(inv) == "table" then
			parts[#parts + 1] = "i" .. tostring(inv.FromUserId)
		end
	end
	if type(lobby.Sent) == "table" then
		parts[#parts + 1] = "s" .. tostring(lobby.Sent.ToUserId)
	end
	if type(lobby.Queue) == "table" and lobby.Queue.Queued then
		parts[#parts + 1] = "q"
	end
	local nextEvent = S.Arena and type(S.Arena.Next) == "table" and S.Arena.Next.Kind == "DoubleRewards" and S.Arena.Next or nil
	local starts = nextEvent and arenaSeconds(nextEvent.StartsIn)
	if starts and starts <= K.ANNOUNCE and starts > 0 then
		parts[#parts + 1] = "n"
	end
	local double = S.Arena and type(S.Arena.Double) == "table" and S.Arena.Double
	if double and double.Active then
		parts[#parts + 1] = "d"
	end
	local area = guiArea()
	parts[#parts + 1] = tostring(area.Y < 500 or area.X < area.Y)
	return table.concat(parts, ",")
end

function refreshSide()
	if not U.Side then
		return
	end
	local hidden = inMatch() or battleId() ~= nil or S.Open ~= nil or otherWindowOpen()
	U.Side.Visible = not hidden
	if hidden then
		sideCoverMenu(nil) -- (C13) the menu tiles come back with the stack gone
		return
	end
	relayoutSide() -- (U9-7 look) the HUD publishes its top-right block after it builds: follow it
	local sig = sideSignature()
	if sig ~= S.SideSig then
		S.SideSig = sig
		clearChildren(U.Side)
		U.SideCards = {}
		local area = guiArea()
		local maxCards = (area.Y < 500 or area.X < area.Y) and K.SIDE_MAX_CARDS_SHORT or K.SIDE_MAX_CARDS
		local count = 0
		local lobby = S.Lobby or {}
		-- 1. duel invites (most urgent first)
		for i, invite in ipairs(type(lobby.Invites) == "table" and lobby.Invites or {}) do
			if type(invite) == "table" and count < maxCards then
				count = count + 1
				local practice = invite.Practice == true
				local card, board = sideCard("Invite" .. i, practice and C.PracticeTag or C.Arena, 10 + i)
				board:SetAttribute("Practice", practice)
				lead(makeText(card, "Title", practice and "Practice duel" or "Duel challenge!", "Heading", 21, practice and C.Practice or SIGN.RedLip, {
					Size = UDim2.new(1, 0, 0, 28),
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = 1,
				}), "Swords")
				if practice then
					-- Phase 5 (4.2): a challenge more than Duel.PracticeInvite apart in TeamPower
					makeText(card, "PracticeFlag", "No trophies or rewards", "Body", 18, C.Practice, {
						Size = UDim2.new(1, 0, 0, 22),
						TextXAlignment = Enum.TextXAlignment.Left,
						LayoutOrder = 2,
					})
				end
				makeText(card, "Name", tostring(invite.FromName or "Someone") .. " wants to battle", "Body", 19, INK, {
					Size = UDim2.new(1, 0, 0, 24),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = 2,
				})
				-- (U7b review) the challenger's trophies and power as icon + value, the countdown in its own right-hand
				-- label: the line in words ran past the 306 px body and cut the clock, its one live value
				local info = makeFrame(card, "Info", { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 3 })
				local stats = makeFrame(info, "Stats", { Size = UDim2.new(1, -K.SIDE_CLOCK_W, 1, 0) })
				listLayout(stats, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
				lead(autoText(stats, "Trophies", commas(invite.Trophies or 0), "Heading", 18, C.Power, 1), "Trophy")
				lead(autoText(stats, "Power", commas(invite.Power or 0), "Heading", 18, C.Power, 2), "Swords")
				local timeLeft = lead(makeText(info, "Clock", "", "Heading", 18, C.Power, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 0, 0, 0),
					Size = UDim2.new(0, K.SIDE_CLOCK_W, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Right,
				}), "hourglass")
				local buttons = makeFrame(card, "Buttons", { Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 4 })
				CloudUI.Button({
					Name = "Accept",
					Text = "Accept",
					Size = UDim2.new(0.5, -4, 0, 44),
					Style = "Green",
					Skin = "Sign", -- (kit-b U9-7) the card's one green
					TextSize = 21,
					Parent = buttons,
					Callback = function()
						withTeam(function()
							request("ChallengeReply", invite.FromUserId, true)
						end)
					end,
				})
				CloudUI.Button({
					Name = "Decline",
					Text = "Decline",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 0, 0, 0),
					Size = UDim2.new(0.5, -4, 0, 44),
					Style = "Gray",
					Skin = "Sign",
					TextSize = 21,
					Parent = buttons,
					Callback = function()
						request("ChallengeReply", invite.FromUserId, false)
					end,
				})
				-- (kit-b U9-7) the time left as a row of gold blocks that go out one by one (the bar's block language)
				-- (U9-7 look) blocks 14 px high on a 3 px lip (10 px with the kit's 4 px lip were dark slabs: 2 px of gold),
				-- the loading bar's proportions; 6 px clear of the card's lip below
				local track = makeFrame(card, "TimerRow", { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 5 })
				local blocks = SignKit.BlockRow(track, { Count = K.TIMER_BLOCKS, BlockW = 22, BlockH = 14, Gap = 3, LipPx = 3 })
				blocks.Name = "Timer"
				local total = math.max(1, tonumber(invite.ExpiresIn) or 30)
				table.insert(U.SideCards, function()
					local left = lobbySeconds(invite.ExpiresIn) or 0
					timeLeft.Text = clock(left)
					SignKit.FillBlocks(blocks, math.ceil(Util.Clamp(left / total, 0, 1) * K.TIMER_BLOCKS))
				end)
			end
		end
		-- 2. the invite I sent
		if type(lobby.Sent) == "table" and count < maxCards then
			count = count + 1
			local sent = lobby.Sent
			local card = sideCard("Sent", SIGN.WellEdge, 20)
			local text = makeText(card, "Text", "", "Body", 19, INK, {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
			})
			table.insert(U.SideCards, function()
				text.Text = "Waiting for " .. tostring(sent.ToName or "them") .. " to accept... " .. clock(lobbySeconds(sent.ExpiresIn) or 0)
			end)
		end
		-- 3. the quick queue
		if type(lobby.Queue) == "table" and lobby.Queue.Queued and count < maxCards then
			count = count + 1
			local queue = lobby.Queue
			local card = sideCard("Queue", C.Next, 30)
			local row = makeFrame(card, "Row", { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1 })
			local text = makeText(row, "Text", "", "Body", 20, INK, {
				Size = UDim2.new(1, -112, 1, 0),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			CloudUI.Button({
				Name = "Leave",
				Text = "Leave",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(104, 42),
				Style = "Gray",
				Skin = "Sign",
				TextSize = 20,
				Parent = row,
				Callback = function()
					request("Unqueue")
				end,
			})
			table.insert(U.SideCards, function()
				local seconds = (tonumber(queue.Seconds) or 0) + (os.clock() - S.LobbyAt)
				text.Text = "Finding a duel... " .. clock(seconds)
			end)
		end
		-- 4. the Double Rewards countdown chip (always last: closest to the hotbar corner)
		local nextEvent = S.Arena and type(S.Arena.Next) == "table" and S.Arena.Next.Kind == "DoubleRewards" and S.Arena.Next or nil
		local starts = nextEvent and arenaSeconds(nextEvent.StartsIn)
		local double = S.Arena and type(S.Arena.Double) == "table" and S.Arena.Double
		local showNext = starts and starts <= K.ANNOUNCE and starts > 0
		-- (U9-7 look) a short screen holds one item: a card under the chip pushed the stack's top into Roblox's band
		local room = not (area.Y < 500 and count > 0)
		if room and (showNext or (double and double.Active)) then
			-- (kit-b U9-7) a navy plate with the time in gold (the trophy chip's colours: an event, not a button)
			local chip = makeFrame(U.Side, "Countdown", {
				Size = UDim2.fromOffset(0, 46),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = 90,
			})
			CloudUI.SignBlock(chip, "Navy", { EdgePx = 3, LipPx = 0 })
			pad(chip, 14, 0, 16, 0)
			listLayout(chip, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
			local label = autoText(chip, "Text", "", "Heading", 20, SIGN.Stone, 1)
			local clockLabel = autoText(chip, "Clock", "", "Display", 26, SIGN.Gold, 2)
			table.insert(U.SideCards, function()
				local s2 = nextEvent and arenaSeconds(nextEvent.StartsIn)
				if s2 and s2 <= K.ANNOUNCE and s2 > 0 then
					label.Text = G.Double .. "2 Rewards in"
					clockLabel.Text = clock(s2)
				elseif double and double.Active then
					label.Text = G.Double .. "2 Rewards"
					clockLabel.Text = clock(arenaSeconds(double.EndsIn) or 0)
				end
			end)
		end
		-- (playtest 2026-11-28 C13 review) placed again at the new cards' size (the call above used the old stack's: a new
		-- invite was drawn for a tick under the pill or the menu tiles); U.Side's AbsoluteSize signal catches the automatic
		-- size settling a frame later in Roblox (ArenaController.Init)
		relayoutSide()
	end
	for _, tick in ipairs(U.SideCards) do
		pcall(tick)
	end
end

----------------------------------------------------------------------
-- Opening / closing
----------------------------------------------------------------------
local function onBackAction(_name, inputState)
	if inputState == Enum.UserInputState.Begin and S.Open then
		ArenaController.Close()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function syncBackBinding()
	local want = S.Open ~= nil
	if want == S.BackBound then
		return
	end
	S.BackBound = want
	if want then
		pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, onBackAction, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		end)
	else
		task.defer(function()
			if not S.BackBound then
				pcall(function()
					ContextActionService:UnbindAction(K.BACK_ACTION)
				end)
			end
		end)
	end
end

-- (kit-b U9-7) on a touch screen Roblox's thumbstick and jump button go while a window is open (the jump button sat on
-- START and Find a match at 844x390) and come back as they were: MenuController keeps the one owner set (required at open /
-- close time, when both modules are loaded: no require cycle), as the Index, the Pets window and the Shop do
local function syncTouch()
	local want = S.Open ~= nil and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if want == (S.TouchOff == true) then
		return
	end
	S.TouchOff = want
	local menu = otherController("MenuController")
	if menu and type(menu.SetTouchHidden) == "function" then
		safe("touch", menu.SetTouchHidden, "Arena", want)
	end
end

local function closeOthers()
	for _, name in ipairs({ "MenuController", "IndexController", "FusionController", "CareController", "DungeonController", "ObbyController" }) do
		local mod = otherController(name)
		if mod and type(mod.Close) == "function" then
			pcall(mod.Close)
		end
	end
end

function refreshOpen()
	local win = S.Open and Win[S.Open]
	if win and win.Refresh then
		safe("refresh " .. S.Open, win.Refresh)
	end
	refreshSide()
end

local function ensureWindow(id)
	if S.Built[id] then
		return Win[id]
	end
	S.Built[id] = true
	local ok, result
	if id == "Ring" then
		ok, result = pcall(Ring.build)
	else
		ok, result = pcall(buildArena)
	end
	if not ok then
		warnOnce("build " .. id, result)
		return nil
	end
	return result
end

local function open(id)
	if not initialized then
		ArenaController.Init()
	end
	if not U.Gui or inMatch() then
		return false
	end
	local win = ensureWindow(id)
	if not win then
		return false
	end
	local was = S.Open
	if was and was ~= id and Win[was] then
		Win[was].Holder.Visible = false
	end
	if not was then
		closeOthers()
	end
	S.Open = id
	S.Token = S.Token + 1
	syncBackBinding()
	syncTouch()
	win.W = nil -- re-run the layout for the current screen
	layoutWindow(win)
	win.Holder.Visible = true
	if was ~= id then
		win.Pop.Scale = 0.86
		tween(win.Pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	refreshOpen()
	if was ~= id then
		ArenaController.Opened:Fire(id)
	end
	return true
end

function ArenaController.OpenArena(tab)
	S.Tab = normalizeTab(tab) or S.Tab or "Duels"
	return open("Arena")
end

function ArenaController.OpenRing(start, portal)
	local n = tonumber(start)
	if n then
		Ring.Start = math.floor(n)
	elseif S.Open ~= "Ring" then
		-- a new visit. Inside one the start stays: a tile picked keeps it while the window is open, Edit team comes back
		-- with a number (panelReturn), Fight again sends the run's own start.
		Ring.Start = Ring.pickStart(Ring.starts((Ring.record())))
	end
	Ring.Refusal = nil
	Ring.Pending = false
	S.RingAt = (typeof(portal) == "Instance") and portal or nil
	return open("Ring")
end

function ArenaController.Close()
	if not S.Open then
		return
	end
	local id = S.Open
	local win = Win[id]
	S.Open = nil
	S.RingAt = nil
	Ring.Pending = false
	S.Token = S.Token + 1
	local mine = S.Token
	syncBackBinding()
	syncTouch()
	if win then
		tween(win.Pop, 0.12, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.13, function()
			if S.Token == mine and S.Open ~= id and win.Holder then
				win.Holder.Visible = false
			end
		end)
	end
	refreshSide()
	ArenaController.Closed:Fire(id)
end

function ArenaController.IsOpen()
	return S.Open ~= nil
end

function ArenaController.GetState()
	return { Arena = S.Arena, Lobby = S.Lobby, Window = S.Open, Tab = S.Tab, RingStart = Ring.Start }
end

function ArenaController.Request(action, a, b)
	return request(action, a, b)
end

----------------------------------------------------------------------
-- Server messages
----------------------------------------------------------------------
local function onArenaState(state)
	if type(state) ~= "table" then
		return
	end
	S.Arena = state
	S.ArenaAt = os.clock()
	if S.Open == "Arena" then
		refreshOpen()
	else
		refreshSide()
	end
end

local function onBattleState(kind, payload)
	if kind == "Lobby" and type(payload) == "table" then
		S.Lobby = payload
		S.LobbyAt = os.clock()
		if S.Open == "Arena" and S.Tab == "Duels" then
			refreshOpen()
		else
			refreshSide()
		end
	elseif kind == "Start" and type(payload) == "table" and payload.Spectator ~= true and (payload.Side or 1) ~= 0 then
		-- my battle began: the windows step aside
		Ring.Pending = false
		ArenaController.Close()
	elseif kind == "End" and type(payload) == "table" and payload.Spectator ~= true then
		task.delay(0.5, refreshSide)
	end
end

local function onPromptTriggered(prompt)
	if typeof(prompt) ~= "Instance" or not prompt:IsA("ProximityPrompt") then
		return
	end
	local panel = prompt:GetAttribute("OpenPanel")
	if panel == "Ring" or prompt:GetAttribute("OpenPanelTab") == "Ring" then
		-- Portal_Ring's RingPrompt
		ArenaController.OpenRing(nil, prompt.Parent)
	elseif panel == "Dungeon" then
		-- Phase 5 (5.3): Portal_Dungeon's DungeonPrompt is handed to DungeonController (the Dungeon side panel)
		local dungeon = otherController("DungeonController")
		if dungeon and type(dungeon.Open) == "function" then
			ArenaController.Close()
			dungeon.Open(nil, prompt.Parent)
		end
	elseif panel == "Dare" then
		-- the boss gate's pillar: the dare panel is RaidGateController's
		local gate = otherController("RaidGateController")
		if gate and type(gate.OpenDare) == "function" then
			gate.OpenDare(prompt)
		end
	elseif panel == "Arena" then
		local tab = prompt:GetAttribute("OpenPanelTab")
		if tab == nil and prompt:GetAttribute("RingIndex") ~= nil then
			tab = "Duels"
		end
		ArenaController.OpenArena(tab)
	end
end

local function connectOthers()
	local function hook(name, signalName)
		local mod = otherController(name)
		local signal = mod and mod[signalName]
		if type(signal) == "table" and type(signal.Connect) == "function" then
			signal:Connect(function(windowId)
				if windowId ~= nil and (windowId == "Arena" or windowId == "Ring") then
					return
				end
				ArenaController.Close()
			end)
		end
	end
	hook("MenuController", "WindowOpened")
	hook("IndexController", "Opened")
	hook("FusionController", "Opened")
	hook("CareController", "Opened")
	hook("DungeonController", "Opened")
	hook("ObbyController", "Opened")
end

----------------------------------------------------------------------
-- Init
----------------------------------------------------------------------
function ArenaController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	pcall(State.Init)

	local gui = CloudUI.NewScreenGui("NimbusArena", K.DISPLAY_ORDER)
	U.Gui = gui
	buildSide()
	relayoutSide()
	-- (playtest 2026-11-28 C13 review) the stack's place follows its own size (its cards' automatic size settles after a
	-- rebuild): it keeps clear of the pill, the vitals' name tab and the menu tiles at the size it really has
	U.Side:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		safe("side size", relayoutSide)
	end)
	-- the hint (right edge, a third down: clear of the toasts at the top and the side cards at the bottom)
	U.HintGui = gui
	U.HintFrame = makeFrame(gui, "Hint", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.36, 0),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
		ZIndex = 20,
	})
	CloudUI.SignBlock(U.HintFrame, "Stone", { LipPx = 0 }) -- (kit-b U9-7) a stone notice in its wood edge (toast(): red when refused)
	pad(U.HintFrame, 14, 8, 14, 8)
	U.HintScale = Util.Create("UIScale", { Name = "ReadScale", Scale = 1, Parent = U.HintFrame })
	U.HintLabel = makeText(U.HintFrame, "Text", "", "Heading", 20, INK, {
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 21,
	})

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		safe("relayout", function()
			relayoutSide()
			S.SideSig = nil
			if S.Open and Win[S.Open] then
				layoutWindow(Win[S.Open])
				refreshOpen()
			else
				refreshSide()
			end
		end)
	end)
	State.Changed:Connect(function()
		safe("State.Changed", refreshOpen)
	end)
	if LocalPlayer then
		LocalPlayer:GetAttributeChangedSignal(Config.Attr.InMatch):Connect(function()
			if inMatch() then
				ArenaController.Close()
			end
			safe("InMatch", refreshSide)
		end)
		LocalPlayer:GetAttributeChangedSignal((Config.Attr and Config.Attr.InBattle) or K.ATTR_IN_BATTLE):Connect(function()
			S.SideSig = nil
			safe("InBattle", refreshOpen)
		end)
	end
	Players.PlayerAdded:Connect(function()
		if S.Open == "Arena" and S.Tab == "Duels" then
			safe("players", refreshOpen)
		end
	end)
	Players.PlayerRemoving:Connect(function()
		if S.Open == "Arena" and S.Tab == "Duels" then
			task.defer(function()
				safe("players", refreshOpen)
			end)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if S.Open and input.KeyCode == Enum.KeyCode.Escape then
			ArenaController.Close()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		safe("prompt", onPromptTriggered, prompt)
	end)

	task.spawn(function()
		local okOpen, openRemote = pcall(Remotes.Get, "OpenPanel")
		if okOpen and openRemote then
			openRemote.OnClientEvent:Connect(function(panelId, args)
				if type(panelId) ~= "string" then
					return
				end
				args = type(args) == "table" and args or {}
				local key = panelId:lower()
				if key == "ring" then
					safe("OpenPanel", ArenaController.OpenRing, args.Start)
				elseif key == "arena" or key == "duels" or key == "raid" or key == "leaderboard" then
					local tab = args.Tab or ((key ~= "arena") and panelId or nil)
					safe("OpenPanel", ArenaController.OpenArena, tab)
				end
			end)
		end
		local okArena, arenaRemote = pcall(Remotes.Get, "ArenaState")
		if okArena and arenaRemote then
			arenaRemote.OnClientEvent:Connect(function(state)
				safe("ArenaState", onArenaState, state)
			end)
		end
		local okNotify, notifyRemote = pcall(Remotes.Get, "Notify")
		if okNotify and notifyRemote then
			notifyRemote.OnClientEvent:Connect(function(text)
				safe("Notify", Ring.onNotify, text)
			end)
		end
		local okBattle, battleRemote = pcall(Remotes.Get, "BattleState")
		if okBattle and battleRemote then
			battleRemote.OnClientEvent:Connect(function(kind, payload)
				safe("BattleState", onBattleState, kind, payload)
			end)
		end
	end)
	task.defer(function()
		safe("hooks", connectOthers)
	end)

	-- one light loop: countdowns, walk-away, the side cards' clocks (4 times a second)
	local nextTick = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextTick then
			return
		end
		nextTick = now + K.TICK
		if S.Open == "Ring" and S.RingAt then
			local d = Ring.distance()
			if d and d > K.WALK_AWAY then
				ArenaController.Close()
				return
			end
		end
		if S.Open == "Arena" and Win.Arena and Win.Arena.Live then
			safe("live", Win.Arena.Live)
		elseif S.Open == "Ring" and Win.Ring and Win.Ring.Live then
			safe("ring live", Win.Ring.Live)
		end
		safe("zone", Ring.zoneTick)
		safe("side", refreshSide)
	end)
end

return ArenaController
