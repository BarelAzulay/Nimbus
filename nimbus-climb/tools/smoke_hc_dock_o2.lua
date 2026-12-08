-- smoke_hc_dock_o2.lua: the held-calls lane `hc-dock-o2` (O2 = DOCK-B pick A, owner decision 8; micro-lane after wave 1b,
-- .superpowers/held-calls/PLAN.md section 4b). Phone world (registered on its own hc(...) line in tools/smoke.py as
-- `mobile`; the client half; at() sets the screen of each case, a touch phone with the game's RUN and DASH keys up).
-- The windows are the five the tutorial's steps send the player to, opened as the game opens them: the Pet Index
-- (OpenPanel "Index", step 6), the Pet Garden's picker (CareController.Open "Garden", step 11), the Food Machine
-- (CareController.Open "Feed", step 14), the Dungeon window (OpenPanel "Dungeon", step 17) and the Ring window (OpenPanel
-- "Ring", step 20); each docks beside the menu tiles (NeonKit.OpenDocks) at 568x320, 640x360, 667x375 and 844x390.
--   hc_o2_strip_fits     the owner's pick (the page's words): "The strip narrows to the room left of the window. Beside the
--                        Pet Garden and Food Machine at 844x390 it fits whole (245 px). Where the room is under the strip's
--                        smallest width, only Nimbus' tile shows." At 844x390 beside the Pet Garden and the Food Machine the
--                        folded strip shows whole: its title, its "s/n" count and its chapter's cells, measured at real font
--                        widths (TutorialController.Metrics.MEASURE and the label checks at the renderer's advance table,
--                        PLAN section 0), at or over the smallest width (STRIP_MIN_W, 300 design px), its ink STRIP_DOCK_GAP
--                        (10 px) off the window, MIN_GAP (4 px) off the menu tiles and the slim bar; with the Index, the
--                        Dungeon and the Ring window at 844x390 and with all five at 568x320, 640x360 and 667x375 only Nimbus'
--                        tile shows (the strip's portrait chip, 56 design px), whole on the screen, its ink MIN_GAP off the
--                        window, every menu tile, the vitals, RUN / DASH and Roblox's thumbstick ring. In every case and at
--                        every one of the 21 steps beside the Pet Garden and the Food Machine at 844x390: a strip that shows is
--                        never narrower than STRIP_MIN_W and no text of it is cut. The window closes: the guide is as it was
--                        before it opened (the full strip back, its size and place). The measured room left of the window
--                        and the minimum are logged in one unit (design px, and screen px at the phone's 0.8) for each case.
--   hc_o2_tile_tap       T1, decided in plan until the owner answers (PLAN section 4b / 8): while a docked window is open
--                        a tap on the lone tile does nothing - no card, the window still open (docked, its controller open),
--                        the guide's manual state unchanged - and the tile is no button then: no shown button and no Active
--                        part of the tutorial's gui under its centre takes the tap from a control under it. Positive control
--                        (the same scenario): with no window open the folded strip's portrait is a button there and a tap
--                        on it opens the card, as today (844x390 and 640x360, step 11)
--   hc_o2_tile_vs_toast  (PLAN section 4b: on the branch that holds hc-dock-o1, merged in at efc5200c) with the lone tile
--                        showing beside the Pet Index and the Dungeon window at the four sizes, and (Fable gate round 1) the
--                        narrowed strip beside the Pet Garden and the Food Machine at 844x390, one toast and then a second
--                        raised: no toast's card comes within MIN_GAP of the guide's ink (the tile's, the strip's) nor of the
--                        docked window, the guide stays whole on the screen (the strip: its title, count and cells), and
--                        every toast that shows is whole (on the screen, its text's wrapped lines inside its label at real
--                        widths). Where the room holds one toast beside the guide the second waits (NotifyController's WAIT):
--                        none is lost, and where it rests it keeps off the guide and the window too. The playtest's long
--                        Index toast beside the guide keeps off the window wherever it does with the tutorial off
-- Red on held-calls 1fe29edd (the lane's cut): the strip hides under every one of these windows there
-- (TutorialController's Cover.underWindow), so no strip and no tile shows beside any of them
-- (evidence/hc-dock-o2/red_on_base.log). Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the
-- input, the windows and the tutorial are put back.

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

	local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 } }
	-- TutorialController's K (design px unless said): STRIP_W, STRIP_MIN_W, STRIP_CHIP; STRIP_DOCK_GAP is screen px
	local STRIP_W, STRIP_MIN_W, STRIP_CHIP, DOCK_GAP = 440, 300, 56, 10
	local MIN_GAP = 4 -- (look_pins' MIN_GAP: the kit's ink gap between two HUD pieces, screen px)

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
		return (KC and KC.M and KC.M[path:match("[^/]+$")]) or req(ROOTS.client .. "/" .. path)
	end
	local function pg()
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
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
	-- an object's box in screen px (Roblox's top bar included)
	local function rect(obj)
		local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
		local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
	end
	-- its ink: the box grown by a Border stroke (the wood edges are UIStrokes drawn outside the box)
	local function ink(obj)
		local r = rect(obj)
		local st = obj:FindFirstChildOfClass("UIStroke")
		if st and st.Enabled and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			local e = st.Thickness * scaleOf(obj)
			r = { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e }
		end
		return r
	end
	local function show(r)
		return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
	end
	-- the air between two boxes (negative: they overlap by that much on the nearer axis)
	local function air(a, b)
		return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
	end
	local function onScreen(r, w, h)
		return r.X >= -0.5 and r.Y >= -0.5 and r.R <= w + 0.5 and r.B <= h + 0.5
	end
	-- what a part draws (TutorialController's Cover.drawn: a window's holder is a transparent frame over the screen)
	local function draws(o)
		if o.BackgroundTransparency < 0.99 or o:FindFirstChildOfClass("UIStroke") then
			return true
		end
		if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.99 then
			return true
		end
		return (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 0.99
	end
	-- a one-line label reads whole at its real width in its box (its padding counted), no '...'. -> ok, how
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local text = tostring(label.Text)
		local w = SmokeCommon.RealWidth(text, label.TextSize * k, label.Font, true) or label.TextBounds.X
		return w <= inner + 0.5 and not text:find("%.%.%.$") and text ~= "", fmt("'%s' %.1f px in %.1f", text, w, inner)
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
		return lines * size * (tonumber(label.LineHeight) or 1), lines
	end

	-- the docked windows on screen (NeonKit.OpenDocks: { x0, y0, x1, y1, mode } in screen px, the top bar included)
	local function openDocks()
		local NK = client("UI/NeonKit")
		local ok, docks = pcall(function()
			return NK.OpenDocks()
		end)
		local out = {}
		for _, d in ipairs((ok and type(docks) == "table") and docks or {}) do
			out[#out + 1] = { X = d.x0, Y = d.y0, R = d.x1, B = d.y1 }
		end
		return out
	end

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController",
			"Controllers/DungeonController", "Controllers/RaidGateController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		local MMC = client("Controllers/MainMenuController")
		if MMC and type(MMC.CloseWindows) == "function" then
			pcall(MMC.CloseWindows)
		end
		KC.advance(0.6)
	end

	-- a touch phone at w x h in the lobby (no match, no battle, no party, every window closed), the game's RUN and DASH
	-- keys up (MovementController's MobileControls, as the phone world brings them; switched on here where missing)
	local function at(w, h, label, fn)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = true, false, false
		Mock.SetViewport(w, h)
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		local MC = client("Controllers/MovementController")
		local mobile = pg():FindFirstChild("MobileControls")
		local keys = nil
		if not (mobile and mobile.Enabled) and MC and type(MC._TouchButtons) == "function" then
			keys = MC._TouchButtons(true)
		end
		KC.advance(1.2) -- the HUD's layout poll (0.5 s) and the guide's relayout
		local tag = fmt("%s %dx%d", label, w, h)
		mobile = pg():FindFirstChild("MobileControls")
		T.check(mobile ~= nil and mobile.Enabled and find(mobile, "RunButton") ~= nil and find(mobile, "DashButton") ~= nil,
			tag .. ": (setup) the game's RUN and DASH keys are on the screen (the phone world)")
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		closeAll()
		if keys ~= nil then
			MC._TouchButtons(false)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	------------------------------------------------------------------------------------------------------------------
	-- the tutorial on a step, folded
	------------------------------------------------------------------------------------------------------------------
	-- dump_gui's TutorialState payload for global step `index` (its placeholders filled; the chapter from the step)
	local function tutorialPayload(index)
		local Steps = shared("TutorialSteps")
		local Config = shared("Config")
		local list = Steps.Steps
		index = math.max(1, math.min(#list, index))
		local step = list[index]
		local cfg = Config.Tutorial or {}
		local text = tostring(step.Text or "")
		text = (text:gsub("{GiftTokens}", tostring(cfg.GiftTokens or 0)))
		text = (text:gsub("{FinishTokens}", tostring((cfg.FinishReward or {}).Tokens or 0)))
		return { Step = index, Total = #list, Id = step.Id, Title = step.Title, Text = text, Target = step.Target, Chapter = step.Chapter or 1,
			CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, AlsoNext = step.AlsoNext == true, Gift = step.Gift == true,
			Done = false, Completed = false, Skipped = false, Reward = 0 }
	end
	local function tutorialOff()
		local n = #shared("TutorialSteps").Steps
		KC.toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		KC.advance(1)
	end
	local function guideParts()
		local gui = pg():FindFirstChild("NimbusTutorial")
		local root = gui and gui:FindFirstChild("TutorialPanel")
		local slide = root and root:FindFirstChild("Slide")
		return {
			Gui = gui, Root = root, Slide = slide, Main = find(root, "Main"), Fold = find(root, "Fold"), Strip = find(root, "QuestStrip"),
			Portrait = find(root, "Portrait"), Toggle = find(root, "Toggle"),
		}
	end
	-- the guide on global step `index`, folded (a card the screen shows open is folded with its fold block, as the player
	-- folds it: the strip, or the tile where the strip has no room)
	local function tutorialFolded(index)
		local g0 = guideParts()
		if g0.Fold and g0.Main and shown(g0.Main) then
			Mock.Click(g0.Fold)
			KC.advance(0.5)
		end
		tutorialOff()
		KC.toClient("TutorialState", tutorialPayload(index))
		KC.advance(3)
		local g = guideParts()
		if g.Fold and g.Main and shown(g.Main) then
			Mock.Click(g.Fold)
			KC.advance(1)
		end
		return guideParts()
	end
	-- the guide's drawn ink (its Slide's shown, drawn parts, the Slide's own Visible aside: it is what the guide hides), nil
	-- when nothing draws
	local function guideInk(slide)
		local box = nil
		local function walk(o)
			for _, c in ipairs(o:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible then
					if c.AbsoluteSize.X > 1 and c.AbsoluteSize.Y > 1 and draws(c) then
						local r = ink(c)
						box = box and { X = math.min(box.X, r.X), Y = math.min(box.Y, r.Y), R = math.max(box.R, r.R), B = math.max(box.B, r.B) } or r
					end
					walk(c)
				end
			end
		end
		if slide then
			walk(slide)
		end
		return box
	end
	-- the guide as it stands: "strip" (the quest strip shown), "tile" (the portrait chip alone), "card" (the card open) or
	-- "hidden" (the panel down, or its Slide stepped out of sight under a window); with its ink, its design width and size
	local function guideNow()
		local g = guideParts()
		local out = { G = g, Kind = "hidden" }
		if not (g.Root and shown(g.Root) and g.Slide and shown(g.Slide)) then
			return out
		end
		if g.Main and shown(g.Main) then
			out.Kind = "card"
		elseif g.Strip and shown(g.Strip) then
			out.Kind = "strip"
		elseif g.Portrait and shown(g.Portrait) then
			out.Kind = "tile"
		end
		out.Ink = guideInk(g.Slide)
		out.W = g.Root.Size.X.Offset
		out.Size = fmt("%dx%d", g.Root.Size.X.Offset, g.Root.Size.Y.Offset)
		out.K = scaleOf(g.Strip or g.Root)
		return out
	end
	-- the menu's tiles and its fold tab (MenuController's MenuColumn: its shown buttons), screen px
	local function menuTiles()
		local menu = pg():FindFirstChild("NimbusMenu")
		local column = menu and menu:FindFirstChild("MenuColumn", true)
		local out = {}
		for _, d in ipairs(column and column:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 4 then
				out[#out + 1] = { Name = d.Name, Box = ink(d) }
			end
		end
		return out
	end
	-- the vitals (the slim bar on these phones) where they show, screen px
	local function vitals()
		local hud = pg():FindFirstChild("NimbusHud")
		local v = hud and hud:FindFirstChild("Vitals", true)
		if v and shown(v) and v.AbsoluteSize.X > 4 then
			return ink(v)
		end
		return nil
	end
	-- the touch keys: the game's RUN / DASH (MobileControls' shown buttons) and Roblox's thumbstick ring
	-- (TutorialController's thumbstickRect on a phone: 25..104 x H-96..H-20 in gui px, screen px here)
	local function touchKeys(h)
		local out = {}
		local mobile = pg():FindFirstChild("MobileControls")
		for _, d in ipairs(mobile and mobile.Enabled and mobile:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 then
				out[#out + 1] = { Name = d.Name, Box = ink(d) }
			end
		end
		out[#out + 1] = { Name = "the thumbstick ring", Box = { X = 25, Y = h - 96, R = 104, B = h - 20 } }
		return out
	end
	-- the shown parts of the tutorial's gui that take a tap at (x, y): a shown button (Interactable; a GuiButton takes the
	-- tap whatever its Active, which Roblox defaults to true and the mock to false) or a shown Active part (screen px)
	local function takersAt(gui, x, y)
		local out = {}
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0 and d.AbsoluteSize.Y > 0 then
				local r = rect(d)
				if x >= r.X and x <= r.R and y >= r.Y and y <= r.B then
					local takes
					if d:IsA("GuiButton") then
						takes = d.Interactable ~= false
					else
						takes = d.Active == true
					end
					if takes then
						out[#out + 1] = d.Name
					end
				end
			end
		end
		return out
	end
	-- TutorialController.Metrics.MEASURE at the renderer's real widths (hc_i9's hook: the mock's TextService is a flat 0.5
	-- em a letter); returns the function that puts the old hook back
	local function realMetrics(TC)
		local Theme = shared("Theme")
		local old = TC.Metrics.MEASURE
		TC.Metrics.MEASURE = function(text, size, role)
			text = tostring(text or "")
			if Theme.CapsRoles and Theme.CapsRoles[role] then
				text = Theme.Caps(text)
			end
			local w = SmokeCommon.RealWidth(text, size, Theme.Fonts[role] or Theme.Fonts.Body, true)
			if w then
				return Vector2.new(math.ceil(w), size)
			end
			return Theme.Measure(text, role, size, 10000)
		end
		return function()
			TC.Metrics.MEASURE = old
		end
	end

	-- the five windows, opened as the game opens them; each with the step that sends the player there
	local function windows()
		local CC = client("Controllers/CareController")
		return {
			{ Id = "index", Name = "the Pet Index", Step = 6, Open = function()
				KC.toClient("OpenPanel", "Index", nil)
				KC.advance(2.5)
			end },
			{ Id = "garden", Name = "the Pet Garden", Step = 11, Open = function()
				CC.Open("Garden", { Slot = 4 })
				KC.advance(2)
			end },
			{ Id = "feed", Name = "the Food Machine", Step = 14, Open = function()
				CC.Open("Feed", { Slot = 4 })
				KC.advance(2)
			end },
			{ Id = "dungeon", Name = "the Dungeon window", Step = 17, Open = function()
				KC.toClient("DungeonState", "Lobby", { Parties = {}, Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 } })
				KC.advance(0.3)
				KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
				KC.advance(1.5)
			end },
			{ Id = "ring", Name = "the Ring window", Step = 20, Open = function()
				KC.toClient("OpenPanel", "Ring", {})
				KC.advance(2.5)
			end },
		}
	end
	-- where the owner's pick wants the strip (it fits whole there) rather than the lone tile
	local STRIP_CASES = { ["844x390 garden"] = true, ["844x390 feed"] = true }

	-- the strip's checks where it shows: whole (title, count, cells), at or over STRIP_MIN_W -> nothing (checks)
	local function stripWhole(tag, now, wantCount)
		local g = now.G
		T.check(now.W >= STRIP_MIN_W, tag .. ": the strip is at or over its smallest width (" .. STRIP_MIN_W .. " design px)", fmt("%d design px", now.W))
		local title = g.Strip:FindFirstChild("QuestTitle")
		if T.check(title ~= nil and shown(title), tag .. ": the strip's title shows") then
			local ok, how = whole(title)
			T.check(ok, tag .. ": the strip's title reads whole (real widths, no '...')", how)
		end
		local count = g.Strip:FindFirstChild("QuestCount")
		if count and shown(count) then
			local ok, how = whole(count)
			T.check(ok, tag .. ": the strip's count reads whole", how)
		end
		if wantCount then
			T.check(count ~= nil and shown(count) and tostring(count.Text):match("^%d+/%d+$") ~= nil, tag .. ": the strip keeps its 's/n' count",
				count and ("'" .. tostring(count.Text) .. "', shown " .. tostring(shown(count))) or "none")
			local steps = g.Strip:FindFirstChild("QuestSteps")
			local cells, thin, outside = 0, {}, {}
			local sr = rect(g.Strip)
			for _, d in ipairs(steps and steps:GetDescendants() or {}) do
				if d:IsA("GuiObject") and d:GetAttribute("Step") and shown(d) then
					cells = cells + 1
					local r = rect(d)
					if r.R - r.X < 4 then
						thin[#thin + 1] = fmt("cell %s %.1f px", tostring(d:GetAttribute("Step")), r.R - r.X)
					end
					if r.X < sr.X - 0.5 or r.R > sr.R + 0.5 then
						outside[#outside + 1] = fmt("cell %s %s", tostring(d:GetAttribute("Step")), show(r))
					end
				end
			end
			local Steps = shared("TutorialSteps")
			local st = Steps.Steps[(KC and client("Controllers/TutorialController").GetState() or {}).Step or 1] or {}
			local n = 0
			for _, s2 in ipairs(Steps.Steps) do
				if (s2.Chapter or 1) == (st.Chapter or 1) then
					n = n + 1
				end
			end
			T.check(steps ~= nil and shown(steps) and cells == n and #thin == 0 and #outside == 0,
				tag .. ": the strip's bar shows the chapter's " .. n .. " cells, each 4 px or wider, inside the strip",
				fmt("%d cells; %s; %s", cells, table.concat(thin, ", "), table.concat(outside, ", ")))
		end
	end
	-- the tile's or the strip's ink off the HUD it stands beside (the window, the menu tiles, the vitals, the touch keys)
	local function clearOfHud(tag, now, docks, h, what)
		local gi = now.Ink
		local hits = {}
		for _, d in ipairs(docks) do
			local a = air(gi, d)
			local need = (what == "strip") and (DOCK_GAP - 0.5) or MIN_GAP
			if a < need then
				hits[#hits + 1] = fmt("the window %s (%.1f px, want %.1f)", show(d), a, need)
			end
		end
		for _, t in ipairs(menuTiles()) do
			if air(gi, t.Box) < MIN_GAP then
				hits[#hits + 1] = fmt("the menu's %s %s (%.1f px)", t.Name, show(t.Box), air(gi, t.Box))
			end
		end
		local v = vitals()
		if v and air(gi, v) < MIN_GAP then
			hits[#hits + 1] = fmt("the vitals %s (%.1f px)", show(v), air(gi, v))
		end
		for _, key in ipairs(touchKeys(h)) do
			if air(gi, key.Box) < MIN_GAP then
				hits[#hits + 1] = fmt("%s %s (%.1f px)", key.Name, show(key.Box), air(gi, key.Box))
			end
		end
		T.check(#hits == 0, tag .. ": the " .. what .. "'s ink keeps off the window (" .. ((what == "strip") and (DOCK_GAP .. " px") or (MIN_GAP .. " px"))
			.. "), the menu tiles, the vitals and the touch keys (" .. MIN_GAP .. " px)", show(gi) .. " | " .. table.concat(hits, "; "))
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_o2_strip_fits
	------------------------------------------------------------------------------------------------------------------
	S.hc_o2_strip_fits = guarded("hc_o2_strip_fits", function()
		local TC = client("Controllers/TutorialController")
		local CC = client("Controllers/CareController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and CC ~= nil and KC ~= nil and shared("TutorialSteps") ~= nil,
			"hc o2 strip: (setup) TutorialController and its Metrics hook, CareController, TutorialSteps and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			for _, size in ipairs(SIZES) do
				for _, win in ipairs(windows()) do
					at(size[1], size[2], "hc o2 beside " .. win.Id, function(tag)
						local key = fmt("%dx%d %s", size[1], size[2], win.Id)
						tutorialFolded(win.Step)
						local was = guideNow()
						if not T.check(was.Kind == "strip" or was.Kind == "tile", tag .. ": (setup) no window open, the folded guide shows (strip or tile)", was.Kind) then
							return
						end
						-- the strip's left edge (its box: the ink less its wood edge) before the window opens
						local k = was.K
						local stripLeft = was.Ink.X + 3 * k
						win.Open()
						local docks = openDocks()
						if not T.check(#docks >= 1, tag .. ": (setup) " .. win.Name .. " is docked (NeonKit.OpenDocks)", tostring(#docks)) then
							return
						end
						local dock = docks[1]
						local room = dock.X - DOCK_GAP - 3 * k - stripLeft
						T.info(fmt("%s: the room left of %s: %.0f design px (%.0f screen px at %.2f); the smallest strip %d design px (%.0f screen px)",
							tag, win.Name, room / k, room, k, STRIP_MIN_W, STRIP_MIN_W * k))
						local now = guideNow()
						local want = STRIP_CASES[key] and "strip" or "tile"
						if T.check(now.Kind == want, tag .. ": beside " .. win.Name .. " the guide is the " .. (want == "strip" and "folded strip, narrowed" or "lone tile (Nimbus' portrait chip)"),
							fmt("%s %s, ink %s", now.Kind, now.Size or "-", show(now.Ink))) then
							T.check(onScreen(now.Ink, size[1], size[2]), tag .. ": the " .. want .. " is whole on the screen", show(now.Ink))
							if want == "strip" then
								stripWhole(tag, now, true)
								T.check(now.W < STRIP_W, tag .. ": the strip narrowed to the room left of the window (under its full " .. STRIP_W .. ")", fmt("%d design px", now.W))
							else
								local side = now.Ink.R - now.Ink.X
								T.check(math.abs(now.W - STRIP_CHIP) < 0.5 and side >= 44 - 0.5, tag .. ": the tile is the portrait chip (" .. STRIP_CHIP .. " design px, 44 px or more)",
									fmt("%d design px, %.1f px of ink", now.W, side))
							end
							clearOfHud(tag, now, docks, size[2], want)
						end
						-- (the owner's pick) beside the Pet Garden and the Food Machine at 844x390: no text of the strip is cut at any
						-- step, and a strip is never drawn under its smallest width
						if STRIP_CASES[key] then
							local Steps = shared("TutorialSteps")
							local cut = {}
							for i = 1, #Steps.Steps do
								KC.toClient("TutorialState", tutorialPayload(i))
								KC.advance(1)
								local n2 = guideNow()
								if n2.Kind == "strip" then
									local title = n2.G.Strip:FindFirstChild("QuestTitle")
									local count = n2.G.Strip:FindFirstChild("QuestCount")
									local okT, howT = whole(title)
									local okC, howC = true, ""
									if count and shown(count) then
										okC, howC = whole(count)
									end
									if n2.W < STRIP_MIN_W or not okT or not okC or air(n2.Ink, dock) < DOCK_GAP - 0.5 then
										cut[#cut + 1] = fmt("step %d: %d design px, %s %s", i, n2.W, howT, howC)
									end
								elseif n2.Kind ~= "tile" then
									cut[#cut + 1] = fmt("step %d: %s", i, n2.Kind)
								end
							end
							T.check(#cut == 0, tag .. ": at every one of the " .. #Steps.Steps .. " steps the strip is whole (title, count) and at or over its smallest width, else the tile",
								table.concat(cut, "; "))
							KC.toClient("TutorialState", tutorialPayload(win.Step))
							KC.advance(1)
						end
						closeAll()
						KC.advance(1)
						local back = guideNow()
						T.check(back.Kind == was.Kind and back.W == was.W and back.Ink ~= nil and math.abs(back.Ink.X - was.Ink.X) <= 0.5 and math.abs(back.Ink.Y - was.Ink.Y) <= 0.5,
							tag .. ": " .. win.Name .. " closed, the guide is back as before (" .. was.Kind .. " " .. tostring(was.Size) .. ")",
							fmt("%s %s at %s, was %s %s at %s", back.Kind, tostring(back.Size), show(back.Ink), was.Kind, tostring(was.Size), show(was.Ink)))
					end)
				end
			end
		end)
		T.check(ok, "hc o2 strip: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_strip_fits")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o2_tile_tap
	------------------------------------------------------------------------------------------------------------------
	S.hc_o2_tile_tap = guarded("hc_o2_tile_tap", function()
		local TC = client("Controllers/TutorialController")
		local DC = client("Controllers/DungeonController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and DC ~= nil and KC ~= nil, "hc o2 tap: (setup) TutorialController, DungeonController and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			-- while a docked window is open: the tile does nothing and takes no tap
			for _, size in ipairs(SIZES) do
				at(size[1], size[2], "hc o2 tile tap", function(tag)
					tutorialFolded(17)
					local win = windows()[4] -- the Dungeon window: the lone tile at every size
					win.Open()
					local docks = openDocks()
					local now = guideNow()
					if not (T.check(#docks >= 1, tag .. ": (setup) the Dungeon window is docked", tostring(#docks))
						and T.check(now.Kind == "tile" and now.G.Toggle ~= nil, tag .. ": (setup) the lone tile shows beside the docked window", now.Kind)) then
						return
					end
					local cx, cy = (now.Ink.X + now.Ink.R) / 2, (now.Ink.Y + now.Ink.B) / 2
					local takers = takersAt(now.G.Gui, cx, cy)
					T.check(#takers == 0, tag .. ": the tile is no button while the window is open: nothing of the guide takes a tap at its centre",
						fmt("at %.0f,%.0f: %s", cx, cy, table.concat(takers, ", ")))
					local okD, openBefore = pcall(DC.IsOpen)
					Mock.Click(now.G.Toggle) -- (as a tap that reached it would)
					KC.advance(1)
					local after = guideNow()
					local okD2, openAfter = pcall(DC.IsOpen)
					T.check(after.Kind == "tile" and not (after.G.Main and shown(after.G.Main)), tag .. ": a tap on the tile opens no card (the tile stays)", after.Kind)
					T.check(#openDocks() == #docks and (not okD or openBefore ~= true or (okD2 and openAfter == true)), tag .. ": the window is still open and docked after the tap",
						fmt("%d docks (was %d), open %s -> %s", #openDocks(), #docks, tostring(openBefore), tostring(openAfter)))
					closeAll()
					KC.advance(1)
					local back = guideNow()
					T.check(back.Kind == "strip" or back.Kind == "tile", tag .. ": the window closed, the guide is folded as before (the tap left the card shut)", back.Kind)
				end)
			end
			-- the positive control: no window open, the folded strip's portrait is a button and a tap on it opens the card
			for _, size in ipairs({ { 844, 390 }, { 640, 360 } }) do
				at(size[1], size[2], "hc o2 strip tap", function(tag)
					local g = tutorialFolded(11)
					local now = guideNow()
					if not T.check((now.Kind == "strip" or now.Kind == "tile") and g.Toggle ~= nil and shown(g.Toggle), tag .. ": (setup) the folded guide shows with its portrait", now.Kind) then
						return
					end
					local tr = rect(g.Toggle)
					local takers = takersAt(g.Gui, (tr.X + tr.R) / 2, (tr.Y + tr.B) / 2)
					local hasToggle = false
					for _, n in ipairs(takers) do
						hasToggle = hasToggle or n == "Toggle"
					end
					T.check(hasToggle, tag .. ": with no window open the portrait takes the tap (a button)", table.concat(takers, ", "))
					Mock.Click(g.Toggle)
					KC.advance(1)
					local opened = guideNow()
					T.check(opened.Kind == "card", tag .. ": a tap on the folded guide's portrait opens the card, as today", opened.Kind)
				end)
			end
		end)
		T.check(ok, "hc o2 tap: the cases ran", tostring(err))
		restoreMeasure()
		local g = guideParts()
		if g.Fold and g.Main and shown(g.Main) then
			Mock.Click(g.Fold)
			KC.advance(0.5)
		end
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_tile_tap")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o2_tile_vs_toast
	------------------------------------------------------------------------------------------------------------------
	-- the shown toast cards (NimbusNotify's "Toast" frames) with their text labels
	local function toasts()
		local out = {}
		local notify = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(notify and notify:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 4 then
				local label = nil
				for _, c in ipairs(d:GetDescendants()) do
					if c:IsA("TextLabel") and shown(c) and tostring(c.Text) ~= "" and (label == nil or #tostring(c.Text) > #tostring(label.Text)) then
						label = c
					end
				end
				out[#out + 1] = { Box = ink(d), Label = label, Obj = d, Slot = (d.Parent and d.Parent.Name == "ToastSlot" and d.Parent:IsA("GuiObject")) and d.Parent or nil }
			end
		end
		return out
	end
	S.hc_o2_tile_vs_toast = guarded("hc_o2_tile_vs_toast", function()
		local TC = client("Controllers/TutorialController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and KC ~= nil, "hc o2 toast: (setup) TutorialController and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			local list = windows()
			-- the lone tile beside the Pet Index and the Dungeon window at the four sizes; (Fable gate round 1, major 2) the
			-- narrowed strip beside the Pet Garden and the Food Machine at 844x390, the owner's two "fits whole" cases (a toast
			-- lay 196 x 32 px over the strip there, its title and count hidden)
			local cases = {}
			for _, size in ipairs(SIZES) do
				for _, win in ipairs({ list[1], list[4] }) do
					cases[#cases + 1] = { size, win, "tile" }
				end
			end
			for _, win in ipairs({ list[2], list[3] }) do
				cases[#cases + 1] = { { 844, 390 }, win, "strip" }
			end
			for _, case in ipairs(cases) do
				local size, win, want = case[1], case[2], case[3]
				local what = (want == "strip") and "the strip" or "the tile"
				at(size[1], size[2], "hc o2 toast beside " .. win.Id, function(tag)
					tutorialFolded(win.Step)
					win.Open()
					local now = guideNow()
					local docks = openDocks()
					if not T.check(now.Kind == want and #docks >= 1, tag .. ": (setup) " .. (want == "strip" and "the narrowed strip" or "the lone tile") .. " shows beside the docked window", now.Kind) then
						return
					end
					for i, t in ipairs({ { "+25 cloud tokens", "token" }, { "Not enough cloud tokens", "bad" } }) do
						KC.toClient("Notify", t[1], t[2], 6)
						KC.advance(1.2)
						local tile = guideNow()
						local shownToasts = toasts()
						T.check(tile.Kind == want and onScreen(tile.Ink, size[1], size[2]), tag .. fmt(": with %d toast(s) raised %s shows whole on the screen", i, what), tile.Kind .. " " .. show(tile.Ink))
						if want == "strip" and tile.Kind == "strip" then
							stripWhole(tag .. fmt(" (%d toast(s) raised)", i), tile, true)
						end
						if T.check(#shownToasts >= 1, tag .. fmt(": (setup) with %d toast(s) raised a toast shows", i), tostring(#shownToasts)) and tile.Ink then
							for j, c in ipairs(shownToasts) do
								local a = air(tile.Ink, c.Box)
								T.check(a >= MIN_GAP, tag .. fmt(": with %d toast(s) raised toast %d keeps %d px off %s", i, j, MIN_GAP, what),
									fmt("toast %s, %s %s, air %.1f", show(c.Box), what, show(tile.Ink), a))
								-- (round 1) and off the docked window: a toast that leaves the guide's room for the window's is no fix
								local onWin = {}
								for _, d in ipairs(docks) do
									if air(d, c.Box) < MIN_GAP then
										onWin[#onWin + 1] = fmt("window %s air %.1f", show(d), air(d, c.Box))
									end
								end
								T.check(#onWin == 0, tag .. fmt(": with %d toast(s) raised toast %d keeps %d px off the docked window", i, j, MIN_GAP),
									fmt("toast %s | %s", show(c.Box), table.concat(onWin, "; ")))
								local wholeT, how = c.Label ~= nil and onScreen(c.Box, size[1], size[2]), "no label"
								if c.Label then
									local hT, lines = wrappedH(c.Label)
									local lr = rect(c.Label)
									wholeT = wholeT and hT <= (lr.B - lr.Y) + 0.5 and not tostring(c.Label.Text):find("%.%.%.$")
									how = fmt("'%s': %d line(s), %.1f px in %.1f; card %s", tostring(c.Label.Text), lines, hT, lr.B - lr.Y, show(c.Box))
								end
								T.check(wholeT, tag .. fmt(": with %d toast(s) raised toast %d is whole (on the screen, every line of its text)", i, j), how)
							end
						end
					end
					-- (round 1) where the room holds one toast beside the guide the other waits (NotifyController's WAIT): none is
					-- lost - both toasts are read before the column empties - and the one that comes back keeps off the guide and
					-- the window too, where it rests (a toast sliding in or out moves across its slot: NotifyController's slide,
					-- which this lane does not touch, carries a leaving toast of the left column over the window for a moment).
					-- Drained to an empty column (up to 40 s of mock time), so the next case starts with none
					local seen, late, quiet, judged = {}, {}, 0, 0
					for _ = 1, 80 do
						local g2 = guideNow()
						local shownNow = toasts()
						for _, c in ipairs(shownNow) do
							local text = c.Label and tostring(c.Label.Text) or ""
							seen[text:find("Not enough", 1, true) and "bad" or (text:find("+25", 1, true) and "token" or text)] = true
							local resting = c.Slot == nil or math.abs(c.Obj.AbsolutePosition.X - c.Slot.AbsolutePosition.X) < 1
							judged = judged + (resting and 1 or 0)
							local hit = (resting and g2.Ink and air(g2.Ink, c.Box) < MIN_GAP) and ("the guide " .. show(g2.Ink)) or nil
							for _, d in ipairs(docks) do
								hit = hit or ((resting and air(d, c.Box) < MIN_GAP) and ("the window " .. show(d)) or nil)
							end
							if hit and #late < 3 then
								late[#late + 1] = fmt("'%s' %s on %s", text, show(c.Box), hit)
							end
						end
						quiet = (#shownNow == 0) and (quiet + 1) or 0
						if seen.bad and seen.token and quiet >= 4 then
							break
						end
						KC.advance(0.5)
					end
					T.check(seen.bad == true and seen.token == true, tag .. ": none lost: both toasts were read before the column emptied (the second waited its turn)",
						fmt("'+25 cloud tokens' %s, 'Not enough cloud tokens' %s", tostring(seen.token == true), tostring(seen.bad == true)))
					T.check(judged > 0 and #late == 0, tag .. ": every toast shown after the two were raised (the one that waited included) keeps " .. MIN_GAP .. " px off the guide and the window where it rests",
						fmt("%d resting samples; %s", judged, table.concat(late, "; ")))
					T.check(#toasts() == 0, tag .. ": (teardown) the column is empty before the next case", tostring(#toasts()))
				end)
			end
			-- (round 1) a toast too long for the room beside the guide (the playtest's long Index toast, three lines or more in
			-- the column beside the window) is never sent onto the docked window by the guide: where no room beside the guide
			-- holds it, the column takes its room as with no guide (NotifyController's fallback; the toast may stand over the
			-- guide then: the window comes first). Measured against the same toast beside the same window with the tutorial off
			-- (O1's own place for it): where that keeps off the window, so does the toast beside the guide
			local LONG = "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index."
			local function longToast(tag, size, docks)
				KC.toClient("Notify", LONG, "token", 6)
				KC.advance(1.2)
				local shownToasts = toasts()
				local c = shownToasts[1]
				if not T.check(#shownToasts == 1, tag .. ": (setup) the long toast shows", tostring(#shownToasts)) then
					KC.advance(8)
					return nil
				end
				local on = {}
				for _, d in ipairs(docks) do
					if air(d, c.Box) < MIN_GAP then
						on[#on + 1] = fmt("window %s air %.1f", show(d), air(d, c.Box))
					end
				end
				local wholeT = c.Label ~= nil and onScreen(c.Box, size[1], size[2])
				if c.Label then
					local hT = wrappedH(c.Label)
					local lr = rect(c.Label)
					wholeT = wholeT and hT <= (lr.B - lr.Y) + 0.5 and not tostring(c.Label.Text):find("%.%.%.$")
				end
				T.check(wholeT, tag .. ": the long toast is whole (on the screen, every line of its text)", "card " .. show(c.Box))
				KC.advance(8)
				return { Box = c.Box, OnWindow = table.concat(on, "; ") }
			end
			for _, case in ipairs(cases) do
				local size, win, want = case[1], case[2], case[3]
				if win.Id == "index" or win.Id == "garden" then
					at(size[1], size[2], "hc o2 long toast beside " .. win.Id, function(tag)
						tutorialOff()
						win.Open()
						local plain = longToast(tag .. " (tutorial off)", size, openDocks())
						closeAll()
						KC.advance(1)
						tutorialFolded(win.Step)
						win.Open()
						local docks = openDocks()
						if not T.check(guideNow().Kind == want and #docks >= 1, tag .. ": (setup) the guide (" .. want .. ") shows beside the docked window", guideNow().Kind) then
							return
						end
						local guide = guideNow().Ink
						local withGuide = longToast(tag, size, docks)
						if plain and withGuide then
							T.info(fmt("%s: the long toast %s with the tutorial off%s; %s beside the guide %s%s", tag, show(plain.Box),
								plain.OnWindow ~= "" and (" (on the window there: " .. plain.OnWindow .. ")") or "", show(withGuide.Box), show(guide),
								withGuide.OnWindow ~= "" and (" (on the window: " .. withGuide.OnWindow .. ")") or ""))
							T.check(plain.OnWindow ~= "" or withGuide.OnWindow == "", tag .. ": the guide never sends the long toast onto the docked window (it keeps off it with the tutorial off, so it does beside the guide)",
								fmt("tutorial off %s; beside the guide %s %s", show(plain.Box), show(withGuide.Box), withGuide.OnWindow))
						end
					end)
				end
			end
		end)
		T.check(ok, "hc o2 toast: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_tile_vs_toast")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
