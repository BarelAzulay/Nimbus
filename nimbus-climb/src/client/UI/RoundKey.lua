-- RoundKey (client UI, hc-hud3, owner decision 89): one small round pixel key. Every round key of a touch screen is made here:
-- the menu keys, Gift, DASH, RUN and the fight keys.
--
--   RoundKey.New(parent, { Name, D, Tap, Role, Icon, IconPx, Own, View, HaloColor, OnDown, OnUp }) -> key
--       D    the drawn disc, Tap the square that takes the finger (screen px, both even; Tap >= 44)
--       Role the colour of the key's lip; Icon a PixelIcon name in stone, Own = true: in its own colours in a stone keyline
--       View true: a pet's picture stands in it on the kit's light well (key.View, a ViewportFrame for the caller to fill)
--       OnDown(input) / OnUp(input): a finger (or the mouse) goes down on the key / leaves it. A finger that slides onto it
--       from elsewhere is no press
--   key.Root  the TextButton (the tap square, invisible, attribute Round = true): place it with Position
--   key.Disc  the drawn disc in its middle (attribute D)
--   key:Set({ Look, Lit, LitColor, Meter, Count, Mark, Badge, Halo })   what it shows; the same state again writes nothing
--       Look  "ready" | "wait" (dimmed, its edge dark but for the lit eighths) | "want" (solid in its role's colour: press it
--             now) | "on" (solid gold: running, its window is open, or the tutorial points at it) | "off" (faint, cannot be
--             used) | "ko"
--       Lit   0..8: so many eighths of the edge in LitColor (gold), clockwise from the top; nil: the plain edge
--       Meter 0..1: a gold fill that rises in the face; Count: a short text in the middle (the seconds, "KO")
--       Mark  "swap" | "swapOff": the small tag at the lower right
--       Badge "bang" (the kit's gold "!" block: something waits) | "pay" (the same block with the up arrow); Halo: a ring
--             round the disc (HaloColor, gold if none; key:HaloColor(c) for its slow steps)
--   key:SetIcon(name)   another icon; key:Place(cx, cy)   its middle, px of its parent
--   key:Deny()      refused: a red edge and a small shake
--   key:Shift(dx)   the drawn disc dx px aside (a shake)
--   RoundKey.Word(parent, text) -> { Root, Label, W, H }   a word on a see-through strip (the first visits' names)
--   RoundKey.Chip(parent, name, x, y, w, h, z) -> Frame (attribute Chip): that strip; it follows its Size
--   RoundKey.Text(parent, name, text, props) -> TextLabel, RoundKey.TextW(text) -> its width: stone words in a navy outline
--   RoundKey.TextPx() -> the smallest text of a phone screen (14.4; 16 on a screen 1000 px tall or more)
--   RoundKey.Cells(D) -> { Ring, Face, Lip }   the disc's blocks { x, y, w, h[, octant] } in cells of 2 px
--
-- (hc-pc, owner decisions 91 and 92) the same key on a PC, drawn in bigger whole cells:
--   RoundKey.Desk(h) -> { S, Cell, Text }   a PC screen h px tall (the camera's if none): S = 1 under 900 px, 1.5 from 900, 2 from
--       1260, 3 from 1980; Cell = 2 * S screen px; Text = 14.4 / 18 / 24 / 36 px. A design number u (1 px of a 720 px tall
--       screen) is u * S screen px; every u a caller uses is even, so every px is whole
--   RoundKey.New(parent, { ..., Cell, TextPx, CountAlone })   Cell = 2 (the phones, the default), 3 or 4 (6): D, Tap and IconPx
--       are still screen px and whole cells (D = 36 u * S ...; IconPx = 18 u * S). TextPx: the px of its number (else
--       TextPx()). CountAlone = true: while a number stands in the key, its icon / pet picture is not drawn (nothing behind
--       the seconds). The swap Mark is the phones' and stays in phone px: a PC shows the swap on the key's tag (UI/KeyTag)
--   Look "alert": a solid dark red face, the icon in gold, the lip still the role's (an enemy's dot about to strike: SetIcon("bang"))
--   RoundKey.Word(parent, text, desk) / Chip(..., z, cell) / Text(..., props, px) / TextW(text, px): the same pieces at a PC's
--       cell and text size (desk = RoundKey.Desk()); without the last argument they are the phones', unchanged
--
-- NEVER under a UIScale: a cell is 2 screen px (Cell px on a PC). A key's blocks are built once; a state only recolours them.
-- Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local TouchPad = require(script.Parent:WaitForChild("TouchPad"))
local SIGN = Theme.Sign

local RoundKey = {}
local CELL = 2 -- screen px of a cell: the grain of the kit's 18 px icons
RoundKey.SEE = 0.42 -- how see-through a resting face is

local LOOKS = {
	ready = { Face = SIGN.Navy, See = RoundKey.SEE, Ring = SIGN.Wood, Icon = 0 },
	press = { Face = SIGN.Navy, See = 0.2, Ring = SIGN.Wood, Icon = 0 },
	wait = { Face = SIGN.Navy, See = 0.3, Ring = SIGN.NavyLip, Icon = 0.72, View = 0.45 },
	want = { See = 0, Ring = SIGN.Wood, Ink = SIGN.Text, Icon = 0 }, -- (face and lip: the role's colour)
	ko = { Face = SIGN.Navy, See = 0.3, Ring = SIGN.Wood, Lip = SIGN.WellEdge, Icon = 0.72, View = 0.6, Grey = true },
	on = { Face = SIGN.Gold, See = 0, Ring = SIGN.Wood, Lip = SIGN.GoldLip, Ink = SIGN.Text, Icon = 0 },
	alert = { Face = SIGN.RedLip, See = 0, Ring = SIGN.Wood, Ink = SIGN.Gold, Icon = 0 }, -- (hc-pc: an enemy's dot that is about to strike; its lip stays its role's)
	off = { Face = SIGN.Navy, See = 0.7, Ring = SIGN.WellEdge, Lip = SIGN.WellEdge, Ink = SIGN.TextMuted, Icon = 0.4, Grey = true },
}

local function block(parent, name, r, color, see, z, cell)
	cell = cell or CELL
	return Util.Create("Frame", {
		Name = name,
		BackgroundColor3 = color,
		BackgroundTransparency = see or 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(r[1] * cell, r[2] * cell),
		Size = UDim2.fromOffset(r[3] * cell, r[4] * cell),
		ZIndex = z,
		Parent = parent,
	})
end

-- equal runs of cells under each other are one block. classAt(i, j) -> a class or nil
local function merge(n, classAt)
	local out, open = {}, {}
	for j = 0, n - 1 do
		local now, i = {}, 0
		while i < n do
			local k = classAt(i, j)
			local a = i
			repeat
				i = i + 1
			until i >= n or classAt(i, j) ~= k
			if k ~= nil then
				local id = a .. ":" .. i .. ":" .. tostring(k)
				local r = open[id]
				if r then
					r[4] = r[4] + 1
				else
					r = { a, j, i - a, 1, k }
					out[#out + 1] = r
				end
				now[id] = r
			end
		end
		open = now
	end
	return out
end

local cells = {}
function RoundKey.Cells(d)
	if cells[d] then
		return cells[d]
	end
	local n = math.floor(d / CELL)
	local c = n / 2
	local r2 = (c - 0.08) * (c - 0.08)
	local function inside(i, j)
		local x, y = i + 0.5 - c, j + 0.5 - c
		return x * x + y * y <= r2
	end
	local function edge(i, j)
		return inside(i, j) and not (inside(i - 1, j) and inside(i + 1, j) and inside(i, j - 1) and inside(i, j + 1))
	end
	local function lip(i, j)
		return inside(i, j) and not edge(i, j) and j > c + n * 0.2 and (edge(i - 1, j) or edge(i + 1, j) or edge(i, j + 1))
	end
	local set = {}
	set.Ring = merge(n, function(i, j)
		if not edge(i, j) then
			return nil
		end
		local a = math.atan2(i + 0.5 - c, -(j + 0.5 - c)) -- 0 at the top, clockwise
		return math.floor((a < 0 and a + 2 * math.pi or a) / (math.pi / 4)) % 8
	end)
	set.Lip = merge(n, function(i, j)
		return lip(i, j) or nil
	end)
	-- the face runs on under the solid edge and lip, so that a few wide blocks fill it
	set.Face = {}
	local cur = nil
	for j = 0, n - 1 do
		local need, room = nil, nil
		for i = 0, n - 1 do
			if inside(i, j) then
				room = room or { i, i }
				room[2] = i
				if not edge(i, j) and not lip(i, j) then
					need = need or { i, i }
					need[2] = i
				end
			end
		end
		if need then
			local a, b = nil, nil
			if cur then
				a, b = { math.max(cur.lo[1], room[1]), math.min(cur.lo[2], need[1]) }, { math.max(cur.hi[1], need[2]), math.min(cur.hi[2], room[2]) }
			end
			if cur and a[1] <= a[2] and b[1] <= b[2] then
				cur.lo, cur.hi, cur.rows = a, b, cur.rows + 1
			else
				cur = { y = j, rows = 1, lo = { room[1], need[1] }, hi = { need[2], room[2] } }
				set.Face[#set.Face + 1] = cur
			end
		end
	end
	for i, f in ipairs(set.Face) do
		set.Face[i] = { f.lo[2], f.y, f.hi[1] - f.lo[2] + 1, f.rows }
	end
	cells[d] = set
	return set
end

local function viewportY()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize.Y or 1080
end

function RoundKey.TextPx()
	return viewportY() >= 1000 and 16 or 14.4
end

-- (hc-pc) a PC screen's whole-pixel step: a design px u of a 720 px tall screen is u * S screen px
function RoundKey.Desk(h)
	h = h or viewportY()
	local s = h < 900 and 1 or (h < 1260 and 1.5 or (h < 1980 and 2 or 3))
	return { S = s, Cell = CELL * s, Text = s == 1 and 14.4 or 12 * s }
end

-- a text of these keys: stone words in a navy outline of whole px (they stand on a see-through strip over the world)
function RoundKey.Text(parent, name, text, props, px)
	px = px or RoundKey.TextPx()
	local l = Theme.Label(text, "Heading", { Size = px, Color = SIGN.Stone, Props = props })
	l.Name = name
	l.TextWrapped = false
	Util.Create("UIStroke", { Name = "Outline", Color = SIGN.NavyLip, Thickness = 1, LineJoinMode = Enum.LineJoinMode.Miter, Parent = l })
	RoundKey.SizeText(l, px)
	l.Parent = parent
	return l
end

-- the text at `px`, its outline in whole px
function RoundKey.SizeText(label, px)
	label.TextSize = px
	label.Outline.Thickness = px >= 16 and 2 or 1
end

function RoundKey.TextW(text, px)
	local ok, v = pcall(Theme.Measure, tostring(text), "Heading", px or RoundKey.TextPx(), 4096)
	return (ok and v) and math.ceil(v.X) + 4 or math.ceil(#tostring(text) * 9 * (px or 14.4) / 14.4)
end

-- a see-through navy strip, its four corners cut one cell
function RoundKey.Chip(parent, name, x, y, w, h, z, cell)
	local CELL = cell or CELL -- (hc-pc: a PC's cell)
	local f = Util.Create("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 2, Parent = parent })
	f:SetAttribute("Chip", true)
	for i, p in ipairs({ { 0, CELL }, { 1, -2 * CELL }, { 0, CELL } }) do
		Util.Create("Frame", {
			Name = "Px" .. i,
			BackgroundColor3 = SIGN.Navy,
			BackgroundTransparency = RoundKey.SEE,
			BorderSizePixel = 0,
			Position = UDim2.new(0, i == 2 and 0 or CELL, i == 3 and 1 or 0, i == 1 and 0 or (i == 2 and CELL or -CELL)),
			Size = UDim2.new(1, i == 2 and 0 or -2 * CELL, p[1], p[2]),
			ZIndex = z or 2,
			Parent = f,
		})
	end
	return f
end

function RoundKey.Word(parent, text, desk)
	local w, h, cell, px = RoundKey.TextW(text) + 10, 20, nil, nil
	if desk then -- (hc-pc: 20 u high, the text + 10 u wide, an even number of px)
		cell, px = desk.Cell, desk.Text
		w, h = 2 * math.ceil((RoundKey.TextW(text, px) + 10 * desk.S) / 2), 20 * desk.S
	end
	local f = RoundKey.Chip(parent, "Word", 0, 0, w, h, 3, cell)
	RoundKey.Text(f, "Text", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4 }, px)
	return { Root = f, W = w, H = h }
end

local Key = {}
Key.__index = Key

-- the energy: the face once more in see-through gold behind an edge that rises in whole cells
local function meter(key, share)
	local m = key.MeterFrame
	if not m then
		if not share then
			return
		end
		m = Util.Create("Frame", { Name = "Meter", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3, Parent = key.Disc })
		key.MeterFrame = m
		key.MeterIn = Util.Create("Frame", { Name = "In", BackgroundTransparency = 1, Size = UDim2.fromOffset(key.D, key.D), ZIndex = 3, Parent = m })
		for _, r in ipairs(RoundKey.Cells(key.N * CELL).Face) do
			block(key.MeterIn, "Px", r, SIGN.Gold, 0.25, 3, key.Cell)
		end
	end
	local rows = math.floor((share or 0) * (key.N - 2) + 1e-6)
	m.Visible = rows > 0
	local top = key.D - key.Cell - rows * key.Cell
	m.Position, m.Size = UDim2.fromOffset(0, top), UDim2.fromOffset(key.D, rows * key.Cell)
	key.MeterIn.Position = UDim2.fromOffset(0, -top)
	key.Root:SetAttribute("Meter", rows * key.Cell)
end

-- the small tag of a face key: two arrows, "hold me to swap" (grey while no swap can be made)
local function swapMark(key, kind)
	local m = key.MarkFrame
	if not m then
		if not kind then
			return
		end
		m = Util.Create("Frame", { Name = "Mark", BackgroundColor3 = SIGN.Wood, BorderSizePixel = 0, Position = UDim2.fromOffset(key.D - 10, key.D - 11), Size = UDim2.fromOffset(15, 13), ZIndex = 7, Parent = key.Disc })
		key.MarkFrame = m
		key.MarkFace = Util.Create("Frame", { Name = "Face", BorderSizePixel = 0, Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(13, 11), ZIndex = 7, Parent = m })
		key.MarkIcon = PixelIcon.New(m, "swap", 9, SIGN.Stone)
		key.MarkIcon.Position = UDim2.fromOffset(3, 2)
		key.MarkIcon.ZIndex = 8
		for _, c in ipairs(key.MarkIcon:GetChildren()) do
			c.ZIndex = 8
		end
	end
	m.Visible = kind ~= nil
	local off = kind == "swapOff"
	m.BackgroundColor3 = off and SIGN.NavyLip or SIGN.Wood
	key.MarkFace.BackgroundColor3 = SIGN.Navy
	PixelIcon.Tint(key.MarkIcon, off and SIGN.TextMuted or SIGN.Stone)
end

local function count(key, text)
	local l = key.CountLabel
	if not l then
		if not text then
			return
		end
		local k = key.Cell / CELL
		l = RoundKey.Text(key.Disc, "Count", "", { Position = UDim2.fromOffset(key.D / 2 - 20 * k, key.D / 2 - 10 * k), Size = UDim2.fromOffset(40 * k, 20 * k),
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 }, key.TextPx)
		key.CountLabel = l
	end
	l.Visible = text ~= nil
	if text then
		l.Text = text
		RoundKey.SizeText(l, key.TextPx or RoundKey.TextPx())
	end
end

-- the kit's one badge (owner decision 48): a gold block in a wood edge with a small brown pixel mark
local function badge(key, kind)
	local b = key.Badges[kind]
	if not b then
		-- (hc-pc) a PC's bigger cells: the block 16 u, its edge 1 px (2 from a 4 px cell), the mark 9 px on the phones and 18 px
		-- (36 from a 6 px cell) on a PC, all whole px
		local k = key.Cell / CELL
		local size, e, markPx = 16 * k, key.Cell >= 4 and key.Cell / 2 or 1, k >= 3 and 36 or (k > 1 and 18 or 9)
		local out = math.floor(math.min(key.D / 2 - 3 * k, key.Tap / 2 - 8 * k)) -- (on the disc's upper right edge, inside the tap square)
		b = Util.Create("Frame", {
			Name = kind == "pay" and "PayChip" or "Badge",
			BackgroundColor3 = SIGN.Wood,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, out, 0.5, -out),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 7,
			Parent = key.Root,
		})
		Util.Create("Frame", { Name = "Face", BackgroundColor3 = SIGN.Gold, BorderSizePixel = 0, Position = UDim2.fromOffset(e, e), Size = UDim2.fromOffset(size - 2 * e, size - 2 * e), ZIndex = 7, Parent = b })
		local mark = PixelIcon.New(b, kind == "pay" and "arrowup" or "bang", markPx, SIGN.Text)
		if mark then
			mark.Name = "Mark"
			mark.Position = UDim2.fromOffset(math.ceil((size - markPx) / 2), math.ceil((size - markPx) / 2))
			mark.ZIndex = 8
			for _, c in ipairs(mark:GetChildren()) do
				c.ZIndex = 8
			end
		end
		key.Badges[kind] = b
	end
	return b
end

function Key:HaloColor(color)
	for _, f in ipairs(self.HaloCells or {}) do
		f.BackgroundColor3 = color
	end
end

function Key:Paint()
	local st = self.State
	local name = st.Look or "ready"
	if self.Down and name == "ready" then
		name = "press"
	end
	local lit = st.Lit
	local energy = (st.Meter and name ~= "want") and math.floor(st.Meter * (self.N - 2) + 1e-6) or nil
	local id = table.concat({ name, tostring(lit), tostring(st.LitColor), tostring(energy), tostring(st.Count), tostring(st.Mark), tostring(st.Badge), tostring(st.Halo == true),
		tostring(self.Down == true), tostring(self.Red == true), self.IconName or "" }, "|")
	if id == self.Drawn then
		return
	end
	self.Drawn = id
	local look = LOOKS[name] or LOOKS.ready
	local face, see = look.Face or self.Role, look.See
	if self.View and (name == "ready" or name == "press") then
		face, see = SIGN.PetWell, 0.1 -- (a pet reads on the kit's light well)
	end
	local lip = look.Lip or (name == "want" and Theme.SignLipOf(self.Role)) or self.Role
	for _, f in ipairs(self.Face) do
		f.BackgroundColor3, f.BackgroundTransparency = face, see
	end
	for _, f in ipairs(self.Lip) do
		f.BackgroundColor3 = lip
	end
	for _, r in ipairs(self.Ring) do
		r.F.BackgroundColor3 = self.Red and SIGN.Red or ((lit and r.Oct < lit) and (st.LitColor or SIGN.Gold) or look.Ring)
	end
	if self.View then
		self.View.ImageTransparency = look.View or 0
		self.View.ImageColor3 = look.Grey and Color3.fromRGB(120, 124, 140) or Color3.new(1, 1, 1)
		self.View.Position = UDim2.fromOffset(2 * self.Cell, 2 * self.Cell + (self.Down and self.Cell or 0))
		self.View.Visible = not (self.CountAlone and st.Count ~= nil)
	end
	meter(self, energy and energy / (self.N - 2))
	count(self, st.Count)
	swapMark(self, st.Mark)
	if self.Icon then
		if self.Own then
			PixelIcon.Grey(self.Icon, look.Grey == true)
		else
			PixelIcon.Tint(self.Icon, look.Ink or SIGN.Stone)
		end
		for _, c in ipairs(self.Icon:GetChildren()) do
			c.BackgroundTransparency = look.Icon
		end
		self.Icon.Position = UDim2.fromOffset(self.IconAt, self.IconAt + (self.Down and self.Cell or 0))
		self.Icon.Visible = not (self.CountAlone and st.Count ~= nil) -- (hc-pc: nothing behind a number)
	end
	for kind, b in pairs(self.Badges) do
		b.Visible = kind == st.Badge
	end
	if st.Badge then
		badge(self, st.Badge).Visible = true
	end
	if st.Halo and not self.HaloCells then
		self.HaloFrame = Util.Create("Frame", { Name = "Halo", BackgroundTransparency = 1, Position = UDim2.fromOffset(-2 * self.Cell, -2 * self.Cell), Size = UDim2.fromOffset(self.D + 4 * self.Cell, self.D + 4 * self.Cell), ZIndex = 1, Parent = self.Disc })
		self.HaloCells = {}
		for _, r in ipairs(RoundKey.Cells((self.N + 4) * CELL).Ring) do
			self.HaloCells[#self.HaloCells + 1] = block(self.HaloFrame, "Px", r, self.HaloTint, 0, 1, self.Cell)
		end
	end
	if self.HaloFrame then
		self.HaloFrame.Visible = st.Halo == true
	end
	self.Root:SetAttribute("Look", st.Look or "ready")
	self.Root:SetAttribute("Lit", lit)
end

-- a finger that was taken away unheard (its key hidden under it) presses nothing any more
local function lifted(input)
	local ok, s = pcall(function()
		return input.UserInputState
	end)
	return ok and (s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel)
end

function Key:Set(state)
	self.State = state
	for input in pairs(self.Fingers) do
		if lifted(input) then
			self:Finger(input, false)
		end
	end
	self:Paint()
end

function Key:Finger(input, on)
	self.Fingers[input] = on or nil
	local down = next(self.Fingers) ~= nil
	if self.Down ~= down then
		self.Down = down
		TouchPad.Hold(self.Root, down and input) -- (no key moves under a finger)
		self:Paint()
	end
end

function Key:SetIcon(name)
	if name == self.IconName then
		return
	end
	self.Icons = self.Icons or {}
	if self.Icon then
		self.Icon.Visible = false
	end
	self.IconName, self.Icon = name, self.Icons[name]
	if name and not self.Icon then
		local px = self.IconPx
		local icon = PixelIcon.New(self.Disc, name, px, self.Own and PixelIcon.Own or SIGN.Stone, self.Own and SIGN.Stone or nil)
		if icon then
			icon.ZIndex = 5
			for _, c in ipairs(icon:GetChildren()) do
				c.ZIndex = 5
			end
			self.Icon, self.Icons[name], self.IconAt = icon, icon, math.floor((self.D - px) / 2)
		end
	end
	if self.Icon then
		self.Icon.Visible = true
	end
	self:Paint()
end

function Key:Place(cx, cy)
	self.Root.Position = UDim2.fromOffset(cx - self.Tap / 2, cy - self.Tap / 2)
end

function Key:Deny()
	local mine = {}
	self.Denied = mine
	self.Red = true
	self:Paint()
	task.spawn(function()
		for _, dx in ipairs({ 2, -2, 2, -2, 0 }) do
			if self.Denied ~= mine then
				return
			end
			self:Shift(dx * self.Cell / CELL)
			task.wait(0.05)
		end
		if self.Denied == mine then
			self.Red = nil
			self:Paint()
		end
	end)
end

function Key:Destroy()
	self.Denied = nil
	TouchPad.Hold(self.Root, false)
	self.Root:Destroy()
end

function Key:Shift(dx)
	self.Disc.Position = UDim2.fromOffset((self.Tap - self.D) / 2 + dx, (self.Tap - self.D) / 2)
end

function RoundKey.New(parent, o)
	local d, tap = o.D, o.Tap
	local cell = o.Cell or CELL -- (hc-pc) a PC's cell: 3, 4 or 6 screen px
	local root = Util.Create("TextButton", {
		Name = o.Name or "RoundKey",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(tap, tap),
		ZIndex = 2,
	})
	root:SetAttribute("Round", true)
	local disc = Util.Create("Frame", { Name = "Disc", BackgroundTransparency = 1, Size = UDim2.fromOffset(d, d), ZIndex = 2, Parent = root })
	disc:SetAttribute("D", d)
	local key = setmetatable({ Root = root, Disc = disc, D = d, Tap = tap, Role = o.Role or SIGN.StoneLip, Own = o.Own == true, IconPx = o.IconPx or 18, HaloTint = o.HaloColor or SIGN.Gold,
		Cell = cell, N = math.floor(d / cell + 0.5), TextPx = o.TextPx, CountAlone = o.CountAlone == true, Face = {}, Lip = {}, Ring = {}, Badges = {}, State = {}, Fingers = {} }, Key)
	local set = RoundKey.Cells(key.N * CELL)
	for _, r in ipairs(set.Face) do
		key.Face[#key.Face + 1] = block(disc, "Px", r, SIGN.Navy, RoundKey.SEE, 2, cell)
	end
	for _, r in ipairs(set.Lip) do
		key.Lip[#key.Lip + 1] = block(disc, "PxLip", r, key.Role, 0, 4, cell)
	end
	for _, r in ipairs(set.Ring) do
		key.Ring[#key.Ring + 1] = { F = block(disc, "PxRing", r, SIGN.Wood, 0, 4, cell), Oct = r[5] }
	end
	if o.View then
		key.View = Util.Create("ViewportFrame", { Name = "View", BackgroundTransparency = 1, Position = UDim2.fromOffset(2 * cell, 2 * cell), Size = UDim2.fromOffset(d - 4 * cell, d - 4 * cell), ZIndex = 3,
			Ambient = Color3.fromRGB(200, 205, 220), LightColor = Color3.fromRGB(255, 250, 235), Parent = disc })
	end
	key:SetIcon(o.Icon)
	key:Shift(0)
	key:Paint()
	local function pointer(input)
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	root.InputBegan:Connect(function(input)
		if pointer(input) and input.UserInputState ~= Enum.UserInputState.Change then
			key:Finger(input, true)
			if o.OnDown then
				o.OnDown(input)
			end
		end
	end)
	root.InputEnded:Connect(function(input)
		if pointer(input) then
			if not key.Fingers[input] then
				key.Fingers = {} -- (the mouse's end can be another object than its start)
			end
			key:Finger(input, false)
			if o.OnUp then
				o.OnUp(input)
			end
		end
	end)
	root.Parent = parent
	return key
end

return RoundKey
