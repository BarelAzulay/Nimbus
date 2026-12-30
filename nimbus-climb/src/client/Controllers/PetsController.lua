-- PetsController (client, team balance, spec s.3): the Pets window. One big window with no tabs and the team's 3 slots always
-- in view; it replaces the Pets and Team tabs of MenuController's old Window_Inventory.
--
--   PetsController.Init()
--   PetsController.Open(args)     args = { Key = string | nil (select this pet), Pick = 1..3 | nil (open in pick mode on that
--                                 slot), Preset = 1..3 | nil (show that team), ReturnTo = table | nil (handed back on close),
--                                 Action = "Evolve" | nil (with Key: the floating card's EVOLVE! pill, the confirm on top) }
--   PetsController.Close(silent)  closes the window; silent = true when something else takes over: ReturnTo is dropped
--   PetsController.IsOpen() -> bool
--   PetsController.SetSort("Strongest" | "Rarest" | "Level"), PetsController.Sort() -> mode
--   PetsController.Layout() -> "PC" | "Phone"
--   PetsController.ReturnArgs()   Open args that bring this window back as it is when a panel waits behind it, else nil (an
--                                 Evolve's cinematic closes the window silently: CareController opens it again after it)
--   PetsController.Opened         Util.Signal, Fire() per opening
--   PetsController.Closed         Util.Signal, Fire(returnTo | nil). ReturnTo (where a close that is not silent goes back to):
--                                 { Window = "Ring", Start, Portal } -> ArenaController.OpenRing(Start, Portal), { Window = "Dungeon", Floor,
--                                 Portal } -> DungeonController.Open(Floor, Portal), { Window = "Arena", Tab } -> ArenaController.OpenArena(Tab),
--                                 { Window = "Loss" } -> LossScreen.Reopen()
-- MenuController.Open("Pets" | "Team" | "Inventory", args), OpenTeam(preset) and the Pets tile come here; an opening fires
-- MenuController.WindowOpened("Pets") (the tutorial's Equipped hook; the other windows close on it), MenuController.Close()
-- closes this one silently.
--
-- Screen: ScreenGui "NimbusPets" (DisplayOrder 19, just under NimbusMenu's 20: MenuController's side hint, the toast of a
-- refused action, shows over the window; IgnoreGuiInset = true), Frame "PetsWindow" (a CloudUI.Panel, kit-b U8: the Signboard
-- skin with the paw on its header; every block is a kit B block: flat face, wood edge, darker lip, no glow). Sizes in screen px: a
-- 1920x1080 screen 1260x900 centred, a phone 844x390 820x330 under Roblox's top bar, others between (K.RECT). The layout is
-- "Phone" when the window is under K.PHONE_W x K.SHORT design px: there the design is in screen px (scale 1, texts >= 15).
--   PC: Slot1..3 (Face, Tag FIGHTER | HELPER, PetName, Level, Power, Busy, Glow, Empty), TeamPower, TeamBreakdown, AutoFill, ClearTeam
--       ("Tap again to clear" for 3 s), PresetA..C (attribute Selected on the active team, Shown on the team shown), Undo (6 s
--       after AutoFill); a GridWell with SortButton, PickBanner + PickCancel and Grid (the ONLY ScrollingFrame) of Card_<key>
--       (Picture, Level, Element, Power, Number, Busy, Tier, Stars, Count, Name; kit-b U8: the rarity is the card's Lip, in the
--       rarity's colour, with attribute Rarity; Element is a CloudUI.ElementChip, its drawn icon); Detail: the selected pet (Name,
--       Meta, XpBar, Row_Income | Power | Health | Speed with Label + Value, Work, Perks, ActPut | ActFighter + ActRemove, ActFeed,
--       ActTrain, ActGarden, ActEvolve).
--   Phone: the slots in a column on the left (a row on top when the screen is portrait), the same controls on the top row, 104 x
--       160 cards with the pet's name under the picture (held-calls I10: two 14 px lines, never cut, H.cardName; a portrait
--       phone, C61: at least three columns from slot 1's left edge to the scroll bar on the kit's 6 px divider, <= 104 px), and the
--       Detail frame is the Sheet (renamed): over the grid, never over the slots, its actions at the bottom edge.
-- Picking: a tap on a slot = pick mode (banner + glow); a tap on a pet drops it in at once (BattleRequest "TeamSet", the slot shows
-- it with a pop and a heavy sound); a pet in another slot swaps; the slot's own pet ends pick mode on its details (Remove);
-- tap the slot again or Back (held-calls C37: the stone chip at the banner's left; the X only closes) to cancel. Every
-- write is a draft until a sync shows it: a "bad" Notify, or no sync in K.ANSWER s,
-- drops it AT ONCE with a toast and arms the same slot again (a pick that came from pick mode). A gardening pet asks first
-- (PetBits.askRecall, HomeAction "GardenRecall" stores the team in ONE request); a training pet is refused on the spot.
-- A hole ("") in a TeamSet keeps the others at their index: the server's kept rule lets a busy pet stay only in its slot.
-- Remotes used: BattleRequest ("TeamSet", "TeamSelect"), HomeAction ("GardenSet", "GardenRecall"), Notify (in).
-- (kit-b U8) One colour by role: green is the window's one main action (Put in team; Open Shop when there are no pets), gold
-- the selected thing (the active team, the selected card's face), red what removes (Remove, an armed Clear, the X), stone
-- everything else.
-- Plain Lua 5.1-compatible syntax only. All text goes through Theme roles; no asset ids.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7b) the power sword, the stars, the busy marks
local SignKit = require(Shared:WaitForChild("SignKit")) -- (render gate) the header's band in over a phone's title sign
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local NeonKit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit"))
local Bits = require(Client:WaitForChild("UI"):WaitForChild("PetBits"))
local State = require(Client:WaitForChild("State"))
local SoundFx = require(Client:WaitForChild("SoundFx"))

local PetCatalog = require(Shared:WaitForChild("PetCatalog"))
local BattleCatalog = require(Shared:WaitForChild("BattleCatalog"))

local PetsController = {}
PetsController.Opened = Util.Signal()
PetsController.Closed = Util.Signal()

local K = {
	DISPLAY_ORDER = 19,
	MARGIN = 12, -- screen px left and right of the window
	PORTRAIT_TOP = 52, -- (render gate) a portrait screen's window starts this far under the gui inset: the HUD's currency
	-- row (its 12 px edge + a 32 px strip) and an 8 px gap
	RECT = { H0 = 390, W0 = 820, Y0 = 330, H1 = 1080, W1 = 1260, Y1 = 900 }, -- window px at the two screen heights
	PHONE_W = 900, -- design px: narrower, or lower than SHORT, is the phone layout (the PC top row needs this much)
	SHORT = 560,
	PC_MIN_H = 600, -- a landscape screen this tall keeps the window under PC_MAX_W of its width
	PC_MAX_W = 0.76,
	POWER_28_W = 290, -- (render gate) Team power keeps its 28 px text from this width (a six-figure power fits), else 24
	BAND_REACH = 28, -- (render gate) design px the header's T1 band and its tails reach past the window's frame on PC
	-- (SignKit.HeaderBand.Over 10 + a 34 px title's tail 24 - 7 under the band)
	SLOTS = 3,
	PRESETS = 3,
	SEND_GAP = 0.45, -- seconds between two TeamSet / TeamSelect (the server's cooldowns are 0.4 / 0.3: a closer one is dropped)
	SEND_BURST = 4, -- the server's shared BattleRequest bucket (BattleService REQUEST_BURST / REFILL, 4 and 1/s; a miss gets no answer)
	SEND_REFILL = 0.9, -- per second, a little under the server's: a late send followed by a quick one still arrives inside it
	ANSWER = 2.5, -- seconds a write waits for the sync or a refusal
	UNDO_SECONDS = 6,
	CLEAR_SECONDS = 3,
	FIRE_GAP = 0.3, -- client-side spacing of the same HomeAction
	TICK = 1, -- seconds between two refreshes of the shown training time
	BUILD_BUDGET = 0.004, -- card viewports: the first of a frame always, more while the frame spent < this many seconds
	BUILD_MAX = 3,
	BACK_ACTION = "NimbusPetsBack", -- owns gamepad B while the window is open (it would also dash)
	BACK_GUARD = 0.35, -- (held-calls C37, review round 1) seconds the A / B / C chips ignore taps after Back ends pick mode
	SORTS = { "Strongest", "Rarest", "Level" },
	TOUCH = 44, -- screen px: the smallest tap target
	PHONE_CHIPS = { 96, 116, 88 }, -- Sort, Auto-fill, Clear on a landscape phone's top row; they share what the close button leaves
	PC_CARD = { 116, 170, 8 }, -- w, h, gap
	POWER_W = 240, -- design px Team power needs beside the button columns (a big number at 24 px); with less (a tablet) the top row stacks
	STACK_W = 446, -- design px of a stacked top row: Auto-fill + Clear + the three team buttons
	STACK_CLEAR_W = 100, -- ... Clear's (or Undo's) part of it
	WIDE_W = 1150, -- design px: from this window width the buttons and the detail take their full size
	-- (held-calls I10, the owner's pick A) a phone card is 30 px taller for its name row under the picture (was 104 x 130)
	PHONE_CARD = { 104, 160, 6 },
	NAME_TEXT = 14, -- (I10) px of a phone card's name: the screen floor, two lines in the 30 px row
	NAME_ROW = 30,
	PHONE_COL_MIN = 100, -- (C61 review round 1) a portrait grid adds a fourth (fifth ...) column while its cards stay this wide
	CARD_LIP = 6, -- (kit-b U8) px of a card's rarity lip
	PHONE_TITLE = { 140, 134, 42 }, -- a phone's title sign: portrait width, landscape width, height (LOOK-ui: room for the paw)
	PHONE_SLOT = 30, -- (LOOK-ui) the paw's gold square on a phone's title sign (18 px paw)
	CHIP = 26, -- px of a card's element / number / tier chips
	-- (Pitch 2 fix round B r1) the F0 A mock's busy band (finish_windows.busy_band): its word on a PC card (the mock's 16, under
	-- the card's 18), the lip along its foot, the gap between its mark and its word
	BUSY_TEXT = 16,
	BUSY_LIP = 3,
	BUSY_GAP = 4,
	TEAM_BUSY_TEXT = 18, -- (F0 review) the team's busy line under Team power; (C19 review) down to the 14 screen px floor to fit
}

-- (kit-b U8) the Signboard palette: brown ink on stone, the role tags on red / sky, the busy covers on violet / grass
local SIGN = Theme.Sign
local INK = SIGN.Text
local MUTED = SIGN.TextMuted
local GOLD = SIGN.Gold
local FIGHTER_COLOR = SIGN.Red
local HELPER_COLOR = SIGN.Sky
local GARDEN_COLOR = SIGN.Grass
local TRAIN_COLOR = SIGN.Violet
local TIER_COLORS = { Golden = Color3.fromRGB(246, 196, 64), Rainbow = Color3.fromRGB(226, 110, 214), Hybrid = Color3.fromRGB(150, 110, 232) }
local XP_COLOR = SIGN.Sky
-- id, name, the short name a one-line tile falls back to (LOOK-ui: "Battle powe13,213" ran into its number)
-- (playtest 2026-11-28 C20) Income is "Cash" (Theme.Currency.Cash.Name; was "Coins")
local ROWS = { { "Income", "Cash", "Cash" }, { "Power", "Battle power", "Power" }, { "Health", "Health", "Health" }, { "Speed", "Speed", "Speed" } }

-- typography (kit-b U7b: the sword, the stars and the busy / work marks are PixelIcons, ICON; the emoji went)
local G = {
	Bullet = "\194\183",
	Close = "\195\151",
}
local ICON = { Power = "sword", Star = "star", Training = "weight", Garden = "sprout", Evolve = "sparkle" }
-- (LOOK-ui, kitb-look1) the detail's stat tiles (icon, role colour: the pitch's .ci) and the actions' lead icons
-- (playtest 2026-11-28 C20) Income is Cash: the banknote (Theme.Currency.Cash.Icon); a gold coin read as Cloud Tokens
local ROW_LOOK = { Income = { Theme.Currency.Cash.Icon or "note", Theme.Sign.Gold }, Power = { "sword", Theme.Sign.Red }, Health = { "heart", Theme.Sign.Roof }, Speed = { "dash", Theme.Sign.Sky } }
local ACT_ICON = { ActPut = "plus", ActFeed = "apple", ActTrain = "bell", ActGarden = "sprout", ActEvolve = "sparkle", ActFighter = "sword" }

local frame, text, stroke = Bits.frame, Bits.text, Bits.stroke

local initialized = false
local LocalPlayer = nil
local U = { Slots = {}, Cards = {}, Rows = {} } -- widgets
local S = {
	Open = false,
	Built = false,
	Token = 0,
	Sort = "Strongest",
	Selected = nil,
	Pick = nil, -- the slot in pick mode
	View = nil, -- the team shown when it is not the active one (Open's Preset)
	SheetOpen = false,
	Mode = "PC", -- "PC" | "Phone"
	Portrait = false,
	Draft = nil, -- { Preset, Keys (dense, shown), Send (holes kept), Sent, Pick } the write waiting for its sync
	Active = nil, -- { Preset, Sent } the team change waiting for its sync
	LastSend = 0,
	LastSelect = 0,
	SendTokens = K.SEND_BURST,
	SendAt = 0,
	Scale = 1,
	Waiting = false,
	TouchOff = false,
	Ready = {}, -- key -> true once the card has its viewport
	Filling = false,
	Order = {},
	Power = {}, -- key -> UnitPower (this refresh)
	ClearArmed = 0, -- a token while Clear waits for its second tap
	UndoId = 0,
	Undo = nil, -- { Preset, Keys } what Undo sends
	ReturnTo = nil,
	LastFire = {},
	Warned = {},
}
local H = {}

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function warnOnce(key, err)
	if not S.Warned[key] then
		S.Warned[key] = true
		warn("[PetsController] " .. tostring(key) .. ": " .. tostring(err))
	end
end

local function safe(key, fn, ...)
	local ok, a, b = pcall(fn, ...)
	if not ok then
		warnOnce(key, a)
	end
	return ok, a, b
end

-- (Pitch 2 F0, the owner's pick A: one number style) the window's numbers (power, team power, health, speed, XP) read
-- in Theme.Short ("13.2K", "19.8K", "659"), as the HUD's balances do; the name is kept for its callers
local function commas(n)
	return Theme.Short(tonumber(n) or 0)
end

local function place(inst, x, y, w, h)
	inst.AnchorPoint = Vector2.new(0, 0)
	inst.Position = UDim2.fromOffset(x, y)
	inst.Size = UDim2.fromOffset(w, h)
end

function H.controller(name)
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

function H.hint(message, kind)
	local menu = H.controller("MenuController")
	if menu and type(menu.Hint) == "function" then
		safe("hint", menu.Hint, message, kind or "info")
	end
end

function H.inMatch()
	return LocalPlayer ~= nil and LocalPlayer:GetAttribute(Config.Attr.InMatch) == true
end

function H.remote(name)
	local ok, remote = pcall(Remotes.Get, name)
	return ok and remote or nil
end

function H.fireHome(key, action, arg)
	local now = os.clock()
	if S.LastFire[key] and now - S.LastFire[key] < K.FIRE_GAP then
		return false
	end
	local remote = H.remote("HomeAction")
	if not remote then
		return false
	end
	S.LastFire[key] = now
	return (pcall(function()
		remote:FireServer(action, arg)
	end))
end

----------------------------------------------------------------------
-- The team: what is shown = the draft while one waits, else the synced preset
----------------------------------------------------------------------
function H.teams()
	local ok, teams = pcall(State.Teams)
	if ok and type(teams) == "table" and type(teams.Presets) == "table" then
		return teams
	end
	return { Presets = { {}, {}, {} }, Active = 1, Slots = K.SLOTS }
end

function H.activePreset()
	if S.Active then
		return S.Active.Preset
	end
	local a = math.floor(tonumber(H.teams().Active) or 1)
	if a < 1 or a > K.PRESETS then
		a = 1
	end
	return a
end

function H.shownPreset()
	return S.View or H.activePreset()
end

function H.keys()
	local preset = H.shownPreset()
	if S.Draft and S.Draft.Preset == preset then
		return S.Draft.Keys
	end
	return H.teams().Presets[preset] or {}
end

local function sameList(a, b)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

-- the three slots with false for an empty one (edits keep the others at their index)
function H.slotList()
	local keys = H.keys()
	local list = {}
	for i = 1, K.SLOTS do
		list[i] = keys[i] or false
	end
	return list
end

function H.indexOf(key)
	for i, k in ipairs(H.keys()) do
		if k == key then
			return i
		end
	end
	return nil
end

function H.powerOf(key)
	local cached = S.Power[key]
	if cached then
		return cached
	end
	local def = Bits.defOfKey(key)
	local level = Bits.petLevel(key)
	local power = def and Bits.battlePower(key, def, level) or 0
	S.Power[key] = power or 0
	return S.Power[key]
end

-- the strongest free pets (busy pets excluded): Auto-fill best
function H.best(count)
	local rows = {}
	for _, key in ipairs(Bits.ownedKeys()) do
		if not Bits.busyOf(key) then
			rows[#rows + 1] = key
		end
	end
	table.sort(rows, function(a, b)
		local x, y = H.powerOf(a), H.powerOf(b)
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	local out = {}
	for i = 1, math.min(count, #rows) do
		out[i] = rows[i]
	end
	return out
end

function H.trainingText(key)
	local job = Bits.job(key)
	local name = Bits.displayName(key)
	if job then
		return name .. " is training (" .. Bits.jobLeft(job) .. " left)"
	end
	return name .. " is training"
end

----------------------------------------------------------------------
-- Writes: a draft shows at once; the sync confirms it, a refusal or silence drops it at once and says so
----------------------------------------------------------------------
function H.newDraft(preset, list, pickSlot)
	local last = 0
	for i = 1, K.SLOTS do
		if list[i] then
			last = i
		end
	end
	local dense, send = {}, {}
	for i = 1, last do
		send[i] = list[i] or ""
		if list[i] then
			dense[#dense + 1] = list[i]
		end
	end
	-- Before: the saved team this write replaces (a sync that changed it answered this write, whatever it now holds)
	local prior = S.Draft
	local before = H.teams().Presets[preset] or {}
	if prior and prior.Preset == preset then
		before = prior.Sent and prior.Keys or prior.Before
	end
	return { Preset = preset, Keys = dense, Send = send, Before = { unpack(before) }, Pick = pickSlot, Sent = false }
end

-- seconds until the server's request bucket lets one more through (the mirror of BattleService's takeToken)
function H.bucketWait()
	local now = os.clock()
	S.SendTokens = math.min(K.SEND_BURST, S.SendTokens + (now - S.SendAt) * K.SEND_REFILL)
	S.SendAt = now
	return S.SendTokens >= 1 and 0 or (1 - S.SendTokens) / K.SEND_REFILL
end

function H.armAnswer(draft)
	task.delay(K.ANSWER, function()
		if S.Draft == draft then
			H.dropDraft("Your team could not save. Try again!")
		end
	end)
end

function H.flushDraft()
	local draft = S.Draft
	if not draft or draft.Sent then
		return
	end
	local wait = math.max(K.SEND_GAP - (os.clock() - S.LastSend), H.bucketWait())
	if wait > 0 then
		if not S.Waiting then
			S.Waiting = true
			task.delay(wait, function()
				S.Waiting = false
				H.flushDraft()
			end)
		end
		return
	end
	S.LastSend = os.clock()
	S.SendTokens = S.SendTokens - 1
	draft.Sent = true
	local remote = H.remote("BattleRequest")
	if remote then
		safe("TeamSet", function()
			remote:FireServer("TeamSet", draft.Preset, draft.Send)
		end)
	end
	H.armAnswer(draft)
end

function H.write(list, pickSlot)
	S.Draft = H.newDraft(H.shownPreset(), list, pickSlot)
	H.flushDraft()
end

-- the write is gone: the slots show the saved team again at once; a pick is armed again on its slot
function H.dropDraft(message)
	local draft = S.Draft
	S.Draft = nil
	if draft and draft.Pick and S.Open then
		S.Pick = draft.Pick
	end
	if message then
		H.hint(message, "bad")
	end
	H.refresh()
end

function H.selectTeam(preset)
	S.Pick = nil
	S.View = nil
	S.Draft = nil
	if preset == math.floor(tonumber(H.teams().Active) or 1) and not S.Active then
		H.refresh()
		return
	end
	local want = { Preset = preset, Sent = false }
	S.Active = want
	H.flushSelect()
	H.refresh()
end

function H.flushSelect()
	local want = S.Active
	if not want or want.Sent then
		return
	end
	local wait = math.max(K.SEND_GAP - (os.clock() - S.LastSelect), H.bucketWait())
	if wait > 0 then
		task.delay(wait, H.flushSelect)
		return
	end
	S.LastSelect = os.clock()
	S.SendTokens = S.SendTokens - 1
	want.Sent = true
	local remote = H.remote("BattleRequest")
	if remote then
		safe("TeamSelect", function()
			remote:FireServer("TeamSelect", want.Preset)
		end)
	end
	task.delay(K.ANSWER, function()
		if S.Active == want then
			S.Active = nil
			H.hint("Your team could not change. Try again!", "bad")
			H.refresh()
		end
	end)
end

-- a "bad" Notify while a write waits: that was the server's answer
function H.onNotify(message, kind)
	if kind ~= "bad" or type(message) ~= "string" then
		return
	end
	local handled = false
	if S.Active and S.Active.Sent then
		S.Active = nil
		handled = true
	end
	if S.Draft and S.Draft.Sent then
		H.dropDraft(nil)
		handled = true
	end
	if handled then
		H.hint(message, "bad")
		H.refresh()
	end
end

-- a sync: the writes it confirms are done
function H.settle()
	local teams = H.teams()
	local draft = S.Draft
	if draft and draft.Sent then
		local saved = teams.Presets[draft.Preset] or {}
		if sameList(draft.Keys, saved) or not sameList(draft.Before, saved) then
			S.Draft = nil
		end
	end
	if S.Active and S.Active.Sent and S.Active.Preset == teams.Active then
		S.Active = nil
	end
end

----------------------------------------------------------------------
-- Picking
----------------------------------------------------------------------
function H.pop(slot)
	local item = U.Slots[slot]
	if item then
		item.Pop.Scale = 1.16
		Util.Tween(item.Pop, 0.26, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	local name = SoundFx.Id("Sfx", "SpinLand") and "SpinLand" or "Confirm"
	safe("snap", SoundFx.Play, name)
end

-- `slot` gets `key` (a swap when the pet sits in another slot). armed: the tap came from pick mode, so a refusal keeps it.
function H.placeKey(key, slot, armed)
	local list = H.slotList()
	local at = H.indexOf(key)
	if at == slot then
		-- the slot's own pet: its details offer Remove
		S.Pick = nil
		S.Selected = key
		S.SheetOpen = S.Mode == "Phone"
		H.refresh()
		return
	end
	local refusalSlot = armed and slot or nil
	if at then
		list[at] = list[slot]
		list[slot] = key
	else
		local busy = Bits.busyOf(key)
		if busy == "Training" then
			H.hint(H.trainingText(key), "bad")
			return
		end
		list[slot] = key
		if busy == "Garden" then
			-- ONE request takes it out and stores the team; No keeps everything as it is, pick mode armed
			local draft = H.newDraft(H.shownPreset(), list, refusalSlot)
			Bits.askRecall(U.Gui, key, { To = "Team", Preset = draft.Preset, Keys = draft.Send }, function()
				draft.Sent = true
				S.Draft = draft
				S.Pick = nil
				S.Selected = key
				S.SheetOpen = false
				H.armAnswer(draft)
				H.pop(slot)
				H.refresh()
			end, nil, function(action, arg)
				return H.fireHome("Recall", action, arg)
			end)
			return
		end
	end
	H.write(list, refusalSlot)
	S.Pick = nil
	S.Selected = key
	S.SheetOpen = false
	H.pop(slot)
	H.refresh()
end

function H.tapSlot(index)
	index = math.min(index, #H.keys() + 1)
	if S.Pick == index then
		S.Pick = nil
	else
		S.Pick = index
		S.Selected = H.keys()[index] or S.Selected
		S.SheetOpen = false
	end
	H.refresh()
end

function H.tapCard(key)
	if S.Pick then
		H.placeKey(key, S.Pick, true)
		return
	end
	S.Selected = key
	S.SheetOpen = S.Mode == "Phone"
	H.refresh()
end

function H.putInTeam()
	local key = S.Selected
	if not key or H.indexOf(key) then
		return
	end
	local count = #H.keys()
	if count >= K.SLOTS then
		S.Pick = 1
		S.SheetOpen = false
		H.refresh()
		return
	end
	H.placeKey(key, count + 1, false)
end

function H.makeFighter()
	local at = S.Selected and H.indexOf(S.Selected)
	if not at or at == 1 then
		return
	end
	local list = H.slotList()
	list[at], list[1] = list[1], list[at]
	H.write(list)
	S.SheetOpen = false
	H.pop(1)
	H.hint(Bits.displayName(S.Selected) .. " is your fighter now!", "good")
	H.refresh()
end

function H.removeSelected()
	local at = S.Selected and H.indexOf(S.Selected)
	if not at then
		return
	end
	local list = H.slotList()
	list[at] = false
	H.write(list)
	S.SheetOpen = false
	H.refresh()
end

function H.autoFill()
	local best = H.best(K.SLOTS)
	if #best == 0 then
		H.hint("You have no free pet to put in your team.", "bad")
		return
	end
	local preset = H.shownPreset()
	local previous = {}
	for i, key in ipairs(H.keys()) do
		previous[i] = key
	end
	S.Pick = nil
	H.write({ best[1] or false, best[2] or false, best[3] or false })
	H.hint("Team filled", "good")
	S.UndoId = S.UndoId + 1
	local mine = S.UndoId
	S.Undo = { Preset = preset, Keys = previous }
	task.delay(K.UNDO_SECONDS, function()
		if S.UndoId == mine then
			S.Undo = nil
			H.refreshTop()
		end
	end)
	H.refresh()
end

function H.undoFill()
	local undo = S.Undo
	if not undo then
		return
	end
	S.Undo = nil
	S.UndoId = S.UndoId + 1
	S.Draft = H.newDraft(undo.Preset, { undo.Keys[1] or false, undo.Keys[2] or false, undo.Keys[3] or false })
	H.flushDraft()
	H.refresh()
end

function H.clearTeam()
	if S.ClearArmed == 0 then
		S.ClearArmed = (S.ClearToken or 0) + 1
		S.ClearToken = S.ClearArmed
		local mine = S.ClearArmed
		task.delay(K.CLEAR_SECONDS, function()
			if S.ClearArmed == mine then
				S.ClearArmed = 0
				H.refreshTop()
			end
		end)
		H.refreshTop()
		return
	end
	S.ClearArmed = 0
	S.Pick = nil
	H.write({ false, false, false })
	H.refresh()
end

----------------------------------------------------------------------
-- Actions (today's behaviour and rules; a refusal says why at once)
----------------------------------------------------------------------
function H.careOpen(panelId)
	local key = S.Selected
	local care = H.controller("CareController")
	if not key then
		return
	end
	if not care then
		H.hint("Pet care is getting ready. Try again in a moment!", "info")
		return
	end
	if H.inMatch() then
		H.hint(panelId == "Feed" and "Pets eat at home, after the match." or "Pets are busy climbing during a match.", "info")
		return
	end
	if panelId == "Evolve" then
		safe("evolve confirm", care.ConfirmEvolve, key)
		return
	end
	-- the care window takes this one's place and comes back to it on the same pet, with what this one was given
	safe("care open", care.Open, panelId, { Key = key, ReturnTo = { Window = "Pets", Key = key, Preset = S.View, ReturnTo = S.ReturnTo } })
end

function H.doGarden()
	local key = S.Selected
	local def = key and Bits.defOfKey(key)
	if not def then
		return
	end
	if H.inMatch() then
		H.hint("Pets are busy climbing during a match.", "info")
		return
	end
	local home = Bits.homeData()
	local map = type(home.Garden) == "table" and home.Garden or {}
	local slots = Bits.catalogCall("GardenSlots", home) or 0
	local placed = Bits.slotsHolding(map, key)
	if #placed > 0 then
		H.fireHome("Garden", "GardenSet", { Slot = placed[#placed] })
		return
	end
	local job = Bits.job(key)
	if job then
		H.hint(Bits.displayName(key, def) .. " is training (" .. Bits.jobLeft(job) .. " left).", "info")
		return
	end
	if slots <= 0 then
		H.hint("Build the Pet Garden in Home first.", "info")
		return
	end
	local free = Bits.firstFreeSlot(map, slots)
	if not free then
		H.hint("Your Garden is full (" .. slots .. "/" .. slots .. "). Prestige for one more place!", "info")
		return
	end
	H.fireHome("Garden", "GardenSet", { Slot = free, Key = key })
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
function H.chipButton(name, label, style, callback)
	local button = CloudUI.Button({
		Name = name,
		Text = label,
		Style = style,
		Skin = "Sign",
		TextSize = 20,
		ZIndex = 2,
		Callback = function()
			safe(name, callback)
		end,
		Parent = U.Content,
	})
	button.TextWrapped = true
	button.TextTruncate = Enum.TextTruncate.None
	button.LineHeight = 0.92
	return button
end

function H.buildSlot(index)
	local item = { Index = index }
	local button = Util.Create("TextButton", {
		Name = "Slot" .. index,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 2,
		Parent = U.Content,
	})
	item.Button = button
	-- (kit-b U8) a raised stone tile; its lip takes the pet's rarity colour (refreshSlots)
	CloudUI.SignBlock(button, "Stone", { Face = SIGN.Tile })
	item.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = button })
	item.Face = frame(button, "Face", { ZIndex = 2 })
	-- (kit-b U6) FIGHTER / HELPER is a tag: the Tag role (Theme keeps it in capitals); U8: a flat band, red / sky
	item.Tag = text(button, "Tag", "HELPER", "Tag", 18, INK, { BackgroundTransparency = 0, BackgroundColor3 = HELPER_COLOR, ZIndex = 5 })
	item.Name = text(button, "PetName", "", "Heading", 18, INK, { TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	item.Level = text(button, "Level", "", "Heading", 18, MUTED, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	item.Power = text(button, "Power", "", "Heading", 18, INK, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
	PixelIcon.Lead(item.Power, ICON.Power) -- (kit-b U7b)
	-- (render gate) the busy cover is opaque over the slot's top (tag and face): a see-through one left the HELPER tag, the
	-- name, level and power as a second washed-out layer; the name and power below it stay readable (layoutSlot)
	item.Busy = text(button, "Busy", "", "Heading", 18, INK, {
		BackgroundTransparency = 0,
		BackgroundColor3 = TRAIN_COLOR,
		Size = UDim2.new(1, 0, 1, 0),
		Visible = false,
		ZIndex = 6,
	})
	H.busyFinish(item.Busy)
	item.Empty = text(button, "Empty", "Empty", "Heading", 20, MUTED, {
		Size = UDim2.new(1, -8, 1, 0),
		Position = UDim2.fromOffset(4, 0),
		TextWrapped = true,
		ZIndex = 4,
	})
	-- pick mode's ring: a square gold frame round the slot (a selection mark, not a glow)
	item.Glow = frame(button, "PickRing", { Position = UDim2.fromOffset(-3, -3), Size = UDim2.new(1, 6, 1, 6), Visible = false, ZIndex = 7 })
	stroke(item.Glow, GOLD, 4, 0).LineJoinMode = Enum.LineJoinMode.Miter
	button.Activated:Connect(function()
		safe("slot", H.tapSlot, index)
	end)
	U.Slots[index] = item
	return item
end

function H.buildCard(key)
	local item = { Key = key }
	local button = Util.Create("TextButton", {
		Name = "Card_" .. key,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		Parent = U.Grid,
	})
	item.Button = button
	-- (kit-b U8) the pitch's .pc: a stone tile with the rarity on its lip (refreshCards paints the lip, the selected face)
	CloudUI.SignBlock(button, "Stone", { Face = SIGN.Tile, LipPx = K.CARD_LIP, Pad = false })
	item.Picture = frame(button, "Picture", { BackgroundTransparency = 0, BackgroundColor3 = SIGN.PetWell, ZIndex = 2 })
	item.Name = text(button, "Name", "", "Body", 18, INK, { TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	item.Level = text(button, "Level", "", "Heading", 18, MUTED, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	item.Power = text(button, "Power", "", "Heading", 18, INK, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
	PixelIcon.Lead(item.Power, ICON.Power) -- (kit-b U7b)
	-- the team slot's number: a green square (the pitch's tick chip) with the dark green ink
	-- (render gate: over the busy cover, so a busy team pet still shows its slot)
	item.Number = text(button, "Number", "", "Button", 18, SIGN.OnGrass, { BackgroundTransparency = 0, BackgroundColor3 = SIGN.Grass, Visible = false, ZIndex = 8 })
	stroke(item.Number, SIGN.Wood, 2, 0).LineJoinMode = Enum.LineJoinMode.Miter
	item.Tier = frame(button, "Tier", { BackgroundTransparency = 0, BackgroundColor3 = GOLD, Visible = false, ZIndex = 5 })
	stroke(item.Tier, SIGN.Wood, 2, 0).LineJoinMode = Enum.LineJoinMode.Miter
	item.TierMark = text(item.Tier, "Mark", "", "Button", 18, INK, { Size = UDim2.new(1, 0, 1, 0), ZIndex = 6 })
	item.Stars = text(button, "Stars", "", "Title", 18, SIGN.GoldLip, { Visible = false, ZIndex = 5 })
	item.Count = text(button, "Count", "", "Heading", 18, INK, { TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 4 })
	-- (render gate) opaque over the picture's top, its own label only (layoutCard: the level under it stays readable)
	item.Busy = text(button, "Busy", "", "Heading", 18, INK, {
		BackgroundTransparency = 0,
		BackgroundColor3 = TRAIN_COLOR,
		TextWrapped = true,
		Visible = false,
		ZIndex = 7,
	})
	H.busyFinish(item.Busy)
	button.Activated:Connect(function()
		safe("card", H.tapCard, key)
	end)
	U.Cards[key] = item
	H.layoutCard(item)
	return item
end

function H.buildDetail()
	local d = {}
	U.D = d
	-- (kit-b U8) the pitch's .dp: a sunk stone well
	d.Frame = frame(U.Content, "Detail", { BackgroundTransparency = 0, BackgroundColor3 = SIGN.Well, Active = true, ZIndex = 20 })
	d.Stroke = stroke(d.Frame, SIGN.WellEdge, 2, 0)
	d.Stroke.LineJoinMode = Enum.LineJoinMode.Miter
	d.Hint = text(d.Frame, "Hint", "Pick a pet to see its details.", "Body", 19, MUTED, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, -40, 0, 60),
		TextWrapped = true,
		ZIndex = 21,
	})
	-- the square light well the pet stands in (the pitch's .dw; was a soft gold disc)
	d.Glow = frame(d.Frame, "PetWell", { BackgroundTransparency = 0, BackgroundColor3 = SIGN.PetWell, ZIndex = 21 })
	stroke(d.Glow, SIGN.WellEdge, 2, 0).LineJoinMode = Enum.LineJoinMode.Miter
	d.Picture = frame(d.Frame, "Picture", { ZIndex = 22 })
	d.Name = text(d.Frame, "Name", "", "Title", 30, INK, { TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 21 })
	-- (LOOK-ui, kitb-look1: the pitch's .di) the level line, then the rarity and the element as chips on one row (MetaRow:
	-- Meta "Lv 1 / 100" and its stars, a rarity tag in its colour, each element's CloudUI.ElementChip with its name)
	d.MetaRow = frame(d.Frame, "MetaRow", { ZIndex = 21 })
	d.MetaLayout = Util.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = d.MetaRow,
	})
	d.MetaLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		safe("metaOverflow", H.metaOverflow)
	end)
	d.Meta = text(d.MetaRow, "Meta", "", "Body", 19, MUTED, {
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(0, 80, 1, 0), -- (its width: the text and its stars, H.fitMeta)
		LayoutOrder = 1,
		ZIndex = 21,
	})
	-- (LOOK-ui, kitb-look1) the XP as a block bar (CloudUI.Bar Sign: ten sky blocks on the sky lip token), its numbers beside it
	d.Xp = CloudUI.Bar({ Name = "XpBar", Height = 26, TextSize = 18, Color = XP_COLOR, Skin = "Sign", LabelSide = "Right", Parent = d.Frame })
	d.Xp.Root.ZIndex = 21
	-- (LOOK-ui, kitb-look1: the pitch's .sv) each stat a tile: the tile face in its wood edge, an icon square in the stat's
	-- role colour with its pixel icon (coins gold, battle power red, health pink, speed sky), the name, the number. The
	-- square is sized from the icon's whole-px cells (PixelIcon.Chip), so the icon never hangs over it; H.placeRows lays the
	-- name over the number on PC (the pitch's two lines), beside it on a phone (H.fitRows keeps them apart)
	for _, row in ipairs(ROWS) do
		local look = ROW_LOOK[row[1]] or { "coin", SIGN.Gold }
		local holder = frame(d.Frame, "Row_" .. row[1], { ZIndex = 21, BackgroundTransparency = 0, BackgroundColor3 = SIGN.Tile })
		local edge = stroke(holder, SIGN.Wood, 2, 0)
		edge.Name = "SignEdge"
		edge.LineJoinMode = Enum.LineJoinMode.Miter
		SignKit.FinishBlock(holder, { Out = 2, Shadow = false }) -- (Pitch 2 F0) the light on its edge, the lit top band
		local chip = frame(holder, "Chip", { BackgroundTransparency = 0, BackgroundColor3 = look[2], ZIndex = 22 })
		local icon = PixelIcon.Chip(chip, look[1], 18, Theme.TextOn(look[2]))
		if icon then
			icon.ZIndex = 23
			for _, cell in ipairs(icon:GetChildren()) do
				cell.ZIndex = 23
			end
		end
		local label = text(holder, "Label", row[2], "Body", 18, MUTED, { TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 22 })
		local value = text(holder, "Value", "", "Heading", 19, INK, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 22 })
		local r = { Frame = holder, Label = label, Value = value, Chip = chip, Icon = icon, Name = row[2], Short = row[3] }
		U.Rows[row[1]] = r
		value:GetPropertyChangedSignal("Text"):Connect(function()
			H.fitRow(r)
		end)
	end
	-- (LOOK-ui, kitb-look1: the pitch's .sp) the pet's special on a Selected strip in its wood edge, the pixel star first
	d.Special = frame(d.Frame, "Special", { BackgroundTransparency = 0, BackgroundColor3 = SIGN.Selected, ZIndex = 21 })
	local specialEdge = stroke(d.Special, SIGN.Wood, 2, 0)
	specialEdge.Name = "SignEdge"
	specialEdge.LineJoinMode = Enum.LineJoinMode.Miter
	SignKit.FinishBlock(d.Special, { Out = 2, Shadow = false }) -- (Pitch 2 F0) the light on its edge, the lit top band
	d.SpecialText = text(d.Special, "SpecialText", "", "Heading", 18, INK, {
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 22,
	})
	d.Work = text(d.Frame, "Work", "", "Heading", 18, INK, {
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 21,
	})
	d.Perks = text(d.Frame, "Perks", "", "Body", 18, INK, {
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 21,
	})
	local function action(name, label, style, callback)
		local button = CloudUI.Button({
			Name = name,
			Text = label,
			Style = style,
			Skin = "Sign",
			TextSize = 22,
			ZIndex = 23,
			Callback = function()
				safe(name, callback)
			end,
			Parent = d.Frame,
		})
		button.TextWrapped = true
		button.TextTruncate = Enum.TextTruncate.None
		button.LineHeight = 0.92
		d[name] = button
		return button
	end
	-- (kit-b U8) one colour by role: Put in team is the green one, Remove the red one, the rest stone. (LOOK-ui, kitb-look1:
	-- red is the close block's alone) Remove is a stone plank with red ink
	action("ActPut", "Put in team", "Green", H.putInTeam)
	action("ActFighter", "Make fighter", "Gray", H.makeFighter)
	action("ActRemove", "Remove", "Gray", H.removeSelected)
	d.ActRemove:SetAttribute("Ink", SIGN.RedLip)
	action("ActFeed", "Feed", "Gray", function()
		H.careOpen("Feed")
	end)
	action("ActTrain", "Train", "Gray", function()
		H.careOpen("Train")
	end)
	action("ActGarden", "Garden", "Gray", H.doGarden)
	action("ActEvolve", "Evolve", "Gray", function()
		H.careOpen("Evolve")
	end)
	d.Close = CloudUI.Button({
		Name = "SheetClose",
		Text = "",
		Style = "Red",
		Skin = "Sign",
		TextSize = 22,
		ZIndex = 23,
		Callback = function()
			S.SheetOpen = false
			H.refresh()
		end,
		Parent = d.Frame,
	})
	NeonKit.CloseMark(d.Close, { Square = true, Ink = SIGN.RedLip, Color = INK }) -- slop audit 2026-11-12: a drawn X (no "X" letter, no glyph)
	NeonKit.CloseBlock(d.Close) -- (LOOK-ui, kitb-look1) the windows' one close block
end

function H.build()
	if S.Built then
		return
	end
	S.Built = true
	U.Holder = frame(U.Gui, "Window_Pets", { Visible = false, ZIndex = 3 })
	U.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = U.Holder })
	U.Panel = CloudUI.Panel({
		Name = "PetsWindow",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Title = "Pets",
		Closable = true,
		Skin = "Signboard", -- (kit-b U8) the pitch's Pets window: roof, navy header with the paw, wood frame, stone body
		Icon = "paw",
		OnClose = function()
			PetsController.Close()
		end,
		Parent = U.Holder,
	})
	U.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = U.Panel.Root })
	U.Content = U.Panel.Content
	U.Content.BackgroundTransparency = 1
	for i = 1, K.SLOTS do
		H.buildSlot(i)
	end
	U.TeamPower = text(U.Content, "TeamPower", "", "Heading", 28, INK, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 })
	U.Breakdown = text(U.Content, "TeamBreakdown", "", "Body", 18, MUTED, {
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 2,
	})
	U.AutoFill = H.chipButton("AutoFill", "Auto-fill best", "Gray", H.autoFill)
	U.Clear = H.chipButton("ClearTeam", "Clear", "Gray", H.clearTeam)
	U.Undo = H.chipButton("Undo", "Undo", "Gray", H.undoFill)
	U.Undo.Visible = false
	U.Undo.ZIndex = 3
	U.Presets = {}
	for i = 1, K.PRESETS do
		local letter = string.sub("ABC", i, i)
		U.Presets[i] = H.chipButton("Preset" .. letter, letter, "Gray", function()
			-- (held-calls C37, review round 1) on a landscape phone Back sits over A and B: a quick second tap that lands on
			-- a chip pick mode just uncovered is the same tap again, not a team change (no TeamSelect, no confirm)
			if S.BackAt and os.clock() - S.BackAt < K.BACK_GUARD then
				return
			end
			H.selectTeam(i)
		end)
	end
	-- (kit-b U8) the cards sit in a sunk stone well (the pitch's .wl)
	U.Well = frame(U.Content, "GridWell", { BackgroundTransparency = 0, BackgroundColor3 = SIGN.Well, ZIndex = 2 })
	U.WellStroke = stroke(U.Well, SIGN.WellEdge, 2, 0)
	U.WellStroke.LineJoinMode = Enum.LineJoinMode.Miter
	U.Grid = CloudUI.Grid(U.Well, UDim2.fromOffset(116, 170), UDim2.fromOffset(8, 8))
	U.Grid.Name = "Grid"
	U.Grid.ZIndex = 3
	U.GridLayout = U.Grid:FindFirstChild("Layout")
	U.GridPad = U.Grid:FindFirstChildWhichIsA("UIPadding")
	U.Sort = H.chipButton("SortButton", "Strongest", "Gray", function()
		for i, mode in ipairs(K.SORTS) do
			if mode == S.Sort then
				PetsController.SetSort(K.SORTS[i % #K.SORTS + 1])
				return
			end
		end
	end)
	-- (playtest 2026-11-28 C36) the sort chip shows one word: it never wraps (it broke 'Stronges / t' at 640x360)
	U.Sort.TextWrapped = false
	U.Sort.TextTruncate = Enum.TextTruncate.AtEnd
	-- (Pitch 2 F0 A, look review of finish pass A, major 4) the sort row's pet count on its right, the team's busy helpers
	-- ("2 helpers in the garden") under a dotted rule below the breakdown, and the grid's empty slots (H.fillEmpty)
	U.PetCount = text(U.Content, "PetCount", "", "Heading", 20, MUTED, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Visible = false })
	U.TeamRule = SignKit.Rule(U.Content, { Name = "TeamRule", ZIndex = 2, Visible = false })
	U.TeamBusy = text(U.Content, "TeamBusy", "", "Body", K.TEAM_BUSY_TEXT, MUTED, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2, Visible = false })
	U.Empties = {}
	-- pick mode's banner: a small navy sign with the gold words
	U.Banner = text(U.Content, "PickBanner", "", "Heading", 20, GOLD, {
		BackgroundTransparency = 0,
		BackgroundColor3 = SIGN.Navy,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 9,
	})
	stroke(U.Banner, SIGN.Wood, 3, 0).LineJoinMode = Enum.LineJoinMode.Miter
	-- (held-calls C37, the owner's pick C: a small red X sat 4 px from the window's red X on a phone, and a wrong tap closed
	-- the window) the cancel is a stone "Back" chip with the left arrow at the banner's LEFT end (H.layout leads it): the
	-- window's close X stands alone in its corner. A tap leaves pick mode only
	U.PickCancel = H.chipButton("PickCancel", "Back", "Gray", function()
		S.Pick = nil
		S.BackAt = os.clock() -- (review round 1) the team chips it uncovers ignore the next K.BACK_GUARD s (H.build)
		H.refresh()
	end)
	U.PickCancel.Visible = false
	U.PickCancel.ZIndex = 10
	U.Empty = frame(U.Well, "Empty", { Size = UDim2.new(1, 0, 1, 0), Visible = false, ZIndex = 5 })
	U.EmptyTitle = text(U.Empty, "Title", "No pets yet!", "Title", 26, INK, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -34),
		Size = UDim2.new(1, -24, 0, 34),
		ZIndex = 6,
	})
	Theme.StyleTitle(U.EmptyTitle, "Section") -- (kit-b U8) the one title treatment, as the Index's empty Fusions card
	U.EmptyBody = text(U.Empty, "Body", "", "Body", 18, MUTED, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -8),
		Size = UDim2.new(1, -24, 0, 44),
		TextWrapped = true,
		ZIndex = 6,
	})
	U.EmptyButton = CloudUI.Button({
		Name = "OpenShop",
		Text = "Open Shop",
		Style = "Green", -- (kit-b U8) the empty window's one main action
		Skin = "Sign",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 20),
		Size = UDim2.fromOffset(200, 48),
		TextSize = 20,
		ZIndex = 7,
		Callback = function()
			local menu = H.controller("MenuController")
			if menu then
				-- lobby shop 16.3 (Task 23): the Shop's Eggs tab (a bare open would show the session's last tab)
				safe("shop", menu.Open, "Shop", { Tab = "Eggs" })
			end
		end,
		Parent = U.Empty,
	})
	H.buildDetail()
	local mouseLock = Client:FindFirstChild("MouseLock")
	if mouseLock then
		local ok, mod = pcall(require, mouseLock)
		if ok and type(mod) == "table" and type(mod.WatchVisible) == "function" then
			safe("mouse lock", mod.WatchVisible, "Dock:" .. U.Holder.Name, U.Holder)
		end
	end
end

----------------------------------------------------------------------
-- Layout
----------------------------------------------------------------------
function H.viewport()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize
	if vp and vp.X > 2 and vp.Y > 2 then
		return vp.X, vp.Y
	end
	return 1280, 720
end

function H.rect()
	local w, h = H.viewport()
	local inset = 58
	pcall(function()
		inset = GuiService:GetGuiInset().Y
	end)
	local R = K.RECT
	local t = math.max(0, math.min(1, (h - R.H0) / (R.H1 - R.H0)))
	local factor = Theme.ScreenFactor(h)
	local big = math.max(1, factor)
	local pxW = math.min((R.W0 + (R.W1 - R.W0) * t) * big, w - 2 * K.MARGIN)
	-- (render gate) the header band's tails reach BAND_REACH past the frame: room for them on both sides of the screen
	local reach = K.BAND_REACH * factor
	local band = (w - pxW) / 2 >= reach + K.MARGIN
	if w > h and h >= K.PC_MIN_H then
		-- the menu tiles and the currency pills stay free (render gate: of the band's tails too, while the window keeps its
		-- full-size PC layout that way; a narrower screen keeps the window's width and the band stays inside)
		local cap = w * K.PC_MAX_W
		if pxW > cap - 2 * reach and (cap - 2 * reach) / factor < K.WIDE_W then
			pxW = math.min(pxW, cap)
			band = false
		else
			pxW = math.min(pxW, cap - 2 * reach)
		end
	end
	-- (render gate) a portrait screen keeps the HUD's currency row (under the gui inset) free, with a gap under it
	local top = w < h and K.PORTRAIT_TOP or 0
	local pxH = math.min((R.Y0 + (R.Y1 - R.Y0) * t) * big, h - inset - top - 2)
	local phone = pxW / factor < K.PHONE_W or pxH / factor < K.SHORT
	local scale = phone and 1 or factor
	return {
		x = math.floor((w - pxW) / 2 + 0.5),
		y = math.floor(math.max(inset + (h - inset - pxH) / 2, inset + top) + 0.5),
		w = pxW,
		h = pxH,
		scale = scale,
		mode = phone and "Phone" or "PC",
		portrait = pxH > pxW,
		band = band and not phone, -- the header's band out over the frame with its tails (SignKit.HeaderOverhang)
	}
end

-- the label's top inset (its UIPadding, shared with PixelIcon's lead inset, which insets the mark with the text)
function H.padTop(label, px)
	local pad = label:FindFirstChildOfClass("UIPadding") or Util.Create("UIPadding", { Parent = label })
	pad.PaddingTop = UDim.new(0, px)
end

function H.layoutCard(item)
	local phone = S.Mode == "Phone"
	local w, h = (phone and K.PHONE_CARD or K.PC_CARD)[1], (phone and K.PHONE_CARD or K.PC_CARD)[2]
	if phone then
		w = S.CardW or w -- (held-calls C61) a portrait phone's cards take their width from the grid (H.layoutPhone)
	end
	local fs = phone and 15 or 18
	for _, label in ipairs({ item.Level, item.Power, item.Name, item.Count, item.Busy, item.Number, item.Stars }) do
		label.TextSize = fs
	end
	-- (kit-b U8) the pet stands in its light well inside the edge; the element chip on its top-left, the team number top-right
	if phone then
		-- (held-calls I10, the owner's pick A) the name under the picture: a 30 px row of up to two 14 px lines, wrapped at a
		-- space and never cut (H.cardName picks a form that fits); the level and the power move down under it
		place(item.Picture, 4, 4, w - 8, 78)
		place(item.Name, 4, 84, w - 8, K.NAME_ROW)
		item.Name.TextSize = K.NAME_TEXT
		item.Name.Visible = true
		place(item.Level, 6, 84 + K.NAME_ROW, 44, 22)
		place(item.Power, 4, 104 + K.NAME_ROW, w - 10, 20)
	else
		place(item.Picture, 4, 4, w - 8, 92)
		place(item.Level, 8, 72, 52, 24)
		place(item.Name, 4, 98, w - 8, 40)
		place(item.Power, 4, 140, w - 10, 22)
		item.Name.Visible = true
	end
	item.TierMark.TextSize = fs
	if item.Element then
		item.Element.Position = UDim2.fromOffset(7, 7) -- (LOOK-ui) it sizes itself from its icon's whole-px cells
	end
	place(item.Number, w - 7 - K.CHIP, 7, K.CHIP, K.CHIP)
	place(item.Tier, w - 7 - K.CHIP, 11 + K.CHIP, K.CHIP, K.CHIP)
	-- (held-calls C61: the pick's own risk; review round 1) on a phone card the two drawn stars (38 px: two 18 px icons a
	-- 2 px cell apart) are centred between the element chip (its 22 px whole-px square, PixelIcon.BoxPx) and the team
	-- number (26 px), not on the card: centred on the card they ran 3 px into the number at 360x640's 98 px card and under
	-- its 2 px wood edge on a 104 px one. Now 1 px into each chip's box at 98 px, 2 px clear of both boxes at 104 px
	local starsX = w / 2 - 18
	if phone then
		starsX = math.floor((7 + PixelIcon.BoxPx(18, 2, 1) + w - 7 - K.CHIP) / 2 - 18)
	end
	place(item.Stars, starsX, 4, 36, 22)
	place(item.Count, w - 44, phone and 60 or 72, 40, 22)
	-- (Pitch 2 fix round B, the F0 A mock: the opaque cover hid the portrait) a slim activity strip across the picture just
	-- under the chips row, its mark before the word: the pet stays visible round it, the level and the count below it.
	-- (fix round B r1, look review major: "fitted, not finished", the word edge to edge and its mark 1 px out past the strip)
	-- as the mock's band: across the card's whole face, the word its small tag (K.BUSY_TEXT on PC, the phone card's own size
	-- there), its lit top and lip (H.busyFinish)
	place(item.Busy, 0, 7 + K.CHIP + 3, w, phone and 24 or 28)
	-- (playtest 2026-11-28 C53) never under the 14 px floor on screen: 16 design px drew 12.8 px under the 0.8 window
	item.Busy.TextSize = phone and fs or math.max(K.BUSY_TEXT, math.ceil(14 / math.max(S.Scale or 1, 0.01)))
	if item.Busy.Text == "Gardening" or item.Busy.Text == "Garden" then
		item.Busy.Text = H.gardenWord(item)
	end
	H.padTop(item.Busy, 0)
	item.Busy.TextWrapped = false
	if item.Key then
		item.Name.Text = H.cardName(item) -- (I10) the form that fits this card's width
	end
end

-- (held-calls I10, design review finding 13) the lines `text` takes when wrapped at its spaces into `width` px at `size`
-- in the card name's face (Theme.Measure: Body widens the Builder Sans widths to Nunito's, never short); math.huge when one
-- word alone is wider than a line (Roblox would break it mid-word)
function H.nameLines(text, size, width)
	local function wide(s)
		local ok, v = pcall(Theme.Measure, s, "Body", size)
		return (ok and typeof(v) == "Vector2" and v.X > 0) and v.X or #s * size * 0.6
	end
	local lines, cur = 0, nil
	for word in tostring(text):gmatch("%S+") do
		if wide(word) > width then
			return math.huge
		end
		if cur and wide(cur .. " " .. word) <= width then
			cur = cur .. " " .. word
		else
			lines = lines + (cur and 1 or 0)
			cur = word
		end
	end
	return lines + (cur and 1 or 0)
end

-- (held-calls I10 + design review finding 13) a grid card's name. PC: the pet's display name (as before). A phone card: the
-- whole name on its two lines, never cut: a Golden / Rainbow copy of a catalog pet shows its pet's name ("Starlight
-- Unicorn": "Golden Starlight Unicorn" needs three lines; the card's G / R tier chip and its finish say the tier), a
-- hybrid its own name (its tier word kept: the chip says H only); a name that still needs a third line falls back to its
-- first words' initials ("S. Unicorn"), the last word whole
-- (held-calls I1) a key's display name and its base name: a Golden / Rainbow copy of a catalog pet its pet's name
-- ("Starlight Unicorn"; the tier word dropped), a hybrid and a Normal pet their own name. The phone card (H.cardName) and
-- the egg reveal's compare line (EggStage, through PetsController.BaseName) share it. -> name, base
function H.baseName(key)
	local def = Bits.defOfKey(key)
	local name = Bits.displayName(key, def)
	if not def then
		return name, name
	end
	local base = name
	local tier = Bits.tierOf(key, def)
	if (tier == "Golden" or tier == "Rainbow") and not Bits.isHybrid(key, def) then
		local cat = type(def.CatalogDef) == "table" and def.CatalogDef.Name or nil
		base = type(cat) == "string" and cat or (tostring(name):gsub("^" .. tier .. "%s+", ""))
	end
	return name, base
end

function H.cardName(item)
	local key = item.Key
	local def = Bits.defOfKey(key)
	local name = Bits.displayName(key, def)
	if S.Mode ~= "Phone" or not def then
		return name
	end
	local _, base = H.baseName(key)
	name = base
	local width, size = item.Name.Size.X.Offset, item.Name.TextSize
	local rows = math.max(1, math.floor(item.Name.Size.Y.Offset / math.max(1, size)))
	if width <= 0 or H.nameLines(name, size, width) <= rows then
		return name
	end
	local words = {}
	for word in tostring(name):gmatch("%S+") do
		words[#words + 1] = word
	end
	for keep = #words - 1, 1, -1 do
		local out = {}
		for i = 1, #words - keep do
			out[i] = words[i]:sub(1, 1) .. "."
		end
		for i = #words - keep + 1, #words do
			out[#out + 1] = words[i]
		end
		local short = table.concat(out, " ")
		if H.nameLines(short, size, width) <= rows then
			return short
		end
	end
	return name
end

-- (playtest 2026-11-28 C53) a grid card's garden word: "Gardening", or "Garden" on a PC card whose word went up to the
-- 14 px screen floor (a window under 1.0): the mark and "Gardening" at 18 design px filled the strip edge to edge
function H.gardenWord(item)
	return (S.Mode ~= "Phone" and item.Busy.TextSize > K.BUSY_TEXT) and "Garden" or "Gardening"
end

-- (Pitch 2 fix round B; was LOOK-ui kitb-look1's corner mark over the opaque cover) the card's busy mark is a slim strip now (layoutCard): the mark leads the word on its line, as on
-- the team slot's strip (PixelIcon.Mark); a corner mark left by an older layout goes
function H.busyMark(item, name)
	local busy = item.Busy
	local corner = busy:FindFirstChild("Icon")
	if corner then
		corner:Destroy()
	end
	PixelIcon.Mark(busy, name, { Gap = K.BUSY_GAP })
end

-- (Pitch 2 fix round B r1, look review major: the strip read "fitted, not finished" against F0_pets_optA) the mock's busy
-- band finish (finish_windows.busy_band) on a slot's or a card's strip: its face lit along the top (SignKit.Shine follows
-- the face), a lip of the face's own lip colour along its foot on whole screen px (the word and its mark sit above it),
-- and the ink of the face: the grass ink on the Gardening band, the brown ink on the violet Training band
function H.busyFinish(label)
	local pad = label:FindFirstChildOfClass("UIPadding") or Util.Create("UIPadding", { Parent = label })
	pad.PaddingBottom = UDim.new(0, K.BUSY_LIP)
	local lip = Util.Create("Frame", {
		Name = "Lip",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.new(1, 0, 0, K.BUSY_LIP),
		ZIndex = label.ZIndex,
		Parent = label,
	})
	local function paint()
		local face, grass = label.BackgroundColor3, SIGN.Grass
		lip.BackgroundColor3 = Theme.SignLipOf(face)
		local onGrass = math.abs(face.R - grass.R) < 0.004 and math.abs(face.G - grass.G) < 0.004 and math.abs(face.B - grass.B) < 0.004
		label.TextColor3 = onGrass and SIGN.OnGrass or INK
	end
	paint()
	label:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	CloudUI.SyncLip(label) -- the lip reaches back out by the label's padding (the mark's inset), now and on every change
	SignKit.Whole(lip, function(sc)
		lip.Size = UDim2.new(1, lip.Size.X.Offset, 0, SignKit.Px(K.BUSY_LIP, sc))
	end)
	SignKit.Shine(label)
end

-- the slot's parts: a square on PC, a short wide card on a phone
function H.layoutSlot(item, w, h)
	local phone = S.Mode == "Phone"
	local fs = phone and 15 or 18
	for _, label in ipairs({ item.Tag, item.Name, item.Level, item.Power, item.Busy }) do
		label.TextSize = fs
	end
	item.Empty.TextSize = phone and 16 or 20
	if phone then
		place(item.Tag, 4, 4, 70, 22)
		place(item.Face, w - 58, 2, 56, math.min(56, h - 26))
		place(item.Level, 8, 28, 52, 22)
		place(item.Power, 6, h - 24, w - 12, 22)
		item.Name.Visible = false
	else
		place(item.Tag, 6, 6, 92, 26)
		place(item.Face, 14, 26, w - 28, h - 26 - 54)
		place(item.Name, 6, h - 54, w - 12, 24)
		place(item.Level, 8, h - 30, 50, 26)
		place(item.Power, 50, h - 30, w - 58, 26)
		item.Name.Visible = true
	end
	-- (Pitch 2 fix round B, the F0 A mock: the opaque cover hid the pet) the activity strip takes the FIGHTER / HELPER tag's
	-- row, the pet's face stays in view under it; the level, the power (and the name on PC) stay clear. On a phone the
	-- strip runs the slot's width ("Gardening" and its mark do not fit beside the face) and the face steps down under it
	-- while the pet is busy (H.placeSlotFace)
	-- (fix round B r1, look review major: "Gardening" ended on the strip's end on the 390x844 slots) the mock's band runs
	-- the slot's whole face along its top (finish_windows.busy_band), down over the whole FIGHTER / HELPER tag it stands for
	if phone then
		place(item.Busy, 0, 0, w, 26)
	else
		place(item.Busy, 0, 0, w, 32)
	end
	item.SlotW, item.SlotH = w, h
	H.placeSlotFace(item)
end

-- the phone slot's face: under the tag row (top right). (fix round B r1, look review minor: on the 390x844 slot the FIGHTER
-- tag lay over the portrait circle) the row always holds the FIGHTER / HELPER tag or the busy strip, so the face always
-- steps down under it (refreshSlots still calls this on a busy change)
function H.placeSlotFace(item)
	if S.Mode ~= "Phone" or not item.SlotW then
		return
	end
	local w, h = item.SlotW, item.SlotH
	place(item.Face, w - 58, 28, 56, math.max(24, math.min(56, h - 28 - 26)))
end

-- design px of a tap target: the PC layout runs under a UIScale, 0.8 on a small screen or a tablet
function H.touchSize()
	return math.max(K.TOUCH, math.ceil(K.TOUCH / S.Scale))
end

-- the four rows in two columns. On PC the right column is the wider one under the full detail's width: 'Battle power' is the long
-- label there and a pet's power the long number.
-- (LOOK-ui) the stat tiles two by two, ROW_VGAP between the lines; each tile's icon square, name and number inside it
local ROW_VGAP = 6
-- (LOOK-ui, kitb-look1: the blocker "Battle powe13,213") a PC tile is the pitch's .sv: two lines, the name small and muted
-- on top, the number under it in the Heading face (45 design px: whole px under the 0.8 Fit). A phone tile keeps one
-- line, its name fitted beside the number (H.fitRows)
local ROW2_H = 45
local ROW1_H = 30 -- (playtest 2026-11-28 C15) a short PC panel's one-line tile (its 22 px icon square and 18 px name)
function H.placeRows(x, y, totalW, rowH, gap, phone)
	-- (two lines: both columns the same width, the long name no longer shares its line with the number)
	local leftW = math.floor((totalW - gap) / 2)
	local rightW = leftW
	local two = not phone
	local s = S.Scale or 1
	local chipW = PixelIcon.BoxPx(18, 2, s) -- the icon square from its whole-px cells (PixelIcon.Chip sizes it the same)
	for i, row in ipairs(ROWS) do
		local right, line = (i - 1) % 2 == 1, math.floor((i - 1) / 2)
		local r = U.Rows[row[1]]
		local tileW = right and rightW or leftW
		place(r.Frame, right and x + leftW + gap or x, y + line * (rowH + ROW_VGAP), tileW, rowH)
		local chipY = Theme.Px(math.max(0, (rowH - chipW) / 2), s)
		r.Chip.Position = UDim2.fromOffset(Theme.Px(4, s), math.floor(chipY * s + 1e-6) / s)
		local textX = Theme.Px(4, s) + chipW + Theme.Px(8, s)
		r.TileW, r.TextX, r.Two = tileW, textX, two
		if two then
			r.Label.Text = r.Name
			r.Label.TextYAlignment = Enum.TextYAlignment.Top
			r.Value.TextXAlignment = Enum.TextXAlignment.Left
			r.Value.TextYAlignment = Enum.TextYAlignment.Top
			place(r.Label, textX, Theme.Px(3, s), tileW - textX - 6, 18)
			place(r.Value, textX, Theme.Px(21, s), tileW - textX - 6, 22)
		else
			r.Label.TextYAlignment = Enum.TextYAlignment.Center
			r.Value.TextXAlignment = Enum.TextXAlignment.Right
			r.Value.TextYAlignment = Enum.TextYAlignment.Center
			place(r.Value, 0, 0, tileW - 6, rowH)
		end
	end
	H.fitRows()
end

-- (LOOK-ui, kitb-look1) a one-line tile's name stops 6 px before its number (measured): the full name while it fits,
-- else the short one ("Power"), else truncated. Run after the numbers change (H.refreshDetail)
function H.fitRow(r)
	if not (r.TileW and not r.Two) then
		return
	end
	local ok, m = pcall(Theme.MeasureLabel, r.Value)
	local valueW = math.ceil((ok and typeof(m) == "Vector2" and m.X > 0) and m.X or #r.Value.Text * r.Value.TextSize * 0.6)
	local room = r.TileW - 6 - valueW - 6 - r.TextX
	local name = r.Name
	local okN, n = pcall(Theme.Measure, name, "Body", r.Label.TextSize)
	if okN and typeof(n) == "Vector2" and n.X > room and r.Short then
		name = r.Short
	end
	r.Label.Text = name
	place(r.Label, r.TextX, 0, math.max(0, room), r.Frame.Size.Y.Offset)
end

function H.fitRows()
	for _, r in pairs(U.Rows) do
		H.fitRow(r)
	end
end

function H.layoutDetail(w, h)
	local d = U.D
	d.LayoutW, d.LayoutH = w, h -- (merge) refreshDetail lays it out again for a pet whose perks need the room
	local phone = S.Mode == "Phone"
	local narrow = w < 420
	local pad = phone and 10 or 14
	local fs = phone and 15 or 18
	d.Name.TextSize = phone and 22 or 30
	d.Meta.TextSize = fs
	H.fitMeta()
	d.SpecialText.TextSize = phone and 15 or 18
	d.Work.TextSize = fs
	d.Perks.TextSize = fs
	for _, row in pairs(U.Rows) do
		row.Label.TextSize = fs
		row.Value.TextSize = phone and 15 or 19
	end
	d.Xp.Root.Parent = d.Frame
	-- (playtest 2026-11-28 C15) a panel that cannot grow (a phone's sheet, the short PC panel) steps down until the pet's
	-- Special has its line (H.fitLead picks the step): 1 = a phone's planks at the touch size (44), a short PC panel's
	-- tiles on one line with the Special's room kept over its planks; 2 = a landscape phone's tiles 24 px tall
	local squeeze = d.Squeeze or 0
	local buttonH = phone and 48 or math.max(h < 560 and 52 or 58, H.touchSize())
	if phone and squeeze >= 1 then
		buttonH = math.min(buttonH, H.touchSize())
	end
	local gap = phone and 6 or 8
	local bottomY = h - pad - buttonH
	d.ButtonH, d.Gap, d.BottomY, d.CareY = buttonH, gap, bottomY, bottomY - gap - buttonH
	local textW = w - 2 * pad
	local y
	if phone or h < 560 then
		-- the pet beside its name
		-- (playtest 2026-11-28 C15 review, round 3) a narrow sheet's last step (360x640) takes an 80 px picture, so its tiles
		-- move up under the XP bar (the wide sheet's 6 px) and a pet with two plank rows keeps its Special's strip
		local pic = phone and (narrow and ((squeeze >= 2) and 80 or 96) or 120) or 96
		place(d.Glow, pad + 4, 12, pic - 8, pic - 8)
		place(d.Picture, pad, 8, pic, pic)
		local x = pad + pic + 8
		local nameW = w - x - pad - (phone and 50 or 0)
		place(d.Name, x, 6, nameW, phone and 28 or 34)
		place(d.MetaRow, x, phone and 35 or 41, w - x - pad - (phone and narrow and 50 or 0), phone and 24 or 28)
		H.fitMetaRow()
		-- (LOOK-ui) a whole 6 px between the chips' row and the XP bar (it sat 0 to 1 px under them)
		place(d.Xp.Root, x, phone and 65 or 75, w - x - pad, 24)
		y = phone and 95 or 108
		if narrow then
			y = math.max(y, pic + 14)
		end
		local rowX = (narrow or not phone) and pad or x
		local rowH = phone and ((squeeze >= 2) and 24 or 26) or ROW2_H
		-- (playtest 2026-11-28 C15) a short PC panel's tiles on one line (the phone's tile: the name beside its number) when
		-- the Special has no room under the two-line ones
		local oneLine = phone or squeeze >= 1
		if not phone and oneLine then
			rowH = ROW1_H
		end
		H.placeRows(rowX, y, w - rowX - pad, rowH, 8, oneLine)
		d.RowsAt = { rowX, y, w - rowX - pad, rowH, 8, oneLine } -- (playtest 2026-11-28 C44) for the short panel's nudge
		d.RowsBottom = y + 2 * rowH + ROW_VGAP
		y = y + 2 * rowH + ROW_VGAP + 4
		if phone and not narrow then
			y = math.max(y, pic + 12)
		end
	else
		-- the pet on top
		-- (merge kitb-look1) the 130 px picture too for a pet whose special strip and perks need its 40 px (TightPerks)
		-- (playtest 2026-11-28 C15) and the 96 px one when even that left no row for the perks (H.detailPic)
		local pic = H.detailPic(h, d.TightPerks)
		place(d.Glow, math.floor(w / 2 - pic / 2) + 8, 12, pic - 16, pic - 16)
		place(d.Picture, math.floor(w / 2 - pic / 2), 4, pic, pic)
		y = pic + 6
		place(d.Name, pad, y, textW, 36)
		place(d.MetaRow, pad, y + 38, textW, 28)
		H.fitMetaRow()
		place(d.Xp.Root, pad, y + 72, textW, 26)
		y = y + 104
		local rowH = phone and 30 or ROW2_H
		H.placeRows(pad, y, textW, rowH, 10, phone)
		d.RowsAt = nil
		d.RowsBottom = y + 2 * rowH + ROW_VGAP
		y = y + 2 * rowH + ROW_VGAP + 6
	end
	d.TextY = y
	d.TextW = textW
	d.Pad = pad
	d.W = w
	-- (playtest 2026-11-28 C44) a short PC panel (1274x580) put the team row on the Health / Speed tiles' foot: the
	-- three button rows give up height (never under the touch size), then their gaps (never under 4 px), so the team
	-- row's drawn wood edge (5 px outside its box) starts 5 px under the tiles
	if not phone then
		local rowsBottom = y - 4 -- the rows' foot (y adds a 4-6 px gap under them)
		-- (playtest 2026-11-28 C15) squeezed, the Special's strip keeps its room between the tiles and the team row: its
		-- 32 px, the clear px and the edges over it (5) and under it (the strip's 2, 1, the plank's 5)
		local lead = (squeeze >= 1 and h < 560) and (5 + 32 + 8 - 10) or 0
		local need = rowsBottom + 10 + lead - (bottomY - 2 * (buttonH + gap))
		if need > 0 then
			-- (playtest 2026-11-28 C15) a mouse screen's planks may go down to the short panel's own 52 (the touch size is
			-- for fingers: 55 under the 0.8 window)
			local floor = H.touchSize()
			if lead > 0 and not UserInputService.TouchEnabled then
				floor = math.min(floor, 52)
			end
			local cut = math.max(0, math.min(buttonH - floor, math.ceil(need / 3)))
			buttonH, need = buttonH - cut, need - 3 * cut
			if need > 0 then
				local g = math.max(0, math.min(gap - 4, math.ceil(need / 2)))
				gap, need = gap - g, need - 2 * g
			end
			-- last, the tiles move up into the 9 px under the XP bar (it keeps 5) beside the picture
			local at = d.RowsAt
			if need > 0 and at and at[2] == y - (2 * at[4] + ROW_VGAP + 4) then
				local shift = math.min(need, 4)
				H.placeRows(at[1], at[2] - shift, at[3], at[4], at[5], at[6])
				y = y - shift
				d.TextY = y
				d.RowsBottom = d.RowsBottom - shift
			end
			bottomY = h - pad - buttonH
			d.ButtonH, d.Gap, d.BottomY, d.CareY = buttonH, gap, bottomY, bottomY - gap - buttonH
		end
	end
	if phone then
		place(d.Close, w - 50, 6, 44, 44)
	end
	d.Close.Visible = phone
	H.placeActions()
end

-- the actions along the bottom: team row at the very bottom on a phone, on top of the care row on PC
function H.placeActions()
	local d = U.D
	if not d or not d.W then
		return
	end
	local phone = S.Mode == "Phone"
	local pad, gap, w = d.Pad, d.Gap, d.W
	local innerW = w - 2 * pad
	local teamY = phone and d.BottomY or d.BottomY - 2 * (d.ButtonH + gap)
	local careY = phone and d.CareY or nil
	local fs = phone and 16 or 22
	local inTeam = d.InTeam
	local isFighter = d.IsFighter
	d.ActPut.Visible = not inTeam
	d.ActFighter.Visible = inTeam == true and not isFighter
	d.ActRemove.Visible = inTeam == true
	place(d.ActPut, pad, teamY, innerW, d.ButtonH)
	if isFighter then
		place(d.ActRemove, pad, teamY, innerW, d.ButtonH)
	else
		local half = math.floor((innerW - gap) / 2)
		place(d.ActFighter, pad, teamY, half, d.ButtonH)
		place(d.ActRemove, pad + half + gap, teamY, half, d.ButtonH)
	end
	local list = { d.ActFeed, d.ActTrain, d.ActGarden }
	if d.ActEvolve.Visible then
		list[4] = d.ActEvolve
	end
	for _, button in ipairs({ d.ActPut, d.ActFighter, d.ActRemove, d.ActFeed, d.ActTrain, d.ActGarden, d.ActEvolve }) do
		button.TextSize = fs
	end
	-- (C15 review, round 3) the planks are laid out on the Train plank's own word; the countdown goes on it after
	if d.TrainBase and d.ActTrain.Text ~= d.TrainBase then
		d.ActTrain.Text = d.TrainBase
	end
	-- (gate U9 round 3) a phone keeps one care row only while every label fits its cell on one line; otherwise (Evolve
	-- showing at 390 px, 'Leave Garden') it takes the PC's two rows: Feed | Train over Garden | Evolve
	local careTop = careY
	if phone then
		local cellW = math.floor((innerW - (#list - 1) * gap) / #list)
		local fits = true
		local needs, total = {}, 0
		for i, button in ipairs(list) do
			needs[i] = H.careNeed(button, fs)
			total = total + needs[i]
			fits = fits and needs[i] <= cellW
		end
		if fits then
			for i, button in ipairs(list) do
				place(button, pad + (i - 1) * (cellW + gap), careY, cellW, d.ButtonH)
			end
		elseif total + (#list - 1) * gap <= innerW then
			-- (playtest 2026-11-28 C15, the phone twin of C44) one row still holds every label when each plank takes its
			-- label's room and an even share of the rest: the two rows put Feed / Train on the Health / Speed tiles of a
			-- 640-667 px landscape sheet ('Leave Garden' beside Evolve)
			local share = math.floor((innerW - (#list - 1) * gap - total) / #list)
			local x = pad
			for i, button in ipairs(list) do
				local cw = (i == #list) and (pad + innerW - x) or (needs[i] + share)
				place(button, x, careY, cw, d.ButtonH)
				x = x + cw + gap
			end
		else
			local half = math.floor((innerW - gap) / 2)
			careTop = careY - d.ButtonH - gap
			place(d.ActFeed, pad, careTop, half, d.ButtonH)
			place(d.ActTrain, pad + half + gap, careTop, half, d.ButtonH)
			if d.ActEvolve.Visible then
				place(d.ActGarden, pad, careY, half, d.ButtonH)
				place(d.ActEvolve, pad + half + gap, careY, half, d.ButtonH)
			else
				place(d.ActGarden, pad, careY, innerW, d.ButtonH)
			end
		end
	else
		-- Feed | Train, Garden | Evolve (Garden takes the whole row while there is no Evolve)
		local half = math.floor((innerW - gap) / 2)
		local y1, y2 = teamY + d.ButtonH + gap, teamY + 2 * (d.ButtonH + gap)
		place(d.ActFeed, pad, y1, half, d.ButtonH)
		place(d.ActTrain, pad + half + gap, y1, half, d.ButtonH)
		if d.ActEvolve.Visible then
			place(d.ActGarden, pad, y2, half, d.ButtonH)
			place(d.ActEvolve, pad + half + gap, y2, half, d.ButtonH)
		else
			place(d.ActGarden, pad, y2, innerW, d.ButtonH)
		end
	end
	local buttonsTop = phone and careTop or teamY
	local bottomText = buttonsTop - gap
	d.PerkLineH = phone and 18 or 22
	-- (playtest 2026-11-28 C15 review) the strip's foot keeps one clear px over the planks' drawn edge: its own edge 2 px
	-- under its box, the clear px, the plank's 5 px over its box (it borrowed 2 px of the gap and touched them at
	-- 844x390); its top one clear px under the tiles' edge (both 2 px outside their boxes)
	local stripLimit = buttonsTop - 8
	local short = phone or (d.LayoutH or 0) < 560
	local stripTop0 = math.max(d.TextY + (short and 0 or 2), (d.RowsBottom or d.TextY) + 5)
	local lineH = phone and 20 or 24
	local full = d.WorkFull or d.Work.Text
	local fullH = full ~= "" and lineH * (d.WorkFullLines or d.WorkLines or 1) or 0
	-- (LOOK-ui) the special's strip first, the other perks under it
	local specialH = (d.HasSpecial and (phone and 26 or 32)) or 0
	local afterSpecial = phone and 4 or 6
	-- the lead line under a work note `workH` tall: the Special's strip, or for a pet without one its first perk row
	local function lead(workH)
		local top = workH > 0 and math.max(d.TextY + workH + 2, stripTop0) or stripTop0
		if specialH > 0 then
			return top + specialH <= stripLimit, top, top + specialH + afterSpecial
		end
		top = d.TextY + ((workH > 0 and workH + 2) or (short and 0 or 2))
		return top + d.PerkLineH <= bottomText, top, top
	end
	-- the room the perk rows had under the whole work note and the strip, wherever they land: the tall panel's picture
	-- steps read it (refreshDetail's TightPerks)
	local _, _, seqPerksY = lead(fullH)
	d.PerksFull = bottomText - seqPerksY
	-- (playtest 2026-11-28 C15) the work note, the strip and the perks fill the room in turn on a tall PC panel (its
	-- picture steps down first). A panel that cannot grow (a phone's sheet, the short PC panel, the tall one at its
	-- smallest picture) gives the Special's line its place first, then the work note (whole; or its first note while
	-- the whole one leaves perks only counted: the Evolve plank says 'ready'), then the perk rows: the note took the
	-- Special's room at 960x640 and on landscape phones
	local workText, workH = full, fullH
	local fits, stripTop, perksY = lead(fullH)
	local grows = not short and (d.TightPerks or 0) < 2
	if not grows and fullH > 0 then
		-- every perk shows (on the strip or in the rows) under the whole note: H.planPerks, as refreshDetail lays them
		local _, _, lost = H.planPerks(math.max(0, math.floor((bottomText - perksY) / d.PerkLineH)), fits)
		local wholeOk = fits and lost == 0
		if not wholeOk then
			local firstOk = false
			if d.WorkShort and d.WorkShort ~= full then
				firstOk, stripTop, perksY = lead(lineH)
				if firstOk then
					workText, workH, fits = d.WorkShort, lineH, true
				end
			end
			if not firstOk and not fits then
				workText, workH = "", 0
				fits, stripTop, perksY = lead(0)
			elseif not firstOk then
				fits, stripTop, perksY = lead(fullH)
			end
		end
	end
	if d.Work.Text ~= workText then
		d.Work.Text = workText
	end
	PixelIcon.Mark(d.Work, (workText ~= "" and (workText ~= full or (d.WorkFullLines or 1) == 1)) and d.WorkMark or nil) -- (kit-b U7b)
	place(d.Work, pad, d.TextY, d.TextW, workH)
	d.Work.Visible = workH > 0 and d.TextY + workH <= bottomText
	-- (playtest 2026-11-28 C15 review, round 3) a training pet's note was the only place its time left showed ('Training
	-- Attack Speed (2:07 left)'): where the note drops (a landscape sheet, the short PC panel) the Train plank keeps the
	-- countdown ('Training 2:07', else '2:07 left', else '2:07' beside its training icon: what its cell holds)
	if d.TrainLeft and not (d.Work.Visible and string.find(workText, d.TrainLeft, 1, true)) then
		local cellW = d.ActTrain.Size.X.Offset
		for _, t in ipairs({ d.TrainBase .. " " .. d.TrainLeft, d.TrainLeft .. " left", d.TrainLeft }) do
			d.ActTrain.Text = t
			if H.careNeed(d.ActTrain, fs) <= cellW then
				break
			end
			d.ActTrain.Text = d.TrainBase
		end
	end
	d.Special.Visible = specialH > 0 and fits
	if specialH > 0 then
		place(d.Special, pad, stripTop, d.TextW, specialH)
	end
	-- for the step search (H.fitLead): the Special's line has its place; the whole work note shows too
	d.LeadFits = fits
	d.WorkFits = fullH == 0 or (d.Work.Visible and workText == full)
	local perksH = bottomText - perksY
	place(d.Perks, pad, perksY, d.TextW, math.max(0, perksH))
	d.PerksH = perksH
end

function H.gridPad(px)
	if U.GridPad then
		U.GridPad.PaddingLeft = UDim.new(0, px)
		U.GridPad.PaddingRight = UDim.new(0, px)
		U.GridPad.PaddingTop = UDim.new(0, px)
		U.GridPad.PaddingBottom = UDim.new(0, px)
	end
end

function H.layoutPC(W, H0)
	local x0, gap = 20, 8
	local slot = math.max(116, math.min(168, math.floor(H0 * 0.19)))
	local top = 4
	local presetW, buttonW = 192, W >= K.WIDE_W and 190 or 160
	local right = W - x0
	local presetX = right - presetW
	local buttonX = presetX - 12 - buttonW
	local powerX = x0 + 3 * (slot + gap) + 4
	local powerW = buttonX - 12 - powerX
	-- a tablet has no room for Team power between the slots and the two button columns: power and breakdown go on top, the buttons
	-- in one row under them, and the slots give up what that row still lacks
	local stacked = powerW < K.POWER_W
	U.TopStacked = stacked
	if stacked then
		slot = math.max(116, math.min(slot, math.floor((right - K.STACK_W - 4 - x0) / 3) - gap))
		powerX = x0 + 3 * (slot + gap) + 4
		powerW = right - powerX
	end
	for i, item in ipairs(U.Slots) do
		place(item.Button, x0 + (i - 1) * (slot + gap), top, slot, slot)
		H.layoutSlot(item, slot, slot)
		item.Tag.Visible = true
	end
	U.Breakdown.Visible = true
	U.AutoFill.TextSize, U.Clear.TextSize, U.Undo.TextSize = 22, 20, 22
	S.BusyRoom = false
	if stacked then
		local barY = top + slot - 60
		local clearW = K.STACK_CLEAR_W
		local clearX = presetX - 8 - clearW
		U.TeamPower.TextSize = 28
		place(U.TeamPower, powerX, top, powerW, 34)
		place(U.Breakdown, powerX, top + 34, powerW, barY - top - 34 - 2)
		place(U.AutoFill, powerX, barY, clearX - 8 - powerX, 60)
		U.AutoFill.TextSize = 20
		place(U.Clear, clearX, barY, clearW, 60)
		place(U.Undo, clearX, barY, clearW, 60)
		for i, button in ipairs(U.Presets) do
			place(button, presetX + (i - 1) * 66, barY, 60, 60)
			button.TextSize = 26
		end
	else
		-- (render gate) 28 only while a six-figure power fits: "Team power 19,820" is 259 px at 28 in FredokaOne (the
		-- render's font metrics), so at 257 px it ran into Auto-fill best
		U.TeamPower.TextSize = powerW >= K.POWER_28_W and 28 or 24
		place(U.TeamPower, powerX, top + 8, powerW, 36)
		-- (F0 review) the breakdown's two lines, the dotted rule, the busy helpers' line (the mock's team column)
		place(U.Breakdown, powerX, top + 46, powerW, 48)
		SignKit.SetRule(U.TeamRule, math.min(powerW, 300))
		U.TeamRule.Position = UDim2.fromOffset(powerX, top + 100)
		place(U.TeamBusy, powerX, top + 108, powerW, 26)
		S.BusyRoom = true
		H.fitTeamBusy()
		place(U.AutoFill, buttonX, top + 8, buttonW, 60)
		place(U.Clear, buttonX, top + 80, buttonW, 60)
		for i, button in ipairs(U.Presets) do
			place(button, presetX + (i - 1) * 66, top + 8, 60, 60)
			button.TextSize = 26
		end
		place(U.Undo, presetX, top + 80, presetW, 60)
	end
	-- the well and the detail below
	local bodyY = top + slot + 14
	local bodyH = H0 - 62 - bodyY - 16
	local detailW = W >= K.WIDE_W and 425 or 360
	local wellW = W - 2 * x0 - detailW - 15
	place(U.Well, x0, bodyY, wellW, bodyH)
	U.Well.Visible = true
	local tap = H.touchSize()
	local cancelW = math.max(104, tap) -- (held-calls C37) the Back chip: its arrow and word
	place(U.Sort, x0 + 14, bodyY + 10, 150, tap)
	U.Sort.TextSize = 20
	place(U.PetCount, x0 + wellW - 14 - 220, bodyY + 10, 220, tap)
	S.CountRoom = true
	-- (held-calls C37) Back right after the sort chip, the banner 8 px after it to the well's edge. (review round 1: on PC
	-- windows about 948 to 996 px wide the banner was too short for "Pick a helper for slot 2" even at the 14 px floor)
	-- Where the banner could not hold the longest pick line beside Back at that floor, Back takes the sort chip's place
	-- while picking (the sort steps aside, as a phone's whole row does) and the banner the rest
	local backX = x0 + 172
	S.BackOnSort = wellW - 172 - cancelW - 22 < H.bannerNeed()
	if S.BackOnSort then
		backX = x0 + 14
	end
	U.Sort.Visible = not (S.BackOnSort and S.Pick ~= nil)
	place(U.PickCancel, backX, bodyY + 10, cancelW, tap)
	U.PickCancel.TextSize = 20
	place(U.Banner, backX + cancelW + 8, bodyY + 10, x0 + wellW - 14 - (backX + cancelW + 8), tap)
	U.Banner.TextSize = 20
	place(U.Grid, 8, 16 + tap, wellW - 16, bodyH - 24 - tap)
	place(U.D.Frame, W - x0 - detailW, bodyY, detailW, bodyH)
	U.D.Frame.Name = "Detail"
	H.layoutDetail(detailW, bodyH)
	U.GridLayout.CellSize = UDim2.fromOffset(K.PC_CARD[1], K.PC_CARD[2])
	U.GridLayout.CellPadding = UDim2.fromOffset(K.PC_CARD[3], K.PC_CARD[3])
	H.gridPad(6)
	SignKit.Scroll(U.Grid) -- (LOOK-ui) the kit's one bar
	H.fillEmpty()
end

function H.layoutPhone(W, H0)
	local x0 = 10
	local closeW = 44
	local top = 4
	local chipH = 44
	local gridX, gridY, gridW, gridH
	local sheetX, sheetY, sheetW, sheetH
	local cardW, cardPadL, cardPadR = nil, nil, nil -- (held-calls C61) the portrait grid's cells (nil: K.PHONE_CARD)
	S.BackOnSort = false -- (held-calls C37) a phone's pick row takes the whole row (H.refreshTop)
	if S.Portrait then
		-- the slots in a row under the controls, the grid below them
		-- (LOOK-ui, kitb-look1: the stone showed as an empty block between C and the X) A / B / C share the row from the
		-- title sign to the close block
		local px0 = K.PHONE_TITLE[1] + 6
		local pw = math.floor((W - closeW - 10 - px0 - 2 * 4) / 3)
		for i = 1, 3 do
			place(U.Presets[i], px0 + (i - 1) * (pw + 4), top, pw, chipH)
		end
		local rowY = top + chipH + 4
		local cell = math.floor((W - 2 * x0 - 2 * 6) / 3)
		place(U.Sort, x0, rowY, cell, chipH)
		place(U.AutoFill, x0 + cell + 6, rowY, cell, chipH)
		place(U.Clear, x0 + 2 * (cell + 6), rowY, cell, chipH)
		place(U.Undo, x0 + 2 * (cell + 6), rowY, cell, chipH)
		-- (F0 review, minor: the line sat on the slots' top) 6 px under the chips' row, 6 px over the slots
		place(U.TeamPower, x0, rowY + chipH + 6, W - 2 * x0, 20)
		local slotY = rowY + chipH + 32
		local slotW = cell
		for i, item in ipairs(U.Slots) do
			place(item.Button, x0 + (i - 1) * (slotW + 6), slotY, slotW, 92)
			H.layoutSlot(item, slotW, 92)
		end
		-- (held-calls C37) Back at the row's left, the banner from 92 px to the row's end
		place(U.PickCancel, x0, rowY, 86, chipH)
		place(U.Banner, x0 + 92, rowY, W - 2 * x0 - 92, chipH)
		gridX, gridY = 6, slotY + 92 + 6
		gridW, gridH = W - 12, H0 - gridY - 6
		sheetX, sheetY, sheetW, sheetH = 6, gridY, W - 12, gridH
		-- (held-calls C61, the owner's pick A: two 104 px cards left an empty third column at 360x640) the cards fill the row
		-- from slot 1's left edge to the scroll bar on the kit's shared divider (K.PHONE_CARD[3]: two cards' 5 px wood edges
		-- overlap into one 6 px line): three columns, more while each extra one is still K.PHONE_COL_MIN px or wider, never
		-- wider than 104 px; the last card's wood edge (SignKit.Sizes.Edge, outside its face) ends 1 px before the bar, and
		-- the grid's right padding holds the bar and that edge, so the layout fits exactly these columns. 98 px at 360x640,
		-- 103 at 375x667, 104 at 390x844 (the approved I10_A grid); a portrait tablet keeps 104 px cells, as many as fit
		-- (review round 1: a gap of the slots' pitch less the card doubled every divider and, on a wider screen, kept three
		-- columns with ever wider holes between them)
		local gap = K.PHONE_CARD[3]
		local room = gridX + gridW - SignKit.Sizes.ScrollBarPhone - x0 - SignKit.Sizes.Edge - 1
		local cols = math.max(3, math.floor((room + gap) / (K.PHONE_COL_MIN + gap)))
		cardW = math.max(1, math.min(K.PHONE_CARD[1], math.floor((room - (cols - 1) * gap) / cols)))
		cardPadL, cardPadR = x0 - gridX, SignKit.Sizes.ScrollBarPhone + SignKit.Sizes.Edge + 1
	else
		-- the slots in a column on the left, the controls on the top row
		local slotH = math.floor((H0 - 42 - 6 - 2 * 4) / 3)
		for i, item in ipairs(U.Slots) do
			place(item.Button, x0, 42 + (i - 1) * (slotH + 4), 128, slotH)
			H.layoutSlot(item, 128, slotH)
		end
		local x = x0 + 128 + 8
		for i, button in ipairs(U.Presets) do
			place(button, x + (i - 1) * 50, top, 46, chipH)
		end
		x = x + 3 * 50
		-- the chips share what is left before the close button (a 16:9 phone is under 660 design px wide)
		local chips = K.PHONE_CHIPS
		local fit = math.min(1, (W - closeW - 12 - x - 2 * 4) / (chips[1] + chips[2] + chips[3]))
		local sortW, fillW, clearW = math.floor(chips[1] * fit), math.floor(chips[2] * fit), math.floor(chips[3] * fit)
		-- (playtest 2026-11-28 C36) the sort chip gets the room its longest word needs, from Clear's spare first, then
		-- Auto-fill's (it wraps 'Auto-fill / best' at its space): an even squeeze cut 'Strongest' at 640x360
		local sortNeed = 0
		for _, mode in ipairs(K.SORTS) do
			sortNeed = math.max(sortNeed, H.chipNeed(U.Sort, mode, 15, 9)) -- its chevron: 9 px at the 15 px text
		end
		local short = sortNeed - sortW
		if short > 0 then
			local spare = math.max(0, clearW - math.max(H.chipNeed(U.Clear, U.Clear.Text, 15), H.chipNeed(U.Undo, U.Undo.Text, 16)))
			local give = math.min(short, spare)
			clearW, sortW, short = clearW - give, sortW + give, short - give
			spare = math.max(0, fillW - H.chipNeed(U.AutoFill, "Auto-fill", 15))
			give = math.min(short, spare)
			fillW, sortW = fillW - give, sortW + give
		end
		place(U.Sort, x, top, sortW, chipH)
		x = x + sortW + 4
		place(U.AutoFill, x, top, fillW, chipH)
		x = x + fillW + 4
		place(U.Clear, x, top, clearW, chipH)
		place(U.Undo, x, top, clearW, chipH)
		x = x + clearW + 4
		-- (F0 review, minor: the line ran into the close X) it ends 6 px before the close's box (the box is closeW + 6 from
		-- the right edge, its stroke 3 px outside it)
		local powerW = W - closeW - 12 - x
		U.PhonePowerRoom = powerW >= 100
		place(U.TeamPower, x, top, math.max(0, powerW), chipH)
		local bannerX = x0 + 128 + 8
		-- (held-calls C37) Back at the banner's old left end, the banner 96 px further right up to the close X
		place(U.PickCancel, bannerX, top, 88, chipH)
		place(U.Banner, bannerX + 96, top, W - closeW - 14 - bannerX - 96, chipH)
		gridX, gridY = bannerX, 52
		gridW, gridH = W - bannerX - 6, H0 - 58
		sheetX, sheetY, sheetW, sheetH = bannerX, 4, W - bannerX - 6, H0 - 8
	end
	U.TeamPower.TextSize = 15
	U.Breakdown.Visible = false
	S.BusyRoom, S.CountRoom = false, false
	for _, button in ipairs(U.Presets) do
		button.TextSize = 18
	end
	U.Sort.TextSize, U.AutoFill.TextSize, U.Clear.TextSize, U.Undo.TextSize = 15, 15, 15, 16
	U.Banner.TextSize = 16
	U.PickCancel.TextSize = 16 -- (held-calls C37) the Back chip's word on a phone
	-- the grid fills the well; the well is the grid's own frame here
	place(U.Well, gridX, gridY, gridW, gridH)
	U.Well.BackgroundTransparency = 1
	U.WellStroke.Enabled = false
	place(U.Grid, 0, 0, gridW, gridH)
	S.CardW = cardW or K.PHONE_CARD[1] -- (held-calls C61) H.layoutCard reads it
	U.GridLayout.CellSize = UDim2.fromOffset(S.CardW, K.PHONE_CARD[2])
	U.GridLayout.CellPadding = UDim2.fromOffset(K.PHONE_CARD[3], K.PHONE_CARD[3])
	H.gridPad(2)
	if cardPadL and U.GridPad then
		U.GridPad.PaddingLeft = UDim.new(0, cardPadL)
		U.GridPad.PaddingRight = UDim.new(0, cardPadR)
	end
	SignKit.Scroll(U.Grid, SignKit.Sizes.ScrollBarPhone)
	H.fillEmpty()
	place(U.D.Frame, sheetX, sheetY, sheetW, sheetH)
	U.D.Frame.Name = "Sheet"
	H.layoutDetail(sheetW, sheetH)
end

-- (kit-b U8) the Signboard header: the full-width navy plank over the window on PC (the content starts under it, 62 px);
-- on a phone the content takes the whole window, so the plank is a short sign at the top-left (the title only, no paw) with
-- the controls beside it (render gate: no roof there).
function H.layoutHeader(panel, phone, band)
	local head, title = panel.TitleBar, panel.TitleLabel
	local plate = title and title.Parent
	local slot = plate and plate:FindFirstChild("IconSlot")
	U.TitlePos = U.TitlePos or title.Position
	U.TitleSize = U.TitleSize or title.Size
	U.HeadSize = U.HeadSize or head.Size
	-- (render gate) the T1 band reaches out over the frame with its tails on PC (its title kept as built, U.TitlePos); a
	-- phone's short sign keeps it inside (its tails would land on the A button and off the screen's edge), its title
	-- placed on that plate below. A PC window with no room beside it (H.rect's band) pulls it in at the end
	SignKit.HeaderOverhang(head, not phone)
	if phone then
		local w = S.Portrait and K.PHONE_TITLE[1] or K.PHONE_TITLE[2]
		head.Position = UDim2.fromOffset(0, 0)
		head.Size = UDim2.fromOffset(w, K.PHONE_TITLE[3])
		title.TextSize = 24
		title.Position = UDim2.fromOffset(10, 0)
		-- (kit-b merge) the title's width in px (the plate's, less 16), so turning the phone resizes the title itself and its
		-- T1 ribbon re-fits the box (it follows the label's Size; the test mock fires no AbsoluteSize on a parent's resize)
		local plateW = plate and plate.Size.X.Scale == 1 and w + plate.Size.X.Offset or w
		title.Size = UDim2.new(0, plateW - 16, 1, 0)
	else
		head.Position = UDim2.fromOffset(0, 0)
		head.Size = U.HeadSize
		title.TextSize = 34
		title.Position = U.TitlePos
		title.Size = U.TitleSize
	end
	-- (LOOK-ui, kitb-look1: one style across screens) the paw on its gold square on a phone's sign too: a smaller square,
	-- the 18 px paw, the title after it
	if slot then
		U.SlotPos = U.SlotPos or slot.Position
		U.SlotSize = U.SlotSize or slot.Size
		local icon = slot:FindFirstChild("Icon")
		local iconName = icon and icon:GetAttribute("PixelIcon") or slot:GetAttribute("IconName")
		slot:SetAttribute("IconName", iconName)
		local px = phone and 18 or 27
		local side = phone and K.PHONE_SLOT or U.SlotSize.X.Offset
		slot.Position = phone and UDim2.new(0, 6, 0.5, 0) or U.SlotPos
		slot.Size = UDim2.fromOffset(side, side)
		if iconName and not (icon and icon:GetAttribute("Px") == px) then
			if icon then
				icon:Destroy()
			end
			icon = PixelIcon.New(slot, iconName, px, INK)
			if icon then
				icon:SetAttribute("Px", px)
				local inset = math.floor((side - px) / 2)
				icon.Position = UDim2.fromOffset(inset, inset)
			end
		end
		slot.Visible = true
		if phone then
			local x = 6 + K.PHONE_SLOT + 6
			title.Position = UDim2.fromOffset(x, 0)
			title.Size = UDim2.new(0, math.max(0, title.Size.X.Offset - (x - 10)), 1, 0)
		end
	end
	-- (render gate) no roof on a phone: over the short title sign it was a stub that covered the currency strips (portrait)
	-- or sat under Roblox's top-left buttons (landscape)
	local roof = panel.Roof
	if roof then
		roof.Visible = not phone
	end
	if not phone and not band then
		SignKit.HeaderOverhang(head, false) -- (the title and the paw stay where they are on the screen)
	end
end

function H.layout()
	if not S.Built then
		return
	end
	local r = H.rect()
	local modeChanged = S.Mode ~= r.mode or S.Portrait ~= r.portrait or S.Laid == nil
	-- (playtest 2026-11-28 C53) the cards' busy word sizes from the window's scale (the 14 px floor): a new scale lays them
	-- out again too (1920 -> 1024 kept the 1.0 window's 16 px, 12.8 on screen)
	local cardsStale = modeChanged or S.Scale ~= r.scale
	S.Mode, S.Portrait, S.Scale = r.mode, r.portrait, r.scale
	local W, H0 = r.w / r.scale, r.h / r.scale
	U.Holder.AnchorPoint = Vector2.new(0, 0)
	U.Holder.Position = UDim2.fromOffset(r.x, r.y)
	U.Holder.Size = UDim2.fromOffset(math.floor(W + 0.5), math.floor(H0 + 0.5))
	U.Fit.Scale = r.scale
	local key = table.concat({ math.floor(W + 0.5), math.floor(H0 + 0.5), r.mode, tostring(r.portrait), math.floor(r.scale * 100) }, "|")
	if S.Laid == key then
		H.coverColumn(r)
		return
	end
	S.Laid = key
	W, H0 = math.floor(W + 0.5), math.floor(H0 + 0.5)
	-- the panel's frame: the content takes the whole window; the title sits over its top-left corner
	local panel = U.Panel
	local phone = r.mode == "Phone"
	U.Content.Position = UDim2.fromOffset(0, phone and 0 or 62)
	U.Content.Size = UDim2.new(1, 0, 1, phone and 0 or -62)
	if panel.TitleBar then
		H.layoutHeader(panel, phone, r.band)
	end
	if panel.CloseButton then
		local size = phone and K.TOUCH or H.touchSize()
		panel.CloseButton.Size = UDim2.fromOffset(size, size)
		panel.CloseButton.AnchorPoint = Vector2.new(0, 0)
		panel.CloseButton.Position = phone and UDim2.new(1, -(size + 6), 0, 4) or UDim2.new(1, -(size + 16), 0, 8)
	end
	U.Well.BackgroundTransparency = 0
	U.WellStroke.Enabled = true
	local cardW = S.CardW
	if phone then
		H.layoutPhone(W, H0)
		cardsStale = cardsStale or S.CardW ~= cardW -- (held-calls C61) a portrait card's width follows the screen's
	else
		H.layoutPC(W, H0)
	end
	-- (F0 review) the sort plank leads with its chevron (led once it has its size and text)
	PixelIcon.Lead(U.Sort, "down", { Px = phone and 12 or 18 })
	-- (held-calls C37) Back's arrow at 18 px on every screen, as in the approved picture (the sort's 12 px chevron drew a
	-- 9 px arrow on a phone, smaller than the word's capitals)
	PixelIcon.Lead(U.PickCancel, "left", { Px = 18 })
	H.fitBanner()
	H.showTeamExtras()
	if cardsStale then
		for _, item in pairs(U.Cards) do
			H.layoutCard(item)
		end
	end
	H.coverColumn(r)
end

-- The phone window fills the screen and a tablet's reaches them: Roblox's thumbstick and jump button would sit over slot 3
-- and the cards, or the Detail's buttons. They go while it is up and come back as they were: MenuController keeps ONE
-- owner set for every window (re-review 2: the Store opened over this window, or this one over the Store, lays out
-- before WindowOpened closes the other, so a snapshot per window would bring back the other's false).
function H.syncTouch()
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local want = S.Open and (S.Mode == "Phone" or touchOnly)
	if want == S.TouchOff then
		return
	end
	S.TouchOff = want
	local menu = H.controller("MenuController")
	if menu and type(menu.SetTouchHidden) == "function" then
		safe("touch", menu.SetTouchHidden, "Pets", want)
		return
	end
	pcall(function()
		if want then
			S.TouchWas = GuiService.TouchControlsEnabled
			GuiService.TouchControlsEnabled = false
		else
			GuiService.TouchControlsEnabled = S.TouchWas ~= false
		end
	end)
end

-- (hc-hud2) the HUD's vitals card stands on the screen's bottom edge: the window's foot covered its upper half and left the rest
-- peeking out under it (it used to lie wholly under the window). It steps aside while the window is open
function H.syncVitals()
	local want = S.Open == true
	if (S.VitalsOff == true) ~= want then
		local hud = H.controller("HudController")
		if hud and type(hud.SetVitalsHidden) == "function" then
			S.VitalsOff = want
			safe("vitals", hud.SetVitalsHidden, "Pets", want)
		end
	end
end

-- a window that reaches over the menu tiles (phones, tablets) hides them while it is open
function H.coverColumn(r)
	local menu = H.controller("MenuController")
	if menu and type(menu.SetColumnCovered) == "function" then
		safe("cover", menu.SetColumnCovered, S.Open and r and r.x or nil)
	end
	H.syncVitals()
	H.syncTouch()
end

----------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------
function H.teamEntries(keys)
	local entries = {}
	for _, key in ipairs(keys) do
		local def = Bits.defOfKey(key)
		if def and not Bits.busyOf(key) then
			entries[#entries + 1] = Bits.battleEntry(key, def, (Bits.petLevel(key)))
		end
	end
	return entries
end

function H.refreshSlots(keys)
	local fighterSeen = false
	for i, item in ipairs(U.Slots) do
		local key = keys[i]
		local def = key and Bits.defOfKey(key) or nil
		local busy = key and Bits.busyOf(key) or nil
		local fighter = false
		if key and not busy and not fighterSeen then
			fighter, fighterSeen = true, true
		elseif not key and i == 1 then
			fighter = true
		end
		item.Tag.Text = fighter and "FIGHTER" or "HELPER"
		item.Tag.BackgroundColor3 = fighter and FIGHTER_COLOR or HELPER_COLOR
		-- (kit-b U8) the rarity on the slot's lip, as on the cards; an empty slot keeps the stone lip
		CloudUI.SignBlock(item.Button, "Stone", { Face = SIGN.Tile, LipColor = def and CloudUI.RarityColor(def.Rarity) or SIGN.StoneLip, Pad = false })
		item.Button:SetAttribute("Rarity", def and def.Rarity or nil)
		item.Empty.Visible = def == nil
		item.Empty.Text = S.Pick == i and "Tap a pet" or "Empty"
		item.Level.Visible = def ~= nil -- (fix round B) the slim busy strip leaves the level row in view on a phone too
		item.Power.Visible = def ~= nil
		item.Face.Visible = def ~= nil
		item.Name.Visible = def ~= nil and S.Mode == "PC"
		item.Glow.Visible = S.Pick == i
		item.Busy.Visible = busy ~= nil
		item.Busy.Text = busy == "Training" and "Training" or (busy and "Gardening" or "")
		item.Busy.BackgroundColor3 = busy == "Training" and TRAIN_COLOR or GARDEN_COLOR
		PixelIcon.Mark(item.Busy, busy == "Training" and ICON.Training or (busy and ICON.Garden or nil), { Gap = K.BUSY_GAP }) -- (kit-b U7b)
		if item.BusyNow ~= (busy ~= nil) then
			item.BusyNow = busy ~= nil
			H.placeSlotFace(item)
		end
		local stage = def and Bits.stage(key) or 0
		local viewKey = def and (key .. "|" .. stage) or nil
		if item.ViewKey ~= viewKey then
			if item.Viewport then
				item.Viewport.Destroy()
				item.Viewport = nil
			end
			item.ViewKey = viewKey
			if def then
				local ok, handle = pcall(CloudUI.PetViewport, item.Face, def, UDim2.new(1, 0, 1, 0), {
					Spin = "sway",
					Animate = true,
					Detail = stage >= 1 and "Low" or "High",
					Evolved = stage >= 1 and stage or nil,
					ZIndex = 2,
				})
				if ok then
					item.Viewport = handle
				end
			end
		end
		if def then
			local level = Bits.petLevel(key)
			item.Name.Text = H.slotName(item.Name, Bits.displayName(key, def), Bits.tierOf(key, def))
			item.Level.Text = "L" .. level
			item.Power.Text = commas(H.powerOf(key))
		end
	end
end

function H.refreshTop()
	if not S.Built then
		return
	end
	local keys = H.keys()
	local entries = H.teamEntries(keys)
	local battle = Bits.battleCatalog()
	local power = 0
	if battle then
		local ok, p = pcall(battle.TeamPower, entries)
		power = ok and tonumber(p) or 0
	end
	U.TeamPower.Text = "Team power " .. commas(power)
	local phone = S.Mode == "Phone"
	local picking = S.Pick ~= nil
	U.TeamPower.Visible = not (phone and picking and not S.Portrait) and (S.Portrait or not phone or U.PhonePowerRoom == true)
	if #entries == 0 then
		U.Breakdown.Text = #keys == 0 and "Tap a slot, then a pet. The fighter battles, two helpers back it up." or "Your whole team is busy: training or gardening."
	else
		local parts = "Fighter " .. commas(H.powerOf(entries[1].Key))
		local helpers = {}
		for i = 2, #entries do
			helpers[#helpers + 1] = commas(H.powerOf(entries[i].Key))
		end
		if #helpers > 0 then
			parts = parts .. " + " .. (#helpers > 1 and "helpers " or "helper ") .. table.concat(helpers, ", ")
		end
		local bonus = nil
		if battle and type(battle.SynergyBonus) == "function" then
			local ok, syn = pcall(battle.SynergyBonus, entries)
			bonus = ok and type(syn) == "table" and type(syn.Entries) == "table" and #syn.Entries > 0
		end
		U.Breakdown.Text = parts .. (bonus and " + team bonus" or "")
	end
	local active, shown = H.activePreset(), H.shownPreset()
	for i, button in ipairs(U.Presets) do
		button:SetAttribute("Selected", i == active)
		button:SetAttribute("Shown", i == shown)
		-- (kit-b U8) the active team is the gold (selected) block; a team only being looked at keeps stone with the ink edge
		CloudUI.SetStyle(button, i == active and "Gold" or "Gray")
		button:SetAttribute("Outline", i == shown and i ~= active)
		button.Visible = not (phone and picking and not S.Portrait)
	end
	-- pick mode takes the controls' row on a phone, the sort's side on PC
	local rowHidden = phone and picking
	for _, button in ipairs({ U.Sort, U.AutoFill, U.Clear }) do
		button.Visible = not rowHidden
	end
	if picking and S.BackOnSort and not phone then
		U.Sort.Visible = false -- (held-calls C37, review round 1) a narrow PC well: Back sits in the sort chip's place
	end
	U.Banner.Visible = picking
	U.PickCancel.Visible = picking
	H.showTeamExtras() -- (F0 review) the pet count gives the banner its row while picking
	if picking then
		U.Banner.Text = H.pickLine(S.Pick)
		H.fitBanner()
	end
	U.Clear.Text = S.ClearArmed ~= 0 and "Tap again to clear" or "Clear"
	CloudUI.SetStyle(U.Clear, S.ClearArmed ~= 0 and "Red" or "Gray")
	local undo = S.Undo ~= nil and not (phone and picking)
	U.Undo.Visible = undo
	if phone or U.TopStacked then
		U.Clear.Visible = U.Clear.Visible and not undo -- Undo sits in Clear's place
	end
	U.Sort.Text = S.Sort
end

function H.sortedKeys()
	local owned = Bits.ownedKeys()
	local rows = {}
	for i, key in ipairs(owned) do
		local def = Bits.defOfKey(key)
		rows[i] = { Key = key, Power = H.powerOf(key), Rarity = Bits.rarityOrder(def and def.Rarity), Level = (Bits.petLevel(key)), Index = i }
	end
	local sort = S.Sort
	table.sort(rows, function(a, b)
		if sort == "Rarest" and a.Rarity ~= b.Rarity then
			return a.Rarity > b.Rarity
		elseif sort == "Level" and a.Level ~= b.Level then
			return a.Level > b.Level
		end
		if a.Power ~= b.Power then
			return a.Power > b.Power
		end
		return a.Index < b.Index
	end)
	local out = {}
	for i, row in ipairs(rows) do
		out[i] = row.Key
	end
	return out
end

-- Card viewports attach under a per-frame time budget, so a big collection never builds ~30 models in the frame the window
-- opens; until then a card is its rarity tile.
-- (Pitch 2 F0 A: "empty slots drawn as sunk wells with a +"; look review of finish pass A, major 4: the grid left an empty
-- band about 220 px tall under the 12 cards at 1920) after the cards the grid's rows fill with sunk wells marked +: up to
-- the view's last whole row, else to the end of the last card's row. None while there are no pets (the Empty card shows)
function H.fillEmpty()
	local grid, layout = U.Grid, U.GridLayout
	if not (grid and layout and U.Empties) then
		return
	end
	local n = #(S.Order or {})
	local cs, cp = layout.CellSize, layout.CellPadding
	local cw, ch, gx, gy = cs.X.Offset, cs.Y.Offset, cp.X.Offset, cp.Y.Offset
	local pad = U.GridPad
	local w = grid.Size.X.Offset - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0)
	local h = grid.Size.Y.Offset - (pad and (pad.PaddingTop.Offset + pad.PaddingBottom.Offset) or 0)
	local cols = math.max(1, math.floor((w + gx) / math.max(1, cw + gx)))
	local rows = math.max(0, math.floor((h + gy) / math.max(1, ch + gy)))
	local want = n > 0 and (math.max(rows, math.ceil(n / cols)) * cols - n) or 0
	local tint = Theme.Mix(SIGN.Well, SIGN.WellEdge, 0.7)
	for i = 1, math.max(want, #U.Empties) do
		local well = U.Empties[i]
		if i <= want then
			if not well then
				-- (playtest 2026-11-28 C53) the "+" well does what it says: a tap opens the Shop's Eggs (it was an inert
				-- Frame that invited a tap); not while picking a pet for the team
				well = Instance.new("TextButton")
				well.Text = ""
				well.AutoButtonColor = false
				well.Name = "EmptySlot_" .. i
				well.BorderSizePixel = 0
				well.ZIndex = 3
				well:SetAttribute("Slot", "Empty")
				CloudUI.SignBlock(well, "Off")
				well.Activated:Connect(function()
					local menu = S.Pick == nil and H.controller("MenuController")
					if menu then
						safe("shop", menu.Open, "Shop", { Tab = "Eggs" })
					end
				end)
				local icon = PixelIcon.New(well, "plus", 18, tint)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				icon:SetAttribute("PixelIcon", "plus")
				well.Parent = grid
				U.Empties[i] = well
			end
			well.LayoutOrder = n + i
			well.Visible = true
		elseif well then
			well.Visible = false
		end
	end
end

-- (2026-11-28 playtest C19 review: one row as wide as the Team power column, 257 design px at 1280 x 720, and "1 fighter,
-- 1 helper in the garden" ran 14 px past it onto the Clear button, a whole busy team 126 px) the busy line fits its box:
-- the fighter and helpers named (S.BusyWords[1]) at TEAM_BUSY_TEXT or smaller down to the 14 screen px floor, else the
-- counts alone ("2 in the garden, 1 in training", as the training count always read) the same way; the short form at
-- the floor (cut at its end) only if neither fits
function H.fitTeamBusy()
	local words = S.BusyWords
	if not (U.TeamBusy and type(words) == "table") then
		return
	end
	local room = U.TeamBusy.Size.X.Offset
	local top = K.TEAM_BUSY_TEXT
	local floor = math.min(top, math.ceil(Theme.Readability.MinPx / math.max(0.01, S.Scale or 1) - 0.001))
	for _, line in ipairs(words) do
		for size = top, floor, -1 do
			local ok, m = pcall(Theme.Measure, line, "Body", size)
			if ok and typeof(m) == "Vector2" and m.X <= room then
				U.TeamBusy.Text, U.TeamBusy.TextSize = line, size
				return
			end
		end
	end
	U.TeamBusy.Text, U.TeamBusy.TextSize = words[#words], floor
end

-- the pet count and the busy helpers' line where the layout gave them room (not while picking: the banner and Back take
-- the sort row)
function H.showTeamExtras()
	if not U.PetCount then
		return
	end
	U.PetCount.Visible = S.CountRoom == true and S.Pick == nil and U.PetCount.Text ~= ""
	local busy = S.BusyRoom == true and U.TeamBusy.Text ~= ""
	U.TeamBusy.Visible = busy
	U.TeamRule.Visible = busy
end

function H.fillCards()
	if S.Filling then
		return
	end
	S.Filling = true
	task.spawn(function()
		task.wait()
		while S.Open do
			local start = os.clock()
			local count, more = 0, false
			for _, key in ipairs(S.Order) do
				local item = U.Cards[key]
				if item and not S.Ready[key] then
					if count >= K.BUILD_MAX or (count > 0 and os.clock() - start >= K.BUILD_BUDGET) then
						more = true
						break
					end
					S.Ready[key] = true
					count = count + 1
					local def = Bits.defOfKey(key)
					if def then
						local stage = Bits.stage(key)
						local ok, handle = pcall(CloudUI.PetViewport, item.Picture, def, UDim2.new(1, 0, 1, 0), {
							Spin = "sway",
							Animate = false,
							Detail = "Low",
							Evolved = stage >= 1 and stage or nil,
							ZIndex = 2,
						})
						if ok then
							item.Viewport = handle
							item.ViewStage = stage
							if stage >= 1 then
								handle.Frame.Name = "EvolvedView"
							end
						end
					end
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

function H.refreshCards(keys)
	local order = H.sortedKeys()
	local owned, slotOf = {}, {}
	for _, key in ipairs(order) do
		owned[key] = true
	end
	for i, key in ipairs(keys) do
		slotOf[key] = i
	end
	for key, item in pairs(U.Cards) do
		if not owned[key] then
			if item.Viewport then
				item.Viewport.Destroy()
			end
			item.Button:Destroy()
			U.Cards[key] = nil
			S.Ready[key] = nil
		end
	end
	S.Order = order
	for index, key in ipairs(order) do
		local def = Bits.defOfKey(key)
		local item = U.Cards[key] or H.buildCard(key)
		item.Button.LayoutOrder = index
		local level = Bits.petLevel(key)
		local stage = Bits.stage(key)
		if item.Viewport and item.ViewStage ~= stage then
			item.Viewport.Destroy()
			item.Viewport = nil
			S.Ready[key] = nil
		end
		-- (kit-b U8) the rarity on the lip; the selected card takes the selected face and the ink edge
		local selected = key == S.Selected
		CloudUI.SignBlock(item.Button, "Stone", {
			Face = selected and SIGN.Selected or SIGN.Tile,
			Edge = selected and INK or nil,
			LipColor = CloudUI.RarityColor(def.Rarity),
			LipPx = K.CARD_LIP,
			Pad = false,
		})
		item.Button:SetAttribute("Rarity", def.Rarity)
		item.Button:SetAttribute("Selected", selected)
		item.Name.Text = H.cardName(item) -- (held-calls I10) a phone card's name in the form that fits its two lines
		item.Level.Text = "L" .. level
		item.Power.Text = commas(H.powerOf(key))
		-- the element chip: its drawn icon on the element's colour (was the element's first letter in a disc)
		local element = Bits.elementsOf(def)[1]
		if item.ElementId ~= element then
			if item.Element then
				item.Element:Destroy()
			end
			item.Element = element and CloudUI.ElementChip(item.Button, element, K.CHIP, { ZIndex = 4 }) or nil
			item.ElementId = element
			if item.Element then
				item.Element.Position = UDim2.fromOffset(7, 7)
			end
		end
		local slot = slotOf[key]
		item.Number.Visible = slot ~= nil
		item.Number.Text = slot and tostring(slot) or ""
		local tier = Bits.tierOf(key, def)
		local hybrid = Bits.isHybrid(key, def)
		local mark = (hybrid and "H") or (tier == "Rainbow" and "R") or (tier == "Golden" and "G") or nil
		item.Tier.Visible = mark ~= nil
		if mark then
			item.Tier.BackgroundColor3 = (hybrid and TIER_COLORS.Hybrid) or TIER_COLORS[tier]
			item.TierMark.Text = mark
			item.TierMark.TextColor3 = Theme.TextOn(item.Tier.BackgroundColor3)
		end
		item.Stars.Visible = stage > 0
		if stage > 0 then
			PixelIcon.Mark(item.Stars, ICON.Star, { Count = math.min(2, stage), Of = math.min(2, stage) }) -- (kit-b U7b)
		end
		local copies = State.OwnedCount(key)
		item.Count.Visible = copies > 1
		item.Count.Text = "x" .. copies
		local busy = Bits.busyOf(key)
		item.Busy.Visible = busy ~= nil
		item.Busy.Text = busy == "Training" and "Training" or (busy and H.gardenWord(item) or "")
		H.busyMark(item, busy == "Training" and ICON.Training or (busy and ICON.Garden or nil)) -- (kit-b U7b)
		item.Busy.BackgroundColor3 = busy == "Training" and TRAIN_COLOR or GARDEN_COLOR
	end
	U.Grid.Visible = #order > 0
	U.Empty.Visible = #order == 0
	if #order == 0 then
		local loaded = State.IsLoaded == nil or State.IsLoaded()
		U.EmptyTitle.Text = loaded and "No pets yet!" or "Loading..."
		U.EmptyBody.Text = loaded and "Spin a roulette in the Shop to hatch your first winged friend." or "Fetching your pets from the clouds."
		U.EmptyButton.Visible = loaded
	end
	H.fillCards()
	return order
end

-- (LOOK-ui) the level line as wide as its text and its stars' room (the padding PixelIcon.Mark left), so the chips follow
-- right after it and the stars stay inside its box
function H.fitMeta()
	local meta = U.D.Meta
	local ok, size = pcall(Theme.MeasureLabel, meta)
	local textW = (ok and typeof(size) == "Vector2" and size.X > 0) and size.X or #meta.Text * meta.TextSize * 0.6
	local pad = meta:FindFirstChildOfClass("UIPadding")
	local room = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
	meta.Size = UDim2.new(0, math.ceil(textW) + room + 2, 1, 0)
end

-- (LOOK-ui, kitb-look1: at 1280x720 the element chip ran 28 px past the detail, at 960x640 and 390x844 the rarity did)
-- the level line and its chips fit the row's width: first the element chips drop their names (their icon only, as the
-- cards' corner chips), then the level line drops its "/ 100". Measured from the texts (not AbsoluteSize: AutomaticSize
-- resolves a frame later), at the chips' own text size; rebuilds the chips when that changes
function H.metaSize()
	return S.Mode == "Phone" and 15 or 18 -- (the window's 18 design px floor on PC)
end

-- a chip text's width at `size` in the Heading face (Theme.Measure runs wide, never short), whole px
function H.metaTextW(text, size)
	local ok, v = pcall(Theme.Measure, text, "Heading", size)
	return math.ceil((ok and typeof(v) == "Vector2" and v.X > 0) and v.X or #text * size * 0.6)
end

-- (LOOK-ui, kitb-look1) the chips' height: the element chip's icon square (PixelIcon.BoxPx: 22 screen px at 2 px cells)
function H.metaChipH()
	return PixelIcon.BoxPx(18, 2, S.Scale or 1)
end

-- the measure's spare: Theme.Measure came out about 13 % short of the drawn FredokaOne in the renders, so the row steps
-- down early; the chips size themselves (AutomaticSize) and H.metaOverflow steps down once more if they still overrun
local META_SPARE = 1.15
local META_RANK = { Full = 1, Tight = 2, Hide = 3, Pill = 4 }

-- (gate U9 round 3) the room a care plank's label needs on one line: its text in the Button face with the measure's
-- spare, its icon's padding (PixelIcon.Lead) and a 4 px margin, whole px
function H.careNeed(button, size)
	local p = button:FindFirstChildOfClass("UIPadding")
	local inset = p and (p.PaddingLeft.Offset + p.PaddingRight.Offset) or 0
	return math.ceil(H.metaTextW(button.Text, size) * META_SPARE) + inset + 4
end

-- (playtest 2026-11-28 C44) a team slot's name: whole while it fits its label, else the first words as initials and the
-- last word ('O. Golem'), which keeps which pet it is where 'Obsidian...' cut it; a name that still runs over truncates.
-- (C44 review, round 3) a Golden / Rainbow copy (`tier`) keeps its finish word first ('Golden S. Owl', as
-- PetPicker.paintCard), then every word's initial ('G. S. Owl'), then the pet's own initials ('S. Owl': the slot's face
-- shows the finish) before a cut name
function H.slotName(label, name, tier)
	local room = label.Size.X.Offset
	-- (C44 review, round 3) strictly inside the label: the measure with the chips' spare (META_SPARE). The 5 % it let
	-- over drew 'Candy Unic...' (102 px of text in its 92 px label at 960x640)
	local function fits(text)
		return room <= 0 or math.ceil(H.metaTextW(text, label.TextSize) * META_SPARE) <= room
	end
	if fits(name) then
		return name
	end
	local function initialed(text)
		local words = {}
		for word in tostring(text):gmatch("%S+") do
			words[#words + 1] = word
		end
		if #words < 2 then
			return nil
		end
		local out = {}
		for i = 1, #words - 1 do
			out[i] = words[i]:sub(1, 1) .. "."
		end
		return table.concat(out, " ") .. " " .. words[#words]
	end
	local tries = {}
	local own = nil
	if tier == "Golden" or tier == "Rainbow" then
		local base = tostring(name):gsub("^" .. tier .. "%s+", "")
		own = base ~= name and (initialed(base) or base) or nil
		if own and own ~= base then
			tries[#tries + 1] = tier .. " " .. own
		end
	end
	tries[#tries + 1] = initialed(name)
	tries[#tries + 1] = own
	for _, short in ipairs(tries) do
		if fits(short) then
			return short
		end
	end
	return name
end

-- the pick banner's line for team slot `pick`
function H.pickLine(pick)
	return pick == 1 and "Pick your fighter" or ("Pick a helper for slot " .. tostring(pick))
end

-- (held-calls C37) the banner's text sizes: its layout size (16 on a phone, 20 on PC) and the 14 px screen floor under
-- the window's scale
function H.bannerSizes()
	local top = S.Mode == "Phone" and 16 or 20
	return top, math.min(top, math.ceil(Theme.Readability.MinPx / math.max(0.01, S.Scale or 1) - 0.001))
end

-- (held-calls C37, review round 1) the banner width the longest pick line needs at the floor size: its words with the
-- measure's spare and the 8 px fitBanner keeps
function H.bannerNeed()
	local _, floor = H.bannerSizes()
	local need = 0
	for pick = 1, K.SLOTS do
		need = math.max(need, math.ceil(H.metaTextW(H.pickLine(pick), floor) * META_SPARE) + 8)
	end
	return need
end

-- (held-calls C37) the pick banner's line stays whole beside the Back chip: its layout size or smaller while the words
-- need more than its box less 8 px, never under the 14 px screen floor
function H.fitBanner()
	local banner = U.Banner
	if not (banner and banner.Size.X.Offset > 0) then
		return
	end
	local top, floor = H.bannerSizes()
	local room = banner.Size.X.Offset - 8
	local size = top
	while size > floor and math.ceil(H.metaTextW(banner.Text, size) * META_SPARE) > room do
		size = size - 1
	end
	banner.TextSize = size
end

-- (playtest 2026-11-28 C36) the room a top-row chip needs for `text` on one line at `size` (its padding included; a
-- lead icon of `leadPx` sits left of the centred text, so it needs its width and a 6 px gap on both sides)
function H.chipNeed(button, text, size, leadPx)
	local p = button:FindFirstChildOfClass("UIPadding")
	local inset = p and (p.PaddingLeft.Offset + p.PaddingRight.Offset) or 0
	local leadW = (tonumber(leadPx) or 0) > 0 and (leadPx + 6) or 0
	return math.ceil(H.metaTextW(text, size) * META_SPARE) + inset + 12 + 2 * leadW -- 6 px clear of each wood edge
end

function H.fitMetaRow()
	local d = U.D
	local key = S.Selected
	local def = key and Bits.defOfKey(key) or nil
	local rowW = d.MetaRow.Size.X.Offset
	if not def or rowW <= 0 then
		return
	end
	local size = H.metaSize()
	local gap = 6 -- the row's UIListLayout padding
	local chipH = H.metaChipH()
	-- (LOOK-ui) a tag's text with 8 px each side; an element chip's square, 4 px, its name, 8 px
	local rarity = gap + H.metaTextW(tostring(def.Rarity), size) * META_SPARE + 16
	local chips, names = rarity, 0
	for _, element in ipairs(Bits.elementsOf(def)) do
		chips = chips + gap + chipH
		names = names + H.metaTextW(element, size) * META_SPARE + 12
	end
	if d.MetaFull then
		d.Meta.Text = d.MetaFull
	end
	H.fitMeta()
	local tight = d.Meta.Size.X.Offset + chips + names > rowW
	if tight and d.MetaShort and d.Meta.Size.X.Offset + chips > rowW then
		d.Meta.Text = d.MetaShort
		H.fitMeta()
	end
	-- (last: a 390 px portrait sheet with an evolved pet) the element chips stay off the line; the rarity keeps its tag
	local mode = (d.Meta.Size.X.Offset + chips > rowW and "Hide") or (tight and "Tight") or "Full"
	-- (playtest 2026-11-28 C44 review) and when the tag alone still runs past the row ('Legendary' 9 px onto the wood at
	-- 1024x768), it sizes to the room left: 4 px each side of its word (H.metaChips)
	if mode == "Hide" and d.Meta.Size.X.Offset + rarity > rowW then
		mode = "Pill"
	end
	d.PillW = math.max(0, rowW - d.Meta.Size.X.Offset - gap)
	-- (LOOK-ui) a step H.metaOverflow took for this pet at this width holds (no flicker back up on the next refresh)
	local floorKey = tostring(key) .. "|" .. rowW .. "|" .. size
	if d.MetaFloorKey == floorKey and d.MetaFloor and META_RANK[d.MetaFloor] > META_RANK[mode] then
		mode = d.MetaFloor
		if d.MetaFloorShort and d.MetaShort then
			d.Meta.Text = d.MetaShort
			H.fitMeta()
		end
	end
	if d.MetaRow:GetAttribute("Fit") ~= mode then
		d.MetaRow:SetAttribute("Fit", mode)
		H.metaChips(def)
	elseif mode == "Pill" then
		local tag = d.MetaRow:FindFirstChild("RarityChip")
		if tag then
			H.sizePill(tag, def)
		end
	end
	-- a frame later, laid out, once more (the list's signal does not see an AutomaticSize chip growing inside it)
	if not d.MetaCheck then
		d.MetaCheck = true
		task.delay(0, function()
			d.MetaCheck = false
			safe("metaOverflow", H.metaOverflow)
		end)
	end
end

-- (playtest 2026-11-28 C44 review) a "Pill" row's rarity tag: its word with the measure's spare and 4 px each side, no
-- wider than the room the level line leaves (d.PillW, H.fitMetaRow).
-- (C44 review, round 3) the word gets its room before it is cut: a px smaller (never under the 14 screen px floor), then
-- 3 px each side ('Legend..' at 390x844: the word needed 86 of the tag's 80 px). Narrower rows (360-375 px portrait
-- sheets, 50-66 px of tag) still cut it: a layout call
function H.sizePill(tag, def)
	local d = U.D
	local word = tostring(def.Rarity)
	local size = H.metaSize()
	local room = math.max(0, d.PillW or math.huge)
	local floorPx = math.ceil(((Theme.Readability and Theme.Readability.MinPx) or 14) / math.max(S.Scale or 1, 0.01))
	local function need(px, pad)
		return math.ceil(H.metaTextW(word, px) * META_SPARE) + 2 * pad
	end
	local px, pad = size, 4
	if need(size, 4) > room then
		for _, try in ipairs({ { size - 1, 4 }, { size - 1, 3 } }) do
			if try[1] >= floorPx and need(try[1], try[2]) <= room then
				px, pad = try[1], try[2]
				break
			end
		end
	end
	tag.TextSize = px
	local p = tag:FindFirstChildOfClass("UIPadding")
	if p and (p.PaddingLeft.Offset ~= pad or p.PaddingRight.Offset ~= pad) then
		p.PaddingLeft, p.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
	end
	tag.Size = UDim2.fromOffset(math.min(need(px, pad), room), H.metaChipH())
end

-- (LOOK-ui, kitb-look1) the detail's chips after its level line: the rarity's tag in its colour (CloudUI.RarityColor; the
-- ink by Theme.TextOn), each element's CloudUI.ElementChip with its name. Rebuilt only when the pet's set changes
function H.metaChips(def)
	local d = U.D
	local fit = d.MetaRow:GetAttribute("Fit") or "Full"
	local tight = fit == "Tight"
	local want = tostring(def.Rarity) .. "|" .. table.concat(Bits.elementsOf(def), ",") .. "|" .. fit .. "|" .. tostring(S.Mode)
	if d.ChipsKey == want then
		return
	end
	d.ChipsKey = want
	for _, child in ipairs(d.MetaRow:GetChildren()) do
		if child:IsA("GuiObject") and child ~= d.Meta then
			child:Destroy()
		end
	end
	local size = H.metaSize()
	-- (kit-b U9 merge check) the rarity word reads 4.5:1 on its chip at every size (Epic's violet read 4.25:1 with the
	-- brown ink under 18 px): Theme.ReadableFace moves the face the least it takes
	local color, chipInk = Theme.ReadableFace(CloudUI.RarityColor(def.Rarity), 4.5)
	local chipH = H.metaChipH()
	-- (LOOK-ui, kitb-look1: "Mythic" and "Legendary" filled their tags edge to edge) the chips size themselves to their
	-- drawn text (AutomaticSize) with 8 px each side; the element chip's name 4 px after its square (CloudUI.ElementChip)
	local tag = text(d.MetaRow, "RarityChip", tostring(def.Rarity), "Heading", size, chipInk, {
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, chipH),
		LayoutOrder = 2,
		ZIndex = 22,
	})
	local tagEdge = stroke(tag, SIGN.Wood, 2, 0)
	tagEdge.Name = "SignEdge"
	tagEdge.LineJoinMode = Enum.LineJoinMode.Miter
	if fit == "Pill" then
		-- (playtest 2026-11-28 C44 review) the tag no wider than the row's room: 4 px each side of its word, the word cut at
		-- its end only if even that runs over (H.fitMetaRow; the AutomaticSize tag ran 9 px onto the panel's wood)
		Bits.pad(tag, 4, 0, 4, 0)
		tag.AutomaticSize = Enum.AutomaticSize.None
		tag.TextTruncate = Enum.TextTruncate.AtEnd
		H.sizePill(tag, def)
	else
		Bits.pad(tag, 8, 0, 8, 0)
	end
	for i, element in ipairs((fit == "Hide" or fit == "Pill") and {} or Bits.elementsOf(def)) do
		CloudUI.ElementChip(d.MetaRow, element, 25, {
			Label = not tight and element or nil,
			TextSize = size,
			Role = "Heading",
			Name = "Element_" .. element,
			LayoutOrder = 2 + i,
			ZIndex = 22,
		})
	end
end

-- (LOOK-ui, kitb-look1) laid out, the row's chips still run past it (the drawn face is wider than the measure): one step
-- down (names off the element chips, then the short level line, then the element chips off the line)
function H.metaOverflow()
	local d = U.D
	local layout = d and d.MetaLayout
	local key = S.Selected
	local def = key and Bits.defOfKey(key) or nil
	if not (layout and def and d.MetaRow.Visible) then
		return
	end
	local s = PixelIcon.RestScale(d.MetaRow)
	-- the row's content: the list's size, or the right edge of its farthest chip when that is wider (an AutomaticSize
	-- chip can grow after the list measured it)
	local content = layout.AbsoluteContentSize.X
	local left = d.MetaRow.AbsolutePosition.X
	for _, child in ipairs(d.MetaRow:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible then
			content = math.max(content, child.AbsolutePosition.X + child.AbsoluteSize.X - left)
		end
	end
	local room = d.MetaRow.AbsoluteSize.X
	if s <= 0 or room <= 0 or content <= room + 0.5 then
		return
	end
	local fit = d.MetaRow:GetAttribute("Fit") or "Full"
	local floorKey = tostring(key) .. "|" .. d.MetaRow.Size.X.Offset .. "|" .. H.metaSize()
	if d.MetaFloorKey ~= floorKey then
		d.MetaFloorKey, d.MetaFloor, d.MetaFloorShort = floorKey, nil, nil
	end
	if fit == "Full" then
		fit = "Tight"
	elseif d.MetaShort and d.Meta.Text ~= d.MetaShort then
		d.Meta.Text = d.MetaShort
		d.MetaFloorShort = true
		H.fitMeta()
		return
	elseif fit == "Tight" then
		fit = "Hide"
	elseif fit == "Hide" then
		fit = "Pill" -- (playtest 2026-11-28 C44 review) the tag sizes to the row's room
		d.PillW = math.max(0, d.MetaRow.Size.X.Offset - d.Meta.Size.X.Offset - 6)
	else
		return
	end
	d.MetaFloor = fit
	d.MetaRow:SetAttribute("Fit", fit)
	H.metaChips(def)
end

function H.refreshDetail(keys, order)
	local d = U.D
	local key = S.Selected
	local def = key and Bits.defOfKey(key) or nil
	local has = def ~= nil and State.OwnedCount(key) > 0
	if S.Mode == "Phone" then
		d.Frame.Visible = has and S.SheetOpen
	else
		d.Frame.Visible = #order > 0
	end
	-- (a landscape sheet's own X sits where the window's is: one X at a time, the top one closes the top thing)
	U.Panel.CloseButton.Visible = not (d.Frame.Visible and S.Mode == "Phone" and not S.Portrait)
	d.Hint.Visible = not has
	for _, part in ipairs({ d.Glow, d.Picture, d.Name, d.MetaRow, d.Xp.Root, d.Work, d.Perks, d.Special, d.ActPut, d.ActFighter, d.ActRemove, d.ActFeed, d.ActTrain, d.ActGarden, d.ActEvolve }) do
		part.Visible = has
	end
	for _, row in pairs(U.Rows) do
		row.Frame.Visible = has
	end
	if not has then
		if d.Viewport then
			d.Viewport.Destroy()
			d.Viewport = nil
			d.ViewKey = nil
		end
		return
	end
	local stage = Bits.stage(key)
	local viewKey = key .. "|" .. stage
	if d.ViewKey ~= viewKey then
		if d.Viewport then
			d.Viewport.Destroy()
		end
		-- (an evolved pet shows its evolved form: Low detail keeps the big Evolved II models cheap)
		d.Viewport = CloudUI.PetViewport(d.Picture, def, UDim2.new(1, 0, 1, 0), {
			Spin = "spin",
			ZIndex = 2,
			Evolved = stage > 0 and stage or nil,
			Detail = stage > 0 and "Low" or nil,
		})
		d.ViewKey = viewKey
	end
	local tier = Bits.tierOf(key, def)
	d.Name.Text = Bits.displayName(key, def)
	-- "Lv 1 / 100, Epic, Celestial", the copy's tier / evolution in the same line
	local level, xp = Bits.petLevel(key)
	local cap = Bits.levelCap(key, def)
	-- (LOOK-ui) "Lv 1 / 100" (and the copy's tier / Hybrid), then the rarity and each element as chips (H.metaChips)
	local meta = { "Lv " .. level .. " / " .. cap }
	if tier ~= "Normal" then
		meta[#meta + 1] = tier
	end
	if Bits.isHybrid(key, def) then
		meta[#meta + 1] = "Hybrid"
	end
	d.MetaFull = table.concat(meta, " " .. G.Bullet .. " ")
	meta[1] = "Lv " .. level -- (LOOK-ui, kitb-look1) the line a narrow row shows (H.fitMetaRow)
	d.MetaShort = table.concat(meta, " " .. G.Bullet .. " ")
	d.Meta.Text = d.MetaFull
	H.metaChips(def)
	-- (kit-b U7b) the evolution stars after the line, drawn; (render gate) inside the line's box: the text truncates first
	PixelIcon.Mark(d.Meta, stage > 0 and ICON.Star or nil, { After = true, Room = true, Count = math.min(2, stage), Of = math.min(2, stage), Colour = SIGN.GoldLip })
	H.fitMeta()
	H.fitMetaRow()
	local need = Bits.xpToNext(level)
	if level >= cap then
		d.Xp.SetFraction(1)
		d.Xp.SetText("MAX LEVEL")
		d.Xp.SetColor(GOLD)
	else
		d.Xp.SetFraction(need > 0 and need < math.huge and math.min(1, xp / need) or 0)
		d.Xp.SetText(commas(math.floor(xp)) .. " / " .. commas(need) .. " XP")
		d.Xp.SetColor(XP_COLOR)
	end
	local stats = Bits.battleStatsAt(def, key, level) or {}
	local home = Bits.homeData()
	U.Rows.Income.Value.Text = Bits.formatRate(Bits.coinsPerSecond(key, def, home)) .. "/s"
	U.Rows.Power.Value.Text = commas(H.powerOf(key))
	U.Rows.Health.Value.Text = commas(math.floor((tonumber(stats.Health) or 0) + 0.5))
	U.Rows.Speed.Value.Text = commas(math.floor((tonumber(stats.Speed) or 0) + 0.5))
	H.fitRows() -- (LOOK-ui) a one-line tile's name keeps clear of its new number
	-- where it works / trains, and its evolution
	local job = Bits.job(key)
	local map = type(home.Garden) == "table" and home.Garden or {}
	local placed = #Bits.slotsHolding(map, key) > 0
	local ready = Bits.canEvolve(key, def, level)
	local work, lines, mark = "", 1, nil
	if job then
		work, mark = "Training " .. Bits.skillName(job.Stat) .. " (" .. Bits.jobLeft(job) .. " left)", ICON.Training
	elseif placed then
		work, mark = "Working in your Garden", ICON.Garden
	end
	if ready then
		if work ~= "" then
			work = work .. "\n"
			lines = 2
		end
		work = work .. "Ready to evolve!"
		mark = mark or ICON.Evolve
	end
	-- (playtest 2026-11-28 C15 review) the first note alone, for a panel whose room the whole note would take from the
	-- perks or the Special (H.placeActions): 'Ready to evolve!' is the Evolve plank's word too
	d.WorkShort = (lines == 2) and work:match("^([^\n]*)\n") or nil
	if lines == 2 and d.TextW then
		-- (playtest 2026-11-28 C15) the two notes share one line where it holds them ('Working in your Garden  ·  Ready to
		-- evolve!'): the second line took the Special's room on landscape phones and at 1080p
		local joined = work:gsub("\n", "  ·  ")
		if math.ceil(H.metaTextW(joined, d.Work.TextSize) * META_SPARE) <= d.TextW then
			work, lines = joined, 1
		end
	end
	d.Work.Text = work
	-- (kit-b U7b) a one-line work note leads with its mark (H.placeActions sets it for the note it shows)
	d.WorkFull, d.WorkFullLines, d.WorkMark = work, lines, mark
	d.WorkLines = lines
	-- the special, then the follow perks
	-- (LOOK-ui) the special on its own strip (d.Special), the other perks in the list under it
	local perkLines = {}
	d.HasSpecial = type(def.Special) == "table"
	if d.HasSpecial then
		d.SpecialName = tostring(BattleCatalog.FormNameOf(def.Id, def.Special.Kind, stage) or def.Special.Name or "Special")
		d.SpecialText.Text = "Special: " .. d.SpecialName
		d.SpecialBase = d.SpecialText.Text
		PixelIcon.Mark(d.SpecialText, ICON.Star, { Colour = SIGN.GoldLip })
	end
	if stage >= 1 then
		perkLines[#perkLines + 1] = string.format("Reach +%d%%", math.floor((BattleCatalog.ReachOf(stage) - 1) * 100 + 0.5))
	end
	if type(def.Perks) == "table" then
		local mult = Bits.tierMultiplier(key, def)
		for _, perkKey in ipairs(PetCatalog.PerkOrder or {}) do
			local value = def.Perks[perkKey]
			if type(value) == "number" and value ~= 0 then
				perkLines[#perkLines + 1] = PetCatalog.PerkLabel(perkKey, value * mult)
			end
		end
	end
	d.PerkLines = #perkLines > 0 and perkLines or (d.HasSpecial and {} or { "No perks" })
	for name, icon in pairs(ACT_ICON) do
		local button = d[name]
		if button and button:GetAttribute("LeadDone") ~= icon then
			button:SetAttribute("LeadDone", icon)
			PixelIcon.Mark(button, icon)
		end
	end
	-- the actions
	local at = H.indexOf(key)
	d.InTeam = at ~= nil
	d.IsFighter = at == 1
	d.ActEvolve.Visible = ready ~= nil
	-- (playtest 2026-11-28 C15 review, round 3) the plank's word, and the countdown H.placeActions puts on it where the
	-- work note (the only other place the time shows) drops
	d.TrainBase = job and "Training" or "Train"
	d.TrainLeft = job and Bits.jobLeft(job) or nil
	d.ActTrain.Text = d.TrainBase
	d.ActGarden.Text = placed and "Leave Garden" or "Garden"
	H.placeActions()
	-- (merge kitb-look1) the special's strip took the perks' room under the 170 px picture (PerksH 2 at 1080p: a pet with
	-- a special showed no perk at all): such a pet takes the 130 px one, the others keep the big picture
	-- (playtest 2026-11-28 C15) TightPerks is a step (0 = 170 px, 1 = 130, 2 = 96): the biggest picture that still
	-- shows the Special and every perk (one a row, else packed side by side); at 1080p the 130 px one left a pet's
	-- perks no row at all
	if S.Mode ~= "Phone" and d.LayoutH and d.LayoutH >= 560 then
		local now = H.detailPic(d.LayoutH, d.TightPerks)
		local want = 2
		for step = 0, 2 do
			-- (playtest 2026-11-28 C15 review) the room under the whole work note (PerksFull): the smallest picture lets the
			-- note shorten (H.placeActions), which must not read as room for a bigger picture
			local room = (d.PerksFull or d.PerksH) + now - H.detailPic(d.LayoutH, step)
			local rows = math.floor(room / d.PerkLineH)
			local specialOk = not d.HasSpecial or room >= -6
			local perksOk = #d.PerkLines == 0 or #d.PerkLines <= rows or (rows >= 1 and #H.packPerks(d.PerkLines, math.huge, d.TextW) <= rows)
			if specialOk and perksOk then
				want = step
				break
			end
		end
		if want ~= (d.TightPerks or 0) then
			d.TightPerks = want
			H.layoutDetail(d.LayoutW, d.LayoutH)
		end
	end
	H.fitLead(key)
	d.Perks.Visible = d.PerksH >= d.PerkLineH
	local rows = d.Perks.Visible and math.floor(d.PerksH / d.PerkLineH) or 0
	local line, perkRows = H.planPerks(rows, d.Special.Visible)
	if d.HasSpecial and line and d.SpecialText.Text ~= line then
		d.SpecialText.Text = line
	end
	d.Perks.Text = table.concat(perkRows, "\n")
end

-- (playtest 2026-11-28 C15) the perks the rows cannot hold (a landscape phone, a short PC panel, 1080p) ride first on
-- the Special's strip after its name, as far as they fit it ('Special: Aurora Mark  ·  Reach +15%'); the rest go in
-- the rows, and what still does not fit is counted ('+1 more') so none goes without notice. Returns the strip's line,
-- the rows' lines and how many perks are only counted (H.placeActions reads that to choose the work note's length)
function H.planPerks(rows, stripOn)
	local d = U.D
	local rest = d.PerkLines or {}
	local line = d.SpecialBase
	local counted = 0
	if d.HasSpecial and d.SpecialBase then
		if stripOn and #rest > 0 and #H.packPerks(rest, math.huge, d.TextW) > rows then
			local room = d.TextW - 16 - math.ceil(d.SpecialText.TextSize * 1.5) -- the strip's pads and its star
			-- (the measure alone: the strip's text truncates at its end if the face runs wider)
			local function fits(text)
				return H.metaTextW(text, d.SpecialText.TextSize) <= room
			end
			local n, taken = #rest, 0
			for i, perk in ipairs(rest) do
				local left = n - i
				local nextLine = line .. "  ·  " .. perk
				-- with no rows the strip keeps room for the count of the ones it leaves out
				if not fits((rows == 0 and left > 0) and (nextLine .. "  ·  +" .. left .. " more") or nextLine) then
					break
				end
				line, taken = nextLine, i
			end
			local left = {}
			for i = taken + 1, n do
				left[#left + 1] = rest[i]
			end
			rest = left
			if rows == 0 and #rest > 0 then
				-- (playtest 2026-11-28 C15 review) the count always shows: at 960x640 'Special: Aurora Mark  ·  +3 more' ran
				-- past the strip and the perks went without notice; the strip's star says "Special", so the word goes first
				counted = #rest
				local count = "  ·  +" .. #rest .. " more"
				local name = d.SpecialName or line
				for _, try in ipairs({ line .. count, name .. count, name .. "  ·  +" .. #rest }) do
					if fits(try) then
						line = try
						break
					end
					line = (try == name .. "  ·  +" .. #rest) and try or line
				end
			end
		end
	end
	local out, hidden = H.packPerks(rest, rows, d.TextW)
	if rows <= 0 and not (d.HasSpecial and stripOn) then
		hidden = #rest
	end
	return line, out, counted + (hidden or 0)
end

-- (playtest 2026-11-28 C15) the perk lines for `rows` rows of `w` px: one perk a row while they fit, else whole perks
-- side by side ("Reach +15%  ·  +14% Tokens") so a short panel (1080p, landscape phones) still shows them all; it cut
-- the list at the room's last row before, silently
function H.packPerks(lines, rows, w)
	if rows <= 0 then
		return {}
	end
	if #lines <= rows and rows ~= math.huge then
		return lines
	end
	local SEP = "  ·  "
	local function fits(text)
		return H.perkTextW(text) <= w -- (the Body measure runs wide of the drawn face; the label wraps, never runs on)
	end
	local packed, cur = {}, nil
	for _, line in ipairs(lines) do
		if cur and not fits(table.concat(cur, SEP) .. SEP .. line) then
			packed[#packed + 1] = cur
			cur = nil
		end
		cur = cur or {}
		cur[#cur + 1] = line
	end
	packed[#packed + 1] = cur
	local hidden = 0 -- (playtest 2026-11-28 C15 review) returned too: how many only got counted
	if #packed > rows then
		-- the rows left say how many perks did not fit ('+2 more'), so none goes without notice
		for i = rows + 1, #packed do
			hidden = hidden + #packed[i]
			packed[i] = nil
		end
		local last = packed[rows]
		while #last > 0 and not fits(table.concat(last, SEP) .. SEP .. "+" .. hidden .. " more") do
			table.remove(last)
			hidden = hidden + 1
		end
		last[#last + 1] = "+" .. hidden .. " more"
	end
	local out = {}
	for i, row in ipairs(packed) do
		out[i] = table.concat(row, SEP)
	end
	return out, hidden
end

-- (playtest 2026-11-28 C15 review) a panel that cannot grow (a phone's sheet, the short PC panel under 560 px) takes the
-- smallest step (d.Squeeze, H.layoutDetail) that gives the pet's Special its line: on a phone the one that keeps the
-- whole work note too where a step does. The 640-667 px landscape sheets and the 1274x580 / 960x640 panels showed no
-- Special and no perk at all. Searched again only when what decides it changes (the pet, the panel, the planks shown)
function H.fitLead(key)
	local d = U.D
	if not (d and d.LayoutW and d.LayoutH) then
		return
	end
	local phone = S.Mode == "Phone"
	if not phone and d.LayoutH >= 560 then
		if (d.Squeeze or 0) ~= 0 then
			d.Squeeze, d.SqueezeSig = 0, nil
			H.layoutDetail(d.LayoutW, d.LayoutH)
		end
		return
	end
	-- (the note's digits as zeros: a training timer's tick changes nothing here)
	-- (the Train plank's own word: H.placeActions may add the ticking countdown to it)
	local sig = table.concat({ tostring(key), d.LayoutW, d.LayoutH, tostring(S.Mode), (tostring(d.WorkFull):gsub("%d", "0")), tostring(d.HasSpecial), #(d.PerkLines or {}),
		tostring(d.ActEvolve.Visible), tostring(d.InTeam), tostring(d.IsFighter), d.ActGarden.Text, tostring(d.TrainBase or d.ActTrain.Text), tostring(UserInputService.TouchEnabled) }, "|")
	if d.SqueezeSig == sig then
		return
	end
	d.SqueezeSig = sig
	-- a phone: 1 = the planks at the touch size, 2 = the tiles 24 px (and a narrow sheet's 80 px picture, C15 review
	-- round 3: the 360x640 sheet had no step past 1); a short PC panel: 1 = one-line tiles
	local top = phone and 2 or 1
	local pick, leadOnly = nil, nil
	for s = 0, top do
		d.Squeeze = s
		H.layoutDetail(d.LayoutW, d.LayoutH)
		if d.LeadFits and (d.WorkFits or not phone) then
			pick = s
			break
		end
		if d.LeadFits and leadOnly == nil then
			leadOnly = s
		end
	end
	local want = pick or leadOnly or 0
	if want ~= d.Squeeze then
		d.Squeeze = want
		H.layoutDetail(d.LayoutW, d.LayoutH)
	end
end

-- (playtest 2026-11-28 C15) the detail's picture on top: 170 px on a tall panel, 130 when the perks need the room
-- (step 1), 96 when they need more (step 2)
function H.detailPic(h, step)
	step = tonumber(step) or 0
	if step >= 2 then
		return 96
	end
	return (h >= 620 and step == 0) and 170 or 130
end

function H.perkTextW(text)
	local ok, v = pcall(Theme.Measure, text, "Body", 18)
	return math.ceil((ok and typeof(v) == "Vector2" and v.X > 0) and v.X or #text * 18 * 0.6)
end

function H.refresh()
	if not (S.Built and S.Open) then
		return
	end
	S.Power = {}
	local keys = H.keys()
	local order = H.refreshCards(keys)
	-- keep the selection valid: prefer a team pet, else the strongest
	if not (S.Selected and State.OwnedCount(S.Selected) > 0) then
		S.Selected = nil
		for _, key in ipairs(keys) do
			if State.OwnedCount(key) > 0 then
				S.Selected = key
				break
			end
		end
		S.Selected = S.Selected or order[1]
		H.refreshCards(keys)
	end
	if S.Pick and S.Pick > #keys + 1 then
		S.Pick = #keys + 1
	end
	H.refreshSlots(keys)
	H.refreshTop()
	H.refreshDetail(keys, order)
	-- (F0 review) the pet count, the busy helpers' line and the grid's empty wells follow the pets
	U.PetCount.Text = #order == 1 and "1 pet" or (#order .. " pets")
	-- (2026-11-28 playtest C19) slot 1 is the fighter: a gardening fighter was counted as a "helper"
	local garden, training, fighter = 0, 0, 0
	for i, key in ipairs(keys) do
		local busy = Bits.busyOf(key)
		if busy == "Training" then
			training = training + 1
		elseif busy and i == 1 then
			fighter = 1
		elseif busy then
			garden = garden + 1
		end
	end
	-- (C19 review) and the counts alone, the line's short form where the named one does not fit (H.fitTeamBusy)
	local named, counted = {}, {}
	if fighter + garden > 0 then
		local who = {}
		if fighter > 0 then
			who[#who + 1] = "1 fighter"
		end
		if garden > 0 then
			who[#who + 1] = string.format("%d %s", garden, garden == 1 and "helper" or "helpers")
		end
		named[#named + 1] = table.concat(who, ", ") .. " in the garden"
		counted[#counted + 1] = string.format("%d in the garden", fighter + garden)
	end
	if training > 0 then
		named[#named + 1] = string.format("%d in training", training)
		counted[#counted + 1] = named[#named]
	end
	S.BusyWords = { table.concat(named, ", "), table.concat(counted, ", ") }
	H.fitTeamBusy()
	H.fillEmpty()
	H.showTeamExtras()
end

----------------------------------------------------------------------
-- Back: the recall question, the sheet, pick mode, then the window
----------------------------------------------------------------------
function H.back()
	if Bits.closeRecall() then
		return
	end
	if S.SheetOpen then
		S.SheetOpen = false
		H.refresh()
		return
	end
	if S.Pick then
		S.Pick = nil
		H.refresh()
		return
	end
	PetsController.Close()
end

function H.syncBack()
	if S.Open and not S.BackBound then
		S.BackBound = true
		pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					safe("back", H.back)
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		end)
	elseif not S.Open and S.BackBound then
		S.BackBound = false
		pcall(function()
			ContextActionService:UnbindAction(K.BACK_ACTION)
		end)
	end
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
function PetsController.IsOpen()
	return S.Open
end

-- (held-calls I1) the egg reveal's "Put in team" offer for a pet key, read from the synced profile alone (never this
-- window's draft, its shown preset or its power cache, so it is the same with the window open or never opened, and a
-- level-up is read at once): the ACTIVE preset (State.Teams().Active) with an empty slot takes the key at its end; a
-- full one swaps it for its weakest pet when the key's battle power (Bits.battlePower, uncached) beats it (a tie of the
-- weakest: the later slot, a helper before the fighter). nil when the key is not owned, unknown, busy (training or in the
-- garden) or already in that team. -> nil | { Slot, Keys (the team's new dense key list), Power, Preset, WeakestKey,
-- WeakestName, WeakestPower (the three nil for an empty slot) }
function PetsController.TeamOffer(key)
	if type(key) ~= "string" or key == "" then
		return nil
	end
	local okN, owned = pcall(State.OwnedCount, key)
	if not (okN and type(owned) == "number" and owned > 0) then
		return nil
	end
	local def = Bits.defOfKey(key)
	if not def or Bits.busyOf(key) then
		return nil
	end
	local teams = H.teams()
	local preset = math.floor(tonumber(teams.Active) or 1)
	if preset < 1 or preset > K.PRESETS then
		preset = 1
	end
	local slots = math.max(1, math.min(K.SLOTS, math.floor(tonumber(teams.Slots) or K.SLOTS)))
	local keys = {}
	for i, k in ipairs(teams.Presets[preset] or {}) do
		if k == key then
			return nil
		end
		keys[i] = k
	end
	local power = Bits.battlePower(key, def, Bits.petLevel(key)) or 0
	if #keys < slots then
		keys[#keys + 1] = key
		return { Slot = #keys, Keys = keys, Power = power, Preset = preset }
	end
	local at, weakest = nil, math.huge
	for i = #keys, 1, -1 do
		local d = Bits.defOfKey(keys[i])
		local p = d and Bits.battlePower(keys[i], d, Bits.petLevel(keys[i])) or 0
		if p < weakest then
			at, weakest = i, p
		end
	end
	if not at or power <= weakest then
		return nil
	end
	local out = { Slot = at, Keys = keys, Power = power, Preset = preset, WeakestKey = keys[at], WeakestPower = weakest }
	out.WeakestName = Bits.displayName(keys[at])
	keys[at] = key
	return out
end

-- (held-calls I1) a key's display name and its base name (a Golden / Rainbow catalog copy: its pet's name), as the phone
-- Pets card shows it: H.baseName. -> name, base
function PetsController.BaseName(key)
	return H.baseName(key)
end

function PetsController.Sort()
	return S.Sort
end

function PetsController.SetSort(mode)
	for _, known in ipairs(K.SORTS) do
		if known == mode then
			S.Sort = mode
			H.refresh()
			return
		end
	end
end

function PetsController.Layout()
	if S.Open then
		return S.Mode
	end
	return H.rect().mode
end

function PetsController.ReturnArgs()
	if S.Open and S.ReturnTo then
		return { Key = S.Selected, Preset = S.View, ReturnTo = S.ReturnTo }
	end
	return nil
end

function PetsController.Open(args)
	if not initialized then
		PetsController.Init()
	end
	if not U.Gui then
		return false
	end
	args = type(args) == "table" and args or {}
	H.build()
	local wasOpen = S.Open
	S.Open = true
	S.Token = S.Token + 1
	if type(args.ReturnTo) == "table" then
		S.ReturnTo = args.ReturnTo
	elseif not wasOpen then
		S.ReturnTo = nil
	end
	local preset = tonumber(args.Preset)
	if preset and preset >= 1 and preset <= K.PRESETS and preset == math.floor(preset) then
		S.View = preset
	elseif not wasOpen then
		S.View = nil
	end
	if S.View and S.View == H.activePreset() then
		S.View = nil
	end
	local pick = tonumber(args.Pick)
	if pick and pick >= 1 and pick <= K.SLOTS and pick == math.floor(pick) then
		S.Pick = math.min(math.floor(pick), #H.keys() + 1)
	elseif not wasOpen then
		S.Pick = nil
	end
	H.layout()
	if type(args.Key) == "string" and State.OwnedCount(args.Key) > 0 then
		S.Selected = args.Key
		S.SheetOpen = S.Mode == "Phone"
	elseif not wasOpen then
		S.SheetOpen = false
	end
	U.Holder.Visible = true
	if not wasOpen then
		U.Pop.Scale = 1
	end
	H.syncBack()
	H.settle()
	H.refresh()
	if not wasOpen then
		SignKit.Rise(U.Pop.Parent) -- (Pitch 2 F0) the kit's open: it rises 12 px in 3 hard steps (no scale bounce)
	end
	if not wasOpen then
		-- the training time ticks while the window is open
		local mine = S.Token
		task.spawn(function()
			while S.Open and S.Token == mine do
				task.wait(K.TICK)
				if S.Open and S.Token == mine and S.Selected and Bits.job(S.Selected) then
					safe("tick", H.refresh)
				end
			end
		end)
		PetsController.Opened:Fire()
		local menu = H.controller("MenuController")
		if menu and menu.WindowOpened then
			menu.WindowOpened:Fire("Pets")
		end
	end
	if args.Action == "Evolve" and type(args.Key) == "string" then
		-- the floating card's EVOLVE! pill: this window on that pet, with the EVOLVE confirm on top
		task.defer(function()
			if S.Open and S.Selected == args.Key then
				H.careOpen("Evolve")
			end
		end)
	end
	return true
end

-- ReturnTo: where the player goes when the window closes (not a silent close)
function H.returnTo(back)
	local arena = (back.Window == "Ring" or back.Window == "Arena") and H.controller("ArenaController") or nil
	if back.Window == "Loss" then
		local loss = H.controller("LossScreen")
		if loss then
			safe("back to loss", loss.Reopen)
		end
	elseif back.Window == "Ring" and arena then
		safe("back to ring", arena.OpenRing, back.Start, back.Portal)
	elseif back.Window == "Arena" and arena then
		safe("back to arena", arena.OpenArena, back.Tab)
	elseif back.Window == "Dungeon" then
		local dungeon = H.controller("DungeonController")
		if dungeon then
			safe("back to dungeon", dungeon.Open, back.Floor, back.Portal)
		end
	end
end

function PetsController.Close(silent)
	if not S.Open then
		return
	end
	S.Open = false
	S.Token = S.Token + 1
	local mine = S.Token
	local back = S.ReturnTo
	S.ReturnTo = nil
	S.Pick = nil
	S.SheetOpen = false
	S.View = nil
	S.ClearArmed = 0
	Bits.closeRecall()
	H.syncBack()
	H.coverColumn(nil)
	Util.Tween(U.Pop, 0.12, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.13, function()
		if S.Token == mine and not S.Open then
			U.Holder.Visible = false
		end
	end)
	PetsController.Closed:Fire(silent ~= true and back or nil)
	if silent ~= true and back then
		H.returnTo(back)
	end
end

function PetsController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	pcall(State.Init)
	U.Gui = CloudUI.NewScreenGui("NimbusPets", K.DISPLAY_ORDER)
	-- (LOOK-ui) every kit edge and lip in it, now and later, on whole screen px
	PixelIcon.WholeTree(U.Gui)
	U.Gui.IgnoreGuiInset = true
	U.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if S.Open then
			safe("relayout", H.layout)
			safe("refresh", H.refresh)
		end
	end)
	State.Changed:Connect(function()
		H.settle()
		safe("refresh", H.refresh)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape and S.Open then
			local care = H.controller("CareController")
			if not (care and type(care.IsOpen) == "function" and care.IsOpen()) then
				safe("back", H.back)
			end
		end
	end)
	task.spawn(function()
		local remote = H.remote("Notify")
		if remote then
			remote.OnClientEvent:Connect(function(message, kind)
				safe("notify", H.onNotify, message, kind)
			end)
		end
	end)
end

return PetsController
