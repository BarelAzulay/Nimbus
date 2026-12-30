-- smoke_hc_hud2.lua: the held-calls lane `hc-hud2` (owner decisions 84 and 85, .superpowers/held-calls/WAVE_hc-hud2.md). Phone
-- world (registered on its own hc(...) line in tools/smoke.py as `mobile`; at() sets the screen and the input of each case).
-- Milestone 1, the foot card ("just put it at the very bottom and make it smaller but look the same"):
--   hc_h2_foot_place    the vitals card stands on the screen's very bottom edge (its box ends 2 to 6 px over it, nothing cut) at
--                       640x360, 667x375, 780x360, 844x390 (touch), 1280x720 and 1920x1080 (PC), centred where no key stands in
--                       the way, in its new size, at least a quarter less area than on 8fe44681; the same foot in a match; at
--                       360x640 and 390x844 it stays on the lowest row the touch keys leave; what the HUD publishes is its box
--   hc_h2_foot_look     the same parts as before (the name tab, the heart, five HP blocks, the number behind its divider, the
--                       bolt, the dash blocks; a PC's stamp, trophies, dash words and dash key), every text at the 14.4 px floor
--                       or more and whole in its box at real widths, the heart, bolt, trophy and dash icons whole inside their
--                       tracks; downed too ("DOWNED", "Wait for a teammate!"), and with a 20-letter name
--   hc_h2_foot_clear    the card keeps 4 px of air off RUN, DASH, Roblox's stick ring and jump button, the menu tiles, the gift
--                       and the match card; the match card itself keeps its place and size of 8fe44681 (decision 85)
--   hc_h2_foot_fight    a fighter's card is put away and comes back on its foot; where a PC battle puts Cheer up! / Retreat
--                       (GetLayout().OrdersSlot) is the card's old box to the pixel (decision 88)
--   hc_h2_foot_windows  the big windows whose foot ends over the card (Pets, Shop, Fusion Machine, the shared pet picker) put it
--                       away while they are open, on a PC, a tablet and a phone, and give it back: never half a card under one
-- Red on 8fe44681: .superpowers/held-calls/evidence/hud2/. Plain Lua 5.1 syntax only; mock clock only; the viewport, the
-- input, the name and the health are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

if (ARGS and ARGS.context or "server") == "server" then
	return {}
end

local S = {}
local KC = _G.KC
local UIS = game:GetService("UserInputService")
local lp = game:GetService("Players").LocalPlayer
local FLOOR = 14.4 -- screen px, the phones' smallest text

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
local function airOf(a, b)
	return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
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
-- Theme.Measure at real widths for one-line texts (smoke_hc_hud.lua's rule); returns the function that puts the mock's back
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

local PHONES = { { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 } }
local PCS = { { 1280, 720 }, { 1920, 1080 } }
-- the card's box on 8fe44681 (w, h screen px) and its new one (WAVE_hc-hud2.md 2.2: 6 px of drift in width, 3 in height)
local OLD = { ["640x360"] = { 321, 61 }, ["667x375"] = { 334, 61 }, ["780x360"] = { 334, 61 }, ["844x390"] = { 334, 61 },
	["1280x720"] = { 344, 102 }, ["1920x1080"] = { 430, 128 } }
local NEW = { ["640x360"] = { 264, 51 }, ["667x375"] = { 264, 51 }, ["780x360"] = { 264, 51 }, ["844x390"] = { 264, 51 },
	["1280x720"] = { 272, 82 }, ["1920x1080"] = { 340, 102 } }

local function sizes(portrait)
	local out = {}
	for _, s in ipairs(PHONES) do
		out[#out + 1] = { s[1], s[2], true }
	end
	for _, s in ipairs(PCS) do
		out[#out + 1] = { s[1], s[2], false }
	end
	if portrait then
		out[#out + 1] = { 360, 640, true }
		out[#out + 1] = { 390, 844, true }
	end
	return out
end

local function hudGui()
	return pg():FindFirstChild("NimbusHud")
end
local function vitals()
	return hudGui() and hudGui():FindFirstChild("Vitals", true)
end
local function part(...)
	local cur = vitals() and vitals():FindFirstChild("Body")
	for _, name in ipairs({ ... }) do
		cur = cur and cur:FindFirstChild(name)
	end
	return cur
end

local function lobby()
	local Config = shared("Config")
	lp:SetAttribute(Config.Attr.InMatch, false)
	lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
	lp:SetAttribute(Config.Attr.Downed or "Downed", false)
	lp:SetAttribute("PortalLocked", nil)
	KC.toClient("MatchState", nil)
	KC.toClient("PartyState", nil)
	local MC = client("Controllers/MenuController")
	if MC and type(MC.Close) == "function" then
		pcall(MC.Close, true)
	end
end
local function match()
	local s = KC.matchState({})
	s.Members = { { UserId = lp.UserId, Name = lp.Name, Health = 0.45, Downed = false, Finished = false, Tokens = 3 },
		{ UserId = 77, Name = "Buddy", Health = 0.8, Downed = false, Finished = false, Tokens = 4 } }
	lp:SetAttribute(shared("Config").Attr.InMatch, true)
	KC.toClient("MatchState", s)
	KC.advance(2)
end
-- runs fn(tag, key) in the lobby at a screen size and input, with Theme.Measure at real widths
local function at(s, label, fn)
	local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
	local restore = measureReal()
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = s[3], not s[3], not s[3]
	Mock.SetViewport(s[1], s[2])
	lobby()
	KC.advance(1.6)
	local key = fmt("%dx%d", s[1], s[2])
	local tag = "h2 " .. label .. " " .. key
	local ok, err = pcall(fn, tag, key)
	T.check(ok, tag .. ": the check ran", tostring(err))
	lobby()
	restore()
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
	Mock.SetViewport(old[1], old[2])
	KC.advance(0.6)
end

----------------------------------------------------------------------------------------------------
S.hc_h2_foot_place = guarded("hc_h2_foot_place", function()
	local HC = client("Controllers/HudController")
	for _, s in ipairs(sizes(false)) do
		at(s, "foot place", function(tag, key)
			local v = vitals()
			if not T.check(v ~= nil and shown(v), tag .. ": the vitals show") then
				return
			end
			local r = rect(v)
			local w, h = r.R - r.X, r.B - r.Y
			local foot = s[2] - r.B
			T.check(foot >= 2 and foot <= 6, tag .. ": the card stands on the screen's very bottom edge (2 to 6 px over it)", fmt("%.1f px", foot))
			local edge = part("Card") and part("Card"):FindFirstChildOfClass("UIStroke")
			T.check(edge ~= nil and edge.Thickness * scaleOf(edge.Parent) <= foot + 0.05, tag .. ": ...its wood edge is not cut",
				edge and fmt("edge %.2f, foot %.1f", edge.Thickness * scaleOf(edge.Parent), foot) or "no edge")
			local want, was = NEW[key], OLD[key]
			T.check(math.abs(w - want[1]) <= 6 and math.abs(h - want[2]) <= 3, tag .. ": the new size", fmt("%.1fx%.1f, want about %dx%d", w, h, want[1], want[2]))
			T.check(w < was[1] and h < was[2] and w * h <= 0.75 * was[1] * was[2], tag .. ": smaller both ways, at least a quarter less area than before",
				fmt("%.0fx%.0f, was %dx%d (%.0f%%)", w, h, was[1], was[2], 100 * w * h / (was[1] * was[2])))
			-- centred, or pushed left by RUN with its gap
			local run = pg():FindFirstChild("MobileControls") and pg().MobileControls:FindFirstChild("RunButton", true)
			local limit = (run and shown(run)) and rect(run).X or math.huge
			local off = (r.X + r.R) / 2 - s[1] / 2
			T.check(math.abs(off) <= 1 or (off < 0 and limit - r.R <= 14), tag .. ": centred (or right beside RUN where RUN stands in its way)", fmt("%.1f px off the middle", off))
			-- what the neighbours read is this box
			local inset = Mock.TopInset or 0
			local L = HC.GetLayout()
			T.check(L.Vitals ~= nil and math.abs(L.Vitals.Y + inset - r.Y) <= 1 and math.abs(L.Vitals.H - h) <= 1 and math.abs(L.Vitals.X - r.X) <= 1
				and math.abs(hudGui():GetAttribute("BottomCentreTop") + inset - r.Y) <= 1 and math.abs(hudGui():GetAttribute("BottomLeftTop") + inset - r.Y) <= 1,
				tag .. ": GetLayout and the published edges are the card's box")
			match()
			T.check(shown(v) and math.abs(rect(v).B - r.B) <= 0.5, tag .. ": a match keeps it on the same foot", show(rect(v)))
		end)
	end
	-- portrait phones: the stick and the jump button leave no row on the edge; the card takes the lowest row they leave, none
	-- of it on another key. (Its foot on 8fe44681: 540 and 684. hc-hud3, owner decision 89: RUN stands left of DASH now, on its last spot
	-- at 360 x 640: there the card ends over RUN)
	for _, s in ipairs({ { 360, 640, true, 496 }, { 390, 844, true, 688 } }) do
		at(s, "foot place", function(tag)
			local v = vitals()
			local r = rect(v)
			T.check(shown(v) and math.abs(r.B - s[4]) <= 1 and r.B - r.Y < 90, tag .. ": the lower card on the lowest row over the stick and the jump button", show(r))
		end)
	end
	KC.flushErrors("hc_h2_foot_place")
end)

----------------------------------------------------------------------------------------------------
-- every shown text of the card: at the floor, whole in its box at its real width and no taller than it
local function textsRead(tag)
	local small, cut, seen = {}, {}, 0
	for _, d in ipairs(vitals():GetDescendants()) do
		if d:IsA("TextLabel") and shown(d) and d.Text ~= "" and d.Visible then
			local k = scaleOf(d)
			local size = d.TextSize
			local lim = d:FindFirstChildOfClass("UITextSizeConstraint")
			if d.TextScaled and lim then
				-- (TextScaled: the biggest size between the limits at which the words fit)
				size = lim.MinTextSize
				for t = lim.MaxTextSize, lim.MinTextSize, -1 do
					if (SmokeCommon.RealWidth(d.Text, t * k, d.Font, true) or 0) <= d.AbsoluteSize.X and t * k <= d.AbsoluteSize.Y then
						size = t
						break
					end
				end
			end
			seen = seen + 1
			if size * k < FLOOR - 0.01 then
				small[#small + 1] = fmt("%s %.1f px", d.Name, size * k)
			end
			local w = SmokeCommon.RealWidth(d.Text, size * k, d.Font, true) or 0
			if w > d.AbsoluteSize.X + 0.5 or size * k > d.AbsoluteSize.Y + 0.5 then
				cut[#cut + 1] = fmt("%s '%s' %.1fx%.1f in %.1fx%.1f", d.Name, d.Text, w, size * k, d.AbsoluteSize.X, d.AbsoluteSize.Y)
			end
		end
	end
	T.check(seen >= 2 and #small == 0, tag .. ": every text at the 14.4 px floor or more", table.concat(small, ", "))
	T.check(#cut == 0, tag .. ": every text whole in its box", table.concat(cut, "; "))
end
-- a pixel icon's drawn ink (its cell runs), screen px
local function inkOf(icon)
	local out
	for _, c in ipairs(icon and icon:GetDescendants() or {}) do
		if c:IsA("GuiObject") and c.AbsoluteSize.X > 0 and c.BackgroundTransparency < 1 then
			local r = rect(c)
			out = out and { X = math.min(out.X, r.X), Y = math.min(out.Y, r.Y), R = math.max(out.R, r.R), B = math.max(out.B, r.B) } or r
		end
	end
	return out
end
local function iconIn(tag, what, icon, box, air)
	local ink = inkOf(icon)
	if T.check(ink ~= nil and box ~= nil, tag .. ": (setup) the " .. what .. " is drawn") then
		T.check(ink.X >= box.X + air - 0.05 and ink.R <= box.R - air + 0.05 and ink.Y >= box.Y + air - 0.05 and ink.B <= box.B - air + 0.05,
			tag .. ": the " .. what .. " stands whole inside its place, " .. air .. " px of air round it", fmt("ink %s in %s", show(ink), show(box)))
	end
end
local function lit(root, n)
	local c = 0
	for i = 1, n + 1 do
		local b = root and root:FindFirstChild("Block" .. i)
		if b and shown(b) and b.AbsoluteSize.X >= 5 then
			c = c + 1
		end
	end
	return c
end

S.hc_h2_foot_look = guarded("hc_h2_foot_look", function()
	local Config, Theme = shared("Config"), shared("Theme")
	local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	for _, s in ipairs(sizes(true)) do
		at(s, "foot look", function(tag)
			local slim = s[3] and s[1] > s[2]
			local pc = not s[3]
			if not T.check(vitals() ~= nil and shown(vitals()), tag .. ": the vitals show") then
				return
			end
			local tab, card = part("NameTab"), part("Card")
			local edge = card and card:FindFirstChildOfClass("UIStroke")
			T.check(card ~= nil and card.BackgroundColor3 == Theme.Sign.Stone and card:FindFirstChild("Lip") ~= nil and edge ~= nil and edge.Color == Theme.Sign.Wood,
				tag .. ": the stone card on its lip in its wood edge")
			T.check(tab ~= nil and shown(tab) and tab.BackgroundColor3 == Theme.Sign.Wood and tab.PlayerName.Text == lp.DisplayName and rect(tab).Y < rect(card).Y,
				tag .. ": the wood name tab over its top edge, the whole name", tab and tab.PlayerName.Text)
			T.check(part("Heart") ~= nil and shown(part("Heart")) and lit(part("HpTrack", "HealthBar"), 5) == 5 and shown(part("HpTrack", "Divider")) and shown(part("HpTrack", "HealthNumber")),
				tag .. ": the heart, five HP blocks, the divider and the number")
			local dashes = math.floor(Config.Physics.MaxStamina / Config.Physics.DashStaminaCost)
			T.check(shown(part("StaminaGroup", "StaminaBadge")) and lit(part("StaminaGroup", "StaminaBar"), dashes) == dashes, tag .. ": the bolt and a block for each dash")
			T.check(shown(tab.Stamp) == not slim and shown(tab.Trophies) == not slim and shown(part("StaminaGroup", "DashState")) == not slim and shown(part("StaminaGroup", "DashKey")) == pc,
				tag .. (slim and ": one row, no stamp, trophies, dash words or key (the phone's form as before)" or ": the stamp, the trophies, the dash words" .. (pc and " and the dash key" or "")))
			-- one crisp card: every part on whole screen px
			local soft = {}
			for _, d in ipairs({ card, tab, part("HpTrack"), part("StaminaGroup"), part("HpTrack", "HealthBar", "Block1"), part("StaminaGroup", "StaminaBar", "Block2"), part("StaminaGroup", "DashKey") }) do
				local r = rect(d)
				for _, n in ipairs({ r.X, r.Y, r.R, r.B }) do
					if shown(d) and math.abs(n - math.floor(n + 0.5)) > 0.02 then
						soft[d.Name] = true
					end
				end
			end
			local names = {}
			for n in pairs(soft) do
				names[#names + 1] = n
			end
			T.check(#names == 0, tag .. ": its parts sit on whole screen px", table.concat(names, ", "))
			textsRead(tag)
			local stFace, hpT = rect(part("StaminaGroup", "Face")), rect(part("HpTrack"))
			iconIn(tag, "bolt", part("StaminaGroup", "StaminaBadge", "Icon"), stFace, 1)
			local cardR = rect(card)
			iconIn(tag, "heart", part("Heart", "Icon"), { X = cardR.X, Y = cardR.Y, R = hpT.X, B = cardR.B - card.Lip.AbsoluteSize.Y }, 1)
			if not slim then
				local tr = rect(tab.Trophies)
				iconIn(tag, "trophy", tab.Trophies:FindFirstChild("Icon"), { X = tr.X, Y = tr.Y, R = tr.R, B = cardR.Y }, 1)
			end
			if pc then
				local key = part("StaminaGroup", "DashKey", "Block")
				local kr = rect(key)
				iconIn(tag, "dash icon", key:FindFirstChild("Icon"), { X = kr.X, Y = kr.Y, R = kr.R, B = kr.B - key.Lip.AbsoluteSize.Y }, 1)
				-- each dash state's words have the room
				local label = part("StaminaGroup", "DashState")
				local k = scaleOf(label)
				for _, words in ipairs({ { "Dash ready" }, { "Recharging", "Charging" }, { "Out of stamina", "No stamina" } }) do
					local fits = false
					for _, w in ipairs(words) do
						fits = fits or (SmokeCommon.RealWidth(w, label.TextSize * k, label.Font, true) or 999) <= label.AbsoluteSize.X
					end
					T.check(fits, tag .. ": room for '" .. words[#words] .. "'", fmt("%.0f px", label.AbsoluteSize.X))
				end
			end
			-- downed
			if hum then
				lp:SetAttribute(Config.Attr.Downed or "Downed", true)
				KC.advance(0.6)
				T.check(part("HpTrack", "HealthNumber").Text == "DOWNED" and shown(part("DownedNotice")), tag .. ": downed: DOWNED and the notice")
				textsRead(tag .. " downed")
				lp:SetAttribute(Config.Attr.Downed or "Downed", false)
				KC.advance(0.6)
			end
		end)
	end
	-- a 20-letter name: whole on the slim bar's tag, never past the card
	local was = lp.DisplayName
	lp.DisplayName = "SkyClimberSuper_2010"
	for _, s in ipairs(sizes(false)) do
		at(s, "foot look, 20 letters", function(tag)
			KC.advance(1)
			local tab, card = part("NameTab"), part("Card")
			textsRead(tag)
			T.check(shown(tab) and rect(tab).R <= rect(card).R, tag .. ": the tab ends on the card", show(rect(tab)))
			T.check(tab.PlayerName.Text == lp.DisplayName, tag .. ": the whole name", tab.PlayerName.Text)
		end)
	end
	lp.DisplayName = was
	KC.advance(1)
	KC.flushErrors("hc_h2_foot_look")
end)

----------------------------------------------------------------------------------------------------
-- the match card's box on 8fe44681 (screen px, this file's two-player match): decision 85 leaves it as it was
local MATCH = { ["640x360"] = { 162.8, 70, 297.6, 148 }, ["667x375"] = { 162.8, 70, 297.6, 148 }, ["780x360"] = { 162.8, 70, 297.6, 148 },
	["844x390"] = { 96.7, 70, 297.6, 170.4 }, ["1280x720"] = { 84, 70, 432, 148 }, ["1920x1080"] = { 84, 70, 540, 185 }, -- (hc-hud3, owner decision 89: this phone world with
	-- a keyboard has the round menu keys from the top left, 20 .. 76: the card stands right of them; a real PC is unchanged)
	["360x640"] = { 20, 70, 297.6, 170.4 }, ["390x844"] = { 20, 70, 297.6, 170.4 } }

S.hc_h2_foot_clear = guarded("hc_h2_foot_clear", function()
	for _, s in ipairs(sizes(true)) do
		at(s, "foot clear", function(tag, key)
			local function clear(when)
				local v = vitals()
				if not T.check(v ~= nil and shown(v), tag .. when .. ": the vitals show") then
					return
				end
				-- its ink: the card and its tab in their wood edges
				local inks = {}
				for _, n in ipairs({ "Card", "NameTab" }) do
					local p = part(n)
					if p and shown(p) then
						local r, e = rect(p), p:FindFirstChildOfClass("UIStroke").Thickness * scaleOf(p)
						inks[#inks + 1] = { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e }
					end
				end
				local others = {}
				local function add(name, obj)
					if obj and shown(obj) and obj.AbsoluteSize.X > 0 then
						local r = rect(obj)
						others[#others + 1] = { name, r }
					end
				end
				local mobile = pg():FindFirstChild("MobileControls")
				for _, d in ipairs(s[3] and mobile and mobile:GetDescendants() or {}) do
					if d:IsA("GuiButton") then
						add(d.Name, d)
					end
				end
				local menu = pg():FindFirstChild("NimbusMenu")
				for _, d in ipairs(menu and menu:GetDescendants() or {}) do
					if d:IsA("GuiButton") and d.Name:find("^MenuButton_") then
						add(d.Name, d)
					end
				end
				add("the match card", hudGui():FindFirstChild("MatchPanel", true))
				add("the wallet", hudGui():FindFirstChild("Currency", true))
				local gx, gy, gs = hudGui():GetAttribute("GiftLeft"), hudGui():GetAttribute("GiftTop"), hudGui():GetAttribute("GiftSize")
				if (gs or 0) > 0 then
					local i = Mock.TopInset or 0
					others[#others + 1] = { "the gift", { X = gx, Y = gy + i, R = gx + gs, B = gy + i + gs } }
				end
				if s[3] then
					others[#others + 1] = { "Roblox's jump button", { X = s[1] - 115, Y = s[2] - 90, R = s[1] - 45, B = s[2] - 20 } }
					others[#others + 1] = { "Roblox's stick ring", { X = 0, Y = s[2] - 93, R = 93, B = s[2] } }
				end
				local bad = {}
				for _, o in ipairs(others) do
					for _, ink in ipairs(inks) do
						if airOf(ink, o[2]) < 4 - 0.05 then
							bad[#bad + 1] = fmt("%s %.1f px", o[1], airOf(ink, o[2]))
						end
					end
				end
				T.check(#others >= 2 and #bad == 0, tag .. when .. ": 4 px of air off every neighbour (" .. #others .. ")", table.concat(bad, ", "))
			end
			clear("")
			match()
			clear(" in a match")
			local panel = hudGui():FindFirstChild("MatchPanel", true)
			local r = panel and rect(panel)
			local want = MATCH[key]
			T.check(want ~= nil and r ~= nil and math.abs(r.X - want[1]) <= 0.6 and math.abs(r.Y - want[2]) <= 0.6 and math.abs(r.R - r.X - want[3]) <= 0.6 and math.abs(r.B - r.Y - want[4]) <= 0.6,
				tag .. ": the match card keeps its place and size of before", r and fmt("%.1f, %.1f, %.1f, %.1f", r.X, r.Y, r.R - r.X, r.B - r.Y) or "none")
		end)
	end
	-- the smallest gate phone's party pad: the wallet and the gift stand under the panel, on the bar's row
	at({ 568, 320, true }, "foot clear, the party pad", function(tag)
		T.check(shown(vitals()), tag .. ": (setup) the bar shows before the pad")
		KC.toClient("PartyState", { PortalId = "Obby", Level = "Medium", Stars = 2, LeaderUserId = 77, DifficultyName = "Medium",
			Players = { { UserId = 77, Name = "Buddy" }, { UserId = lp.UserId, Name = lp.Name } }, Max = 4, Countdown = 11, Locked = true })
		lp:SetAttribute("PortalLocked", "Obby")
		KC.advance(1.5)
		local v, wallet = rect(vitals()), rect(hudGui():FindFirstChild("Currency", true))
		local inset = Mock.TopInset or 0
		local gx, gy, gs = hudGui():GetAttribute("GiftLeft"), hudGui():GetAttribute("GiftTop") + inset, hudGui():GetAttribute("GiftSize")
		local air = airOf(v, wallet)
		if gs > 0 then
			air = math.min(air, airOf(v, { X = gx, Y = gy, R = gx + gs, B = gy + gs }))
		end
		T.check(not shown(vitals()) or air >= 4, tag .. ": the bar is clear of the wallet and the gift, or steps aside", fmt("shown, %.1f px", air))
		KC.toClient("PartyState", nil)
		lp:SetAttribute("PortalLocked", nil)
		KC.advance(1.5)
		T.check(shown(vitals()), tag .. ": back once the pad's panel goes")
	end)
	KC.flushErrors("hc_h2_foot_clear")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_foot_fight = guarded("hc_h2_foot_fight", function()
	local HC = client("Controllers/HudController")
	for _, s in ipairs(sizes(true)) do
		at(s, "foot fight", function(tag)
			local before = rect(vitals())
			HC.SetVitalsHidden("Battle", true)
			KC.advance(0.6)
			local L = HC.GetLayout()
			T.check(not shown(vitals()) and L.Vitals == nil and L.VitalsSlot ~= nil, tag .. ": a fighter's card is put away")
			if not s[3] then
				local k = s[2] >= 1080 and 1 or 0.8
				local h = math.floor(128 * k + 0.5)
				local areaH = s[2] - (Mock.TopInset or 0)
				local want = { X = math.floor(s[1] / 2 - 215 * k + 0.5), Y = math.floor(areaH - 78 * k - 8 + 0.5) - h, W = 430 * k, H = h }
				local o = L.OrdersSlot
				T.check(o ~= nil and math.abs(o.X - want.X) <= 0.6 and math.abs(o.Y - want.Y) <= 0.6 and math.abs(o.W - want.W) <= 0.6 and math.abs(o.H - want.H) <= 0.6,
					tag .. ": Cheer up! / Retreat keep the box they had (430 x 128 design px, 78 + 8 px over the edge)",
					fmt("%s, want %.0f,%.0f %.0fx%.0f", o and fmt("%.1f,%.1f %.1fx%.1f", o.X, o.Y, o.W, o.H) or "no OrdersSlot", want.X, want.Y, want.W, want.H))
			end
			HC.SetVitalsHidden("Battle", false)
			KC.advance(0.6)
			local r = rect(vitals())
			T.check(shown(vitals()) and math.abs(r.X - before.X) <= 0.5 and math.abs(r.B - before.B) <= 0.5, tag .. ": the fight over, it is back on its foot", show(r))
		end)
	end
	KC.flushErrors("hc_h2_foot_fight")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_foot_windows = guarded("hc_h2_foot_windows", function()
	local Pets, Shop, Fusion, Picker = client("Controllers/PetsController"), client("Controllers/ShopController"), client("Controllers/FusionController"), client("UI/PetPicker")
	local list = {
		{ "Pets", function() Pets.Open() end, function() Pets.Close() end, Pets.IsOpen },
		{ "Shop", function() Shop.Open() end, function() Shop.Close() end, Shop.IsOpen },
		{ "Fusion", function() Fusion.Open() end, function() Fusion.Close() end, Fusion.IsOpen },
		{ "the pet picker", function() Picker.Open({ Context = "Train", Title = "Pick" }) end, function() Picker.Close() end, Picker.IsOpen },
	}
	for _, s in ipairs({ { 1280, 720, false }, { 1920, 1080, false }, { 1024, 768, true }, { 844, 390, true } }) do
		at(s, "foot windows", function(tag)
			for _, w in ipairs(list) do
				w[2]()
				KC.advance(1)
				if T.check(w[4]() == true, tag .. ": (setup) " .. w[1] .. " opens") then
					T.check(not shown(vitals()), tag .. ": " .. w[1] .. " open, the card is put away (no half card under its foot)", show(rect(vitals())))
				end
				w[3]()
				KC.advance(1)
				T.check(shown(vitals()), tag .. ": " .. w[1] .. " closed, the card is back")
			end
		end)
	end
	KC.flushErrors("hc_h2_foot_windows")
end)

----------------------------------------------------------------------------------------------------
-- Milestone 2, the boss line (owner decision 85 A "one top line"): a fighter's top card is one line in Roblox's top band.
--   hc_h2_line_place   raid (enraged, two waves, three teams), dungeon, duel and ring at the six sizes: the line stands whole in the
--                      band, right of our pill (and a duel's wallet), left of Roblox's "..."; nothing of it over the fight; its
--                      parts never on each other, every text whole and at the floor
--   hc_h2_line_says    which chips each width shows; DASH! follows the battle's flag alone; all four bosses, enraged, with a share
--                      of 100 %; a duel's 20-letter rival; the health number and blocks follow a hit
--   hc_h2_line_leave   Leave 60 px or more off Roblox's "...", 44 px to tap, two presses (the words in two rows, whole), disarmed
--                      after 3 s; none in a duel and a dungeon
--   hc_h2_line_drop    no room in the band (a portrait phone, a wide phone with 250 px free): the line under it, nothing on it; back in
--                      the band the moment there is room
--   hc_h2_line_news    a phone's news: the wave, the anger, the players, each once, in the slot under the band, none in the first two
--                      seconds, none on a PC, none for a spectator; they wait while the red sign shows
--   hc_h2_line_out     the red sign under the line, between the fighter card and the list, words whole
--   hc_h2_line_keeps   the pet card, the helpers, CHEER / BACK, the enemy list and the thumb keys stand where they did on 8fe44681
--   hc_h2_line_sizes   the line (raid, dungeon, duel, ring; Leave asked too) at screens outside the six: 1440 and 2160 px tall PCs, a
--                      small laptop, 414 x 896, 932 x 430; each chip's icon inside its chip
--   hc_h2_line_turn    the screen turns while Leave is armed: the card stays under its parts in every mode
--   hc_h2_dungeon_chip a wide phone's dungeon fight: the run's own chip leaves the band to the line
--   hc_h2_line_watch   a spectator keeps the card under the band with its WATCHING tag (and none of the fighter's chips)
----------------------------------------------------------------------------------------------------
local H2 = { Seq = 0 }
local SMALL = { 640, 360, true }
function H2.team(count, skip, level)
	local out, kinds = {}, {}
	for _, def in ipairs(shared("PetCatalog").Pets) do
		local sp = type(def.Special) == "table" and def.Special.Kind or nil
		if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
			if skip > 0 then
				skip = skip - 1
			elseif #out < count then
				kinds[sp] = true
				out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = level + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
			end
		end
	end
	return out
end
-- a battle sent the way BattleService sends it (smoke_hc_fight.lua's). opts: Full (the boss at 28 %: it gets angry and sends its
-- waves), Rival (a name), Watch (from the stands), Plain (a dungeon wave without a boss), Seconds
function H2.battle(mode, opts)
	opts = opts or {}
	local Sim, BCat = shared("BattleSim"), shared("BattleCatalog")
	H2.Seq = H2.Seq + 1
	local me, id = lp.UserId, "h2_" .. mode .. H2.Seq
	local mine = { Owner = opts.Watch and 79 or me, Side = 1, Pets = H2.team(3, 0, 30), Auto = true }
	local setup, extra, wave = { Seed = 11, Id = id, Mode = mode }, {}, nil
	if mode == "Raid" then
		setup.Boss = "storm_titan"
		setup.Teams = { mine, { Owner = 77, Side = 1, Pets = H2.team(3, 2, 26), Auto = true }, { Owner = 78, Side = 1, Pets = H2.team(3, 4, 28), Auto = true } }
		extra.Raid = { Tier = "Starter", BossId = "storm_titan" }
	elseif mode == "Dungeon" then
		setup.Zone, setup.TimeLimit, setup.Teams = { X = 44, Z = 44 }, 90, { mine }
		extra.Dungeon = { Floor = 3, Room = 2, Wave = 1, Waves = 3, Name = "Ember Hall", Boss = false }
		wave = H2.team(4, 3, 24)
		for _, p in ipairs(wave) do
			p.Wild = true
		end
		wave[#wave].Boss = opts.Plain ~= true
	elseif mode == "Duel" then
		setup.Teams = { mine, { Owner = 78, Side = 2, Pets = H2.team(3, 3, 30), Auto = true } }
	else
		setup.Round, setup.Zone, setup.TimeLimit = 8, { X = 44, Z = 44 }, 90
		setup.Teams = { mine, BCat.ChampionTeam(8, 7) }
		extra.Ring = { Round = 8, Best = 12, Start = 1, Champion = {} }
	end
	local sim = Sim.new(setup)
	if wave then
		sim:SpawnEnemies(wave, { Wave = 1, Anchor = { 0, 12 } })
	end
	local b = { Id = id, Sim = sim }
	function b.Send(kind, payload)
		KC.toClient("BattleState", kind, payload, id)
	end
	function b.Run(seconds, each)
		for i = 1, math.floor(seconds / 0.1 + 0.5) do
			if each then
				each(i)
			end
			local evs = sim:Step(0.1)
			if #evs > 0 then
				b.Send("Events", evs)
			end
			local snap = sim:Snapshot()
			snap.BattleId = id
			b.Send("Snapshot", snap)
			KC.advance(0.1)
		end
	end
	function b.End()
		b.Send("End", { BattleId = id, Mode = mode, Outcome = "Left", Won = false, Spectator = opts.Watch == true, Reason = "Left", Rewards = {} })
		KC.advance(0.2)
	end
	local d = sim:Describe()
	d.BattleId = id
	d.Zone = { CFrame = CFrame.new(0, 300, 0), Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
	d.Names = { [tostring(me)] = lp.Name, ["77"] = "Buddy", ["78"] = opts.Rival or "Rival" }
	d.Side, d.Spectator, d.T = opts.Watch and 0 or 1, opts.Watch == true, sim:Time()
	for k, v in pairs(extra) do
		d[k] = v
	end
	local team = not opts.Watch and sim:TeamOf(me)
	if team then
		d.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed,
			Cooldowns = { Element = team.Cooldowns.Element, Dash = team.Cooldowns.Dash, Swap = team.Cooldowns.Swap, Buff = {} } }
	end
	lp:SetAttribute("InBattle", (not opts.Watch) and id or nil)
	b.Send("Start", d)
	b.Run(opts.Seconds or 1.5, function(i)
		if opts.Full and i == 2 and sim.boss then
			sim.boss.hp = sim.boss.maxHp * 0.28 -- (after the joins' max HP: the next step enrages it and sends both waves)
		end
	end)
	return b
end
function H2.part(name)
	local bg = pg():FindFirstChild("NimbusBattle")
	return bg and bg:FindFirstChild(name, true)
end
-- a battle at a screen size, Roblox's top band as render_gui draws it; free: the band's right end (nil = "..." alone)
function H2.fight(s, label, mode, opts, fn, free)
	local BC = client("Controllers/BattleController")
	local MC = s[3] and client("Controllers/MovementController")
	at(s, label, function(tag, key)
		Mock.TopbarInset = s[3] and Rect.new(112, 0, free or (s[1] - 72), 58) or nil
		if MC and MC._TouchButtons then
			MC._TouchButtons(true)
		end
		local b = H2.battle(mode, opts)
		KC.advance(0.6)
		local ok, err = pcall(fn, tag, b, BC._St.battle, BC._Hud, key)
		Mock.TopbarInset = nil
		pcall(b.End)
		lp:SetAttribute("InBattle", nil)
		pcall(BC.HideResult)
		KC.advance(8) -- (the last toast gone)
		if MC and MC._TouchButtons then
			MC._TouchButtons(false)
		end
		if not ok then
			error(err, 0)
		end
	end)
end
-- the line's shown leaf parts: { name, rect with its edge, object }
function H2.leaves()
	local out = {}
	for _, d in ipairs(H2.part("TopCard"):GetDescendants()) do
		local text = d:IsA("TextLabel") and (d.Text ~= "" or d.BackgroundTransparency < 1)
		if (text or d.Name == "Hp" or d.Name == "Portrait") and shown(d) then
			local r = rect(d)
			local e = d:FindFirstChildOfClass("UIStroke")
			local t = e and e.Thickness * scaleOf(d) or 0
			if text and d.BackgroundTransparency >= 1 then
				-- (bare words: as wide as they are drawn)
				local w = SmokeCommon.RealWidth(d.Text, d.TextSize, d.Font, true) * scaleOf(d)
				if d.TextXAlignment == Enum.TextXAlignment.Right then
					r.X = math.max(r.X, r.R - w)
				elseif d.TextXAlignment == Enum.TextXAlignment.Left then
					r.R = math.min(r.R, r.X + w)
				end
				local mid, half = (r.Y + r.B) / 2, d.TextSize * scaleOf(d) * 0.5
				r.Y, r.B = math.max(r.Y, mid - half), math.min(r.B, mid + half)
			end
			out[#out + 1] = { d.Name, { X = r.X - t, Y = r.Y - t, R = r.R + t, B = r.B + t }, d }
		end
	end
	local leave = H2.part("LeaveButton")
	if leave and shown(leave) then
		out[#out + 1] = { "Leave", rect(leave), leave }
	end
	return out
end
-- the line whole, its parts apart, its texts whole and at the floor
function H2.clean(tag)
	local top = rect(H2.part("TopCard"))
	local list, bad = H2.leaves(), {}
	for i, a in ipairs(list) do
		if a[2].X < top.X - 0.5 or a[2].R > top.R + 0.5 or a[2].Y < top.Y - 0.5 or a[2].B > top.B + 0.5 then
			bad[#bad + 1] = a[1] .. " " .. show(a[2]) .. " leaves the line " .. show(top)
		end
		for j = i + 1, #list do
			local c = list[j]
			local need = (a[1] == "Leave" or c[1] == "Leave") and 3 or 0.4
			if airOf(a[2], c[2]) < need then
				bad[#bad + 1] = a[1] .. " " .. show(a[2]) .. " on " .. c[1] .. " " .. show(c[2])
			end
		end
		local d = a[3]
		if d:IsA("TextLabel") and d.Text ~= "" then
			local size = d.TextSize * scaleOf(d)
			if size < FLOOR - 0.05 then
				bad[#bad + 1] = fmt("%s '%s' %.1f px", d.Name, d.Text, size)
			end
			local pad = d:FindFirstChildOfClass("UIPadding")
			local room = d.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0) * scaleOf(d)
			local w = SmokeCommon.RealWidth(d.Text, d.TextSize, d.Font, true) * scaleOf(d)
			if w > room + 0.6 then
				bad[#bad + 1] = fmt("%s '%s' %.1f px wide in %.1f", d.Name, d.Text, w, room)
			end
		end
	end
	for _, a in ipairs(list) do
		local box = a[3]:FindFirstChild("LeadIcon")
		if box and shown(box) then
			for _, d in ipairs(box:GetDescendants()) do
				if d:IsA("Frame") and d.BackgroundTransparency < 1 and shown(d) then
					local i = rect(d)
					if i.X < a[2].X - 0.75 or i.R > a[2].R + 0.75 or i.Y < a[2].Y - 0.75 or i.B > a[2].B + 0.75 then
						bad[#bad + 1] = a[1] .. "'s icon " .. show(i) .. " sticks out of " .. show(a[2])
						break
					end
				end
			end
		end
	end
	T.check(#bad == 0, tag .. ": the line's parts stand apart, inside it, their texts whole and at the floor", table.concat(bad, "; "))
end
function H2.pill()
	local bar = pg():FindFirstChild("NimbusTopBar")
	return bar and bar:GetAttribute("PillRight") or 0
end
function H2.names()
	local out = {}
	for _, l in ipairs(H2.leaves()) do
		out[l[1]] = l[3]
	end
	return out
end
function H2.words(o)
	return o and ("'" .. tostring(o.Text) .. "'") or "none"
end
function H2.freeEnd(s, free)
	return free or (s[1] - 72)
end

----------------------------------------------------------------------------------------------------
S.hc_h2_line_place = guarded("hc_h2_line_place", function()
	for _, s in ipairs(sizes(false)) do
		for _, c in ipairs({ { "Raid", { Full = true } }, { "Dungeon", {} }, { "Dungeon", { Plain = true } }, { "Duel", {} }, { "Ring", {} } }) do
			H2.fight(s, "line place " .. c[1] .. (c[2].Plain and " plain" or ""), c[1], c[2], function(tag)
				local top = H2.part("TopCard")
				if not T.check(top ~= nil and shown(top), tag .. ": the line shows") then
					return
				end
				local r = rect(top)
				T.check(r.Y >= 3 and r.B <= 54, tag .. ": whole in Roblox's top band (58 px)", show(r))
				T.check(r.X >= H2.pill() + 8 and r.R <= H2.freeEnd(s) + 0.5, tag .. ": between our pill and Roblox's '...'", fmt("%s, pill %d, free to %d", show(r), H2.pill(), H2.freeEnd(s)))
				local cur = hudGui():FindFirstChild("Currency", true)
				T.check(r.X - H2.pill() >= 12, tag .. ": 12 px or more of air to our pill's box", fmt("%.1f px", r.X - H2.pill()))
				if cur and shown(cur) then
					T.check(airOf(rect(cur), r) >= 6, tag .. ": clear of the wallet", show(rect(cur)) .. " vs " .. show(r))
				end
				for _, l in ipairs(H2.leaves()) do
					T.check(l[2].B <= 58, tag .. ": " .. l[1] .. " is in the band, not over the fight", show(l[2]))
				end
				if s[3] and (c[1] == "Raid" or (c[1] == "Dungeon" and not c[2].Plain)) then
					-- (15: the 14 px gap ends on a whole design px, 14.4 beside hc-hud3's narrower buttons)
					T.check(r.R >= H2.freeEnd(s) - 6 and r.X <= H2.pill() + 15, tag .. ": a phone's boss line takes the whole free band", show(r))
				elseif not s[3] then
					local off = math.abs((r.X + r.R) / 2 - s[1] / 2)
					T.check(off <= 2 or math.abs(r.X - (H2.pill() + 22)) <= 2, tag .. ": a PC's line is centred, or starts at the pill", fmt("%.1f px off", off))
				end
				H2.clean(tag)
			end)
		end
	end
	KC.flushErrors("hc_h2_line_place")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_says = guarded("hc_h2_line_says", function()
	local RED = shared("Theme").Sign.RedLip
	for _, s in ipairs(sizes(true)) do
		H2.fight(s, "line says", "Raid", { Full = true }, function(tag, b, B, Hud)
			b.Send("Share", { Share = 0.18 })
			B.lethalPending = false
			KC.advance(0.3)
			local r = rect(H2.part("TopCard"))
			local wide = r.R - r.X >= 470
			local n = H2.names()
			T.check(n.BossName and n.BossName.Text == "Storm Titan" and n.Timer ~= nil and n.Text ~= nil and n.Hp ~= nil, tag .. ": the boss's name, health and the clock")
			T.check(n.SharePill and n.SharePill.Text:find("18%%") ~= nil, tag .. ": my share", H2.words(n.SharePill))
			if wide then
				T.check(n.Enraged and n.Enraged.Text == "Enraged" and n.Wave and n.Wave.Text == "Wave 2/2", tag .. ": a wide line says Enraged and the wave in words", H2.words(n.Enraged) .. H2.words(n.Wave))
				T.check(n.Element ~= nil, tag .. ": ...and the element")
				T.check(r.R - r.X < 520 or (n.Players and n.Players.Text == "3"), tag .. ": ...and the players from 520 px on", H2.words(n.Players))
				T.check(n.Text.Text:find(" / ", 1, true) ~= nil, tag .. ": the health over its most", n.Text.Text)
			else
				T.check(n.Wave == nil and n.Players == nil and n.Enraged and n.Enraged.Text == "", tag .. ": a narrow line keeps to icons, no wave, no players", H2.words(n.Enraged))
			end
			if not s[3] then
				T.check(n.Element and n.Element.Text == "Storm" and n.Players and n.Players.Text == "3" and n.SharePill.Text:find("Gold 25%%") ~= nil,
					tag .. ": a PC's line says the element, the players and the next medal too", H2.words(n.Element) .. H2.words(n.Players) .. H2.words(n.SharePill))
			end
			T.check(H2.part("ModeCard"):FindFirstChild("Lip").BackgroundColor3 == RED, tag .. ": an angry boss's line stands on a red lip")
			-- DASH! is the battle's own flag
			B.lethalPending = true
			KC.advance(0.3)
			n = H2.names()
			T.check(n.Enraged and n.Enraged.Text == "DASH!", tag .. ": DASH! while the deadly attack is on its way", H2.words(n.Enraged))
			T.check((n.SharePill ~= nil) == wide, tag .. ": a narrow line's share steps aside for it, a wide line's stays")
			H2.clean(tag .. " DASH!")
			B.enraged = false
			KC.advance(0.3)
			T.check(H2.names().Enraged == nil and H2.part("ModeCard"):FindFirstChild("Lip").BackgroundColor3 ~= RED, tag .. ": a calm boss's line has no skull and no red lip")
			B.enraged, B.lethalPending = true, false
			KC.advance(0.3)
			n = H2.names()
			T.check(n.Enraged and n.Enraged.Text ~= "DASH!" and n.SharePill ~= nil, tag .. ": the attack over, the share is back")
			-- every boss, the longest names, the widest share
			local boss, count = B.boss, 0
			for id, def in pairs(shared("BattleCatalog").Bosses) do
				count = count + 1
				boss.name, boss.element = def.Name or id, def.Element or boss.element
				b.Send("Share", { Share = 1 })
				KC.advance(0.3)
				local got = H2.names()
				T.check(got.BossName and got.BossName.Text == boss.name, tag .. ": " .. boss.name .. "'s whole name, angry, with a share of 100%", H2.words(got.BossName))
				T.check(got.Enraged ~= nil and got.SharePill ~= nil, tag .. ": ...the skull and the share kept")
				b.Send("Share", { Share = 0.18 })
				KC.advance(0.3)
				T.check(s[1] < s[2] or H2.names().Element ~= nil, tag .. ": ...and the element, at a share of 18%")
				H2.clean(tag .. " " .. boss.name)
			end
			T.check(count >= 3, tag .. ": (setup) every boss", tostring(count))
			boss.name = "Thunderous Mountain Colossus"
			b.Send("Share", { Share = 0.99 })
			KC.advance(0.3)
			H2.clean(tag .. " a 28-letter boss")
			T.check((H2.names().BossName.Text):sub(1, 8) == "Thundero", tag .. ": a name too long keeps 8 letters or more", H2.names().BossName.Text)
			-- Leave asks while the deadly attack comes: still 8 letters
			B.lethalPending = true
			Mock.Click(H2.part("LeaveButton"):FindFirstChild("LeaveHit"))
			KC.advance(0.3)
			H2.clean(tag .. " a 28-letter boss, DASH!, Leave asked")
			local cut = H2.names()
			T.check(cut.Enraged and cut.Enraged.Text == "DASH!" and cut.BossName.Text:sub(1, 8) == "Thundero", tag .. ": Leave asked under DASH!: the name keeps 8 letters", H2.words(cut.BossName) .. H2.words(cut.Enraged))
			B.lethalPending = false
			KC.advance(3.4)
			-- a hit
			boss.hp = boss.maxHp * 0.5
			KC.advance(0.05)
			T.check(Hud.bossBar.lit == math.ceil(Hud.bossBar.count * boss.hp / boss.maxHp - 1e-6) and Hud.bossBar.lit < Hud.bossBar.count, tag .. ": the blocks follow a hit", Hud.bossBar.lit .. " of " .. Hud.bossBar.count)
		end)
		H2.fight(s, "line duel name", "Duel", { Rival = "Xx_DragonMaster2009x" }, function(tag)
			H2.clean(tag)
			local n = H2.names()
			T.check(n.Mode ~= nil and n.Timer ~= nil and n.Hp == nil, tag .. ": a duel's words and clock, no bar", H2.words(n.Mode))
		end)
		H2.fight(s, "line ring", "Ring", {}, function(tag)
			local n = H2.names()
			T.check(n.Mode and n.Mode.Text:lower():find("round 8", 1, true) ~= nil and n.WinPay and n.WinPay.Text:find("^%+%$") ~= nil, tag .. ": the round and what a win pays", H2.words(n.Mode) .. H2.words(n.WinPay))
			H2.clean(tag)
		end)
		H2.fight(s, "line dungeon", "Dungeon", {}, function(tag)
			local n = H2.names()
			T.check(n.Wave and n.Wave.Text == "Wave 1/3" and n.BossName ~= nil and n.Hp ~= nil, tag .. ": the wave, its boss and the boss's health", H2.words(n.Wave))
			H2.clean(tag)
		end)
	end
	KC.flushErrors("hc_h2_line_says")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_leave = guarded("hc_h2_line_leave", function()
	local BC = client("Controllers/BattleController")
	for _, s in ipairs(sizes(true)) do
		for _, mode in ipairs({ "Raid", "Ring" }) do
			H2.fight(s, "line leave " .. mode, mode, { Full = true }, function(tag)
				local sent, real = {}, BC.Command
				BC.Command = function(cmd)
					sent[#sent + 1] = cmd
					return true
				end
				local ok, err = pcall(function()
					local b = H2.part("LeaveButton")
					if not T.check(b ~= nil and shown(b), tag .. ": Leave shows") then
						return
					end
					local r, top = rect(b), rect(H2.part("TopCard"))
					T.check(r.X >= top.X and r.R <= top.R and r.Y >= top.Y and r.B <= top.B, tag .. ": on the line", show(r))
					if top.B < 58 then
						-- (Roblox's "..." starts 16 px past the free band's end)
						T.check(H2.freeEnd(s) + 16 - r.R >= 60, tag .. ": 60 px or more to Roblox's '...'", fmt("%.1f px", H2.freeEnd(s) + 16 - r.R))
					end
					local pad = b:FindFirstChild("LeaveHit")
					T.check(pad ~= nil and shown(pad) and pad.AbsoluteSize.X >= 43.9 and pad.AbsoluteSize.Y >= 43.9, tag .. ": 44 px to tap", pad and tostring(pad.AbsoluteSize) or "none")
					Mock.Click(pad or b)
					KC.advance(0.1)
					T.check(#sent == 0 and b.Text == ((mode == "Raid") and "No reward!\nTap again" or "Sure?\nTap again"), tag .. ": the first press asks", b.Text)
					local worst = 0
					for line in b.Text:gmatch("[^\n]+") do
						worst = math.max(worst, SmokeCommon.RealWidth(line, b.TextSize, b.Font, true) * scaleOf(b))
					end
					T.check(b.TextSize * scaleOf(b) >= FLOOR - 0.05 and worst <= b.AbsoluteSize.X - 3 and b.AbsoluteSize.Y >= 35.5, tag .. ": ...in two whole rows at the floor", fmt("%.1f px of words on %.1f x %.1f", worst, b.AbsoluteSize.X, b.AbsoluteSize.Y))
					local a = rect(b)
					T.check(math.abs(a.R - r.R) <= 0.6 and a.Y >= top.Y and a.B <= top.B, tag .. ": ...grown to the left, still on the line", show(a))
					KC.advance(3.3)
					T.check(b.Text == "Leave" and math.abs(rect(b).X - r.X) <= 0.6, tag .. ": after 3 s it is Leave again", b.Text)
					Mock.Click(pad or b)
					KC.advance(0.2)
					Mock.Click(pad or b)
					KC.advance(0.1)
					T.check(#sent == 1 and sent[1] == "Forfeit" and b.Text == "Leaving...", tag .. ": two presses leave", table.concat(sent, ",") .. " " .. b.Text)
				end)
				BC.Command = real
				KC.advance(3.4)
				if not ok then
					error(err, 0)
				end
			end)
		end
	end
	for _, mode in ipairs({ "Duel", "Dungeon" }) do
		H2.fight(SMALL, "line leave " .. mode, mode, {}, function(tag)
			T.check(not shown(H2.part("LeaveButton")), tag .. ": no Leave here (as before)")
		end)
	end
	KC.flushErrors("hc_h2_line_leave")
end)

----------------------------------------------------------------------------------------------------
-- the battle HUD's other parts at a moment: { name, rect }
function H2.others()
	local out = {}
	local bg = pg():FindFirstChild("NimbusBattle")
	for _, path in ipairs({ "Fighter", "Helper1", "Helper2", "Cheer", "Retreat", "NextRoundCard" }) do
		local o = bg and bg.Root:FindFirstChild(path, true)
		if o and o:IsA("GuiObject") and shown(o) then
			out[#out + 1] = { path, rect(o) }
		end
	end
	for _, name in ipairs({ "Enemies", "Commands", "RingKeys" }) do -- (hc-hud3, owner decision 89: a touch screen's round keys)
		local holder = H2.part(name)
		for _, o in ipairs(holder and shown(holder) and holder:GetChildren() or {}) do
			if o:IsA("GuiObject") and shown(o) then
				out[#out + 1] = { o.Name, rect(o) }
			end
		end
	end
	local run = pg():FindFirstChild("MobileControls") and pg().MobileControls:FindFirstChild("RunButton", true)
	if run and shown(run) then
		out[#out + 1] = { "Run", rect(run) }
	end
	return out
end
function H2.near(r, list, air)
	local bad = {}
	for _, o in ipairs(list) do
		if airOf(o[2], r) < air then
			bad[#bad + 1] = o[1] .. " " .. show(o[2])
		end
	end
	return bad
end
S.hc_h2_line_drop = guarded("hc_h2_line_drop", function()
	local cases = { { { 360, 640, true } }, { { 390, 844, true } }, { { 320, 568, true } } }
	for _, p in ipairs(PHONES) do
		cases[#cases + 1] = { { p[1], p[2], true }, 480 }
	end
	for _, c in ipairs(cases) do
		local s, free = c[1], c[2]
		-- (a wide phone's duel and ring round need less: their words stay in the band where 250 px hold them)
		for _, m in ipairs(free and { { "Raid", { Full = true } }, { "Dungeon", {} } } or { { "Raid", { Full = true } }, { "Dungeon", {} }, { "Duel", {} }, { "Ring", {} } }) do
			H2.fight(s, "line drop " .. m[1], m[1], m[2], function(tag)
				local r = rect(H2.part("TopCard"))
				T.check(r.Y >= 60 and r.Y <= 58 + 14 and r.B - r.Y <= 48, tag .. ": the line stands right under the band, as slim", show(r))
				T.check(r.X >= 6 and r.R <= s[1] - 6 and (free or r.R - r.X >= s[1] - 24), tag .. ": on the screen" .. (free and "" or ", across it"), show(r))
				local bad = H2.near(r, H2.others(), 4)
				T.check(#bad == 0, tag .. ": 4 px of air to the team, the list and the keys", show(r) .. " vs " .. table.concat(bad, "; "))
				H2.clean(tag)
				if free then
					Mock.TopbarInset = Rect.new(112, 0, s[1] - 72, 58)
					KC.advance(0.4)
					T.check(rect(H2.part("TopCard")).B <= 54, tag .. ": the room back, the line is in the band again", show(rect(H2.part("TopCard"))))
					local row = H2.part("Row1")
					T.check(row ~= nil and shown(row) and rect(row).Y <= 70, tag .. ": ...and the enemy list is back at its own place", row and show(rect(row)) or "none")
				end
			end, free)
		end
	end
	KC.flushErrors("hc_h2_line_drop")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_news = guarded("hc_h2_line_news", function()
	local NC = client("Controllers/NotifyController")
	local function listen(fn)
		local said, real = {}, NC.Toast
		NC.Toast = function(text, kind, seconds)
			said[#said + 1] = text
			return real(text, kind, seconds)
		end
		local ok, err = pcall(fn, said)
		NC.Toast = real
		if not ok then
			error(err, 0)
		end
	end
	local function said(list)
		return table.concat(list, " | ")
	end
	for _, s in ipairs(sizes(false)) do
		H2.fight(s, "line news", "Raid", { Seconds = 0.2 }, function(tag, b, B)
			listen(function(got)
				B.wave = 0
				KC.advance(0.2)
				B.wave = 1
				KC.advance(0.3)
				T.check(#got == 0, tag .. ": nothing in the first two seconds", said(got))
				KC.advance(2.5)
				T.check(#got == 0, tag .. ": how a fight starts is no news", said(got))
				B.wave = 2
				KC.advance(0.5)
				if not s[3] then
					B.enraged = true
					KC.advance(4)
					T.check(#got == 0, tag .. ": a PC's line says it, no toast", said(got))
					return
				end
				if H2.part("TopCard").AbsoluteSize.X >= 470 then
					-- (a wider phone's line says both in words)
					B.enraged = true
					KC.advance(4)
					local n = H2.names()
					T.check(#got == 0 and n.Wave and n.Wave.Text == "Wave 2/2" and n.Enraged and n.Enraged.Text == "Enraged", tag .. ": the line says the wave and the anger, no toast over the fight", said(got))
					return
				end
				T.check(#got == 1 and got[1] == "Wave 2 of 2!", tag .. ": the wave", said(got))
				-- the toast stands in the slot under the band, clear of the line, the fighter card and the list
				local card = nil
				KC.advance(0.6)
				for _, d in ipairs(pg():FindFirstChild("NimbusNotify"):GetDescendants()) do
					if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.Y > 0 then
						card = d
					end
				end
				if T.check(card ~= nil, tag .. ": ...as a toast on the screen") then
					local r, list = rect(card), H2.others()
					list[#list + 1] = { "the line", rect(H2.part("TopCard")) }
					local bad = H2.near(r, list, 4)
					T.check(#bad == 0 and r.Y >= 58 and r.B <= 115, tag .. ": ...slim, right under the band, 4 px clear of everything", show(r) .. " vs " .. table.concat(bad, "; "))
					local l = card:FindFirstChild("Text")
					T.check(l ~= nil and l.Text == "Wave 2 of 2!", tag .. ": ...its words whole", H2.words(l))
					local slot, w = rect(H2.part("NewsSlot")), shared("Theme").Measure(l.Text, "Toast", l.TextSize).X * scaleOf(l)
					T.check(w <= l.AbsoluteSize.X + 0.5 and r.R - r.X <= w + 48, tag .. ": ...on a card as wide as they are", fmt("%.1f px of words, card %.1f", w, r.R - r.X))
					T.check(math.abs((r.X + r.R) / 2 - (slot.X + slot.R) / 2) <= 1.5 and math.abs(r.X - math.floor(r.X + 0.5)) <= 0.02, tag .. ": ...in the middle of the slot, on whole px", show(r) .. " in " .. show(slot))
				end
				B.enraged = true
				KC.advance(0.6)
				T.check(#got == 1, tag .. ": the next one waits for it", said(got))
				KC.advance(2.5)
				T.check(#got == 2 and got[2] == "Enraged!", tag .. ": then the anger, once", said(got))
				local skull = false
				KC.advance(0.6)
				for _, d in ipairs(pg():FindFirstChild("NimbusNotify"):GetDescendants()) do
					skull = skull or (d:GetAttribute("PixelIcon") == "skull" and shown(d))
				end
				T.check(skull, tag .. ": ...with the line's own skull")
				for _, u in ipairs(B.list) do
					if u.owner == 78 then
						u.owner = 77
					end
				end
				KC.advance(4)
				T.check(#got == 3 and got[3] == "2 players now", tag .. ": a team gone", said(got))
				-- held under the red sign
				b.Send("Area", { BattleId = b.Id, Out = true, Left = 3 })
				B.wave = 1
				KC.advance(2.8)
				T.check(#got == 3 and NC.IsHeld() == true, tag .. ": the red sign up, the news wait", said(got))
				b.Send("Area", { BattleId = b.Id, Out = false })
				KC.advance(0.4)
				T.check(#got == 4 and NC.IsHeld() ~= true, tag .. ": ...and come when it is gone", said(got))
			end)
		end)
	end
	H2.fight(SMALL, "line news watched", "Raid", { Watch = true, Seconds = 0.5 }, function(tag, _, B)
		listen(function(got)
			KC.advance(2.5)
			B.wave, B.enraged = 1, true
			KC.advance(3)
			T.check(#got == 0, tag .. ": a spectator gets none", said(got))
		end)
	end)
	KC.flushErrors("hc_h2_line_news")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_out = guarded("hc_h2_line_out", function()
	local all = sizes(true)
	all[#all + 1] = { 2560, 1440, false }
	for _, s in ipairs(all) do
		H2.fight(s, "line out", "Raid", { Full = true }, function(tag, b)
			b.Send("Area", { BattleId = b.Id, Out = true, Left = 3 })
			KC.advance(0.2)
			local sign, line = H2.part("AreaWarn"), rect(H2.part("TopCard"))
			if not T.check(sign ~= nil and shown(sign), tag .. ": the red sign shows") then
				return
			end
			local r = rect(sign)
			T.check(r.Y >= line.B + 4 and r.Y >= 58 and r.Y <= line.B + 22, tag .. ": right under the line, not on it", show(r) .. " vs " .. show(line))
			-- (a portrait phone has no room beside the fighter card: the sign lies over it for those seconds)
			local bad = s[1] > s[2] and H2.near(r, H2.others(), 4) or {}
			T.check(#bad == 0, tag .. ": 4 px clear of the fighter card and the list", show(r) .. " vs " .. table.concat(bad, "; "))
			local w = SmokeCommon.RealWidth(sign.Text, sign.TextSize, sign.Font, true) * scaleOf(sign)
			T.check(sign.Text == "BACK TO THE FIGHT! 3" and w <= r.R - r.X - 6 and sign.TextSize * scaleOf(sign) >= FLOOR - 0.05, tag .. ": its words whole", fmt("'%s' %.1f px in %.1f", sign.Text, w, r.R - r.X))
			T.check((client("Controllers/NotifyController").IsHeld() == true) == s[3], tag .. ": a phone's toasts wait (they share the spot), a PC's go on")
			local sub = sign:FindFirstChild("Sub")
			if sub and shown(sub) and not s[3] then
				local sr = rect(sub)
				local half = sub.TextSize * scaleOf(sub) / 2
				local pad = sign:FindFirstChildOfClass("UIPadding")
				local words = r.Y + (pad and pad.PaddingTop.Offset or 0) * scaleOf(sign) + sign.TextSize * scaleOf(sign)
				T.check((sr.Y + sr.B) / 2 - half >= words - 2, tag .. ": the second row under the first", fmt("%.1f vs %.1f", (sr.Y + sr.B) / 2 - half, words))
			end
			b.Send("Area", { BattleId = b.Id, Out = false })
			KC.advance(0.2)
			T.check(not shown(sign), tag .. ": back in, the sign goes")
		end)
	end
	KC.flushErrors("hc_h2_line_out")
end)

----------------------------------------------------------------------------------------------------
-- x, y, w, h (screen px) of what this lane must not move, a raid with both helpers. The list as on 8fe44681 (a touch screen's
-- pet card is gone: hc-hud3, owner decision 89 B); the
-- keys, the faces, CHEER, BACK and RUN on their places in hc-hud3's ring (owner decision 89, tap squares). (The PC sizes run in
-- the phone world here, a touch laptop: its round menu keys keep the fighter's block further left; a plain PC, every part where 8fe44681 had it: smoke_hc_hud3.lua hc_h3_keys_pc)
local KEEPS = {
	["640x360"] = { Helper1 = "417,291 44x44", Helper2 = "371,291 44x44", Cheer = "325,291 44x44", Retreat = "20,212 44x44", More = "553,151 78x18", Row1 = "462,68 168x32", Row2 = "462,111 168x32", ElementButton = "463,277 56x56", DashButton = "538,214 44x44", Run = "481,226 44x44" },
	["667x375"] = { Helper1 = "444,306 44x44", Helper2 = "398,306 44x44", Cheer = "352,306 44x44", Retreat = "20,227 44x44", More = "580,151 78x18", Row1 = "489,68 168x32", Row2 = "489,111 168x32", ElementButton = "490,292 56x56", DashButton = "565,229 44x44", Run = "508,241 44x44" },
	["780x360"] = { Helper1 = "557,291 44x44", Helper2 = "511,291 44x44", Cheer = "465,291 44x44", Retreat = "20,212 44x44", More = "693,151 78x18", Row1 = "602,68 168x32", Row2 = "602,111 168x32", ElementButton = "603,277 56x56", DashButton = "678,214 44x44", Run = "621,226 44x44" },
	["844x390"] = { Helper1 = "621,321 44x44", Helper2 = "575,321 44x44", Cheer = "529,321 44x44", Retreat = "20,242 44x44", More = "757,151 78x18", Row1 = "666,68 168x32", Row2 = "666,111 168x32", ElementButton = "667,307 56x56", DashButton = "742,244 44x44", Run = "685,256 44x44" },
	["1280x720"] = { Fighter = "84,68 282x105", Helper1 = "84,188 98x141", Helper2 = "190,188 98x141", Cheer = "647,615 120x35", Retreat = "513,615 120x35", Row1 = "1030,125 240x35", Row2 = "1030,172 240x35", Row3 = "1030,215 240x35", Row4 = "1030,258 240x35", Row5 = "1030,301 240x35", SpecialButton = "1186,603 70x70", TargetButton = "1114,619 51x51", ElementButton = "1195,504 51x51", DashButton = "1114,530 51x51", Run = "1034,454 56x56" },
	["1920x1080"] = { Fighter = "86,70 352x131", Helper1 = "86,219 122x172", Helper2 = "216,219 122x172", Cheer = "967,950 150x44", Retreat = "803,950 150x44", Row1 = "1608,136 300x44", Row2 = "1608,193 300x44", Row3 = "1608,245 300x44", Row4 = "1608,297 300x44", Row5 = "1608,349 300x44", SpecialButton = "1802,938 88x88", TargetButton = "1712,958 64x64", ElementButton = "1814,822 64x64", DashButton = "1712,846 64x64", Run = "1674,814 56x56" },
}
S.hc_h2_line_keeps = guarded("hc_h2_line_keeps", function()
	KC.toClient("DailyState", { Loading = true }) -- (no Gift button over the PC sizes' list, whatever list ran before)
	for _, s in ipairs(sizes(false)) do
		H2.fight(s, "line keeps", "Raid", { Full = true }, function(tag, _, _, _, key)
			local got, bad, all = {}, {}, {}
			for _, o in ipairs(H2.others()) do
				got[o[1]] = fmt("%.0f,%.0f %.0fx%.0f", o[2].X, o[2].Y, o[2].R - o[2].X, o[2].B - o[2].Y)
				all[#all + 1] = fmt("%s = %q", o[1], got[o[1]])
			end
			local want = KEEPS[key] or {}
			for name, v in pairs(got) do
				if want[name] ~= v then
					bad[#bad + 1] = name .. " " .. v .. ", was " .. tostring(want[name])
				end
			end
			for name, v in pairs(want) do
				if not got[name] then
					bad[#bad + 1] = name .. " gone, was " .. v
				end
			end
			T.check(#bad == 0 and #all >= 6, tag .. ": the helpers, CHEER / BACK, the list and the keys (a PC: the pet card too) stand where they stood", table.concat(bad, "; ") .. "  ALL " .. table.concat(all, ", "))
		end)
	end
	KC.flushErrors("hc_h2_line_keeps")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_watch = guarded("hc_h2_line_watch", function()
	for _, s in ipairs({ SMALL, { 844, 390, true }, { 1920, 1080, false } }) do
		H2.fight(s, "line watch first", "Raid", { Full = true }, function() end) -- (a fight first: the parts are shared)
		H2.fight(s, "line watch", "Raid", { Watch = true, Full = true }, function(tag)
			local top = H2.part("TopCard")
			local r = rect(top)
			T.check(shown(top) and r.Y >= 58, tag .. ": a spectator's card stands under the band as before", show(r))
			local share, leave, slot = H2.part("SharePill"), H2.part("LeaveButton"), H2.part("NewsSlot")
			T.check(shown(H2.part("WatchTag")) and not (share and shown(share)) and not shown(leave), tag .. ": WATCHING, no share, no Leave")
			T.check((top:GetAttribute("WatchDock") == true) == s[3], tag .. ": a phone's guide still yields to it (WatchDock)")
			local n = H2.names()
			local wave, text, bar = H2.part("Wave"), n.Text, H2.part("BossBar")
			local pad = wave and wave:FindFirstChildOfClass("UIPadding")
			T.check(wave and shown(wave) and pad and pad.PaddingLeft.Offset == 8 and pad.PaddingRight.Offset == 8, tag .. ": the wave's pill keeps the card's own insets after a fight's tighter ones",
				pad and fmt("%d, %d", pad.PaddingLeft.Offset, pad.PaddingRight.Offset) or "no pill")
			local div = H2.part("Divider")
			T.check(text and bar and div and text.Parent == div.Parent and rect(text).Y >= rect(bar).Y - 0.5 and rect(text).B <= rect(bar).B + 0.5, tag .. ": the health number inside the card's bar", text and bar and show(rect(text)) .. " in " .. show(rect(bar)) or "none")
			T.check(H2.part("Divider") ~= nil and shown(H2.part("Divider")), tag .. ": the number in its track behind the divider")
			T.check(not (slot and shown(slot)), tag .. ": no fight strip slot")
		end)
	end
	KC.flushErrors("hc_h2_line_watch")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_sizes = guarded("hc_h2_line_sizes", function()
	for _, s in ipairs({ { 2560, 1440, false }, { 3840, 2160, false }, { 1920, 1200, false }, { 1366, 768, false }, { 414, 896, true }, { 932, 430, true }, { 1024, 768, true } }) do
		for _, mode in ipairs({ "Raid", "Dungeon", "Duel", "Ring" }) do
			H2.fight(s, "line sizes " .. mode, mode, { Full = true }, function(tag, b)
				b.Send("Share", { Share = 0.18 })
				KC.advance(0.4)
				local r = rect(H2.part("TopCard"))
				T.check(r.B <= 55 or r.Y >= 58, tag .. ": in the 58 px band or under it", show(r))
				local n = H2.names()
				T.check(mode ~= "Raid" or s[3] or (n.Players and n.Players.Text == "3" and n.Element and n.Element.Text == "Storm"), tag .. ": a PC's line says the element and the players", H2.words(n.Element) .. H2.words(n.Players))
				H2.clean(tag)
				local hit = H2.part("LeaveButton"):FindFirstChild("LeaveHit")
				if shown(H2.part("LeaveButton")) and hit then
					Mock.Click(hit)
					KC.advance(0.3)
					H2.clean(tag .. ", Leave asked")
				end
			end)
		end
	end
	KC.flushErrors("hc_h2_line_sizes")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_line_turn = guarded("hc_h2_line_turn", function()
	for _, mode in ipairs({ "Raid", "Ring", "Dungeon", "Duel" }) do
		H2.fight(SMALL, "line turn " .. mode, mode, { Full = true }, function(tag)
			for _, v in ipairs({ { 360, 640 }, { 844, 390 }, { 320, 568 }, { 640, 360 } }) do
				local leave = H2.part("LeaveButton")
				if shown(leave) and leave.Text == "Leave" then
					Mock.Click(leave:FindFirstChild("LeaveHit"))
					KC.advance(0.1)
				end
				Mock.TopbarInset = Rect.new(112, 0, v[1] - 72, 58)
				Mock.SetViewport(v[1], v[2])
				KC.advance(0.6)
				local r = rect(H2.part("TopCard"))
				T.check(r.R - r.X >= 120 and r.X >= 6 and r.R <= v[1] - 6, fmt("%s turned to %dx%d: the card is whole", tag, v[1], v[2]), show(r))
				H2.clean(fmt("%s turned to %dx%d", tag, v[1], v[2]))
			end
		end)
	end
	KC.flushErrors("hc_h2_line_turn")
end)

----------------------------------------------------------------------------------------------------
S.hc_h2_dungeon_chip = guarded("hc_h2_dungeon_chip", function()
	for _, s in ipairs({ { 640, 360, true }, { 844, 390, true }, { 932, 430, true } }) do
		H2.fight(s, "dungeon chip", "Dungeon", { Seconds = 0.5 }, function(tag)
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			KC.toClient("DungeonState", "Run", { RunId = "H2D", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 1, Waves = 3,
				State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = true })
			KC.advance(1)
			local gui = pg():FindFirstChild("NimbusDungeonRun")
			local chip = gui and gui:FindFirstChild("RunChip", true)
			if T.check(chip ~= nil and shown(chip), tag .. ": (setup) the run's chip shows") then
				local c, r = rect(chip), rect(H2.part("TopCard"))
				T.check(c.Y >= 58 and airOf(c, r) >= 4, tag .. ": the band is the line's, the chip hangs under it", show(c) .. " vs " .. show(r))
				local bad = H2.near(c, H2.others(), 0)
				T.check(#bad == 0, tag .. ": ...on nothing of the fight's", show(c) .. " vs " .. table.concat(bad, "; "))
			end
			KC.toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = false, Reason = "Quit", Room = 2, Totals = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 } })
			KC.advance(0.3)
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			KC.advance(1)
		end)
	end
	KC.flushErrors("hc_h2_dungeon_chip")
end)

return S
