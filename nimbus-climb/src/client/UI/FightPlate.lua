-- FightPlate (client UI, hc-hud3, owner decision 89 B "over the head"): what floats over a pet in a battle.
--
--   FightPlate.New(adornee, heightStuds, parent) -> plate       plate.Gui = its BillboardGui ("HpBar"; its foot stands on the
--                                                               point heightStuds over the adornee's centre)
--   plate:SetKind(kind, gold, foe)
--       "Mine"   the pet I fight with: a gold arrow, three hearts, ten blocks in a gold edge
--       "Arrow"  the arrow alone (hc-pc: no screen has a pet card any more, so nobody asks for it now)
--       "Thin"   every other pet: a thin bar, 48 x 8; gold = a gold edge (my helpers), foe = red instead of green
--   plate:SetHp(frac, now), plate:SetHearts(n, blink)     blink: the last lost heart white, the bar's edge red (a caller's steps)
--   plate:Tick(now)          ends the red flash of the blocks a hit took
--   plate:SetGhost(on)       a thin bar see-through; plate:SetShown(on); plate:SetAdornee(part, heightStuds); plate:Destroy()
--   Every setter returns true when it wrote something.
--   FightPlate.Blocks(parent, w, h, opts) -> bar          ten blocks in an edge (the foot line's too): bar.Root, bar:Paint(lit,
--                                                         low, edgeColor, lost)
--   FightPlate.Hearts(parent, px, step) -> hearts         hearts.Root ("Hearts"), hearts:Paint(n, blink)
--
-- Sizes are whole screen px, one step bigger on a tablet / small PC and on a big one (Tier). Parts are built when a kind first
-- needs them and only recoloured after. Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local SIGN = Theme.Sign

local FightPlate = {}
FightPlate.__index = FightPlate

FightPlate.LOW = 0.3 -- under this share the bar is red
FightPlate.GHOST = 0.45 -- how see-through a bar is that shows for a moment only
FightPlate.DISTANCE = 140 -- studs
FightPlate.FLASH = 0.4 -- seconds the lost blocks stay red

-- [screen height under 700, under 1000, above]: Cell a block and its gap, Gap, Edge, Pad (well beside the blocks), H, Lip of my
-- bar; Px a heart, Step from one to the next, Mark the arrow's pixel, Alone the arrow's where it stands alone; Thin { w, h, edge, lip }
local TIERS = {
	{ Cell = 7, Gap = 1, Edge = 2, Pad = 1, H = 12, Lip = 1, Px = 9, Step = 13, Mark = 1, Alone = 2, Thin = { 48, 8, 1, 1 } },
	{ Cell = 10, Gap = 1, Edge = 3, Pad = 2, H = 18, Lip = 2, Px = 18, Step = 26, Mark = 2, Alone = 2, Thin = { 72, 12, 1, 2 } },
	{ Cell = 14, Gap = 2, Edge = 4, Pad = 2, H = 24, Lip = 2, Px = 18, Step = 26, Mark = 2, Alone = 3, Thin = { 96, 16, 2, 2 } },
}

local function tier()
	local cam = workspace.CurrentCamera
	local y = cam and cam.ViewportSize.Y or 1080
	return y < 700 and 1 or (y < 1000 and 2 or 3)
end

local function block(parent, name, x, y, w, h, color, z)
	return Util.Create("Frame", { Name = name, BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z, Parent = parent })
end

local function clear(parent, name)
	return Util.Create("Frame", { Name = name, BackgroundTransparency = 1, Parent = parent })
end

----------------------------------------------------------------------
-- the parts of my own plate
----------------------------------------------------------------------
local Bar = {}
Bar.__index = Bar

-- opts: Edge (px), Pad, Gap, Lip, Dark (a navy line round the edge)
function FightPlate.Blocks(parent, w, h, o)
	local root = clear(parent, "Bar")
	root.Size = UDim2.fromOffset(w, h)
	if o.Dark then
		block(root, "Dark", -1, -1, w + 2, h + 2, SIGN.NavyLip, 1)
	end
	local self = setmetatable({ Root = root, B = {}, L = {} }, Bar)
	self.Edge = block(root, "Edge", 0, 0, w, h, SIGN.Gold, 2)
	block(root, "Well", o.Edge, o.Edge, w - 2 * o.Edge, h - 2 * o.Edge, SIGN.NavyLip, 3)
	local x0, inner, tall = o.Edge + o.Pad, w - 2 * o.Edge - 2 * o.Pad, h - 2 * o.Edge
	local cell = math.floor((inner + o.Gap) / 10)
	for i = 1, 10 do
		local bx = x0 + (i - 1) * cell
		self.B[i] = block(root, "Block" .. i, bx, o.Edge, cell - o.Gap, tall, SIGN.Grass, 4)
		self.L[i] = block(self.B[i], "Lip", 0, tall - o.Lip, cell - o.Gap, o.Lip, SIGN.GrassLip, 5)
	end
	return self
end

-- lit blocks (red ones where `low`), the ones up to `lost` in the flash of a hit
function Bar:Paint(lit, low, edge, lost)
	local id = lit .. "|" .. tostring(low) .. "|" .. tostring(edge) .. "|" .. tostring(lost)
	if id == self.Drawn then
		return false
	end
	self.Drawn = id
	self.Edge.BackgroundColor3 = edge
	for i = 1, 10 do
		local flash = lost ~= nil and i > lit and i <= lost
		self.B[i].Visible = i <= lit or flash
		-- (a red bar's lost blocks flash cream: red on red shows nothing)
		self.B[i].BackgroundColor3 = flash and (low and SIGN.Tile or SIGN.Red) or (low and SIGN.Red or SIGN.Grass)
		self.L[i].BackgroundColor3 = flash and (low and SIGN.StoneLip or SIGN.RedLip) or (low and SIGN.RedLip or SIGN.GrassLip)
	end
	return true
end

-- a pet that lives shows a block
function FightPlate.Lit(frac)
	return frac <= 0 and 0 or math.min(10, math.max(1, math.ceil(frac * 10 - 1e-6)))
end

local Hearts = {}
Hearts.__index = Hearts

function FightPlate.Hearts(parent, px, step)
	local self = setmetatable({ Root = clear(parent, "Hearts"), H = {} }, Hearts)
	self.Root.Size = UDim2.fromOffset(2 * step + px, px)
	for i = 1, 3 do
		local h = PixelIcon.New(self.Root, "heart", px, SIGN.Red, SIGN.NavyLip)
		h.Name = "Heart" .. i
		h.Position = UDim2.fromOffset((i - 1) * step, 0)
		self.H[i] = h
	end
	return self
end

function Hearts:Paint(n, blink)
	local id = n .. "|" .. tostring(blink)
	if id == self.Drawn then
		return false
	end
	self.Drawn = id
	for i, h in ipairs(self.H) do
		PixelIcon.Tint(h, i <= n and SIGN.Red or (blink and i == n + 1 and SIGN.Tile or SIGN.WellEdge))
	end
	return true
end

local function buildArrow(gui, c)
	local root = clear(gui, "Arrow")
	root.Size = UDim2.fromOffset(12 * c, 8 * c)
	for i, w in ipairs({ 10, 6, 2 }) do -- (a pixel arrow that points down, in a dark line)
		local x, y = (6 - w / 2) * c, (2 * i - 1) * c
		block(root, "Ring", x - c, y - c, (w + 2) * c, 4 * c, SIGN.NavyLip, 1)
		block(root, "Gold", x, y, w * c, 2 * c, SIGN.Gold, 2)
	end
	return root
end

----------------------------------------------------------------------
-- the plate
----------------------------------------------------------------------
function FightPlate.New(adornee, heightStuds, parent)
	local gui = Util.Create("BillboardGui", {
		Name = "HpBar",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Adornee = adornee,
		LightInfluence = 0,
		AlwaysOnTop = true,
		MaxDistance = FightPlate.DISTANCE,
		ResetOnSpawn = false,
		StudsOffset = Vector3.new(0, heightStuds, 0),
		SizeOffset = Vector2.new(0, 0.5),
		Enabled = false,
	})
	local self = setmetatable({ Gui = gui, Frac = 1, Lives = 3, Ghost = false }, FightPlate)
	gui.Parent = parent
	return self
end

function FightPlate:SetKind(kind, gold, foe)
	local t = tier()
	gold, foe = gold == true, foe == true
	if kind == self.Kind and t == self.T and gold == self.Gold and foe == self.Foe then
		return false
	end
	self.Kind, self.Gold, self.Foe = kind, gold, foe
	if self.T ~= t then
		-- another screen: the parts once more, in its size
		self.T = t
		self.Gui:ClearAllChildren()
		self.ArrowRoot, self.ArrowPx, self.Bar, self.Hearts, self.Thin = nil, nil, nil, nil, nil
	end
	local S, gui = TIERS[t], self.Gui
	local mine, thin = kind == "Mine", kind == "Thin"
	local mark = mine and S.Mark or S.Alone
	if not thin and self.ArrowPx ~= mark then
		if self.ArrowRoot then
			self.ArrowRoot:Destroy()
		end
		self.ArrowRoot, self.ArrowPx = buildArrow(gui, mark), mark
	end
	if self.ArrowRoot then
		self.ArrowRoot.Visible = not thin
	end
	if mine and not self.Bar then
		local w = 10 * S.Cell - S.Gap + 2 * (S.Edge + S.Pad)
		local mw, hw, u = 12 * S.Mark, 2 * S.Step + S.Px, S.Px / 9
		local full = math.max(w + 2, hw + 2 * u)
		self.Hearts = FightPlate.Hearts(gui, S.Px, S.Step)
		self.Hearts.Root.Position = UDim2.fromOffset(math.floor((full - hw) / 2), 8 * S.Mark + 3 * u)
		self.Bar = FightPlate.Blocks(gui, w, S.H, { Edge = S.Edge, Pad = S.Pad, Gap = S.Gap, Lip = S.Lip, Dark = true })
		self.Bar.Root.Position = UDim2.fromOffset(math.floor((full - w) / 2), 8 * S.Mark + 3 * u + S.Px + 3 * u)
		self.MineSize = UDim2.fromOffset(full, self.Bar.Root.Position.Y.Offset + S.H + 1)
		self.MineArrow = UDim2.fromOffset(math.floor((full - mw) / 2), 0)
	end
	if self.Bar then
		self.Bar.Root.Visible, self.Hearts.Root.Visible = mine, mine
	end
	if thin and not self.Thin then
		local w, h, e, lip = S.Thin[1], S.Thin[2], S.Thin[3], S.Thin[4]
		-- side by side, none under another: see-through they stay one even bar
		local root = clear(gui, "Thin")
		root.Position, root.Size = UDim2.fromOffset(e, e), UDim2.fromOffset(w - 2 * e, h - 2 * e)
		self.Thin = {
			Root = root,
			Edge = Util.Create("UIStroke", { Name = "Edge", Thickness = e, LineJoinMode = Enum.LineJoinMode.Miter, Parent = root }),
			Well = block(root, "Well", 0, 0, 0, h - 2 * e, SIGN.NavyLip, 1),
			Fill = block(root, "Fill", 0, 0, 0, h - 2 * e - lip, SIGN.Grass, 1),
			Lip = block(root, "Lip", 0, h - 2 * e - lip, 0, lip, SIGN.GrassLip, 1),
			W = w - 2 * e,
		}
	end
	if self.Thin then
		self.Thin.Root.Visible = thin
	end
	if thin then
		self.Thin.Edge.Color = gold and SIGN.Gold or SIGN.Text
		self.Thin.Fill.BackgroundColor3 = foe and SIGN.Red or SIGN.Grass
		self.Thin.Lip.BackgroundColor3 = foe and SIGN.RedLip or SIGN.GrassLip
		gui.Size = UDim2.fromOffset(S.Thin[1], S.Thin[2])
	else
		self.ArrowRoot.Position = mine and self.MineArrow or UDim2.new()
		gui.Size = mine and self.MineSize or self.ArrowRoot.Size
	end
	self.Lost, self.Drawn = nil, nil
	self:Paint()
	return true
end

function FightPlate:Paint()
	if self.Kind == "Mine" then
		local wrote = self.Hearts:Paint(self.Lives, self.Blink == true)
		return self.Bar:Paint(FightPlate.Lit(self.Frac), self.Frac < FightPlate.LOW, self.Blink ~= nil and SIGN.Red or SIGN.Gold, self.Lost) or wrote
	elseif self.Kind == "Thin" then
		local t = self.Thin
		local w = self.Frac <= 0 and 0 or math.max(1, math.floor(t.W * self.Frac + 0.5))
		local see = self.Ghost and FightPlate.GHOST or 0
		local id = w .. "|" .. see
		if id == self.Drawn then
			return false
		end
		self.Drawn = id
		t.Fill.Size = UDim2.fromOffset(w, t.Fill.Size.Y.Offset)
		t.Lip.Size = UDim2.fromOffset(w, t.Lip.Size.Y.Offset)
		t.Well.Position, t.Well.Size = UDim2.fromOffset(w, 0), UDim2.fromOffset(t.W - w, t.Well.Size.Y.Offset)
		t.Edge.Transparency = see
		t.Well.BackgroundTransparency, t.Fill.BackgroundTransparency, t.Lip.BackgroundTransparency = see, see, see
		return true
	end
	return false
end

function FightPlate:SetHp(frac, now)
	local was = FightPlate.Lit(self.Frac)
	self.Frac = math.clamp(frac, 0, 1)
	local lit = FightPlate.Lit(self.Frac)
	if lit < was then
		self.Lost, self.LostUntil = math.max(was, self.Lost or 0), now + FightPlate.FLASH
	elseif self.Lost and lit >= self.Lost then
		self.Lost = nil
	end
	return self:Paint()
end

-- blink: nil no heart was lost just now; true / false the steps of its blink
function FightPlate:SetHearts(n, blink)
	if n == self.Lives and blink == self.Blink then
		return false
	end
	self.Lives, self.Blink = n, blink
	return self:Paint()
end

function FightPlate:Tick(now)
	if self.Lost and now >= self.LostUntil then
		self.Lost = nil
		return self:Paint()
	end
	return false
end

function FightPlate:SetGhost(on)
	on = on == true
	if on == self.Ghost then
		return false
	end
	self.Ghost = on
	return self:Paint()
end

function FightPlate:SetShown(on)
	if self.Gui.Enabled == on then
		return false
	end
	self.Gui.Enabled = on
	return true
end

function FightPlate:SetAdornee(part, heightStuds)
	self.Gui.Adornee = part
	self.Gui.StudsOffset = Vector3.new(0, heightStuds, 0)
end

function FightPlate:Destroy()
	self.Gui:Destroy()
end

return FightPlate
