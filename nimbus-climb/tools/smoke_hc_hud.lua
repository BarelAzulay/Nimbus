-- smoke_hc_hud.lua: the held-calls lane `hc-hud` (C10, C13, C11, C26; wave 1a, .superpowers/held-calls/PLAN.md section 3,
-- with the design review and the builder read of that plan applied). Phone world (registered on its own hc(...) line in
-- tools/smoke.py as `mobile`; the client half; at() sets the screen and the input of each case).
--   hc_c10_lobby_slim    C10 (the owner's pick A "Slim bar at the bottom"): on a short landscape touch phone (640x360,
--                        667x375, 844x390, 896x414) the lobby's vitals are the match's slim bar - its slot 76 (with the name
--                        tab) or 50 (bare) design px tall, its box's foot 31 px over the screen's bottom edge (K.SLIM_FOOT;
--                        the card's 2 px wood edge is drawn outside the box, so the pitch's drawn ink ends at 33), the tab
--                        reading the player's whole name (no stamp, no trophies), no dash words - and it stays there when a
--                        climb starts (a match: the same foot, still the slim bar); 568x320 the slim bar too; the party
--                        pad shows it under the panel or steps it aside; beside a docked window (the Arena) the slim bar or
--                        nothing, never the card or a cut name, and the bar back on the lobby's foot once the window closes
--                        (beside Settings at 844x390 the bar keeps its row: shown, the whole name, its gap off the dock); a
--                        dungeon run between its fights (InBattle "D7", no fight holding the card) shows the slim bar too,
--                        and a fighter (SetVitalsHidden("Battle")) keeps the card's slot at once (Cheer up! / Retreat take
--                        it). At 1280x720, 1024x768 (touch) and 360x640 the full card (128 design px, the trophies tag) as
--                        before
--   hc_c13_invite_fits   C13 (pick A): with the slim bar a practice duel invite fits whole between the top bar's pill and
--                        the vitals' name tab at 640x360, 667x375 and 844x390: the card wholly on the screen under Roblox's
--                        band, >= 4 px under the pill, >= 4 px over the name tab, its title and "wants to battle" line whole
--   hc_c11_short_dock    C11 (pick A): NeonKit.SideRect on a short landscape screen (landscape, <= 500 px tall:
--                        NeonKit.ShortLandscape) docks a wide window at 0.66 W (within 0.5 px), right on the margin; 889x500
--                        too, 889x501, 1280x720, 1920x1080 and 1024x768 keep <= 0.44 W; at 640x360 the Arena window's
--                        title, FIGHTER / HELPER tags and "Edit team" read whole at real widths and the four menu tiles stay
--                        shown left of the dock; the Arena's awning keeps off the top bar's pill at 640x360 (568x320: it
--                        meets the pill's foot row, warned and held); the menu's side hint raised beside the Food Machine,
--                        the Arena and Home at 640x360, 667x375 and 844x390 reads whole and is never under the window
--                        (clear of it, or in a gui drawn above the dock's: the toast it goes to); (fix round 2) the Pet
--                        Index at 896x414, 926x428, 932x430, 956x440 and 995x453 (desktop, the owner's Studio viewport):
--                        its title whole and clear of the Elements plank,
--                        the group header's name (where shown) whole and clear of its pips, more than one card a row; and
--                        Credits keeps the 44% dock at 640x360, 740x360, 812x375, 844x390 and 932x430
--   hc_c26_settings_whole C26 (pick B "Settings alone takes the height"): in portrait (360x640, 375x667, real widths) the
--                        Settings window shows Music, Sound, Graphics, Camera shake and the note inside its list's box and
--                        the list's content (the note at its real wrapped height) is no taller than its view (no scrolling),
--                        the wallet strips clear of it and its awning; What's New (its sister list) reaches above the 56%
--                        sheet too (its preferred height, no fit); Credits and the Arena keep the 56% rule (top >= 0.44 H)
-- Every scenario fails on 3c001a7c (the red-on-base log: .superpowers/held-calls/evidence/hc-hud/; a few of its checks pin
-- what must not change and pass there too). The fix round's checks for its fixes (the run between fights, the hint beside a
-- dock) fail on 604146e7 (evidence fixround_red_*.log); its proofs of what already held (the bar beside Settings, the
-- list with nothing to scroll) pass there. Fix round 2's checks (the Pet Index on large phones, Credits' 44% dock) fail
-- on a34f19ed (evidence fixround2_red_on_a34f19ed_c11.log). Plain Lua 5.1 syntax only.
-- Deterministic: mock clock only; the viewport, the input and the windows are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

local function serverScenarios()
	local S = {}
	return S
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
		return r and fmt("%.0f,%.0f..%.0f,%.0f", r.X, r.Y, r.R, r.B) or "nil"
	end
	local function overlap(a, b)
		return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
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
	-- Theme.Measure at real widths for one-line texts (the mock's is a flat 0.5 em): the screens then fit their words as in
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
	-- a text reads whole at its real width in its box: one line (or, wrapped, each word on a line of its own at most), its
	-- padding counted. -> ok, how
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local size = label.TextSize * k
		local text = tostring(label.Text)
		local widest = text
		if label.TextWrapped then
			widest = ""
			for word in text:gmatch("%S+") do
				local a = SmokeCommon.RealWidth(word, size, label.Font, true) or 0
				local b = SmokeCommon.RealWidth(widest, size, label.Font, true) or 0
				if a > b then
					widest = word
				end
			end
		end
		local w = SmokeCommon.RealWidth(widest, size, label.Font, true) or label.TextBounds.X
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", widest, w, inner)
	end
	-- a one-line label's ink at its real width: its box's height, the text's width placed by its padding and its
	-- TextXAlignment (screen px; the box's own edges when the text is wider than it)
	local function inkBox(label)
		local k = scaleOf(label)
		local r = rect(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local l = r.X + (pad and pad.PaddingLeft.Offset * k or 0)
		local rr = r.R - (pad and pad.PaddingRight.Offset * k or 0)
		local w = SmokeCommon.RealWidth(tostring(label.Text), label.TextSize * k, label.Font, true) or label.TextBounds.X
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

	-- a wrapped label's text height at real widths (greedy word wrap in its box, one TextSize a line), screen px
	local function wrappedH(label)
		local k = scaleOf(label)
		local size = label.TextSize * k
		local room = label.AbsoluteSize.X
		local lines, line = 1, ""
		for word in tostring(label.Text):gmatch("%S+") do
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and (SmokeCommon.RealWidth(try, size, label.Font, true) or 0) > room then
				lines, line = lines + 1, word
			else
				line = try
			end
		end
		return lines * size * (tonumber(label.LineHeight) or 1)
	end

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController" }) do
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
	-- runs fn(tag) at a screen size and input in the lobby (no match, no battle, no party, every window closed); `real`:
	-- with Theme.Measure at real widths from before the screen changes, so the HUD and the windows lay out as in Roblox
	local function at(w, h, touch, label, fn, real)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local restore = real and measureReal() or nil
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		KC.advance(1.2) -- the HUD's layout poll (0.5 s) and the gift's relayout
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		if restore then
			restore()
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	local function hudGui()
		return pg():FindFirstChild("NimbusHud")
	end
	-- the docked windows on screen (NeonKit.OpenDocks: { x0, y0, x1, y1, mode } in screen px, the top bar included)
	local function openDocks()
		local NK = client("UI/NeonKit")
		local ok, docks = pcall(function()
			return NK.OpenDocks()
		end)
		return (ok and type(docks) == "table") and docks or {}
	end
	-- the shown docked holders (NeonKit.Dock sets DockMode) with their ScreenGuis: { Holder, Gui, Box }
	local function dockHolders()
		local out = {}
		for _, gui in ipairs(pg():GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Enabled then
				for _, d in ipairs(gui:GetDescendants()) do
					if d:IsA("GuiObject") and d:GetAttribute("DockMode") ~= nil and shown(d) and d.AbsoluteSize.X > 4 then
						out[#out + 1] = { Holder = d, Gui = gui, Box = rect(d) }
					end
				end
			end
		end
		return out
	end
	-- what MenuController.Hint(text) put on screen: the menu's side hint block, or the toast it went to (NimbusNotify's
	-- "Toast" card): { Box, Label, Gui, Kind } or nil
	local function sideMessage(text)
		local menu = pg():FindFirstChild("NimbusMenu")
		local hint = menu and menu:FindFirstChild("MenuHint", true)
		if hint and shown(hint) then
			for _, d in ipairs(hint:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text == text then
					return { Box = rect(hint), Label = d, Gui = menu, Kind = "hint" }
				end
			end
		end
		local notify = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(notify and notify:GetDescendants() or {}) do
			-- (lane hc-toast33 fix round 2, owner decision 39) a phone's slim line shows a short form where the whole text does not
			-- fit: read by the whole text it stands for (StripOf); the form itself is whole (`whole`), never a "..." cut
			local card = (d:IsA("TextLabel") and d.Name == "Text" and shown(d)) and d or nil
			while card and card.Name ~= "Toast" and not card:IsA("LayerCollector") do
				card = card.Parent
			end
			if card and card.Name == "Toast" and not tostring(d.Text):find("...", 1, true) then
				if tostring(card:GetAttribute("StripOf") or d.Text):find(text, 1, true) then
					return { Box = rect(card), Label = d, Gui = notify, Kind = "toast" }
				end
			end
		end
		return nil
	end
	local function vitalsRoot()
		local hud = hudGui()
		return hud and hud:FindFirstChild("Vitals", true)
	end
	local DASH_WORDS = { ["Dash ready"] = true, Recharging = true, ["Out of stamina"] = true, Charging = true, ["No stamina"] = true,
		Ready = true, Wait = true, Empty = true }
	-- the vitals card as laid out: { Root, H (design px of its slot), Box (screen px), Tab, Name, Stamp, Trophies, Words }
	local function readVitals()
		local v = vitalsRoot()
		if not v then
			return nil
		end
		local out = { Root = v, H = v.Size.Y.Offset, Box = rect(v), Shown = shown(v) }
		local tab = v:FindFirstChild("NameTab", true)
		out.Tab = (tab and shown(tab) and tab.AbsoluteSize.X > 0) and tab or nil
		out.Name = tab and tab:FindFirstChild("PlayerName")
		out.Stamp = tab and tab:FindFirstChild("Stamp")
		out.Trophies = tab and tab:FindFirstChild("Trophies")
		out.Words = {}
		for _, d in ipairs(v:GetDescendants()) do
			if d:IsA("TextLabel") and shown(d) and DASH_WORDS[d.Text] then
				out.Words[#out.Words + 1] = d.Text
			end
		end
		return out
	end
	local function isSlim(vt)
		return vt ~= nil and (math.abs(vt.H - 76) < 1 or math.abs(vt.H - 50) < 1)
	end
	local function matchState()
		local s = KC.matchState({})
		s.Members = { { UserId = lp.UserId, Name = lp.Name, Health = 0.45, Downed = false, Finished = false, Tokens = 3 },
			{ UserId = 77, Name = "Buddy", Health = 0.8, Downed = false, Finished = false, Tokens = 4 } }
		return s
	end

	------------------------------------------------------------------------------------------------------------------
	-- C10: the slim bar in the lobby on short landscape phones
	------------------------------------------------------------------------------------------------------------------
	S.hc_c10_lobby_slim = guarded("hc_c10_lobby_slim", function()
		local Config = shared("Config")
		local HC = client("Controllers/HudController")
		if not T.check(Config ~= nil and HC ~= nil and KC ~= nil, "hc c10: Config, HudController and the client helpers load") then
			return
		end
		local name = (lp.DisplayName ~= "" and lp.DisplayName) or lp.Name
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 }, { 896, 414 } }) do
			at(s[1], s[2], true, "hc c10 lobby", function(tag)
				HC.SetVitalsHidden("hc_c10", false)
				KC.advance(1.2)
				local vt = readVitals()
				if not T.check(vt ~= nil and vt.Shown, tag .. ": (setup) the vitals show") then
					return
				end
				T.check(isSlim(vt), tag .. ": the lobby's vitals are the slim bar (76 or 50 design px tall, not the 128 card)", fmt("%.2f", vt.H))
				T.check(math.abs((s[2] - 31) - vt.Box.B) <= 1, tag .. ": the bar's foot is 31 px over the screen's bottom edge (the match's spot)",
					fmt("foot %.1f, want %d", vt.Box.B, s[2] - 31))
				if T.check(vt.Tab ~= nil and math.abs(vt.H - 76) < 1, tag .. ": the name tab rides on the bar's top-left (the slim layout with its tag)") then
					local ok, how = whole(vt.Name)
					T.check(vt.Name.Text == name and ok, tag .. ": the tab reads the player's whole name", fmt("'%s': %s", vt.Name.Text, how))
					T.check(not (vt.Stamp and shown(vt.Stamp)) and not (vt.Trophies and shown(vt.Trophies)), tag .. ": no letter stamp and no trophy count on the tab")
				end
				T.check(#vt.Words == 0, tag .. ": no dash words on the bar", table.concat(vt.Words, ", "))
				-- clear of the touch keys (the bar between the stick's zone and RUN)
				local mobile = pg():FindFirstChild("MobileControls")
				for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
					if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 then
						local kr = rect(d)
						local air = math.max(kr.X - vt.Box.R, vt.Box.X - kr.R, kr.Y - vt.Box.B, vt.Box.Y - kr.B)
						T.check(air >= 4, tag .. ": the bar keeps 4 px off " .. d.Name, fmt("bar %s, key %s, air %.1f", show(vt.Box), show(kr), air))
					end
				end
				-- (C10: one bar, the same spot) a climb starts: the vitals stay the slim bar on the same foot (no jump)
				lp:SetAttribute(Config.Attr.InMatch, true)
				KC.toClient("MatchState", matchState())
				KC.advance(2)
				local mt = readVitals()
				if T.check(mt ~= nil and mt.Shown, tag .. ": (setup) the vitals show in a match") then
					T.check(isSlim(mt) and math.abs(mt.Box.B - vt.Box.B) <= 1, tag .. ": in a match the vitals are still the slim bar on the lobby's foot (no jump when a climb starts)",
						fmt("lobby %s (%.0f), match %s (%.0f)", show(vt.Box), vt.H, show(mt.Box), mt.H))
				end
				KC.toClient("MatchState", nil)
				lp:SetAttribute(Config.Attr.InMatch, false)
				KC.advance(1.2)
				-- (hc-hud fix round, review major 2) InBattle is not "in a fight": a dungeon run keeps its id ("D7") for the whole
				-- run, its treasure alcove and the walks between rooms included. With no fight holding the card the vitals are
				-- the slim bar on the lobby's foot there (the card in the middle of a phone was what C10 removed)
				lp:SetAttribute(Config.Attr.InBattle or "InBattle", "D7")
				KC.advance(1.2)
				local rt = readVitals()
				if T.check(rt ~= nil and rt.Shown, tag .. ": (setup) the vitals show in a dungeon run between its fights (InBattle = D7, no fight)") then
					T.check(isSlim(rt) and math.abs(rt.Box.B - vt.Box.B) <= 1, tag .. ": a run's treasure alcove / walk between rooms shows the slim bar on the lobby's foot, not the card",
						fmt("lobby %s (%.0f), run %s (%.0f)", show(vt.Box), vt.H, show(rt.Box), rt.H))
				end
				-- a fighter in a fight (BattleController's SetVitalsHidden("Battle", true)): the card's slot is Cheer up! /
				-- Retreat's, its geometry as before, and it is in place the moment the hold comes (CheerUp.Place reads it
				-- right after, BattleController.Hud.Rebuild)
				HC.SetVitalsHidden("Battle", true)
				local slot = HC.GetLayout().VitalsSlot
				local bt = readVitals()
				local k = bt and scaleOf(bt.Root) or 1
				T.check(slot ~= nil and bt ~= nil and math.abs(bt.H - 128) < 1 and math.abs(slot.H - 128 * k) <= 1,
					tag .. ": a fighter's vitals slot is the card's at once (Cheer up! / Retreat take its slot)",
					bt and fmt("%.2f design px, slot %.1f px (k %.3f)", bt.H, slot and slot.H or -1, k) or "-")
				T.check(bt ~= nil and not bt.Shown, tag .. ": the fighter's card stays hidden while the fight holds it")
				HC.SetVitalsHidden("Battle", false)
				KC.advance(1.2)
				local after = readVitals()
				T.check(after ~= nil and after.Shown and isSlim(after) and math.abs(after.Box.B - vt.Box.B) <= 1,
					tag .. ": when the fight lets go (the run goes on) the slim bar is back on the lobby's foot",
					after and fmt("%s (%.0f)", show(after.Box), after.H) or "-")
				lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
				KC.advance(1.2)
			end, true)
		end
		-- the party pad of a 640x360 phone: the slim bar under the pad's panel (6 px of air off its box), or the vitals step aside
		at(640, 360, true, "hc c10 pad", function(tag)
			KC.toClient("PartyState", { PortalId = "Obby", Level = "Medium", Stars = 2, LeaderUserId = 77, DifficultyName = "Medium",
				Players = { { UserId = 77, Name = "Buddy" }, { UserId = lp.UserId, Name = lp.Name } }, Max = 4, Countdown = 11, Locked = true })
			lp:SetAttribute("PortalLocked", "Obby")
			KC.advance(1.5)
			local vt = readVitals()
			local panel = hudGui():FindFirstChild("PartyPanel", true)
			if vt and vt.Shown then
				T.check(isSlim(vt), tag .. ": on the pad the vitals are the slim bar", fmt("%.2f", vt.H))
				if panel and shown(panel) then
					local pr = rect(panel)
					local air = math.max(pr.X - vt.Box.R, vt.Box.X - pr.R, pr.Y - vt.Box.B, vt.Box.Y - pr.B)
					T.check(air >= 4, tag .. ": the bar keeps clear of the pad's panel", fmt("bar %s, panel %s, air %.1f", show(vt.Box), show(pr), air))
				end
			else
				T.check(true, tag .. ": (no row under the pad's panel: the vitals step aside, the pad rule)")
			end
		end)
		-- the smallest gate phone (568 x 320): the slim bar too (bare where its tag has no row), on the same foot
		at(568, 320, true, "hc c10 lobby", function(tag)
			local vt = readVitals()
			if T.check(vt ~= nil and vt.Shown, tag .. ": (setup) the vitals show") then
				T.check(isSlim(vt) and math.abs((320 - 31) - vt.Box.B) <= 1, tag .. ": the slim bar, its foot 31 px over the bottom edge",
					fmt("%.0f design px, foot %.1f", vt.H, vt.Box.B))
				if vt.Tab then
					local ok, how = whole(vt.Name)
					T.check(ok, tag .. ": the tab reads the player's whole name", how)
				end
			end
		end, true)
		-- a window docked beside the bar (the Arena): the slim bar where it keeps its row, else the vitals step aside (one bar
		-- on these phones: never the card beside the dock, never a cut name)
		-- (hc-hud fix round, review minor 7) both branches assert something: hidden, the vitals come back as the slim bar on
		-- the lobby's foot once the window closes; shown, the slim bar with the whole name, its gap off the dock kept
		local function besideDock(tag, open, close, mustShow)
			local lobby = readVitals()
			open()
			KC.advance(1.5)
			local vt = readVitals()
			local docks = openDocks()
			if mustShow then
				T.check(#docks >= 1, tag .. ": (setup) the window is docked", tostring(#docks))
			end
			if vt and vt.Shown then
				T.check(isSlim(vt), tag .. ": beside the dock the vitals are the slim bar or step aside, not the card", fmt("%.2f", vt.H))
				if T.check(vt.Tab ~= nil, tag .. ": the slim bar keeps its name tab beside the dock") then
					local ok, how = whole(vt.Name)
					T.check(ok, tag .. ": the tab reads the player's whole name", how)
				end
				for _, d in ipairs(docks) do
					local air = math.max(d.x0 - vt.Box.R, vt.Box.X - d.x1, d.y0 - vt.Box.B, vt.Box.Y - d.y1)
					T.check(air >= 7 - 0.5, tag .. ": the bar keeps its gap off the dock (OBSTACLE_TIGHT + its 2 px edge)",
						fmt("bar %s, dock %.0f,%.0f..%.0f,%.0f, air %.1f", show(vt.Box), d.x0, d.y0, d.x1, d.y1, air))
				end
			else
				T.check(not mustShow, tag .. (mustShow and ": the vitals show beside this narrower dock (the bar has its row there)"
					or ": (no row beside this dock: the vitals step aside while it is open, the owner's call O3)"))
			end
			close()
			KC.advance(1.5)
			local back = readVitals()
			T.check(back ~= nil and back.Shown and isSlim(back) and lobby ~= nil and math.abs(back.Box.B - lobby.Box.B) <= 1 and math.abs(back.H - lobby.H) < 1,
				tag .. ": the window closed, the vitals are back as the lobby's slim bar on its foot",
				back and fmt("%s (%.0f, shown %s), lobby %s", show(back.Box), back.H, tostring(back.Shown), lobby and show(lobby.Box) or "-") or "-")
		end
		for _, s in ipairs({ { 640, 360 }, { 844, 390 } }) do
			at(s[1], s[2], true, "hc c10 beside a dock", function(tag)
				besideDock(tag, function()
					KC.toClient("OpenPanel", "Arena", { Tab = "Duels" })
				end, closeAll, false)
			end, true)
		end
		-- a narrower dock at 844x390 (Settings after PLAY: 520 design px, 416 px): the slim bar keeps its row beside it
		at(844, 390, true, "hc c10 beside Settings", function(tag)
			local MMC = client("Controllers/MainMenuController")
			besideDock(tag, function()
				MMC.OpenSettings()
			end, closeAll, true)
		end, true)
		-- PC, a touch tablet and a portrait phone: the full card as before
		for _, s in ipairs({ { 1280, 720, false }, { 1024, 768, true }, { 360, 640, true } }) do
			at(s[1], s[2], s[3], "hc c10 full card", function(tag)
				local vt = readVitals()
				if not T.check(vt ~= nil and vt.Shown, tag .. ": (setup) the vitals show") then
					return
				end
				T.check(math.abs(vt.H - 128) < 1, tag .. ": the full card (its 128 design px slot)", fmt("%.2f", vt.H))
				T.check(vt.Tab ~= nil and vt.Trophies ~= nil and shown(vt.Trophies), tag .. ": the card's name tab keeps its trophies tag")
			end)
		end
		KC.flushErrors("hc_c10_lobby_slim")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C13: the practice duel invite fits whole at 640x360 (with the slim bar)
	------------------------------------------------------------------------------------------------------------------
	S.hc_c13_invite_fits = guarded("hc_c13_invite_fits", function()
		local AC = client("Controllers/ArenaController")
		if not T.check(AC ~= nil, "hc c13: ArenaController loads") then
			return
		end
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			at(s[1], s[2], true, "hc c13 practice invite", function(tag)
				local okRun, err = pcall(function()
					KC.toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 },
						Invites = { { FromUserId = 501, FromName = "StormChaser", Trophies = 1210, Power = 2380, ExpiresIn = 24, Practice = true } } })
					KC.advance(2)
					local side = pg():FindFirstChild("NimbusArenaSide")
					local stack = side and side:FindFirstChild("SideStack")
					local cards = {}
					for _, c in ipairs(stack and stack:GetChildren() or {}) do
						if c:IsA("GuiObject") and shown(c) and c.AbsoluteSize.Y > 0 then
							cards[#cards + 1] = c
						end
					end
					if not T.check(#cards >= 1, tag .. ": (setup) the invite card shows") then
						return
					end
					local bar = pg():FindFirstChild("NimbusTopBar")
					local pill = bar and bar:FindFirstChild("Pill", true)
					local pr = (pill and shown(pill)) and rect(pill) or nil
					local tab = hudGui() and hudGui():FindFirstChild("NameTab", true)
					local tr = (tab and shown(tab) and tab.AbsoluteSize.X > 0) and rect(tab) or nil
					if not T.check(tr ~= nil, tag .. ": (setup) the vitals' name tab shows") then
						return
					end
					local inset = Mock.TopInset or 0
					for _, c in ipairs(cards) do
						local cr = rect(c)
						local what = fmt("card %s, pill %s, name tab %s", show(cr), show(pr), show(tr))
						T.check(cr.X >= -0.5 and cr.R <= s[1] + 0.5 and cr.Y >= inset - 0.5 and cr.B <= s[2] + 0.5,
							tag .. ": the card " .. c.Name .. " is wholly on the screen, under Roblox's band", what)
						if pr and pr.R > cr.X and pr.X < cr.R then
							T.check(cr.Y >= pr.B + 4 - 0.5, tag .. ": the card " .. c.Name .. " sits 4 px or more under the top bar's pill", what)
						end
						if tr.R > cr.X and tr.X < cr.R then
							T.check(cr.B <= tr.Y - 4 + 0.5, tag .. ": the card " .. c.Name .. " ends 4 px or more over the vitals' name tab", what)
						end
						local title, line = nil, nil
						for _, d in ipairs(c:GetDescendants()) do
							if d:IsA("TextLabel") and shown(d) then
								if tostring(d.Text):lower():find("practice duel", 1, true) then
									title = d
								elseif tostring(d.Text):find("wants to battle", 1, true) then
									line = d
								end
							end
						end
						if T.check(title ~= nil and line ~= nil, tag .. ": (setup) the card's title and its 'wants to battle' line show") then
							for _, l in ipairs({ title, line }) do
								local ok, how = whole(l)
								local lr = rect(l)
								T.check(ok and (not pr or not overlap(lr, pr)), tag .. ": '" .. l.Text .. "' reads whole, under no pill", how .. " | " .. show(lr))
							end
						end
					end
				end)
				KC.toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 0 }, Invites = {} })
				KC.advance(1)
				if not okRun then
					error(err, 0)
				end
			end, true)
		end
		KC.flushErrors("hc_c13_invite_fits")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C11: docked windows may take 66% of a short landscape screen
	------------------------------------------------------------------------------------------------------------------
	S.hc_c11_short_dock = guarded("hc_c11_short_dock", function()
		local NK = client("UI/NeonKit")
		local Theme = shared("Theme")
		if not T.check(NK ~= nil and type(NK.SideRect) == "function" and Theme ~= nil, "hc c11: NeonKit.SideRect loads") then
			return
		end
		-- the window rule on its own: a wide window (the docked windows' shared 860 design px box) and the 640 one
		for _, s in ipairs({ { 640, 360, true, 0.66 }, { 667, 375, true, 0.66 }, { 844, 390, true, 0.66 }, { 889, 500, true, 0.66 },
			{ 889, 501, true, 0.44 }, { 1280, 720, false, 0.44 }, { 1920, 1080, false, 0.44 }, { 1024, 768, true, 0.44 } }) do
			local W, H, share = s[1], s[2], s[4]
			local ok, r = pcall(NK.SideRect, 860, 900, nil, nil, { Width = W, Height = H, Touch = s[3] })
			if T.check(ok and type(r) == "table" and r.mode == "Side", fmt("hc c11 %dx%d: (setup) SideRect docks a window", W, H), tostring(r)) then
				local m = 12 * Theme.ScreenFactor(H)
				if share > 0.5 then
					T.check(math.abs(r.w - share * W) <= 0.5, fmt("hc c11 %dx%d: a wide window docks at 66%% of the width (short landscape)", W, H), fmt("w %.1f, want %.1f", r.w, share * W))
				else
					T.check(r.w <= share * W + 0.5, fmt("hc c11 %dx%d: a docked window stays within 44%% of the width", W, H), fmt("w %.1f, max %.1f", r.w, share * W))
				end
				T.check(math.abs(r.x - (W - m - r.w)) <= 0.5, fmt("hc c11 %dx%d: docked right on the margin", W, H), fmt("x %.1f, want %.1f", r.x, W - m - r.w))
			end
			local ok2, r2 = pcall(NK.SideRect, 640, 800, nil, nil, { Width = W, Height = H, Touch = s[3] })
			if ok2 and type(r2) == "table" then
				local want = math.min(share * W, 640 * r2.scale)
				T.check(math.abs(r2.w - want) <= 0.5, fmt("hc c11 %dx%d: a 640 design px window is min(%.0f%% W, its own size)", W, H, share * 100), fmt("w %.1f, want %.1f", r2.w, want))
			end
		end
		-- the Arena window at 640x360: whole title, tags and Edit team at real widths; the menu tiles still shown left of it
		at(640, 360, true, "hc c11 arena dock", function(tag)
			KC.toClient("ArenaState", { Next = { Kind = "DoubleRewards", Name = "Double Rewards", StartsIn = 95, Announced = true },
				Double = { Active = false, EndsIn = 0 }, Leaderboard = {} })
			KC.toClient("BattleState", "Lobby", { Queue = { Queued = false, Waiting = 2 }, Invites = {} })
			KC.advance(0.4)
			KC.toClient("OpenPanel", "Arena", { Tab = "Duels" })
			KC.advance(1.5)
			local arena = pg():FindFirstChild("NimbusArena")
			local holder = nil
			for _, d in ipairs(arena and arena:GetDescendants() or {}) do
				if d:IsA("GuiObject") and d:GetAttribute("DockMode") ~= nil and shown(d) then
					holder = d
				end
			end
			if not T.check(holder ~= nil, tag .. ": (setup) the Arena window is docked") then
				return
			end
			local dock = rect(holder)
			T.check(dock.R - dock.X >= 0.6 * 640, tag .. ": the Arena dock is the wide short-phone dock", show(dock))
			local found = { title = 0, fighter = 0, helper = 0, edit = 0 }
			for _, d in ipairs(holder:GetDescendants()) do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and shown(d) and d.AbsoluteSize.X > 0 then
					local key = nil
					local text = tostring(d.Text)
					if text:upper() == "BATTLE ARENA" then
						key = "title"
					elseif text == "FIGHTER" then
						key = "fighter"
					elseif text == "HELPER" then
						key = "helper"
					elseif text:gsub("%s+", " ") == "Edit team" then
						key = "edit"
					end
					if key then
						found[key] = found[key] + 1
						local ok, how = whole(d)
						T.check(ok, tag .. ": '" .. text .. "' reads whole (" .. d:GetFullName():gsub("^.*NimbusArena%.", "") .. ")", how)
					end
				end
			end
			T.check(found.title >= 1 and found.fighter >= 1 and found.helper >= 1 and found.edit >= 1,
				tag .. ": (setup) the title, the FIGHTER / HELPER tags and Edit team show",
				fmt("title %d, fighter %d, helper %d, edit %d", found.title, found.fighter, found.helper, found.edit))
			local menu = pg():FindFirstChild("NimbusMenu")
			local col = menu and menu:FindFirstChild("MenuColumn", true)
			local tiles = 0
			for _, n in ipairs({ "Entry_Pets", "Entry_Index", "Entry_Spot", "Entry_Stats" }) do
				local t = col and col:FindFirstChild(n, true)
				if t and shown(t) and t.AbsoluteSize.X > 0 then
					tiles = tiles + 1
					T.check(rect(t).R <= dock.X - 4 + 0.5, tag .. ": the tile " .. n .. " stays left of the dock", fmt("tile %s, dock %s", show(rect(t)), show(dock)))
				end
			end
			T.check(tiles == 4, tag .. ": the four menu tiles stay shown beside the dock", tostring(tiles))
		end, true)
		-- (hc-hud fix round, review minor 9) the 66% dock reaches furthest left on the smallest gate phone: the Arena window's
		-- awning keeps off the top bar's pill (at 568x320 the dock starts at x 184, its awning near the pill's foot)
		for _, s in ipairs({ { 568, 320 }, { 640, 360 } }) do
			at(s[1], s[2], true, "hc c11 awning", function(tag)
				-- a phone's real top bar (Roblox's buttons on the left, the free band right of them: render_gui's touch inset),
				-- so the pill stands where it does on the phone (unset, it takes the 212 px fallback)
				Mock.TopbarInset = Rect.new(112, 0, s[1] - 72, 58)
				local TB = client("Controllers/TopBarController")
				if TB and TB.Refresh then
					pcall(TB.Refresh)
				end
				KC.advance(0.6)
				local okRun, err = pcall(function()
					KC.toClient("OpenPanel", "Arena", { Tab = "Duels" })
					KC.advance(1.5)
					local docks = dockHolders()
					local holder = docks[1] and docks[1].Holder
					local roof = holder and holder:FindFirstChild("Roof", true)
					local bar = pg():FindFirstChild("NimbusTopBar")
					local pill = bar and bar:FindFirstChild("Pill", true)
					if T.check(roof ~= nil and shown(roof) and pill ~= nil and shown(pill), tag .. ": (setup) the Arena's awning and the top bar's pill show") then
						local rr, pr = rect(roof), rect(pill)
						local what = fmt("awning %s, pill %s", show(rr), show(pr))
						if s[1] == 640 then
							T.check(not overlap(rr, pr), tag .. ": the dock's awning keeps off the top bar's pill", what)
						else
							-- 568x320 (not a C11 gate size): the awning's top row meets the pill's foot (the awning rises 16 px over a
							-- full-height dock into Roblox's band, the pill ends 5 px over the band's foot). Keeping it off would cap
							-- the dock at about 51% of the width there (its awning centred right of the pill), not "a few px": held
							-- for the owner with the other 66% looks (warned, not hidden). Pinned: it covers no more than that row
							local depth = math.min(rr.B, pr.B) - math.max(rr.Y, pr.Y)
							local xs = math.min(rr.R, pr.R) - math.max(rr.X, pr.X)
							T.check(xs <= 0 or depth <= 2, tag .. ": the dock's awning covers no more of the pill than its foot row (2 px)", what)
							if overlap(rr, pr) then
								T.warn(tag .. ": the awning's top row meets the top bar pill's foot (held: capping the dock there costs ~80 px)", what)
							end
						end
					end
				end)
				Mock.TopbarInset = nil
				if TB and TB.Refresh then
					pcall(TB.Refresh)
				end
				KC.advance(0.6)
				if not okRun then
					error(err, 0)
				end
			end, true)
		end
		-- (hc-hud fix round, review majors 1 and 3) the menu's side hint beside a docked window: its column starts right of the
		-- tiles and fitted beside the 44% dock; the 66% dock reaches over it (at 640x360 x 208, 844x390 x 277). A local refusal
		-- raised with a window open (the Food Machine's "Not enough berries", the team row's hints in the Arena, a tile's hint
		-- while Home is open) shows whole and never under the window: clear of the dock, or in a gui drawn above the dock's
		-- (where it then goes - a toast beside a 66% dock at 640x360 - is the owner's call O1, not pinned here)
		local CC = client("Controllers/CareController")
		local AC = client("Controllers/ArenaController")
		local MC = client("Controllers/MenuController")
		local WINDOWS = {
			{ "the Food Machine", "Not enough berries: a feed needs 5.", function()
				CC.Open("Feed", { Slot = 4 })
			end },
			{ "the Arena", "Claim a home first: tap the button at a free gate.", function()
				AC.OpenArena("Duels")
			end },
			{ "Home", "You need $1,250 more Cash.", function()
				KC.toClient("OpenPanel", "Home", {})
			end },
		}
		for _, s in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			for _, win in ipairs(WINDOWS) do
				at(s[1], s[2], true, "hc c11 hint beside " .. win[1], function(tag)
					win[3]()
					KC.advance(1.5)
					local docks = dockHolders()
					if not T.check(#docks >= 1, tag .. ": (setup) the window is docked") then
						return
					end
					MC.Hint(win[2], "bad")
					KC.advance(0.8)
					local msg = sideMessage(win[2])
					if T.check(msg ~= nil, tag .. ": the hint shows (as the menu's hint or a toast)") then
						local ok, how = whole(msg.Label)
						local b = msg.Box
						T.check(ok and b.X >= -0.5 and b.R <= s[1] + 0.5 and b.Y >= -0.5 and b.B <= s[2] + 0.5, tag .. ": the hint's text reads whole on the screen",
							how .. " | " .. msg.Kind .. " " .. show(b))
						for _, d in ipairs(docks) do
							local over = overlap(b, d.Box)
							local above = msg.Gui ~= d.Gui and msg.Gui.DisplayOrder > d.Gui.DisplayOrder
							local what = fmt("%s %s in %s (%d), dock %s in %s (%d)", msg.Kind, show(b), msg.Gui.Name, msg.Gui.DisplayOrder, show(d.Box), d.Gui.Name, d.Gui.DisplayOrder)
							T.check(not over or above, tag .. ": the hint is not under the docked window (clear of it, or drawn above its gui)", what)
							if s[1] == 844 then
								-- (844x390: 178 px between the column and Home's dock) the hint narrows and stays the menu's hint, clear
								-- of the window, rather than a toast over it
								T.check(msg.Kind == "hint" and not over, tag .. ": with room left of the dock the hint stays beside it, narrowed, clear of the window", what)
							end
						end
					end
					KC.advance(4) -- (the toast's 3 s and its slide out: the next case starts with an empty column)
				end, true)
			end
		end
		-- (hc-hud fix round 2, review major: the Pet Index on large phones) from a 922 px wide short landscape phone up the 66%
		-- dock is past the Index's K.TALL (760 design px): it left its stacked phone layout for the three columns, never laid
		-- out for so short a window (932x430: the title's "/35" under the Elements plank, COMMON PETS over its pips, one card a
		-- row). On every short landscape phone the title reads whole clear of the Elements plank, the group header's name (where
		-- it shows) reads whole clear of its pips, and the grid's first row holds more than one card. 896x414 held before. The
		-- rule has no touch test, so a short desktop window too: 995x453, the owner's Studio viewport, had the same three columns
		local IC = client("Controllers/IndexController")
		for _, s in ipairs({ { 896, 414, true }, { 926, 428, true }, { 932, 430, true }, { 956, 440, true }, { 995, 453, false } }) do
			at(s[1], s[2], s[3], "hc c11 index", function(tag)
				-- the Index sizes its tab names with its own measure (TextService, a flat 0.5 em in the mock): real widths here too
				local oldMeasure = IC and IC.Metrics and IC.Metrics.MEASURE
				if IC and type(IC.Metrics) == "table" then
					IC.Metrics.MEASURE = function(text, size, font) -- (its width in px, as Theme.MeasureLabel's .X)
						return SmokeCommon.RealWidth(tostring(text), tonumber(size) or 14, font, true) or 0
					end
				end
				local okRun, err = pcall(function()
					KC.toClient("OpenPanel", "Index", nil)
					KC.advance(2.5)
					local gui = pg():FindFirstChild("NimbusIndex")
					local holder = gui and gui:FindFirstChild("Window_Index", true)
					if not T.check(holder ~= nil and shown(holder), tag .. ": (setup) the Index window is docked",
					fmt("gui %s, holder %s (visible %s, in %s), shown %s, open %s", tostring(gui ~= nil and gui.Enabled), tostring(holder ~= nil),
						tostring(holder ~= nil and holder.Visible), holder and holder.Parent and holder.Parent:GetFullName() or "-", tostring(holder ~= nil and shown(holder)),
						tostring(IC and IC.IsOpen and IC.IsOpen()))) then
						return
					end
					local title, elements, header, gtitle, pips = nil, nil, nil, nil, nil
					local cards = {}
					for _, d in ipairs(holder:GetDescendants()) do
						if d:IsA("TextLabel") and d.Name == "Title" and tostring(d.Text):lower():find("^pet index") and shown(d) then
							title = d
						elseif d:IsA("GuiButton") and d.Name == "Elements" and shown(d) then
							elements = d
						elseif d.Name == "GroupHeader" then
							header = d
							gtitle, pips = d:FindFirstChild("GroupTitle"), d:FindFirstChild("Progress")
						elseif d:IsA("GuiObject") and d.Name:find("^IndexPet_") and shown(d) and d.AbsoluteSize.X > 0 then
							cards[#cards + 1] = rect(d)
						end
					end
					if T.check(title ~= nil and elements ~= nil, tag .. ": (setup) the title and the Elements plank show") then
						local ok, how = whole(title)
						local ink = inkBox(title)
						local er = rect(elements)
						T.check(ok and not overlap(ink, er), tag .. ": the title '" .. title.Text .. "' reads whole, clear of the Elements plank",
							fmt("%s | ink %s, Elements %s", how, show(ink), show(er)))
					end
					if header and shown(header) and gtitle and pips then
						local ok, how = whole(gtitle)
						local ink, pr = inkBox(gtitle), rect(pips)
						T.check(ok and ink.R <= pr.X + 0.5, tag .. ": the group header's '" .. gtitle.Text .. "' reads whole, clear of its pips",
							fmt("%s | ink %s, pips %s", how, show(ink), show(pr)))
					end
					table.sort(cards, function(a, b)
						return a.Y < b.Y or (a.Y == b.Y and a.X < b.X)
					end)
					local row = 0
					for _, c in ipairs(cards) do
						if cards[1] and math.abs(c.Y - cards[1].Y) < 1 then
							row = row + 1
						end
					end
					T.check(row >= 2, tag .. ": the grid's first row holds more than one card", fmt("%d card(s) in the first row, %d shown", row, #cards))
				end)
				if IC and type(IC.Metrics) == "table" then
					IC.Metrics.MEASURE = oldMeasure
				end
				if not okRun then
					error(err, 0)
				end
			end, true)
		end
		-- (hc-hud fix round 2, review major: credits_unchanged_on_signkit red) Credits is not one of C11's nine windows and its
		-- tree is the owner's approved fixture: on a short landscape screen it keeps the 44% dock (Win.CREDITS), with the title
		-- board up or not
		local MMC = client("Controllers/MainMenuController")
		for _, s in ipairs({ { 640, 360 }, { 740, 360 }, { 812, 375 }, { 844, 390 }, { 932, 430 } }) do
			at(s[1], s[2], true, "hc c11 credits", function(tag)
				MMC.OpenCredits()
				KC.advance(0.6)
				local holder = MMC.Window()
				if T.check(holder ~= nil and shown(holder), tag .. ": (setup) Credits opens") then
					local r = rect(holder)
					T.check(r.R - r.X <= 0.44 * s[1] + 0.5 and math.abs(r.R - (s[1] - 12 * shared("Theme").ScreenFactor(s[2]))) <= 0.5,
						tag .. ": Credits keeps the 44% dock, right on the margin", fmt("%s: w %.1f, max %.1f", show(r), r.R - r.X, 0.44 * s[1]))
				end
			end, true)
		end
		KC.flushErrors("hc_c11_short_dock")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C26: Settings (and its sister windows) may use the full height in portrait
	------------------------------------------------------------------------------------------------------------------
	S.hc_c26_settings_whole = guarded("hc_c26_settings_whole", function()
		local MMC = client("Controllers/MainMenuController")
		if not T.check(MMC ~= nil and type(MMC.OpenSettings) == "function" and type(MMC.Window) == "function", "hc c26: MainMenuController loads") then
			return
		end
		for _, s in ipairs({ { 360, 640 }, { 375, 667 } }) do
			at(s[1], s[2], true, "hc c26 settings", function(tag)
				MMC.OpenSettings()
				KC.advance(0.6)
				local holder = MMC.Window()
				if not T.check(holder ~= nil and shown(holder), tag .. ": (setup) Settings opens") then
					return
				end
				T.check(holder:GetAttribute("DockMode") == "Sheet", tag .. ": (setup) a portrait sheet", tostring(holder:GetAttribute("DockMode")))
				local list = holder:FindFirstChild("List", true)
				if not T.check(list ~= nil and list:IsA("ScrollingFrame"), tag .. ": (setup) the settings list") then
					return
				end
				local lr = rect(list)
				local hr = rect(holder)
				for _, n in ipairs({ { "Row_Music", "Music" }, { "Row_Sfx", "Sound" }, { "Row_Gfx", "Graphics" }, { "Row_Shake", "Camera shake" }, { "Note", "the note" } }) do
					local row = list:FindFirstChild(n[1])
					if T.check(row ~= nil and shown(row), tag .. ": (setup) the row " .. n[2] .. " exists") then
						local r = rect(row)
						if row:IsA("TextLabel") then
							-- the note wraps at real widths as Roblox draws it (the mock's AutomaticSize wraps its flat 0.5 em measure)
							r = { X = r.X, Y = r.Y, R = r.R, B = r.Y + wrappedH(row) }
						end
						T.check(r.Y >= lr.Y - 1 and r.B <= lr.B + 1 and r.B <= hr.B + 1, tag .. ": " .. n[2] .. " shows whole inside the window, no scrolling",
							fmt("row %s, list %s", show(r), show(lr)))
					end
				end
				-- (hc-hud fix round, review minor 11) no scrolling at all: the list's content (every row, the note at its real
				-- wrapped height, the layout's gaps between them) is no taller than the list's view
				local layout = list:FindFirstChildOfClass("UIListLayout")
				local gap = layout and layout.Padding.Offset * scaleOf(list) or 0
				local content, items = 0, 0
				for _, c in ipairs(list:GetChildren()) do
					if c:IsA("GuiObject") and c.Visible then
						items = items + 1
						content = content + ((c.Name == "Note" and c:IsA("TextLabel")) and wrappedH(c) or c.AbsoluteSize.Y)
					end
				end
				content = content + math.max(0, items - 1) * gap
				T.check(items >= 5 and content <= (lr.B - lr.Y) + 1, tag .. ": the list's content is no taller than its view (nothing to scroll)",
					fmt("content %.1f px in a %.1f px view (%d items)", content, lr.B - lr.Y, items))
				-- the wallet strips stay clear of the window and its awning (every shown part of the window's sign)
				local ink = nil
				for _, d in ipairs(holder:GetDescendants()) do
					if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0 and d.BackgroundTransparency < 0.99 then
						local r = rect(d)
						ink = ink and { X = math.min(ink.X, r.X), Y = math.min(ink.Y, r.Y), R = math.max(ink.R, r.R), B = math.max(ink.B, r.B) } or r
					end
				end
				for _, d in ipairs(hudGui() and hudGui():GetDescendants() or {}) do
					if d.Name:match("^Currency_") and d:IsA("GuiObject") and shown(d) and ink then
						T.check(not overlap(rect(d), ink), tag .. ": the wallet strip " .. d.Name .. " clears the window and its awning",
							fmt("strip %s, window ink %s", show(rect(d)), show(ink)))
					end
				end
			end, true)
		end
		-- What's New, Settings' sister list: the full-height sheet too; Credits keeps the 56% sheet (the title board above it)
		at(360, 640, true, "hc c26 sisters", function(tag)
			MMC.OpenUpdates()
			KC.advance(0.6)
			local holder = MMC.Window()
			if T.check(holder ~= nil and shown(holder) and holder:GetAttribute("DockMode") == "Sheet", tag .. ": (setup) What's New opens as a sheet") then
				T.check(rect(holder).Y < 0.44 * 640 - 0.5, tag .. ": What's New reaches above the 56% sheet (its list is longer)", show(rect(holder)))
			end
			MMC.CloseWindows()
			KC.advance(0.4)
			if type(MMC.OpenCredits) == "function" then
				MMC.OpenCredits(true)
				KC.advance(0.6)
				local cr = MMC.Window()
				if T.check(cr ~= nil and shown(cr), tag .. ": (setup) Credits opens") then
					T.check(rect(cr).Y >= 0.44 * 640 - 0.5, tag .. ": Credits keeps the 56% sheet (its top 44% clear)", show(rect(cr)))
				end
			end
		end, true)
		-- every other window keeps the sheet rule: the Arena sheet at 360x640 starts at 0.44 H or lower
		at(360, 640, true, "hc c26 arena sheet", function(tag)
			KC.toClient("OpenPanel", "Arena", { Tab = "Duels" })
			KC.advance(1.5)
			local arena = pg():FindFirstChild("NimbusArena")
			local holder = nil
			for _, d in ipairs(arena and arena:GetDescendants() or {}) do
				if d:IsA("GuiObject") and d:GetAttribute("DockMode") ~= nil and shown(d) then
					holder = d
				end
			end
			if T.check(holder ~= nil and holder:GetAttribute("DockMode") == "Sheet", tag .. ": (setup) the Arena window is a bottom sheet") then
				T.check(rect(holder).Y >= 0.44 * 640 - 0.5, tag .. ": the Arena sheet keeps the top 44% clear", show(rect(holder)))
			end
		end)
		KC.flushErrors("hc_c26_settings_whole")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
