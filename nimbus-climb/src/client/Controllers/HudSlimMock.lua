-- HudSlimMock.lua: PITCH 6 MOCK-UP (branch hc-hudslim, owner words 84). NOT the final build, never merge it.
--
-- One switch: the attribute workspace.HudSlim, a list of options such as "T1A+T2A". No attribute = the game as it is.
--   T1A top line        T1B corner plate   T1C slim bar      the boss bar in a raid (T1A: every pet battle's top card)
--   T2A slim card       T2B tiles          T2C foot bar      my pet's card and my two helpers
--   T3A hide when full  T3B slim always    T3C clear walk    the HUD while walking
--   T4A top line        T4B left rail      T4C fold chip     the obby match card
-- It works on the running client: the numbers and words are read from the live battle / the live labels, the real buttons
-- (Leave, Cheer, Back, the helpers' faces, Swap, the match's Leave) are moved, not copied, so they keep their work. New
-- parts are the kit's own (NeonKit Sign card, SignKit.FitBlocks, PixelIcon). It runs after the game's own layout.
-- Plain Lua 5.1 syntax only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local SignKit = require(Shared:WaitForChild("SignKit"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local Config = require(Shared:WaitForChild("Config"))
local client = script.Parent.Parent
local NeonKit = require(client:WaitForChild("UI"):WaitForChild("NeonKit"))
local SIGN = Theme.Sign
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local M = {}
local GUI, GUI_TOP, GUI_LOW = "NimbusHudSlim", "NimbusHudSlimTop", "NimbusHudSlimLow"
local ELEMENT_ICON = { Water = "drop", Flame = "flame", Frost = "flake", Nature = "leaf", Earth = "mountain", Storm = "bolt", Celestial = "sparkle", Shadow = "moon" }
local COIN = Theme.Currency.Tokens.Icon -- (the match card's own token mark)
local BAND_Y, BAND_H = 5, 48 -- Roblox's top band on a phone (the Shop pill's own box)

local C = {} -- this pass: W, H, phone, T (text px), under / top (the two ScreenGuis), opts
local controllers = {}
local function ctrl(name)
	if controllers[name] == nil then
		local m = script.Parent:FindFirstChild(name)
		local ok, t = pcall(function()
			return m and require(m)
		end)
		controllers[name] = (ok and type(t) == "table") and t or false
	end
	return controllers[name] or nil
end

----------------------------------------------------------------------
-- drawing (screen px everywhere: these two ScreenGuis carry no UIScale)
----------------------------------------------------------------------
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function screenGui(name, order)
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild(name)
	if pg and not g then
		g = make("ScreenGui", { Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	end
	return g
end

-- a named group (measure_cover.py reads the name); an empty box at 0,0: its children carry screen positions
local function group(name, onTop)
	return make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 0) },
		onTop == "low" and C.low or (onTop and C.top or C.under))
end

local function width(s, px, role)
	-- (the width the label is drawn at: Theme.Measure reads "Wave 2/2" 10 px short)
	local l = Theme.Label(tostring(s), role or "Heading", { Size = px or C.T })
	l.TextSize = px or C.T
	l.Size = UDim2.fromOffset(2000, 50)
	l.Parent = C.under
	local w = l.TextBounds.X
	l:Destroy()
	return ceil(w) + 2
end

local function text(g, name, x, y, w, h, s, px, o)
	o = o or {}
	local l = Theme.Label(tostring(s), o.role or "Heading", { Size = px or C.T })
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextSize = px or C.T
	l.TextColor3 = o.color or SIGN.Text
	l.TextXAlignment = Enum.TextXAlignment[o.xa or "Left"]
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.TextWrapped = false
	l.ZIndex = o.z or 4
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Parent = g
	return l
end

local function edge(o, color, th)
	make("UIStroke", { Name = "SignEdge", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter, Color = color or SIGN.Wood, Thickness = th or 2 }, o)
end

local function box(g, name, x, y, w, h, face, lip, lipPx, z, th)
	local f = make("Frame", { Name = name, BackgroundColor3 = face, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 3 }, g)
	if th ~= 0 then
		edge(f, SIGN.Wood, th or 2)
	end
	if lip then
		make("Frame", { Name = "Lip", BackgroundColor3 = lip, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, lipPx or 3), ZIndex = z or 3 }, f)
	end
	return f
end

-- the kit's stone card (wood edge, lip in the role's colour, the kit's bevel and hard shadow)
local function card(g, name, x, y, w, h, lip, lipPx, face)
	local c = NeonKit.Card({ Name = name, Skin = "Sign", Face = face or SIGN.Stone, Color = lip or SIGN.StoneLip, LipPx = lipPx or 4, Parent = g, Size = UDim2.fromOffset(w, h) })
	c.Root.Position = UDim2.fromOffset(x, y)
	c.Root.ZIndex = 1
	return c.Root
end

local function icon(g, name, x, y, px, color, z)
	local i = PixelIcon.New(g, name, px or 18, color or SIGN.Text)
	if i then
		i.Name = "Icon_" .. name
		i.Position = UDim2.fromOffset(x, y)
		i.ZIndex = z or 5
	end
	return i
end

-- a square tag: icon and / or word; returns its width
local function chipW(word, ic)
	return (ic and 18 or 0) + (word and width(word) or 0) + (word and 10 or 4) + ((word and ic) and 5 or 0)
end
-- the angry boss's tag: today's pill says "Enraged", and "Enraged - DASH!" while the deadly attack is coming. The word DASH!
-- always shows (on a small phone the calm tag is the skull alone)
local function rageTag(f, wide, long)
	if f.Danger then
		return { "Enraged", long and "Enraged - DASH!" or "DASH!", SIGN.Red, "skull" }
	end
	return { "Enraged", wide and "Enraged" or nil, SIGN.Red, "skull" }
end
local function chip(g, name, x, y, word, face, ic, h, icColor)
	h = h or 18
	local w = chipW(word, ic)
	local f, ink = Theme.ReadableFace(face, 4.5)
	box(g, name, x, y, w, h, f, nil, nil, 3)
	if ic then
		icon(g, ic, x + (word and 4 or 2), y + floor((h - 18) / 2), 18, icColor or ink)
	end
	if word then
		text(g, name .. "Word", x + (ic and 27 or 5), y, w - (ic and 29 or 6), h, word, C.T, { color = ink, z = 5 })
	end
	return w
end

local function lit(frac, n)
	return (frac <= 0) and 0 or max(1, ceil(min(1, frac) * n - 1e-6))
end

local function bar(g, name, x, y, w, h, n, k, fill, lip, o)
	o = o or {}
	local row = SignKit.FitBlocks(g, { Name = name, Count = n, Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), Gap = o.gap or 2, Weight = o.weight or "Bar", Fill = fill, FillLip = lip, ZIndex = o.z or 4 })
	SignKit.FillBlocks(row, k)
	return row
end

-- the boss bar's form: a wood track, the sunk face, the red blocks in it
local function track(g, x, y, w, h, frac)
	box(g, "HpTrack", x, y, w, h, SIGN.Well, nil, nil, 3, 2)
	local n = (w > 420) and 30 or ((w > 200) and 20 or ((w > 130) and 12 or 10))
	if C.phone then -- (pitch 7: whole-pixel blocks left up to 40 px of the track empty: the count that fills it best)
		local best = nil
		for k = n - 3, n + 6 do
			local cell = floor((w - 4 + 2) / k)
			local left = (w - 4 + 2) - cell * k
			if cell >= 8 and (best == nil or left < best) then
				best, n = left, k
			end
		end
	end
	bar(g, "Hp", x + 2, y + 2, w - 4, h - 4, n, lit(frac, n), SIGN.Red, SIGN.RedLip, { z = 4 })
end

----------------------------------------------------------------------
-- the real parts
----------------------------------------------------------------------
local function inset()
	return GuiService:GetGuiInset().Y
end

local function insetOf(o)
	local gui = o:FindFirstAncestorWhichIsA("ScreenGui")
	return (gui and gui.IgnoreGuiInset) and 0 or inset()
end

-- a real part moved to a screen box; its own layout scale is kept (text and edges as the game draws them)
local function moveReal(o, x, y, w, h)
	local p = o.Parent
	local s = max(0.05, SignKit.LayoutScale(o))
	local dy = insetOf(o)
	local px, py = 0, 0
	if p and p:IsA("GuiObject") then
		px, py = p.AbsolutePosition.X, p.AbsolutePosition.Y
	end
	o.AnchorPoint = Vector2.new(0, 0)
	o.Position = UDim2.fromOffset((x - px) / s, (y - dy - py) / s)
	o.Size = UDim2.fromOffset(w / s, h / s)
end

local function rectOf(o)
	return o.AbsolutePosition.X, o.AbsolutePosition.Y + insetOf(o), o.AbsoluteSize.X, o.AbsoluteSize.Y
end

local function find(guiName, ...)
	local o = LocalPlayer.PlayerGui:FindFirstChild(guiName)
	for _, n in ipairs({ ... }) do
		o = o and o:FindFirstChild(n)
	end
	return o
end

-- a real part put away for this pass (the next pass shows it again first, then decides anew)
local hidden = {}
local function hide(o)
	if o and o.Visible then
		o.Visible = false
		hidden[o] = true
	end
end

-- the top band's free room: from the Shop pill to Roblox's own right button
local function band()
	local pill = find("NimbusTopBar", "Pill")
	local x0 = 218
	if pill then
		local x, _, w = rectOf(pill)
		x0 = x + w
	end
	local x1 = C.W - 64
	if C.phone then
		return x0 + 12, BAND_Y, x1 - 4 - (x0 + 12), BAND_H - 2
	end
	x0 = x0 + 8
	local w = min(640, x1 - x0)
	if C.W / 2 - w / 2 >= x0 then
		x0 = floor(C.W / 2 - w / 2)
	else
		w = floor(2 * (C.W / 2 - x0))
	end
	return x0, 7, w, 44
end

local function leaveTo(b, x, y, w, h)
	if not b then
		return
	end
	moveReal(b, x, y, w, h)
	local hit = b:FindFirstChild("LeaveHit")
	if hit then
		local s = max(0.05, SignKit.LayoutScale(b))
		hit.Size = UDim2.fromOffset(max(w, 44) / s, max(h, 44) / s)
	end
end

----------------------------------------------------------------------
-- topic 1: the boss bar
----------------------------------------------------------------------
local function bossFacts(BC, B)
	local Hud = BC._Hud
	local u = Hud.BossUnit(B)
	if not u then
		return nil
	end
	local f = { Name = Hud.bossName.Text ~= "" and Hud.bossName.Text or tostring(u.name or ""), Timer = Hud.timer.Text, Frac = u.hp / max(1, u.maxHp),
		Short = Theme.Short(max(0, u.hp)), Max = Theme.Short(u.maxHp), Element = Hud.bossElement.Text, Color = Hud.bossElement.BackgroundColor3,
		Icon = ELEMENT_ICON[u.element or ""] or "bolt", Enraged = Hud.enragePill.Visible, Danger = B.enraged == true and B.lethalPending == true, Wave = Hud.wavePill.Visible and Hud.wavePill.Text or nil,
		Players = Hud.playersPill.Visible and Hud.playersPill.Text or nil }
	if type(B.share) == "number" then
		f.Share = floor(min(1, B.share) * 100 + 1e-6) .. "%"
		local nm = find("NimbusBattle", "Root", "TopCard", "BossBar", "ShareRow", "NextMedal")
		f.Medal = nm and (nm.Text:gsub(" at ", " ")) or nil
	end
	return f
end

-- a pet battle with no boss bar (a duel, a ring round, a dungeon wave): the strip's one row of words
local function plainStrip(BC, B)
	local Hud = BC._Hud
	local x, y, w = band()
	local timer, words = Hud.timer.Text, Hud.mode.Text
	local lw = Hud.leave.Visible and 64 or 0
	local tw = width(timer)
	local need = 8 + width(words) + 16 + tw + 10 + lw
	if C.phone then
		-- (a duel or a ring round on a small phone: the HUD already put the wallet in the band; the line stands right of it)
		local cur = find("NimbusHud", "TopRight", "Currency")
		if cur and cur.Visible then
			local cx, cy, cw = rectOf(cur)
			if cy < 58 and cx + cw + 10 > x then
				local x1 = x + w
				x = floor(cx + cw + 12)
				w = x1 - x
			end
		end
		w = min(w, max(need, 160))
	else
		x, w = floor(C.W / 2 - need / 2), need
	end
	local h = C.phone and (lw > 0 and 46 or 32) or 40
	local g = group("TopLine")
	card(g, "Strip", x, C.phone and lw == 0 and 13 or y, w, h)
	y = C.phone and lw == 0 and 13 or y
	text(g, "Mode", x + 8, y, w - 24 - tw - lw, h - 4, words)
	text(g, "Timer", x + w - 8 - lw - tw, y, tw, h - 4, timer, C.T, { xa = "Right" })
	if lw > 0 then
		leaveTo(Hud.leave, x + w - 62, y + 4, 56, h - 12)
	end
end

local T1 = {}
function T1.A(BC, B, f)
	local Hud = BC._Hud
	local x0, y0, w, h = band()
	local wide = w >= 470
	local g = group("TopLine")
	card(g, "Strip", x0, y0, w, h, f.Enraged and SIGN.RedLip or SIGN.StoneLip, 4)
	local lw, lh = C.phone and 56 or 76, C.phone and 34 or 32
	local r1, r2 = y0 + 3, y0 + (C.phone and 24 or 23)
	local lx = x0 + w - 6 - lw
	local right, x = x0 + w - 8, x0 + 8
	if Hud.leave.Visible then
		leaveTo(Hud.leave, lx, y0 + 4, lw, lh)
		right = lx - 9
	end
	if not C.phone and Hud.portraitImage and Hud.portrait.Visible and Hud.portraitImage.Image ~= "" then
		box(g, "Head", x0 + 6, y0 + 4, 32, 32, SIGN.NavyLip, nil, nil, 3)
		make("ImageLabel", { Name = "HeadImage", BackgroundTransparency = 1, Image = Hud.portraitImage.Image, Position = UDim2.fromOffset(x0 + 6, y0 + 4), Size = UDim2.fromOffset(32, 32), ZIndex = 4, ResampleMode = Enum.ResamplerMode.Pixelated, ScaleType = Enum.ScaleType.Fit }, g)
		x = x0 + 48
	end
	local bx = x
	local cw = width(f.Timer)
	text(g, "Timer", right - cw, r1, cw, 18, f.Timer, C.T, { xa = "Right", color = Hud.timer.TextColor3 })
	local nw = min(width(f.Name), C.phone and 130 or 180)
	text(g, "BossName", x, r1, nw, 18, f.Name)
	x = x + nw + 7
	local share = f.Share
	if f.Danger and not wide then
		share = nil -- (a small phone: the warning takes the share's room for those 3 s)
	end
	local shareW = share and chipW(share, "sword") or 0
	local tags = { { "Element", wide and f.Element or nil, f.Color, f.Icon } }
	if f.Enraged then
		tags[#tags + 1] = rageTag(f, wide, w >= 600)
	end
	if wide and f.Wave then
		tags[#tags + 1] = { "Wave", f.Wave, SIGN.Tile }
	end
	if wide and f.Players then
		tags[#tags + 1] = { "Players", f.Players, SIGN.Sky, "people" }
	end
	if B.Mode == "Dungeon" and Hud.mode.Text ~= "" then
		tags[#tags + 1] = { "Room", Hud.mode.Text, SIGN.Tile } -- (the room and the wave keep their words)
	end
	local limit = right - cw - 8 - ((wide or shareW == 0) and 0 or (shareW + 8))
	for _, t in ipairs(tags) do
		local tw = chipW(t[2], t[4])
		if x + tw > limit and t[1] == "Room" then
			t[2] = t[2]:match("Wave .*") or t[2] -- (a small phone: the wave alone)
			tw = chipW(t[2], t[4])
		end
		if x + tw <= limit then
			chip(g, t[1], x, r1, t[2], t[3], t[4], 17)
			x = x + tw + 7
		end
	end
	local row2 = right
	if share then
		if wide then
			local words = share
			if w >= 600 and f.Medal then
				words = f.Share .. " \194\183 " .. f.Medal
			end
			local sw = chipW(words, "sword")
			chip(g, "Share", right - sw, r2, words, SIGN.Tile, "sword", 16)
			row2 = right - sw - 12
		else
			chip(g, "Share", right - cw - 10 - shareW, r1, share, SIGN.Tile, "sword", 17)
		end
	end
	local num = wide and (f.Short .. " / " .. f.Max) or f.Short
	local numW = width(num)
	text(g, "HpText", row2 - numW, r2 - 1, numW, 17, num, C.T, { xa = "Right" })
	track(g, bx + 1, r2 + 1, row2 - numW - 8 - bx, 14, f.Frac)
end

function T1.B(BC, B, f)
	local Hud = BC._Hud
	local g = group("TopLine")
	local pw, ph, px, py = 192, 66, C.W - 202, 62
	if not C.phone then
		local cur = find("NimbusHud", "TopRight", "Currency")
		local cy, ch = 70, 0
		if cur and cur.Visible then
			local _
			_, cy, _, ch = rectOf(cur)
		end
		pw, ph = (C.H >= 1000) and 300 or 240, 90
		px, py = C.W - 12 - pw, cy + ch + 12
	end
	card(g, "Plate", px, py, pw, ph, f.Enraged and SIGN.RedLip or SIGN.StoneLip, 4)
	local right = px + pw - 8
	if Hud.leave.Visible then
		if C.phone then
			leaveTo(Hud.leave, C.W - 56 - 12 - 56, 9, 56, 40)
		else
			leaveTo(Hud.leave, right - 74, py + 7, 74, 26)
			right = right - 74 - 10
		end
	end
	local cw = width(f.Timer)
	local yy, hh = C.phone and py + 3 or py + 7, C.phone and 18 or 26
	text(g, "Timer", right - cw, yy, cw, hh, f.Timer, C.T, { xa = "Right", color = Hud.timer.TextColor3 })
	text(g, "BossName", px + 8, yy, right - cw - 6 - px - 8, hh, f.Name)
	right = px + pw - 8
	local num = (pw < 300) and f.Short or (f.Short .. " / " .. f.Max)
	local nw = width(num)
	local by = C.phone and py + 22 or py + 41
	text(g, "HpText", right - nw, by - 1, nw, 17, num, C.T, { xa = "Right" })
	track(g, px + 9, by + 1, right - nw - 8 - px - 9, 14, f.Frac)
	local x, ty = px + 9, C.phone and py + 42 or py + 63
	local tags = {}
	if f.Enraged then
		tags[#tags + 1] = rageTag(f, pw >= 300)
	end
	if f.Share then
		tags[#tags + 1] = { "Share", f.Share, SIGN.Tile, "sword" }
	end
	if f.Wave then
		tags[#tags + 1] = { "Wave", f.Wave, SIGN.Tile }
	end
	table.insert(tags, C.phone and #tags + 1 or 1, { "Element", nil, f.Color, f.Icon }) -- (a phone: only where it still fits)
	for _, t in ipairs(tags) do
		local tw = chipW(t[2], t[4])
		if x + tw <= right + 2 then
			chip(g, t[1], x, ty, t[2], t[3], t[4], 17)
			x = x + tw + 5
		end
	end
	-- the enemy list steps under the plate; on a phone one row and "+N more"
	local list = Hud.enemyList or {}
	if Hud.enemies.Visible and #list > 0 then
		local s = max(0.05, SignKit.LayoutScale(Hud.enemies))
		Hud.enemies.Position = UDim2.fromOffset(Hud.enemies.Position.X.Offset, (py + ph + (C.phone and 12 or 28) - inset()) / s)
		if C.phone then
			for i = 2, 6 do
				local r = Hud.rows[i]
				if r then
					hide(r.Frame)
				end
			end
			local more = Hud.enemies:FindFirstChild("More")
			if more then
				more.Visible = #list > 1
				more.Text = "+" .. (#list - 1) .. " more"
				more.Position = UDim2.new(more.Position.X.Scale, more.Position.X.Offset, 0, 37 / s)
			end
		end
	end
end

function T1.C(BC, B, f)
	local Hud = BC._Hud
	local x0, y0, w = rectOf(Hud.top)
	x0, y0, w = floor(x0 + 0.5), floor(y0 + 0.5), floor(w + 0.5)
	local h = C.phone and 60 or 66
	local g = group("TopLine")
	card(g, "Slim", x0, y0, w, h, f.Enraged and SIGN.RedLip or SIGN.StoneLip, 4)
	local lw, lh = C.phone and 56 or 80, 26
	local right = x0 + w - 8
	if Hud.leave.Visible then
		leaveTo(Hud.leave, right - lw, y0 + 7, lw, lh)
		right = right - lw - 9
	end
	local cw = width(f.Timer)
	text(g, "Timer", right - cw, y0 + 7, cw, lh, f.Timer, C.T, { xa = "Right", color = Hud.timer.TextColor3 })
	local nw = min(width(f.Name), right - cw - 8 - x0 - 8)
	local wide = w >= 380
	local x = x0 + 8
	if f.Danger and not wide then
		-- (no room for a tag beside the name: the warning stands in the name's place for those 3 s)
	else
		text(g, "BossName", x0 + 8, y0 + 7, nw, lh, f.Name)
		x = x + nw + 7
	end
	local tags = {}
	if f.Enraged then
		tags[#tags + 1] = rageTag(f, w >= 500, w >= 600)
	end
	tags[#tags + 1] = { "Element", (w >= 500) and f.Element or nil, f.Color, f.Icon }
	if f.Share then
		tags[#tags + 1] = { "Share", f.Share, SIGN.Tile, "sword" }
	end
	if wide and f.Wave then
		tags[#tags + 1] = { "Wave", f.Wave, SIGN.Tile }
	end
	for _, t in ipairs(tags) do
		local tw = chipW(t[2], t[4])
		if x + tw <= right - cw - 6 then
			chip(g, t[1], x, y0 + 11, t[2], t[3], t[4])
			x = x + tw + 7
		end
	end
	local num = wide and (f.Short .. " / " .. f.Max) or f.Short
	local numW = width(num)
	text(g, "HpText", x0 + w - 8 - numW, y0 + 37, numW, 17, num, C.T, { xa = "Right" })
	track(g, x0 + 9, y0 + 39, w - 17 - numW - 8, 14, f.Frac)
end

----------------------------------------------------------------------
-- topic 2: my pet and my helpers
----------------------------------------------------------------------
local function petFacts(BC, B)
	local u = B.fighterId and B.units[B.fighterId]
	if not u then
		return nil
	end
	return { Name = BC._Hud.F.Name.Text, Frac = u.hp / max(1, u.maxHp), Hp = Theme.Short(max(0, floor(u.hp + 0.5))), Lives = B.lives or 3, Unit = u }
end

local function hearts(g, x, y, lives)
	for i = 1, 3 do
		icon(g, "heart", x + (i - 1) * 19, y, 18, i <= lives and SIGN.Red or SIGN.WellEdge)
	end
	return 3 * 19 - 1
end

local function helperCount(Hud)
	local n = 0
	for i = 1, 2 do
		local H = Hud.helpers[i]
		if H and H.unit and H.Cell.Visible then
			n = n + 1
		end
	end
	return n
end

-- the helper's real face (tap = its buff, hold = swap) as a square key; the rest of its cell put away
local function face(H, x, y, size)
	moveReal(H.Disc, x, y, size, size)
	hide(H.Cd.Root)
	hide(H.Level)
	hide(H.Buff)
end

-- the pet's own picture (option B's tile): the same Low picture the helpers' faces show
local petView = { id = nil }
local function petPicture(BC, g, u, x, y, size)
	local H = petView
	if H.id ~= u.id or not H.View then
		H.View = make("ViewportFrame", { Name = "View", BackgroundTransparency = 1, BorderSizePixel = 0, Ambient = Color3.fromRGB(200, 205, 220), LightColor = Color3.fromRGB(255, 250, 235) }, nil)
		H.id = u.id
		H.unitId, H.built = nil, nil
		H.Initial = make("TextLabel", { Name = "Initial", BackgroundTransparency = 1 }, nil)
		pcall(BC._Hud.Portrait, H, u)
	end
	H.View.Position = UDim2.fromOffset(x, y)
	H.View.Size = UDim2.fromOffset(size, size)
	H.View.ZIndex = 5
	H.View.Parent = g
end

local function orders(Hud, x1, y1, x2, y2)
	local c, r = Hud.cheer and Hud.cheer.Button, Hud.retreat and Hud.retreat.Button
	if c and c.Visible then
		moveReal(c, x1, y1, 52, 46)
	end
	if r and r.Visible then
		moveReal(r, x2, y2, 52, 46)
	end
end

-- a face with the small swap mark in its corner (hold the face to swap: built already), as options B and C draw a helper
local function faceWithMark(H, x, y, size)
	face(H, x, y, size)
	hide(H.Swap)
	if H.SwapHit then
		hide(H.SwapHit)
	end
	for _, l in ipairs({ H.KO, H.Count }) do -- the number stands clear of the mark
		local pad = l:FindFirstChild("MarkPad") or make("UIPadding", { Name = "MarkPad" }, l)
		local s = max(0.05, SignKit.LayoutScale(l))
		pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 8 / s), UDim.new(0, 14 / s)
	end
	local gt = group("HoldMark", true)
	box(gt, "Mark", x + size - 22, y + size - 20, 19, 17, SIGN.Tile, nil, nil, 3, 1)
	icon(gt, "swap", x + size - 21, y + size - 20, 18, SIGN.Text)
	if H.Key and H.Key.Visible then
		moveReal(H.Key, x - 4, y - 6, 26, 21)
	end
end

local T2 = {}
function T2.A(BC, B, p)
	local Hud = BC._Hud
	local n = helperCount(Hud)
	if not C.phone then
		-- a PC: the real card without the energy bar and its line; the helpers without the level tag
		local F = Hud.F
		hide(F.Energy)
		hide(F.EnergyText)
		local root = Hud.fighterCard.Root
		local newH = 90
		local cut = root.Size.Y.Offset - newH
		if root:GetAttribute("SlimAt") ~= root.Size.Y.Offset and cut > 0 then
			local w = root.Size.X.Offset
			local hw = F.Lives.Size.X.Offset
			root.Size = UDim2.fromOffset(w, newH)
			root:SetAttribute("SlimAt", newH)
			local numW = ceil(Theme.Measure("9.99K", "Heading", F.HpText.TextSize).X) + 4
			F.Lives.AnchorPoint = Vector2.new(0, 0)
			F.HpText.AnchorPoint = Vector2.new(0, 0)
			F.Lives.Position = UDim2.fromOffset(w - 16 - hw, F.Hp.Position.Y.Offset)
			F.HpText.Size = UDim2.fromOffset(numW, F.HpText.Size.Y.Offset)
			F.HpText.Position = UDim2.fromOffset(w - 16 - hw - 12 - numW, F.HpText.Position.Y.Offset)
			F.Hp.Size = UDim2.fromOffset(w - 32 - hw - 12 - numW - 10, F.Hp.Size.Y.Offset)
			Hud.helperHolder.Position = UDim2.fromOffset(Hud.helperHolder.Position.X.Offset, Hud.helperHolder.Position.Y.Offset - cut)
			for i = 1, n do
				local H = Hud.helpers[i]
				H.Buff.Position = H.Buff.Position - UDim2.fromOffset(0, 26)
				H.Swap.Position = H.Swap.Position - UDim2.fromOffset(0, 26)
			end
		end
		F.HpText.Text = p.Hp
		for i = 1, n do
			hide(Hud.helpers[i].Level)
		end
		return
	end
	hide(Hud.fighterCard.Root)
	local g = group("PetCard")
	local x0, y0, w = 10, 64, 176
	card(g, "Card", x0, y0, w, 42, SIGN.Gold, 3, SIGN.Tile)
	text(g, "PetName", x0 + 5, y0 + 1, w - 10 - 58, 18, p.Name)
	hearts(g, x0 + w - 3 - 56, y0 + 1, p.Lives)
	local nw = width(p.Hp)
	text(g, "HpText", x0 + w - 5 - nw, y0 + 20, nw, 17, p.Hp, C.T, { xa = "Right" })
	bar(g, "Hp", x0 + 5, y0 + 21, w - 10 - nw - 6, 15, 10, lit(p.Frac, 10), SIGN.Grass, SIGN.GrassLip)
	if n == 0 then
		orders(Hud, 10, 116, 70, 116)
		return
	end
	for i = 1, n do
		local H = Hud.helpers[i]
		local y = 117 + (i - 1) * 54
		face(H, 10, y, 44)
		-- Swap: the real button as a square key beside the face, the picture and the word drawn on it
		moveReal(H.Swap, 60, y, 44, 44)
		if H.SwapHit then
			moveReal(H.SwapHit, 58, y - 2, 48, 48)
		end
		hide(H.Swap:FindFirstChild("LeadIcon"))
		H.Swap.Text = ""
		local off = H.Swap:GetAttribute("Disabled") == true
		local gt = group("SwapFace", true)
		icon(gt, "swap", 73, y + 5, 18, off and SIGN.TextMuted or SIGN.Text)
		text(gt, "Word", 58, y + 22, 48, 16, "Swap", C.T, { role = "Label", xa = "Center", color = off and SIGN.TextMuted or SIGN.Text })
	end
	orders(Hud, 110, 116, 110, 170)
end

local function teamCorner(Hud)
	if C.phone then
		return 10, 64
	end
	local tx, ty = rectOf(Hud.team)
	return floor(tx + 2), floor(ty + 2)
end

function T2.B(BC, B, p)
	local Hud = BC._Hud
	hide(Hud.fighterCard.Root)
	local x0, y0 = teamCorner(Hud)
	local g = group("PetCard")
	local w, h = C.phone and 103 or 170, C.phone and 52 or 70
	card(g, "Tile", x0, y0, w, h, SIGN.Gold, 3, SIGN.Tile)
	local pic = h - 23
	box(g, "Well", x0 + 4, y0 + 4, pic, pic - 1, SIGN.PetWell, nil, nil, 3, 1)
	petPicture(BC, g, p.Unit, x0 + 4, y0 + 4, pic - 1)
	local tx = x0 + pic + (C.phone and 9 or 12)
	if C.phone then
		text(g, "HpText", tx, y0 + 1, w - pic - 14, 17, p.Hp)
		hearts(g, tx - 1, y0 + 16, p.Lives)
	else
		text(g, "HpText", tx, y0 + 3, w - pic - 14, 24, p.Hp, 20)
		hearts(g, tx, y0 + 29, p.Lives)
	end
	bar(g, "Hp", x0 + 4, y0 + h - 16, w - 8, 11, 10, lit(p.Frac, 10), SIGN.Grass, SIGN.GrassLip, { weight = "Micro", gap = 1 })
	local size = C.phone and 44 or 66
	for i = 1, helperCount(Hud) do
		faceWithMark(Hud.helpers[i], x0 + w + (C.phone and 9 or 12) + (i - 1) * (size + (C.phone and 6 or 12)), y0 + 2, size)
	end
	if C.phone then
		orders(Hud, 10, 124, 70, 124)
	end
end

function T2.C(BC, B, p)
	local Hud = BC._Hud
	hide(Hud.fighterCard.Root)
	local n = helperCount(Hud)
	local w, h = C.phone and 232 or 380, C.phone and 28 or 36
	local x0, y0 = floor(C.W / 2 - w / 2), C.H - (C.phone and 58 or 62)
	local g = group("Foot")
	card(g, "Bar", x0, y0, w, h, SIGN.Gold, 3, SIGN.Tile)
	local nw = width(p.Hp)
	local hy = y0 + floor((h - 3 - 18) / 2)
	hearts(g, x0 + w - 6 - 56, hy, p.Lives)
	text(g, "HpText", x0 + w - 6 - 56 - 6 - nw, hy, nw, 18, p.Hp, C.T, { xa = "Right" })
	bar(g, "Hp", x0 + 7, hy + 1, w - 13 - 56 - 6 - nw - 8, h - 12, 10, lit(p.Frac, 10), SIGN.Grass, SIGN.GrassLip)
	local size = C.phone and 44 or 66
	local hx, hy0 = teamCorner(Hud)
	for i = 1, n do
		faceWithMark(Hud.helpers[i], hx + (i - 1) * (size + (C.phone and 16 or 12)), hy0, size)
	end
	if C.phone then
		local oy = n > 0 and 118 or 64
		orders(Hud, 10, oy, 70, oy)
	end
end

----------------------------------------------------------------------
-- topic 3: walking
----------------------------------------------------------------------
local function myHealth()
	local ch = LocalPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local hp, mx = hum and hum.Health or 100, hum and hum.MaxHealth or 100
	local st = LocalPlayer:GetAttribute(Config.Attr.Stamina)
	return hp, mx, (type(st) == "number") and st / (Config.MaxStamina or 150) or 1
end

local function dashPips(st)
	local key = find("MobileControls", "DashButton")
	if not key or not C.phone then
		return
	end
	local x, y, w, h = rectOf(key)
	local g = group("DashPips", true)
	bar(g, "Pips", floor(x + w / 2 - 25), floor(y + h - 16), 50, 9, 4, floor(st * 4 + 1e-6), SIGN.Gold, SIGN.GoldLip, { weight = "Micro", gap = 1 })
end

local function goalStrip(kind)
	local slide = find("NimbusTutorial", "TutorialPanel", "Slide")
	local strip = slide and slide:FindFirstChild("QuestStrip")
	local pic = slide and slide:FindFirstChild("Portrait")
	if not (strip and pic and strip.Visible and slide.Visible and slide.Parent.Visible) then
		return
	end
	local title, count = strip:FindFirstChild("QuestTitle"), strip:FindFirstChild("QuestCount")
	local x, y = rectOf(strip)
	x, y = floor(x + 0.5), floor(y + 0.5)
	if not (title and count) then
		return
	end
	if kind == "tile" then
		if not C.phone then
			return -- a PC keeps today's strip
		end
		hide(strip)
		local g = group("GoalTile")
		card(g, "Tile", x, y, 54, 54)
		moveReal(pic, x + 4.5, y + 3, 45, 45)
		local gt = group("GoalCount", true)
		local w = width(count.Text) + 8
		box(gt, "Tag", x + 54 - w, y + 36, w, 18, SIGN.Tile, nil, nil, 3)
		text(gt, "Count", x + 54 - w, y + 36, w, 18, count.Text, C.T, { xa = "Center" })
	else
		hide(strip)
		hide(pic)
		local tw, cw = width(title.Text), width(count.Text)
		local w = 8 + tw + 12 + cw + 44
		local g = group("GoalTile")
		card(g, "Line", x, y, w, 32)
		text(g, "Title", x + 8, y, tw, 28, title.Text)
		text(g, "Count", x + 8 + tw + 12, y, cw, 28, count.Text, C.T, { color = SIGN.TextMuted })
		box(g, "Open", x + w - 32, y + 4, 26, 21, SIGN.Tile, SIGN.StoneLip, 3, 3)
		icon(g, "plus", x + w - 28, y + 4, 18)
		-- a thumb's 44 px: the whole line opens the goal (the mock's pad does nothing yet)
		make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y - 6), Size = UDim2.fromOffset(w, 44), ZIndex = 6 }, g)
	end
end

local function footBar(hp, mx, st)
	local w, h = C.phone and 232 or 360, C.phone and 28 or 36
	local x0, y0 = floor(C.W / 2 - w / 2), C.H - (C.phone and 58 or 88)
	local g = group("Foot")
	card(g, "Bar", x0, y0, w, h, SIGN.StoneLip, 3)
	local yy = y0 + floor((h - 3 - 18) / 2)
	icon(g, "heart", x0 + 6, yy, 18, SIGN.RedLip)
	local a = C.phone and 62 or 110
	bar(g, "Hp", x0 + 29, yy + 1, a, h - 12, 5, lit(hp / max(1, mx), 5), SIGN.Red, SIGN.RedLip)
	text(g, "HpText", x0 + 29 + a + 5, yy, 40, 18, tostring(ceil(hp)))
	local sx = x0 + 29 + a + (C.phone and 37 or 50)
	icon(g, "bolt", sx, yy, 18, SIGN.GoldLip)
	bar(g, "Dash", sx + 21, yy + 1, x0 + w - 7 - sx - 21, h - 12, 4, floor(st * 4 + 1e-6), SIGN.Gold, SIGN.GoldLip)
end

local T3 = {}
local function vitals(on)
	local HC = ctrl("HudController")
	if HC and M.vitalsHeld ~= on then
		M.vitalsHeld = on
		HC.SetVitalsHidden("HudSlim", on)
	end
end
function T3.A(walking)
	local hp, mx, st = myHealth()
	local full = hp >= mx - 0.5 and st >= 0.999
	if not full then
		M.fullSince = nil
	elseif not M.fullSince then
		M.fullSince = os.clock()
	end
	local gone = walking and full and os.clock() - (M.fullSince or 0) >= 3 -- it stays 3 s after a change
	vitals(gone)
	if not gone and C.phone then
		hide(find("NimbusHud", "BottomLeft", "Vitals", "Body", "NameTab"))
	end
	if walking then
		dashPips(st)
		goalStrip("tile")
	end
end
function T3.B(walking)
	vitals(true)
	footBar(myHealth())
	if walking then
		goalStrip("line")
	end
end
function T3.C(walking)
	T3.A(walking)
	local MC, HC = ctrl("MenuController"), ctrl("HudController")
	if not walking or not MC or not HC then
		return
	end
	if C.phone and not MC.IsColumnCollapsed() then
		MC.SetColumnCollapsed(true, false)
	end
	-- the wallet's strips side by side in the top band
	local cur = find("NimbusHud", "TopRight", "Currency")
	if not cur then
		return
	end
	M.wallet = {}
	for _, it in ipairs({ { "Cash", Config.Attr.Cash }, { "Gems", Config.Attr.Gems }, { "Tokens" } }) do
		local c = cur:FindFirstChild("Currency_" .. it[1])
		local amount = c and c:FindFirstChild("Amount", true)
		if amount and (it[2] == nil or type(LocalPlayer:GetAttribute(it[2])) == "number") then
			M.wallet[#M.wallet + 1] = { Name = it[1], Label = amount }
		end
	end
	if not M.walletHeld then
		M.walletHeld = true
		HC.SetCurrencyHidden("HudSlim", true)
	end
	local pill = find("NimbusTopBar", "Pill")
	local px, _, pw = rectOf(pill)
	local x = px + pw + 12
	local g = group("Wallet")
	local h = C.phone and 28 or 32
	local y = 29 - h / 2
	for _, it in ipairs(M.wallet) do
		local s = it.Label.Text
		local w = 28 + width(s) + 10
		card(g, it.Name, x, y, w, h, SIGN.StoneLip, 3, SIGN.Tile)
		icon(g, ({ Tokens = "token", Gems = "gem", Cash = "note" })[it.Name], x + 5, y + floor((h - 3 - 18) / 2), 18, PixelIcon.Own)
		text(g, "Amount", x + 28, y, w - 30, h - 3, s)
		x = x + w + 8
	end
end

----------------------------------------------------------------------
-- topic 4: the obby match card
----------------------------------------------------------------------
local function matchPart(...)
	return find("NimbusHud", "TopLeft", "MatchPanel", "Content", "Inner", ...)
end
local function matchFacts()
	local inner = matchPart()
	if not inner then
		return nil
	end
	local function words(n)
		local l = inner:FindFirstChild(n)
		return l and l.Text or ""
	end
	local num, bd = matchPart("Badge", "Num"), inner:FindFirstChild("Badge")
	local f = { Level = words("Difficulty"), Timer = words("Timer"), Coins = (words("Tokens"):gsub("%s", "")), Num = num and num.Text or "", Color = bd and bd.BackgroundColor3 or SIGN.Grass, Racers = {}, Cp = 0, Cps = 1 }
	local cp = inner:FindFirstChild("CheckpointBar")
	local a, b = (cp and cp:FindFirstChild("Label") and cp.Label.Text or ""):match("(%d+)/(%d+)")
	f.Cp, f.Cps = tonumber(a) or 0, tonumber(b) or 1
	-- (my own row first, as the card's chips; the match tells each racer's health, down and done - never where they are)
	for _, m in ipairs(M.members or {}) do
		local r = { Name = tostring(m.Name or "?"), Me = m.UserId == LocalPlayer.UserId, Down = m.Downed == true, Done = m.Finished == true, Frac = tonumber(m.Health) or 0 }
		if r.Me then
			local hp, mx = myHealth()
			r.Frac = hp / max(1, mx)
			table.insert(f.Racers, 1, r)
		else
			f.Racers[#f.Racers + 1] = r
		end
	end
	return f
end

local function badge(g, f, x, y, size)
	local fc, ink = Theme.ReadableFace(f.Color, 4.5)
	box(g, "Badge", x, y, size, size, fc, nil, nil, 3)
	text(g, "Num", x, y, size, size, f.Num, C.T, { xa = "Center", color = ink, z = 5 })
end

-- one racer: the first letter on a small tag (or the name where it fits) and a health bar; an x when down, a cup when done
local function racer(g, r, x, y, w, named, tight, short)
	local ink = r.Down and SIGN.TextMuted or SIGN.Text
	local lw = named and floor(w * 0.6) or (short and width(short) or 18)
	if named and tight then
		lw = min(lw, width(r.Name, C.T, "Label"))
	end
	if named then
		text(g, "Racer", x, y, lw, 18, r.Name, C.T, { role = "Label", color = ink })
	elseif short then
		text(g, "Racer", x, y, lw, 18, short, C.T, { color = ink })
	else
		box(g, "Tag", x + 1, y + 1, 16, 16, r.Down and SIGN.Well or SIGN.Tile, nil, nil, 3, 1)
		text(g, "Racer", x, y, 18, 18, r.Name:sub(1, 1):upper(), C.T, { xa = "Center", color = ink, z = 5 })
	end
	if r.Down or r.Done then
		icon(g, r.Down and "x" or "trophy", x + lw + 5, y, 18, r.Down and SIGN.RedLip or SIGN.GoldLip)
	else
		-- (the card's own chip bar: a wood line, the red part on its lip)
		local bw = w - lw - 7
		box(g, "RacerHp", x + lw + 6, y + 5, bw, 8, SIGN.Stone, nil, nil, 3, 1)
		if r.Frac > 0 then
			box(g, "RacerFill", x + lw + 6, y + 5, max(2, floor(bw * min(1, r.Frac) + 0.5)), 8, SIGN.Red, SIGN.RedLip, 2, 4, 0)
		end
	end
end

local function matchLeave(x, y, w, h)
	local b = matchPart("LeaveMatch")
	if b then
		local p = b.Parent
		while p and p:IsA("GuiObject") do
			p.ClipsDescendants = false
			p = p.Parent
		end
		moveReal(b, x, y, w, h)
		b.TextSize = C.T / max(0.05, SignKit.LayoutScale(b))
		if C.phone and h < 44 then
			-- a thumb's 44 px: a clear pad over the plank (as the battle's LeaveHit)
			local g = group("MatchLeaveHit", true)
			local pad = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(x, max(0, y + h / 2 - 23)), Size = UDim2.fromOffset(w, 46) }, g)
			pad.Activated:Connect(function()
				ctrl("HudController")._onLeaveMatch(b)
			end)
		end
	end
end

local function clearMatch(keepTeam)
	hide(find("NimbusHud", "TopLeft", "MatchPanel", "Wood"))
	for _, n in ipairs({ "Badge", "Difficulty", "Timer", "Tokens", "CheckpointBar" }) do
		hide(matchPart(n))
	end
	if not keepTeam then
		hide(matchPart("Team"))
	end
end

local T4 = {}
function T4.A(f)
	local x0, y0, w, h = band()
	local g = group("ObbyCard", "low")
	card(g, "Strip", x0, y0, w, h)
	local lw = C.phone and 56 or 76
	local r1, r2 = y0 + 3, y0 + (C.phone and 24 or 23)
	local lx = x0 + w - 6 - lw
	clearMatch(not C.phone)
	matchLeave(lx, y0 + 4, lw, C.phone and 34 or 32)
	local right = lx - 9
	badge(g, f, x0 + 9, r1 + 1, 16)
	text(g, "Level", x0 + 33, r1, 110, 18, f.Level)
	local cw = width(f.Timer)
	text(g, "Timer", right - cw, r1, cw, 18, f.Timer, C.T, { xa = "Right" })
	local kw = chipW(f.Coins, COIN)
	chip(g, "Coins", right - cw - 10 - kw, r1, f.Coins, SIGN.Tile, COIN, 17, SIGN.GoldLip)
	local cpW = min(max(84, f.Cps * 13), 134)
	bar(g, "Checkpoints", x0 + 8, r2, cpW, 15, f.Cps, f.Cp, SIGN.Sky, SIGN.SkyLip)
	local mates = {}
	for _, r in ipairs(f.Racers) do
		if not r.Me then
			mates[#mates + 1] = r
		end
	end
	if not C.phone then
		text(g, "Checkpoint", x0 + 8 + cpW + 10, r2 - 1, 200, 17, "Checkpoint " .. f.Cp .. "/" .. f.Cps, C.T, { color = SIGN.TextMuted })
		local team = matchPart("Team")
		if team then
			local _, _, tw, th = rectOf(team)
			moveReal(team, 14, 72, tw, th)
		end
	elseif #mates > 0 then
		local x1 = x0 + 8 + cpW + 14
		local cell = min((right - x1 + 10) / #mates - 10, 130)
		for i, r in ipairs(mates) do
			-- (a small phone: the name's first three letters, two where the bar would be too short)
			local short = r.Name:sub(1, 3)
			if cell - width(short) - 7 < 18 then
				short = r.Name:sub(1, 2)
			end
			racer(g, r, floor(x1 + (i - 1) * (cell + 10)), r2 - 2, floor(cell), cell >= 90, true, short)
		end
	end
end

function T4.B(f)
	local k = C.phone and 1 or 1.3
	local w = floor(148 * k)
	local x0, y0 = C.phone and 10 or 14, C.phone and 64 or 72
	local row = C.phone and 20 or 26
	local h = floor(74 * k) + row * #f.Racers + 6
	local g = group("ObbyCard", "low")
	card(g, "Rail", x0, y0, w, h)
	clearMatch(false)
	if C.phone then
		hide(find("NimbusMenu", "MenuColumn"))
		if C.H < 380 and not M.walletHeld and ctrl("HudController") then
			-- (on the small phones the wallet is away in a match today; without the tiles the HUD would bring it back)
			M.walletHeld = true
			ctrl("HudController").SetCurrencyHidden("HudSlim", true)
		end
	end
	matchLeave(C.W - 64 - (C.phone and 60 or 88), 9, C.phone and 56 or 84, C.phone and 40 or 36)
	badge(g, f, x0 + 8, y0 + 7, 16)
	text(g, "Level", x0 + 32, y0 + 6, w - 40, 18, f.Level)
	local ty = y0 + floor(28 * k)
	text(g, "Timer", x0 + 7, ty, 70, 20, f.Timer, C.phone and 18 or 22)
	local kw = chipW(f.Coins, COIN)
	chip(g, "Coins", x0 + w - 9 - kw, ty + 1, f.Coins, SIGN.Tile, COIN, 18, SIGN.GoldLip)
	bar(g, "Checkpoints", x0 + 7, y0 + floor(53 * k), w - 14, 14, f.Cps, f.Cp, SIGN.Sky, SIGN.SkyLip)
	for i, r in ipairs(f.Racers) do
		racer(g, r, x0 + 7, y0 + floor(73 * k) + (i - 1) * row, w - 14, true)
	end
end

function T4.C(f)
	local x, y = rectOf(find("NimbusHud", "TopLeft", "MatchPanel"))
	x, y = floor(x + 2.5), floor(y + 0.5)
	local g = group("ObbyCard", "low")
	local w = 156
	clearMatch(false)
	card(g, "Chip", x, y, w, 46)
	text(g, "Timer", x + 7, y + 2, 50, 20, f.Timer, 17)
	bar(g, "Checkpoints", x + 60, y + 5, w - 67, 14, f.Cps, f.Cp, SIGN.Sky, SIGN.SkyLip)
	local kw = chip(g, "Coins", x + 8, y + 23, f.Coins, SIGN.Tile, COIN, 17, SIGN.GoldLip)
	text(g, "Level", x + 8 + kw + 8, y + 23, w - kw - 20, 17, f.Level)
	matchLeave(x + w + 11, y, 60, 46)
end

----------------------------------------------------------------------
-- one pass
----------------------------------------------------------------------
local function options()
	local s = workspace:GetAttribute("HudSlim")
	local out = {}
	for t, o in tostring(s or ""):gmatch("T(%d)(%u)") do
		out[tonumber(t)] = o
	end
	return out, type(s) == "string" and s ~= ""
end

function M.Apply()
	local opts, on = options()
	if not on then
		return false
	end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	C = { W = vp.X, H = vp.Y, phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled, opts = opts }
	C.T = C.H >= 1000 and 16 or 14.4 -- (the HUD's own drawn sizes: 18 at 0.8; the floor is 14, 15 on tall screens)
	C.under, C.top = screenGui(GUI, 11), screenGui(GUI_TOP, 13)
	C.low = screenGui(GUI_LOW, 9) -- (under NimbusHud, order 10: the match's real Leave and racer list lie on it)
	if not C.under then
		return false
	end
	for _, g in ipairs({ C.under, C.top, C.low }) do
		for _, c in ipairs(g:GetChildren()) do
			if petView.View and petView.View.Parent == c then
				petView.View.Parent = nil
			end
			c:Destroy()
		end
	end
	for o in pairs(hidden) do
		if o.Parent then
			o.Visible = true
		end
		hidden[o] = nil
	end
	local inMatch = LocalPlayer:GetAttribute(Config.Attr.InMatch) == true
	local BC = ctrl("BattleController")
	local B = BC and BC._St and BC._St.battle
	local Hud = BC and BC._Hud
	local fighting = B ~= nil and B.Fighter and not B.ended and Hud ~= nil and Hud.gui ~= nil and Hud.top.Visible
	if fighting and opts[1] then
		local f = Hud.boss.Visible and bossFacts(BC, B) or nil
		if f and B.Mode == "Raid" then
			T1[opts[1]](BC, B, f)
			hide(Hud.top)
		elseif opts[1] == "A" then
			if f then
				T1.A(BC, B, f)
			else
				plainStrip(BC, B)
			end
			hide(Hud.top)
		end
	end
	-- "Back to the fight! 3" (I stand outside the fight area): today it lies over the top card; with the card gone it stands
	-- under the top band, only while it counts. C keeps today's rule (over its bar)
	local warn = fighting and opts[1] and Hud.area
	if warn and warn.Visible then
		local w, h, y = 300, 60, C.phone and 62 or 66
		local x = floor(C.W / 2 - w / 2)
		if C.phone and opts[1] == "C" then
			local tx, ty, tw = rectOf(Hud.top)
			x, y, w, h = floor(tx - 3), floor(ty - 3), floor(tw + 6), 66
		elseif C.phone then
			-- between my pet's card and what stands on the right
			local l = ({ A = 190, B = 216, C = 124 })[opts[2] or ""]
			if not l then
				local fx, _, fw = rectOf(Hud.fighterCard.Root)
				l = fx + fw
			end
			local r = (opts[1] == "B") and (C.W - 202) or rectOf(Hud.enemies)
			w, h = floor(min(300, r - l - 14)), 48
			x = floor((l + r) / 2 - w / 2)
		end
		local sub = warn:FindFirstChild("Sub")
		warn.TextSize = ((w < 280) and 17.6 or 22) / max(0.05, SignKit.LayoutScale(warn))
		if sub then
			sub.TextSize = C.T / max(0.05, SignKit.LayoutScale(sub))
			sub.Size = UDim2.new(1, -8, 0, 18 / max(0.05, SignKit.LayoutScale(sub)))
		end
		moveReal(warn, x, y, w, h)
	end
	if fighting and opts[2] then
		local p = petFacts(BC, B)
		if p then
			T2[opts[2]](BC, B, p)
		end
	end
	if opts[3] and not fighting then
		T3[opts[3]](not inMatch)
	end
	if inMatch and opts[4] then
		local f = matchFacts()
		if f then
			T4[opts[4]](f)
		end
	end
	return true
end

function M.Init()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 15)
		local ms = remotes and remotes:WaitForChild("MatchState", 15)
		if ms then
			ms.OnClientEvent:Connect(function(state)
				M.members = type(state) == "table" and state.Members or nil
			end)
		end
	end)
	local at = 0
	RunService.Heartbeat:Connect(function()
		if workspace:GetAttribute("HudSlim") and not workspace:GetAttribute("HudArc") and os.clock() - at > 0.1 then -- (pitch 7: HudArcMock runs it)
			at = os.clock()
			local ok, err = pcall(M.Apply)
			if not ok and M.said ~= err then
				M.said = err
				warn("[HudSlimMock] " .. tostring(err))
			end
		end
	end)
end

return M
