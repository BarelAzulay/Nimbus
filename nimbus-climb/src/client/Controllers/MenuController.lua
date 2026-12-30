-- MenuController (client, v3 + Phase 2): the left menu of icon tiles and every window the player opens.
--
--   MenuController.Init()
--   MenuController.Open(panelId, args)   -- "Pets" | "Index" | "Shop" | "Store" | "Stats" | "Home" | "Settings" (what
--                                           OpenPanel does; args: Tab, RouletteId, Currency = "Gems", Action, Key, Preset,
--                                           Pick, ReturnTo). lobby-shop Task 22: "Shop" and "Store" open ShopController's
--                                           one Shop window (ShopController.Open(args); refused while the egg stage shows).
--                                           Team balance: "Pets", "Team" and "Inventory" open PetsController's window
--                                           (args go to PetsController.Open).
--                                           Phase 4: "Pets" with Action = "Feed" | "Garden", "Feed", "Train" and "Evolve"
--                                           go to CareController (the Food Machine list, the garden picker, the Training
--                                           Place window, the EVOLVE moment); Action = "Evolve" with a Key (the floating
--                                           card's EVOLVE! pill) opens the Pets window on that pet with the EVOLVE confirm
--   MenuController.Close()               -- closes whatever window / overlay is open: the Shop first, then the egg stage
--                                           (EggStage.Close: one "You hatched: ..." toast for the pulls not shown), then
--                                           the menu window, the Pets window and the Pet Index
--   MenuController.OpenSettings()        -- HUD cleanup: MainMenuController's settings panel (the top-left pill's gear,
--                                           TopBarController; a hint until that panel exists)
--   MenuController.OpenTeam(preset)      -- the Pets window showing that team
--   MenuController.WindowOpened          -- Util.Signal, Fire(windowId) whenever a window opens:
--                                           "Pets" (fired by PetsController), "Shop" (ShopController, lobby-shop Task 22;
--                                           "Store" from an old build), "Daily" (DailyController), "Trove"
--                                           (TroveController), "Stats", "Home" or "Index" (the tutorial listens); this
--                                           controller closes its own windows, the Pet Index and the Pets window on
--                                           "Pets", "Shop", "Store", "Daily" and "Trove" (store W1: those never overlap)
--   MenuController.GuideStation(id) / GuideLeave(far) -> the plank in the open Home window the tutorial's arrow points at
--   MenuController.HomePay() -> on, { stationId... }: the Home button glows, what can be paid now (owner decision 75)
--   Extra: MenuController.GetButton(id) -> the MenuButton_<id> tile (or nil; "Home" is the Spot tile)
--          MenuController.IsOpen() -> true while a menu window, the Pets window, the Shop or the egg stage is up
--          MenuController.OpenFeed(key) -> the Food Machine list (CareController) with that pet copy first
--          MenuController.Hint(text, kind) -> the side hint (CareController's local refusals use it)
--          MenuController.SetColumnHidden(hidden) -> hides / shows the menu tiles (BattleController: the team cards
--          take the left edge of a landscape phone during a battle; the column frame keeps its place)
--          MenuController.SetColumnCovered(windowLeft, who) -> a window reaches over the tiles from that screen x (nil =
--          closed): the tiles step aside while ANY window covers them. `who` names the window ("Pets" when left out:
--          PetsController; "Store", "Daily"), so one window closing never brings the tiles back over another one
--          MenuController.SetTouchHidden(who, on) -> Roblox's thumbstick and jump button go while ANY window asked for
--          it (`who` = "Pets" / "Store") and come back as they were when the last one lets go: one owner set, one
--          snapshot taken while no window held them (re-review 2: a window handing over to another never restores a
--          value the other one wrote)
--          MenuController.SetColumnCollapsed(collapsed, animate) / IsColumnCollapsed() -> folds the column against the
--          left edge like its arrow tab does (bug batch 2 #1; remembered for the session)
--
-- Screen: ScreenGui "NimbusMenu" (display order 20, IgnoreGuiInset = false).
--   * Menu column, left-centre (bug batch 2 #1, option A; HUD cleanup): ONE slim column of four square neon tiles
--     with a glyph and a bold label - Pets, Index, Home, Stats - 56 px on a 1080p desktop (Shop / Travel / Settings
--     live in TopBarController's pill in Roblox's top bar; the Items and Team tiles are gone, the battle team is in the
--     Pets window, Open("Team")). Each tile is a TextButton named MenuButton_<Id> (Ids Pets, Index, Spot, Stats: the
--     Home tile keeps the v3 id "Spot" so saved tutorial targets keep working) inside a frame Entry_<Id> of the frame
--     "MenuColumn". The open window's tile glows gold; a red "!" marks new pets and Pet Index rewards waiting to be
--     claimed. A small arrow tab (MenuColumn.Toggle) folds the column against the left edge and back (remembered for
--     the session; the tab repeats a tile's red dot while folded; a tutorial step pointing at a tile unfolds it). On
--     short screens (landscape / portrait phones) the tiles wrap into two slim columns so they stay >= 44 px.
--     (hc-hud3, owner decision 89) On a touch screen the four are small round icon keys (client/UI/RoundKey, 36 px drawn,
--     44 px to tap) from the top left, with no tab; their words stand beside them on the first visits.
--   * Windows (CloudUI.Panel, centred because the player asked for them, nudged right only when the menu
--     column would cover them): Stats and Home (team balance: the Pets window is PetsController's, shared bits in
--     UI/PetBits; lobby-shop Task 22: the Cloud Shop, its odds popup and its roulette stage left for ShopController's
--     Eggs tab, client/UI/ShopEggs, and client/UI/EggStage). The Pet Index is IndexController's window: the Index tile and
--     OpenPanel("Index") open it. One window at a time; Esc / gamepad B / the red X / the tile again / a click
--     outside closes it. Gamepad B is bound (ContextActionService, High priority, sunk) only while something is open,
--     so it does not also fire MovementController's dash.
--   * Home window (Phase 4, "Phase 4 build contract" 3.1-3.3 / 8.1): the house tier, Home Level and prestige stars,
--     income per second (the plot's IncomePerSecond attribute; food and the Lucky bonus under it, the prestige
--     multiplier tag), the Pet Garden card (coins waiting = the plot's CollectorCash, coins per minute, places
--     "N/12" = the plot's GardenSlots: 3 + 1 per prestige, the LegacySlots / LegacyPrices lines; no Collect: kids
--     walk over their coins), the prestige progress (Home Level x/40 and the Sky Castle) with a confirmed Prestige
--     (what starts over, what stays, the new star's coins / garden place / Gems), Go home (Phase 6: the big golden
--     hero on top, HomeAction "GoHome": the home portal; without a home the window shows "Claim a home" (GoToSpot)
--     and the three claim steps instead) and every station of TycoonCatalog grouped Pets at home (Pet Garden, Food Machine, Training Place,
--     Fusion Machine), Coin makers (the plants, Coin Magnet, Vault), House, Decor, each with its level (pips), what it
--     does now -> next ("+7 -> +9 food", "Feeds fill 30% -> 35% of a bar", "2 pets train at once"), the next price
--     and Build / Upgrade (or why it is locked: "Reach Home Level 10", "Needs the Villa", "Unlocks at Prestige 1").
--     Everything is re-checked by the server (HomeAction "Upgrade" / "Prestige" / "GoHome").
--     Owner decisions 74 / 75: the plots have no buy plates, this window is the one place to build and upgrade. The Home
--     tile (and the folded column's tab) glows while something here can be paid (P5.refreshPay), the rows to pay wear the
--     pale gold face and a gold plank, and the list opens on the first of them when none is in view (H.ShowPay).
--   * v3 readability rule: everything is designed in 1080p pixels (body 18-19, captions >= 18, buttons 20+,
--     titles 28-34) under ONE UIScale per window = min(screen factor clamp(viewportY / 1080, 0.8, 1.25), fit).
--     Window sizes adapt between a minimum and a preferred design size and their columns scroll, so phones
--     keep the 0.8 scale instead of shrinking the text.
--   * Every window re-renders from State.Changed (and when the token count or the InMatch attribute
--     changes). Pet slots are kept per pet id and updated in place, so nothing is rebuilt or leaked.
--   * Touch screens: the menu column never reaches Roblox's thumbstick (bottom-left); in landscape it sits in the
--     band between the top margin and the stick (two slim columns of four on a phone, labels >= 14 px). "Touch" is a
--     touch-only device OR any screen where PlayerModule's TouchGui shows a thumbstick (Studio's device emulator and
--     touch laptops / tablets with a keyboard report KeyboardEnabled too, but still get the stick: P5.stickShown).
--     Once the stick has been seen the touch layout stays for the session (respawn, the Esc menu and a hybrid's
--     mouse / touch switches hide the stick for a moment; the column must not snap back and forth).
--
-- Remotes used: OpenPanel (in); EquipPet, UnequipPet, GoToSpot, HomeAction, PetCare (out). Each remote action is sent at most every K.FIRE_GAP seconds (the server rate-limits as well).
-- Plain Lua 5.1-compatible syntax only. All text goes through Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7a) the Stats window's coins and stars
local SignKit = require(Shared:WaitForChild("SignKit")) -- (LOOK-ui) the kit's one scroll bar
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local State = require(Client:WaitForChild("State"))

-- The catalogs are written by other engineers: never let a broken one take the whole menu down.
local function safeRequire(name, fallback)
	local ok, result = pcall(function()
		return require(Shared:WaitForChild(name, 10))
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn("[MenuController] " .. name .. " is unavailable: " .. tostring(result))
	return fallback
end

local PetCatalog = safeRequire("PetCatalog", {
	Pets = {},
	ById = {},
	Get = function()
		return nil
	end,
	GetOdds = function()
		return {}
	end,
	PerkLabel = function(key, value)
		return tostring(key) .. " " .. tostring(value)
	end,
})

-- Phase 2 modules (written by other engineers at the same time): optional, every use is guarded.
local function optionalShared(name)
	local module = Shared:FindFirstChild(name)
	if not module then
		local ok, found = pcall(function()
			return Shared:WaitForChild(name, 3)
		end)
		module = ok and found or nil
	end
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	warn("[MenuController] " .. name .. " is unavailable: " .. tostring(result))
	return nil
end

local TycoonCatalog = optionalShared("TycoonCatalog")

local MenuController = {}
MenuController.WindowOpened = Util.Signal()

----------------------------------------------------------------------
-- Tunables (design pixels of a 1080p screen unless noted)
----------------------------------------------------------------------
local K = {
	EDGE = 12, -- screen px between the column and the left edge
	TOUCH_EDGE = 20,
	TILE = 84, -- a menu tile (square)
	ENTRY_W = 100, -- tile + room for its label
	ENTRY_H = 98,
	GAP = 6, -- between two entries
	LABEL_TEXT = 19,
	MARGIN = 12, -- screen px kept free around a window
	NARROW = 1100, -- windows narrower than this (design px) use narrower side cards
	SHORT = 560, -- windows lower than this (design px) use their compact layout
	FIRE_GAP = 0.3, -- client-side spacing between two sends of the same remote
	HINT_SECONDS = 2.8,
	-- Roblox's touch thumbstick (bottom-left), gui px above the bottom edge: classic 70 px stick at 20 px on small
	-- screens (the dynamic stick's idle ring, ThumbstickStart, reaches 93: 74 px centred 56 px up) and 120 px at
	-- 0.75 * 120 on large ones (ThumbstickStart 148 px centred 112 px up: 186)
	STICK_TOP_SMALL = 96,
	STICK_TOP_LARGE = 210,
	STICK_GAP = 10, -- the column ends >= 10 px above the ring (13 px above the real ThumbstickStart on a phone)
	STICK_BIG = 500, -- PlayerModule's DynamicThumbstick doubles its ring when its gui area's short side is > this
	-- the thumbstick frames PlayerModule puts in TouchGui.TouchControlFrame (P5.stickShown, polled 4x a second)
	STICK_FRAMES = { "DynamicThumbstickFrame", "ThumbstickFrame" },
	MIN_LABEL_PX = 14, -- smallest on-screen menu label on phones / tablets (readability rule)
	GRID_ENTRY_H = 86, -- "Grid" layout: the label sits on the tile's bottom edge, so a row is shorter ...
	GRID_LABEL_Y = -8, -- ... (label centre this far above the tile's bottom; "Column": 2 px below it)
	-- "SmallGrid": labelled 2-column grid of smaller tiles for short touch landscape screens, where the seven tiles
	-- (Phase 3 added Team) no longer fit the band above the thumbstick as a regular grid with readable labels: the
	-- labels keep >= MIN_LABEL_PX and the tiles shrink only as far as the band needs, never below SMALL_TILE_MIN
	-- design px (~44 px on screen at the smallest label scale: still a comfortable touch target)
	SMALL_TILE_MIN = 60,
	SMALL_LABEL_SPARE = 6, -- a SmallGrid row is its tile + this (the label sits on the tile's bottom edge)
	SMALL_COL_GAP = 22, -- SmallGrid: wider gap between the two columns, so neighbouring labels never run together
	BACK_ACTION = "NimbusMenuBack", -- ContextActionService action that owns gamepad B while something is closable
}

-- Preferred design sizes of each window (W x H). Phase 5 (6.6, the window rule): windows dock RIGHT on landscape
-- screens (NeonKit.SideRect, <= 0.44 W; <= 0.66 W on a short landscape screen, held-calls C11) and are a bottom sheet on
-- portrait ones (the top 44% stays clear); no backdrop dims the game. (lobby-shop Task 22: the Cloud Shop, its odds popup
-- and its roulette stage left for ShopController, client/UI/ShopEggs and client/UI/EggStage.)
-- (LOOK-ui, kitb-look1: Stats docked 640 x 760, Index 860 x 900, Home 820 x 900, so three tops, widths and Fits) the
-- docked windows share one box: 860 x 900, the Index's (IndexController.K.PREF_W / PREF_H; at 820 its three 1080p
-- columns wrapped the group heading)
K.DOCK_BOX = { 860, 900 }
K.WIN = {
	Stats = K.DOCK_BOX,
	Home = K.DOCK_BOX,
}
K.VITALS_MARGIN = 12 -- (LOOK-ui) screen px a docked window keeps to the vitals card, or the card steps aside
-- Portrait screens (a phone held upright): a window may get as narrow as TALL_MIN_W design px (and as tall as
-- TALL_MAX_H) so its text keeps the readability scale instead of shrinking to fit 800 px; windows narrower than
-- TALL switch to their single-column ("tall") layout.
K.TALL_MIN_W = 420
K.TALL_MAX_H = 1100
K.TALL = 760
-- Phase 2 (Home window, Gems tab)
K.HOME_LEFT_W = 350 -- the Home window's summary column
K.HOME_LEFT_W_NARROW = 300
K.STATION_ROW_H = 96
K.STATION_ROW_H_TALL = 132
K.LIVE_GAP = 0.25 -- seconds between two live refreshes of the Home window (collector / income tick every second)
K.INFO_CHARS = 34 -- a station row's "now -> next" line longer than this shows "Next: ..." only
K.CONFIRM_W = 560 -- the prestige confirmation
K.CONFIRM_H = 356

local Colors = Theme.Colors
local WHITE = Colors.White
local NAVY = Colors.Navy or Colors.Ink
local GOLD = Colors.Gold or Colors.Token
local INK = Colors.TextStroke or Colors.Ink
local GOOD = Colors.Good
local BAD = Colors.Bad
local BUTTONS = Theme.Buttons or {}
local CURRENCY = Theme.Currency or {}
-- Phase 2 colours (one table: the main chunk stays under Lua's 200-local limit)
local C2 = {
	Cash = Colors.Cash or Color3.fromRGB(112, 204, 98),
	Gem = Colors.Gem or Color3.fromRGB(84, 196, 246),
	Tier = { Golden = Color3.fromRGB(246, 196, 64), Rainbow = Color3.fromRGB(226, 110, 214) },
	Hybrid = Color3.fromRGB(150, 110, 232),
	Xp = Color3.fromRGB(120, 200, 255),
	Lock = Color3.fromRGB(255, 206, 120), -- amber: why something is locked (reads on the dark wells)
	Secret = Color3.fromRGB(70, 90, 200),
	-- (LOOK-ui, kitb-look1: colour by role from the kit's tokens) each station kind's colour is a Theme.Sign token (was a
	-- near-token of its own), KindLip its darker lip
	Kind = {
		Plant = Theme.Sign.Roof, -- berries, carrots, melons, starfruit (Phase 4 kinds)
		Magnet = Theme.Sign.Sky,
		Garden = Theme.Sign.Grass,
		FoodMachine = Theme.Sign.GoldDeep,
		Training = Theme.Sign.Red,
		Vault = Theme.Sign.Iron,
		House = Theme.Sign.Gold,
		Fusion = Theme.Sign.Violet,
		Arena = Theme.Sign.WoodLight,
		Decor = Theme.Sign.Roof,
		Prestige = Theme.Sign.Gold,
	},
	KindLip = {
		Plant = Theme.Sign.RoofLip,
		Magnet = Theme.Sign.SkyLip,
		Garden = Theme.Sign.GrassLip,
		FoodMachine = Theme.Darken(Theme.Sign.GoldDeep, 0.25),
		Training = Theme.Sign.RedLip,
		Vault = Theme.Sign.IronDark,
		House = Theme.Sign.GoldLip,
		Fusion = Theme.Sign.VioletLip,
		Arena = Theme.Sign.Wood,
		Decor = Theme.Sign.RoofLip,
		Prestige = Theme.Sign.GoldLip,
	},
}

-- Text glyphs as UTF-8 byte escapes (the source stays plain ASCII). kit-b U7a: the tiles, the coins and the Stats window
-- draw PixelIcons (NeonKit.Icon, PixelIcon.Lead); the emoji that were here unused went. U7b: the Home window's marks are
-- PixelIcons too (HOME_ICON; a station's icon is its TycoonCatalog Icon, a PixelIcon name). What is left is typography
-- (the dash, the bullet, the cash sign).
local G = {
	Dash = "\226\128\148",
	Cash = (CURRENCY.Cash and CURRENCY.Cash.Glyph) or "$",
	Bullet = "\194\183", -- middle dot
}
-- (kit-b U7b) the Home window's PixelIcons
local HOME_ICON = { House = "house", Lock = "lock", Star = "star", Check = "check", Seedling = "sprout", Arrow = "nub", Up = "arrowup" }

----------------------------------------------------------------------
-- Module state
----------------------------------------------------------------------
local LocalPlayer = nil
local initialized = false
local gui = nil
local U = {} -- shared UI references (backdrop, column, hint ...)
local windows = {} -- id -> window table (see createWindow)
local openId = nil -- id of the window that is currently open
local Net = { Warned = {}, Cache = {}, Last = {} } -- warnOnce keys, remote cache, last send per remote
local touchDevice = false

local Badge = { LastPetTotal = nil }
local Back = { Bound = false, Busy = false, Swallowed = false } -- gamepad B binding state (see syncBackBinding)
local Index = { Module = nil, Tried = false } -- IndexController (loaded lazily, optional)
local Entries = {} -- id -> menu tile widgets
local Hint = { Frame = nil, Label = nil, Token = 0, CHIP = 30, CHIP_GAP = 10, GLYPH = 18 } -- (the toasts' chip, gap and glyph)
-- Phase 2: the Home window's live plot watch, the Feed picker
local Home = { Folder = nil, Conns = {}, LiveAt = 0, LivePending = false }

-- Phase 5 helpers (one table: the main chunk stays under Lua's 200-local limit). Kit = NeonKit (Card, Tile, SideRect, Dock).
local P5 = { Kit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit")) }
local PetBits = require(Client:WaitForChild("UI"):WaitForChild("PetBits"))
-- forward declarations
local openWindow, closeWindow, toggleWindow, refreshOpenWindow, updateMenuActive
local showHint, handleBack
local syncBackBinding, closeIndex, relayoutMenu, refreshHomeLive

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function warnOnce(key, err)
	if not Net.Warned[key] then
		Net.Warned[key] = true
		warn("[MenuController] " .. tostring(key) .. ": " .. tostring(err))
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

-- Theme-styled TextLabel with optional property overrides. kit-b U6: every menu text sits on its window or card, so it
-- reads by contrast and has no outline (was a 0.25 classic stroke under a 1.5 px glyph outline).
local function makeText(parent, name, text, role, size, color, props)
	local p = { Name = name }
	if props then
		for key, value in pairs(props) do
			p[key] = value
		end
	end
	local label = Theme.Label(tostring(text), role, {
		Size = size,
		Color = color or WHITE,
		Props = p,
	})
	label.Parent = parent
	return label
end

-- radius: a Theme.Radius token ("S", "M", "None"; kit-b U6), "M" by default
local function corner(parent, radius)
	return Theme.Corner(parent, radius or "M")
end

local function round(parent)
	return Theme.Corner(parent, "Round")
end

local function stroke(parent, color, thickness, transparency)
	return Theme.Stroke(parent, color or NAVY, thickness or 3, transparency or 0)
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

-- Vertical ScrollingFrame with an automatic canvas.
local function scroller(parent, name, props)
	local p = props or {}
	p.Name = name
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.ScrollingDirection = Enum.ScrollingDirection.Y
	p.Parent = parent
	return SignKit.Scroll(Util.Create("ScrollingFrame", p)) -- (U9-7 look, LOOK-ui) the kit's wood list bar, square ends
end

local function tween(inst, seconds, goal, style, direction)
	return Util.Tween(inst, seconds, goal, style, direction)
end

local function commas(n)
	return Util.Commas(tonumber(n) or 0)
end


local function inMatch()
	return LocalPlayer ~= nil and LocalPlayer:GetAttribute(Config.Attr.InMatch) == true
end

-- (kit-b U7a) a difficulty rating on an empty label: `count` gold PixelIcon stars of five, the rest dim
local function starRating(label, count)
	count = Util.Clamp(math.floor(tonumber(count) or 0), 0, 5)
	label.Text = ""
	PixelIcon.Lead(label, "star", { Count = count, Of = 5, Px = 18 })
end

local function petTotals()
	local distinct, total = 0, 0
	for id, count in pairs(State.Get().Pets) do
		if PetCatalog.Get(id) then
			distinct = distinct + 1
			total = total + count
		end
	end
	return distinct, total
end

-- Catalog pets discovered (v3: every pet ever owned or rolled; owned pets always count).
local function discoveredCount()
	local n = 0
	for _, def in ipairs(PetCatalog.Pets or {}) do
		local found
		if type(State.IsDiscovered) == "function" then
			found = State.IsDiscovered(def.Id)
		else
			found = State.OwnedCount(def.Id) > 0
		end
		if found then
			n = n + 1
		end
	end
	return n
end

local function catalogTotal()
	if type(PetCatalog.TotalCount) == "function" then
		local ok, n = pcall(PetCatalog.TotalCount)
		if ok and type(n) == "number" then
			return n
		end
	end
	return #(PetCatalog.Pets or {})
end

-- A solid coloured pill (tier / hybrid badges, "MAX", locks): white text on its own colour (kit-b U6: no outline).
local function colorPill(parent, name, text, color, textSize, layoutOrder)
	local size = textSize or 18
	local pill = Theme.Label(text, "Heading", {
		Size = size,
		Color = WHITE,
		Props = {
			Name = name,
			BackgroundTransparency = 0,
			BackgroundColor3 = color,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, size + 9),
			LayoutOrder = layoutOrder or 0,
		},
	})
	round(pill)
	stroke(pill, NAVY, 2, 0)
	Theme.Gradient(pill, Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 206, 226), 90)
	pad(pill, 9, 0, 9, 1)
	pill.Parent = parent
	return pill
end

----------------------------------------------------------------------
-- Phase 2 data helpers: pet copy keys, levels, the home, Cash / Gems (fields of ONE local table, P2: the main chunk
-- is close to Lua's 200-local limit)
----------------------------------------------------------------------
local P2 = {}

-- what the pet windows share (team balance: UI/PetBits)
for _, name in ipairs({ "defOfKey", "petLevel", "homeData", "catalogCall", "stage", "job", "formatCash", "formatRate" }) do
	P2[name] = PetBits[name]
end

function P2.stationLevelOf(home, id)
	local stations = type(home) == "table" and home.Stations or nil
	local level = type(stations) == "table" and stations[id] or nil
	if type(level) == "number" and level == level then
		return math.max(0, math.floor(level))
	end
	return 0
end

-- true while the local player owns (claimed) a home plot this session
function P2.hasHome()
	return LocalPlayer ~= nil and type(LocalPlayer:GetAttribute(Config.Attr.SpotIndex)) == "number"
end

function P2.cashBalance()
	if type(State.Cash) == "function" then
		local ok, value = pcall(State.Cash)
		if ok and type(value) == "number" then
			return value
		end
	end
	return 0
end

function P2.stationDef(id)
	local def = P2.catalogCall("Get", id)
	if type(def) == "table" then
		return def
	end
	return nil
end

-- Phase 4 (ARCHITECTURE_V3.md "Phase 4 build contract" 3.4-3.7): CareController (the Food Machine list, the garden
-- picker, the Training Place window and the EVOLVE moment), loaded lazily; nil when the build has none.
function P2.care()
	if P2.CareTried then
		return P2.Care
	end
	P2.CareTried = true
	local module = script.Parent:FindFirstChild("CareController")
	if module then
		local ok, mod = pcall(require, module)
		if ok and type(mod) == "table" and type(mod.Open) == "function" then
			P2.Care = mod
		end
	end
	return P2.Care
end

----------------------------------------------------------------------
-- Remotes (sent at most every FIRE_GAP seconds each, the server rate-limits as well)
----------------------------------------------------------------------
local function getRemote(name)
	local cached = Net.Cache[name]
	if cached then
		return cached
	end
	local ok, remote = pcall(Remotes.Get, name)
	if ok and remote then
		Net.Cache[name] = remote
		return remote
	end
	return nil
end

-- Sends remote `name` with the given arguments unless the same `key` was sent less than K.FIRE_GAP seconds ago.
local function fireKeyed(key, name, ...)
	local now = os.clock()
	if Net.Last[key] and now - Net.Last[key] < K.FIRE_GAP then
		return false
	end
	local remote = getRemote(name)
	if not remote then
		return false
	end
	Net.Last[key] = now
	local args = { n = select("#", ...), ... }
	local ok = pcall(function()
		remote:FireServer(unpack(args, 1, args.n))
	end)
	return ok
end

local function fire(name, ...)
	return fireKeyed(name, name, ...)
end

----------------------------------------------------------------------
-- IndexController (optional module written next to this one)
----------------------------------------------------------------------
local function getIndex()
	if not Index.Tried then
		Index.Tried = true
		local moduleScript = script.Parent:FindFirstChild("IndexController")
		if moduleScript then
			local ok, result = pcall(require, moduleScript)
			if ok and type(result) == "table" then
				Index.Module = result
			else
				warnOnce("IndexController", result)
			end
		end
	end
	return Index.Module
end

local function indexOpen()
	local index = Index.Module
	if index and type(index.IsOpen) == "function" then
		local ok, open = pcall(index.IsOpen)
		return ok and open == true
	end
	return false
end

function closeIndex()
	local index = Index.Module
	if index and type(index.Close) == "function" and indexOpen() then
		safe("Index.Close", index.Close)
	end
end

----------------------------------------------------------------------
-- Screen size helpers
----------------------------------------------------------------------
local function guiSize()
	local size = gui and gui.AbsoluteSize or Vector2.new(1280, 720)
	if size.X < 2 or size.Y < 2 then
		return Vector2.new(1280, 720)
	end
	return size
end

local function screenFactor()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize
	if vp and vp.Y > 2 then
		return Theme.ScreenFactor(vp.Y)
	end
	return Theme.ScreenFactor(guiSize().Y)
end

local function screenMargin()
	if touchDevice or U.StickSeen then -- the same touch decision as P5.stickShown (the phone's margin in the emulator)
		return K.TOUCH_EDGE
	end
	return K.EDGE
end

-- Right edge (gui px) of the menu column.
local function columnRight()
	local column = U.Column
	if column and column.Visible and column.AbsoluteSize.X > 0 then
		return column.AbsolutePosition.X + column.AbsoluteSize.X
	end
	return 0
end

----------------------------------------------------------------------
-- Side hint (tiny message next to the menu column; never in the middle of the screen)
----------------------------------------------------------------------
local function buildHint()
	local frame = makeFrame(gui, "MenuHint", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 120, 0.5, 0),
		Size = UDim2.fromOffset(0, 0), -- showHint sizes it to its text (the padding and the lip under the last line)
		BackgroundColor3 = Theme.Sign.Tile,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 9,
	})
	-- (kit-b gate U9 round 3: it was the old rounded navy gradient box) a kit B stone block as the toasts': tile face, a
	-- mitred wood edge, its lip in the message's kind (HINT_LIP), ink text
	pad(frame, 14, 8, 14, 8 + CloudUI.SignMetrics.Lip)
	CloudUI.SignBlock(frame, "Stone", { EdgePx = 3 })
	-- the width is set per message (one line when it fits, else wrapped at Hint.MaxW); the height follows the text
	local label = makeText(frame, "Text", "", "Toast", 20, Theme.Sign.Text, {
		Size = UDim2.fromOffset(300, 24),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 10,
	})
	-- (kit-b gate U9 r4: a bare box beside the toasts' icon tiles) the toasts' kind chip at the left: its face and lip by
	-- the message's kind, a wood edge, the kind's pixel icon (NotifyController.KindChip: info bulb on sky, good check on
	-- grass, bad x on red, token coin on gold), so a hint and a toast are one component
	local chip = makeFrame(frame, "Icon", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(Hint.CHIP, Hint.CHIP),
		BackgroundColor3 = Theme.Sign.Sky,
		BackgroundTransparency = 0,
		ZIndex = 10,
	})
	CloudUI.SignBlock(chip, { Face = Theme.Sign.Sky, Lip = Theme.Sign.SkyLip, Edge = Theme.Sign.Wood, Text = Theme.Sign.Text }, { EdgePx = 2, LipPx = 3, Pad = false })
	label.Position = UDim2.fromOffset(Hint.CHIP + Hint.CHIP_GAP, 0)
	Hint.Chip = chip
	Hint.MaxW = 300
	Hint.Frame = frame
	Hint.Label = label
	Hint.Scale = Util.Create("UIScale", { Name = "ReadScale", Scale = 1, Parent = frame })
end

-- (kit-b gate U9 r4) the hint's chip in the kind's face / lip with the kind's pixel icon (NotifyController.KindChip)
function P5.paintHintChip(kind)
	local chip = Hint.Chip
	if not chip then
		return
	end
	local chips = nil
	pcall(function()
		local nc = require(script.Parent:FindFirstChild("NotifyController"))
		chips = type(nc) == "table" and nc.KindChip or nil
	end)
	local SIGN = Theme.Sign
	local look = (chips and (chips[kind or "info"] or chips.info)) or { Face = SIGN.Sky, Lip = SIGN.SkyLip, Icon = "bulb", Ink = SIGN.Text }
	chip.BackgroundColor3 = look.Face
	local lip = chip:FindFirstChild("Lip")
	if lip then
		lip.BackgroundColor3 = look.Lip
	end
	if chip:GetAttribute("Kind") ~= (kind or "info") then
		chip:SetAttribute("Kind", kind or "info")
		local old = chip:FindFirstChild("Glyph")
		if old then
			old:Destroy()
		end
		local icon = PixelIcon.New(chip, look.Icon, Hint.GLYPH, look.Ink)
		if icon then
			icon.Name = "Glyph"
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.new(0.5, 0, 0.5, -1) -- (centred on the face above the lip, as the toasts')
			icon.ZIndex = 11
			for _, c in ipairs(icon:GetChildren()) do
				if c:IsA("GuiObject") then
					c.ZIndex = 11
				end
			end
		end
	end
end

-- (playtest 2026-11-28 C24: the hint, centred on the column, lay on the vitals card's name plank at 640 x 360 / 844 x 390
-- and reached the Gift block at 360 x 640) its centre moved (from the column's, Hint.BaseY) so the block ends GAP above
-- the vitals card's name tab and starts GAP under the gift, where it shares their columns (NimbusHud's published rects);
-- where both cannot hold, the vitals card wins.
-- (C24 round 2: at 568 x 320 the vitals' limit lifted the block 34 px over the gui's top, under the top bar's pill; on the
-- party pad at 360 x 640 it ended on RUN) the touch keys in its columns are limits too (above: under them; below: over
-- them), as the vitals card; where the limits cross, the text wraps wider (fewer lines, a shorter block) up to the room
-- left of the HUD's top-right block; and the block's top never goes over the gui's top + 4 px
function P5.hintLimits(x0, w, h, cy)
	local hud = gui and gui.Parent and gui.Parent:FindFirstChild("NimbusHud")
	local x1 = x0 + w
	local GAP = 8
	local lo, hi = h / 2 + 4, math.huge
	local function num(name)
		return hud and tonumber(hud:GetAttribute(name)) or nil
	end
	local gl, gt, gs = num("GiftLeft"), num("GiftTop"), num("GiftSize")
	if gl and gt and gs and gs > 0 and x1 + GAP > gl and x0 - GAP < gl + gs then
		lo = math.max(lo, gt + gs + GAP + h / 2)
	end
	local vt, vl, vr = num("BottomCentreTop"), num("BottomCentreLeft"), num("BottomCentreRight")
	if vt and vl and vr and vt > 0 and x1 + GAP > vl and x0 - GAP < vr then
		hi = vt - GAP - h / 2
	end
	local mobile = gui and gui.Parent and gui.Parent:FindFirstChild("MobileControls")
	if mobile and mobile:IsA("LayerCollector") and mobile.Enabled then
		local dy = mobile.IgnoreGuiInset and P5.inset() or 0 -- (its keys in our gui-area px)
		for _, key in ipairs(mobile:GetDescendants()) do
			if key:IsA("GuiButton") and key.Visible and key.AbsoluteSize.X > 0 then
				local kx0, ky0 = key.AbsolutePosition.X, key.AbsolutePosition.Y - dy
				local kx1, ky1 = kx0 + key.AbsoluteSize.X, ky0 + key.AbsoluteSize.Y
				local shown = true
				local cur = key.Parent
				while cur and cur ~= mobile do
					if cur:IsA("GuiObject") and not cur.Visible then
						shown = false
					end
					cur = cur.Parent
				end
				if shown and x1 + GAP > kx0 and x0 - GAP < kx1 then
					if (ky0 + ky1) / 2 > cy then
						hi = math.min(hi, ky0 - GAP - h / 2)
					else
						lo = math.max(lo, ky1 + GAP + h / 2)
					end
				end
			end
		end
	end
	return lo, hi, num("TopRightLeft"), gl
end

function P5.clampHint()
	local f = Hint.Frame
	if not (f and Hint.Scale) then
		return
	end
	local base = math.min(Hint.MaxW or 300, Hint.DockW or math.huge) -- (held-calls C11: narrowed beside a dock, P5.narrowHintForDock)
	local s = Hint.ReadScale or Hint.Scale.Scale -- (the screen's read scale relayoutMenu set; a block shrunk below is put back)
	if Hint.Wide then
		-- (widened or shrunk for an earlier screen) back to the column's width and the read scale first
		Hint.Wide = nil
		Hint.Scale.Scale = s
		P5.sizeHint(base)
	end
	local x0 = f.Position.X.Offset
	local cy = Hint.BaseY or f.Position.Y.Offset
	local w, h = f.Size.X.Offset * s, f.Size.Y.Offset * s
	local lo, hi, blockLeft, giftLeft = P5.hintLimits(x0, w, h, cy)
	if hi < lo and Hint.Label and Hint.Label.Text ~= "" then
		-- the limits cross: wider, so fewer lines, while the block stays left of the HUD's top-right block (and the gift);
		-- then (568 x 320: no room to widen) the block a little smaller, its text never under 14 screen px
		local right = (gui and gui.AbsoluteSize.X or 0) - 8
		for _, edge in ipairs({ blockLeft or 0, giftLeft or 0 }) do
			if edge > x0 then
				right = math.min(right, edge - 8)
			end
		end
		local chrome = 28 + Hint.CHIP + Hint.CHIP_GAP -- (the block's padding and the chip beside the text, design px)
		local floorScale = 14 / math.max(1, Hint.Label.TextSize)
		local scales = { s }
		for sc = s - 0.05, floorScale, -0.05 do
			scales[#scales + 1] = sc
		end
		if s > floorScale then
			scales[#scales + 1] = floorScale
		end
		local fits = false
		local best = { Short = lo - hi, Scale = s, MaxW = base }
		for _, sc in ipairs(scales) do
			local most = math.floor((right - x0) / sc) - chrome
			local tries = {}
			if sc < s then
				tries[1] = base
			end
			for maxW = base + 20, most - 1, 20 do
				tries[#tries + 1] = maxW
			end
			if most > base then
				tries[#tries + 1] = most -- (the whole room last)
			end
			for _, maxW in ipairs(tries) do
				Hint.Scale.Scale = sc
				P5.sizeHint(maxW)
				Hint.Wide = true
				w, h = f.Size.X.Offset * sc, f.Size.Y.Offset * sc
				lo, hi = P5.hintLimits(x0, w, h, cy)
				if hi >= lo then
					fits = true
					break
				end
				if lo - hi < best.Short - 0.5 then
					best = { Short = lo - hi, Scale = sc, MaxW = maxW }
				end
			end
			if fits then
				break
			end
		end
		if not fits and Hint.Wide then
			-- nothing fits: the shortest block tried (the least it lies over), the vitals card's limit over the gift's, the
			-- top's over both
			Hint.Scale.Scale = best.Scale
			P5.sizeHint(best.MaxW)
			Hint.Wide = best.Scale ~= s or best.MaxW ~= base or nil
			w, h = f.Size.X.Offset * best.Scale, f.Size.Y.Offset * best.Scale
			lo, hi = P5.hintLimits(x0, w, h, cy)
		end
	end
	cy = math.max(math.min(math.max(cy, lo), hi), h / 2 + 4)
	f.Position = UDim2.new(0, x0, 0, math.floor(cy + 0.5))
end

function showHint(text, kind)
	if not Hint.Frame then
		return
	end
	Hint.Token = Hint.Token + 1
	local mine = Hint.Token
	Hint.Label.Text = tostring(text)
	Hint.Label.TextColor3 = Theme.Sign.Text
	local lip = Hint.Frame:FindFirstChild("Lip")
	if lip then
		local SIGN = Theme.Sign
		local HINT_LIP = { good = SIGN.GrassLip, bad = SIGN.RedLip, token = SIGN.GoldLip }
		lip.BackgroundColor3 = HINT_LIP[kind or "info"] or SIGN.StoneLip
	end
	P5.paintHintChip(kind)
	Hint.Wide = nil
	Hint.DockW = nil -- (a new hint measures its room beside the docks afresh)
	Hint.Scale.Scale = Hint.ReadScale or Hint.Scale.Scale -- (a block shrunk for the last text: the screen's read scale back)
	P5.sizeHint(Hint.MaxW or 300)
	P5.clampHint()
	-- (held-calls C11, hc-hud fix round) the hint's column starts right of the tiles and fitted beside the 44% dock; the 66%
	-- dock of a short landscape screen reaches over it (a window in another gui drew over the hint, Home / Stats under it).
	-- A hint that would meet a docked window first narrows to end left of it (844 x 390: its text still >= 120 design px,
	-- the column's own minimum); where even that meets it (640 x 360, 667 x 375: 45 px between the column and the dock) it
	-- goes to the toast stack instead (NimbusNotify, above every window), as it does while this gui is off: never drawn
	-- under a window or over its buttons from below. Where the toast then stands beside a 66% dock is the toasts' rule (the
	-- owner's call O1); the hint as before when the stack is not there
	if P5.hintOnDock() then
		P5.narrowHintForDock()
	end
	if P5.hintOnDock() and P5.toast(text, kind) then
		Hint.Frame.Visible = false
		Hint.DockW = nil
		return
	end
	Hint.Frame.Visible = true
	task.delay(K.HINT_SECONDS, function()
		if Hint.Token == mine and Hint.Frame then
			Hint.Frame.Visible = false
		end
	end)
end

-- (held-calls C11, hc-hud fix round) true when the hint's block as placed (P5.clampHint) meets a docked window on screen
-- (NeonKit.OpenDocks: screen px, the top bar included; 4 px of air, the block's wood edge counted)
function P5.hintOnDock()
	local f = Hint.Frame
	if not (f and gui) then
		return false
	end
	local ok, docks = pcall(P5.Kit.OpenDocks)
	if not (ok and type(docks) == "table") or #docks == 0 then
		return false
	end
	local s = Hint.Scale and Hint.Scale.Scale or 1
	local w, h = f.Size.X.Offset * s, f.Size.Y.Offset * s
	local x0 = f.Position.X.Scale * gui.AbsoluteSize.X + f.Position.X.Offset - w * f.AnchorPoint.X
	local y0 = f.Position.Y.Scale * gui.AbsoluteSize.Y + f.Position.Y.Offset - h * f.AnchorPoint.Y
	y0 = y0 + (gui.IgnoreGuiInset and 0 or P5.inset())
	local AIR = 4
	for _, d in ipairs(docks) do
		if x0 - AIR < d.x1 and x0 + w + AIR > d.x0 and y0 - AIR < d.y1 and y0 + h + AIR > d.y0 then
			return true
		end
	end
	return false
end

-- (held-calls C11, hc-hud fix round) the hint's text wrapped narrower so its block ends AIR px left of the nearest docked
-- window right of the column, when that leaves it at least 120 design px (the column's minimum); false when it cannot
function P5.narrowHintForDock()
	local f = Hint.Frame
	local ok, docks = pcall(P5.Kit.OpenDocks)
	if not (f and gui and Hint.Scale and ok and type(docks) == "table") then
		return false
	end
	local AIR, MIN_TEXT = 4, 120
	local x0 = f.Position.X.Scale * gui.AbsoluteSize.X + f.Position.X.Offset
	local edge = math.huge
	for _, d in ipairs(docks) do
		if d.x1 > x0 then
			if d.x0 <= x0 + AIR then
				return false -- (a window over the column's start: no narrower block clears it)
			end
			edge = math.min(edge, d.x0)
		end
	end
	if edge == math.huge then
		return false
	end
	local s = Hint.Scale.Scale
	local maxW = math.floor((edge - AIR - x0) / math.max(s, 0.01)) - (28 + Hint.CHIP + Hint.CHIP_GAP)
	if maxW < MIN_TEXT then
		return false
	end
	-- (kept while this hint shows: a relayout's P5.clampHint widens back to its base width, never past the dock)
	Hint.DockW = maxW
	Hint.Wide = nil
	P5.sizeHint(math.min(Hint.MaxW or 300, maxW))
	P5.clampHint()
	return true
end

-- (roll-look review round 1; hc-hud fix round) a side message as NotifyController's toast (NimbusNotify): true when shown
-- (or queued for room, or held), false when the stack is not there
function P5.toast(text, kind)
	local module = script.Parent:FindFirstChild("NotifyController")
	local ok, nc = pcall(require, module)
	if ok and type(nc) == "table" and type(nc.Toast) == "function" then
		local okT, shown = pcall(nc.Toast, text, kind or "info")
		return okT and shown == true
	end
	return false
end

-- the hint's block for its text wrapped at `maxW` design px: one line when it fits, the label as tall as its lines
function P5.sizeHint(maxW)
	local width = maxW
	local ok, bounds = pcall(function()
		return Theme.MeasureLabel(Hint.Label, Hint.Label.Text, Hint.Label.TextSize, 4000)
	end)
	-- (gate U9 round 3) Theme.Measure runs about 13 % short of the drawn face: a 15 % spare, or a one-line text wrapped
	local SPARE = 1.15
	if ok and typeof(bounds) == "Vector2" and bounds.X * SPARE + 6 < maxW then
		width = math.ceil(bounds.X * SPARE) + 6
	end
	-- (kit-b gate U9 round 3: a wrapped second line ran onto the block's lip) the text box as tall as its wrapped lines, so
	-- the block's padding and lip sit under the last line whatever measures AutomaticSize
	-- (the lines counted by a greedy word wrap at the measured widths with the spare: the wrapped measure ran a line short)
	local lineH = Hint.Label.TextSize + 4
	local function wordW(word)
		local okW, v = pcall(function()
			return Theme.MeasureLabel(Hint.Label, word, Hint.Label.TextSize, 4000)
		end)
		return (okW and typeof(v) == "Vector2") and v.X * SPARE or #word * Hint.Label.TextSize * 0.6
	end
	local space = math.max(0, wordW("a a") - wordW("aa"))
	local lines, run = 1, 0
	for word in string.gmatch(Hint.Label.Text, "%S+") do
		local ww = wordW(word)
		if run > 0 and run + space + ww > width then
			lines, run = lines + 1, ww
		else
			run = run + (run > 0 and space or 0) + ww
		end
	end
	local textH = lines * lineH
	local rowH = math.max(textH, Hint.CHIP) -- (the chip's row: a one-line text is centred on it)
	Hint.Label.Size = UDim2.fromOffset(width, textH)
	Hint.Label.Position = UDim2.fromOffset(Hint.CHIP + Hint.CHIP_GAP, math.floor((rowH - textH) / 2))
	Hint.Frame.Size = UDim2.fromOffset(width + 28 + Hint.CHIP + Hint.CHIP_GAP, rowH + 16 + CloudUI.SignMetrics.Lip)
end

----------------------------------------------------------------------
-- Window manager
-- window = { Id, Spec, Holder, Fit (UIScale), Pop (UIScale), Panel, Shown, Built, Dirty, Token, W, H,
--            Tab, Refresh = fn(), OnOpen = fn(args), OnClose = fn(), OnLayout = fn(w, h, narrow) }
----------------------------------------------------------------------
-- Roblox's top bar height (gui px): our ScreenGui does not ignore it, SideRect measures from the screen top
function P5.inset()
	local inset = 58
	pcall(function()
		inset = game:GetService("GuiService"):GetGuiInset().Y
	end)
	return inset
end

-- The window rule (6.6): NeonKit.Dock puts the holder on its SideRect (docked RIGHT on landscape screens, a bottom
-- sheet on portrait ones) and keeps it there when the screen changes; the window re-lays its content when its
-- design size changes.
local function layoutWindow(win)
	if not win.Dock then
		local size = K.WIN[win.Id] or { 820, 900 }
		-- (lane hc-small, R3) Home and Stats (HideCurrency "Over") dock with their roof under the HUD's strips at 1080p
		win.Dock = P5.Kit.Dock(win.Holder, win.Fit, size[1], size[2], nil, nil, win.Spec.HideCurrency == "Over" and P5.STRIPS_FLOOR or nil)
	end
	win.Dock.Refresh()
	local rect = win.Dock.Rect
	if not rect then
		return
	end
	-- (LOOK-ui, kitb-look1: the docked Home window's band and tail ran off the screen's edge) a Signboard window's band goes
	-- out over its frame with its tails only with P5.BAND_ROOM screen px to both screen edges; docked at an edge (12 px)
	-- or a bottom sheet it stays inside the rim, as the Index's
	if win.Panel and win.Panel.TitleBar and win.Spec.Skin == "Signboard" then
		local camera = workspace.CurrentCamera
		local vpX = camera and camera.ViewportSize.X or 0
		SignKit.HeaderOverhang(win.Panel.TitleBar, vpX > 0 and math.min(rect.x, vpX - rect.x - rect.w) >= P5.BAND_ROOM)
	end
	local w, h = math.floor(rect.designW + 0.5), math.floor(rect.designH + 0.5)
	local changed = win.W ~= w or win.H ~= h
	win.W, win.H = w, h
	if changed and win.Built and win.OnLayout then
		safe("layout " .. win.Id, win.OnLayout, w, h, w < K.NARROW, h < K.SHORT, w < K.TALL)
	end
	if win.Shown then
		P5.currencyFor(win, true) -- (LOOK-ui) over the strips or clear of them now (HideCurrency "Over")
		P5.vitalsFor(win, true) -- (U9-3 review) the docked box moved: over the vitals card or clear of it now
	end
end

local function createWindow(spec)
	local size = K.WIN[spec.Id] or { 820, 900 }
	local win = { Id = spec.Id, Spec = spec, Shown = false, Built = false, Dirty = true, Token = 0 }
	win.Holder = makeFrame(gui, "Window_" .. spec.Id, {
		Size = UDim2.fromOffset(size[1], size[2]),
		Visible = false,
		ZIndex = 3,
	})
	win.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = win.Holder })
	win.Panel = CloudUI.Panel({
		Name = spec.Id .. "Panel",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Title = spec.Title,
		Closable = true,
		Category = spec.Category,
		Accent = spec.Accent,
		Skin = spec.Skin, -- (kit-b U9-1) "Signboard": the Home window on the kit B sign
		Icon = spec.Icon,
		OnClose = function()
			closeWindow(spec.Id)
		end,
		Parent = win.Holder,
	})
	win.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = win.Panel.Root })
	windows[spec.Id] = win
	return win
end

-- (kit-b U9-1) a window with HideTouch takes Roblox's thumbstick and jump button away on a touch-only screen while it is
-- shown (its scrolling list runs through both bottom corners), as the Pets window and the Index do; they come back as they
-- were when it closes (MenuController.SetTouchHidden keeps the one owner set)
function P5.touchFor(win, on)
	if not win.Spec.HideTouch then
		return
	end
	local want = on == true and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	safe("touch " .. win.Id, MenuController.SetTouchHidden, win.Id, want and true or false)
end

-- (kit-b U9-3; the U9-3 renders, as the render gate found for the Shop) a window with HideCurrency steps the HUD's currency
-- strips aside while it is shown (HudController.SetCurrencyHidden, keyed by the window's id): docked right on a 1280x720
-- screen its awning and X lay over them. They come back when it closes
-- the HudController module, or nil (looked up once)
function P5.hud()
	if P5.HudModule == nil then
		P5.HudModule = false
		local module = script.Parent:FindFirstChild("HudController")
		local ok, mod = pcall(function()
			return module and require(module)
		end)
		if ok and type(mod) == "table" then
			P5.HudModule = mod
		end
	end
	return P5.HudModule or nil
end

-- (LOOK-ui) HideCurrency = "Over": only while the docked box and its awning lie over the strips (HudController.Overlaps;
-- a 1280x720 window reaches them, a 1080p one starts under them), checked again on every layout
P5.BAND_ROOM = 24 -- (LOOK-ui) screen px a Signboard window keeps to both screen edges for its band's tails
P5.AWNING = 10 -- design px of awning over a Signboard window's top (CloudUI.Panel's roof at Y -10)
-- (lane hc-small, R3, owner answer 2026-12-17) NeonKit.SideRect's floor for Home and Stats: the HUD's strips' box foot
-- (StripsFloor, gui px) in screen px, 0 while the HUD is not shown; the awning's design px over the window's top
P5.STRIPS_FLOOR = {
	Roof = -SignKit.RoofSeat(), -- the Signboard roof's seat over the window's top (20 design px; P5.AWNING is Overlaps' 10)
	TopFloor = function()
		local hud = P5.Hud
		if not (hud and hud.Parent) then
			local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
			hud = pg and pg:FindFirstChild("NimbusHud")
		end
		if not (hud and hud:IsA("ScreenGui") and hud.Enabled) then
			return 0
		end
		local v = tonumber(hud:GetAttribute("StripsFloor")) or 0
		return v > 0 and v + P5.inset() or 0
	end,
}
function P5.currencyFor(win, on)
	if not win.Spec.HideCurrency then
		return
	end
	local hud = P5.hud()
	if hud and type(hud.SetCurrencyHidden) == "function" then
		local want = on == true
		local rect = win.Dock and win.Dock.Rect
		if want and win.Spec.HideCurrency == "Over" and type(hud.Overlaps) == "function" then
			local ok, _, strips = pcall(hud.Overlaps, rect, P5.AWNING * ((rect and rect.scale) or 1))
			want = ok and strips == true
		end
		safe("currency " .. win.Id, hud.SetCurrencyHidden, win.Id, want)
	end
end

-- (U9-3 review; the U9-3 renders: at 844x390 the docked Stats window cut the vitals card's bars) a window with HideVitals
-- hides the HUD's vitals card while it is shown and its docked box lies over the card's slot by more than a shared edge
-- (HudController.SetVitalsHidden, keyed by the window's id): on a phone it reaches over the card, on PC it clears it and
-- the card stays. Checked again on every layout (the screen turned or resized); the card comes back when it closes
function P5.vitalsFor(win, on)
	if not win.Spec.HideVitals then
		return
	end
	local hud = P5.hud()
	if not (hud and type(hud.SetVitalsHidden) == "function") then
		return
	end
	local over = false
	local rect = on == true and win.Dock and win.Dock.Rect
	if rect and type(hud.GetLayout) == "function" then
		local ok, layout = pcall(hud.GetLayout)
		local slot = ok and type(layout) == "table" and layout.VitalsSlot
		if slot then
			-- the dock's box is in screen px (top bar included), the HUD's in gui-area px
			local y = rect.y - P5.inset()
			-- (LOOK-ui, kitb-look1: at 1280x720 the Stats window docked 3 px from the card) within K.VITALS_MARGIN px counts
			local m = K.VITALS_MARGIN
			local w = math.min(rect.x + rect.w, slot.X + slot.W + m) - math.max(rect.x, slot.X - m)
			local h = math.min(y + rect.h, slot.Y + slot.H + m) - math.max(y, slot.Y - m)
			over = w > 0 and h > 0
		end
	end
	safe("vitals " .. win.Id, hud.SetVitalsHidden, win.Id, over)
end

local function ensureBuilt(win)
	if win.Built then
		return
	end
	win.Built = true
	safe("build " .. win.Id, win.Spec.Build, win)
	if win.OnLayout and win.W then
		safe("layout " .. win.Id, win.OnLayout, win.W, win.H, win.W < K.NARROW, win.H < K.SHORT, win.W < K.TALL)
	end
end

local function refreshWindow(win)
	if not win or not win.Built then
		return
	end
	if win.Shown then
		win.Dirty = false
		if win.Refresh then
			safe("refresh " .. win.Id, win.Refresh)
		end
	else
		win.Dirty = true
	end
end

function refreshOpenWindow()
	if openId then
		refreshWindow(windows[openId])
	end
end

-- Team balance: the Pets window is PetsController's (required on use, it boots after this controller)
function P5.pets()
	if P5.Pets == nil then
		P5.Pets = false
		local module = script.Parent:FindFirstChild("PetsController")
		local ok, mod = pcall(function()
			return module and require(module)
		end)
		if ok and type(mod) == "table" then
			P5.Pets = mod
		end
	end
	return P5.Pets or nil
end

function P5.petsOpen()
	local pets = P5.pets()
	return pets ~= nil and pets.IsOpen() == true
end

-- something else takes over: the window goes silently (nothing it was given to go back to)
function P5.closePets()
	if P5.petsOpen() then
		safe("pets close", P5.Pets.Close, true)
	end
end

-- an optional module, required on first use (cached in P5[field]; false = unavailable): folder:FindFirstChild(name)
function P5.lazy(field, folder, name)
	if P5[field] == nil then
		P5[field] = false
		local module = folder and folder:FindFirstChild(name)
		local ok, mod = pcall(function()
			return module and require(module)
		end)
		if ok and type(mod) == "table" and type(mod.Open or mod.Request) == "function" then
			P5[field] = mod
		end
	end
	return P5[field] or nil
end

-- lobby-shop Task 22: the one Shop window (ShopController; the StoreController forwarder when a build lacks it) and the
-- egg stage (client/UI/EggStage) it plays every spin through. The ONE path of OpenPanel("Shop") / OpenPanel("Store")
-- (onOpenPanel); neither listens to OpenPanel itself.
function P5.shop()
	return P5.lazy("Shop", script.Parent, "ShopController") or P5.lazy("ShopForwarder", script.Parent, "StoreController")
end

function P5.hatch()
	return P5.lazy("Hatch", Client:FindFirstChild("UI"), "EggStage")
end

function P5.shopOpen()
	local shop = P5.shop()
	return shop ~= nil and type(shop.IsOpen) == "function" and shop.IsOpen() == true
end

function P5.hatchShowing()
	local hatch = P5.hatch()
	return hatch ~= nil and type(hatch.IsShowing) == "function" and hatch.IsShowing() == true
end

-- refused while the egg stage shows (ShopController.Open refuses it too) and in a match (the Shop's own hint)
function P5.openShop(args)
	local shop = P5.shop()
	if shop and not P5.hatchShowing() then
		safe("shop open", shop.Open, args)
	end
end
P5.openStore = P5.openShop

function P5.closeShop()
	if P5.shopOpen() then
		safe("shop close", P5.shop().Close)
	end
end

-- the stage closes from here only through closeEverything (MenuController.Close, a match start): it toasts the pulls
-- not shown yet ("You hatched: ...")
function P5.closeHatch()
	local hatch = P5.hatch()
	if hatch and type(hatch.Close) == "function" then
		safe("hatch close", hatch.Close)
	end
end

function P5.openPets(args)
	local pets = P5.pets()
	if pets and not P5.hatchShowing() then
		safe("pets open", pets.Open, args)
	end
end

function openWindow(id, args)
	local win = windows[id]
	if not win or P5.hatchShowing() then
		return
	end
	args = type(args) == "table" and args or {}
	closeIndex()
	P5.closePets()
	if openId and openId ~= id then
		closeWindow(openId, true)
	end
	local wasShown = win.Shown
	win.Shown = true
	win.Token = win.Token + 1
	openId = id
	syncBackBinding()
	layoutWindow(win)
	ensureBuilt(win)
	P5.touchFor(win, true)
	P5.currencyFor(win, true)
	P5.vitalsFor(win, true) -- after the currency step: the HUD re-lays out then
	win.Holder.Visible = true
	if not wasShown then
		win.Pop.Scale = 1
	end
	if win.OnOpen then
		safe("open " .. id, win.OnOpen, args)
	end
	refreshWindow(win)
	if not wasShown then
		SignKit.Rise(win.Pop.Parent) -- (Pitch 2 F0) the kit's open: it rises 12 px in 3 hard steps (no scale bounce)
	end
	updateMenuActive()
	if not wasShown then
		MenuController.WindowOpened:Fire(id)
	end
end

function closeWindow(id, instant)
	local win = windows[id]
	if not win or not win.Shown then
		return
	end
	win.Shown = false
	win.Token = win.Token + 1
	local mine = win.Token
	if openId == id then
		openId = nil
	end
	syncBackBinding()
	P5.touchFor(win, false)
	P5.currencyFor(win, false)
	P5.vitalsFor(win, false)
	if win.OnClose then
		safe("close " .. id, win.OnClose)
	end
	if instant then
		-- another window takes over right away
		win.Holder.Visible = false
	else
		tween(win.Pop, 0.12, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.13, function()
			if win.Token == mine and not win.Shown then
				win.Holder.Visible = false
			end
		end)
	end
	updateMenuActive()
end

-- Button behaviour: open, or close when it is already showing.
function toggleWindow(id, args)
	local win = windows[id]
	if not win then
		return
	end
	if win.Shown then
		closeWindow(id)
	else
		openWindow(id, args)
	end
end

-- MenuController.Close / a match start / Settings: the Shop first (so it never comes back over the game when the stage
-- closes), then the egg stage (one "You hatched: ..." toast for the pulls not shown), then everything else. A match
-- start (forMatch) leaves the stage to its own InMatch listener (EggStage closes with the reason "Match", same toast).
local function closeEverything(forMatch)
	P5.closeShop()
	if not forMatch then
		P5.closeHatch()
	end
	if openId then
		closeWindow(openId)
	end
	P5.closePets()
	closeIndex()
end

-- Esc / gamepad B: close the open menu window. Returns true when something was closed.
-- (The Pet Index, the Shop and the egg stage handle Esc / B themselves: the stage's one Esc path is the Shop's.)
function handleBack()
	if openId then
		closeWindow(openId)
		return true
	end
	return false
end

-- Gamepad B is also the dash button (MovementController binds "NimbusDash" at Default priority), and
-- UserInputService.InputBegan cannot stop that action. So B is owned here through ContextActionService at
-- High priority, but only while something closable is open: the press then closes it and is sunk, so
-- the character does not dash (or spend stamina / start the cooldown) on the same press. With nothing open
-- the binding is gone and B dashes as usual. Esc stays on the plain InputBegan path (onInput).
local function onBackAction(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		Back.Busy = true
		local ok, handled = pcall(handleBack)
		Back.Busy = false
		if not ok then
			warnOnce("back", handled)
			handled = false
		end
		Back.Swallowed = handled == true
		if Back.Swallowed then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end
	-- release / cancel: sink it when the press was ours, so nothing below sees half a press
	local swallowed = Back.Swallowed
	Back.Swallowed = false
	if swallowed then
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

-- Binds B while a menu window is open and unbinds it when none is. Called after every change of openId.
function syncBackBinding()
	local wanted = openId ~= nil
	if wanted == Back.Bound then
		return
	end
	if wanted then
		Back.Bound = true
		local ok, err = pcall(function()
			ContextActionService:BindActionAtPriority(
				K.BACK_ACTION,
				onBackAction,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.KeyCode.ButtonB
			)
		end)
		if not ok then
			warnOnce("bind back", err)
		end
	elseif Back.Busy then
		-- the press that closed the last thing is still being dispatched: unbind right after it
		task.defer(syncBackBinding)
	else
		Back.Bound = false
		pcall(function()
			ContextActionService:UnbindAction(K.BACK_ACTION)
		end)
	end
end

----------------------------------------------------------------------
-- Menu tiles (left-centre column; a 2 x 3 grid on short screens)
----------------------------------------------------------------------
local function menuActionPets()
	if P5.petsOpen() then
		safe("pets close", P5.Pets.Close)
	else
		P5.openPets({})
	end
end

local function openIndex(groupId)
	local index = getIndex()
	if not index or type(index.Open) ~= "function" then
		showHint("The Pet Index is getting ready. Try again soon!", "info")
		return
	end
	if P5.hatchShowing() then
		return
	end
	if openId then
		closeWindow(openId, true)
	end
	P5.closePets()
	safe("Index.Open", index.Open, groupId)
end

local function menuActionIndex()
	if indexOpen() then
		closeIndex()
	else
		openIndex(nil)
	end
end

-- The Home tile (id "Spot"): the Home window. Phase 6: also before a home is claimed; then its Claim a home hero
-- walks the player to a free gate (Remotes.GoToSpot: the home portal toward the last plot when it is free, else the
-- nearest free one) where E claims it.
local function menuActionSpot()
	if inMatch() then
		showHint("You cannot go home during a match.", "info")
		return
	end
	toggleWindow("Home")
end

local function menuActionStats()
	toggleWindow("Stats")
end

-- Phase 5 (6.6): the Settings gear opens MainMenuController's settings panel (menu W3); a hint until it exists.
-- HUD cleanup: public (the top-left pill's gear, TopBarController; Open("Settings"))
function MenuController.OpenSettings()
	local module = script.Parent:FindFirstChild("MainMenuController")
	local ok, mod = pcall(function()
		return module and require(module)
	end)
	if ok and type(mod) == "table" then
		for _, name in ipairs({ "OpenSettings", "Settings", "ShowSettings" }) do
			if type(mod[name]) == "function" then
				closeEverything()
				safe("settings", mod[name])
				return
			end
		end
		if type(mod.Open) == "function" then
			closeEverything()
			safe("settings", mod.Open, "Settings")
			return
		end
	end
	showHint("Settings are getting ready. Try again soon!", "info")
end
P5.openSettings = MenuController.OpenSettings

-- The menu (bug batch 2 #1, option A "Split & shift"; HUD cleanup): ONE slim column of four neon tiles against the
-- left edge, vertically centred (Pets, Index, Home, Stats; Shop / Travel / Settings live in TopBarController's pill in
-- Roblox's top bar), with a small arrow tab beside its last tile that slides the column off the edge and back
-- (remembered for the session). Each tile is a NeonKit.Tile whose root is the TextButton MenuButton_<Id> inside a
-- frame Entry_<Id> of the frame "MenuColumn" (names kept: the tutorial rings them; a Gear = true entry would get a
-- Gear_<Id> frame; the tab is MenuColumn.Toggle, so everything that measures the column also keeps clear of the tab). Tiles are designed at 66 px under one UIScale: 56 px on a 1080p
-- desktop (x the screen factor), 50 px on touch screens, never below 44 px (a thumb). Where one column does not fit
-- that minimum (the band above a landscape phone's thumbstick, the strip above a portrait phone's sheet) the tiles
-- wrap into two slim columns of four (three columns on the shortest phones), still clear of the stick and never
-- reaching into the middle of the screen.
local MENU = {
	{ Id = "Pets", Label = "Pets", Icon = "Pets", Color = "Orange", Action = menuActionPets },
	{ Id = "Index", Label = "Index", Icon = "Index", Color = "Purple", Action = menuActionIndex },
	{ Id = "Spot", Label = "Home", Icon = "Home", Color = "Yellow", Action = menuActionSpot },
	{ Id = "Stats", Label = "Stats", Icon = "Stats", Color = "Cyan", Action = menuActionStats },
}
P5.TILE = 66 -- design px of a tile
P5.GAP = 12 -- between two tiles (design px). (LOOK-ui) 6 + both 3 px wood edges (a Border stroke draws outside the
-- tile): 6 px of sky shows between two tiles at 1080p, so each tile is its own block with its own lip as in the pitch
P5.TILE_PX = 56 -- on-screen tile on a 1080p desktop (x the screen factor)
P5.MIN_TILE_PX = 44 -- one column needs this much per tile, else the tiles wrap into two columns (a thumb)
P5.TAB_GAP = 4 -- design px between the tiles and the arrow tab
P5.TAB_W = 30 -- design width of the arrow tab. (LOOK-ui) 30: its 27 px pixel arrow fits inside the wood edge
P5.BADGE = 22 -- (Pitch 2 item 04) the folded tab's red "!" block (its face; 26 with the 2 px wood edge). (look review r0:
-- an 18 px face held the 18 px bang over its 3 px lip) 22: the bang on the face, 1 px clear above the lip, as in the mock ...
P5.BADGE_X = 4 -- ... its face's left / top in the tab (the edge keeps 2 px of the tab's face clear each side)
P5.BADGE_DROP = 14 -- px the arrow steps down while it shows (2 px under the block's edge)
P5.BADGE_LIP = 3 -- the block's lip (design px)
P5.MAX_COLS = 3 -- the tiles wrap into at most this many columns (the shortest landscape phones)
P5.CENTRE_TOL = 0.145 -- the column never reaches into the screen middle (|dx| < 14.5% of the width: HudController's rule)
P5.SLIDE = 0.25 -- seconds of the collapse / expand slide

-- (hc-hud3, owner decision 89 "walking B": the same places, lighter) On a touch screen (U.StickShown) the four are small round
-- pixel keys (client/UI/RoundKey: the icon alone on a see-through face), one column from the top left, no fold tab. Same
-- names, same frames, never under a scale. Their words show beside them on the first visits (MenuController.FirstVisit).
P5.RoundKey = require(Client:WaitForChild("UI"):WaitForChild("RoundKey"))
P5.TouchPad = require(Client:WaitForChild("UI"):WaitForChild("TouchPad"))
P5.KEY = { D = 36, Tap = 44, Gap = 2, Top = 4, TallTop = 30, TallFoot = 8, LowH = 322, Icons = { Pets = "paw", Index = "book", Spot = "house", Stats = "stats" } }

-- active (its window is open): the gold glow ring + a gold label; disabled (in a match): grey. (kit-b U8) The tiles are kit B
-- stone tiles (NeonKit.Tile Skin "Sign"): active = the gold face, disabled = the sunk well; the skin paints its own label
local function paintTile(entry)
	local tile = entry.Tile
	entry.Button:SetAttribute("Disabled", entry.Disabled == true)
	if entry.Key then
		local gold = entry.Active or (entry.Pointed and not entry.Disabled)
		local pay = entry.Pay == true and not gold and not entry.Disabled
		entry.Key:Set({
			Look = gold and "on" or (entry.Disabled and "off" or "ready"),
			Badge = entry.Badged and "bang" or (pay and "pay" or nil),
			Halo = pay,
		})
		entry.Button:SetAttribute("Pay", pay or nil)
		P5.placeWords()
		return
	end
	local color = entry.Disabled and "Grey" or entry.Color
	-- (U9-9 look 2) a tile the tutorial points at (SetPointed) wears the same gold face: the kit's Selected look
	local gold = entry.Active or (entry.Pointed and not entry.Disabled)
	-- (owner decision 75) something in the Home window can be paid now: the calm glow (P5.paintPay). Never under the gold
	-- face: the open window's tile and the tile the tutorial's arrow points at keep the kit's Selected look
	local pay = entry.Pay == true and not gold and not entry.Disabled
	if entry.Painted ~= tostring(color) .. tostring(gold) .. tostring(pay) then
		entry.Painted = tostring(color) .. tostring(gold) .. tostring(pay)
		tile.SetColor(gold and "Gold" or (pay and "Pay" or color))
		P5.paintPay(entry, pay)
		tile.Card.SetGlow(entry.Active == true)
		if tile.Label and tile.Skin ~= "Sign" then
			tile.Label.TextColor3 = entry.Active and Theme.Lighten(GOLD, 0.45) or WHITE
		end
	end
end

-- (owner decisions 74 / 75: no buy plates on the plot, the Home button says when something can be bought) The Home tile's
-- glow: a square gold rim outside the tile's wood edge, the pale gold face with a gold lip (NeonKit's "Pay" look) and a
-- small gold block with the pixel up arrow in its corner. It comes with P5.PAY.Beats slow steps of its rim between gold and
-- light gold, then it stands still: nothing blinks while the player plays. The folded column's tab wears the same look.
P5.PAY = { Rim = 3, Out = 3, Chip = 28, Beats = 3, Beat = 0.45, Gap = 60 }

-- a gold rim round `host` (a tile's Entry_ frame, the tab), P5.PAY.Out px outside it: past the host's wood edge
function P5.payRim(host, z)
	local out = P5.PAY.Out
	local rim = makeFrame(host, "PayRim", {
		Position = UDim2.fromOffset(-out, -out),
		Size = UDim2.new(1, 2 * out, 1, 2 * out),
		Visible = false,
		ZIndex = z or 1,
	})
	local edge = stroke(rim, Theme.Sign.Gold, P5.PAY.Rim, 0)
	edge.Name = "SignEdge"
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	return rim, edge
end

function P5.paintPay(entry, on)
	if on and not entry.PayRim then
		entry.PayRim, entry.PayEdge = P5.payRim(entry.Root, 2) -- (over the tile's shadow, under the corner block)
		entry.PayChip = P5.signChip(entry.Root, "PayChip", Theme.Sign.Gold, "arrowup", P5.PAY.Chip)
		entry.PayChip.AnchorPoint = Vector2.new(0.5, 0.5)
		entry.PayChip.ZIndex = 5
		P5.placePayChip()
	end
	if entry.PayRim then
		entry.PayRim.Visible = on == true
		entry.PayChip.Visible = on == true
	end
	entry.Button:SetAttribute("Pay", on == true or nil)
end

-- the glow's corner block: on the corner of the other tiles' red "!", clear of the tile above; with a tile beside it (two
-- columns) further in, so it ends with the rim and keeps off that tile
function P5.placePayChip()
	local chip = Entries.Spot and Entries.Spot.PayChip
	if chip then
		chip.Position = UDim2.new(1, (U.Cols or 1) > 1 and -10 or -5, 0, 11)
	end
end

-- the rim's few slow steps when the glow comes (again at most every P5.PAY.Gap s: Cash that goes up and down round one
-- price does not make it blink)
function P5.payBeats()
	local now = os.clock()
	if U.PayBeatAt and now - U.PayBeatAt < P5.PAY.Gap then
		return
	end
	U.PayBeatAt = now
	task.spawn(function()
		for i = 1, 2 * P5.PAY.Beats do
			local color = (i % 2 == 1) and Theme.Sign.Stone or Theme.Sign.Gold
			for _, edge in ipairs({ Entries.Spot and Entries.Spot.PayEdge or false, U.TabPayEdge or false }) do
				if edge then
					edge.Color = color
				end
			end
			if Entries.Spot and Entries.Spot.Key then
				Entries.Spot.Key:HaloColor(color)
			end
			task.wait(P5.PAY.Beat)
		end
	end)
end

-- (hc-homepads) picks `button` for a player on a gamepad (Roblox's own UI selection: A presses it, the stick moves on);
-- nil gives the stick back when the pick is still inside `win`
function P5.padPick(button, win)
	pcall(function()
		local service = game:GetService("GuiService")
		if button then
			if require(Shared:WaitForChild("DeviceWords")).Device() == "gamepad" then
				service.SelectedObject = button
			end
		elseif service.SelectedObject and service.SelectedObject:IsDescendantOf(win.Holder) then
			service.SelectedObject = nil
		end
	end)
end

-- What the Home window can sell right now: { StationId... } in the window's order, "Prestige" last when it is ready and
-- the player has not looked at it yet (it costs nothing and resets the home, so it glows until the window was opened
-- once, not for the rest of the game). Empty before the save is here, without a home and in a match.
function P5.homePayable()
	local out = {}
	if not P2.hasHome() or inMatch() or (State.IsLoaded and not State.IsLoaded()) then
		return out
	end
	local home, cash = P2.homeData(), P2.cashBalance()
	for _, entry in ipairs(P2.catalogCall("AvailablePads", home) or {}) do
		if type(entry) == "table" and type(entry.StationId) == "string" and not entry.Locked then
			if entry.Prestige then
				if Home.PrestigeSeen ~= math.floor(tonumber(home.Prestige) or 0) then
					out[#out + 1] = entry.StationId
				end
			elseif (tonumber(entry.Price) or 0) <= cash then
				out[#out + 1] = entry.StationId
			end
		end
	end
	return out
end

-- the Home tile and the folded tab follow what can be paid (State, Cash, the plot, a match, the window; P5.watchSheets
-- asks again when the tutorial's arrow comes to a tile or leaves it)
function P5.refreshPay()
	local entry = Entries.Spot
	if not entry then
		return
	end
	-- (quiet while the tutorial's arrow stands at a menu tile, Pets as much as Home: one gold thing to press at a time; and
	-- through its first chapter: the home claimed at its second step has the free garden to build all the way to chapter 2)
	local pointed, early = P5.tutorialWantsMenu()
	local on = not pointed and not early and #P5.homePayable() > 0
	if on == (entry.Pay == true) then
		return
	end
	entry.Pay = on
	paintTile(entry)
	P5.paintTab()
	if on then
		P5.payBeats()
	end
end

local function buildTile(column, spec, index)
	local entry = { Id = spec.Id, Color = spec.Color, Spec = spec }
	entry.Root = makeFrame(column, (spec.Gear and "Gear_" or "Entry_") .. spec.Id, {
		Size = UDim2.fromOffset(P5.TILE, P5.TILE),
		LayoutOrder = index,
		ZIndex = 2,
	})
	function entry.SetBadge(on)
		entry.Badged = on == true
		if entry.Key then
			paintTile(entry)
		else
			entry.Tile.SetBadge(on)
			P5.paintTab() -- a folded column still shows that a tile wants attention
		end
	end
	Entries[spec.Id] = entry
	P5.dressEntry(entry)
	P5.tileVisibility(entry) -- a battle on a landscape phone (SetColumnHidden) / a collapsed column hide the tiles
	return entry
end

-- the entry's button for the screen it is on: a round key where Roblox's thumbstick shows, else the stone tile. Again when
-- that turns out later (P5.stickShown is latched once in a session) or the keys' size changes (the jump button's)
function P5.dressEntry(entry)
	local spec = entry.Spec
	local touch = U.StickShown == true
	local d = touch and P5.TouchPad.Even(P5.KEY.D) or 0
	if entry.Dressed == d then
		return
	end
	entry.Dressed = d
	if entry.Button then
		entry.Button:Destroy()
		for _, part in ipairs({ entry.PayRim or false, entry.PayChip or false, entry.Word and entry.Word.Root or false }) do
			if part then
				part:Destroy()
			end
		end
		entry.PayRim, entry.PayEdge, entry.PayChip, entry.Word = nil, nil, nil, nil
	end
	local function press()
		safe("menu " .. spec.Id, spec.Action)
	end
	entry.Painted = nil
	if touch then
		local tap = P5.TouchPad.Tap(P5.KEY.Tap)
		entry.Tile, entry.Label = nil, nil
		entry.Key = P5.RoundKey.New(entry.Root, { Name = "MenuButton_" .. spec.Id, D = d, Tap = tap, Role = Theme.Sign.StoneLip,
			Icon = P5.KEY.Icons[spec.Id], IconPx = d >= 44 and 27 or 18, Own = true })
		entry.Key.Root.Activated:Connect(press)
		entry.Button = entry.Key.Root
		entry.Root.Size = UDim2.fromOffset(tap, tap)
	else
		local tile = P5.Kit.Tile({
			Name = "MenuButton_" .. spec.Id,
			Size = P5.TILE,
			Color = spec.Color,
			Icon = spec.Icon,
			Label = (not spec.Gear) and spec.Label or nil, -- the gear stays icon-only
			Glow = false,
			Skin = "Sign", -- (kit-b U8) the pitch's HUD tiles
			Parent = entry.Root,
			Callback = press,
		})
		entry.Key = nil
		entry.Tile, entry.Button, entry.Label = tile, tile.Root, tile.Label
		entry.Root.Size = UDim2.fromOffset(P5.TILE, P5.TILE)
		tile.SetBadge(entry.Badged == true)
	end
	-- icon-only tiles (the small row) name themselves on hover / long-press
	CloudUI.Tooltip(entry.Button, function()
		return spec.Label
	end)
	paintTile(entry)
end

-- (hc-hud3) the first visits: the tutorial is not finished, or the HUD came up less than P5.WORDS_S s ago. The words beside
-- the round keys show then (here and on DailyController's Gift key). Nothing is saved for it: the tutorial's own state is
P5.WORDS_S = 12
P5.WORDS_W = 60 -- px right of the keys that the words may take
function MenuController.FirstVisit()
	if os.clock() - (U.BuiltAt or os.clock()) < P5.WORDS_S then
		return true
	end
	P5.tutorialWantsMenu() -- (finds the module)
	local ok, st = pcall(function()
		return P5.Tutorial and P5.Tutorial.GetState()
	end)
	return not (ok and type(st) == "table" and st.Done == true)
end

-- the battle's top card (a phone's spectator keeps the menu beside it; a fighter's keys are put away)
function P5.battleCard()
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local cur = pg and pg:FindFirstChild("NimbusBattle")
	if not (cur and cur:IsA("ScreenGui") and cur.Enabled) then
		return false
	end
	for _, name in ipairs({ "Root", "TopCard" }) do
		cur = cur and cur:FindFirstChild(name)
		if not (cur and cur:IsA("GuiObject") and cur.Visible) then
			return false
		end
	end
	return cur.AbsoluteSize.X > 4
end

-- a window docked beside the menu on a low landscape phone (under LowH gui px one column leaves no room for a tall toast
-- under it), or a battle watched there: its card is laid out right of the closed-up keys (attribute CompactRight)
function P5.docked()
	local area = guiSize()
	if area.X < area.Y or area.Y >= P5.KEY.LowH then
		return false
	end
	local ok, docks = pcall(P5.Kit.OpenDocks)
	return (ok and type(docks) == "table" and #docks > 0) or P5.battleCard()
end

MenuController.BattleCard = P5.battleCard -- (DailyController: no word beside the Gift key either while a battle is watched)

-- the words right of the keys: only beside one column, never over the HUD's top-left panel or the guide's strip, and not
-- on the key the tutorial's arrow stands at (the arrow takes that place)
function P5.placeWords()
	local want = U.StickShown == true and (U.Cols or 1) == 1 and P5.hudTopLeftBottom() <= 0 and not P5.battleCard() and MenuController.FirstVisit()
	local column = U.Column
	if want and P5.Tutorial and P5.Tutorial.GuideBox and column then
		-- (the guide's strip or card lies there for the moment)
		local ok, g = pcall(P5.Tutorial.GuideBox)
		local p, s = column.AbsolutePosition, column.AbsoluteSize
		if ok and g and g.x0 < p.X + s.X + P5.WORDS_W and g.y0 < p.Y + s.Y and g.y1 > p.Y then
			want = false
		end
	end
	local widest = 0
	for _, entry in pairs(Entries) do
		if entry.Key then
			local on = want and not entry.Pointed
			if on and not entry.Word then
				local word = P5.RoundKey.Word(entry.Root, entry.Spec.Label)
				word.Root.Position = UDim2.fromOffset((entry.Key.Tap + entry.Key.D) / 2 + 6, (entry.Key.Tap - word.H) / 2)
				entry.Word = word
			end
			if entry.Word then
				entry.Word.Root.Visible = on
				widest = math.max(widest, want and entry.Word.W + 6 or 0)
			end
		end
	end
	if widest ~= (U.WordsW or 0) then
		U.WordsW = widest -- (the side hint stands right of them)
		return true
	end
	return false
end

-- A tile shows unless a battle holds the left edge (SetColumnHidden) or the column is folded away (after its slide).
function P5.tileVisibility(entry)
	if entry and entry.Root then
		entry.Root.Visible = not U.ColumnHidden and not U.TilesFolded and not U.Covered
	end
end

-- Roblox's touch thumbstick is (or will be) on screen: a touch-only device, or a screen where PlayerModule's TouchGui
-- shows a thumbstick frame although the device also has a keyboard (Studio's device emulator, touch laptops,
-- tablets with a keyboard: TouchEnabled AND KeyboardEnabled, so `touchDevice` is false there). The column then uses
-- the touch layout: the band above the stick, thumb-sized tiles and tab. Polled by P5.watchSheets until it is true.
-- LATCHED: once seen, true for the rest of the session. PlayerModule hides the stick on respawn and while the Esc menu
-- is open (TouchGui.Enabled, not read here) and on every mouse / keyboard input of a hybrid device (the frame's
-- Visible); following those would snap the column between layouts. A keyboard-only PC never gets the stick frames.
function P5.stickShown()
	if touchDevice or U.StickSeen then
		return true
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = pg and pg:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	if not (frame and frame:IsA("GuiObject") and frame.Visible) then
		return false
	end
	for _, name in ipairs(K.STICK_FRAMES) do
		local stick = frame:FindFirstChild(name)
		if stick and stick:IsA("GuiObject") and stick.Visible then
			U.StickSeen = true -- latched for the session (U lives as long as the client)
			return true
		end
	end
	return false
end

-- Design size of the column frame for `cols` tile columns: the tiles plus the arrow tab beside them.
function P5.columnSize(cols)
	local rows = math.ceil(#MENU / cols)
	if U.StickShown then
		local tap = P5.TouchPad.Tap(P5.KEY.Tap)
		local w = cols * (tap + P5.KEY.Gap) - P5.KEY.Gap
		return w, rows * (tap + P5.KEY.Gap) - P5.KEY.Gap, w
	end
	local tilesW = cols * P5.TILE + (cols - 1) * P5.GAP
	return tilesW + P5.TAB_GAP + P5.TAB_W, rows * P5.TILE + (rows - 1) * P5.GAP, tilesW
end

-- Places the tiles in `cols` columns (row by row: Pets Index / Home Stats in two columns) and the tab beside
-- the last row, right after its last tile (the gear: with 3 columns that row holds only 2 tiles, and the tab must not
-- leave an empty slot before it). Sets U.ColumnW / U.ColumnH / U.TilesW / U.TabX (design px).
function P5.placeTiles(cols)
	local touch = U.StickShown == true
	local size = touch and P5.TouchPad.Tap(P5.KEY.Tap) or P5.TILE
	if U.Cols == cols and U.ColsSize == size then
		return
	end
	U.Cols = cols
	U.ColsSize = size
	local pitch = size + (touch and P5.KEY.Gap or P5.GAP)
	local w, h, tilesW = P5.columnSize(cols)
	for index, spec in ipairs(MENU) do
		local entry = Entries[spec.Id]
		if entry and entry.Root then
			local i = index - 1
			P5.dressEntry(entry)
			entry.Root.Position = UDim2.fromOffset((i % cols) * pitch, math.floor(i / cols) * pitch)
		end
	end
	local lastRow = #MENU - (math.ceil(#MENU / cols) - 1) * cols
	U.ColumnW, U.ColumnH, U.TilesW = w, h, tilesW
	U.TabX = lastRow * (P5.TILE + P5.GAP) - P5.GAP + P5.TAB_GAP
	U.Column.Size = UDim2.fromOffset(w, h)
	P5.placePayChip()
	if U.Tab then
		P5.showTab()
	end
	if U.Tab and not touch then
		U.Tab.Size = UDim2.fromOffset(w - tilesW - P5.TAB_GAP, P5.TILE)
		U.Tab.Position = UDim2.fromOffset(U.TabX, h - P5.TILE)
		P5.sizeTabHit()
	end
end

-- (hc-hud3) the fold tab belongs to the PC's tiles; a touch screen's round keys are never folded away
function P5.showTab()
	U.Tab.Visible = not U.StickShown and not U.ColumnHidden and not U.Covered
end

-- (Pitch 2 look review r0, the lobby:fold render) the "!" on the folded tab's red block. PixelIcon draws whole screen-px
-- cells (an 18 px icon never under 2 px a cell), so under the column's scale below 1 (0.85 on a 1080p desktop, about 0.7
-- on a phone) the 18 px bang drew 18 screen px on a 15 - 16 px face, over its top edge and its lip. The bang is 18 px
-- where its drawn cells fit the face above the lip with a px to spare, else the 9 px one (1 px cells), centred on that
-- face. Again whenever the column's scale changes (relayoutMenu)
function P5.fitTabBang()
	local badge = U.TabBadge
	if not badge then
		return
	end
	local s = U.ColumnScale and U.ColumnScale.Scale or 1
	s = s > 0 and s or 1
	local room = P5.BADGE - P5.BADGE_LIP
	local px = (PixelIcon.BoxPx(18, 0, s) + 1 <= room) and 18 or 9
	local bang = badge:FindFirstChild("Mark")
	if bang and bang:GetAttribute("BangPx") == px then
		return
	end
	if bang then
		bang:Destroy()
	end
	bang = PixelIcon.New(badge, "bang", px, Theme.Sign.Text)
	if not bang then
		return
	end
	bang.Name = "Mark"
	bang:SetAttribute("BangPx", px)
	bang.AnchorPoint = Vector2.new(0.5, 0)
	bang.Position = UDim2.new(0.5, 0, 0, math.floor((room - px) / 2))
	bang.ZIndex = 6
	for _, cell in ipairs(bang:GetChildren()) do
		if cell:IsA("GuiObject") then
			cell.ZIndex = 6
		end
	end
end

-- the fold tab's hit pad (a PC with a touch screen, until Roblox's thumbstick shows and the round keys come): 44 screen px
-- each way at the column's scale, from the tab's bottom-left corner
function P5.sizeTabHit()
	local hit, tab = U.TabHit, U.Tab
	if not (hit and tab) then
		return
	end
	local s = U.ColumnScale and U.ColumnScale.Scale or 1
	s = s > 0 and s or 1
	local need = math.ceil(44.5 / s)
	hit.Size = UDim2.fromOffset(math.max(tab.Size.X.Offset, need), math.max(tab.Size.Y.Offset, need))
	hit.Visible = UserInputService.TouchEnabled == true
end

-- The tab's arrow points where a click sends the column ("<" fold away, ">" bring back); while folded, a red dot
-- repeats any tile's badge (new pets, Index rewards).
function P5.paintTab()
	if not U.Tab then
		return
	end
	local arrow = U.Collapsed and ">" or "<"
	if U.TabArrow:GetAttribute("Dir") ~= arrow then
		U.TabArrow:SetAttribute("Dir", arrow)
		local old = U.TabArrow:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		local icon = PixelIcon.New(U.TabArrow, U.Collapsed and "arrow" or "left", 27, Theme.Sign.Text)
		if icon then
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.ZIndex = 4
			for _, cell in ipairs(icon:GetChildren()) do
				cell.ZIndex = 4
			end
		end
	end
	-- (owner decision 75) folded away, the tab wears the Home tile's glow: the pale gold face, the gold lip and rim
	local pay = U.Collapsed == true and Entries.Spot ~= nil and Entries.Spot.Pay == true and not Entries.Spot.Disabled
	if (U.TabPay == true) ~= pay then
		U.TabPay = pay
		if pay and not U.TabPayRim then
			U.TabPayRim, U.TabPayEdge = P5.payRim(U.Tab, 3)
		end
		if U.TabPayRim then
			U.TabPayRim.Visible = pay
		end
		U.Tab.BackgroundColor3 = pay and Theme.Sign.Selected or Theme.Sign.Tile
		local lip = U.Tab:FindFirstChild("Lip")
		if lip then
			lip.BackgroundColor3 = pay and Theme.Sign.Gold or Theme.Sign.StoneLip
		end
		U.Tab:SetAttribute("Pay", pay or nil)
	end
	local badge = false
	if U.Collapsed then
		for _, entry in pairs(Entries) do
			local dot = entry.Tile and entry.Tile.Badge
			badge = badge or (dot ~= nil and dot.Visible == true)
		end
	end
	if U.TabBadge.Visible ~= badge then
		U.TabBadge.Visible = badge
		-- (Pitch 2 item 04) the arrow steps down under the "!" block while it shows
		U.TabArrow.Position = UDim2.fromOffset(0, badge and P5.BADGE_DROP or 0)
	end
	if U.Tab:GetAttribute("Collapsed") ~= (U.Collapsed == true) then
		U.Tab:SetAttribute("Collapsed", U.Collapsed == true)
	end
end

-- Folds the column away against the left edge (only the tab stays) or brings it back. Remembered for the session
-- (U.Collapsed lives as long as the client; the menu gui never resets on respawn).
function P5.setCollapsed(on, animate)
	on = on == true and not U.StickShown -- (a touch screen has no tab to bring it back)
	if U.Collapsed == on then
		return
	end
	U.Collapsed = on
	U.FoldSerial = (U.FoldSerial or 0) + 1
	local serial = U.FoldSerial
	if not on then
		U.TilesFolded = false
		for _, entry in pairs(Entries) do
			P5.tileVisibility(entry)
		end
	end
	P5.paintTab()
	if gui and gui:GetAttribute("MenuCollapsed") ~= on then
		gui:SetAttribute("MenuCollapsed", on)
	end
	P5.slideAnimate = animate == true
	relayoutMenu()
	P5.slideAnimate = false
	if on then
		-- the tiles hide once they are off screen: nothing measures, rings or selects a tile nobody can see
		local function fold()
			if U.Collapsed and U.FoldSerial == serial then
				U.TilesFolded = true
				for _, entry in pairs(Entries) do
					P5.tileVisibility(entry)
				end
			end
		end
		if animate then
			task.delay(P5.SLIDE + 0.05, fold)
		else
			fold()
		end
	end
end

-- The tutorial needs a tile while one of its steps points at the menu: a folded column comes back for it.
-- -> pointed, early (its first chapter runs: P5.refreshPay)
function P5.tutorialWantsMenu()
	if P5.Tutorial == nil then
		P5.Tutorial = false
		local controllers = script.Parent
		local inst = controllers and controllers:FindFirstChild("TutorialController")
		if inst then
			local ok, mod = pcall(require, inst)
			if ok and type(mod) == "table" and type(mod.GetState) == "function" then
				P5.Tutorial = mod
			end
		end
	end
	if not P5.Tutorial then
		return false, false
	end
	local ok, st = pcall(P5.Tutorial.GetState)
	local live = ok and type(st) == "table" and not st.Done
	return live and type(st.Target) == "table" and st.Target.Kind == "Menu", live and st.Chapter == 1
end

P5.POINT_TOP = 12 -- (hc-homepads) a 2 x 2 grid steps up for the tutorial's arrow no higher than this (gui px; P5.pointRow) ...
P5.POINT_ROOM = 84 -- ... and no farther than the arrow needs, its 15 px bounce included (TutorialController's, 68 px long)
-- (hc-homepads) A low landscape phone's 2 x 2 grid stood in the middle of the band over the thumbstick, so the tutorial's
-- arrow had no free side at any tile. While it points at one, the grid makes room for it on the tile's open side: up when the
-- tile is in the last row (the arrow under it), down when it is in the first (the arrow over it); relayoutMenu. Never with a
-- window open (SetPointed is off then): toasts and Nimbus' tile beside a window are laid out round the grid at its own place.
-- -> the row pointed at (1 = the first), nil = none
function P5.pointRow()
	if U.Docked then
		return nil
	end
	for index, spec in ipairs(MENU) do
		local entry = Entries[spec.Id]
		if entry and entry.Pointed then
			return math.ceil(index / (U.Cols or 1))
		end
	end
	return nil
end

function P5.followPointer()
	local row = P5.pointRow()
	if row ~= U.PointRow then
		U.PointRow = row
		if (U.Cols or 1) > 1 then
			P5.slideAnimate = true
			relayoutMenu()
			P5.slideAnimate = false
		end
	end
end

local function buildColumn()
	local column = makeFrame(gui, "MenuColumn", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, K.EDGE, 0.5, 0),
		ZIndex = 2,
	})
	U.Column = column
	U.BuiltAt = os.clock()
	U.StickShown = P5.stickShown()
	U.ColumnScale = Util.Create("UIScale", { Name = "ViewportScale", Scale = 1, Parent = column })
	for index, spec in ipairs(MENU) do
		buildTile(column, spec, index)
	end
	-- the hide / show tab: a slim navy tab with an arrow, beside the last tile (the gear), so the tutorial's pointer
	-- at Pets / Team / Index / Home never lands on it
	-- (kit-b U8) a stone tab in a wood edge like the tiles, the arrow in brown
	local tab = Util.Create("TextButton", {
		Name = "Toggle",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Sign.Tile,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = column,
	})
	U.TabStroke = stroke(tab, Theme.Sign.Wood, 3, 0)
	U.TabStroke.LineJoinMode = Enum.LineJoinMode.Miter
	-- (LOOK-ui) the tab is a kit block like the tiles: the same 6 px stone lip, and the arrow a PixelIcon ("left" while the
	-- column is out, "arrow" (right) while folded; attribute Dir "<" / ">"), not the "<" letter
	makeFrame(tab, "Lip", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Sign.StoneLip,
		ZIndex = 3,
	})
	U.TabArrow = makeFrame(tab, "Arrow", {
		Size = UDim2.new(1, 0, 1, -6),
		ZIndex = 4,
	})
	-- (Pitch 2 item 04_world_ui, the owner's pick B: the 14 px pink dot straddled the tab's corner, half off the folded
	-- tab at the screen's edge) the "!" is a red kit block INSIDE the tab's top (a 2 px mitred wood edge, a 3 px lip, the
	-- pixel bang in the kit's brown ink); the arrow steps down under it while it shows (P5.paintTab)
	U.TabBadge = makeFrame(tab, "Badge", {
		Position = UDim2.fromOffset(P5.BADGE_X, P5.BADGE_X),
		Size = UDim2.fromOffset(P5.BADGE, P5.BADGE),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Sign.Red,
		Visible = false,
		ZIndex = 5,
	})
	local badgeEdge = stroke(U.TabBadge, Theme.Sign.Wood, 2, 0)
	badgeEdge.Name = "SignEdge"
	badgeEdge.LineJoinMode = Enum.LineJoinMode.Miter
	makeFrame(U.TabBadge, "Lip", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, P5.BADGE_LIP),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Sign.RedLip,
		ZIndex = 5,
	})
	-- (the mock's tab and the NPC signs' "!": the kit's brown ink on the block; it was stone) its size follows the
	-- column's scale (P5.fitTabBang)
	P5.fitTabBang()
	U.Tab = tab
	tab.Activated:Connect(function()
		safe("menu fold", P5.setCollapsed, not U.Collapsed, true)
	end)
	-- (Pitch 2 F0 A, look review of finish pass A, major 7: the tab is 21 px wide on a small screen) on touch an invisible hit pad
	-- over the tab, reaching right into the free sky, gives the thumb 44 screen px each way (P5.sizeTabHit); the tab's
	-- look stays the slim kit tab
	U.TabHit = Util.Create("TextButton", {
		Name = "ToggleHit",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Visible = false,
		ZIndex = 6,
		Parent = tab,
	})
	U.TabHit:SetAttribute("HitFor", "Toggle")
	U.TabHit.Activated:Connect(function()
		safe("menu fold", P5.setCollapsed, not U.Collapsed, true)
	end)
	CloudUI.Tooltip(tab, function()
		return U.Collapsed and "Show menu" or "Hide menu"
	end)
	P5.placeTiles(1)
	P5.paintTab()
end

-- Phase 5 (6.6): on a portrait phone a window is a bottom sheet; while ANY docked sheet is up (ours, the Care / Index /
-- Fusion windows, the dungeon or arena side panels) the tile grid steps aside so the screen stays <= 60% covered.
-- Checked 4 times a second, only on portrait screens: the ScreenGuis' window holders carry NeonKit.Dock's DockMode.
function P5.sheetUp()
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	for _, g in ipairs(pg and pg:GetChildren() or {}) do
		if g:IsA("ScreenGui") and g.Enabled then
			for _, holder in ipairs(g:GetChildren()) do
				if holder:IsA("GuiObject") and holder.Visible and holder:GetAttribute("DockMode") == "Sheet" then
					return true
				end
			end
		end
	end
	return false
end

-- The bottom (gui px; both guis keep Roblox's inset) of HudController's top-left panels, 0 when none is shown.
function P5.hudTopLeftBottom()
	local hud = P5.Hud
	if not (hud and hud.Parent and hud.Enabled) then
		return 0
	end
	return tonumber(hud:GetAttribute("TopLeftBottom")) or 0
end

-- relayout as soon as the HUD's top-left panels appear / go (the portrait grid steps below them)
function P5.watchHud()
	if P5.Hud and P5.Hud.Parent then
		return
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	if hud and hud:IsA("ScreenGui") then
		P5.Hud = hud
		hud:GetAttributeChangedSignal("TopLeftBottom"):Connect(function()
			safe("hud panels", relayoutMenu)
		end)
		-- (lane hc-small, R3) the strips' foot moved (the wallet changed): the docked Home / Stats follow it
		hud:GetAttributeChangedSignal("StripsFloor"):Connect(function()
			safe("hud strips", relayoutMenu)
		end)
		hud:GetPropertyChangedSignal("Enabled"):Connect(function()
			safe("hud panels", relayoutMenu)
		end)
		safe("hud panels", relayoutMenu)
	end
end

function P5.watchSheets()
	task.spawn(function()
		while gui and gui.Parent do
			P5.watchHud()
			local area = guiSize()
			local hide = area.X < area.Y and P5.sheetUp()
			if U.Column and hide ~= (U.SheetHidden == true) then
				U.SheetHidden = hide
				U.Column.Visible = not hide
				if not hide then
					safe("menu covers", P5.applyCovers) -- (look review r0) a cover asked for while the column was away
				end
			end
			-- a tutorial step that points at a tile brings a folded column back (the ring needs the tile on screen)
			local main = P5.lazy("Main", script.Parent, "MainMenuController")
			if main and type(main.IsOpen) == "function" and main.IsOpen() then
				U.BuiltAt = os.clock() -- (behind the title screen nobody sees the first visit's words: their time starts after it)
			end
			local pointed, early = P5.tutorialWantsMenu()
			if pointed ~= (U.TutorialPoints == true) or early ~= (U.TutorialEarly == true) then
				U.TutorialPoints, U.TutorialEarly = pointed, early
				safe("home pay", P5.refreshPay)
			end
			safe("menu point", P5.followPointer)
			if U.StickShown and U.Docked ~= P5.docked() then
				safe("menu dock", relayoutMenu)
			end
			if P5.placeWords() then
				safe("menu words", relayoutMenu)
			end
			if U.Collapsed and pointed then
				safe("menu unfold", P5.setCollapsed, false, true)
			elseif U.Collapsed then
				safe("menu tab", P5.paintTab) -- the tab's dot follows the tiles' badges
			end
			-- Roblox's thumbstick appeared (hybrid devices, the emulator): the column moves above it, for good (latched)
			if U.Column and not U.StickShown and P5.stickShown() then
				safe("menu stick", relayoutMenu)
			end
			task.wait(0.25)
		end
	end)
end

-- the column's place and scale: left-centre on desktops; on touch landscape screens (P5.stickShown: a touch device or
-- Roblox's thumbstick on screen) in the band between the top margin and the thumbstick; on portrait phones above the
-- bottom sheet's top (0.44 H). One column when it fits at P5.MIN_TILE_PX per tile, else two; folded (U.Collapsed) the
-- column sits left of the edge with only its tab showing.
function relayoutMenu()
	if not gui or not U.Column then
		return
	end
	local area = guiSize()
	local factor = screenFactor()
	local touchLayout = P5.stickShown() -- first: it latches U.StickSeen, which screenMargin reads
	U.StickShown = touchLayout
	if touchLayout and U.Collapsed then
		P5.setCollapsed(false)
	end
	local margin = screenMargin()
	local pref = factor * P5.TILE_PX / P5.TILE
	local minScale = P5.MIN_TILE_PX / P5.TILE
	if touchLayout then
		pref, minScale = 1, 1 -- (the round keys are screen px)
	end
	local first, avail -- gui px: the top of the band the column is centred in, and its height
	if area.X >= area.Y then
		local bottom = area.Y - margin
		if touchLayout then
			-- the ring's size follows TouchControlFrame's AbsoluteSize, which is this gui area (neither ignores the top
			-- bar), not the camera viewport: a 540 px tall screen (482 px area) still gets the small ring
			local big = math.min(area.X, area.Y) > K.STICK_BIG
			bottom = area.Y - (big and K.STICK_TOP_LARGE or K.STICK_TOP_SMALL) - K.STICK_GAP
		end
		first = touchLayout and P5.KEY.Top or margin
		avail = bottom - first
	else
		local inset = P5.inset()
		local bottom = (area.Y + inset) * 0.44 - inset - margin -- the bottom sheet's top edge (0.44 of the SCREEN)
		first = margin + 80 * factor -- under the HUD's top-left corner
		if touchLayout then
			-- (hc-hud3) right under the row of moneys; the column goes away for a sheet, so it needs no margin over one
			first = P5.KEY.TallTop
			bottom = bottom + margin - P5.KEY.TallFoot
		end
		local hudBottom = P5.hudTopLeftBottom()
		if hudBottom > 0 and hudBottom + margin > first then
			-- a party / match panel is up: there is no room for it beside the tiles on a phone this narrow, so the
			-- panel keeps the top-left corner and the tiles step below it (no sheet is up: the tiles hide for one)
			first = hudBottom + margin
			local _, h2 = P5.columnSize(2)
			bottom = math.max(bottom, first + h2 * pref)
		end
		avail = math.max(60, bottom - first)
	end
	-- one column when it fits with tiles >= MIN_TILE_PX, else the fewest columns that do
	local cols = 1
	while cols < P5.MAX_COLS and avail < select(2, P5.columnSize(cols)) * minScale do
		cols = cols + 1
	end
	-- (hc-hud3) beside a docked window on a low phone the round keys close up to two by two:
	-- the room under them is the toasts' (owner decisions 22 and 36), as it was under the stone tiles
	U.Docked = touchLayout and P5.docked()
	if U.Docked then
		cols = math.max(cols, 2)
	end
	local low = touchLayout and area.X >= area.Y and area.Y < P5.KEY.LowH
	U.Column:SetAttribute("CompactRight", low and margin + 2 * P5.TouchPad.Tap(P5.KEY.Tap) + P5.KEY.Gap or nil) -- (gui px)
	P5.placeTiles(cols)
	local w, h = U.ColumnW, U.ColumnH
	-- never into the middle of the screen (a narrow portrait phone): the column's right edge stays left of it
	local camera = workspace.CurrentCamera
	local vpX = (camera and camera.ViewportSize.X > 2) and camera.ViewportSize.X or area.X
	-- (LOOK-ui) the free scale stays (the owner's 56 px tile at 1080p): the tiles' icons, edges and lips snap to whole
	-- screen px themselves (PixelIcon.New, PixelIcon.WholeTree on NimbusMenu)
	local scale = touchLayout and 1 or math.min(pref, avail / h, math.max(minScale * 0.9, (vpX * (0.5 - P5.CENTRE_TOL) - 2 - margin) / w))
	local top = first + (touchLayout and 0 or math.max(0, (avail - h * scale) / 2))
	if U.PointRow and cols == 2 and touchLayout and area.X >= area.Y and P5.hudTopLeftBottom() <= 0 then
		-- (hc-homepads) room for the tutorial's arrow (P5.pointRow)
		local band = first + avail
		if U.PointRow == 1 then
			top = math.max(top, math.min(band - h * scale, P5.POINT_ROOM))
		else
			top = math.min(top, math.max(P5.POINT_TOP, band + K.STICK_GAP - P5.POINT_ROOM - h * scale))
		end
	end
	U.ColumnScale.Scale = scale
	P5.sizeTabHit()
	P5.fitTabBang()
	-- a squeezed column (short screens) grows its labels so they stay >= 14 screen px
	local labelPx = math.min(26, math.max(18, math.ceil(14.5 / math.max(scale, 0.3))))
	-- ... and so does the "!" of a tile's red badge (its dot grows around it)
	local markPx = math.max(14, math.ceil(14.5 / math.max(scale, 0.3)))
	for _, entry in pairs(Entries) do
		if entry.Label then
			entry.Label.TextSize = labelPx
			entry.Label.Size = UDim2.new(1, 12, 0, labelPx + 2)
		end
		local badge = entry.Tile and entry.Tile.Badge
		local mark = badge and badge:FindFirstChild("Mark")
		if mark and mark:IsA("TextLabel") then
			mark.TextSize = markPx
			badge.Size = UDim2.fromOffset(math.max(22, markPx + 4), math.max(22, markPx + 4))
		end
	end
	local left = margin
	if U.Collapsed then
		left = -math.floor(U.TabX * scale + 0.5) -- only the tab shows, flush with the edge
	end
	local goal = UDim2.new(0, left, 0, math.floor(top + 0.5))
	U.Column.AnchorPoint = Vector2.new(0, 0)
	if U.SlideTween then
		U.SlideTween:Cancel()
		U.SlideTween = nil
	end
	if P5.slideAnimate then
		U.SlideTween = tween(U.Column, P5.SLIDE, { Position = goal }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	else
		U.Column.Position = goal
	end
	if Hint.Frame then
		-- next to the column, and never wide enough to reach the middle of the screen
		P5.placeWords()
		local hintLeft = left + w * scale + 10 + (U.WordsW or 0)
		local room = math.max(120, area.X * 0.34 - hintLeft - 28 * factor)
		Hint.Scale.Scale = factor
		Hint.ReadScale = factor -- (C24 round 2: P5.clampHint may shrink the block a little, never under this read scale's 14 px floor)
		Hint.BaseY = math.floor(top + h * scale / 2 + 0.5) -- (playtest 2026-11-28 C24: P5.clampHint moves it off the HUD)
		Hint.Frame.Position = UDim2.new(0, hintLeft, 0, Hint.BaseY)
		Hint.MaxW = math.min(300, math.floor(room / factor))
		P5.clampHint()
	end
	for _, win in pairs(windows) do
		if win.Shown then
			layoutWindow(win)
		end
	end
end

local function setActive(id, on)
	local entry = Entries[id]
	if entry and entry.Active ~= (on and true or false) then
		entry.Active = on and true or false
		paintTile(entry)
	end
end

local function setDisabled(id, on)
	local entry = Entries[id]
	if entry and entry.Disabled ~= (on and true or false) then
		entry.Disabled = on and true or false
		paintTile(entry)
	end
end

function updateMenuActive()
	local petsUp = P5.petsOpen()
	setActive("Pets", petsUp)
	setActive("Index", indexOpen())
	setActive("Stats", windows.Stats ~= nil and windows.Stats.Shown)

	setActive("Spot", windows.Home ~= nil and windows.Home.Shown)
	if petsUp and Entries.Pets then
		Entries.Pets.SetBadge(false)
	end
	-- the Spot tile is greyed out in matches
	setDisabled("Spot", inMatch())
	safe("home pay", P5.refreshPay)
end

-- Red dot on the Index tile while a completed group's reward waits.
local function refreshIndexBadge()
	local entry = Entries.Index
	local index = Index.Module
	if not entry or not index or type(index.ClaimableCount) ~= "function" then
		return
	end
	local ok, count = pcall(index.ClaimableCount)
	entry.SetBadge(ok and type(count) == "number" and count > 0)
end

----------------------------------------------------------------------
-- Stats window
----------------------------------------------------------------------
-- (kit-b U9-3, finding 15) the Stats window on the Signboard kit (the window's Skin "Signboard": the awning, the navy
-- header with "Stats" as its ribbon, the wood frame round the stone body), as the Home window is. Each stat is a raised
-- stone block in its wood edge (P5.signBlock) with a square chip in its group's colour holding the stat's PixelIcon and
-- the number in brown (the pitch's pet stats: chip, caption, number); the groups: obby races sky, tokens gold, egg spins
-- the awning's pink, pets violet. The perks, the battle record and the best times sit under plain Section headings (the
-- owner's ruling 2026-11-14: the ribbon is for window titles only); each difficulty's row is a stone block whose lip and
-- side bar carry the difficulty's colour. The dark wells, the coloured numbers, the round corners went.
P5.STAT_TILES = {
	{ "Matches", "Matches played", "flag", Theme.Sign.Sky }, -- (held-calls C38) the finish flag (was the mountain)
	{ "Wins", "Victories", "trophy", Theme.Sign.Sky },
	{ "WinRate", "Win rate", "target", Theme.Sign.Sky },
	{ "Tokens", "Cloud Tokens", "token", Theme.Sign.Gold }, -- (playtest 2026-11-28 C20: Theme.Currency.Tokens.Name) -- the chip's coin is the token icon (U7a: no second coin)
	{ "Earned", "Tokens earned", "token", Theme.Sign.Gold },
	{ "Spins", "Roulette spins", "gumball", Theme.Sign.Roof },
	{ "Found", "Pets discovered", "book", Theme.Sign.Violet },
	{ "Owned", "Pets owned", "paw", Theme.Sign.Violet },
}

-- a stone card with a plain Section heading over a padded list (the perks, the battle record): the card is the block,
-- its "Inner" frame holds the padding and the list (the block's lip is a child of the card and must stay out of a list)
function P5.statCard(parent, name, title, order)
	local card = P5.signBlock(parent, name, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
	})
	local inner = makeFrame(card, "Inner", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	pad(inner, 14, 8, 14, 14)
	listLayout(inner, Enum.FillDirection.Vertical, 4)
	Theme.StyleTitle(makeText(inner, "Title", title, "Title", 24, P5.HS.Text, {
		Size = UDim2.new(1, 0, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	}), "Section")
	return card, inner
end

local function buildStats(win)
	local content = win.Panel.Content
	local tiles = {} -- key -> value label
	local rows = {} -- difficulty id -> time label

	-- left: stat tiles + pet perks
	local left = scroller(content, "Left", {
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.new(0.55, -21, 1, -28),
	})
	left.ScrollBarImageColor3 = P5.HS.Wood -- (kit-b U9-3)
	pad(left, 2, 2, 12, 6)
	listLayout(left, Enum.FillDirection.Vertical, 10)
	local grid = makeFrame(left, "Tiles", {
		Size = UDim2.new(1, 0, 0, 4 * 94 + 3 * 10),
		LayoutOrder = 1,
	})
	Util.Create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -5, 0, 94),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	for index, spec in ipairs(P5.STAT_TILES) do
		local tile = P5.signBlock(grid, "Tile_" .. spec[1], { LayoutOrder = index })
		local chip = P5.signChip(tile, "Chip", spec[4], spec[3], 30)
		chip.Position = UDim2.fromOffset(12, 10)
		local value = makeText(tile, "Value", "0", "Display", 34, P5.HS.Text, {
			Position = UDim2.fromOffset(52, 5),
			Size = UDim2.new(1, -60, 0, 40),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 34, MinTextSize = 18, Parent = value })
		makeText(tile, "Caption", spec[2], "Heading", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(12, 52),
			Size = UDim2.new(1, -20, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		tiles[spec[1]] = value
	end

	local _, perks = P5.statCard(left, "Perks", "Pet perks", 3)
	local perksLabel = makeText(perks, "Lines", "", "Body", 19, P5.GOOD, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 2,
	})

	-- Phase 3: the battle record (trophies from PvP duels, the Trial ladder, raids)
	local _, battle = P5.statCard(left, "Battle", "Pet battles", 4)
	local battleLabel = makeText(battle, "Lines", "", "Body", 19, P5.HS.Text, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 2,
	})

	-- right: best time per difficulty (kit-b U9-3: on the stone body itself, as the Home window's station list)
	-- (LOOK-ui, kitb-look1: two lists stacked in the narrow window, each with its own bar, each cutting a row in half) the
	-- best times are one section that moves: in their own column beside the stats on a wide window, under the stat tiles
	-- in the one list on a narrow one (the window is narrow at every PC size: 640 wide)
	local right = makeFrame(content, "Right", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.new(0.45, -21, 1, -28),
	})
	local list = scroller(right, "List", {
		Size = UDim2.new(1, 0, 1, 0),
	})
	list.ScrollBarImageColor3 = P5.HS.Wood
	pad(list, 2, 2, 14, 8)
	listLayout(list, Enum.FillDirection.Vertical, 8)
	local times = makeFrame(list, "BestTimes", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
	})
	listLayout(times, Enum.FillDirection.Vertical, 8)
	Theme.StyleTitle(makeText(times, "Title", "Best times", "Title", 24, P5.HS.Text, {
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 0,
	}), "Section")
	for index, difficulty in ipairs(Config.Difficulties) do
		local row = P5.signBlock(times, "Row_" .. difficulty.Id, {
			Size = UDim2.new(1, 0, 0, 70),
			LayoutOrder = index,
		}, difficulty.Color)
		-- the difficulty's colour down the left side, square, in the row's wood edge
		makeFrame(row, "Bar", {
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(0, 8, 1, -5),
			BackgroundTransparency = 0,
			BackgroundColor3 = difficulty.Color,
		})
		makeText(row, "Name", difficulty.DisplayName, "Title", 24, P5.HS.Text, {
			Position = UDim2.fromOffset(20, 5),
			Size = UDim2.new(0.55, -20, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		starRating(makeText(row, "Stars", "", "Heading", 18, P5.HS.GoldDeep, {
			Position = UDim2.fromOffset(20, 36),
			Size = UDim2.new(0.55, -20, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		}), difficulty.Stars)
		rows[difficulty.Id] = makeText(row, "Time", "--:--", "Display", 30, P5.HS.Text, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.new(0.45, 0, 1, -5),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end

	win.OnLayout = function(_w, _h, _narrow, _short, tall)
		left.Position = UDim2.fromOffset(14, 14)
		if tall then
			left.Size = UDim2.new(1, -28, 1, -28)
			times.Parent = left
			right.Visible = false
		else
			left.Size = UDim2.new(0.55, -21, 1, -28)
			times.Parent = list
			right.Visible = true
		end
	end

	win.Refresh = function()
		local snapshot = State.Get()
		local stats = snapshot.Stats
		local matches = stats.Matches or 0
		local wins = stats.Wins or 0
		tiles.Matches.Text = commas(matches)
		tiles.Wins.Text = commas(wins)
		if matches > 0 then
			tiles.WinRate.Text = string.format("%d%%", math.floor(wins / matches * 100 + 0.5))
		else
			tiles.WinRate.Text = G.Dash
		end
		tiles.Tokens.Text = commas(State.Tokens())
		tiles.Earned.Text = commas(stats.TokensEarned or 0)
		tiles.Spins.Text = commas(stats.Spins or 0)
		local _, total = petTotals()
		tiles.Found.Text = string.format("%d / %d", discoveredCount(), catalogTotal())
		tiles.Owned.Text = commas(total)

		for id, label in pairs(rows) do
			local seconds = stats.BestTimes[id]
			if type(seconds) == "number" and seconds > 0 then
				label.Text = Util.FormatTime(seconds)
				label.TextColor3 = P5.HS.Text
			else
				label.Text = "--:--"
				label.TextColor3 = P5.HS.TextMuted
			end
		end

		local okBattle, b = pcall(State.Battle)
		b = okBattle and type(b) == "table" and b or {}
		-- Phase 5 (10.5): the Trial ladder is gone; the dungeon line takes its place
		local dungeon = type(State.Dungeon) == "function" and State.Dungeon() or nil
		dungeon = type(dungeon) == "table" and dungeon or {}
		battleLabel.Text = string.format("Trophies: %s     Dungeon: floor %d cleared, %s runs\nDuels: %s won, %s lost     Boss raids: %s",
			commas(b.Trophies or 0), math.floor(tonumber(dungeon.Best) or 0), commas(math.floor(tonumber(dungeon.Runs) or 0)),
			commas(b.PvPWins or 0), commas(b.PvPLosses or 0), commas(b.Raids or 0))

		local lines = {}
		local order = PetCatalog.PerkOrder or { "MaxHealth", "TokenBonus", "StaminaRegen", "CheckpointHeal" }
		for _, key in ipairs(order) do
			local value = snapshot.Perks[key]
			if type(value) == "number" and value > 0 then
				table.insert(lines, PetCatalog.PerkLabel(key, value))
			end
		end
		if #lines > 0 then
			perksLabel.Text = table.concat(lines, "     ")
			perksLabel.TextColor3 = P5.GOOD
		else
			perksLabel.Text = "No perks yet. Put a pet in your team!"
			perksLabel.TextColor3 = P5.HS.TextMuted
		end
	end
end

----------------------------------------------------------------------
-- Home window (Phase 2): the house, income, the Collector, prestige, and every station with its upgrade
----------------------------------------------------------------------
-- (kit-b U9-1, finding 15) the Home window on the Signboard kit: brown ink on stone, wood edges, square blocks with a lip
-- in their role colour, no glow, gloss, sweep or round corner. The helpers (fields of P5: the main chunk is close to Lua's
-- 200-local limit):
--   P5.signBlock(parent, name, props, lip)  a raised stone block in its wood edge (CloudUI.SignBlock) with a lip of `lip`
--                                           (the stone's own lip when nil): a card, a station row, a strip tile, a step
--   P5.signTag(parent, name, text, px, order, role)  a small gold tag (MAX, NEXT, x1.25): brown FredokaOne on gold, wood
--                                           edge; role "Tag" (capitals) unless given ("Heading" keeps the x of x1.25)
--   P5.signChip(parent, name, color, glyph, px)  a square chip in a role colour holding a PixelIcon (NeonKit.Icon, "Icon")
--                                           in the ink that reads on it (Theme.TextOn): a station's or a strip tile's mark
P5.HS = Theme.Sign
-- the green of good news in text (cash, "ready", what you keep): the grass lip darkened until it reads 4.5:1 on stone at
-- a phone's small sizes (the lip itself is 3.5:1)
P5.GOOD = Theme.Darken(Theme.Sign.GrassLip, 0.25)
function P5.signBlock(parent, name, props, lip)
	local block = makeFrame(parent, name, props or {})
	CloudUI.SignBlock(block, "Stone", { Face = P5.HS.Tile, LipColor = lip or P5.HS.StoneLip, Pad = false })
	return block
end

function P5.signTag(parent, name, text, px, order, role)
	px = px or 18
	local tag = Theme.Label(text, role or "Tag", {
		Size = px,
		Color = P5.HS.Text,
		Props = {
			Name = name,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, px + 10),
			LayoutOrder = order or 0,
		},
	})
	CloudUI.SignBlock(tag, "Selected", { EdgePx = 2, LipPx = 3 })
	local inset = tag:FindFirstChild("LipPad")
	if inset then
		inset.PaddingLeft = UDim.new(0, 9)
		inset.PaddingRight = UDim.new(0, 9)
	end
	tag.Parent = parent
	return tag
end

function P5.signChip(parent, name, color, glyph, px)
	local chip = makeFrame(parent, name, {
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Size = UDim2.fromOffset(px, px),
	})
	local edge = stroke(chip, P5.HS.Wood, 2, 0)
	edge.Name = "SignEdge"
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	-- the icon at the largest multiple of 9 that leaves a 3 px margin (NeonKit.Icon hosts it at 0.9 x its size)
	local iconPx = math.max(9, 9 * math.floor((px - 6) / 9))
	local icon = P5.Kit.Icon(chip, glyph, math.floor(iconPx / 0.9 + 0.5))
	icon.TextColor3 = Theme.TextOn(color)
	return chip, icon
end

-- Phase 5 (3.4): the Home window's flow strip, the first item of its list: four tiles that tell the home loop
-- "Berry Farm Lv 13" -> "Pets earn Cash $3,000/min" -> "Berry Basket 1,240 / 3,000" -> "Food Machine: Feed = XP".
-- (kit-b U7b) each tile's Glyph is a PixelIcon name (NeonKit.Icon draws it); the second tile was "Pets eat & poop" with
-- the pile-of-poo emoji (rejects audit 5): it says what the player gets, the Cash note icon (Config.Icons.Cash).
-- (kit-b U9-1) each tile is a stone block whose lip and icon chip carry its colour (was a neon card in that colour)
P5.STRIP = {
	{ Id = "Farm", Title = "Berry Farm", Glyph = "berry", Color = Theme.Sign.Roof },
	{ Id = "Earn", Title = "Pets earn Cash", Glyph = "note", Color = Theme.Sign.Grass },
	{ Id = "Basket", Title = "Berry Basket", Glyph = "basket", Color = Theme.Sign.Violet },
	{ Id = "Machine", Title = "Food Machine", Glyph = "pot", Color = C2.Kind.FoodMachine },
}
function P5.buildStrip(H, _content)
	local strip = makeFrame(H.List, "FlowStrip", { Size = UDim2.new(1, 0, 0, 84), LayoutOrder = -1000 })
	H.Strip = strip
	H.StripTiles = {}
	H.StripArrows = {}
	for i, spec in ipairs(P5.STRIP) do
		local tile = P5.signBlock(strip, "Flow_" .. spec.Id, { Size = UDim2.fromOffset(180, 76) }, spec.Color)
		local chip = P5.signChip(tile, "Chip", spec.Color, spec.Glyph, 26)
		chip.Position = UDim2.fromOffset(7, 9)
		local title = makeText(tile, "Title", spec.Title, "Heading", 18, P5.HS.Text, {
			Position = UDim2.fromOffset(38, 7),
			Size = UDim2.new(1, -42, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 18, Parent = title })
		local value = makeText(tile, "Value", "", "Display", 22, P5.HS.Text, {
			Position = UDim2.fromOffset(10, 39),
			Size = UDim2.new(1, -16, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 18, Parent = value })
		H.StripTiles[i] = { Root = tile, Title = title, Value = value }
		if i < #P5.STRIP then
			H.StripArrows[i] = makeText(strip, "Arrow" .. i, "", "Title", 18, P5.HS.Wood, { Size = UDim2.fromOffset(20, 76) })
			-- (kit-b U7b: the gap between two tiles' rims is ~14 px; LOOK-ui, kitb-look1: the narrow nub at 18 px, the screen's
			-- 2 px cells, not "play" at 9 px and 1 px cells)
			PixelIcon.Host(H.StripArrows[i], HOME_ICON.Arrow, 18)
		end
	end
end

-- 1 x 4 on wide windows, 2 x 2 on narrow ones (each tile keeps its title on one line); returns 0 (the strip scrolls
-- with the list)
function P5.layoutStrip(H, w)
	if not H.Strip then
		return 0
	end
	local inner = w - 62
	local wide = inner >= 720
	local cols = wide and 4 or 2
	local arrowW = 22
	local tileW = math.floor((inner - (cols - 1) * arrowW) / cols)
	local tileH = 76
	for i, tile in ipairs(H.StripTiles) do
		local col = (i - 1) % cols
		local row = math.floor((i - 1) / cols)
		tile.Root.Position = UDim2.fromOffset(col * (tileW + arrowW), row * (tileH + 8))
		tile.Root.Size = UDim2.fromOffset(tileW, tileH)
		local arrow = H.StripArrows[i]
		if arrow then
			arrow.Visible = col < cols - 1
			arrow.Position = UDim2.fromOffset(col * (tileW + arrowW) + tileW + 1, row * (tileH + 8))
		end
	end
	local rows = math.ceil(#H.StripTiles / cols)
	H.Strip.Size = UDim2.new(1, 0, 0, rows * tileH + (rows - 1) * 8 + 4)
	return 0
end

function P5.paintStrip(H, home, income, open)
	if not H.StripTiles then
		return
	end
	local farm = P2.stationLevelOf(home, "Press1")
	local tiles = H.StripTiles
	tiles[1].Value.Text = farm >= 1 and ("Lv " .. farm) or "Build it!"
	local perMin = math.floor((tonumber(income) or 0) * 60 + 0.5)
	tiles[2].Value.Text = perMin > 0 and (P2.formatCash(perMin) .. " a minute") or "Garden pets"
	local berries = type(State.Berries) == "function" and State.Berries() or 0
	local folder = H.PlotFolder and H.PlotFolder() or nil
	local cap = folder and folder:GetAttribute("BerryCap")
	if type(cap) == "number" and cap > 0 then
		tiles[3].Value.Text = commas(berries) .. " / " .. commas(math.floor(cap))
	else
		tiles[3].Value.Text = commas(berries) .. " berries"
	end
	tiles[4].Value.Text = P2.stationLevelOf(home, "Kitchen") >= 1 and "Feed = XP" or "Build it!"
	H.StripOpen = open
end

-- Phase 6 (the player asked: no Home gate in the lobby, "improve the one in the inventory"): the Home window's hero.
-- A big button on top of the window, fixed above the scrolling list: the house, "Go home" and a short line, an arrow
-- badge on the right. Without a home the same spot shows "Claim a home" (Remotes.GoToSpot: the home portal toward a free
-- gate, the server checks everything) and the three steps of claiming one replace the list.
-- (kit-b U9-1) the hero is the window's ONE green action: a kit B grass plank (CloudUI.Button Skin "Sign": hover lightens
-- the face, a press sinks it onto its lip, no scale; in a match it is the sunk "Off" well), the house and the arrow on
-- stone squares, "Go home" a plain Section heading (the owner's ruling 2026-11-14: the ribbon is for window titles only).
-- The golden gloss card and its light sweep went (finding 15: no gloss, no glow)
K.HERO_H = 96 -- the hero's height (design px)
K.HERO_H_SHORT = 76 -- ... on short windows (landscape phones)
K.HERO_H_SLIM = 56 -- (hc-homepads) ... at least, where the list under it would be lower than one station row (568 x 320; 45 screen px there)
P5.HERO = {
	-- (kit-b U7a) the house and the badge draw PixelIcons
	GoHome = { Title = "Go home", Sub = "A magic portal for you and your pets", Short = "Hop in with your pets!", Glyph = "house", Badge = "arrow" },
	-- (playtest 2026-11-28 C23 review) Tiny: the line a narrow card fits ('Your own sky i...' at 640x360)
	ClaimHome = { Title = "Claim a home", ShortTitle = "Claim home", Sub = "Get your own sky island, free!", Short = "Your own sky island, free!", Tiny = "Free sky island!", Glyph = "house", Badge = "sparkle" },
}
-- the Prestige confirm's fixed lines, and a long "You get" line (H.Layout sizes the lines to the widest of these); Short:
-- (kit-b U9-1) the same said in fewer words for a short window (a landscape phone), so the three lines fit its box
P5.PRESTIGE_TEXT = {
	Reset = "Your Cash, the Cloud Cash on your lawn and your stations (not the Garden)",
	Keep = "Pets, levels, evolutions, training, your teams, berries, the Garden and decor",
	Gain = "Star 10: x9.31 Cash, garden place 12 and 1,000 Gems", -- (playtest 2026-11-28 C20: Cash, not "coins")
	Short = {
		Reset = "Cash, lawn Cash and stations (not the Garden)",
		Keep = "Pets, teams, berries, the Garden and decor",
		Gain = "Star 2: x1.56 Cash, garden place 5 and 25 Gems",
	},
}
-- what a home gives (the claim view's "Your home" tiles)
P5.CLAIM_GETS = {
	{ Glyph = "sprout", Title = "Pet Garden", Text = "Pets roam and play", Color = Theme.Sign.Grass },
	{ Glyph = "apple", Title = "Berry Farm", Text = "Berries feed pets", Color = Theme.Sign.Roof },
	{ Glyph = "note", Title = "Cloud Cash", Text = "Pets earn for you", Color = Theme.Sign.Sky },
}
P5.CLAIM_STEPS = {
	{ Glyph = "sparkle", Text = "Tap Claim a home: a magic portal opens" },
	{ Glyph = "dash", Text = "Walk into it: you land at a free home" },
	{ Glyph = "key", Text = "Press E at its gate. The home is yours!" },
}

-- a stone square in the grass plank's lip colour (the hero's house well and its arrow badge)
function P5.heroSquare(parent, name, px, z)
	local square = makeFrame(parent, name, {
		BackgroundTransparency = 0,
		BackgroundColor3 = P5.HS.Tile,
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(px, px),
		ZIndex = z,
	})
	local edge = stroke(square, P5.HS.GrassLip, 3, 0)
	edge.Name = "SignEdge"
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	return square
end

-- one hero button (a kit B grass plank) -> { Root, Title, Sub, Orb, Badge, Id }
function P5.heroCard(parent, id, callback)
	local spec = P5.HERO[id]
	local root = CloudUI.Button({
		Name = id,
		Text = "",
		Style = "Green",
		Skin = "Sign",
		Size = UDim2.new(1, 0, 0, K.HERO_H),
		ZIndex = 4,
		Callback = function(button)
			callback(button)
		end,
		Parent = parent,
	})
	local hero = { Root = root, Id = id }
	-- the house on its stone square
	local orb = P5.heroSquare(root, "Orb", 64, 5)
	orb.Position = UDim2.new(0, 16, 0.5, -2)
	local icon = P5.Kit.Icon(orb, spec.Glyph, 40) -- a 36 px PixelIcon
	icon.TextColor3 = P5.HS.Text
	icon.ZIndex = 6
	hero.Orb = orb
	hero.Title = Theme.StyleTitle(makeText(root, "Title", spec.Title, "Title", 34, P5.HS.OnGrass, {
		Position = UDim2.new(0, 96, 0.5, -4),
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.new(1, -176, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		TextScaled = true,
		ZIndex = 6,
	}), "Section") -- (kit-b prep) a card's heading inside the Home window: the window's bar wears the ribbon
	Util.Create("UITextSizeConstraint", { MaxTextSize = 34, MinTextSize = 24, Parent = hero.Title })
	hero.Sub = makeText(root, "Sub", spec.Sub, "Body", 19, P5.HS.OnGrass, {
		Position = UDim2.new(0, 96, 0.5, 0),
		Size = UDim2.new(1, -176, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	})
	-- the arrow ("go") on a small stone square at the right
	local badge = P5.heroSquare(root, "Badge", 52, 6)
	badge.AnchorPoint = Vector2.new(1, 0.5)
	badge.Position = UDim2.new(1, -18, 0.5, -2)
	local badgeGlyph = makeText(badge, "Glyph", "", "Title", 28, P5.HS.Text, { Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	PixelIcon.Host(badgeGlyph, spec.Badge, 27)
	hero.Badge = badge
	return hero
end

-- the hero buttons + the claim steps of the Home window (H = win.HomeUi)
function P5.buildHomeHero(H, win, onGoHome, onClaim)
	local content = win.Panel.Content
	local holder = makeFrame(content, "Hero", {
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.new(1, -24, 0, K.HERO_H),
		ZIndex = 4,
	})
	H.Hero = holder
	H.GoHomeHero = P5.heroCard(holder, "GoHome", onGoHome)
	H.ClaimHero = P5.heroCard(holder, "ClaimHome", onClaim)
	H.GoHome = H.GoHomeHero.Root
	H.ClaimHome = H.ClaimHero.Root
	-- without a home: three steps (fixed under the hero; scrolls on very short windows)
	local steps = scroller(content, "ClaimSteps", {
		Position = UDim2.fromOffset(12, K.HERO_H + 24),
		Size = UDim2.new(1, -24, 1, -(K.HERO_H + 36)),
		Visible = false,
	})
	steps.ScrollBarImageColor3 = P5.HS.Wood
	pad(steps, 2, 2, 14, 6)
	H.ClaimList = listLayout(steps, Enum.FillDirection.Vertical, 12)
	makeText(steps, "Caption", "How to get your home", "Heading", 21, P5.HS.TextMuted, {
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 0,
	})
	for i, step in ipairs(P5.CLAIM_STEPS) do
		local row = P5.signBlock(steps, "Step" .. i, { Size = UDim2.new(1, 0, 0, 72), LayoutOrder = i })
		-- the step's number on a gold block (brown ink: 9:1)
		local num = makeFrame(row, "Num", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, -2),
			Size = UDim2.fromOffset(40, 40),
		})
		CloudUI.SignBlock(num, "Selected", { EdgePx = 2, LipPx = 4 })
		makeText(num, "N", tostring(i), "Title", 24, P5.HS.Text, { Size = UDim2.new(1, 0, 1, -4) })
		local glyph = P5.Kit.Icon(row, step.Glyph, 30) -- a 27 px PixelIcon
		glyph.TextColor3 = P5.HS.Wood
		glyph.AnchorPoint = Vector2.new(0, 0.5)
		glyph.Position = UDim2.new(0, 62, 0.5, -2)
		-- (kit-b gate U9 r4) "Press E" in the words of this device (CloudUI.PromptWords)
		local stepText = step.Text:gsub("^Press E", CloudUI.PromptWords(true))
		makeText(row, "Text", stepText, "Body", 21, P5.HS.Text, {
			Position = UDim2.new(0, 104, 0, 0),
			Size = UDim2.new(1, -114, 1, -5),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
		})
	end
	-- what a home gives: three small stone tiles, each with its colour's chip and lip
	makeText(steps, "GetsCaption", "Your home has", "Heading", 21, P5.HS.TextMuted, {
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 10,
	})
	local gets = makeFrame(steps, "Gets", { Size = UDim2.new(1, 0, 0, 132), LayoutOrder = 11 })
	H.ClaimGetsGrid = Util.Create("UIGridLayout", {
		CellSize = UDim2.new(1 / 3, -8, 1, 0),
		CellPadding = UDim2.new(0, 12, 0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = gets,
	})
	H.ClaimGetTiles = {}
	for i, item in ipairs(P5.CLAIM_GETS) do
		local tile = P5.signBlock(gets, "Get" .. i, { Size = UDim2.fromOffset(160, 132), LayoutOrder = i }, item.Color)
		local chip = P5.signChip(tile, "Orb", item.Color, item.Glyph, 48)
		chip.AnchorPoint = Vector2.new(0.5, 0)
		chip.Position = UDim2.new(0.5, 0, 0, 10)
		local title = makeText(tile, "Title", item.Title, "Heading", 20, P5.HS.Text, {
			Position = UDim2.new(0, 6, 0, 66),
			Size = UDim2.new(1, -12, 0, 24),
		})
		local body = makeText(tile, "Text", item.Text, "Body", 18, P5.HS.TextMuted, {
			Position = UDim2.new(0, 6, 0, 92),
			Size = UDim2.new(1, -12, 0, 24),
		})
		H.ClaimGetTiles[i] = { Chip = chip, Title = title, Text = body }
	end
	H.ClaimGets = gets
	H.ClaimSteps = steps
end

-- shows the hero of the current state (home or none), its disabled look in a match (CloudUI's sunk "Off" well), and
-- places the list under it
function P5.paintHomeHero(H, hasHome, matchOn)
	if not H.Hero then
		return
	end
	H.GoHomeHero.Root.Visible = hasHome
	H.ClaimHero.Root.Visible = not hasHome
	H.ClaimSteps.Visible = not hasHome
	H.List.Visible = hasHome
	for _, hero in ipairs({ H.GoHomeHero, H.ClaimHero }) do
		hero.Root:SetAttribute("Disabled", matchOn and true or false)
		hero.Badge.Visible = not matchOn
	end
	H.HomeState = hasHome
end

-- (w: the window's design width; narrow windows get the short line under the title)
-- (hc-homepads) goH: the Go home plank's own height on the lowest windows (nil = as the claim plank's); lower than
-- HERO_H_SHORT it carries its title alone, in the middle
function P5.layoutHomeHero(H, short, w, goH)
	if not H.Hero then
		return 0
	end
	local h = short and K.HERO_H_SHORT or K.HERO_H
	H.Hero.Size = UDim2.new(1, -24, 0, h)
	for _, hero in ipairs({ H.GoHomeHero, H.ClaimHero }) do
		local slim = hero == H.GoHomeHero and goH ~= nil and goH < h
		hero.Root.Size = UDim2.new(1, 0, 0, slim and goH or h)
		local orb = slim and 44 or (short and 52 or 64)
		hero.Orb.Size = UDim2.fromOffset(orb, orb)
		hero.Orb.Position = UDim2.new(0, short and 12 or 16, 0.5, -2)
		local x = short and 76 or 96
		hero.Title.Position = UDim2.new(0, x, 0.5, slim and 14 or (short and -2 or -4))
		hero.Sub.Visible = not slim
		hero.Title.Size = UDim2.new(1, -(x + 76), 0, short and 32 or 40)
		hero.Sub.Position = UDim2.new(0, x, 0.5, 0)
		hero.Sub.Size = UDim2.new(1, -(x + 76), 0, 26)
		local spec = P5.HERO[hero.Id]
		hero.Sub.Text = (short or (tonumber(w) or 999) < 640) and spec.Short or spec.Sub
		-- (playtest 2026-11-28 C23 review) the line under the title whole: the card's text box (the window less the
		-- content's and the hero's 12 px sides, the orb column and the badge's 76) takes the first line that fits it by the
		-- measure (a 15 % spare: the Body face drew wider than Theme.Measure), then Tiny; else it truncates as before
		local subRoom = (tonumber(w) or 0) - 48 - (x + 76)
		if subRoom > 0 then
			for _, line in ipairs({ hero.Sub.Text, spec.Tiny }) do
				if line and math.ceil(Theme.MeasureLabel(hero.Sub, line, hero.Sub.TextSize).X * 1.15) <= subRoom then
					hero.Sub.Text = line
					break
				end
				hero.Sub.Text = line or hero.Sub.Text
			end
		end
		hero.Badge.Size = UDim2.fromOffset(short and 44 or 52, short and 44 or 52)
	end
	-- (playtest 2026-11-28 C23) the claim title on ONE line: TextScaled with MinTextSize 24 wrapped 'CLAIM A / HOME' in
	-- its 32 px box at 640-667 px (the second line clipped or spilled over the card); the size steps down to 18 by
	-- the measure (with a 25 % spare: Theme.Measure read 23 % short of the drawn capitals in the renders), then the
	-- short title ("Claim home", 640 px), then truncates. The box:
	-- the window less the content's and the hero's 12 px sides, the orb column and the badge's 76
	local title = H.ClaimHero.Title
	local room = (tonumber(w) or 0) - 48 - ((short and 76 or 96) + 76)
	local function need(text, px)
		return math.ceil(Theme.MeasureLabel(title, text, px).X * 1.25)
	end
	local spec = P5.HERO.ClaimHome
	local text = (room > 0 and need(spec.Title, 18) > room and spec.ShortTitle) or spec.Title
	title.Text = text
	local size = short and 32 or 34
	while room > 0 and size > 18 and need(text, size) > room do
		size = size - 1
	end
	local fit = title:FindFirstChildOfClass("UITextSizeConstraint")
	if fit then
		fit.MinTextSize = 18
	end
	title.TextScaled = false
	title.TextWrapped = false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextSize = size
	P5.layoutClaimGets(H, w)
	H.ClaimSteps.Position = UDim2.fromOffset(12, h + 22)
	H.ClaimSteps.Size = UDim2.new(1, -24, 1, -(h + 32))
	return h
end

-- (playtest 2026-11-28 C23) the "Your home has" tiles: three across while a tile holds its words (160 px tiles on a
-- PC), else one row each (the chip at the left, the title and its line beside it): at 640-667 px the tiles were 93 px
-- and cut 'Pets roam and play' / 'Pet Garden'
function P5.layoutClaimGets(H, w)
	if not (H.ClaimGetsGrid and H.ClaimGetTiles) then
		return
	end
	-- a tile: the window less the content's and the steps' sides (24 + 40), a third, less the grid's gap
	local tileW = math.floor(((tonumber(w) or 999) - 64) / 3) - 8
	local rows = false
	for _, t in ipairs(H.ClaimGetTiles) do
		for _, pair in ipairs({ { t.Title, 20 }, { t.Text, 18 } }) do
			rows = rows or math.ceil(Theme.MeasureLabel(pair[1], nil, pair[2]).X * 1.15) > tileW - 12
		end
	end
	local n = #H.ClaimGetTiles
	if rows then
		H.ClaimGetsGrid.CellSize = UDim2.new(1, 0, 0, 64)
		H.ClaimGetsGrid.CellPadding = UDim2.new(0, 0, 0, 10)
		H.ClaimGets.Size = UDim2.new(1, 0, 0, n * 64 + (n - 1) * 10)
	else
		H.ClaimGetsGrid.CellSize = UDim2.new(1 / 3, -8, 1, 0)
		H.ClaimGetsGrid.CellPadding = UDim2.new(0, 12, 0, 0)
		H.ClaimGets.Size = UDim2.new(1, 0, 0, 132)
	end
	for _, t in ipairs(H.ClaimGetTiles) do
		t.Chip.AnchorPoint = rows and Vector2.new(0, 0.5) or Vector2.new(0.5, 0)
		t.Chip.Position = rows and UDim2.new(0, 10, 0.5, -2) or UDim2.new(0.5, 0, 0, 10)
		for _, label in ipairs({ t.Title, t.Text }) do
			label.TextXAlignment = rows and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
			label.TextTruncate = Enum.TextTruncate.AtEnd
		end
		t.Title.Position = rows and UDim2.new(0, 70, 0, 6) or UDim2.new(0, 6, 0, 66)
		t.Title.Size = rows and UDim2.new(1, -80, 0, 24) or UDim2.new(1, -12, 0, 24)
		t.Text.Position = rows and UDim2.new(0, 70, 0, 32) or UDim2.new(0, 6, 0, 92)
		t.Text.Size = rows and UDim2.new(1, -80, 0, 24) or UDim2.new(1, -12, 0, 24)
	end
end

local buildHome -- (the window's helpers live in this do-block: Lua's 200-local limit of the main chunk)
do
	local HOME_SECTIONS = {
		{ Id = "Pets", Title = "Pets at home", Kinds = { Garden = true, FoodMachine = true, Training = true, Fusion = true } },
		{ Id = "Money", Title = "Berries & Cloud Cash", Kinds = { Farm = true, Plant = true, Magnet = true, Vault = true } },
		{ Id = "House", Title = "House", Kinds = { House = true, Arena = true } },
		{ Id = "Decor", Title = "Decor", Kinds = { Decor = true } },
	}

	local function shortPercent(fraction)
		local p = (tonumber(fraction) or 0) * 100
		if math.abs(p - math.floor(p + 0.5)) < 0.05 then
			return tostring(math.floor(p + 0.5)) .. "%"
		end
		return string.format("%.1f%%", p)
	end

	local function shortNumber(n)
		n = tonumber(n) or 0
		if math.abs(n - math.floor(n + 0.5)) < 1e-6 then
			return tostring(math.floor(n + 0.5))
		end
		return (string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", ""))
	end

	-- What a station does at `level` (a short phrase), or nil.
	local function effectText(def, level)
		if type(def) ~= "table" or type(def.Effects) ~= "table" or level < 1 then
			return nil
		end
		local e = def.Effects[math.min(level, def.MaxLevel or level)]
		if type(e) ~= "table" then
			return nil
		end
		local kind = def.Kind
		if kind == "Farm" then
			return "+" .. shortNumber(e.Food) .. " food, more berries"
		elseif kind == "Plant" then
			return "+" .. shortNumber(e.Food) .. " food"
		elseif kind == "Magnet" then
			return "Scoop " .. shortNumber(e.Radius) .. " studs, piles " .. shortNumber((tonumber(e.PileSeconds) or 0) / 60) .. " min"
		elseif kind == "Garden" then
			local lucky = tonumber(e.Lucky) or 0
			if lucky <= 0 then
				return "Cloud Cash" -- (playtest 2026-11-28 C20: was "Rainbow coins")
			end
			return shortPercent(lucky) .. " Lucky Cash"
		elseif kind == "FoodMachine" then
			return "Feeds fill " .. shortPercent(e.FeedShare) .. " of a bar"
		elseif kind == "Training" then
			local slots = tonumber(e.Slots) or 0
			return slots .. (slots == 1 and " pet trains" or " pets train") .. " at once"
		elseif kind == "Vault" then
			return "Offline " .. shortPercent(e.OfflinePercent) .. " for " .. tostring(e.OfflineHours or 0) .. "h"
		elseif kind == "House" then
			return tostring(e.Name or e.Tier or "")
		elseif kind == "Fusion" then
			if (tonumber(e.TokenDiscount) or 0) > 0 then
				return "-" .. shortPercent(e.TokenDiscount) .. " fusion cost"
			end
			return "Fuse pets"
		elseif kind == "Arena" then
			return "Pet battles"
		elseif kind == "Decor" then
			return tostring(e.Style or "Decor") .. " style"
		end
		return nil
	end

	-- "Needs Cloud Press 2 Lv 2" for a station whose tree is not met yet (nil when it is)
	local function treeReason(def, home)
		if type(def) ~= "table" or type(def.Requires) ~= "table" then
			return nil
		end
		local keys = {}
		for key in pairs(def.Requires) do
			if key ~= "Prestige" and P2.stationDef(key) and key ~= "House" then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys, function(a, b)
			return (P2.stationDef(a).Order or 0) < (P2.stationDef(b).Order or 0)
		end)
		for _, key in ipairs(keys) do
			local need = tonumber(def.Requires[key]) or 0
			if P2.stationLevelOf(home, key) < need then
				local other = P2.stationDef(key)
				local name = other and other.Name or key
				if need <= 1 then
					return "Needs the " .. name
				end
				return "Needs " .. name .. " Lv " .. need
			end
		end
		return nil
	end

	-- the Garden pets that eat (any role, open places, not training), as a slot -> TycoonCatalog.IncomePerSecond entry
	-- map (only places 1..GardenSlots count)
	local function gardenEntries(home)
		local entries = {}
		local slots = P2.catalogCall("GardenSlots", home) or 0
		local garden = type(home.Garden) == "table" and home.Garden or {}
		for slot = 1, slots do
			local key = garden[slot]
			if type(key) == "string" then
				local def = P2.defOfKey(key)
				if def and State.OwnedCount(key) > 0 and not P2.job(key) then
					entries[slot] = { Def = def, Level = (P2.petLevel(key)), Stage = P2.stage(key), Key = key }
				end
			end
		end
		return entries
	end

	-- cash/s, { Food, Pets, Lucky, Multiplier } computed here (the plot's IncomePerSecond attribute wins when present)
	local function homeIncome(home)
		local total, parts = P2.catalogCall("IncomePerSecond", home, gardenEntries(home))
		if type(total) ~= "number" then
			return 0, { Food = 0, Pets = 0, Lucky = 1, Multiplier = 1 }
		end
		if type(parts) ~= "table" then
			parts = { Food = 0, Pets = 0, Lucky = 1, Multiplier = 1 }
		end
		return total, parts
	end

	-- the local player's plot folder (workspace.NimbusLobby ... Spot_NN, attribute SpotIndex), or nil
	local function plotFolder()
		local index = LocalPlayer and LocalPlayer:GetAttribute(Config.Attr.SpotIndex)
		if type(index) ~= "number" then
			return nil
		end
		local folder = Home.Folder
		if folder and folder.Parent and folder:GetAttribute("SpotIndex") == index then
			return folder
		end
		folder = nil
		local lobby = workspace:FindFirstChild("NimbusLobby")
		if lobby then
			local named = lobby:FindFirstChild(string.format("Spot_%02d", index), true)
			if named and named:GetAttribute("SpotIndex") == index then
				folder = named
			end
		end
		Home.Folder = folder
		return folder
	end

	-- coins waiting on the lawn, income/s, income parts, open garden places: the plot's live attributes (CollectorCash,
	-- IncomePerSecond, GardenSlots), else computed from the synced home
	local function homeLive(home)
		local folder = plotFolder()
		local localIncome, parts = homeIncome(home)
		local income = folder and folder:GetAttribute("IncomePerSecond")
		if type(income) ~= "number" then
			income = localIncome
		end
		local cash = folder and folder:GetAttribute("CollectorCash")
		if type(cash) ~= "number" then
			cash = tonumber(home.CollectorCash) or 0
		end
		local open = folder and folder:GetAttribute("GardenSlots")
		if type(open) ~= "number" then
			open = P2.catalogCall("GardenSlots", home) or 0
		end
		return cash, income, parts, open
	end

	function buildHome(win)
		local content = win.Panel.Content
		local H = { Rows = {}, Sections = {}, Pads = {}, Tall = false, Cards = {} }
		win.HomeUi = H

		-- left: the summary column (scrolls on short screens); right: the station list
		local left = scroller(content, "Summary", {
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.new(0, K.HOME_LEFT_W, 1, -24),
		})
		left.ScrollBarImageColor3 = P5.HS.Wood -- (kit-b U9-1)
		pad(left, 2, 2, 12, 6)
		listLayout(left, Enum.FillDirection.Vertical, 10)
		H.Left = left
		local list = scroller(content, "Stations", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.new(1, -(K.HOME_LEFT_W + 36), 1, -24),
		})
		list.ScrollBarImageColor3 = P5.HS.Wood
		pad(list, 2, 2, 14, 8)
		listLayout(list, Enum.FillDirection.Vertical, 8)
		H.List = list
		-- Phase 5 (3.4): the flow strip on top (fixed, never scrolls): Berry Farm -> pets eat & poop -> Berry Basket ->
		-- Food Machine. It tells the whole home loop in four tiles.
		safe("home strip", P5.buildStrip, H, content)

		------------------------------------------------------------------
		-- summary cards
		------------------------------------------------------------------
		-- (kit-b U9-1) a raised stone block in its wood edge (was a dark inset well)
		local function card(name, order, height)
			local c = P5.signBlock(left, name, {
				Size = UDim2.new(1, 0, 0, height),
				LayoutOrder = order,
			})
			H.Cards[#H.Cards + 1] = c
			return c
		end

		-- house: tier, Home Level, prestige stars (top-right), the next house
		local house = card("HouseCard", 1, 116)
		-- (kit-b U9-1) the house on a square well (the pitch's pet well, its edge), brown ink
		local disc = makeFrame(house, "HouseDisc", {
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(64, 64),
			BackgroundTransparency = 0,
			BackgroundColor3 = P5.HS.PetWell,
		})
		stroke(disc, P5.HS.WellEdge, 2, 0).LineJoinMode = Enum.LineJoinMode.Miter
		H.HouseGlyph = makeText(disc, "Glyph", "", "Title", 36, P5.HS.Text, { Size = UDim2.new(1, 0, 1, 0) })
		PixelIcon.Set(H.HouseGlyph, HOME_ICON.House, 36) -- (kit-b U7b) the tier's PixelIcon (paintSummary)
		H.HouseName = makeText(house, "Tier", "Cottage", "Title", 30, P5.HS.Text, {
			Position = UDim2.fromOffset(88, 8),
			Size = UDim2.new(1, -170, 0, 36),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 20, Parent = H.HouseName })
		H.Stars = makeText(house, "Stars", "", "Title", 22, P5.HS.Wood, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.fromOffset(78, 28),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		H.HomeLevel = makeText(house, "HomeLevel", "Home Level 0", "Heading", 21, P5.HS.Text, {
			Position = UDim2.fromOffset(88, 46),
			Size = UDim2.new(1, -100, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		H.NextHouse = makeText(house, "NextHouse", "", "Body", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 84),
			Size = UDim2.new(1, -28, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 18, Parent = H.NextHouse })

		-- income per second (the prestige multiplier as a gold tag beside it)
		local income = card("IncomeCard", 2, 98)
		makeText(income, "Caption", "Income", "Heading", 19, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -28, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		H.Income = makeText(income, "PerSecond", G.Cash .. "0/s", "Display", 36, P5.GOOD, {
			Position = UDim2.fromOffset(14, 30),
			Size = UDim2.new(1, -110, 0, 40),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 36, MinTextSize = 22, Parent = H.Income })
		H.Multiplier = P5.signTag(income, "Multiplier", "x1", 19, 0, "Heading")
		H.Multiplier.AnchorPoint = Vector2.new(1, 0)
		H.Multiplier.Position = UDim2.new(1, -14, 0, 38)
		H.IncomeParts = makeText(income, "Parts", "", "Body", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 70),
			Size = UDim2.new(1, -28, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})

		-- the Pet Garden: coins waiting on the lawn, coins per minute, places, the legacy lines (no Collect: kids walk
		-- over their coins)
		local garden = card("GardenCard", 3, 168)
		PixelIcon.Lead(makeText(garden, "Caption", "Pet Garden", "Heading", 19, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(0.6, -14, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		}), HOME_ICON.Seedling) -- (kit-b U7b)
		H.Places = makeText(garden, "Places", "", "Heading", 18, P5.GOOD, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 8),
			Size = UDim2.new(0.45, 0, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		H.CoinsWaiting = makeText(garden, "CoinsWaiting", "", "Display", 28, P5.GOOD, {
			Position = UDim2.fromOffset(14, 34),
			Size = UDim2.new(1, -28, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		})
		Util.Create("UITextSizeConstraint", { MaxTextSize = 28, MinTextSize = 20, Parent = H.CoinsWaiting })
		H.CoinsPerMin = makeText(garden, "CoinsPerMinute", "", "Heading", 18, P5.HS.Text, {
			Position = UDim2.fromOffset(14, 70),
			Size = UDim2.new(1, -28, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		H.GardenTip = makeText(garden, "Tip", "", "Body", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 96),
			Size = UDim2.new(1, -28, 0, 64),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})

		-- prestige: stars, Home Level progress, the requirement, the reward, the button
		local prestige = card("PrestigeCard", 4, 204)
		H.PrestigeTitle = makeText(prestige, "Caption", "Prestige", "Heading", 19, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -28, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		H.PrestigeBar = CloudUI.Bar({
			Name = "PrestigeBar",
			Position = UDim2.fromOffset(14, 36),
			Size = UDim2.new(1, -28, 0, 30),
			Height = 30,
			TextSize = 20,
			Color = P5.HS.Gold,
			Skin = "Sign", -- (LOOK-ui) a block bar: gold blocks on the gold lip token, the level beside it
			LabelSide = "Right",
			Parent = prestige,
		})
		H.PrestigeNeed = makeText(prestige, "Need", "", "Heading", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 72),
			Size = UDim2.new(1, -28, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		H.PrestigeReward = makeText(prestige, "Reward", "", "Body", 18, P5.HS.TextMuted, {
			Position = UDim2.fromOffset(14, 98),
			Size = UDim2.new(1, -28, 0, 44),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		-- (kit-b U9-1) a stone plank: Go home is the window's one green action
		H.PrestigeButton = CloudUI.Button({
			Name = "Prestige",
			Text = "Prestige",
			Style = "Blue",
			Skin = "Sign",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -28, 0, 50),
			TextSize = 24,
			Callback = function()
				if H.ShowConfirm then
					H.ShowConfirm(true)
				end
			end,
			Parent = prestige,
		})

		-- Phase 6: the big golden Go home hero on top (fixed above the list, always in view); without a home the same
		-- spot offers Claim a home (Remotes.GoToSpot: the home portal toward a free gate) with the three steps
		P5.buildHomeHero(H, win, function()
			if inMatch() then
				showHint("You cannot go home during a match.", "info")
				return
			end
			if fireKeyed("HomeAction:GoHome", "HomeAction", "GoHome") then
				closeWindow("Home")
			end
		end, function()
			if inMatch() then
				showHint("You cannot go home during a match.", "info")
				return
			end
			if fire("GoToSpot") then
				closeWindow("Home")
				showHint(CloudUI.PromptWords(true) .. " at the gate to claim your home!", "info")
			end
		end)

		------------------------------------------------------------------
		-- station rows
		------------------------------------------------------------------
		local function requestUpgrade(row)
			local pad = H.Pads[row.Id]
			if inMatch() then
				showHint("Homes are closed during a match.", "info")
				return
			end
			if not P2.hasHome() then
				showHint("Claim a home first: " .. CloudUI.PromptWords() .. " at a free gate.", "info")
				return
			end
			if not pad then
				return
			end
			if pad.Locked then
				showHint(tostring(pad.Locked), "info")
				return
			end
			local price = tonumber(pad.Price) or 0
			local cash = P2.cashBalance()
			if cash < price then
				showHint("You need " .. P2.formatCash(price - cash) .. " more Cash.", "bad")
				return
			end
			if fireKeyed("HomeAction:Upgrade:" .. row.Id, "HomeAction", "Upgrade", row.Id) then
				row.PendingAt = os.clock()
				row.PendingLevel = P2.stationLevelOf(P2.homeData(), row.Id)
				if H.Refresh then
					H.Refresh()
					-- (hc-homepads) an order nobody answers: the plank can be pressed again after its 3 s, not at the next sync
					task.delay(3.2, function()
						if row.PendingAt and win.Shown then
							safe("home order", H.Refresh)
						end
					end)
				end
			end
		end

		local function buildRow(def, parent, order)
			local color = C2.Kind[def.Kind] or BUTTONS.Blue
			local row = { Id = def.Id, Def = def, Pips = {} }
			-- (kit-b U9-1) a stone block whose lip and icon square carry the station's kind colour (colour by role)
			local frame = P5.signBlock(parent, "Station_" .. def.Id, {
				Size = UDim2.new(1, 0, 0, K.STATION_ROW_H),
				LayoutOrder = order,
			}, color)
			row.Frame = frame
			row.Disc = makeFrame(frame, "Icon", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0),
				Size = UDim2.fromOffset(64, 64),
				BackgroundTransparency = 0,
				BackgroundColor3 = color,
			})
			stroke(row.Disc, P5.HS.Wood, 2, 0).LineJoinMode = Enum.LineJoinMode.Miter
			-- (kit-b U7b) the station's PixelIcon (its TycoonCatalog Icon), the house for one that names none; U9-1: in the
			-- ink that reads on the kind colour
			PixelIcon.Host(makeText(row.Disc, "Glyph", "", "Title", 34, Theme.TextOn(color), { Size = UDim2.new(1, 0, 1, 0) }), PixelIcon.Bitmaps[def.Icon] and def.Icon or HOME_ICON.House, 36)
			row.Name = makeText(frame, "Name", def.Name, "Title", 24, P5.HS.Text, {
				Position = UDim2.fromOffset(88, 6),
				Size = UDim2.new(1, -360, 0, 30),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextScaled = true,
			})
			Util.Create("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 18, Parent = row.Name })
			row.Level = makeText(frame, "Level", "Lv 0/" .. tostring(def.MaxLevel), "Heading", 19, P5.HS.TextMuted, {
				Position = UDim2.fromOffset(88, 38),
				Size = UDim2.fromOffset(96, 24),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			row.PipRow = makeFrame(frame, "Pips", {
				Position = UDim2.fromOffset(186, 42),
				Size = UDim2.fromOffset(170, 16),
			})
			-- (kit-b U9-1) a pip per level; (LOOK-ui, kitb-look1: every bar in the block-bar language) as kit blocks (a
			-- SignKit.BlockRow: wood edge, face, lip), painted by paintRow: built in the kind's colour, the next level the
			-- Selected gold, open levels the well, the levels behind the house's cap the stone
			local blocks = SignKit.BlockRow(row.PipRow, {
				Count = math.min(def.MaxLevel or 1, 10), BlockW = 14, BlockH = 14, Gap = 3, EdgePx = 2, LipPx = 3,
				Fill = color, FillLip = C2.KindLip[def.Kind] or Theme.Darken(color, 0.25),
				Position = UDim2.fromOffset(0, 1),
			})
			for i = 1, blocks:GetAttribute("Count") do
				local block = blocks:FindFirstChild("Block" .. i)
				row.Pips[i] = block and block:FindFirstChild("Face")
			end
			row.Info = makeText(frame, "Info", "", "Body", 18, P5.HS.TextMuted, {
				Position = UDim2.fromOffset(88, 64),
				Size = UDim2.new(1, -360, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			-- right block: price + button, a lock reason, or MAX
			row.Right = makeFrame(frame, "Action", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(330, 76),
			})
			row.Price = makeText(row.Right, "Price", "", "Display", 26, P5.HS.Text, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				Size = UDim2.fromOffset(150, 32),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextScaled = true,
			})
			Util.Create("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 18, Parent = row.Price })
			-- (kit-b U9-1) a stone plank (Build and Upgrade alike): Go home is the window's one green action; the gold NEXT
			-- tag marks the pads worth building next
			row.Button = CloudUI.Button({
				Name = "Upgrade",
				Text = "Upgrade",
				Style = "Blue",
				Skin = "Sign",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(164, 54),
				TextSize = 22,
				Callback = function()
					requestUpgrade(row)
				end,
				Parent = row.Right,
			})
			row.Lock = makeText(row.Right, "Locked", "", "Heading", 18, P5.HS.TextMuted, {
				Size = UDim2.new(1, 0, 1, 0),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Right,
				Visible = false,
			})
			row.Max = P5.signTag(row.Right, "Max", "MAX", 20, 1)
			row.Max.AnchorPoint = Vector2.new(1, 0.5)
			row.Max.Position = UDim2.new(1, 0, 0.5, 0)
			row.Max.Visible = false
			H.Rows[def.Id] = row
			return row
		end

		local order = 0
		local stations = TycoonCatalog and TycoonCatalog.Stations or {}
		for _, section in ipairs(HOME_SECTIONS) do
			order = order + 1
			local header = makeFrame(list, "Section_" .. section.Id, {
				Size = UDim2.new(1, 0, 0, 34),
				LayoutOrder = order,
			})
			Theme.StyleTitle(makeText(header, "Title", section.Title, "Title", 24, P5.HS.Text, {
				Position = UDim2.fromOffset(6, 0),
				Size = UDim2.new(1, -12, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
			}), "Section")
			H.Sections[#H.Sections + 1] = header
			for _, def in ipairs(stations) do
				if type(def) == "table" and section.Kinds[def.Kind] then
					order = order + 1
					buildRow(def, list, order)
				end
			end
		end
		if not TycoonCatalog then
			H.Missing = makeText(list, "Missing", "Your home is getting ready. Try again in a moment!", "Body", 20, P5.HS.TextMuted, {
				Size = UDim2.new(1, 0, 0, 60),
				TextWrapped = true,
				LayoutOrder = 1,
			})
		end

		------------------------------------------------------------------
		-- prestige confirmation (resets stations and Cash)
		------------------------------------------------------------------
		-- (kit-b U9-1) a small kit B sign over a navy shade: the stone body in a 6 px wood frame and its lip, a plain Section
		-- title (the owner's ruling 2026-11-14: the ribbon is for window titles), the lines on raised stone, Prestige! the
		-- dialog's one green plank and Not yet a stone one
		local confirm = makeFrame(content, "PrestigeConfirm", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 0.35,
			BackgroundColor3 = P5.HS.Navy,
			Visible = false,
			ZIndex = 30,
		})
		local box = makeFrame(confirm, "Box", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.fromOffset(K.CONFIRM_W, K.CONFIRM_H),
			ZIndex = 31,
		})
		CloudUI.SignBlock(box, "Stone", { Face = P5.HS.Stone, Edge = P5.HS.Wood, EdgePx = 6, Pad = false })
		H.ConfirmBox = box
		H.Confirm = confirm
		H.ConfirmTitle = Theme.StyleTitle(makeText(box, "Title", "Prestige now?", "Title", 32, P5.HS.Text, {
			Position = UDim2.fromOffset(16, 12),
			Size = UDim2.new(1, -32, 0, 40),
			ZIndex = 32,
		}), "Section") -- (kit-b prep) a dialog's title: the ribbon is for window titles only
		-- three lines: what starts over, what stays, what the new star gives
		-- (kit-b U9-1) the lines scroll when a phone's window is too short for them (H.FitConfirm sizes them to their text)
		local lines = scroller(box, "Lines", {
			Position = UDim2.fromOffset(16, 62),
			Size = UDim2.new(1, -32, 0, 3 * 62 + 2 * 8),
			ZIndex = 32,
		})
		lines.ScrollBarImageColor3 = P5.HS.Wood
		listLayout(lines, Enum.FillDirection.Vertical, 8)
		H.ConfirmLines = {}
		H.ConfirmRows = {}
		H.ConfirmList = lines
		for i, spec in ipairs({
			{ "Reset", "Starts over", P5.HS.RedLip },
			{ "Keep", "You keep", P5.GOOD },
			{ "Gain", "You get", P5.HS.Wood },
		}) do
			-- (kit-b U9-1 review) a line and its text are sized by H.FitConfirm from the text's real bounds, so the box and
			-- its list know every line's height (an AutomaticSize line grew behind their backs and was cut by the list)
			local line = P5.signBlock(lines, "Line_" .. spec[1], { Size = UDim2.new(1, 0, 0, 62), LayoutOrder = i, ZIndex = 32 })
			H.ConfirmRows[#H.ConfirmRows + 1] = line
			makeText(line, "Label", spec[2], "Heading", 19, spec[3], {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0, 116, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 33,
			})
			H.ConfirmLines[spec[1]] = makeText(line, "Text", "", "Body", 19, P5.HS.Text, {
				Position = UDim2.fromOffset(132, 0),
				Size = UDim2.new(1, -144, 0, 56),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 33,
			})
		end
		local buttons = makeFrame(box, "Buttons", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.new(1, -32, 0, 56),
			ZIndex = 32,
		})
		listLayout(buttons, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		H.ConfirmButtons = buttons
		local yes = CloudUI.Button({
			Name = "ConfirmPrestige",
			Text = "Prestige!",
			Style = "Green",
			Skin = "Sign",
			Size = UDim2.fromOffset(220, 56),
			TextSize = 25,
			LayoutOrder = 1,
			ZIndex = 33,
			Callback = function()
				H.ShowConfirm(false)
				if inMatch() then
					showHint("Finish your match first.", "info")
					return
				end
				fireKeyed("HomeAction:Prestige", "HomeAction", "Prestige")
			end,
			Parent = buttons,
		})
		yes.ZIndex = 33
		H.ConfirmYes = yes
		local no = CloudUI.Button({
			Name = "CancelPrestige",
			Text = "Not yet",
			Style = "Blue",
			Skin = "Sign",
			Size = UDim2.fromOffset(170, 56),
			TextSize = 23,
			LayoutOrder = 2,
			ZIndex = 33,
			Callback = function()
				H.ShowConfirm(false)
			end,
			Parent = buttons,
		})
		no.ZIndex = 33
		H.ConfirmNo = no

		function H.ShowConfirm(on)
			if on then
				local home = P2.homeData()
				local ok = P2.catalogCall("CanPrestige", home)
				if not ok then
					showHint("Not ready to prestige yet.", "info")
					return
				end
				local stars = math.floor(tonumber(home.Prestige) or 0)
				local P = TycoonCatalog and TycoonCatalog.Prestige or {}
				local gems = P2.catalogCall("PrestigeGems", stars + 1) or P.GemReward or 0
				local mult = P2.catalogCall("PrestigeMultiplier", stars + 1) or ((P.IncomeMultiplier or 1.25) ^ (stars + 1))
				local words = H.ShortConfirm and P5.PRESTIGE_TEXT.Short or P5.PRESTIGE_TEXT
				H.ConfirmLines.Reset.Text = words.Reset
				H.ConfirmLines.Keep.Text = words.Keep
				local places = math.min(tonumber(P.GardenSlotsMax) or 12, (tonumber(P.GardenSlotsBase) or 3) + (tonumber(P.GardenSlotsPerStar) or 1) * (stars + 1))
				local gain = "Star " .. (stars + 1) .. ": x" .. shortNumber(math.floor(mult * 100 + 0.5) / 100) .. " Cash, garden place " .. places .. " and " .. commas(gems) .. " Gems"
				if stars + 1 == (tonumber(P.FusionUnlock) or 1) then
					gain = gain .. ", the Fusion Machine"
				end
				H.ConfirmLines.Gain.Text = gain
			end
			if on or confirm.Visible then
				P5.padPick(on and H.ConfirmNo or H.PrestigeButton) -- (hc-homepads) a gamepad's pick goes into the question and back
			end
			confirm.Visible = on == true
			if on then
				H.ConfirmRead = false -- (playtest 2026-11-28 C35) read from the top again
				H.ConfirmList.CanvasPosition = Vector2.new(0, 0)
				H.FitConfirm()
			end
		end

		-- (playtest 2026-11-28 C35) a list that scrolls keeps Prestige! off ('Read all') until the player has scrolled to
		-- its end: on landscape phones 'You keep' / 'You get' sat below the fold beside a live Prestige!
		-- (playtest 2026-11-28 C35 review) whether the list scrolls and where its end is, from the frame's own numbers
		-- (AbsoluteCanvasSize - AbsoluteWindowSize is the engine's reachable end; FitConfirm's sum only where the engine
		-- has none): an end computed a few px past the reachable one never unlocked Prestige!
		function H.ConfirmScroll()
			local ok, canvas, window = pcall(function()
				return lines.AbsoluteCanvasSize.Y, lines.AbsoluteWindowSize.Y
			end)
			if ok and type(canvas) == "number" and type(window) == "number" and window > 0 then
				return canvas - window > 1, canvas - window
			end
			return H.ConfirmEndY ~= nil, H.ConfirmEndY or 0
		end
		function H.PaintConfirmYes()
			local wait = H.ConfirmScroll() and not H.ConfirmRead
			H.ConfirmYes:SetAttribute("Disabled", wait)
			H.ConfirmYes.Text = wait and "Read all" or "Prestige!"
		end
		-- only a scroll to the end reads the list (a fit never does: a first fit that did not scroll left Prestige! live
		-- once the real text arrived and scrolled)
		lines:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local scrolls, endY = H.ConfirmScroll()
			if scrolls and not H.ConfirmRead and lines.CanvasPosition.Y >= endY - 2 then
				H.ConfirmRead = true
				H.PaintConfirmYes()
			end
		end)
		for _, prop in ipairs({ "AbsoluteCanvasSize", "AbsoluteWindowSize" }) do
			pcall(function()
				lines:GetPropertyChangedSignal(prop):Connect(function()
					if confirm.Visible then
						H.PaintConfirmYes()
					end
				end)
			end)
		end

		-- (kit-b U9-1 review) each line as tall as the text it really shows (its TextBounds at the column's width: the first
		-- star's "You get" names the Fusion Machine too, longer than any estimate from the sample words), the list as tall
		-- as the three lines and the box as tall as that or the room H.Layout found; the list scrolls only past that room.
		-- A text with no bounds yet (a hidden dialog, before its first layout) is estimated from its words.
		function H.FitConfirm()
			local fit = H.ConfirmFit
			if not fit then
				return
			end
			-- TextBounds is screen px; the sizes below are the box's own px (the window's UIScales sit above it)
			local scale, cur = 1, box
			while cur and not cur:IsA("LayerCollector") do
				local ui = cur:IsA("GuiObject") and cur:FindFirstChildOfClass("UIScale")
				if ui and ui.Scale > 0 then
					scale = scale * ui.Scale
				end
				cur = cur.Parent
			end
			local words = fit.Short and P5.PRESTIGE_TEXT.Short or P5.PRESTIGE_TEXT
			local content = 2 * 8
			local heights = {}
			for _, id in ipairs({ "Reset", "Keep", "Gain" }) do
				local text = H.ConfirmLines[id]
				local okB, bounds = pcall(function()
					return text.TextBounds
				end)
				local textH
				if text.Text ~= "" and okB and bounds and bounds.Y > 0 then
					textH = math.ceil(bounds.Y / scale)
				else
					local said = text.Text ~= "" and text.Text or words[id]
					textH = math.ceil(Theme.Measure(said, "Body", 19).X * 1.1 / fit.Column) * 23 -- (word wrap leaves a ragged edge)
				end
				local lineH = math.max(fit.Short and 50 or 62, textH + (fit.Short and 6 or 14))
				text.Parent.Size = UDim2.new(1, -12, 0, lineH)
				text.Size = UDim2.new(1, -144, 0, lineH - 6) -- the lip's room below
				content = content + lineH
				heights[#heights + 1] = lineH
			end
			local listH = math.min(content, fit.Room - fit.Top - fit.Foot)
			if listH < content then
				-- (playtest 2026-11-28 C35) a list that scrolls stops at a whole line (it sliced a line mid-text)
				local whole = 0
				for i, lineH in ipairs(heights) do
					local next = whole + lineH + (i > 1 and 8 or 0)
					if next > listH then
						break
					end
					whole = next
				end
				listH = whole > 0 and whole or listH
			end
			H.ConfirmEndY = listH < content and math.max(0, (content - listH) * scale) or nil
			H.ConfirmList.Size = UDim2.new(1, -32, 0, listH)
			box.Size = UDim2.fromOffset(fit.BoxW, fit.Top + listH + fit.Foot)
			H.PaintConfirmYes()
		end
		-- a text whose bounds arrive or change after the fit (Roblox lays text out on its next frame) fits again
		for _, text in pairs(H.ConfirmLines) do
			text:GetPropertyChangedSignal("TextBounds"):Connect(function()
				if confirm.Visible then
					H.FitConfirm()
				end
			end)
		end

		------------------------------------------------------------------
		-- refresh
		------------------------------------------------------------------
		local function paintRow(row, home, cash)
			local def = row.Def
			local level = P2.stationLevelOf(home, def.Id)
			local maxLevel = def.MaxLevel or 1
			local cap = P2.catalogCall("MaxLevelAt", def.Id, home) or maxLevel
			local pad = H.Pads[def.Id]
			local color = C2.Kind[def.Kind] or BUTTONS.Blue
			if row.PendingAt and (level ~= row.PendingLevel or os.clock() - row.PendingAt > 3) then
				row.PendingAt = nil
			end
			-- name (the House shows its tier)
			if def.Kind == "House" then
				local tier = level >= 1 and P2.catalogCall("HouseTier", level) or nil
				row.Name.Text = "House: " .. ((tier and tier.Name) or "not built")
			end
			row.Level.Text = "Lv " .. level .. "/" .. maxLevel
			row.Level.TextColor3 = level >= maxLevel and P5.HS.Text or P5.HS.TextMuted
			-- (kit-b U9-1) built = the kind colour, open now = a light well, behind the house's cap = the darker stone;
			-- (LOOK-ui) each pip a kit block: its face and its lip, the next level to buy the Selected gold
			-- (owner decision 75) a row that can be paid now: the pale gold face and a gold plank (the rest stone)
			local function setPay(on)
				if row.Pay ~= on then
					row.Pay = on
					CloudUI.SignBlock(row.Frame, "Stone", { Face = on and Theme.Sign.Selected or P5.HS.Tile, LipColor = color, Pad = false })
					CloudUI.SetStyle(row.Button, on and "Gold" or "Blue")
					row.Frame:SetAttribute("Pay", on or nil)
				end
			end
			local kindLip = C2.KindLip[def.Kind] or Theme.Darken(color, 0.25)
			for i, face in ipairs(row.Pips) do
				local lip = face:FindFirstChild("Lip")
				local f, l
				if i <= level then
					f, l = color, kindLip
				elseif i == level + 1 and i <= cap then
					f, l = Theme.Sign.Selected, Theme.Sign.GoldLip
				elseif i <= cap then
					f, l = P5.HS.Well, P5.HS.WellEdge
				else
					f, l = P5.HS.StoneLip, Theme.Darken(P5.HS.StoneLip, 0.12)
				end
				face.BackgroundColor3 = f
				if lip then
					lip.BackgroundColor3 = l
				end
			end
			-- what it does now -> next
			local now = effectText(def, level)
			local nextText = level < maxLevel and effectText(def, level + 1) or nil
			local info
			if level < 1 then
				info = nextText and ("Build: " .. nextText) or (def.Blurb or "")
			elseif nextText and nextText ~= now and now then
				-- "+10% press Cash -> +20% press Cash" reads as "+10% -> +20% press Cash"; when both halves do not fit
				-- the row, only the next level is shown ("Next: 6 dishes, x1.5 speed")
				local a1, aRest = now:match("^(%S+)(%s.+)$")
				local b1, bRest = nextText:match("^(%S+)(%s.+)$")
				if a1 and b1 and aRest == bRest then
					info = a1 .. " -> " .. b1 .. aRest
				else
					info = now .. " -> " .. nextText
				end
				if #info > K.INFO_CHARS then
					info = "Next: " .. nextText
				end
			else
				info = now or (def.Blurb or "")
			end
			row.Info.Text = info
			row.Info.TextColor3 = P5.HS.TextMuted
			-- right block
			local lock = nil
			if level >= maxLevel then
				row.Max.Visible = true
				row.Button.Visible = false
				row.Price.Visible = false
				row.Lock.Visible = false
				setPay(false)
				return
			end
			row.Max.Visible = false
			if pad then
				lock = pad.Locked
			else
				lock = treeReason(def, home) or "Not unlocked yet"
			end
			if lock then
				row.Button.Visible = false
				row.Price.Visible = false
				row.Lock.Visible = true
				row.Lock.Text = tostring(lock)
				PixelIcon.Mark(row.Lock, HOME_ICON.Lock) -- (kit-b U7b)
				setPay(false)
				return
			end
			row.Lock.Visible = false
			row.Button.Visible = true
			row.Price.Visible = true
			local price = tonumber(pad.Price) or 0
			row.Price.Text = price > 0 and P2.formatCash(price) or "FREE"
			local short = price > cash
			row.Price.TextColor3 = short and P5.HS.RedLip or P5.HS.Text
			local pending = row.PendingAt ~= nil
			row.Button.Text = pending and "..." or (level < 1 and "Build" or "Upgrade")
			local closed = inMatch() or not P2.hasHome()
			setPay(not short and not closed)
			CloudUI.SetDisabled(row.Button, short or pending or closed)
		end

		local function paintSummary(home)
			local tierIndex, tier = P2.catalogCall("HouseTierOf", home)
			local houseLevel = P2.stationLevelOf(home, "House")
			local tiers = TycoonCatalog and TycoonCatalog.HouseTiers or {}
			local homeLevel = P2.catalogCall("HomeLevelOf", home) or tonumber(home.Level) or 0
			local stars = math.floor(tonumber(home.Prestige) or 0)
			if houseLevel < 1 then
				H.HouseName.Text = "Empty yard"
			else
				H.HouseName.Text = (type(tier) == "table" and tier.Name) or "Cottage"
			end
			local houseIcon = type(tier) == "table" and tier.Icon or nil
			PixelIcon.Set(H.HouseGlyph, PixelIcon.Bitmaps[houseIcon] and houseIcon or HOME_ICON.House, 36)
			H.HomeLevel.Text = "Home Level " .. homeLevel
			-- prestige stars in the corner (none before the first prestige)
			H.Stars.Visible = stars > 0
			-- (kit-b U7b) PixelIcon stars: one per prestige up to three, then one star and "x7"
			H.Stars.Text = stars <= 3 and "" or ("x" .. stars)
			if stars > 0 then
				local shown = stars <= 3 and stars or 1
				PixelIcon.Mark(H.Stars, HOME_ICON.Star, { Count = shown, Of = shown, Colour = P5.HS.GoldDeep })
			end
			local nextTier = tiers[(houseLevel >= 1 and (tierIndex or 1) or 0) + 1]
			H.NextHouse.TextColor3 = P5.HS.TextMuted
			if houseLevel < 1 then
				H.NextHouse.Text = "No house yet: build your Cottage below"
			elseif type(nextTier) == "table" then
				local at = tonumber(nextTier.HomeLevel) or 0
				if homeLevel >= at then
					H.NextHouse.Text = "Upgrade the House to a " .. tostring(nextTier.Name) .. "!"
					H.NextHouse.TextColor3 = P5.GOOD
				else
					H.NextHouse.Text = "Next: " .. tostring(nextTier.Name) .. " at Home Level " .. at
				end
			else
				H.NextHouse.Text = "Your " .. ((type(tier) == "table" and tier.Name) or "house") .. " is complete!"
			end
			-- (playtest 2026-11-28 C58) a tip to act on leads with an up arrow; the done-check read as 'already done'
			PixelIcon.Mark(H.NextHouse, H.NextHouse.Text:sub(1, 7) == "Upgrade" and HOME_ICON.Up or nil) -- (kit-b U7b)
			-- prestige
			local P = TycoonCatalog and TycoonCatalog.Prestige or {}
			local need = tonumber(P.HomeLevel) or 40
			H.PrestigeTitle.Text = "Prestige  " .. stars .. "  ->  " .. (stars + 1) .. ((stars + 1 == 1) and " star" or " stars")
			H.PrestigeBar.SetFraction(need > 0 and math.min(1, homeLevel / need) or 0)
			H.PrestigeBar.SetText("Home Level " .. math.min(homeLevel, need) .. "/" .. need)
			local ok, reason = P2.catalogCall("CanPrestige", home)
			if ok then
				H.PrestigeNeed.Text = "Ready to prestige!"
				PixelIcon.Mark(H.PrestigeNeed, HOME_ICON.Check) -- (kit-b U7b)
				H.PrestigeNeed.TextColor3 = P5.GOOD
			else
				H.PrestigeNeed.Text = tostring(reason or "Not ready yet")
				PixelIcon.Mark(H.PrestigeNeed, HOME_ICON.Lock)
				H.PrestigeNeed.TextColor3 = P5.HS.TextMuted
			end
			local gems = P2.catalogCall("PrestigeGems", stars + 1) or P.GemReward or 0
			local reward = "Reward: x" .. shortNumber(P.IncomeMultiplier or 1.25) .. " Cash forever, +1 garden place, " .. commas(gems) .. " Gems"
			if stars + 1 == (tonumber(P.FusionUnlock) or 1) then
				reward = reward .. " + the Fusion Machine"
			end
			H.PrestigeReward.Text = reward
			if ok and win.Shown then
				Home.PrestigeSeen = stars -- (P5.homePayable: ready glows until the window showed it, also one that was open already)
			end
			CloudUI.SetStyle(H.PrestigeButton, ok and "Gold" or "Blue") -- (owner decision 75: ready reads as the rows to pay)
			CloudUI.SetDisabled(H.PrestigeButton, not ok or inMatch() or not P2.hasHome())
			P5.paintHomeHero(H, P2.hasHome(), inMatch())
		end

		H.PlotFolder = plotFolder
		function H.Live()
			local home = P2.homeData()
			local waiting, income, parts, open = homeLive(home)
			P5.paintStrip(H, home, income, open)
			H.Income.Text = P2.formatRate(income) .. "/s"
			local bits = {}
			local mult = 1
			if type(parts) == "table" then
				mult = tonumber(parts.Multiplier) or 1
				local food = tonumber(parts.Food) or 0
				if food > 0 then
					bits[#bits + 1] = "Food " .. shortNumber(food)
				end
				local lucky = tonumber(parts.Lucky) or 1
				if lucky > 1.0001 then
					bits[#bits + 1] = "Lucky +" .. shortPercent(lucky - 1)
				end
			end
			if P2.stationLevelOf(home, "Garden") >= 1 then
				local Pp = TycoonCatalog and TycoonCatalog.Prestige or {}
				bits[#bits + 1] = "Garden " .. math.floor(tonumber(open) or 0) .. "/" .. (tonumber(Pp.GardenSlotsMax) or 12) .. " places"
			end
			if #bits == 0 then
				bits[1] = "Put pets in your Garden to earn Cloud Cash"
			end
			H.IncomeParts.Text = table.concat(bits, "  " .. G.Bullet .. "  ")
			-- the prestige multiplier tag (stars x1.25 each)
			H.Multiplier.Visible = mult > 1.0001
			H.Multiplier.Text = "x" .. shortNumber(math.floor(mult * 100 + 0.5) / 100)
			-- the Garden card
			waiting = math.max(0, math.floor(tonumber(waiting) or 0))
			local built = P2.stationLevelOf(home, "Garden") >= 1
			local P = TycoonCatalog and TycoonCatalog.Prestige or {}
			local maxPlaces = tonumber(P.GardenSlotsMax) or 12
			H.CoinsWaiting.Text = P2.formatCash(waiting) .. " waiting"
			H.CoinsWaiting.TextColor3 = waiting > 0 and P5.GOOD or P5.HS.TextMuted
			H.CoinsPerMin.Text = "Cash " .. P2.formatCash(math.floor(income * 60 + 0.5)) .. "/min"
			H.Places.Text = built and ("Places " .. math.floor(open) .. "/" .. maxPlaces) or "Not built"
			local tips = {}
			local legacySlots = tonumber(home.LegacySlots)
			local kept = legacySlots and legacySlots > (tonumber(P.GardenSlotsBase) or 3) + math.floor(tonumber(home.Prestige) or 0)
			if not built then
				tips[1] = "Build your free Pet Garden: pets eat there and pop out Cloud Cash." -- (playtest 2026-11-28 C20)
			elseif kept or home.LegacyPrices == true then
				tips[1] = "Walk over your Cloud Cash to scoop it!"
				if kept and home.LegacyPrices == true then
					tips[2] = "Kept from your old home: " .. math.floor(legacySlots) .. " places and old prices until your next Prestige."
				elseif kept then
					tips[2] = "Kept from your old garden: " .. math.floor(legacySlots) .. " places until your next Prestige."
				else
					tips[2] = "Old prices until your next Prestige."
				end
			else
				tips[1] = "Walk over your Cloud Cash to scoop it! " .. tostring(P.GardenSlotsBase or 3) .. " places + 1 per prestige."
			end
			H.GardenTip.Text = table.concat(tips, " ")
		end

		function H.Refresh()
			local home = P2.homeData()
			local cash = P2.cashBalance()
			H.Pads = {}
			local padList = P2.catalogCall("AvailablePads", home) or {}
			for _, padInfo in ipairs(padList) do
				if type(padInfo) == "table" and type(padInfo.StationId) == "string" then
					H.Pads[padInfo.StationId] = padInfo
				end
			end
			-- Phase 5: the (at most 3) pads TycoonCatalog.SignedPads picks carry a "Next" tag, like their world signs
			local signed = P2.catalogCall("SignedPads", padList, cash)
			signed = type(signed) == "table" and signed or {}
			for _, row in pairs(H.Rows) do
				paintRow(row, home, cash)
				-- (not on the row the tutorial's arrow points at: the arrow stands there)
				local show = signed[row.Id] == true and row.Button.Visible and Home.Guide ~= row.Id
				if show and not row.NextTag then
					row.NextTag = P5.signTag(row.Frame, "NextTag", "Next", 18, 0)
					row.NextTag.AnchorPoint = Vector2.new(1, 0)
					row.NextTag.ZIndex = 6
				end
				if row.NextTag then
					row.NextTag.Visible = show
					-- (hc-homepads) over the price: it lay on the plank's corner and its first letters
					row.NextTag.Position = UDim2.new(1, H.Stacked and -10 or -(12 + row.Button.Size.X.Offset + 10), 0, 6)
				end
			end
			paintSummary(home)
			H.Live()
		end

		-- (owner decisions 74 / 75) true when `frame` (a row, the prestige card) lies whole in the list's view
		function H.InView(frame)
			local top, y = list.AbsolutePosition.Y, frame.AbsolutePosition.Y
			return y >= top - 1 and y + frame.AbsoluteSize.Y <= top + list.AbsoluteSize.Y + 1
		end

		-- brings what the player came for into view: the row the tutorial points at, else, when no row that can be paid is in
		-- view (a phone shows about one row), the first one. CanvasPosition is screen px, as the Absolute sizes are.
		function H.ShowPay()
			local want = nil
			local guide = Home.Guide and H.Rows[Home.Guide]
			if guide and guide.Button.Visible then
				want = guide.Frame
			else
				local best = nil
				for _, row in pairs(H.Rows) do
					if row.Pay then
						if H.InView(row.Frame) then
							return
						end
						if not best or row.Frame.LayoutOrder < best.LayoutOrder then
							best = row.Frame
						end
					end
				end
				local ready = P2.catalogCall("CanPrestige", P2.homeData()) == true and P2.hasHome()
				want = best or (ready and H.PrestigeButton.Parent) or nil
			end
			if not want or H.InView(want) or list.AbsoluteSize.Y < 1 then
				return
			end
			-- (its foot, where the plank is, when the list is lower than the row)
			local room = list.AbsoluteSize.Y - want.AbsoluteSize.Y
			local gap = room < 0 and room or math.min(list.AbsoluteSize.Y * 0.15, room)
			local y = list.CanvasPosition.Y + want.AbsolutePosition.Y - list.AbsolutePosition.Y - gap
			list.CanvasPosition = Vector2.new(0, math.max(0, y)) -- (the engine stops it at the list's end)
		end

		-- (hc-homepads) a gamepad has no pointer: the opened window picks the plank to press (the tutorial's, else the first
		-- that can be paid, else Prestige, else Go home / Claim), so A builds and the stick moves on from there
		function H.PickPay()
			local guide = Home.Guide and H.Rows[Home.Guide]
			local best = guide and guide.Button.Visible and guide or nil
			if not best then
				for _, row in pairs(H.Rows) do
					if row.Pay and (not best or row.Frame.LayoutOrder < best.Frame.LayoutOrder) then
						best = row
					end
				end
			end
			local ready = P2.hasHome() and P2.catalogCall("CanPrestige", P2.homeData()) == true
			P5.padPick(best and best.Button or (ready and H.PrestigeButton) or (P2.hasHome() and H.GoHome or H.ClaimHome))
		end

		-- once the window has been laid out (it opens unmeasured)
		function H.ShowPaySoon()
			local mine = win.Token
			task.spawn(function()
				for _ = 1, 3 do
					task.wait()
					if not win.Shown or win.Token ~= mine then
						return
					end
					safe("home scroll", H.ShowPay)
				end
				safe("home pick", H.PickPay)
			end)
		end

		-- Phase 5: ONE scrolling column under the flow strip (summary first, the prestige card last), every size
		function H.Layout(w, _h, narrow, short, _tall)
			local tall = true
			local leftW = narrow and K.HOME_LEFT_W_NARROW or K.HOME_LEFT_W
			if tall ~= H.Tall then
				H.Tall = tall
				for i, c in ipairs(H.Cards) do
					c.Parent = tall and list or left
					c.LayoutOrder = tall and (i - 100) or i
				end
			end
			left.Visible = not tall
			-- Phase 6: the Go home hero sits on top; the list starts under it
			-- (hc-homepads) the list shows at least one whole row: on the lowest windows (568 x 320 left it 87 px for a row of
			-- 106, its Build plank cut off) the Go home plank gives up its second line and height, and the list its foot
			local foot, goH = 10, nil
			if short and w - 44 < 640 then
				local room = (tonumber(_h) or 900) - CloudUI.ContentInset(true) - 12
				local fit = room - (22 + 6 + 6 + K.STATION_ROW_H_TALL)
				if fit < K.HERO_H_SHORT then
					foot, goH = 6, math.max(K.HERO_H_SLIM, math.floor(fit))
				end
			end
			local heroH = P5.layoutHomeHero(H, short, w, goH)
			local top = heroH > 0 and ((goH or heroH) + 22) or 0
			if tall then
				local stripH = P5.layoutStrip(H, w)
				list.Position = UDim2.new(1, -10, 0, stripH + top + 6)
				list.Size = UDim2.new(1, -20, 1, -(stripH + top + 6 + foot))
				for i, c in ipairs(H.Cards) do
					-- the house + income cards first, the prestige card after the stations; the old garden card is gone
					-- (Phase 5: coins roam the yard; its places live in the income card)
					c.LayoutOrder = (c.Name == "PrestigeCard") and 1000 or (i - 100)
					c.Visible = c.Name ~= "GardenCard"
				end
			else
				left.Size = UDim2.new(0, leftW, 1, -24)
				list.Position = UDim2.new(1, -12, 0, 12)
				list.Size = UDim2.new(1, -(leftW + 36), 1, -24)
			end
			-- a list column too slim for one-line rows (landscape phones and small windows) stacks the rows like portrait
			local listW = tall and (w - 44) or (w - (leftW + 36) - 24)
			local stacked = listW < 640
			H.Stacked = stacked
			local rowH = stacked and K.STATION_ROW_H_TALL or K.STATION_ROW_H
			for _, row in pairs(H.Rows) do
				row.Frame.Size = UDim2.new(1, 0, 0, rowH)
				if stacked then
					row.Disc.AnchorPoint = Vector2.new(0, 0)
					row.Disc.Position = UDim2.fromOffset(10, 10)
					row.Disc.Size = UDim2.fromOffset(56, 56)
					row.Name.Position = UDim2.fromOffset(78, 6)
					row.Name.Size = UDim2.new(1, -88, 0, 30)
					row.Level.Position = UDim2.fromOffset(78, 38)
					row.PipRow.Position = UDim2.fromOffset(176, 42)
					row.Info.Position = UDim2.fromOffset(78, 62)
					row.Info.Size = UDim2.new(1, -88, 0, 24)
					row.Right.AnchorPoint = Vector2.new(1, 1)
					row.Right.Position = UDim2.new(1, -10, 1, -6)
					row.Right.Size = UDim2.new(1, -88, 0, 40)
					row.Button.Size = UDim2.fromOffset(150, 40)
					row.Price.Size = UDim2.new(1, -160, 1, 0)
				else
					row.Disc.AnchorPoint = Vector2.new(0, 0.5)
					row.Disc.Position = UDim2.new(0, 12, 0.5, 0)
					row.Disc.Size = UDim2.fromOffset(64, 64)
					row.Name.Position = UDim2.fromOffset(88, 6)
					row.Name.Size = UDim2.new(1, -(88 + (narrow and 300 or 340)), 0, 30)
					row.Level.Position = UDim2.fromOffset(88, 38)
					row.PipRow.Position = UDim2.fromOffset(186, 42)
					row.Info.Position = UDim2.fromOffset(88, 64)
					row.Info.Size = UDim2.new(1, -(88 + (narrow and 300 or 340)), 0, 24)
					row.Right.AnchorPoint = Vector2.new(1, 0.5)
					row.Right.Position = UDim2.new(1, -12, 0.5, 0)
					row.Right.Size = UDim2.fromOffset(narrow and 290 or 330, 76)
					row.Button.Size = UDim2.fromOffset(narrow and 140 or 164, 54)
					row.Price.Size = UDim2.new(1, -((narrow and 140 or 164) + 12), 0, 32)
				end
			end
			-- (kit-b U9-1) the box as wide as the window allows; H.FitConfirm makes each line as tall as its text and the box
			-- as tall as those lines or the window allows, its list scrolling past that
			local boxW = math.min(K.CONFIRM_W, w - 40)
			H.ShortConfirm = short == true
			-- a short window gets a tighter title and buttons, so its list keeps the room for its three lines
			local top = short and 50 or 62
			local buttonH = short and 48 or 56
			local foot = buttonH + (short and 22 or 30)
			H.ConfirmTitle.Position = UDim2.fromOffset(16, short and 6 or 12)
			H.ConfirmButtons.Size = UDim2.new(1, -32, 0, buttonH)
			H.ConfirmButtons.Position = UDim2.new(0.5, 0, 1, short and -10 or -14)
			-- (kit-b U9-1 review) the two buttons share their row (the box less its 16 px margins), so a phone's narrow box
			-- never pushes them onto the wood frame; a wide one keeps 220 and 170
			local rowW = boxW - 32
			local yesW = math.min(220, math.floor((rowW - 14) * 0.56))
			H.ConfirmYes.Size = UDim2.fromOffset(yesW, buttonH)
			H.ConfirmNo.Size = UDim2.fromOffset(math.min(170, rowW - 14 - yesW), buttonH)
			H.ConfirmFit = {
				BoxW = boxW,
				Column = math.max(80, boxW - 32 - 12 - 144),
				Short = short == true,
				Top = top,
				Foot = foot,
				Room = math.max(240, (tonumber(_h) or 900) - CloudUI.ContentInset(true) - 12 - 16),
			}
			H.ConfirmList.Position = UDim2.fromOffset(16, top)
			H.FitConfirm()
		end

		win.Refresh = H.Refresh
		win.OnLayout = function(w, h, narrow, short, tall)
			H.Layout(w, h, narrow, short, tall)
		end
		win.OnOpen = function(args)
			H.ShowConfirm(false)
			P5.paintHomeHero(H, P2.hasHome(), inMatch())
			Home.WayOut = nil
			if type(args) == "table" and not args.Rebind then
				H.ShowPaySoon()
			end
			Home.Folder = nil
			for _, conn in ipairs(Home.Conns) do
				conn:Disconnect()
			end
			Home.Conns = {}
			local folder = plotFolder()
			if folder then
				Home.Conns[#Home.Conns + 1] = folder.AttributeChanged:Connect(function(name)
					if name == "CollectorCash" or name == "GardenSlots" or name == "IncomePerSecond" or name == "HomeLevel" or name == "Prestige" or name == "BerryCap" then
						refreshHomeLive()
					end
				end)
			end
		end
		win.OnClose = function()
			H.ShowConfirm(false)
			P5.padPick(nil, win)
			for _, conn in ipairs(Home.Conns) do
				conn:Disconnect()
			end
			Home.Conns = {}
		end
	end

	-- Live numbers of the open Home window (the Collector fills every second): at most every K.LIVE_GAP seconds.
	function refreshHomeLive()
		local win = windows.Home
		local H = win and win.HomeUi
		if not H or not win.Shown then
			return
		end
		local now = os.clock()
		if now - Home.LiveAt < K.LIVE_GAP then
			if not Home.LivePending then
				Home.LivePending = true
				task.delay(K.LIVE_GAP, function()
					Home.LivePending = false
					refreshHomeLive()
				end)
			end
			return
		end
		Home.LiveAt = now
		safe("home live", H.Live)
	end
end

----------------------------------------------------------------------
-- Wiring
----------------------------------------------------------------------
-- OpenPanel(panelId, args): the server opens windows (roulette / item shop prompts, the tutorial).
local function onOpenPanel(panelId, args, fromRemote)
	if type(panelId) ~= "string" then
		return
	end
	args = type(args) == "table" and args or {}
	local key = panelId:lower()
	-- Phase 4: the Food Machine list, the garden picker, the Training Place and the EVOLVE moment are CareController's
	-- windows (it hears the OpenPanel remote itself; calls made on the client are forwarded)
	local careId = nil
	if key == "feed" or (key == "pets" and args.Action == "Feed") then
		careId = "Feed"
	elseif key == "pets" and args.Action == "Garden" then
		careId = "Garden"
	elseif key == "train" or key == "training" then
		careId = "Train"
	elseif key == "evolve" then
		careId = "Evolve"
	end
	if careId then
		local care = P2.care()
		if care then
			if not fromRemote then
				safe("care open", care.Open, careId, args)
			end
			return
		end
		if careId ~= "Feed" and careId ~= "Garden" then
			return
		end
		-- (no CareController in this build: the Pets window on that pet)
		args = { Key = args.Key }
		key = "pets"
	end
	if key == "shop" or key == "store" then
		P5.openShop(args) -- lobby-shop Task 22: the one Shop window (refused in a match by ShopController itself)
	elseif key == "pets" or key == "inventory" or key == "items" or key == "team" or key == "teams" then
		P5.openPets(args) -- team balance: the one Pets window (the Team and Items tabs are gone)
	elseif key == "home" or key == "spot" then
		if inMatch() then
			return
		end
		openWindow("Home", args) -- Phase 6: without a home it offers Claim a home
	elseif key == "index" then
		local groupId = args.GroupId or args.Group or args.Rarity
		openIndex(type(groupId) == "string" and groupId or nil)
	elseif key == "stats" then
		openWindow("Stats", args)
	elseif key == "settings" then
		MenuController.OpenSettings() -- HUD cleanup: the pill's gear
	elseif key == "close" then
		closeEverything()
	end
end

local function onStateChanged()
	-- red dot on the Pets tile when the collection grew while the Pets window was closed
	local _, total = petTotals()
	if Badge.LastPetTotal ~= nil and total > Badge.LastPetTotal and not P5.petsOpen() then
		if Entries.Pets then
			Entries.Pets.SetBadge(true)
		end
	end
	Badge.LastPetTotal = total
	refreshIndexBadge()
	safe("home pay", P5.refreshPay)

	for _, win in pairs(windows) do
		refreshWindow(win)
	end
end

local function onTokensChanged()
	safe("home pay", P5.refreshPay)
	refreshOpenWindow()
end

-- the claimed plot changed (claimed / released): the Home window follows (Phase 6: without a home it shows Claim a home)
local function onSpotChanged()
	Home.Folder = nil
	safe("home pay", P5.refreshPay)
	local win = windows.Home
	if win and win.Shown then
		if win.OnOpen then
			safe("home rebind", win.OnOpen, { Rebind = true })
		end
		refreshWindow(win)
	end
end

local function onMatchFlagChanged()
	if inMatch() then
		closeEverything(true)
	end
	updateMenuActive()
	refreshOpenWindow()
end

-- Escape only: gamepad B goes through the "NimbusMenuBack" action (syncBackBinding), because it must not
-- also reach MovementController's dash.
local function onInput(input)
	if input.KeyCode == Enum.KeyCode.Escape then
		handleBack()
	end
end

local function connectRemotes()
	local okOpen, openRemote = pcall(Remotes.Get, "OpenPanel")
	if okOpen and openRemote then
		openRemote.OnClientEvent:Connect(function(panelId, args)
			safe("OpenPanel", onOpenPanel, panelId, args, true)
		end)
	else
		warn("[MenuController] OpenPanel remote is unavailable: " .. tostring(openRemote))
	end
	-- (lobby-shop Task 22: RouletteResult is EggStage's; ShopController calls EggStage.Init)
end

-- The Pet Index lives in IndexController: keep one window at a time, light the Index tile and relay
-- its opening as WindowOpened("Index").
local function connectIndex()
	local index = getIndex()
	if not index then
		return
	end
	if type(index.Opened) == "table" and type(index.Opened.Connect) == "function" then
		index.Opened:Connect(function()
			if openId then
				closeWindow(openId, true)
			end
			P5.closePets()
			updateMenuActive()
			MenuController.WindowOpened:Fire("Index")
		end)
	end
	if type(index.Closed) == "table" and type(index.Closed.Connect) == "function" then
		index.Closed:Connect(function()
			updateMenuActive()
		end)
	end
	refreshIndexBadge()
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
function MenuController.Open(panelId, args)
	if initialized then
		onOpenPanel(panelId, args)
	end
end

function MenuController.Close()
	if initialized then
		closeEverything()
	end
end

function MenuController.GetButton(id)
	if id == "Home" then
		id = "Spot" -- the Home tile keeps the v3 id
	end
	local entry = Entries[id]
	return entry and entry.Button or nil
end

-- (U9-9 look 2) the tutorial's pointer marks tile `id` with the kit's Selected look (the gold face and its lip, as an open
-- window's tile) instead of a ring round it: the rail's tiles lie edge to edge, so a ring covered the next one. on = false
-- gives the tile its own look back
function MenuController.SetPointed(id, on)
	if id == "Home" then
		id = "Spot"
	end
	local entry = Entries[id]
	if entry and (entry.Pointed == true) ~= (on == true) then
		entry.Pointed = on == true
		paintTile(entry)
		safe("menu point", P5.followPointer)
	end
end

-- Opens the Food Machine list (CareController) with that pet copy first (key; nil = the garden pets first).
function MenuController.OpenFeed(key)
	if initialized then
		onOpenPanel("Pets", { Action = "Feed", Key = key })
	end
end

-- (owner decision 75) the tutorial's station in the Home window (nil = none): the open window brings its row into view.
-- -> the row's Build / Upgrade plank while the window shows it whole and it can be pressed, else nil (closed, scrolled
-- away, the prestige dialog over it, locked or built): TutorialController's arrow points at it; and the x where the row's
-- level pips end (screen px), which that arrow keeps off
function MenuController.GuideStation(id)
	id = type(id) == "string" and id or nil
	local win = windows.Home
	local H = win and win.HomeUi
	if Home.Guide ~= id then
		Home.Guide = id
		if H and win.Shown then
			refreshWindow(win)
			if id then
				H.ShowPaySoon()
			end
		end
	end
	if not (id and H and win.Shown) or (H.Confirm and H.Confirm.Visible) then
		return nil
	end
	local row = H.Rows[id]
	if not (row and row.Button.Visible and row.Button.AbsoluteSize.Y > 0 and H.InView(row.Button)) then
		return nil
	end
	if row.Button:GetAttribute("Disabled") == true then
		return nil -- (the Cash went elsewhere with the window open, or its order is on the way: the next target follows)
	end
	Home.WayOut = nil
	local last = row.Pips[#row.Pips]
	return row.Button, last and last.AbsolutePosition.X + last.AbsoluteSize.X or nil
end

-- the way out of the open Home window once the tutorial's station is built and its next target stands on the plot: the
-- "Go home" plank for a player who is far away, else the window's X; nil while the window is closed
function MenuController.GuideLeave(far)
	local win = windows.Home
	local H = win and win.HomeUi
	if not (H and win.Shown) or (H.Confirm and H.Confirm.Visible) then
		return nil
	end
	local out = win.Panel.CloseButton
	if far and H.GoHome and H.GoHome.Visible and P2.hasHome() then
		out = H.GoHome
	end
	if Home.WayOut ~= out then
		Home.WayOut = out -- (a gamepad's pick follows once, then it is the player's)
		P5.padPick(out)
	end
	return out
end

-- true while the Home button glows, and the station ids that can be paid now (tests, other controllers)
function MenuController.HomePay()
	local entry = Entries.Spot
	return entry ~= nil and entry.Pay == true, P5.homePayable()
end

-- The Pets window showing `preset` (1-3; nil = the active one).
function MenuController.OpenTeam(preset)
	if initialized then
		onOpenPanel("Team", { Preset = preset })
	end
end

-- The menu's side hint (CareController's local refusals use it too; never in the screen centre). (roll-look review round
-- 1) While this gui is off (the egg stage hides the HUD: HatchLook.HideHud) the hint could not be seen, so it goes to
-- NotifyController's toast stack (NimbusNotify stays on); the hint again when that is not there. (held-calls C11) So does a
-- hint that would meet a docked window (showHint).
function MenuController.Hint(text, kind)
	if initialized and type(text) == "string" then
		if gui and gui.Enabled == false and P5.toast(text, kind) then
			return
		end
		showHint(text, kind)
	end
end

-- true while a menu window, the Pets window, the Shop or the egg stage covers the screen (the tutorial folds its card
-- and hides its menu pointer meanwhile)
function MenuController.IsOpen()
	return openId ~= nil or P5.petsOpen() or P5.shopOpen() or P5.hatchShowing()
end

-- Phase 3 (BattleController): hides the menu tiles while the battle team cards use the left edge of a landscape
-- phone (nothing may sit in the screen centre there); false shows them again. The (transparent) column frame keeps
-- its place, so the HUD, the tutorial and the DEV tile that measure it do not move.
function MenuController.SetColumnHidden(hidden)
	U.ColumnHidden = hidden == true
	for _, entry in pairs(Entries) do
		P5.tileVisibility(entry)
	end
	if U.Tab then
		P5.showTab()
	end
end

-- Team balance: a window reaches over the tiles from screen x `windowLeft` (a phone, a tablet); nil = it closed. `who` is
-- the window ("Pets" by default: PetsController; the Store and the Gifts window pass "Store" / "Daily", re-review 1): the
-- tiles step aside like SetColumnHidden's (the column frame keeps its place) while any window's left edge is left of
-- the column's right edge, so the Store closing on the Gifts window's WindowOpened never brings them back over it.
function MenuController.SetColumnCovered(windowLeft, who)
	U.Covers = type(U.Covers) == "table" and U.Covers or {}
	U.Covers[type(who) == "string" and who or "Pets"] = type(windowLeft) == "number" and windowLeft or nil
	P5.applyCovers()
end

-- (Pitch 2 12_elements, look review r0) the tiles step aside while any window in U.Covers reaches over the column. Also
-- run when the column comes back on a portrait phone (P5.watchSheets): a window that asked while a sheet hid the
-- column (right = 0, so "not covered") lay over the tiles once the sheet went (the Elements window over the Index)
function P5.applyCovers()
	U.Covers = type(U.Covers) == "table" and U.Covers or {}
	local right = columnRight()
	local covered = false
	for _, left in pairs(U.Covers) do
		if left < right then
			covered = true
		end
	end
	if covered == (U.Covered == true) then
		return
	end
	U.Covered = covered
	for _, entry in pairs(Entries) do
		P5.tileVisibility(entry)
	end
	if U.Tab then
		P5.showTab()
	end
end

-- Re-review 2: Roblox's touch controls (GuiService.TouchControlsEnabled) for the windows that fill a phone. `who` names
-- the window ("Pets" when left out), `on` = true while it wants them gone. They go when the first window asks and come
-- back as they were (the one snapshot, taken while no window held them) when the last one lets go, so the Store and
-- the Pets window opening over each other (each lays out before WindowOpened closes the other) never leave them off.
function MenuController.SetTouchHidden(who, on)
	U.TouchOwners = type(U.TouchOwners) == "table" and U.TouchOwners or {}
	local before = next(U.TouchOwners) ~= nil
	U.TouchOwners[type(who) == "string" and who or "Pets"] = (on == true) or nil
	local after = next(U.TouchOwners) ~= nil
	if before == after then
		return
	end
	pcall(function()
		local GuiService = game:GetService("GuiService")
		if after then
			U.TouchWas = GuiService.TouchControlsEnabled
			GuiService.TouchControlsEnabled = false
		else
			GuiService.TouchControlsEnabled = U.TouchWas ~= false
			U.TouchWas = nil
		end
	end)
end

-- Bug batch 2 #1: folds the menu column against the left edge (true) or brings it back (false); the arrow tab does
-- the same. IsColumnCollapsed() -> the remembered state (this session).
function MenuController.SetColumnCollapsed(collapsed, animate)
	safe("menu fold", P5.setCollapsed, collapsed == true, animate == true)
end

function MenuController.IsColumnCollapsed()
	return U.Collapsed == true
end

-- Debug helper (smoke tests): forget that Roblox's thumbstick was seen (a fresh session) and lay the column out again.
function MenuController.ResetStickSeen()
	U.StickSeen = nil
	if U.Column then
		safe("menu stick", relayoutMenu)
	end
end

function MenuController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	touchDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	pcall(State.Init)

	gui = CloudUI.NewScreenGui("NimbusMenu", 20)
	-- (LOOK-ui) every kit edge and lip in it, now and later, on whole screen px
	PixelIcon.WholeTree(gui)

	buildHint()
	buildColumn()
	-- (kit-b U9-3) the Stats window on the Signboard kit too; its lists scroll through both bottom corners on a phone, so the
	-- touch controls go while it is open (HideTouch, as Home), and the HUD's currency strips step aside (HideCurrency);
	-- (U9-3 review) on a phone, where it reaches over the vitals card, the card hides too (HideVitals)
	createWindow({ Id = "Stats", Title = "Stats", Category = "Stats", Build = buildStats, Tall = true, Skin = "Signboard", Icon = Config.Icons.Stats or "stats",
		HideTouch = true, HideCurrency = "Over", HideVitals = true }) -- (LOOK-ui) Home's box now: the strips step aside as for Home
	-- (LOOK-ui) Home steps the HUD aside as Stats does where it lies over it: the vitals card, the strips (only then)
	createWindow({ Id = "Home", Title = "My Home", Category = "Home", Build = buildHome, Tall = true, Skin = "Signboard", Icon = HOME_ICON.House, HideTouch = true,
		HideCurrency = "Over", HideVitals = true })
	relayoutMenu()
	updateMenuActive()

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		safe("relayout", relayoutMenu)
	end)
	P5.TouchPad.Changed:Connect(function()
		safe("relayout", relayoutMenu) -- (the round keys take the size of Roblox's jump button)
	end)
	State.Changed:Connect(function()
		safe("State.Changed", onStateChanged)
	end)
	LocalPlayer:GetAttributeChangedSignal(Config.Attr.Tokens):Connect(function()
		safe("Tokens", onTokensChanged)
	end)
	LocalPlayer:GetAttributeChangedSignal(Config.Attr.InMatch):Connect(function()
		safe("InMatch", onMatchFlagChanged)
	end)
	-- Phase 2: Cash / Gems balances (prices turn red / green), the claimed plot
	if type(State.BerriesChanged) == "table" and type(State.BerriesChanged.Connect) == "function" then
		State.BerriesChanged:Connect(function()
			safe("berries", refreshHomeLive)
		end)
	end
	for _, signalName in ipairs({ "CashChanged", "GemsChanged" }) do
		local signal = State[signalName]
		if type(signal) == "table" and type(signal.Connect) == "function" then
			signal:Connect(function()
				safe(signalName, onTokensChanged)
			end)
		end
	end
	LocalPlayer:GetAttributeChangedSignal(Config.Attr.SpotIndex):Connect(function()
		safe("SpotIndex", onSpotChanged)
	end)
	UserInputService.InputBegan:Connect(function(input)
		safe("input", onInput, input)
	end)

	-- remember the collection size so only later growth shows the "new pet" dot
	local _, total = petTotals()
	if State.IsLoaded and State.IsLoaded() then
		Badge.LastPetTotal = total
	end

	safe("connect index", connectIndex)
	-- the Pets window (PetsController) opened: one window at a time; its tile glows while it is up. Store W1 (spec 8):
	-- the Shop (lobby-shop Task 22: "Shop"; "Store" from an old build), the Gifts window and the Sky Trove close the
	-- menu's windows the same way, and the Pets window too
	MenuController.WindowOpened:Connect(function(id)
		if id == "Pets" or id == "Shop" or id == "Store" or id == "Daily" or id == "Trove" then
			if openId then
				closeWindow(openId, true)
			end
			closeIndex()
			if id ~= "Pets" then
				P5.closePets()
			end
			updateMenuActive()
		end
	end)
	local pets = P5.pets()
	if pets then
		pets.Closed:Connect(updateMenuActive)
	end
	task.spawn(connectRemotes)
	P5.watchSheets()
end

return MenuController
