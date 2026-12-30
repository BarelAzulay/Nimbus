-- PcFightMock.lua: PITCH 8 MOCK-UP (branch hc-pckeys, owner words 91 "then lets make them look good on pc too").
-- NOT the final build, never merge it.
--
-- One switch: the attribute workspace.PcFight, a list such as "KA+PB". No attribute = the game as it is.
--   KA corner ring   KB foot row   KC letter rail            the fight buttons on a PC (no K: today's)
--   PA lighter card and rows   PB no card, enemies as dots   PC no card, no list      (no P: today's)
--   words  a player's first three fights: the words at the keys, "F: next" / "tap to target" at the dots
--   hover=<key>  the mouse stands on that key (E, Q, F, DASH, H1, H2, CHEER, R)
-- On a touch screen only the enemy list changes (the ring of hc-hud3 stays).
-- Every number, wait, icon, name and target is read from the running battle; today's parts are hidden and the new ones are
-- drawn from plain blocks and PixelIcon. The disc is RoundKey's own (RoundKey.Cells), a cell 2 / 3 / 4 px. The new keys are real
-- buttons of the right size with no work behind them (a picture, not a build). Cheer has no key today: the letter C is a proposal.
-- Unit u = 1 px on a 720 px tall screen; real px = u * S; S = 1 / 1.5 / 2 (DESIGN.md 1.1). A phone: S = 1.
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
local UI = script.Parent.Parent:WaitForChild("UI")
local RoundKey = require(UI:WaitForChild("RoundKey"))
local FightPlate = require(UI:WaitForChild("FightPlate"))
local SIGN = Theme.Sign
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local M = {}
local C = {} -- this pass: W, H, S (px of a u), T (text px), U (px of a cell), opts, gui
local SEE = RoundKey.SEE
local ELEMENT_ICON = { Water = "drop", Flame = "flame", Frost = "flake", Nature = "leaf", Earth = "mountain", Storm = "bolt", Celestial = "sparkle", Shadow = "moon" } -- (BattleController's own table)
M.FACES = { "rbxassetid://9200000001", "rbxassetid://9200000002" } -- (the picture tool's stand-ins for the pets' live view)

----------------------------------------------------------------------
-- drawing, screen px
----------------------------------------------------------------------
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

local function group(name, z)
	return make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 0), ZIndex = z or 1 }, C.gui)
end

local function width(s, px)
	local l = Theme.Label(tostring(s), "Heading", { Size = px or C.T })
	l.TextSize = px or C.T
	l.Size = UDim2.fromOffset(4000, 60)
	l.Parent = C.gui
	local w = l.TextBounds.X
	l:Destroy()
	return ceil(w)
end

-- o: xa, color, z, plain (no outline), px, t
local function text(g, name, x, y, w, h, s, o)
	o = o or {}
	local px = o.px or C.T
	local l = Theme.Label(tostring(s), "Heading", { Size = px })
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextSize = px
	l.TextColor3 = o.color or SIGN.Stone
	l.TextTransparency = o.t or 0
	l.TextXAlignment = Enum.TextXAlignment[o.xa or "Left"]
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = false
	l.TextTruncate = o.cut and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None
	l.ZIndex = o.z or 6
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	if not o.plain then
		make("UIStroke", { Name = "Outline", Color = SIGN.NavyLip, Thickness = px >= 16 and 2 or 1, LineJoinMode = Enum.LineJoinMode.Miter, Transparency = o.t or 0 }, l)
	end
	l.Parent = g
	return l
end

local function icon(g, name, x, y, px, color, z, t)
	local i = PixelIcon.New(g, name, px, color or SIGN.Stone)
	if i then
		i.Name = "Icon_" .. name
		i.Position = UDim2.fromOffset(floor(x), floor(y)) -- (a 9 cell icon in an even disc: whole px)
		i.ZIndex = z or 5
		for _, c in ipairs(i:GetDescendants()) do
			if c:IsA("Frame") then
				c.ZIndex = z or 5
				if t then
					c.BackgroundTransparency = t
				end
			end
		end
	end
	return i
end

-- a strip with its corner cells cut
local function chip(g, x, y, w, h, color, t, z)
	local u = C.U
	rect(g, "ChipT", x + u, y, w - 2 * u, u, color or SIGN.Navy, t or SEE, z)
	rect(g, "ChipM", x, y + u, w, h - 2 * u, color or SIGN.Navy, t or SEE, z)
	rect(g, "ChipB", x + u, y + h - u, w - 2 * u, u, color or SIGN.Navy, t or SEE, z)
end

-- a one cell edge round such a strip
local function rim(g, x, y, w, h, color, z)
	local u = C.U
	rect(g, "Rim", x + u, y, w - 2 * u, u, color, 0, z)
	rect(g, "Rim", x + u, y + h - u, w - 2 * u, u, color, 0, z)
	rect(g, "Rim", x, y + u, u, h - 2 * u, color, 0, z)
	rect(g, "Rim", x + w - u, y + u, u, h - 2 * u, color, 0, z)
end

local function wordW(s)
	return 2 * ceil((width(s) + 10 * C.S) / 2)
end

-- a word on its chip; (x, y) its left top
local function word(name, x, y, s)
	local g = group(name, 9)
	local w = wordW(s)
	chip(g, x, y, w, 20 * C.S, nil, nil, 9)
	text(g, "Word", x, y, w, 20 * C.S, s, { xa = "Center", z = 10 })
	return w
end

local function elementColor(e)
	local info = Config.Elements and Config.Elements.Info and Config.Elements.Info[e]
	return info and info.Color or Color3.fromRGB(170, 180, 200)
end

----------------------------------------------------------------------
-- the round key (RoundKey's shape and states, a cell of C.U px), its letter tag
----------------------------------------------------------------------
-- s: Role, Icon | Image | Letter, Look (ready | wait | want | ko | press), Lit 0..8, Count, Meter, Halo, Alert (an enemy winds up), Ring (another edge)
local function key(name, cx, cy, d, s)
	local g = group("Key_" .. name, 3)
	local S, u = C.S, C.U
	local px = d * S
	local x0, y0 = cx - px / 2, cy - px / 2
	local look = s.Look or "ready"
	local cells = RoundKey.Cells(d)
	local function blocks(list, dx, dy, colorOf, t, z, parent)
		for _, r in ipairs(list) do
			local c = colorOf(r)
			if c then
				rect(parent or g, "Px", dx + r[1] * u, dy + r[2] * u, r[3] * u, r[4] * u, c, t, z)
			end
		end
	end
	local function one(c)
		return function()
			return c
		end
	end
	if s.Halo then
		blocks(RoundKey.Cells(d + 8).Ring, x0 - 4 * S, y0 - 4 * S, one(s.Role == SIGN.Gold and SIGN.GoldLight or SIGN.Tile), 0, 1)
	end
	local face, see, ring, lip, ink = SIGN.Navy, SEE, SIGN.Wood, s.Role, SIGN.Stone
	if look == "wait" then
		see, ring = 0.3, SIGN.NavyLip
	elseif look == "ko" then
		see, lip = 0.3, SIGN.WellEdge
	elseif look == "press" then
		see = 0.2
	elseif look == "want" then
		face, see, lip, ink = s.Role, 0, Theme.SignLipOf(s.Role), SIGN.Text
	end
	if s.Alert then
		face, see = SIGN.RedLip, 0
	end
	if s.Image and look ~= "wait" and look ~= "ko" then
		face, see = SIGN.PetWell, 0.1
	end
	blocks(cells.Face, x0, y0, one(face), see, 2)
	if s.Meter and look ~= "want" then
		local n = d / 2
		local rows = floor(s.Meter * (n - 2) + 1e-6)
		if rows > 0 then
			local top = (n - 1 - rows) * u
			local clip = make("Frame", { Name = "Meter", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(x0, y0 + top), Size = UDim2.fromOffset(px, rows * u), ZIndex = 3 }, g)
			blocks(cells.Face, 0, -top, one(SIGN.Gold), 0.25, 3, clip)
		end
	end
	blocks(cells.Lip, x0, y0, one(lip), 0, 4)
	blocks(cells.Ring, x0, y0, function(r)
		return (s.Lit and r[5] < s.Lit) and SIGN.Gold or (s.Ring or ring)
	end, 0, 4)
	local down = look == "press" and u or 0
	local dim = (look == "wait" or look == "ko")
	if s.Letter then
		if s.Letter == "Shift" then -- (the word does not fit: it stands on the chip beside the key)
			icon(g, "shift", cx - 9 * S, cy - 9 * S + down, 18 * S, ink, 6)
		else -- (never faded, never replaced: the letter is the whole button)
			text(g, "Letter", cx - 16 * S, cy - 10 * S + down, 32 * S, 20 * S, s.Letter, { xa = "Center", px = 16 * S, color = ink, plain = look == "want", z = 6 })
		end
	elseif s.Image and not dim then -- (under a number or KO the face was a smear: it comes back with the key)
		local p = px - 8 * S
		make("ImageLabel", { Name = "Pet", BackgroundTransparency = 1, Image = s.Image, Position = UDim2.fromOffset(x0 + 4 * S, y0 + 4 * S + down), Size = UDim2.fromOffset(p, p), ZIndex = 4, ScaleType = Enum.ScaleType.Fit }, g)
	elseif s.Alert then
		text(g, "Alert", cx - 16 * S, cy - 12 * S, 32 * S, 24 * S, "!", { xa = "Center", px = 20 * S, color = SIGN.Gold, plain = true, z = 6 })
	elseif s.Icon then
		icon(g, s.Icon, cx - 9 * S, cy - 9 * S + down, 18 * S, ink, 5, dim and 0.72 or nil)
	end
	if s.Count and not s.Letter then
		text(g, "Count", cx - 20 * S, cy - 10 * S, 40 * S, 20 * S, s.Count, { xa = "Center", z = 8 })
	end
	make("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(x0, y0), Size = UDim2.fromOffset(px, px), ZIndex = 12 }, g)
	return g
end

-- the keycap that carries the letter; (x, y) its left top. swap "on" | "off": a helper's cap is wider and carries the
-- swap arrows beside its digit (hold the key = swap it in), so that nothing lies on the pet's face
local function tag(name, x, y, letter, swap)
	local g = group("Key_" .. name .. "_Tag", 6)
	local S, u = C.S, C.U
	local w, h = (letter == "Shift" and 44 or (swap and 40 or 20)) * S, 20 * S
	chip(g, x, y, w, h, SIGN.Wood, 0, 6)
	rect(g, "Face", x + u, y + u, w - 2 * u, h - 2 * u, SIGN.Navy, 0, 7)
	text(g, "Letter", x, y, swap and 20 * S or w, h, letter, { xa = "Center", plain = true, z = 8 })
	if swap then
		-- (the kit's swap picture with full arrow heads, in the key's own cells: at 9 px it read as two sliders)
		for _, r in ipairs({ { 6, 0, 1 }, { 6, 1, 2 }, { 2, 2, 7 }, { 1, 3, 2 }, { 6, 3, 2 }, { 0, 4, 7 }, { 1, 5, 2 }, { 2, 6, 1 } }) do
			rect(g, "Swap", x + floor(18 * S) + r[1] * u, y + floor(3 * S) + r[2] * u, r[3] * u, u, SIGN.Stone, swap == "off" and 0.65 or 0, 8)
		end
	end
end

----------------------------------------------------------------------
-- the live game
----------------------------------------------------------------------
local controllers, hidden = {}, {}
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
local function hide(o)
	if o and o.Visible then
		o.Visible = false
		hidden[o] = true
	end
end

----------------------------------------------------------------------
-- topic 1: the keys
----------------------------------------------------------------------
-- { id, letter, word, u from the right edge, u from the foot, disc u } (DESIGN.md 2)
local RING = { { "Q", "Q", "SPECIAL", 48, 52, 48 }, { "E", "E", "ATTACK", 104, 48, 40 }, { "DASH", "Shift", "DASH", 48, 106, 36 }, { "F", "F", "TARGET", 100, 100, 36 },
	{ "H2", "2", "BUFF", 154, 46, 36 }, { "H1", "1", "BUFF", 202, 46, 36 }, { "CHEER", "C", "CHEER", 248, 44, 32 }, { "R", "R", "BACK", 304, 44, 32 } }
-- { id, letter, word, disc u, gap u to the next }
local ROW = { { "H1", "1", "BUFF", 36, 12 }, { "H2", "2", "BUFF", 36, 24 }, { "E", "E", "ATTACK", 40, 12 }, { "Q", "Q", "SPECIAL", 48, 12 }, { "F", "F", "TARGET", 36, 12 },
	{ "DASH", "Shift", "DASH", 36, 24 }, { "CHEER", "C", "CHEER", 32, 12 }, { "R", "R", "BACK", 32, 0 } }
local RAIL = { { "H1", "1", "BUFF", 32, 6 }, { "H2", "2", "BUFF", 32, 14 }, { "E", "E", "ATTACK", 32, 6 }, { "Q", "Q", "SPECIAL", 32, 14 }, { "DASH", "Shift", "DASH", 32, 6 },
	{ "F", "F", "TARGET", 32, 14 }, { "CHEER", "C", "CHEER", 32, 6 }, { "R", "R", "BACK", 32, 0 } }

local function keyStates(BC, B, now)
	local Hud = BC._Hud
	local f = B.units[B.fighterId]
	local out = {}
	local function wait(kind, slot)
		local at = slot and (B.cd.Buff[slot] or 0) or (B.cd[kind] or 0)
		local len = max(0.1, slot and (B.cdLen.Buff[slot] or 15) or (B.cdLen[kind] or 1))
		local left = max(0, at - now)
		if left <= 0.05 then
			return nil
		end
		return { Look = "wait", Count = tostring(ceil(left - 0.05)), Lit = floor((1 - left / len) * 8 + 1e-6) }
	end
	local function put(id, role, s, props)
		s = s or {}
		s.Role = role
		for k, v in pairs(props or {}) do
			s[k] = v
		end
		if C.opts.hover == id and not s.Look then
			s.Look = "press"
		end
		out[id] = s
	end
	local full = f.special ~= nil and f.meter >= 100
	put("Q", SIGN.Gold, full and { Look = "want", Halo = true } or nil, { Icon = "star", Meter = min(1, max(0, f.meter / 100)) })
	put("E", SIGN.Sky, wait("Element"), { Icon = ELEMENT_ICON[f.element] or "star" })
	put("DASH", SIGN.Sky, wait("Dash") or (B.cue == "Dash" and { Look = "want", Halo = true }) or nil, { Icon = "dash" })
	put("F", SIGN.Red, nil, { Icon = "target" })
	local swapWait = (B.cd.Swap or 0) - now > 0.05
	for i, u in ipairs(Hud.Bench(B)) do
		if i <= 2 then
			local down = u.hp <= 0
			put("H" .. i, SIGN.Grass, down and { Look = "ko", Count = "KO" } or wait("Buff", u.slot), { Image = M.FACES[i], Swap = (down or swapWait) and "off" or "on" })
		end
	end
	if Hud.cheer and Hud.cheer.Button.Visible then
		put("CHEER", SIGN.Gold, wait("Cheer"), { Icon = "heart" })
	end
	if Hud.retreat and Hud.retreat.Button.Visible then
		put("R", SIGN.Red, B.retreated and { Look = "want", Halo = true } or wait("Retreat"), { Icon = B.retreated and "up" or "down" })
	end
	return out
end

local function drawKeys(kind, states)
	local S, W, H = C.S, C.W, C.H
	local words, hover = C.opts.words, C.opts.hover
	if kind == "A" then
		for _, r in ipairs(RING) do
			local st = states[r[1]]
			if st then
				local cx, cy, h = W - r[4] * S, H - r[5] * S, r[6] / 2 * S
				key(r[1], cx, cy, r[6], st)
				local ty = cy - h - ((r[1] == "DASH" or st.Swap) and 16 or 12) * S -- (a wide tag 4 u higher: it hid the key's upper edge, where the wait starts)
				tag(r[1], r[1] == "DASH" and cx - 22 * S or cx - h - 12 * S, ty, r[2], st.Swap)
				-- first fights: a key says its word when it becomes ready or wanted, never two neighbours at once
				local say = hover == r[1] or (words and (r[1] == "Q" or r[1] == "DASH" or r[1] == "H2" or r[1] == "R"))
				if say then
					local w = wordW(r[3])
					if r[1] == "DASH" then
						word("Word_DASH", min(cx - w / 2, W - w - 2 * S), ty - 24 * S, r[3])
					elseif r[1] == "F" then
						word("Word_F", cx - h - 14 * S - w, cy - 10 * S, r[3])
					else
						word("Word_" .. r[1], min(cx - w / 2, W - w - 2 * S), H - 24 * S, r[3])
					end
				end
			end
		end
		return
	end
	-- the row and the rail close up where a fight has no CHEER or BACK (a fight never changes its keys on the way)
	local list = {}
	for _, r in ipairs(kind == "B" and ROW or RAIL) do
		if states[r[1]] then
			list[#list + 1] = r
		end
	end
	local long = -list[#list][5]
	for _, r in ipairs(list) do
		long = long + r[4] + r[5]
	end
	if kind == "B" then
		local x = W / 2 - 2 * floor(long * S / 4 + 0.5)
		for i, r in ipairs(list) do
			local d = r[4] * S
			local cx, cy = x + d / 2, H - (32 + r[4] / 2) * S
			key(r[1], cx, cy, r[4], states[r[1]])
			local swap = states[r[1]].Swap
			tag(r[1], r[1] == "DASH" and cx - 22 * S or x - 12 * S, cy - d / 2 - ((r[1] == "DASH" or swap) and 16 or 12) * S, r[2], swap)
			if words or hover == r[1] then
				word("Word_" .. r[1], floor(cx - wordW(r[3]) / 2), H - (words and i % 2 == 0 and 138 or 116) * S, r[3])
			end
			x = x + d + r[5] * S
		end
	else
		local y = H - (16 + long) * S
		for _, r in ipairs(list) do
			local cy = y + 16 * S
			states[r[1]].Letter, states[r[1]].Image = r[2], nil
			key(r[1], W - 28 * S, cy, 32, states[r[1]])
			-- beside the key: Shift's name always, the word in the first fights, the seconds or KO while it waits
			local say = {}
			say[#say + 1] = r[1] == "DASH" and "Shift" or nil
			say[#say + 1] = (words or hover == r[1]) and r[3] or nil
			say[#say + 1] = states[r[1]].Count
			if #say > 0 then
				local s = table.concat(say, " ")
				word("Word_" .. r[1], W - 50 * S - wordW(s), cy - 10 * S, s)
			end
			y = y + (32 + r[5]) * S
		end
	end
end

----------------------------------------------------------------------
-- topic 2: my pet and the enemies
----------------------------------------------------------------------
-- hearts, ten blocks, the number: the foot line's own row in a box w u wide
local function healthRow(g, x, y, w, h, u, lives, low)
	local S = C.S
	local hp, step = S > 1 and 18 or 9, S > 1 and 22 or 12
	local hearts = FightPlate.Hearts(g, hp, step)
	hearts.Root.Position, hearts.Root.ZIndex = UDim2.fromOffset(x + 8 * S, floor(y + (h - hp) / 2)), 6
	hearts:Paint(lives, false)
	local s = Theme.Short(floor(max(0, u.hp) + 0.5))
	local nw = width(s) + 4
	text(g, "Hp", x + w - 7 * S - nw, y, nw, h, s, { xa = "Right" })
	local bx = x + 8 * S + 2 * step + hp + 6 * S
	local room = x + w - 7 * S - nw - 7 * S - bx
	local e, gap = floor(2 * S), S > 1 and 2 or 1
	local cell = floor((room - 2 * e - 2 * gap + gap) / 10)
	local bar = FightPlate.Blocks(g, 10 * cell - gap + 2 * e + 2 * gap, 10 * S, { Edge = e, Pad = gap, Gap = gap, Lip = gap })
	bar.Root.Position, bar.Root.ZIndex = UDim2.fromOffset(bx, floor(y + (h - 10 * S) / 2)), 5
	bar:Paint(FightPlate.Lit(u.hp / max(1, u.maxHp)), low, low and SIGN.Red or SIGN.Wood)
end

local function footLine(u, lives, low)
	local S = C.S
	local g = group("FootLine", 5)
	local x, y, w, h = C.W / 2 - 108 * S, C.H - 24 * S, 216 * S, 20 * S
	chip(g, x, y, w, h, nil, low and 0.15 or 0.3, 2)
	if low then
		rim(g, x, y, w, h, SIGN.Red, 3)
	end
	healthRow(g, x, y, w, h, u, lives, low)
end

local function lightCard(u, lives, low, x, y)
	local S = C.S
	local g = group("PetCard", 5)
	local w, h = 216 * S, 44 * S
	chip(g, x, y, w, h, nil, nil, 2)
	if low then
		rim(g, x, y, w, h, SIGN.Red, 3)
	end
	local lv = "Lv " .. floor(u.level)
	local lw = width(lv) + 4
	text(g, "PetName", x + 8 * S, y + 2 * S, w - 24 * S - lw, 18 * S, u.name, { cut = true })
	text(g, "Level", x + w - 7 * S - lw, y + 2 * S, lw, 18 * S, lv, { xa = "Right" })
	healthRow(g, x, y + 20 * S, w, 16 * S, u, lives, low)
	rect(g, "EnergyTrack", x + 8 * S, y + 37 * S - (S == 1.5 and 0.5 or 0), w - 16 * S, 4 * S, SIGN.NavyLip, 0.2, 3)
	local full = u.meter >= 100
	rect(g, "Energy", x + 8 * S, y + 37 * S - (S == 1.5 and 0.5 or 0), floor((w - 16 * S) * min(1, u.meter / 100)), 4 * S, full and SIGN.Gold or SIGN.Sky, 0, 4)
end

local function smallArrow(g, cx, y, z) -- the gold mark of my plate, small: 10 u wide, its tip down
	local u = C.U
	cx = cx - (u % 2) / 2 -- (an odd cell: whole px)
	for i, w in ipairs({ 5, 3, 1 }) do
		rect(g, "ArrowRing", cx - w * u / 2 - u, y + (i - 1) * u, (w + 2) * u, u * (i == 3 and 2 or 1), SIGN.NavyLip, 0, z)
		rect(g, "Arrow", cx - w * u / 2, y + (i - 1) * u, w * u, u, SIGN.Gold, 0, z + 1)
	end
end

local function enemyIcon(u)
	return (u.kind == "MiniBoss" or (u.info and u.info.boss ~= nil)) and "crown" or (ELEMENT_ICON[u.element] or "star")
end

-- the name as today's list says it: "Wild" first, dropped where the room is short, then the last word alone (SetFit's order)
local function enemyName(u, boss, room)
	local full = tostring(u.name or "")
	if u.info and u.info.wild and not boss and (not room or width("Wild " .. full) <= room) then
		return "Wild " .. full
	end
	return (not room or width(full) <= room) and full or (full:match("(%S+)%s*$") or full)
end

local function enemies(kind, list, lock, x1, top, phone)
	local S = C.S
	local n = #list
	if n == 0 then
		return
	end
	if kind == "C" then
		word("Enemies_Left", x1 - wordW(n .. " left"), top, n .. " left")
		return
	end
	if kind == "A" then
		local w, h, step, show = 188 * S, 28 * S, 32 * S, min(8, n) -- (the click box is the whole 32 u of a row)
		if phone then
			w, step, show = 152, 44, min(2, n)
		end
		for i = 1, show do
			local u = list[i]
			local g = group("Enemies_Row" .. i, 3)
			local x, y = x1 - w, top + (i - 1) * step
			local on = u.id == lock
			chip(g, x, y, w, h, nil, nil, 2)
			if on then
				rim(g, x, y, w, h, SIGN.Gold, 5)
			end
			local color, room = elementColor(u.element), w - 42 * S
			local bx = x + 34 * S
			rect(g, "Element", x + 4 * S, y + 4 * S, 2 * S, h - 8 * S, color, 0, 4)
			if C.alert(u) then -- (today's red "!": this enemy is about to strike)
				rect(g, "Alert", x + 8 * S, y + 4 * S, 20 * S, 20 * S, SIGN.RedLip, 0, 4)
				text(g, "AlertMark", x + 8 * S, y + 4 * S, 20 * S, 20 * S, "!", { xa = "Center", px = 18 * S, color = SIGN.Gold, plain = true, z = 6 })
			else
				icon(g, enemyIcon(u), x + 9 * S, y + 5 * S, 18 * S, SIGN.Stone, 4)
			end
			text(g, "PetName", bx, y, room, 20 * S, enemyName(u, enemyIcon(u) == "crown", room), { cut = true })
			rect(g, "Track", bx, y + 20 * S, room, 4 * S, SIGN.NavyLip, 0.2, 3)
			rect(g, "Hp", bx, y + 20 * S, max(1, floor(room * u.hp / max(1, u.maxHp))), 4 * S, SIGN.Red, 0, 4)
			make("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = UDim2.fromOffset(x, y - (step - h) / 2), Size = UDim2.fromOffset(w, step), ZIndex = 9 }, g)
		end
		if n > show then
			local s = "+" .. (n - show)
			word("Enemies_More", x1 - wordW(s), top + show * step - (phone and 14 or 0), s)
		end
		return
	end
	-- B: one small round key each, in the order of their places (a dot never jumps when the target changes)
	local order = {}
	for i, u in ipairs(list) do
		order[i] = u
	end
	table.sort(order, function(a, b)
		return a.id < b.id
	end)
	local show = phone and (n > 4 and 3 or n) or min(8, n)
	local step = phone and 44 or 38 * S
	local right = phone and x1 - 6 or x1
	if phone and n > show then
		word("Enemies_More", x1 - 40, top + 6, "+" .. (n - show))
		right = right - 44
	end
	for i = 1, show do
		local u = order[i]
		local cx = right - 16 * S - (show - i) * step
		local cy = top + 16 * S
		local on = u.id == lock
		local g = key("Enemy" .. i, cx, cy, 32, { Role = elementColor(u.element), Icon = enemyIcon(u), Alert = C.alert(u), Ring = on and SIGN.Gold or nil })
		g.Name = "Enemies_Dot" .. i
		if phone then
			local t = g:FindFirstChild("Tap")
			t.Position, t.Size = UDim2.fromOffset(cx - 22, cy - 22), UDim2.fromOffset(44, 44)
		end
		rect(g, "Track", cx - 14 * S, cy + 18 * S, 28 * S, 4 * S, SIGN.NavyLip, 0.2, 3)
		rect(g, "Hp", cx - 14 * S, cy + 18 * S, max(C.U, floor(28 * S * u.hp / max(1, u.maxHp) / C.U + 0.5) * C.U), 4 * S, SIGN.Red, 0, 4)
		if on then
			smallArrow(g, cx, cy - 20 * S, 7)
			local s = enemyName(u, enemyIcon(u) == "crown", nil)
			if C.opts.words then
				s = s .. (phone and " · tap to target" or " · F: next")
			end
			local w = wordW(s)
			word("Enemies_Name", max(8, min(x1 - w, floor(cx - w / 2))), cy + 26 * S, s)
		end
	end
end

----------------------------------------------------------------------
-- one pass
----------------------------------------------------------------------
local function options()
	local out, on = {}, false
	for w in tostring(workspace:GetAttribute("PcFight") or ""):gmatch("[^%+]+") do
		on = true
		local t, o = w:match("^([KP])(%u)$")
		local h = w:match("^hover=(%w+)$")
		if t then
			out[t] = o
		elseif h then
			out.hover = h
		else
			out[w] = true
		end
	end
	return out, on
end

function M.Apply(now)
	local opts, on = options()
	if not on then
		return false
	end
	now = now or os.clock()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local S = (phone or vp.Y < 900) and 1 or (vp.Y < 1260 and 1.5 or 2)
	C = { W = vp.X, H = vp.Y, S = S, U = 2 * S, T = ({ [1] = 14.4, [1.5] = 18, [2] = 24 })[S], opts = opts }
	C.gui = pg:FindFirstChild("NimbusPcFight") or make("ScreenGui", { Name = "NimbusPcFight", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 14, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	C.gui:ClearAllChildren()
	for o in pairs(hidden) do
		if o.Parent then
			o.Visible = true
		end
		hidden[o] = nil
	end
	local BC = ctrl("BattleController")
	local B = BC and BC._St and BC._St.battle
	local Hud = BC and BC._Hud
	if not (B and B.Fighter and not B.ended and Hud and Hud.gui and B.fighterId and B.units[B.fighterId]) then
		return false
	end
	C.alert = function(u)
		return u.windupUntil ~= nil and now < u.windupUntil
	end
	local f = B.units[B.fighterId]
	local lives = B.lives or 3
	local low = f.hp / max(1, f.maxHp) < FightPlate.LOW
	if opts.K and not phone then
		drawKeys(opts.K, keyStates(BC, B, now))
		hide(Hud.cmd)
		hide(Hud.helperHolder)
		hide(Hud.cheer and Hud.cheer.Button)
		hide(Hud.retreat and Hud.retreat.Button)
	end
	if opts.P then
		local list = Hud.EnemyList(B)
		local focus = B.lock
		local wallet = pg:FindFirstChild("NimbusHud") and pg.NimbusHud:FindFirstChild("Currency", true)
		if phone then
			enemies(opts.P, list, focus, C.W - 8, opts.P == "A" and 70 or (opts.P == "B" and 66 or 62), true)
		else
			local card = Hud.fighterCard.Root
			local cx, cy = floor(card.AbsolutePosition.X + 0.5), floor(card.AbsolutePosition.Y + 0.5)
			local inset = Hud.m and Hud.m.Inset or 58
			if opts.P == "A" then
				lightCard(f, lives, low, max(8, cx - 2), cy + inset - 2)
			elseif low then
				footLine(f, lives, low)
			end
			hide(card)
			local rows = Hud.enemies.AbsolutePosition.Y + inset
			local foot = wallet and (wallet.AbsolutePosition.Y + inset + wallet.AbsoluteSize.Y) or 100
			-- (under the wallet's drawn foot, its edge too; the dots 4 u lower than DESIGN.md: the gold arrow needs the room)
			enemies(opts.P, list, focus, C.W - (opts.P == "A" and 10 or 12) * S, floor((opts.P == "A" and max(rows, foot + 8 * S) or foot + 2 + (opts.P == "B" and 12 or 8) * S) + 0.5), false)
		end
		hide(Hud.enemies)
	end
	return true
end

function M.Init()
	local at = 0
	RunService.Heartbeat:Connect(function()
		if workspace:GetAttribute("PcFight") and os.clock() - at > 0.1 then
			at = os.clock()
			local ok, err = pcall(M.Apply)
			if not ok and M.said ~= err then
				M.said = err
				warn("[PcFightMock] " .. tostring(err))
			end
		end
	end)
end

return M
