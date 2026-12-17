-- smoke_hc_cards.lua: the held-calls lane `hc-cards` (I2, I6; wave 1c, .superpowers/held-calls/PLAN.md section 5; I6's own
-- plan: .superpowers/held-calls/PLAN_hc-cards_I6.md section 5). Both worlds (ARGS.context picks the half; the phone world
-- loads the client half); registered on its own hc(...) line in tools/smoke.py.
-- I6 (the owner's pick A: a green "+ Invite" block on the Obby party panel's title row, left of Leave, and at the right end
-- of the Dungeon party card's title row; SocialService's invite question asked once a session, the prompt on a tap):
--   hc_i6_mock_doubles        (client world) the mock's SocialService doubles (Mock.Invite: Can, Fail, Latency, CanCalls,
--                             PromptFail, Prompts; Mock.InviteReset): the default answer true, false, an error, a late
--                             answer, a bad argument, the prompt's record; Mock.Invite put back as it was found
--   hc_i6_invite_plank        (client world, a PC-built HUD; 1920x1080 and 1280x720) the question asked once a session; the
--                             Obby panel's InviteParty (green, the plus, left of Leave, Leave's height and centre, the title
--                             whole beside it, the panel's box unchanged); a click prompts once (a 0.8 s lock, no remote,
--                             a failed prompt raises nothing); hidden when full, when Max is reached and for the older
--                             payload; false / an error / a late answer (both cards follow it with no new state sent); the
--                             Dungeon card's InviteButton (the title row's right end, the full title whole beside it, the
--                             window's greens exactly Invite + Ready / Start, a click prompts once, a full party hides it,
--                             no party no block, nothing else in the window moves on PC); no Invite in a third place (the
--                             run card, the obby picker, the match panel); (stand-in fix round 2) at 683x700 and 1280x520
--                             (short windows that are not phones: Ready / Leave right under the title row) the Dungeon
--                             block shows, keeps 4 px of drawn air from Ready / Start and Leave, the floor list unchanged;
--                             (stand-in fix round 3) also at 640x650 and on the laptop screens 1366x768, 1536x864 and
--                             1600x900; at every PC size the Dungeon block's plus lies inside its face as the layout
--                             counts it (1 px or more above and below; the face from the frame's top to the lip pad,
--                             LipPx x scale; (stand-in fix round 6) as drawn, from the dock's 0.909 to 0.999 the plus
--                             starts 1.0 px under the frame's top, over the shine's lower row, and ends 0.6 px over the
--                             drawn 4 px lip at 1512x982, 1.3 px at 1920x1009: plusBand prints it); with the window left
--                             open (the W.inviteKey cache): a full party hides the block,
--                             a freed seat brings it back, a new floor moves the title, a resize to 683x700 keeps the air;
--                             (stand-in fix round 4, the owner's answers of 2026-12-17) also at 2560x1440 and 3840x2160 (the
--                             dock's 1.25), 1920x1009 and 1512x982 (0.909 to 0.999) and 1742x980 (0.907): the plus by the
--                             dock's scale band (plusBand: 9 px under 0.909; Lead's 18 px from 0.909 to 0.999, which may
--                             overlap the shine's lower row; from 1 the window's kit icons' cell with the shine whole) and,
--                             where the title row grows for it (1.25), the floor rows and the box's rows kept;
--                             (stand-in fix round 5) Floors, Party and the Footer the answer-false boxes at every size, the
--                             grown row's too; the block's kit drop shadow exactly where Finish.SmallBlock says (the owner
--                             keeps it at 1.25); plusBand also prints the face under the plus over the drawn lip
--   hc_i6_invite_plank_phone  (phone world, a touch-built HUD; 844x390, 896x414, 640x360, 667x375, 568x320, 390x844,
--                             360x640, a 1024x768 touch tablet, a 700x800 touch window, a 768x1024 portrait tablet and
--                             (stand-in fix round 3) a 1024x600 touch tablet; the Dungeon block's plus inside its face) the
--                             Obby block >= 44 px with its text >= 14.4 px, no two
--                             of Icon / Title / Invite / Leave / Change overlapping, the title "SKY OBBY" or "OBBY" whole,
--                             the panel's box unchanged; it must show for a party of 2 of 4 at every size but 568x320; the
--                             slim bar keeps off the pad's panel at 844x390 and 896x414 (PLAN 4223); the Dungeon block on a
--                             56 px title row, the title one of the ladder's forms, Ready / Leave whole in the box and >= 44
--                             px, every row whose top is in the box whole; it must show at every size but 568x320 (there
--                             the box is today's); a tap prompts once; full parties hide both; one info line per size with
--                             the rows the box shows (T B F C M) and the floor list's whole rows with and without the block;
--                             the Dungeon block's drawn box keeps 4 px from Ready / Start's and Leave's (edges as drawn);
--                             (stand-in fix round 4, the owner's Q6 = (c)) on a touch screen that is not a phone (the tablets,
--                             1366x1024 and the touch windows 700x800 / 500x600 too) the block on the Ready / Leave row's free
--                             end: the title row is the answer-false row, the box shows the same rows (500x600 printed: its
--                             46 px Ready / Leave row grows 9 design px for the 44 px block), the floor rows kept, the own
--                             member row in view wherever it is without the block;
--                             (stand-in fix round 5, the owner's answers of 2026-12-17) + touch screens with no keyboard at
--                             the dock's 1.0 / 1.25 (1920x1080, 2560x1440): there the block is Ready / Leave's height; on the
--                             tablets the 44 px block; its text Ready / Leave's size (16 px at 0.8); Roblox's touch
--                             controls (the jump button over the row's free end) hidden while it shows; the kit shadow rule;
--                             (stand-in fix round 6, the owner's Q5 of 2026-12-17) on the Ready / Leave row the block has
--                             the kit's full frame and lip as Ready / Start and Leave draw them, its word on their line
--                             (0.5 px); every title-row block (PC, phones) slim, edge 2 / lip 4 (both names); at 1920x1080 /
--                             2560x1440 touch the 44 px lines chosen by the screen, so Ready / Leave under 44 px fails there
--   hc_i6_hidden_same         (client world) and
--   hc_i6_hidden_same_phone   (phone world): "same as base" (green on e0e040b0 by design): with the answer false, with an
--                             error, and with a full party under true, both cards' boxes and texts at the scenario's sizes
--                             equal the record taken on e0e040b0 (tools/fixtures/hc_cards_i6_base_pc.txt /
--                             hc_cards_i6_base_phone.txt), and a copy of the record with one number moved 3 px reads as
--                             different. Boxes are recorded relative to their card (the panel's Root, the Dungeon window's
--                             holder), so the card's place on the screen (the menu column, the dock) is not in the record.
-- The records: record mode (NC_HC_CARDS_I6_RECORD=1 for one command) makes the two hidden_same scenarios write the
-- scratch files <record>.new and FAIL; the builder moves each scratch file onto its record by hand, on the base only. No
-- check ever writes a record. hc_i6_mock_doubles, hc_i6_invite_plank and hc_i6_invite_plank_phone fail on e0e040b0
-- (evidence\cards\I6_red_on_base.log). Every line is guarded: a missing double, hook or block is a FAIL line, never a Lua
-- error. Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input, the windows, the warn function
-- and Mock.Invite are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

local RECORD_VAR = "NC_HC_CARDS_I6_RECORD"
local RECORD_PC = "tools/fixtures/hc_cards_i6_base_pc.txt"
local RECORD_PHONE = "tools/fixtures/hc_cards_i6_base_phone.txt"

local function recordMode()
	return type(os) == "table" and type(os.getenv) == "function" and os.getenv(RECORD_VAR) == "1"
end

-- a record as lines (CRLF read as LF), or nil (read only)
local function readLines(path)
	local fh = io.open(path, "rb")
	if not fh then
		return nil
	end
	local text = (fh:read("*a") or ""):gsub("\r\n", "\n")
	fh:close()
	if text ~= "" and text:sub(-1) ~= "\n" then
		text = text .. "\n"
	end
	local out = {}
	for line in text:gmatch("([^\n]*)\n") do
		out[#out + 1] = line
	end
	return out
end

-- the file's one writing open: record mode writes the scratch file beside the record, never the record
local function writeScratch(record, lines)
	if not recordMode() then
		return false, "record mode is off"
	end
	local path = record .. ".new"
	local fh = io.open(path, "wb")
	if not fh then
		return false, "could not write " .. path
	end
	fh:write(table.concat(lines, "\n") .. "\n")
	fh:close()
	return true, path
end

local function sameLines(want, got)
	local diffs = {}
	for i = 1, math.max(#want, #got) do
		if want[i] ~= got[i] then
			diffs[#diffs + 1] = fmt("line %d: record %s | now %s", i, tostring(want[i]), tostring(got[i]))
			if #diffs >= 4 then
				break
			end
		end
	end
	return #diffs == 0, table.concat(diffs, " ;; ")
end

local function serverScenarios()
	local S = {}
	return S
end

-- (held-calls I2 cards stage, PLAN_hc-cards_I2cards.md section 5) the stage's own checks, in a function of their own (the
-- client half's locals stay under the limit); E = the client half's helpers (rect, shown, at, the Dungeon window's
-- openers and readers, ...)
local function c3Scenarios(S, E)
	local KC = _G.KC
	local C3 = { E = E }
	------------------------------------------------------------------------------------------------------------------
	-- the I6 seam (the owner's answer of 2026-12-18, PLAN_hc-cards_I2cards.md 5.3): on the Ready / Leave row the + Invite
	-- block is drawn after Leave (Invite.ZIndex > Leave.ZIndex), so Leave's drop shadow goes under the block's edge. Red on
	-- 510a6542 (z 1 = z 1: the block made first, Leave painted over its edge). Mutant M-I6: the ZIndex line removed
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_seam_on_top = guarded("hc_i6_seam_on_top", function()
		local sizes = { { 1024, 600 }, { 1024, 768 }, { 768, 1024 }, { 1366, 1024 }, { 500, 600 }, { 700, 800 }, { 1920, 1080 }, { 2560, 1440 } }
		local cases = 0
		for _, sz in ipairs(sizes) do
			for _, view in ipairs({ "party", "leader" }) do
				E.at(sz[1], sz[2], true, "hc_i6_seam_on_top dungeon:" .. view, function(tag)
					E.openDungeon(view)
					local c = E.dungeonCard()
					local inv = c and c.Invite
					if T.check(inv ~= nil and inv.Parent ~= nil and inv.Parent.Name == "Buttons" and c.Leave ~= nil,
						tag .. ": the + Invite block is on the Ready / Leave row (Buttons), beside Leave", inv and inv.Parent and inv.Parent.Name or "no block") then
						cases = cases + 1
						T.check(inv.ZIndex > c.Leave.ZIndex, tag .. ": the block is drawn after Leave (Invite.ZIndex > Leave.ZIndex): Leave's drop shadow goes under the block's edge",
							fmt("Invite z %d, Leave z %d", inv.ZIndex, c.Leave.ZIndex))
						local li, lv = E.rect(inv), E.rect(c.Leave)
						T.check(li.X >= lv.R and math.abs((li.Y + li.B) / 2 - (lv.Y + lv.B) / 2) < 0.6,
							tag .. ": the boxes as placed by hand: the block right of Leave, on Leave's centre line", E.show(li) .. " / " .. E.show(lv))
					end
					E.closeDungeon()
				end)
			end
		end
		T.check(cases == #sizes * 2, "hc_i6_seam_on_top: the block is on the Ready / Leave row in all 16 cases (the check never passes empty)", fmt("%d of %d", cases, #sizes * 2))
		KC.flushErrors("hc_i6_seam_on_top")
		KC.flushWarnings("hc_i6_seam_on_top")
	end)
	return C3
end

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local lp = game:GetService("Players").LocalPlayer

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
	local function overlap(a, b)
		return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
	end
	local function inside(a, b, tol)
		tol = tol or 0.5
		return a.X >= b.X - tol and a.R <= b.R + tol and a.Y >= b.Y - tol and a.B <= b.B + tol
	end
	local function grow(r, d)
		return { X = r.X - d, Y = r.Y - d, R = r.R + d, B = r.B + d }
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
	-- the product of the UIScales on an object and every GuiObject above it (screen px per design px)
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
	local function capsOf(label)
		local Theme = shared("Theme")
		local role = label:GetAttribute("FontRole")
		local text = tostring(label.Text)
		if Theme and role and Theme.CapsRoles and Theme.CapsRoles[role] then
			text = Theme.Caps(text)
		end
		return text
	end
	-- Theme.Measure at real widths for one-line texts (the mock's is a flat 0.5 em): the cards then fit their words as in
	-- Roblox. Returns the function that puts the mock's back (smoke_kitb_ui.lua U8.measureReal's rule)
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
	-- a label's text width at its real width, screen px
	local function realW(label)
		local Theme = shared("Theme")
		local font = Theme and Theme.FontOf(label) or label.Font
		return SmokeCommon.RealWidth(capsOf(label), label.TextSize * scaleOf(label), font, true) or label.TextBounds.X
	end
	-- a one-line text reads whole at its real width in its padded box (and is not cut to "...")
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local w = realW(label)
		local text = tostring(label.Text)
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", capsOf(label), w, inner)
	end
	-- a one-line label's ink at its real width (screen px), placed by its padding and its TextXAlignment
	local function inkBox(label)
		local k = scaleOf(label)
		local r = rect(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local l = r.X + (pad and pad.PaddingLeft.Offset * k or 0)
		local rr = r.R - (pad and pad.PaddingRight.Offset * k or 0)
		local w = realW(label)
		local x
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			x = l
		elseif label.TextXAlignment == Enum.TextXAlignment.Right then
			x = rr - w
		else
			x = (l + rr) / 2 - w / 2
		end
		return { X = x, Y = r.Y, R = x + w, B = r.B }
	end
	-- a kit B block's drawn box: its frame and its wood edge drawn outside it (attribute EdgePx, design px; (stand-in fix
	-- round 1) a block without the attribute draws the kit's own edge, CloudUI.SignMetrics.Edge, as CloudUI.Button does:
	-- the Dungeon's Ready / Start / Leave carry none, and 0 let a drawn overlap with them pass)
	-- (stand-in fix round 2) the edge as the kit draws it: CloudUI.SignBlock snaps it to whole screen px
	-- (PixelIcon.WholeStroke: an EdgePx 2 at scale 0.8 draws 2 px, not 1.6), so the SignEdge stroke's own thickness, else
	-- PixelIcon.Px of the design edge
	local function drawn(button)
		local s = scaleOf(button)
		local stroke = button:FindFirstChild("SignEdge")
		local e
		if stroke and stroke:IsA("UIStroke") and stroke.Thickness > 0 then
			e = stroke.Thickness * s
		else
			local CUI = client("UI/CloudUI")
			local PI = shared("PixelIcon")
			local kitEdge = (CUI and CUI.SignMetrics and tonumber(CUI.SignMetrics.Edge)) or 5
			local n = tonumber(button:GetAttribute("EdgePx")) or kitEdge
			e = ((PI and type(PI.Px) == "function") and PI.Px(n, s) or n) * s
		end
		return grow(rect(button), e)
	end
	-- the kit's green (smoke_kitb_ui.lua U8.green / U8.faceOf)
	local function faceOf(button)
		if button.BackgroundTransparency < 0.5 then
			return button.BackgroundColor3
		end
		local face = button:FindFirstChild("Face", true)
		if face and face:IsA("GuiObject") and face.BackgroundTransparency < 0.5 then
			return face.BackgroundColor3
		end
		return nil
	end
	local function sameColor(a, b)
		return typeof(a) == "Color3" and typeof(b) == "Color3" and math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004
			and math.abs(a.B - b.B) < 0.004
	end
	local function isGreen(c)
		local Sign = shared("Theme").Sign
		return c ~= nil and (sameColor(c, Sign.Grass) or sameColor(c, Sign.GrassLip) or (c.G > c.R + 0.2 and c.G > c.B + 0.2))
	end
	local function greens(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and isGreen(faceOf(d)) then
				out[#out + 1] = d.Name
			end
		end
		table.sort(out)
		return out
	end
	local function plusLead(button)
		local icon = button and button:FindFirstChild("LeadIcon")
		return icon ~= nil and icon:GetAttribute("PixelIcon") == "plus" and shown(icon)
	end

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController",
			"Controllers/DungeonController", "Controllers/ObbyController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		local MMC = client("Controllers/MainMenuController")
		if MMC and type(MMC.CloseWindows) == "function" then
			pcall(MMC.CloseWindows)
		end
		KC.advance(0.4)
	end
	local DGN_EMPTY = { Parties = {}, Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 } }
	-- runs fn(tag) at a screen size and input in the lobby (no match, no battle, no party, every window closed), with
	-- Theme.Measure at real widths from before the screen changes, so the HUD and the windows lay out as in Roblox
	local function at(w, h, touch, label, fn)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local restore = measureReal()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		KC.advance(1.2)
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		restore()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	------------------------------------------------------------------------------------------------------------------
	-- the invite answer (the mock's doubles, the HUD's hook): nil-safe on a base that has neither
	------------------------------------------------------------------------------------------------------------------
	local function hud()
		return client("Controllers/HudController")
	end
	local function inv()
		return rawget(Mock, "Invite")
	end
	local function hasHook()
		local H = hud()
		return H ~= nil and type(H._inviteAsk) == "function"
	end
	-- the answer to give from now on (knobs: Can, Fail, Latency), then the HUD asks again (no hook: nothing happens)
	local function answer(knobs)
		local I = inv()
		if type(I) == "table" then
			for k, v in pairs(knobs or {}) do
				I[k] = v
			end
		end
		local H = hud()
		if H and type(H._inviteAsk) == "function" then
			pcall(H._inviteAsk)
		end
		KC.advance(0.4)
	end
	-- the world goes on with the default answer (true), asked again
	local function settle(name)
		if type(rawget(Mock, "InviteReset")) == "function" then
			pcall(Mock.InviteReset)
		end
		local H = hud()
		if H and type(H._inviteAsk) == "function" then
			pcall(H._inviteAsk)
		end
		KC.advance(0.4)
		KC.flushErrors(name)
		KC.flushWarnings(name)
	end
	local function prompts()
		local I = inv()
		return (type(I) == "table" and type(I.Prompts) == "table") and #I.Prompts or -1
	end

	------------------------------------------------------------------------------------------------------------------
	-- the two cards
	------------------------------------------------------------------------------------------------------------------
	local LONG = { "BuddyBuilderMaster77", "MegaWolfWarrior_2009", "QuietFallenFriend_01" }
	-- the obby's party payload (the server's PortalService.buildPartyState shape): n of max players, me first, the leader
	-- me or Buddy (77); long: the others' 20-character names (two rows of chips); old: the older payload (no Level)
	local function obbyState(n, max, leader, long, old)
		local players = { { UserId = lp.UserId, Name = lp.Name } }
		for i = 2, n do
			players[i] = { UserId = 75 + i, Name = long and LONG[i - 1] or (i == 2 and "Buddy" or ("Pal" .. i)) }
		end
		local s = { PortalId = "Obby", Level = "Medium", Stars = 2, DifficultyName = "Medium", LeaderUserId = leader and lp.UserId or 77,
			Players = players, Max = max, Locked = true }
		if old then
			s.Level = nil
			s.PortalId = "Medium"
			s.LeaderUserId = nil
		end
		return s
	end
	local function sendObby(n, max, leader, long, old)
		KC.toClient("PartyState", obbyState(n, max, leader, long, old))
		lp:SetAttribute("PortalLocked", "Obby")
		KC.advance(1.2)
	end
	local function obbyCard()
		local g = pg():FindFirstChild("NimbusHud")
		local panel = g and g:FindFirstChild("PartyPanel", true)
		if not panel then
			return nil
		end
		local inner = panel:FindFirstChild("Inner", true)
		local c = { Root = panel, Inner = inner }
		for _, n in ipairs({ "Icon", "Title", "LeaveParty", "InviteParty", "Status", "Count", "Players", "Level", "ChangeLevel" }) do
			c[n] = inner and inner:FindFirstChild(n) or nil
		end
		return c
	end
	local function inviteShown(btn)
		return btn ~= nil and btn:IsA("GuiButton") and shown(btn) and btn.AbsoluteSize.X > 0
	end

	-- the Dungeon window with a party: party (a member of 2, floor 3), leader (3 members, floor 4), full (a member of 4,
	-- Max 4), none (no party); the payloads of tools/dump_gui.lua's DGC.dungeon
	local function dungeonLobby(view)
		local me = lp.UserId
		local lobby = { Parties = { { Leader = 501, LeaderName = "StormChaser", Floor = 3, Count = 2, Max = 4, Open = true, InRun = false } },
			Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 }, Max = 4 }
		if view == "party" then
			lobby.Mine = { Leader = 501, Floor = 3, Members = { { UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
				{ UserId = me, Name = lp.Name, Ready = false, Power = 310 } } }
		elseif view == "leader" then
			lobby.Mine = { Leader = me, Floor = 4, Countdown = 24, Members = { { UserId = me, Name = lp.Name, Ready = true, Power = 310 },
				{ UserId = 501, Name = "StormChaser", Ready = true, Power = 420 }, { UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 } } }
		elseif view == "full" then
			lobby.Mine = { Leader = 501, Floor = 3, Members = { { UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
				{ UserId = me, Name = lp.Name, Ready = false, Power = 310 }, { UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 },
				{ UserId = 503, Name = "PuddleFan", Ready = true, Power = 260 } } }
		end
		return lobby
	end
	local function openDungeon(view)
		KC.toClient("DungeonState", "Lobby", dungeonLobby(view))
		KC.advance(0.3)
		local DC = client("Controllers/DungeonController")
		if DC and type(DC.IsOpen) == "function" and DC.IsOpen() then
			KC.advance(0.6) -- the window's tick rebuilds the box
			return
		end
		KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
		KC.advance(1.5)
	end
	local function closeDungeon()
		local DC = client("Controllers/DungeonController")
		if DC and type(DC.Close) == "function" then
			pcall(DC.Close)
		end
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		KC.advance(0.6)
	end
	local ROW_LETTER = { Title = "T", Buttons = "B", Countdown = "C", TeamFaces = "F" }
	local function dungeonCard()
		local g = pg():FindFirstChild("NimbusDungeon")
		local holder = g and g:FindFirstChild("Window_Dungeon", true)
		local party = holder and holder:FindFirstChild("Party", true)
		if not (holder and party and party:IsA("ScrollingFrame")) then
			return nil
		end
		local c = { Gui = g, Holder = holder, Party = party, Floors = holder:FindFirstChild("Floors", true), Footer = holder:FindFirstChild("Footer", true) }
		c.Content = party.Parent
		c.Title = party:FindFirstChild("Title")
		c.Invite = party:FindFirstChild("InviteButton", true)
		c.Buttons = party:FindFirstChild("Buttons")
		c.Ready = c.Buttons and (c.Buttons:FindFirstChild("ReadyButton") or c.Buttons:FindFirstChild("StartButton"))
		c.Leave = c.Buttons and c.Buttons:FindFirstChild("LeaveButton")
		c.Countdown = party:FindFirstChild("Countdown")
		local rows = {}
		for _, d in ipairs(party:GetChildren()) do
			if d:IsA("GuiObject") and d.Visible and d.LayoutOrder > 0 then
				rows[#rows + 1] = d
			end
		end
		table.sort(rows, function(a, b)
			if a.LayoutOrder ~= b.LayoutOrder then
				return a.LayoutOrder < b.LayoutOrder
			end
			return a.Name < b.Name
		end)
		c.Rows = rows
		return c
	end
	local function rowLetter(d)
		return ROW_LETTER[d.Name] or (d.Name:match("^Member") and "M") or (d.Name:match("^Open") and "O") or (d.LayoutOrder == 2 and "F") or "?"
	end
	-- the rows the box shows whole (their top inside the box): "T B F C M ..."
	local function rowsShown(c)
		local box = rect(c.Party)
		local out = {}
		for _, d in ipairs(c.Rows) do
			local r = rect(d)
			if r.Y < box.B - 0.5 then
				out[#out + 1] = rowLetter(d)
			end
		end
		return table.concat(out, " ")
	end
	-- every row whose top is in the box is whole in it -> ok, what was cut
	local function rowsWhole(c)
		local box = rect(c.Party)
		local cut = {}
		for _, d in ipairs(c.Rows) do
			local r = rect(d)
			if r.Y < box.B - 0.5 and r.B > box.B + 0.5 then
				cut[#cut + 1] = d.Name .. " " .. show(r)
			end
		end
		return #cut == 0, table.concat(cut, "; ") .. " | box " .. show(box)
	end
	-- the floor list's whole rows (its 8 px top pad, rows of ROW_H / ROW_H_SHORT and a 6 px gap: W.listAndAvail's rule)
	local function floorRows(c)
		local f = c and c.Floors
		if not f then
			return -1
		end
		local s = scaleOf(f)
		local rowH
		for _, d in ipairs(f:GetChildren()) do
			if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.Y > 0 then
				rowH = d.AbsoluteSize.Y / s
				break
			end
		end
		if not rowH then
			return 0
		end
		return math.max(0, math.floor((f.AbsoluteSize.Y / s - 8 + 0.5) / (rowH + 6)))
	end
	-- (stand-in fix round 2) Invite, Ready / Start and Leave: no two overlap, and the block's drawn box keeps 4 px of air
	-- from the drawn Ready / Start and Leave (the Obby panel's planks' rule: two wood edges never join into one). Every
	-- size where the block shows runs it: a short layout (designH < 560) puts Ready / Leave right under the title row on
	-- a phone and off one (a half-snapped laptop window, a short desktop or touch window) alike
	local function blockAir(vt, b, c)
		local clash = {}
		for _, p in ipairs({ { "Invite/" .. c.Ready.Name, drawn(b), drawn(c.Ready) }, { "Invite/Leave", drawn(b), drawn(c.Leave) },
			{ c.Ready.Name .. "/Leave", rect(c.Ready), rect(c.Leave) } }) do
			if overlap(p[2], p[3]) then
				clash[#clash + 1] = p[1]
			end
		end
		T.check(#clash == 0, vt .. ": Invite, " .. c.Ready.Name .. " and Leave: no two overlap", table.concat(clash, "; "))
		for _, o in ipairs({ c.Ready, c.Leave }) do
			local bd, od = drawn(b), drawn(o)
			local air = math.max(od.X - bd.R, bd.X - od.R, od.Y - bd.B, bd.Y - od.B)
			T.check(air >= 4 - 0.01, vt .. ": the block's drawn box keeps 4 px or more from " .. o.Name .. "'s",
				fmt("block %s, %s %s, air %.1f", show(bd), o.Name, show(od), air))
		end
	end
	-- (stand-in fix round 3) the Dungeon block's plus lies inside the block's face (its frame less the lip pad, the
	-- block's UIPadding bottom: the design lip times the scale) with 1 screen px or more of face above and below its cells,
	-- so the wood edge (drawn outside the frame) stays whole. At the dock's 0.8 an 18 px plus in the PC row's 17.6 px face
	-- started 1 px above the face (gate 3, so_g3look_measure_pcplus.txt).
	-- (stand-in fix round 5, honest wording, the owner's answers of 2026-12-17) what this does NOT promise: the face's
	-- shine line whole, or 1 px over the lip as the kit draws it. The face counted here starts at the frame's top, and the
	-- 2 px shine is part of it: from the dock's 0.909 to 0.999 the 18 px plus starts 1.0 px under the frame's top, so it
	-- covers the shine's lower row (owner Q7: kept). The kit draws the lip as round(4 x scale) whole px, which can be
	-- taller than the pad: at 1512x982 (0.909) the drawn lip is 4 px (the pad 3.64), so the plus sits 0.6 px over the
	-- drawn lip; at 1920x1009 (0.934), 1.3 px (render measures, WAVE fix round 5). plusBand prints both numbers at
	-- every PC size; at the dock's 1 or more plusBand checks the shine whole above the plus
	local function plusInFace(vt, b)
		local icon = b and b:FindFirstChild("LeadIcon")
		local y0, y1 = math.huge, -math.huge
		for _, d in ipairs(icon and icon:GetDescendants() or {}) do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and d.AbsoluteSize.Y > 0 and d.AbsoluteSize.X > 0 then
				local r = rect(d)
				y0, y1 = math.min(y0, r.Y), math.max(y1, r.B)
			end
		end
		if not T.check(y1 > y0, vt .. ": (setup) the plus's cells are drawn") then
			return
		end
		local fr = rect(b)
		local pad = b:FindFirstChildOfClass("UIPadding")
		local lip = pad and pad.PaddingBottom.Offset * scaleOf(b) or 0
		local top, bottom = y0 - fr.Y, (fr.B - lip) - y1
		T.check(top >= 1 - 0.01 and bottom >= 1 - 0.01, vt .. ": the plus lies inside the block's face with 1 px or more above and below it",
			fmt("face %.1f..%.1f (lip %.1f), plus %.1f..%.1f (%.1f px): top %.1f, bottom %.1f", fr.Y, fr.B - lip, lip, y0, y1, y1 - y0, top, bottom))
	end
	-- (stand-in fix round 5, the owner's answer of 2026-12-17: KEEP the kit drop shadow) the Dungeon block casts the kit's
	-- shadow exactly where the kit's rule says (SignKit: a block Theme.Finish.SmallBlock (30) design px tall or more): the
	-- 31 px title-row block at the dock's 1.25 and the 44 px touch blocks do, the 26 px PC block does not. No NoShadow on it
	local function shadowRule(vt, b)
		local Theme = shared("Theme")
		local small = Theme and Theme.Finish and tonumber(Theme.Finish.SmallBlock) or 30
		local tall = b.Size.Y.Scale == 0 and b.Size.Y.Offset or (b.AbsoluteSize.Y / scaleOf(b))
		local sh = b:FindFirstChild("FinishShadow")
		local casts = sh ~= nil and sh.Visible and b:GetAttribute("NoShadow") ~= true
		local want = tall >= small - 1e-6
		T.check(casts == want, vt .. ": the block casts the kit's drop shadow exactly when it is Finish.SmallBlock design px tall or more (owner 2026-12-17: keep it at 1.25)",
			fmt("block %.1f design px (SmallBlock %d), FinishShadow %s, NoShadow %s", tall, small, sh and (sh.Visible and "shown" or "hidden") or "none",
				tostring(b:GetAttribute("NoShadow"))))
	end
	-- (stand-in fix round 4, the owner's answers of 2026-12-17, Q7) the Dungeon block's plus by the dock's scale band. Its
	-- screen cell (the icon's CellPx), its drawn height, the face's shine (FinishShine) above it and the window's kit icons'
	-- cells (the member rows' READY ticks, 18 px icons as the plus is) are printed at every PC size. Bands:
	--   under 0.909 (laptops, 0.8 to 0.9: 1280x720 .. 1742x980)  the one-cell 9 px plus inside the 26 px row's face
	--   0.909 to 0.999 (1512x982, 1920x1009, 1680x1050)             PixelIcon.Lead's 18 px plus, 1 px or more of the layout's
	--                                                              face above and below (the face counts from the frame's
	--                                                              top, with the lip pad, LipPx x scale, below). As drawn
	--                                                              (stand-in fix round 6, the round-5 renders) it starts
	--                                                              1.0 px under the frame's top, over the 2 px shine's lower
	--                                                              row (owner Q7: kept), and ends 0.6 px over the drawn 4 px
	--                                                              lip at 1512x982 and 1.3 px at 1920x1009. Printed, not a
	--                                                              failure
	--   1 and up (1920x1080; 1.25 at 1440p and 4K)                 the full-size plus: the cell of the window's other kit
	--                                                              icons (2 px at 1, 3 px = 27 px at 1.25) with the shine
	--                                                              whole above it; the row grows where the face is too short
	local function plusBand(vt, b, c)
		local k = scaleOf(b)
		local icon = b and b:FindFirstChild("LeadIcon")
		local cell, y0, y1 = nil, math.huge, -math.huge
		for _, d in ipairs(icon and icon:GetDescendants() or {}) do
			if tonumber(d:GetAttribute("CellPx")) and d:GetAttribute("PixelIcon") == "plus" then
				cell = tonumber(d:GetAttribute("CellPx"))
			end
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and d.AbsoluteSize.Y > 0 and d.AbsoluteSize.X > 0 then
				local r = rect(d)
				y0, y1 = math.min(y0, r.Y), math.max(y1, r.B)
			end
		end
		if not T.check(cell ~= nil and y1 > y0, vt .. ": (setup) the plus's cells are drawn (CellPx)") then
			return
		end
		local ref, all = nil, {}
		for _, d in ipairs(c.Gui:GetDescendants()) do
			local cp, name = tonumber(d:GetAttribute("CellPx")), d:GetAttribute("PixelIcon")
			if cp and name and not d:IsDescendantOf(b) and shown(d) then
				all[#all + 1] = tostring(name) .. "=" .. cp
				local inRow, cur = false, d.Parent
				for _ = 1, 3 do
					if cur and tostring(cur.Name):match("^Member") then
						inRow = true
					end
					cur = cur and cur.Parent
				end
				if (name == "check" or name == "hourglass") and inRow then
					ref = ref or cp
				end
			end
		end
		table.sort(all)
		local shine = b:FindFirstChild("FinishShine")
		local sh = shine and rect(shine)
		local overlap = sh and math.max(0, sh.B - y0) or -1
		-- (stand-in fix round 5, honest wording) the face under the plus as the kit draws the lip: round(LipPx x scale)
		-- whole screen px (PixelIcon.Px), not the pad's LipPx x scale that plusInFace counts
		local fr = rect(b)
		local lipD = tonumber(b:GetAttribute("LipPx")) or 4
		local lipPx = math.max(1, math.floor(lipD * k + 0.5))
		T.info(fmt("%s: dock scale %.3f, block %.1f px tall, the plus %.1f px (cell %d px), the shine %s (the plus over it %.1f px); under the plus %.1f px of face over the drawn %d px lip; the member rows' READY ticks' cell %s px; the window's icons: %s",
			vt, k, b.AbsoluteSize.Y, y1 - y0, cell, sh and fmt("%.1f px", sh.B - sh.Y) or "none", overlap, (fr.B - lipPx) - y1, lipPx, tostring(ref), table.concat(all, " ")))
		if k < 0.909 then
			T.check(cell == 1 and math.abs((y1 - y0) - 9) < 0.6, vt .. ": (dock scale under 0.909, a laptop) the plus is the one-cell 9 px plus (owner Q7 2026-12-17, as built in round 3)",
				fmt("%.1f px, cell %d", y1 - y0, cell))
		elseif k < 1 - 1e-4 then
			T.check(cell == 2 and math.abs((y1 - y0) - 18) < 0.6, vt .. ": (dock scale 0.909 to 0.999) the plus is PixelIcon.Lead's 18 px plus (owner Q7 2026-12-17: kept; it may overlap the shine's lower row)",
				fmt("%.1f px, cell %d", y1 - y0, cell))
		else
			T.check(ref ~= nil and cell == ref, vt .. ": (dock scale 1 or more) the plus's cell is the window's kit icons' cell (the member rows' READY ticks)",
				fmt("plus cell %d, READY ticks' cell %s", cell, tostring(ref)))
			T.check(sh ~= nil and y0 >= sh.B - 0.01, vt .. ": (dock scale 1 or more) the face's shine is whole above the plus",
				fmt("shine %s, plus top %.1f", show(sh), y0))
		end
	end
	-- (stand-in fix round 6, the owner's answer Q5 of 2026-12-17) a kit block's weight as drawn: its wood edge (the SignEdge
	-- stroke, screen px), its lip (the Lip frame's height, screen px), the design lip its label sits over (the LipPad's
	-- PaddingBottom) and the vertical centre of its label's text area (the frame less its UIPadding top and bottom: the
	-- line the word is centred on)
	local function weightOf(o)
		local k = scaleOf(o)
		local r = rect(o)
		local st = o:FindFirstChild("SignEdge")
		local lip = o:FindFirstChild("Lip")
		local pad = o:FindFirstChildOfClass("UIPadding")
		local top, bot = pad and pad.PaddingTop.Offset or 0, pad and pad.PaddingBottom.Offset or 0
		return {
			Edge = (st and st:IsA("UIStroke")) and st.Thickness * k or 0,
			Lip = (lip and lip:IsA("GuiObject") and lip.Visible) and lip.AbsoluteSize.Y or 0,
			LipPad = bot,
			Mid = ((r.Y + top * k) + (r.B - bot * k)) / 2,
		}
	end
	-- (stand-in fix round 6, owner Q5) on the Ready / Leave row (touch screens that are not phones, Q6 (c)) the block has the
	-- kit's FULL frame and lip, as Ready / Start and Leave draw them (the kit's edge 5 / lip 8 design px; the finish and the
	-- shadow are shadowRule's): the same drawn edge, the same drawn lip, so its word sits on the same line as "Ready" /
	-- "Leave" (the text area's centre within 0.5 px) and the row reads as one row of buttons
	local function fullFrame(vt, b, c)
		local wb = weightOf(b)
		for _, o in ipairs({ c.Ready, c.Leave }) do
			local wo = weightOf(o)
			T.check(wo.Edge > 0 and math.abs(wb.Edge - wo.Edge) < 0.05 and math.abs(wb.Lip - wo.Lip) < 0.05 and wb.LipPad == wo.LipPad,
				vt .. ": (Q5) the block has the kit's full frame and lip, as " .. o.Name .. " draws them (owner 2026-12-17)",
				fmt("edge %.1f / %.1f px, lip %.1f / %.1f px, lip pad %s / %s design", wb.Edge, wo.Edge, wb.Lip, wo.Lip, tostring(wb.LipPad), tostring(wo.LipPad)))
			T.check(math.abs(wb.Mid - wo.Mid) <= 0.5, vt .. ": (Q5) the block's word lines up with " .. o.Name .. "'s (the text's centre line, 0.5 px)",
				fmt("block %.2f, %s %.2f: step %+.2f px", wb.Mid, o.Name, wo.Mid, wb.Mid - wo.Mid))
		end
	end
	-- (stand-in fix round 6, owner Q5: "the PC title-row Invite stays slim as built") a block on the title row (PC; phones,
	-- Q1's scope, keep the title row too) draws the HUD's small-block weight, edge 2 / lip 4 design px (DungeonController's
	-- K.INVITE_EDGE / K.INVITE_LIP), as whole screen px (PixelIcon.Px), not the kit's 5 / 8
	local function slimRule(vt, b)
		local k = scaleOf(b)
		local PI = shared("PixelIcon")
		local function px(n)
			return ((PI and type(PI.Px) == "function") and PI.Px(n, k) or n) * k
		end
		local w = weightOf(b)
		T.check(b:GetAttribute("EdgePx") == 2 and b:GetAttribute("LipPx") == 4 and math.abs(w.Edge - px(2)) < 0.05 and math.abs(w.Lip - px(4)) < 0.05,
			vt .. ": (Q5) the title-row block keeps the slim weight, edge 2 / lip 4 (owner 2026-12-17: the PC title-row Invite as built)",
			fmt("EdgePx %s, LipPx %s; drawn edge %.1f px, lip %.1f px", tostring(b:GetAttribute("EdgePx")), tostring(b:GetAttribute("LipPx")), w.Edge, w.Lip))
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_mock_doubles
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_mock_doubles = guarded("hc_i6_mock_doubles", function()
		local I = inv()
		if not T.check(type(I) == "table", "i6 doubles: Mock.Invite exists (the SocialService doubles' knobs)", type(I)) then
			return
		end
		T.check(type(rawget(Mock, "InviteReset")) == "function", "i6 doubles: Mock.InviteReset exists")
		local saved = {}
		for k, v in pairs(I) do
			saved[k] = v
		end
		local savedPrompts = {}
		for i, p in ipairs(type(I.Prompts) == "table" and I.Prompts or {}) do
			savedPrompts[i] = p
		end
		local okS, Social = pcall(function()
			return game:GetService("SocialService")
		end)
		if not T.check(okS and Social ~= nil, "i6 doubles: (setup) SocialService answers GetService") then
			return
		end
		local function has(name)
			local ok, f = pcall(function()
				return Social[name]
			end)
			return ok and type(f) == "function"
		end
		local okM = T.check(has("CanSendGameInviteAsync") and has("PromptGameInvite"), "i6 doubles: SocialService has CanSendGameInviteAsync and PromptGameInvite")
		if okM then
			local calls = tonumber(I.CanCalls) or 0
			local ok1, a1 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(ok1 and a1 == true, "i6 doubles: the default answer is true (Roblox's usual one)", tostring(a1))
			I.Can = false
			local ok2, a2 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(ok2 and a2 == false, "i6 doubles: Can = false answers false", tostring(a2))
			I.Can, I.Fail = true, true
			local ok3, e3 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(not ok3, "i6 doubles: Fail = true raises (caught by pcall)", tostring(e3))
			T.check(I.CanCalls == calls + 3, "i6 doubles: every call is counted, the failed one too", fmt("%s -> %s", tostring(calls), tostring(I.CanCalls)))
			I.Fail = false
			local ok4 = pcall(function()
				return Social:CanSendGameInviteAsync("me")
			end)
			T.check(not ok4, "i6 doubles: a non-Player argument raises")
			-- a late answer: Latency fake seconds, in a spawned thread
			I.Latency = 2
			local got, done = nil, false
			task.spawn(function()
				local ok, a = pcall(function()
					return Social:CanSendGameInviteAsync(lp)
				end)
				got, done = ok and a, true
			end)
			T.check(not done, "i6 doubles: Latency = 2 does not answer at once")
			Mock.Advance(1.9)
			T.check(not done, "i6 doubles: Latency = 2 has not answered at 1.9 fake seconds")
			Mock.Advance(0.3)
			T.check(done and got == true, "i6 doubles: Latency = 2 answers after 2 fake seconds", tostring(got))
			I.Latency = 0
			-- the prompt
			local before = type(I.Prompts) == "table" and #I.Prompts or -1
			local ok5 = pcall(function()
				Social:PromptGameInvite(lp)
			end)
			local last = type(I.Prompts) == "table" and I.Prompts[#I.Prompts] or nil
			T.check(ok5 and before >= 0 and #I.Prompts == before + 1 and type(last) == "table" and last.Player == lp,
				"i6 doubles: PromptGameInvite appends one entry with the player", fmt("%d -> %d", before, type(I.Prompts) == "table" and #I.Prompts or -1))
			I.PromptFail = true
			local ok6 = pcall(function()
				Social:PromptGameInvite(lp)
			end)
			T.check(not ok6 and #I.Prompts == before + 1, "i6 doubles: PromptFail = true raises and appends nothing")
			I.PromptFail = false
			local ok7 = pcall(function()
				Social:PromptGameInvite(nil)
			end)
			T.check(not ok7 and #I.Prompts == before + 1, "i6 doubles: PromptGameInvite with a non-Player argument raises and appends nothing")
		end
		-- InviteReset puts the knobs back to their defaults
		if type(rawget(Mock, "InviteReset")) == "function" then
			I.Can, I.Fail, I.Latency, I.PromptFail = false, true, 9, true
			pcall(Mock.InviteReset)
			local J = inv()
			T.check(J.Can == true and J.Fail == false and J.Latency == 0 and J.PromptFail == false and J.CanCalls == 0
				and type(J.Prompts) == "table" and #J.Prompts == 0, "i6 doubles: Mock.InviteReset puts all six knobs back to their defaults")
		end
		-- put Mock.Invite back exactly as it was found (the counts included)
		local J = inv()
		for k in pairs(J) do
			J[k] = nil
		end
		for k, v in pairs(saved) do
			J[k] = v
		end
		J.Prompts = savedPrompts
		local same = true
		for k, v in pairs(saved) do
			if k ~= "Prompts" and J[k] ~= v then
				same = false
			end
		end
		T.check(same and #J.Prompts == #savedPrompts, "i6 doubles: Mock.Invite is back as the scenario found it (the counts included)")
		KC.flushErrors("hc_i6_mock_doubles")
		KC.flushWarnings("hc_i6_mock_doubles")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the Obby panel's block at one size: shown with its look and its place, the panel's box the same as with false
	------------------------------------------------------------------------------------------------------------------
	-- -> the card read with the answer true (nil when the panel does not show)
	local function obbyShownChecks(tag, phone)
		local c = obbyCard()
		if not T.check(c ~= nil and shown(c.Root), tag .. ": (setup) the party panel shows") then
			return nil
		end
		local b = c.InviteParty
		if not T.check(inviteShown(b), tag .. ": InviteParty shows on the panel's title row") then
			return c
		end
		local k = scaleOf(b)
		T.check(b:IsA("TextButton") and b.Parent == c.Inner, tag .. ": InviteParty is a TextButton in the panel's Inner (a sibling of Title and LeaveParty)")
		T.check(b.Text == "Invite" and plusLead(b), tag .. ": it reads \"Invite\" with the kit's plus as its lead icon", fmt("'%s'", tostring(b.Text)))
		T.check(isGreen(faceOf(b)), tag .. ": its face is the kit's green", tostring(faceOf(b)))
		local ok, how = whole(b)
		T.check(ok, tag .. ": its word is whole at real widths", how)
		local leave = c.LeaveParty
		if T.check(leave ~= nil and shown(leave), tag .. ": (setup) LeaveParty shows") then
			local bd, ld = drawn(b), drawn(leave)
			local gap = ld.X - bd.R
			if phone then
				T.check(gap >= 4 - 0.5, tag .. ": Invite is left of Leave, their drawn boxes 4 px or more apart", fmt("gap %.1f", gap))
			else
				T.check(gap >= 6 - 0.5 and gap <= 12 + 0.5, tag .. ": Invite is left of Leave with 6 to 12 px between their drawn boxes", fmt("gap %.1f", gap))
			end
			local br, lr = rect(b), rect(leave)
			T.check(math.abs((br.B - br.Y) - (lr.B - lr.Y)) <= 0.5 and math.abs((br.Y + br.B) / 2 - (lr.Y + lr.B) / 2) <= 0.5,
				tag .. ": Invite is as tall as Leave, on the same centre", fmt("invite %s, leave %s", show(br), show(lr)))
		end
		T.check(inside(drawn(b), rect(c.Root)), tag .. ": the block is inside the panel", fmt("%s in %s", show(drawn(b)), show(rect(c.Root))))
		if T.check(c.Title ~= nil and shown(c.Title), tag .. ": (setup) the title shows") then
			local okT, howT = whole(c.Title)
			local up = capsOf(c.Title)
			T.check(okT and (up == "SKY OBBY" or up == "OBBY"), tag .. ": the title reads SKY OBBY or OBBY, whole at real widths", howT)
			local ink = inkBox(c.Title)
			T.check(ink.R <= drawn(b).X - 4 + 0.5, tag .. ": the title's words end 4 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
			T.check(c.Title.TextSize * scaleOf(c.Title) >= 14.4 - 0.01, tag .. ": the title is 14.4 px or more", fmt("%.1f", c.Title.TextSize * scaleOf(c.Title)))
		end
		T.check(b.TextSize * k >= 14.4 - 0.01, tag .. ": the block's text is 14.4 px or more on the screen", fmt("%.1f", b.TextSize * k))
		-- no two of Icon, Title (its words), Invite, Leave, Change overlap
		local parts = {}
		if c.Icon and shown(c.Icon) then
			parts[#parts + 1] = { "Icon", rect(c.Icon) }
		end
		if c.Title and shown(c.Title) then
			parts[#parts + 1] = { "Title", inkBox(c.Title) }
		end
		parts[#parts + 1] = { "Invite", drawn(b) }
		if leave and shown(leave) then
			parts[#parts + 1] = { "Leave", drawn(leave) }
		end
		if c.ChangeLevel and shown(c.ChangeLevel) then
			parts[#parts + 1] = { "Change", drawn(c.ChangeLevel) }
		end
		local clash = {}
		for i = 1, #parts do
			for j = i + 1, #parts do
				if overlap(parts[i][2], parts[j][2]) then
					clash[#clash + 1] = parts[i][1] .. " / " .. parts[j][1]
				end
			end
		end
		T.check(#clash == 0, tag .. ": Icon, Title, Invite, Leave and Change: no two overlap", table.concat(clash, "; "))
		if phone then
			local br = rect(b)
			T.check(br.B - br.Y >= 44 - 0.01 and br.R - br.X >= 44 - 0.01, tag .. ": the block is 44 px or more tall and wide on the screen (a thumb target)", show(br))
		end
		return c
	end
	-- the panel's box and its title row read with the answer as it is now: { Root = rect, Title = rect, TitleText }
	local function obbyBoxes()
		local c = obbyCard()
		if not c then
			return nil
		end
		local out = { Root = rect(c.Root), Leave = c.LeaveParty and rect(c.LeaveParty) or nil }
		if c.Title then
			out.Title, out.TitleText = rect(c.Title), c.Title.Text
		end
		return out
	end
	local function sameBox(a, b, tol)
		tol = tol or 0.5
		return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= tol and math.abs(a.Y - b.Y) <= tol and math.abs(a.R - b.R) <= tol and math.abs(a.B - b.B) <= tol
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_invite_plank (client world, a PC-built HUD)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_invite_plank = guarded("hc_i6_invite_plank", function()
		local H = hud()
		local DC = client("Controllers/DungeonController")
		if not T.check(H ~= nil and DC ~= nil and KC ~= nil, "i6 plank: (setup) HudController, DungeonController and the client helpers load") then
			return
		end
		local I = inv()
		-- 1. setup: the doubles and the hooks
		T.check(type(I) == "table", "i6 plank: (setup) the mock's SocialService doubles exist (Mock.Invite)")
		for _, n in ipairs({ "CanInvite", "PromptInvite", "OnInviteChanged", "_inviteAsk" }) do
			T.check(type(H[n]) == "function", "i6 plank: (setup) HudController." .. n .. " exists")
		end
		-- 2. once a session: the boot's question and nothing else, with no hook call
		T.check(type(I) == "table" and I.CanCalls == 1, "i6 plank: once a session: one CanSendGameInviteAsync call so far (the boot's)",
			type(I) == "table" and tostring(I.CanCalls) or "no doubles")
		at(1280, 720, false, "i6 plank once", function(tag)
			for _ = 1, 3 do
				sendObby(2, 4, false)
				KC.toClient("PartyState", nil)
				KC.advance(0.6)
			end
			for _ = 1, 3 do
				openDungeon("party")
				closeDungeon()
			end
			Mock.SetViewport(1920, 1080)
			KC.advance(1)
			local Config = shared("Config")
			lp:SetAttribute(Config.Attr.InMatch, true)
			KC.toClient("MatchState", KC.matchState({}))
			KC.advance(1.5)
			KC.toClient("MatchState", nil)
			lp:SetAttribute(Config.Attr.InMatch, false)
			KC.advance(1)
			T.check(type(I) == "table" and I.CanCalls == 1, tag .. ": once a session: still one call after the pad three times, the Dungeon party three times, a new size and a match",
				type(I) == "table" and tostring(I.CanCalls) or "no doubles")
		end)

		-- (stand-in fix round 4, the owner's answers of 2026-12-17, Q7) + the dock's 1.25 (2560x1440, 3840x2160: every
		-- landscape PC screen 1350 px tall or more), its 0.909 to 0.999 band (1920x1009, a maximized window on a 1080p
		-- monitor; 1512x982, a MacBook 14") and 1742x980 (0.907, just under it): plusBand at every size
		for _, s in ipairs({ { 1920, 1080 }, { 1280, 720 }, { 2560, 1440 }, { 3840, 2160 }, { 1920, 1009 }, { 1512, 982 }, { 1742, 980 } }) do
			at(s[1], s[2], false, "i6 plank pc", function(tag)
				-- 3. shown, the Obby panel: a member and the leader, 2 of 4; the panel's box against the answer false
				for _, leader in ipairs({ false, true }) do
					local who = tag .. (leader and " leader" or " member")
					answer({ Can = false })
					sendObby(2, 4, leader)
					local off = obbyBoxes()
					local cOff = obbyCard()
					T.check(cOff ~= nil and not inviteShown(cOff.InviteParty), who .. ": with the answer false no block shows")
					answer({ Can = true })
					KC.advance(0.4)
					local c = obbyShownChecks(who, false)
					local on = obbyBoxes()
					T.check(off ~= nil and on ~= nil and sameBox(off.Root, on.Root), who .. ": the panel's box is the same with the block and with the answer false",
						fmt("false %s, true %s", show(off and off.Root), show(on and on.Root)))
					T.check(off ~= nil and on ~= nil and sameBox(off.Leave, on.Leave), who .. ": Leave does not move", fmt("false %s, true %s", show(off and off.Leave), show(on and on.Leave)))
					-- 4. a click prompts once (a 0.8 s lock), no remote; a failed prompt raises nothing
					if c and inviteShown(c.InviteParty) and not leader then
						local n0 = prompts()
						local leaves = #KC.serverCalls("LeaveParty")
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						local last = type(I) == "table" and I.Prompts[#I.Prompts] or nil
						T.check(n0 >= 0 and prompts() == n0 + 1 and type(last) == "table" and last.Player == lp, who .. ": a click calls PromptGameInvite once, with the local player",
							fmt("%d -> %d", n0, prompts()))
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						T.check(prompts() == n0 + 1, who .. ": a second click inside 0.8 s adds nothing", fmt("%d", prompts()))
						KC.advance(1)
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						T.check(prompts() == n0 + 2, who .. ": a click a second later prompts again", fmt("%d", prompts()))
						T.check(#KC.serverCalls("LeaveParty") == leaves, who .. ": no remote is fired by the block (LeaveParty unchanged)")
						-- a failed prompt: no script error, one warning, the block stays
						KC.flushErrors("hc_i6_invite_plank")
						KC.flushWarnings("hc_i6_invite_plank")
						local errs = #Mock.Errors
						local warned = {}
						local realWarn = rawget(_G, "warn")
						rawset(_G, "warn", function(...)
							local parts = {}
							for i = 1, select("#", ...) do
								parts[#parts + 1] = tostring((select(i, ...)))
							end
							warned[#warned + 1] = table.concat(parts, " ")
						end)
						I.PromptFail = true
						KC.advance(1)
						local okClick = pcall(Mock.Click, c.InviteParty)
						KC.advance(0.2)
						I.PromptFail = false
						rawset(_G, "warn", realWarn)
						T.check(okClick and #Mock.Errors == errs, who .. ": with PromptFail a click raises nothing (no script error)", fmt("%d new errors", #Mock.Errors - errs))
						T.check(#warned <= 1, who .. ": a failed prompt warns at most once", table.concat(warned, " | "))
						T.check(inviteShown(c.InviteParty) and prompts() == n0 + 2, who .. ": after a failed prompt the block stays and nothing was recorded")
					end
				end
				-- 5. full / not the obby
				answer({ Can = false })
				sendObby(4, 4, true)
				local fullOff = obbyBoxes()
				answer({ Can = true })
				KC.advance(0.4)
				local cf = obbyCard()
				local fullOn = obbyBoxes()
				T.check(cf ~= nil and not inviteShown(cf.InviteParty), tag .. ": a full party (4 of 4): no block")
				T.check(fullOff ~= nil and fullOn ~= nil and sameBox(fullOff.Title, fullOn.Title) and fullOff.TitleText == fullOn.TitleText,
					tag .. ": a full party's title row is the answer-false row", fmt("%s '%s' / %s '%s'", show(fullOff and fullOff.Title), tostring(fullOff and fullOff.TitleText),
						show(fullOn and fullOn.Title), tostring(fullOn and fullOn.TitleText)))
				sendObby(3, 4, true)
				local c3 = obbyCard()
				T.check(c3 ~= nil and inviteShown(c3.InviteParty), tag .. ": 3 of 4: the block shows again")
				sendObby(2, 2, false)
				local c2 = obbyCard()
				T.check(c2 ~= nil and not inviteShown(c2.InviteParty), tag .. ": Max = 2 with 2 players: no block")
				sendObby(2, 4, false, false, true)
				local co = obbyCard()
				T.check(co ~= nil and shown(co.Root) and not inviteShown(co.InviteParty), tag .. ": the older payload (no Level): no block")
				KC.toClient("PartyState", nil)
				KC.advance(0.6)

				-- 7. the Dungeon card, the member's view and the leader's
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offBoxes = {}
					if off then
						offBoxes.Floors = off.Floors and rect(off.Floors)
						offBoxes.Party = rect(off.Party)
						offBoxes.Footer = off.Footer and rect(off.Footer)
						for _, d in ipairs(off.Rows) do
							offBoxes[d.Name] = rect(d)
						end
					end
					T.check(off ~= nil and not inviteShown(off.Invite), vt .. ": with the answer false no block in the party box")
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						T.check(b.Text == "Invite" and plusLead(b) and isGreen(faceOf(b)), vt .. ": it reads \"Invite\" with the plus, green", fmt("'%s'", tostring(b.Text)))
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						plusBand(vt, b, c) -- (stand-in fix round 4)
						shadowRule(vt, b) -- (stand-in fix round 5)
						slimRule(vt, b) -- (stand-in fix round 6)
						local br = rect(b)
						local rowR = c.Countdown and rect(c.Countdown).R or nil
						T.check(rowR ~= nil and math.abs(br.R - rowR) <= 1, vt .. ": its right edge is the title row's right edge", fmt("block %s, row right %s", show(br), tostring(rowR)))
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local tr = rect(c.Title)
							T.check(math.abs((br.Y + br.B) / 2 - (tr.Y + tr.B) / 2) <= 1, vt .. ": the block is on the title's centre", fmt("block %s, title %s", show(br), show(tr)))
							local want = view == "party" and "Party \194\183 Floor 3 \194\183 Flooded Vaults" or "Your party \194\183 Floor 4 \194\183 Frozen Crypt"
							local okT, howT = whole(c.Title)
							T.check(c.Title.Text == want and okT, vt .. ": the title reads the full '" .. want .. "', whole", howT .. " '" .. tostring(c.Title.Text) .. "'")
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
						local g = greens(c.Gui)
						local wantG = view == "party" and "InviteButton, ReadyButton" or "InviteButton, StartButton"
						T.check(table.concat(g, ", ") == wantG, vt .. ": the window's green buttons are exactly " .. wantG .. " (design 17's exception)", table.concat(g, ", "))
						-- PC does not grow: every other box equal with the block and with false.
						-- (stand-in fix round 4, owner Q7 2026-12-17) except where the face is too short for the full-size plus at
						-- the dock's 1 or more (1.25): there the title row grows by `grow` design px and every row under it moves
						-- down by exactly that, keeping its size; the floor list keeps its whole rows and the box shows the same rows
						local kk = scaleOf(c.Title)
						local grow = (rect(c.Title).B - rect(c.Title).Y) / kk - 26
						local shift = 0
						if grow > 0.5 then
							T.check(kk >= 1 - 1e-4 and grow <= 6 + 0.01, vt .. ": the title row grows only at the dock's 1 or more, by a few design px",
								fmt("scale %.3f, +%.1f design px", kk, grow))
							T.check(floorRows(off) == floorRows(c), vt .. ": the taller title row keeps the floor list's whole rows", fmt("%d -> %d", floorRows(off), floorRows(c)))
							T.check(off ~= nil and rowsShown(off) == rowsShown(c), vt .. ": the taller title row: the box shows the same rows", fmt("%s -> %s", off and rowsShown(off) or "-", rowsShown(c)))
							shift = grow * kk
						end
						local function shifted(r)
							return r and { X = r.X, Y = r.Y + shift, R = r.R, B = r.B + shift } or nil
						end
						-- (stand-in fix round 5) Floors, the Party box and the Footer are the answer-false boxes at every size, the
						-- grown title row's too: only the rows inside the box move, by the growth (round 4 skipped these three
						-- where the row grows, so a party box grown by the growth passed: gate 1's mutant mP)
						local moved = {}
						for _, pair in ipairs({ { "Floors", c.Floors }, { "Party", c.Party }, { "Footer", c.Footer } }) do
							if pair[2] and not sameBox(offBoxes[pair[1]], rect(pair[2])) then
								moved[#moved + 1] = pair[1] .. " " .. show(offBoxes[pair[1]]) .. " -> " .. show(rect(pair[2]))
							end
						end
						for _, d in ipairs(c.Rows) do
							local before = offBoxes[d.Name]
							local now = rect(d)
							if d.Name == "Title" then
								if not before or math.abs(before.Y - now.Y) > 0.5 or math.abs(before.B + shift - now.B) > 0.5 or math.abs(before.X - now.X) > 0.5 then
									moved[#moved + 1] = "Title (other than its width) " .. show(before) .. " -> " .. show(now)
								end
							elseif not sameBox(shifted(before), now) then
								moved[#moved + 1] = d.Name .. " " .. show(before) .. " -> " .. show(now)
							end
						end
						T.check(#moved == 0, vt .. (shift == 0 and ": PC does not grow: Floors, Party, every row of the box and the Footer as with the answer false; only the title is narrower"
							or ": Floors, Party and the Footer as with the answer false; every row under the taller title row is the answer-false row moved down by the growth, its size kept"), table.concat(moved, "; "))
						-- a click prompts once (the lock)
						local n0 = prompts()
						Mock.Click(b)
						KC.advance(0.1)
						Mock.Click(b)
						KC.advance(0.1)
						T.check(n0 >= 0 and prompts() == n0 + 1, vt .. ": a click prompts once; a second inside 0.8 s adds nothing", fmt("%d -> %d", n0, prompts()))
						KC.advance(1)
					end
					closeDungeon()
				end
				-- a full party (4 of Max 4) and no party
				openDungeon("full")
				local cfull = dungeonCard()
				T.check(cfull ~= nil and not inviteShown(cfull.Invite), tag .. " dungeon:full: 4 members of Max 4: no block")
				T.check(cfull ~= nil and cfull.Title ~= nil and math.abs((rect(cfull.Title).B - rect(cfull.Title).Y) - 26 * scaleOf(cfull.Title)) <= 0.5,
					tag .. " dungeon:full: the title row stays 26 design px")
				closeDungeon()
				openDungeon("none")
				local cn = dungeonCard()
				T.check(cn ~= nil and cn.Party:FindFirstChild("InviteButton", true) == nil, tag .. " dungeon:none: no party, no InviteButton (SOLO / PARTY as today)")
				closeDungeon()
			end)
		end

		-- (stand-in fix round 2) short desktop windows that are not phones (a half-snapped laptop window 683x700, a short
		-- landscape window 1280x520): the docked window is short (designH < 560), so Ready / Leave (Start / Leave) is the row
		-- right under the title row, as on a landscape phone. The block shows there too and keeps its 4 px of drawn air
		-- from both; the floor list keeps its rows; Ready / Start and Leave stay whole in the box
		-- (stand-in fix round 3) + 640x650 (a short laptop window), and the plus inside the block's face (plusInFace)
		for _, s in ipairs({ { 683, 700 }, { 640, 650 }, { 1280, 520 } }) do
			at(s[1], s[2], false, "i6 plank short pc", function(tag)
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offFloors = off and off.Floors and rect(off.Floors)
					local offRows = off and rowsShown(off) or "-"
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					T.info(fmt("%s: rows in the box: without the block %s; with it %s; floor rows %d -> %d", vt, offRows, c and rowsShown(c) or "-",
						floorRows(off), floorRows(c)))
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						slimRule(vt, b) -- (stand-in fix round 6)
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							T.check(math.abs((rect(c.Title).B - rect(c.Title).Y) - 26 * scaleOf(c.Title)) <= 0.5, vt .. ": the title row stays 26 design px (PC)")
						end
						local box = rect(c.Party)
						if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave") then
							T.check(c.Buttons ~= nil and rect(c.Buttons).Y < rect(c.Title).B + 12, vt .. ": (setup) Ready / Leave is the row right under the title (a short layout)",
								fmt("title %s, buttons %s", show(rect(c.Title)), show(c.Buttons and rect(c.Buttons))))
							T.check(inside(rect(c.Ready), box) and inside(rect(c.Leave), box), vt .. ": " .. c.Ready.Name .. " and Leave are whole in the box",
								fmt("%s, %s in %s", show(rect(c.Ready)), show(rect(c.Leave)), show(box)))
							blockAir(vt, b, c)
						end
						T.check(offFloors ~= nil and c.Floors ~= nil and sameBox(offFloors, rect(c.Floors)), vt .. ": the floor list is the answer-false one",
							fmt("%s -> %s", show(offFloors), show(c.Floors and rect(c.Floors))))
						local okR, howR = rowsWhole(c)
						T.check(okR, vt .. ": every row whose top is in the box is whole in it", howR)
					end
					closeDungeon()
				end
			end)
		end

		-- (stand-in fix round 3) the common laptop screens (the dock's 0.8 at 1366x768 and 1536x864, 0.833 at 1600x900): the
		-- Dungeon block shows on the 26 px row with its plus inside its face, the title whole 6 px or more left of it
		for _, s in ipairs({ { 1366, 768 }, { 1536, 864 }, { 1600, 900 } }) do
			at(s[1], s[2], false, "i6 plank laptop", function(tag)
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = true })
					openDungeon(view)
					local c = dungeonCard()
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						slimRule(vt, b) -- (stand-in fix round 6)
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							T.check(math.abs((rect(c.Title).B - rect(c.Title).Y) - 26 * scaleOf(c.Title)) <= 0.5, vt .. ": the title row stays 26 design px (PC)")
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
					end
					closeDungeon()
				end
			end)
		end

		-- (stand-in fix round 3) the plan cache (W.inviteKey) with the Dungeon window LEFT OPEN (gate 3's probe, now a lane
		-- check): (a) the party fills up (2 -> 4 of 4) and frees a seat: the block hides, the row is today's, then the block
		-- comes back; (b) the party moves to floor 4: the title follows; (c) a resize 1280x720 -> 683x700: the block keeps its
		-- drawn air and the Ready / Leave row frees its end under it
		at(1280, 720, false, "i6 plank open window", function(tag)
			-- the full party's title row with the answer false (today's row), for (a)
			answer({ Can = false })
			openDungeon("full")
			local offC = dungeonCard()
			local offTitle = offC and offC.Title and rect(offC.Title)
			local offText = offC and offC.Title and offC.Title.Text
			closeDungeon()
			answer({ Can = true })
			openDungeon("party")
			local c = dungeonCard()
			T.check(c ~= nil and inviteShown(c.Invite), tag .. ": (setup) 2 of 4: the block shows")
			openDungeon("full") -- the window stays open (openDungeon only sends the Lobby payload while it is open)
			local DC = client("Controllers/DungeonController")
			T.check(DC ~= nil and type(DC.IsOpen) == "function" and DC.IsOpen(), tag .. ": (setup) the window stayed open")
			c = dungeonCard()
			T.check(c ~= nil and not inviteShown(c.Invite), tag .. ": (a) the party fills up (4 of 4) with the window open: the block hides")
			T.check(c ~= nil and c.Title ~= nil and offTitle ~= nil and sameBox(offTitle, rect(c.Title)) and c.Title.Text == offText,
				tag .. ": (a) ... and the title row is the answer-false row (today's)",
				fmt("false %s '%s' / open %s '%s'", show(offTitle), tostring(offText), show(c and c.Title and rect(c.Title)), tostring(c and c.Title and c.Title.Text)))
			openDungeon("party")
			c = dungeonCard()
			T.check(c ~= nil and inviteShown(c.Invite), tag .. ": (a) a seat frees up with the window open: the block is back")
			local lobby = dungeonLobby("party")
			lobby.Mine.Floor = 4
			KC.toClient("DungeonState", "Lobby", lobby)
			KC.advance(0.9)
			c = dungeonCard()
			local t = c and c.Title and c.Title.Text or "-"
			local okT = c ~= nil and c.Title ~= nil and (t == "Party \194\183 Floor 4 \194\183 Frozen Crypt" or t == "Party \194\183 Floor 4") and (whole(c.Title))
			T.check(c ~= nil and inviteShown(c.Invite) and okT, tag .. ": (b) the party moves to floor 4 with the window open: the title follows, whole", t)
			if c and c.Title and c.Invite and inviteShown(c.Invite) then
				local ink = inkBox(c.Title)
				T.check(ink.R <= drawn(c.Invite).X - 6 + 0.5, tag .. ": (b) ... its words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(c.Invite))))
			end
			-- (c) the resize, the window still open (back on floor 3)
			openDungeon("party")
			Mock.SetViewport(683, 700)
			KC.advance(1.2)
			c = dungeonCard()
			local vt = tag .. " (c) -> 683x700"
			if T.check(c ~= nil and inviteShown(c.Invite) and c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) after the resize the block, Ready and Leave are there") then
				blockAir(vt, c.Invite, c)
				T.check(c.Buttons ~= nil and rect(c.Leave).R < rect(c.Invite).X, vt .. ": the Ready / Leave row frees its end under the block",
					fmt("leave %s, block %s", show(rect(c.Leave)), show(rect(c.Invite))))
				plusInFace(vt, c.Invite)
				local okR, howR = rowsWhole(c)
				T.check(okR, vt .. ": every row whose top is in the box is whole in it", howR)
			end
			closeDungeon()
		end)

		-- 6. false, error, late: both cards follow the answer with no new PartyState or DungeonState sent
		at(1920, 1080, false, "i6 plank answer", function(tag)
			sendObby(2, 4, false)
			openDungeon("party")
			local function both()
				local o, d = obbyCard(), dungeonCard()
				return o ~= nil and inviteShown(o.InviteParty), d ~= nil and inviteShown(d.Invite)
			end
			local o0, d0 = both()
			T.check(o0 and d0, tag .. ": (setup) with the default answer both blocks show", fmt("obby %s, dungeon %s", tostring(o0), tostring(d0)))
			answer({ Can = false })
			local o1, d1 = both()
			T.check(not o1 and not d1, tag .. ": Can = false then a new question: hidden on both cards", fmt("obby %s, dungeon %s", tostring(o1), tostring(d1)))
			T.check(hasHook() and H.CanInvite() == false, tag .. ": CanInvite() is false")
			answer({ Can = true })
			KC.advance(0.6)
			local errs = #Mock.Errors
			answer({ Fail = true })
			KC.advance(0.6)
			local o2, d2 = both()
			T.check(not o2 and not d2 and #Mock.Errors == errs, tag .. ": the question raises: hidden on both cards, no script error",
				fmt("obby %s, dungeon %s, %d new errors", tostring(o2), tostring(d2), #Mock.Errors - errs))
			if type(I) == "table" then
				I.Fail = false
				I.Latency = 5
				I.Can = true
			end
			local now0 = Mock.Clock.now
			if hasHook() then
				pcall(H._inviteAsk)
			end
			T.check(hasHook() and Mock.Clock.now == now0 and H.CanInvite() == false, tag .. ": a late answer: _inviteAsk() returns at once (the mock clock unchanged), CanInvite() false meanwhile")
			local sent = #Mock.RemoteLog
			KC.advance(4.9)
			local o3, d3 = both()
			T.check(not o3 and not d3, tag .. ": a late answer: still hidden at 4.9 s", fmt("obby %s, dungeon %s", tostring(o3), tostring(d3)))
			KC.advance(0.3)
			local o4, d4 = both()
			T.check(o4 and d4, tag .. ": at 5.1 s the block shows on the open Obby panel and in the open Dungeon box", fmt("obby %s, dungeon %s", tostring(o4), tostring(d4)))
			local states = 0
			for i = sent + 1, #Mock.RemoteLog do
				local e = Mock.RemoteLog[i]
				if e.kind ~= "server" and (e.remote == "PartyState" or e.remote == "DungeonState") then
					states = states + 1
				end
			end
			T.check(states == 0, tag .. ": ... with no new PartyState or DungeonState sent", tostring(states))
			if type(I) == "table" then
				I.Latency = 0
			end
			closeDungeon()
		end)

		-- 8. no third place: the run card, the obby picker, the match panel
		at(1920, 1080, false, "i6 plank third place", function(tag)
			local Config = shared("Config")
			local function noInvite(root, what)
				local bad = {}
				for _, d in ipairs(root and root:GetDescendants() or {}) do
					if d:IsA("GuiButton") and d.Name:match("^Invite") then
						bad[#bad + 1] = d:GetFullName()
					elseif (d:IsA("TextLabel") or d:IsA("TextButton")) and tostring(d.Text):find("Invite", 1, true) then
						bad[#bad + 1] = d.Name .. " '" .. d.Text .. "'"
					end
				end
				T.check(root ~= nil and #bad == 0, tag .. ": " .. what .. " holds no Invite button and no text \"Invite\"", root and table.concat(bad, "; ") or "not found")
			end
			-- the run card (the dungeon:run payload)
			KC.toClient("DungeonState", "Lobby", dungeonLobby("party"))
			lp:SetAttribute(Config.Attr.InBattle or "InBattle", "D96")
			KC.toClient("DungeonState", "Run", { RunId = "D96", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
				State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false }, { UserId = 501, Name = "StormChaser", Downed = true, Left = false } },
				Joinable = true })
			KC.advance(1)
			noInvite(pg():FindFirstChild("NimbusDungeonRun"), "the run card (NimbusDungeonRun)")
			KC.toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = false, Reason = "Quit", Room = 2, Totals = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 } })
			lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
			KC.advance(0.6)
			local runGui = pg():FindFirstChild("NimbusDungeonRun")
			local ok = runGui and runGui:FindFirstChild("OkButton", true)
			if ok and shown(ok) then
				pcall(Mock.Click, ok)
			end
			KC.advance(0.6)
			-- the obby picker the leader's Change opens
			sendObby(2, 4, true)
			if type(H._onChangeLevel) == "function" then
				pcall(H._onChangeLevel)
			end
			KC.advance(1.2)
			noInvite(pg():FindFirstChild("NimbusObby"), "the obby picker (NimbusObby)")
			closeAll()
			KC.toClient("PartyState", nil)
			KC.advance(0.6)
			-- the match panel
			lp:SetAttribute(Config.Attr.InMatch, true)
			KC.toClient("MatchState", KC.matchState({}))
			KC.advance(1.5)
			local hudGui = pg():FindFirstChild("NimbusHud")
			noInvite(hudGui and hudGui:FindFirstChild("MatchPanel", true), "the match panel")
		end)
		settle("hc_i6_invite_plank")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_invite_plank_phone (phone world, a touch-built HUD)
	------------------------------------------------------------------------------------------------------------------
	-- (stand-in fix round 2) + a touch window that is short but not a phone (700x800: Ready / Leave right under the title row,
	-- full width before the fix) and the portrait tablet (768x1024)
	-- (stand-in fix round 3) + the 7-inch touch tablet (1024x600: not short, the floor list at its one-row floor; PLAN Q6)
	local PHONE_SIZES = { { 844, 390 }, { 896, 414 }, { 640, 360 }, { 667, 375 }, { 568, 320 }, { 390, 844 }, { 360, 640 }, { 1024, 768, "tablet" },
		{ 700, 800, "touch window" }, { 768, 1024, "portrait tablet" }, { 1024, 600, "small tablet" },
		-- (stand-in fix round 4, Q6 (c)) + a narrow touch window (500x600: not a phone by H.isPhone, short) and a large tablet
		-- (1366x1024: (stand-in fix round 5, corrected) the dock's touch minimum 0.8 there, as on every tablet: its 640 px
		-- window is wider than 0.44 of the screen, so NeonKit.SideRect gives 0.8; Ready / Leave are 41.6 px (R18) and the
		-- block is the 55 design px (44.0 px) one, not their height)
		{ 500, 600, "narrow touch window" }, { 1366, 1024, "large tablet" },
		-- (stand-in fix round 5, gate 1 code minor 3 / look minor 11) touch screens with no keyboard whose dock is 0.846 or
		-- more (a touch monitor, a Windows tablet: 1920x1080 at the dock's 1.0, 2560x1440 at 1.25): Ready / Leave are 52
		-- design px, 44 screen px or more, so the block takes their height (DungeonController's `bh` branch; no size above
		-- reached it, gate 1's mutant mT passed)
		-- (stand-in fix round 6, gate so6 code minor 6) the 4th field `true` marks them: there the 44 px lines are chosen by
		-- the screen, not by the measured height (a Ready / Leave dropped under 44 px there must fail, not print)
		{ 1920, 1080, "touch monitor", true }, { 2560, 1440, "large touch monitor", true } }
	S.hc_i6_invite_plank_phone = guarded("hc_i6_invite_plank_phone", function()
		local H = hud()
		local DC = client("Controllers/DungeonController")
		if not T.check(H ~= nil and DC ~= nil and KC ~= nil, "i6 phone: (setup) HudController, DungeonController and the client helpers load") then
			return
		end
		T.check(type(inv()) == "table" and hasHook(), "i6 phone: (setup) the doubles and HudController._inviteAsk exist")
		for _, s in ipairs(PHONE_SIZES) do
			local W, Hh = s[1], s[2]
			local small = W == 568 and Hh == 320
			local big = s[4] == true -- (stand-in fix round 6) a touch screen at the dock's 1 or more: Ready / Leave must be 44 px
			at(W, Hh, true, "i6 phone" .. (s[3] and (" " .. s[3]) or ""), function(tag)
				-- 1. the Obby panel: 2 of 4 (member, leader), 3 of 4 (leader, two rows of names)
				-- (stand-in fix round 1) and 3 of 4 member: at 640x360 a member's 3-player pad is the narrow, tall pad too
				for _, case in ipairs({ { 2, false, false, "2 of 4 member" }, { 2, true, false, "2 of 4 leader" }, { 3, true, true, "3 of 4 leader" },
					{ 3, false, true, "3 of 4 member" } }) do
					local ct = tag .. " obby " .. case[4]
					answer({ Can = false })
					sendObby(case[1], 4, case[2], case[3])
					local off = obbyBoxes()
					answer({ Can = true })
					KC.advance(0.4)
					local c = obbyCard()
					local on = obbyBoxes()
					if c and inviteShown(c.InviteParty) then
						obbyShownChecks(ct, true)
						T.check(off ~= nil and on ~= nil and sameBox(off.Root, on.Root), ct .. ": the panel's box is the same with the block and with the answer false",
							fmt("false %s, true %s", show(off and off.Root), show(on and on.Root)))
						-- 4. a tap prompts once
						if case[4] == "2 of 4 member" then
							local n0 = prompts()
							Mock.Click(c.InviteParty)
							KC.advance(0.1)
							T.check(n0 >= 0 and prompts() == n0 + 1, ct .. ": a tap prompts once", fmt("%d -> %d", n0, prompts()))
							KC.advance(1)
						end
					else
						local mayHide = small or (case[1] == 3 and W == 640 and Hh == 360)
						local room = (c and c.Title) and fmt("title box %.1f px", c.Title.AbsoluteSize.X) or "no title"
						-- (stand-in fix round 1) the same assertion; the line says what it proves: hidden where hiding is allowed
						if mayHide then
							T.info(fmt("%s: the block hides here (PLAN Q2), %s", ct, room))
						end
						T.check(mayHide, ct .. (mayHide and ": hiding is allowed at this size (PLAN Q2: 568x320, a 3 of 4 pad at 640x360)"
							or (": the block shows (" .. (case[1] == 2 and "the spec's must-show sizes" or "the ladder fits here") .. ")")), room)
						T.check(off ~= nil and on ~= nil and sameBox(off.Title, on.Title) and off.TitleText == on.TitleText and sameBox(off.Root, on.Root),
							ct .. ": no block: the row is the answer-false row (" .. room .. ")")
					end
				end
				-- 2. the slim bar keeps off the pad's panel with the block showing (PLAN 4223)
				if (W == 844 and Hh == 390) or (W == 896 and Hh == 414) then
					sendObby(2, 4, false)
					KC.advance(1.2)
					local c = obbyCard()
					local g = pg():FindFirstChild("NimbusHud")
					local v = g and g:FindFirstChild("Vitals", true)
					T.check(c ~= nil and inviteShown(c.InviteParty), tag .. ": (setup) on the pad the block shows")
					if v and shown(v) and c then
						local slim = math.abs(v.Size.Y.Offset - 76) < 1 or math.abs(v.Size.Y.Offset - 50) < 1
						T.check(slim, tag .. ": on the pad the vitals are the slim bar", fmt("%.1f", v.Size.Y.Offset))
						local pr, vr = rect(c.Root), rect(v)
						local air = math.max(pr.X - vr.R, vr.X - pr.R, pr.Y - vr.B, vr.Y - pr.B)
						T.check(air >= 4, tag .. ": the bar keeps 4 px off the pad's panel with the block showing", fmt("bar %s, panel %s, air %.1f", show(vr), show(pr), air))
					else
						T.check(true, tag .. ": (no row under the pad's panel: the vitals step aside, the pad rule)")
					end
				end
				KC.toClient("PartyState", nil)
				KC.advance(0.6)
				-- 3. the Dungeon card, member and leader
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offRows = off and rowsShown(off) or "-"
					local offParty = off and rect(off.Party)
					local offTitle = off and off.Title and rect(off.Title)
					local offTitleText = off and off.Title and off.Title.Text
					-- (stand-in fix round 4) the player's own member row: whole in the box without the block?
					local function ownRow(card)
						for _, d in ipairs(card and card.Rows or {}) do
							if tostring(d.Name):match("^Member") and d:GetAttribute("UserId") == lp.UserId then
								return d
							end
						end
						return nil
					end
					local offOwn = ownRow(off)
					local offOwnIn = off ~= nil and offOwn ~= nil and inside(rect(offOwn), rect(off.Party))
					local offFloors = floorRows(off)
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					local onRows = c and rowsShown(c) or "-"
					-- (stand-in fix round 2) and the floor list's whole rows: the touch title row (56) can cost a tablet a floor
					-- row or a member row (PLAN section 2, Q6); printed for the record, the owner's call
					T.info(fmt("%s: rows in the box: without the block %s; with it %s; floor rows %d -> %d", vt, offRows, onRows, offFloors, floorRows(c)))
					if c and inviteShown(c.Invite) then
						local b = c.Invite
						local br = rect(b)
						T.check(br.B - br.Y >= 44 - 0.01, vt .. ": the block is 44 px or more tall", show(br))
						T.check(b.Text == "Invite" and plusLead(b) and isGreen(faceOf(b)), vt .. ": it reads \"Invite\" with the plus, green")
						T.check(b.TextSize * scaleOf(b) >= 14.4 - 0.01, vt .. ": its text is 14.4 px or more", fmt("%.1f", b.TextSize * scaleOf(b)))
						shadowRule(vt, b) -- (stand-in fix round 5)
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b) -- (stand-in fix round 3)
						-- (stand-in fix round 4, the owner's answer Q6 = (c), 2026-12-17) on a touch screen that is not a phone (a
						-- tablet, a touch window: H.isPhone false) the block sits on the free end of the Ready / Leave row, so the
						-- title row does not grow and the box keeps every row it shows without the block (the 7-inch 1024x600: the
						-- player's own member row stays in view). Phones keep the title row (PLAN Q6's scope: tablets and tall
						-- touch windows; Q1, the phones, not moved)
						local tablet = math.min(W, Hh) >= 500
						if tablet and T.check(c.Buttons ~= nil and c.Title ~= nil, vt .. ": (setup) the title and the Ready / Leave row") then
							local row, cr = rect(c.Buttons), c.Countdown and rect(c.Countdown)
							T.check(math.abs((br.Y + br.B) / 2 - (row.Y + row.B) / 2) <= 1, vt .. ": (Q6 c) the block is on the Ready / Leave row (its centre on the row's)",
								fmt("block %s, row %s", show(br), show(row)))
							T.check(cr ~= nil and math.abs(br.R - cr.R) <= 1 and rect(c.Leave).R < br.X, vt .. ": (Q6 c) ... at its free end: right of Leave, its right edge the box's rows' right edge",
								fmt("block %s, leave %s, rows' right %s", show(br), show(rect(c.Leave)), tostring(cr and cr.R)))
							-- (stand-in fix round 5, the owner's answer of 2026-12-17) its text is Ready / Leave's size (16 px at the
							-- dock's 0.8): the pad narrows first, the text only where no pad fits (none of the measured sizes)
							local rl = c.Ready or c.Leave
							local bt, rt = b.TextSize * scaleOf(b), rl and rl.TextSize * scaleOf(rl) or -1
							T.check(math.abs(bt - rt) < 0.05, vt .. ": (Q6 c) the block's text is Ready / Leave's size (owner 2026-12-17: 16 px like them at 0.8)",
								fmt("block %.1f px, %s %.1f px", bt, rl and rl.Name or "none", rt))
							if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave for the Q5 lines") then
								fullFrame(vt, b, c) -- (stand-in fix round 6, owner Q5)
							end
							-- (stand-in fix round 5, gate 1 code minor 3) the thumb target: Ready / Leave's height where that is
							-- already 44 px or more, else the least 44 px block
							local lr0 = c.Leave and rect(c.Leave)
							local lh = lr0 and (lr0.B - lr0.Y) or 0
							-- (stand-in fix round 6, gate so6 code minor 6) the branch by the screen at the big touch sizes (`big`):
							-- there Ready / Leave must be 44 px or more and the block their height, whatever they measure
							if big or lh >= 44 - 0.01 then
								T.check(lh >= 44 - 0.01 and math.abs((br.B - br.Y) - lh) <= 0.5, vt .. ": (Q6 c) when Ready / Leave are 44 px or more, the block is their height",
									fmt("block %.1f px, Leave %.1f px", br.B - br.Y, lh))
							else
								T.check(br.B - br.Y >= 44 - 0.01 and br.B - br.Y < 45, vt .. ": (Q6 c) Ready / Leave are under 44 px (R18): the block is the least 44 px block",
									fmt("block %.1f px, Leave %.1f px", br.B - br.Y, lh))
							end
							-- (stand-in fix round 5, gate 1 code minor 5) the block sits where Roblox's jump button would be (the row's
							-- free end): Roblox's touch controls are off while the window shows it (W.syncTouch -> MenuController)
							local GS = game:GetService("GuiService")
							T.check(GS.TouchControlsEnabled == false, vt .. ": (Q6 c) Roblox's touch controls (the jump button over the row's free end) are hidden while the window shows the block",
								fmt("TouchControlsEnabled %s", tostring(GS.TouchControlsEnabled)))
							T.check(offTitle ~= nil and sameBox(offTitle, rect(c.Title)) and c.Title.Text == offTitleText, vt .. ": (Q6 c) the title row is the answer-false row (it does not grow; today's words)",
								fmt("false %s '%s' / true %s '%s'", show(offTitle), tostring(offTitleText), show(rect(c.Title)), tostring(c.Title.Text)))
							-- the 500x600 touch window (short, not a phone) is the one measured size where it cannot hold: its Ready /
							-- Leave row is 46 design px (36.8 px, PLAN R18), so a 44 px block makes it 9 design px taller and the team
							-- faces row goes under the fold (the title-row block of round 3 cost the same row); the player's own row is
							-- under the fold there with or without the block. Printed as a finding for the owner (WAVE fix round 4)
							if W == 500 and Hh == 600 then
								T.info(fmt("%s: FINDING (owner Q6, the 500x600 touch window): the box shows %s without the block and %s with it (the 44 px block makes Ready / Leave's 46 px row 9 design px taller)",
									vt, offRows, onRows))
							else
								T.check(onRows == offRows, vt .. ": (Q6 c) the box shows the same rows with the block as without it (none goes under the fold)", fmt("%s -> %s", offRows, onRows))
							end
							T.check(floorRows(c) == offFloors, vt .. ": (Q6 c) the floor list keeps its whole rows", fmt("%d -> %d", offFloors, floorRows(c)))
							local mine = ownRow(c)
							if offOwnIn then
								T.check(mine ~= nil and inside(rect(mine), rect(c.Party)), vt .. ": (Q6 c) the player's own member row is whole in the box, as without the block",
									fmt("%s in %s", show(mine and rect(mine)), show(rect(c.Party))))
							else
								T.info(fmt("%s: the player's own member row is under the box's fold without the block too (%s)", vt, offRows))
							end
						elseif T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							slimRule(vt, b) -- (stand-in fix round 6, owner Q5: the title-row block stays slim)
							local tr = rect(c.Title)
							T.check(math.abs((tr.B - tr.Y) - (br.B - br.Y)) <= 1, vt .. ": the title row is as tall as the block", fmt("title %s, block %s", show(tr), show(br)))
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
						local okR, howR = rowsWhole(c)
						T.check(okR, vt .. ": every row whose top is in the box is whole in it (the box ends on a whole row)", howR)
						local box = rect(c.Party)
						if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave") then
							local rr, lr = rect(c.Ready), rect(c.Leave)
							T.check(inside(rr, box) and inside(lr, box), vt .. ": " .. c.Ready.Name .. " and Leave are whole in the box", fmt("%s, %s in %s", show(rr), show(lr), show(box)))
							if math.min(W, Hh) < 500 or big or (rr.B - rr.Y >= 44 - 0.01 and lr.B - lr.Y >= 44 - 0.01) then
								-- (stand-in fix round 5) a phone, or a touch screen whose dock makes them 44 px (1920x1080, 2560x1440);
								-- (stand-in fix round 6) at those two chosen by the screen (`big`), so the line can fail there
								T.check(rr.B - rr.Y >= 44 - 0.01 and lr.B - lr.Y >= 44 - 0.01, vt .. ": " .. c.Ready.Name .. " and Leave are 44 px or more tall",
									fmt("%.1f, %.1f", rr.B - rr.Y, lr.B - lr.Y))
							else
								-- (PLAN R18) a touch tablet: the Dungeon sizes Ready / Leave by H.isPhone (short side under 500), not
								-- by touch; their height is not this item's, so the line prints it for the report's findings
								T.info(fmt("%s: FINDING (not I6's, PLAN R18): %s and Leave are %.1f, %.1f px tall on a touch screen that is not a phone (H.isPhone sizes them)",
									vt, c.Ready.Name, rr.B - rr.Y, lr.B - lr.Y))
							end
							-- (stand-in fix round 1) no overlap, 4 px of drawn air (round 2: one helper, blockAir)
							blockAir(vt, b, c)
						end
						T.check(inside(box, rect(c.Content)), vt .. ": the box is inside the window's Content", fmt("%s in %s", show(box), show(rect(c.Content))))
						local n0 = prompts()
						Mock.Click(b)
						KC.advance(0.1)
						T.check(n0 >= 0 and prompts() == n0 + 1, vt .. ": a tap prompts once", fmt("%d -> %d", n0, prompts()))
						KC.advance(1)
					else
						T.check(small, vt .. ": the block shows (the spec's 640x360 / 844x390 line; every size but 568x320)",
							c and fmt("box %s", show(rect(c.Party))) or "no card")
						T.check(c ~= nil and sameBox(offParty, rect(c.Party)) and offTitle ~= nil and c.Title ~= nil and sameBox(offTitle, rect(c.Title)),
							vt .. ": no block: the box and its title row are the answer-false ones", c and fmt("room: box %s, rows %s", show(rect(c.Party)), onRows) or "")
					end
					closeDungeon()
				end
				-- full parties hide both
				sendObby(4, 4, true, true)
				local cf = obbyCard()
				T.check(cf ~= nil and not inviteShown(cf.InviteParty), tag .. ": a full Obby party: no block")
				KC.toClient("PartyState", nil)
				openDungeon("full")
				local df = dungeonCard()
				T.check(df ~= nil and not inviteShown(df.Invite), tag .. ": a full Dungeon party: no block")
				closeDungeon()
			end)
		end
		settle("hc_i6_invite_plank_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_hidden_same / hc_i6_hidden_same_phone ("same as base")
	------------------------------------------------------------------------------------------------------------------
	-- one line per box: view, size, name, x, y, w, h (0.1 px, relative to the card), text, text size
	local function boxLine(lines, prefix, name, obj, origin)
		if not obj then
			lines[#lines + 1] = fmt("%s %s missing", prefix, name)
			return
		end
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		local text = (obj:IsA("TextLabel") or obj:IsA("TextButton")) and fmt(" %q %d", tostring(obj.Text), obj.TextSize) or ""
		lines[#lines + 1] = fmt("%s %s %s %.1f,%.1f,%.1f,%.1f%s", prefix, name, shown(obj) and "on" or "off", p.X - origin.X, p.Y - origin.Y, s.X, s.Y, text)
	end
	local function obbyLines(lines, prefix)
		local c = obbyCard()
		if not c then
			lines[#lines + 1] = prefix .. " no panel"
			return
		end
		local o = c.Root.AbsolutePosition
		boxLine(lines, prefix, "Panel", c.Root, o)
		for _, n in ipairs({ "Icon", "Title", "LeaveParty", "Status", "Count", "Players", "Level", "ChangeLevel" }) do
			boxLine(lines, prefix, n, c[n], o)
		end
		lines[#lines + 1] = fmt("%s InviteParty %s", prefix, inviteShown(c.InviteParty) and "shown" or "none")
	end
	local function dungeonLines(lines, prefix)
		local c = dungeonCard()
		if not c then
			lines[#lines + 1] = prefix .. " no window"
			return
		end
		local o = c.Holder.AbsolutePosition
		boxLine(lines, prefix, "Holder", c.Holder, o)
		boxLine(lines, prefix, "Content", c.Content, o)
		boxLine(lines, prefix, "Floors", c.Floors, o)
		boxLine(lines, prefix, "Party", c.Party, o)
		for _, d in ipairs(c.Rows) do
			boxLine(lines, prefix, "row:" .. rowLetter(d) .. ":" .. d.Name, d, o)
		end
		lines[#lines + 1] = fmt("%s InviteButton %s", prefix, inviteShown(c.Invite) and "shown" or "none")
	end
	local function hiddenSame(name, record, sizes, touch)
		local lines = {}
		local hook = hasHook()
		T.info(fmt("%s: %s", name, hook and "the HUD's hook exists: each state is asked for" or "no hook (the base): the cards are read as they are"))
		for _, s in ipairs(sizes) do
			at(s[1], s[2], touch, name, function(tag)
				local size = fmt("%dx%d", s[1], s[2])
				for _, st in ipairs({ { "false", { Can = false } }, { "error", { Fail = true } }, { "full", { Can = true } } }) do
					answer(st[2])
					if st[1] == "full" then
						sendObby(4, 4, true, true)
						obbyLines(lines, st[1] .. " obby:full " .. size)
					else
						sendObby(2, 4, false)
						obbyLines(lines, st[1] .. " obby:member " .. size)
						if st[1] == "false" then
							sendObby(2, 4, true)
							obbyLines(lines, st[1] .. " obby:leader " .. size)
						end
					end
					KC.toClient("PartyState", nil)
					KC.advance(0.4)
					local views = st[1] == "full" and { "full" } or (st[1] == "false" and { "party", "leader" } or { "party" })
					for _, v in ipairs(views) do
						openDungeon(v)
						dungeonLines(lines, st[1] .. " dungeon:" .. v .. " " .. size)
						closeDungeon()
					end
					local I = inv()
					if type(I) == "table" then
						I.Fail = false
					end
				end
			end)
		end
		T.check(#lines >= #sizes * 8, name .. ": (setup) every case wrote its lines", tostring(#lines))
		if recordMode() then
			local ok, how = writeScratch(record, lines)
			T.check(false, name .. ": " .. (ok and ("recorded to " .. how .. ", not compared") or how), fmt("%d lines", #lines))
			settle(name)
			return
		end
		local want = readLines(record)
		if T.check(want ~= nil and #want > 0, name .. ": (same as base) the base record " .. record .. " exists", "taken on e0e040b0 by record mode, never by a check") then
			local ok, how = sameLines(want, lines)
			T.check(ok, name .. ": same as base: with the answer false, an error and a full party, both cards' boxes and texts equal the e0e040b0 record (green there by design)", how)
			-- (the pin can fail) a copy of the record with one number moved 3 px
			local copy, moved = {}, false
			for i, line in ipairs(want) do
				local a, x, b = line:match("^(.- on )(%-?%d+%.%d)(,.*)$")
				if a and not moved then
					copy[i] = a .. fmt("%.1f", tonumber(x) + 3) .. b
					moved = true
				else
					copy[i] = line
				end
			end
			T.check(moved and not (sameLines(copy, want)), name .. ": (the pin can fail) a copy of the record with one box moved 3 px reads as different")
		end
		settle(name)
	end
	S.hc_i6_hidden_same = guarded("hc_i6_hidden_same", function()
		hiddenSame("hc_i6_hidden_same", RECORD_PC, { { 1920, 1080 }, { 1280, 720 } }, false)
	end)
	S.hc_i6_hidden_same_phone = guarded("hc_i6_hidden_same_phone", function()
		hiddenSame("hc_i6_hidden_same_phone", RECORD_PHONE, { { 844, 390 }, { 896, 414 }, { 640, 360 }, { 568, 320 }, { 390, 844 }, { 360, 640 } }, true)
	end)

	c3Scenarios(S, { at = at, rect = rect, show = show, shown = shown, overlap = overlap, inside = inside, grow = grow, scaleOf = scaleOf,
		whole = whole, realW = realW, inkBox = inkBox, drawn = drawn, faceOf = faceOf, isGreen = isGreen, greens = greens, client = client,
		shared = shared, pg = pg, closeAll = closeAll, measureReal = measureReal, openDungeon = openDungeon, closeDungeon = closeDungeon,
		dungeonCard = dungeonCard, capsOf = capsOf })
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
