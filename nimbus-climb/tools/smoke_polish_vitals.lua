-- smoke_polish_vitals.lua: the HP / stamina vitals card of client/Controllers/HudController.lua (playtest polish,
-- key "vitals": "the HP and stamina UI looks kind of bad"). Client world only; tools/smoke.py runs:
--   client_polish_vitals         (1920x1080, keyboard) one cohesive card: a glossy outlined plate holding the heart
--                                badge + the HP bar (U9-8 look: kit B blocks in red on their lip, white damage trail,
--                                hit flash + card shake, low-health pulse, big "117 / 117" >= 24 px right of the blocks that
--                                reads by its colour on the card's stone; kit-b U6 review), the
--                                lightning badge + a matching stamina tube (smooth drain / refill, dims when empty) and
--                                the dash ring (the cooldown sweep follows MovementController, the face lights up when
--                                a dash is ready); the DOWNED state; every part inside the card, readable, bottom-left,
--                                on the screen's bottom edge (hc-hud2, decision 85), clear of the menu column and the currency stack;
--                                (quick wins, win 4) HudController.GetLayout().VitalsSlot = Vitals while the card shows,
--                                the same rect after SetVitalsHidden("X", true) (Vitals nil then, the card hidden)
--   client_polish_vitals_mobile  (phone world, touch: 390x844, 844x390, 1024x768) the card stays on screen, readable
--                                (>= 14 px), clear of the touch buttons, the menu column, the currency stack
--                                and the top-left panel (4-player party); short landscape screens get the compact card
--                                (the dash ring spans both rows); the VitalsSlot pins at each size
--   client_polish_matchpanel_mobile  (phone world, touch: 844x390, 667x375, 390x844, 1024x768) the match panel: the
--                                token line sits under the tall Leave button, so its text never overlaps the timer or
--                                the countdown numeral (pop included; widths measured with 20 % slack for real fonts),
--                                stays inside the panel, clear of Leave and the checkpoint bar, readable
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local fmt = string.format

local S = {}

local function KC()
	return _G.KC
end

local function advance(seconds)
	Mock.Advance(seconds)
end

local function env()
	local Config, Util, Theme = KC().env()
	if not Config then
		Config = require(Mock.GetPath(ROOTS["shared"] .. "/Config"))
		Theme = require(Mock.GetPath(ROOTS["shared"] .. "/Theme"))
	end
	return Config, Theme
end

local function playerGui()
	return LocalPlayer:FindFirstChild("PlayerGui")
end

local function path(root, dotted)
	local cur = root
	for part in string.gmatch(dotted, "[^%.]+") do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(part)
	end
	return cur
end

local function shown(obj)
	return obj ~= nil and KC().isShown(obj)
end

-- product of the UIScales above `inst` (hover / press feedback excluded)
local function scaleOf(inst)
	local scale = 1
	local cur = inst
	while cur and cur ~= game do
		if cur:IsA("GuiObject") then
			for _, c in ipairs(cur:GetChildren()) do
				if c:IsA("UIScale") and c.Name ~= "FxScale" then
					scale = scale * c.Scale
				end
			end
		end
		cur = cur.Parent
	end
	return scale
end

-- a GuiObject's box in the coordinates of an IgnoreGuiInset = false gui
local function rect(inst)
	local g = inst:FindFirstAncestorOfClass("ScreenGui")
	local dy = (g and g.IgnoreGuiInset) and -(Mock.TopInset or 0) or 0
	local p, s = inst.AbsolutePosition, inst.AbsoluteSize
	return { x0 = p.X, y0 = p.Y + dy, x1 = p.X + s.X, y1 = p.Y + s.Y + dy }
end

local function overlap(a, b)
	return a.x0 < b.x1 - 0.5 and a.x1 > b.x0 + 0.5 and a.y0 < b.y1 - 0.5 and a.y1 > b.y0 + 0.5
end

local function strokeOf(inst)
	for _, c in ipairs(inst:GetChildren()) do
		if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			return c
		end
	end
	return nil
end

local function close(a, b, tol)
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol
end

local function sameColor(a, b, tol)
	return a and b and close(a.R, b.R, tol or 0.02) and close(a.G, b.G, tol or 0.02) and close(a.B, b.B, tol or 0.02)
end

-- the contrast reading of a text where it stands now (SmokeCommon.Contrast: its colour against the fill painted under its
-- glyph centre, the worst gradient stop): { ratio, need, backdrop, ... }, or nil when not read (outlined, hidden, clipped
-- away, nothing opaque under it)
local function contrastOf(label)
	local list = SmokeCommon.Contrast.PaintList(playerGui())
	for i, item in ipairs(list) do
		if item.obj == label then
			return SmokeCommon.Contrast.Read(list, i)
		end
	end
	return nil
end

-- the HP number's copies that show over their glyph centre: every one must read (3:1 at 26 px); -> ok, "Name 4.1:1 on X"
local function hpNumberReads(c)
	local seen, bad, notes = 0, 0, {}
	for _, label in ipairs(c.HpCopies) do
		local r = contrastOf(label)
		if r then
			seen = seen + 1
			if r.ratio < r.need then
				bad = bad + 1
			end
			notes[#notes + 1] = fmt("%s %.2f:1 on %s", label.Parent.Name, r.ratio, r.backdrop.Name)
		end
	end
	return seen > 0 and bad == 0, table.concat(notes, ", ")
end

-- the card's parts by name (nil fields when missing)
local function card()
	local hud = playerGui() and playerGui():FindFirstChild("NimbusHud")
	local vitals = path(hud, "BottomLeft.Vitals")
	local body = path(vitals, "Body")
	-- (Pitch 2 item 08 C, restated: the HP blocks and their number sit in ONE sunk track, HpTrack; the bolt, the stamina blocks
	-- and the dash key in ONE sunk well, StaminaGroup)
	local track, group = path(body, "HpTrack"), path(body, "StaminaGroup")
	local hp = path(track, "HealthBar")
	local st = path(group, "StaminaBar")
	-- (kit-b U9-8, restated: the stamina tube is a row of kit B blocks, the dash ring a keycap) Key = the dash key, KeyBlock
	-- its face, KeyLip its lip, Charge the sky charge, KeyIcon the pixel dash
	local key = path(group, "DashKey")
	-- (U9-8 look, restated: the HP tube is a row of kit B blocks, its number right of them on the stone) HpFill = the first
	-- block's lit part, Trail its white damage trail, Flash its white flash; HpText the number
	local c = {
		Hud = hud, Vitals = vitals, Body = body, Card = path(body, "Card"),
		Hp = hp, HpFill = path(hp, "Block1.Face.Lit"), Trail = path(hp, "Block1.Face.Trail"), Flash = path(hp, "Block1.Face.Lit.Flash"),
		HpText = path(track, "HealthNumber"), St = st, StLit1 = path(st, "Block1.Face.Lit"),
		Key = key, KeyBlock = path(key, "Block"), KeyLip = path(key, "Block.Lip"), Charge = path(key, "Block.Charge"), KeyIcon = path(key, "Block.Icon"),
		Heart = path(body, "Heart"), Bolt = path(group, "StaminaBadge"), Track = track, Group = group,
		Notice = path(body, "DownedNotice"),
	}
	c.HeartIcon = path(c.Heart, "Icon")
	c.BoltIcon = path(c.Bolt, "Icon")
	c.HpCopies = { c.HpText } -- (U9-8 look: one number on the stone; was three copies cut at the fill's and the trail's edges)
	c.HeartScale = c.Heart and c.Heart:FindFirstChildOfClass("UIScale")
	c.CardStroke = c.Card and strokeOf(c.Card)
	return c
end

-- (U9-8 look, restated: was the fill's Size.X.Scale) the share of the HP bar a part covers (Lit: the fill, Trail: the white
-- damage trail): each block's part over its face, the blocks being equal shares
local function hpShare(c, part)
	local sum, n = 0, 0
	for _, b in ipairs(c.Hp and c.Hp:GetChildren() or {}) do
		local face = b:FindFirstChild("Face")
		if face and face.AbsoluteSize.X > 0 then
			n = n + 1
			local p = face:FindFirstChild(part)
			if p and p.Visible then
				sum = sum + p.AbsoluteSize.X / face.AbsoluteSize.X
			end
		end
	end
	return n > 0 and sum / n or -1
end

-- (kit-b U9-8) the share of the stamina the blocks show: each block's lit share of its face, weighted by the block's width
-- (a block is as wide as the stamina it holds)
local function stLit(c)
	local lit, all = 0, 0
	for _, b in ipairs(c.St and c.St:GetChildren() or {}) do
		local face = b:FindFirstChild("Face")
		local l = face and face:FindFirstChild("Lit")
		if face and face.AbsoluteSize.X > 0 then
			all = all + b.AbsoluteSize.X
			if l and l.Visible then
				lit = lit + b.AbsoluteSize.X * l.AbsoluteSize.X / face.AbsoluteSize.X
			end
		end
	end
	return all > 0 and lit / all or -1
end

-- (kit-b U9-8) the dash key's state as drawn: "ready" (raised, the tile face, no charge, the icon lit), "cool" (pressed,
-- the well face, a charge, the icon muted), "off" (pressed, the well face and lip, no charge, the icon faded) or "other"
local function keyState(c, Theme)
	local Sign = Theme.Sign
	local b, lip, charge = c.KeyBlock, c.KeyLip, c.Charge
	local cell = c.KeyIcon and c.KeyIcon:FindFirstChildWhichIsA("Frame")
	if not (b and lip and charge and cell) then
		return "missing"
	end
	local pressed = b.Position.Y.Offset > 0
	if not pressed and sameColor(b.BackgroundColor3, Sign.Tile, 0.01) and not shown(charge) and cell.BackgroundTransparency < 0.01 then
		return "ready"
	end
	if pressed and sameColor(b.BackgroundColor3, Sign.Well, 0.01) and sameColor(lip.BackgroundColor3, Sign.Well, 0.01) and not shown(charge) and cell.BackgroundTransparency > 0.2 then
		return "off"
	end
	if pressed and sameColor(b.BackgroundColor3, Sign.Well, 0.01) and shown(charge) and sameColor(cell.BackgroundColor3, Sign.TextMuted, 0.01) then
		return "cool"
	end
	return "other"
end

local function setHealth(max, health)
	local h = KC().hum()
	if h then
		h.MaxHealth = max
		h.Health = health
	end
end

local function startRun()
	local h = KC().hum()
	if h then
		h.MoveDirection = Vector3.new(0, 0, -1)
	end
	Mock.KeysDown.LeftShift = true
	Mock.TriggerAction("NimbusRun", "Begin", Mock.NewInput("LeftShift", "Keyboard", "Begin"))
end

local function stopRun()
	Mock.KeysDown.LeftShift = false
	Mock.TriggerAction("NimbusRun", "End", Mock.NewInput("LeftShift", "Keyboard", "End"))
	local h = KC().hum()
	if h then
		h.MoveDirection = Vector3.new(0, 0, 0)
	end
end

local function dash()
	local h = KC().hum()
	if h then
		h.MoveDirection = Vector3.new(0, 0, -1)
	end
	Mock.TriggerAction("NimbusDash", "Begin", Mock.NewInput("Q", "Keyboard", "Begin"))
	advance(0.05)
	Mock.TriggerAction("NimbusDash", "End", Mock.NewInput("Q", "Keyboard", "End"))
	if h then
		h.MoveDirection = Vector3.new(0, 0, 0)
	end
end

local function resetState()
	LocalPlayer:SetAttribute("Downed", false)
	LocalPlayer:SetAttribute("InMatch", false)
	pcall(KC().toClient, "MatchState", nil)
	pcall(KC().toClient, "PartyState", nil)
	stopRun()
	advance(0.8)
	setHealth(117, 117)
	advance(4) -- stamina back to full, the dash cooled down, the trail caught up
end

-- every shown text of the card is at least floorPx on screen; returns the list of offenders
local function smallTexts(root, floorPx)
	local small = {}
	for _, d in ipairs(root:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and shown(d) and tostring(d.Text) ~= "" then
			local px = d.TextSize * scaleOf(d)
			if d.TextScaled then
				local limit = d:FindFirstChildOfClass("UITextSizeConstraint")
				px = (limit and limit.MinTextSize or 1) * scaleOf(d)
			end
			if px < floorPx - 0.01 then
				small[#small + 1] = fmt("%s %.1f px", d.Name, px)
			end
		end
	end
	return small
end

-- the card's own parts stay inside the Vitals box (the layout's slot), strokes allowed
local function partsInside(c, slack)
	local box = rect(c.Vitals)
	local out = {}
	for _, d in ipairs(c.Body:GetDescendants()) do
		if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0 then
			local r = rect(d)
			if r.x0 < box.x0 - slack or r.x1 > box.x1 + slack or r.y0 < box.y0 - slack or r.y1 > box.y1 + slack then
				out[#out + 1] = d.Name
			end
		end
	end
	return out
end

-- quick wins (win 4): HudController.GetLayout().VitalsSlot is the card's rect whether the card is shown or hidden (a pet battle hides
-- it for a fighter and BattleController puts Cheer up! / Retreat in its slot); GetLayout().Vitals keeps its meaning (nil while hidden)
local function sameRect(a, b)
	return type(a) == "table" and type(b) == "table" and a.X == b.X and a.Y == b.Y and a.W == b.W and a.H == b.H
end

local function rstr(v)
	return type(v) == "table" and fmt("%s,%s %sx%s", tostring(v.X), tostring(v.Y), tostring(v.W), tostring(v.H)) or tostring(v)
end

local function hudController()
	local HC = KC().M and KC().M.HudController
	if type(HC) ~= "table" then
		-- (the phone world keeps no controller table: the module itself, the same instance the HUD runs)
		local ok, inst = pcall(Mock.GetPath, ROOTS["client"] .. "/Controllers/HudController")
		if ok and inst then
			local okR, m = pcall(require, inst)
			HC = okR and type(m) == "table" and m or nil
		end
	end
	return HC
end

local function slotChecks(c, label)
	local HC = hudController()
	if not T.check(HC ~= nil and type(HC.GetLayout) == "function" and type(HC.SetVitalsHidden) == "function", label .. ": (setup) HudController.GetLayout + SetVitalsHidden") then
		return
	end
	local L0 = HC.GetLayout()
	T.check(type(L0.VitalsSlot) == "table" and sameRect(L0.VitalsSlot, L0.Vitals), label .. ": GetLayout().VitalsSlot equals GetLayout().Vitals while the card is shown",
		rstr(L0.VitalsSlot) .. " vs " .. rstr(L0.Vitals))
	local box = rect(c.Vitals)
	T.check(type(L0.VitalsSlot) == "table" and math.abs(L0.VitalsSlot.Y - box.y0) <= 2 and math.abs(L0.VitalsSlot.X - box.x0) <= 2, label .. ": ...and it is the card's own rect",
		rstr(L0.VitalsSlot) .. fmt(" vs card %.0f,%.0f", box.x0, box.y0))
	HC.SetVitalsHidden("X", true)
	local L1 = HC.GetLayout()
	T.check(L1.Vitals == nil and sameRect(L1.VitalsSlot, L0.VitalsSlot) and c.Vitals.Visible == false,
		label .. ": SetVitalsHidden(\"X\", true): the card hides, Vitals is nil, VitalsSlot stays the same rect",
		fmt("Vitals %s, VitalsSlot %s, Visible %s", rstr(L1.Vitals), rstr(L1.VitalsSlot), tostring(c.Vitals.Visible)))
	HC.SetVitalsHidden("X", false)
	local L2 = HC.GetLayout()
	T.check(c.Vitals.Visible == true and sameRect(L2.Vitals, L0.Vitals) and sameRect(L2.VitalsSlot, L0.VitalsSlot), label .. ": ...let go: the card and both rects are back")
end

----------------------------------------------------------------------------------------------------
-- desktop: the card, its animation and its states
----------------------------------------------------------------------------------------------------
S.client_polish_vitals = guarded("client_polish_vitals", function()
	local Config, Theme = env()
	local MC = KC().M and KC().M.MovementController
	resetState()
	local c = card()
	if not T.check(c.Vitals ~= nil and c.Card ~= nil and c.Hp ~= nil and c.St ~= nil and c.Key ~= nil and c.Heart ~= nil and c.Bolt ~= nil,
		"vitals: one card holds the heart badge, the HP tube, the lightning badge, the stamina blocks and the dash key") then
		return
	end

	-- 1. the look: chunky outlined plate, thick outlined tubes with a gradient fill + highlight strip, shapes not glyphs
	local plateStroke = c.CardStroke
	-- (kit-b U8, restated: was a rounded dark navy plate with a gloss gradient and a green neon border) a square stone
	-- plate with a thick wood edge and its darker lip, no gloss
	local cardLip = c.Card:FindFirstChild("Lip")
	local cardCorner = c.Card:FindFirstChildOfClass("UICorner") -- (the layout keeps a 0 px one it resizes)
	T.check(plateStroke ~= nil and plateStroke.Thickness >= 3 and (cardCorner == nil or (cardCorner.CornerRadius.Offset == 0 and cardCorner.CornerRadius.Scale == 0)) and c.Card:FindFirstChildOfClass("UIGradient") == nil
		and sameColor(c.Card.BackgroundColor3, Theme.Sign.Stone, 0.01) and cardLip ~= nil and sameColor(cardLip.BackgroundColor3, Theme.Sign.StoneLip, 0.01),
		"vitals: the card is a square stone plate with a thick wood edge and its lip")
	T.check(sameColor(plateStroke.Color, Theme.Sign.Wood, 0.01), "vitals: full health: the edge is wood (kit-b U8; was the green neon border)", tostring(plateStroke.Color))
	local k = scaleOf(c.Hp)
	-- (U9-8 look, restated: was a tube >= 34 design px in a 2 px wood outline) the HP bar is a row of chunky kit B blocks.
	-- (Pitch 2 item 08 C, restated: was blocks >= 22 design px on the stone) the bar is now the sunk HP track (30 design px,
	-- the pitch's hp_track_v), its blocks inside it at >= 18 design px with the number on the same face
	local hpBlock1 = path(c.Hp, "Block1")
	T.check(c.Track ~= nil and c.Track.AbsoluteSize.Y / k >= 26.5 and c.Hp.AbsoluteSize.Y / k >= 16 and hpBlock1 ~= nil and sameColor(hpBlock1.BackgroundColor3, Theme.Sign.Wood, 0.01)
		and path(hpBlock1, "Face") ~= nil and c.Hp:FindFirstChildOfClass("UICorner") == nil,
		"vitals: the HP bar is a row of chunky kit B blocks (>= 16 design px, a wood edge) in its 27 px sunk track (Pitch 2 item 08 C; hc-hud2, owner decision 85: were 18 and 30)",
		fmt("track %.0f, blocks %.0f design px", c.Track and c.Track.AbsoluteSize.Y / k or -1, c.Hp.AbsoluteSize.Y / k))
	-- (kit-b U9-8, restated: was a tube with a stroke) the stamina row is as chunky: kit B blocks in a wood edge
	local block1 = path(c.St, "Block1")
	T.check(c.St.AbsoluteSize.Y / k >= 16 and block1 ~= nil and sameColor(block1.BackgroundColor3, Theme.Sign.Wood, 0.01) and path(block1, "Face") ~= nil,
		"vitals: the stamina blocks match it (>= 16 design px, a wood edge), not a thin afterthought", fmt("%.0f design px", c.St.AbsoluteSize.Y / k))
	-- (kit-b U8, restated: was a soft gradient and a white Shine strip; U9-8 look, restated: the lip was a stepped UIGradient)
	-- a flat lit face with its darker lip, a Frame, no highlight strip
	local hpLip = c.HpFill and c.HpFill:FindFirstChild("Lip")
	T.check(c.HpFill ~= nil and c.HpFill:FindFirstChildOfClass("UIGradient") == nil and hpLip ~= nil and hpLip:IsA("Frame") and sameColor(hpLip.BackgroundColor3, Theme.Sign.RedLip, 0.01)
		and c.HpFill:FindFirstChild("Shine") == nil,
		"vitals: the HP fill is flat on a hard RedLip lip Frame, no gradient, no highlight strip")
	-- (kit-b U9-8, restated: was a heart of a turned square and two round lobes, a bolt of three turned parts) the badges
	-- carry the pixel heart and the pixel bolt
	local heartShape = c.HeartIcon
	T.check(heartShape ~= nil and heartShape:GetAttribute("PixelIcon") == "heart", "vitals: the heart badge draws the pixel heart")
	local boltShape = c.BoltIcon
	T.check(boltShape ~= nil and boltShape:GetAttribute("PixelIcon") == "bolt", "vitals: the stamina badge draws the pixel bolt")
	-- (render gate, GATE_KITB; the pitch's .vit) the heart and bolt badges the same size on one column (was a 52 px heart
	-- and a 36 px bolt, overhanging the card); (kit-b U9-8) the dash key a keycap about their size (was a 40 px ring)
	-- (Pitch 2 item 08 C, restated: were 28+ design px kit B squares) the heart and the bolt are bare 18 px pixel icons in
	-- their role's lip colour, as the pitch draws them, one size; the dash key a keycap that fills the stamina group's well
	-- (26 design px)
	T.check(close(c.Heart.AbsoluteSize.X, c.Bolt.AbsoluteSize.X, 0.5) and c.Heart.BackgroundTransparency == 1 and c.Bolt.BackgroundTransparency == 1
		and c.HeartIcon ~= nil and c.HeartIcon.AbsoluteSize.X / k >= 17.5 and c.Key.AbsoluteSize.X / k >= 25.5,
		"vitals: the two badges bare pixel icons of one size (>= 18 design px), the dash key a 26 px keycap (Pitch 2 item 08 C)",
		fmt("heart %.0f, bolt %.0f, key %.0f design px", c.Heart.AbsoluteSize.X / k, c.Bolt.AbsoluteSize.X / k, c.Key.AbsoluteSize.X / k))

	-- 2. the number: big, the Display font. Readability rule (kit-b U6 review): no outline, so it must read by its colour
	-- (SmokeCommon.Contrast, the rule of the kitb_text_contrast walk). (U9-8 look, restated: it sat on the tube) it sits
	-- right of the blocks on the card's stone (the pitch's .vr: icon, bar, number). (Pitch 2 item 08 C, restated: was >= 24
	-- px on the stone) it sits in the HP track behind its divider at the pitch's 18 px, on the track's sunk well face
	T.check(c.HpText ~= nil and tostring(c.HpText.Text) == "117 / 117", "vitals: the HP number reads '117 / 117'", c.HpText and tostring(c.HpText.Text))
	T.check(c.HpText.TextSize * scaleOf(c.HpText) >= 18 and c.HpText.Font == Theme.Fonts.Display,
		"vitals: the HP number is the pitch's 18 px at 1080p (>= 18), Display font", fmt("%.1f px", c.HpText.TextSize * scaleOf(c.HpText)))
	local reading = contrastOf(c.HpText)
	local trackFace = c.Track and c.Track:FindFirstChild("Face")
	T.check(reading ~= nil and reading.backdrop == trackFace and reading.ratio >= reading.need and rect(c.HpText).x0 >= rect(c.Hp).x1,
		"vitals: full health: the HP number reads on the HP track's well, right of the blocks (no outline)",
		reading and fmt("%.2f:1 on %s (need %g)", reading.ratio, reading.backdrop.Name, reading.need) or "not read (outlined, hidden or no fill under it)")
	local small = smallTexts(c.Vitals, 15)
	T.check(#small == 0, "vitals: every text of the card is >= 15 px at 1920x1080", table.concat(small, ", "))
	-- (render gate, the pitch's .vit: colour by role) the HP fill is the sign red, the stamina fill the sign gold
	T.check(sameColor(c.HpFill.BackgroundColor3, Theme.Sign.Red, 0.03), "vitals: full health is red (the pitch's HP colour; was green)")
	-- (kit-b U9-8, restated: the fill and the badge were stepped gradients) the lit blocks and the badge are flat gold
	T.check(c.StLit1 ~= nil and sameColor(c.StLit1.BackgroundColor3, Theme.Sign.Gold, 0.03) and c.StLit1:FindFirstChildOfClass("UIGradient") == nil,
		"vitals: the stamina blocks light gold (the pitch's segments; was blue)")
	T.check(sameColor(c.Bolt.BackgroundColor3, Theme.Sign.Gold, 0.03) and c.Bolt:FindFirstChildOfClass("UIGradient") == nil, "vitals: the lightning badge is gold too (was blue)")

	-- 3. place (bug batch 2 #1, option A): bottom-centre right above the hotbar, inside its slot, clear of the hotbar,
	-- the menu column and the currency stack
	local vp = Mock.Viewport
	local box = rect(c.Vitals)
	T.check(box.x0 >= 0 and box.y1 <= vp.Y and math.abs((box.x0 + box.x1) / 2 - vp.X / 2) < vp.X * 0.05 and (box.y0 + box.y1) / 2 > vp.Y * 0.75, "vitals: the card sits bottom-centre",
		fmt("%.0f,%.0f - %.0f,%.0f", box.x0, box.y0, box.x1, box.y1))
	-- (HUD cleanup: the item hotbar is gone; hc-hud2, owner decision 85: the card stands on the screen's bottom edge)
	T.check(path(playerGui(), "NimbusHotbar") == nil, "vitals: there is no item hotbar any more")
	local spot = vp.Y - (Mock.TopInset or 0) - 4 -- (gui-area px: the card's rect does not count the top bar)
	T.check(box.y1 <= spot + 1 and spot - box.y1 <= 1 and math.abs((box.x0 + box.x1) / 2 - vp.X / 2) < 4,
		"vitals: ...on the very bottom edge, centred", fmt("card %.0f-%.0f, spot %.0f", box.y0, box.y1, spot))
	-- (hc-hud2, owner decision 85, restated: was the pitch's 430) the smaller card
	T.check(box.x1 - box.x0 <= 340 * k + 0.5, "vitals: the card is the smaller width (<= 340 design px wide)", fmt("%.0f px", box.x1 - box.x0))
	local outside = partsInside(c, 4 * k)
	T.check(#outside == 0, "vitals: every part of the card stays inside its layout slot", table.concat(outside, ", "))
	local cardBox = rect(c.Card)
	-- (render gate, GATE_KITB: they overhung the card, the bolt below its bottom) both badges sit inside the card, on one
	-- column, each beside its own tube
	local hb, bb, hpb, stb = rect(c.Heart), rect(c.Bolt), rect(c.Hp), rect(c.St)
	local inside = true
	for _, r in ipairs({ hb, bb }) do
		inside = inside and r.x0 >= cardBox.x0 - 0.5 and r.x1 <= cardBox.x1 + 0.5 and r.y0 >= cardBox.y0 - 0.5 and r.y1 <= cardBox.y1 + 0.5
	end
	T.check(inside, "vitals: the heart and bolt badges sit inside the card", fmt("card %.0f,%.0f-%.0f,%.0f heart %.0f,%.0f-%.0f,%.0f bolt %.0f,%.0f-%.0f,%.0f",
		cardBox.x0, cardBox.y0, cardBox.x1, cardBox.y1, hb.x0, hb.y0, hb.x1, hb.y1, bb.x0, bb.y0, bb.x1, bb.y1))
	-- (Pitch 2 item 08 C, restated: the bolt was in the heart's column, the two rows of blocks on one line) the heart left of
	-- the HP track; the bolt inside the stamina group at its left end, before its blocks; the track and the group start on one
	-- line
	local tb, gb = c.Track and rect(c.Track), c.Group and rect(c.Group)
	T.check(tb ~= nil and gb ~= nil and hb.x1 <= tb.x0 + 0.5 and bb.x0 >= gb.x0 - 0.5 and bb.x1 <= stb.x0 + 0.5 and close(tb.x0, gb.x0, 1),
		"vitals: ...the heart left of the HP track, the bolt at the stamina group's left end, the track and the group on one line")
	T.check(math.abs((hb.y0 + hb.y1) / 2 - (hpb.y0 + hpb.y1) / 2) <= 2 and math.abs((bb.y0 + bb.y1) / 2 - (stb.y0 + stb.y1) / 2) <= 3,
		"vitals: ...each badge on its own tube's row")
	for _, other in ipairs({ { "NimbusMenu.MenuColumn", "the menu column" }, { "NimbusHud.TopRight.Currency", "the currency stack" } }) do
		local o = path(playerGui(), other[1])
		if o and shown(o) then
			T.check(not overlap(box, rect(o)), "vitals: the card never covers " .. other[2])
		end
	end
	T.check(c.Hud:GetAttribute("BottomLeftTop") ~= nil and c.Hud:GetAttribute("BottomLeftTop") <= rect(c.Vitals).y0 + 1, "vitals: the HUD still publishes BottomLeftTop above the card",
		tostring(c.Hud:GetAttribute("BottomLeftTop")))
	slotChecks(c, "vitals")

	-- 4. a hit: the bar flashes, the card shakes, the white trail waits and then catches up
	setHealth(117, 100)
	advance(1.5)
	setHealth(117, 47)
	advance(0.06)
	c = card()
	T.check(c.Flash ~= nil and c.Flash.BackgroundTransparency < 0.6, "vitals: a hit flashes the lit blocks white", c.Flash and fmt("%.2f", c.Flash.BackgroundTransparency))
	local off = c.Body.Position
	T.check(math.abs(off.X.Offset) + math.abs(off.Y.Offset) > 0.2, "vitals: ...and gives the card a short shake", tostring(off))
	T.check(c.HpText.Text == "47 / 117", "vitals: the number drops to '47 / 117' at once", tostring(c.HpText.Text))
	advance(0.3)
	local trailNow, fillNow = hpShare(c, "Trail"), hpShare(c, "Lit")
	T.check(trailNow > 100 / 117 - 0.03 and fillNow < 0.5, "vitals: the white damage trail waits where the bar was while the fill drops",
		fmt("trail %.2f, fill %.2f", trailNow, fillNow))
	local readsHit, notesHit = hpNumberReads(c)
	T.check(readsHit, "vitals: ...and the number still reads (on the stone, beside the blocks; kit-b U6 review)", notesHit)
	T.check(c.Trail and c.Trail.BackgroundColor3.R > 0.95 and c.Trail.BackgroundColor3.B > 0.95 and c.Trail.BackgroundTransparency < 0.2, "vitals: the trail is white")
	advance(0.5)
	T.check(c.Flash.BackgroundTransparency > 0.99 and c.Body.Position.X.Offset == 0 and c.Body.Position.Y.Offset == 0, "vitals: the flash and the shake are over after a moment")
	advance(2)
	T.check(close(hpShare(c, "Trail"), hpShare(c, "Lit"), 0.01) and close(hpShare(c, "Lit"), 47 / 117, 0.01), "vitals: the trail catches up with the fill",
		fmt("trail %.2f, fill %.2f", hpShare(c, "Trail"), hpShare(c, "Lit")))
	T.check(sameColor(c.HpFill.BackgroundColor3, Theme.Sign.Red, 0.03), "vitals: 40% health keeps the red fill (render gate: the role's colour; was amber)")
	T.check(sameColor(c.CardStroke.Color, Theme.Sign.Wood, 0.01), "vitals: ...and the card's edge stays wood (kit-b U8; was an amber neon border)")

	-- 5. low health (< 30%): the heart beats, the outline glows red, the fill is red
	setHealth(117, 18)
	advance(0.5)
	local maxScale, minScale, maxRed = 0, 9, 0
	-- v5 (Phase 5, 6.6): the Neon card's border shows the health state: green, amber, red (pulsing when low)
	local navy = Theme.Colors.Navy
	local healthy = Theme.Sign.Wood -- (kit-b U8: the wood edge; was the green neon border)
	for _ = 1, 40 do
		advance(1 / 30)
		local s = c.HeartScale and c.HeartScale.Scale or 1
		maxScale = math.max(maxScale, s)
		minScale = math.min(minScale, s)
		maxRed = math.max(maxRed, c.CardStroke.Color.R - navy.R)
	end
	T.check(maxScale > 1.08 and minScale < 1.03, "vitals: below 30% the heart beats", fmt("scale %.2f..%.2f", minScale, maxScale))
	T.check(maxRed > 0.25, "vitals: ...and the card's outline pulses red", fmt("+%.2f red", maxRed))
	T.check(sameColor(c.HpFill.BackgroundColor3, Theme.Sign.Red, 0.03), "vitals: low health keeps the fill red (the red edge and the beat tell it)")
	local readsLow, notesLow = hpNumberReads(c)
	T.check(readsLow, "vitals: ...and the number still reads (kit-b U6 review)", notesLow)
	setHealth(117, 117)
	advance(1.5)
	T.check(c.HeartScale.Scale == 1 and c.Heart.Rotation == 0 and sameColor(c.CardStroke.Color, healthy, 0.01), "vitals: healed: the pulse stops, the edge is wood again")

	-- 6. stamina drains and refills smoothly, and dims when empty
	advance(4)
	local stBefore = stLit(c)
	startRun()
	local maxStep, last = 0, stBefore
	for _ = 1, 30 do
		advance(1 / 30)
		local f = stLit(c)
		maxStep = math.max(maxStep, math.abs(f - last))
		last = f
	end
	T.check(stBefore > 0.99 and last < stBefore - 0.08 and maxStep < 0.05, "vitals: running drains the stamina blocks smoothly",
		fmt("%.2f -> %.2f, biggest frame step %.3f", stBefore, last, maxStep))
	-- run dry (MovementController then stops the run until stamina is back to 15)
	local stamina = LocalPlayer:GetAttribute(Config.Attr.Stamina)
	for _ = 1, 300 do
		advance(1 / 30)
		stamina = LocalPlayer:GetAttribute(Config.Attr.Stamina)
		if type(stamina) == "number" and stamina <= 0 then
			break
		end
	end
	advance(0.15)
	local boltPart = boltShape and boltShape:FindFirstChildWhichIsA("GuiObject")
	T.check(type(stamina) == "number" and stamina <= 0 and stLit(c) < 0.05, "vitals: the stamina blocks empty", fmt("%s, lit %.2f", tostring(stamina), stLit(c)))
	advance(0.3)
	-- (kit-b U9-8, restated: the dash ring greyed out) the dash key is the sunk Off key while drained
	T.check(boltPart ~= nil and boltPart.BackgroundTransparency > 0.4 and keyState(c, Theme) == "off",
		"vitals: ...the lightning badge dims and the dash key sinks to its Off look while drained",
		boltPart and fmt("bolt transparency %.2f, stamina %.1f, key %s", boltPart.BackgroundTransparency, LocalPlayer:GetAttribute(Config.Attr.Stamina) or -1, keyState(c, Theme)))
	stopRun()
	advance(6)
	T.check(stLit(c) > 0.98 and boltPart.BackgroundTransparency < 0.01, "vitals: stamina refills and the badge lights up again",
		fmt("%.2f / %.2f", stLit(c), boltPart.BackgroundTransparency))

	-- 7. the dash key follows the cooldown (kit-b U9-8, restated: was a sweep ring turning clockwise from 12 o'clock)
	T.check(keyState(c, Theme) == "ready", "vitals: dash ready: the key raised on its lip, the icon lit", keyState(c, Theme))
	local before = stLit(c)
	dash()
	advance(1 / 30)
	local cost = (Config.Physics.DashStaminaCost or 35) / (Config.Physics.MaxStamina or 100)
	-- Phase 5: with 150 stamina a dash is a 23% slice (was 35%); the bar eases at the same rate (HudController 18/s), so
	-- ~80% of the slice has gone after the dash's frames and about a fifth is still easing: the margin is 0.03 of the bar
	T.check(stLit(c) > before - cost + 0.03, "vitals: the dash cost eases out of the stamina blocks (no jump)", fmt("%.2f", stLit(c)))
	advance(0.4)
	local cd = MC and MC.GetDashCooldownFraction and MC.GetDashCooldownFraction() or -1
	T.check(cd > 0.2 and cd < 0.95, "vitals: the dash is cooling down (precondition)", fmt("%.2f", cd))
	T.check(keyState(c, Theme) == "cool", "vitals: while it cools down the key is pressed onto its lip with a charge", keyState(c, Theme))
	local faceH = c.KeyBlock.AbsoluteSize.Y - c.KeyLip.AbsoluteSize.Y
	T.check(close(c.Charge.AbsoluteSize.Y, (1 - cd) * faceH, 3.5),
		"vitals: the charge's height follows MovementController's cooldown (rising from the bottom)",
		fmt("cooldown %.2f -> %.1f of %.1f px; charge %.1f", cd, (1 - cd) * faceH, faceH, c.Charge.AbsoluteSize.Y))
	advance(2.2)
	T.check(keyState(c, Theme) == "ready" and close(stLit(c), 1, 0.3), "vitals: the key rises back and its icon lights up when the dash is ready", keyState(c, Theme))

	-- 8. downed: the notice takes the stamina row, the heart shows "!", the outline turns red
	LocalPlayer:SetAttribute("Downed", true)
	advance(0.6)
	T.check(shown(c.Notice) and tostring(c.Notice.Text):lower():find("wait for a teammate", 1, true) ~= nil and c.HpText.Text == "DOWNED", "vitals: downed: 'DOWNED' + 'Wait for a teammate!'")
	T.check(not shown(c.St) and not shown(c.Key) and not shown(c.Bolt) and shown(path(c.Heart, "Glyph")) and not shown(heartShape),
		"vitals: ...the stamina row makes room and the heart badge shows '!'")
	T.check(sameColor(c.CardStroke.Color, Theme.Sign.Red, 0.01), "vitals: ...and the card's edge is red (kit-b U8: Sign red; was the neon red)")
	small = smallTexts(c.Vitals, 15)
	T.check(#small == 0, "vitals: the downed texts are readable too", table.concat(small, ", "))
	LocalPlayer:SetAttribute("Downed", false)
	advance(0.6)
	T.check(not shown(c.Notice) and shown(c.St) and shown(c.Key) and shown(c.Bolt) and shown(heartShape) and sameColor(c.CardStroke.Color, healthy, 0.01),
		"vitals: revived: the card is back to normal")

	-- 9. in a match the card keeps its place (the match panel lives top-left)
	LocalPlayer:SetAttribute("InMatch", true)
	KC().toClient("MatchState", KC().matchState({}))
	advance(1)
	local inMatch = rect(c.Vitals)
	local panel = path(c.Hud, "TopLeft.MatchPanel")
	T.check(close(inMatch.y1, box.y1, 1) and (panel == nil or not shown(panel) or not overlap(rect(panel), inMatch)), "vitals: in a match the card stays put, clear of the match panel")
	resetState()
	KC().flushErrors("polish vitals")
	KC().flushWarnings("polish vitals")
end)

----------------------------------------------------------------------------------------------------
-- phones and tablets
----------------------------------------------------------------------------------------------------
S.client_polish_vitals_mobile = guarded("client_polish_vitals_mobile", function()
	local mobile = playerGui():FindFirstChild("MobileControls")
	T.check(mobile ~= nil and mobile.Enabled, "vitals (phone): the touch controls are on screen (precondition)")
	resetState()
	for _, size in ipairs({ { 390, 844 }, { 844, 390 }, { 1024, 768 } }) do
		Mock.SetViewport(size[1], size[2])
		advance(1.2)
		for _, players in ipairs({ 0, 4 }) do
			if players > 0 then
				local list = {}
				for i = 1, players do
					list[i] = { UserId = (i == 1) and LocalPlayer.UserId or (7100 + i), Name = (i == 1) and LocalPlayer.Name or ("Friend" .. i) }
				end
				KC().toClient("PartyState", { PortalId = "Hard", DifficultyName = "Hard", Color = Color3.fromRGB(226, 150, 74), Players = list, Max = 4, Countdown = 9, Locked = true })
				advance(1.0)
			end
			local label = fmt("vitals (%dx%d%s)", size[1], size[2], players > 0 and ", 4-player party" or "")
			local c = card()
			if T.check(shown(c.Vitals) and shown(c.Card), label .. ": the card is shown") then
				local vp = Mock.Viewport
				local box = rect(c.Vitals)
				local k = scaleOf(c.Card)
				T.check(box.x0 >= 0 and box.x1 <= vp.X and box.y0 >= 0 and box.y1 <= vp.Y - (Mock.TopInset or 0), label .. ": inside the screen",
					fmt("%.0f,%.0f - %.0f,%.0f", box.x0, box.y0, box.x1, box.y1))
				local small = smallTexts(c.Vitals, 14)
				T.check(#small == 0 and c.HpText.TextSize * scaleOf(c.HpText) >= 14.4 - 0.01, label .. ": readable (>= 14 px, the HP number >= 14.4 px: hc-hud2's lower row, was 18)", table.concat(small, ", "))
				local outside = partsInside(c, 4 * k)
				T.check(#outside == 0, label .. ": every part stays inside the card's slot", table.concat(outside, ", "))
				local others = { { "NimbusMenu.MenuColumn", "the menu column" }, -- (bug batch 2 #1: the currency strips live top-right on every screen)
					{ "NimbusHud.TopRight.Currency", "the currency stack" }, { "NimbusHud.TopLeft.PartyPanel", "the party panel" } }
				for _, other in ipairs(others) do
					local o = path(playerGui(), other[1])
					if o and shown(o) then
						T.check(not overlap(box, rect(o)), label .. ": clear of " .. other[2])
					end
				end
				local hit = {}
				for _, d in ipairs(mobile:GetDescendants()) do
					if (d:IsA("TextButton") or d:IsA("ImageButton")) and shown(d) and overlap(rect(d), box) then
						hit[#hit + 1] = d.Name
					end
				end
				T.check(#hit == 0, label .. ": clear of the touch buttons", table.concat(hit, ", "))
				if players == 0 then
					slotChecks(c, label)
				end
				-- (Pitch 2 item 08 C, restated: a short screen took a flatter card with the dash key over both rows) one card on
				-- every screen: the card under its name tab fills the slot's bottom, and a touch screen has no dash key (DASH)
				-- (held-calls C10) a short landscape phone shows the slim bar; where its tag has no row (under the 4-player party
				-- panel) it is the bare bar (VG.SlimBare, 43 design px, no tab): the bar alone fills the slot
				local tabBox = c.Vitals:FindFirstChild("NameTab", true)
				local bare = math.abs(c.Vitals.Size.Y.Offset - 43) < 1
				-- (hc-hud fix round, review minor 7) the form each case must take, stated rather than read off the screen. (hc-hud2,
				-- owner decision 85: the smaller bar on the bottom edge keeps its tab under the 4-player party's panel at 844x390 too,
				-- it was bare there) the slim bar with its tab (66, was 76); the portrait phone and the tablet the card (104, was 128)
				local short = size[1] >= size[2] and size[2] <= 500
				local wantH = short and 66 or 104
				T.check(math.abs(c.Vitals.Size.Y.Offset - wantH) < 1, label .. ": the vitals take their form for this screen ("
					.. (wantH == 66 and "the slim bar with its tab" or "the card") .. ")",
					fmt("%.0f design px, want %d", c.Vitals.Size.Y.Offset, wantH))
				local under
				if bare then
					under = (tabBox == nil or not shown(tabBox)) and math.abs(rect(c.Card).y1 - box.y1) <= 1
				else
					under = tabBox ~= nil and math.abs(rect(c.Card).y1 - box.y1) <= 1 and rect(tabBox).y0 < rect(c.Card).y0
				end
				T.check(under and not shown(c.Key), label .. ": the card under its name tab fills the slot (" .. (bare and "the bare slim bar: no tab" or "its tab above it")
					.. "), no dash key on a touch screen", fmt("slot %.0f design px, card %.0f..%.0f, slot %.0f..%.0f, tab %s", c.Vitals.Size.Y.Offset,
					rect(c.Card).y0, rect(c.Card).y1, box.y0, box.y1, tabBox and (shown(tabBox) and fmt("%.0f..%.0f", rect(tabBox).y0, rect(tabBox).y1) or "hidden") or "none"))
			end
			if players > 0 then
				KC().toClient("PartyState", nil)
				advance(0.8)
			end
		end
	end
	Mock.SetViewport(390, 844)
	advance(0.8)
	KC().flushErrors("polish vitals phone")
	KC().flushWarnings("polish vitals phone")
end)

----------------------------------------------------------------------------------------------------
-- the match panel on touch screens (review: on landscape phones the token line, inset left of the tall Leave
-- button, ran into the timer "8:58" and covered the countdown numeral with "Get ready!")
----------------------------------------------------------------------------------------------------
-- the on-screen box of a label's TEXT (its alignment inside the label box), widened by `slack` for real fonts
-- (the mock measures a flat 0.5 em per character; FredokaOne digits run ~0.6 em)
local function textRect(label, slack)
	local r = rect(label)
	local b = label.TextBounds -- screen px (the mock's, like Roblox's, already under every UIScale)
	local w, h = b.X * (slack or 1), b.Y
	local ax = label.TextXAlignment
	local x0
	if ax == Enum.TextXAlignment.Right then
		x0 = r.x1 - w
	elseif ax == Enum.TextXAlignment.Center then
		x0 = (r.x0 + r.x1 - w) / 2
	else
		x0 = r.x0
	end
	local cy = (r.y0 + r.y1) / 2
	return { x0 = x0, y0 = cy - h / 2, x1 = x0 + w, y1 = cy + h / 2 }
end

S.client_polish_matchpanel_mobile = guarded("client_polish_matchpanel_mobile", function()
	local SLACK = 1.2
	resetState()
	for _, size in ipairs({ { 844, 390 }, { 667, 375 }, { 390, 844 }, { 1024, 768 } }) do
		Mock.SetViewport(size[1], size[2])
		advance(1.2)
		local label = fmt("match panel (%dx%d, touch)", size[1], size[2])
		LocalPlayer:SetAttribute("InMatch", true)
		KC().toClient("MatchState", KC().matchState({}))
		advance(1.5)
		local inner = path(playerGui(), "NimbusHud.TopLeft.MatchPanel.Content.Inner")
		local timer, tokens = path(inner, "Timer"), path(inner, "Tokens")
		local leave = inner and inner:FindFirstChild("LeaveMatch", true)
		local cp = path(inner, "CheckpointBar")
		if T.check(inner ~= nil and shown(timer) and shown(tokens) and leave ~= nil and shown(cp), label .. ": the timer, the token line, Leave and the checkpoint bar are shown") then
			local tt, kt = textRect(timer, SLACK), textRect(tokens, SLACK)
			T.check(tostring(tokens.Text):find("7 / 24", 1, true) ~= nil and kt.x0 >= tt.x1 + 4, -- (kit-b U9-8 A: "7 / 24")
				label .. ": the token count and the timer text never overlap (" .. SLACK .. "x the measured width)",
				fmt("'%s' ends at %.0f, '%s' starts at %.0f", timer.Text, tt.x1, tokens.Text, kt.x0))
			local ib = rect(inner)
			T.check(kt.x0 >= ib.x0 and kt.x1 <= ib.x1 + 1, label .. ": the token text stays inside the panel", fmt("%.0f-%.0f in %.0f-%.0f", kt.x0, kt.x1, ib.x0, ib.x1))
			local lb, cb, kb = rect(leave), rect(cp), rect(tokens)
			T.check(not overlap(kb, lb) and not overlap(kb, cb) and not overlap(tt, lb), label .. ": the token line is clear of the Leave button and the checkpoint bar (and the timer of Leave)",
				fmt("tokens y %.0f-%.0f, Leave y %.0f-%.0f, checkpoints from %.0f", kb.y0, kb.y1, lb.y0, lb.y1, cb.y0))
			-- (kit-b U9-8 minors: 44, the party Leave's thumb target, since both panels share one touch Leave; was 30)
			T.check(tokens.TextSize * scaleOf(tokens) >= 14 and timer.TextSize * scaleOf(timer) >= 14 and lb.y1 - lb.y0 >= 44,
				label .. ": readable (>= 14 px) with a thumb-sized Leave button", fmt("tokens %.1f px, Leave %.0f px tall", tokens.TextSize * scaleOf(tokens), lb.y1 - lb.y0))

			-- the pre-match countdown: the numeral (popping in at 1.7x) and "Get ready!"
			KC().toClient("MatchState", KC().matchState({ Phase = "Countdown", Seconds = 3, Checkpoint = 0, TokensCollected = 0 }))
			advance(0.05)
			local worst = math.huge
			local detail = ""
			for _ = 1, 4 do
				local nt, gt = textRect(timer, SLACK), textRect(tokens, SLACK)
				local gap = gt.x0 - nt.x1
				if gap < worst then
					worst = gap
					detail = fmt("'%s' x%.2f ends at %.0f, '%s' starts at %.0f", timer.Text, scaleOf(timer), nt.x1, tokens.Text, gt.x0)
				end
				advance(0.15)
			end
			T.check(tokens.Text == "Get ready!" and tonumber(timer.Text) ~= nil and worst >= 4, label .. ": the countdown numeral (pop included) stays clear of 'Get ready!'", detail)
		end
		LocalPlayer:SetAttribute("InMatch", false)
		KC().toClient("MatchState", nil)
		advance(1)
	end
	Mock.SetViewport(390, 844)
	advance(0.8)
	resetState()
	KC().flushErrors("polish match panel phone")
	KC().flushWarnings("polish match panel phone")
end)

return S
