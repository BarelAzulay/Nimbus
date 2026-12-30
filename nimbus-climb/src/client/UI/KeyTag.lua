-- KeyTag (client UI, hc-pc, owner decisions 91 and 92): the small keycap on a round key of a PC. It says which key to press
-- ("Q", "1", "Shift", a gamepad's "RB"). The one PC-only part of the round keys; a touch screen has none.
--
--   KeyTag.New(key, { Text, Desk, Over, Swap }) -> tag
--       key   a RoundKey built with Cell = Desk.Cell. The tag is a child of key.Root: it moves, hides and dies with its key
--       Desk  RoundKey.Desk(): the screen's whole-pixel step (S, Cell, Text)
--       Text  one letter or digit (a cap 20 u wide), "Shift" (44 u), any other short name (as wide as its text needs)
--       Over  true: the cap stands centred over the key (a word); else on the key's upper left shoulder
--       Swap  "on" | "off": a helper's cap, 40 u wide (wider for a gamepad's two letters): its digit, then the two swap arrows ("hold = swap"); off = the arrows faded
--   tag.Root   Frame (attributes KeyTag = true, Text, Swap); tag.Label the letter; tag.W, tag.H px
--       Icon  a PixelIcon name in place of the letter (a gamepad's D-pad arrow): 9 px at a 2 px cell, 18 px at 3 and 4, 27 at 6
--   tag:Set({ Text, Swap, Icon })   another name (a gamepad's button) / the swap arrows on or faded; the same again writes nothing
--   tag:Show(on) ; tag:Destroy()
--   KeyTag.In(du) -> u        how far the cap's corner reaches into the box of a key du u wide (8 / 10 / 10 / 12 for 32 / 36 / 40 / 48)
--   KeyTag.Box(du, desk, o) -> x, y, w, h   the cap's box in px from the DISC's left top, without building it (layouts, checks)
--
-- The look: 20 u high, a solid navy face in a wood edge of one cell, the four corner cells cut, the letter in stone without
-- an outline at the screen's text size (14.4 / 18 / 24 px). It never changes with the key's state.
-- Tucked in: the cap's lower right corner lies ON the disc (over its wood edge and one cell of its face), so that the cap's
-- edge runs into the key's edge and the two read as one piece; it stays off the icon's ink. A wide cap (Over, Swap) stands
-- 16 u over the key's top, so it covers the edge's top two cells only.
-- NEVER under a UIScale (as RoundKey). Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local RoundKey = require(script.Parent:WaitForChild("RoundKey"))
local SIGN = Theme.Sign

local KeyTag = {}
KeyTag.H = 20 -- u
KeyTag.W = 20 -- u, one letter or digit
KeyTag.W_SHIFT = 44
KeyTag.W_SWAP = 40
KeyTag.LIFT = 16 -- u a wide cap's top stands over the key's top
KeyTag.OFF_SEE = 0.65 -- the swap arrows while no swap can be made
-- the two swap arrows in cells { x, y, w }: 8 wide, 7 high, an empty row between them (at a 2 px cell the mock's, which
-- shared a row, ran together)
KeyTag.SWAP = { { 5, 0, 1 }, { 5, 1, 2 }, { 0, 2, 8 }, { 0, 4, 8 }, { 1, 5, 2 }, { 2, 6, 1 } }

function KeyTag.In(du)
	return 2 * math.floor((0.146 * du + 5) / 2 + 1e-6)
end

-- the room of the name on a helper's cap: 20 u, more for a gamepad's two letters
local function nameW(text, desk)
	if #text <= 1 then
		return KeyTag.W * desk.S
	end
	local step = 2 * desk.Cell
	return math.max(KeyTag.W * desk.S, math.ceil((RoundKey.TextW(text, desk.Text) + 2 * desk.S) / step) * step)
end

local function widthOf(text, desk, swap)
	if swap then
		return nameW(text, desk) + (KeyTag.W_SWAP - KeyTag.W) * desk.S
	elseif #text <= 1 then
		return KeyTag.W * desk.S
	elseif text == "Shift" then
		return KeyTag.W_SHIFT * desk.S
	end
	local step = 2 * desk.Cell
	return math.max(KeyTag.W * desk.S, math.ceil((RoundKey.TextW(text, desk.Text) + 6 * desk.S) / step) * step)
end

-- o: Text, Over, Swap
function KeyTag.Box(du, desk, o)
	local s = desk.S
	local w, h = widthOf(tostring(o.Text or ""), desk, o.Swap), KeyTag.H * s
	local shoulder = (KeyTag.In(du) - KeyTag.W) * s
	if o.Over then
		return (du * s - w) / 2, -KeyTag.LIFT * s, w, h
	elseif o.Swap then
		return shoulder, -KeyTag.LIFT * s, w, h
	end
	return shoulder, shoulder, w, h
end

local Tag = {}
Tag.__index = Tag

local function frame(parent, name, x, y, w, h, color, z)
	return Util.Create("Frame", { Name = name, BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z, Parent = parent })
end

function Tag:Build()
	local desk, key = self.Desk, self.Key
	local c, s = desk.Cell, desk.S
	local text = self.Text
	local x, y, w, h = KeyTag.Box(key.N * 2, desk, { Text = self.Icon and "" or text, Over = self.Over, Swap = self.Swap })
	local off = (key.Tap - key.D) / 2
	local root = self.Root
	root:ClearAllChildren()
	root.Position, root.Size = UDim2.fromOffset(off + x, off + y), UDim2.fromOffset(w, h)
	self.W, self.H = w, h
	frame(root, "EdgeTop", c, 0, w - 2 * c, c, SIGN.Wood, 8)
	frame(root, "EdgeMid", 0, c, w, h - 2 * c, SIGN.Wood, 8)
	frame(root, "EdgeFoot", c, h - c, w - 2 * c, c, SIGN.Wood, 8)
	frame(root, "Face", c, c, w - 2 * c, h - 2 * c, SIGN.Navy, 9)
	local l = Theme.Label(text, "Heading", { Size = desk.Text, Color = SIGN.Stone })
	l.Name = "Letter"
	l.TextSize = desk.Text
	l.TextWrapped = false
	l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
	l.Position, l.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(self.Swap and nameW(self.Icon and "" or text, desk) or w, h)
	l.ZIndex = 10
	l.Visible = self.Icon == nil
	l.Parent = root
	self.Label = l
	if self.Icon then
		local px = c >= 6 and 27 or (c >= 3 and 18 or 9)
		local lw = self.Swap and nameW("", desk) or w
		local icon = PixelIcon.New(root, self.Icon, px, SIGN.Stone)
		if icon then
			icon.Name = "Glyph"
			icon.Position = UDim2.fromOffset(math.ceil((lw - px) / 2), math.ceil((h - px) / 2))
			icon.ZIndex = 10
			for _, d in ipairs(icon:GetChildren()) do
				d.ZIndex = 10
			end
		end
	end
	self.Arrows = {}
	if self.Swap then
		local x0, y0 = nameW(self.Icon and "" or text, desk), c + math.floor(c / 2)
		for i, r in ipairs(KeyTag.SWAP) do
			self.Arrows[i] = frame(root, "Swap", x0 + r[1] * c, y0 + r[2] * c, r[3] * c, c, SIGN.Stone, 10)
		end
	end
	self.Built = text .. "|" .. tostring(self.Swap ~= nil) .. "|" .. tostring(self.Icon)
	root:SetAttribute("Text", text)
	root:SetAttribute("Icon", self.Icon)
end

function Tag:Paint()
	for _, a in ipairs(self.Arrows) do
		a.BackgroundTransparency = self.Swap == "off" and KeyTag.OFF_SEE or 0
	end
	self.Root:SetAttribute("Swap", self.Swap)
end

function Tag:Set(o)
	local text = o.Text ~= nil and tostring(o.Text) or self.Text
	local swap = self.Swap
	if o.Swap ~= nil then
		swap = o.Swap or nil -- (false: no arrows)
	end
	local icon = self.Icon
	if o.Icon ~= nil then
		icon = o.Icon or nil -- (false: the letter again)
	elseif o.Text ~= nil then
		icon = nil
	end
	if text == self.Text and swap == self.Swap and icon == self.Icon then
		return
	end
	self.Text, self.Swap, self.Icon = text, swap, icon
	if self.Built ~= text .. "|" .. tostring(swap ~= nil) .. "|" .. tostring(icon) then
		self:Build()
	end
	self:Paint()
end

function Tag:Show(on)
	self.Root.Visible = on == true
end

function Tag:Destroy()
	self.Root:Destroy()
end

function KeyTag.New(key, o)
	local root = Util.Create("Frame", { Name = "KeyTag", BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8, Parent = key.Root })
	root:SetAttribute("KeyTag", true)
	local tag = setmetatable({ Root = root, Key = key, Desk = o.Desk or RoundKey.Desk(), Over = o.Over == true, Text = tostring(o.Text or ""), Swap = o.Swap or nil, Icon = o.Icon or nil, Arrows = {} }, Tag)
	tag:Build()
	tag:Paint()
	return tag
end

return KeyTag
