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
--                        Index toast beside the guide keeps off the window wherever it does with the tutorial off.
--                        (Opus stand-in gate 2, round 1) Beside the narrowed strip every toast keeps MIN_GAP of ink off the
--                        menu's drawn tiles and fold tab. (Owner decision 31: the tile steps aside) The Food Machine's own
--                        feed toasts (the ate-berries, level-up and evolve lines) and the long Index toast at 568x320,
--                        640x360, 667x375, 844x390, 736x414, 780x360 and 800x360: one the room above Nimbus' lone tile
--                        holds keeps MIN_GAP off the shown tile (decision 22); while one too tall for that room shows, the
--                        tile is out of sight and the toast stands where it does with the tutorial off, whole and off the
--                        window (568x320: no worse than the tutorial off); the toast gone, the tile is back in its place.
--                        Through a toast's life (expiry, the window closed, the tutorial's next step, a second toast raised
--                        before or after it) the drawn tile never has a toast within MIN_GAP of it, it is out of sight only
--                        while a toast stands over its place, and it never stays hidden once the toast has gone.
--   hc_o2_strip_vs_toast (pitch4 stripfold, owner decision 33 B; moved out of hc_o2_tile_vs_toast by the Opus stand-in
--                        gate's fix round 1, its 600 s scenario deadline) With no window open at 640x360 and 667x375, one toast
--                        and two 0.3 s apart judged on every frame: while a toast card stands over the folded strip's place
--                        the strip shows as the lone tile, no toast on the tile, folded until the last card has left (the
--                        second waits its turn), unfolded K.UNFOLD_HOLD (1.5 s, +- a frame) after, not before; the toasts
--                        rest where they do with the tutorial off; 844x390 unchanged
--   hc_o2_close          (Opus stand-in gate 2, round 1) beside the Pet Index, the Food Machine, the Dungeon and the Ring
--                        window at 640x360, 667x375, 844x390, 780x360 and 800x360, the guide judged on every frame of 1/30 s while the window
--                        opens (30 frames) and closes (75): never off the screen, on a touch key, a menu tile or the shown
--                        vitals; 2.5 s after the close it is as before the window opened
--   hc_o2_toast_frames   (pitch4 Task 5, lane hc-fold) beside the docked Food Machine, every frame: the hand-over (decision
--                        35), the gate's probe line, a fast close / reopen; (fix round 1) the window opened while a toast
--                        that fits shows: the tile aside on at most one frame where no toast meets its place; the Shop, the
--                        Pets window and the Food Machine closed while a toast shows (1280x720 PC, 844x390, 640x360): the
--                        guide out of sight on no frame after the close (the lone tile only while its dock is still listed)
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

	-- (hc-pins T7b, minor 57) 780x360 and 800x360 too (owner decision 21's sizes, where the O1 follow-up moves the toasts)
	local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 }, { 780, 360 }, { 800, 360 } }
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
	-- the menu's tiles and its fold tab (MenuController's MenuColumn: its shown buttons), screen px. (stand-in round 1)
	-- `drawnOnly`: only what draws (a toast is a plain Frame: lying over the fold tab's invisible tap pad, ToggleHit, takes
	-- no tap, so a toast is measured against the drawn tiles and the drawn tab)
	local function menuTiles(drawnOnly)
		local menu = pg():FindFirstChild("NimbusMenu")
		local column = menu and menu:FindFirstChild("MenuColumn", true)
		local out = {}
		for _, d in ipairs(column and column:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 4 and (not drawnOnly or draws(d)) then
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

	-- the five windows, opened as the game opens them; each with the step that sends the player there. (stand-in round 1)
	-- Send: the open alone, no time passed (hc_o2_close samples the frames after it); Open: Send, then Wait s
	local function windows()
		local CC = client("Controllers/CareController")
		local list = {
			{ Id = "index", Name = "the Pet Index", Step = 6, Wait = 2.5, Send = function()
				KC.toClient("OpenPanel", "Index", nil)
			end },
			{ Id = "garden", Name = "the Pet Garden", Step = 11, Wait = 2, Send = function()
				CC.Open("Garden", { Slot = 4 })
			end },
			{ Id = "feed", Name = "the Food Machine", Step = 14, Wait = 2, Send = function()
				CC.Open("Feed", { Slot = 4 })
			end },
			{ Id = "dungeon", Name = "the Dungeon window", Step = 17, Wait = 1.5, Send = function()
				KC.toClient("DungeonState", "Lobby", { Parties = {}, Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 } })
				KC.advance(0.3)
				KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
			end },
			{ Id = "ring", Name = "the Ring window", Step = 20, Wait = 2.5, Send = function()
				KC.toClient("OpenPanel", "Ring", {})
			end },
		}
		for _, win in ipairs(list) do
			win.Open = function()
				win.Send()
				KC.advance(win.Wait)
			end
		end
		return list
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
		-- (hc-pins stand-in fix round 1, minor 57) the lone tile's ink beside each window at 780x360 and 800x360, as built on
		-- hc-pins (screen px X, Y, R, B; read from evidence\pins\so_fx1_t7_probe_uncommitted.log: the same place beside all five)
		local TILE_AT = {
			["780x360 index"] = { 114, 308, 159, 353 }, ["780x360 garden"] = { 114, 308, 159, 353 }, ["780x360 feed"] = { 114, 308, 159, 353 },
			["780x360 dungeon"] = { 114, 308, 159, 353 }, ["780x360 ring"] = { 114, 308, 159, 353 },
			["800x360 index"] = { 114, 308, 159, 353 }, ["800x360 garden"] = { 114, 308, 159, 353 }, ["800x360 feed"] = { 114, 308, 159, 353 },
			["800x360 dungeon"] = { 114, 308, 159, 353 }, ["800x360 ring"] = { 114, 308, 159, 353 },
		}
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
								-- (hc-pins stand-in fix round 1, minor 57) at owner decision 21's sizes the lone tile's place, as built (a
								-- record, 0.5 px): TutorialController's spot search moves a tile it finds on a window or a key to the next
								-- clear spot, so the lines above stay green when the tile is drawn off its spot; this line does not
								local rec = TILE_AT[key]
								if rec then
									local i = now.Ink
									T.check(math.abs(i.X - rec[1]) <= 0.5 and math.abs(i.Y - rec[2]) <= 0.5 and math.abs(i.R - rec[3]) <= 0.5 and math.abs(i.B - rec[4]) <= 0.5,
										tag .. fmt(": (record, as built) beside %s the lone tile's ink stands at %.1f,%.1f..%.1f,%.1f (0.5 px)", win.Name, rec[1], rec[2], rec[3], rec[4]), show(i))
								end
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
				-- (lane hc-toast33) a B+ slim line shows a form of its text (owner decision 39 part 1); StripOf is the whole text
				out[#out + 1] = { Box = ink(d), Label = label, Obj = d, Slot = (d.Parent and d.Parent.Name == "ToastSlot" and d.Parent:IsA("GuiObject")) and d.Parent or nil,
					Whole = d:GetAttribute("StripOf"), Slim = d:GetAttribute("SlimHome") ~= nil, Dock = d:GetAttribute("SlimHome") == "dock",
					Tall = (tonumber(d:GetAttribute("SlimLines")) or 1) >= 2 }
			end
		end
		return out
	end
	-- (lane hc-toast33 fix round 4, owner decision 39; the pitch's room table: "1 line: its shadow ends 3.7 px above the tile (under the
	-- 6 px air, so it steps aside for 1 line too)") the air (px of ink) from which the tile stays: 6 px off a B+ line's drawn shadow, 4 px
	-- past its ink, where it hangs under the menu tiles beside the window (SlimHome "dock"); every other toast MIN_GAP, as before
	local function stays(c)
		return c.Dock and 10 or MIN_GAP
	end
	S.hc_o2_tile_vs_toast = guarded("hc_o2_tile_vs_toast", function()
		local TC = client("Controllers/TutorialController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and KC ~= nil, "hc o2 toast: (setup) TutorialController and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		-- (hc-pins T5, known red R4) the toast column's place follows the HUD's top-right block, which follows the wallet: with
		-- Cash and Gems (three strips, as after client_p2ui_mobile) decision 36's evolve toast stood at 370,68 .. 574,180, with
		-- the Tokens strip alone at 514,154 .. 718,266 (the box evidence\hc-fold\base_reds.txt records; both red). (stand-in
		-- fix round 1) The scenario builds its own start: the wallet every loaded player has. DataService.Load's pushAll ->
		-- pushCurrencies always writes Cash and Gems as numbers (nil -> 0), so a player sees three strips; Cash 0 and Gems 0
		-- are a brand-new profile's. Only a provisional (load-failed) profile shows the Tokens strip alone, so decision 36's
		-- box a player sees is the 370,68 one (evidence\pins\base_reds.txt names both). Put back as found at the end
		local Attr = shared("Config").Attr
		local walletWas = { Cash = lp:GetAttribute(Attr.Cash), Gems = lp:GetAttribute(Attr.Gems) }
		lp:SetAttribute(Attr.Cash, 0)
		lp:SetAttribute(Attr.Gems, 0)
		KC.advance(1.2)
		do
			local hud0 = pg():FindFirstChild("NimbusHud")
			local rows = {}
			for _, d in ipairs(hud0 and hud0:GetDescendants() or {}) do
				if d.Name:match("^Currency_") and d:IsA("GuiObject") and shown(d) then
					rows[#rows + 1] = d.Name
				end
			end
			table.sort(rows)
			T.check(table.concat(rows, ", ") == "Currency_Cash, Currency_Gems, Currency_Tokens",
				"hc o2 toast: (setup) a loaded player's wallet (Cash 0, Gems 0, as DataService.pushCurrencies writes a new profile): the three strips show", table.concat(rows, ", "))
		end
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
			-- (hc-pins T7c, minor 60) off phones too: a 1024x768 touch screen (a tablet), the strip beside the Pet Garden and the
			-- Food Machine with one and two toasts, each 4 px or more off the strip, the menu tiles and the window (clearance only:
			-- where the column starts there is owner question 1 of hc-dock-o2)
			for _, win in ipairs({ list[2], list[3] }) do
				cases[#cases + 1] = { { 1024, 768 }, win, "strip" }
			end
			-- (hc-pins stand-in fix round 1, minor 60's PC half: plan T7c) and one PC window, 900x600 with mouse and keyboard (no
			-- touch), the same cases and lines. The phone world stands in for a PC the way hc_o2_toast_frames' atPC does
			-- (UserInputService's touch off, keyboard and mouse on); an info line in each PC case says so
			for _, win in ipairs({ list[2], list[3] }) do
				cases[#cases + 1] = { { 900, 600 }, win, "strip", true }
			end
			-- a PC at w x h (mouse and keyboard, no touch), in the lobby, every window closed, fn(tag)
			local function atPC(w, h, label, fn)
				local Config = shared("Config")
				local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = false, true, true
				Mock.SetViewport(w, h)
				lp:SetAttribute(Config.Attr.InMatch, false)
				lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
				KC.toClient("MatchState", nil)
				KC.toClient("PartyState", nil)
				closeAll()
				KC.advance(1.2)
				local tag = fmt("%s %dx%d PC", label, w, h)
				T.info(tag .. ": a PC window: UserInputService touch off, keyboard and mouse on (the phone world standing in for a PC, as atPC in hc_o2_toast_frames)")
				local okPC, errPC = pcall(fn, tag)
				T.check(okPC, tag .. ": the check ran", tostring(errPC))
				closeAll()
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
				Mock.SetViewport(old[1], old[2])
				KC.advance(0.6)
			end
			for _, case in ipairs(cases) do
				local size, win, want = case[1], case[2], case[3]
				local what = (want == "strip") and "the strip" or "the tile"
				local runner = case[4] and atPC or at
				runner(size[1], size[2], "hc o2 toast beside " .. win.Id, function(tag)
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
						local top = shownToasts[1]
						if want == "tile" and top and top.Dock and air(now.Ink, top.Box) < stays(top) then
							T.check(tile.Kind == "hidden", tag .. fmt(": (decision 39) with %d toast(s) raised the line's shadow ends under 6 px over the tile, so the tile steps aside", i),
								fmt("%s, line %s, the tile's place %s, air %.1f", tile.Kind, show(top.Box), show(now.Ink), air(now.Ink, top.Box)))
						else
							T.check(tile.Kind == want and onScreen(tile.Ink, size[1], size[2]), tag .. fmt(": with %d toast(s) raised %s shows whole on the screen", i, what), tile.Kind .. " " .. show(tile.Ink))
						end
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
								-- (stand-in round 1, gate 2 minors 2 / 6) beside the narrowed strip the column stands under it, left of the
								-- centre band: every toast of it (the lower one too) keeps MIN_GAP of ink off the menu's drawn tiles and its
								-- fold tab (the lower toast stood 3.4 px from the tab at 844x390)
								if want == "strip" then
									local near = {}
									for _, t in ipairs(menuTiles(true)) do
										if air(t.Box, c.Box) < MIN_GAP then
											near[#near + 1] = fmt("the menu's %s %s air %.1f", t.Name, show(t.Box), air(t.Box, c.Box))
										end
									end
									T.check(#near == 0, tag .. fmt(": with %d toast(s) raised toast %d keeps %d px of ink off the menu's drawn tiles and fold tab", i, j, MIN_GAP),
										fmt("toast %s | %s", show(c.Box), table.concat(near, "; ")))
								end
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
					KC.advance(0.3)
					local back = guideNow()
					T.check(back.Kind == want and (want ~= "tile" or air(back.Ink, now.Ink) < 0), tag .. ": the toasts gone, " .. what .. " shows in its place", back.Kind .. " " .. show(back.Ink))
				end)
			end
			-- (owner decision 31) the rule's sizes: the four, then 736x414, 780x360 and 800x360
			local RULE_SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 }, { 736, 414 }, { 780, 360 }, { 800, 360 } }
			local function sameBox(a, b)
				return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= 0.5 and math.abs(a.Y - b.Y) <= 0.5 and math.abs(a.R - b.R) <= 0.5
					and math.abs(a.B - b.B) <= 0.5
			end
			-- (owner decision 31: the tile steps aside) the guide while a toast `box` shows beside the lone tile, whose place
			-- (its ink before the toast) is `place`: the tile shows and the toast keeps MIN_GAP off it (a toast the room above the
			-- tile holds), or the tile is out of sight while the toast stands over its place, where it stands with the tutorial off
			-- (`same`); then, the toast gone, the tile back in its place (`after`, read 0.2 s after its card has left)
			-- (lane hc-toast33 fix round 4) gap: `stays` of the toast
			local function tileRule(t, what, box, gNow, place, same, after, gap)
				gap = gap or MIN_GAP
				if gNow.Kind == "tile" then
					local a = gNow.Ink and air(gNow.Ink, box) or -math.huge
					T.check(a >= gap, t .. ": (owner decision 31) the tile shows, so " .. what .. " keeps " .. gap .. " px off it (one too tall for the room above the tile has the tile step aside)",
						fmt("toast %s, the tile %s, air %.1f", show(box), show(gNow.Ink), a))
				else
					T.check(gNow.Kind == "hidden" and air(place, box) < gap and same, t .. ": (owner decision 31) the tile steps aside only for a toast over its place: out of sight while "
						.. what .. " stands where it does with the tutorial off", fmt("the guide %s, toast %s over the tile's place %s by %.1f, as with the tutorial off %s",
						gNow.Kind, show(box), show(place), -air(place, box), tostring(same)))
				end
				T.check(after ~= nil and after.Kind == "tile" and sameBox(after.Ink, place), t .. ": (owner decision 31) the toast gone, the tile is back in its place",
					after and fmt("%s %s (was %s)", after.Kind, show(after.Ink), show(place)) or "nil")
			end
			-- (round 1) a toast too long for the room beside the guide (the playtest's long Index toast, three lines or more in
			-- the column beside the window) is never sent onto the docked window by the guide: where no room beside the guide
			-- holds it, the column takes its room as with no guide (NotifyController's fallback). Measured against the same
			-- toast beside the same window with the tutorial off (O1's own place for it): where that keeps off the window, so
			-- does the toast beside the guide. (Owner decision 31) beside the lone tile, at the rule's sizes: the tile steps
			-- aside while it shows (tileRule)
			local LONG = "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index."
			local function longToast(tag, size, docks)
				KC.toClient("Notify", LONG, "token", 6)
				KC.advance(1.2)
				local shownToasts = toasts()
				local c = shownToasts[1]
				local gNow = guideNow()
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
				-- (owner decision 31) its card gone (read every 0.1 s), the guide 0.2 s later
				for _ = 1, 100 do
					if #toasts() == 0 then
						break
					end
					KC.advance(0.1)
				end
				KC.advance(0.2)
				local after = guideNow()
				KC.advance(1)
				return { Box = c.Box, OnWindow = table.concat(on, "; "), Guide = gNow, After = after, Gap = stays(c) }
			end
			-- the long toast beside the lone tile at the rule's sizes (the Pet Index), and beside the narrowed strip (the Pet
			-- Garden at 844x390)
			local longCases = {}
			for _, size in ipairs(RULE_SIZES) do
				longCases[#longCases + 1] = { size, list[1], "tile" }
			end
			longCases[#longCases + 1] = { { 844, 390 }, list[2], "strip" }
			for _, case in ipairs(longCases) do
				local size, win, want = case[1], case[2], case[3]
				do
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
							if want == "tile" then
								T.info(fmt("%s: the guide while the long toast shows: %s %s", tag, withGuide.Guide.Kind, show(withGuide.Guide.Ink)))
								tileRule(tag, "the long toast", withGuide.Box, withGuide.Guide, guide, sameBox(withGuide.Box, plain.Box), withGuide.After, withGuide.Gap)
							end
						end
					end)
				end
			end
			-- (stand-in round 1, gate 2 major 1) the Food Machine's own feed toasts, through NotifyController's Notify path:
			-- PetCareService sends ONE toast per feed (the ate-berries line, else the level-up line; the evolve one, with "(max)",
			-- the longest), and the tutorial's step 14 'Snack Time!' completes on that feed, beside the docked Food Machine. Owner
			-- decision 31 (the tile steps aside), at the rule's sizes: a toast the room above the lone tile holds keeps MIN_GAP off
			-- the shown tile; while one that room cannot hold shows (beside the tile at 568x320, 640x360 and 667x375 every one of
			-- these: 96 - 140 px of ink in 58 - 85 px of room), the tile is out of sight and the toast is placed as with no guide,
			-- its box the same as with the tutorial off; the toast gone, the tile is back in its place (tileRule). At the gate sizes
			-- the toast is whole and keeps MIN_GAP off the window (at 568x320, not a gate size - owner decision 25 - the guide makes
			-- it no worse than the tutorial off does: O1's own place there runs off the screen or onto the window for the two
			-- longest). Beside the narrowed strip at 844x390 every feed toast keeps off the strip, and MIN_GAP of ink off the
			-- menu's drawn tiles and fold tab
			local FEED = {
				"Biscuit Bear ate 2130 berries: +320 XP (620/1065 to Lv 13)",
				"Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30",
				"Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98",
				"Pebble Pup reached Lv 20 (max): Ready to evolve! Power 312, Health 1.2K, Speed 98",
			}
			local function drained()
				for _ = 1, 40 do
					if #toasts() == 0 then
						return true
					end
					KC.advance(0.5)
				end
				return #toasts() == 0
			end
			-- one feed toast raised: its ink box, whole?, the window it lies on ("" when none), the drawn menu tiles within
			-- MIN_GAP of its ink ("" when none)
			local function feedToast(tag, text, size, docks)
				KC.toClient("Notify", text, "good", 5)
				KC.advance(1.2)
				local list = toasts()
				local c = list[1]
				local gNow = guideNow() -- (owner decision 31) the guide while the toast shows
				if not T.check(#list == 1 and c.Label ~= nil, tag .. ": (setup) the feed toast shows, alone", tostring(#list)) then
					drained()
					return nil
				end
				local hT = wrappedH(c.Label)
				local lr = rect(c.Label)
				local on, near = {}, {}
				for _, d in ipairs(docks) do
					if air(d, c.Box) < MIN_GAP then
						on[#on + 1] = fmt("window %s air %.1f", show(d), air(d, c.Box))
					end
				end
				for _, t in ipairs(menuTiles(true)) do
					if air(t.Box, c.Box) < MIN_GAP then
						near[#near + 1] = fmt("the menu's %s %s air %.1f", t.Name, show(t.Box), air(t.Box, c.Box))
					end
				end
				local out = { Box = c.Box, OnWindow = table.concat(on, "; "), NearTiles = table.concat(near, "; "), Guide = gNow, Gap = stays(c),
					Whole = onScreen(c.Box, size[1], size[2]) and hT <= (lr.B - lr.Y) + 0.5 and not tostring(c.Label.Text):find("%.%.%.$") }
				-- (owner decision 31) its card gone (read every 0.1 s), the guide 0.2 s later
				local gone = false
				for _ = 1, 100 do
					gone = #toasts() == 0
					if gone then
						break
					end
					KC.advance(0.1)
				end
				KC.advance(0.2)
				out.After = guideNow()
				T.check(gone and drained(), tag .. ": (teardown) the feed toast goes before the next", tostring(#toasts()))
				return out
			end
			local feedWin = list[3]
			-- (pitch4, owner decision 36; lane hc-fold, red on the lane after Task 4) at 736x414 the Food Machine's two evolve
			-- toasts stood on the docked window's top-right corner (514..718 x 154..266): they stand in O1's column under the
			-- menu tiles, whole and off the window, with the tutorial off and beside the guide. -> under?, how
			local function underTiles(box)
				local bottom, right = nil, nil
				for _, tile in ipairs(menuTiles(true)) do
					bottom = math.max(bottom or -math.huge, tile.Box.B)
					right = math.max(right or -math.huge, tile.Box.R)
				end
				return bottom ~= nil and box.Y >= bottom - 0.5 and box.X < right, fmt("the menu tiles down to y %.1f, right to x %.1f", bottom or -1, right or -1)
			end
			for _, size in ipairs(RULE_SIZES) do
				local want = STRIP_CASES[fmt("%dx%d feed", size[1], size[2])] and "strip" or "tile"
				at(size[1], size[2], "hc o2 feed toasts beside feed", function(tag)
					tutorialOff()
					feedWin.Open()
					local plain = {}
					for n, text in ipairs(FEED) do
						plain[n] = feedToast(tag .. fmt(" feed toast %d (tutorial off)", n), text, size, openDocks())
					end
					closeAll()
					KC.advance(1)
					tutorialFolded(feedWin.Step)
					feedWin.Open()
					local docks = openDocks()
					local g = guideNow()
					if not T.check(g.Kind == want and #docks >= 1, tag .. ": (setup) the guide (" .. want .. ") shows beside the docked Food Machine", g.Kind) then
						return
					end
					for n, text in ipairs(FEED) do
						local t = tag .. fmt(" feed toast %d", n)
						local c = feedToast(t, text, size, docks)
						if c and plain[n] then
							local a = air(g.Ink, c.Box)
							local same = math.abs(c.Box.X - plain[n].Box.X) <= 0.5 and math.abs(c.Box.Y - plain[n].Box.Y) <= 0.5
								and math.abs(c.Box.R - plain[n].Box.R) <= 0.5 and math.abs(c.Box.B - plain[n].Box.B) <= 0.5
							T.info(fmt("%s: '%s' %s (%.0f px tall) beside the %s %s: air %.1f%s; %s with the tutorial off; the guide while it shows: %s", t, text:sub(1, 24), show(c.Box), c.Box.B - c.Box.Y,
								want, show(g.Ink), a, a < 0 and fmt(" (over the %s's place by %.1f px)", want, -a) or "", show(plain[n].Box), c.Guide.Kind))
							if size[1] == 568 or size[1] == 736 then
								-- (owner decision 31's 736x414 is not one of O1's sizes: where a toast stands there with the tutorial off
								-- is O1's rule, untouched here; the guide may make it no worse)
								T.check((c.Whole or not plain[n].Whole) and (c.OnWindow == "" or plain[n].OnWindow ~= ""),
									t .. (size[1] == 568 and ": (568x320, not a gate size: owner decision 25)" or ": (736x414, not an O1 size)")
									.. " the guide makes the feed toast no less whole and puts it on the window no more than the tutorial off does",
									fmt("%s %s | tutorial off %s %s", show(c.Box), c.OnWindow, show(plain[n].Box), plain[n].OnWindow))
							else
								T.check(c.Whole and c.OnWindow == "", t .. ": the feed toast is whole (on the screen, every line of its text) and keeps " .. MIN_GAP .. " px off the docked window",
									fmt("%s | %s", show(c.Box), c.OnWindow))
							end
							if size[1] == 736 and n >= 3 then
								for _, rec in ipairs({ { "", c }, { " (tutorial off)", plain[n] } }) do
									local under, how = underTiles(rec[2].Box)
									T.check(rec[2].Whole and rec[2].OnWindow == "" and under, t .. rec[1] .. ": (owner decision 36) the evolve toast stands under the menu tiles (O1's column), whole and "
										.. MIN_GAP .. " px off the docked window, not on its corner", fmt("%s whole %s | %s | %s", show(rec[2].Box), tostring(rec[2].Whole), rec[2].OnWindow, how))
								end
							end
							if want == "tile" then
								tileRule(t, "the feed toast", c.Box, c.Guide, g.Ink, same, c.After, c.Gap)
							else
								T.check(a >= MIN_GAP, t .. ": the feed toast keeps " .. MIN_GAP .. " px off the strip",
									fmt("'%s' %s; the strip %s, air %.1f", text, show(c.Box), show(g.Ink), a))
							end
							if want == "strip" then
								T.check(c.NearTiles == "", t .. ": the feed toast keeps " .. MIN_GAP .. " px of ink off the menu's drawn tiles and fold tab", show(c.Box) .. " | " .. c.NearTiles)
							end
						end
					end
				end)
			end
			-- (owner decision 31) the tile never stays hidden after the toast leaves. Beside the docked Food Machine (step 14) at
			-- 640x360 and 780x360 with the tallest feed toast (the evolve "(max)" line), read every 0.1 s until the column has been
			-- empty for 1 s:
			--   expiry       the toast shows its time and goes;
			--   step         the tutorial moves on to step 15 while it shows (the feed completes 'Snack Time!');
			--   tall, short  a short toast raised 0.3 s after it (the newest shows, the other waits its turn);
			--   short, tall  the short one first, the tall one 0.3 s after;
			-- in each the drawn tile never has a toast, sliding or at rest, within MIN_GAP of its ink; it is out of sight only
			-- while a toast stands over its place (GRACE s either side: the slide in and out, the column's half-second follow);
			-- none is lost; the column empty, the tile is back in its place.
			--   close        the Food Machine closes while the toast shows: the guide is back within 1.5 s (the tutorial's
			--                DOCK_WAIT of 1 s for the closing window's dock, and its relayout) and stays while the toast goes
			local TALL, SHORT = FEED[4], "+25 cloud tokens"
			local GRACE = 0.7
			local function watchTile(maxS)
				local out, t, empty = {}, 0, 0
				while t <= maxS + 1e-6 do
					local g2 = guideNow()
					local s = { T = t, Kind = g2.Kind, Ink = g2.Ink, Cards = toasts() }
					for _, c in ipairs(s.Cards) do
						-- (pitch4 Task 5) where its slot rests, read now (judgeTile's over measure)
						local dx = c.Slot and (c.Obj.AbsolutePosition.X - c.Slot.AbsolutePosition.X) or 0
						c.Rest = { X = c.Box.X - dx, Y = c.Box.Y, R = c.Box.R - dx, B = c.Box.B }
					end
					out[#out + 1] = s
					empty = (#s.Cards == 0) and (empty + 1) or 0
					if empty > 10 then
						break
					end
					KC.advance(0.1)
					t = t + 0.1
				end
				return out
			end
			local function judgeTile(tag, samples, place, texts, closedAt)
				local hit, stray, seen = {}, {}, {}
				for _, s in ipairs(samples) do
					s.Over = false
					for _, c in ipairs(s.Cards) do
						local text = c.Label and tostring(c.Label.Text) or ""
						for _, want in ipairs(texts) do
							seen[want] = seen[want] or text:find(want:sub(1, 20), 1, true) ~= nil or tostring(c.Whole or ""):find(want:sub(1, 20), 1, true) ~= nil
						end
						-- (pitch4 Task 5, lane hc-fold: the gate31s probe's measure) over the place where the card is or where its slot
						-- rests: a card sliding in, as R.toastYield reads it (the tile steps aside as the toast is placed there). The mock
						-- ends a slide in one jump, and since owner decision 35 a tall toast a short one pushes out before its slide ended
						-- (tall, short) goes at once, never drawn at rest: its slot over the place is what the tile stepped aside for
						s.Over = s.Over or air(place, c.Box) < MIN_GAP or air(place, c.Rest or c.Box) < MIN_GAP
						if s.Kind == "tile" and s.Ink and air(s.Ink, c.Box) < MIN_GAP and #hit < 3 then
							hit[#hit + 1] = fmt("t %.1f '%s' %s on the tile %s (%.1f)", s.T, text:sub(1, 24), show(c.Box), show(s.Ink), air(s.Ink, c.Box))
						end
					end
				end
				local lost = {}
				for _, want in ipairs(texts) do
					if not seen[want] then
						lost[#lost + 1] = "'" .. want:sub(1, 24) .. "'"
					end
				end
				T.check(#lost == 0, tag .. ": none lost: every toast raised was read before the column emptied", table.concat(lost, ", "))
				local last = samples[#samples]
				if closedAt then
					-- the window closed at `closedAt`: the guide out of sight at most until 1.5 s after (the tutorial's DOCK_WAIT
					-- hides the lone tile while the closing window is still listed as docked: hc_o2_close), then shown to the end
					local lastHidden = nil
					for _, s in ipairs(samples) do
						if s.T >= closedAt - 1e-6 and s.Kind == "hidden" then
							lastHidden = s.T
						end
					end
					T.check((lastHidden == nil or lastHidden - closedAt < 1.5 - 1e-6) and last.Kind ~= "hidden", tag .. ": (owner decision 31) the window closed while the toast showed: the guide is back within 1.5 s and stays",
						fmt("last out of sight at %s (closed at %.1f); at the end %s, %d toast(s)", lastHidden and fmt("%.1f", lastHidden) or "never", closedAt, last.Kind, #last.Cards))
					return
				end
				T.check(#hit == 0, tag .. ": (owner decision 31) the drawn tile never has a toast (sliding or at rest) within " .. MIN_GAP .. " px of its ink", table.concat(hit, "; "))
				for _, s in ipairs(samples) do
					if s.Kind == "hidden" then
						local near = false
						for _, o in ipairs(samples) do
							near = near or (o.Over and math.abs(o.T - s.T) <= GRACE + 1e-6)
						end
						if not near and #stray < 3 then
							stray[#stray + 1] = fmt("t %.1f", s.T)
						end
					end
				end
				T.check(#stray == 0, tag .. ": (owner decision 31) the tile is out of sight only while a toast stands over its place (" .. GRACE .. " s either side)",
					fmt("hidden with no toast over its place at %s", table.concat(stray, ", ")))
				T.check(last.Kind == "tile" and sameBox(last.Ink, place) and #last.Cards == 0, tag .. ": (owner decision 31) the column empty, the tile is back in its place (it never stays hidden)",
					fmt("%s %s at t %.1f (was %s), %d toast(s)", last.Kind, show(last.Ink), last.T, show(place), #last.Cards))
				local hidden, from = 0, nil
				for _, s in ipairs(samples) do
					if s.Kind == "hidden" then
						hidden = hidden + 1
						from = from or s.T
					end
				end
				T.info(fmt("%s: %d samples, the tile out of sight in %d (from t %s)", tag, #samples, hidden, from and fmt("%.1f", from) or "-"))
			end
			for _, size in ipairs({ { 640, 360 }, { 780, 360 } }) do
				for _, case in ipairs({ "expiry", "step", "tall, short", "short, tall", "close" }) do
					at(size[1], size[2], "hc o2 tile life (" .. case .. ")", function(tag)
						tutorialFolded(feedWin.Step)
						feedWin.Open()
						local g = guideNow()
						if not T.check(g.Kind == "tile" and #openDocks() >= 1, tag .. ": (setup) the lone tile shows beside the docked Food Machine", g.Kind) then
							return
						end
						local texts = { TALL }
						if case == "short, tall" then
							KC.toClient("Notify", SHORT, "token", 5)
							KC.advance(0.3)
						end
						KC.toClient("Notify", TALL, "good", 5)
						local samples
						if case == "step" then
							local head = watchTile(0.6)
							KC.toClient("TutorialState", tutorialPayload(feedWin.Step + 1))
							samples = watchTile(30)
							for i, s in ipairs(head) do
								table.insert(samples, i, s)
							end
							for i, s in ipairs(samples) do
								s.T = (i - 1) * 0.1
							end
						elseif case == "close" then
							local head = watchTile(1.2)
							local CC = client("Controllers/CareController")
							pcall(CC.Close)
							samples = watchTile(30)
							for i, s in ipairs(head) do
								table.insert(samples, i, s)
							end
							for i, s in ipairs(samples) do
								s.T = (i - 1) * 0.1
							end
							judgeTile(tag, samples, g.Ink, texts, head[#head].T + 0.1)
							return
						else
							if case == "tall, short" then
								local head = watchTile(0.3)
								KC.toClient("Notify", SHORT, "token", 5)
								samples = watchTile(40)
								for i, s in ipairs(head) do
									table.insert(samples, i, s)
								end
								for i, s in ipairs(samples) do
									s.T = (i - 1) * 0.1
								end
							else
								samples = watchTile(40)
							end
						end
						if case == "tall, short" or case == "short, tall" then
							texts[#texts + 1] = SHORT
						end
						judgeTile(tag, samples, g.Ink, texts)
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
		lp:SetAttribute(Attr.Cash, walletWas.Cash) -- (hc-pins T5) the wallet put back as found
		lp:SetAttribute(Attr.Gems, walletWas.Gems)
		KC.advance(1.2)
		KC.flushErrors("hc_o2_tile_vs_toast")
	end)

	-- (pitch4 hc-fold, the Opus stand-in gate's fix round 1, owner decision 19: hc_o2_tile_vs_toast ran 817.9 s against the
	-- 600 s scenario deadline on a loaded machine, its Task 4 cases read every frame) Task 4's no-window cases, moved out of
	-- hc_o2_tile_vs_toast unchanged, under their own name
	S.hc_o2_strip_vs_toast = guarded("hc_o2_strip_vs_toast", function()
		local TC = client("Controllers/TutorialController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and KC ~= nil, "hc o2 strip vs toast: (setup) TutorialController and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			local function sameBox(a, b)
				return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= 0.5 and math.abs(a.Y - b.Y) <= 0.5 and math.abs(a.R - b.R) <= 0.5
					and math.abs(a.B - b.B) <= 0.5
			end
			-- (pitch4 stripfold, owner decision 33 pick B; lane hc-fold, red on the lane after Task 3: evidence\hc-fold\t4_red_*.log)
			-- with no window open a toast keeps its usual place and the folded strip folds to Nimbus' lone tile while a toast card
			-- stands over the strip's place; one toast, then two raised 0.3 s apart (B: "two toasts work as today": the same
			-- cards on the same frames as with the tutorial off), judged on every frame of 1/30 s: while any toast card comes within MIN_GAP of the strip's place the guide shows as
			-- the lone tile, and no toast comes within MIN_GAP of the tile; from the fold until the last card has left the
			-- place it stays folded (between the two toasts too); it unfolds K.UNFOLD_HOLD (1.5 s, +- one frame) after the last
			-- card leaves the place, not before, to the strip's own place and size; each toast rests where it does with the
			-- tutorial off (the same toasts raised the same way). At 844x390 no toast meets the strip: nothing changes (the strip as before on every frame, the toast
			-- where it rests with the tutorial off)
			local FOLD_STEP, HOLD, FRAME = 14, 1.5, 1 / 30
			local ONE, TWO = "+25 cloud tokens", "Not enough cloud tokens"
			local function textOf(c)
				return c.Label and tostring(c.Label.Text) or ""
			end
			-- the shown toast's card reading `text`, resting at its slot -> its ink, nil when none rests
			local function restingBox(text)
				for _, c in ipairs(toasts()) do
					if textOf(c):find(text, 1, true) and (c.Slot == nil or math.abs(c.Obj.AbsolutePosition.X - c.Slot.AbsolutePosition.X) < 1) then
						return c.Box
					end
				end
				return nil
			end
			-- (hc-pins T7a, minor 15) 780x360 and 800x360 too: the strip folds for a toast there as well (under 844)
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 }, { 780, 360 }, { 800, 360 } }) do
				local folds = size[1] < 844
				for _, two in ipairs({ false, true }) do
					at(size[1], size[2], "hc o2 strip vs toast, no window" .. (two and ", two toasts 0.3 s apart" or ", one toast"), function(tag)
						-- the toasts raised (ONE, then TWO 0.3 s later where `two`), every frame of 1/30 s read against `place` (the
						-- strip's ink, nil with the tutorial off) until both are read, the column empty for 2 s (a toast sent to wait
						-- comes back 0.3 s after the column has room) and the hold long over ->
						-- the samples, the texts read, each toast's first resting ink, the last frame a card met the place
						local function run(place)
							KC.toClient("Notify", ONE, "token", 3)
							local samples, t, raised = {}, 0, { [ONE] = true }
							local seen, rest, lastMeet, quiet = {}, {}, nil, 0
							for _ = 1, math.floor(14 / FRAME) do
								KC.advance(FRAME)
								t = t + FRAME
								if two and not raised[TWO] and t >= 0.3 - 1e-6 then
									KC.toClient("Notify", TWO, "bad", 3)
									raised[TWO] = true
								end
								local now = guideNow()
								local s = { T = t, Kind = now.Kind, Ink = now.Ink, Meet = nil, OnTile = nil, Cards = {} }
								for _, c in ipairs(toasts()) do
									local text = textOf(c)
									s.Cards[#s.Cards + 1] = text
									for _, want in ipairs({ ONE, TWO }) do
										if text:find(want, 1, true) then
											seen[want] = true
											rest[want] = rest[want] or restingBox(want)
										end
									end
									if place and air(place, c.Box) < MIN_GAP then
										s.Meet = s.Meet or fmt("'%s' %s air %.1f", text, show(c.Box), air(place, c.Box))
									end
									if place and now.Kind == "tile" and now.Ink and air(now.Ink, c.Box) < MIN_GAP then
										s.OnTile = s.OnTile or fmt("'%s' %s on the tile %s, air %.1f", text, show(c.Box), show(now.Ink), air(now.Ink, c.Box))
									end
								end
								samples[#samples + 1] = s
								if s.Meet then
									lastMeet = t
								end
								quiet = (#s.Cards == 0) and (quiet + FRAME) or 0
								if seen[ONE] and (not two or seen[TWO]) and quiet >= 2 - 1e-6 and t > (lastMeet or 0) + HOLD + 1 then
									break
								end
							end
							return samples, seen, rest, lastMeet
						end
						tutorialOff()
						local offSamples, _, offBox = run(nil)
						tutorialFolded(FOLD_STEP)
						local g = guideNow()
						if not T.check(g.Kind == "strip" and g.Ink ~= nil and #openDocks() == 0 and #toasts() == 0, tag .. ": (setup) the folded strip shows with no window open and no toast", g.Kind .. " " .. show(g.Ink)) then
							return
						end
						local place = g.Ink
						local samples, seen, rest, lastMeet = run(place)
						local firstTile, tBack = nil, nil
						for _, s in ipairs(samples) do
							if s.Kind == "tile" then
								firstTile = firstTile or s.T
							elseif s.Kind == "strip" and lastMeet and s.T > lastMeet + 1e-6 and not tBack then
								tBack = s.T
							end
						end
						local last = samples[#samples]
						T.info(fmt("%s: the strip's place %s; %d frames, a toast on the place in the last at t %s, the tile first at t %s, the strip back at t %s; resting %s / %s, tutorial off %s / %s",
							tag, show(place), #samples, lastMeet and fmt("%.3f", lastMeet) or "-", firstTile and fmt("%.3f", firstTile) or "-", tBack and fmt("%.3f", tBack) or "-",
							show(rest[ONE]), show(rest[TWO]), show(offBox[ONE]), show(offBox[TWO])))
						T.check(seen[ONE] == true and (not two or seen[TWO] == true), tag .. ": none lost: every toast raised was read",
							fmt("'%s' %s, '%s' %s", ONE, tostring(seen[ONE] == true), TWO, tostring(seen[TWO] == true)))
						-- the toast keeps its usual place (option B: nothing moves into the play view; at 844x390 the rects equal today's),
						-- and the toasts work as today (B: "two toasts work as today: one shows, the second waits" where the room holds
						-- one): the same cards on the same frames as with the tutorial off
						local differ, nDiffer = {}, 0
						for i = 1, math.max(#samples, #offSamples) do
							local a, b = samples[i] and table.concat(samples[i].Cards, " | ") or "", offSamples[i] and table.concat(offSamples[i].Cards, " | ") or ""
							if a ~= b then
								nDiffer = nDiffer + 1
								if #differ < 3 then
									differ[#differ + 1] = fmt("frame %d: '%s', tutorial off '%s'", i, a, b)
								end
							end
						end
						local most = 0
						for _, s in ipairs(offSamples) do
							most = math.max(most, #s.Cards)
						end
						T.info(fmt("%s: with the tutorial off at most %d toast card(s) show at once", tag, most))
						-- the cards' timeline, each run (the frames where the shown cards change)
						for _, run2 in ipairs({ { "tutorial off", offSamples }, { "the strip up", samples } }) do
							local line, prev = {}, nil
							for _, s in ipairs(run2[2]) do
								local k = table.concat(s.Cards, " | ") .. " / " .. s.Kind
								if k ~= prev then
									line[#line + 1] = fmt("t %.2f [%s]", s.T, k)
									prev = k
								end
							end
							T.info(fmt("%s: %s: %s", tag, run2[1], table.concat(line, ", ")))
						end
						T.check(nDiffer == 0, tag .. ": the toasts show as with the tutorial off (the same cards on the same frames)", fmt("%d frame(s): %s", nDiffer, table.concat(differ, "; ")))
						for _, text in ipairs(two and { ONE, TWO } or { ONE }) do
							T.check(sameBox(rest[text], offBox[text]), tag .. fmt(": '%s' rests where it does with the tutorial off", text),
								fmt("%s, tutorial off %s", show(rest[text]), show(offBox[text])))
						end
						if not folds then
							local moved, met = {}, {}
							for _, s in ipairs(samples) do
								if not (s.Kind == "strip" and sameBox(s.Ink, place)) and #moved < 3 then
									moved[#moved + 1] = fmt("t %.3f %s %s", s.T, s.Kind, show(s.Ink))
								end
								if s.Meet and #met < 3 then
									met[#met + 1] = fmt("t %.3f %s", s.T, s.Meet)
								end
							end
							T.check(#met == 0, tag .. ": no toast comes within " .. MIN_GAP .. " px of the strip (the corner under the coins holds it)", table.concat(met, "; "))
							T.check(#moved == 0, tag .. ": nothing changes: the strip shows in its place on every frame of the toasts' life", table.concat(moved, "; "))
							return
						end
						if not T.check(lastMeet ~= nil, tag .. ": (setup) a toast card stood over the strip's place (the room left of the coins)", show(place)) then
							return
						end
						local notTile, onTile, unfolded = {}, {}, {}
						local nNot, nOn = 0, 0
						for _, s in ipairs(samples) do
							if s.Meet and s.Kind ~= "tile" then
								nNot = nNot + 1
								if #notTile < 3 then
									notTile[#notTile + 1] = fmt("t %.3f %s, %s", s.T, s.Kind, s.Meet)
								end
							end
							if s.OnTile then
								nOn = nOn + 1
								if #onTile < 3 then
									onTile[#onTile + 1] = fmt("t %.3f %s", s.T, s.OnTile)
								end
							end
							if firstTile and s.T >= firstTile and s.T < (tBack or math.huge) - 1e-6 and s.Kind ~= "tile" and #unfolded < 3 then
								unfolded[#unfolded + 1] = fmt("t %.3f %s", s.T, s.Kind)
							end
						end
						T.check(nNot == 0, tag .. ": on every frame a toast card comes within " .. MIN_GAP .. " px of the strip's place the guide shows as Nimbus' lone tile",
							fmt("%d frame(s): %s", nNot, table.concat(notTile, "; ")))
						T.check(nOn == 0, tag .. ": no toast comes within " .. MIN_GAP .. " px of the shown tile", fmt("%d frame(s): %s", nOn, table.concat(onTile, "; ")))
						T.check(firstTile ~= nil and #unfolded == 0, tag .. ": folded from the fold until it unfolds (past the last card's leaving" .. (two and ", between the two toasts too)" or ")"),
							table.concat(unfolded, "; "))
						-- the last card leaves the place on the frame after the last one it met it on
						local leave = lastMeet + FRAME
						T.check(tBack ~= nil and math.abs(tBack - (leave + HOLD)) <= FRAME + 1e-6,
							tag .. fmt(": the strip unfolds %.1f s (+- one frame) after the last card leaves its place, not before", HOLD),
							fmt("the last card left at t %.3f, the strip back at t %s (want %.3f)", leave, tBack and fmt("%.3f", tBack) or "never", leave + HOLD))
						T.check(last.Kind == "strip" and sameBox(last.Ink, place), tag .. ": the strip back whole in its place and size",
							fmt("%s %s, before %s", last.Kind, show(last.Ink), show(place)))
					end)
				end
			end
		end)
		T.check(ok, "hc o2 strip vs toast: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_strip_vs_toast")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o2_close (Opus stand-in gate 2, major: the window closes beside the lone tile)
	------------------------------------------------------------------------------------------------------------------
	-- the guide's ink, one frame: off the screen, within MIN_GAP of a touch key (RUN, DASH, the thumbstick ring), a menu
	-- tile (its tap pad too) or the shown vitals -> the hits
	local function guideHits(g, w, h)
		local hits = {}
		if not onScreen(g.Ink, w, h) then
			hits[#hits + 1] = "off the screen"
		end
		for _, key in ipairs(touchKeys(h)) do
			if air(g.Ink, key.Box) < MIN_GAP then
				hits[#hits + 1] = fmt("%s %.1f", key.Name, air(g.Ink, key.Box))
			end
		end
		for _, t in ipairs(menuTiles()) do
			if air(g.Ink, t.Box) < MIN_GAP then
				hits[#hits + 1] = fmt("the menu's %s %.1f", t.Name, air(g.Ink, t.Box))
			end
		end
		local v = vitals()
		if v and air(g.Ink, v) < MIN_GAP then
			hits[#hits + 1] = fmt("the vitals %.1f", air(g.Ink, v))
		end
		return hits
	end
	-- `n` frames of 1/30 s, the guide judged on each: -> the frames with a hit, the first few of them (each change of the
	-- guide's form or place is logged)
	local function frames(tag, w, h, n)
		local last, bad, count = nil, {}, 0
		for f = 1, n do
			KC.advance(1 / 30)
			local g = guideNow()
			local key = g.Kind .. " " .. show(g.Ink)
			if key ~= last then
				T.info(fmt("%s: frame %d (%.2f s) the guide %s", tag, f, f / 30, key))
				last = key
			end
			if g.Ink then
				local hits = guideHits(g, w, h)
				if #hits > 0 then
					count = count + 1
					if #bad < 6 then
						bad[#bad + 1] = fmt("frame %d %s %s: %s", f, g.Kind, show(g.Ink), table.concat(hits, ", "))
					end
				end
			end
		end
		return count, bad
	end
	-- the windows' Close, with no time passed (closeAll waits 0.6 s)
	local function closeNow()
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
	end
	-- Beside the Pet Index, the Food Machine, the Dungeon and the Ring window at 640x360, 667x375, 844x390, 780x360 and
	-- 800x360 (the last two: hc-pins stand-in fix round 1): the window
	-- opens (its first 30 frames) and closes (75 frames, 2.5 s), the guide judged on every frame of 1/30 s: never drawn off
	-- the screen, on a touch key, a menu tile or the vitals (the lone tile lay on the vitals card while the closing window
	-- was still listed as docked, then the strip swept up from the screen's foot: its 0.25 s tween); after the close the
	-- guide is as it was before the window opened
	S.hc_o2_close = guarded("hc_o2_close", function()
		local TC = client("Controllers/TutorialController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and KC ~= nil, "hc o2 close: (setup) TutorialController and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			local list = windows()
			-- (hc-pins stand-in fix round 1, minor 57: plan T7b) 780x360 and 800x360 too, owner decision 21's sizes
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 }, { 780, 360 }, { 800, 360 } }) do
				local w, h = size[1], size[2]
				for _, win in ipairs({ list[1], list[3], list[4], list[5] }) do
					at(w, h, "hc o2 close " .. win.Id, function(tag)
						tutorialFolded(win.Step)
						local g0 = guideNow()
						win.Send()
						local nOpen, badOpen = frames(tag .. " opening", w, h, 30)
						KC.advance(math.max(0, win.Wait - 1))
						local g1 = guideNow()
						if not T.check(#openDocks() >= 1 and (g1.Kind == "tile" or g1.Kind == "strip"), tag .. ": (setup) " .. win.Name .. " is docked, the guide beside it", g1.Kind .. " " .. show(g1.Ink)) then
							return
						end
						T.check(nOpen == 0, tag .. ": while the window opens (30 frames) the guide is never drawn off the screen, on a touch key, a menu tile or the vitals",
							fmt("%d frame(s); %s", nOpen, table.concat(badOpen, " | ")))
						closeNow()
						local nClose, badClose = frames(tag .. " closing", w, h, 75)
						T.check(nClose == 0, tag .. ": while the window closes (75 frames) the guide is never drawn off the screen, on a touch key, a menu tile or the vitals",
							fmt("%d frame(s); %s", nClose, table.concat(badClose, " | ")))
						local g2 = guideNow()
						T.check(g2.Kind == g0.Kind and show(g2.Ink) == show(g0.Ink), tag .. ": 2.5 s after the close the guide is as before the window opened",
							g0.Kind .. " " .. show(g0.Ink) .. " -> " .. g2.Kind .. " " .. show(g2.Ink))
					end)
				end
			end
		end)
		T.check(ok, "hc o2 close: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_close")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o2_toast_frames (pitch4, lane hc-fold Task 5: owner decision 35, the decision 31 minors; the gate31s Opus stand-in
	-- gate's probe lifted from evidence\hc-dock-o2\gate31s_scripts\probe.patch). Beside the docked Food Machine (step 14)
	-- at 640x360, 667x375 and 780x360 the guide and the toasts are read on EVERY frame of 1/30 s:
	--   short, short          (decision 35) two toasts that fit, 1.2 s apart: the one the second pushes out vanishes at
	--                         once (its card gone the next frame: no slide over the tile's place), and the tile never steps
	--                         aside (not one frame: decision 22 without the hand-over gap)
	--   tall, short, short    (d31 minor 1, the gate's probe line) no toast that fits rests within MIN_GAP of the tile's place
	--                         for 0.5 s or more, also while the tile is aside for the tall one (red on mutant M2: NotifyController
	--                         counting a tile that stepped aside as gone); each toast pushed out vanishes at once
	--   reopen 0.3 s / 1.2 s, closed, toast, reopen
	--                         (d31 minor 2) the window closed and opened again while the tall '(max)' toast shows: no frame
	--                         draws a toast within MIN_GAP of the drawn guide (the tile beside the window, the strip or its
	--                         tile with the window closed: decision 33 B)
	-- and in every case: none lost, on every frame no toast within MIN_GAP of the drawn guide, the column empty and the
	-- tile back in its place. Red on the lane after Task 4 (evidence\hc-fold\t5_red_*.log). Fix rounds 1 and 2 of the Opus
	-- stand-in gate add the window opened while a toast shows, opened as the last toast leaves, and closed (below)
	------------------------------------------------------------------------------------------------------------------
	S.hc_o2_toast_frames = guarded("hc_o2_toast_frames", function()
		local TC = client("Controllers/TutorialController")
		local CC = client("Controllers/CareController")
		if not T.check(TC ~= nil and type(TC.Metrics) == "table" and CC ~= nil and KC ~= nil, "hc o2 toast frames: (setup) the controllers and the client helpers load") then
			return
		end
		local before = TC.GetState and TC.GetState() or nil
		local restoreMeasure = realMetrics(TC)
		local ok, err = pcall(function()
			local feedWin = windows()[3]
			local TALL = "Pebble Pup reached Lv 20 (max): Ready to evolve! Power 312, Health 1.2K, Speed 98"
			local SHORT, SHORT2 = "+25 cloud tokens", "Not enough cloud tokens"
			local FRAME = 1 / 30
			local function sameBox(a, b)
				return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= 0.5 and math.abs(a.Y - b.Y) <= 0.5 and math.abs(a.R - b.R) <= 0.5
					and math.abs(a.B - b.B) <= 0.5
			end
			local function notify(text, kind)
				return function()
					KC.toClient("Notify", text, kind or "good", 5)
				end
			end
			local function closeFeed()
				pcall(CC.Close)
			end
			local function openFeed()
				CC.Open("Feed", { Slot = 4 })
			end
			local function fits(text)
				return text:find("+25 cloud", 1, true) ~= nil or text:find("Not enough cloud", 1, true) ~= nil
			end
			-- one frame: the guide, the shown toasts (their texts), a card (where it is or where its slot rests) within MIN_GAP
			-- of the tile's place, a toast that fits at rest on that place, a toast within MIN_GAP of the drawn guide
			local function sample(t, place)
				local g = guideNow()
				local cards = toasts()
				local s = { T = t, Kind = g.Kind, Ink = g.Ink, N = #cards, Over = false, Hit = nil, FitOver = nil, Texts = {}, Docks = #openDocks(), Slim = false }
				for _, c in ipairs(cards) do
					local text = c.Label and tostring(c.Label.Text) or ""
					-- (lane hc-toast33) a slim line's whole text (StripOf) is what it reads as
					s.Texts[#s.Texts + 1] = c.Whole and (tostring(c.Whole) .. " | " .. text) or text
					s.Slim = s.Slim or c.Slim
					s.Tall = s.Tall or c.Tall
					local box = c.Box
					local rest = box
					if c.Slot then
						local dx = c.Obj.AbsolutePosition.X - c.Slot.AbsolutePosition.X
						rest = { X = box.X - dx, Y = box.Y, R = box.R - dx, B = box.B }
					end
					if air(place, box) < MIN_GAP or air(place, rest) < MIN_GAP then
						s.Over = true
					end
					local resting = c.Slot == nil or math.abs(c.Obj.AbsolutePosition.X - c.Slot.AbsolutePosition.X) < 1
					if resting and fits(text) and air(place, box) < MIN_GAP and not s.FitOver then
						s.FitOver = fmt("'%s' %s at rest on the tile's place %s (%.1f)", text:sub(1, 20), show(box), show(place), air(place, box))
					end
					if g.Kind ~= "hidden" and g.Ink and air(g.Ink, box) < MIN_GAP and not s.Hit then
						s.Hit = fmt("'%s' %s on the %s %s (%.1f)", text:sub(1, 20), show(box), g.Kind, show(g.Ink), air(g.Ink, box))
					end
				end
				return s
			end
			-- the actions at their times, every frame sampled, until the column has been empty 1 s after the last action
			local function run(place, actions, maxS)
				local out, t, quiet, ai, lastAt = {}, 0, 0, 1, 0
				for _, a in ipairs(actions) do
					lastAt = math.max(lastAt, a[1])
				end
				while t <= maxS do
					while actions[ai] and actions[ai][1] <= t + 1e-6 do
						actions[ai][2]()
						ai = ai + 1
					end
					KC.advance(FRAME)
					t = t + FRAME
					local s = sample(t, place)
					out[#out + 1] = s
					if t > lastAt then
						quiet = (s.N == 0) and (quiet + FRAME) or 0
						if quiet >= 1 - 1e-6 then
							break
						end
					end
				end
				return out
			end
			local function judge(tag, samples, place, case)
				local hits, nHits, seen, fitOver, fitRun = {}, 0, {}, {}, 0
				local hiddenN, blinks, wasHidden = 0, 0, nil
				local lastKey = nil
				for _, s in ipairs(samples) do
					for _, text in ipairs(s.Texts) do
						for _, want in ipairs(case.Texts) do
							if text:find(want:sub(1, 20), 1, true) then
								seen[want] = true
							end
						end
					end
					-- a fitting toast at rest on the tile's place for 0.5 s or more (a push-down of a frame or two is judged by
					-- the hide count instead)
					if s.FitOver and s.Docks > 0 then
						fitRun = fitRun + FRAME
						if fitRun >= 0.5 - 1e-6 and #fitOver < 3 and fitRun < 0.5 + FRAME - 1e-6 then
							fitOver[#fitOver + 1] = fmt("t %.2f %s (the guide %s)", s.T, s.FitOver, s.Kind)
						end
					else
						fitRun = 0
					end
					if s.Hit then
						nHits = nHits + 1
						if #hits < 4 then
							hits[#hits + 1] = fmt("t %.2f %s, %d dock(s)", s.T, s.Hit, s.Docks)
						end
					end
					local hidden = s.Kind == "hidden"
					hiddenN = hiddenN + (hidden and 1 or 0)
					if hidden and wasHidden == false then
						blinks = blinks + 1
					end
					wasHidden = hidden
					local key = fmt("%s %s, %d toast(s) [%s], %d dock(s), over %s", s.Kind, show(s.Ink), s.N, table.concat(s.Texts, " | "):sub(1, 60), s.Docks, tostring(s.Over))
					if key ~= lastKey then
						T.info(fmt("%s: t %.2f %s", tag, s.T, key))
						lastKey = key
					end
				end
				local lost = {}
				for _, want in ipairs(case.Texts) do
					if not seen[want] then
						lost[#lost + 1] = "'" .. want:sub(1, 24) .. "'"
					end
				end
				local last = samples[#samples]
				T.check(#lost == 0, tag .. ": none lost", table.concat(lost, ", "))
				T.check(nHits == 0, tag .. ": on every frame (1/30 s), the window docked or not, no toast within " .. MIN_GAP .. " px of the drawn guide",
					fmt("%d frame(s): %s", nHits, table.concat(hits, "; ")))
				T.check(#fitOver == 0, tag .. ": (decision 22, the gate's probe line) with a window docked, no toast that fits rests within " .. MIN_GAP .. " px of the tile's place for 0.5 s or more (also while the tile is aside)",
					table.concat(fitOver, "; "))
				if case.AllFit then
					T.check(hiddenN == 0, tag .. ": (decision 35) with only toasts that fit, the tile never steps aside (not one frame)",
						fmt("hidden in %d frame(s), %d hide(s)", hiddenN, blinks))
				end
				-- (decision 35) a toast pushed out by a newer one that fits vanishes at once: from the frame after the newer one
				-- is raised until it has shown its time, the pushed-out one's card never shows (it waits, and comes back later)
				for _, p in ipairs(case.Push or {}) do
					local n, first = 0, nil
					-- (lane hc-toast33, owner decision 39 part 4, which replaces decision 35 at the B+ slim line's homes: "2.0 s /
					-- 2.5 s cap a toast only while others wait behind it"; one line at a time) a slim line is not pushed out: it gives
					-- way by its cap (2.5 s a level-up / evolve, 2.0 s any other) from when it showed, plus one hand-over (0.85 s)
					local from = p[1]
					local slim, shownAt, tall = false, nil, false
					for _, s in ipairs(samples) do
						for _, text in ipairs(s.Texts) do
							if not shownAt and text:find(p[2]:sub(1, 20), 1, true) then
								shownAt, slim, tall = s.T, s.Slim, s.Tall == true and #s.Texts == 1
							end
						end
					end
					if slim and shownAt then
						-- (SL.CapTall 2.5 s a tier or 2-line slim line, SL.CapPlain 2.0 s any other)
						local cap = (tall or p[2]:find(" reached Lv ", 1, true) or p[2]:find("evolve", 1, true)) and 2.5 or 2.0
						from = math.max(p[1], shownAt + cap) + 0.85
					end
					for _, s in ipairs(samples) do
						if s.T > from + 1e-6 and s.T < p[3] - 1e-6 then
							for _, text in ipairs(s.Texts) do
								if text:find(p[2]:sub(1, 20), 1, true) then
									n = n + 1
									first = first or s.T
								end
							end
						end
					end
					T.check(n == 0, tag .. fmt(slim and ": (decision 39 part 4) the slim line '%s' (a newer one raised at t %.1f) gives way by its cap and never shows again before t %.1f"
						or ": (decision 35) '%s' pushed out at t %.1f vanishes at once (its card never shows again before t %.1f)", p[2]:sub(1, 24), p[1], p[3]),
						fmt("%d frame(s), the first at t %s", n, first and fmt("%.2f", first) or "-"))
				end
				T.check(last.Kind == "tile" and sameBox(last.Ink, place) and last.N == 0, tag .. ": the column empty, the tile is back in its place",
					fmt("%s %s at t %.2f (was %s), %d toast(s)", last.Kind, show(last.Ink), last.T, show(place), last.N))
				T.info(fmt("%s: %d frames, hidden in %d, %d hide(s) after a shown frame", tag, #samples, hiddenN, blinks))
			end
			local CASES = {
				{ Id = "short, short", Actions = { { 0, notify(SHORT2, "bad") }, { 1.2, notify(SHORT, "token") } }, Texts = { SHORT2, SHORT }, AllFit = true,
					Push = { { 1.2, SHORT2, 1.2 + 4.5 } } },
				{ Id = "tall, short, short", Actions = { { 0, notify(TALL) }, { 0.3, notify(SHORT, "token") }, { 0.6, notify(SHORT2, "bad") } }, Texts = { TALL, SHORT, SHORT2 },
					Push = { { 0.3, TALL, 0.6 }, { 0.6, SHORT, 0.6 + 4.5 } } },
				{ Id = "reopen 0.3 s", Actions = { { 0, notify(TALL) }, { 1.2, closeFeed }, { 1.5, openFeed } }, Texts = { TALL } },
				{ Id = "reopen 1.2 s", Actions = { { 0, notify(TALL) }, { 1.2, closeFeed }, { 2.4, openFeed } }, Texts = { TALL } },
				{ Id = "closed, toast, reopen", Actions = { { 0, closeFeed }, { 0.2, notify(TALL) }, { 0.5, openFeed } }, Texts = { TALL } },
			}
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 } }) do
				for _, case in ipairs(CASES) do
					at(size[1], size[2], "hc o2 toast frames (" .. case.Id .. ")", function(tag)
						tutorialFolded(feedWin.Step)
						feedWin.Open()
						local g = guideNow()
						if not T.check(g.Kind == "tile" and #openDocks() >= 1, tag .. ": (setup) the lone tile shows beside the docked Food Machine", g.Kind) then
							return
						end
						judge(tag, run(g.Ink, case.Actions, 45), g.Ink, case)
					end)
				end
			end
			-- (pitch4 hc-fold, the Opus stand-in gate's fix round 1, owner decision 19; red on the lane head 877787a7, where the
			-- column hold kept the guide out of sight 0.33 - 0.5 s after any window closed while a toast showed, and the new tile
			-- aside up to 0.5 s beside a window opened while a toast that fits showed)
			--   open   at 640x360, 667x375 and 780x360 the Food Machine opened while '+25 cloud tokens' shows: from the first
			--          frame its dock is listed the lone tile is out of sight on at most one frame where no toast card (drawn or
			--          where it rests) meets its place (owner decision 22: it shows for toasts that fit)
			--   close  the Shop, the Pets window and the Food Machine at 1280x720 (PC), the Shop and the Food Machine at 844x390
			--          and the Food Machine at 640x360 closed while a toast shows, every frame for 2 s: the guide is out of sight on
			--          no frame (as before Task 5), the lone tile beside the closing dock only while the dock is still listed and on
--          the frame it goes (DOCK_WAIT's hand-over, the same on the base 59e0ab36)
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 } }) do
				at(size[1], size[2], "hc o2 toast frames (the window opened while a toast that fits shows)", function(tag)
					tutorialFolded(feedWin.Step)
					feedWin.Open()
					local g = guideNow()
					if not T.check(g.Kind == "tile" and #openDocks() >= 1, tag .. ": (setup) the lone tile shows beside the docked Food Machine", g.Kind) then
						return
					end
					local place = g.Ink
					closeFeed()
					KC.advance(1.5)
					KC.toClient("Notify", SHORT, "token", 5)
					KC.advance(0.8)
					openFeed()
					local samples, t, n, how = {}, 0, 0, {}
					for _ = 1, math.floor(2 / FRAME) do
						KC.advance(FRAME)
						t = t + FRAME
						local s = sample(t, place)
						samples[#samples + 1] = s
						if s.Kind == "hidden" and s.Docks > 0 and not s.Over then
							n = n + 1
							if #how < 3 then
								how[#how + 1] = fmt("t %.3f [%s]", t, table.concat(s.Texts, " | "))
							end
						end
					end
					local hits = {}
					for _, s in ipairs(samples) do
						if s.Hit and #hits < 3 then
							hits[#hits + 1] = fmt("t %.3f %s", s.T, s.Hit)
						end
					end
					T.check(#hits == 0, tag .. ": on every frame no toast within " .. MIN_GAP .. " px of the drawn guide", table.concat(hits, "; "))
					T.check(n <= 1, tag .. ": (decision 22) from the first frame the dock is listed the tile is out of sight on at most one frame where no toast meets its place",
						fmt("%d frame(s): %s", n, table.concat(how, ", ")))
				end)
			end
			-- (pitch4 hc-fold, fix round 2 of the Opus stand-in gate, owner decision 19; red on the lane head 4b1e7435, where the
			-- open's column hold counted the card sliding out while NotifyController had no live toast to place, so the hold, and
			-- the tile aside, lasted until that card's slot had gone) the Food Machine opened 0.1 s after the last toast started
			-- to leave, at 640x360, 667x375 and 780x360: from the first frame its dock is listed the lone tile is out of sight on
			-- at most one frame where no toast card meets its place
			for _, size in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 } }) do
				at(size[1], size[2], "hc o2 toast frames (the window opened as the last toast leaves)", function(tag)
					tutorialFolded(feedWin.Step)
					feedWin.Open()
					local g = guideNow()
					if not T.check(g.Kind == "tile" and #openDocks() >= 1, tag .. ": (setup) the lone tile shows beside the docked Food Machine", g.Kind) then
						return
					end
					local place = g.Ink
					closeFeed()
					KC.advance(1.5)
					KC.toClient("Notify", SHORT, "token", 2)
					local leaving = false
					for _ = 1, math.floor(4 / FRAME) do
						KC.advance(FRAME)
						local notify = pg():FindFirstChild("NimbusNotify")
						for _, d in ipairs(notify and notify:GetDescendants() or {}) do
							leaving = leaving or (d.Name == "Toast" and d:GetAttribute("Leaving") == true)
						end
						if leaving then
							break
						end
					end
					if not T.check(leaving, tag .. ": (setup) the toast starts to leave") then
						return
					end
					KC.advance(0.1)
					openFeed()
					local t, n, how, hits = 0, 0, {}, {}
					for _ = 1, math.floor(2 / FRAME) do
						KC.advance(FRAME)
						t = t + FRAME
						local s = sample(t, place)
						if s.Kind == "hidden" and s.Docks > 0 and not s.Over then
							n = n + 1
							if #how < 3 then
								how[#how + 1] = fmt("t %.3f [%s]", t, table.concat(s.Texts, " | "))
							end
						end
						if s.Hit and #hits < 3 then
							hits[#hits + 1] = fmt("t %.3f %s", s.T, s.Hit)
						end
					end
					T.check(#hits == 0, tag .. ": on every frame no toast within " .. MIN_GAP .. " px of the drawn guide", table.concat(hits, "; "))
					T.check(n <= 1, tag .. ": (fix round 2, decision 22) opened as the last toast leaves: from the first frame the dock is listed the tile is out of sight on at most one frame where no toast meets its place",
						fmt("%d frame(s): %s", n, table.concat(how, ", ")))
				end)
			end
			local MCtl = client("Controllers/MenuController")
			-- a PC at w x h (mouse and keyboard), every window closed, fn(tag)
			local function atPC(w, h, label, fn)
				local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = false, true, true
				Mock.SetViewport(w, h)
				closeAll()
				KC.advance(1.2)
				local tag = fmt("%s %dx%d PC", label, w, h)
				local okPC, errPC = pcall(fn, tag)
				T.check(okPC, tag .. ": the check ran", tostring(errPC))
				closeAll()
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
				Mock.SetViewport(old[1], old[2])
				KC.advance(0.6)
			end
			for _, c in ipairs({ { "the Shop", true, 1280, 720 }, { "the Pets window", true, 1280, 720 }, { "the Food Machine", true, 1280, 720 },
				{ "the Shop", false, 844, 390 }, { "the Food Machine", false, 844, 390 }, { "the Food Machine", false, 640, 360 } }) do
				local feed, runner = c[1] == "the Food Machine", c[2] and atPC or at
				runner(c[3], c[4], "hc o2 toast frames (" .. c[1] .. " closed while a toast shows)", function(tag)
					tutorialFolded(feedWin.Step)
					if feed then
						openFeed()
					else
						MCtl.Open(c[1] == "the Shop" and "Shop" or "Pets")
					end
					KC.advance(2)
					local g0 = guideNow()
					local besideDock = g0.Kind == "tile" and #openDocks() > 0
					KC.toClient("Notify", SHORT, "token", 5)
					KC.advance(1)
					if not T.check(#toasts() >= 1 and MCtl ~= nil, tag .. ": (setup) a toast shows with the window open", tostring(#toasts())) then
						return
					end
					if feed then
						closeFeed()
					else
						MCtl.Close()
					end
					-- noDock: out of sight with no dock listed on this read and the read before (the frame the dock goes is DOCK_WAIT's
					-- hand-over: the window hides its holder in a task.delay after the guide's step of that frame, and the guide shows
					-- at its next step; identical on the base 59e0ab36, evidence/hc-fold/f1_base59e0ab36_toast_frames.log)
					local hidden, noDock, line, prev, t, ndBefore = 0, 0, {}, nil, 0, #openDocks()
					for _ = 1, 60 do
						KC.advance(FRAME)
						t = t + FRAME
						local g = guideNow()
						local nd = #openDocks()
						if g.Kind == "hidden" then
							hidden = hidden + 1
							noDock = noDock + ((nd == 0 and ndBefore == 0) and 1 or 0)
						end
						ndBefore = nd
						local key = fmt("%s %s, %d dock(s), %d toast(s)", g.Kind, show(g.Ink), nd, #toasts())
						if key ~= prev then
							line[#line + 1] = fmt("t %.3f %s", t, key)
							prev = key
						end
					end
					T.info(fmt("%s: with the window open %s %s; after the close: %s", tag, g0.Kind, show(g0.Ink), table.concat(line, ", ")))
					T.check(noDock == 0 and (besideDock or hidden == 0), tag .. ": after the close the guide is out of sight on no frame (the lone tile beside the closing dock only while the dock is still listed, and on the frame it goes)",
						fmt("out of sight in %d of 60 frames, %d with no dock listed (nor on the read before); the lone tile beside the dock before %s", hidden, noDock, tostring(besideDock)))
				end)
			end
		end)
		T.check(ok, "hc o2 toast frames: the cases ran", tostring(err))
		restoreMeasure()
		if before then
			KC.toClient("TutorialState", before)
			KC.advance(1)
		else
			tutorialOff()
		end
		KC.flushErrors("hc_o2_toast_frames")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
