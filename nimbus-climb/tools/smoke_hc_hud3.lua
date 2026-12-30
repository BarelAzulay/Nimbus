-- smoke_hc_hud3.lua: the held-calls lane `hc-hud3` (owner decisions 88 to 90, .superpowers/held-calls/WAVE_hc-hud3.md). Phone
-- world (registered on its own hc(...) line in tools/smoke.py as `mobile`; at() sets the screen and the input of each case).
-- Milestone 1:
--   hc_h3_bar_plain     Shop / Travel / Settings stand in Roblox's top band with nothing drawn behind them (no plank, edge or
--                       lip); each has a 44 px tap area or more on touch, none on another; PillRight / PillBottom / GetRect
--                       are the box of those areas, narrower than before; two buttons in a match and in a battle
--   hc_h3_bar_looks     the icon in its cream keyline over its navy drop; hover and press turn the keyline gold, a press
--                       steps it down; gold while the button's own window is open, cream again when it closes
--   hc_h3_bar_follow    the band's money row starts right beside the buttons; the walking moneys keep off them
--   hc_h3_touchpad      UI/TouchPad: the real jump button when it is sane, else Roblox's numbers; late, gone, moved, held;
--                       the ring of keys' places: 44 px each, apart, off the jump button, the stick and the band
--   hc_h3_menu          four round menu keys on touch, their places and tap squares; never folded away
--   hc_h3_menu_states   gold for an open window and the tutorial's target, the "!" block, grey Home in a match
--   hc_h3_words         the first visits' words, gone afterwards
--   hc_h3_wallet        the see-through money chips: place, size, whole numbers, "+7", gold while counting; published box
--   hc_h3_gift          the round Gift key: place, badge, the play clock on its edge, hidden in a match
--   hc_h3_goal          the thin goal line: place, whole words, the tap that brings the strip for 5 s and its card
--   hc_h3_goal_aside    the line gives way to a toast and to a docked window, and is back after them
--   hc_h3_watch         beside a watched battle's card: a low phone's keys two by two, no words
--   hc_h3_panel         the match card off the round keys, the thumbstick's ring, RUN and DASH
--   hc_h3_pc            (the PC world) the walking screen of a PC is as before
--   hc_h3_clear         no two parts of the walking screen on each other, at every touch size; no scale over a round key
-- Red on 1875233a: .superpowers/held-calls/evidence/hud3/. Plain Lua 5.1 syntax only; mock clock only; the screen, the
-- input and the state are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

if (ARGS and ARGS.context or "server") == "server" then
	return {}
end

local S = {}
local KC = _G.KC
local UIS = game:GetService("UserInputService")
local lp = game:GetService("Players").LocalPlayer
local FLOOR = 14.4 -- screen px, the phones' smallest text

local function req(path)
	local inst = Mock.GetPath(path)
	local ok, mod = false, nil
	if inst then
		ok, mod = pcall(require, inst)
	end
	return (ok and type(mod) == "table") and mod or nil
end
local function shared(name)
	return req(ROOTS.shared .. "/" .. name)
end
local function client(path)
	return req(ROOTS.client .. "/" .. path)
end
local function pg()
	return lp:FindFirstChildOfClass("PlayerGui")
end
-- an object's box in screen px (Roblox's top bar included)
local function rect(obj)
	local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
	local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
end
local function show(r)
	return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
end
local function shown(obj)
	local cur = obj
	while cur and not cur:IsA("LayerCollector") do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		end
		cur = cur.Parent
	end
	return cur ~= nil and (not cur:IsA("ScreenGui") or cur.Enabled)
end
local function scaleOf(o)
	local s, cur = 1, o
	while cur and not cur:IsA("LayerCollector") do
		if cur:IsA("GuiObject") then
			for _, c in ipairs(cur:GetChildren()) do
				if c:IsA("UIScale") and c.Scale > 0 then
					s = s * c.Scale
				end
			end
		end
		cur = cur.Parent
	end
	return s
end
-- Theme.Measure at real widths for one-line texts (smoke_hc_hud.lua's rule); returns the function that puts the mock's back
local function measureReal()
	local Theme = shared("Theme")
	local mockMeasure = Theme.Measure
	Theme.Measure = function(text, role, size, width)
		if (tonumber(width) == nil or tonumber(width) >= 4096) and not tostring(text):find("\n") then
			local font, spare = role, 1
			text = tostring(text or "")
			if type(role) == "string" and Theme.Fonts[role] then
				font, spare = Theme.Fonts[role], Theme.MeasureSpare[role] or 1
				if Theme.CapsRoles[role] then
					text = Theme.Caps(text)
				end
			end
			local w = typeof(font) == "EnumItem" and SmokeCommon.RealWidth(text, tonumber(size) or 14, font, true) or nil
			if w then
				return Vector2.new(math.ceil(w * spare), tonumber(size) or 14)
			end
		end
		return mockMeasure(text, role, size, width)
	end
	return function()
		Theme.Measure = mockMeasure
	end
end

-- { width, height, touch }
local SIZES = { { 640, 360, true }, { 667, 375, true }, { 780, 360, true }, { 844, 390, true }, { 568, 320, true }, { 360, 640, true }, { 390, 844, true },
	{ 1024, 768, true }, { 1280, 720, false }, { 1920, 1080, false } }
local function only(touch)
	local out = {}
	for _, s in ipairs(SIZES) do
		if s[3] == touch then
			out[#out + 1] = s
		end
	end
	return out
end
local function gui(name)
	return pg():FindFirstChild(name)
end
local function find(name, part)
	local g = gui(name)
	return g and g.Enabled and g:FindFirstChild(part, true) or nil
end
-- an icon's drawn cells, screen px
local function inkOf(icon)
	local out
	for _, c in ipairs(icon and icon:GetDescendants() or {}) do
		if c:IsA("GuiObject") and c.AbsoluteSize.X > 0 and c.BackgroundTransparency < 1 then
			local r = rect(c)
			out = out and { X = math.min(out.X, r.X), Y = math.min(out.Y, r.Y), R = math.max(out.R, r.R), B = math.max(out.B, r.B) } or r
		end
	end
	return out
end
local function tutorial(index)
	local Steps = shared("TutorialSteps").Steps
	local n = #Steps
	if not index then
		KC.toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		return
	end
	local step = Steps[index]
	KC.toClient("TutorialState", { Step = index, Total = n, Id = step.Id, Title = step.Title, Text = tostring(step.Text or ""), Target = step.Target,
		Chapter = step.Chapter or 1, CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, Gift = false, Done = false, Completed = false,
		Skipped = false, Reward = 0 })
end
local function lobby()
	local Config = shared("Config")
	lp:SetAttribute(Config.Attr.InMatch, false)
	lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
	KC.toClient("MatchState", nil)
	KC.toClient("PartyState", nil)
	client("Controllers/MainMenuController").CloseWindows()
	for _, name in ipairs({ "MenuController", "ShopController", "DailyController" }) do
		local c = client("Controllers/" .. name)
		if c and type(c.Close) == "function" then
			pcall(c.Close, true)
		end
	end
	tutorial(nil)
end
local function match()
	lp:SetAttribute(shared("Config").Attr.InMatch, true)
	KC.toClient("MatchState", KC.matchState({}))
	KC.advance(1.5)
end
local function money(cash, gems, tokens)
	local A = shared("Config").Attr
	lp:SetAttribute(A.Cash, cash)
	lp:SetAttribute(A.Gems, gems)
	lp:SetAttribute(A.Tokens, tokens)
end
-- runs fn(tag, W, H) in the lobby at a screen size and input, a phone's real top band, Theme.Measure at real widths
local function at(s, label, fn)
	local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, Mock.TopbarInset, Mock.TopInset }
	local A = shared("Config").Attr
	local wallet = { lp:GetAttribute(A.Cash), lp:GetAttribute(A.Gems), lp:GetAttribute(A.Tokens) }
	local restore = measureReal()
	client("Controllers/TutorialController").Line.OPEN = 5 -- (the older lists hold the strip open)
	Mock.TopInset = 58
	Mock.TopbarInset = s[3] and Rect.new(112, 0, s[1] - 72, 58) or nil
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = s[3], not s[3], not s[3]
	Mock.SetViewport(s[1], s[2])
	client("Controllers/TopBarController").Refresh()
	money(nil, nil, 1250)
	lobby()
	KC.advance(1.6)
	local tag = fmt("h3 %s %dx%d", label, s[1], s[2])
	local ok, err = pcall(fn, tag, s[1], s[2])
	T.check(ok, tag .. ": the check ran", tostring(err))
	lobby()
	restore()
	money(wallet[1], wallet[2], wallet[3])
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
	Mock.TopbarInset, Mock.TopInset = old[6], old[7]
	Mock.SetViewport(old[1], old[2])
	KC.advance(0.6)
end
local function over(a, b)
	return math.min(a.R, b.R) - math.max(a.X, b.X) > 0.05 and math.min(a.B, b.B) - math.max(a.Y, b.Y) > 0.05
end
-- every two of `list` ({ name, rect }) stand apart
local function apart(tag, list)
	local bad = {}
	for i = 1, #list do
		for j = i + 1, #list do
			if over(list[i][2], list[j][2]) then
				bad[#bad + 1] = fmt("%s %s / %s %s", list[i][1], show(list[i][2]), list[j][1], show(list[j][2]))
			end
		end
	end
	T.check(#list >= 2 and #bad == 0, tag .. ": nothing lies on another", table.concat(bad, "; "))
end
local function drawn(d)
	return (d.BackgroundTransparency < 1 and d.AbsoluteSize.X > 0) or d:FindFirstChildOfClass("UIStroke") ~= nil
end
-- a text at the floor, whole in its box at its real width
local function whole(tag, label)
	local px = label.TextSize * scaleOf(label)
	local w = SmokeCommon.RealWidth(label.Text, px, label.Font, true) or 0
	T.check(px >= FLOOR - 0.01 and w <= label.AbsoluteSize.X + 0.5, tag .. ": '" .. label.Text .. "' is at the text floor and whole", fmt("%.1f px, %.1f in %.1f", px, w, label.AbsoluteSize.X))
end

----------------------------------------------------------------------------------------------------
-- the top bar
----------------------------------------------------------------------------------------------------
local BAR = { "Shop", "Travel", "Settings" }
local function barButtons()
	local out = {}
	for _, id in ipairs(BAR) do
		local b = find("NimbusTopBar", "PillButton_" .. id)
		if b and shown(b) then
			out[#out + 1] = b
		end
	end
	return out
end

S.hc_h3_bar_plain = guarded("hc_h3_bar_plain", function()
	local TB = client("Controllers/TopBarController")
	for _, s in ipairs(SIZES) do -- (the bar reads the input live: a PC here too)
		at(s, "bar plain", function(tag, W)
			local function look(where, count, widest)
				local t = tag .. " " .. where
				local bar = gui("NimbusTopBar")
				local pill = bar and bar:FindFirstChild("Pill")
				if not T.check(pill ~= nil and shown(pill), t .. ": the buttons show") then
					return
				end
				-- owner decision 90: nothing but the buttons
				local behind = {}
				for _, d in ipairs(pill:GetDescendants()) do
					if d:IsA("GuiObject") and shown(d) and drawn(d) and not (d:FindFirstAncestor("Icon") or d:FindFirstAncestor("Drop") or d.Name == "Label") then
						behind[#behind + 1] = d.Name
					end
				end
				T.check(pill.BackgroundTransparency >= 1 and pill:FindFirstChildOfClass("UIStroke") == nil and #behind == 0,
					t .. ": no plank, edge or plate behind the buttons", table.concat(behind, ","))
				local btns = barButtons()
				T.eq(#btns, count, t .. ": the buttons there")
				local list, box = {}, nil
				for _, b in ipairs(btns) do
					local r = rect(b)
					list[#list + 1] = { b.Name, r }
					box = box and { X = math.min(box.X, r.X), Y = math.min(box.Y, r.Y), R = math.max(box.R, r.R), B = math.max(box.B, r.B) } or r
					local small = s[3] and 44 or 30
					T.check(r.R - r.X >= small and r.B - r.Y >= math.min(small, 40) and r.Y >= 0 and r.B <= 58, t .. ": " .. b.Name .. " has its tap area in the band", show(r))
				end
				apart(t, list)
				local g = TB.GetRect()
				T.check(math.abs(bar:GetAttribute("PillRight") - box.R) < 0.5 and math.abs(bar:GetAttribute("PillBottom") - box.B) < 0.5
					and math.abs(g.X0 - box.X) < 0.5 and math.abs(g.X1 - box.R) < 0.5 and math.abs(g.Y0 - box.Y) < 0.5,
					t .. ": the published box is the buttons'", show(box) .. " / " .. tostring(bar:GetAttribute("PillRight")))
				if s[3] and s[1] < 1000 then
					T.eq(box.R - box.X, widest, t .. ": narrower than the plank was (144 / 98)")
					T.check(box.X >= 112 and box.R <= W - 72, t .. ": between Roblox's own buttons", show(box))
				end
			end
			look("walking", 3, 132)
			match()
			look("match", 2, 88)
			lobby()
			lp:SetAttribute("InBattle", "raid")
			KC.advance(0.3)
			look("battle", 2, 88)
		end)
	end
	KC.flushErrors("hc_h3_bar_plain")
end)

local function ringColour(b)
	local c = nil
	for _, d in ipairs(b:FindFirstChild("Icon"):GetDescendants()) do
		if d:GetAttribute("Ring") then
			c = d.BackgroundColor3
		end
	end
	return c
end

S.hc_h3_bar_looks = guarded("hc_h3_bar_looks", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs({ SIZES[1], SIZES[9], SIZES[10] }) do
		at(s, "bar looks", function(tag)
			for _, id in ipairs(BAR) do
				local b = find("NimbusTopBar", "PillButton_" .. id)
				local icon, drop = b:FindFirstChild("Icon"), b:FindFirstChild("Drop")
				local t = tag .. " " .. id
				T.check(ringColour(b) == SIGN.Tile, t .. ": the icon in its cream keyline")
				local navy, n = true, 0
				for _, d in ipairs(drop and drop:GetDescendants() or {}) do
					if d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
						n = n + 1
						navy = navy and d.BackgroundColor3 == SIGN.NavyLip
					end
				end
				local a, d = inkOf(icon), inkOf(drop)
				if not T.check(n > 0 and navy and a ~= nil and d ~= nil and math.abs(d.Y - a.Y - 2) < 0.01 and math.abs(d.X - a.X) < 0.01, t .. ": its navy drop one cell lower", show(a) .. " / " .. show(d)) then
					return
				end
				T.check(a.X == math.floor(a.X) and a.Y == math.floor(a.Y), t .. ": on whole px", show(a))
				local y = a.Y
				Mock.FireSignal(b, "MouseEnter", 1, 1)
				KC.advance(0.2)
				T.check(ringColour(b) == SIGN.Gold, t .. ": hover turns the keyline gold")
				Mock.FireSignal(b, "MouseButton1Down", 1, 1)
				KC.advance(0.2)
				T.check(ringColour(b) == SIGN.Gold and inkOf(icon).Y == y + 2 and not shown(drop), t .. ": a press steps it down onto its drop")
				Mock.FireSignal(b, "MouseLeave", 1, 1)
				KC.advance(0.2)
				T.check(ringColour(b) == SIGN.Tile and inkOf(icon).Y == y and shown(drop), t .. ": and back")
				local label = b:FindFirstChild("Label")
				if shown(label) then
					local edge = label:FindFirstChildOfClass("UIStroke")
					T.check(edge ~= nil and edge.Thickness == 2 and edge.Color == SIGN.NavyLip, t .. ": the word in a navy outline of whole px")
					whole(t, label)
				end
			end
			-- its own window open
			local Shop, MM = client("Controllers/ShopController"), client("Controllers/MainMenuController")
			local shop, gear = find("NimbusTopBar", "PillButton_Shop"), find("NimbusTopBar", "PillButton_Settings")
			Mock.Click(shop)
			KC.advance(0.4)
			T.check(Shop.IsOpen() and ringColour(shop) == SIGN.Gold and ringColour(gear) == SIGN.Tile, tag .. ": the open Shop's button stays gold, only that one")
			Shop.Close()
			KC.advance(0.6)
			T.check(ringColour(shop) == SIGN.Tile, tag .. ": cream again when the Shop closes by itself")
			Mock.Click(gear)
			KC.advance(0.4)
			T.check(select(2, MM.Window()) == "Settings" and ringColour(gear) == SIGN.Gold, tag .. ": the open Settings' button stays gold")
			MM.CloseWindows()
			KC.advance(1)
			T.check(MM.Window() == nil and ringColour(gear) == SIGN.Tile, tag .. ": and cream when it has closed", tostring(MM.Window()))
		end)
	end
	KC.flushErrors("hc_h3_bar_looks")
end)

S.hc_h3_bar_follow = guarded("hc_h3_bar_follow", function()
	for _, s in ipairs({ SIZES[1], SIZES[4] }) do
		at(s, "bar follow", function(tag)
			money(48200, nil, 1250)
			lp:SetAttribute("InBattle", "raid")
			KC.advance(1.2)
			local row = find("NimbusHud", "Currency")
			local bar = gui("NimbusTopBar")
			local right = 0
			for _, b in ipairs(barButtons()) do
				right = math.max(right, rect(b).R)
			end
			T.check(row ~= nil and shown(row) and gui("NimbusHud"):GetAttribute("CurrencyMode") == "TopBand", tag .. ": (setup) the money row in the band")
			T.check(rect(row).X >= right + 4 and rect(row).X <= right + 12, tag .. ": the band's money row starts right beside the buttons", show(rect(row)) .. " / " .. right)
			T.check(find("NimbusHud", "Currency_Tokens").Body.Visible, tag .. ": ...in stone as before (the boss line's own lane)")
			lp:SetAttribute("InBattle", nil)
			KC.advance(1.2)
			local walking = {}
			for _, b in ipairs(barButtons()) do
				walking[#walking + 1] = { b.Name, rect(b) }
			end
			walking[#walking + 1] = { "money", rect(row) }
			apart(tag .. " walking (" .. bar.Name .. ")", walking)
		end)
	end
	KC.flushErrors("hc_h3_bar_follow")
end)

----------------------------------------------------------------------------------------------------
-- UI/TouchPad
----------------------------------------------------------------------------------------------------
S.hc_h3_touchpad = guarded("hc_h3_touchpad", function()
	local TP = client("UI/TouchPad")
	if not T.check(TP ~= nil, "h3 touchpad: UI/TouchPad is there") then
		return
	end
	local ALL = { Fight = true, Helpers = 2, Cheer = true, Back = true }
	local old = gui("TouchGui")
	if old then
		old.Name = "TouchGuiAside"
	end
	local function jumpButton(x, y, size)
		local g = Instance.new("ScreenGui")
		g.Name, g.IgnoreGuiInset = "TouchGui", true
		local f = Instance.new("Frame")
		f.Name, f.Size, f.Parent = "TouchControlFrame", UDim2.fromScale(1, 1), g
		local b = Instance.new("ImageButton")
		b.Name, b.Position, b.Size, b.Parent = "JumpButton", UDim2.fromOffset(x, y), UDim2.fromOffset(size, size), f
		g.Parent = pg()
		return g, b
	end
	for _, s in ipairs(only(true)) do
		at(s, "touchpad", function(tag, W, H)
			local J = TP.Jump()
			local size = W == 1024 and 120 or 70
			T.check(J.Size == size and J.X0 == W - 1.5 * size - 10 and not J.Measured, tag .. ": with no button of Roblox's yet, its usual place", fmt("%d at %d,%d", J.Size, J.X0, J.Y0))
			local function ringOk(t)
				local P, jump, stick = TP.Spots(ALL), TP.Jump(), TP.Stick()
				local list = { { "jump", { X = jump.X0, Y = jump.Y0, R = jump.X1, B = jump.Y1 } }, { "stick", { X = stick.X0, Y = stick.Y0, R = stick.X1, B = stick.Y1 } },
					{ "band", { X = 0, Y = 0, R = W, B = 58 } } }
				local n = 0
				for name, k in pairs(P) do
					n = n + 1
					local r = { X = k.CX - k.Tap / 2, Y = k.CY - k.Tap / 2, R = k.CX + k.Tap / 2, B = k.CY + k.Tap / 2 }
					T.check(k.Tap >= 44 and k.D % 2 == 0 and k.Tap % 2 == 0 and r.X >= 0 and r.R <= W and r.Y >= 58 and r.B <= H, t .. ": " .. name .. " is a thumb's size and on the screen", show(r))
					list[#list + 1] = { name, r }
				end
				T.eq(n, 7, t .. ": seven keys")
				apart(t, list)
				return P
			end
			local P = ringOk(tag)
			if W == 640 then
				local want = { ATTACK = { 491, 305 }, DASH = { 560, 236 }, RUN = { 503, 248 }, H1 = { 439, 313 }, H2 = { 393, 313 }, CHEER = { 347, 313 }, BACK = { 42, 234 } }
				local bad = {}
				for name, c in pairs(want) do
					if math.abs(P[name].CX - c[1]) > 1 or math.abs(P[name].CY - c[2]) > 1 then
						bad[#bad + 1] = fmt("%s %d,%d", name, P[name].CX, P[name].CY)
					end
				end
				T.check(#bad == 0, tag .. ": the places of the owner's picture", table.concat(bad, "; "))
			end
			-- the real one, 20 px further right
			local moved = 0
			local conn = TP.Changed:Connect(function()
				moved = moved + 1
			end)
			local g, b = jumpButton(J.X0 + 20, J.Y0, size)
			KC.advance(0.1)
			T.eq(TP.Jump().X0, J.X0, tag .. ": a new place counts only when it stood still")
			KC.advance(0.6)
			T.check(TP.Jump().Measured and TP.Jump().X0 == J.X0 + 20 and moved == 1, tag .. ": then the real button's place is taken, said once", tostring(TP.Jump().X0) .. " / " .. moved)
			local Q = ringOk(tag .. " (measured)")
			T.eq(Q.DASH.CX - P.DASH.CX, 20, tag .. ": the keys go with it")
			TP.Hold("x", true)
			b.Position = UDim2.fromOffset(J.X0 + 10, J.Y0)
			TP.Jump() -- (a layout asks; Roblox's own property signals do the same)
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 + 20, tag .. ": nothing moves under a finger")
			TP.Hold("x", false)
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 + 10, tag .. ": but after it")
			b.Visible = false
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 + 10, tag .. ": hidden, its last place is kept")
			b.Visible, b.Size = true, UDim2.fromOffset(10, 10)
			TP.Jump()
			KC.advance(1)
			T.eq(TP.Jump().Size, size, tag .. ": a 10 px box is no jump button")
			b.Size, b.Position = UDim2.fromOffset(size, size), UDim2.fromOffset(W / 2 - size, H / 2 - size)
			TP.Jump()
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 + 10, tag .. ": nor one in the middle of the screen")
			conn:Disconnect()
			g:Destroy()
			KC.advance(0.5)
		end)
	end
	if old then
		old.Name = "TouchGui"
	end
	KC.flushErrors("hc_h3_touchpad")
end)

----------------------------------------------------------------------------------------------------
-- the menu keys
----------------------------------------------------------------------------------------------------
local MENU = { "Pets", "Index", "Spot", "Stats" }
local function menuKey(id)
	return find("NimbusMenu", "MenuButton_" .. id)
end
local function isRound(b)
	return b ~= nil and shown(b) and b:GetAttribute("Round") == true
end

S.hc_h3_menu = guarded("hc_h3_menu", function()
	for _, s in ipairs(only(true)) do
		at(s, "menu", function(tag, W, H)
			local tab = find("NimbusMenu", "Toggle")
			T.check(not shown(tab), tag .. ": no fold tab")
			client("Controllers/MenuController").SetColumnCollapsed(true, false)
			KC.advance(0.5)
			local list, first = {}, nil
			local tap = W == 1024 and 56 or 44
			local d = W == 1024 and 44 or 36
			for i, id in ipairs(MENU) do
				local b = menuKey(id)
				if not T.check(isRound(b), tag .. ": " .. id .. " is a round key (never folded away)") then
					return
				end
				local r, disc = rect(b), rect(b.Disc)
				first = first or r
				local col, row = 0, i - 1
				if W == 568 then
					col, row = (i - 1) % 2, math.floor((i - 1) / 2)
				end
				T.check(r.R - r.X == tap and r.B - r.Y == tap and disc.R - disc.X == d and disc.X == r.X + (tap - d) / 2, tag .. ": " .. id .. ": the drawn and the tap size", show(r) .. " / " .. show(disc))
				T.check(r.X == 20 + col * (tap + 2) and r.Y == first.Y + row * (tap + 2), tag .. ": " .. id .. " in its place", show(r))
				T.check(r.Y % 1 == 0 and scaleOf(b) == 1, tag .. ": " .. id .. " on whole px, under no scale")
				list[#list + 1] = { id, r }
			end
			T.eq(first.Y, W > H and 62 or 88, tag .. ": right under the top band (a tall phone: under its row of moneys)")
			if W > H then
				local stick = client("UI/TouchPad").Stick()
				list[#list + 1] = { "stick", { X = 0, Y = stick.Y0, R = stick.X1, B = stick.Y1 } }
			end
			list[#list + 1] = { "band", { X = 0, Y = 0, R = W, B = 58 } }
			apart(tag, list)
		end)
	end
	KC.flushErrors("hc_h3_menu")
end)

S.hc_h3_menu_states = guarded("hc_h3_menu_states", function()
	local MC = client("Controllers/MenuController")
	local SIGN = shared("Theme").Sign
	at(SIZES[1], "menu states", function(tag)
		if not T.check(isRound(menuKey("Stats")), tag .. ": (setup) round keys") then
			return
		end
		local function look(id)
			return menuKey(id):GetAttribute("Look")
		end
		local function face(id)
			return menuKey(id).Disc:FindFirstChild("Px").BackgroundColor3
		end
		T.eq(look("Stats"), "ready", tag .. ": at rest")
		local before = #menuKey("Stats"):GetDescendants()
		T.check(before <= 90, tag .. ": a key is few parts", tostring(before))
		Mock.Click(menuKey("Stats"))
		KC.advance(0.6)
		T.check(MC.IsOpen() and look("Stats") == "on" and face("Stats") == SIGN.Gold and look("Pets") == "ready", tag .. ": a tap opens the window and its key turns gold")
		MC.Close()
		KC.advance(0.6)
		T.eq(look("Stats"), "ready", tag .. ": and back")
		MC.SetPointed("Home", true)
		T.eq(look("Spot"), "on", tag .. ": the tutorial's target is gold")
		MC.SetPointed("Home", false)
		T.check(look("Spot") == "ready" and #menuKey("Stats"):GetDescendants() == before, tag .. ": a state makes no new parts")
		-- something waits: the kit's gold "!" block
		local Index = client("Controllers/IndexController")
		local State = client("State")
		local real = Index.ClaimableCount
		Index.ClaimableCount = function()
			return 1
		end
		State.Changed:Fire()
		KC.advance(1)
		local badge = menuKey("Index"):FindFirstChild("Badge")
		if T.check(badge ~= nil and shown(badge) and badge.Face.BackgroundColor3 == SIGN.Gold and badge:FindFirstChild("Mark") ~= nil, tag .. ": a waiting reward puts the gold '!' block on Index") then
			local r, b = rect(badge), rect(menuKey("Index"))
			T.check(r.X >= b.X and r.R <= b.R and r.Y >= b.Y, tag .. ": ...inside its own tap square", show(r))
		end
		Index.ClaimableCount = real
		State.Changed:Fire()
		KC.advance(1)
		T.check(badge ~= nil and not shown(badge), tag .. ": and it goes")
		-- a match: Home is grey and opens nothing
		match()
		T.check(look("Spot") == "off" and menuKey("Spot"):GetAttribute("Disabled") == true and look("Pets") == "ready", tag .. ": in a match Home is the faint grey key")
		Mock.Click(menuKey("Spot"))
		KC.advance(0.5)
		T.check(look("Spot") == "off", tag .. ": ...a tap opens no Home window")
	end)
	KC.flushErrors("hc_h3_menu_states")
end)

S.hc_h3_words = guarded("hc_h3_words", function()
	for _, s in ipairs(only(true)) do
		at(s, "words", function(tag, W)
			local function words()
				local out = {}
				for _, id in ipairs(MENU) do
					local e = find("NimbusMenu", "Entry_" .. id)
					local w = e and e:FindFirstChild("Word")
					if w and shown(w) then
						out[#out + 1] = w
					end
				end
				local g = find("NimbusDaily", "GiftsButton")
				local w = g and g:FindFirstChild("Word")
				if w and shown(w) then
					out[#out + 1] = w
				end
				return out
			end
			KC.advance(13)
			T.eq(#words(), 0, tag .. ": no words once the tutorial is done")
			tutorial(1)
			KC.advance(7.5)
			if shown(find("NimbusTutorial", "Main")) then
				T.eq(#words(), 1, tag .. ": the words beside the keys give way to a tablet's open card")
				Mock.Click(find("NimbusTutorial", "Fold"))
				KC.advance(1)
			end
			local list = words()
			T.eq(#list, W == 568 and 0 or 5, tag .. ": the first visits' words")
			local boxes = {}
			for _, w in ipairs(list) do
				whole(tag, w:FindFirstChild("Text"))
				boxes[#boxes + 1] = { w.Text.Text, rect(w) }
			end
			if #list > 1 then
				for _, id in ipairs(MENU) do
					boxes[#boxes + 1] = { id, rect(menuKey(id).Disc) }
				end
				local line = find("NimbusTutorial", "QuestLine")
				if line and shown(line) then
					boxes[#boxes + 1] = { "goal", rect(line) }
				end
				apart(tag, boxes)
			end
			tutorial(nil)
			KC.advance(1)
			T.eq(#words(), 0, tag .. ": gone again when it is done")
		end)
	end
	KC.flushErrors("hc_h3_words")
end)

----------------------------------------------------------------------------------------------------
-- the moneys and Gift
----------------------------------------------------------------------------------------------------
S.hc_h3_wallet = guarded("hc_h3_wallet", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs(only(true)) do
		at(s, "wallet", function(tag, W, H)
			local hud = gui("NimbusHud")
			local function rows()
				local out = {}
				for _, id in ipairs({ "Cash", "Gems", "Tokens" }) do
					local r = find("NimbusHud", "Currency_" .. id)
					if r and shown(r) then
						out[#out + 1] = r
					end
				end
				return out
			end
			for _, m in ipairs({ { 48200, 320, 1250 }, { 999900000, 1, 7 } }) do
				money(m[1], m[2], m[3])
				KC.advance(3)
				local list, boxes = rows(), {}
				T.eq(#list, 3, tag .. ": three moneys")
				for i, r in ipairs(list) do
					local b, t = rect(r), tag .. " " .. r.Name
					boxes[#boxes + 1] = { r.Name, b }
					local a, back = r:FindFirstChild("Amount"), r:FindFirstChild("ChipBack")
					do
						if not T.check(back ~= nil and shown(back) and not r.Body.Visible and not r.Coin.Visible and b.B - b.Y == 22, t .. ": a see-through chip, no stone", show(b)) then
							return
						end
						whole(t, a)
						local w = SmokeCommon.RealWidth(a.Text, a.TextSize, a.Font, true)
						T.check(rect(a).R - w >= rect(r.ChipIcon).R, t .. ": the number is clear of its coin")
						if W > H then
							T.check(b.R == W - 20 and b.Y == 62 + (i - 1) * 26, t .. ": in its place", show(b))
						end
					end
				end
				apart(tag, boxes)
				do
					local left, foot = math.huge, 0
					if hud:GetAttribute("GiftSize") > 0 and hud:GetAttribute("GiftTop") + 58 < boxes[1][2].B then
						left = hud:GetAttribute("GiftLeft") -- (the gift beside the moneys, 568 x 320: the block's left is its)
					end
					for _, b in ipairs(boxes) do
						left, foot = math.min(left, b[2].X), math.max(foot, b[2].B)
					end
					T.check(math.abs(hud:GetAttribute("TopRightLeft") - left) <= 1 and hud:GetAttribute("TopRightBottom") + 58 >= foot, tag .. ": the published box is the chips'",
						fmt("%s / %.0f", tostring(hud:GetAttribute("TopRightLeft")), left))
				end
			end
			-- money comes in
			money(1000, 320, 1250)
			KC.advance(3)
			local a = find("NimbusHud", "Currency_Cash").Amount
			T.check(a.TextColor3 == SIGN.Stone, tag .. ": the number is cream at rest")
			money(1900, 320, 1250)
			KC.advance(0.1)
			T.check(a.TextColor3 == SIGN.Gold and a.Text ~= "1.9K", tag .. ": gold while it counts", a.Text)
			KC.advance(4)
			T.check(a.TextColor3 == SIGN.Stone and a.Text == "1.9K", tag .. ": cream again, the whole sum", a.Text)
		end)
	end
	-- the run's "+7" in the chip (a tablet's match: no card over the corner)
	at({ 1024, 768, true }, "wallet run", function(tag)
		match()
		lp:SetAttribute(shared("Config").Attr.MatchTokens, 7)
		KC.advance(1)
		local r = find("NimbusHud", "Currency_Tokens")
		if T.check(r ~= nil and shown(r), tag .. ": the token chip shows in a match") then
			local run = r:FindFirstChild("ChipRun")
			if T.check(run ~= nil and shown(run) and run.Text == "+7" and not r.RunChip.Visible, tag .. ": with its +7") then
				whole(tag, run)
				whole(tag, r.Amount)
				local w = SmokeCommon.RealWidth(r.Amount.Text, r.Amount.TextSize, r.Amount.Font, true)
				T.check(rect(run).R <= rect(r.Amount).R - w - 4 and rect(run).X >= rect(r.ChipIcon).R, tag .. ": beside the sum, not on it", show(rect(run)))
			end
		end
		lp:SetAttribute(shared("Config").Attr.MatchTokens, 0)
	end)
	KC.flushErrors("hc_h3_wallet")
end)

local function daily(seconds, ready)
	local now = workspace:GetServerTimeNow()
	local days, tiers = {}, {}
	for i = 1, 7 do
		days[i] = { Kind = "Cash", Amount = 100, Claimed = false, Today = i == 1 }
		tiers[i] = { Min = i * 60, Kind = "Cash", Amount = 100, Claimed = false, Ready = ready == true and i == 1 }
	end
	KC.toClient("DailyState", { Loading = false, Streak = 0, Paid = 0, Weeks = 0, Pet = "week_wisp", ReadyAt = now + 9000, KeepUntil = now + 90000, Cell = 1, Repair = false,
		StaleAt = 0, Vip = false, StepBack = 0, Unlock = { Need = 600, Left = 0 }, Days = days,
		Play = { Seconds = seconds, DayEnds = now + 40000, Active = false, Tiers = tiers }, ServerNow = now })
end

S.hc_h3_gift = guarded("hc_h3_gift", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs(only(true)) do
		at(s, "gift", function(tag, W, H)
			daily(1800, false)
			KC.advance(1)
			local b = find("NimbusDaily", "GiftsButton")
			if not T.check(b ~= nil and shown(b), tag .. ": the Gift button shows") then
				return
			end
			if not T.check(isRound(b), tag .. ": the round Gift key") then
				return
			end
			local r, hud = rect(b), gui("NimbusHud")
			T.check(r.R - r.X == hud:GetAttribute("GiftSize") and r.R - r.X >= 44 and b.Disc:GetAttribute("D") == (W == 1024 and 40 or 32), tag .. ": its drawn and its tap size", show(r))
			-- (568 x 320: today's big RUN stands under the money there, so the gift stands beside it, as before; milestone 2)
			if W > H and W ~= 568 then
				T.check(r.R == W - 14 and r.Y == 86, tag .. ": in its place under one money", show(r))
			end
			T.check(not over(r, rect(find("NimbusHud", "Currency_Tokens"))), tag .. ": not on the money")
			local n = { wood = 0, paused = 0, gold = 0 }
			for _, d in ipairs(b.Disc:GetChildren()) do
				if d.Name == "PxRing" then
					local k = d.BackgroundColor3 == SIGN.Wood and "wood" or (d.BackgroundColor3 == SIGN.GoldLip and "paused" or "gold")
					n[k] = n[k] + 1
				end
			end
			T.check(b:GetAttribute("Fill") == 0.5 and b:GetAttribute("Lit") == 4 and n.gold == 0 and n.paused > 0 and math.abs(n.paused - n.wood) <= 2, tag .. ": half the play clock lights half the edge",
				fmt("%s eighths, %d lit, %d wood", tostring(b:GetAttribute("Lit")), n.paused, n.wood))
			T.check(b:FindFirstChild("Badge") == nil or not shown(b.Badge), tag .. ": no '!' while nothing waits")
			daily(3700, true)
			KC.advance(25)
			T.check(client("Controllers/DailyController").PipShown() and b:FindFirstChild("Badge") ~= nil and shown(b.Badge), tag .. ": a gift that waits puts the '!' block on it")
			Mock.Click(b)
			KC.advance(0.5)
			T.check(client("Controllers/DailyController").IsOpen() and not shown(b), tag .. ": a tap opens the window")
			client("Controllers/DailyController").Close()
			KC.advance(0.6)
			match()
			T.check(not shown(b), tag .. ": gone in a match")
		end)
	end
	-- a keyboard on the tablet: the PC's tile, and the round key again without it
	at({ 1024, 768, true }, "gift keyboard", function(tag)
		daily(1800, false)
		KC.advance(1)
		for _, keys in ipairs({ true, false }) do
			UIS.KeyboardEnabled = keys
			KC.advance(1)
			local n, b = 0, nil
			for _, d in ipairs(gui("NimbusDaily"):GetChildren()) do
				if d.Name == "GiftsButton" then
					n, b = n + 1, d
				end
			end
			T.check(n == 1 and shown(b) and isRound(b) == not keys, tag .. (keys and ": with one it is the stone tile" or ": without it the round key again"), tostring(n))
		end
	end)
	KC.toClient("DailyState", { Loading = true })
	KC.flushErrors("hc_h3_gift")
end)

----------------------------------------------------------------------------------------------------
-- the goal
----------------------------------------------------------------------------------------------------
S.hc_h3_goal = guarded("hc_h3_goal", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs(only(true)) do
		at(s, "goal", function(tag, W, H)
			-- (the guide moves by its own frame step)
			local function run(seconds)
				for _ = 1, math.ceil(seconds * 10) do
					KC.advance(0.1)
				end
			end
			for _, step in ipairs({ 1, 9, 20 }) do -- (20: the longest title)
				tutorial(step)
				run(2.5)
				local strip, line, main = find("NimbusTutorial", "QuestStrip"), find("NimbusTutorial", "QuestLine"), find("NimbusTutorial", "Main")
				local t = tag .. " step " .. step
				do
					if math.min(W, H) <= 500 then
						T.check(not shown(main) and (line == nil or not shown(line)), t .. ": new words bring the strip, not the card")
						run(5.5)
					else
						if shown(main) then
							Mock.Click(find("NimbusTutorial", "Fold"))
						end
						run(6)
					end
					if not T.check(line ~= nil and shown(line) and not shown(strip) and not shown(main), t .. ": then one thin line") then
						return
					end
					local r = rect(line)
					T.check(r.B - r.Y == 24 and r.R - r.X <= 220 and r.X % 1 == 0 and scaleOf(line) == 1, t .. ": 24 px high, 220 wide at most", show(r))
					if W > H then
						T.check(r.Y == 62 and math.abs((r.X + r.R) / 2 - W / 2) <= 1, t .. ": in the middle under the band", show(r))
					end
					local title, count = line:FindFirstChild("QuestTitle"), line:FindFirstChild("QuestCount")
					whole(t, count)
					T.check(shown(title) and rect(title).R <= rect(count).X, t .. ": the title stands left of the count", title.Text .. " " .. show(rect(title)))
					whole(t, title)
					T.check(count.Text == strip.QuestCount.Text and count.TextColor3 == SIGN.Gold, t .. ": the count in gold", count.Text)
					local a, b = count.Text:match("(%d+)/(%d+)")
					local done, track = rect(line:FindFirstChild("Done")), rect(line:FindFirstChild("Track"))
					T.check(math.abs((done.R - done.X) / (track.R - track.X) - a / b) < 0.02, t .. ": the thin line under it says the same", show(done))
					local tap = line:FindFirstChild("Tap")
					local tr = rect(tap)
					T.check(shown(tap) and tr.B - tr.Y >= 44 and tr.R - tr.X >= 44 and tr.Y >= 58, t .. ": 44 px to tap, below the band", show(tr))
					Mock.Click(tap)
					run(0.6)
					T.check(not shown(line) and (shown(strip) or (H > W and shown(find("NimbusTutorial", "Portrait")))), t .. ": a tap brings the strip")
					if shown(strip) and W > H and W ~= 568 then
						local over1 = {}
						for _, id in ipairs(MENU) do
							local w = find("NimbusMenu", "Entry_" .. id):FindFirstChild("Word")
							if w and shown(w) and over(rect(w), rect(strip)) then
								over1[#over1 + 1] = id
							end
						end
						T.check(#over1 == 0, t .. ": no word on the strip", table.concat(over1, ","))
					end
					run(5.2)
					T.check(shown(line) and not shown(strip), t .. ": for 5 s")
					local word = find("NimbusMenu", "Entry_Pets"):FindFirstChild("Word")
					run(0.4)
					T.check(W == 568 or (word ~= nil and shown(word)), t .. ": the first visits' words stand beside it")
					Mock.Click(tap)
					run(0.6)
					local plus = strip:FindFirstChild("QuestOpen")
					if shown(plus) then
						Mock.Click(plus)
						run(6)
						T.check(shown(main) and not shown(line), t .. ": its '+' opens the card, which stays")
						Mock.Click(find("NimbusTutorial", "Fold"))
						run(0.6)
						T.check(shown(line) and not shown(main), t .. ": folded, the line again")
					end
				end
			end
		end)
	end
	KC.flushErrors("hc_h3_goal")
end)

----------------------------------------------------------------------------------------------------
-- the goal line gives way as the strip did (owner decisions 22, 33 and 38): Nimbus' lone tile under a toast and beside a
-- docked window with no room for the words; nothing of the guide under either
----------------------------------------------------------------------------------------------------
S.hc_h3_goal_aside = guarded("hc_h3_goal_aside", function()
	for _, s in ipairs({ SIZES[1], SIZES[2], SIZES[4], SIZES[5] }) do
		at(s, "goal aside", function(tag)
			tutorial(3)
			KC.advance(8)
			local line, tile = find("NimbusTutorial", "QuestLine"), find("NimbusTutorial", "Portrait")
			if not T.check(line ~= nil and shown(line) and not shown(tile), tag .. ": (setup) the thin line") then
				return
			end
			local before = show(rect(line))
			-- a long toast: on a narrow phone its column reaches over the line
			local place, met, both = rect(line), 0, 0
			KC.toClient("Notify", "Mallow Kitten is working in your Garden! It left your side: one job at a time.", "info", 4)
			for _ = 1, 90 do
				KC.advance(0.1)
				local card = find("NimbusNotify", "Toast")
				if card and shown(card) and over(rect(card), place) then
					met = met + 1
					both = both + (shown(line) and 1 or 0)
				end
			end
			T.check(both == 0 and (met > 0 or s[1] == 844 or s[1] == 568), tag .. ": the line folds while a toast lies over it", fmt("%d reads with a toast there, the line shown in %d", met, both))
			KC.advance(3)
			T.check(shown(line) and show(rect(line)) == before, tag .. ": and is back in its place after it", show(rect(line)) .. " / " .. before)
			-- a docked window
			Mock.Click(menuKey("Stats"))
			KC.advance(1.5)
			local win = find("NimbusMenu", "Window_Stats")
			if T.check(win ~= nil and shown(win), tag .. ": (setup) the Stats window") then
				local guide = shown(line) and line or (shown(tile) and tile) or nil
				T.check(guide == nil or rect(guide).R <= rect(win).X, tag .. ": the guide stands beside the window or steps aside", guide and guide.Name .. " " .. show(rect(guide)) .. " / " .. show(rect(win)))
				local tap = line:FindFirstChild("Tap")
				T.check(not shown(tap), tag .. ": ...and takes no tap there")
				local last = rect(menuKey("Stats"))
				T.check((last.B <= 62 + 90 or s[2] >= 380) and last.R <= rect(win).X, tag .. ": beside it on a low phone the round keys stand two by two, the toasts' room under them", show(last))
			end
			client("Controllers/MenuController").Close()
			KC.advance(2)
			T.check(shown(line) and show(rect(line)) == before, tag .. ": the window closed, the line is back", show(rect(line)))
			T.check(s[1] == 568 or rect(menuKey("Stats")).B == 244, tag .. ": ...and the keys in one column", show(rect(menuKey("Stats"))))
		end)
	end
	KC.flushErrors("hc_h3_goal_aside")
end)

-- the match card and the leader's pad beside the round keys: off the keys, the thumbstick's ring and RUN / DASH
S.hc_h3_panel = guarded("hc_h3_panel", function()
	for _, s in ipairs({ SIZES[1], SIZES[2], SIZES[3], SIZES[4], { 800, 360, true } }) do
		at(s, "panel", function(tag, _, H)
			match()
			KC.advance(1)
			local p = find("NimbusHud", "MatchPanel")
			if T.check(p ~= nil and shown(p), tag .. ": (setup) the match card shows") then
				local list = { { "match card", rect(p) }, { "stick ring", { X = 25, Y = H - 96, R = 104, B = H - 20 } } }
				list[1][2].B = list[1][2].B + 6 -- (its hard shadow)
				for _, id in ipairs(MENU) do
					list[#list + 1] = { id, rect(menuKey(id)) }
				end
				for _, name in ipairs({ "RunButton", "DashButton" }) do
					list[#list + 1] = { name, rect(find("MobileControls", name)) }
				end
				apart(tag, list)
			end
		end)
	end
	KC.flushErrors("hc_h3_panel")
end)

-- a watched raid: its card stands right of the round keys, no word on it
S.hc_h3_watch = guarded("hc_h3_watch", function()
	for _, s in ipairs({ SIZES[1], SIZES[2], SIZES[4] }) do
		at(s, "watch", function(tag)
			tutorial(3)
			KC.advance(1)
			local g = Instance.new("ScreenGui")
			local real = gui("NimbusBattle")
			if real then
				real.Name = "NimbusBattleAside"
			end
			local root, card = Instance.new("Frame"), Instance.new("Frame")
			g.Name, root.Name, card.Name = "NimbusBattle", "Root", "TopCard"
			root.Size, card.Size, card.Position = UDim2.fromScale(1, 1), UDim2.fromOffset(200, 100), UDim2.fromOffset(120, 0)
			card.Parent, root.Parent, g.Parent = root, g, pg()
			KC.advance(8)
			local words = 0
			for _, id in ipairs(MENU) do
				local w = find("NimbusMenu", "Entry_" .. id):FindFirstChild("Word")
				words = words + ((w and shown(w)) and 1 or 0)
			end
			T.check(words == 0 and rect(menuKey("Stats")).R == (s[2] < 380 and 110 or 64), tag .. ": beside a battle's card a low phone's keys close up two by two and no word lies on the card", fmt("%d words", words))
			g:Destroy()
			if real then
				real.Name = "NimbusBattle"
			end
		end)
	end
	KC.flushErrors("hc_h3_watch")
end)

----------------------------------------------------------------------------------------------------
-- all of it together
----------------------------------------------------------------------------------------------------
S.hc_h3_clear = guarded("hc_h3_clear", function()
	for _, s in ipairs(only(true)) do
		at(s, "clear", function(tag, W)
			money(48200, 320, 1250)
			daily(1800, true)
			tutorial(1)
			KC.advance(9)
			local main = find("NimbusTutorial", "Main")
			if shown(main) then
				Mock.Click(find("NimbusTutorial", "Fold")) -- (a tablet has room for the card: it opens by itself, as before)
				KC.advance(1)
			end
			local list = {}
			local function add(name, o)
				if o and shown(o) and o.AbsoluteSize.X > 0 then
					list[#list + 1] = { name, rect(o) }
					return true
				end
				return false
			end
			for _, b in ipairs(barButtons()) do
				add(b.Name, b)
			end
			for _, id in ipairs(MENU) do
				add(id, menuKey(id))
				add("word " .. id, find("NimbusMenu", "Entry_" .. id):FindFirstChild("Word"))
			end
			for _, id in ipairs({ "Cash", "Gems", "Tokens" }) do
				add(id, find("NimbusHud", "Currency_" .. id))
			end
			T.check(add("Gift", find("NimbusDaily", "GiftsButton")), tag .. ": (setup) the gift shows")
			add("word Gift", find("NimbusDaily", "GiftsButton"):FindFirstChild("Word"))
			T.check(add("goal", find("NimbusTutorial", "QuestLine")), tag .. ": (setup) the goal line shows")
			add("health card", find("NimbusHud", "Vitals"))
			-- (568 x 320: three moneys meet today's big RUN, as they did in stone; its small key of milestone 2 stands lower)
			for _, name in ipairs(W ~= 568 and { "RunButton", "DashButton" } or {}) do
				add(name, find("MobileControls", name))
			end
			T.check(#list >= (W == 568 and 13 or 19), tag .. ": (setup) the parts are there", tostring(#list))
			apart(tag, list)
			-- no scale over a round key
			local bad, n = {}, 0
			for _, g in ipairs(pg():GetChildren()) do
				for _, d in ipairs(g:GetDescendants()) do
					if d:GetAttribute("Round") then
						n = n + 1
						local r = rect(d.Disc)
						if scaleOf(d) ~= 1 or r.X % 1 ~= 0 or r.Y % 1 ~= 0 or (r.R - r.X) % 2 ~= 0 then
							bad[#bad + 1] = d.Name
						end
					end
				end
			end
			T.check(n >= 5 and #bad == 0, tag .. ": every round key on whole px under no scale", table.concat(bad, ","))
		end)
	end
	KC.toClient("DailyState", { Loading = true })
	KC.flushErrors("hc_h3_clear")
end)

-- the PC world: owner decision 89 changes the walking screen of a touch screen only
S.hc_h3_pc = guarded("hc_h3_pc", function()
	for _, s in ipairs(only(false)) do
		at(s, "pc", function(tag)
			tutorial(1)
			daily(1800, false)
			money(48200, 320, 1250)
			KC.advance(9)
			for _, id in ipairs(MENU) do
				local b = menuKey(id)
				T.check(b ~= nil and shown(b) and b:GetAttribute("Round") == nil and b:FindFirstChild("Lip", true) ~= nil, tag .. ": the stone tile " .. id)
			end
			T.check(shown(find("NimbusMenu", "Toggle")) and find("NimbusMenu", "Word") == nil, tag .. ": its fold tab, no words beside the tiles")
			for _, id in ipairs({ "Cash", "Gems", "Tokens" }) do
				local r = find("NimbusHud", "Currency_" .. id)
				T.check(shown(r) and r.Body.Visible and (r:FindFirstChild("ChipBack") == nil or not r.ChipBack.Visible), tag .. ": " .. id .. " on its stone strip")
			end
			local g = find("NimbusDaily", "GiftsButton")
			T.check(g ~= nil and shown(g) and g:GetAttribute("Round") == nil and g:FindFirstChild("PlayBar", true) ~= nil, tag .. ": the pink Gift tile with its bar")
			local line = find("NimbusTutorial", "QuestLine")
			T.check(line == nil or not shown(line), tag .. ": no thin goal line")
			tutorial(nil)
		end)
	end
	KC.toClient("DailyState", { Loading = true })
	KC.flushErrors("hc_h3_pc")
end)

return S
