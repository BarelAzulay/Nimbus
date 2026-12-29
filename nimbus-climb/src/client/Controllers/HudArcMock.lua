-- HudArcMock.lua: PITCH 7 MOCK-UP (branch hc-hudarc, owner words 88: small round keys in a curve, a clear screen).
-- NOT the final build, never merge it.
--
-- One switch: the attribute workspace.HudArc, a list of options such as "KA+PB". No attribute = the game as it is.
--   KA ring round the jump   KB two thumbs        KC attack in the corner   the touch keys (+ "tiny": the smaller step)
--   PA the small card        PB over the head     PC a line at the foot     my pet and my helpers in a fight
--   WA as today              WB the same, lighter WC edges only             the HUD while walking
--   H  the small health card at the bottom edge (owner decision 85)   low  my pet nearly down   first  a first visit's words
-- The boss line and the small card are HudSlimMock's (T1A, T2A): this module runs it first (workspace.HudSlim). Every number,
-- wait, icon and word is read from the live battle and the live labels; the old keys are hidden and the new ones drawn from
-- plain blocks and PixelIcon. The new keys' tap squares are real buttons with no work behind them (a picture, not a build).
-- The bars over the heads stand at the places of workspace.HudArcHeads ("x,y,health,kind;..."): the backdrop's own pets.
-- Plain Lua 5.1 syntax only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local Config = require(Shared:WaitForChild("Config"))
local SIGN = Theme.Sign
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local M = {}
local CELL = 2 -- screen px of one pixel of a key: the grain of the kit's 18 px icons
local SEE = 0.42 -- the see-through face
local C = {}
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
-- drawing (screen px: these ScreenGuis carry no UIScale)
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

-- a named group (measure_cover.py reads the name)
local function group(name, heads, z)
	return make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 0), ZIndex = z or 1 }, heads and C.heads or C.gui)
end

local function rect(g, name, x, y, w, h, color, t, z)
	return make("Frame", { Name = name, BackgroundColor3 = color, BackgroundTransparency = t or 0, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 2 }, g)
end

local function text(g, name, x, y, w, h, s, o)
	o = o or {}
	local l = Theme.Label(tostring(s), "Heading", { Size = C.T })
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextSize = C.T
	l.TextColor3 = o.color or SIGN.Stone
	l.TextXAlignment = Enum.TextXAlignment[o.xa or "Left"]
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = false
	l.ZIndex = o.z or 6
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	if not o.plain then
		make("UIStroke", { Color = SIGN.NavyLip, Thickness = 1.5, LineJoinMode = Enum.LineJoinMode.Miter }, l)
	end
	l.Parent = g
	return l
end

local function width(s)
	local l = Theme.Label(tostring(s), "Heading", { Size = C.T })
	l.TextSize = C.T
	l.Size = UDim2.fromOffset(2000, 50)
	l.Parent = C.gui
	local w = l.TextBounds.X
	l:Destroy()
	return ceil(w) + 2
end

local function icon(g, name, x, y, px, color, z, t, ring)
	local i = PixelIcon.New(g, name, px, color or SIGN.Stone, ring)
	if i then
		i.Name = "Icon_" .. name
		i.Position = UDim2.fromOffset(x, y)
		i.ZIndex = z or 5
		if t then
			for _, c in ipairs(i:GetDescendants()) do
				if c:IsA("Frame") then
					c.BackgroundTransparency = t
				end
			end
		end
	end
	return i
end

-- the pixel round: every cell of a disc d px wide gets a class (classOf(i, j, edge, second)); equal cells become blocks
local function disc(g, cx, cy, d, classOf, look, z)
	local n = floor(d / CELL + 0.5)
	local c = n / 2
	local r2 = (c - 0.08) * (c - 0.08)
	local function inside(i, j)
		return (i + 0.5 - c) * (i + 0.5 - c) + (j + 0.5 - c) * (j + 0.5 - c) <= r2
	end
	local function edge(i, j)
		return inside(i, j) and not (inside(i - 1, j) and inside(i + 1, j) and inside(i, j - 1) and inside(i, j + 1))
	end
	local x0, y0 = cx - d / 2, cy - d / 2
	local open = {}
	for j = 0, n do
		local runs, i = {}, 0
		while j < n and i < n do
			local k = nil
			local function at(q)
				if not inside(q, j) then
					return nil
				end
				local e = edge(q, j)
				local second = not e and (edge(q - 1, j) or edge(q + 1, j) or edge(q, j - 1) or edge(q, j + 1))
				return classOf(q, j, e, second, n)
			end
			k = at(i)
			local a = i
			i = i + 1
			while i < n and at(i) == k do
				i = i + 1
			end
			if k then
				runs[a .. ":" .. (i - a) .. ":" .. k] = { a, i - a, k }
			end
		end
		for key, o in pairs(open) do
			if not runs[key] then
				local L = look[o[3]]
				if L then
					rect(g, "Px", x0 + o[1] * CELL, y0 + o[4] * CELL, o[2] * CELL, (j - o[4]) * CELL, L[1], L[2], z)
				end
				open[key] = nil
			end
		end
		for key, r in pairs(runs) do
			if not open[key] then
				open[key] = { r[1], r[2], r[3], j }
			end
		end
	end
end

-- one round key. s: Lip (the role's colour), Icon, Px, Own (the icon's own colours), Image (a pet's face), Wait (seconds),
-- Back (0..1, how far the wait is over), Meter (0..1, the gold energy), Want (lit and pulsing), Ko, Swap (the small mark), Tap
local function key(name, cx, cy, d, s)
	local g = group("Key_" .. name)
	local waits = s.Wait ~= nil and s.Wait ~= ""
	local want = s.Want and not waits
	if want then
		disc(g, cx, cy, d + 8, function(_, _, e)
			return e and "p" or nil
		end, { p = { s.Lip == SIGN.Gold and SIGN.GoldLight or SIGN.Tile, 0.1 } }, 2)
	end
	local face = want and s.Lip or ((s.Image and not waits and not s.Ko) and SIGN.PetWell or SIGN.Navy) -- (a pet stands in the kit's light well)
	local ft = want and 0 or ((waits or s.Ko) and 0.3 or (s.Image and 0.1 or SEE))
	local look = { e = { SIGN.Wood, 0 }, f = { face, ft }, l = { want and Theme.SignLipOf(s.Lip) or (s.Dim and SIGN.StoneLip or s.Lip), 0 }, m = { SIGN.Gold, 0.25 }, on = { s.Lip == SIGN.StoneLip and SIGN.Stone or s.Lip, 0 }, off = { SIGN.NavyLip, 0.1 } }
	local lit = waits and floor((s.Back or 0) * 8 + 1e-6) or 0
	disc(g, cx, cy, d, function(i, j, e, second, n)
		if e then
			return "e"
		end
		local c = n / 2
		if waits and second then
			local a = math.atan2(i + 0.5 - c, -(j + 0.5 - c)) -- 0 at the top, clockwise
			if a < 0 then
				a = a + 2 * math.pi
			end
			return (floor(a / (math.pi / 4)) < lit) and "on" or "off"
		end
		if second and j > c + n * 0.2 then
			return "l"
		end
		if s.Meter and not want and j >= n - 1 - s.Meter * (n - 2) then
			return "m"
		end
		return "f"
	end, look, 3)
	local ink = want and SIGN.Text or SIGN.Stone
	if s.Image then
		local p = d - 5
		make("ImageLabel", { Name = "Pet", BackgroundTransparency = 1, Image = s.Image, Position = UDim2.fromOffset(floor(cx - p / 2), floor(cy - p / 2)), Size = UDim2.fromOffset(p, p), ZIndex = 4, ImageTransparency = s.Ko and 0.6 or (waits and 0.45 or 0), ScaleType = Enum.ScaleType.Fit }, g)
	elseif s.Icon then
		local p = s.Px or 18
		icon(g, s.Icon, floor(cx - p / 2), floor(cy - p / 2), p, s.Own and PixelIcon.Own or ink, 5, waits and 0.72 or nil, s.Own and SIGN.Stone or nil) -- (own colours on the navy face: the kit's light keyline, as the top bar)
	end
	if waits or s.Ko then
		text(g, "Wait", cx - 20, cy - 10, 40, 20, s.Ko and "KO" or s.Wait, { xa = "Center", z = 8 })
	end
	if s.Swap then
		local mx, my = floor(cx + d / 2 - 9), floor(cy + d / 2 - 10)
		rect(g, "MarkEdge", mx - 1, my - 1, 15, 13, SIGN.Wood, 0, 7)
		rect(g, "Mark", mx, my, 13, 11, SIGN.Navy, 0, 8)
		icon(g, "swap", mx + 2, my + 1, 9, SIGN.Stone, 9)
	end
	if s.Hold then
		local w = width("HOLD") + 8
		rect(g, "HoldEdge", floor(cx - w / 2) - 2, cy - d / 2 - 11, w + 4, 21, SIGN.Wood, 0, 9)
		rect(g, "HoldFace", floor(cx - w / 2), cy - d / 2 - 9, w, 17, SIGN.Tile, 0, 10)
		text(g, "HoldWord", floor(cx - w / 2), cy - d / 2 - 9, w, 17, "HOLD", { xa = "Center", color = SIGN.Text, plain = true, z = 11 })
	end
	local t = max(44, s.Tap or 44)
	make("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(cx - t / 2, cy - t / 2), Size = UDim2.fromOffset(t, t), ZIndex = 12 }, g)
	return g
end

-- a see-through strip with its corners cut one pixel (the round keys' family)
local function chip(g, x, y, w, h, t, z)
	rect(g, "ChipT", x + CELL, y, w - 2 * CELL, CELL, SIGN.Navy, t or SEE, z or 2)
	rect(g, "ChipM", x, y + CELL, w, h - 2 * CELL, SIGN.Navy, t or SEE, z or 2)
	rect(g, "ChipB", x + CELL, y + h - CELL, w - 2 * CELL, CELL, SIGN.Navy, t or SEE, z or 2)
end

----------------------------------------------------------------------
-- the live game
----------------------------------------------------------------------
local hidden = {}
local function hide(o)
	if o and o.Visible then
		o.Visible = false
		hidden[o] = true
	end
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

----------------------------------------------------------------------
-- topic 1: the keys. Every place hangs on the centre of Roblox's jump button (jx, jy)
----------------------------------------------------------------------
local FACES = { "rbxassetid://9200000001", "rbxassetid://9200000002" } -- (the picture tool's stand-ins for the pets' live view)

local function places(k, tiny, card, W, H)
	local jx, jy = W - 80, H - 55
	local a, d, h, s = 52, 40, 36, 32
	if tiny then
		a, d, h, s = 44, 36, 32, 28
	end
	local P = { DASH = { jx, jy - 69, d }, RUN = { jx - 57, jy - 57, s } }
	if k == "B" then
		local x = 42
		P.ATTACK = { jx - 69, jy, a, 56 }
		if card then
			P.H1, P.H2, P.CHEER, P.BACK = { x, 136, h }, { x, 182, h }, { x + 46, 136, s }, { x + 46, 182, s }
		else
			P.H1, P.H2, P.CHEER, P.BACK = { x, 84, h }, { x, 130, h }, { x, 176, s }, { x, 222, s }
		end
	elseif k == "C" then
		P.ATTACK, P.DASH, P.H1, P.H2 = { jx, jy, 60, 64 }, { jx, jy - 66, d }, { jx - 55, jy - 55, h }, { jx - 66, jy, h }
		P.JUMP, P.RUN, P.CHEER, P.BACK = { jx - 112, jy, h }, { jx - 158, jy, s }, { jx - 204, jy, s }, { 42, H - 126, s }
	else
		P.ATTACK, P.H1, P.H2, P.CHEER = { jx - 69, jy, a, 56 }, { W - 201, H - 47, h }, { W - 247, H - 47, h }, { W - 293, H - 47, s }
		P.BACK = { 42, H - 126, s }
	end
	return P
end

local function runOn()
	local b = find("MobileControls", "RunButton", "Block")
	return b ~= nil and b.BackgroundColor3 == SIGN.Gold
end

local function keysWalk(P)
	local dash = find("MobileControls", "DashButton")
	local run = find("MobileControls", "RunButton")
	if shown(dash) then
		key("DASH", P.DASH[1], P.DASH[2], P.DASH[3], { Lip = SIGN.Sky, Icon = "dash" })
	end
	if shown(run) then
		key("RUN", P.RUN[1], P.RUN[2], P.RUN[3], { Lip = SIGN.StoneLip, Icon = "bolt", Want = runOn() })
	end
	hide(dash)
	hide(run)
end

local function keysFight(BC, B, P, k)
	local Hud = BC._Hud
	local now = os.clock()
	local function wait(kind, slot)
		local at = slot and (B.cd.Buff[slot] or 0) or (B.cd[kind] or 0)
		local len = max(0.1, slot and (B.cdLen.Buff[slot] or 15) or (B.cdLen[kind] or 1))
		local left = max(0, at - now)
		return left > 0.05 and tostring(ceil(left - 0.05)) or nil, 1 - left / len
	end
	local function put(name, s)
		local p = P[name]
		if p then
			s.Tap = p[4]
			key(name, p[1], p[2], p[3], s)
		end
	end
	local E, D = Hud.buttons.Element, Hud.buttons.Dash
	local w, back = wait("Element")
	if E.full then
		w = nil
	end
	put("ATTACK", { Lip = SIGN.Gold, Icon = E.glyphName or "star", Px = P.ATTACK[3] >= 50 and 27 or 18, Wait = w, Back = back, Meter = not E.full and E.meter or nil, Want = E.full, Hold = E.full })
	w, back = wait("Dash")
	put("DASH", { Lip = SIGN.Sky, Icon = "dash", Wait = w, Back = back, Want = D.cue == true or (B.enraged == true and B.lethalPending == true) })
	put("RUN", { Lip = SIGN.StoneLip, Icon = "bolt", Want = runOn() })
	for i = 1, 2 do
		local h = Hud.helpers[i]
		local u = h and h.unit
		if u and h.Cell.Visible then
			w, back = wait("Buff", u.slot)
			local down = u.hp <= 0
			put("H" .. i, { Lip = down and SIGN.WellEdge or SIGN.Grass, Image = FACES[i], Wait = not down and w or nil, Back = back, Ko = down, Swap = true })
		end
	end
	local cheer, retreat = Hud.cheer and Hud.cheer.Button, Hud.retreat and Hud.retreat.Button
	if cheer and cheer.Visible then
		w, back = wait("Cheer")
		put("CHEER", { Lip = SIGN.Gold, Icon = "heart", Wait = w, Back = back })
	end
	if retreat and retreat.Visible then
		w, back = wait("Retreat")
		put("BACK", { Lip = SIGN.Red, Icon = B.retreated and "up" or "down", Wait = w, Back = back, Want = B.retreated == true })
	end
	if k == "C" then
		put("JUMP", { Lip = SIGN.StoneLip, Icon = "arrowup" })
	end
	hide(cheer)
	hide(retreat)
	hide(Hud.cmd)
	hide(Hud.helperHolder)
	hide(find("MobileControls", "RunButton"))
	hide(find("MobileControls", "DashButton"))
	local top = LocalPlayer.PlayerGui:FindFirstChild("NimbusHudSlimTop")
	for _, c in ipairs(top and top:GetChildren() or {}) do
		if c.Name == "SwapFace" or c.Name == "HoldMark" then
			c:Destroy()
		end
	end
end

----------------------------------------------------------------------
-- topic 2: my pet and my helpers
----------------------------------------------------------------------
local function bar(g, x, y, w, h, frac, e, edge, fill, lip, blocks, z)
	rect(g, "BarEdge", x, y, w, h, edge, 0, z)
	rect(g, "BarWell", x + e, y + e, w - 2 * e, h - 2 * e, SIGN.NavyLip, 0, z + 1)
	local iw, ih = w - 2 * e, h - 2 * e
	if blocks then
		local cw = floor((iw + 1) / blocks)
		local lit = frac <= 0 and 0 or min(blocks, max(1, ceil(frac * blocks - 1e-6)))
		for i = 1, lit do
			rect(g, "Block", x + e + (i - 1) * cw, y + e, i == blocks and iw - (blocks - 1) * cw or cw - 1, ih - 1, fill, 0, z + 2)
			rect(g, "BlockLip", x + e + (i - 1) * cw, y + e + ih - 1, i == blocks and iw - (blocks - 1) * cw or cw - 1, 1, lip, 0, z + 2)
		end
	elseif frac > 0 then
		local fw = max(1, floor(iw * min(1, frac) + 0.5))
		rect(g, "Fill", x + e, y + e, fw, ih - 1, fill, 0, z + 2)
		rect(g, "FillLip", x + e, y + e + ih - 1, fw, 1, lip, 0, z + 2)
	end
end

local function hearts(g, x, y, lives, step, z, px)
	for i = 1, 3 do
		icon(g, "heart", x + (i - 1) * step, y, px or 9, i <= lives and SIGN.Red or SIGN.WellEdge, z or 7, nil, SIGN.NavyLip)
	end
end

local function heads(p)
	local list = {}
	for x, y, hp, kind in tostring(workspace:GetAttribute("HudArcHeads") or ""):gmatch("([%d%.%-]+),([%d%.%-]+),([%d%.]+),(%a)") do
		list[#list + 1] = { X = floor(tonumber(x) + 0.5), Y = floor(tonumber(y) + 0.5), Hp = tonumber(hp), Kind = kind }
	end
	local big = C.phone and 1 or (C.H >= 1000 and 2 or 1.5)
	local n = 0
	for _, u in ipairs(list) do
		n = n + 1
		if u.Kind ~= "m" then
			local w, h = floor(48 * big), floor(8 * big)
			local mineToo = u.Kind == "h"
			bar(group("Head_" .. u.Kind, true, n), u.X - floor(w / 2), u.Y - h, w, h, u.Hp, 1, mineToo and SIGN.Gold or SIGN.Text, u.Kind == "e" and SIGN.Red or SIGN.Grass, u.Kind == "e" and SIGN.RedLip or SIGN.GrassLip, nil, 2)
		end
	end
	for _, u in ipairs(list) do
		if u.Kind == "m" and p then
			local g = group("Head_mine", true, 90)
			local w, h = floor(76 * big), floor(12 * big)
			local x, y = u.X - floor(w / 2), u.Y - h
			rect(g, "Dark", x - 1, y - 1, w + 2, h + 2, SIGN.NavyLip, 0, 1)
			bar(g, x, y, w, h, p.Frac, 2, SIGN.Gold, p.Frac < 0.3 and SIGN.Red or SIGN.Grass, p.Frac < 0.3 and SIGN.RedLip or SIGN.GrassLip, 10, 2)
			local two = C.H >= 1000 and 2 or 1 -- (a big PC screen: the hearts and the mark twice the size)
			hearts(g, u.X - 18 * two, y - 13 * two, p.Lives, 13 * two, nil, 9 * two)
			for i, r in ipairs({ { 10, 2 }, { 6, 2 }, { 2, 2 } }) do -- the gold mark: a pixel arrow down, in a dark ring
				local mw, mh, my = r[1] * two, r[2] * two, y - (24 - (i - 1) * 2) * two
				rect(g, "MarkRing", u.X - mw / 2 - 2, my - 1, mw + 4, mh + 2, SIGN.NavyLip, 0, 4)
				rect(g, "MarkGold", u.X - mw / 2, my, mw, mh, SIGN.Gold, 0, 5)
			end
		end
	end
end

-- the thin line at the foot (option C always; option B only when my pet is nearly down)
local function footLine(p, danger)
	local g = group("FootLine")
	local w, h = 216, 20
	local x, y = floor(C.W / 2 - w / 2), C.H - 23
	chip(g, x, y, w, h, danger and 0.15 or 0.3)
	if danger then
		rect(g, "RedL", x, y + CELL, CELL, h - 2 * CELL, SIGN.Red, 0, 3)
		rect(g, "RedR", x + w - CELL, y + CELL, CELL, h - 2 * CELL, SIGN.Red, 0, 3)
		rect(g, "RedT", x + CELL, y, w - 2 * CELL, CELL, SIGN.Red, 0, 3)
		rect(g, "RedB", x + CELL, y + h - CELL, w - 2 * CELL, CELL, SIGN.Red, 0, 3)
	end
	hearts(g, x + 8, y + 5, p.Lives, 12)
	local nw = width(p.Hp)
	text(g, "Hp", x + w - 7 - nw, y, nw, h, p.Hp, { xa = "Right" })
	bar(g, x + 48, y + 5, w - 48 - nw - 14, 10, p.Frac, 2, danger and SIGN.Red or SIGN.Wood, danger and SIGN.Red or SIGN.Grass, danger and SIGN.RedLip or SIGN.GrassLip, 10, 4)
end

----------------------------------------------------------------------
-- topic 3: walking
----------------------------------------------------------------------
-- the decided small health card at the bottom edge (decision 85), from the numbers of the branch that builds it (hc-hud2,
-- VG.Slim at its 0.8 scale: a 34 px bar, the name on its wood tab, 4 px over the edge): the same parts, smaller
local function healthCard()
	local v = find("NimbusHud", "BottomLeft", "Vitals")
	if not shown(v) or not C.phone then
		return
	end
	local tab = v:FindFirstChild("NameTab", true)
	local ch = LocalPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local hp, mx = hum and hum.Health or 100, hum and hum.MaxHealth or 100
	local st = LocalPlayer:GetAttribute(Config.Attr.Stamina)
	st = type(st) == "number" and st / (Config.MaxStamina or 150) or 1
	local withTab = tab ~= nil and shown(tab)
	hide(v)
	local g = group("Health")
	local w, h = 276, 32
	local x, y = floor(C.W / 2 - w / 2), C.H - 6 - h
	local run = find("MobileControls", "RunButton")
	if not C.opts.K and shown(run) then -- (today's big RUN: the card keeps 8 px off it)
		x = min(x, floor(run.AbsolutePosition.X - 11 - w))
	end
	local function block(name, bx, by, bw, bh, face, lip, z)
		rect(g, name .. "Edge", bx - 1, by - 1, bw + 2, bh + 2, SIGN.Wood, 0, z)
		rect(g, name, bx, by, bw, bh, face, 0, z)
		if lip then
			rect(g, name .. "Lip", bx, by + bh - 2, bw, 2, lip, 0, z)
		end
	end
	if withTab then
		local name = LocalPlayer.DisplayName
		local nw = width(name) + 14
		rect(g, "TabEdge", x + 10, y - 20, nw, 22, SIGN.WoodDark, 0, 2)
		rect(g, "Tab", x + 12, y - 18, nw - 4, 20, SIGN.Wood, 0, 2)
		text(g, "Name", x + 10, y - 19, nw, 18, name, { xa = "Center", plain = true, z = 3 })
	end
	rect(g, "CardEdge", x - 2, y - 2, w + 4, h + 4, SIGN.Wood, 0, 4)
	rect(g, "Card", x, y, w, h, SIGN.Stone, 0, 5)
	rect(g, "CardLip", x, y + h - 3, w, 3, SIGN.StoneLip, 0, 5)
	icon(g, "heart", x + 5, y + 5, 18, SIGN.RedLip, 7)
	rect(g, "HpEdge", x + 26, y + 4, 142, 21, SIGN.Wood, 0, 6)
	rect(g, "HpWell", x + 28, y + 6, 138, 17, SIGN.Well, 0, 6)
	local lit = hp <= 0 and 0 or max(1, ceil(5 * hp / max(1, mx) - 1e-6))
	for i = 1, 5 do
		block("Hp" .. i, x + 31 + (i - 1) * 11, y + 9, 8, 11, i <= lit and SIGN.Red or SIGN.Tile, i <= lit and SIGN.RedLip or nil, 7)
	end
	rect(g, "Divider", x + 86, y + 6, 2, 17, SIGN.WellEdge, 0, 7)
	text(g, "HpText", x + 88, y + 5, 78, 19, ceil(hp) .. " / " .. mx, { xa = "Center", color = SIGN.Text, plain = true, z = 8 })
	rect(g, "DashEdge", x + 174, y + 4, 97, 21, SIGN.WellEdge, 0, 6)
	rect(g, "DashWell", x + 176, y + 6, 93, 17, SIGN.Stone, 0, 6)
	icon(g, "bolt", x + 176, y + 5, 18, SIGN.GoldLip, 7)
	for i = 1, 4 do
		local on = i <= floor(st * 4 + 1e-6)
		block("Dash" .. i, x + 197 + (i - 1) * 18, y + 9, 14, 11, on and SIGN.Gold or SIGN.Tile, on and SIGN.GoldLip or nil, 7)
	end
end

local MENU = { { "Pets", "paw" }, { "Index", "book" }, { "Home", "house" }, { "Stats", "stats" } }
local function lightWalk(clear, first)
	local col = find("NimbusMenu", "MenuColumn")
	local x = 42
	if shown(col) then
		hide(col)
		if clear then
			key("Menu", x, 84, 36, { Lip = SIGN.StoneLip, Icon = "pack" })
		else
			for i, m in ipairs(MENU) do
				local y = 84 + (i - 1) * 46
				key("Menu_" .. m[1], x, y, 36, { Lip = SIGN.StoneLip, Icon = m[2], Own = true })
				if first then
					local g = group("MenuWord")
					local w = width(m[1]) + 10
					chip(g, x + 24, y - 10, w, 20)
					text(g, "Word", x + 24, y - 10, w, 20, m[1], { xa = "Center" })
				end
			end
		end
	end
	-- the moneys: a coin and its number on a see-through strip
	local cur = find("NimbusHud", "TopRight", "Currency")
	local n = 0
	if shown(cur) then
		local pill = find("NimbusTopBar", "Pill")
		local bx = pill and pill.AbsolutePosition.X + pill.AbsoluteSize.X + 10 or 276
		for _, it in ipairs({ { "Cash", "note" }, { "Gems", "gem" }, { "Tokens", "token" } }) do
			local c = cur:FindFirstChild("Currency_" .. it[1])
			local amount = c and c.Visible and c:FindFirstChild("Amount", true)
			if amount then
				local g = group("Wallet")
				local tw = width(amount.Text)
				local w = max(clear and 0 or 84, 24 + tw + 8)
				local wx, wy = C.W - 20 - w, 62 + n * 26
				if clear then
					wx, wy = bx, 18
					bx = bx + w + 6
				end
				chip(g, wx, wy, w, 22)
				icon(g, it[2], wx + 3, wy + 2, 18, PixelIcon.Own, 5)
				text(g, "Amount", wx + 24, wy, w - 28, 22, amount.Text, { xa = clear and "Left" or "Right" })
				n = n + 1
			end
		end
		hide(cur)
	end
	local gift = find("NimbusDaily", "GiftsButton")
	if shown(gift) then
		hide(gift)
		if not clear or C.opts.gift then
			local y = clear and 84 or 62 + max(1, n) * 26 + 20
			local g = key("Gift", C.W - 36, y, 32, { Lip = SIGN.Roof, Icon = "gift", Own = true })
			if C.opts.gift then -- (a gift waits: a gold dot)
				disc(g, C.W - 24, y - 12, 8, function(_, _, e)
					return e and "e" or "f"
				end, { e = { SIGN.Wood, 0 }, f = { SIGN.Gold, 0 } }, 9)
			end
		end
	end
	-- the goal
	local panel = find("NimbusTutorial", "TutorialPanel")
	local slide = panel and panel:FindFirstChild("Slide")
	local strip = slide and slide:FindFirstChild("QuestStrip")
	local title, count = strip and strip:FindFirstChild("QuestTitle"), strip and strip:FindFirstChild("QuestCount")
	if title and count and shown(strip) and C.phone then
		hide(panel)
		if clear then
			local g = key("Goal", x, 130, 36, { Lip = SIGN.Gold, Icon = "cloud" })
			local w = width(count.Text) + 6
			rect(g, "TagEdge", x + 20 - w, 139, w + 2, 18, SIGN.Wood, 0, 7)
			rect(g, "Tag", x + 21 - w, 140, w, 16, SIGN.Tile, 0, 8)
			text(g, "Count", x + 21 - w, 140, w, 16, count.Text, { xa = "Center", color = SIGN.Text, plain = true, z = 9 })
		else
			local g = group("GoalLine")
			local tw, cw = width(title.Text), width(count.Text)
			local w = min(220, 26 + tw + 12 + cw + 8)
			local gx = floor(C.W / 2 - w / 2)
			chip(g, gx, 62, w, 24)
			icon(g, "cloud", gx + 5, 64, 18, SIGN.Stone, 5)
			text(g, "Title", gx + 27, 62, w - 27 - cw - 14, 21, title.Text)
			text(g, "Count", gx + w - cw - 7, 62, cw, 21, count.Text, { xa = "Right", color = SIGN.Gold })
			local a, b = count.Text:match("(%d+)/(%d+)")
			local frac = (tonumber(a) or 0) / max(1, tonumber(b) or 1)
			rect(g, "Track", gx + 4, 82, w - 8, 3, SIGN.NavyLip, 0.2, 4)
			rect(g, "Done", gx + 4, 82, max(3, floor((w - 8) * frac)), 3, SIGN.Gold, 0, 5)
			make("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(gx, 58), Size = UDim2.fromOffset(w, 44), ZIndex = 9 }, g)
		end
	end
end

----------------------------------------------------------------------
-- one pass
----------------------------------------------------------------------
local function options()
	local out, on = {}, false
	for w in tostring(workspace:GetAttribute("HudArc") or ""):gmatch("[^%+]+") do
		on = true
		local t, o = w:match("^([KPW])(%u)$")
		if t then
			out[t] = o
		else
			out[w] = true
		end
	end
	return out, on
end

function M.Apply()
	local opts, on = options()
	if not on then
		return false
	end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	C = { W = vp.X, H = vp.Y, phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled, opts = opts }
	C.T = C.H >= 1000 and 16 or 14.4 -- (the phone floor)
	C.heads, C.gui = screenGui("NimbusHudArcHeads", 3), screenGui("NimbusHudArc", 14)
	if not C.gui then
		return false
	end
	for _, g in ipairs({ C.heads, C.gui }) do
		g:ClearAllChildren()
	end
	for o in pairs(hidden) do
		if o.Parent then
			o.Visible = true
		end
		hidden[o] = nil
	end
	local slim = ctrl("HudSlimMock")
	if slim then
		slim.Apply()
	end
	local BC = ctrl("BattleController")
	local B = BC and BC._St and BC._St.battle
	local Hud = BC and BC._Hud
	local fighting = B ~= nil and B.Fighter and not B.ended and Hud ~= nil and Hud.gui ~= nil and Hud.top ~= nil and B.fighterId ~= nil
	if fighting then
		local u = B.units[B.fighterId]
		local p = u and { Frac = u.hp / max(1, u.maxHp), Hp = Theme.Short(max(0, floor(u.hp + 0.5))), Lives = B.lives or 3 }
		if p and opts.low then
			p = { Frac = 0.18, Hp = Theme.Short(floor(u.maxHp * 0.18)), Lives = 1 }
		end
		if opts.K and C.phone then
			keysFight(BC, B, places(opts.K, opts.tiny, opts.P == "A", C.W, C.H), opts.K)
		end
		if p and opts.P == "B" then
			heads(p)
		end
		if C.phone and (opts.P == "B" or opts.P == "C") then
			hide(Hud.fighterCard.Root)
			if p and (opts.P == "C" or p.Frac < 0.3) then
				footLine(p, p.Frac < 0.3)
			end
		end
		return true
	end
	if C.phone then
		if opts.H then
			healthCard()
		end
		if opts.K then
			keysWalk(places("A", opts.tiny, false, C.W, C.H))
		end
		if opts.W == "B" or opts.W == "C" then
			lightWalk(opts.W == "C", opts.first)
		end
	end
	return true
end

function M.Init()
	local at = 0
	RunService.Heartbeat:Connect(function()
		if workspace:GetAttribute("HudArc") and os.clock() - at > 0.1 then
			at = os.clock()
			local ok, err = pcall(M.Apply)
			if not ok and M.said ~= err then
				M.said = err
				warn("[HudArcMock] " .. tostring(err))
			end
		end
	end)
end

return M
