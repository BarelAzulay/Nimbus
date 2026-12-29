-- RoundKey (client UI, hc-hud3, owner decision 89): one small round pixel key. The touch menu keys and the Gift key are made
-- here (the fight keys, DASH and RUN come to it next).
--
--   RoundKey.New(parent, { Name, D, Tap, Role, Icon, IconPx, Own }) -> key
--       D    the drawn disc, Tap the square that takes the finger (screen px, both even; Tap >= 44)
--       Role the colour of the key's lip; Icon a PixelIcon name in stone, Own = true: in its own colours in a stone keyline
--   key.Root  the TextButton (the tap square, invisible, attribute Round = true): place it with Position
--   key.Disc  the drawn disc in its middle (attribute D)
--   key:Set({ Look, Lit, LitColor, Badge, Halo })   what it shows; the same state again writes nothing
--       Look  "ready" | "on" (solid gold: its window is open, or the tutorial points at it) | "off" (faint, cannot be used)
--       Lit   0..8: so many eighths of the edge in LitColor (gold), clockwise from the top; nil: the plain wood edge
--       Badge "bang" (the kit's gold "!" block: something waits) | "pay" (the same block with the up arrow); Halo: a gold
--             ring round the disc (key:HaloColor(c) for its slow steps)
--   key:Shift(dx)   the drawn disc dx px aside (a shake)
--   RoundKey.Word(parent, text) -> { Root, Label, W, H }   a word on a see-through strip (the first visits' names)
--   RoundKey.Chip(parent, name, x, y, w, h, z) -> Frame (attribute Chip): that strip; it follows its Size
--   RoundKey.Text(parent, name, text, props) -> TextLabel, RoundKey.TextW(text) -> its width: stone words in a navy outline
--   RoundKey.TextPx() -> the smallest text of a phone screen (14.4; 16 on a screen 1000 px tall or more)
--   RoundKey.Cells(D) -> { Ring, Face, Lip }   the disc's blocks { x, y, w, h[, octant] } in cells of 2 px
--
-- NEVER under a UIScale: a cell is 2 screen px. A key's blocks are built once; a state only recolours them.
-- Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local SIGN = Theme.Sign

local RoundKey = {}
local CELL = 2 -- screen px of a cell: the grain of the kit's 18 px icons
RoundKey.SEE = 0.42 -- how see-through a resting face is

local LOOKS = {
	ready = { Face = SIGN.Navy, See = RoundKey.SEE, Ring = SIGN.Wood, Icon = 0 },
	press = { Face = SIGN.Navy, See = 0.2, Ring = SIGN.Wood, Icon = 0 },
	on = { Face = SIGN.Gold, See = 0, Ring = SIGN.Wood, Lip = SIGN.GoldLip, Ink = SIGN.Text, Icon = 0 },
	off = { Face = SIGN.Navy, See = 0.7, Ring = SIGN.WellEdge, Lip = SIGN.WellEdge, Ink = SIGN.TextMuted, Icon = 0.4, Grey = true },
}

local function block(parent, name, r, color, see, z)
	return Util.Create("Frame", {
		Name = name,
		BackgroundColor3 = color,
		BackgroundTransparency = see or 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(r[1] * CELL, r[2] * CELL),
		Size = UDim2.fromOffset(r[3] * CELL, r[4] * CELL),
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

-- a text of these keys: stone words in a navy outline of whole px (they stand on a see-through strip over the world)
function RoundKey.Text(parent, name, text, props)
	local l = Theme.Label(text, "Heading", { Size = RoundKey.TextPx(), Color = SIGN.Stone, Props = props })
	l.Name = name
	l.TextWrapped = false
	Util.Create("UIStroke", { Name = "Outline", Color = SIGN.NavyLip, Thickness = 1, LineJoinMode = Enum.LineJoinMode.Miter, Parent = l })
	RoundKey.SizeText(l, RoundKey.TextPx())
	l.Parent = parent
	return l
end

-- the text at `px`, its outline in whole px
function RoundKey.SizeText(label, px)
	label.TextSize = px
	label.Outline.Thickness = px >= 16 and 2 or 1
end

function RoundKey.TextW(text)
	local ok, v = pcall(Theme.Measure, tostring(text), "Heading", RoundKey.TextPx(), 4096)
	return (ok and v) and math.ceil(v.X) + 4 or #tostring(text) * 9
end

-- a see-through navy strip, its four corners cut one cell
function RoundKey.Chip(parent, name, x, y, w, h, z)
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

function RoundKey.Word(parent, text)
	local w, h = RoundKey.TextW(text) + 10, 20
	local f = RoundKey.Chip(parent, "Word", 0, 0, w, h, 3)
	RoundKey.Text(f, "Text", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4 })
	return { Root = f, W = w, H = h }
end

local Key = {}
Key.__index = Key

-- the kit's one badge (owner decision 48): a gold block in a wood edge with a small brown pixel mark
local function badge(key, kind)
	local b = key.Badges[kind]
	if not b then
		local out = math.min(key.D / 2 - 3, key.Tap / 2 - 8) -- (on the disc's upper right edge, inside the tap square)
		b = Util.Create("Frame", {
			Name = kind == "pay" and "PayChip" or "Badge",
			BackgroundColor3 = SIGN.Wood,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, out, 0.5, -out),
			Size = UDim2.fromOffset(16, 16),
			ZIndex = 7,
			Parent = key.Root,
		})
		Util.Create("Frame", { Name = "Face", BackgroundColor3 = SIGN.Gold, BorderSizePixel = 0, Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(14, 14), ZIndex = 7, Parent = b })
		local mark = PixelIcon.New(b, kind == "pay" and "arrowup" or "bang", 9, SIGN.Text)
		if mark then
			mark.Name = "Mark"
			mark.Position = UDim2.fromOffset(4, 4)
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
	local id = table.concat({ name, tostring(lit), tostring(st.LitColor), tostring(st.Badge), tostring(st.Halo == true), tostring(self.Down == true) }, "|")
	if id == self.Drawn then
		return
	end
	self.Drawn = id
	local look = LOOKS[name] or LOOKS.ready
	for _, f in ipairs(self.Face) do
		f.BackgroundColor3, f.BackgroundTransparency = look.Face, look.See
	end
	for _, f in ipairs(self.Lip) do
		f.BackgroundColor3 = look.Lip or self.Role
	end
	for _, r in ipairs(self.Ring) do
		r.F.BackgroundColor3 = (lit and r.Oct < lit) and (st.LitColor or SIGN.Gold) or look.Ring
	end
	if self.Icon then
		if self.Own then
			PixelIcon.Grey(self.Icon, look.Grey == true)
		else
			PixelIcon.Tint(self.Icon, look.Ink or SIGN.Stone)
		end
		for _, c in ipairs(self.Icon:GetChildren()) do
			c.BackgroundTransparency = look.Icon
		end
		self.Icon.Position = UDim2.fromOffset(self.IconAt, self.IconAt + (self.Down and CELL or 0))
	end
	for kind, b in pairs(self.Badges) do
		b.Visible = kind == st.Badge
	end
	if st.Badge then
		badge(self, st.Badge).Visible = true
	end
	if st.Halo and not self.HaloCells then
		self.HaloFrame = Util.Create("Frame", { Name = "Halo", BackgroundTransparency = 1, Position = UDim2.fromOffset(-4, -4), Size = UDim2.fromOffset(self.D + 8, self.D + 8), ZIndex = 1, Parent = self.Disc })
		self.HaloCells = {}
		for _, r in ipairs(RoundKey.Cells(self.D + 8).Ring) do
			self.HaloCells[#self.HaloCells + 1] = block(self.HaloFrame, "Px", r, SIGN.Gold, 0, 1)
		end
	end
	if self.HaloFrame then
		self.HaloFrame.Visible = st.Halo == true
	end
	self.Root:SetAttribute("Look", st.Look or "ready")
	self.Root:SetAttribute("Lit", lit)
end

function Key:Set(state)
	self.State = state
	self:Paint()
end

function Key:Shift(dx)
	self.Disc.Position = UDim2.fromOffset((self.Tap - self.D) / 2 + dx, (self.Tap - self.D) / 2)
end

function RoundKey.New(parent, o)
	local d, tap = o.D, o.Tap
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
	local key = setmetatable({ Root = root, Disc = disc, D = d, Tap = tap, Role = o.Role or SIGN.StoneLip, Own = o.Own == true, Face = {}, Lip = {}, Ring = {}, Badges = {}, State = {} }, Key)
	local set = RoundKey.Cells(d)
	for _, r in ipairs(set.Face) do
		key.Face[#key.Face + 1] = block(disc, "Px", r, SIGN.Navy, RoundKey.SEE, 2)
	end
	for _, r in ipairs(set.Lip) do
		key.Lip[#key.Lip + 1] = block(disc, "PxLip", r, key.Role, 0, 3)
	end
	for _, r in ipairs(set.Ring) do
		key.Ring[#key.Ring + 1] = { F = block(disc, "PxRing", r, SIGN.Wood, 0, 3), Oct = r[5] }
	end
	if o.Icon then
		local px = o.IconPx or 18
		local icon = PixelIcon.New(disc, o.Icon, px, key.Own and PixelIcon.Own or SIGN.Stone, key.Own and SIGN.Stone or nil)
		if icon then
			icon.ZIndex = 4
			for _, c in ipairs(icon:GetChildren()) do
				c.ZIndex = 4
			end
			key.Icon, key.IconAt = icon, math.floor((d - px) / 2)
		end
	end
	key:Shift(0)
	key:Paint()
	local function press(on)
		if key.Down ~= on then
			key.Down = on
			key:Paint()
		end
	end
	root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(true)
		end
	end)
	root.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(false)
		end
	end)
	root.Parent = parent
	return key
end

return RoundKey
