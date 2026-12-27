-- NeonKit: the Phase 5 "Neon" GUI kit (ARCHITECTURE_V3.md "Phase 5 build contract" 6.6, image 21.png): dark navy
-- cards with a glowing neon border in their own colour, a soft coloured floor glow, big glossy icons on orbs and bold
-- white GothamBlack labels with a dark stroke. Premium, game-y, and never in the way: the window rule (SideRect /
-- Dock) keeps every window docked at the right edge (landscape) or as a bottom sheet (portrait).
-- kit-b U6: the tile label, the badge mark, the pill's glyph and count and the button text sit on their own card, so
-- they carry no outline any more (kit B "stroke or panel, never both").
--
--   NeonKit.Card(props)  -> { Root, Body, Stroke, Glow, Floor, SetColor(color), SetGlow(on) }
--   NeonKit.Tile(props)   -> { Root, Card, Orb, Icon, Label, SetBadge(on), SetColor(color), SetLabel(text), SetIcon(id) }
--   NeonKit.Orb(parent, color, size)  -> Frame (a glossy disc; centred in its parent unless moved)
--   NeonKit.Icon(parent, id, size)    -> TextLabel with no text hosting a PixelIcon (kit-b U7a: Config.Icons[id] names one,
--                                        or `id` is a PixelIcon name) | ImageLabel (Config.Icons[id] = "rbxassetid://n") |
--                                        "Gems": the same empty TextLabel hosting a client/UI/GemIcon (the cut gem) |
--                                        a TextLabel showing `id` itself (plain text such as "!" or "R$": no emoji)
--   NeonKit.IconName(id)              -> the PixelIcon name `id` draws as, or nil
--   NeonKit.Pill(props)   -> { Root, Card, Coin, Glyph, Text, SetText(text), SetColor(color) }
--   NeonKit.Button(props) -> TextButton (Variant "Primary" | "Outline"; hover 1.04 / press 0.95; Disabled attribute)
--   NeonKit.CloseMark(button, opts) -> Frame "CloseMark" (the drawn X of every window's close button; slop audit 2026-11-12)
--   NeonKit.SideRect(prefW, prefH, minW, minH) -> { x, y, w, h, scale, mode = "Side" | "Sheet", designW, designH }
--   NeonKit.BigRect(K, opts) -> { x, y, w, h, scale, mode = "PC" | "Phone", portrait }   (the Pets / Store window box)
--   NeonKit.Dock(holder, uiScale, prefW, prefH, minW, minH) -> { Rect, Refresh(), Disconnect() }
--   NeonKit.OpenDocks() -> { { x0, y0, x1, y1, mode }... } the docked windows on screen (U9-7 look: the HUD keeps clear)
--     (also a MouseLock hold while the holder is shown: client/MouseLock.WatchVisible; dungeon-fixes decision 6)
--
-- Conventions (the same as CloudUI): sizes are DESIGN pixels of a 1920x1080 screen; put the tree under one UIScale
-- (CloudUI.AutoScale, or the scale NeonKit.Dock writes) and it follows the readability rule everywhere. Colours are a
-- Color3, a Theme.Neon name ("Orange") or a Theme.Category name ("Pets"); see Theme.NeonColor. Every text uses a
-- Theme font role. Every constructor takes Name / Parent / Position / AnchorPoint / Size / LayoutOrder / ZIndex.
-- Card children go into card.Body (it never gets decorative children, so a UIListLayout there is fine).
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local GemIcon = require(script.Parent:WaitForChild("GemIcon"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))
local SignKit = require(Shared:WaitForChild("SignKit")) -- (LOOK-ui) the close block's token (NeonKit.CloseBlock)

local NeonKit = {}

local Colors = Theme.Colors
local WHITE = Colors.White
local INK = Colors.PanelInk or Color3.fromRGB(8, 10, 28)
local TOP = Colors.PanelTop or Color3.fromRGB(26, 32, 72)
local BOTTOM = Colors.PanelBottom or Color3.fromRGB(12, 15, 38)

-- the kit's numbers (design px); tests and window owners read them
NeonKit.Metrics = {
	Corner = 14, -- card corner radius
	Stroke = 3, -- the neon border
	GlowPad = 3, -- the glow ring frame sits this far outside the card (its stroke hugs the neon border)
	GlowStroke = 5, -- ... this thick
	GlowTransparency = 0.62,
	FloorFrom = 0.45, -- the coloured floor glow starts this far down the card (scale)
	FloorTransparency = 0.72, -- ... and is this transparent at the very bottom
	FloorMaxHeight = 260, -- cards taller than this get no floor by default (windows)
	SheenTransparency = 0.8,
	TileIcon = 0.46, -- icon glyph size x tile size
	TileOrb = 0.62, -- orb diameter x tile size
	TileLabel = 0.2, -- label text size x tile size
	TileLabelMin = 18, -- ... never below this (14.4 px on a phone at the 0.8 scale)
	LabelStroke = 0, -- (kit-b U6) a tile label sits on its card: no outline (was a 2.5 px dark stroke)
	Margin = 12, -- window rule: screen margin x the screen factor
	Inset = 58, -- window rule: Roblox's top bar
	SideMaxW = 0.44, -- landscape: a docked window is at most this much of the width
	-- (held-calls C11, the owner's pick A) ... and on a short landscape screen (NeonKit.ShortLandscape, any input) this much:
	-- 422 px at 640 x 360, 557 at 844 x 390, so a window's titles and tags read whole beside the menu column
	SideMaxWShort = 0.66,
	-- (held-calls C10 / C11) a "short landscape" screen: landscape and at most this many px tall (NeonKit.ShortLandscape; the
	-- HUD's SMALL_PHONE, where Roblox's touch controls shrink): the one threshold every short-phone rule reads
	ShortH = 500,
	SheetMaxH = 0.56, -- portrait: a bottom sheet is at most this much of the height
	SheetScale = 0.8,
	MinScaleDesktop = 0.85,
	MinScaleTouch = 0.8,
	CloseMark = 0.6, -- the drawn close X: its square box x the button's short side (CloseMark)
	CloseBar = 0.17, -- ... a bar's thickness x that box (its length is the box side)
	CloseInk = 2, -- ... the dark bar under each white one is this many px larger on every side
}
local MX = NeonKit.Metrics

-- (kit-b U7a) the icon ids are PixelIcons now: Config.Icons[id] names each one's 9 x 9 bitmap (or an uploaded image),
-- so no id draws an emoji. NeonKit.Glyphs keeps only the plain-text fallbacks of the ids with no icon (none today).
NeonKit.Glyphs = {}

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function colorOf(value, fallback)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "string" and value ~= "" then
		return Theme.NeonColor(value)
	end
	return fallback or Theme.Neon.Blue
end
NeonKit.ColorOf = colorOf

local function toUDim2(value, default)
	if typeof(value) == "UDim2" then
		return value
	end
	if typeof(value) == "Vector2" then
		return UDim2.fromOffset(value.X, value.Y)
	end
	if type(value) == "number" then
		return UDim2.fromOffset(value, value)
	end
	return default
end

local function corner(parent, px)
	return Util.Create("UICorner", { CornerRadius = UDim.new(0, px), Parent = parent })
end

local function round(parent)
	return Util.Create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = parent })
end

local function stroke(parent, color, thickness, transparency, name)
	return Util.Create("UIStroke", {
		Name = name or "UIStroke",
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

local function frame(name, props, parent)
	local p = props or {}
	p.Name = name
	if p.BackgroundTransparency == nil then
		p.BackgroundTransparency = 1
	end
	p.BorderSizePixel = 0
	p.Parent = parent
	return Util.Create("Frame", p)
end

local function floorTransparency()
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.93),
		NumberSequenceKeypoint.new(1, MX.FloorTransparency),
	})
end

-- the dark navy fill, a breath of the neon colour mixed into the top
local function fillSequence(top, bottom)
	return ColorSequence.new(top, bottom)
end

-- Hover 1.04 / press 0.95 on a UIScale named FxScale (CloudUI's convention). onState(hover, press) repaints.
local function attachFx(button, onState, hoverScale, pressScale)
	local scale = button:FindFirstChild("FxScale")
	if not (scale and scale:IsA("UIScale")) then
		scale = Util.Create("UIScale", { Name = "FxScale", Scale = 1, Parent = button })
	end
	local st = { Hover = false, Press = false, Running = nil }
	local function refresh(seconds)
		local target = 1
		if st.Press then
			target = pressScale or 0.95
		elseif st.Hover then
			target = hoverScale or 1.04
		end
		if st.Running then
			st.Running:Cancel()
		end
		st.Running = Util.Tween(scale, seconds, { Scale = target }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if onState then
			onState(st.Hover, st.Press)
		end
	end
	button.MouseEnter:Connect(function()
		st.Hover = true
		refresh(0.12)
	end)
	button.MouseLeave:Connect(function()
		st.Hover = false
		st.Press = false
		refresh(0.14)
	end)
	button.MouseButton1Down:Connect(function()
		st.Press = true
		refresh(0.07)
	end)
	button.MouseButton1Up:Connect(function()
		st.Press = false
		refresh(0.12)
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			st.Hover = false
			st.Press = false
			refresh(0.12)
		end
	end)
	st.Scale = scale
	return st
end
NeonKit.AttachFx = attachFx

local function isDisabled(button)
	return button:GetAttribute("Disabled") == true or button.Active == false
end

----------------------------------------------------------------------
-- Card
----------------------------------------------------------------------
-- props: Name, Size (UDim2 | number | Vector2; default 200x120), Position, AnchorPoint, LayoutOrder, ZIndex, Parent,
--        Color (Color3 | neon / category name; default Blue), Corner (14), Stroke (3), Glow (bool; kit-b U8: default
--        false, the outer glow ring only when asked for),
--        Floor (bool; default: the card is at most 260 design px tall), Fill ({ top, bottom } Color3s; default
--        PanelTop -> PanelBottom), Sheen (bool, default true), Class ("Frame" default | "TextButton": a clickable
--        card, Text = "" and AutoButtonColor off), Transparency (the fill, default 0), Active, ClipsDescendants,
--        Skin ("Sign": the kit B block, see signCard)
-- (kit-b U9-2 + U9-5: one Sign card for the Shop / Gifts family and the Care / battle family) Skin = "Sign": the pitch's
-- card (.pc / .bk) in place of the neon one: a flat face (props.Face, default Theme.Sign.Tile), a wood edge (Stroke,
-- UIStroke "SignEdge", mitred; props.Edge, default the wood; props.Stroke px, default 3) and a darker lip along its
-- bottom (Frame "Lip", props.LipPx px, default 5: the Shop / Gifts cards' lip) in props.Lip or props.Color (default the stone
-- lip: one colour by role, a pack's / a rarity's / a skill's own colour lives there); square, no glow, gloss, floor,
-- sheen or gradient. Body sits above the lip; props.BodyOverLip = true keeps it the whole card (a layout that draws its
-- own bottom row over the lip: the Shop and the Gifts cards). The table keeps the neon card's shape so a caller only
-- adds the Skin: Stroke = the edge (a caller's focus ring recolours it), Glow = a frame that never shows (its GlowStroke
-- disabled), SetColor(c) paints the lip, SetGlow(on) = the selected look (the gold-tinted face, the ink edge),
-- SetFill(face) / SetFace(face) repaint the face
local SIGN = Theme.Sign
local SIGN_CARD_LIP = 5
local function sameSign(a, b)
	return typeof(a) == "Color3" and typeof(b) == "Color3" and math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004 and math.abs(a.B - b.B) < 0.004
end
local function signCard(props)
	local class = (props.Class == "TextButton") and "TextButton" or "Frame"
	local z = props.ZIndex or 1
	local root = Instance.new(class)
	root.Name = props.Name or "SignCard"
	root.BorderSizePixel = 0
	root.BackgroundTransparency = 0
	root.Size = toUDim2(props.Size, UDim2.fromOffset(200, 120))
	root.Position = props.Position or UDim2.new()
	root.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	root.LayoutOrder = props.LayoutOrder or 0
	root.ZIndex = z
	if props.Active ~= nil then
		root.Active = props.Active
	end
	if class == "TextButton" then
		root.Text = ""
		root.AutoButtonColor = false
		if props.Active == nil then
			root.Active = true
		end
	end
	root:SetAttribute("Skin", "Sign")
	local face = typeof(props.Face) == "Color3" and props.Face or SIGN.Tile
	local edgeColor = typeof(props.Edge) == "Color3" and props.Edge or SIGN.Wood
	local edge = stroke(root, edgeColor, tonumber(props.Stroke) or 3, 0, "SignEdge")
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	local lipPx = tonumber(props.LipPx) or SIGN_CARD_LIP
	local color = typeof(props.Lip) == "Color3" and props.Lip or colorOf(props.Color, SIGN.StoneLip)
	local lip = frame("Lip", {
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, lipPx),
		ZIndex = z,
	}, root)
	local glow = frame("Glow", { Size = UDim2.fromScale(1, 1), ZIndex = z, Visible = false }, root)
	local glowStroke = stroke(glow, SIGN.Gold, 3, 1, "GlowStroke")
	glowStroke.Enabled = false
	local overLip = props.BodyOverLip == true
	local clip = props.ClipsDescendants == true
	local body = frame("Body", {
		Size = overLip and UDim2.fromScale(1, 1) or UDim2.new(1, 0, 1, -lipPx),
		ZIndex = z,
		ClipsDescendants = clip and not overLip,
	}, root)
	-- a whole-card body clips at the card (the Shop's hero card), as it always did
	root.ClipsDescendants = clip and overLip
	local card = { Root = root, Body = body, Stroke = edge, Glow = glow, GlowStroke = glowStroke, Lip = lip, Color = color, Skin = "Sign", Selected = false }
	local edgePx = tonumber(props.Stroke) or 3
	-- (Pitch 2 F0, finish pass A) the kit's finish on the card: the light on its wood edge, its face's lit top band and the
	-- card shadow; a card in the Well face (a claimed day, a locked slot) is a sunk well. props.Finish = false: none
	local function finish()
		if props.Finish == false then
			return
		end
		local now = root.BackgroundColor3
		local well = sameSign(now, SIGN.Well) or sameSign(now, SIGN.PetWell)
		SignKit.FinishBlock(root, { Out = edgePx, Wood = sameSign(edge.Color, SIGN.Wood), Well = well, FaceColor = now, EdgeColor = edge.Color })
	end
	local function paint()
		root.BackgroundColor3 = card.Selected and SIGN.Selected or face
		edge.Color = card.Selected and SIGN.Text or edgeColor
		finish()
	end
	function card.SetColor(newColor)
		card.Color = colorOf(newColor, card.Color)
		lip.BackgroundColor3 = card.Color
	end
	function card.SetGlow(on)
		card.Selected = on and true or false
		paint()
	end
	-- the face only: a caller that recolours Stroke after it (a focus ring, a state's edge) keeps its edge
	function card.SetFill(newFace)
		if typeof(newFace) == "Color3" then
			face = newFace
			root.BackgroundColor3 = card.Selected and SIGN.Selected or face
			finish()
		end
	end
	function card.SetFace(newFace)
		face = newFace or SIGN.Tile
		paint()
	end
	paint()
	root.Parent = props.Parent
	return card
end

function NeonKit.Card(props)
	props = props or {}
	if props.Skin == "Sign" then
		return signCard(props)
	end
	local color = colorOf(props.Color)
	local size = toUDim2(props.Size, UDim2.fromOffset(200, 120))
	local radius = tonumber(props.Corner) or MX.Corner
	local thickness = tonumber(props.Stroke) or MX.Stroke
	local z = props.ZIndex or 1
	local class = (props.Class == "TextButton") and "TextButton" or "Frame"

	local root = Instance.new(class)
	root.Name = props.Name or "NeonCard"
	root.BorderSizePixel = 0
	root.BackgroundColor3 = WHITE
	root.BackgroundTransparency = tonumber(props.Transparency) or 0
	root.Size = size
	root.Position = props.Position or UDim2.new()
	root.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	root.LayoutOrder = props.LayoutOrder or 0
	root.ZIndex = z
	if props.Active ~= nil then
		root.Active = props.Active
	end
	if class == "TextButton" then
		root.Text = ""
		root.AutoButtonColor = false
		if props.Active == nil then
			root.Active = true
		end
	end
	corner(root, radius)
	-- A UIGradient also tints the TEXT of its TextButton (and a child frame would cover that text), so a clickable
	-- card carries its fill as BackgroundColor3 plus a multiplier gradient that stays white where the text sits
	-- and only darkens the bottom; a plain card carries the real two-colour gradient.
	local fill = props.Fill
	local fillTop = (type(fill) == "table" and typeof(fill[1]) == "Color3") and fill[1] or TOP
	local fillBottom = (type(fill) == "table" and typeof(fill[2]) == "Color3") and fill[2] or BOTTOM
	local textSafe = class == "TextButton"
	local fillGradient = Util.Create("UIGradient", { Name = "Fill", Rotation = 90, Parent = root })
	local function applyFill(top, bottom)
		if textSafe then
			root.BackgroundColor3 = top:Lerp(bottom, 0.3)
			fillGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(236, 238, 246)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 176)),
			})
		else
			fillGradient.Color = fillSequence(top, bottom)
		end
	end
	applyFill(fillTop, fillBottom)
	local neon = stroke(root, color, thickness, 0, "NeonStroke")

	-- the outer glow ring (behind nothing: a transparent frame with only a wide, soft stroke)
	local glow = frame("Glow", {
		Position = UDim2.fromOffset(-MX.GlowPad, -MX.GlowPad),
		Size = UDim2.new(1, 2 * MX.GlowPad, 1, 2 * MX.GlowPad),
		ZIndex = z,
		Visible = props.Glow == true,
	}, root)
	corner(glow, radius + MX.GlowPad)
	local glowStroke = stroke(glow, color, MX.GlowStroke, MX.GlowTransparency, "GlowStroke")

	-- the coloured floor: the neon colour fading up from the bottom of the card
	local wantFloor = props.Floor
	if wantFloor == nil then
		wantFloor = size.Y.Scale == 0 and size.Y.Offset > 0 and size.Y.Offset <= MX.FloorMaxHeight
	end
	local floorFrame = frame("Floor", {
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Position = UDim2.new(0, thickness, MX.FloorFrom, 0),
		Size = UDim2.new(1, -2 * thickness, 1 - MX.FloorFrom, -thickness),
		ZIndex = z,
		Visible = wantFloor == true,
	}, root)
	corner(floorFrame, math.max(2, radius - thickness))
	Util.Create("UIGradient", { Rotation = 90, Transparency = floorTransparency(), Parent = floorFrame })

	-- the sheen: a thin light line under the top edge
	local sheen = frame("Sheen", {
		BackgroundTransparency = MX.SheenTransparency,
		BackgroundColor3 = WHITE,
		Position = UDim2.new(0, radius, 0, 4),
		Size = UDim2.new(1, -2 * radius, 0, 2),
		ZIndex = z,
		Visible = props.Sheen ~= false,
	}, root)
	round(sheen)

	local body = frame("Body", {
		Size = UDim2.fromScale(1, 1),
		ZIndex = z,
		ClipsDescendants = props.ClipsDescendants == true,
	}, root)

	local card = {
		Root = root, Body = body, Stroke = neon, Glow = glow, GlowStroke = glowStroke, Floor = floorFrame,
		Sheen = sheen, FillGradient = fillGradient, Color = color,
	}
	function card.SetColor(newColor)
		local c = colorOf(newColor, card.Color)
		card.Color = c
		neon.Color = c
		glowStroke.Color = c
		floorFrame.BackgroundColor3 = c
	end
	function card.SetGlow(on)
		glow.Visible = on and true or false
	end
	function card.SetFill(top, bottom)
		applyFill(top or TOP, bottom or BOTTOM)
	end
	root.Parent = props.Parent
	return card
end

----------------------------------------------------------------------
-- Orb + Icon
----------------------------------------------------------------------
-- A glossy disc behind an icon: light top, the colour, a darker bottom; a soft highlight ellipse in the top third.
function NeonKit.Orb(parent, color, size)
	local c = colorOf(color)
	local px = tonumber(size) or 48
	local orb = frame("Orb", {
		BackgroundTransparency = 0,
		BackgroundColor3 = WHITE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(px, px),
	}, parent)
	round(orb)
	Util.Create("UIGradient", {
		Name = "Gloss",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Lighten(c, 0.45)),
			ColorSequenceKeypoint.new(0.5, c),
			ColorSequenceKeypoint.new(1, Theme.Darken(c, 0.3)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.6, 0.5),
			NumberSequenceKeypoint.new(1, 0.72),
		}),
		Parent = orb,
	})
	stroke(orb, Theme.Lighten(c, 0.2), math.max(1.5, px * 0.035), 0.55, "Rim")
	local hi = frame("Highlight", {
		BackgroundTransparency = 0.75,
		BackgroundColor3 = WHITE,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.08),
		Size = UDim2.fromScale(0.58, 0.26),
	}, orb)
	round(hi)
	return orb
end

-- The image id for an icon (Config.Icons[id] = an asset id), or nil. (U7a) a value naming a PixelIcon is no image
local function iconImage(id)
	local icons = Config.Icons
	if type(icons) == "table" and type(id) == "string" then
		local value = icons[id]
		if type(value) == "string" and value ~= "" and not PixelIcon.Bitmaps[value] then
			return value
		end
	end
	return nil
end

-- (U7a) the PixelIcon an id draws as: Config.Icons[id] when it names a bitmap, else `id` itself when it is one; nil
function NeonKit.IconName(id)
	if type(id) ~= "string" then
		return nil
	end
	local icons = Config.Icons
	local value = type(icons) == "table" and icons[id] or nil
	if type(value) == "string" and PixelIcon.Bitmaps[value] then
		return value
	end
	if PixelIcon.Bitmaps[id] then
		return id
	end
	return nil
end

-- (U7a) a PixelIcon centred in a text object, following its colour, fade and ZIndex (PixelIcon.Host; px nil: 0.9 x its
-- TextSize, redrawn when that changes)
local function hostPixelIcon(host, name, px)
	return PixelIcon.Host(host, name, px)
end

-- An icon of `size` px, centred in its parent unless moved: a PixelIcon (Config.Icons[id] names it, or `id` is a PixelIcon
-- name) hosted in a TextLabel with no text, so callers that set TextColor3 / TextTransparency / ZIndex on the icon recolour,
-- fade and layer it; an ImageLabel once Config.Icons[id] holds an asset id; "Gems" (lobby-shop Task 15, spec 5.7): the same
-- empty TextLabel hosting a GemIcon of `size` px; anything else shows `id` as plain text (no emoji: kit-b U7a).
function NeonKit.Icon(parent, id, size)
	local px = tonumber(size) or 32
	local image = iconImage(id)
	local pixel = not image and NeonKit.IconName(id) or nil
	local icon
	if not image and (id == "Gems" or pixel) then
		icon = Theme.Label("", "Display", {
			Size = px,
			Props = {
				Name = "Icon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(px * 1.25, px * 1.25),
			},
		})
		if pixel then
			hostPixelIcon(icon, pixel) -- 0.9 x the TextSize, redrawn when a caller resizes the icon like a glyph
			icon:SetAttribute("PixelIcon", pixel)
		else
			local gem = GemIcon.New(icon, px)
			gem.AnchorPoint = Vector2.new(0.5, 0.5)
			gem.Position = UDim2.fromScale(0.5, 0.5)
		end
	elseif image then
		icon = Util.Create("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(px * 1.1, px * 1.1),
		})
	else
		local glyph = NeonKit.Glyphs[id] or tostring(id or "")
		icon = Theme.Label(glyph, "Display", {
			Size = px,
			Stroke = 1,
			Props = {
				Name = "Icon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(px * 1.25, px * 1.25),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
			},
		})
	end
	icon:SetAttribute("IconId", tostring(id or ""))
	icon.Parent = parent
	return icon
end

----------------------------------------------------------------------
-- Tile (image 21.png)
----------------------------------------------------------------------
-- props: Size (number, design px; default 84), Color (default "Blue"), Icon (an icon id or a glyph), Label (text),
--        Callback(tile), Badge (bool), Name, Position, AnchorPoint, LayoutOrder, ZIndex, Parent, Glow (kit-b U8: default
--        false), Skin ("Sign": the kit B tile, see signTile)
-- (kit-b U8) the pitch's HUD tile (.sb): a stone block with a wood edge and its darker lip, the PixelIcon and the label in
-- brown, no orb and no glow. SetColor("Gold") = the selected tile (gold face), "Grey" = disabled (the sunk well), any other
-- colour = stone (one colour by role). tile.Card is a stand-in with SetColor / SetGlow (no glow on this skin)
local SIGN_TILE_LIP = 6 -- (LOOK-ui) 6: on the column's 2/3 step a 4 px lip, on 1 a 6 px one (5 drew 3.33 px)
local SIGN_TILE_PRESS = 3 -- a pressed tile's lip (2 / 3 screen px on the column's steps)
local function signTile(props, s, hasLabel)
	local Sign = Theme.Sign
	local root = Instance.new("TextButton")
	root.Name = props.Name or ("Tile_" .. tostring(props.Label or props.Icon or ""))
	root.Text = ""
	root.AutoButtonColor = false
	root.Active = true
	root.BorderSizePixel = 0
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = Sign.Tile
	root.Size = UDim2.fromOffset(s, s)
	root.Position = props.Position or UDim2.new()
	root.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	root.LayoutOrder = props.LayoutOrder or 0
	root.ZIndex = props.ZIndex or 1
	root:SetAttribute("Skin", "Sign")
	local edge = stroke(root, Sign.Wood, 3, 0, "SignEdge")
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	local lip = frame("Lip", {
		BackgroundTransparency = 0,
		BackgroundColor3 = Sign.StoneLip,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, SIGN_TILE_LIP),
		ZIndex = root.ZIndex,
	}, root)
	local body = frame("Body", { Size = UDim2.new(1, 0, 1, -SIGN_TILE_LIP), ZIndex = root.ZIndex }, root)
	local iconY = hasLabel and 0.4 or 0.5
	local iconPx = PixelIcon.Snap(s * (hasLabel and MX.TileIcon or 0.56))
	local icon = NeonKit.Icon(body, props.Icon or props.Label or "", iconPx)
	icon.Position = UDim2.fromScale(0.5, iconY)
	icon.TextColor3 = Sign.Text
	local label = nil
	if hasLabel then
		label = Theme.Label(props.Label, "Button", {
			Size = math.max(MX.TileLabelMin, math.floor(s * MX.TileLabel + 0.5)),
			Color = Sign.Text,
			Props = {
				Name = "Label",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.82, 0),
				Size = UDim2.new(1, 0, 0, math.floor(s * 0.3 + 0.5)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
			},
		})
		label.Parent = body
	end
	-- the attention mark: a small red square with a brown "!" (4.8:1 on the red; white read 3.3:1)
	local badgePx = math.max(22, math.floor(s * 0.28))
	local badge = frame("Badge", {
		BackgroundTransparency = 0,
		BackgroundColor3 = Sign.Red,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(badgePx, badgePx),
		Visible = props.Badge == true,
	}, body)
	local badgeEdge = stroke(badge, Sign.Wood, 2, 0, "SignEdge")
	badgeEdge.LineJoinMode = Enum.LineJoinMode.Miter
	local mark = Theme.Label("!", "Button", {
		Size = math.max(MX.TileLabelMin, math.floor(s * 0.2 + 0.5)),
		Color = Sign.Text,
		Props = { Name = "Mark", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center },
	})
	mark.Parent = badge
	local look = "Stone"
	local card = { Root = root, Body = body, Stroke = edge, Lip = lip }
	local tile = { Root = root, Card = card, Icon = icon, Label = label, Badge = badge, Skin = "Sign", Color = colorOf(props.Color) }
	local function paint(hover, press)
		local face, lipColor = Sign.Tile, Sign.StoneLip
		if look == "Gold" then
			face, lipColor = Sign.Gold, Sign.GoldLip
		elseif look == "Pay" then -- (owner decision 75) something to buy behind it: the pale gold face over a gold lip
			face, lipColor = Sign.Selected, Sign.Gold
		elseif look == "Grey" then
			face, lipColor = Sign.Well, Sign.WellEdge
		end
		if hover and not press and look ~= "Grey" then
			face = Theme.Lighten(face, 0.06)
		end
		root.BackgroundColor3 = face
		lip.BackgroundColor3 = lipColor
		lip.Size = UDim2.new(1, 0, 0, press and SIGN_TILE_PRESS or SIGN_TILE_LIP)
		local ink = look == "Grey" and Sign.TextMuted or Sign.Text
		icon.TextColor3 = ink
		if label then
			label.TextColor3 = ink
		end
		-- (Pitch 2 F0, finish pass A) the kit's finish: lit wood edge, lit top band, the card shadow; Grey is a sunk well
		SignKit.FinishBlock(root, { Out = 3, Well = look == "Grey", FaceColor = face, EdgeColor = Sign.WellEdge })
	end
	function card.SetColor(c)
		tile.SetColor(c)
	end
	function card.SetGlow() end
	tile.Fx = attachFx(root, function(hover, press)
		paint(hover, press)
	end, 1, 1)
	function tile.SetBadge(on)
		badge.Visible = on and true or false
	end
	function tile.SetColor(newColor)
		look = (newColor == "Gold" or newColor == "Grey" or newColor == "Pay") and newColor or "Stone"
		tile.Color = colorOf(newColor, tile.Color)
		paint(tile.Fx.Hover, tile.Fx.Press)
	end
	function tile.SetLabel(text)
		if label then
			label.Text = tostring(text or "")
		end
	end
	function tile.SetIcon(id)
		local pos = icon.Position
		icon:Destroy()
		icon = NeonKit.Icon(body, id, iconPx)
		icon.Position = pos
		tile.Icon = icon
		paint(tile.Fx.Hover, tile.Fx.Press)
	end
	if props.Callback then
		root.Activated:Connect(function()
			if not isDisabled(root) then
				props.Callback(tile)
			end
		end)
	end
	paint(false, false)
	root.Parent = props.Parent
	return tile
end

function NeonKit.Tile(props)
	props = props or {}
	local s = tonumber(props.Size) or 84
	if typeof(props.Size) == "UDim2" then
		s = props.Size.X.Offset
	end
	if props.Skin == "Sign" then
		return signTile(props, s, type(props.Label) == "string" and props.Label ~= "")
	end
	local color = colorOf(props.Color)
	local hasLabel = type(props.Label) == "string" and props.Label ~= ""
	local card = NeonKit.Card({
		Name = props.Name or ("Tile_" .. tostring(props.Label or props.Icon or "")),
		Class = "TextButton",
		Size = UDim2.fromOffset(s, s),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Color = color,
		Corner = math.max(10, math.floor(s * 0.16 + 0.5)),
		Glow = props.Glow,
		Floor = true,
	})
	local root = card.Root
	local iconY = hasLabel and 0.4 or 0.5
	local orb = NeonKit.Orb(card.Body, color, s * MX.TileOrb)
	orb.Position = UDim2.fromScale(0.5, iconY)
	local iconPx = s * (hasLabel and MX.TileIcon or 0.56)
	local icon = NeonKit.Icon(card.Body, props.Icon or props.Label or "", iconPx)
	icon.Position = UDim2.fromScale(0.5, iconY)

	local label = nil
	if hasLabel then
		label = Theme.Label(props.Label, "Button", {
			Size = math.max(MX.TileLabelMin, math.floor(s * MX.TileLabel + 0.5)),
			Props = {
				Name = "Label",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.83, 0),
				Size = UDim2.new(1, 12, 0, math.floor(s * 0.3 + 0.5)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
			},
		})
		label.Parent = card.Body
	end

	local badge = frame("Badge", {
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Neon.Red,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(math.max(22, s * 0.28), math.max(22, s * 0.28)),
		Visible = props.Badge == true,
	}, card.Body)
	round(badge)
	stroke(badge, INK, 2, 0)
	local mark = Theme.Label("!", "Button", {
		Size = math.max(MX.TileLabelMin, math.floor(s * 0.2 + 0.5)),
		Props = { Name = "Mark", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center },
	})
	mark.Parent = badge

	local tile = { Root = root, Card = card, Orb = orb, Icon = icon, Label = label, Badge = badge, Color = color }
	tile.Fx = attachFx(root, function(hover, press)
		card.GlowStroke.Transparency = (hover or press) and 0.45 or MX.GlowTransparency
	end)
	function tile.SetBadge(on)
		badge.Visible = on and true or false
	end
	function tile.SetColor(newColor)
		local c = colorOf(newColor, tile.Color)
		tile.Color = c
		card.SetColor(c)
		local gloss = orb:FindFirstChild("Gloss")
		if gloss then
			gloss.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Theme.Lighten(c, 0.45)),
				ColorSequenceKeypoint.new(0.5, c),
				ColorSequenceKeypoint.new(1, Theme.Darken(c, 0.3)),
			})
		end
	end
	function tile.SetLabel(text)
		if label then
			label.Text = tostring(text or "")
		end
	end
	function tile.SetIcon(id)
		local pos = icon.Position
		icon:Destroy()
		icon = NeonKit.Icon(card.Body, id, iconPx)
		icon.Position = pos
		tile.Icon = icon
	end
	if props.Callback then
		root.Activated:Connect(function()
			if not isDisabled(root) then
				props.Callback(tile)
			end
		end)
	end
	root.Parent = props.Parent
	return tile
end

----------------------------------------------------------------------
-- Pill (currency / status)
----------------------------------------------------------------------
-- props: Text, Glyph (coin glyph or icon id, e.g. "Tokens"; default none), Color (default Blue), Size (UDim2 | number width; default 200x40),
--        Height (when Size is a number; default 40), TextSize (default 0.62 x height), Font role (default "Display"),
--        Name, Position, AnchorPoint, LayoutOrder, ZIndex, Parent, Glow (default false)
function NeonKit.Pill(props)
	props = props or {}
	local color = colorOf(props.Color)
	local h = tonumber(props.Height) or 40
	local size = props.Size
	if type(size) == "number" then
		size = UDim2.fromOffset(size, h)
	elseif typeof(size) == "UDim2" then
		h = size.Y.Offset > 0 and size.Y.Offset or h
	else
		size = UDim2.fromOffset(200, h)
	end
	local hasCoin = type(props.Glyph) == "string" and props.Glyph ~= ""
	local root = frame(props.Name or "NeonPill", {
		Size = size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
	})
	local coinD = math.floor(h * 1.12 + 0.5)
	local left = hasCoin and math.floor(coinD * 0.42) or 0
	local card = NeonKit.Card({
		Name = "Card",
		Position = UDim2.fromOffset(left, 0),
		Size = UDim2.new(1, -left, 1, 0),
		Color = color,
		Corner = math.floor(h / 2),
		Glow = props.Glow == true,
		Floor = true,
		Sheen = true,
		ZIndex = props.ZIndex,
		Parent = root,
	})
	local coin, glyph = nil, nil
	if hasCoin then
		coin = frame("Coin", {
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(coinD, coinD),
			ZIndex = props.ZIndex or 1,
		}, root)
		round(coin)
		Util.Create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Theme.Lighten(color, 0.5)),
				ColorSequenceKeypoint.new(0.55, color),
				ColorSequenceKeypoint.new(1, Theme.Darken(color, 0.35)),
			}),
			Parent = coin,
		})
		stroke(coin, INK, 2.5, 0)
		local shine = frame("Shine", {
			BackgroundTransparency = 0.6,
			BackgroundColor3 = WHITE,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.1),
			Size = UDim2.fromScale(0.56, 0.24),
		}, coin)
		round(shine)
		-- (U7a) an icon id or PixelIcon name draws its PixelIcon on the coin; other text shows as it is
		glyph = Theme.Label(NeonKit.IconName(props.Glyph) and "" or props.Glyph, "Display", {
			Size = math.floor(coinD * 0.56 + 0.5),
			Props = { Name = "Glyph", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center },
		})
		if NeonKit.IconName(props.Glyph) then
			hostPixelIcon(glyph, NeonKit.IconName(props.Glyph), coinD * 0.56)
		end
		glyph.Parent = coin
	end
	local textLeft = hasCoin and (coinD - left + 6) or math.floor(h * 0.45)
	local text = Theme.Label(tostring(props.Text or ""), props.Font or "Display", {
		Size = tonumber(props.TextSize) or math.floor(h * 0.62 + 0.5),
		Props = {
			Name = "Text",
			Position = UDim2.fromOffset(textLeft, 0),
			Size = UDim2.new(1, -(textLeft + math.floor(h * 0.35)), 1, -2),
			TextXAlignment = hasCoin and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		},
	})
	text.Parent = card.Body

	local pill = { Root = root, Card = card, Coin = coin, Glyph = glyph, Text = text, Color = color }
	function pill.SetText(value)
		text.Text = tostring(value or "")
	end
	function pill.SetColor(newColor)
		local c = colorOf(newColor, pill.Color)
		pill.Color = c
		card.SetColor(c)
	end
	root.Parent = props.Parent
	return pill
end

----------------------------------------------------------------------
-- Button
----------------------------------------------------------------------
-- props: Text, Color (default Green), Variant ("Primary" default: a filled dark-colour face + glow | "Outline": the
--        navy card face with a neon border), Size (default 180x52), TextSize (default 22), Callback(button), Name,
--        Position, AnchorPoint, LayoutOrder, ZIndex, Parent
-- State: button:SetAttribute("Disabled", true) (or Active = false) greys it out and ignores clicks;
--        button:SetAttribute("Color", "Red") re-colours it.
function NeonKit.Button(props)
	props = props or {}
	local st = { Color = colorOf(props.Color, Theme.Neon.Green), Variant = (props.Variant == "Outline") and "Outline" or "Primary" }
	local size = toUDim2(props.Size, UDim2.fromOffset(180, 52))
	local h = size.Y.Scale == 0 and size.Y.Offset or 52
	local card = NeonKit.Card({
		Name = props.Name or ("NeonButton_" .. tostring(props.Text or "")),
		Class = "TextButton",
		Size = size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Color = st.Color,
		Corner = math.min(16, math.floor(h * 0.32 + 0.5)),
		Glow = st.Variant == "Primary",
		Floor = st.Variant == "Outline",
	})
	local button = card.Root
	button.Active = true
	button.Text = tostring(props.Text or "")
	button.TextTruncate = Enum.TextTruncate.AtEnd
	Theme.Style(button, "Button", { Size = props.TextSize or 22 })
	Util.Create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = button })
	local outline = button:FindFirstChild("TextOutline")
	local fx

	local function paint()
		local disabled = isDisabled(button)
		local c = disabled and Theme.Neon.Grey or st.Color
		local hot = fx and (fx.Hover or fx.Press)
		card.SetColor(c)
		card.SetGlow(st.Variant == "Primary" and not disabled)
		if st.Variant == "Primary" then
			local top = Theme.Darken(c, disabled and 0.72 or (hot and 0.42 or 0.5))
			card.SetFill(top, Theme.Darken(c, 0.82))
		else
			card.SetFill(hot and Theme.Lighten(TOP, 0.08) or TOP, BOTTOM)
		end
		button.TextColor3 = disabled and Color3.fromRGB(176, 184, 206) or WHITE
		if outline then
			outline.Transparency = disabled and 0.4 or 0
		end
	end
	fx = attachFx(button, paint)
	paint()
	button:GetAttributeChangedSignal("Disabled"):Connect(paint)
	button:GetPropertyChangedSignal("Active"):Connect(paint)
	button:GetAttributeChangedSignal("Color"):Connect(function()
		local value = button:GetAttribute("Color")
		if type(value) == "string" then
			st.Color = colorOf(value, st.Color)
			paint()
		end
	end)
	if props.Callback then
		button.Activated:Connect(function()
			if not isDisabled(button) then
				props.Callback(button)
			end
		end)
	end
	button.Parent = props.Parent
	return button
end

----------------------------------------------------------------------
-- CloseMark (slop audit 2026-11-12, win 6)
----------------------------------------------------------------------
-- The X of a close button, drawn: the U+2715 glyph showed a missing-glyph box in Roblox's fonts, so every window's close
-- button carries this instead. It clears the button's text (its own Text and the Text of every TextLabel child: the label a
-- kit puts on a button) and removes the button's UIPadding (room for that text; NeonKit.Button has one: without text the
-- mark measures the whole button), then adds Frame "CloseMark": square (a 1:1 UIAspectRatioConstraint) at opts.Scale
-- (Metrics.CloseMark, 0.6) of the button's short side, centred (AnchorPoint 0.5, 0.5), scale-sized so it follows a button
-- that is resized or moved later, Active = false (taps reach the button), drawn above the button's other children. Inside:
-- InkA / InkB (dark, Metrics.CloseInk px larger on every side) under BarA (Rotation 45) / BarB (Rotation -45), white rounded
-- bars as long as the box side and Metrics.CloseBar of it thick. No font glyph, no image, no per-bar UIStroke. A rotated
-- frame is not clipped by ClipsDescendants, so the mark sits directly on the button, never under a clipping frame of its own.
-- Calling it again returns the existing mark (after clearing the text again). The button's name, size, position, colours
-- and callbacks are untouched.
--   opts (optional) = { Color = Color3 (the bars; default white), Ink = Color3 (default PanelInk), Square = true (kit B:
--   bars with square ends), Scale = number,
--                       ZIndex = number (the mark and the ink; the white bars one above) }
-- (LOOK-ui, kitb-look1) a kit B block's pixel x redrawn at `px` (a multiple of 9): the screen's glyph size, so the X
-- shares its window's one pixel size (27 on PC, 18 on a phone where the window draws its icons at 18 / 36)
function NeonKit.CloseMarkPx(button, px)
	local mark = button and button:FindFirstChild("CloseMark")
	px = tonumber(px)
	if not (mark and mark:GetAttribute("PixelX") and px and px >= 9) then
		return
	end
	if mark:GetAttribute("Px") == px and mark:FindFirstChild("Icon") then
		return
	end
	mark:SetAttribute("Px", px)
	local half = math.floor(px / 2)
	mark.Position = UDim2.new(0.5, -half, 0.5, -half)
	mark.Size = UDim2.fromOffset(px, px)
	for _, child in ipairs(mark:GetChildren()) do
		child:Destroy()
	end
	local z = mark.ZIndex
	local icon = PixelIcon.New(mark, "x", px, mark:GetAttribute("InkColor") or INK)
	if icon then
		icon.ZIndex = z
		for _, cell in ipairs(icon:GetChildren()) do
			if cell:IsA("GuiObject") then
				cell.ZIndex = z
			end
		end
	end
end

-- (LOOK-ui, kitb-look1) one close block for the kit B windows (SignKit.Sizes.CloseMin / CloseCell): a CloseMark Square
-- block that never draws under CloseMin screen px square (counter-scaled under its window's Fit, grown about its centre
-- whenever its owner sizes it smaller) with its x in CloseCell screen px cells at every rest scale. Returns the button
function NeonKit.CloseBlock(button)
	local mark = button and button:FindFirstChild("CloseMark")
	if not (mark and mark:GetAttribute("PixelX")) then
		return button
	end
	button:SetAttribute("CloseBlock", true)
	local sizing = false
	local function grow(s)
		if sizing or s <= 0 then
			return
		end
		local side = math.min(button.Size.X.Offset, button.Size.Y.Offset)
		local need = SignKit.Sizes.CloseMin / s
		if side > 0 and side * s < SignKit.Sizes.CloseMin - 0.01 then
			sizing = true
			local more = need - side
			local a = button.AnchorPoint
			button.Size = UDim2.fromOffset(need, need)
			button.Position = button.Position + UDim2.fromOffset(-more * (0.5 - a.X), -more * (0.5 - a.Y))
			sizing = false
		end
	end
	PixelIcon.Whole(mark, function(s)
		-- the cell: the design px that draw CloseCell screen px under s (4 at 0.8, 3 at 1)
		local want = SignKit.Sizes.CloseCell
		local cell = math.max(1, math.floor(want / s + 0.5))
		while cell > 1 and PixelIcon.Px(cell, s) * s > want + 1e-6 do
			cell = cell - 1
		end
		mark:SetAttribute("Px", nil) -- redrawn at the new cell
		NeonKit.CloseMarkPx(button, 9 * cell)
		grow(s)
	end)
	button:GetPropertyChangedSignal("Size"):Connect(function()
		grow(PixelIcon.RestScale(button))
	end)
	return button
end

function NeonKit.CloseMark(button, opts)
	if not (button and button:IsA("GuiButton")) then
		return nil
	end
	opts = type(opts) == "table" and opts or {}
	if button:IsA("TextButton") then
		button.Text = ""
	end
	for _, child in ipairs(button:GetChildren()) do
		if child:IsA("TextLabel") then
			child.Text = ""
		elseif child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	-- (U9-7 look) a sign block's lip sits out by the block's padding (CloudUI.SignBlock): with the padding gone it goes back
	-- flush on the bottom edge (it hung 5 px under the close and kick blocks)
	local lip = button:FindFirstChild("Lip")
	if lip and lip:IsA("GuiObject") and button:FindFirstChild("SignEdge") then
		lip.Position = UDim2.new(0, 0, 1, 0)
		lip.Size = UDim2.new(1, 0, 0, lip.Size.Y.Offset)
	end
	local existing = button:FindFirstChild("CloseMark")
	if existing then
		return existing
	end
	local z = tonumber(opts.ZIndex)
	if not z then
		z = button.ZIndex
		for _, child in ipairs(button:GetChildren()) do
			if child:IsA("GuiObject") and child.ZIndex > z then
				z = child.ZIndex
			end
		end
		z = z + 1
	end
	if opts.Square then
		-- (kit-b U9-7 look) a kit B block's X is the pitch's pixel x (PixelIcon "x", 9 x 9 square cells in the brown ink):
		-- no rotated bars, the only smooth diagonals beside the 9 x 9 icons. 27 px on a block of 36 px or more, 18 below,
		-- placed by a whole-pixel offset from the button's centre (an AnchorPoint of 0.5 put it on a half pixel)
		local short = math.min(button.Size.X.Offset, button.Size.Y.Offset)
		local px = tonumber(opts.Px) or ((short <= 0 or short >= 36) and 27 or 18)
		local mark = frame("CloseMark", {
			Active = false,
			ZIndex = z,
		})
		mark:SetAttribute("PixelX", true)
		mark:SetAttribute("InkColor", colorOf(opts.Color, INK))
		mark.Parent = button
		-- (LOOK-ui, kitb-look1: the pitch's .x block) the close block's edge in the ink, not the wood (CloudUI.Button's
		-- Outline paint keeps it through hover and press)
		if button:GetAttribute("Skin") == "Sign" then
			button:SetAttribute("Outline", true)
		end
		NeonKit.CloseMarkPx(button, px)
		return mark
	end
	local scale = tonumber(opts.Scale) or MX.CloseMark
	local mark = frame("CloseMark", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(scale, scale),
		Active = false,
		ZIndex = z,
	})
	Util.Create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = mark })
	local function bar(name, rotation, color, grow, zIndex)
		local b = frame(name, {
			BackgroundTransparency = 0,
			BackgroundColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 2 * grow, MX.CloseBar, 2 * grow),
			Rotation = rotation,
			Active = false,
			ZIndex = zIndex,
		}, mark)
		if not opts.Square then
			round(b)
		end
		return b
	end
	local ink = colorOf(opts.Ink, INK)
	local color = colorOf(opts.Color, WHITE)
	bar("InkA", 45, ink, MX.CloseInk, z)
	bar("InkB", -45, ink, MX.CloseInk, z)
	bar("BarA", 45, color, 0, z + 1)
	bar("BarB", -45, color, 0, z + 1)
	mark.Parent = button
	return mark
end

----------------------------------------------------------------------
-- The window rule: SideRect + Dock
----------------------------------------------------------------------
local function isTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function viewport()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	if vp.X < 2 or vp.Y < 2 then
		return Vector2.new(1920, 1080)
	end
	return vp
end

-- (held-calls C10 / C11) true on a short landscape screen: W >= H and H <= Metrics.ShortH (500 px). The HUD's slim vitals bar
-- (with a touch test) and the window rule's wider dock read this one rule, so 889 x 500 behaves the same everywhere
function NeonKit.ShortLandscape(W, H)
	W, H = tonumber(W), tonumber(H)
	return W ~= nil and H ~= nil and W >= H and H <= MX.ShortH
end

-- The window rule (contract 6.6, the prototype's side_rect). Returns screen pixels (top bar included):
--   x, y, w, h   the window's box on screen;  scale  the UIScale to put on a window designed at designW x designH;
--   mode         "Side" (landscape: docked right, <= 44% of the width, never left of 0.56 W - margin - on a short
--                landscape screen (NeonKit.ShortLandscape: at most 500 px tall) <= 66%, never left of 0.34 W - margin
--                (held-calls C11) - on the bottom margin below the top bar; U9-7 look: it was centred, which put a short
--                dock's roof into the HUD's currency strips at 1080p, so a dock that is not full height now sits on the
--                bottom margin, clear of the top-right corner) | "Sheet" (portrait: a bottom sheet, scale 0.8, full width
--                minus the margins, <= 56% of the height: the top 44% where the character stands stays clear; with
--                opts.SheetFull as tall as the screen under Roblox's top bar, its margin kept: held-calls C26, the main
--                menu's Settings / What's New only)
-- prefW / prefH: the preferred window size in design px; minW / minH (optional): the smallest design size the
-- content accepts (the scale shrinks instead, down to the phone scale).
-- opts (optional): { Width, Height, Touch } override the screen (tests); SheetFull (held-calls C26) the full-height sheet;
-- SideMaxW (held-calls C11, hc-hud fix round 2) the landscape share for this window whatever the screen's height (the main
-- menu's Credits keeps Metrics.SideMaxW: it is not one of C11's nine windows and its look is an approved fixture).
-- TopFloor + Roof (lane hc-small, R3, owner answer 2026-12-17: at 1920x1080 the docked Index / Home / Stats start BELOW the
-- HUD's currency strips): TopFloor() returns the SCREEN y (top bar included) the window's roof may not rise above (the
-- strips' box foot), Roof the design px of awning over the window's top. Only in "Side" mode on a screen 1080 px tall or more
-- (ScreenFactor >= 1), only where the floor is above 0: the window gives up just the height that puts its roof on the
-- floor (never under minH: then the old rule); x, width, scale and the bottom margin stay. Without them, as before.
function NeonKit.SideRect(prefW, prefH, minW, minH, opts)
	opts = opts or {}
	local vp = viewport()
	local W = tonumber(opts.Width) or vp.X
	local H = tonumber(opts.Height) or vp.Y
	local touch = opts.Touch
	if touch == nil then
		touch = isTouch()
	end
	prefW = tonumber(prefW) or 640
	prefH = tonumber(prefH) or 800
	local f = Theme.ScreenFactor(H)
	local m = MX.Margin * f
	local inset = MX.Inset
	local rect
	if W >= H then
		local share = tonumber(opts.SideMaxW) or (NeonKit.ShortLandscape(W, H) and MX.SideMaxWShort or MX.SideMaxW)
		local maxW, maxH = W * share, H - inset - 2 * m
		local scale = f
		if prefW * scale > maxW then
			if touch then
				scale = MX.MinScaleTouch
			else
				scale = math.max(MX.MinScaleDesktop, maxW / prefW)
			end
			-- (LOOK-ui, shared: name it at the merge) a scale just under 1 (the Index at 1920x1080 sat at 0.982) is 1: the
			-- window's design width gives up the last few px instead, so every pixel part draws on whole px at 1080p
			if scale >= 0.95 and scale < 1 and f >= 1 and not (minW and maxW < minW) then
				scale = 1
			end
		end
		local w = math.min(prefW, maxW / scale)
		local h = math.min(prefH, maxH / scale)
		if minW and w < minW then
			w = minW
		end
		if minH and h < minH then
			h = minH
			scale = math.min(scale, maxH / minH)
		end
		if opts.TopFloor and opts.Roof and f >= 1 then
			local okF, floorY = pcall(opts.TopFloor)
			floorY = okF and tonumber(floorY) or nil
			if floorY and floorY > 0 then
				local hFloor = (H - m - floorY - (tonumber(opts.Roof) or 0) * scale) / scale
				if hFloor < h and not (minH and hFloor < minH) then
					h = hFloor
				end
			end
		end
		rect = {
			x = W - m - w * scale,
			y = H - m - h * scale, -- (U9-7 look) the bottom margin (a full-height dock: inset + m, as before)
			w = w * scale,
			h = h * scale,
			scale = scale,
			mode = "Side",
		}
	else
		-- the sheet (with its bottom margin) stays inside the lower 56%: its top edge is never above 0.44 H; (held-calls
		-- C26) a SheetFull sheet may reach the margin under Roblox's top bar (it is still only as tall as its content)
		local scale = MX.SheetScale
		local room = opts.SheetFull and (H - inset - 2 * m) or (H * MX.SheetMaxH - m)
		local w = (W - 2 * m) / scale
		local h = math.min(prefH, room / scale)
		if minH and h < minH then
			h = minH
			scale = math.min(scale, room / minH)
			w = (W - 2 * m) / scale
		end
		rect = {
			x = m,
			y = H - m - h * scale,
			w = w * scale,
			h = h * scale,
			scale = scale,
			mode = "Sheet",
		}
	end
	rect.designW = rect.w / rect.scale
	rect.designH = rect.h / rect.scale
	rect.margin = m
	return rect
end

-- The big-window rule (store 2026-11-04): the box of a full-size window centred under the top bar, the Pets window's
-- H.rect shared with the Store. The window grows between two screen heights (RECT.H0 -> RECT.H1: W0 x Y0 -> W1 x Y1
-- px, times the readability factor above 1), never wider than the screen minus MARGIN each side nor, on a landscape
-- screen at least PC_MIN_H tall, than PC_MAX_W of the width (the menu tiles and the currency pills stay free), never
-- taller than the screen under the gui inset. A box narrower than PHONE_W or lower than SHORT design px is the Phone
-- layout at scale 1; otherwise the PC layout at the readability factor.
--   K    = { RECT = { H0, W0, Y0, H1, W1, Y1 }, MARGIN, PHONE_W, SHORT, PC_MIN_H, PC_MAX_W }   the caller's numbers
--   opts (optional, tests) = { Width, Height, Inset }   override the viewport and GuiService:GetGuiInset().Y
--   -> { x, y, w, h (screen px), scale, mode = "PC" | "Phone", portrait }
function NeonKit.BigRect(K, opts)
	opts = opts or {}
	local vp = viewport()
	local w = tonumber(opts.Width) or vp.X
	local h = tonumber(opts.Height) or vp.Y
	local inset = tonumber(opts.Inset)
	if inset == nil then
		inset = 58
		pcall(function()
			inset = GuiService:GetGuiInset().Y
		end)
	end
	local R = K.RECT
	local t = math.max(0, math.min(1, (h - R.H0) / (R.H1 - R.H0)))
	local factor = Theme.ScreenFactor(h)
	local big = math.max(1, factor)
	local pxW = math.min((R.W0 + (R.W1 - R.W0) * t) * big, w - 2 * K.MARGIN)
	if w > h and h >= K.PC_MIN_H then
		pxW = math.min(pxW, w * K.PC_MAX_W)
	end
	local pxH = math.min((R.Y0 + (R.Y1 - R.Y0) * t) * big, h - inset - 2)
	local phone = pxW / factor < K.PHONE_W or pxH / factor < K.SHORT
	local scale = phone and 1 or factor
	return {
		x = math.floor((w - pxW) / 2 + 0.5),
		y = math.floor(inset + (h - inset - pxH) / 2 + 0.5),
		w = pxW,
		h = pxH,
		scale = scale,
		mode = phone and "Phone" or "PC",
		portrait = pxH > pxW,
	}
end

local DOCKS = setmetatable({}, { __mode = "k" }) -- (U9-7 look) [holder] = true for every docked window (NeonKit.OpenDocks)

local function guiInsetOf(holder)
	local gui = holder and holder:FindFirstAncestorOfClass("ScreenGui")
	if gui and gui.IgnoreGuiInset then
		return 0
	end
	local inset = MX.Inset
	pcall(function()
		inset = GuiService:GetGuiInset().Y
	end)
	return inset
end

-- The optional client/MouseLock module (nil on the server or when missing): a docked window frees the cursor
local mouseLock = nil
local mouseLockWatched = setmetatable({}, { __mode = "k" }) -- [holder] = true (one watcher per holder)
local function getMouseLock()
	if mouseLock == nil then
		mouseLock = false
		local client = script.Parent and script.Parent.Parent
		local module = client and client:FindFirstChild("MouseLock")
		if module and module:IsA("ModuleScript") then
			local ok, mod = pcall(require, module)
			if ok and type(mod) == "table" and type(mod.WatchVisible) == "function" then
				mouseLock = mod
			end
		end
	end
	return mouseLock or nil
end

-- Docks `holder` (a window root designed in px, AnchorPoint set to 0,0) by the window rule and keeps it docked when
-- the screen changes size. While the holder is shown (Visible in an Enabled ScreenGui) it is a MouseLock hold: the
-- cursor is free; hiding / removing / destroying the holder releases it (independent of Disconnect). `uiScale` (optional) is the UIScale to drive; without one a UIScale "DockScale" is added
-- (or reused) on the holder. Returns { Rect, Refresh(), Disconnect() }; Rect is the last SideRect.
-- The holder's Position is in ITS gui's area: a ScreenGui with IgnoreGuiInset = false starts below the top bar.
-- `opts` (optional) goes to SideRect as it is (held-calls C26: { SheetFull = true } for Settings / What's New; C11 fix
-- round 2: { SideMaxW = Metrics.SideMaxW } for Credits).
function NeonKit.Dock(holder, uiScale, prefW, prefH, minW, minH, opts)
	local dock = { Rect = nil }
	if not holder then
		return dock
	end
	DOCKS[holder] = true
	if not (uiScale and uiScale:IsA("UIScale")) then
		uiScale = holder:FindFirstChild("DockScale")
		if not (uiScale and uiScale:IsA("UIScale")) then
			uiScale = Util.Create("UIScale", { Name = "DockScale", Scale = 1, Parent = holder })
		end
	end
	local conns = {}
	function dock.Refresh()
		if not holder.Parent then
			return
		end
		local r = NeonKit.SideRect(prefW, prefH, minW, minH, opts)
		dock.Rect = r
		holder.AnchorPoint = Vector2.new(0, 0)
		holder.Position = UDim2.fromOffset(math.floor(r.x + 0.5), math.floor(r.y - guiInsetOf(holder) + 0.5))
		holder.Size = UDim2.fromOffset(math.floor(r.designW + 0.5), math.floor(r.designH + 0.5))
		uiScale.Scale = r.scale
		holder:SetAttribute("DockMode", r.mode)
		holder:SetAttribute("DockLeft", math.floor(r.x + 0.5))
	end
	local function bindCamera()
		if conns.Camera then
			conns.Camera:Disconnect()
			conns.Camera = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			conns.Camera = camera:GetPropertyChangedSignal("ViewportSize"):Connect(dock.Refresh)
		end
		dock.Refresh()
	end
	conns.Watch = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	conns.Gone = holder.Destroying:Connect(function()
		dock.Disconnect()
	end)
	function dock.Disconnect()
		for _, key in ipairs({ "Camera", "Watch", "Gone" }) do
			if conns[key] then
				conns[key]:Disconnect()
				conns[key] = nil
			end
		end
	end
	bindCamera()
	local ml = getMouseLock()
	if ml and not mouseLockWatched[holder] then
		mouseLockWatched[holder] = true
		pcall(ml.WatchVisible, "Dock:" .. holder.Name, holder)
	end
	return dock
end

-- (U9-7 look) the boxes of the docked windows on screen now (screen px, the top bar included: { x0, y0, x1, y1, mode }),
-- for the HUD parts that must keep clear of them (HudController's vitals card). A holder counts while it and every
-- ancestor is Visible in an Enabled ScreenGui.
function NeonKit.OpenDocks()
	local out = {}
	for holder in pairs(DOCKS) do
		local shown = holder.Parent ~= nil
		local cur = holder
		while shown and cur and not cur:IsA("LayerCollector") do
			if cur:IsA("GuiObject") and not cur.Visible then
				shown = false
			end
			cur = cur.Parent
		end
		if shown and cur and cur:IsA("ScreenGui") and cur.Enabled and holder.AbsoluteSize.X > 4 then
			local dy = cur.IgnoreGuiInset and 0 or guiInsetOf(holder)
			local p, s = holder.AbsolutePosition, holder.AbsoluteSize
			out[#out + 1] = { x0 = p.X, y0 = p.Y + dy, x1 = p.X + s.X, y1 = p.Y + s.Y + dy, mode = holder:GetAttribute("DockMode") }
		end
	end
	return out
end

-- The local player's PlayerGui (nil on the server); a convenience for window owners.
function NeonKit.PlayerGui()
	local player = Players.LocalPlayer
	return player and player:FindFirstChildOfClass("PlayerGui") or nil
end

return NeonKit
