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
	-- portrait phones: the stick and the jump button leave no row on the edge; the card takes the lowest row they leave, never
	-- higher than before (its foot on 8fe44681: 540 and 684)
	for _, s in ipairs({ { 360, 640, true, 540 }, { 390, 844, true, 684 } }) do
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
	["844x390"] = { 96.7, 70, 297.6, 170.4 }, ["1280x720"] = { 103.8, 70, 432, 148 }, ["1920x1080"] = { 12, 70, 540, 185 },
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

return S
