-- TopBarController (client, HUD cleanup): Shop, Travel and Settings in Roblox's top bar (the owner's pick "B" on the HUD
-- cleanup pitch): three icon buttons, no plank behind them (hc-hud3, owner decision 90: "remove the border its too big,
-- keep only the buttons").
--
--   TopBarController.Init()
--   TopBarController.GetRect() -> { X0, X1, Y0, Y1 } | nil   the box of the buttons' tap areas (screen px; nil while hidden)
--   TopBarController.TravelAllowed() -> boolean             the Travel button shows (not in a match or a battle)
--   TopBarController.Refresh()                              relayout now (tests; a changed top-bar inset)
--
-- Screen: ScreenGui "NimbusTopBar" (display order 21, IgnoreGuiInset = true, so its px are screen px).
--   * Frame "Pill": a layout box only, it draws nothing (its name stays: the HUD, the arena, the dungeon and the NPC boxes
--     measure it). It is the union of the buttons' tap areas, inside Roblox's top-bar band (y 0 .. GuiService:GetGuiInset().Y), right of
--     Roblox's own buttons: GuiService.TopbarInset.Min.X + 8 (read under pcall; K.FALLBACK_LEFT 212 while it is not
--     available) and left of TopbarInset.Max.X (else K.RIGHT_RESERVE px off the right edge: the "..." button).
--     TextButtons PillButton_Shop (lobby shop 16.3, Task 23: ShopController.Open() with no tab, the one Shop window on
--     the last tab of this session, the first time Eggs; a second tap closes the open Shop; in a match the side hint "The
--     Store is closed during a match."; the StoreController forwarder or MenuController.Open("Shop") when a build lacks
--     ShopController), PillButton_Travel and PillButton_Settings
--     (MenuController.OpenSettings: MainMenuController's settings panel). Icon + label; icons only on phones (the
--     smaller screen side <= K.SMALL_PHONE) or when the labels do not fit; squeezed to K.MIN_BTN_W when even that
--     does not fit (a tooltip names an icon-only button). On a touch screen a button is 44 x 48 px of tap area, the next
--     one right beside it. An icon is its own colours in a 1-cell cream keyline over a navy copy of its shape one cell lower
--     (Frame "Drop"): the cream reads on a dark raid, the navy on a bright sky and on a light window; a label is gold in a
--     navy outline. Hover: the keyline turns gold; pressed: gold, and the icon steps down onto its drop; the keyline stays
--     gold while the button's own window (Shop, Settings) is open.
--   * The ScreenGui carries the attributes PillRight / PillBottom (screen px of the pill's right / bottom edge, 0
--     while the gui is disabled): HudController starts a phone battle's TopBand currency row right of PillRight.
--   * A tap on Travel fires Remotes.QuickTravel("Plaza"): the server opens the same portal as Go home, leading to the lobby
--     spawn (GateService.Travel; every refusal, its toast and the cooldown are the server's). No menu: one destination.
--   * Travel shows everywhere Go home works, also at home and on the Arena and Altar islands (getting back to the lobby
--     from there is the point): hidden only in a match (InMatch) and in a battle / dungeon run / the Ring (InBattle),
--     followed through those attributes.
-- Plain Lua 5.1-compatible syntax only. All text goes through Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local NeonKit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit"))

local TopBarController = {}

-- screen px (the top bar is not scaled by the screen factor: it is Roblox's own band)
local K = {
	PILL_H = 40, -- the pill's height in the 58 px band ...
	PILL_MIN_H = 32, -- ... never below this (a thumb)
	-- (Pitch 2 F0 A, look review of finish pass A, major 7: the pills were 36 px tall on phones) on a touch screen the pill
	-- is this tall, so its buttons (the pill less 4) are a 44 px thumb target, still inside Roblox's 58 px band
	PILL_TOUCH_H = 48,
	BTN_W = 44, -- one button's icon area
	LABEL_W = 70, -- a label's width when it cannot be measured
	LABEL_TEXT = 17,
	ICON = 22,
	BTN_ICON_W = 36, -- ... of an icon-only button under a mouse
	DROP = 2, -- (hc-hud3) the icon's navy drop, one cell of its 2 px grain
	OPEN_POLL = 0.25, -- seconds between two looks at whether the lit button's window is still open
	BTN_GAP = 2, -- (mouse; a finger's tap areas stand edge to edge)
	MIN_BTN_W = 30, -- icon-only buttons are squeezed this far at most
	EDGE_PAD = 8, -- right of TopbarInset.Min.X
	FALLBACK_LEFT = 212, -- the first free x on a PC when TopbarInset is not available
	BAND_INSET = 58, -- the top bar's height when the gui inset reads 0
	RIGHT_RESERVE = 72, -- Roblox's right-side buttons when TopbarInset is not available
	SMALL_PHONE = 500, -- icons only when the smaller screen side is at most this
	TRAVEL_GAP = 0.4, -- seconds between two QuickTravel sends (the portal's cooldown is 3 s)
}
TopBarController.K = K

local BUTTONS = {
	{ Id = "Shop", Label = "Shop", Icon = "Shop" },
	{ Id = "Travel", Label = "Travel", Icon = "Travel" },
	{ Id = "Settings", Label = "Settings", Icon = "Settings" },
}

local Colors = Theme.Colors
local WHITE = Colors.White
local NAVY = Colors.PanelBottom or Color3.fromRGB(12, 15, 38)
local SIGN = Theme.Sign

local LocalPlayer = nil
local initialized = false
local gui = nil
local U = { Buttons = {}, Pill = nil }
local S = {
	TravelShown = true,
	LastSend = 0,
	Layout = nil, -- { X, Y, W, H, Labels }
	Open = {}, -- [button id] = true while its window is open
}
local warned = {}

local function warnOnce(key, err)
	if not warned[key] then
		warned[key] = true
		warn("[TopBarController] " .. key .. ": " .. tostring(err))
	end
end

local function safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warnOnce(key, err)
	end
	return ok
end

local function menu()
	local inst = script.Parent:FindFirstChild("MenuController")
	local ok, mod = pcall(function()
		return inst and require(inst)
	end)
	return ok and type(mod) == "table" and mod or nil
end

----------------------------------------------------------------------
-- Geometry (screen px)
----------------------------------------------------------------------
local function viewport()
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize
	if size and size.X >= 2 and size.Y >= 2 then
		return size
	end
	return Vector2.new(1920, 1080)
end

local function topbarInset()
	local ok, rect = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(rect) == "Rect" and rect.Min.X > 0 and rect.Max.X > rect.Min.X then
		return rect
	end
	return nil
end

local function leftEdge()
	local rect = topbarInset()
	if rect then
		return rect.Min.X + K.EDGE_PAD
	end
	return K.FALLBACK_LEFT
end

local function rightLimit(vp)
	local rect = topbarInset()
	if rect then
		return rect.Max.X
	end
	return vp.X - K.RIGHT_RESERVE
end

local function inset()
	local y = 0
	pcall(function()
		y = GuiService:GetGuiInset().Y
	end)
	if not y or y <= 0 then
		return K.BAND_INSET
	end
	return y
end

local function labelWidth(text)
	local ok, bounds = pcall(function()
		return Theme.Measure(text, Theme.Fonts.Button, K.LABEL_TEXT, 1000)
	end)
	if ok and typeof(bounds) == "Vector2" and bounds.X > 0 then
		return math.ceil(bounds.X) + 10
	end
	return K.LABEL_W
end

----------------------------------------------------------------------
-- Travel: everywhere but a match or a battle
----------------------------------------------------------------------
function TopBarController.TravelAllowed()
	if not LocalPlayer then
		return false
	end
	if LocalPlayer:GetAttribute(Config.Attr.InMatch) == true then
		return false
	end
	if LocalPlayer:GetAttribute(Config.Attr.InBattle or "InBattle") ~= nil then
		return false
	end
	return true
end

----------------------------------------------------------------------
-- Layout
----------------------------------------------------------------------
local function writeAttributes()
	if not gui then
		return
	end
	local lay = S.Layout
	local on = gui.Enabled and lay ~= nil
	local right = on and (lay.X + lay.W) or 0
	local bottom = on and (lay.Y + lay.H) or 0
	if gui:GetAttribute("PillRight") ~= right then
		gui:SetAttribute("PillRight", right)
	end
	if gui:GetAttribute("PillBottom") ~= bottom then
		gui:SetAttribute("PillBottom", bottom)
	end
end

local function relayout()
	if not (gui and U.Pill) then
		return
	end
	local vp = viewport()
	local band = inset()
	local touch = UserInputService.TouchEnabled == true
	local h = math.floor(Util.Clamp(band - (touch and 6 or 10), K.PILL_MIN_H, touch and K.PILL_TOUCH_H or K.PILL_H))
	local y = math.max(0, math.floor((band - h) / 2))
	local left = leftEdge()
	local right = rightLimit(vp)
	local shown = {}
	for _, spec in ipairs(BUTTONS) do
		if spec.Id ~= "Travel" or S.TravelShown then
			shown[#shown + 1] = spec
		end
	end
	local n = #shown
	local gap = touch and 0 or K.BTN_GAP
	local function total(widths)
		local sum = (n - 1) * gap
		for _, w in ipairs(widths) do
			sum = sum + w
		end
		return sum
	end
	local labels = math.min(vp.X, vp.Y) > K.SMALL_PHONE
	local widths = {}
	if labels then
		for i, spec in ipairs(shown) do
			widths[i] = K.BTN_W + labelWidth(spec.Label) - 8
		end
		if left + total(widths) > right then
			labels = false
		end
	end
	if not labels then
		local w = touch and K.BTN_W or K.BTN_ICON_W
		if left + n * w + (n - 1) * gap > right then
			w = math.max(K.MIN_BTN_W, math.floor((right - left - (n - 1) * gap) / n))
		end
		for i = 1, n do
			widths[i] = w
		end
	end
	local x = 0
	for _, spec in ipairs(BUTTONS) do
		local b = U.Buttons[spec.Id]
		if b then
			b.Root.Visible = spec.Id ~= "Travel" or S.TravelShown
		end
	end
	for i, spec in ipairs(shown) do
		local b = U.Buttons[spec.Id]
		local w = widths[i]
		b.Root.Position = UDim2.fromOffset(x, 0)
		b.Root.Size = UDim2.fromOffset(w, h)
		b.Label.Visible = labels
		b.CX, b.CY = math.floor((labels and K.BTN_W or w) / 2), math.floor(h / 2)
		b.Paint()
		x = x + w + gap
	end
	local width = total(widths)
	U.Pill.Position = UDim2.fromOffset(left, y)
	U.Pill.Size = UDim2.fromOffset(width, h)
	S.Layout = { X = left, Y = y, W = width, H = h, Labels = labels }
	writeAttributes()
end

-- (hc-hud3) a button's keyline stays gold while its own window is open. No window tells everybody that it closed, so the lit
-- button's window is asked every K.OPEN_POLL s, only while one is lit
local windowOpen -- (id) -> boolean; with the actions below
local function applyOpen()
	local lit = false
	for id, b in pairs(U.Buttons) do
		local on = windowOpen(id)
		lit = lit or on
		if (S.Open[id] == true) ~= on then
			S.Open[id] = on or nil
			b.Paint()
		end
	end
	if lit and not S.Watching then
		S.Watching = true
		task.delay(K.OPEN_POLL, function()
			S.Watching = nil
			safe("open", applyOpen)
		end)
	end
end

-- the Travel button follows TravelAllowed
local function applyTravel()
	local allowed = TopBarController.TravelAllowed()
	if allowed ~= S.TravelShown then
		S.TravelShown = allowed
		relayout()
	end
end

----------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------
-- the one Shop window (lobby shop 16.3: ShopController; the StoreController forwarder in a build without it). Required
-- on use: both are optional and boot after this controller.
local function store()
	for _, name in ipairs({ "ShopController", "StoreController" }) do
		local inst = script.Parent:FindFirstChild(name)
		local ok, mod = pcall(function()
			return inst and require(inst)
		end)
		if ok and type(mod) == "table" and type(mod.Open) == "function" then
			return mod
		end
	end
	return nil
end

-- no tab: the Shop opens on the last tab of this session (the first time Eggs); a second tap closes it
local function onShop()
	local mc = menu()
	if LocalPlayer:GetAttribute(Config.Attr.InMatch) == true then
		if mc and type(mc.Hint) == "function" then
			mc.Hint("The Store is closed during a match.", "info")
		end
		return
	end
	local sc = store()
	if not sc then
		if mc then
			mc.Open("Shop") -- (a build without either: MenuController's own path)
		end
		return
	end
	if type(sc.IsOpen) == "function" and sc.IsOpen() then
		sc.Close()
		return
	end
	sc.Open()
end

local function onSettings()
	local mc = menu()
	if mc and type(mc.OpenSettings) == "function" then
		mc.OpenSettings()
	end
end

function windowOpen(id)
	if id == "Shop" then
		local sc = store()
		return sc ~= nil and type(sc.IsOpen) == "function" and sc.IsOpen() == true
	elseif id == "Settings" then
		-- (the settings panel lives in MainMenuController; its Window() names the panel that is up)
		local inst = script.Parent:FindFirstChild("MainMenuController")
		local ok, holder, name = pcall(function()
			return require(inst).Window()
		end)
		return ok and holder ~= nil and holder.Parent ~= nil and name == "Settings"
	end
	return false
end

-- one destination: the tap asks the server for the portal
local function onTravel()
	if not S.TravelShown or os.clock() - S.LastSend < K.TRAVEL_GAP then
		return
	end
	S.LastSend = os.clock()
	local ok, remote = pcall(Remotes.Get, "QuickTravel")
	if ok and remote then
		remote:FireServer("Plaza")
	end
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function buildButton(parent, spec, order, callback)
	local root = Util.Create("TextButton", {
		Name = "PillButton_" .. spec.Id,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 3,
		Parent = parent,
	})
	local icon = NeonKit.Icon(root, spec.Icon, K.ICON)
	icon.Size = UDim2.fromOffset(K.ICON, K.ICON) -- (the 18 px glyph in its 2 px keyline: every cell on a whole px)
	icon.ZIndex = 4
	icon.TextColor3 = SIGN.Gold
	-- (Pitch 2 item 9 B; P2 icons review r1, major 7: the gear read as a grey smudge on the navy plank) each icon in its
	-- own colours inside a 1-cell cream keyline (the mock-up's top bar), drawn again with it
	local pixelName = icon:GetAttribute("PixelIcon")
	if pixelName then
		icon:SetAttribute("IconKey", SIGN.Tile)
		PixelIcon.Host(icon, pixelName)
	end
	-- the keyline's cells, and the drop: the same cells in navy under the icon, one cell lower (hc-hud3)
	local drop = Util.Create("Frame", {
		Name = "Drop",
		BackgroundTransparency = 1,
		AnchorPoint = icon.AnchorPoint,
		Size = icon.Size,
		ZIndex = 3,
		Parent = root,
	})
	local ring = {}
	local art = icon:FindFirstChild("Icon")
	if art then
		local under = Util.Create("Frame", { Name = "Shape", BackgroundTransparency = 1, Position = art.Position, Size = art.Size, ZIndex = 3, Parent = drop })
		for _, cell in ipairs(art:GetChildren()) do
			if cell:GetAttribute("Ring") then
				ring[#ring + 1] = cell
				Util.Create("Frame", { Name = "Px", BackgroundColor3 = SIGN.NavyLip, BorderSizePixel = 0, Position = cell.Position, Size = cell.Size, ZIndex = 3, Parent = under })
			end
		end
	end
	local label = Theme.Label(spec.Label, "Button", {
		Size = K.LABEL_TEXT,
		Color = SIGN.Gold,
		Props = {
			Name = "Label",
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 4,
		},
	})
	label.Parent = root
	local outline = Util.Create("UIStroke", { Color = SIGN.NavyLip, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, Parent = label })
	PixelIcon.WholeStroke(outline, 2)
	local b = { Root = root, Icon = icon, Drop = drop, Label = label, CX = K.BTN_W / 2, CY = K.PILL_H / 2 }
	local hot, down = false, false
	function b.Paint()
		local key = (hot or down or S.Open[spec.Id]) and SIGN.Gold or SIGN.Tile
		for _, cell in ipairs(ring) do
			cell.BackgroundColor3 = key
		end
		local y = down and K.DROP or 0
		icon.Position = UDim2.fromOffset(b.CX, b.CY + y)
		drop.Position = UDim2.fromOffset(b.CX, b.CY + K.DROP)
		drop.Visible = not down
		label.Position = UDim2.fromOffset(K.BTN_W - 6, y)
		label.Size = UDim2.new(1, -(K.BTN_W - 6), 1, 0)
	end
	b.Fx = NeonKit.AttachFx(root, function(hover, press)
		hot, down = hover, press
		b.Paint()
	end, 1, 1)
	root.Activated:Connect(function()
		safe("pill " .. spec.Id, callback)
		safe("open", applyOpen)
	end)
	CloudUI.Tooltip(root, function()
		return (S.Layout and S.Layout.Labels) and nil or spec.Label
	end)
	return b
end

local function build()
	local pill = Util.Create("Frame", {
		Name = "Pill",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = gui,
	})
	U.Pill = pill
	local actions = { Shop = onShop, Travel = onTravel, Settings = onSettings }
	for i, spec in ipairs(BUTTONS) do
		U.Buttons[spec.Id] = buildButton(pill, spec, i, actions[spec.Id])
	end
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
function TopBarController.GetRect()
	if not (gui and gui.Enabled and U.Pill and U.Pill.Visible) then
		return nil
	end
	local p, s = U.Pill.AbsolutePosition, U.Pill.AbsoluteSize
	return { X0 = p.X, X1 = p.X + s.X, Y0 = p.Y, Y1 = p.Y + s.Y }
end

function TopBarController.Refresh()
	if not initialized then
		return
	end
	S.TravelShown = TopBarController.TravelAllowed()
	relayout()
end

function TopBarController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	gui = CloudUI.NewScreenGui("NimbusTopBar", 21)
	gui.IgnoreGuiInset = true
	build()
	S.TravelShown = TopBarController.TravelAllowed()
	relayout()

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		safe("relayout", relayout)
	end)
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		safe("enabled", writeAttributes)
	end)
	-- (a window opened by somebody else: the egg machines, the menu)
	local mc = menu()
	if mc and type(mc.WindowOpened) == "table" and type(mc.WindowOpened.Connect) == "function" then
		mc.WindowOpened:Connect(function()
			task.defer(safe, "open", applyOpen)
		end)
	end
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
			safe("inset", relayout)
		end)
	end)
	for _, attr in ipairs({ Config.Attr.InMatch, Config.Attr.InBattle or "InBattle" }) do
		LocalPlayer:GetAttributeChangedSignal(attr):Connect(function()
			safe("travel", applyTravel)
		end)
	end
end

return TopBarController
