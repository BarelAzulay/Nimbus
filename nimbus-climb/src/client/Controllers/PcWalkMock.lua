-- PcWalkMock.lua: PITCH 8 MOCK-UP, topic 3 (branch hc-pcwalk, owner words 91: "then lets make them look good on pc too").
-- NOT the final build, never merge it.
--
-- One switch: the attribute workspace.PcWalk. No attribute (or "A") = the game as it is.
--   B  the phone's family, same places     C  one foot bar with key letters
--   with "+" after it:  words (the first visits' words)   letters (C's key letters on B's keys)   fold (the menu folded)
--   card (the goal's card open, as after a click on the goal line)   states (a row of one key's looks in the middle, for the close-up)
-- The keys, chips and words are the game's own client/UI/RoundKey; every number, word and state is read from the live HUD,
-- whose own parts are then hidden. Unit u = 1 px of a 720 px tall screen; one UIScale S (1 / 1.5 / 2) makes the px, all
-- whole (every number here is even). The keys do nothing: a picture, not a build. PC only.
-- Plain Lua 5.1 syntax only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local RoundKey = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("RoundKey"))
local SIGN = Theme.Sign
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local M = {}
local C = {} -- this pass: Root, W and H (u), S, T (text, u), opts
local BAND = 58 -- Roblox's top band, px at every PC size
local MENU = { { "Pets", "Pets", "paw", "P" }, { "Index", "Index", "book", "B" }, { "Spot", "Home", "house", "H" }, { "Stats", "Stats", "stats", "M" } }
local hidden = {}

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function rect(g, name, x, y, w, h, color, t, z)
	return make("Frame", { Name = name, BackgroundColor3 = color, BackgroundTransparency = t or 0, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 2 }, g)
end

-- a named group (the cover tool reads the name)
local function group(name)
	return make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 0), ZIndex = 2 }, C.Root)
end

local function find(guiName, ...)
	local o = LocalPlayer.PlayerGui:FindFirstChild(guiName)
	for _, n in ipairs({ ... }) do
		o = o and o:FindFirstChild(n)
	end
	return o
end

local function shown(o)
	while o and o:IsA("GuiObject") do
		if not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o ~= nil and (not o:IsA("ScreenGui") or o.Enabled)
end

local function hide(o)
	if o and o.Visible then
		o.Visible = false
		hidden[o] = true
	end
end

-- text: whole px on the screen (14.4 / 18 / 24), so C.T = px / S
local function textW(s)
	local l = Theme.Label(tostring(s), "Heading", { Size = C.T * C.S })
	l.TextSize, l.TextWrapped, l.Size = C.T * C.S, false, UDim2.fromOffset(2000, 60)
	l.Parent = C.Gui
	local w = l.TextBounds.X
	l:Destroy()
	return 2 * ceil((w / C.S + 2) / 2)
end

local function text(g, name, s, x, y, w, h, o)
	o = o or {}
	local l = RoundKey.Text(g, name, s, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextColor3 = o.color or SIGN.Stone,
		TextXAlignment = Enum.TextXAlignment[o.xa or "Left"], TextYAlignment = Enum.TextYAlignment.Center, ZIndex = o.z or 6 })
	l.TextSize = C.T
	l.Outline.Thickness = (C.S > 1 and 2 or 1) / C.S
	if o.plain then
		l.Outline:Destroy()
	end
	return l
end

local function word(g, s, x, y, side)
	local w = textW(s) + 10
	if side == "left" then
		x = x - w
	elseif side == "up" then
		w = textW(s) + 4
		x = x - w / 2
	end
	RoundKey.Chip(g, "Word", x, y, w, 20, 4)
	text(g, "WordText", s, x, y, w, 20, { xa = "Center" })
end

-- the letter of the key to press: a small solid keycap
local function tag(g, letter, x, y)
	local w = 20
	rect(g, "TagEdge", x + 2, y, w - 4, 20, SIGN.Wood, 0, 9)
	rect(g, "TagEdge", x, y + 2, w, 16, SIGN.Wood, 0, 9)
	rect(g, "TagFace", x + 2, y + 2, w - 4, 16, SIGN.Navy, 0, 10)
	text(g, "TagLetter", letter, x, y, w, 20, { xa = "Center", plain = true, z = 11 })
end

local function key(g, name, x, y, d, o)
	local k = RoundKey.New(g, { Name = name, D = d, Tap = d, Role = o.Role or SIGN.StoneLip, Icon = o.Icon, IconPx = 18, Own = o.Own ~= false })
	k:Place(x + d / 2, y + d / 2)
	if o.Down then
		k.Down = true
	end
	k:Set(o.State or {})
	return k
end

----------------------------------------------------------------------
-- the parts
----------------------------------------------------------------------
local function tileState(id)
	local entry = find("NimbusMenu", "MenuColumn", "Entry_" .. id)
	local b = entry and entry:FindFirstChild("MenuButton_" .. id)
	if not b then
		return {}
	end
	local badge = b:FindFirstChild("Badge", true)
	local pay = b:GetAttribute("Pay") == true
	return { Look = b:GetAttribute("Disabled") == true and "off" or "ready", Badge = (badge and badge.Visible) and "bang" or (pay and "pay" or nil), Halo = pay }
end

local function menu()
	local col = find("NimbusMenu", "MenuColumn")
	if not shown(col) then
		return
	end
	local foot = C.opts.C
	local vit = find("NimbusHud", "BottomLeft", "Vitals", "Body")
	local fold = C.opts.fold
	local g, f = group("Menu"), group("Fold")
	local x, y, fx, fy
	if foot then
		x = 2 * floor((vit.AbsolutePosition.X + C.In.X) / C.S / 2) - 12 - 36 - 3 * 48
		y = C.H - 48
		fx, fy = (fold and x + 3 * 48 + 4 or x - 44), y + 4
	else
		x, y = C.opts.letters and 20 or 12, 2 * floor((0.54 * C.H - 84) / 2 + 0.5) -- (20: the letter tags 10 u off the screen's edge)
		fx, fy = x + 2, fold and y + 3 * 44 + 2 or y + 4 * 44
	end
	if not fold then
		for i, m in ipairs(MENU) do
			local kx, ky = foot and x + (i - 1) * 48 or x, foot and y or y + (i - 1) * 44
			key(g, "Key_" .. m[2], kx, ky, 36, { Icon = m[3], State = tileState(m[1]) })
			if foot or C.opts.letters then
				tag(g, m[4], kx - (foot and 12 or 10), ky - (foot and 12 or 6))
			end
			if C.opts.words then
				if foot then
					word(g, m[2], kx + 18, ky - 36, "up")
				else
					word(g, m[2], kx + 42, ky + 8)
				end
			end
		end
	end
	key(f, "Key_Fold", fx, fy, 32, { Icon = fold and (foot and "left" or "arrow") or (foot and "arrow" or "left"), Own = false })
	hide(col)
end

-- -> the foot of the last chip
local function wallet()
	local cur = find("NimbusHud", "TopRight", "Currency")
	local top = BAND / C.S + 12
	local n = 0
	if shown(cur) then
		local g = group("Wallet")
		local rows = {}
		for _, it in ipairs({ { "Cash", "note" }, { "Gems", "gem" }, { "Tokens", "token" } }) do
			local row = cur:FindFirstChild("Currency_" .. it[1])
			local amount = row and row.Visible and row:FindFirstChild("Amount", true)
			if amount then
				local run = row:FindFirstChild("RunChip", true)
				local plus = run and run.Visible and run:FindFirstChild("Run")
				rows[#rows + 1] = { It = it, Text = amount.Text, Plus = plus and plus.Text or nil }
			end
		end
		for _, r in ipairs(rows) do
			local pw = r.Plus and textW(r.Plus) or 0
			local w = max(84, 24 + textW(r.Text) + 8) + (pw > 0 and pw + 6 or 0)
			local x, y = C.W - 12 - w, top + n * 26
			RoundKey.Chip(g, "Chip", x, y, w, 22, 2)
			local coin = PixelIcon.New(g, r.It[2], 18, PixelIcon.Own)
			coin.Position = UDim2.fromOffset(x + 2, y + 2)
			coin.ZIndex = 5
			text(g, "Amount", r.Text, x + 24, y, w - 32, 22, { xa = "Right" }) -- (as on the phone: the number at the right end)
			if r.Plus then
				text(g, "Run", r.Plus, x + 24, y, pw, 22, { color = SIGN.Gold })
			end
			n = n + 1
		end
		hide(cur)
	end
	return top + max(1, n) * 26 - 4
end

local function gift(top)
	local b = find("NimbusDaily", "GiftsButton")
	if not shown(b) then
		return
	end
	local g = group("Gift")
	local pip, bar = b:FindFirstChild("Pip"), b:FindFirstChild("PlayBar", true)
	local on, all = 0, 0
	for _, s in ipairs(bar and bar:GetChildren() or {}) do
		all = all + 1
		if s.BackgroundColor3 == SIGN.Gold or s.BackgroundColor3 == SIGN.GoldLip then
			on = on + 1
		end
	end
	local x, y = C.W - 12 - 32, top + 8
	local letters = C.opts.C or C.opts.letters
	if C.opts.C then
		local vit = find("NimbusHud", "BottomLeft", "Vitals", "Body")
		x, y = 2 * ceil((vit.AbsolutePosition.X + C.In.X + vit.AbsoluteSize.X) / C.S / 2) + 16, C.H - 44
	elseif letters then
		y = y + 6
	end
	key(g, "Key_Gift", x, y, 32, { Role = SIGN.Roof, Icon = "gift", State = { Lit = all > 0 and floor(on / all * 8 + 1e-6) or nil, Badge = (pip and pip.Visible) and "bang" or nil } })
	if letters then
		tag(g, "G", x - 12, y - (C.opts.C and 12 or 6))
	end
	if C.opts.words then
		if C.opts.C then
			word(g, "Gift", x + 16, y - 40, "up")
		else
			word(g, "Gift", x - (letters and 16 or 6), y + 6, "left")
		end
	end
	hide(b)
end

local function goal()
	local panel = find("NimbusTutorial", "TutorialPanel")
	local strip = panel and panel:FindFirstChild("QuestStrip", true)
	local title, count = strip and strip:FindFirstChild("QuestTitle", true), strip and strip:FindFirstChild("QuestCount", true)
	if C.opts.card and panel then -- (today's own card stays; it stands right of the menu's words, as it stands right of the tiles today)
		local menuRight = (12 + 42 + textW("Index") + 10 + 8) * C.S
		local dx = menuRight - panel.AbsolutePosition.X
		if dx > 0 and BAND + panel.AbsolutePosition.Y + panel.AbsoluteSize.Y > (2 * floor((0.54 * C.H - 84) / 2 + 0.5)) * C.S then
			panel.Position = panel.Position + UDim2.fromOffset(ceil(dx), 0)
		end
		return
	end
	if not (title and count and shown(panel)) then
		return
	end
	local g = group("Goal")
	local cw = textW(count.Text)
	local w = min(244, 28 + textW(title.Text) + 12 + cw + 8 + 24)
	local x, y = 2 * floor((C.W - w) / 4), BAND / C.S + 4
	RoundKey.Chip(g, "Line", x, y, w, 24, 2)
	local cloud = PixelIcon.New(g, "cloud", 18, SIGN.Stone)
	cloud.Position = UDim2.fromOffset(x + 4, y + 2)
	cloud.ZIndex = 5
	local t = text(g, "Title", title.Text, x + 28, y, w - 28 - 6 - cw - 32, 20)
	t.TextTruncate = Enum.TextTruncate.AtEnd
	text(g, "Count", count.Text, x + w - 32 - cw, y, cw, 20, { xa = "Right", color = SIGN.Gold })
	local a, b = count.Text:match("(%d+)/(%d+)")
	rect(g, "Track", x + 4, y + 20, w - 32, 2, SIGN.NavyLip, 0.2, 4)
	rect(g, "Done", x + 4, y + 20, max(2, 2 * floor((w - 32) * (tonumber(a) or 0) / max(1, tonumber(b) or 1) / 2)), 2, SIGN.Gold, 0, 5)
	-- today's "+" stays, at the line's right end. The whole line is one button, 32 u high (from the band's edge down): it opens
	-- Nimbus' card in one click, as the "+" does today
	local px, py = x + w - 22, y + 2
	rect(g, "PlusEdge", px, py, 20, 20, SIGN.Wood, 0, 5)
	rect(g, "PlusFace", px + 2, py + 2, 16, 16, SIGN.Stone, 0, 6)
	rect(g, "PlusLip", px + 2, py + 16, 16, 2, SIGN.StoneLip, 0, 7)
	rect(g, "Plus", px + 4, py + 8, 12, 4, SIGN.Text, 0, 8)
	rect(g, "Plus", px + 8, py + 4, 4, 12, SIGN.Text, 0, 8)
	make("TextButton", { Name = "LineClick", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y - 4), Size = UDim2.fromOffset(w, 32), ZIndex = 12 }, g)
	hide(panel)
end

-- one key's looks side by side (the close-up sheet)
local function states()
	local g = group("States")
	local list = { { "At rest", {} }, { "Mouse over", { Down = true } }, { "Open", { State = { Look = "on" } } }, { "New here", { State = { Badge = "bang" } } },
		{ "You can buy", { State = { Badge = "pay", Halo = true } } }, { "Closed now", { State = { Look = "off" } } } }
	local step = 104
	local x0, y = 2 * floor((C.W - step * #list) / 4), 2 * floor(C.H / 4)
	for i, s in ipairs(list) do
		local x = x0 + (i - 1) * step + step / 2 - 18
		s[2].Icon = "house"
		key(g, "State_" .. i, x, y, 36, s[2])
		if C.opts.C or C.opts.letters then
			tag(g, "H", x - 12, y - 12)
		end
		word(g, s[1], x + 18, y + 48, "up")
	end
end

----------------------------------------------------------------------
-- one pass
----------------------------------------------------------------------
function M.Apply()
	local opts, on = {}, false
	for w in tostring(workspace:GetAttribute("PcWalk") or ""):gmatch("[^%+]+") do
		opts[w] = true
		on = on or w == "B" or w == "C"
	end
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local gui = pg and pg:FindFirstChild("NimbusPcWalk")
	if gui then
		gui:ClearAllChildren()
	end
	for o in pairs(hidden) do
		if o.Parent then
			o.Visible = true
		end
		hidden[o] = nil
	end
	if not on or not pg or UserInputService.TouchEnabled then
		return false
	end
	gui = gui or make("ScreenGui", { Name = "NimbusPcWalk", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 14, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	local s = vp.Y < 900 and 1 or (vp.Y < 1260 and 1.5 or 2)
	C = { S = s, W = vp.X / s, H = vp.Y / s, T = (vp.Y < 900 and 14.4 or (vp.Y < 1260 and 18 or 24)) / s, opts = opts, Gui = gui, In = Vector2.new(0, 0) }
	C.Root = make("Frame", { Name = "Root", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(C.W, C.H) }, gui)
	make("UIScale", { Name = "S", Scale = s }, C.Root)
	menu()
	gift(wallet())
	goal()
	if opts.states then
		states()
	end
	return true
end

function M.Init()
	local at = 0
	RunService.Heartbeat:Connect(function()
		if workspace:GetAttribute("PcWalk") and os.clock() - at > 0.1 then
			at = os.clock()
			local ok, err = pcall(M.Apply)
			if not ok and M.said ~= err then
				M.said = err
				warn("[PcWalkMock] " .. tostring(err))
			end
		end
	end)
end

return M
