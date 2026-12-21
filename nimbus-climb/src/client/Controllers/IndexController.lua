-- IndexController (client, v3): the Pet Index window (ARCHITECTURE_V3.md section 3, 10 and 11).
--
--   IndexController.Init()
--   IndexController.Open(groupId|nil)    -- groupId = a rarity id ("Common" .. "Secret"); nil = last / best group
--   IndexController.Close()
--   Extras: IndexController.IsOpen() -> bool, IndexController.ClaimableCount() -> n,
--           IndexController.Opened (Util.Signal, Fire(groupId) when the window opens),
--           IndexController.Closed (Util.Signal, Fire() when it closes),
--           IndexController.Metrics (the K table; MEASURE: a tab-name width hook for the offline renderer and tests)
--
-- MenuController opens it from the menu "Index" tile and from OpenPanel("Index"), and relays Opened as
-- MenuController.WindowOpened("Index") (the tutorial listens there). This module never requires
-- MenuController at load (no require cycle; it looks it up at open / close time for SetTouchHidden, and at click time
-- for the Home window). Open("Fusions") opens the Fusions tab.
--
-- kit-b U8: the window is a kit B sign (CloudUI.Panel Skin "Signboard", the book on its header): stone wells with brown
-- ink, no glow, gloss or neon border. The rarity groups are signboard tabs (a stone tab with the rarity on its lip, the
-- selected one gold-faced; in the tall layout's strip a whole number of tabs fills the strip, so none shows cut, and the
-- names sit at a fixed size that fits left of the badge corner, the count on the bar row under them). A pet tile is the Pets window's card: a stone tile, the pet in its light well, the
-- rarity on its lip (attribute Rarity), the element as a chip with its drawn icon. On a touch phone Roblox's thumbstick
-- and jump button go while the window is open (MenuController.SetTouchHidden("Index"), as Pets, Shop and Gifts do): the
-- jump button sat on CLAIM at 844x390.
--
-- Phase 2 (ARCHITECTURE_V3.md section 11 + "Phase 2 build contract"): a "Fusions" tile under the rarity groups
-- lists every fused pet the player owns: hybrids (mixed at the Fusion Machine, one of a kind) and Golden / Rainbow
-- copies, each with its look (PetKeys.DefOf: merged hybrid looks, tier finishes), a tier / hybrid badge and its
-- level. Fusions are not part of the group rewards: the rewards box explains how to fuse instead (and opens the
-- Fusion Machine window once the player has one). The detail card shows the tier, the parents of a hybrid, both
-- elements, and the stats at the pet's level x its tier.
--
-- Layout (cloud-styled through CloudUI, like the reference "Pet Index" window):
--   title bar "Pet Index" + red X
--   left    vertical group list: one rarity tab per rarity group with "3/6" progress,
--           (Pitch 2 item 12_index_badge B, no badge) a waiting reward's gold token chip "+800" or a claimed group's
--           grass check in the count's place; an "Elements" button (in the header by the X in the column layout and
--           beside the rail, fixed at the strip's end in the strip layout) that opens the element chart as its own
--           centred window (client/UI/ElementsWindow, Pitch 2 item 12_elements A; Esc and its X return here;
--           Open("Elements") opens the Index with the chart over it). The stacked layout (a window under K.TALL, or a
--           short landscape screen) lays the tabs out by the screen's turn (held-calls hc-index, IDX pick C; the
--           `Rail` attribute on Groups):
--             portrait: the sideways strip over the grid; it snaps to whole tabs under its page dots; also a landscape
--             window whose centre beside the rail would not hold its rows (Fable gate 1 round 1, by measure, H_railHolds:
--             the group's title beside its meter, the amount and its caption clear of Claim, the Fusions line in the row;
--             a short window by its one-line row): 800x600, 900x600, 1024x600 and 480x320 keep the strip as on the base
--             landscape (the docked 1280x720 PC window too): the rail, the 1080p column's tabs standing down the
--             window's left side (K.RAIL_W), scrolled up and down under the kit's wood bar; nothing but the player's
--             scroll, a picked tab (or the group opened on) brought whole into view and a layout switch moves it, never a
--             timer or a data refresh, and it never snaps. Where the tabs overflow, the tab at the rail's foot shows
--             K.RAIL_PEEK of itself and its name down to its baseline and hides K.RAIL_PEEK ("more below": the tabs grow by
--             up to K.RAIL_TAB_GROW for it); a tab brought into view from below moves the rail by whole tabs, so the cut tab
--             at the foot reads the same after it; and a waiting reward whose chip is out of view shows a still gold
--             marker at that edge (RewardUp / RewardDown: the token and an arrow, no tap). Elements stands left of the X
--             (the swap icon alone, or with its word from K.HEAD_WORD_W design px of window); the title keeps its count
--             where it reads whole beside it (by measure). On a short window the Fusions tab's how-to line stands in the
--             reward row where its box holds it, else under the empty Fusions card's title
--   centre  group header with an x/N progress bar, a grid of pet tiles (ViewportFrame of the pet; pets not
--           discovered yet are black silhouettes via ViewportFrame.ImageColor3 = (0, 0, 0) with a "???"
--           caption), and the rewards box ("Rewards:" + the token amount) with a CLAIM button (green when
--           claimable, grey otherwise, "Claimed" when done) -> Remotes.IndexClaim(groupId)
--   right   detail card: big viewport, name or "???", rarity, element badge with "Strong vs / Weak vs",
--           Role, stats and the special attack once discovered (Stormfang also shows its 2D art banner)
--   footer  "Unlocked: x/N" over every pet in the catalog
-- The window is designed in 1080p pixels (readability rule: body 19, captions >= 18, buttons 22+, titles
-- 28-34) under ONE UIScale = min(screen factor, fit); its size adapts between 900x420 and 1240x760 design
-- pixels so phones keep a readable scale, every column scrolls when space is short.
-- Pet viewports are built under a per-frame time budget (only for the shown group), silhouettes never animate,
-- and every viewport runs on CloudUI's one shared update loop. Esc / gamepad B / the X / a click outside closes it.
--
-- Remotes: IndexClaim (out, rate-limited here and validated + rate-limited by the server).
-- Plain Lua 5.1-compatible syntax only. All text goes through Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7a) the reward's Cloud Token coin
local SignKit = require(Shared:WaitForChild("SignKit")) -- (render gate) the header band kept inside the docked window
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local State = require(Client:WaitForChild("State"))

local function safeRequire(name)
	local ok, result = pcall(function()
		return require(Shared:WaitForChild(name, 10))
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn("[IndexController] " .. name .. " is unavailable: " .. tostring(result))
	return nil
end

local PetCatalog = safeRequire("PetCatalog") or { Pets = {}, Get = function() return nil end }
local BattleCatalog = safeRequire("BattleCatalog")

local IndexController = {}
IndexController.Opened = Util.Signal()
IndexController.Closed = Util.Signal()

----------------------------------------------------------------------
-- Tunables (design pixels of a 1080p screen)
----------------------------------------------------------------------
local K = {
	PREF_W = 860, -- Phase 5 (6.6): docked right / a bottom sheet (NeonKit.Dock), 860 x 900 design px (LOOK-ui: the docked
	-- windows' one box, MenuController K.DOCK_BOX; at 820 the 1080p three columns wrapped the group's heading)
	PREF_H = 900,
	MIN_W = 800,
	MIN_H = 380,
	MARGIN = 12, -- screen px kept free around the window
	NARROW = 1100, -- below this design width the side columns get narrower
	SHORT = 560, -- below this design height the compact layout is used (landscape phones)
	GROUP_W = 236,
	GROUP_W_NARROW = 184,
	DETAIL_W = 336,
	DETAIL_W_NARROW = 264,
	GAP = 12,
	TILE_W = 126,
	TILE_H = 154,
	TILE_W_NARROW = 114,
	TILE_H_NARROW = 142,
	TILE_H_SHORT = 132,
	TILE_H_LAND_MIN = 104, -- (fix round B) a landscape phone's tile, fitted to the grid's view, never under this
	-- (fix round B r1) a tile's pet picture: the tile's height less this (the name band, the lip and the margins) ...
	TILE_ART_FOOT = 52,
	-- ... and the element tag's foot under the picture's top, design px at the touch scale 0.8 (a 22 screen px chip 3 px in):
	-- the portrait inside the picture starts low enough that the tag covers at most a third of it
	TAG_FOOT = 31,
	TILE_GAP = 10,
	HEADER_H = 58,
	HEADER_H_SHORT = 48,
	REWARD_H = 96,
	REWARD_H_SHORT = 62,
	FOOTER_H = 46,
	VIEW_H = 180,
	VIEW_H_SHORT = 140,
	-- (hc-indexrail, owner decision 38) the stacked layout's detail card: its share of the window's height (CARD_FRAC, from
	-- 600 design px tall), the gap of its list and of its tags (CARD_GAP), and the least height of its pet picture where it
	-- gives the tags their lines on the short-words rail (VIEW_H_CARD_MIN: H_fitCard)
	CARD_FRAC = 0.34,
	CARD_GAP = 6,
	VIEW_H_CARD_MIN = 72,
	-- (lane hc-small, owner answer Index 1 of 2026-12-17) the least picture a card whose last tag was cut at the old floor
	-- gets on the short-words rail (about 37 screen px at a PC window's 0.85): only those cards go under VIEW_H_CARD_MIN
	VIEW_H_CARD_TIGHT = 44,
	BANNER_H = 128, -- Stormfang's art on its card (the build's height; on the short-words rail no taller than the View's room)
	GROUP_TILE_H = 60, -- 7 rarity groups + the Fusions tile fit a 1080p window without scrolling
	GROUP_TILE_H_SHORT = 56,
	-- portrait screens (a phone held upright): the window may get as narrow as TALL_MIN_W and as tall as TALL_MAX_H
	-- design px, and below TALL design px wide it stacks: a strip of group tiles, the grid, the detail card
	TALL_MIN_W = 420,
	TALL_MAX_H = 1100,
	TALL = 760,
	STRIP_H = 64, -- the group strip of the tall layout (tiles + room for its scroll bar)
	STRIP_TILE_W = 150,
	-- (kit-b U8 review) a tab's name row: the name from TAB_NAME_X to the badge corner (the badge is 28 px centred 8 px in
	-- from the right edge, so the name stops TAB_BADGE_W short of it), sized down from 24 (column) / 20 (strip) to NAME_MIN
	-- until it fits with NAME_SPARE px to spare; the count sits on the bar row under it
	TAB_NAME_X = 12,
	TAB_BADGE_W = 22,
	NAME_MIN = 18,
	NAME_SPARE = 2,
	STRIP_TILE_MIN_W = 134, -- (kit-b U8) the narrowest strip tab: "Uncommon" (96.4 px of FredokaOne at 18) and its badge corner
	-- (U8 review) a tab name's width in px: nil = Theme.MeasureLabel (TextService knows FredokaOne in Roblox); the offline
	-- renderer and the tests put real font metrics here (the mock's TextService is a flat 0.5 em). (text, size, font) -> px
	MEASURE = nil,
	STRIP_PAD_L = 4, -- the strip's left padding and the gap between two tabs
	STRIP_GAP = 6,
	PANEL_INSET_W = 24, -- the Neon panel's content inset (left + right, design px)
	REWARD_ROOMY_W = 480, -- a reward box narrower than this (design px) gets the 150 x 52 CLAIM button
	REWARD_LABEL_W = 112, -- "Rewards:" (Heading 22) and its gap
	REWARD_AMOUNT_W = 148, -- the widest amount (the Secret group's "<coin> 10,000" in Display 30; LOOK-ui: measured 144)
	REWARD_SUB_MIN_W = 150, -- narrower than this, the line under the amount is left out (no 4-line wrap)
	-- (Pitch 2 F0 A, look review major 5) the group's name on one line: the room the header's progress keeps (its blocks
	-- and the "2/6" count), and the name's sizes tried from the biggest
	HEADER_PROGRESS_MIN = 120,
	-- (look review of finish pass A, major 7: on a phone the 0.8 window drew the strip's tabs, Elements and Claim 42 px
	-- tall) a touch screen's thumb target, design px: 44.8 screen px at the docked window's 0.8
	TOUCH_H = 56,
	HEADER_TITLE_SIZES = { 24, 22, 20, 18 },
	HEADER_BLOCK = 18, -- (fix round B) the group meter's square boxes, design px ...
	HEADER_BLOCK_MIN = 10, -- ... never under this (the Bar weight's 2 px edge leaves a 6 px face: still a box, not a pip)
	-- (hc-indexrail fix round 1 after the Fable gate) ... and never where the kit would draw them as pips: SignKit.FitBlocks
	-- drops a box's edge where its face is under this many screen px (the kit's MIN_FACE; H_boxesHold)
	HEADER_FACE_MIN = 4,
	HEADER_COUNT_W = 58, -- the "2/6" count's box at the meter's right end
	ELEMENTS_STRIP_W = 132,
	ELEMENTS_BTN_H = 52,
	ELEMENTS_BTN_H_SHORT = 44,
	-- (Pitch 2 item 12_index_badge B) the column layout's Elements plank in the header: HEAD_PLANK_W x HEAD_PLANK_H (a
	-- touch screen's HEAD_PLANK_TOUCH_H), its right end HEAD_PLANK_R px in from the window's right (10 px left of the X,
	-- CloudUI's Signboard close: 44 px, 16 px in), its middle on the X's (HEAD_PLANK_Y)
	-- (look review r0: at 40 tall on the 54 px band its edge and hard shadow hung ~5 px under the navy onto the body) 36,
	-- its middle at 31: the plank, its 5 px edge and its 5 px shadow all on the band
	HEAD_PLANK_W = 150,
	HEAD_PLANK_H = 36,
	HEAD_PLANK_TOUCH_H = 44,
	HEAD_PLANK_R = 70,
	HEAD_PLANK_Y = 31,
	-- (held-calls hc-index, IDX: the owner's pick C) on a landscape screen the stacked window's rarity tabs stand as a rail
	-- down its left side: the 1080p column's own tabs (RAIL_W less RAIL_PAD_L and RAIL_PAD_R wide: 144), scrolled up and
	-- down under the kit's wood bar (the right padding keeps the tabs' boxes clear of its 8 px lane), RAIL_TAB_GAP between
	-- two tabs' boxes (the column's 6, never under the drawn edge SignKit.Sizes.Edge, so two edges lie on each other as one
	-- line), RAIL_PAD_T over the first (never under the edge either: the list's clip would cut it) and RAIL_GAP to the centre
	RAIL_W = 160,
	RAIL_PAD_L = 4,
	RAIL_PAD_R = 12,
	RAIL_PAD_T = 6,
	RAIL_PAD_B = 6,
	RAIL_TAB_GAP = 6,
	RAIL_GAP = 8,
	-- (hc-index, Gemini's fix 2: the "more below" cue) where the tabs overflow the rail and it stands at its top, the tab
	-- that crosses its foot shows RAIL_PEEK design px of itself and hides as much (12 screen px at the phone's 0.8): the
	-- tabs grow by up to RAIL_TAB_GROW for it (H_railTabH). (design read, Opus stand-in for Fable, owner decision 16: the
	-- 15 / 15 cut sliced "Legendary" across its letters at 667x375 and 812x375) the cut tab also shows its name down to its
	-- baseline, RAIL_NAME_FOOT (the name's box from y 2 at the rail's 20 px: buildGroupTile, H_placeRow); with that rule
	-- 12 left rails 207 to 214 design px tall without an answer, 15 holds one on every rail from 161 up (the smallest
	-- phone's is 202)
	RAIL_PEEK = 15,
	RAIL_NAME_FOOT = 22,
	RAIL_TAB_GROW = 15,
	-- (hc-index) under the rail Elements stands in the header left of the X: on touch a K.TOUCH_H block (the swap icon
	-- alone, K.TOUCH_H wide, or with its word K.HEAD_PLANK_W wide), off touch the 1080p plank; the word from a window
	-- HEAD_WORD_W design px wide (H_fitHead: the header's room by measure). (hc-indexrail, decision 38) a short window's
	-- rule only: a window that is not short has the word wherever the plank fits beside the title, by measure
	HEAD_WORD_W = 640,
	-- (hc-indexrail fix round 1) the X as CloudUI's Signboard builds it (SIGN_CLOSE, 44 design px): H_fitHead puts it back
	-- to this size whenever it is larger than the window's scale needs, so NeonKit.CloseBlock grows it for the scale the
	-- window has now (the kit only grows it, H_fitHead)
	CLOSE = 44,
	-- (hc-index) a short window's reward row beside the rail: a centre under CLAIM_SLIM_UNDER design px wide (568x320: 257)
	-- gets the narrow Claim, CLAIM_W_SLIM wide, and the amount at 24 in place of 30 (H_fitClaimRow)
	CLAIM_W_SLIM = 112,
	CLAIM_SLIM_UNDER = 290,
	-- (hc-index, Fable gate 1 round 1) the rail stands only where the centre beside it holds its rows, by measure
	-- (H_railHolds): CLAIM_CLEAR screen px between the reward's ink (the widest amount, its caption) and Claim; CLAIM_W_MIN
	-- the narrowest Claim of a window that is not short (relayout's narrow centre, H_rowNums); REWARD_SUB_H the box of the
	-- line under the amount (two lines at its 18)
	CLAIM_CLEAR = 6,
	CLAIM_W_MIN = 132,
	REWARD_SUB_H = 44,
	-- (hc-index, Gemini's fix 1) the off-screen reward marker: MARK_W x MARK_H, the tab chip's gold block with the token and
	-- an arrow (18 each: the 9-cell icons on whole px), pinned 2 px inside the rail's top or foot while a waiting reward's
	-- chip is out of view; a still picture that takes no tap. (fix round) MARK_W x MARK_H is the block at a scale of 1 and
	-- its floor: the icons' cells are whole screen px (18 screen px under a phone's 0.8 too), so there the block grows to
	-- hold them as they draw (H_placeMarks)
	MARK_W = 44,
	MARK_H = 26,
	SNAP_DELAY = 0.25, -- (12_index_badge B) seconds after the strip stops moving before it settles on whole tabs
	-- (12_index_badge B, look review r0: the dots sat in the tabs' hard shadow, tan on cream, and read as a shadow line) the
	-- strip's page dots DOT_W x DOT_H, DOT_GAP px of clear stone under the tabs' drawn foot (TAB_DRAWN: a tab's outer edge
	-- and its hard shadow under its box) and over the centre, which steps down for them where it must
	DOT_W = 16,
	DOT_H = 3,
	DOT_GAP = 4,
	TAB_DRAWN = SignKit.Sizes.Edge + Theme.Finish.Card,
	-- pet viewports are attached under a per-frame TIME budget: the first of a frame always, more only while the
	-- frame has spent < TILE_BUDGET s and at most TILES_MAX (a first-time High sculpt of ~350 parts costs tens of
	-- ms, a cached clone a few: a fixed count hitched on fresh clients)
	TILE_BUDGET = 0.004,
	TILES_MAX = 3,
	TILE_LIP = 6, -- (kit-b U8) px of a pet tile's rarity lip (the Pets cards' CARD_LIP)
	CLAIM_GAP = 0.6, -- seconds between two IndexClaim sends
	CLAIM_TIMEOUT = 5, -- seconds the CLAIM button waits for the server before it resets
	BACK_ACTION = "NimbusIndexBack",
	DISPLAY_ORDER = 21, -- above NimbusMenu (20): on small screens the window may cover the menu column
}
IndexController.Metrics = K

local Colors = Theme.Colors
-- (kit-b U8) the Signboard palette: brown ink on stone and in the wells, wood edges
local SIGN = Theme.Sign
local INK = SIGN.Text
local MUTED = SIGN.TextMuted
local GOLD = SIGN.Gold
local SILHOUETTE = Color3.new(0, 0, 0)
local ROLE_COLORS = { Economy = Color3.fromRGB(96, 196, 108), Combat = Color3.fromRGB(228, 104, 96) }
-- (kit-b U7b) the window's marks are PixelIcons, not emoji (the title says "Pet Index" in words: the menu tile has the book)
local ICON = { Check = "check", Star = "star", Arrow = "play", Swap = "swap", Sparkle = "sparkle" }

----------------------------------------------------------------------
-- Module state
----------------------------------------------------------------------
local initialized = false
local LocalPlayer = nil
local U = {} -- UI references
local S = {
	Built = false,
	Open = false,
	Token = 0, -- bumps on every open / close (cancels stale delays)
	GroupId = nil, -- selected group
	PetId = nil, -- selected pet
	Groups = {}, -- PetCatalog.IndexGroups() result
	GroupById = {},
	GroupTiles = {}, -- groupId -> tile widgets
	Tiles = {}, -- petId -> tile widgets of the shown group
	TileOrder = {},
	Filling = false,
	DetailKey = nil, -- "<petId>|<discovered>" of the detail viewport
	DetailViewport = nil,
	DetailPills = {},
	PillKey = nil,
	Narrow = false,
	ClaimPending = nil, -- groupId while a claim waits for the server
	ClaimToken = 0,
	LastClaim = 0,
	BackBound = false,
	ElementsShown = false,
	StatMax = nil,
	FusionTile = nil, -- the "Fusions" group tile
	FusionSig = nil, -- the fusion keys shown in the grid (rebuilt when they change)
}
local FUSIONS = "Fusions" -- the Fusions tab's group id
-- the Fusions tab's how-to line in the reward row, by the player's home (renderRewards; the rail's floor measures each)
local FUSION_LINE = {
	Machine = "Fuse 3 copies into Golden (x1.5), 3 Golden into Rainbow (x2.5), or mix two pets into a hybrid!",
	Build = "Build the Fusion Machine at home for Golden, Rainbow and hybrid pets!",
	Prestige = "Reach Prestige 1 at home to unlock the Fusion Machine!",
}
-- (hc-indexrail, owner decision 26 C "Short words") the same lines in short words, for a rail whose built row does not hold
-- (H_railHolds' brief form): '(x1.5)', '(x2.5)' and 'hybrid' are left out; the set lines are H_subText's brief form
local FUSION_SHORT = {
	Machine = "Fuse 3 copies for Golden, 3 Golden for Rainbow, or mix two pets!",
	Build = "Build the Fusion Machine at home!",
	Prestige = "Reach Prestige 1 at home to unlock fusing!",
}
local warned = {}
local claimRemote = nil

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function warnOnce(key, err)
	if not warned[key] then
		warned[key] = true
		warn("[IndexController] " .. tostring(key) .. ": " .. tostring(err))
	end
end

local function safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warnOnce(key, err)
	end
	return ok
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

-- Theme-styled TextLabel. kit-b U6: every Index text sits on the window or a card, so it reads by contrast and has no
-- outline (was a 0.25 classic stroke under a 1.5 px glyph outline).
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

-- radius: a Theme.Radius token ("S", "M"; kit-b U6), "M" by default
local function corner(parent, radius)
	return Theme.Corner(parent, radius or "M")
end

local function stroke(parent, color, thickness, transparency)
	return Theme.Stroke(parent, color or SIGN.Wood, thickness or 3, transparency or 0)
end

-- (kit-b U8) a square edge with mitred corners (kit B has no rounded blocks)
local function edge(parent, color, thickness)
	local s = stroke(parent, color, thickness, 0)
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

local function tween(inst, seconds, goal, style, direction)
	return Util.Tween(inst, seconds, goal, style, direction)
end

-- (kit-b U8) a sunk stone well (the pitch's .wl): flat, its own darker edge
local function inset(parent, name, props)
	local p = props or {}
	p.BackgroundColor3 = SIGN.Well
	p.BackgroundTransparency = 0
	local frame = makeFrame(parent, name, p)
	edge(frame, SIGN.WellEdge, 2)
	return frame
end

-- a small square tag (the pitch's .chp): the colour, the ink that reads on it, a wood edge (a mid-tone that no ink reads
-- 4.5:1 on is lightened until brown does)
local function signPill(text, color, parent)
	for _ = 1, 6 do
		if Theme.Contrast(Theme.TextOn(color), color) >= 4.6 then
			break
		end
		color = Theme.Lighten(color, 0.08)
	end
	local pill = Theme.Label(tostring(text or ""), "Heading", {
		Size = 18,
		Color = Theme.TextOn(color),
		Props = {
			Name = "Pill",
			BackgroundTransparency = 0,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
		},
	})
	edge(pill, SIGN.Wood, 2)
	pad(pill, 9, 0, 9, 0)
	Util.Create("UISizeConstraint", { MinSize = Vector2.new(34, 28), Parent = pill })
	pill.Parent = parent
	return pill
end

local function rarityColor(rarityId)
	return CloudUI.RarityColor(rarityId)
end

-- A rarity colour that still reads as a colour on dark panels (the Secret rarity is near-black).
local function rarityAccent(rarityId)
	local color = rarityColor(rarityId)
	if rarityId == "Secret" then
		return Color3.fromRGB(150, 110, 232)
	end
	return color
end

-- (Pitch 2 F0, one number style) the reward and the stat values read in Theme.Short ("50", "1.25K")
local function commas(n)
	return Theme.Short(tonumber(n) or 0)
end

-- (LOOK-ui, kitb-look1) a group's block bar: a block per pet up to 12, ten blocks (tenths) past that
local function H_blockCount(total)
	total = math.floor(tonumber(total) or 0)
	return total > 12 and 10 or math.max(1, total)
end

-- lights `found` of `total` on a block bar (a block per pet, or the tenths; any found pet lights one at least)
local function H_fillBlocks(row, found, total)
	local n = row:GetAttribute("Count") or 1
	local k = (total or 0) > 0 and math.floor(found / total * n) or 0
	if found > 0 then
		k = math.max(1, k)
	end
	SignKit.FillBlocks(row, k)
end

----------------------------------------------------------------------
-- Data helpers
----------------------------------------------------------------------
local function loadGroups()
	local groups = {}
	if type(PetCatalog.IndexGroups) == "function" then
		local ok, result = pcall(PetCatalog.IndexGroups)
		if ok and type(result) == "table" then
			groups = result
		end
	end
	if #groups == 0 then
		-- older catalog: one group per rarity from the pet list
		local byRarity = {}
		for _, def in ipairs(PetCatalog.Pets or {}) do
			local id = def.Rarity
			if type(id) == "string" then
				if not byRarity[id] then
					local rewards = Config.Index and Config.Index.Rewards or {}
					byRarity[id] = { Id = id, Rarity = id, Pets = {}, Reward = rewards[id] or { Tokens = 0 } }
				end
				table.insert(byRarity[id].Pets, def)
			end
		end
		for _, r in ipairs(Config.Rarities) do
			if byRarity[r.Id] then
				table.insert(groups, byRarity[r.Id])
			end
		end
	end
	local clean = {}
	for _, group in ipairs(groups) do
		if type(group) == "table" and type(group.Id) == "string" and type(group.Pets) == "table" and #group.Pets > 0 then
			table.insert(clean, group)
		end
	end
	S.Groups = clean
	S.GroupById = {}
	for _, group in ipairs(clean) do
		S.GroupById[group.Id] = group
	end
end

local function totalPets()
	if type(PetCatalog.TotalCount) == "function" then
		local ok, n = pcall(PetCatalog.TotalCount)
		if ok and type(n) == "number" then
			return n
		end
	end
	return #(PetCatalog.Pets or {})
end

local function unlockedCount()
	local n = 0
	for _, def in ipairs(PetCatalog.Pets or {}) do
		if State.IsDiscovered(def.Id) then
			n = n + 1
		end
	end
	return n
end

-- found, total, complete, claimed, claimable
local function groupStatus(group)
	local found = 0
	for _, def in ipairs(group.Pets) do
		if State.IsDiscovered(def.Id) then
			found = found + 1
		end
	end
	local total = #group.Pets
	local complete = total > 0 and found >= total
	local claimed = State.IsClaimed(group.Id)
	return found, total, complete, claimed, complete and not claimed
end

local function rewardTokens(group)
	local reward = group and group.Reward
	if type(reward) ~= "table" then
		local rewards = Config.Index and Config.Index.Rewards
		reward = rewards and group and rewards[group.Id]
	end
	if type(reward) == "table" and type(reward.Tokens) == "number" then
		return reward.Tokens
	end
	return 0
end

-- Element ids of a pet (v3 section 11), filtered by Config.Elements; empty while the catalog has none.
local function elementsOf(def)
	local info = Config.Elements and Config.Elements.Info
	if type(def) ~= "table" or type(info) ~= "table" then
		return {}
	end
	local raw = nil
	if type(PetCatalog.ElementsOf) == "function" then
		local ok, result = pcall(PetCatalog.ElementsOf, def)
		if ok then
			raw = result
		end
	end
	if raw == nil and type(PetCatalog.GetElements) == "function" then
		local ok, result = pcall(PetCatalog.GetElements, def.Id)
		if ok then
			raw = result
		end
	end
	if raw == nil then
		raw = def.Elements or def.Element
	end
	if type(raw) == "string" then
		raw = { raw }
	end
	local out, seen = {}, {}
	if type(raw) == "table" then
		for _, e in ipairs(raw) do
			if type(e) == "string" and info[e] and not seen[e] then
				seen[e] = true
				table.insert(out, e)
			end
		end
	end
	return out
end

local function elementColor(element)
	local info = Config.Elements and Config.Elements.Info and Config.Elements.Info[element]
	return info and info.Color or Colors.PanelLight
end

-- "Strong vs Flame  /  Weak vs Storm" for one element.
local function matchupText(element)
	local strongMap = Config.Elements and Config.Elements.Strong
	if type(strongMap) ~= "table" then
		return ""
	end
	local strong = {}
	for _, e in ipairs(strongMap[element] or {}) do
		table.insert(strong, e)
	end
	local weak = {}
	for attacker, list in pairs(strongMap) do
		for _, e in ipairs(list) do
			if e == element then
				table.insert(weak, attacker)
			end
		end
	end
	table.sort(weak)
	local parts = {}
	if #strong > 0 then
		table.insert(parts, "Strong vs " .. table.concat(strong, ", "))
	end
	if #weak > 0 then
		table.insert(parts, "Weak vs " .. table.concat(weak, ", "))
	end
	return table.concat(parts, "   " .. "/" .. "   ")
end

-- Power and Health are battle numbers (BattleCatalog.BattleStatsOf, so one window never shows two answers); Coins and Speed
-- stay the garden's. Writes into `stats`, a fresh table from PetCatalog.GetStats / StatsOf.
local function withBattleStats(stats, subject, level)
	if type(stats) == "table" and BattleCatalog and type(BattleCatalog.BattleStatsOf) == "function" then
		local ok, battle = pcall(BattleCatalog.BattleStatsOf, subject, level)
		if ok and type(battle) == "table" then
			stats.Power, stats.Health = battle.Power, battle.Health
		end
	end
	return stats
end

-- The highest shown stat of the catalog per key at level 1 (bar lengths are relative to it).
local function statMax()
	if S.StatMax then
		return S.StatMax
	end
	local out = {}
	local keys = PetCatalog.StatOrder or { "Income", "Power", "Health", "Speed" }
	for _, key in ipairs(keys) do
		out[key] = 1
	end
	if type(PetCatalog.GetStats) == "function" then
		for _, def in ipairs(PetCatalog.Pets or {}) do
			local ok, stats = pcall(PetCatalog.GetStats, def.Id, 1)
			if ok and type(stats) == "table" then
				withBattleStats(stats, def.Id, 1)
				for _, key in ipairs(keys) do
					local v = stats[key]
					if type(v) == "number" and v > out[key] then
						out[key] = v
					end
				end
			end
		end
	end
	S.StatMax = out
	return out
end

-- Where a pet can be found ("Cloud Roulette, Storm Roulette"), or nil.
local function sourcesText(def)
	if type(PetCatalog.PossiblePets) ~= "function" then
		return nil
	end
	local names = {}
	for _, roulette in ipairs(Config.Roulettes or {}) do
		local ok, list = pcall(PetCatalog.PossiblePets, roulette.Id)
		if ok and type(list) == "table" then
			for _, entry in ipairs(list) do
				if entry == def or (type(entry) == "table" and entry.Id == def.Id) then
					table.insert(names, roulette.DisplayName or roulette.Id)
					break
				end
			end
		end
	end
	if #names == 0 then
		return nil
	end
	return table.concat(names, ", ")
end

local function getClaimRemote()
	if claimRemote then
		return claimRemote
	end
	local ok, remote = pcall(Remotes.Get, "IndexClaim")
	if ok and remote then
		claimRemote = remote
	end
	return claimRemote
end

----------------------------------------------------------------------
-- Phase 2: fused pets (pet copy keys, shared/PetKeys through State)
----------------------------------------------------------------------
local FUSION_COLOR = Color3.fromRGB(150, 110, 232)
local TIER_COLORS = { Golden = Color3.fromRGB(246, 196, 64), Rainbow = Color3.fromRGB(226, 110, 214) }
local TIER_RANK = { Normal = 1, Golden = 2, Rainbow = 3 }

-- a catalog def, or the def of a pet copy key ("cat@Golden", "hyb:<uid>": tier finish / merged hybrid look)
local function defOf(id)
	if type(id) ~= "string" then
		return nil
	end
	local def = PetCatalog.Get(id)
	if def then
		return def
	end
	if type(State.DefOf) == "function" then
		local ok, derived = pcall(State.DefOf, id)
		if ok and type(derived) == "table" then
			return derived
		end
	end
	return nil
end

local function isHybridKey(key, def)
	if type(def) == "table" and def.IsHybrid == true then
		return true
	end
	return type(key) == "string" and key:sub(1, 4) == "hyb:"
end

local function tierOfKey(key, def)
	local t = type(def) == "table" and def.Tier or nil
	if t == "Golden" or t == "Rainbow" then
		return t
	end
	local suffix = type(key) == "string" and key:match("@(%a+)$") or nil
	if suffix == "Golden" or suffix == "Rainbow" then
		return suffix
	end
	return "Normal"
end

local function rarityRank(rarityId)
	for _, r in ipairs(Config.Rarities) do
		if r.Id == rarityId then
			return r.Order or 0
		end
	end
	return 0
end

-- the player's fused pets: hybrids first, then Rainbow and Golden copies, rarest first
local function fusionKeys()
	local keys = {}
	if type(State.Keys) == "function" then
		local ok, list = pcall(State.Keys)
		if ok and type(list) == "table" then
			keys = list
		end
	end
	local out, info = {}, {}
	for i, key in ipairs(keys) do
		if type(key) == "string" and not info[key] and (isHybridKey(key) or key:find("@", 1, true)) and State.OwnedCount(key) > 0 then
			local def = defOf(key)
			if def then
				info[key] = {
					Hybrid = isHybridKey(key, def) and 1 or 0,
					Tier = TIER_RANK[tierOfKey(key, def)] or 1,
					Rarity = rarityRank(def.Rarity),
					Index = i,
				}
				out[#out + 1] = key
			end
		end
	end
	table.sort(out, function(a, b)
		local x, y = info[a], info[b]
		if x.Hybrid ~= y.Hybrid then
			return x.Hybrid > y.Hybrid
		end
		if x.Tier ~= y.Tier then
			return x.Tier > y.Tier
		end
		if x.Rarity ~= y.Rarity then
			return x.Rarity > y.Rarity
		end
		return x.Index < y.Index
	end)
	return out
end

-- the defs of the player's fused pets (Id = the copy key) and a signature of the set (the grid is rebuilt when a
-- fusion adds or removes one while the Fusions tab is shown)
local function fusionDefs()
	local defs, ids = {}, {}
	for _, key in ipairs(fusionKeys()) do
		local def = defOf(key)
		if type(def) == "table" and type(def.Id) == "string" then
			defs[#defs + 1] = def
			ids[#ids + 1] = def.Id
		end
	end
	return defs, table.concat(ids, ",")
end

local function petLevelOf(key)
	if type(State.PetLevel) == "function" then
		local ok, level = pcall(State.PetLevel, key)
		if ok and type(level) == "number" then
			return math.max(1, math.floor(level))
		end
	end
	return 1
end

local function homeOf()
	if type(State.Home) == "function" then
		local ok, home = pcall(State.Home)
		if ok and type(home) == "table" then
			return home
		end
	end
	return { Prestige = 0, Stations = {} }
end

-- opens the Fusion Machine window (FusionController, loaded on demand: no require cycle at load time)
local function openFusionMachine()
	local module = script.Parent:FindFirstChild("FusionController")
	if not module then
		return
	end
	local ok, fusion = pcall(require, module)
	if ok and type(fusion) == "table" and type(fusion.Open) == "function" then
		IndexController.Close()
		pcall(fusion.Open, nil)
	end
end

-- true once the player owns the Fusion Machine station
local function hasFusionMachine()
	local home = homeOf()
	local stations = type(home.Stations) == "table" and home.Stations or {}
	return (tonumber(stations.FusionMachine) or 0) >= 1
end

-- the Home window (MenuController, required at click time: both modules are loaded by then, so no cycle)
local function openHomeWindow()
	local module = script.Parent:FindFirstChild("MenuController")
	if not module then
		return
	end
	local ok, menu = pcall(require, module)
	if ok and type(menu) == "table" and type(menu.Open) == "function" then
		IndexController.Close()
		pcall(menu.Open, "Home", {})
	end
end

----------------------------------------------------------------------
-- Visual helpers
----------------------------------------------------------------------
-- CloudUI.Pill with a text size that stays >= 14 px at the phone scale (0.8).
-- (kit-b U8) the kit B tag (was CloudUI.Pill's neon pill); 18 px
local function readablePill(text, kind, parent)
	return signPill(text, typeof(kind) == "Color3" and kind or SIGN.Stone, parent)
end

-- Small element chip with the element's drawn icon and its name (kit-b U8: CloudUI.ElementChip, the Pets cards' chip
-- with the name after the icon; was a rounded glossy pill).
local function elementPill(parent, element, textSize, layoutOrder)
	local chip = CloudUI.ElementChip(parent, element, (textSize or 17) + 9, {
		Label = element,
		TextSize = textSize or 17,
		Role = "Heading", -- (mixed case: "Celestial" fits a narrow tile at 18 px)
		Name = "Element_" .. element,
		LayoutOrder = layoutOrder or 0,
		ZIndex = 4,
	})
	if not chip then
		chip = signPill(element, elementColor(element), parent)
		chip.Name = "Element_" .. element
		chip.LayoutOrder = layoutOrder or 0
	end
	return chip
end

-- Confetti squares flying out of `centre` (a UDim2 inside `parent`).
local function burst(parent, color, amount, centre)
	local rng = Random.new()
	for i = 1, amount do
		local size = rng:NextInteger(8, 14)
		local pieceColor = color
		if i % 3 == 0 then
			pieceColor = GOLD
		elseif i % 3 == 1 then
			pieceColor = Theme.Lighten(color, 0.5)
		end
		local piece = makeFrame(parent, "Confetti", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = centre,
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 0,
			BackgroundColor3 = pieceColor,
			Rotation = rng:NextInteger(0, 90),
			ZIndex = 12,
		})
		corner(piece, "S")
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(60, 170)
		local target = UDim2.new(
			centre.X.Scale,
			centre.X.Offset + math.cos(angle) * distance,
			centre.Y.Scale,
			centre.Y.Offset + math.sin(angle) * distance * 0.7 - 20
		)
		local seconds = rng:NextNumber(0.6, 1.1)
		tween(piece, seconds, { Position = target, Rotation = piece.Rotation + rng:NextInteger(-200, 200) })
		tween(piece, seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(piece, seconds + 0.1)
	end
end

----------------------------------------------------------------------
-- Layout (readability rule + fit, keeps clear of the menu column)
----------------------------------------------------------------------
local function guiSize()
	local size = U.Gui and U.Gui.AbsoluteSize or Vector2.new(1280, 720)
	if size.X < 2 or size.Y < 2 then
		return Vector2.new(1280, 720)
	end
	return size
end

local function viewportHeight()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize
	if vp and vp.Y > 2 then
		return vp.Y
	end
	return guiSize().Y
end

local function renderFooter()
	local total = totalPets()
	local unlocked = unlockedCount()
	if U.FooterText then
		U.FooterText.Text = string.format("Unlocked: %d/%d", unlocked, total)
		local n = U.FooterBlocks:GetAttribute("Count") or 10
		SignKit.FillBlocks(U.FooterBlocks, total > 0 and math.floor(unlocked / total * n) or 0)
		-- (playtest 2026-11-28 C45) rounded, not floored (1/35 read "2%"); 100% only once every pet is in
		local pct = total > 0 and math.floor(unlocked / total * 100 + 0.5) or 0
		U.FooterPercent.Text = string.format("%d%%", unlocked < total and math.min(pct, 99) or pct)
	end
	-- the compact layout has no footer: the title carries the count
	if U.Panel then
		if S.Short then
			if S.Rail and S.TitleCount == false then
				U.Panel.SetTitle("Pet Index") -- (hc-index) no room by measure (H_fitHead): each tab has its own count
			elseif S.Tall then
				U.Panel.SetTitle(string.format("Pet Index %d/%d", unlocked, total))
			else
				U.Panel.SetTitle(string.format("Pet Index   Unlocked: %d/%d", unlocked, total))
			end
		else
			U.Panel.SetTitle("Pet Index")
		end
	end
end

local syncHud -- (LOOK-ui, kitb-look1) declared before fitWindow, which calls it (defined with the HUD helpers below)

-- Phase 5 (6.6): the window rule. NeonKit.Dock keeps the holder docked right (landscape) / a bottom sheet (portrait)
-- and returns its design size.
local function fitWindow()
	if not U.Dock then
		-- (lane hc-small, R3, owner answer 2026-12-17) at 1080p the docked window's roof stays under the HUD's strips (their
		-- box foot, StripsFloor, gui px -> screen px), as MenuController's Home and Stats: the three dock in one box
		U.Dock = U.Kit.Dock(U.Holder, U.Fit, K.PREF_W, K.PREF_H, nil, nil, {
			Roof = -SignKit.RoofSeat(), -- (the awning: the Signboard roof's seat over the window's top, 20 design px)
			TopFloor = function()
				local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
				local hud = pg and pg:FindFirstChild("NimbusHud")
				if not (hud and hud:IsA("ScreenGui") and hud.Enabled) then
					return 0
				end
				local v = tonumber(hud:GetAttribute("StripsFloor")) or 0
				local inset = 58
				pcall(function()
					inset = game:GetService("GuiService"):GetGuiInset().Y
				end)
				return v > 0 and v + inset or 0
			end,
		})
	end
	U.Dock.Refresh()
	local r = U.Dock.Rect
	if S.Open and syncHud then
		syncHud() -- (LOOK-ui) the box moved: over the HUD's vitals / strips or clear of them now
	end
	return math.floor(r.designW + 0.5), math.floor(r.designH + 0.5)
end

-- (hc-indexrail fix round 1 after the Fable gate, major: at 1080x810 on touch the Uncommon meter drew six 7 px pips, the
-- look turned down in Pitch 2 fix round B, T1 look leftover 7) whether a meter of `n` boxes `side` design px wide, `gap`
-- apart, keeps its boxes outlined at the layout scale `s`, read as SignKit.FitBlocks lays it: in whole screen px (the gap
-- rounded, the row and each box floored, the edge rounded but never under the row's MinEdge), a box's edge dropped where
-- its face is under K.HEADER_FACE_MIN. A row of K.HEADER_BLOCK_MIN boxes 2 apart is 7 px pips at the touch window's 0.8
-- (its gap rounds up to 2 px); at 0.85 and up it holds as before, so the PC windows and 1080p lay as built
local function H_boxesHold(n, side, gap, s)
	if side < K.HEADER_BLOCK_MIN then
		return false
	end
	s = (s and s > 0) and s or 1
	local row = U.HeaderBlocks
	local edge = (row and row:GetAttribute("EdgePx")) or SignKit.Sizes.Bar.Edge
	local minEdge = (row and row:GetAttribute("MinEdge")) or SignKit.Sizes.Bar.MinEdge
	local e = math.max(minEdge, math.max(1, math.floor(edge * s + 0.5)))
	local g = math.max(1, math.floor(gap * s + 0.5))
	local w = math.floor((math.floor((n * side + (n - 1) * gap) * s + 1e-6) - (n - 1) * g) / n)
	return w - 2 * e >= K.HEADER_FACE_MIN
end

-- the meter's least row, design px, for `n` boxes at the layout scale `s`: the narrower of its two gaps' rows (the kit's
-- 3 and its least, 2, as fitHeader lays it) with the least box from K.HEADER_BLOCK_MIN that keeps its edge (H_boxesHold).
-- Where no box up to K.HEADER_BLOCK holds, the build's least row (fitHeader then falls back to the old fill)
local function H_meterRow(n, s)
	local best
	for _, gap in ipairs({ 2, 3 }) do
		for side = K.HEADER_BLOCK_MIN, K.HEADER_BLOCK do
			if H_boxesHold(n, side, gap, s) then
				best = math.min(best or math.huge, n * side + (n - 1) * gap)
				break
			end
		end
	end
	return best or (n * K.HEADER_BLOCK_MIN + (n - 1) * 2)
end

-- (Pitch 2 F0 A: "one-line titles"; look review of finish pass A, major 5: COMMON PETS wrapped onto two lines at 1920) the
-- group's name on ONE line beside its progress: the biggest of K.HEADER_TITLE_SIZES that leaves the progress
-- K.HEADER_PROGRESS_MIN px of the header (S.HeaderW, design px), or the square meter's least room and its count when
-- that is more (fix round B); the progress takes the rest. (hc-indexrail fix round 1 after the Fable gate) The meter's
-- least room is the least row whose boxes keep their edge at the window's scale (H_meterRow), so the title steps down (or
-- its box narrows) before the boxes turn to pips; the boxes are laid with the kit's gap of 3, else 2, where they hold
local function fitHeader()
	local title = U.GroupTitle
	local track = U.Header and U.Header:FindFirstChild("Progress")
	local w = S.HeaderW
	if not (title and track and w and w > 0) then
		return
	end
	local extra = S.GroupId == FUSIONS and 30 or 0 -- (the sparkle mark before "Fusions")
	title.TextScaled = false
	title.TextWrapped = false
	local sc = SignKit.LayoutScale(title)
	-- (Pitch 2 fix round B, T1 look leftover 7) the count's room (the wider of its measure and the text it really draws,
	-- 10 px clear of the boxes) and the least the square meter needs: the title steps down before the boxes turn to pips
	local blocks, count = U.HeaderBlocks, U.HeaderCount
	local n = blocks and blocks:GetAttribute("Count") or 1
	local countW = K.HEADER_COUNT_W
	local countNeed = nil -- (hc-small) the count's real room, uncapped ("0 fused pets" is wider than HEADER_COUNT_W)
	if count then
		local okC, mc = pcall(Theme.MeasureLabel, count, count.Text, count.TextSize)
		local okB, cb = pcall(function()
			return count.TextBounds.X / ((sc and sc > 0) and sc or 1)
		end)
		local textW = math.max(okC and mc and mc.X or 0, okB and cb or 0)
		countW = math.max(28, math.min(K.HEADER_COUNT_W, math.ceil(textW > 0 and textW or K.HEADER_COUNT_W - 10) + 10))
		countNeed = math.ceil(textW > 0 and textW or K.HEADER_COUNT_W - 10) + 10
	end
	local rest = PixelIcon.RestScale(blocks or title) -- (the scale the kit splits the meter at)
	local meterMin = H_meterRow(n, rest) + countW
	local room = w - 16 - 12 - 14 - math.max(K.HEADER_PROGRESS_MIN, meterMin)
	local size, tw = K.HEADER_TITLE_SIZES[#K.HEADER_TITLE_SIZES], 0
	for _, s in ipairs(K.HEADER_TITLE_SIZES) do
		-- the wider of the measure and the text the label really draws (its TextBounds, in its own px)
		title.TextSize = s
		local ok, m = pcall(Theme.MeasureLabel, title, title.Text, s)
		local okB, tb = pcall(function()
			return title.TextBounds.X / ((sc and sc > 0) and sc or 1)
		end)
		tw = math.max(ok and m and m.X or 0, okB and tb or 0) + extra
		size = s
		if tw <= room then
			break
		end
	end
	title.TextSize = size
	local boxW = math.max(0, math.min(room, math.ceil(tw) + 4))
	-- (lane hc-small, owner answer Index 6 of 2026-12-17) where the title does not fit beside the boxes even at its smallest
	-- size, or the boxes at their least row would meet the count's real ink, the boxes hide and the count ("2/6") stays at
	-- the right end; the title keeps the size the loop reached and takes the room the boxes left (4 px of air before the
	-- count). Wherever the three fit, exactly as before; a resize that makes room shows the boxes again
	local need = math.max(countW, countNeed or countW)
	local hide = blocks ~= nil and (tw > room or (w - (16 + boxW + 12 + 14)) < H_meterRow(n, rest) + need)
	local trackGap = 12 -- (the title's box to the track: the boxes' air)
	if hide then
		-- the boxes gone, the track only holds the count: it starts at the title's box (no 12 px of the boxes' air) and the
		-- title's box may end 4 screen px before the count's text
		trackGap = 0
		local room2 = w - 16 - 14 - (need - 10) - 4 / ((sc and sc > 0) and sc or 1)
		-- the title keeps its size where it fits beside the count; only where the count's real width leaves it less room
		-- than that (Fusions' "0 fused pets" at 1536x864 / 1600x900) does it step down further, as the loop above does
		if tw > room2 then
			for _, s in ipairs(K.HEADER_TITLE_SIZES) do
				if s < size then
					title.TextSize = s
					local ok, m = pcall(Theme.MeasureLabel, title, title.Text, s)
					local okB, tb = pcall(function()
						return title.TextBounds.X / ((sc and sc > 0) and sc or 1)
					end)
					tw = math.max(ok and m and m.X or 0, okB and tb or 0) + extra
					size = s
					if tw <= room2 then
						break
					end
				end
			end
			title.TextSize = size
		end
		boxW = math.max(0, math.min(room2, math.ceil(tw) + 4))
	end
	if blocks and blocks.Visible == hide then
		blocks.Visible = not hide
	end
	title.Size = UDim2.new(0, boxW, 1, 0)
	track.Size = UDim2.new(1, -(16 + boxW + trackGap + 14), 0, 30)
	-- (Pitch 2 fix round B, T1 look leftover 7: on PC the blocks filled the track's width as thin pale pips, on a phone as
	-- flat bars) the meter is outlined SQUARE boxes (the F0 A mock): K.HEADER_BLOCK design px, smaller down to
	-- K.HEADER_BLOCK_MIN when the track is short, from the track's left; the count stays at its right end
	if blocks and not hide then
		local avail = (w - (16 + boxW + 12 + 14)) - need
		-- the kit's Bar gap, 3 px, or its least, 2, when that makes room for the boxes (hc-indexrail fix round 1 after the
		-- Fable gate: boxes that keep their edge at this scale, H_boxesHold; the title's room leaves the meter that much)
		local gap = 3
		local side = math.min(K.HEADER_BLOCK, math.floor((avail - (n - 1) * gap) / n))
		if not H_boxesHold(n, side, gap, rest) then
			gap = 2
			side = math.min(K.HEADER_BLOCK, math.floor((avail - (n - 1) * gap) / n))
		end
		if H_boxesHold(n, side, gap, rest) then
			blocks:SetAttribute("Gap", gap)
			blocks.Size = UDim2.fromOffset(n * side + (n - 1) * gap, side)
		else
			blocks.Size = UDim2.new(1, -K.HEADER_COUNT_W - 6, 0, 18) -- (no room for boxes: the old fill)
		end
	end
end

-- (Pitch 2 item 12_index_badge B) a tab's bar row: the blocks and, in the count's place, the count, the waiting
-- reward's gold token chip or the claimed check. The chip and the check stand under the name row (S.TabH the tab's
-- height); the column's blocks give the chip its room, the strip's narrow tab drops them for it (the mock)
local function H_placeRow(tile)
	if not (tile and tile.Reward and tile.Claimed) then
		return
	end
	local tall = S.Tall == true
	local tabH = S.TabH or K.GROUP_TILE_H
	-- the name's drawn text ends 2 px over its box's foot (its box is 4 px taller than the text, from y 2)
	local nameBottom = 2 + 2 + (tall and 20 or 24)
	local h = math.max(16, math.min(24, tabH - 6 - nameBottom - 1))
	local size = math.max(16, math.min(19, h - 4))
	tile.Reward.TextSize = size
	local okM, m = pcall(function()
		return K.MEASURE and K.MEASURE(tile.Reward.Text, size, tile.Reward.Font) or Theme.MeasureLabel(tile.Reward, tile.Reward.Text, size).X
	end)
	local w = math.ceil(okM and tonumber(m) or (#tile.Reward.Text * size * 0.6)) + 18 + 4 + 14 -- the text, the token, its gap, the sides
	tile.Reward.Size = UDim2.fromOffset(w, h)
	tile.Reward.AnchorPoint = tall and Vector2.new(0, 1) or Vector2.new(1, 1)
	tile.Reward.Position = tall and UDim2.new(0, K.TAB_NAME_X, 1, -6) or UDim2.new(1, -8, 1, -6)
	tile.Claimed.Size = UDim2.fromOffset(h, h)
	local mark = tile.ClaimedMark
	if mark then
		mark.Position = UDim2.fromOffset(math.floor((h - 18) / 2), math.max(0, math.floor((h - 3 - 18) / 2)))
	end
	local track = tile.Blocks
	if track then
		local state = tile.State or "Count"
		track.Visible = not (tall and state == "Reward")
		local off = (state == "Reward" and (w + 28)) or (state == "Claimed" and (h + 28)) or 80
		track.Size = UDim2.new(1, -off, 0, 12)
	end
end

-- (12_index_badge B) the strip's page dots (a dot per strip-full of tabs, the one in view dark) and the snap: a swipe
-- that stops between two tabs settles on whole tabs (the strip's edge never cuts one at rest)
local function H_tabCount()
	local n = 0
	for _ in pairs(S.GroupTiles) do
		n = n + 1
	end
	return n + (S.FusionTile and 1 or 0)
end

-- (playtest 2026-11-28 C41) the strip canvas's units per design px: the window's resting scale (0.8 on a 360 px phone)
-- when the canvas counts screen px (its window size matches its screen size), else 1; the tab pitch is in design px, so
-- the snap, the dots and the reveal landed between tabs under a 0.8 window. Never the pop-in scale: it runs only while
-- the window opens, and a position outlives it. (hc-index) The rail reads the same rule on its own axis, `axis` "Y": the
-- rail's 8 px bar may narrow its window's width by 5%, past the 0.98 test, but never its height. One unit for the rail's
-- clamp, its reveal and the reward marker's "whole in view"
local function H_stripUnit(axis)
	local list = U.GroupList
	local unit = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	local okW, win = pcall(function()
		return list.AbsoluteWindowSize
	end)
	local y = axis == "Y"
	local winD = okW and typeof(win) == "Vector2" and (y and win.Y or win.X) or 0
	local size = y and list.AbsoluteSize.Y or list.AbsoluteSize.X
	if winD > 0 and size > 0 and winD / size < 0.98 then
		unit = 1
	end
	return unit
end

local refreshAll, selectGroup, selectPet, renderDetail, showElements, revealGroupTile, H_paintTab, syncTouch, renderRewards

-- (hc-index) the rail's numbers in design px: its view's height (the window's height less the panel's and Main's insets:
-- the rects' own, never a mid-tween AbsoluteSize), a tab's height (S.TabH), the content's extent (top padding, the tabs
-- and their gaps, bottom padding) and the canvas's furthest Y; nil off the rail
local function H_railGeom()
	if not (S.Rail and S.RailViewH) then
		return nil
	end
	local n = H_tabCount()
	local h = S.TabH or K.TOUCH_H
	local content = K.RAIL_PAD_T + n * h + math.max(0, n - 1) * K.RAIL_TAB_GAP + K.RAIL_PAD_B
	return { View = S.RailViewH, TabH = h, N = n, Content = content, MaxY = math.max(0, content - S.RailViewH) }
end

-- (hc-index) a rail tab's height, design px, the one value S.TabH, revealGroupTile and the clamp read: its base, the
-- 1080p column's tab (on touch K.TOUCH_H; off touch K.GROUP_TILE_H_SHORT on a short window, else K.GROUP_TILE_H), and
-- where the tabs overflow the rail (S.RailViewH) the "more below" cue (Gemini's fix 2): the smallest whole height, from
-- the base up by at most K.RAIL_TAB_GROW, at which the tab that crosses the rail's foot shows K.RAIL_PEEK of itself and
-- its name down to its baseline (K.RAIL_NAME_FOOT, design read), and hides K.RAIL_PEEK. Gap and padding are no levers
-- (each tab's edge would lie on its neighbour's rarity lip); never under the base, so never under K.TOUCH_H on touch
local function H_railTabH()
	local base = S.Short and K.GROUP_TILE_H_SHORT or K.GROUP_TILE_H
	if UserInputService.TouchEnabled then
		base = K.TOUCH_H
	end
	local view, n = S.RailViewH, H_tabCount()
	local pad, gap = K.RAIL_PAD_T, K.RAIL_TAB_GAP
	if not (view and view > 0) or pad + n * base + math.max(0, n - 1) * gap + K.RAIL_PAD_B <= view + 0.5 then
		return base -- (nothing to scroll: 1280x720)
	end
	for tabH = base, base + K.RAIL_TAB_GROW do
		for i = 0, n - 1 do
			local top = pad + i * (tabH + gap)
			if top < view and top + tabH > view then
				if view - top >= math.max(K.RAIL_PEEK, K.RAIL_NAME_FOOT) and top + tabH - view >= K.RAIL_PEEK then
					return tabH
				end
				break
			end
		end
	end
	return base
end

-- (hc-index) a one-line text's width in px at `size`: K.MEASURE (real font metrics: the offline renderer and the checks)
-- or Theme.MeasureLabel (TextService; it capitalises a caps role's text itself). `caps`: the label's role draws capitals
local function H_measure(label, text, size, caps)
	local ok, w = pcall(function()
		if K.MEASURE then
			return K.MEASURE(caps and Theme.Caps(text) or text, size, label.Font)
		end
		return Theme.MeasureLabel(label, text, size).X
	end)
	return (ok and tonumber(w)) or (#tostring(text) * size * 0.6)
end

-- (hc-index, 5b.2 "the off-screen reward marker") while the rail stands and its tabs overflow, a tab whose reward waits
-- (row state Reward) and whose gold chip is not wholly in the rail's view shows the marker at that edge: RewardUp for one
-- above, RewardDown for one below, both at once if need be; gone once the chip is whole in view, the reward is claimed
-- or the rail is left. In the canvas's own unit (H_stripUnit("Y")); repainted from the list's CanvasPosition signal,
-- refreshGroupTiles and relayout (no per-frame loop)
local function H_paintMarkers()
	local up, down = U.RewardUp, U.RewardDown
	if not (up and down) then
		return
	end
	local showUp, showDown = false, false
	local g = H_railGeom()
	if g and g.Content > g.View + 0.5 and U.GroupList then
		local y = U.GroupList.CanvasPosition.Y / H_stripUnit("Y")
		for i, group in ipairs(S.Groups) do
			local tile = S.GroupTiles[group.Id]
			if tile and tile.State == "Reward" and tile.Reward then
				-- the chip hangs 6 above its tab's foot (H_placeRow)
				local foot = K.RAIL_PAD_T + (i - 1) * (g.TabH + K.RAIL_TAB_GAP) + g.TabH - 6
				local top = foot - tile.Reward.Size.Y.Offset
				if top < y - 0.01 then
					showUp = true
				elseif foot > y + g.View + 0.01 then
					showDown = true
				end
			end
		end
	end
	up.Visible, down.Visible = showUp, showDown
end

-- (hc-index fix round, the Opus pre-read's finding 2) the marker's two icons placed by their drawn cells. PixelIcon draws an
-- 18 px icon's cells on whole screen px (2 px cells from a 0.75 window up), so under a phone's 0.8 window each icon draws
-- 18 screen px (22.5 design px), the token one cell more of hard shadow; placed by their 18 px boxes the coin ran into the
-- arrow and over the block's top and its lip. In screen px now: 3 px from the block's sides to the cells, one cell between
-- the token's cells (its shadow too) and the arrow's, both centred on the face above the lip with 1 px or more over and
-- under the taller; the block is K.MARK_W x K.MARK_H or more (at a scale of 1 exactly that), on whole screen px. From
-- relayout, once the window's scale is set (the cells are read after PixelIcon.Fit, so the kit's own rounding counts)
local function H_placeMarks()
	for _, mark in ipairs({ U.RewardUp, U.RewardDown }) do
		local icons = mark and U.MarkIcons and U.MarkIcons[mark]
		local token, arrow = icons and icons[1], icons and icons[2]
		if token and arrow then
			local s = math.max(PixelIcon.RestScale(mark), 0.01)
			-- an icon's drawn cells, design px from its own box's corner (its R frames, or a sheet's art)
			local function ink(icon)
				PixelIcon.Fit(icon)
				local b = nil
				for _, c in ipairs(icon:GetChildren()) do
					if c:IsA("GuiObject") and c.Size.X.Scale == 0 and c.Size.Y.Scale == 0 then
						local x, y = c.Position.X.Offset, c.Position.Y.Offset
						local r, f = x + c.Size.X.Offset, y + c.Size.Y.Offset
						b = b and { math.min(b[1], x), math.min(b[2], y), math.max(b[3], r), math.max(b[4], f) } or { x, y, r, f }
					end
				end
				return b
			end
			local t, a = ink(token), ink(arrow)
			if t and a then
				local function px(v) -- design px to whole screen px
					return math.floor(v * s + 0.5)
				end
				local cell = tonumber(token:GetAttribute("CellPx")) or 2
				local tw, th, aw, ah = px(t[3] - t[1]), px(t[4] - t[2]), px(a[3] - a[1]), px(a[4] - a[2])
				local lip = px(PixelIcon.Px(3, s)) -- (the block's LipPx 3, on whole screen px as SignBlock draws it)
				local inkW = tw + cell + aw
				local w = math.max(px(K.MARK_W), inkW + 2 * 3)
				local face = math.max(px(K.MARK_H) - lip, math.max(th, ah) + 2 * 1)
				mark.Size = UDim2.fromOffset(w / s, (face + lip) / s)
				local left = math.floor((w - inkW) / 2)
				token.Position = UDim2.fromOffset(left / s - t[1], math.floor((face - th) / 2) / s - t[2])
				arrow.Position = UDim2.fromOffset((left + tw + cell) / s - a[1], math.floor((face - ah) / 2) / s - a[2])
			end
		end
	end
end

-- (hc-index) does a wrapped label's text read whole in `width` design px: every word fits, `maxLines` lines at most, at
-- 14 screen px or more (a greedy wrap by measure, as the engine wraps); and its lines. `text` (Fable gate 1 round 1, the
-- rail's floor): another text measured in the label's font and size, in place of its own
local function H_wrapFits(label, width, maxLines, text)
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	local size = label.TextSize
	if width <= 0 or size * scale < 14 - 0.01 then
		return false
	end
	local lines, line = 1, ""
	for word in tostring(text or label.Text):gmatch("%S+") do
		if H_measure(label, word, size, false) > width then
			return false
		end
		local try = (line == "") and word or (line .. " " .. word)
		if line ~= "" and H_measure(label, try, size, false) > width then
			lines, line = lines + 1, word
		else
			line = try
		end
	end
	return lines <= maxLines, lines
end

-- (hc-index, 5b.2 "Claim beside the rail") a short window's one-line reward row beside the rail, for a centre `centreW`
-- design px wide: the token and the amount at the left, Claim at the right. Under K.CLAIM_SLIM_UNDER design px of centre
-- the narrow Claim and the amount at 24. Claim's word reads whole in each of its states at 14 screen px or more (its text
-- steps down before the button widens); the amount's box runs from its x to K.CLAIM_CLEAR screen px left of Claim (Claim
-- stands 14 in from the row's right). -> Claim's width and text size, the amount's box width and text size, and (Fable
-- gate 1 round 1: the rail's floor on a short window) whether the widest group's amount, its token and digits, reads
-- whole in that box
local function H_shortRow(centreW, narrow)
	local claim, amount = U.ClaimButton, U.RewardAmount
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	local slim = centreW < K.CLAIM_SLIM_UNDER
	local claimW = slim and K.CLAIM_W_SLIM or 150
	local pad = claim:FindFirstChildOfClass("UIPadding")
	local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
	local words = { "Claim", "Claimed", "...", "Fuse pets", "My Home" } -- (renderRewards' states)
	local function widest(size)
		local m = 0
		for _, text in ipairs(words) do
			m = math.max(m, H_measure(claim, text, size, false))
		end
		return m + inset + K.NAME_SPARE
	end
	local size, floor = S.ClaimTextSize, math.ceil(14 / scale)
	while size > floor and widest(size) > claimW do
		size = size - 1
	end
	claimW = math.max(claimW, math.ceil(widest(size)))
	local x = narrow and 14 or 128
	local boxW = math.max(0, centreW - x - 14 - claimW - math.ceil(K.CLAIM_CLEAR / scale))
	local apad = amount:FindFirstChildOfClass("UIPadding")
	local lead = apad and apad.PaddingLeft.Offset or 0 -- (the token: PixelIcon.Lead's inset)
	local function inkAt(textSize)
		local m = 0
		for _, group in ipairs(S.Groups) do
			m = math.max(m, H_measure(amount, commas(rewardTokens(group)), textSize, false))
		end
		return lead + m
	end
	local amountSize = (slim or inkAt(S.AmountTextSize) > boxW) and 24 or S.AmountTextSize
	return { ClaimW = claimW, ClaimSize = size, BoxW = boxW, AmountSize = amountSize, Fits = inkAt(amountSize) <= boxW }
end

-- the short row beside the rail laid out (H_shortRow); `w` the window's design width
local function H_fitClaimRow(w, narrow)
	local row = H_shortRow((w - K.PANEL_INSET_W - 20) - (K.RAIL_W + K.RAIL_GAP), narrow)
	U.ClaimButton.TextSize = row.ClaimSize
	U.ClaimButton.Size = UDim2.fromOffset(row.ClaimW, UserInputService.TouchEnabled and K.TOUCH_H or 52)
	U.RewardAmount.Size = UDim2.new(0, row.BoxW, 0, 34)
	U.RewardAmount.TextSize = row.AmountSize
end

-- the reward row of a window that is not short, for a centre `centreW` design px wide (relayout's numbers, one copy): Claim
-- 150 wide on a small row (else 184), narrowed down to K.CLAIM_W_MIN before the amount is crowded; the room left of it;
-- "Rewards:" where it and the widest amount fit. -> Claim's width, the room, the label shown
local function H_rowNums(centreW, small)
	local buttonW = small and 150 or 184
	local textW = math.max(0, centreW - 16 - (buttonW + 14 + 10))
	if small and textW < K.REWARD_AMOUNT_W then
		-- (LOOK-ui: at 1080p the docked window sits at a whole scale of 1, a few px narrower) a narrower CLAIM before the
		-- amount is crowded
		buttonW = math.max(K.CLAIM_W_MIN, buttonW - (K.REWARD_AMOUNT_W - textW))
		textW = math.max(0, centreW - 16 - (buttonW + 14 + 10))
	end
	return buttonW, textW, textW >= K.REWARD_LABEL_W + K.REWARD_AMOUNT_W
end

-- (hc-index, Fable gate 1 round 1) the amount's caption ("at 5 / 5"): beside the rail at 14 screen px or more (17 design px
-- drew 13.6 px under a phone's 0.8), elsewhere the build's size
local function H_captionSize(rail)
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	return rail and math.max(S.CaptionTextSize, math.ceil(14 / scale)) or S.CaptionTextSize
end

-- the reward row's line under the amount for a group in a state ("claimed", "pending", "claimable" or nil), renderRewards'
-- words (the rail's floor measures every one). `brief` (hc-indexrail, owner decision 26 C): the short words that fit beside
-- Claim on a narrow rail (S.ShortWords)
local function H_subText(group, found, total, state, brief)
	if brief then
		if state == "claimed" then
			return "Reward claimed!"
		elseif state == "pending" then
			return "Claiming..."
		elseif state == "claimable" then
			return "All found. Claim it!"
		end
		return string.format("%d more to find!", total - found)
	end
	if state == "claimed" then
		return "Reward claimed. Great collecting!"
	elseif state == "pending" then
		return "Claiming your reward..."
	elseif state == "claimable" then
		return "Every " .. group.Rarity .. " pet found. Claim it!"
	end
	return string.format("Discover all %d %s pets (%d to go).", total, group.Rarity, total - found)
end

-- (hc-index, Fable gate 1 round 1; 5b.2 "When the rail stands", sharpened) the rail stands only where the centre beside it
-- holds its rows, by measure: its K.RAIL_W + K.RAIL_GAP leave a narrow landscape window that is not short too little centre
-- (800x600: 202 design px) for the group's title, the amount, its caption and the Fusions line, which ran over the meter,
-- under Claim and out of the window's foot. `w` the window's design width, `short` its compact layout. A short window: the
-- one-line row's own measure (H_shortRow: 257 design px of centre at 568x320 holds, 184 at 480x320 does not). Else every
-- group and state, as relayout, renderRewards and fitHeader lay them out: the widest amount and, where the line under it has
-- no room, its caption end K.CLAIM_CLEAR screen px or more left of the narrowest Claim; that line in its two lines; the
-- Fusions tab's three how-to lines in the row's box; each group's title on one line beside its meter at the smallest
-- title size. Every text measured at 14 screen px or more (H_wrapFits). Below it the strip stands, exactly as on the base.
-- `brief` (hc-indexrail, owner decision 26 C "Short words"; a window that is not short): the same rules for the row's short
-- words (H_subText's brief form, FUSION_SHORT), the row laid out as built. In the game the measure is TextService with the
-- role's spare (Theme.MeasureLabel: Body 1.06); the pitch's renders read every Body text 4% wider in its place (P_SPARE,
-- the offline renderer's Nunito about 2% narrower than Roblox), and the checks still do (hc_idx_claim_row)
local function H_railHolds(w, short, brief)
	local centreW = (w - K.PANEL_INSET_W - 20) - (K.RAIL_W + K.RAIL_GAP)
	if short then
		return H_shortRow(centreW, w < K.NARROW).Fits
	end
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	local buttonW, textW, withLabel = H_rowNums(centreW, true)
	local apad = U.RewardAmount:FindFirstChildOfClass("UIPadding")
	local inkX = (withLabel and (16 + K.REWARD_LABEL_W) or 16) + (apad and apad.PaddingLeft.Offset or 0)
	local claimX = centreW - 14 - buttonW - math.ceil(K.CLAIM_CLEAR / scale) -- (Claim stands 14 in from the row's right)
	local caption = textW < K.REWARD_SUB_MIN_W -- (renderRewards: the caption where the line under the amount has no room)
	-- (hc-indexrail fix round 1 after the Fable gate) the short words stand only with their line: never the rail on them
	-- with the caption 'at 6 / 6' in the line's place (the look of the pitch's option A, not picked). Roblox's measure never
	-- reached it; the renderer's Body, about 2% narrower, stood PC 1040..1066x700 on the short words with the caption
	if brief and caption then
		return false
	end
	local capSize = H_captionSize(true)
	if caption and capSize * scale < 14 - 0.01 then
		return false
	end
	-- the Fusions tab's lines in the row: textW wide, the row less its 8 tall (renderRewards' compact box)
	local sub = U.RewardSub
	for _, line in pairs(brief and FUSION_SHORT or FUSION_LINE) do
		if not H_wrapFits(sub, textW, math.floor((K.REWARD_H - 8) / sub.TextSize), line) then
			return false
		end
	end
	local title, count = U.GroupTitle, U.HeaderCount
	local titleSize = K.HEADER_TITLE_SIZES[#K.HEADER_TITLE_SIZES]
	-- (fitHeader) the title's room beside a meter of `n` boxes and its count `countW` wide (hc-indexrail fix round 1 after
	-- the Fable gate: the meter's least row whose boxes keep their edge at this scale, H_meterRow, as fitHeader reads it)
	local function titleRoom(n, countW)
		return centreW - 16 - 12 - 14 - math.max(K.HEADER_PROGRESS_MIN, H_meterRow(n, scale) + countW)
	end
	if H_measure(title, FUSIONS, titleSize, true) + 30 > titleRoom(1, K.HEADER_COUNT_W) then -- (the sparkle mark: 30)
		return false
	end
	for _, group in ipairs(S.Groups) do
		local total = #group.Pets
		local amountR = inkX + H_measure(U.RewardAmount, commas(rewardTokens(group)), S.AmountTextSize, false)
		local capR = caption and (inkX + H_measure(U.AmountCaption, string.format("at %d / %d", total, total), capSize, false)) or 0
		if math.max(amountR, capR) > claimX then
			return false
		end
		-- the count at its widest (FredokaOne's digits are not one width), 10 px clear of the boxes, in fitHeader's bounds
		local countW = 0
		for found = 0, total do
			countW = math.max(countW, H_measure(count, string.format("%d/%d", found, total), count.TextSize, false))
		end
		countW = math.max(28, math.min(K.HEADER_COUNT_W, math.ceil(countW) + 10))
		if H_measure(title, group.Rarity .. " Pets", titleSize, true) > titleRoom(H_blockCount(total), countW) then
			return false
		end
		if not caption then
			for _, state in ipairs({ "claimed", "pending", "claimable", "none" }) do
				local text = H_subText(group, 0, total, state, brief)
				if not H_wrapFits(sub, textW, math.floor(K.REWARD_SUB_H / sub.TextSize), text) then
					return false
				end
			end
		end
	end
	return true
end

-- (hc-index, found in task 4's renders) beside the rail the grid well is the centre's, narrower than the window: the
-- empty Fusions card's title ("No fused pets yet", 28) ran onto two lines in its one-line box at 568x320. Under the rail
-- it steps down by measure to fit its box (the well less its 30), never under 14 screen px; off the rail it is as built.
-- `w` the window's design width
local function H_fitEmptyTitle(w)
	local title = U.FusionEmpty and U.FusionEmpty:FindFirstChild("Title")
	if not title then
		return
	end
	S.EmptyTitleSize = S.EmptyTitleSize or title.TextSize
	local size = S.EmptyTitleSize
	if S.Rail then
		local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
		local room = (w - K.PANEL_INSET_W - 20) - (K.RAIL_W + K.RAIL_GAP) - 30
		local floor = math.ceil(14 / scale)
		while size > floor and H_measure(title, title.Text, size, true) + K.NAME_SPARE > room do
			size = size - 1
		end
	end
	title.TextSize = size
end

-- (hc-indexrail, owner decision 38: the pet card's third tag at 1024x768) on a window that has the rail by its short words
-- (S.ShortWords: an iPad at 1024x768 or 1080x810, the iPad mini, a PC window under about 1,220 px) the detail card under the
-- centre is the centre's width and a share of a short height: at 1024x768 its tags' line stood at the card's foot, cut by
-- its fold, and a third tag that did not fit beside the other two wrapped under it (the pitch's renders). There the pet's
-- picture (the View) gives the tags' lines their height, so the name and every tag stand inside the card without
-- scrolling; the card's and the grid's rects are as before (the grid keeps its rows). The tags' widths are set by measure
-- (a tag's text and its padding, to the whole px up: the Heading face is the Enum font TextService measures; a pill no
-- narrower than its 34 px floor; an element chip's icon square and its name's tag), so the lines the View makes room for are the lines the Meta's list draws, K.CARD_GAP apart, whatever the
-- engine's AutomaticSize would read in that frame. Never under K.VIEW_H_CARD_MIN (more tags than that holds scroll, as
-- before). Stormfang's art (the ArtBanner, K.BANNER_H tall, shown once it is discovered) has no room beside the View in
-- that card: there the card shows one picture, the art in the View's place at the View's height (no taller than its
-- own), so its name and tags stand inside the card as every other pet's do. Elsewhere (the built rail at 1180x820 and
-- 1280x720, the strip, the columns) the View, the art and the tags are the build's
local function H_fitCard()
	local base = (S.Short or S.Tall) and K.VIEW_H_SHORT or K.VIEW_H
	local viewH = base
	local fit = S.ShortWords == true and U.Detail.Visible and S.CentreW ~= nil and S.RailViewH ~= nil
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	local room = (S.CentreW or 0) - 8 - 24 -- (DetailBody's 4 px inset each side, its 10 + 14 padding)
	local pills = {}
	for i, pill in ipairs(S.DetailPills) do
		if pill.Parent then
			pills[#pills + 1] = { Pill = pill, Order = pill.LayoutOrder, I = i }
		end
	end
	table.sort(pills, function(a, b)
		return a.Order < b.Order or (a.Order == b.Order and a.I < b.I)
	end)
	local lines, used = 1, 0
	for _, p in ipairs(pills) do
		local pill = p.Pill
		local label = pill:IsA("TextLabel") and pill or pill:FindFirstChild("Label")
		if label and fit then
			local pad = label:FindFirstChildOfClass("UIPadding")
			local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
			local labelW = math.ceil(H_measure(label, label.Text, label.TextSize, false) + inset)
			label.AutomaticSize = Enum.AutomaticSize.None
			label.Size = UDim2.fromOffset(labelW, label.Size.Y.Offset)
			-- (a chip: its icon square, then the name's tag; it keeps its own AutomaticSize round the two)
			local tagW = (pill == label) and math.max(34 / scale, labelW) or (pill.Size.X.Offset + labelW)
			if used > 0 and used + K.CARD_GAP + tagW > room then
				lines, used = lines + 1, tagW
			else
				used = used + (used > 0 and K.CARD_GAP or 0) + tagW
			end
		elseif label then
			label.AutomaticSize = Enum.AutomaticSize.X -- (the build's: signPill, CloudUI.ElementChip)
			label.Size = UDim2.fromOffset(0, label.Size.Y.Offset)
		end
	end
	if fit then
		-- the card's body: the detail's share of Main less its 8, DetailBody's 4 px inset each side and its top padding;
		-- under the View: the list's gap, the name's box, the gap, the tags' lines (a pill 28 screen px tall at least: its
		-- UISizeConstraint) and the list's gap kept clear under the last one
		local bodyH = S.RailViewH * K.CARD_FRAC - 8 - 8 - 8
		local lineH = math.max(28, 28 / scale)
		local under = K.CARD_GAP + U.Name.Size.Y.Offset + K.CARD_GAP + lines * lineH + (lines - 1) * K.CARD_GAP + K.CARD_GAP
		local need = math.floor(bodyH - under)
		if need + K.CARD_GAP >= K.VIEW_H_CARD_MIN then
			-- the last tag ends inside the body at the old floor (only the trailing air under it is used): as before
			viewH = math.max(K.VIEW_H_CARD_MIN, math.min(base, need))
		else
			-- (hc-small) cut at the old floor: the picture gives up what the tags need, down to VIEW_H_CARD_TIGHT
			viewH = math.max(K.VIEW_H_CARD_TIGHT, need)
		end
	end
	local art = fit and U.Banner.Visible
	U.View.Visible = not art
	U.View.Size = UDim2.new(1, 0, 0, viewH)
	U.Banner.Size = UDim2.new(1, 0, 0, art and math.min(K.BANNER_H, viewH) or K.BANNER_H)
end

-- (hc-index, 5b.2 "Elements beside the X, and the title's rule") under the rail Elements leaves the tabs for the header,
-- left of the X as the 1080p window has it, and the header gives its room out by measure, never by a screen's name:
-- (1) "Pet Index" whole, always; (2) Elements as a block a thumb can hit (on touch K.TOUCH_H tall on the X's row, 8
-- screen px or more clear of the X); (3) on a short window the count ("Pet Index 20/35", measured at its widest over
-- every count it can show), where the title with it reads whole with 4 px to spare and ends 8 px or more left of Elements; (4) the
-- word "Elements" on the block, from K.HEAD_WORD_W design px of window, where (3) still holds beside the wider block.
-- `w` the window's design width. Off the rail the title's box is put back: the kit's, at the header rim it has now
-- (S.TitleBox). (fix round, found by the fix round's red run) SignKit's header moves the title and widens its box by the
-- rim's change whenever the window's scale changes the rim's whole px (placePlate); the box as first seen carried the
-- rim of that first scale, and put back as it was it drew the 1920x1080 title 0.1 px narrower after a first open at
-- 1280x720 (the "same as base" pin, red with hc_idx_pc first in the client world). Under the rail the title's x is read
-- where the kit has it now, for the same reason
local function H_fitHead(w)
	local E, X, title = U.ElementsButton, U.Panel and U.Panel.CloseButton, U.Panel and U.Panel.TitleLabel
	if not (E and X and title) then
		return
	end
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	-- (hc-indexrail fix round 1, the merge gate's STOP: the 1280x720 pin red after pets_rarity_on_lip) the X as a fresh
	-- window has it at this scale. NeonKit.CloseBlock grows the X to CloseMin screen px under the smallest scale it has seen
	-- and never shrinks it, so after a phone's 0.8 it stayed 55 design px at a PC window's 0.85 (a fresh open: 51.8) and the
	-- block and the title below were laid from that history (Elements 1.6 px left, the title 1.7 px narrower). Where it is
	-- larger than this scale needs, it goes back to the Signboard's size and the kit grows it for the scale it has now
	-- (its owner sizing it: the kit's own path, as the Pets window sizes its X each layout)
	if X.Size.X.Offset > math.max(K.CLOSE, SignKit.Sizes.CloseMin / scale) + 0.01 then
		X.Size = UDim2.fromOffset(K.CLOSE, K.CLOSE)
	end
	local plate = title.Parent
	local rimNow = (plate and plate:IsA("GuiObject")) and plate.Position.X.Offset or 0
	if not S.TitleBox then
		S.TitleBox = { Size = title.Size, Rim = rimNow }
	end
	if not S.Rail then
		local box = S.TitleBox.Size
		title.Size = UDim2.new(box.X.Scale, box.X.Offset + (rimNow - S.TitleBox.Rim), box.Y.Scale, box.Y.Offset)
		E.Text = "Elements"
		S.TitleCount = nil
		return
	end
	local titleX = title.Position.X.Offset
	local touch = UserInputService.TouchEnabled
	-- the X: its middle (CloudUI's Signboard close, anchored at its centre) and its box once NeonKit.CloseBlock grew it to
	-- the kit's 44 screen px for this scale (above: never a larger box left from an earlier scale)
	local xs = math.max(X.Size.X.Offset, SignKit.Sizes.CloseMin / scale)
	local cx, cy = -X.Position.X.Offset, X.Position.Y.Offset
	local clear = math.max(10, math.ceil(8 / scale)) -- (8 screen px or more: a slip closes the window)
	local right = math.ceil(cx + xs / 2 + clear) -- Elements' right end, in from the window's right
	local blockH = touch and K.TOUCH_H or K.HEAD_PLANK_H
	local iconW = blockH
	-- the title's box: from its x in the plate (the plate inside the header's 6 px rim) to 8 screen px left of the block
	-- (+1 for the rim's whole-pixel rounding)
	local rim = 6
	local function reserveFor(blockW)
		return right + blockW + math.ceil(8 / scale) + 1 - rim
	end
	local function room(blockW)
		return (w - 2 * rim) - titleX - reserveFor(blockW) - 1
	end
	local spare = math.ceil(4 / scale)
	local total = totalPets()
	local function fits(textW, blockW)
		return textW + spare <= room(blockW)
	end
	-- (design read, Opus stand-in for Fable) the count at its widest: FredokaOne's digits are not one width ("22/35" is 0.08
	-- em wider than "35/35"), so every count the title can show is measured, 0 .. total
	local counted = 0
	for n = 0, total do
		counted = math.max(counted, H_measure(title, string.format("Pet Index %d/%d", n, total), title.TextSize, true))
	end
	local word, count
	if S.Short then
		count = fits(counted, iconW)
		word = count and w >= K.HEAD_WORD_W and fits(counted, K.HEAD_PLANK_W)
	else
		count = false -- (a window that is not short has its footer: the count is there)
		-- (hc-indexrail, owner decision 38: the word 'Elements' wherever it fits) on a window that is not short the word by
		-- measure alone: the full plank where the title still reads whole beside it (an iPad at 1024x768 and the iPad mini
		-- had the icon by K.HEAD_WORD_W). A short window (the phones) keeps its rule: decision 14's icon as drawn
		word = fits(H_measure(title, "Pet Index", title.TextSize, true), K.HEAD_PLANK_W)
	end
	local blockW = word and K.HEAD_PLANK_W or iconW
	E.Parent = U.Panel.Root
	E.ZIndex = 8
	E.AnchorPoint = Vector2.new(1, 0.5)
	E.Position = UDim2.new(1, -right, 0, touch and cy or K.HEAD_PLANK_Y)
	E.Size = UDim2.fromOffset(blockW, blockH)
	E.Text = word and "Elements" or ""
	title.Size = UDim2.new(1, -(titleX + reserveFor(blockW)), S.TitleBox.Size.Y.Scale, S.TitleBox.Size.Y.Offset)
	S.TitleCount = count
end

-- (hc-index, 5b.2 "the canvas on a layout change") a same-layout run keeps the rail where the player left it and only
-- brings Y inside 0 .. content less view (and X to 0): never a reset, never a move by a timer or a data refresh
local function H_clampRail()
	local list, g = U.GroupList, H_railGeom()
	if not (list and g) then
		return
	end
	local unit = H_stripUnit("Y")
	local y = list.CanvasPosition.Y
	local want = math.max(0, math.min(y, g.MaxY * unit))
	if math.abs(want - y) > 0.01 or list.CanvasPosition.X ~= 0 then
		list.CanvasPosition = Vector2.new(0, want)
	end
end

local function H_paintDots()
	local dots = U.PageDots
	if not (dots and S.Tall and S.StripN and S.StripTabW) then
		return
	end
	local pitch = (S.StripTabW + K.STRIP_GAP) * H_stripUnit()
	local idx = math.floor((U.GroupList.CanvasPosition.X) / pitch + 0.5)
	local pages = dots:GetAttribute("Pages") or 0
	local now = math.min(pages, math.floor(idx / S.StripN + 0.5) + 1)
	local last = math.max(0, H_tabCount() - S.StripN)
	if idx >= last and pages > 0 then
		now = pages
	end
	for i = 1, pages do
		local d = dots:FindFirstChild("Dot" .. i)
		if d then
			-- (look review r0) a dot not in view in the lit wood, so it reads on the stone (WellEdge was 2.1:1 there)
			d.BackgroundColor3 = (i == now) and INK or SIGN.WoodLight
		end
	end
	dots:SetAttribute("Page", now)
end

-- (look review r0) the dots' top in the strip: under the tabs' box (the strip less its foot), their edge and hard shadow,
-- and DOT_GAP of clear stone
local function H_dotsTop()
	return (K.STRIP_H - (S.StripFoot or 12)) + K.TAB_DRAWN + K.DOT_GAP
end

local function H_layoutDots(viewW)
	local dots = U.PageDots
	if not dots then
		return
	end
	-- (hc-index) the portrait strip's alone: the rail has no dots (its wood bar and the cut tab at its foot say there is more)
	local strip = S.Tall == true and not S.Rail
	dots.Visible = strip
	if not strip then
		return
	end
	local n = math.max(1, S.StripN or 1)
	local pages = math.max(1, math.ceil(H_tabCount() / n))
	-- (look review r0) under the tabs' drawn foot (their box, edge and hard shadow) by DOT_GAP, on clear stone
	local dw, gap, dh = K.DOT_W, 6, K.DOT_H
	for i = 1, math.max(pages, dots:GetAttribute("Pages") or 0) do
		local d = dots:FindFirstChild("Dot" .. i)
		if i <= pages then
			if not d then
				d = makeFrame(dots, "Dot" .. i, { BackgroundTransparency = 0, BackgroundColor3 = SIGN.WoodLight, ZIndex = dots.ZIndex })
			end
			d.Position = UDim2.fromOffset((i - 1) * (dw + gap), 0)
			d.Size = UDim2.fromOffset(dw, dh)
		elseif d then
			d:Destroy()
		end
	end
	dots:SetAttribute("Pages", pages)
	local total = pages * dw + (pages - 1) * gap
	dots.Size = UDim2.fromOffset(total, dh)
	dots.AnchorPoint = Vector2.new(0.5, 0)
	dots.Position = UDim2.new(0, math.floor(K.STRIP_PAD_L + (viewW - K.STRIP_PAD_L) / 2), 0, H_dotsTop())
	H_paintDots()
end

local function H_snapStrip()
	local list = U.GroupList
	if not (list and S.Tall and S.StripTabW) or S.Rail then -- (hc-index) the portrait strip's alone
		return
	end
	local pitch = (S.StripTabW + K.STRIP_GAP) * H_stripUnit() -- (playtest 2026-11-28 C41) in the canvas's units
	local x = list.CanvasPosition.X
	local last = math.max(0, H_tabCount() - (S.StripN or 1))
	local idx = math.max(0, math.min(last, math.floor(x / pitch + 0.5)))
	local want = idx * pitch
	if math.abs(want - x) > 0.5 then
		list.CanvasPosition = Vector2.new(want, list.CanvasPosition.Y)
	end
end

-- (Pitch 2 fix round B r1, look review major: at 844x390 the fitted tile's 52 px picture lay half under the Earth / Nature
-- tag, over the face's centre) the portrait starts this far down its picture, so the element tag covers at most a third
-- of it and never its centre (12_index_badge_optB: the tag above a clear portrait); 0 on a tall tile. For a tile
-- `cellH` design px tall; every built portrait moves with it (buildTileViewport reads S.PortraitTop)
local function H_seatPortraits(cellH)
	local art = cellH - K.TILE_ART_FOOT
	local top = math.max(0, math.ceil((3 * K.TAG_FOOT - art) / 2), 2 * K.TAG_FOOT - art)
	if S.PortraitTop == top then
		return
	end
	S.PortraitTop = top
	for _, tile in pairs(S.Tiles) do
		local frame = tile.Viewport and tile.Viewport.Frame
		if frame then
			frame.Position = UDim2.fromOffset(0, top)
			frame.Size = UDim2.new(1, 0, 1, -top)
		end
	end
end

-- (Pitch 2 fix round B, T1 look leftover 9) on a landscape phone the tiles are as tall as the grid's view allows (the
-- well less its 4 px inset each side and the grid's 8 px pads), down to K.TILE_H_LAND_MIN, so a whole row of tiles with
-- their names shows; anywhere else the layout's own height. Again whenever the well is resized
local function H_fitLandTiles()
	local layout, well = U.GridLayout, U.GridWell
	if not (layout and well and S.PetH) then
		return
	end
	local want = S.PetH
	if S.Land then
		local sc = SignKit.LayoutScale(well)
		local wellH = well.AbsoluteSize.Y / ((sc and sc > 0) and sc or 1)
		if wellH > 0 then
			want = math.max(K.TILE_H_LAND_MIN, math.min(S.PetH, math.floor(wellH - 8 - 16)))
		end
	end
	local cell = layout.CellSize
	if cell.Y.Offset ~= want then
		layout.CellSize = UDim2.fromOffset(cell.X.Offset, want)
	end
	H_seatPortraits(want)
end

local function relayout()
	if not S.Built then
		return
	end
	-- (lane hc-small, R3) one watcher on the HUD's StripsFloor, connected once the HUD is there: the open window follows the
	-- wallet's strips (fitWindow's floor)
	if not S.FloorHud then
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local hud = pg and pg:FindFirstChild("NimbusHud")
		if hud and hud:IsA("ScreenGui") then
			S.FloorHud = hud
			hud:GetAttributeChangedSignal("StripsFloor"):Connect(function()
				if S.Open and S.Built then
					safe("strips floor", relayout)
				end
			end)
		end
	end
	local w, h = fitWindow()
	-- (hc-index) the build's text sizes of Claim and the amount (the rail's short row steps them, H_fitClaimRow)
	S.ClaimTextSize = S.ClaimTextSize or U.ClaimButton.TextSize
	S.AmountTextSize = S.AmountTextSize or U.RewardAmount.TextSize
	S.CaptionTextSize = S.CaptionTextSize or U.AmountCaption.TextSize -- (Fable gate 1 round 1: H_captionSize)

	-- narrow windows get narrower side columns, short ones the compact layout, tall ones (portrait phones) stack
	-- the group strip, the grid and the detail card. (held-calls C11, hc-hud fix round 2) a short landscape screen
	-- (NeonKit.ShortLandscape) stacks too: its 66% dock is 769 design px or more from a 922 px wide phone up (932 x 430),
	-- past K.TALL, and the three columns were never laid out for so short a window (the title's count under the Elements
	-- plank, COMMON PETS over its pips, one card a row)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	local tall = w < K.TALL or (vp ~= nil and U.Kit.ShortLandscape(vp.X, vp.Y) == true)
	local narrow = w < K.NARROW
	local short = h < K.SHORT -- (Phase 5: a landscape-phone sheet is tall AND short: compact header, rewards, no footer)
	S.Narrow, S.Short, S.Tall = narrow, short, tall
	-- (held-calls hc-index, IDX: the owner's pick C) the stacked layout on a landscape screen (a square one counts, as in
	-- ShortLandscape; no touch test, so the docked 1280x720 PC window and a short desktop window too): the tabs stand as a
	-- rail down the window's left side. Portrait (and no viewport) keeps the strip, a window wide enough its three columns.
	-- S.Tall stays true under the rail: the stacked layout's other rules hold (no group header on a short window, the
	-- detail card below the centre from 600 design px of height, the footer on a window that is not short). (Fable gate 1
	-- round 1) Only where the centre beside the rail holds its rows, by measure (H_railHolds): a narrow landscape window that
	-- is not short (800x600, 900x600, 1024x600) or a short one under the one-line row's measure (480x320) keeps the strip,
	-- exactly as on the base
	local landscape = tall and vp ~= nil and vp.X >= vp.Y
	local rail = landscape and H_railHolds(w, short)
	-- (hc-indexrail, owner decision 26 C "Short words") a window that is not short where the built row does not hold beside
	-- the rail (an iPad at 1024x768 or 1080x810, the iPad mini at 1133x744, a PC window under about 1,220 px) gets the rail
	-- where the row holds in its short words: the row laid out as built (the amount, the line under it, Claim at the right),
	-- the lines short enough for the room left of Claim. Off it (and where the built row holds) the words are the built ones
	local brief = landscape and not rail and not short and H_railHolds(w, false, true)
	rail = rail or brief
	S.Rail = rail
	S.ShortWords = brief
	U.Groups:SetAttribute("Rail", rail) -- (the layout, for the checks and later lanes)
	U.Rewards:SetAttribute("ShortWords", brief)
	U.AmountCaption.TextSize = H_captionSize(rail) -- (Fable gate 1 round 1) beside the rail at 14 screen px or more
	-- the layout laid out last tells a switch (the canvas is set here) from a same-layout run (the canvas is kept)
	local layout = rail and "Rail" or (tall and "Strip" or "Columns")
	local switched = S.Layout ~= layout
	S.Layout = layout
	local groupW = narrow and K.GROUP_W_NARROW or K.GROUP_W
	local detailW = narrow and K.DETAIL_W_NARROW or K.DETAIL_W
	local headerH = short and K.HEADER_H_SHORT or K.HEADER_H
	local rewardH = short and K.REWARD_H_SHORT or K.REWARD_H
	local footerH = short and 0 or K.FOOTER_H
	local railSide = K.RAIL_W + K.RAIL_GAP -- (hc-index) the rail and its gap, left of the centre and the detail card
	S.HeaderW = (w - K.PANEL_INSET_W - 20) - (rail and railSide or (tall and 0 or (groupW + detailW + 2 * K.GAP))) -- the centre's width (fitHeader)
	U.Main.Size = UDim2.new(1, -20, 1, -(20 + footerH))
	U.Footer.Visible = not short
	-- (LOOK-ui) the footer's block bar: tenths where it has room, fifths on a narrow window (ten blocks were slivers)
	local footerBlocks = (w - K.PANEL_INSET_W - 370) >= 200 and 10 or 5
	if U.FooterBlocks and U.FooterBlocks:GetAttribute("Count") ~= footerBlocks then
		SignKit.SetBlockCount(U.FooterBlocks, footerBlocks)
		safe("footer", renderFooter)
	end
	if rail then
		-- (hc-index) left: the rail, Main's height; right of it the centre (the grid and the reward row) and, on a window 600
		-- design px tall or more, the detail card under the centre
		U.Groups.Size = UDim2.new(0, K.RAIL_W, 1, 0)
		U.GroupLayout.FillDirection = Enum.FillDirection.Vertical
		U.GroupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		U.GroupLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		U.GroupLayout.Padding = UDim.new(0, K.RAIL_TAB_GAP)
		U.GroupList.ScrollingDirection = Enum.ScrollingDirection.Y
		SignKit.Scroll(U.GroupList) -- the kit's wood bar, the pet grid's beside it: it draws while the tabs overflow
		U.GroupList.AutomaticCanvasSize = Enum.AutomaticSize.Y
		U.GroupList.Size = UDim2.new(1, 0, 1, 0)
		U.GroupPad.PaddingTop = UDim.new(0, K.RAIL_PAD_T)
		U.GroupPad.PaddingBottom = UDim.new(0, K.RAIL_PAD_B)
		U.GroupPad.PaddingLeft = UDim.new(0, K.RAIL_PAD_L)
		U.GroupPad.PaddingRight = UDim.new(0, K.RAIL_PAD_R)
		S.StripN, S.StripTabW = nil, nil -- (the strip's snap and dots: not the rail's)
		local frac = (h < 600) and 0 or K.CARD_FRAC
		U.Detail.Visible = frac > 0
		U.Centre.Position = UDim2.new(0, railSide, 0, 0)
		U.Centre.Size = UDim2.new(1, -railSide, 1 - frac, 0)
		U.Detail.AnchorPoint = Vector2.new(0, 1)
		U.Detail.Position = UDim2.new(0, railSide, 1, 0)
		U.Detail.Size = UDim2.new(1, -railSide, frac, -8)
		-- the rail's view, design px: the window less the panel's content insets and Main's (the rects' numbers, never a
		-- mid-tween AbsoluteSize)
		local content = U.Panel and U.Panel.Content
		S.RailViewH = h + (content and content.Size.Y.Offset or 0) + U.Main.Size.Y.Offset
	elseif tall then
		-- top: a sideways strip of group tiles (+ Elements); then the centre (header, grid, rewards); the detail
		-- card fills the bottom
		local strip = K.STRIP_H
		U.Groups.Size = UDim2.new(1, 0, 0, strip)
		U.GroupLayout.FillDirection = Enum.FillDirection.Horizontal
		U.GroupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		U.GroupLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		U.GroupLayout.Padding = UDim.new(0, K.STRIP_GAP)
		U.GroupList.ScrollingDirection = Enum.ScrollingDirection.X
		-- (LOOK-ui) no bar under the sideways tab strip (a swipe moves it; the cut tile at its edge says there is more)
		SignKit.Scroll(U.GroupList, 0)
		U.GroupList.AutomaticCanvasSize = Enum.AutomaticSize.X
		U.GroupList.Size = UDim2.new(1, U.ElementsButton and -(K.ELEMENTS_STRIP_W + 8) or 0, 1, 0)
		U.GroupPad.PaddingTop = UDim.new(0, 0)
		-- (F0 review, major 7) the 12 px under the tabs held a scroll bar the strip no longer shows: on touch 8, so the tabs
		-- are K.TOUCH_H tall in the same strip
		local stripFoot = (UserInputService.TouchEnabled and K.STRIP_H - 8 >= K.TOUCH_H) and 8 or 12
		S.StripFoot = stripFoot
		U.GroupPad.PaddingBottom = UDim.new(0, stripFoot)
		U.GroupPad.PaddingLeft = UDim.new(0, K.STRIP_PAD_L)
		U.GroupPad.PaddingRight = UDim.new(0, 0)
		-- (look review r0) the centre keeps DOT_GAP of stone under the page dots (on touch the 56 px tabs leave them no
		-- room in the strip's 8 px foot)
		local centreTop = math.max(strip + 8, H_dotsTop() + K.DOT_H + K.DOT_GAP)
		-- Phase 5: a docked sheet is shorter; the grid gets 2/3 of it, and a landscape-phone window (< 600 design px
		-- tall) shows the grid only (the tiles carry name, rarity and element)
		local frac = (h < 600) and 0 or 0.34
		U.Detail.Visible = frac > 0
		U.Centre.Position = UDim2.new(0, 0, 0, centreTop)
		U.Centre.Size = UDim2.new(1, 0, 1 - frac, -centreTop)
		U.Detail.AnchorPoint = Vector2.new(0, 1)
		U.Detail.Position = UDim2.new(0, 0, 1, 0)
		U.Detail.Size = UDim2.new(1, 0, frac, -8)
	else
		U.Groups.Size = UDim2.new(0, groupW, 1, 0)
		U.GroupLayout.FillDirection = Enum.FillDirection.Vertical
		U.GroupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		U.GroupLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		U.GroupLayout.Padding = UDim.new(0, 6)
		U.GroupList.ScrollingDirection = Enum.ScrollingDirection.Y
		SignKit.Scroll(U.GroupList)
		U.GroupList.AutomaticCanvasSize = Enum.AutomaticSize.Y
		U.GroupPad.PaddingTop = UDim.new(0, 6)
		U.GroupPad.PaddingBottom = UDim.new(0, 6)
		U.GroupPad.PaddingLeft = UDim.new(0, 4)
		U.GroupPad.PaddingRight = UDim.new(0, 10)
		U.Detail.Visible = true
		U.Detail.AnchorPoint = Vector2.new(1, 0)
		U.Detail.Position = UDim2.new(1, 0, 0, 0)
		U.Detail.Size = UDim2.new(0, detailW, 1, 0)
		U.Centre.Position = UDim2.new(0, groupW + K.GAP, 0, 0)
		U.Centre.Size = UDim2.new(1, -(groupW + detailW + 2 * K.GAP), 1, 0)
	end
	-- (Pitch 2 fix round B, T1 look leftover 9: at 844x390 the grid's well was 68.8 px and no whole tile showed) a landscape
	-- phone (the stacked layout on a short window) gives the group header's row to the grid: the selected tab right above
	-- it carries the group's name, its blocks and its count (12_index_badge B); its tiles fit the well (H_fitLandTiles)
	local land = tall and short
	S.Land = land
	local headerRow = land and 0 or (headerH + 8)
	U.Header.Visible = not land
	U.Header.Size = UDim2.new(1, 0, 0, headerH)
	U.GridWell.Position = UDim2.fromOffset(0, headerRow)
	U.GridWell.Size = UDim2.new(1, 0, 1, -(headerRow + rewardH + 8))
	U.Rewards.Size = UDim2.new(1, 0, 0, rewardH)
	-- (lane hc-small, R3) a short window hides the line under the amount; off it, whether the line shows is renderRewards'
	-- call (REWARD_SUB_MIN_W), run below whenever the row's layout changes. Setting it shown here left a 148 px line up after
	-- 1100x700 -> 1920x1080 once the docked window kept the same row under the strips (hc_idx_pc's resize line)
	if short then
		U.RewardSub.Visible = false
	end
	U.RewardLabel.Visible = not (short and narrow)
	-- (a landscape phone's grid well only has room for the empty Fusions card's title: no sparkle, no explanation)
	for _, part in ipairs({ "Glyph", "Body" }) do
		local child = U.FusionEmpty and U.FusionEmpty:FindFirstChild(part)
		if child then
			child.Visible = not short
		end
	end
	H_fitEmptyTitle(w) -- (hc-index) the empty card's title in the well beside the rail
	if short then
		U.RewardLabel.AnchorPoint = Vector2.new(0, 0.5)
		U.RewardLabel.Position = UDim2.new(0, 14, 0.5, 0)
		U.RewardAmount.AnchorPoint = Vector2.new(0, 0.5)
		U.RewardAmount.Position = UDim2.new(0, narrow and 14 or 128, 0.5, 0)
		U.RewardAmount.Size = UDim2.new(1, -(narrow and 180 or 294), 0, 34)
		U.ClaimButton.Size = UDim2.fromOffset(150, UserInputService.TouchEnabled and K.TOUCH_H or 52)
		if rail then
			H_fitClaimRow(w, narrow) -- (hc-index) beside the rail: Claim's width and words, the amount's box and size
		end
	else
		-- the reward box follows the centre's own width (a docked 1920x1080 window has a narrow centre between the
		-- group column and the detail card, like a portrait phone): a narrow centre gets the smaller CLAIM button,
		-- and when "Rewards:" and the amount do not both fit left of it the amount takes the label's place
		-- (Main is the window less the panel's content inset and its own 20 px)
		local mainW = w - K.PANEL_INSET_W - 20
		local centreW = rail and (mainW - railSide) or (tall and mainW or (mainW - groupW - detailW - 2 * K.GAP)) -- (hc-index: beside the rail)
		local small = tall or centreW < K.REWARD_ROOMY_W
		-- the room left of the button, Claim narrowed before the amount is crowded, "Rewards:" where it fits (H_rowNums: the
		-- rail's floor reads the same numbers)
		local buttonW, textW, withLabel = H_rowNums(centreW, small)
		local buttonH = small and 52 or 60
		if UserInputService.TouchEnabled then
			buttonH = math.max(buttonH, K.TOUCH_H) -- (F0 review, major 7) a thumb's Claim
		end
		U.RewardLabel.Visible = withLabel
		S.RewardLabelOk = withLabel
		U.RewardLabel.AnchorPoint = Vector2.new(0, 0)
		U.RewardLabel.Position = UDim2.fromOffset(16, 8)
		U.RewardAmount.AnchorPoint = Vector2.new(0, 0)
		U.RewardAmount.Position = UDim2.fromOffset(withLabel and (16 + K.REWARD_LABEL_W) or 16, 6)
		U.RewardAmount.Size = UDim2.new(0, math.max(0, withLabel and (textW - K.REWARD_LABEL_W) or textW), 0, 32)
		U.ClaimButton.Size = UDim2.fromOffset(buttonW, buttonH)
		S.RewardTextW = textW
	end
	if short then
		S.RewardLabelOk = not narrow
		S.RewardTextW = nil
	end
	if not (rail and short) then
		-- (hc-index) off the rail's short row Claim's and the amount's text sizes are the build's
		U.ClaimButton.TextSize = S.ClaimTextSize
		U.RewardAmount.TextSize = S.AmountTextSize
	end
	S.CentreW = rail and ((w - K.PANEL_INSET_W - 20) - railSide) or nil -- (renderRewards: the Fusions line beside the rail)
	H_fitCard() -- (hc-indexrail) the card's picture: the build's height, less on the short-words rail for the tags' lines
	local tileH = short and K.GROUP_TILE_H_SHORT or K.GROUP_TILE_H
	-- (kit-b U8) the strip shows a whole number of tabs: as many as fit at STRIP_TILE_MIN_W share the strip's width, so
	-- the strip's edge (and the Elements button beside it) never cuts one at rest (the owner's phone render: "UNCOMMON"
	-- half under the Elements button)
	local stripTabW = K.STRIP_TILE_W
	local stripViewW = 0
	if tall and not rail then
		local viewW = (w - K.PANEL_INSET_W - 20) - (U.ElementsButton and (K.ELEMENTS_STRIP_W + 8) or 0)
		local room = viewW - K.STRIP_PAD_L
		local n = math.max(1, math.floor((room + K.STRIP_GAP) / (K.STRIP_TILE_MIN_W + K.STRIP_GAP)))
		stripTabW = math.floor((room - (n - 1) * K.STRIP_GAP) / n)
		S.StripN, S.StripTabW, stripViewW = n, stripTabW, viewW -- (12_index_badge B) the snap and the page dots
	end
	-- (hc-index) S.TabH is the rail tab's real height (H_railTabH): H_placeRow sizes the chip and the tick from it (the
	-- 1080p column's 24, 19 and 24), revealGroupTile and the rail's clamp read it
	S.TabH = rail and H_railTabH() or (tall and (K.STRIP_H - (S.StripFoot or 12)) or tileH)
	local railTabW = K.RAIL_W - K.RAIL_PAD_L - K.RAIL_PAD_R
	local tileSize = rail and UDim2.fromOffset(railTabW, S.TabH) or (tall and UDim2.new(0, stripTabW, 1, 0) or UDim2.new(1, -10, 0, tileH))
	-- the names sit at a fixed size (never TextScaled: it shrank "Uncommon" in the strip): 20 px in the strip (and on the
	-- rail, hc-index), 24 px in the column, stepped down to NAME_MIN for a name that does not fit its row (U8 review:
	-- "Uncommon" and "Legendary" ran past the narrow column's box, and into the count in the strip). The row is one name
	-- tall from the top, so the count on the bar row below never meets it
	local tabW = rail and railTabW or (tall and stripTabW or (groupW - U.GroupPad.PaddingLeft.Offset - U.GroupPad.PaddingRight.Offset - 10))
	local nameMax = tall and 20 or 24
	local nameRoom = tabW - K.TAB_NAME_X - K.TAB_BADGE_W
	local nameSize = UDim2.new(0, nameRoom, 0, nameMax + 4)
	local function placeName(label)
		local pad = label:FindFirstChildOfClass("UIPadding") -- (the Fusions sparkle's inset)
		local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
		local size = nameMax
		while size > K.NAME_MIN do
			local w = K.MEASURE and K.MEASURE(label.Text, size, label.Font) or Theme.MeasureLabel(label, label.Text, size).X
			if inset + w + K.NAME_SPARE <= nameRoom then
				break
			end
			size = size - 1
		end
		label.Size = nameSize
		label.TextSize = size
	end
	for _, tile in pairs(S.GroupTiles) do
		tile.Button.Size = tileSize
		placeName(tile.Name)
		H_placeRow(tile)
	end
	if S.FusionTile then
		S.FusionTile.Button.Size = tileSize
		placeName(S.FusionTile.Name)
	end
	H_layoutDots(stripViewW)
	if U.ElementsButton then
		H_fitHead(w) -- (hc-index) under the rail the header's block and the title's box; off it both are put back
		if tall and not rail then
			-- (12_index_badge B) the strip's end: fixed there, so the chart's entry point never scrolls away
			U.ElementsButton.Parent = U.Groups
			U.ElementsButton.ZIndex = 1
			U.ElementsButton.AnchorPoint = Vector2.new(1, 0)
			U.ElementsButton.Position = UDim2.new(1, 0, 0, 0)
			U.ElementsButton.Size = UDim2.new(0, K.ELEMENTS_STRIP_W, 1, -(S.StripFoot or 12))
		elseif not rail then
			-- (Pitch 2 item 12_index_badge B) the column layout: the plank in the Index's header by the X (the column's foot
			-- goes to the tabs). The X sits K.HEAD_CLOSE_R px from the right on the header's middle (CloudUI's Signboard)
			local buttonH = K.HEAD_PLANK_H
			if UserInputService.TouchEnabled then
				buttonH = math.max(buttonH, K.HEAD_PLANK_TOUCH_H)
			end
			U.ElementsButton.Parent = U.Panel.Root
			U.ElementsButton.ZIndex = 8
			U.ElementsButton.AnchorPoint = Vector2.new(1, 0.5)
			U.ElementsButton.Position = UDim2.new(1, -K.HEAD_PLANK_R, 0, K.HEAD_PLANK_Y)
			U.ElementsButton.Size = UDim2.fromOffset(K.HEAD_PLANK_W, buttonH)
			U.GroupList.Size = UDim2.new(1, 0, 1, 0)
		end
		-- (Pitch 2 F0 A, look review major 5) the plank carries its swap icon, as the mock's: led here, once the plank has
		-- its size and text (placed at build time it read the text before its size)
		PixelIcon.Lead(U.ElementsButton, ICON.Swap, { Px = 18 })
	end
	local petW = (narrow or rail) and K.TILE_W_NARROW or K.TILE_W
	local petH = narrow and K.TILE_H_NARROW or K.TILE_H
	if short then
		petH = math.min(petH, K.TILE_H_SHORT)
	end
	if rail then
		-- (hc-index) two tiles a row or more beside the rail, never fewer: the grid is the centre less the well's 4 px inset
		-- each side and its own 8 + 12 px pads (109 at 568x320)
		local gridW = (w - K.PANEL_INSET_W - 20) - railSide - 8 - 20
		petW = math.max(1, math.min(petW, math.floor((gridW - K.TILE_GAP) / 2)))
	end
	U.GridLayout.CellSize = UDim2.fromOffset(petW, petH)
	S.PetH = petH
	H_fitLandTiles()
	fitHeader()
	renderFooter()
	-- (hc-index, 5b.4 task 7: found by hc_idx_turn) the reward row again when the window turns short or back: a short
	-- window's one-row box gives the line under the amount no width (S.RewardTextW nil), and a turn to a window that is
	-- not short left it shown 0 px wide until the next data refresh (the base's own). Only on a change, so a window that
	-- keeps its height renders as before. (design read, Opus stand-in for Fable) and on every run while the Fusions tab is
	-- open: the line's place beside the rail (the row or the empty card) is renderRewards' call, and the rules above hid it
	-- on a same-layout run until the next data refresh
	-- (hc-indexrail) and when the row's words change form (a PC window dragged across the floor, a turn): the line's text
	-- is renderRewards'. (fix round 1 after the Fable gate: the base's own, red in hc_idx_pc / hc_idx_turn's resize lines)
	-- and when the row's layout or its line's room changes (S.RewardTextW, "Rewards:" beside the amount): the line's box,
	-- whether it or the caption shows and the caption's place are renderRewards' too. 1920x1080 -> 1280x720 left the caption
	-- 'at 6 / 6' over the long line, 1200x700 -> 1080x700 the line one line long, 2.1 px from Claim, until the next refresh
	local rowNow = string.format("%s|%s|%s", layout, tostring(S.RewardTextW), tostring(S.RewardLabelOk))
	if renderRewards and ((S.LaidShort ~= nil and S.LaidShort ~= short) or (S.LaidBrief ~= nil and S.LaidBrief ~= brief)
		or (S.LaidRow ~= nil and S.LaidRow ~= rowNow) or S.GroupId == FUSIONS) then
		safe("rewards", renderRewards)
	end
	S.LaidShort = short
	S.LaidBrief = brief
	S.LaidRow = rowNow
	-- (hc-index, 5b.2) the tabs' canvas on a layout change: the lane sets it, the engine is not relied on (the mock clamps
	-- nothing, and a strip's X left in the list would draw the rail's tabs shifted, a rail's Y lift the strip's). On a
	-- switch (0, 0) and then the open tab shown whole; on a same-layout run the rail keeps its place, Y clamped
	local list = U.GroupList
	if switched then
		list.CanvasPosition = Vector2.new(0, 0)
		if S.GroupId and revealGroupTile then
			safe("reveal", revealGroupTile, S.GroupId)
		end
	elseif rail then
		H_clampRail()
	end
	H_placeMarks() -- (fix round) the marker's icons by their drawn cells at this scale
	H_paintMarkers()
end

----------------------------------------------------------------------
-- Back button (gamepad B) while the window is open
----------------------------------------------------------------------
local function onBackAction(_name, inputState)
	if inputState == Enum.UserInputState.Begin and S.Open then
		if U.ElementsWin and U.ElementsWin.IsOpen() then
			U.ElementsWin.Close() -- (12_elements) back to the Index first
		else
			IndexController.Close()
		end
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function syncBackBinding()
	if S.Open == S.BackBound then
		return
	end
	S.BackBound = S.Open
	if S.Open then
		local ok, err = pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, onBackAction, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		end)
		if not ok then
			warnOnce("bind back", err)
		end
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

----------------------------------------------------------------------
-- Group list (left)
-- (refreshAll, selectGroup, selectPet, renderDetail, showElements, revealGroupTile, H_paintTab and syncTouch are declared
-- over relayout, which reveals the open tab after a layout switch: hc-index)
----------------------------------------------------------------------

local function buildGroupTile(group, index)
	local color = rarityColor(group.Rarity)
	local accent = rarityAccent(group.Rarity)
	local tile = { Group = group, Lip = color }
	local button = Util.Create("TextButton", {
		Name = "Group_" .. group.Id,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		Size = UDim2.new(1, -10, 0, K.GROUP_TILE_H),
		LayoutOrder = index,
		Parent = U.GroupList,
	})
	-- (kit-b U8) a signboard tab: a stone tab, the rarity on its lip (refreshGroupTiles gold-faces the selected one)
	CloudUI.SignBlock(button, "Stone", { Face = SIGN.Tile, LipColor = color, Pad = false })
	button:SetAttribute("Rarity", group.Rarity)
	-- name on top, then a slim progress bar with the "3/6" count at its right end (kit-b U6: a card name is a Heading, the
	-- Title face's capitals would not fit "LEGENDARY" in the narrow phone tile); U8: brown on the stone at a fixed size
	-- (relayout: 24 px in the column, 20 in the strip, smaller when a name needs it; its row stops at the badge corner)
	tile.Name = makeText(button, "GroupName", group.Rarity, "Heading", 24, INK, {
		Position = UDim2.fromOffset(K.TAB_NAME_X, 2),
		Size = UDim2.new(1, -(K.TAB_NAME_X + K.TAB_BADGE_W), 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	})
	tile.Progress = makeText(button, "Progress", "0/0", "Heading", 19, MUTED, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -7),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 2,
	})
	-- (LOOK-ui, kitb-look1: every bar in the block-bar language) one small block per pet of the group (H.blockCount), the
	-- found ones in the rarity's colour
	tile.Blocks = SignKit.FitBlocks(button, {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -80, 0, 12),
		Count = H_blockCount(#(group.Pets or {})),
		Gap = 2,
		Weight = "Bar",
		Fill = accent,
		FillLip = Theme.Darken(accent, 0.25),
		ZIndex = 2,
	})
	-- (Pitch 2 item 12_index_badge, the owner's pick B "Reward on the row") no badge on the title row (it poked over the
	-- tab and the list clipped it): a waiting reward is a gold token chip "+800" in the count's place (gold: it is tokens),
	-- a claimed group a grass check there. relayout sizes and places both; refreshGroupTiles shows one or the other
	tile.Reward = makeText(button, "Reward", "", "Heading", 18, INK, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -6),
		Size = UDim2.fromOffset(84, 24),
		Visible = false,
		ZIndex = 3,
	})
	CloudUI.SignBlock(tile.Reward, "Selected", { Face = GOLD, LipColor = SIGN.GoldLip, EdgePx = 2, LipPx = 3 })
	PixelIcon.Lead(tile.Reward, "token", { Px = 18 })
	tile.Claimed = makeFrame(button, "Claimed", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -6),
		Size = UDim2.fromOffset(24, 24),
		Visible = false,
		ZIndex = 3,
	})
	CloudUI.SignBlock(tile.Claimed, "Stone", { Face = SIGN.Grass, LipColor = SIGN.GrassLip, EdgePx = 2, LipPx = 3, Pad = false })
	tile.ClaimedMark = PixelIcon.New(tile.Claimed, ICON.Check, 18, INK)
	if tile.ClaimedMark then
		tile.ClaimedMark.Position = UDim2.fromOffset(3, 1)
		tile.ClaimedMark.ZIndex = 4
		for _, c in ipairs(tile.ClaimedMark:GetChildren()) do
			if c:IsA("GuiObject") then
				c.ZIndex = 4
			end
		end
	end
	tile.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = button })
	button.MouseEnter:Connect(function()
		tween(tile.Pop, 0.12, { Scale = 1.03 })
	end)
	button.MouseLeave:Connect(function()
		tween(tile.Pop, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		safe("select group", selectGroup, group.Id, true)
	end)
	tile.Button = button
	S.GroupTiles[group.Id] = tile
	return tile
end

-- The "Fusions" tile under the rarity groups (not a reward group): the player's hybrids and Golden / Rainbow copies.
local function buildFusionTile(index)
	local tile = { Lip = FUSION_COLOR }
	local button = Util.Create("TextButton", {
		Name = "Group_" .. FUSIONS,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		Size = UDim2.new(1, -10, 0, K.GROUP_TILE_H),
		LayoutOrder = index,
		Parent = U.GroupList,
	})
	-- (kit-b U8) the same signboard tab, the fusion violet on its lip and the sparkle before the name
	CloudUI.SignBlock(button, "Stone", { Face = SIGN.Tile, LipColor = FUSION_COLOR, Pad = false })
	tile.Name = makeText(button, "GroupName", "Fusions", "Heading", 24, INK, { -- (a card name, like the rarity tiles)
		Position = UDim2.fromOffset(K.TAB_NAME_X, 2),
		Size = UDim2.new(1, -(K.TAB_NAME_X + K.TAB_BADGE_W), 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	})
	PixelIcon.Lead(tile.Name, ICON.Sparkle)
	tile.Progress = makeText(button, "Progress", "", "Heading", 19, MUTED, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -7),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	})
	tile.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = button })
	button.MouseEnter:Connect(function()
		tween(tile.Pop, 0.12, { Scale = 1.03 })
	end)
	button.MouseLeave:Connect(function()
		tween(tile.Pop, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		safe("select group", selectGroup, FUSIONS, true)
	end)
	tile.Button = button
	S.FusionTile = tile
	return tile
end

-- (kit-b U8) a tab's look: stone, or gold-faced with the ink edge when it is the shown group; the lip keeps its rarity
function H_paintTab(tile, selected)
	CloudUI.SignBlock(tile.Button, "Stone", {
		Face = selected and SIGN.Selected or SIGN.Tile,
		Edge = selected and INK or nil,
		LipColor = tile.Lip,
		Pad = false,
	})
	tile.Button:SetAttribute("Selected", selected)
end

local function refreshGroupTiles()
	for _, group in ipairs(S.Groups) do
		local tile = S.GroupTiles[group.Id]
		if tile then
			local found, total, complete, claimed, claimable = groupStatus(group)
			tile.Progress.Text = string.format("%d/%d", found, total)
			H_fillBlocks(tile.Blocks, found, total)
			local selected = S.GroupId == group.Id
			H_paintTab(tile, selected)
			-- (12_index_badge B) the count, the waiting reward's chip or the claimed check: one of them on the bar row
			local state = claimable and "Reward" or (claimed and "Claimed" or "Count")
			tile.Reward.Text = "+" .. Theme.Short(rewardTokens(group))
			tile.Reward.Visible = state == "Reward"
			tile.Claimed.Visible = state == "Claimed"
			tile.Progress.Visible = state == "Count"
			tile.Button:SetAttribute("RowState", state)
			if tile.State ~= state or tile.RewardText ~= tile.Reward.Text then
				tile.State, tile.RewardText = state, tile.Reward.Text
				H_placeRow(tile)
			end
			tile.Progress.TextColor3 = complete and INK or MUTED
		end
	end
	local fusionTile = S.FusionTile
	if fusionTile then
		local n = #fusionKeys()
		fusionTile.Progress.Text = n == 1 and "1 fused pet" or (n .. " fused pets")
		H_paintTab(fusionTile, S.GroupId == FUSIONS)
	end
	H_paintMarkers() -- (hc-index) a reward that comes or goes shows or drops its marker
end

----------------------------------------------------------------------
-- Pet grid (centre)
----------------------------------------------------------------------
local function destroyTileViewport(tile)
	if tile.Viewport then
		pcall(tile.Viewport.Destroy)
		tile.Viewport = nil
	end
end

local function paintTile(tile)
	local def = tile.Def
	local discovered = State.IsDiscovered(def.Id)
	local selected = S.PetId == def.Id
	-- (kit-b U8) the Pets window's card: stone, the selected one gold-faced with the ink edge, the rarity on the lip
	CloudUI.SignBlock(tile.Button, "Stone", {
		Face = selected and SIGN.Selected or SIGN.Tile,
		Edge = selected and INK or nil,
		LipColor = rarityColor(def.Rarity),
		LipPx = K.TILE_LIP,
		Pad = false,
	})
	tile.Button:SetAttribute("Rarity", def.Rarity)
	if discovered then
		-- fused copies show the pet's own name: the chip carries the tier ("Golden Pebble Pup" needs three lines)
		if tile.FusionChip and not isHybridKey(def.Id, def) then
			tile.Caption.Text = def.Name or def.DisplayName
		else
			tile.Caption.Text = def.DisplayName or def.Name
		end
		tile.Caption.TextColor3 = INK
	else
		tile.Caption.Text = "???"
		tile.Caption.TextColor3 = MUTED
	end
	if tile.Viewport then
		local frame = tile.Viewport.Frame
		if frame then
			frame.ImageColor3 = discovered and Color3.new(1, 1, 1) or SILHOUETTE
		end
		local best = discovered and type(State.BestStage) == "function" and (tonumber(State.BestStage(def.Id)) or 0) or 0
		if tile.BuiltDiscovered ~= discovered or (tile.BuiltStage ~= nil and tile.BuiltStage ~= best) then
			-- the pet was just discovered (or evolved): rebuild with the new settings
			destroyTileViewport(tile)
		elseif discovered then
			tile.Viewport.SetAnimated(selected or tile.Hover)
		end
	end
	-- element badge, only once discovered (the tile has room for one; the detail card lists them all)
	local elements = discovered and elementsOf(def) or {}
	if #elements > 1 then
		elements = { elements[1] }
	end
	local key = table.concat(elements, ",")
	if tile.ElementKey ~= key then
		tile.ElementKey = key
		for _, child in ipairs(tile.Elements:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		-- (kit-b, owner's reskin rule: the tile names its element as before kit B) the element's name on its stone tag
		-- after a stripe of its colour (CloudUI.ElementChip Icon = false). (LOOK-ui, kitb-look1: "Nature" ran 5 px past a
		-- 91 px card with the icon square before it; the square and "Celestial" at 18 px never fit one card) the icon is in
		-- the detail's chip
		for i, element in ipairs(elements) do
			local chip = CloudUI.ElementChip(tile.Elements, element, 26, {
				Label = element,
				TextSize = 18,
				Role = "Heading",
				Icon = false,
				Name = "Element_" .. element,
				LayoutOrder = i,
				ZIndex = 4,
			})
			if not chip then
				elementPill(tile.Elements, element, 18, i)
			end
		end
	end
	-- fused pets: a tier / hybrid chip (top-right) and the copy's level
	if tile.FusionChip then
		local tier = tierOfKey(def.Id, def)
		local hybrid = isHybridKey(def.Id, def)
		tile.FusionChip.Visible = hybrid or tier ~= "Normal"
		tile.FusionChip.BackgroundColor3 = hybrid and FUSION_COLOR or (TIER_COLORS[tier] or GOLD)
		tile.FusionText.Text = hybrid and "H" or (tier == "Rainbow" and "R" or "G")
		tile.FusionText.TextColor3 = Theme.TextOn(tile.FusionChip.BackgroundColor3)
		local level = petLevelOf(def.Id)
		tile.LevelTag.Text = "Lv " .. level
		tile.LevelTag.Visible = level > 1
	end
end

local function buildTileViewport(tile)
	local def = tile.Def
	local discovered = State.IsDiscovered(def.Id)
	-- Phase 5 (3.7): the best stage over the owned copies of this pet (undiscovered: 0); evolved = Low
	local stage = discovered and type(State.BestStage) == "function" and (tonumber(State.BestStage(def.Id)) or 0) or 0
	local top = S.PortraitTop or 0 -- (fix round B r1) the portrait clear of the element tag (H_seatPortraits)
	local handle = CloudUI.PetViewport(tile.Art, def, UDim2.new(1, 0, 1, -top), {
		Position = UDim2.fromOffset(0, top),
		Animate = false,
		Spin = discovered and "sway" or "none",
		Evolved = stage >= 1 and stage or nil,
		Detail = stage >= 1 and "Low" or nil,
		ZIndex = 3,
	})
	tile.BuiltStage = stage
	if not handle then
		return
	end
	if handle.Frame then
		handle.Frame.ImageColor3 = discovered and Color3.new(1, 1, 1) or SILHOUETTE
	end
	tile.Viewport = handle
	tile.BuiltDiscovered = discovered
	if discovered and (S.PetId == def.Id or tile.Hover) then
		handle.SetAnimated(true)
	end
end

-- Attaches the missing viewports while the window is open, under the per-frame time budget (K.TILE_BUDGET).
local function fillViewports()
	if S.Filling then
		return
	end
	S.Filling = true
	task.spawn(function()
		task.wait() -- the frame that opens the window already builds it (and the detail card's pet)
		while S.Open do
			local built, start, more = 0, os.clock(), false
			for _, id in ipairs(S.TileOrder) do
				local tile = S.Tiles[id]
				if tile and not tile.Viewport and tile.Button.Parent and (built >= K.TILES_MAX or (built > 0 and os.clock() - start >= K.TILE_BUDGET)) then
					more = true
					break
				end
				if tile and not tile.Viewport and tile.Button.Parent then
					local ok, err = pcall(buildTileViewport, tile)
					if not ok or not tile.Viewport then
						-- never retry a broken build every frame: park a no-op handle
						if not ok then
							warnOnce("tile viewport", err)
						end
						tile.Viewport = { Destroy = function() end, SetAnimated = function() end }
						tile.BuiltDiscovered = State.IsDiscovered(id)
					end
					built = built + 1
				end
			end
			if not more then
				break
			end
			task.wait()
		end
		S.Filling = false
	end)
end

local function clearTiles()
	for _, tile in pairs(S.Tiles) do
		destroyTileViewport(tile)
		tile.Button:Destroy()
	end
	S.Tiles = {}
	S.TileOrder = {}
end

local function buildTile(def, index)
	local tile = { Def = def, Hover = false }
	local button = Util.Create("TextButton", {
		Name = "IndexPet_" .. def.Id,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		LayoutOrder = index,
		Parent = U.Grid,
	})
	tile.Button = button
	-- (kit-b U8) the pet stands in its light well (paintTile paints the card and its rarity lip)
	tile.Art = makeFrame(button, "Art", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.new(1, -8, 1, -K.TILE_ART_FOOT),
		BackgroundTransparency = 0,
		BackgroundColor3 = SIGN.PetWell,
		ZIndex = 2,
	})
	local band = makeFrame(button, "NameBand", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -(K.TILE_LIP + 1)),
		Size = UDim2.new(1, -10, 0, 40),
		ZIndex = 3,
	})
	-- 18 design px on up to two lines: never under 14 px at the phone scale (readability rule)
	tile.Caption = makeText(band, "Caption", "???", "Heading", 18, INK, {
		Position = UDim2.fromOffset(3, 0),
		Size = UDim2.new(1, -6, 1, 0),
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LineHeight = 0.92,
		ZIndex = 4,
	})
	tile.Elements = makeFrame(button, "Elements", {
		Position = UDim2.fromOffset(7, 7), -- (LOOK-ui) where the Pets card's corner chip sits
		Size = UDim2.new(1, -14, 0, 28),
		ZIndex = 4,
	})
	listLayout(tile.Elements, Enum.FillDirection.Horizontal, 3, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	if S.GroupId == FUSIONS then
		local chip = makeFrame(button, "FusionBadge", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -7, 0, 7),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 0,
			BackgroundColor3 = FUSION_COLOR,
			ZIndex = 5,
		})
		edge(chip, SIGN.Wood, 2)
		tile.FusionChip = chip
		tile.FusionText = makeText(chip, "Mark", "", "Button", 18, INK, { Size = UDim2.new(1, 0, 1, 0), ZIndex = 6 })
		tile.LevelTag = makeText(button, "LevelTag", "", "Heading", 18, INK, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -8, 1, -48),
			Size = UDim2.fromOffset(70, 22),
			TextXAlignment = Enum.TextXAlignment.Right,
			Visible = false,
			ZIndex = 5,
		})
	end
	tile.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = button })
	button.MouseEnter:Connect(function()
		tile.Hover = true
		tween(tile.Pop, 0.12, { Scale = 1.03 })
		if tile.Viewport and tile.BuiltDiscovered then
			tile.Viewport.SetAnimated(true)
		end
	end)
	button.MouseLeave:Connect(function()
		tile.Hover = false
		tween(tile.Pop, 0.12, { Scale = 1 })
		if tile.Viewport and tile.BuiltDiscovered then
			tile.Viewport.SetAnimated(S.PetId == def.Id)
		end
	end)
	button.Activated:Connect(function()
		safe("select pet", selectPet, def.Id)
	end)
	S.Tiles[def.Id] = tile
	table.insert(S.TileOrder, def.Id)
	paintTile(tile)
	return tile
end

local function refreshTiles()
	for _, tile in pairs(S.Tiles) do
		paintTile(tile)
	end
	fillViewports()
end

local function renderHeader()
	if S.GroupId == FUSIONS then
		local n = #S.TileOrder
		U.GroupTitle.Text = "Fusions"
		PixelIcon.Mark(U.GroupTitle, ICON.Sparkle) -- (kit-b U7b)
		U.GroupTitle.TextColor3 = INK
		SignKit.SetBlockCount(U.HeaderBlocks, 1, FUSION_COLOR, Theme.Darken(FUSION_COLOR, 0.25))
		SignKit.FillBlocks(U.HeaderBlocks, n > 0 and 1 or 0)
		U.HeaderCount.Text = n == 1 and "1 fused pet" or (n .. " fused pets")
		fitHeader()
		return
	end
	local group = S.GroupById[S.GroupId]
	if not group then
		return
	end
	local found, total, complete = groupStatus(group)
	local accent = rarityAccent(group.Rarity)
	U.GroupTitle.Text = group.Rarity .. " Pets"
	PixelIcon.Mark(U.GroupTitle, nil)
	U.GroupTitle.TextColor3 = INK
	local lit = complete and SIGN.Grass or accent
	SignKit.SetBlockCount(U.HeaderBlocks, H_blockCount(total), lit, complete and SIGN.GrassLip or Theme.Darken(lit, 0.25))
	H_fillBlocks(U.HeaderBlocks, found, total)
	U.HeaderCount.Text = string.format("%d/%d", found, total)
	fitHeader()
end

-- (design read, Opus stand-in for Fable, owner decision 16; 5b.3 point 2 as ruled) beside the rail on a short window the
-- Fusions how-to line the reward row cannot hold goes under the empty Fusions card's title: the card's Body carries it,
-- fitted by measure in the well beside the rail (from its own 19 down to 14 screen px, as many lines as the well holds
-- under the title's box and the list's gap), whole or not at all. `line` the row's text, or nil: the card's own Body as
-- built (shown where the window is not short, the base's rule). -> true where the card carries the line
local function H_cardLine(line)
	local card = U.FusionEmpty
	local body = card and card:FindFirstChild("Body")
	local title = card and card:FindFirstChild("Title")
	if not (body and title) then
		return false
	end
	local E = S.EmptyBody or { Text = body.Text, Size = body.TextSize, Box = body.Size, Auto = body.AutomaticSize, TitleBox = title.Size }
	S.EmptyBody = E
	body.Text, body.TextSize, body.Size, body.AutomaticSize = E.Text, E.Size, E.Box, E.Auto
	title.Size = E.TitleBox
	body.Visible = not S.Short
	if not (line and S.Rail and S.Short and card.Visible and S.CentreW and S.RailViewH) then
		return false
	end
	local list = card:FindFirstChildOfClass("UIListLayout")
	-- while it carries the line the title's box is its own text's height (its 4 px of air, as the tabs' names have),
	-- and the Body's box exactly its lines (no automatic size: the box is the measure's)
	local titleH = title.TextSize + 4
	-- the well beside the rail on a short window: the rail's height less the reward row and its 8 (no group header)
	local room = S.RailViewH - (K.REWARD_H_SHORT + 8) - titleH - (list and list.Padding.Offset or 0)
	local width = S.CentreW * E.Box.X.Scale + E.Box.X.Offset
	local scale = math.max((U.Fit and U.Fit.Scale) or 1, 0.01)
	body.Text = line
	for size = E.Size, math.ceil(14 / scale), -1 do
		body.TextSize = size
		local ok, lines = H_wrapFits(body, width, math.floor(room / size))
		if ok then
			body.AutomaticSize = Enum.AutomaticSize.None
			body.Size = UDim2.new(E.Box.X.Scale, E.Box.X.Offset, 0, lines * size)
			title.Size = UDim2.new(E.TitleBox.X.Scale, E.TitleBox.X.Offset, 0, titleH)
			body.Visible = true
			return true
		end
	end
	body.Text, body.TextSize = E.Text, E.Size
	return false
end

function renderRewards() -- (declared with relayout's forward names: hc-index re-renders the row on a turn)
	if S.GroupId == FUSIONS then
		-- fusions are not a reward group: how to fuse, and the way to the Fusion Machine (or to the Home window
		-- that builds it / shows the prestige progress)
		local home = homeOf()
		local machine = hasFusionMachine()
		local stars = tonumber(home.Prestige) or 0
		U.RewardLabel.Visible = false
		U.RewardAmount.Visible = false
		U.AmountCaption.Visible = false
		U.RewardSub.Visible = true
		local compact = S.Short or S.Tall
		U.RewardSub.Position = UDim2.fromOffset(16, compact and 4 or 8)
		U.RewardSub.Size = UDim2.new(1, -(compact and 182 or 230), 1, compact and -8 or -16)
		if S.RewardTextW and not S.Short then
			-- (the same room as the reward line: left of the button)
			U.RewardSub.Size = UDim2.new(0, S.RewardTextW, 1, compact and -8 or -16)
		end
		local lines = S.ShortWords and FUSION_SHORT or FUSION_LINE -- (hc-indexrail, decision 26 C) the short words
		if machine then
			U.RewardSub.Text = lines.Machine
		elseif stars >= 1 then
			U.RewardSub.Text = lines.Build
		else
			U.RewardSub.Text = lines.Prestige
		end
		U.RewardSub.TextColor3 = MUTED
		local carried = false
		if S.Rail and S.Short then
			-- (hc-index, 5b.3 point 2) beside the rail the line shows only where it reads whole (14 screen px or more), left of
			-- the button. (design read, Opus stand-in for Fable: hidden it left a new player's green "My Home" with no reason
			-- at 568 to 740 px, and the empty card on a short window says only "No fused pets yet") as many lines as the row's
			-- box holds (54 design px: three at 18, as the base draws this row), else under the empty card's title
			-- (H_cardLine); the row is the green button alone only where neither holds it (fused pets fill the grid)
			local boxW = (S.CentreW or 0) - 16 - (U.ClaimButton.Size.X.Offset + 14 + 10)
			local boxH = K.REWARD_H_SHORT - 8
			U.RewardSub.Size = UDim2.new(0, math.max(0, boxW), 1, -8)
			U.RewardSub.Visible = (H_wrapFits(U.RewardSub, boxW, math.max(1, math.floor(boxH / U.RewardSub.TextSize))))
			carried = not U.RewardSub.Visible and H_cardLine(U.RewardSub.Text)
		end
		if not carried then
			H_cardLine(nil)
		end
		local button = U.ClaimButton
		button.Text = machine and "Fuse pets" or "My Home"
		CloudUI.SetStyle(button, "Green") -- (kit-b U8) the tab's one main action
		CloudUI.SetDisabled(button, false)
		return
	end
	local group = S.GroupById[S.GroupId]
	if not group then
		return
	end
	-- back from the Fusions tab: the reward box's own layout
	U.RewardAmount.Visible = true
	U.RewardLabel.Visible = S.RewardLabelOk ~= false
	-- (the line under the amount, two lines at most, only when it is wide enough to read)
	local subW = S.RewardTextW
	U.RewardSub.Visible = not S.Short and subW ~= nil and subW >= K.REWARD_SUB_MIN_W
	U.RewardSub.Position = UDim2.fromOffset(16, 44)
	U.RewardSub.Size = UDim2.new(0, subW or 0, 0, K.REWARD_SUB_H)
	local found, total, complete, claimed, claimable = groupStatus(group)
	U.RewardAmount.Text = commas(rewardTokens(group))
	-- the short caption under the amount where the long line has no room (not on a short window's one-row box)
	local capOn = not U.RewardSub.Visible and not S.Short and not claimed and not claimable
	U.AmountCaption.Visible = capOn
	if capOn then
		U.AmountCaption.Text = string.format("at %d / %d", total, total)
		local pad = U.RewardAmount:FindFirstChildOfClass("UIPadding")
		local ax = U.RewardAmount.Position.X.Offset + (pad and pad.PaddingLeft.Offset or 0)
		U.AmountCaption.Position = UDim2.fromOffset(ax, U.RewardAmount.Position.Y.Offset + 36)
		U.AmountCaption.Size = UDim2.fromOffset(math.max(60, (S.RewardTextW or 160) - (ax - 16)), 22)
	end
	local button = U.ClaimButton
	local pending = S.ClaimPending == group.Id and not claimed
	local state = (claimed and "claimed") or (pending and "pending") or (claimable and "claimable") or nil
	U.RewardSub.Text = H_subText(group, found, total, state, S.ShortWords) -- (one copy of the words: the rail's floor measures them)
	if claimed then
		button.Text = "Claimed"
		CloudUI.SetStyle(button, "Gray")
		CloudUI.SetDisabled(button, true)
	elseif pending then
		button.Text = "..."
		CloudUI.SetStyle(button, "Green")
		CloudUI.SetDisabled(button, true)
	elseif claimable then
		button.Text = "Claim"
		CloudUI.SetStyle(button, "Green")
		CloudUI.SetDisabled(button, false)
	else
		button.Text = "Claim"
		CloudUI.SetStyle(button, "Gray")
		CloudUI.SetDisabled(button, true)
	end
	U.RewardSub.TextColor3 = claimable and INK or MUTED
	-- (kit-b U8) no glow pulses behind the button any more: a waiting reward is the green CLAIM block and the tab's red "!"
end

----------------------------------------------------------------------
-- Detail card (right)
----------------------------------------------------------------------
local function clearDetailPills()
	for _, pill in ipairs(S.DetailPills) do
		if pill.Parent then
			pill:Destroy()
		end
	end
	S.DetailPills = {}
end

function renderDetail()
	local def = S.PetId and defOf(S.PetId) or nil
	if not def then
		U.DetailBody.Visible = false
		U.DetailEmpty.Visible = true
		if S.DetailViewport then
			pcall(S.DetailViewport.Destroy)
			S.DetailViewport = nil
			S.DetailKey = nil
		end
		return
	end
	U.DetailBody.Visible = true
	U.DetailEmpty.Visible = false
	local discovered = State.IsDiscovered(def.Id)

	-- viewport: spinning when discovered, a still black silhouette otherwise
	local best = discovered and type(State.BestStage) == "function" and (tonumber(State.BestStage(def.Id)) or 0) or 0
	local key = def.Id .. "|" .. tostring(discovered) .. "|" .. best
	if S.DetailKey ~= key then
		if S.DetailViewport then
			pcall(S.DetailViewport.Destroy)
			S.DetailViewport = nil
		end
		local ok, handle = pcall(CloudUI.PetViewport, U.ViewHolder, def, UDim2.new(1, 0, 1, 0), {
			Animate = discovered,
			Spin = discovered and "spin" or "none",
			Evolved = best >= 1 and best or nil, -- Phase 5 (3.7): your best copy's look
			Detail = best >= 1 and "Low" or nil,
			ZIndex = 4,
		})
		if ok and handle then
			S.DetailViewport = handle
			if handle.Frame then
				handle.Frame.ImageColor3 = discovered and Color3.new(1, 1, 1) or SILHOUETTE
			end
		else
			warnOnce("detail viewport", handle)
		end
		S.DetailKey = key
	end
	U.Mystery.Visible = not discovered

	-- Stormfang (the player's own creature) shows its 2D art once discovered
	local art = Config.Art and Config.Art.StormfangImage
	U.Banner.Visible = discovered and def.Id == "stormfang" and type(art) == "string" and art ~= ""
	if U.Banner.Visible then
		U.Banner.Image = art
	end

	U.Name.Text = discovered and (def.DisplayName or def.Name) or "???"
	local tier = tierOfKey(def.Id, def)
	local hybrid = isHybridKey(def.Id, def)
	local fused = hybrid or tier ~= "Normal"
	U.Name.TextColor3 = discovered and INK or MUTED

	-- meta: rarity, element and role pills (rebuilt only when they change)
	local elements = discovered and elementsOf(def) or {}
	local role = discovered and def.Role or nil
	local pillKey = tostring(def.Rarity) .. "|" .. table.concat(elements, ",") .. "|" .. tostring(role) .. "|" .. tier .. "|" .. tostring(hybrid)
	if S.PillKey ~= pillKey then
		S.PillKey = pillKey
		clearDetailPills()
		local rarityPill = readablePill(def.Rarity, rarityColor(def.Rarity), U.Meta)
		rarityPill.LayoutOrder = 1
		table.insert(S.DetailPills, rarityPill)
		if tier ~= "Normal" then
			local tierPill = readablePill(tier, TIER_COLORS[tier] or GOLD, U.Meta)
			tierPill.LayoutOrder = 2
			table.insert(S.DetailPills, tierPill)
		end
		if hybrid then
			local hybridPill = readablePill("Hybrid", FUSION_COLOR, U.Meta)
			hybridPill.LayoutOrder = 3
			table.insert(S.DetailPills, hybridPill)
		end
		for i, element in ipairs(elements) do
			table.insert(S.DetailPills, elementPill(U.Meta, element, 18, 1 + i))
		end
		if role then
			local rolePill = readablePill(role, ROLE_COLORS[role] or SIGN.Sky, U.Meta)
			rolePill.LayoutOrder = 50
			table.insert(S.DetailPills, rolePill)
		end
	end
	H_fitCard() -- (hc-indexrail) the tags' widths and lines, and the one picture, on the short-words rail
	U.RoleBlurb.Visible = role ~= nil
	if role then
		local blurbs = PetCatalog.RoleBlurbs or {}
		U.RoleBlurb.Text = blurbs[role] or ""
	end

	-- stats: real numbers once discovered, locked "?" rows before
	local stats = nil
	if discovered and fused and type(PetCatalog.StatsOf) == "function" then
		-- a fused copy: its stats at its own level x its tier (a hybrid's merged stats)
		local level = petLevelOf(def.Id)
		local ok, result = pcall(PetCatalog.StatsOf, def, level)
		if ok and type(result) == "table" then
			stats = withBattleStats(result, def, level)
		end
	elseif discovered and type(PetCatalog.GetStats) == "function" then
		local ok, result = pcall(PetCatalog.GetStats, def.Id, 1)
		if ok and type(result) == "table" then
			stats = withBattleStats(result, def.Id, 1)
		end
	end
	local maxes = statMax()
	for statKey, row in pairs(U.StatRows) do
		local value = stats and stats[statKey]
		if type(value) == "number" then
			row.Value.Text = commas(math.floor(value + 0.5))
			row.Value.TextColor3 = INK
			-- (a stat above zero lights one block at least)
			SignKit.FillBlocks(row.Fill, math.max(value > 0 and 1 or 0, math.floor(Util.Clamp(value / (maxes[statKey] or 1), 0, 1) * 5 + 0.5)))
		else
			row.Value.Text = "?"
			row.Value.TextColor3 = MUTED
			SignKit.FillBlocks(row.Fill, 0)
		end
	end

	-- special attack
	local special = discovered and type(def.Special) == "table" and def.Special or nil
	U.Special.Visible = special ~= nil
	if special then
		U.SpecialName.Text = tostring(special.Name or "Special")
		U.SpecialKind.Text = tostring(special.Kind or "")
		U.SpecialKind.Visible = special.Kind ~= nil
	end

	-- element matchups
	local matchups = {}
	for _, element in ipairs(elements) do
		local text = matchupText(element)
		if text ~= "" then
			table.insert(matchups, element .. ": " .. text)
		end
	end
	U.Matchup.Visible = #matchups > 0
	U.Matchup.Text = table.concat(matchups, "\n")

	-- blurb or how to find it
	if discovered then
		local text = tostring(def.Blurb or "")
		if hybrid then
			-- PetKeys' hybrid blurb names both parents ("A fusion of Maple Fox and Storm Tabby.")
			text = text .. " One of a kind: its parents' average stats x1.2."
		elseif tier ~= "Normal" then
			text = "A " .. tier .. " copy: x" .. (tier == "Rainbow" and "2.5" or "1.5") .. " stats and perks. " .. text
		end
		U.Info.Text = text
		U.Info.TextColor3 = INK
		local owned = State.OwnedCount(def.Id)
		U.Owned.Visible = true
		if owned > 0 and fused then
			U.Owned.Text = "Lv " .. petLevelOf(def.Id) .. "   " .. string.char(226, 128, 162) .. "   You own x" .. owned
			U.Owned.TextColor3 = INK
		elseif owned > 0 then
			U.Owned.Text = "You own x" .. owned
			U.Owned.TextColor3 = INK
		else
			U.Owned.Text = "Discovered"
			U.Owned.TextColor3 = MUTED
		end
	else
		local where = sourcesText(def)
		if def.Rarity == "Secret" then
			U.Info.Text = "A Secret pet. Summon it at the Storm Altar, or hatch it from the Celestial Roulette."
		elseif where then
			U.Info.Text = "Not discovered yet. Found in: " .. where .. "."
		else
			U.Info.Text = "Not discovered yet."
		end
		U.Info.TextColor3 = MUTED
		U.Owned.Visible = false
	end
end

----------------------------------------------------------------------
-- Selection
----------------------------------------------------------------------
function selectPet(petId)
	S.PetId = petId
	for _, tile in pairs(S.Tiles) do
		paintTile(tile)
	end
	renderDetail()
end

-- scrolls the group list so the tile of `groupId` is in view (Open("Fusions") on a short screen)
function revealGroupTile(groupId)
	local list = U.GroupList
	local index = nil
	if groupId == FUSIONS then
		index = #S.Groups + 1
	else
		for i, group in ipairs(S.Groups) do
			if group.Id == groupId then
				index = i
			end
		end
	end
	if not list or not index then
		return
	end
	if S.Rail then
		-- (hc-index) the rail: a tab whole in view stays put; else it is brought whole into view, in the canvas's own unit
		-- (H_stripUnit("Y")) with the rail's real tab height, gap and padding. Up: the tab at the top padding. (design read,
		-- Opus stand-in for Fable, owner decision 16: the smallest move left a tab revealed at the foot flush on it with the
		-- next one wholly hidden, so nothing said "more", and cut the top tab wherever it fell) down: by whole tabs, to the
		-- one place where this tab is the last whole one, so the view starts on a whole tab and the foot shows the next tab
		-- cut as with the rail at its top (the cue); at most one tab's step past the smallest move, never by a timer
		local g = H_railGeom()
		if not g then
			return
		end
		local unit = H_stripUnit("Y")
		local pitch = g.TabH + K.RAIL_TAB_GAP
		local top = K.RAIL_PAD_T + (index - 1) * pitch
		local bottom = top + g.TabH
		local y = list.CanvasPosition.Y / unit
		local want = y
		if top < y - 0.01 then
			want = top - K.RAIL_PAD_T
		elseif bottom > y + g.View + 0.01 then
			-- the whole tabs a view holds from a whole-tab place (the rail at its top shows as many)
			local whole = math.floor((g.View - K.RAIL_PAD_T - g.TabH) / pitch) + 1
			want = (whole >= 1) and (index - whole) * pitch or (bottom + K.RAIL_PAD_B - g.View)
		end
		want = math.max(0, math.min(want, g.MaxY))
		if math.abs(want - y) > 0.01 or list.CanvasPosition.X ~= 0 then
			list.CanvasPosition = Vector2.new(0, want * unit)
		end
		return
	end
	if S.Tall then
		-- (playtest 2026-11-28 C41) the sideways strip of the portrait layout pages to the selected tab when it is out of
		-- view ('MYTHIC PETS 2/4' showed with the Common / Uncommon tabs in the strip); a tab in view stays put
		if not S.StripTabW then
			return
		end
		local unit = H_stripUnit()
		local pitch = S.StripTabW + K.STRIP_GAP
		local n = math.max(1, S.StripN or 1)
		local first = math.floor(list.CanvasPosition.X / unit / pitch + 0.5)
		if index - 1 >= first and index - 1 < first + n then
			return
		end
		local last = math.max(0, H_tabCount() - n)
		local want = math.min(last, math.floor((index - 1) / n) * n) * pitch * unit
		list.CanvasPosition = Vector2.new(want, list.CanvasPosition.Y)
		return
	end
	-- CanvasPosition is in the list's own (pre-UIScale) pixels, like the tile sizes; the window's pop-in UIScale
	-- may still be running (it starts at 0.86)
	local scale = math.max(((U.Fit and U.Fit.Scale) or 1) * ((U.Pop and U.Pop.Scale) or 1), 0.01)
	local visible = list.AbsoluteSize.Y / scale
	if visible <= 1 then
		return
	end
	local tileH = S.Short and K.GROUP_TILE_H_SHORT or K.GROUP_TILE_H
	local top = 6 + (index - 1) * (tileH + 6)
	local bottom = top + tileH
	local y = list.CanvasPosition.Y
	if top < y then
		y = top - 6
	elseif bottom > y + visible then
		y = bottom - visible + 6
	end
	list.CanvasPosition = Vector2.new(0, math.max(0, y))
end

local function defaultPetOf(group)
	-- the first discovered pet, else the first one
	for _, def in ipairs(group.Pets) do
		if State.IsDiscovered(def.Id) then
			return def.Id
		end
	end
	return group.Pets[1] and group.Pets[1].Id or nil
end

-- `picked`: a tab the player tapped, or the group the window was opened on (hc-index: on the rail that tab is brought
-- whole into view, also when it is the open one; a refresh that rebuilds the Fusions list never moves the rail)
function selectGroup(groupId, picked)
	-- the Fusions tab is a pseudo group: the player's fused copies (keys), rebuilt when that set changes
	local fusions = groupId == FUSIONS
	local group = S.GroupById[groupId]
	if not fusions and not group then
		return
	end
	local pets, sig
	if fusions then
		pets, sig = fusionDefs()
	else
		pets = group.Pets
	end
	local newGroup = S.GroupId ~= groupId
	local groupChanged = newGroup or #S.TileOrder == 0
	local changed = groupChanged or (fusions and S.FusionSig ~= sig)
	-- (hc-index, 5b.2 "what may move it") the rail moves for a pick or a new group, never for a data refresh; the strip and
	-- the columns reveal as they did. (design read, Opus stand-in for Fable) a new group is the group id changing, never an
	-- empty grid: the Fusions tab with no fused pet (every new player's) read as changed on every select, and moved the rail
	-- on an Open of the open window and on the ProfileSync of the first fused pet (the first select after the build still
	-- reveals: S.GroupId is nil then)
	local reveal = changed
	if S.Rail then
		reveal = newGroup or picked == true
	end
	S.GroupId = groupId
	if S.ElementsShown then
		showElements(false)
	end
	if changed then
		clearTiles()
		S.FusionSig = sig
		for index, def in ipairs(pets) do
			buildTile(def, index)
		end
		U.Grid.CanvasPosition = Vector2.new(0, 0)
		local keep = false
		for _, def in ipairs(pets) do
			if def.Id == S.PetId then
				keep = true
			end
		end
		if not keep then
			if fusions then
				S.PetId = pets[1] and pets[1].Id or nil
			else
				S.PetId = defaultPetOf(group)
			end
		end
	end
	if U.FusionEmpty then
		U.FusionEmpty.Visible = fusions and #pets == 0
	end
	if reveal then
		revealGroupTile(groupId)
	end
	refreshGroupTiles()
	renderHeader()
	renderRewards()
	selectPet(S.PetId)
	fillViewports()
end

local function defaultGroup()
	-- a reward waiting first, then the first group still missing pets, else the first group
	for _, group in ipairs(S.Groups) do
		local _, _, _, _, claimable = groupStatus(group)
		if claimable then
			return group.Id
		end
	end
	for _, group in ipairs(S.Groups) do
		local _, _, complete = groupStatus(group)
		if not complete then
			return group.Id
		end
	end
	return S.Groups[1] and S.Groups[1].Id or nil
end

function refreshAll()
	if not S.Built then
		return
	end
	if S.GroupId == FUSIONS then
		-- a fusion added / used up a copy while the tab is shown: rebuild its grid
		local _, sig = fusionDefs()
		if sig ~= S.FusionSig then
			selectGroup(FUSIONS)
		end
	end
	refreshGroupTiles()
	refreshTiles()
	renderHeader()
	renderRewards()
	renderFooter()
	renderDetail()
end

----------------------------------------------------------------------
-- Claim
----------------------------------------------------------------------
local function requestClaim()
	local group = S.GroupById[S.GroupId]
	if not group then
		return
	end
	local _, _, _, _, claimable = groupStatus(group)
	if not claimable or S.ClaimPending then
		return
	end
	local now = os.clock()
	if now - S.LastClaim < K.CLAIM_GAP then
		return
	end
	local remote = getClaimRemote()
	if not remote then
		return
	end
	S.LastClaim = now
	local ok = pcall(function()
		remote:FireServer(group.Id)
	end)
	if not ok then
		return
	end
	S.ClaimPending = group.Id
	S.ClaimToken = S.ClaimToken + 1
	local mine = S.ClaimToken
	renderRewards()
	task.delay(K.CLAIM_TIMEOUT, function()
		if S.ClaimToken == mine and S.ClaimPending then
			S.ClaimPending = nil
			if S.Built then
				renderRewards()
			end
		end
	end)
end

----------------------------------------------------------------------
-- Elements: its own centred window over the Index (Pitch 2 item 12_elements, the owner's pick A "Wheel":
-- client/UI/ElementsWindow, Window_Elements in this ScreenGui). Before it, a scrolling card inside the centre column
-- showed 3 of the 8 elements with 18 px arrows and had no title bar and no X. Its X and Esc return to the Index
----------------------------------------------------------------------
function showElements(on)
	if not U.ElementsWin then
		if not on then
			return
		end
		local ok, EW = pcall(require, Client:WaitForChild("UI"):WaitForChild("ElementsWindow"))
		if not (ok and type(EW) == "table") then
			warnOnce("elements window", EW)
			return
		end
		U.ElementsWin = EW.New(U.Gui, {
			-- (look review r0: at 844x390 slivers of the menu tiles showed at the chart's left edge) the tiles step aside
			-- while the chart reaches over them, as for the Gifts and Shop windows (MenuController, required here at open
			-- time: no require cycle)
			OnPlace = function(left)
				local module = script.Parent:FindFirstChild("MenuController")
				local ok, menu = pcall(require, module)
				if ok and type(menu) == "table" and type(menu.SetColumnCovered) == "function" then
					safe("cover", menu.SetColumnCovered, left, "Elements")
				end
			end,
			OnClose = function()
				S.ElementsShown = false
				-- (the mock: the chart stands alone) the Index steps back in when it closes, if it is still open
				if U.Holder and S.Open then
					U.Holder.Visible = true
				end
			end,
		})
	end
	S.ElementsShown = on and true or false
	if S.ElementsShown then
		U.ElementsWin.Open()
		if U.Holder then
			U.Holder.Visible = false -- (the mock: the chart alone on the screen, not over a second awning)
		end
	else
		U.ElementsWin.Close()
	end
end

-- (12_elements) the Elements window is open over the Index (Esc and the back button close it first)
local function elementsUp()
	return U.ElementsWin ~= nil and U.ElementsWin.IsOpen()
end

----------------------------------------------------------------------
-- Window construction
----------------------------------------------------------------------
local function buildCentre(centre)
	-- header: group name + progress bar "x/N"
	local header = inset(centre, "GroupHeader", { Size = UDim2.new(1, 0, 0, K.HEADER_H) })
	U.Header = header
	U.GroupTitle = makeText(header, "GroupTitle", "", "Title", 28, INK, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(0.5, -16, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
	})
	Util.Create("UITextSizeConstraint", { MaxTextSize = 28, MinTextSize = 18, Parent = U.GroupTitle })
	-- (kit-b U8) the group's progress; (LOOK-ui, kitb-look1) as a block bar: a block per pet, the found ones in the rarity's
	-- colour (all grass once complete), the "2/6" count at its right end on the stone
	local track = makeFrame(header, "Progress", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0.48, -14, 0, 30),
	})
	U.HeaderBlocks = SignKit.FitBlocks(track, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, -64, 0, 18),
		Count = 6,
		Gap = 3,
		Weight = "Bar",
	})
	U.HeaderCount = makeText(track, "Count", "0/0", "Display", 22, INK, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 58, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})

	-- the pet grid
	local well = inset(centre, "GridWell", {
		Position = UDim2.fromOffset(0, K.HEADER_H + 8),
		Size = UDim2.new(1, 0, 1, -(K.HEADER_H + 8 + K.REWARD_H + 8)),
	})
	U.GridWell = well
	well:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		safe("landTiles", H_fitLandTiles) -- (fix round B) a landscape phone's tiles follow the well's height
	end)
	U.Grid = scroller(well, "PetGrid", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
	})
	pad(U.Grid, 8, 8, 12, 8)
	U.GridLayout = Util.Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(K.TILE_W, K.TILE_H),
		CellPadding = UDim2.fromOffset(K.TILE_GAP, K.TILE_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = U.Grid,
	})
	-- the Fusions tab without any fused pet yet
	U.FusionEmpty = makeFrame(well, "FusionEmpty", { Size = UDim2.new(1, 0, 1, 0), Visible = false, ZIndex = 5 })
	listLayout(U.FusionEmpty, Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local emptyGlyph = makeText(U.FusionEmpty, "Glyph", "", "Title", 54, SIGN.VioletLip, {
		Size = UDim2.new(1, 0, 0, 60),
		LayoutOrder = 1,
		ZIndex = 5,
	})
	PixelIcon.Host(emptyGlyph, ICON.Sparkle, 54) -- (kit-b U7b)
	Theme.StyleTitle(makeText(U.FusionEmpty, "Title", "No fused pets yet", "Title", 28, INK, {
		Size = UDim2.new(1, -30, 0, 34),
		LayoutOrder = 2,
		ZIndex = 5,
	}), "Section")
	makeText(U.FusionEmpty, "Body", "Golden and Rainbow copies and the hybrids you mix at the Fusion Machine show up here.", "Body", 19, MUTED, {
		Size = UDim2.new(1, -60, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 3,
		ZIndex = 5,
	})

	-- rewards box + CLAIM
	local rewards = inset(centre, "Rewards", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, K.REWARD_H),
	})
	U.Rewards = rewards
	U.RewardLabel = makeText(rewards, "Label", "Rewards:", "Heading", 22, INK, {
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.fromOffset(120, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	U.RewardAmount = makeText(rewards, "Amount", "", "Display", 30, INK, {
		Position = UDim2.fromOffset(140, 6),
		Size = UDim2.new(1, -350, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	PixelIcon.Lead(U.RewardAmount, Theme.Currency.Tokens.Icon) -- (kit-b U7a) the coin before the amount
	-- (Pitch 2 F0 A, look review of finish pass A, major 5) the amount's short caption ("at 6 / 6": the reward comes with
	-- the group's last pet) under it, where the long line below (RewardSub) has no room
	U.AmountCaption = makeText(rewards, "AmountCaption", "", "Body", 17, MUTED, {
		Position = UDim2.fromOffset(16, 40),
		Size = UDim2.fromOffset(160, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
	})
	-- (hc-indexrail fix round 1 after the Fable gate) the caption stands under the amount's first digit, past the coin's
	-- inset (the amount's UIPadding, renderRewards). PixelIcon sizes that inset in whole screen px and sizes it again after
	-- the window's scale changes, in a deferred pass that runs after relayout's render: 1100x700 -> 1920x1080 with the Index
	-- open left the caption 5.8 px right of a fresh open's. The row is laid again when the inset changes under the caption
	local amountPad = U.RewardAmount:FindFirstChildOfClass("UIPadding")
	if amountPad then
		amountPad:GetPropertyChangedSignal("PaddingLeft"):Connect(function()
			if S.Open and U.AmountCaption.Visible and renderRewards then
				safe("rewards", renderRewards)
			end
		end)
	end
	U.RewardSub = makeText(rewards, "Sub", "", "Body", 18, MUTED, {
		Position = UDim2.fromOffset(16, 44),
		Size = UDim2.new(1, -230, 0, 44),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	U.ClaimButton = CloudUI.Button({
		Name = "Claim",
		Text = "Claim",
		Style = "Gray",
		Skin = "Sign", -- (kit-b U8) green only while the reward waits (renderRewards)
		Size = UDim2.fromOffset(184, 60),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		TextSize = 26,
		ZIndex = 2,
		Callback = function()
			if S.GroupId == FUSIONS then
				if hasFusionMachine() then
					safe("fusion machine", openFusionMachine)
				else
					safe("home window", openHomeWindow)
				end
			else
				safe("claim", requestClaim)
			end
		end,
		Parent = rewards,
	})
end

local function buildDetail(detail)
	U.DetailEmpty = makeText(detail, "Hint", "Pick a pet to see its card.", "Body", 19, MUTED, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, -40, 0, 60),
		TextWrapped = true,
	})
	local body = scroller(detail, "DetailBody", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		Visible = false,
	})
	U.DetailBody = body
	pad(body, 10, 8, 14, 12)
	listLayout(body, Enum.FillDirection.Vertical, K.CARD_GAP, Enum.HorizontalAlignment.Center)

	-- big viewport in the square light pet well (kit-b U8: was two soft gold glow discs) and a "?" behind silhouettes
	local view = makeFrame(body, "View", { Size = UDim2.new(1, 0, 0, K.VIEW_H), LayoutOrder = 1 })
	U.View = view
	local well = makeFrame(view, "PetWell", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromScale(0.96, 0.96),
		BackgroundTransparency = 0,
		BackgroundColor3 = SIGN.PetWell,
	})
	Util.Create("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = well })
	edge(well, SIGN.WellEdge, 2)
	U.Mystery = makeText(view, "Mystery", "?", "Title", 100, MUTED, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromScale(0.6, 0.6),
		TextTransparency = 0.6,
		TextStrokeTransparency = 1,
		ZIndex = 2,
	})
	U.ViewHolder = makeFrame(view, "ViewHolder", { Size = UDim2.new(1, 0, 1, 0), ZIndex = 3 })

	U.Banner = Util.Create("ImageLabel", {
		Name = "ArtBanner",
		BackgroundColor3 = Color3.fromRGB(16, 22, 50),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, K.BANNER_H),
		ScaleType = Enum.ScaleType.Crop,
		Visible = false,
		LayoutOrder = 2,
		Parent = body,
	})
	edge(U.Banner, SIGN.Wood, 3)

	U.Name = makeText(body, "Name", "", "Title", 30, INK, {
		Size = UDim2.new(1, 0, 0, 36),
		TextScaled = true,
		LayoutOrder = 3,
	})
	Util.Create("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 18, Parent = U.Name })
	-- rarity, role and element pills share one row that wraps when the card is narrow
	U.Meta = makeFrame(body, "Meta", {
		Size = UDim2.new(1, 0, 0, 30),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
	})
	local metaLayout = listLayout(U.Meta, Enum.FillDirection.Horizontal, K.CARD_GAP, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	metaLayout.Wraps = true
	U.RoleBlurb = makeText(body, "RoleBlurb", "", "Body", 18, MUTED, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 6,
	})

	-- stats: label, bar, value
	local statsBox = inset(body, "Stats", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 7,
	})
	pad(statsBox, 10, 6, 10, 6)
	listLayout(statsBox, Enum.FillDirection.Vertical, 4)
	U.StatRows = {}
	local statKeys = PetCatalog.StatOrder or { "Income", "Power", "Health", "Speed" }
	local statNames = PetCatalog.StatNames or {}
	local statColors = {
		Income = Color3.fromRGB(112, 204, 98),
		Power = Color3.fromRGB(236, 112, 96),
		Health = Color3.fromRGB(240, 120, 150),
		Speed = Color3.fromRGB(98, 172, 232),
	}
	for i, statKey in ipairs(statKeys) do
		local row = makeFrame(statsBox, "Stat_" .. statKey, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = i })
		makeText(row, "Label", statNames[statKey] or statKey, "Heading", 18, INK, {
			Size = UDim2.new(0, 86, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		-- (LOOK-ui, kitb-look1) a five-block bar in the stat's role colour
		local roleColor = statColors[statKey] or GOLD
		local fill = SignKit.FitBlocks(row, {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 90, 0.5, 0),
			Size = UDim2.new(1, -150, 0, 14),
			Count = 5,
			Gap = 2,
			Weight = "Bar",
			Fill = roleColor,
			FillLip = Theme.Darken(roleColor, 0.25),
		})
		local value = makeText(row, "Value", "?", "Heading", 18, INK, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 54, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		U.StatRows[statKey] = { Fill = fill, Value = value }
	end

	-- special attack
	local special = inset(body, "Special", {
		Size = UDim2.new(1, 0, 0, 58),
		LayoutOrder = 8,
	})
	U.Special = special
	local specialCaption = makeText(special, "Caption", "SPECIAL", "Heading", 18, INK, {
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(1, -20, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	PixelIcon.Lead(specialCaption, ICON.Sparkle) -- (kit-b U7b)
	U.SpecialName = makeText(special, "SpecialName", "", "Title", 22, INK, {
		Position = UDim2.fromOffset(10, 26),
		Size = UDim2.new(1, -110, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
	})
	Util.Create("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 18, Parent = U.SpecialName })
	U.SpecialKind = makeText(special, "Kind", "", "Heading", 18, MUTED, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 28),
		Size = UDim2.fromOffset(90, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	U.Matchup = makeText(body, "Matchup", "", "Body", 18, INK, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 9,
	})
	U.Info = makeText(body, "Info", "", "Body", 19, INK, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 10,
	})
	U.Owned = makeText(body, "Owned", "", "Heading", 19, MUTED, {
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 11,
	})
end

local function buildWindow()
	if S.Built then
		return true
	end
	loadGroups()
	if #S.Groups == 0 then
		warnOnce("groups", "the pet catalog has no Index groups")
		return false
	end

	local holder = makeFrame(U.Gui, "Window_Index", {
		Size = UDim2.fromOffset(K.PREF_W, K.PREF_H),
		Visible = false,
		ZIndex = 3,
	})
	U.Holder = holder
	U.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = holder })
	local panel = CloudUI.Panel({
		Name = "IndexPanel",
		Title = "Pet Index",
		Closable = true,
		Skin = "Signboard", -- (kit-b U8) roof, navy header with the book, wood frame, stone body
		Icon = "book",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		OnClose = function()
			IndexController.Close()
		end,
		Parent = holder,
	})
	U.Panel = panel
	-- (render gate) docked 12 px from the screen's edge (side) or across it (sheet), the T1 band's tails would leave the
	-- screen: the band stays the header's width inside the frame, no tails
	SignKit.HeaderOverhang(panel.TitleBar, false)
	U.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = panel.Root })
	local content = panel.Content

	local main = makeFrame(content, "Main", {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 1, -(20 + K.FOOTER_H)),
	})
	U.Main = main

	-- left: group list + Elements button
	local hasElements = type(Config.Elements) == "table" and type(Config.Elements.Order) == "table"
	U.Groups = makeFrame(main, "Groups", { Size = UDim2.new(0, K.GROUP_W, 1, 0) })
	local listHeight = hasElements and -(K.ELEMENTS_BTN_H + 8) or 0
	U.GroupList = scroller(U.Groups, "GroupList", { Size = UDim2.new(1, 0, 1, listHeight) })
	U.GroupPad = pad(U.GroupList, 4, 6, 10, 6)
	U.GroupLayout = listLayout(U.GroupList, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center)
	for index, group in ipairs(S.Groups) do
		buildGroupTile(group, index)
	end
	buildFusionTile(#S.Groups + 1)
	-- (12_index_badge B) the strip's page dots under its tabs, and the snap to whole tabs after a swipe
	U.PageDots = makeFrame(U.Groups, "PageDots", { Visible = false, ZIndex = 3 })
	S.SnapToken = 0
	-- (hc-index, Gemini's fix 1) the rail's off-screen reward markers: children of Groups (not of the list: they stay put
	-- while it scrolls), drawn over the tabs, centred on the tabs' column so clear of the bar; a Frame with no button in it
	-- and Active false on every part, so a tap goes to the tab under it and a flick that starts on it scrolls the rail
	local colMid = K.RAIL_PAD_L + math.floor((K.RAIL_W - K.RAIL_PAD_L - K.RAIL_PAD_R) / 2)
	U.MarkIcons = {} -- (fix round) [marker] = { token, arrow }: H_placeMarks places them by their drawn cells
	for _, m in ipairs({ { "RewardUp", "arrowup", 0, 2 }, { "RewardDown", "arrowdown", 1, -2 } }) do
		local mark = makeFrame(U.Groups, m[1], {
			AnchorPoint = Vector2.new(0.5, m[3]),
			Position = UDim2.new(0, colMid, m[3], m[4]),
			Size = UDim2.fromOffset(K.MARK_W, K.MARK_H),
			Visible = false,
			Active = false,
			ZIndex = 6,
		})
		-- (fix round) a chip casts no shadow; the block grows past the kit's 30 px "chip" height on a phone (H_placeMarks), so
		-- it says so itself (the kit's NoShadow attribute)
		mark:SetAttribute("NoShadow", true)
		CloudUI.SignBlock(mark, "Selected", { Face = GOLD, LipColor = SIGN.GoldLip, EdgePx = 2, LipPx = 3 })
		-- the token and the arrow, 18 each, on the face above the 3 px lip: placed by their drawn cells (H_placeMarks, from
		-- relayout once the window's scale is set)
		local token = PixelIcon.New(mark, "token", 18, PixelIcon.Own)
		local arrow = PixelIcon.New(mark, m[2], 18, INK)
		U.MarkIcons[mark] = { token, arrow }
		for _, icon in ipairs({ token, arrow }) do
			if icon then
				icon.ZIndex = 7
				for _, c in ipairs(icon:GetDescendants()) do
					if c:IsA("GuiObject") then
						c.ZIndex = 7
					end
				end
			end
		end
		for _, d in ipairs(mark:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.Active = false
			end
		end
		U[m[1]] = mark
	end
	U.GroupList:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		H_paintMarkers() -- (hc-index) the markers follow the rail's scroll
		-- (hc-index) the rail never snaps: only the player's scroll, a pick and a layout change move it, never a timer
		if not S.Tall or S.Rail then
			return
		end
		H_paintDots()
		S.SnapToken = S.SnapToken + 1
		local mine = S.SnapToken
		task.delay(K.SNAP_DELAY, function()
			if S.SnapToken == mine then
				safe("snap", H_snapStrip)
			end
		end)
	end)
	if hasElements then
		U.ElementsButton = CloudUI.Button({
			Name = "Elements",
			Text = "Elements",
			Style = "Gray",
			Skin = "Sign",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.new(1, -10, 0, K.ELEMENTS_BTN_H),
			TextSize = 22,
			Callback = function()
				safe("elements", showElements, not S.ElementsShown)
			end,
			Parent = U.Groups,
		})
	end

	-- centre: header, grid, rewards
	U.Centre = makeFrame(main, "Centre", {
		Position = UDim2.new(0, K.GROUP_W + K.GAP, 0, 0),
		Size = UDim2.new(1, -(K.GROUP_W + K.DETAIL_W + 2 * K.GAP), 1, 0),
	})
	buildCentre(U.Centre)

	-- right: detail card
	U.Detail = inset(main, "Detail", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, K.DETAIL_W, 1, 0),
	})
	buildDetail(U.Detail)

	-- footer: "Unlocked: x/N" over every pet
	local footer = makeFrame(content, "Footer", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -6),
		Size = UDim2.new(1, -20, 0, K.FOOTER_H - 6),
	})
	U.Footer = footer
	U.FooterText = makeText(footer, "Unlocked", "Unlocked: 0/0", "Title", 26, INK, {
		Size = UDim2.new(0, 260, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	-- (LOOK-ui, kitb-look1) ten gold blocks, a tenth of every pet each
	U.FooterBlocks = SignKit.FitBlocks(footer, {
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 270, 0.5, 0),
		Size = UDim2.new(1, -350, 0, 20),
		Count = 10,
		Gap = 3,
		Weight = "Bar",
	})
	U.FooterPercent = makeText(footer, "Percent", "0%", "Display", 24, INK, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 70, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	S.Built = true
	relayout()
	return true
end

----------------------------------------------------------------------
-- Open / close
----------------------------------------------------------------------
-- (kit-b U8) on a touch screen Roblox's thumbstick and jump button go while the window is open (the jump button sat on
-- CLAIM at 844x390) and come back as they were: MenuController keeps the one owner set (required here at open / close
-- time, when both modules are loaded: no require cycle)
function syncTouch()
	local want = S.Open and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if want == (S.TouchOff == true) then
		return
	end
	S.TouchOff = want
	local module = script.Parent:FindFirstChild("MenuController")
	local ok, menu = pcall(require, module)
	if ok and type(menu) == "table" and type(menu.SetTouchHidden) == "function" then
		safe("touch", menu.SetTouchHidden, "Index", want)
	end
end

-- (LOOK-ui, kitb-look1: the docked window cut the vitals card and lay over the strips at 1280x720) the HUD steps aside
-- where the open window and its awning lie over it (HudController.Overlaps, as MenuController's Home and Stats): the
-- vitals card, the currency strips; both back when it closes. Checked again on every layout
function syncHud()
	local module = script.Parent:FindFirstChild("HudController")
	local ok, hud = pcall(require, module)
	if not (ok and type(hud) == "table" and type(hud.Overlaps) == "function") then
		return
	end
	local vitals, strips = false, false
	local rect = S.Open and U.Dock and U.Dock.Rect
	if rect then
		local okO, v, st = pcall(hud.Overlaps, rect, 10 * (rect.scale or 1)) -- (the awning: CloudUI.Panel's roof at Y -10)
		vitals, strips = okO and v == true, okO and st == true
	end
	if type(hud.SetCurrencyHidden) == "function" then
		safe("currency", hud.SetCurrencyHidden, "Index", strips)
	end
	if type(hud.SetVitalsHidden) == "function" then
		safe("vitals", hud.SetVitalsHidden, "Index", vitals)
	end
end

function IndexController.IsOpen()
	return S.Open
end

function IndexController.ClaimableCount()
	if #S.Groups == 0 then
		loadGroups()
	end
	local n = 0
	for _, group in ipairs(S.Groups) do
		local _, _, _, _, claimable = groupStatus(group)
		if claimable then
			n = n + 1
		end
	end
	return n
end

function IndexController.Open(groupId)
	if not initialized then
		IndexController.Init()
	end
	if not U.Gui then
		return
	end
	if not buildWindow() then
		return
	end
	local target = nil
	-- (12_elements) Open("Elements"): the Index, then the Elements window over it (OpenPanel("Index", { GroupId =
	-- "Elements" }), the renderer's menu:Index:Elements)
	local wantElements = type(groupId) == "string" and groupId:lower() == "elements"
	if wantElements then
		groupId = nil
	end
	if type(groupId) == "string" then
		if S.GroupById[groupId] then
			target = groupId
		elseif groupId:lower() == FUSIONS:lower() or groupId:lower() == "fusion" then
			target = FUSIONS
		else
			-- accept any capitalisation ("common")
			for id in pairs(S.GroupById) do
				if id:lower() == groupId:lower() then
					target = id
				end
			end
		end
	end
	if not target and not S.Open then
		-- no group asked for: a waiting reward first, else where the player left off
		for _, group in ipairs(S.Groups) do
			local _, _, _, _, claimable = groupStatus(group)
			if claimable and not target then
				target = group.Id
			end
		end
	end
	target = target or S.GroupId or defaultGroup()
	local wasOpen = S.Open
	S.Open = true
	S.Token = S.Token + 1
	syncBackBinding()
	relayout()
	U.Holder.Visible = true
	if not wasOpen then
		U.Pop.Scale = 1
	end
	-- (hc-index) the group the window was opened on, or asked for, is brought whole into view on the rail
	safe("select", selectGroup, target, (not wasOpen) or type(groupId) == "string")
	safe("refresh", refreshAll)
	syncTouch()
	syncHud()
	if not wasOpen then
		SignKit.Rise(U.Pop.Parent) -- (Pitch 2 F0) the kit's open: it rises 12 px in 3 hard steps (no scale bounce)
	end
	if not wasOpen then
		IndexController.Opened:Fire(target)
	end
	if wantElements and type(Config.Elements) == "table" then
		safe("elements", showElements, true)
	end
end

function IndexController.Close()
	if not S.Open then
		return
	end
	S.Open = false
	S.Token = S.Token + 1
	local mine = S.Token
	if elementsUp() then
		showElements(false) -- (12_elements) the chart goes with the Index
	end
	syncBackBinding()
	syncTouch()
	syncHud()
	tween(U.Pop, 0.12, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.13, function()
		if S.Token == mine and not S.Open and U.Holder then
			U.Holder.Visible = false
		end
	end)
	IndexController.Closed:Fire()
end

----------------------------------------------------------------------
-- Init
----------------------------------------------------------------------
local function onStateChanged()
	if not S.Built then
		return
	end
	local group = S.ClaimPending and S.GroupById[S.ClaimPending]
	if group and State.IsClaimed(group.Id) then
		-- the server confirmed the claim: celebrate on the rewards box
		S.ClaimPending = nil
		S.ClaimToken = S.ClaimToken + 1
		if S.Open and S.GroupId == group.Id and U.Rewards then
			burst(U.Rewards, rarityAccent(group.Rarity), 26, UDim2.new(1, -106, 0.5, 0))
		end
	end
	if S.Open then
		refreshAll()
	end
end

function IndexController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	pcall(State.Init)

	local gui = CloudUI.NewScreenGui("NimbusIndex", K.DISPLAY_ORDER)
	-- (LOOK-ui) every kit edge and lip in it, now and later, on whole screen px
	PixelIcon.WholeTree(gui)
	U.Gui = gui
	U.Kit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit"))

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if S.Built then
			safe("relayout", relayout)
		end
	end)
	State.Changed:Connect(function()
		safe("State.Changed", onStateChanged)
	end)
	if LocalPlayer then
		LocalPlayer:GetAttributeChangedSignal(Config.Attr.InMatch):Connect(function()
			if LocalPlayer:GetAttribute(Config.Attr.InMatch) == true then
				IndexController.Close()
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape and S.Open then
			if elementsUp() then
				showElements(false) -- (12_elements) Esc closes the Elements window and leaves the Index open
			else
				IndexController.Close()
			end
		end
	end)
	task.spawn(getClaimRemote)
end

return IndexController
