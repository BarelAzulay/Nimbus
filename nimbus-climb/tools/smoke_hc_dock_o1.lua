-- smoke_hc_dock_o1.lua: the held-calls lane `hc-dock-o1` (O1, the owner's pick DOCK-A A: "while a window is open on a
-- phone, the thumbstick and jump button are hidden, so the toast may use the room under the menu tiles, down to the
-- screen's foot"; micro after wave 1b, .superpowers/held-calls/PLAN.md section 4b). Phone world (registered on its own
-- hc(...) line in tools/smoke.py as `mobile`: the HUD booted as a touch phone, its menu tiles a 2x2 block on a landscape
-- phone; at() sets the screen and the input of each case).
--   hc_o1_toast_foot     with the Pet Index, the Pet Garden, the Food Machine and the Dungeon window docked (Roblox's
--                        thumbstick and jump button hidden for it) at 568x320, 640x360, 667x375 and 844x390, one toast and
--                        then two: no toast rectangle meets the window, a menu tile, the slim vitals bar, RUN or DASH, and
--                        every toast lies inside the screen; at 568x320 the newest toast stands under the tiles (it lay on
--                        the window's title) and keeps every line (pta_toast_lines' rule: Roblox's clamped wrapped lines);
--                        at 640x360 two toasts are on screen, both clear (one fitted); where the slim bar shows under the
--                        column the lowest toast ends above it; (Fable gate round 1) every toast's card and lip on whole
--                        screen px (at 667x375 the column narrowed beside the window had a stack scale off the screen factor);
--                        (owner decision 21, the O1 follow-up) the same at 780x360 and 800x360, where the newest toast
--                        stands under the tiles keeping every line and two toasts are on screen, each under the tiles (beside
--                        the Pet Garden and the Food Machine the toast lay on the window's title: no spot held, the centre
--                        band capped the column under the tiles); (stand-in round 1 of the follow-up, owner decision 22) and
--                        with the tutorial folded beside the Pet Garden (step 11) and the Food Machine (step 14) there, Nimbus'
--                        lone tile under the column: the newest toast under the tiles, off the window, its ink MIN_GAP (4 px)
--                        off the guide's; two raised: none within MIN_GAP of the guide, none lost, the one that waited off the
--                        guide and the window where it rests (both showed there, the older one over the tile's top); (owner
--                        decision 31, the tile steps aside) a toast too tall for the room above the tile (the Food Machine's
--                        evolve "(max)" line): no toast within MIN_GAP of the drawn guide while it shows (the tile out of
--                        sight), the toast off the window and the tiles, and the guide back in its place once it has gone
--   hc_o1_floor_back     the positive control: with the Pet Index open at 640x360 the column reaches the room under the old
--                        floor (the lower 28% of the screen it kept for the thumbstick): two toasts, the lower one past it
--                        (before, only the newest toast could run past it, kept whole); the window closes, the thumbstick
--                        comes back and the next toast stands where the same toast stood before the window opened (its
--                        corner); with no window open, and beside a docked window that leaves the thumbstick up (a bare
--                        NeonKit.Dock frame: nothing calls SetTouchHidden), at the four sizes, no toast reaches the
--                        thumbstick, the jump button, RUN or DASH and the column ends at the old floor. Beside the bare
--                        dock at 640x360 and 667x375 the newest toast, kept whole past the old floor, reaches 16 px into
--                        the thumbstick's zone on the base too: that one overlap is a warning (today's rule, unchanged here)
--   hc_o1_not_elsewhere  "same as base" (PLAN section 1's kind, green on the base by design): the toast rectangles at
--                        1280x720 and 1920x1080 (a keyboard: the Pet Index docked, and no window), on a 1024x768 touch
--                        tablet with the Pet Index docked, in portrait (390x844 the Pet Index, 360x640 the Food Machine),
--                        beside a docked window that keeps the thumbstick at the four phone sizes (today's floor) and in a
--                        ring fight at 640x360 and 844x390 (TOASTFIGHT's strip) equal the record taken on the lane's base
--                        (held-calls 1fe29edd: tools/fixtures/hc_dock_o1_base.txt), and a copy of the record with one
--                        rectangle moved reads as different
--   hc_o1_pta_dock_case  pta_toast_clear's "toasts vs docked window and menu tiles" case, re-homed in the phone world (it ran
--                        in the client world, booted as a desktop: the touch flags set afterwards, the menu tiles one
--                        column as on a PC, the window a bare test frame that did not hide the thumbstick; PLAN 4b): the
--                        same assertions word for word (the menu tiles show; at least the newest toast shows; no toast over
--                        the docked window; every toast inside the screen; the same for every menu tile), the four toasts
--                        of tools/dump_gui.lua's toasts scene, a real docked window opened as a player opens it (a tap on
--                        the Index tile), at 568x320, 640x360, 667x375 and 844x390. Its 640x360 part is green on the base
--                        too and says so; it shows it can fail with one changed rectangle (the window's box laid on a toast)
-- The record: record mode (NC_HC_DOCK_O1_RECORD=1 for one command) makes hc_o1_not_elsewhere write the scratch file
-- tools/fixtures/hc_dock_o1_base.txt.new and FAIL; the builder moves the scratch onto the record by hand, on the base only.
-- No check ever writes the record. Every scenario but hc_o1_not_elsewhere fails on the lane's base (red_on_base.log).
-- Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input, the windows and the strips are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

local RECORD = "tools/fixtures/hc_dock_o1_base.txt"
local RECORD_VAR = "NC_HC_DOCK_O1_RECORD"

local function recordMode()
	return type(os) == "table" and type(os.getenv) == "function" and os.getenv(RECORD_VAR) == "1"
end

-- the record as lines (CRLF read as LF), or nil (read only)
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
local function writeScratch(lines)
	if not recordMode() then
		return false, "record mode is off"
	end
	local path = RECORD .. ".new"
	local fh = io.open(path, "wb")
	if not fh then
		return false, "could not write " .. path
	end
	fh:write(table.concat(lines, "\n") .. "\n")
	fh:close()
	return true, path
end

local function serverScenarios()
	local S = {}
	return S
end

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local GuiService = game:GetService("GuiService")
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
	-- an object's box in screen px (the top bar included)
	local function rect(obj)
		local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
		local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
	end
	local function show(r)
		return r and fmt("%.0f,%.0f .. %.0f,%.0f", r.X, r.Y, r.R, r.B) or "nil"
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

	-- the shown toast cards, in the column's order (top first) -> { { Card, Label, Text, Rect } }
	local function toasts()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.Y > 0 then
				local label = d:FindFirstChild("Text")
				out[#out + 1] = { Card = d, Label = label, Text = label and tostring(label.Text) or "", Rect = rect(d) }
			end
		end
		table.sort(out, function(a, b)
			return a.Rect.Y < b.Rect.Y
		end)
		return out
	end
	local function toastTexts()
		local out = {}
		for _, t in ipairs(toasts()) do
			out[#out + 1] = "'" .. t.Text .. "' " .. show(t.Rect)
		end
		return table.concat(out, " | ")
	end
	local function send(list)
		for _, t in ipairs(list) do
			KC.toClient("Notify", t[1], t[2] or "info", t[3] or 8)
			KC.advance(0.15)
		end
		KC.advance(1)
	end
	-- every toast gone: those that waited for room come back once the window has closed; each shows its time and goes
	local function drain()
		for _ = 1, 12 do
			KC.advance(3)
			if #toasts() == 0 then
				KC.advance(1)
				if #toasts() == 0 then
					return
				end
			end
		end
	end
	local ONE = { { "+25 cloud tokens", "token", 8 } }
	local TWO = { { "Not enough cloud tokens", "bad", 8 }, { "+25 cloud tokens", "token", 8 } }
	-- (owner decision 31) the Food Machine's evolve "(max)" feed toast, the longest it sends (smoke_hc_dock_o2.lua's FEED[4])
	local TALL = "Pebble Pup reached Lv 20 (max): Ready to evolve! Power 312, Health 1.2K, Speed 98"
	-- the four toasts tools/dump_gui.lua's toasts:<scenario> lays over a scene (pta_toast_clear's DUMP_FOUR)
	local DUMP_FOUR = { { "Welcome back to Nimbus Climb!", "info", 8 }, { "Checkpoint 2/4 reached!", "good", 8 }, { "Not enough cloud tokens", "bad", 8 },
		{ "+25 cloud tokens", "token", 8 } }

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		local DC = client("Controllers/DungeonController")
		if DC and type(DC.Close) == "function" then
			pcall(DC.Close)
		end
		local MMC = client("Controllers/MainMenuController")
		if MMC and type(MMC.CloseWindows) == "function" then
			pcall(MMC.CloseWindows)
		end
		KC.advance(0.4)
	end
	-- runs fn(tag) at a screen size and input in the lobby (no match, no battle, no party, every window closed, no toast), the
	-- currency strips pinned as a player's full HUD (Cash, Gems and Tokens: they set the column's top); all put back after
	local function at(w, h, touch, label, fn)
		local Config = shared("Config")
		local A = Config.Attr
		local strips = { A.Cash or "Cash", A.Gems or "Gems", A.Tokens or "Tokens" }
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local oldStrips = {}
		for i, name in ipairs(strips) do
			oldStrips[i] = lp:GetAttribute(name)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		lp:SetAttribute(A.InMatch, false)
		lp:SetAttribute(A.InBattle or "InBattle", nil)
		lp:SetAttribute(strips[1], 48200)
		lp:SetAttribute(strips[2], 320)
		lp:SetAttribute(strips[3], 1250)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		drain()
		KC.advance(1.2) -- the HUD's layout poll (0.5 s) and the gift's relayout
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		Mock.ClampWrappedLines = false
		lp:SetAttribute(A.InMatch, false)
		lp:SetAttribute(A.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		closeAll()
		drain()
		for i, name in ipairs(strips) do
			lp:SetAttribute(name, oldStrips[i])
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	-- the shown docked holders (NeonKit.Dock sets DockMode) -> { { Holder, Box } }
	local function dockHolders()
		local out = {}
		for _, gui in ipairs(pg():GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Enabled then
				for _, d in ipairs(gui:GetDescendants()) do
					if d:IsA("GuiObject") and d:GetAttribute("DockMode") ~= nil and shown(d) and d.AbsoluteSize.X > 4 then
						out[#out + 1] = { Holder = d, Box = rect(d) }
					end
				end
			end
		end
		return out
	end
	-- the shown menu tiles (MenuColumn's Entry_* / Gear_* frames) and its fold tab
	local function menuTiles()
		local out = {}
		local menu = pg():FindFirstChild("NimbusMenu")
		local column = menu and menu:FindFirstChild("MenuColumn", true)
		for _, d in ipairs(column and column:GetDescendants() or {}) do
			if d:IsA("GuiObject") and (d.Name:sub(1, 6) == "Entry_" or d.Name:sub(1, 5) == "Gear_") and shown(d) and d.AbsoluteSize.X > 0 then
				out[#out + 1] = d
			end
		end
		return out, column
	end
	local function foldTab()
		local menu = pg():FindFirstChild("NimbusMenu")
		local tab = menu and menu:FindFirstChild("Toggle", true)
		return (tab and tab:IsA("GuiObject") and shown(tab) and tab.AbsoluteSize.X > 0) and tab or nil
	end
	-- the slim vitals bar (or the card) where it shows
	local function vitals()
		local hud = pg():FindFirstChild("NimbusHud")
		local v = hud and hud:FindFirstChild("Vitals", true)
		return (v and v:IsA("GuiObject") and shown(v) and v.AbsoluteSize.X > 0) and v or nil
	end
	-- the game's touch RUN / DASH (MobileControls) where they show
	local function mobileKeys()
		local out = {}
		local mobile = pg():FindFirstChild("MobileControls")
		if mobile and mobile:IsA("ScreenGui") and mobile.Enabled then
			for _, d in ipairs(mobile:GetDescendants()) do
				if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 then
					out[#out + 1] = { Name = d.Name, Rect = rect(d) }
				end
			end
		end
		return out
	end
	-- Roblox's thumbstick and jump button zones on a small landscape phone, screen px (smoke_kitb_ui.lua U99.zones, 6 px of air)
	local function thumbZones()
		local vp = Mock.Viewport
		local J = 70
		return {
			{ Name = "jump", Rect = { X = vp.X - (1.5 * J + 10) - 6, R = vp.X - (0.5 * J + 10) + 6, Y = vp.Y - 20 - J - 6, B = vp.Y - 20 + 6 } },
			{ Name = "thumbstick", Rect = { X = 0, R = 110 + 6, Y = vp.Y - 96 - 6, B = vp.Y } },
		}
	end
	-- the old floor: the lowest screen y the toast column reached on a phone (NotifyController.bottomLimitFor: 72% of the
	-- gui area under the top bar)
	local function oldFloor()
		local inset = Mock.TopInset or 0
		return inset + (Mock.Viewport.Y - inset) * 0.72
	end

	-- the toast with `found` keeps every line (pta_toast_lines' checkLines: its label fits the text under Roblox's clamped
	-- TextBounds, Mock.ClampWrappedLines, and its card holds the drawn lines)
	local function checkLines(tag, found)
		local label, card = found.Label, found.Card
		if not T.check(label ~= nil, tag .. ": (setup) the toast's text label") then
			return
		end
		local lr, cr = rect(label), rect(card)
		local k = 1
		local cur = card.Parent
		while cur and not cur:IsA("LayerCollector") do
			local s = cur:FindFirstChildOfClass("UIScale")
			if s then
				k = k * s.Scale
			end
			cur = cur.Parent
		end
		local tb = label.TextBounds.Y
		local rowH = math.max(label.Size.Y.Offset * k, tb)
		local ty = lr.Y + (rowH - tb) / 2
		T.check(label.TextFits == true, tag .. ": the toast's text fits its label (no line dropped)", fmt("label %s, bounds %.0f", show(lr), tb))
		T.check(ty >= cr.Y - 0.5 and ty + tb <= cr.B + 0.5, tag .. ": the card holds the toast's lines", fmt("lines %.0f .. %.0f in %s", ty, ty + tb, show(cr)))
	end

	-- the windows of the rule (PLAN 4b): each opened as the game opens it, and the name its holder goes by
	local CC = client("Controllers/CareController")
	local WINDOWS = {
		{ "the Pet Index", function()
			KC.toClient("OpenPanel", "Index", nil)
		end },
		{ "the Pet Garden", function()
			CC.Open("Garden", {})
		end },
		{ "the Food Machine", function()
			CC.Open("Feed", {})
		end },
		{ "the Dungeon window", function()
			KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
			KC.advance(0.2)
			client("Controllers/DungeonController").Open(1)
		end },
	}
	local PHONES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 } }
	-- (owner decision 21, the O1 follow-up) hc_o1_toast_foot's sizes: the four, then 780x360 and 800x360 (after them, so the
	-- four's cases run as before). Beside the Pet Garden and the Food Machine there the toast lay on the window's title (the
	-- column under the tiles reached into the centre band, which capped it at the band's top; no other spot held)
	local FOOT_SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 }, { 780, 360 }, { 800, 360 } }
	local function underTilesSize(s)
		return s[1] == 568 or (s[2] == 360 and (s[1] == 780 or s[1] == 800))
	end

	-- every toast clear of the docked windows, the menu tiles (and the fold tab), the slim bar, RUN and DASH, inside the screen;
	-- where the slim bar shows under a toast that toast ends above it
	local function allClear(tag, what)
		local list = toasts()
		T.check(#list >= 1, tag .. ": at least the newest toast shows (" .. what .. ")", tostring(#list))
		local obstacles = {}
		for _, d in ipairs(dockHolders()) do
			obstacles[#obstacles + 1] = { Name = "the docked window " .. d.Holder.Name, Rect = d.Box }
		end
		local tiles = menuTiles()
		for _, d in ipairs(tiles) do
			obstacles[#obstacles + 1] = { Name = "the menu tile " .. d.Name, Rect = rect(d) }
		end
		local tab = foldTab()
		if tab then
			obstacles[#obstacles + 1] = { Name = "the menu's fold tab", Rect = rect(tab) }
		end
		local v = vitals()
		if v then
			obstacles[#obstacles + 1] = { Name = "the vitals bar", Rect = rect(v) }
		end
		for _, key in ipairs(mobileKeys()) do
			obstacles[#obstacles + 1] = { Name = "the touch key " .. key.Name, Rect = key.Rect }
		end
		local vp = Mock.Viewport
		local bad, out, low = {}, {}, {}
		for _, t in ipairs(list) do
			for _, o in ipairs(obstacles) do
				if overlap(t.Rect, o.Rect) then
					bad[#bad + 1] = fmt("'%s' %s on %s %s", t.Text, show(t.Rect), o.Name, show(o.Rect))
				end
			end
			if t.Rect.X < -0.5 or t.Rect.R > vp.X + 0.5 or t.Rect.Y < -0.5 or t.Rect.B > vp.Y + 0.5 then
				out[#out + 1] = show(t.Rect)
			end
			if v then
				local vr = rect(v)
				if t.Rect.X < vr.R - 0.5 and vr.X < t.Rect.R - 0.5 and t.Rect.B > vr.Y + 0.5 then
					low[#low + 1] = fmt("'%s' %s, bar %s", t.Text, show(t.Rect), show(vr))
				end
			end
		end
		T.check(#bad == 0, tag .. ": no toast on the window, a menu tile, the slim bar, RUN or DASH (" .. what .. ")", table.concat(bad, "; "))
		T.check(#out == 0, tag .. ": every toast inside the screen (" .. what .. ")", table.concat(out, "; "))
		T.check(#low == 0, tag .. ": where the slim bar shows under the column the lowest toast ends above it (" .. what .. ")", table.concat(low, "; "))
		return list, tiles
	end
	-- (Fable gate round 1, finding 2) every toast's card and its stone lip on whole screen px (PixelCrisp: the column's cards
	-- rest on whole px). At 667x375 the column narrowed beside the window was 189 px for 236 design px, a stack scale of
	-- 0.8008 for which PixelCrisp.Len finds no whole height: the card 48.852 px tall, the second toast at y 292.86 with its
	-- lip at y 337.712, its wood edge and lip soft
	local function offWhole(v)
		return math.abs(v - math.floor(v + 0.5)) > 0.01
	end
	local function checkWhole(tag, what)
		local off = {}
		for _, t in ipairs(toasts()) do
			local r = t.Rect
			local lipObj = t.Card:FindFirstChild("Lip") -- CloudUI.SignBlock's stone lip along the card's bottom
			local lip = (lipObj and lipObj:IsA("GuiObject")) and rect(lipObj) or nil
			if offWhole(r.X) or offWhole(r.Y) or offWhole(r.R) or offWhole(r.B) or (lip and (offWhole(lip.Y) or offWhole(lip.B))) then
				off[#off + 1] = fmt("'%s' card %.3f,%.3f .. %.3f,%.3f lip y %s", t.Text, r.X, r.Y, r.R, r.B, lip and fmt("%.3f .. %.3f", lip.Y, lip.B) or "none")
			end
		end
		T.check(#off == 0, tag .. ": every toast's card and lip on whole screen px (" .. what .. ")", table.concat(off, "; "))
	end
	-- the docked window open with Roblox's thumbstick hidden for it: the setup checks
	local function openWindow(tag, win)
		win[2]()
		KC.advance(1.5)
		local docks = dockHolders()
		local okDock = T.check(#docks >= 1, tag .. ": (setup) " .. win[1] .. " is docked", tostring(#docks))
		local okTouch = T.check(GuiService.TouchControlsEnabled == false, tag .. ": (setup) Roblox's thumbstick and jump button are hidden for it (TouchControlsEnabled false)",
			tostring(GuiService.TouchControlsEnabled))
		local tiles = menuTiles()
		local okTiles = T.check(#tiles >= 2, tag .. ": (setup) the menu tiles show beside it", tostring(#tiles))
		return okDock and okTouch and okTiles
	end
	-- a toast under the menu tiles: its top at or below the lowest tile's foot, its span across meeting the tiles'
	local function underTiles(t, tiles)
		local x0, x1, foot = math.huge, -math.huge, -math.huge
		for _, d in ipairs(tiles) do
			local r = rect(d)
			x0, x1, foot = math.min(x0, r.X), math.max(x1, r.R), math.max(foot, r.B)
		end
		local r = t.Rect
		return r.Y >= foot - 0.5 and r.X < x1 - 0.5 and x0 < r.R - 0.5, fmt("toast %s, tiles %.0f..%.0f down to %.0f", show(r), x0, x1, foot)
	end

	-- (stand-in round 1 of the O1 follow-up; owner decision 22: toasts keep off the tutorial's guide, a second waits; owner
	-- decision 31: the lone tile steps aside while a toast too tall for the room above it shows, and comes back when it goes)
	-- the guide folded beside a docked window, as smoke_hc_dock_o2.lua folds it (its helpers, cut down): dump_gui's
	-- TutorialState payload for a global step, the guide's parts, its drawn ink
	local MIN_GAP = 4 -- (look_pins' MIN_GAP, hc_o2_tile_vs_toast's: the kit's ink gap between two HUD pieces, screen px)
	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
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
	-- an object's ink: its box grown by a Border stroke (the wood edges are UIStrokes drawn outside the box)
	local function ink(obj)
		local r = rect(obj)
		local st = obj:FindFirstChildOfClass("UIStroke")
		if st and st.Enabled and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			local e = st.Thickness * scaleOf(obj)
			r = { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e }
		end
		return r
	end
	-- the air between two boxes (negative: they overlap by that much on the nearer axis)
	local function air(a, b)
		return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
	end
	local function draws(o)
		if o.BackgroundTransparency < 0.99 or o:FindFirstChildOfClass("UIStroke") then
			return true
		end
		if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.99 then
			return true
		end
		return (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 0.99
	end
	local function tutorialPayload(index)
		local list = shared("TutorialSteps").Steps
		local cfg = shared("Config").Tutorial or {}
		index = math.max(1, math.min(#list, index))
		local step = list[index]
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
		return { Root = root, Slide = root and root:FindFirstChild("Slide"), Main = find(root, "Main"), Fold = find(root, "Fold"),
			Strip = find(root, "QuestStrip"), Portrait = find(root, "Portrait") }
	end
	-- the guide on global step `index`, folded as the player folds it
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
	end
	-- the guide as it stands ("strip", "tile", "card" or "hidden") and its drawn ink (its Slide's shown, drawn parts)
	local function guideNow()
		local g = guideParts()
		local out = { Kind = "hidden" }
		if not (g.Root and shown(g.Root) and g.Slide and shown(g.Slide)) then
			return out
		end
		out.Kind = (g.Main and shown(g.Main)) and "card" or ((g.Strip and shown(g.Strip)) and "strip" or ((g.Portrait and shown(g.Portrait)) and "tile" or "hidden"))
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
		walk(g.Slide)
		out.Ink = box
		return out
	end
	-- TutorialController.Metrics.MEASURE at the renderer's real widths (hc_o2's hook: the strip or the lone tile is chosen by
	-- the real widths, as in the game); returns the function that puts the old hook back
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
	-- every shown toast's ink MIN_GAP off the guide's ink, and the guide whole on the screen as it was
	local function offGuide(tag, what, kind)
		local g = guideNow()
		local vp = Mock.Viewport
		T.check(g.Kind == kind and g.Ink ~= nil and g.Ink.X >= -0.5 and g.Ink.Y >= -0.5 and g.Ink.R <= vp.X + 0.5 and g.Ink.B <= vp.Y + 0.5,
			tag .. ": the guide (" .. kind .. ") shows whole on the screen (" .. what .. ")", g.Kind .. " " .. show(g.Ink))
		local near = {}
		for _, t in ipairs(toasts()) do
			local a = g.Ink and air(g.Ink, ink(t.Card)) or math.huge
			if a < MIN_GAP then
				near[#near + 1] = fmt("'%s' %s, the guide %s, air %.1f", t.Text, show(ink(t.Card)), show(g.Ink), a)
			end
		end
		T.check(#near == 0, tag .. ": every toast keeps " .. MIN_GAP .. " px of ink off the guide's (" .. what .. ")", table.concat(near, "; "))
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_o1_toast_foot
	------------------------------------------------------------------------------------------------------------------
	-- (hc-pins T8b, minor 53; owner decision 32, as built) the toasts' boxes beside the Pet Garden and the Food Machine where the
	-- column stands at the centre band's edge: { X, Y, R, B } of the newest (one toast) and of the older one under it (two)
	local DECISION32 = {
		["780x360"] = { { 73, 228, 273, 268 }, { 73, 276, 273, 328 } },
		["800x360"] = { { 80, 228, 280, 268 }, { 80, 276, 280, 328 } },
	}
	for _, w in pairs(DECISION32) do
		w.R1 = { X = w[1][1], Y = w[1][2], R = w[1][3], B = w[1][4] }
		w.R2 = { X = w[2][1], Y = w[2][2], R = w[2][3], B = w[2][4] }
	end
	S.hc_o1_toast_foot = guarded("hc_o1_toast_foot", function()
		if not T.check(CC ~= nil and type(CC.Open) == "function", "o1 foot: (setup) CareController loads") then
			return
		end
		for _, s in ipairs(FOOT_SIZES) do
			for _, win in ipairs(WINDOWS) do
				at(s[1], s[2], true, "o1 foot beside " .. win[1], function(tag)
					if not openWindow(tag, win) then
						return
					end
					Mock.ClampWrappedLines = true
					send(ONE)
					local list, tiles = allClear(tag, "one toast")
					checkWhole(tag, "one toast")
					local rec32 = { One = {}, Two = {} } -- (hc-pins T8b) the toasts' rects, read for owner decision 32's record line
					for _, t in ipairs(list) do
						rec32.One[#rec32.One + 1] = t.Rect
					end
					local newest = nil
					for _, t in ipairs(list) do
						if t.Text == ONE[1][1] then
							newest = t
						end
					end
					if underTilesSize(s) and T.check(newest ~= nil, tag .. ": the toast shows", toastTexts()) then
						-- under the tiles: its top below the lowest tile's foot, within the tiles' span across
						local okU, how = underTiles(newest, tiles)
						T.check(okU, tag .. ": the newest toast stands under the menu tiles (it lay on the window's title)", how)
						checkLines(tag, newest)
					end
					drain()
					send(TWO)
					list, tiles = allClear(tag, "two toasts")
					checkWhole(tag, "two toasts")
					-- (lane hc-toast33, owner decision 39 part 1: B+ on a short landscape phone, "one line at a time, the next one
					-- waits"; the dock home "x0 the menu box's", the approved S15 780x360 picture at x 20) the two toasts are one
					-- slim line at the dock home plus one waiting: it shows once the first has gone
					local slim = list[1] ~= nil and list[1].Card:GetAttribute("SlimHome") ~= nil
					if slim then
						local first = list[1]
						-- (lane hc-toast33 fix round 1, "B+ everywhere") at 844x390 beside the Pet Garden and the Food Machine the dock
						-- home would meet the vitals: the slim line stands in the column's slot (allClear above: off the window, the
						-- tiles and the keys), where the old column card stood before
						local slotOk = s[1] == 844 and (win == WINDOWS[2] or win == WINDOWS[3])
						local want = slotOk and "slot" or "dock"
						T.check(#list == 1 and first.Card:GetAttribute("SlimHome") == want and (slotOk or math.abs(first.Rect.X - 20) <= 0.5),
							tag .. ": (decision 39) one slim line at the " .. want .. " home" .. (slotOk and "" or " (x 20)") .. ", the other waits", toastTexts())
						local firstText = first.Card:GetAttribute("StripOf") or first.Text
						local other = nil
						for _ = 1, 30 do
							KC.advance(0.25)
							for _, t in ipairs(toasts()) do
								local whole = t.Card:GetAttribute("StripOf") or t.Text
								if whole ~= firstText then
									other = t
								end
							end
							if other then
								break
							end
						end
						T.check(other ~= nil and other.Card:GetAttribute("SlimHome") == want, tag .. ": (decision 39) the waiting toast shows at the " .. want .. " home once the first has gone",
							other and ("'" .. other.Text .. "' " .. show(other.Rect)) or "never")
					elseif s[1] == 640 then
						T.check(#list == 2, tag .. ": two toasts are on screen (one fitted)", toastTexts())
					elseif underTilesSize(s) and s[1] ~= 568 then
						-- (decision 21) 780x360 / 800x360: the room under the tiles holds both (as beside the Pet Index there).
						-- (stand-in round 1, minor) each of the two under the tiles, as the newest toast above (the line only counted)
						local notUnder = {}
						for _, t in ipairs(list) do
							local okU, how = underTiles(t, tiles)
							if not okU then
								notUnder[#notUnder + 1] = "'" .. t.Text .. "' " .. how
							end
						end
						T.check(#list == 2 and #notUnder == 0, tag .. ": two toasts are on screen, each under the tiles", toastTexts() .. " | " .. table.concat(notUnder, "; "))
					end
					-- (hc-pins T8b, minor 53) owner decision 32 (as built): beside the Pet Garden and the Food Machine at 780x360 and
					-- 800x360 the column stands at the band's edge, the one toast and the two at these boxes (0.5 px). The older
					-- underTiles lines only ask "under the tiles", so a column a few px off its place passed them
					local want32 = DECISION32[fmt("%dx%d", s[1], s[2])]
					if want32 and (win == WINDOWS[2] or win == WINDOWS[3]) and not slim then
						for _, t in ipairs(list) do
							rec32.Two[#rec32.Two + 1] = t.Rect
						end
						local function boxes(rs)
							table.sort(rs, function(a, b)
								return a.Y < b.Y
							end)
							local out = {}
							for _, r in ipairs(rs) do
								out[#out + 1] = show(r)
							end
							return out
						end
						local function near(rs, want)
							if #rs ~= #want then
								return false
							end
							for i, r in ipairs(rs) do
								local w = want[i]
								if math.abs(r.X - w[1]) > 0.5 or math.abs(r.Y - w[2]) > 0.5 or math.abs(r.R - w[3]) > 0.5 or math.abs(r.B - w[4]) > 0.5 then
									return false
								end
							end
							return true
						end
						local one, two = boxes(rec32.One), boxes(rec32.Two)
						T.check(near(rec32.One, { want32[1] }) and near(rec32.Two, { want32[1], want32[2] }),
							tag .. fmt(": (owner decision 32, as built) the one toast at %s; the two at %s and %s (0.5 px)", show(want32.R1), show(want32.R1), show(want32.R2)),
							fmt("one toast: %s | two toasts: %s", table.concat(one, "; "), table.concat(two, "; ")))
					end
				end)
			end
		end
		-- (stand-in round 1 of the follow-up, major: owner decision 22 at the follow-up's sizes) the tutorial folded beside the
		-- Pet Garden (step 11) and the Food Machine (step 14) at 780x360 and 800x360, where Nimbus' lone tile shows under the
		-- tiles' column: one toast stands under the tiles, off the window and MIN_GAP of ink off the guide; with two raised no
		-- toast comes within MIN_GAP of the guide's ink (the second waits where the room holds one), none is lost, and every
		-- toast that comes back keeps off the guide and the window where it rests. (On 2b34eb29 both showed, the older one over
		-- the tile's top 20 px; on 4cc57bea the toast lay on the window's title)
		local TC = (KC.M and KC.M.TutorialController) or client("Controllers/TutorialController")
		if T.check(TC ~= nil and type(TC.Metrics) == "table" and shared("TutorialSteps") ~= nil, "o1 foot guide: (setup) TutorialController and its Metrics hook, TutorialSteps load") then
			local before = TC.GetState and TC.GetState() or nil
			local restoreMeasure = realMetrics(TC)
			local ok, err = pcall(function()
				for _, s in ipairs({ { 780, 360 }, { 800, 360 } }) do
					for _, case in ipairs({ { WINDOWS[2], 11 }, { WINDOWS[3], 14 } }) do
						local win, step = case[1], case[2]
						at(s[1], s[2], true, "o1 foot guide (step " .. step .. ") beside " .. win[1], function(tag)
							tutorialFolded(step)
							if not openWindow(tag, win) then
								return
							end
							KC.advance(1) -- the guide's relayout beside the window (hc_o2's windows wait 2 s)
							local g = guideNow()
							if not T.check(g.Ink ~= nil and (g.Kind == "tile" or g.Kind == "strip"), tag .. ": (setup) the folded guide shows beside the docked window", g.Kind .. " " .. show(g.Ink)) then
								return
							end
							Mock.ClampWrappedLines = true
							send(ONE)
							local list, tiles = allClear(tag, "one toast, the guide folded")
							offGuide(tag, "one toast", g.Kind)
							local newest = nil
							for _, t in ipairs(list) do
								if t.Text == ONE[1][1] then
									newest = t
								end
							end
							if T.check(newest ~= nil, tag .. ": the toast shows", toastTexts()) then
								local okU, how = underTiles(newest, tiles)
								T.check(okU, tag .. ": the newest toast stands under the menu tiles (it lay on the window's title)", how)
								checkLines(tag, newest)
							end
							drain()
							send(TWO)
							allClear(tag, "two toasts, the guide folded")
							offGuide(tag, "two toasts", g.Kind)
							-- none lost, and the one that waited keeps off the guide and the window where it rests (a toast sliding in or
							-- out crosses its slot: judged at rest only, as hc_o2_tile_vs_toast does); drained to an empty column
							local seen, late, quiet, judged = {}, {}, 0, 0
							for _ = 1, 80 do
								local g2 = guideNow()
								local docks = dockHolders()
								local shownNow = toasts()
								for _, t in ipairs(shownNow) do
									seen[t.Text] = true
									local slot = t.Card.Parent
									local resting = not (slot and slot.Name == "ToastSlot" and slot:IsA("GuiObject")) or math.abs(t.Card.AbsolutePosition.X - slot.AbsolutePosition.X) < 1
									if resting then
										judged = judged + 1
										local box = ink(t.Card)
										local hit = (g2.Ink and air(g2.Ink, box) < MIN_GAP) and ("the guide " .. show(g2.Ink)) or nil
										for _, d in ipairs(docks) do
											hit = hit or ((air(d.Box, box) < MIN_GAP) and ("the window " .. show(d.Box)) or nil)
										end
										if hit and #late < 3 then
											late[#late + 1] = fmt("'%s' %s on %s", t.Text, show(box), hit)
										end
									end
								end
								quiet = (#shownNow == 0) and (quiet + 1) or 0
								if seen[TWO[1][1]] and seen[TWO[2][1]] and quiet >= 4 then
									break
								end
								KC.advance(0.5)
							end
							T.check(seen[TWO[1][1]] == true and seen[TWO[2][1]] == true, tag .. ": none lost: both toasts were read before the column emptied",
								fmt("'%s' %s, '%s' %s", TWO[1][1], tostring(seen[TWO[1][1]] == true), TWO[2][1], tostring(seen[TWO[2][1]] == true)))
							T.check(judged > 0 and #late == 0, tag .. ": every toast shown after the two were raised keeps " .. MIN_GAP .. " px off the guide and off the window where it rests",
								fmt("%d resting samples; %s", judged, table.concat(late, "; ")))
							-- (owner decision 31: the tile steps aside) a toast too tall for the room above Nimbus' tile, the Food
							-- Machine's evolve "(max)" line: while it shows no toast's ink comes within MIN_GAP of the drawn guide (the
							-- tile is out of sight while the toast stands over its place), the toast keeps off the window and the tiles;
							-- once it has gone the guide is back in its place
							drain()
							send({ { TALL, "good", 5 } })
							allClear(tag, "the tall toast, the guide folded")
							local g3 = guideNow()
							local over = {}
							for _, t in ipairs(toasts()) do
								local a = (g3.Kind ~= "hidden" and g3.Ink) and air(g3.Ink, ink(t.Card)) or math.huge
								if a < MIN_GAP then
									over[#over + 1] = fmt("'%s' %s, the guide (%s) %s, air %.1f", t.Text:sub(1, 24), show(ink(t.Card)), g3.Kind, show(g3.Ink), a)
								end
							end
							T.info(fmt("%s: the guide while the tall toast shows: %s %s (before it %s %s)", tag, g3.Kind, show(g3.Ink), g.Kind, show(g.Ink)))
							T.check(#over == 0, tag .. ": (owner decision 31) the tall toast: no toast within " .. MIN_GAP .. " px of the drawn guide (the tile steps aside while one too tall for the room above it shows)",
								table.concat(over, "; "))
							drain()
							local g4 = guideNow()
							local back = g4.Kind == g.Kind and g4.Ink ~= nil and math.abs(g4.Ink.X - g.Ink.X) <= 0.5 and math.abs(g4.Ink.Y - g.Ink.Y) <= 0.5
								and math.abs(g4.Ink.R - g.Ink.R) <= 0.5 and math.abs(g4.Ink.B - g.Ink.B) <= 0.5
							T.check(back, tag .. ": (owner decision 31) the tall toast gone, the guide is back in its place", fmt("%s %s (was %s %s)", g4.Kind, show(g4.Ink), g.Kind, show(g.Ink)))
						end)
					end
				end
			end)
			T.check(ok, "o1 foot guide: the cases ran", tostring(err))
			restoreMeasure()
			if before then
				KC.toClient("TutorialState", before)
				KC.advance(1)
			else
				tutorialOff()
			end
		end
		KC.flushErrors("hc_o1_toast_foot")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o1_floor_back
	------------------------------------------------------------------------------------------------------------------
	-- fn() beside a docked window that leaves the thumbstick up: a bare frame docked by NeonKit.Dock (as pta_toast_clear's
	-- PC case docks one); nothing calls MenuController.SetTouchHidden for it
	-- (hc-pins T8a) w, h: the frame's preferred design size (560 x 560 unless given; the Care window's is 600 x 820)
	local function withBareDock(tag, fn, w, h)
		local NeonKit = client("UI/NeonKit")
		if not T.check(NeonKit ~= nil and type(NeonKit.Dock) == "function", tag .. ": (setup) NeonKit.Dock") then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "HcO1DockTest"
		gui.IgnoreGuiInset = false
		gui.Parent = pg()
		local holder = Instance.new("Frame")
		holder.Name = "Holder"
		holder.Parent = gui
		local dock = NeonKit.Dock(holder, nil, w or 560, h or 560)
		KC.advance(0.2)
		local ok, err = pcall(function()
			T.check(#dockHolders() >= 1 and GuiService.TouchControlsEnabled == true, tag .. ": (setup) the frame is docked and the thumbstick still shows",
				fmt("%d docks, TouchControlsEnabled %s", #dockHolders(), tostring(GuiService.TouchControlsEnabled)))
			fn()
		end)
		if dock and dock.Disconnect then
			pcall(dock.Disconnect)
		end
		gui:Destroy()
		KC.advance(0.1)
		if not ok then
			error(err, 0)
		end
	end
	-- no toast on the thumbstick, the jump button, RUN or DASH; the column ends at the old floor (only the newest toast may run
	-- past it: trimToasts keeps the newest whole, the soft floor's rule since C7 review 2). `softStick`: a toast that reaches
	-- the thumbstick's zone only by being the newest kept whole past the old floor is a warning, not a failure (a dock that
	-- keeps the thumbstick: today's rule, which this lane leaves as it is, PLAN 4b; on the base too, red_on_base.log)
	local function keysClear(tag, what, softStick)
		local list = toasts()
		T.check(#list >= 1, tag .. ": at least the newest toast shows (" .. what .. ")", tostring(#list))
		local keys = thumbZones()
		for _, key in ipairs(mobileKeys()) do
			keys[#keys + 1] = key
		end
		local floor = oldFloor()
		-- the newest toast: its slot's LayoutOrder is the lowest (NotifyController buildToast: -toastSerial, newest on top)
		local newest = nil
		for _, t in ipairs(list) do
			local order = t.Card.Parent and t.Card.Parent:IsA("GuiObject") and t.Card.Parent.LayoutOrder or 0
			if not newest or order < newest.Order then
				newest = t
				newest.Order = order
			end
		end
		local bad, soft, low = {}, {}, {}
		for _, t in ipairs(list) do
			for _, key in ipairs(keys) do
				if overlap(t.Rect, key.Rect) then
					local line = fmt("'%s' %s on %s %s", t.Text, show(t.Rect), key.Name, show(key.Rect))
					if softStick and key.Name == "thumbstick" and t == newest and t.Rect.Y < floor then
						soft[#soft + 1] = line
					else
						bad[#bad + 1] = line
					end
				end
			end
			if t ~= newest and t.Rect.B > floor + 0.5 then
				low[#low + 1] = fmt("'%s' %s", t.Text, show(t.Rect))
			end
		end
		T.check(#bad == 0, tag .. ": no toast reaches the thumbstick, the jump button, RUN or DASH (" .. what .. ")", table.concat(bad, "; "))
		T.check(#low == 0, tag .. ": the column ends at the old floor, only the newest toast kept whole past it (" .. what .. fmt(", y %.0f)", floor), table.concat(low, "; "))
		if #soft > 0 then
			T.warn(tag .. ": the newest toast, kept whole past the old floor, reaches the thumbstick's zone beside a dock that keeps the thumbstick (today's rule, as on the base; no game window keeps it on a touch phone: WAVE_hc-dock-o1.md)",
				table.concat(soft, "; "))
		end
	end
	S.hc_o1_floor_back = guarded("hc_o1_floor_back", function()
		-- the window closes: the old floor and the corner are back
		at(640, 360, true, "o1 floor back", function(tag)
			send(ONE)
			local before = toasts()
			if not T.check(#before == 1, tag .. ": (setup) the toast shows in its corner before any window opens", toastTexts()) then
				return
			end
			local corner = before[1].Rect
			drain()
			if not openWindow(tag, WINDOWS[1]) then
				return
			end
			send(TWO)
			-- the positive control: with the thumbstick hidden the column itself reaches the room under the old floor: an older
			-- toast stands there (the newest alone could run past it before: it is kept whole, the soft floor's rule)
			local floor, list = oldFloor(), toasts()
			local lowest = list[#list]
			if lowest ~= nil and lowest.Card:GetAttribute("SlimHome") ~= nil then
				-- (lane hc-toast33, owner decision 39 part 1) on a short landscape phone the two are the dock-home line plus one
				-- waiting (one line at a time): the line under the menu tiles, in the room the hidden thumbstick leaves
				T.check(#list == 1 and lowest.Card:GetAttribute("SlimHome") == "dock",
					tag .. fmt(": (decision 39) with the thumbstick hidden the dock-home line shows (one line, the other waits; the old floor y %.0f)", floor), toastTexts())
			else
				T.check(#list >= 2 and lowest ~= nil and lowest.Rect.B > floor + 0.5,
					tag .. fmt(": with the thumbstick hidden the column uses the room under the old floor (y %.0f): two toasts, the lower one past it", floor), toastTexts())
			end
			closeAll()
			T.check(GuiService.TouchControlsEnabled == true, tag .. ": the window closed, the thumbstick and jump button are back", tostring(GuiService.TouchControlsEnabled))
			drain()
			send(ONE)
			local after = toasts()
			if T.check(#after == 1, tag .. ": the next toast shows", toastTexts()) then
				local r = after[1].Rect
				T.check(math.abs(r.X - corner.X) <= 0.5 and math.abs(r.Y - corner.Y) <= 0.5 and math.abs(r.R - corner.R) <= 0.5 and math.abs(r.B - corner.B) <= 0.5,
					tag .. ": the next toast is back in its corner (where it stood before the window opened)", fmt("now %s, before %s", show(r), show(corner)))
			end
			keysClear(tag, "the window closed")
		end)
		for _, s in ipairs(PHONES) do
			-- no window open: the floor is the thumbstick's
			at(s[1], s[2], true, "o1 floor, no window", function(tag)
				T.check(#dockHolders() == 0 and GuiService.TouchControlsEnabled == true, tag .. ": (setup) no window docked, the thumbstick shows")
				send(DUMP_FOUR)
				keysClear(tag, "no window")
			end)
			-- a docked window that leaves the thumbstick up (nothing calls SetTouchHidden for a bare NeonKit.Dock frame); its
			-- toasts' rectangles are also pinned to the base's (hc_o1_not_elsewhere: today's floor kept)
			at(s[1], s[2], true, "o1 floor, a dock that keeps the thumbstick", function(tag)
				withBareDock(tag, function()
					send(DUMP_FOUR)
					keysClear(tag, "a dock that keeps the thumbstick", true)
				end)
			end)
		end
		-- (hc-pins T8a, minor 52) the same dock at 780x360 and 800x360, where the O1 follow-up (owner decision 21) stands the
		-- column under the menu tiles: only while the foot is free (NotifyController: `not best and footFree()`). Beside a
		-- bare frame the size of the Care window's (600 x 820) the thumbstick stays up, so the foot is not free and no toast
		-- stands in the column under the tiles
		for _, s in ipairs({ { 780, 360 }, { 800, 360 } }) do
			at(s[1], s[2], true, "o1 floor, a dock that keeps the thumbstick", function(tag)
				withBareDock(tag, function()
					send(DUMP_FOUR)
					local tiles = menuTiles()
					local under = {}
					for _, t in ipairs(toasts()) do
						if underTiles(t, tiles) then
							under[#under + 1] = fmt("'%s' %s", t.Text, show(t.Rect))
						end
					end
					T.check(#tiles >= 2 and #under == 0, tag .. ": no toast in the column under the tiles (the foot is not free)",
						fmt("%d tiles; %s", #tiles, table.concat(under, "; ")))
					keysClear(tag, "a dock that keeps the thumbstick", true)
				end, 600, 820)
			end)
		end
		KC.flushErrors("hc_o1_floor_back")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o1_not_elsewhere
	------------------------------------------------------------------------------------------------------------------
	-- (C7 review) a ring fight sent the way BattleService sends it (smoke_pt_a.lua newBattle): -> { start, finish } or nil
	local function petTeam(count)
		local PetCatalog = shared("PetCatalog")
		local out, kinds = {}, {}
		for _, def in ipairs(PetCatalog and PetCatalog.Pets or {}) do
			local sp = type(def.Special) == "table" and def.Special.Kind or nil
			if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
				kinds[sp] = true
				out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = 30 + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
				if #out >= count then
					break
				end
			end
		end
		return out
	end
	local function ringBattle(round)
		local Sim, BCat = shared("BattleSim"), shared("BattleCatalog")
		if not Sim or not BCat then
			return nil
		end
		local me = lp.UserId
		local id = "hco1_ring_" .. tostring(round)
		local spec = BCat.ChampionTeam(round, 7)
		local ch = spec.Champion or {}
		local sim = Sim.new({ Mode = "Ring", Seed = 11, Id = id, Zone = { X = 44, Z = 44 }, TimeLimit = 90, Round = round,
			Teams = { { Owner = me, Side = 1, Pets = petTeam(3) }, spec } })
		if not sim then
			return nil
		end
		local d = {}
		function d.start()
			local p = sim:Describe()
			p.BattleId = id
			p.Zone = { CFrame = CFrame.new(0, 200, 0), Size = Vector3.new(p.Zone.X, 30, p.Zone.Z), X = p.Zone.X, Z = p.Zone.Z }
			p.Names = { [tostring(me)] = lp.Name }
			p.Side, p.Spectator, p.T = 1, false, sim:Time()
			p.Ring = { Round = round, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
			lp:SetAttribute("InBattle", id)
			KC.toClient("BattleState", "Start", p, id)
			for _ = 1, 3 do
				sim:Step(0.1)
				local snap = sim:Snapshot()
				snap.BattleId = id
				KC.toClient("BattleState", "Snapshot", snap, id)
				KC.advance(0.1)
			end
		end
		function d.finish()
			KC.toClient("BattleState", "End", { BattleId = id, Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Forfeit", Round = round,
				Rewards = { Won = false, Final = true, Round = round, Cash = 0, Xp = 0, Run = { Wins = 0, Cash = 0, Xp = 0, Tokens = 0, Round = round, Start = 1, Best = 12 } } }, id)
			KC.advance(0.1)
			lp:SetAttribute("InBattle", nil)
			KC.advance(4)
			local bg = pg():FindFirstChild("NimbusBattle")
			local okButton = bg and bg:FindFirstChild("OkButton", true)
			if okButton and shown(okButton) then
				Mock.Click(okButton)
			end
			KC.advance(0.5)
		end
		return d
	end
	-- the record's lines of the toasts shown now
	local function rows(case, out)
		local list = toasts()
		out[#out + 1] = fmt("%s | %d toasts", case, #list)
		for i, t in ipairs(list) do
			out[#out + 1] = fmt("%s | toast %d %.1f,%.1f %.1fx%.1f '%s'", case, i, t.Rect.X, t.Rect.Y, t.Rect.R - t.Rect.X, t.Rect.B - t.Rect.Y, t.Text)
		end
	end
	-- two line lists: equal? and the first differences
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
	S.hc_o1_not_elsewhere = guarded("hc_o1_not_elsewhere", function()
		local lines = {}
		local LEVEL_UP = "Stormfang reached Lv 5! Power 101, Health 573, Speed 273"
		-- a keyboard at PC sizes: no window, then the Pet Index docked
		for _, s in ipairs({ { 1280, 720 }, { 1920, 1080 } }) do
			at(s[1], s[2], false, "o1 not elsewhere, PC", function(tag)
				send(DUMP_FOUR)
				rows(tag .. " no window", lines)
				drain()
				WINDOWS[1][2]()
				KC.advance(1.5)
				T.check(#dockHolders() >= 1, tag .. ": (setup) the Pet Index is docked")
				send(DUMP_FOUR)
				rows(tag .. " the Pet Index", lines)
			end)
		end
		-- a touch tablet (not a phone) with the Pet Index docked; portrait phones with a window (a bottom sheet)
		for _, s in ipairs({ { 1024, 768, 1 }, { 390, 844, 1 }, { 360, 640, 3 } }) do
			at(s[1], s[2], true, "o1 not elsewhere, " .. (s[1] > s[2] and "touch tablet" or "portrait"), function(tag)
				local win = WINDOWS[s[3]]
				win[2]()
				KC.advance(1.5)
				T.check(#dockHolders() >= 1, tag .. ": (setup) " .. win[1] .. " is docked")
				send(DUMP_FOUR)
				rows(tag .. " " .. win[1], lines)
			end)
		end
		-- a docked window that leaves the thumbstick up keeps today's floor (PLAN 4b: the rule holds only where it is hidden)
		for _, s in ipairs(PHONES) do
			at(s[1], s[2], true, "o1 not elsewhere, a dock that keeps the thumbstick", function(tag)
				withBareDock(tag, function()
					send(DUMP_FOUR)
					rows(tag, lines)
				end)
			end)
		end
		-- a ring fight on a short landscape phone (TOASTFIGHT's strip)
		for _, s in ipairs({ { 640, 360 }, { 844, 390 } }) do
			at(s[1], s[2], true, "o1 not elsewhere, ring fight", function(tag)
				local b = ringBattle(1)
				if not T.check(b ~= nil, tag .. ": (setup) a ring fight") then
					return
				end
				b.start()
				KC.advance(0.6)
				KC.toClient("Notify", LEVEL_UP, "good", 4)
				KC.advance(1)
				rows(tag .. " level-up", lines)
				b.finish()
			end)
		end
		T.check(#lines >= 22, "o1 not elsewhere: (setup) every case wrote its rows", tostring(#lines))
		if recordMode() then
			local ok, how = writeScratch(lines)
			T.check(false, "o1 not elsewhere: " .. (ok and ("recorded to " .. how .. ", not compared") or how), fmt("%d lines", #lines))
			return
		end
		local want = readLines(RECORD)
		if not T.check(want ~= nil and #want > 0, "o1 not elsewhere: (same as base) the base record hc_dock_o1_base.txt exists", "taken on the lane's base by record mode, never by a check") then
			return
		end
		local ok, how = sameLines(want, lines)
		T.check(ok, "o1 not elsewhere: same as base: the toast rectangles on PC sizes, a touch tablet, portrait and a ring fight equal the base record (green on 1fe29edd by design)", how)
		-- (the pin can fail) a copy of the record with one rectangle moved 3 px
		local copy, moved = {}, false
		for i, line in ipairs(want) do
			local a, x, b = line:match("^(.- toast %d+ )(%-?%d+%.%d)(,.*)$")
			if a and not moved then
				copy[i] = a .. fmt("%.1f", tonumber(x) + 3) .. b
				moved = true
			else
				copy[i] = line
			end
		end
		T.check(moved and not (sameLines(copy, want)), "o1 not elsewhere: (the pin can fail) a copy of the record with one rectangle moved 3 px reads as different")
		KC.flushErrors("hc_o1_not_elsewhere")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_o1_pta_dock_case (pta_toast_clear's 640x360 dock case, re-homed in the phone world)
	------------------------------------------------------------------------------------------------------------------
	-- smoke_pt_a.lua checkClear, word for word
	local function checkClear(tag, what, obstacle)
		local list = toasts()
		T.check(#list >= 1, tag .. ": at least the newest toast shows (" .. what .. ")", tostring(#list))
		local vp = Mock.Viewport
		local bad, out = {}, {}
		for _, t in ipairs(list) do
			local r = rect(t.Card)
			if overlap(r, obstacle) then
				bad[#bad + 1] = show(r)
			end
			if r.X < -0.5 or r.R > vp.X + 0.5 or r.Y < -0.5 or r.B > vp.Y + 0.5 then
				out[#out + 1] = show(r)
			end
		end
		T.check(#bad == 0, tag .. ": no toast over the " .. what, table.concat(bad, "; ") .. " | " .. what .. " " .. show(obstacle))
		T.check(#out == 0, tag .. ": every toast inside the screen (" .. what .. ")", table.concat(out, "; "))
	end
	S.hc_o1_pta_dock_case = guarded("hc_o1_pta_dock_case", function()
		for _, s in ipairs(PHONES) do
			local label = "o1 pta dock case: toasts vs docked window and menu tiles" .. (s[1] == 640 and " (same as base: green on 1fe29edd too)" or "")
			at(s[1], s[2], true, label, function(tag)
				local menu = pg():FindFirstChild("NimbusMenu")
				local column = menu and menu:FindFirstChild("MenuColumn", true)
				T.check(column ~= nil and shown(column), tag .. ": (setup) the menu tiles show")
				-- the Index opened as a player opens it: a tap on its tile
				local entry = column and column:FindFirstChild("Entry_Index", true)
				local button = entry and entry:FindFirstChild("MenuButton_Index", true)
				if not T.check(button ~= nil and button:IsA("GuiButton") and shown(button), tag .. ": (setup) the Index tile's button shows") then
					return
				end
				Mock.Click(button)
				KC.advance(2.5)
				local docks = dockHolders()
				if not T.check(#docks >= 1 and GuiService.TouchControlsEnabled == false, tag .. ": (setup) the tap docked the Pet Index and hid the thumbstick",
					fmt("%d docks, TouchControlsEnabled %s", #docks, tostring(GuiService.TouchControlsEnabled))) then
					return
				end
				send(DUMP_FOUR)
				checkClear(tag, "docked window", docks[1].Box)
				for _, d in ipairs(column and column:GetDescendants() or {}) do
					if d:IsA("GuiObject") and d.Name:sub(1, 6) == "Entry_" and shown(d) then
						checkClear(tag, d.Name, rect(d))
					end
				end
				if s[1] == 640 then
					-- (a "same as base" part proves it can fail) one changed rectangle: the window's box moved onto the first toast
					-- (its size kept) reads as a toast over the window, by checkClear's own test
					local first, box = toasts()[1], docks[1].Box
					local hit = 0
					if first then
						local planted = { X = first.Rect.X, Y = first.Rect.Y, R = first.Rect.X + (box.R - box.X), B = first.Rect.Y + (box.B - box.Y) }
						for _, t in ipairs(toasts()) do
							if overlap(rect(t.Card), planted) then
								hit = hit + 1
							end
						end
					end
					T.check(hit >= 1, tag .. ": (the case can fail) the window's box moved onto a toast reads as a toast over the docked window", tostring(hit))
				end
			end)
		end
		KC.flushErrors("hc_o1_pta_dock_case")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
