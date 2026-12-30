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
			T.check(J.Size == size and J.X0 == W - 1.5 * size + 10 and not J.Measured, tag .. ": with no button of Roblox's yet, its usual place", fmt("%d at %d,%d", J.Size, J.X0, J.Y0))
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
				local want = { ATTACK = { 511, 305 }, DASH = { 580, 236 }, RUN = { 523, 248 }, H1 = { 459, 313 }, H2 = { 413, 313 }, CHEER = { 367, 313 }, BACK = { 42, 234 } }
				local bad = {}
				for name, c in pairs(want) do
					if math.abs(P[name].CX - c[1]) > 1 or math.abs(P[name].CY - c[2]) > 1 then
						bad[#bad + 1] = fmt("%s %d,%d", name, P[name].CX, P[name].CY)
					end
				end
				T.check(#bad == 0, tag .. ": the owner's picture, 20 px further right (where Roblox's own script puts its button)", table.concat(bad, "; "))
			end
			-- (last round) Roblox's own touch script: 70 px at W - 95, H - 90, or 120 px at W - 170, H - 210: the keys do not hop
			local hops = 0
			local still = TP.Changed:Connect(function()
				hops = hops + 1
			end)
			local g1 = jumpButton(W - (size == 70 and 95 or 170), H - (size == 70 and 90 or 210), size)
			KC.advance(1)
			T.check(TP.Jump().Measured == true and hops == 0 and TP.Spots(ALL).DASH.CX == P.DASH.CX and TP.Spots(ALL).DASH.CY == P.DASH.CY, tag .. ": Roblox's real button changes nothing", hops .. " hops")
			still:Disconnect()
			g1:Destroy()
			KC.advance(0.5)
			-- a button elsewhere, 20 px further left
			local moved = 0
			local conn = TP.Changed:Connect(function()
				moved = moved + 1
			end)
			local g, b = jumpButton(J.X0 - 20, J.Y0, size)
			KC.advance(0.1)
			T.eq(TP.Jump().X0, J.X0, tag .. ": a new place counts only when it stood still")
			KC.advance(0.6)
			T.check(TP.Jump().Measured and TP.Jump().X0 == J.X0 - 20 and moved == 1, tag .. ": then the real button's place is taken, said once", tostring(TP.Jump().X0) .. " / " .. moved)
			local Q = ringOk(tag .. " (measured)")
			T.eq(Q.DASH.CX - P.DASH.CX, -20, tag .. ": the keys go with it")
			TP.Hold("x", true)
			b.Position = UDim2.fromOffset(J.X0 - 10, J.Y0)
			TP.Jump() -- (a layout asks; Roblox's own property signals do the same)
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 - 20, tag .. ": nothing moves under a finger")
			TP.Hold("x", false)
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 - 10, tag .. ": but after it")
			b.Position = UDim2.fromOffset(J.X0 - 16, J.Y0)
			for _ = 1, 8 do -- (a fight's HUD asks ten times a second)
				TP.Jump()
				KC.advance(0.1)
			end
			T.eq(TP.Jump().X0, J.X0 - 16, tag .. ": asked again and again, the new place still counts")
			b.Position = UDim2.fromOffset(J.X0 - 10, J.Y0)
			TP.Jump()
			KC.advance(1)
			b.Visible = false
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 - 10, tag .. ": hidden, its last place is kept")
			b.Visible, b.Size = true, UDim2.fromOffset(10, 10)
			TP.Jump()
			KC.advance(1)
			T.eq(TP.Jump().Size, size, tag .. ": a 10 px box is no jump button")
			b.Size, b.Position = UDim2.fromOffset(size, size), UDim2.fromOffset(W / 2 - size, H / 2 - size)
			TP.Jump()
			KC.advance(1)
			T.eq(TP.Jump().X0, J.X0 - 10, tag .. ": nor one in the middle of the screen")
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
			T.eq(#list, W == 568 and 1 or 5, tag .. ": the first visits' words (568 x 320: Gift's alone, the menu keys stand two by two)")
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
			-- (last round, owner decision 85: the match as before) the climber's name is in the match card, not on the health bar
			local v = find("NimbusHud", "Vitals")
			local function plate()
				local t = v and v:FindFirstChild("NameTab", true)
				return t ~= nil and shown(t)
			end
			T.check(v ~= nil and shown(v) and not plate(), tag .. ": the health bar shows without a name plate in a match")
			lobby()
			KC.advance(1.5)
			T.check(shown(v) and plate(), tag .. ": and with it again in the lobby")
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
			for _, name in ipairs({ "RunButton", "DashButton" }) do
				local k = find("MobileControls", name)
				add(name, k)
				add("word " .. name, k:FindFirstChild("Word"))
			end
			T.check(#list >= (W == 568 and 17 or 21), tag .. ": (setup) the parts are there", tostring(#list))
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

----------------------------------------------------------------------------------------------------
-- milestone 2: the ring of round keys
--   hc_h3_keys_walk     DASH and RUN when walking: round, on the ring's places, their looks, their words on the first visits; the
--                       same two places in a fight
--   hc_h3_keys_fight    raid / dungeon / duel / ring at every touch size: which keys, where, 44 px to tap, nothing on another; no
--                       old key, plank or helper cell; whole pixels, no scale; few instances; the keys follow a moved jump button
--   hc_h3_keys_do       what a finger does: the same commands as before; two fingers at once; BACK only by a clean tap; a tap on
--                       a key picks no enemy
--   hc_h3_keys_looks    the seconds and the edge, the energy, HOLD, DASH now, KO, the swap's wait, a refusal, FIGHT
--   hc_h3_keys_pc       (the PC world) a PC's keys, helpers and planks stand where they stood
----------------------------------------------------------------------------------------------------
local H3 = { Seq = 0 }
function H3.team(count, skip, level)
	local out, kinds = {}, {}
	for _, def in ipairs(shared("PetCatalog").Pets) do
		local sp = type(def.Special) == "table" and def.Special.Kind or nil
		if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
			if skip > 0 then
				skip = skip - 1
			elseif #out < count then
				kinds[sp] = true
				out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = level + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
			end
		end
	end
	return out
end
-- a battle sent the way BattleService sends it (smoke_hc_hud2.lua's). opts: Pets (how many of mine), Seconds
function H3.battle(mode, opts)
	local Sim, BCat = shared("BattleSim"), shared("BattleCatalog")
	H3.Seq = H3.Seq + 1
	local me, id = lp.UserId, "h3_" .. mode .. H3.Seq
	local mine = { Owner = me, Side = 1, Pets = H3.team(opts.Pets or 3, 0, 30), Auto = false }
	local setup, extra, wave = { Seed = 11, Id = id, Mode = mode }, {}, nil
	if mode == "Raid" then
		setup.Boss = "storm_titan"
		setup.Teams = { mine, { Owner = 77, Side = 1, Pets = H3.team(3, 2, 26), Auto = true }, { Owner = 78, Side = 1, Pets = H3.team(3, 4, 28), Auto = true } }
		extra.Raid = { Tier = "Starter", BossId = "storm_titan" }
	elseif mode == "Dungeon" then
		setup.Zone, setup.TimeLimit, setup.Teams = { X = 44, Z = 44 }, 90, { mine }
		extra.Dungeon = { Floor = 3, Room = 2, Wave = 1, Waves = 3, Name = "Ember Hall", Boss = false }
		wave = H3.team(4, 3, 24)
		for _, p in ipairs(wave) do
			p.Wild = true
		end
	elseif mode == "Duel" then
		setup.Teams = { mine, { Owner = 78, Side = 2, Pets = H3.team(3, 3, 30), Auto = true } }
	else
		setup.Round, setup.Zone, setup.TimeLimit = 8, { X = 44, Z = 44 }, 90
		setup.Teams = { mine, BCat.ChampionTeam(8, 7) }
		extra.Ring = { Round = 8, Best = 12, Start = 1, Champion = {} }
	end
	local sim = Sim.new(setup)
	if wave then
		sim:SpawnEnemies(wave, { Wave = 1, Anchor = { 0, 12 } })
	end
	local b = { Id = id, Sim = sim }
	-- my fighter's energy, told by the server's next snapshots
	function b.Energy(v)
		sim:TeamOf(me) -- (setup: my team is there)
		sim.teams[1].fighter.meter = v
		b.Run(0.3)
	end
	function b.Send(kind, payload)
		KC.toClient("BattleState", kind, payload, id)
	end
	function b.Run(seconds, each)
		for i = 1, math.floor(seconds / 0.1 + 0.5) do
			if each then
				each(i)
			end
			local evs = sim:Step(0.1)
			if #evs > 0 then
				b.Send("Events", evs)
			end
			local snap = sim:Snapshot()
			snap.BattleId = id
			b.Send("Snapshot", snap)
			KC.advance(0.1)
		end
	end
	function b.End()
		b.Send("End", { BattleId = id, Mode = mode, Outcome = "Left", Won = false, Spectator = false, Reason = "Left", Rewards = {} })
		KC.advance(0.2)
	end
	local d = sim:Describe()
	d.BattleId = id
	d.Zone = { CFrame = CFrame.new(0, 300, 0), Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
	d.Names = { [tostring(me)] = lp.Name, ["77"] = "Buddy", ["78"] = "Rival" }
	d.Side, d.Spectator, d.T = 1, false, sim:Time()
	for k, v in pairs(extra) do
		d[k] = v
	end
	local team = sim:TeamOf(me)
	d.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed,
		Cooldowns = { Element = team.Cooldowns.Element, Dash = team.Cooldowns.Dash, Swap = team.Cooldowns.Swap, Buff = {} } }
	lp:SetAttribute("InBattle", id)
	b.Send("Start", d)
	b.Run(opts.Seconds or 1.5, function(i)
		if opts.Full and i == 2 and sim.boss then
			sim.boss.hp = sim.boss.maxHp * 0.28 -- (it gets angry and sends its waves)
		end
	end)
	return b
end
-- fn(tag, b, B (the drawn battle), Hud) in a fight at a screen size
function H3.fight(s, label, mode, opts, fn)
	local BC = client("Controllers/BattleController")
	local MC = s[3] and client("Controllers/MovementController")
	at(s, label, function(tag)
		if MC and MC._TouchButtons then
			MC._TouchButtons(true)
		end
		local b = H3.battle(mode, opts or {})
		KC.advance(0.4)
		local ok, err = pcall(fn, tag, b, BC._St.battle, BC._Hud)
		pcall(b.End)
		lp:SetAttribute("InBattle", nil)
		pcall(BC.HideResult)
		KC.advance(8)
		if MC and MC._TouchButtons then
			MC._TouchButtons(false)
		end
		if not ok then
			error(err, 0)
		end
	end)
end
H3.KEYS = { ATTACK = "ElementButton", DASH = "DashButton", H1 = "Helper1", H2 = "Helper2", CHEER = "Cheer", BACK = "Retreat" }
function H3.key(id)
	if id == "RUN" then
		return find("MobileControls", "RunButton")
	end
	local bg = pg():FindFirstChild("NimbusBattle")
	local ring = bg and bg:FindFirstChild("RingKeys")
	return ring and ring:FindFirstChild(H3.KEYS[id]) or nil
end
function H3.look(id)
	local k = H3.key(id)
	return k and shown(k) and k:GetAttribute("Look") or nil
end
function H3.text(k, name)
	local l = k and k:FindFirstChild(name, true)
	return l and shown(l) and l.Text or nil
end
function H3.gold(k)
	local n = 0
	for _, c in ipairs(k.Disc:GetChildren()) do
		if c.Name == "PxRing" and c.BackgroundColor3 == shared("Theme").Sign.Gold then
			n = n + 1
		end
	end
	return n
end
-- how far (px) the key's disc stands off TouchPad's place, and its drawn size
function H3.off(k, spot)
	local r = rect(k.Disc)
	return math.max(math.abs((r.X + r.R) / 2 - spot.CX), math.abs((r.Y + r.B) / 2 - spot.CY)), r.R - r.X
end
-- the commands sent while fn runs
function H3.sent(fn)
	local BC = client("Controllers/BattleController")
	local real, out = BC.Command, {}
	BC.Command = function(action, arg)
		out[#out + 1] = action .. (arg ~= nil and (":" .. tostring(arg)) or "")
		return true
	end
	local ok, err = pcall(fn)
	BC.Command = real
	if not ok then
		error(err, 0)
	end
	return table.concat(out, ",")
end
-- a finger on a key's middle: Down, To (px beside it), Up, as Roblox sends them (the key's events, then the screen's)
function H3.finger(k)
	local r = rect(k)
	local cx, cy = (r.X + r.R) / 2, (r.Y + r.B) / 2 - (Mock.TopInset or 0)
	local f = { Input = Mock.NewInput("Unknown", "Touch", "Begin", { Position = Vector3.new(cx, cy, 0) }) }
	function f.Down()
		Mock.FireSignal(k, "InputBegan", f.Input, false)
		Mock.FireSignal(UIS, "InputBegan", f.Input, true)
		return f
	end
	function f.To(dx, dy)
		f.Input.Position = Vector3.new(cx + dx, cy + dy, 0)
		if math.abs(dx) > (r.R - r.X) / 2 or math.abs(dy) > (r.B - r.Y) / 2 then
			f.Off = true
			f.Input.UserInputState = Enum.UserInputState.Change
			Mock.FireSignal(k, "InputEnded", f.Input, false)
		end
		return f
	end
	function f.Up()
		f.Input.UserInputState = Enum.UserInputState.End
		if not f.Off then
			Mock.FireSignal(k, "Activated", f.Input, 1)
			Mock.FireSignal(k, "InputEnded", f.Input, false)
		end
		Mock.FireSignal(UIS, "InputEnded", f.Input, true)
		return f
	end
	return f
end

----------------------------------------------------------------------------------------------------
S.hc_h3_keys_walk = guarded("hc_h3_keys_walk", function()
	local TP, MC = client("UI/TouchPad"), client("Controllers/MovementController")
	for _, s in ipairs(only(true)) do
		H3.fight(s, "keys walk", "Duel", {}, function(tag, b)
			local spots = TP.Spots({ Fight = true })
			local fightDash, fightRun = H3.key("DASH"), H3.key("RUN")
			if not T.check(fightDash ~= nil and shown(fightDash) and fightRun ~= nil and shown(fightRun) and fightRun:GetAttribute("Round") == true and not shown(find("MobileControls", "DashButton")),
				tag .. ": in a fight one round DASH (the pet's) and the round RUN") then
				return
			end
			local dr, rr = rect(fightDash), rect(fightRun)
			T.check(not shown(fightRun:FindFirstChild("Word")), tag .. ": no word on RUN in a fight")
			b.End()
			client("Controllers/BattleController").HideResult()
			tutorial(1)
			KC.advance(2)
			local words = 0
			for _, name in ipairs({ "DashButton", "RunButton" }) do
				local w = find("MobileControls", name):FindFirstChild("Word")
				words = words + ((w and shown(w)) and 1 or 0)
			end
			T.eq(words, 0, tag .. ": nor between two rounds, while the player is still in the battle")
			lp:SetAttribute("InBattle", nil)
			KC.advance(2)
			local dash, run = find("MobileControls", "DashButton"), find("MobileControls", "RunButton")
			T.check(shown(dash) and shown(run) and dash:GetAttribute("Round") == true, tag .. ": (setup) walking, both keys of ours show")
			local dw, rw = rect(dash), rect(run)
			T.check(math.abs(dw.X - dr.X) <= 1 and math.abs(dw.Y - dr.Y) <= 1 and math.abs(rw.X - rr.X) <= 1 and math.abs(rw.Y - rr.Y) <= 1 and dw.R - dw.X == dr.R - dr.X,
				tag .. ": DASH and RUN have one home, walking and fighting", show(dw) .. " / " .. show(dr) .. "; " .. show(rw) .. " / " .. show(rr))
			for id, k in pairs({ DASH = dash, RUN = run }) do
				local o, d = H3.off(k, spots[id])
				T.check(o < 0.6 and d == spots[id].D and k.AbsoluteSize.X >= 44, tag .. ": " .. id .. " on its place round the jump button", fmt("%.1f px off, %d drawn, %d to tap", o, d, k.AbsoluteSize.X))
				local w = k:FindFirstChild("Word")
				-- (a tall phone's health card may stand where DASH's word would: then it shows none)
				local card = find("NimbusHud", "Vitals")
				local free = id == "RUN" or not (card and shown(card) and w and over(rect(w), rect(card)))
				if not T.check(w ~= nil and shown(w) == free and (free or s[2] > s[1]), tag .. ": the first visits' word at " .. id) then
					return
				end
				whole(tag, w:FindFirstChild("Text"))
			end
			local J = TP.Jump()
			apart(tag, { { "DASH", dw }, { "RUN", rw }, { "word DASH", rect(dash.Word) }, { "word RUN", rect(run.Word) }, { "jump", { X = J.X0, Y = J.Y0, R = J.X1, B = J.Y1 } } })
			-- (last round) the guide's opened card on the keys' words: they give way, each for itself
			local TC = client("Controllers/TutorialController")
			local box = TC.GuideBox
			local g0 = (Mock.TopInset or 0)
			local wr = rect(run.Word)
			TC.GuideBox = function()
				return { x0 = wr.X - 60, y0 = wr.Y - g0 - 60, x1 = wr.X - 3, y1 = wr.B - g0 + 60 }
			end
			KC.advance(1)
			T.check(not shown(run.Word), tag .. ": RUN's word goes while the guide's card (its frame and shadow with it) lies over it")
			TC.GuideBox = function()
				return { x0 = 0, y0 = 0, x1 = 40, y1 = 40 }
			end
			KC.advance(1)
			T.check(shown(run.Word), tag .. ": a card elsewhere leaves it")
			TC.GuideBox = box
			local NPC = client("Controllers/NpcController")
			local isOpen = NPC.IsOpen
			NPC.IsOpen = function()
				return true
			end
			KC.advance(1)
			T.check(not shown(dash.Word) and not shown(run.Word), tag .. ": no words beside an NPC's open dialog")
			NPC.IsOpen = isOpen
			match()
			T.check(not shown(dash.Word) and not shown(run.Word), tag .. ": nor beside the match card")
			lobby()
			tutorial(1)
			KC.advance(3)
			T.check(shown(run.Word), tag .. ": back after both")
			tutorial(nil)
			KC.advance(13)
			T.check(not shown(dash.Word) and not shown(run.Word), tag .. ": the words go with the tutorial")
			H3.finger(run).Down().Up()
			KC.advance(0.1)
			T.eq(run:GetAttribute("Look"), "on", tag .. ": RUN lights up while it is on")
			KC.advance(0.2)
			H3.finger(run).Down().Up()
			KC.advance(0.1)
			T.eq(run:GetAttribute("Look"), "ready", tag .. ": a second tap ends it")
			local real = MC.GetDashCooldownFraction
			MC.GetDashCooldownFraction = function()
				return 0.5
			end
			KC.advance(0.1)
			T.check(dash:GetAttribute("Look") == "wait" and dash:GetAttribute("Lit") == 4 and H3.gold(dash) > 0 and H3.text(dash, "Count") == nil, tag .. ": a waiting DASH: half its edge gold, no number", tostring(dash:GetAttribute("Lit")))
			MC.GetDashCooldownFraction = real
			KC.advance(0.1)
			T.eq(dash:GetAttribute("Look"), "ready", tag .. ": then ready")
			MC.SetCinematic(6)
			KC.advance(0.1)
			T.check(dash:GetAttribute("Look") == "off" and run:GetAttribute("Look") == "off", tag .. ": both faint while the player cannot use them")
			MC.SetCinematic(nil)
			KC.advance(0.1)
			T.check(run:GetAttribute("Look") == "ready", tag .. ": and back")
		end)
	end
	KC.flushErrors("hc_h3_keys_walk")
end)

----------------------------------------------------------------------------------------------------
S.hc_h3_keys_fight = guarded("hc_h3_keys_fight", function()
	local TP, BC = client("UI/TouchPad"), client("Controllers/BattleController")
	local cases = {
		{ "Raid", { Full = true }, { "ATTACK", "DASH", "RUN", "H1", "H2", "CHEER", "BACK" } },
		{ "Raid", { Pets = 2 }, { "ATTACK", "DASH", "RUN", "H1", "CHEER", "BACK" } },
		{ "Dungeon", {}, { "ATTACK", "DASH", "RUN", "H1", "H2", "CHEER" } },
		{ "Duel", {}, { "ATTACK", "DASH", "RUN", "H1", "H2" } },
		{ "Ring", {}, { "ATTACK", "DASH", "RUN", "H1", "H2" } },
	}
	for _, s in ipairs(only(true)) do
		for _, c in ipairs(cases) do
			H3.fight(s, "keys " .. c[1] .. (c[2].Pets and " two pets" or ""), c[1], c[2], function(tag, b, B)
				local want = {}
				for _, id in ipairs(c[3]) do
					want[id] = true
				end
				local spots = TP.Spots({ Fight = true, Helpers = (c[2].Pets or 3) - 1, Cheer = want.CHEER, Back = want.BACK })
				local list, bad = {}, {}
				for _, id in ipairs({ "ATTACK", "DASH", "RUN", "H1", "H2", "CHEER", "BACK" }) do
					local k = H3.key(id)
					local on = k ~= nil and shown(k)
					if on ~= (want[id] == true) then
						bad[#bad + 1] = id .. (on and " shown" or " missing")
					elseif on and k:FindFirstChild("Disc") then
						local o, d = H3.off(k, spots[id])
						local r, dr = rect(k), rect(k.Disc)
						if o > 0.6 or d ~= spots[id].D or r.R - r.X < 44 or r.B - r.Y < 44 or scaleOf(k) ~= 1 or dr.X % 1 ~= 0 or dr.Y % 1 ~= 0 then
							bad[#bad + 1] = fmt("%s %s, %.1f px off", id, show(r), o)
						end
						list[#list + 1] = { id, r }
					end
				end
				T.check(#bad == 0, tag .. ": its keys on their places, 44 px to tap, on whole pixels", table.concat(bad, "; "))
				if #list ~= #c[3] then
					return
				end
				local J, stick = TP.Jump(), TP.Stick()
				list[#list + 1] = { "jump", { X = J.X0, Y = J.Y0, R = J.X1, B = J.Y1 } }
				list[#list + 1] = { "stick", { X = stick.X0, Y = stick.Y0, R = stick.X1, B = stick.Y1 } }
				list[#list + 1] = { "band", { X = 0, Y = 0, R = s[1], B = 58 } }
				local root = pg().NimbusBattle.Root
				for _, path in ipairs({ "Team", "Enemies" }) do
					local o = root:FindFirstChild(path)
					if o and shown(o) and o.AbsoluteSize.X > 1 and o.AbsoluteSize.Y > 1 then
						list[#list + 1] = { path, rect(o) }
					end
				end
				local more = root.Enemies:FindFirstChild("More")
				if more and shown(more) and not over(rect(more), rect(root.Enemies)) then
					list[#list + 1] = { "+n more", rect(more) }
				end
				apart(tag, list)
				local old = {}
				for _, d in ipairs(root:GetDescendants()) do
					local name = d.Name
					if (name == "Helpers" or (d:IsA("TextButton") and ((name:find("Button$") and name ~= "LeaveButton") or name == "Swap" or name == "Portrait" or name == "Cheer" or name == "Retreat"))) and shown(d) then
						old[#old + 1] = name
					end
				end
				T.check(#old == 0, tag .. ": no stone keycap, helper cell, Swap or plank is left on the screen", table.concat(old, ","))
				T.eq(#BC.KeyRects(), #c[3], tag .. ": KeyRects tells the tap squares")
				if not c[2].Full then
					return
				end
				local ring = pg().NimbusBattle.RingKeys
				local most = 0
				for _, id in ipairs(c[3]) do
					most = math.max(most, #H3.key(id):GetDescendants())
				end
				local function many(n)
					for i = 1, n do
						if i % 10 == 0 then
							b.Energy(i * 2 % 100)
						end
						B.cd.Dash = os.clock() + (i % 3)
						B.cd.Element = os.clock() + (i % 4)
						KC.advance(0.1)
					end
					return #ring:GetDescendants()
				end
				b.Energy(100) -- (the star)
				b.Energy(20)
				local before = many(12) -- (each number's label is made the first time it is needed)
				local after = many(40)
				T.check(most <= 170 and #H3.key("DASH"):GetDescendants() <= 100 and after == before, tag .. ": few parts a key, and a state builds none", fmt("most %d, DASH %d; %d -> %d", most, #H3.key("DASH"):GetDescendants(), before, after))
				-- the real jump button turns up 20 px further left
				local aside = gui("TouchGui")
				if aside then
					aside.Name = "TouchGuiAside"
				end
				local g, fr, jb = Instance.new("ScreenGui"), Instance.new("Frame"), Instance.new("ImageButton")
				g.Name, g.IgnoreGuiInset = "TouchGui", true
				fr.Name, fr.Size, fr.Parent = "TouchControlFrame", UDim2.fromScale(1, 1), g
				jb.Name, jb.Position, jb.Size, jb.Parent = "JumpButton", UDim2.fromOffset(J.X0 - 20, J.Y0), UDim2.fromOffset(J.Size, J.Size), fr
				local a0, r0, b0 = rect(H3.key("ATTACK")).X, rect(H3.key("RUN")).X, rect(H3.key("BACK")).X
				g.Parent = pg()
				KC.advance(1)
				T.check(rect(H3.key("ATTACK")).X == a0 - 20 and rect(H3.key("RUN")).X == r0 - 20 and rect(H3.key("BACK")).X == b0, tag .. ": the ring goes with the real jump button, BACK stays", show(rect(H3.key("ATTACK"))))
				jb.Position = UDim2.fromOffset(J.X0, J.Y0) -- (back: the last good place is kept)
				KC.advance(1)
				g:Destroy()
				if aside then
					aside.Name = "TouchGui"
				end
			end)
		end
	end
	KC.flushErrors("hc_h3_keys_fight")
end)

----------------------------------------------------------------------------------------------------
S.hc_h3_keys_do = guarded("hc_h3_keys_do", function()
	local BC = client("Controllers/BattleController")
	for _, s in ipairs({ SIZES[1], SIZES[4], SIZES[6], SIZES[8] }) do
		H3.fight(s, "keys do", "Raid", {}, function(tag, b, B, Hud)
			if not T.check(H3.key("ATTACK") ~= nil, tag .. ": the round keys are there") then
				return
			end
			local slots = {}
			for i, u in ipairs(Hud.Bench(B)) do
				slots[i] = u.slot
			end
			local function is(got, want, what)
				T.check(got == want, tag .. ": " .. what, "sent '" .. got .. "', wanted '" .. want .. "'")
			end
			local function tap(id)
				return H3.sent(function()
					local g = H3.finger(H3.key(id)).Down()
					KC.advance(0.1)
					g.Up()
					KC.advance(0.1)
				end)
			end
			b.Energy(10)
			is(tap("ATTACK"), "Element", "a tap on ATTACK = the element")
			is(tap("DASH"), "Dash", "DASH = the pet's dash")
			is(tap("H1"), "Buff:" .. slots[1], "a tap on the first face = its buff")
			is(tap("H2"), "Buff:" .. slots[2], "a tap on the second = its buff")
			is(tap("CHEER"), "Cheer", "the heart = CHEER")
			is(tap("BACK"), "Retreat", "a clean tap on BACK = out")
			B.retreated = true
			KC.advance(0.2)
			is(tap("BACK"), "Engage", "stepped out, the same key goes back in")
			B.retreated = false
			KC.advance(0.2)
			is(H3.sent(function()
				local g = H3.finger(H3.key("H2")).Down()
				KC.advance(0.7)
				g.Up()
				KC.advance(0.1)
			end), "Swap:" .. slots[2], "a face held 0.5 s = the swap, no buff with it")
			is(H3.sent(function()
				H3.finger(H3.key("BACK")).Down().To(4, 16).Up()
			end), "", "a thumb that lands on BACK and moves 16 px does nothing")
			is(H3.sent(function()
				H3.finger(H3.key("BACK")).Down().To(0, 60).Up()
			end), "", "nor one that drags off it to walk")
			is(H3.sent(function()
				local g = H3.finger(H3.key("BACK"))
				g.Input.UserInputState = Enum.UserInputState.Change
				g.Down().Up()
			end), "", "nor one that slides onto it from elsewhere")
			-- (last round) a face knows its finger
			local f1 = function()
				return H3.finger(H3.key("H1"))
			end
			is(H3.sent(function()
				local g = f1().Down()
				KC.advance(0.2)
				g.To(-80, 0)
				KC.advance(0.6)
				g.Up()
			end), "", "a finger that slides off a face = no swap, no buff")
			is(H3.sent(function()
				local g = f1().Down()
				KC.advance(0.2)
				g.Input.UserInputState = Enum.UserInputState.End -- (lifted, and no event told the key)
				KC.advance(0.6)
			end), "", "a finger lifted unheard = no swap")
			is(H3.sent(function()
				local g = f1().Down()
				KC.advance(0.2)
				g.Input.Position = g.Input.Position + Vector3.new(-120, 0, 0)
				g.Input.UserInputState = Enum.UserInputState.End
				Mock.FireSignal(UIS, "InputEnded", g.Input, true)
				KC.advance(0.6)
			end), "", "lifted beside the key, only the screen heard it = nothing")
			is(H3.sent(function()
				local g, two = f1().Down(), f1()
				KC.advance(0.2)
				two.Input.UserInputState = Enum.UserInputState.Change
				two.Down().To(-80, 0)
				KC.advance(0.2)
				two.Up()
				KC.advance(0.3)
				g.Up()
			end), "Swap:" .. slots[1], "a second finger that crosses the held face neither ends the hold nor sends its own")
			is(H3.sent(function()
				local g, two = f1().Down(), f1()
				KC.advance(0.3)
				two.Down()
				KC.advance(0.1)
				two.Up()
				KC.advance(0.2)
				g.Up()
			end), "Swap:" .. slots[1], "nor one that taps on it")
			is(H3.sent(function()
				local two = f1()
				two.Input.UserInputState = Enum.UserInputState.Change
				two.Down()
				KC.advance(0.7)
				two.Up()
			end), "", "a finger that comes from elsewhere and rests on a face = nothing")
			is(H3.sent(function()
				local g = f1().Down()
				KC.advance(0.2)
				g.To(0, -25) -- (3 px off the key: a thumb rolls)
				KC.advance(0.4)
				g.Up()
			end), "Swap:" .. slots[1], "a thumb that rolls 3 px over the edge still swaps")
			is(tap("H1"), "Buff:" .. slots[1], "and a tap is the buff again")
			b.Energy(shared("BattleCatalog").Fighter.SpecialMeterMax or 100)
			is(tap("ATTACK"), "Element", "a full meter: a short tap is still the element")
			is(H3.sent(function()
				local g = H3.finger(H3.key("ATTACK")).Down()
				KC.advance(0.5)
				g.Up()
				KC.advance(0.1)
			end), "Special", "held 0.4 s = the special, once")
			is(H3.sent(function()
				H3.finger(H3.key("ATTACK")).Down().To(-80, 0)
				KC.advance(0.6)
			end), "", "a slide off it = nothing")
			is(H3.sent(function()
				local a = H3.finger(H3.key("ATTACK")).Down()
				KC.advance(0.2)
				H3.finger(H3.key("DASH")).Down().Up()
				KC.advance(0.3)
				a.Up()
			end), "Dash,Special", "ATTACK held and DASH tapped beside it: both count")
			local picks, real = 0, BC.ScreenPick
			BC.ScreenPick = function(...)
				picks = picks + 1
				return real(...)
			end
			tap("H1")
			BC.ScreenPick = real
			T.eq(picks, 0, tag .. ": a tap on a key picks no enemy")
			T.check(H3.key("ATTACK"):IsA("TextButton") and not H3.key("ATTACK").Parent.Active, tag .. ": the keys are buttons (Roblox keeps their finger off the camera and the stick), the sheet they lie on takes none")
		end)
	end
	KC.flushErrors("hc_h3_keys_do")
end)

----------------------------------------------------------------------------------------------------
S.hc_h3_keys_looks = guarded("hc_h3_keys_looks", function()
	local SIGN = shared("Theme").Sign
	local now = os.clock
	for _, s in ipairs({ SIZES[1], SIZES[3], SIZES[6], SIZES[8] }) do
		H3.fight(s, "keys looks", "Raid", {}, function(tag, b, B, Hud)
			if not T.check(H3.key("ATTACK") ~= nil, tag .. ": the round keys are there") then
				return
			end
			local f = B.units[B.fighterId]
			local bench = Hud.Bench(B)
			local function state(fn)
				fn()
				Hud.ringAt = 0
				KC.advance(0.12)
			end
			local function ready()
				B.cd.Element, B.cd.Dash, B.cd.Swap, B.cd.Cheer, B.cd.Retreat = 0, 0, 0, 0, 0
				for i = 1, 4 do
					B.cd.Buff[i] = 0
				end
				B.retreated, B.cheerUntil = false, nil
			end
			b.Energy(0)
			state(ready)
			for _, id in ipairs({ "ATTACK", "H1", "H2", "CHEER", "BACK" }) do
				T.check(H3.look(id) == "ready" and H3.text(H3.key(id), "Count") == nil, tag .. ": " .. id .. " ready, no number", tostring(H3.look(id)))
			end
			T.check(shown(H3.key("H1").Disc:FindFirstChild("Mark")) and H3.key("H1").Disc:FindFirstChild("View") ~= nil, tag .. ": a face has the pet and the small swap mark")
			state(function()
				B.cd.Element = now() + B.cdLen.Element / 2 - 0.2
				B.cd.Buff[bench[1].slot] = now() + 11.5
				B.cd.Retreat = now() + 8
				B.cd.Cheer = now() + 15
			end)
			local a = H3.key("ATTACK")
			T.check(H3.look("ATTACK") == "wait" and tonumber(H3.text(a, "Count")) == math.ceil(B.cdLen.Element / 2 - 0.4) and a:GetAttribute("Lit") == 4 and H3.gold(a) > 0,
				tag .. ": ATTACK waits: its seconds, half its edge gold", tostring(H3.text(a, "Count")) .. " / " .. tostring(a:GetAttribute("Lit")))
			for _, c in ipairs({ { "H1", "12" }, { "BACK", "8" }, { "CHEER", "15" } }) do
				local k = H3.key(c[1])
				local n = H3.text(k, "Count")
				if T.check(n == c[2] and H3.look(c[1]) == "wait", tag .. ": " .. c[1] .. " shows its seconds", tostring(n)) then
					local l = k:FindFirstChild("Count", true)
					whole(tag, l)
					local w = SmokeCommon.RealWidth(l.Text, l.TextSize, l.Font, true) or 0
					T.check(w <= k.Disc.AbsoluteSize.X - 6, tag .. ": " .. c[1] .. "'s number inside its disc", fmt("%.1f", w))
				end
			end
			state(ready)
			local last = -1
			for _, m in ipairs({ 0, 25, 50, 90 }) do
				b.Energy(m)
				local h = a:GetAttribute("Meter") or 0
				T.check(h % 2 == 0 and h > last and h <= a.Disc.AbsoluteSize.Y - 4, tag .. ": the energy at " .. m .. " %, in whole steps", fmt("%d px", h))
				last = h
			end
			b.Energy(100)
			state(function()
				B.cd.Element = now() + 3
			end)
			local hold = a:FindFirstChild("HoldTag")
			local wordW = SmokeCommon.RealWidth("HOLD", hold.Word.TextSize, hold.Word.Font, true) or 0
			T.check(hold.AbsoluteSize.X - 4 >= wordW + 4, tag .. ": HOLD has air inside its tag", fmt("%.1f in %.0f", wordW, hold.AbsoluteSize.X))
			T.check(H3.look("ATTACK") == "want" and shown(hold) and H3.text(a, "Count") == nil, tag .. ": a full meter lights ATTACK whatever the element's wait, HOLD over it", tostring(H3.look("ATTACK")))
			whole(tag, hold:FindFirstChild("Word"))
			local hr, rr = rect(hold), rect(H3.key("RUN").Disc)
			T.check(not over(hr, rr) and hr.Y >= 58 and hr.X >= 0 and hr.R <= s[1] and hr.R - hr.X <= a.Disc.AbsoluteSize.X + 8, tag .. ": HOLD stands off RUN and on the screen", show(hr) .. " / " .. show(rr))
			-- DASH now
			B.cue, B.cd.Dash = "Dash", 0
			local d, blinked, halo = H3.key("DASH"), {}, nil
			for i = 0, 9 do
				Hud.RingUpdate(B, i * 0.1, f)
				halo = d.Disc:FindFirstChild("Halo") or halo
				blinked[halo ~= nil and halo.Visible == true] = true
			end
			local solid = false
			for _, c in ipairs(d.Disc:GetChildren()) do
				solid = solid or (c.Name == "Px" and c.BackgroundColor3 == SIGN.Sky and c.BackgroundTransparency == 0)
			end
			T.check(d:GetAttribute("Look") == "want" and solid, tag .. ": a coming attack lights DASH in solid sky", tostring(d:GetAttribute("Look")))
			T.check(blinked[true] == true and blinked[false] == true, tag .. ": its ring of light blinks")
			local h = rect(halo)
			T.check(h.X >= 0 and h.R <= s[1] and h.Y >= 58 and h.B < client("UI/TouchPad").Jump().Y0, tag .. ": the light stays on the screen and off the jump button", show(h))
			B.cd.Dash = now() + 2
			Hud.RingUpdate(B, now(), f)
			T.eq(d:GetAttribute("Look"), "wait", tag .. ": a DASH that must wait never says 'now'")
			b.Energy(0)
			state(ready)
			-- the swap's own wait
			state(function()
				B.cd.Swap = now() + 7
			end)
			local h2 = H3.key("H2")
			T.check(h2.Disc.Mark.BackgroundColor3 == SIGN.NavyLip and H3.look("H2") == "ready", tag .. ": while no swap can be made the mark is grey, the buff stays ready")
			local shakes = h2:GetAttribute("Shakes") or 0
			local g = H3.finger(h2).Down()
			KC.advance(0.35)
			T.check((h2:GetAttribute("Lit") or 0) >= 1, tag .. ": a held face's edge runs round")
			KC.advance(0.3)
			local said, look = H3.text(h2, "Count"), H3.look("H2")
			g.Up()
			T.check(said == "7" and look == "wait" and h2:GetAttribute("Shakes") == shakes + 1, tag .. ": held then, it shakes and says the swap's own seconds", tostring(said) .. " / " .. tostring(look))
			KC.advance(1.2)
			T.eq(H3.text(h2, "Count"), nil, tag .. ": for a moment")
			bench[1].hp = 0
			Hud.RingUpdate(B, now(), f)
			T.check(H3.look("H1") == "ko" and H3.text(H3.key("H1"), "Count") == "KO", tag .. ": a helper that is down says KO", tostring(H3.look("H1")))
			state(function()
				B.cheerUntil = now() + 5
				B.retreated = true
			end)
			T.eq(H3.look("CHEER"), "on", tag .. ": CHEER glows gold while it works")
			T.eq(H3.look("BACK"), "want", tag .. ": stepped out, BACK is the red FIGHT key")
			state(ready)
			T.eq(H3.look("BACK"), "ready", tag .. ": and quiet again")
			local n = d:GetAttribute("Shakes") or 0
			B.cd.Dash = now() + 2
			H3.finger(d).Down().Up()
			local red = false
			for _, c in ipairs(d.Disc:GetChildren()) do
				red = red or (c.Name == "PxRing" and c.BackgroundColor3 == SIGN.Red)
			end
			T.check(red and d:GetAttribute("Shakes") == n + 1, tag .. ": a press that must wait shakes the key, its edge red")
			KC.advance(0.6)
		end)
	end
	KC.flushErrors("hc_h3_keys_looks")
end)

----------------------------------------------------------------------------------------------------
-- the PC world, a raid with both helpers: x, y, w, h (screen px) before the ring was built (6e23c2a5)
H3.PC = {
	["1280x720"] = { Fighter = "88,68 282x105", Helper1 = "88,188 98x141", Helper2 = "194,188 98x141", Cheer = "647,615 120x35", Retreat = "513,615 120x35", SpecialButton = "1186,603 70x70", TargetButton = "1114,619 51x51", ElementButton = "1195,504 51x51", DashButton = "1114,530 51x51", Row1 = "1030,125 240x35", Row2 = "1030,172 240x35" },
	["1920x1080"] = { Fighter = "107,70 352x131", Helper1 = "107,219 122x172", Helper2 = "237,219 122x172", Cheer = "967,950 150x44", Retreat = "803,950 150x44", SpecialButton = "1802,938 88x88", TargetButton = "1712,958 64x64", ElementButton = "1814,822 64x64", DashButton = "1712,846 64x64", Row1 = "1608,136 300x44", Row2 = "1608,193 300x44" },
}
S.hc_h3_keys_pc = guarded("hc_h3_keys_pc", function()
	for _, s in ipairs(only(false)) do
		H3.fight(s, "keys pc", "Raid", { Full = true }, function(tag)
			local root, bad = pg().NimbusBattle.Root, {}
			for name, want in pairs(H3.PC[s[1] .. "x" .. s[2]]) do
				local o = root:FindFirstChild(name, true)
				local r = o and shown(o) and rect(o)
				local got = r and fmt("%.0f,%.0f %.0fx%.0f", r.X, r.Y, r.R - r.X, r.B - r.Y) or "gone"
				if got ~= want then
					bad[#bad + 1] = name .. " " .. got .. ", was " .. want
				end
			end
			T.check(#bad == 0, tag .. ": a PC's keys, helpers, Cheer up! and Retreat stand where they stood", table.concat(bad, "; "))
			local ring = pg().NimbusBattle:FindFirstChild("RingKeys") -- (an earlier list's phone may have built it in this world)
			T.check(ring == nil or not ring.Visible, tag .. ": no round key on a PC")
			local swap = root:FindFirstChild("Swap", true)
			T.check(swap ~= nil and shown(swap) and shown(root:FindFirstChild("SpecialButton", true):FindFirstChild("Caption")), tag .. ": its Swap keys and the keys' names stay")
		end)
	end
	KC.flushErrors("hc_h3_keys_pc")
end)

----------------------------------------------------------------------------------------------------
-- milestone 3: health over the heads (owner decision 89 B)
--   hc_h3_heads         on touch no pet card; my fighter's plate: the gold arrow, three hearts, ten blocks in a gold edge, no words;
--                       it follows a swap; red under 30 %, the blocks a hit took flash, a lost heart blinks; whole pixels, few parts
--   hc_h3_heads_crowd   every other pet: a thin bar, see-through, for 2.5 s after a hit; solid on the enemy I fight; my hurt helpers
--                       keep theirs; none on a pet that is down; quiet when nothing happens; the numbers stand over my plate
--   hc_h3_foot          the line at the foot: my pet nearly down, out of the picture, a heart just lost; else away
--   hc_h3_heads_pc      (the PC world) the card stays, my plate is the arrow alone
----------------------------------------------------------------------------------------------------
-- time goes on, nobody fights: only what a check sets changes
function H3.quiet(b, seconds)
	for _ = 1, math.floor(seconds / 0.1 + 0.5) do
		b.Sim.t = b.Sim.t + 0.1
		local snap = b.Sim:Snapshot()
		snap.BattleId = b.Id
		b.Send("Snapshot", snap)
		KC.advance(0.1)
	end
end
function H3.sim(b, id)
	for _, u in ipairs(b.Sim.units) do
		if u.id == id then
			return u
		end
	end
end
function H3.hp(b, id, share)
	local u = H3.sim(b, id)
	u.hp = u.maxHp * share
end
function H3.down(b, id)
	local u = H3.sim(b, id)
	u.hp, u.alive, u.state = 0, false, 5
end
function H3.heal(b)
	for _, u in ipairs(b.Sim.units) do
		if u ~= b.Sim.boss and u.alive then
			u.hp, u.shield = u.maxHp, 0
		end
	end
	H3.quiet(b, 3.4)
end
function H3.plate(u)
	local g = u and u.card and u.card.Gui
	return g and g.Parent and g or nil
end
-- "off" | "solid" | "faint", and what is wrong with a thin bar's parts
function H3.bar(u)
	local g = H3.plate(u)
	if not g or not g.Enabled then
		return "off"
	end
	local bar = g:FindFirstChild("Thin")
	if not bar or not bar.Visible then
		return "no thin bar"
	end
	local want, bad = nil, nil
	for _, d in ipairs(bar:GetDescendants()) do
		local t = d:IsA("UIStroke") and d.Transparency or (d:IsA("Frame") and d.BackgroundTransparency < 1 and d.BackgroundTransparency) or nil
		if t then
			want = want or t
			bad = bad or math.abs(t - want) > 0.001
		end
	end
	return bad and "uneven" or (want == 0 and "solid") or (want == 0.45 and "faint") or tostring(want)
end
function H3.lit(bar)
	local n, colour = 0, nil
	for i = 1, 10 do
		local c = bar:FindFirstChild("Block" .. i)
		if c and c.Visible then
			n, colour = n + 1, colour or c.BackgroundColor3
		end
	end
	return n, colour
end
function H3.words(g)
	local out = {}
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" and d.Visible then
			out[#out + 1] = d.Text
		end
	end
	return table.concat(out, ",")
end
function H3.heart(h)
	for _, c in ipairs(h and h:GetChildren() or {}) do
		if not c:GetAttribute("Ring") then
			return c.BackgroundColor3
		end
	end
end

S.hc_h3_heads = guarded("hc_h3_heads", function()
	local SIGN = shared("Theme").Sign
	local BC = client("Controllers/BattleController")
	for _, s in ipairs(only(true)) do
		H3.fight(s, "heads", "Raid", {}, function(tag, b, B, Hud)
			local team = pg().NimbusBattle.Root:FindFirstChild("Team")
			T.check(team ~= nil and not shown(team), tag .. ": no pet card on the screen")
			local me = B.units[B.fighterId]
			local g = H3.plate(me)
			local arrow, hearts, bar = g and g:FindFirstChild("Arrow"), g and g:FindFirstChild("Hearts"), g and g:FindFirstChild("Bar")
			if not T.check(arrow and hearts and bar and g.Enabled and arrow.Visible and hearts.Visible and bar.Visible, tag .. ": my pet wears the arrow, the hearts and its bar", tostring(g and g.Enabled)) then
				return
			end
			T.eq(H3.words(g), "", tag .. ": no level, no name, no number on it")
			T.check(g.AlwaysOnTop and g.LightInfluence == 0 and g.Size.X.Scale == 0, tag .. ": pixels, over the world")
			local gold = false
			for _, d in ipairs(bar:GetChildren()) do
				gold = gold or (d.Name == "Edge" and d.BackgroundColor3 == SIGN.Gold)
			end
			local a, h1, h3, r = rect(arrow), rect(hearts:FindFirstChild("Heart1")), rect(hearts:FindFirstChild("Heart3")), rect(bar)
			T.check(gold and a.B <= h1.Y and h1.B <= r.Y and h1.X >= r.X - 0.5 and h3.R <= r.R + 0.5 and math.abs((a.X + a.R) - (r.X + r.R)) <= 2, tag .. ": from the top: arrow, hearts, the bar in its gold edge", show(a) .. " / " .. show(h1) .. " / " .. show(r))
			local tier = s[2] < 700 and 1 or 1.5
			T.check(r.R - r.X >= 74 * tier - 4 and r.R - r.X <= 80 * tier and g.Size.Y.Offset <= 42 * tier + 12, tag .. ": its size", show(r) .. " in " .. tostring(g.Size))
			local ragged = {}
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("GuiObject") and (d.AbsolutePosition.X % 1 ~= 0 or d.AbsolutePosition.Y % 1 ~= 0 or d.AbsoluteSize.X % 1 ~= 0 or d.AbsoluteSize.Y % 1 ~= 0) then
					ragged[#ragged + 1] = d.Name
				end
			end
			T.check(#ragged == 0, tag .. ": whole pixels", table.concat(ragged, ","))
			H3.heal(b)
			local n, c = H3.lit(bar)
			T.check(n == 10 and c == SIGN.Grass, tag .. ": full = ten green blocks", tostring(n))
			H3.hp(b, me.id, 0.62)
			local took = false
			for _ = 1, 8 do
				H3.quiet(b, 0.1)
				for i = 1, 10 do
					took = took or (bar["Block" .. i].Visible and bar["Block" .. i].BackgroundColor3 == SIGN.Red)
				end
			end
			H3.quiet(b, 0.6)
			n, c = H3.lit(bar)
			T.check(took and n == 7 and c == SIGN.Grass, tag .. ": a hit: the lost blocks flash red, 62 % = seven blocks", tostring(took) .. " " .. tostring(n))
			H3.hp(b, me.id, 0.18)
			H3.quiet(b, 1.2)
			n, c = H3.lit(bar)
			T.check(n == 2 and c == SIGN.Red, tag .. ": under 30 % red", tostring(n))
			H3.hp(b, me.id, 0.004)
			H3.quiet(b, 1.2)
			T.eq((H3.lit(bar)), 1, tag .. ": alive = at least one block")
			-- a lost heart
			H3.hp(b, me.id, 1)
			H3.quiet(b, 1)
			T.check(H3.heart(hearts.Heart3) == SIGN.Red, tag .. ": three red hearts")
			H3.down(b, Hud.Bench(B)[2].id) -- (a heart = a pet of mine that stands)
			local white, red = false, false
			for _ = 1, 12 do
				H3.quiet(b, 0.1)
				white = white or H3.heart(hearts.Heart3) == SIGN.Tile
				for _, d in ipairs(bar:GetChildren()) do
					red = red or (d.Name == "Edge" and d.BackgroundColor3 == SIGN.Red)
				end
			end
			H3.quiet(b, 0.4)
			T.check(white and red and H3.heart(hearts.Heart3) == SIGN.WellEdge and H3.heart(hearts.Heart2) == SIGN.Red, tag .. ": a lost heart blinks, the edge red for it, then it is grey", tostring(white) .. " " .. tostring(red))
			local parts = #g:GetDescendants()
			H3.quiet(b, 1)
			T.check(#g:GetDescendants() == parts and parts <= 120, tag .. ": built once", tostring(parts))
			-- another pet of mine fights: the plate goes with it
			local other = Hud.Bench(B)[1]
			local old = B.fighterId
			B.fighterId = other.id
			KC.advance(0.25)
			local g2 = H3.plate(other)
			T.check(g2 and g2.Enabled and g2:FindFirstChild("Bar") and g2.Bar.Visible and g2.Arrow.Visible and not g.Arrow.Visible and not g.Bar.Visible, tag .. ": after a swap the new fighter wears it, the old one a thin bar at most")
			B.fighterId = old
			KC.advance(0.25)
			T.check(g.Enabled and g.Arrow.Visible and g.Bar.Visible and not g2.Arrow.Visible, tag .. ": and back")
			T.check(BC.IsHudVisible(), tag .. ": the battle HUD counts as shown")
		end)
	end
	-- the menu keys stay away while a new fight runs, whatever closes
	H3.fight(SIZES[1], "heads result", "Raid", {}, function(tag)
		BC.HideResult()
		local k = menuKey("Pets")
		T.check(k == nil or not shown(k), tag .. ": an old result card's close does not bring the menu keys into the fight")
	end)
	KC.flushErrors("hc_h3_heads")
end)

S.hc_h3_heads_crowd = guarded("hc_h3_heads_crowd", function()
	local SIGN = shared("Theme").Sign
	local BC = client("Controllers/BattleController")
	for _, s in ipairs({ SIZES[1], SIZES[4], SIZES[7], SIZES[8] }) do
		H3.fight(s, "crowd", "Dungeon", {}, function(tag, b, B, Hud)
			local foes = {}
			for _, u in ipairs(B.list) do
				if not u.ally then
					foes[#foes + 1] = u
				end
			end
			if not T.check(#foes >= 3, tag .. ": (setup) enemies", tostring(#foes)) then
				return
			end
			H3.heal(b)
			B.lock = foes[1].id
			H3.quiet(b, 0.3)
			T.check(H3.bar(foes[1]) == "solid" and H3.bar(foes[2]) == "off" and H3.bar(foes[3]) == "off", tag .. ": only the enemy I fight shows its bar", H3.bar(foes[1]) .. " " .. H3.bar(foes[2]) .. " " .. H3.bar(foes[3]))
			T.eq(H3.words(H3.plate(foes[1])), "", tag .. ": no level sign")
			T.check(#H3.plate(foes[1]):GetDescendants() <= 6, tag .. ": a thin bar is five parts", tostring(#H3.plate(foes[1]):GetDescendants()))
			local thin = H3.plate(foes[1]).Thin
			local tier = s[2] < 700 and 1 or 1.5
			T.check(thin.Fill.BackgroundColor3 == SIGN.Red and H3.plate(foes[1]).Size == UDim2.fromOffset(48 * tier, 8 * tier), tag .. ": red, 48 x 8", tostring(H3.plate(foes[1]).Size))
			H3.hp(b, foes[2].id, 0.5)
			H3.quiet(b, 0.6)
			T.eq(H3.bar(foes[2]), "faint", tag .. ": an enemy that is hit shows a see-through bar")
			local f = H3.plate(foes[2]).Thin
			T.check(math.abs(f.Fill.AbsoluteSize.X / (f.Fill.AbsoluteSize.X + f.Well.AbsoluteSize.X) - 0.5) < 0.03, tag .. ": half of it left")
			T.eq(H3.bar(foes[3]), "off", tag .. ": the others none")
			H3.quiet(b, 1.4)
			T.eq(H3.bar(foes[2]), "faint", tag .. ": still there after 2 s")
			H3.quiet(b, 1)
			T.eq(H3.bar(foes[2]), "off", tag .. ": gone after 2.5 s")
			B.lock = foes[2].id
			H3.quiet(b, 0.3)
			T.check(H3.bar(foes[2]) == "solid" and H3.bar(foes[1]) == "off", tag .. ": the bar goes with the lock", H3.bar(foes[2]) .. " " .. H3.bar(foes[1]))
			local helper = Hud.Bench(B)[1]
			T.eq(H3.bar(helper), "off", tag .. ": a healthy helper shows none")
			H3.hp(b, helper.id, 0.4)
			H3.quiet(b, 4)
			T.eq(H3.bar(helper), "faint", tag .. ": a hurt helper keeps its see-through bar")
			T.check(H3.plate(helper).Thin:FindFirstChildOfClass("UIStroke").Color == SIGN.Gold and H3.plate(helper).Thin.Fill.BackgroundColor3 == SIGN.Grass, tag .. ": green in a gold edge: mine")
			H3.heal(b)
			-- nothing happens: nothing is written
			local w0 = 0
			for _, u in ipairs(B.list) do
				w0 = w0 + (u.cardWrites or 0)
			end
			H3.quiet(b, 3)
			local w1 = 0
			for _, u in ipairs(B.list) do
				w1 = w1 + (u.cardWrites or 0)
			end
			T.eq(w1, w0, tag .. ": a quiet moment writes nothing")
			-- the numbers stand over my plate
			local me = B.units[B.fighterId]
			local plate = H3.plate(me)
			local top = plate.Size.Y.Offset * (0.5 + plate.SizeOffset.Y)
			local Fx = BC._Fx
			Fx.ClearAll()
			local call = Fx.Say(me, 0.8, "DASH!", Color3.new(1, 1, 1), 34, 1)
			T.check(call and call.gui.SizeOffset.Y * call.gui.Size.Y.Offset - call.label.TextSize / 2 >= top and call.gui.StudsOffset.Y >= plate.StudsOffset.Y, tag .. ": 'DASH!' stands over the arrow", call and fmt("%.1f over %.1f", call.gui.SizeOffset.Y * call.gui.Size.Y.Offset, top))
			local total = Fx.Total(me, 1200)
			local foot = total.gui.SizeOffset.Y * total.gui.Size.Y.Offset - total.chip.Size.Y.Offset / 2
			T.check(foot >= top, tag .. ": so does the damage total", fmt("%.1f over %.1f", foot, top))
			local call2 = Fx.Say(me, 0.8, "DASH!", Color3.new(1, 1, 1), 34, 1)
			T.check(call2.gui.SizeOffset.Y * call2.gui.Size.Y.Offset - call2.label.TextSize / 2 >= foot + total.chip.Size.Y.Offset, tag .. ": and 'DASH!' over the total")
			Fx.ClearAll()
			-- a pet that is down has none
			B.lock = foes[3].id
			H3.quiet(b, 0.3)
			H3.down(b, foes[3].id)
			H3.quiet(b, 0.6)
			T.eq(H3.bar(foes[3]), "off", tag .. ": a pet that is down shows none")
		end)
	end
	-- a teammate's pet follows the same rule
	H3.fight(SIZES[1], "crowd raid", "Raid", {}, function(tag, b, B)
		local mate
		for _, u in ipairs(B.list) do
			if u.ally and not u.mine and not u.benched and u.model then
				mate = mate or u
			end
		end
		H3.heal(b)
		if T.check(mate ~= nil, tag .. ": (setup) a teammate") then
			T.eq(H3.bar(mate), "off", tag .. ": a teammate's pet shows none")
			H3.hp(b, mate.id, 0.7)
			H3.quiet(b, 0.6)
			T.check(H3.bar(mate) == "faint" and H3.plate(mate).Thin.Fill.BackgroundColor3 == SIGN.Grass and H3.plate(mate).Thin:FindFirstChildOfClass("UIStroke").Color == SIGN.Text, tag .. ": until it is hit: green, see-through, a dark edge", H3.bar(mate))
		end
	end)
	-- a duel: the other fighter is always readable (it is my pet's target)
	H3.fight(SIZES[1], "crowd duel", "Duel", {}, function(tag, b, B)
		b.Run(2)
		local me = B.units[B.fighterId]
		local foe = me and B.units[me.target or -1]
		T.check(foe ~= nil and H3.bar(foe) == "solid", tag .. ": the enemy my pet attacks by itself is solid", foe and H3.bar(foe) or "no target")
	end)
	KC.flushErrors("hc_h3_heads_crowd")
end)

S.hc_h3_foot = guarded("hc_h3_foot", function()
	local SIGN, Theme = shared("Theme").Sign, shared("Theme")
	local TP = client("UI/TouchPad")
	local spot = nil -- (where the camera sees my pet)
	Mock.Project = function(_, _pos)
		return spot or Vector3.new(Mock.Viewport.X / 2, Mock.Viewport.Y / 2, 10)
	end
	local okAll, errAll = pcall(function()
		for _, s in ipairs(only(true)) do
			H3.fight(s, "foot", "Raid", {}, function(tag, b, B, Hud)
				local me = B.fighterId
				local ring = pg().NimbusBattle:FindFirstChild("RingKeys")
				local line = ring and ring:FindFirstChild("FootLine")
				if not T.check(line ~= nil, tag .. ": the line is there") then
					return
				end
				local function on()
					return shown(line)
				end
				local function red()
					local rim = line:FindFirstChild("Rim")
					return rim ~= nil and rim.Visible
				end
				H3.heal(b)
				T.check(not on(), tag .. ": all is well: no line")
				H3.hp(b, me, 0.32)
				H3.quiet(b, 0.6)
				T.check(not on(), tag .. ": 32 % on the way down: none yet")
				H3.hp(b, me, 0.18)
				H3.quiet(b, 0.6)
				T.check(on() and red(), tag .. ": under 30 %: the line, its rim red", tostring(on()))
				local r = rect(line)
				local J = TP.Jump()
				local wantY = s[2] - 23
				if J.X0 < s[1] / 2 + 108 then
					wantY = math.max(wantY, math.min(s[2] - 20, J.Y1)) -- (a tall phone: under the jump button)
				end
				T.check(math.abs(r.X - (s[1] / 2 - 108)) <= 1 and r.R - r.X == 216 and r.B - r.Y == 20 and math.abs(r.Y - wantY) < 0.5, tag .. ": 216 x 20 in the middle of the foot", show(r))
				local num = line:FindFirstChild("Hp")
				whole(tag, num)
				T.eq(num.Text, Theme.Short(math.ceil(H3.sim(b, me).hp - 0.0001)), tag .. ": it says the health")
				local n, c = H3.lit(line.Bar)
				T.check(n == 2 and c == SIGN.Red and line.Bar.Visible, tag .. ": two red blocks", tostring(n))
				local nr, br, hr = rect(num), rect(line.Bar), rect(line.Hearts)
				T.check(hr.R < br.X and br.R <= nr.X + 0.5 and nr.R <= r.R and hr.X >= r.X and br.R - br.X >= 80, tag .. ": hearts, bar, number side by side inside it", show(hr) .. show(br) .. show(nr))
				local list = { { "line", r } }
				for _, id in ipairs({ "ATTACK", "DASH", "RUN", "H1", "H2", "CHEER", "BACK" }) do
					list[#list + 1] = { id, rect(H3.key(id)) }
				end
				list[#list + 1] = { "jump", { X = J.X0, Y = J.Y0, R = J.X1, B = J.Y1 } }
				apart(tag, list)
				T.check(not line.Active and not line:IsA("GuiButton") and scaleOf(line) == 1, tag .. ": it takes no finger")
				H3.hp(b, me, 0.32)
				H3.quiet(b, 0.6)
				T.check(on(), tag .. ": 32 % on the way up: still there (no flicker)")
				H3.hp(b, me, 0.36)
				H3.quiet(b, 0.6)
				T.check(not on(), tag .. ": away from 35 %")
				H3.heal(b)
				-- out of the picture
				spot = Vector3.new(-60, 100, 10)
				H3.quiet(b, 0.6)
				T.check(not on(), tag .. ": out of the picture for half a second: not yet")
				H3.quiet(b, 0.8)
				T.check(on() and not red() and (H3.lit(line.Bar)) == 10, tag .. ": for more than a second: the line in its normal colours")
				spot = nil
				H3.quiet(b, 0.2)
				T.check(not on(), tag .. ": back in the picture: away")
				spot = Vector3.new(100, 100, -5)
				H3.quiet(b, 1.4)
				T.check(on(), tag .. ": behind the camera counts too")
				spot = nil
				H3.quiet(b, 0.2)
				H3.down(b, Hud.Bench(B)[2].id)
				H3.quiet(b, 0.8)
				T.check(on() and not red() and H3.heart(line.Hearts.Heart2) == SIGN.Red and H3.heart(line.Hearts.Heart3) == SIGN.WellEdge, tag .. ": a heart was lost: the line for a moment")
				H3.quiet(b, 2)
				T.check(not on(), tag .. ": and away again")
				H3.hp(b, me, 0.1)
				H3.quiet(b, 0.5)
				b.End()
				KC.advance(0.3)
				T.check(not on(), tag .. ": not after the fight")
			end)
		end
	end)
	Mock.Project = nil
	T.check(okAll, "h3 foot: ran", tostring(errAll))
	KC.flushErrors("hc_h3_foot")
end)

S.hc_h3_heads_pc = guarded("hc_h3_heads_pc", function()
	for _, s in ipairs(only(false)) do
		H3.fight(s, "heads pc", "Dungeon", {}, function(tag, b, B, Hud)
			local team = pg().NimbusBattle.Root:FindFirstChild("Team")
			T.check(team and shown(team:FindFirstChild("Fighter")), tag .. ": the pet card stays")
			H3.heal(b)
			local g = H3.plate(B.units[B.fighterId])
			T.check(g and g.Enabled and g.Arrow.Visible and g:FindFirstChild("Bar") == nil and g:FindFirstChild("Hearts") == nil and H3.words(g) == "", tag .. ": my pet wears the arrow alone (its health is on the card)")
			T.check(g.Arrow.AbsoluteSize.X >= 20, tag .. ": big enough to find", tostring(g.Arrow.AbsoluteSize.X))
			local foes = {}
			for _, u in ipairs(B.list) do
				if not u.ally then
					foes[#foes + 1] = u
				end
			end
			B.lock = foes[1].id
			H3.hp(b, foes[2].id, 0.5)
			H3.quiet(b, 0.6)
			T.check(H3.bar(foes[1]) == "solid" and H3.bar(foes[2]) == "faint" and H3.bar(foes[3]) == "off", tag .. ": the other pets' bars by the same rules", H3.bar(foes[1]) .. " " .. H3.bar(foes[2]) .. " " .. H3.bar(foes[3]))
			H3.hp(b, B.fighterId, 0.1)
			H3.quiet(b, 0.6)
			local ring = pg().NimbusBattle:FindFirstChild("RingKeys")
			local line = ring and ring:FindFirstChild("FootLine")
			T.check(line == nil or not shown(line), tag .. ": no line at the foot")
			T.eq(#Hud.F.Hearts, 3, tag .. ": the hearts on the card")
		end)
	end
	KC.flushErrors("hc_h3_heads_pc")
end)

return S
