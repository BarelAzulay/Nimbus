-- smoke_hc_windows.lua: the held-calls lane `hc-windows` (C12, C14, C38, C50, I12; wave 1b, .superpowers/held-calls/PLAN.md
-- section 4, lane hc-windows). Both worlds (ARGS.context picks the half; the phone world loads the client half); registered
-- on its own hc(...) line in tools/smoke.py.
--   hc_i12_near_cards      (server) I12: every home's name card (LobbyBuilder's "Nameplate" on a NameplateAnchor) shows
--                          within 32 studs only (MaxDistance 32, was 100) and is marked for the client's phone fit (the
--                          tag NC_HomePlate, BaseWidth 460, BaseHeight 110); the lobby's other tags keep their ranges
--                          (the gate card 55, the price boards 60, the trove 80, its Join sign 60, the pet name tags
--                          120) and none of them took 32
--   hc_c38_flag_icon       (client) C38: PixelIcon.Bitmaps.flag is 9 rows of 9; the Stats window's "Matches played" tile
--                          draws the icon named "flag" in one ink, the same as the Victories (trophy) and Win rate
--                          (target) tiles beside it; no Stats tile draws "mountain" (it stays the Earth / Obby icon:
--                          its own colours kept), at 1280x720 and on an 844x390 touch phone
--   hc_c12_no_lone_rail    (phone world) C12: the Store switched off (one tab, Eggs) at 1920x1080, 1280x720, 1024x768,
--                          844x390, 640x360 and 390x844: no rail and no tab button shown, the first machine card's left
--                          edge within 24 px of the window's inner left edge (the wood frame's inside), the body clear of
--                          the header; PC / Compact: the Fast hatch switch inside the header's navy band, clear of the
--                          title and the balances, >= 44 px tall, and a tap on it sets FastHatch; phones: no Fast hatch
--                          switch in the Shop; 844x390: two token machines wholly in view beside the Secret card;
--                          1024x768: the Celestial card whole; portrait: the body starts under the header (no tab row).
--                          With a gem pack created (two tabs, Eggs + Gems) the rail is back. Store on: the five tabs'
--                          boxes are the base's (pinned numbers, held-calls dab6f662) at every size. (fix round 1) Store
--                          off at 760x560 (desktop, a window under 934 design px): the switch still clear of the Gems
--                          pill; 1920x1080: navy shows above the switch's wood edge (C12_A). (fix round 2) At every desktop
--                          size the switch's plank is 52 design px with navy above and below its wood edge; its tap target
--                          (the plank, or under Compact's 0.8 the clear FastHit over it) is >= 44 px and toggles
--   hc_c14_fuse_confirm    (phone world) C14: in Mix a tap on FUSE! sends nothing and opens the stone confirm "Fuse these
--                          two?" naming both parents ("Used up"), the hybrid and its rarity ("You get") and its level
--                          ("Starts at": Lv = the parents' mean, the server's rule); "Not yet", Escape and a tap on the
--                          shade close it with no call and nothing pending (FUSE! reads FUSE! and is live, the slots keep
--                          their colours); "Fuse!" sends Fusion("Mix", body, style, moves) exactly once, a second tap on it
--                          or on FUSE! sends nothing more; FusionController.Close() hides it; Upgrade fires at once (no
--                          confirm). PC: the box 690x356 design px, centred, the window dimmed. 844x390, 640x360 and
--                          390x844 (touch, real widths): every row whole (wrapped inside its line, >= 14 px), both buttons
--                          >= 44 px, a list that scrolls holds Fuse! as "Read all" until it is scrolled to its end. The
--                          two longest finish names of the catalog wrap in "Used up" and never cut, the box grows.
--                          (fix round 1) Both buttons' wood edges end above the sign's lip at every size; a fast double
--                          tap on FUSE! (its second tap on the shade over it) leaves the confirm up, while Escape closes
--                          it at once. (fix round 2) The second tap on Not yet or on the confirm's Fuse! does nothing
--                          either (Fuse! sends once 0.4 s later); on PC the header stays lit (the shade and the centred
--                          box under it, as C14_A) and a tap on its UPGRADE tab closes the sign; a phone's shade keeps
--                          the whole window; the box sits on a whole screen px and every row's text is centred
--   hc_c50_one_dialog_box  (phone world) C50: at 640x360 and 667x375 (touch, real widths) all six NPCs' dialog cards share
--                          the left edge (the 20 px touch edge) and the width (within 2 px), the menu column steps aside
--                          while one is open and is back after it closes, every name plank is one row and whole; Professor
--                          Axolotl's plank reads "PROF. AXOLOTL" while his world name tag keeps "Professor Axolotl"; at
--                          1280x720 (desktop) his plank is one row too. (fix round 2) At 640x360 and 667x375 the six plank
--                          names draw at one size (TextScaled at real widths); a PC plank keeps its own (max 28)
--   hc_i12_phone_scale     (phone world) I12: a home's name card (the server's, cloned as a client has it) is 368x88 px on
--                          a 390x844 and an 844x390 touch phone (its plate under the 0.8 ReadScale, its texts whole at
--                          real widths), 460x110 at 1280x720 (desktop), and still 368x88 after a claim and a free (the
--                          server writing its texts, its plate and its gui size again); (fix round 1) a card whose Plate
--                          arrives after its tag is drawn x0.8 once the Plate is there
-- Each scenario fails on held-calls dab6f662 (evidence: .superpowers/held-calls/evidence/hc-windows/red_on_base.log); the
-- parts that pin what must not change pass there too. Plain Lua 5.1 syntax only. Deterministic: mock clock only; the
-- viewport, the input, the Config switches, the profile and the windows are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

----------------------------------------------------------------------------------------------------------------------
-- server world
----------------------------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local CS = game:GetService("CollectionService")

	-- the other lobby tags and their ranges (studs), as on held-calls dab6f662 (LobbyBuilder's newTag calls)
	local OTHER_RANGES = { GateTag = 55, PriceBillboard = 60, TroveBillboard = 80, JoinBillboard = 60, NameTag = 120 }

	S.hc_i12_near_cards = guarded("hc_i12_near_cards", function()
		local lobby = workspace:FindFirstChild("NimbusLobby")
		local spots = (K.W and K.W.lobbyInfo and K.W.lobbyInfo.Spots) or {}
		if not T.check(lobby ~= nil and next(spots) ~= nil, "near cards: (setup) the lobby and its spots are built") then
			return
		end
		local homes, wrong, unmarked = 0, {}, {}
		for _, d in ipairs(lobby:GetDescendants()) do
			if d:IsA("BillboardGui") and d.Name == "Nameplate" and d.Parent and d.Parent.Name == "NameplateAnchor" then
				homes = homes + 1
				if d.MaxDistance ~= 32 then
					wrong[#wrong + 1] = fmt("%s %s", d.Parent.Parent and d.Parent.Parent.Name or "?", tostring(d.MaxDistance))
				end
				if not CS:HasTag(d, "NC_HomePlate") or d:GetAttribute("BaseWidth") ~= 460 or d:GetAttribute("BaseHeight") ~= 110 then
					unmarked[#unmarked + 1] = fmt("%s tag=%s base=%s x %s", d.Parent.Parent and d.Parent.Parent.Name or "?", tostring(CS:HasTag(d, "NC_HomePlate")),
						tostring(d:GetAttribute("BaseWidth")), tostring(d:GetAttribute("BaseHeight")))
				end
			end
		end
		local spotPlates = 0
		for _, info in pairs(spots) do
			if typeof(info.Nameplate) == "Instance" then
				spotPlates = spotPlates + 1
			end
		end
		T.check(homes >= 1 and homes == spotPlates, "near cards: (setup) every spot's name card is a Nameplate on its NameplateAnchor",
			fmt("%d on anchors, %d spots with one", homes, spotPlates))
		T.check(#wrong == 0, "near cards: every home's name card shows within 32 studs only (MaxDistance 32, was 100)", table.concat(wrong, "; "))
		T.check(#unmarked == 0, "near cards: every home's name card is marked for the client's phone fit (tag NC_HomePlate, BaseWidth 460, BaseHeight 110)",
			table.concat(unmarked, "; "))
		local others, took = {}, {}
		for _, d in ipairs(lobby:GetDescendants()) do
			if d:IsA("BillboardGui") and not (d.Name == "Nameplate" and d.Parent and d.Parent.Name == "NameplateAnchor") then
				local want = OTHER_RANGES[d.Name]
				if want and d.MaxDistance ~= want then
					others[#others + 1] = fmt("%s %s (want %d)", d.Name, tostring(d.MaxDistance), want)
				end
				if d.MaxDistance == 32 then
					took[#took + 1] = d:GetFullName()
				end
			end
		end
		T.check(#others == 0, "near cards: the lobby's other tags keep their ranges (gate card 55, price boards 60, trove 80, Join 60, pet name tags 120)",
			table.concat(others, "; "))
		T.check(#took == 0, "near cards: no other lobby tag took the home card's 32 studs", table.concat(took, "; "):sub(1, 400))
		K.flushErrors("hc_i12_near_cards")
	end)

	return S
end

----------------------------------------------------------------------------------------------------------------------
-- client world (and the phone world)
----------------------------------------------------------------------------------------------------------------------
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
	local function server(path)
		return req(ROOTS.server .. "/" .. path)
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
	local function inside(a, b, slack)
		slack = slack or 0.5
		return a.X >= b.X - slack and a.Y >= b.Y - slack and a.R <= b.R + slack and a.B <= b.B + slack
	end
	local function apart(a, b)
		return a.R <= b.X + 0.5 or b.R <= a.X + 0.5 or a.B <= b.Y + 0.5 or b.B <= a.Y + 0.5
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
	-- the part of the screen an object can show in: its box cut by every clipping frame above it (a ScrollingFrame, a frame
	-- with ClipsDescendants) up to `stop`
	local function viewOf(obj, stop)
		local r = { X = -math.huge, Y = -math.huge, R = math.huge, B = math.huge }
		local cur = obj.Parent
		while cur and cur ~= stop and not cur:IsA("LayerCollector") do
			if cur:IsA("ScrollingFrame") or (cur:IsA("GuiObject") and cur.ClipsDescendants) then
				local c = rect(cur)
				r = { X = math.max(r.X, c.X), Y = math.max(r.Y, c.Y), R = math.min(r.R, c.R), B = math.min(r.B, c.B) }
			end
			cur = cur.Parent
		end
		return r
	end
	-- Theme.Measure at real widths for one-line texts (the mock's is a flat 0.5 em): the screens then fit their words as in
	-- Roblox. Returns the function that puts the mock's back (smoke_hc_hud.lua's measureReal)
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
	-- the face a label draws: a FontFace label's .Font reads Unknown, so its role's font (Theme.FontOf); RealWidth knows
	-- no "Unknown" and the checks below would fall back to the mock's own widths
	local function fontOf(label)
		local Theme = shared("Theme")
		local ok, f = pcall(function()
			return Theme and Theme.FontOf and Theme.FontOf(label)
		end)
		return (ok and f) or label.Font
	end
	-- a label's widest line at its real width against its box (padding counted): one line, or each word of a wrapped one
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local size = label.TextSize * k
		local text = tostring(label.Text)
		local Theme = shared("Theme")
		if Theme and Theme.CapsRoles and label:GetAttribute("Role") and Theme.CapsRoles[label:GetAttribute("Role")] then
			text = Theme.Caps(text)
		end
		local widest = text
		if label.TextWrapped then
			widest = ""
			for word in text:gmatch("%S+") do
				local a = SmokeCommon.RealWidth(word, size, fontOf(label), true) or 0
				local b = SmokeCommon.RealWidth(widest, size, fontOf(label), true) or 0
				if a > b then
					widest = word
				end
			end
		end
		local w = SmokeCommon.RealWidth(widest, size, fontOf(label), true) or label.TextBounds.X
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", widest, w, inner)
	end
	-- a wrapped label's text height at real widths (greedy word wrap in its box, one TextSize a line), screen px -> h, rows
	local function wrappedH(label)
		local k = scaleOf(label)
		local size = label.TextSize * k
		local room = label.AbsoluteSize.X
		local lines, line = 1, ""
		for word in tostring(label.Text):gmatch("%S+") do
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and (SmokeCommon.RealWidth(try, size, fontOf(label), true) or 0) > room then
				lines, line = lines + 1, word
			else
				line = try
			end
		end
		return lines * size * (tonumber(label.LineHeight) or 1), lines
	end

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController",
			"Controllers/FusionController", "Controllers/NpcController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		local PP = client("UI/PetPicker")
		if PP and type(PP.Close) == "function" then
			pcall(PP.Close)
		end
		KC.advance(0.4)
	end
	-- runs fn(tag) at a screen size and input in the lobby (no match, no battle, no party, every window closed); `real`:
	-- with Theme.Measure at real widths from before the screen changes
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
		closeAll()
		KC.advance(1.2)
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		closeAll()
		if restore then
			restore()
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	------------------------------------------------------------------------------------------------------------------
	-- C38: the checkered finish flag on "Matches played"
	------------------------------------------------------------------------------------------------------------------
	-- the shown ink colours of a hosted PixelIcon (the cells' fills) under `host`
	local function inks(host)
		local set, list = {}, {}
		for _, d in ipairs(host and host:GetDescendants() or {}) do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and d.AbsoluteSize.X > 0 then
				local key = d.BackgroundColor3:ToHex()
				if not set[key] then
					set[key] = true
					list[#list + 1] = key
				end
			end
		end
		table.sort(list)
		return list
	end

	S.hc_c38_flag_icon = guarded("hc_c38_flag_icon", function()
		local PixelIcon = shared("PixelIcon")
		local MC = client("Controllers/MenuController")
		if not T.check(PixelIcon and type(PixelIcon.Bitmaps) == "table" and MC and type(MC.Open) == "function", "flag icon: (setup) PixelIcon and MenuController") then
			return
		end
		local bmp = PixelIcon.Bitmaps.flag
		local rows, bad = 0, {}
		for row in tostring(bmp or ""):gmatch("[^/]+") do
			rows = rows + 1
			if #row ~= 9 or row:find("[^#%.]") then
				bad[#bad + 1] = row
			end
		end
		T.check(type(bmp) == "string" and rows == 9 and #bad == 0, "flag icon: PixelIcon.Bitmaps.flag is 9 rows of 9 ('#' and '.')", tostring(bmp))
		T.check(PixelIcon.Art == nil or PixelIcon.Art.flag == nil, "flag icon: the flag is a one-ink glyph (no sheet art of its own)")
		T.check(type(PixelIcon.Bitmaps.mountain) == "string" and type(PixelIcon.Art) == "table" and PixelIcon.Art.mountain ~= nil,
			"flag icon: the brown mountain stays (the Earth / Obby icon, its own colours)")
		for _, view in ipairs({ { 1280, 720, false }, { 844, 390, true } }) do
			at(view[1], view[2], view[3], "flag icon", function(tag)
				MC.Open("Stats")
				KC.advance(1.5)
				local menu = pg():FindFirstChild("NimbusMenu")
				local win = menu and menu:FindFirstChild("Window_Stats", true)
				if not T.check(win ~= nil and shown(win), tag .. ": (setup) the Stats window opens") then
					return
				end
				local function iconOf(id)
					local tile = win:FindFirstChild("Tile_" .. id, true)
					local chip = tile and tile:FindFirstChild("Chip")
					return chip and chip:FindFirstChild("Icon"), tile
				end
				local matches, tile = iconOf("Matches")
				local wins = iconOf("Wins")
				local rate = iconOf("WinRate")
				if not T.check(matches ~= nil and wins ~= nil and rate ~= nil and shown(tile), tag .. ": (setup) the Matches, Victories and Win rate tiles with their icons") then
					return
				end
				T.eq(matches:GetAttribute("PixelIcon"), "flag", tag .. ": the 'Matches played' tile draws the flag icon")
				local mi, wi, ri = inks(matches), inks(wins), inks(rate)
				T.check(#mi == 1 and #wi == 1 and mi[1] == wi[1] and mi[1] == ri[1], tag .. ": the flag is one ink, the trophy's and the target's",
					fmt("flag %s, trophy %s, target %s", table.concat(mi, " "), table.concat(wi, " "), table.concat(ri, " ")))
				local mountains = {}
				for _, d in ipairs(win:GetDescendants()) do
					if d.Name:sub(1, 5) == "Tile_" then
						local chip = d:FindFirstChild("Chip")
						local icon = chip and chip:FindFirstChild("Icon")
						if icon and icon:GetAttribute("PixelIcon") == "mountain" then
							mountains[#mountains + 1] = d.Name
						end
					end
				end
				T.check(#mountains == 0, tag .. ": no Stats tile draws the mountain", table.concat(mountains, ", "))
			end)
		end
		KC.flushErrors("hc_c38_flag_icon")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C12: no tab rail while the Shop has one tab
	------------------------------------------------------------------------------------------------------------------
	-- Store on: the five tabs' boxes (screen px, "Name x,y wxh" in rail order) on held-calls dab6f662
	local RAIL_ON = {
		["1920x1080"] = "Eggs 208,206 224x80; Gems 208,298 224x80; Packs 208,434 224x80; Passes 208,526 224x80; Boosts 208,618 224x80",
		["1280x720"] = "Eggs 128,159 90x64; Gems 128,232 90x64; Packs 128,341 90x64; Passes 128,415 90x64; Boosts 128,488 90x64",
		["1024x768"] = "Eggs 103,163 90x64; Gems 103,236 90x64; Packs 103,345 90x64; Passes 103,419 90x64; Boosts 103,492 90x64",
		["844x390"] = "Eggs 20,115 104x48; Gems 20,169 104x48; Packs 20,223 104x48; Passes 20,277 104x48; Boosts 20,331 104x48",
		["640x360"] = "Eggs 20,113 104x44; Gems 20,162 104x44; Packs 20,211 104x44; Passes 20,260 104x44; Boosts 20,309 104x44",
		["390x844"] = "Eggs 20,183 64x56; Gems 92,183 64x56; Packs 163,183 64x56; Passes 235,183 64x56; Boosts 306,183 64x56",
	}
	-- (fix round 1) 760x560 (desktop): a PC-layout window under 934 design px wide, where the header's Fast hatch switch
	-- met the Gems pill; Store off only (the five-tab rail's boxes are pinned at the six sizes above it)
	local SHOP_SIZES = { { 1920, 1080, false }, { 1280, 720, false }, { 1024, 768, false }, { 844, 390, true }, { 640, 360, true }, { 390, 844, true },
		{ 760, 560, false, "off" } }
	local TOKEN_CARDS = { "Cloud", "Storm", "Sky", "Celestial" }

	S.hc_c12_no_lone_rail = guarded("hc_c12_no_lone_rail", function()
		local Shop = client("Controllers/ShopController")
		local CSet = client("ClientSettings")
		local Config = shared("Config")
		if not T.check(Shop and type(Shop.Open) == "function" and type(Shop.Layout) == "function" and CSet and Config and type(Config.Store) == "table"
			and type(Config.Gems) == "table", "lone rail: (setup) ShopController, ClientSettings, Config.Store / Gems") then
			return
		end
		local MPS = game:GetService("MarketplaceService")
		local saved = { Enabled = Config.Store.Enabled, Gems = {}, Preview = lp:GetAttribute("StorePreview"), Info = MPS.GetProductInfo, Fast = CSet.Get("FastHatch") }
		for i, p in ipairs(Config.Gems.Products) do
			saved.Gems[i] = p.Id
			p.Id = 0
		end
		lp:SetAttribute("StorePreview", nil)
		MPS.GetProductInfo = function()
			return { PriceInRobux = 49 }
		end
		local function win()
			local g = pg():FindFirstChild("NimbusShop")
			return g and g:FindFirstChild("ShopWindow")
		end
		local function reopen()
			Shop.Close()
			KC.advance(0.3)
			if type(Shop._S) == "table" then
				Shop._S.Tab = nil
			end
			local ok = Shop.Open({ Tab = "Eggs" })
			KC.advance(0.8)
			return ok
		end
		-- the shown tab buttons, top to bottom / left to right
		local function tabs()
			local list = {}
			for _, d in ipairs(win() and win():GetDescendants() or {}) do
				if d:IsA("TextButton") and d.Name:sub(1, 4) == "Tab_" and shown(d) then
					list[#list + 1] = d
				end
			end
			table.sort(list, function(a, b)
				local pa, pb = a.AbsolutePosition, b.AbsolutePosition
				if math.abs(pa.Y - pb.Y) > 1 then
					return pa.Y < pb.Y
				end
				return pa.X < pb.X
			end)
			return list
		end
		local okRun, errRun = pcall(function()
			for _, s in ipairs(SHOP_SIZES) do
				at(s[1], s[2], s[3], "lone rail", function(tag)
					local key = s[1] .. "x" .. s[2]
					local layout
					if s[4] ~= "off" then
						-- Store on: the five-tab rail exactly as before this lane
						Config.Store.Enabled = true
						T.check(reopen() == true and win() ~= nil and win().Visible, tag .. ": (on) the Shop opens")
						local list, boxes, names = tabs(), {}, {}
						for i, b in ipairs(list) do
							local r = rect(b)
							boxes[i] = fmt("%s %.0f,%.0f %.0fx%.0f", b.Name:sub(5), r.X, r.Y, r.R - r.X, r.B - r.Y)
							names[i] = b.Name:sub(5)
						end
						T.eq(table.concat(names, ","), "Eggs,Gems,Packs,Passes,Boosts", tag .. ": (on) the five tabs")
						local got = table.concat(boxes, "; ")
						T.check(RAIL_ON[key] ~= nil and got == RAIL_ON[key], tag .. ": (on) the five tabs' boxes are held-calls dab6f662's", got .. " | pinned " .. tostring(RAIL_ON[key]))
						layout = Shop.Layout()
						if layout == "PC" or layout == "Compact" then
							local fast, rail = win():FindFirstChild("FastHatch", true), win():FindFirstChild("Rail")
							T.check(fast ~= nil and rail ~= nil and shown(fast) and fast:IsDescendantOf(rail) and inside(rect(fast), rect(rail)),
								tag .. ": (on) the Fast hatch switch sits at the rail's foot, as before")
						end
					end

					-- Store off: one tab, no rail
					Config.Store.Enabled = false
					T.check(reopen() == true and win() ~= nil and win().Visible and Shop.Tab() == "Eggs", tag .. ": (off) the Shop opens on Eggs")
					layout = Shop.Layout()
					local w = win()
					local k = scaleOf(w)
					local wr = rect(w)
					local innerL = wr.X + 6 * k
					local rail = w:FindFirstChild("Rail")
					local left = tabs()
					local leftNames = {}
					for i, b in ipairs(left) do
						leftNames[i] = b.Name
					end
					T.check(#left == 0 and not (rail and shown(rail)), tag .. ": (off) no rail and no tab button shown (" .. layout .. ")", table.concat(leftNames, ", "))
					local page = w:FindFirstChild("Page_Eggs", true)
					local first, firstName = math.huge, "none"
					for _, d in ipairs(page and page:GetDescendants() or {}) do
						if d:IsA("GuiObject") and d.Name:sub(1, 9) == "ShopCard_" and shown(d) and d.AbsoluteSize.X > 0 then
							if rect(d).X < first then
								first, firstName = rect(d).X, d.Name
							end
						end
					end
					T.check(first >= innerL - 0.5 and first - innerL <= 24, tag .. ": (off) the first machine card starts within 24 px of the window's inner left edge",
						fmt("%s at %.1f, inner edge %.1f (%.1f px)", firstName, first, innerL, first - innerL))
					local header, body = w:FindFirstChild("Header"), w:FindFirstChild("Body")
					if T.check(header ~= nil and body ~= nil, tag .. ": (setup) the header and the body") then
						local hb = rect(header).B
						T.check(rect(body).Y >= hb - 0.5, tag .. ": (off) the body starts under the header", fmt("body %s, header foot %.1f", show(rect(body)), hb))
						if layout == "Portrait" then
							T.check(rect(body).Y - hb <= 8 * k + 1, tag .. ": (off) portrait: the body starts right under the header (no tab row)",
								fmt("%.1f px under it", rect(body).Y - hb))
						end
					end
					local fast = w:FindFirstChild("FastHatch", true)
					if s[4] == "off" then
						T.check(layout == "PC" or layout == "Compact", tag .. ": (setup) a desktop window (PC or Compact layout)", tostring(layout))
					end
					if layout == "PC" or layout == "Compact" then
						local band = header and header:FindFirstChild("Band")
						if T.check(fast ~= nil and band ~= nil and shown(fast), tag .. ": (off) the Fast hatch switch shows on Eggs") then
							local fr = rect(fast)
							T.check(inside(fr, rect(band)), tag .. ": (off) the Fast hatch switch sits inside the header's navy band", show(fr) .. " in " .. show(rect(band)))
							-- (fix round 1, fix round 2 at every desktop size) as C12_A draws it: the plank is the plan's 52 design px
							-- and navy shows above and below its wood edge (its SignEdge, outside its box) inside the band's face (down
							-- to the band's lip); under Compact's 0.8 the 44 px touch target is a clear FastHit over it (a 55 px plank
							-- filled the band from the frame to the lip)
							local fk = scaleOf(fast)
							T.check(math.abs((fr.B - fr.Y) / fk - 52) <= 0.5, tag .. ": (off) the switch's plank is 52 design px tall (the plan's 224 x 52)",
								fmt("%.1f design px", (fr.B - fr.Y) / fk))
							local edge = fast:FindFirstChild("SignEdge")
							local ew = (edge and edge:IsA("UIStroke")) and edge.Thickness * fk or 0
							local bandLip = band:FindFirstChild("Lip")
							local faceB = (bandLip and shown(bandLip)) and rect(bandLip).Y or rect(band).B
							local above, belowNavy = (fr.Y - ew) - rect(band).Y, faceB - (fr.B + ew)
							T.check(edge ~= nil and above >= (key == "1920x1080" and 1.5 or 1) and belowNavy >= 1, tag .. ": (off) navy shows above and below the switch's wood edge (C12_A)",
								fmt("%.1f px above, %.1f px below (edge %.1f px, band face %.1f..%.1f)", above, belowNavy, ew, rect(band).Y, faceB))
							local title, gems = header:FindFirstChild("Title"), header:FindFirstChild("Balance_Gems")
							T.check(title ~= nil and gems ~= nil and apart(fr, rect(title)) and apart(fr, rect(gems)) and fr.X >= rect(title).R - 0.5,
								tag .. ": (off) ...right of the SHOP title, clear of it and of the balances",
								show(fr) .. " title " .. (title and show(rect(title)) or "-") .. " gems " .. (gems and show(rect(gems)) or "-"))
							-- the tap target: the plank where it is 44 px or more, else the clear FastHit over it (inside the band)
							local hit = fast:FindFirstChild("FastHit")
							local target = (hit and hit:IsA("GuiButton") and shown(hit)) and hit or fast
							local tr = rect(target)
							T.check(tr.B - tr.Y >= 44 - 0.5 and tr.R - tr.X >= 44 - 0.5 and inside(tr, rect(band)) and (target == fast or inside(fr, tr, 0.5)),
								tag .. ": (off) the switch's tap target is >= 44 px tall, in the band, over the whole plank (" .. target.Name .. ")", show(tr))
							CSet.Set("FastHatch", false)
							KC.advance(0.5)
							Mock.Click(target)
							KC.advance(0.6)
							T.check(CSet.Get("FastHatch") == true and fast:GetAttribute("On") == true, tag .. ": (off) a tap on the header's switch turns Fast hatch on",
								tostring(CSet.Get("FastHatch")) .. " / " .. tostring(fast:GetAttribute("On")))
							CSet.Set("FastHatch", false)
							KC.advance(0.5)
						end
					else
						T.check(not (fast and shown(fast)), tag .. ": (off) no Fast hatch switch in the Shop on a phone (the hatch stage's chip is the phone's)")
					end
					-- the token machines wholly in view (inside the window and every clip above them)
					local whole = {}
					for _, id in ipairs(TOKEN_CARDS) do
						local card = page and page:FindFirstChild("ShopCard_" .. id, true)
						if card and shown(card) then
							local r = rect(card)
							if inside(r, viewOf(card, w)) and inside(r, wr) then
								whole[#whole + 1] = id
							end
						end
					end
					if key == "844x390" then
						T.check(#whole >= 2, tag .. ": (off) two token machines wholly in view beside the Secret card", table.concat(whole, ", "))
					elseif key == "1024x768" then
						local celestial = false
						for _, id in ipairs(whole) do
							celestial = celestial or id == "Celestial"
						end
						T.check(celestial, tag .. ": (off) the Celestial card is whole", table.concat(whole, ", "))
					end
					if key == "1280x720" then
						-- a gem pack created: two tabs, so the rail is back (only ONE tab loses it)
						Config.Gems.Products[1].Id = 8391
						reopen()
						local two = tabs()
						local twoNames = {}
						for i, b in ipairs(two) do
							twoNames[i] = b.Name:sub(5)
						end
						T.check(table.concat(twoNames, ",") == "Eggs,Gems" and rail ~= nil and shown(rail), tag .. ": (off, a gem pack created) Eggs and Gems on the rail, the rail shown",
							table.concat(twoNames, ","))
						Config.Gems.Products[1].Id = 0
					end
				end)
			end
		end)
		Shop.Close()
		Config.Store.Enabled = saved.Enabled
		for i, p in ipairs(Config.Gems.Products) do
			p.Id = saved.Gems[i] or 0
		end
		lp:SetAttribute("StorePreview", saved.Preview)
		MPS.GetProductInfo = saved.Info
		CSet.Set("FastHatch", saved.Fast == true)
		KC.advance(0.6)
		T.check(okRun, "lone rail: the scenario ran to its end", tostring(errRun))
		KC.flushErrors("hc_c12_no_lone_rail")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C14: the stone confirm before FUSE!
	------------------------------------------------------------------------------------------------------------------
	-- key, level, copies (a team of one Pebble Pup: the inputs are never the only team pets)
	local FUSE_FIX = { { "maple_fox", 12, 5 }, { "storm_tabby", 22, 1 }, { "pebble_pup", 8, 4 } }
	local function fusionSnap(extra)
		local pets, levels, discovered, tiers = {}, {}, {}, {}
		for _, f in ipairs(FUSE_FIX) do
			pets[f[1]] = f[3]
			levels[f[1]] = { Level = f[2], Xp = 5 }
			discovered[f[1]] = true
		end
		for key, level in pairs(extra or {}) do
			local base, tier = key:match("^(.-)@(%a+)$")
			tiers[base] = tiers[base] or {}
			tiers[base][tier] = 1
			levels[key] = { Level = level, Xp = 5 }
			discovered[base] = true
		end
		return {
			Tokens = 50000, Pets = pets, Equipped = { "pebble_pup" }, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered, IndexClaimed = {},
			Tutorial = { Step = 1000, Done = true, Gifted = true },
			Cash = 250000, Gems = 5000,
			Home = { Level = 22, Prestige = 1, Stations = { Garden = 1, FusionMachine = 1 }, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = tiers, PetLevels = levels, PetGrowth = {}, Hybrids = {},
			Teams = { Presets = { { "pebble_pup" }, {}, {} }, Active = 1, Slots = 3, Busy = {} },
			Battle = { Trophies = 0, TrialBest = 0, TrialCleared = {}, Raids = 0, RaidBestDamage = 0, PvPWins = 0, PvPLosses = 0, EventPets = {} },
			Ring = { Best = 0, Runs = 0 },
		}
	end
	-- the two longest pet names of the catalog -> body key (Golden), style key (Rainbow)
	local function longestPair()
		local PC = shared("PetCatalog")
		local list = {}
		for _, def in ipairs(PC and PC.Pets or {}) do
			if type(def.Id) == "string" and type(def.Name) == "string" and not def.EventOnly then
				list[#list + 1] = def
			end
		end
		table.sort(list, function(a, b)
			if #a.Name ~= #b.Name then
				return #a.Name > #b.Name
			end
			return a.Id > b.Id
		end)
		return list[1] and (list[1].Id .. "@Golden"), list[2] and (list[2].Id .. "@Rainbow"), list[1], list[2]
	end
	local function petName(key)
		local PC = shared("PetCatalog")
		local base, tier = key:match("^(.-)@(%a+)$")
		base = base or key
		local def = PC and PC.Get and PC.Get(base)
		local name = def and def.Name or base
		return (tier and tier ~= "Normal") and (tier .. " " .. name) or name
	end

	S.hc_c14_fuse_confirm = guarded("hc_c14_fuse_confirm", function()
		local FC = client("Controllers/FusionController")
		local PP = client("UI/PetPicker")
		local State = client("State")
		local Config = shared("Config")
		local Theme = shared("Theme")
		if not T.check(FC and type(FC.Open) == "function" and type(FC.Plan) == "function" and type(FC.Select) == "function" and PP and State and Config,
			"fuse confirm: (setup) FusionController, PetPicker, State") then
			return
		end
		local SIGN = Theme.Sign
		local before = State.Get and State.Get() or nil
		local attrs = { lp:GetAttribute(Config.Attr.Tokens), lp:GetAttribute(Config.Attr.Gems) }
		local function win()
			local g = pg():FindFirstChild("NimbusFusion")
			return g and g:FindFirstChild("Window_Fusion")
		end
		local function find(name, root)
			root = root or win()
			return root and root:FindFirstChild(name, true)
		end
		local function calls(mark)
			return KC.serverCalls("Fusion", mark)
		end
		local function click(o)
			if o then
				Mock.Click(o)
			end
			KC.advance(0.4)
		end
		local function esc()
			Mock.FireSignal(UIS, "InputBegan", Mock.NewInput("Escape", "Keyboard", "Begin"), false)
			KC.advance(0.3)
		end
		local function feed(extra)
			lp:SetAttribute(Config.Attr.Tokens, 50000)
			lp:SetAttribute(Config.Attr.Gems, 5000)
			KC.toClient("ProfileSync", fusionSnap(extra))
			KC.advance(0.3)
		end
		local function openMix(a, b)
			FC.Open("Mix", { Key = a, KeyB = b })
			KC.advance(0.6)
			if PP.IsOpen() then
				PP.Close()
				KC.advance(0.3)
			end
			FC.Select(a, b)
			KC.advance(0.3)
		end
		local function quiet()
			KC.toClient("Fusion", "Result", { Ok = false, Reason = "x", Quiet = true })
			KC.advance(0.3)
		end
		-- every colour the two slot cards show (their faces, lips and edges): the inputs' glow changes them
		local function slotLook()
			local out = {}
			for _, name in ipairs({ "Slot_Body", "Slot_Style" }) do
				local slot = find(name)
				for _, d in ipairs(slot and slot:GetDescendants() or {}) do
					if d:IsA("GuiObject") then
						out[#out + 1] = d.Name .. "=" .. d.BackgroundColor3:ToHex()
					elseif d:IsA("UIStroke") then
						out[#out + 1] = d.Name .. "~" .. d.Color:ToHex()
					end
				end
			end
			return table.concat(out, ";")
		end
		local function parts()
			local confirm = find("FuseConfirm")
			local box = confirm and confirm:FindFirstChild("Box")
			local list = box and box:FindFirstChild("Lines")
			return confirm, box, list, box and box:FindFirstChild("ConfirmFuse", true), box and box:FindFirstChild("CancelFuse", true)
		end
		local function lineOf(list, id)
			local line = list and list:FindFirstChild("Line_" .. id)
			return line, line and line:FindFirstChild("Label"), line and line:FindFirstChild("Text")
		end
		-- the confirm's rows read whole at real widths (each wrapped inside its line, >= 14 px), both buttons >= 44 px,
		-- the box on the screen; a list that scrolls holds Fuse! ("Read all") until it is scrolled to its end
		local function readable(tag)
			local confirm, box, list, yes, no = parts()
			if not T.check(box ~= nil and list ~= nil and yes ~= nil and no ~= nil and shown(box), tag .. ": (setup) the confirm is up") then
				return
			end
			local gui = box:FindFirstAncestorWhichIsA("LayerCollector")
			local screen = { X = 0, Y = 0, R = gui.AbsoluteSize.X, B = gui.AbsoluteSize.Y }
			local b = rect(box)
			T.check(inside(b, screen), tag .. ": the confirm box sits on the screen", show(b))
			-- (fix round 2) the box's corner on a whole screen px: an odd box centred in an even shade sat on a half px at
			-- 390x844, and every edge of the box, its rows and its buttons blurred across two pixel rows
			local bp = box.AbsolutePosition
			T.check(math.abs(bp.X - math.floor(bp.X + 0.5)) < 0.01 and math.abs(bp.Y - math.floor(bp.Y + 0.5)) < 0.01,
				tag .. ": the confirm box sits on a whole screen px", fmt("%.2f, %.2f", bp.X, bp.Y))
			local bad, below, offCentre = {}, false, {}
			local lr = rect(list)
			for _, id in ipairs({ "Used", "Get", "Start" }) do
				local line, lab, text = lineOf(list, id)
				if not (line and lab and text) then
					bad[#bad + 1] = id .. " missing"
				else
					local h, rows = wrappedH(text)
					local tr = rect(text)
					local okW, howW = whole(text)
					local okL, howL = whole(lab)
					if not okW or h > text.AbsoluteSize.Y + 1 or not inside(tr, rect(line)) or text.TextSize * scaleOf(text) < 14 - 0.01 then
						bad[#bad + 1] = fmt("%s text %s: %d rows %.1f px in %.1f, %s, %.1f px", id, show(tr), rows, h, text.AbsoluteSize.Y, howW, text.TextSize * scaleOf(text))
					end
					if not okL or lab.TextSize * scaleOf(lab) < 14 - 0.01 then
						bad[#bad + 1] = id .. " label " .. howL
					end
					-- (fix round 2) a row's text is centred in its box, stacked rows too: the estimate may keep a spare line
					-- (real widths), and top-aligned it sat all at the foot of a portrait row
					if text.TextYAlignment ~= Enum.TextYAlignment.Center then
						offCentre[#offCentre + 1] = id .. " " .. text.TextYAlignment.Name
					end
					if rect(line).B > lr.B + 0.5 then
						below = true
					end
				end
			end
			T.check(#bad == 0, tag .. ": every row reads whole in its line (real widths, >= 14 px)", table.concat(bad, "; "))
			T.check(#offCentre == 0, tag .. ": every row's text is centred in its box (a spare line splits above and below)", table.concat(offCentre, "; "))
			-- (fix round 1) each button's wood edge (its SignEdge, drawn outside its box) ends above the sign's bottom lip, as on
			-- PC: on phones it lay over the lip
			local lip = box:FindFirstChild("Lip")
			for _, btn in ipairs({ yes, no }) do
				local r = rect(btn)
				T.check(r.B - r.Y >= 44 - 0.5 and r.R - r.X >= 44 - 0.5 and inside(r, b), tag .. ": " .. btn.Name .. " is >= 44 px and inside the box", show(r))
				local edge = btn:FindFirstChild("SignEdge")
				local edgeB = r.B + ((edge and edge:IsA("UIStroke")) and edge.Thickness * scaleOf(btn) or 0)
				T.check(lip ~= nil and edge ~= nil and edgeB <= rect(lip).Y + 0.5, tag .. ": " .. btn.Name .. "'s wood edge ends above the sign's lip",
					fmt("edge to %.1f, lip from %s", edgeB, lip and fmt("%.1f", rect(lip).Y) or "-"))
			end
			local off = yes:GetAttribute("Disabled") == true or yes.Active == false
			if below then
				T.check(off and yes.Text == "Read all", tag .. ": rows below the fold: Fuse! waits ('Read all') until the list is read", yes.Text .. " disabled=" .. tostring(off))
				-- to the list's end: the engine clamps a scroll to the canvas less the window; the mock does not clamp, so the
				-- check scrolls to that reachable end itself (a scroll past it would draw every row off the list)
				local k = scaleOf(list)
				list.CanvasPosition = Vector2.new(0, math.max(0, list.CanvasSize.Y.Offset * k - list.AbsoluteSize.Y))
				KC.advance(0.2)
				off = yes:GetAttribute("Disabled") == true or yes.Active == false
				T.check(not off and yes.Text == "Fuse!", tag .. ": scrolled to its end, Fuse! is live", yes.Text .. " disabled=" .. tostring(off))
				local _, _, last = lineOf(list, "Start")
				T.check(last ~= nil and inside(rect(last), rect(list)), tag .. ": scrolled to its end, the last row is in view")
			else
				T.check(not off and yes.Text == "Fuse!", tag .. ": every row in view: Fuse! is live", yes.Text .. " disabled=" .. tostring(off))
			end
			return confirm, box
		end

		local okRun, errRun = pcall(function()
			local Moves = FC.Moves
			at(1920, 1080, false, "fuse confirm", function(tag)
				feed()
				openMix("maple_fox", "storm_tabby")
				local plan = FC.Plan()
				if not T.check(plan and plan.Ok and FC.IsOpen(), tag .. ": (setup) Maple Fox + Storm Tabby can be mixed", plan and tostring(plan.Reason) or "no plan") then
					return
				end
				local fuse = find("FuseButton")
				local look = slotLook()
				local mark = #Mock.RemoteLog
				click(fuse)
				T.eq(#calls(mark), 0, tag .. ": a tap on FUSE! sends nothing")
				local confirm, box, list, yes, no = parts()
				if not T.check(confirm ~= nil and box ~= nil and shown(box), tag .. ": ...it opens the stone confirm") then
					return
				end
				-- the kit's title casing (a Title-role label shows its words in capitals, as the pitch's C14_A draws them)
				T.eq(find("Title", box) and find("Title", box).Text, "FUSE THESE TWO?", tag .. ": the confirm's title")
				local _, labU, textU = lineOf(list, "Used")
				local _, labG, textG = lineOf(list, "Get")
				local _, labS, textS = lineOf(list, "Start")
				T.check(labU and labG and labS and labU.Text == "Used up" and labG.Text == "You get" and labS.Text == "Starts at", tag .. ": the rows Used up, You get, Starts at",
					fmt("%s / %s / %s", labU and labU.Text or "-", labG and labG.Text or "-", labS and labS.Text or "-"))
				T.check(labU and labG and labS and labU.TextColor3 == SIGN.RedLip and labG.TextColor3 == SIGN.Good and labS.TextColor3 == SIGN.Wood,
					tag .. ": Used up red, You get green, Starts at wood")
				T.eq(textU and textU.Text, petName("maple_fox") .. " and " .. petName("storm_tabby") .. ". Both are gone for good.", tag .. ": Used up names both parents")
				T.eq(textG and textG.Text, tostring(plan.ResultName) .. ", a new " .. tostring(plan.Rarity) .. " hybrid with its own look", tag .. ": You get names the hybrid and its rarity")
				T.eq(textS and textS.Text, "Lv 17 with no evolution stars. It can't be fused again.", tag .. ": Starts at gives its level (the parents' mean: 12 and 22)")
				T.check(yes and no and yes.Text == "Fuse!" and no.Text == "Not yet", tag .. ": the buttons Fuse! and Not yet", fmt("%s / %s", yes and yes.Text or "-", no and no.Text or "-"))
				-- the box: 690 x 356 design px. (fix round 2) On PC the window under its header is dimmed and the box centred on
				-- that body, as C14_A draws it and the Prestige confirm does: the header (title, tabs, balances, X) stays lit
				local k = scaleOf(box)
				local br = rect(box)
				T.check(math.abs((br.R - br.X) / k - 690) <= 1 and math.abs((br.B - br.Y) / k - 356) <= 1, tag .. ": the box is 690 x 356 design px",
					fmt("%.1f x %.1f", (br.R - br.X) / k, (br.B - br.Y) / k))
				local panel = find("Panel")
				local pr = rect(panel)
				local hr = rect(panel:FindFirstChild("Header"))
				local under = { X = pr.X, Y = hr.B, R = pr.R, B = pr.B }
				T.check(math.abs((br.X + br.R) / 2 - (under.X + under.R) / 2) <= 1 and math.abs((br.Y + br.B) / 2 - (under.Y + under.B) / 2) <= 1,
					tag .. ": ...centred on the window under its header (C14_A)", show(br) .. " in " .. show(under))
				local sr = rect(confirm)
				T.check(confirm.BackgroundTransparency < 1 and inside(under, sr, 1) and inside(sr, pr, 1) and math.abs(sr.Y - hr.B) <= 1,
					tag .. ": the shade dims the window under its header; the header stays lit", show(sr) .. " header " .. show(hr))
				local green = 0
				for _, d in ipairs(confirm:GetDescendants()) do
					if d:IsA("GuiButton") and shown(d) and d.BackgroundColor3 == fuse.BackgroundColor3 then
						green = green + 1
					end
				end
				T.check(green == 1 and yes.BackgroundColor3 == fuse.BackgroundColor3, tag .. ": Fuse! is the confirm's one green plank", tostring(green))
				readable(tag)
				-- a second tap on FUSE! (behind the shade) sends nothing
				click(fuse)
				T.eq(#calls(mark), 0, tag .. ": a double tap on FUSE! sends nothing")
				-- Not yet: closed, nothing sent, nothing pending
				click(no)
				T.check(not shown(box), tag .. ": Not yet closes the confirm")
				T.eq(#calls(mark), 0, tag .. ": ...with no request")
				T.check(fuse.Text == "FUSE!" and fuse:GetAttribute("Disabled") ~= true, tag .. ": ...nothing pending (FUSE! reads FUSE! and is live)", fuse.Text)
				T.eq(slotLook(), look, tag .. ": ...the inputs do not glow")
				-- Escape closes it (the window stays), and so does a tap on the shade
				click(fuse)
				T.check(shown(box), tag .. ": FUSE! opens it again at once")
				esc()
				T.check(not shown(box) and FC.IsOpen(), tag .. ": Escape closes the confirm only (the window stays open)")
				click(fuse)
				click(confirm)
				T.check(not shown(box) and FC.IsOpen(), tag .. ": a tap on the shade closes it")
				T.eq(#calls(mark), 0, tag .. ": still no request")
				-- (fix round 1) a fast double tap on FUSE!: here FUSE! lies outside the box, so the engine hands the second tap
				-- to the shade on top of it; that tap must not close the sign the first one opened. Not yet and Esc stay live
				Mock.Click(fuse)
				KC.advance(0.1)
				local fr, br1 = rect(fuse), rect(box)
				local cx, cy = (fr.X + fr.R) / 2, (fr.Y + fr.B) / 2
				T.check(shown(box) and not (cx >= br1.X and cx <= br1.R and cy >= br1.Y and cy <= br1.B),
					tag .. ": (setup) FUSE! lies under the shade, outside the box", show(fr) .. " box " .. show(br1))
				Mock.Click(confirm)
				KC.advance(0.3)
				T.check(shown(box), tag .. ": a fast double tap on FUSE! (its second tap on the shade over it) leaves the confirm up")
				click(confirm)
				T.check(not shown(box), tag .. ": ...a later tap on the shade still closes it")
				-- (fix round 2) the sign's own buttons take the same guard: on a landscape phone Not yet lies over part of FUSE!
				-- and on a narrow portrait one Fuse! does, so a double tap's second tap may land on either (Mock.Click does no hit
				-- test: the second tap is put on each button by hand). Escape is a key, not a tap: it closes at once
				Mock.Click(fuse)
				KC.advance(0.05)
				Mock.Click(no)
				KC.advance(0.05)
				T.check(shown(box), tag .. ": a double tap's second tap on Not yet (0.05 s after FUSE!) leaves the confirm up")
				KC.advance(0.4)
				Mock.Click(no)
				KC.advance(0.3)
				T.check(not shown(box), tag .. ": ...Not yet closes it once that moment is past")
				Mock.Click(fuse)
				KC.advance(0.05)
				esc()
				T.check(not shown(box) and FC.IsOpen(), tag .. ": Escape closes it at once, even right after it opened")
				T.eq(#calls(mark), 0, tag .. ": still no request after the double taps")
				-- Fuse!: exactly one request. (fix round 2) A double tap's second tap on the confirm's Fuse! sends nothing and the
				-- sign stays up; a press 0.4 s later sends once
				Mock.Click(fuse)
				KC.advance(0.1)
				local moves = Moves()
				Mock.Click(yes)
				KC.advance(0.05)
				T.eq(#calls(mark), 0, tag .. ": a double tap's second tap on the confirm's Fuse! (0.1 s after FUSE!) sends nothing")
				T.check(shown(box), tag .. ": ...and the confirm stays up")
				KC.advance(0.4)
				click(yes)
				click(yes)
				click(fuse)
				local sent = calls(mark)
				T.check(#sent == 1 and sent[1].args[1] == "Mix" and sent[1].args[2] == "maple_fox" and sent[1].args[3] == "storm_tabby" and sent[1].args[4] == moves,
					tag .. ": Fuse! 0.4 s later sends Fusion('Mix', body, style, moves) exactly once (a second tap and FUSE! send nothing more)", fmt("%d calls", #sent))
				T.check(not shown(box), tag .. ": the confirm closes on Fuse!")
				quiet()
				-- Close() hides it
				click(fuse)
				FC.Close()
				KC.advance(0.5)
				openMix("maple_fox", "storm_tabby")
				T.check(not shown(box), tag .. ": FusionController.Close() hides the confirm (a new open starts without it)")
				-- (fix round 2) the header stays lit on PC, so its UPGRADE tab is live under the open sign: a tab change closes
				-- it (no sign over the Upgrade page) and sends nothing
				click(fuse)
				local tabMark = #Mock.RemoteLog
				if T.check(shown(box) and find("Tab_Upgrade") ~= nil, tag .. ": (setup) FUSE! opens the confirm again; the UPGRADE tab") then
					click(find("Tab_Upgrade"))
					T.check(not shown(box), tag .. ": a tap on the lit UPGRADE tab closes the confirm")
					T.eq(#calls(tabMark), 0, tag .. ": ...with no request")
				end
				-- Upgrade fires at once
				FC.Open("Upgrade", { Key = "maple_fox" })
				KC.advance(0.6)
				if PP.IsOpen() then
					PP.Close()
					KC.advance(0.3)
				end
				local upMark = #Mock.RemoteLog
				click(find("FuseButton"))
				local up = calls(upMark)
				T.check(#up == 1 and up[1].args[1] == "Upgrade" and not shown(box), tag .. ": Upgrade fuses at once (no confirm)", fmt("%d calls", #up))
				quiet()
			end, true)
			-- the two longest finish names wrap, never cut; the box grows by the line
			local a, b, defA, defB = longestPair()
			if T.check(a ~= nil and b ~= nil, "fuse confirm: (setup) the catalog's two longest names", tostring(a) .. " " .. tostring(b)) then
				for _, view in ipairs({ { 1280, 720, false }, { 844, 390, true }, { 640, 360, true }, { 390, 844, true } }) do
					at(view[1], view[2], view[3], "fuse confirm long", function(tag)
						feed({ [a] = 30, [b] = 41 })
						openMix("maple_fox", "storm_tabby")
						click(find("FuseButton"))
						local _, box0 = parts()
						local h0 = box0 and box0.Size.Y.Offset or 0
						click(find("CancelFuse"))
						quiet()
						openMix(a, b)
						local plan = FC.Plan()
						if not T.check(plan and plan.Ok, tag .. ": (setup) " .. defA.Name .. " + " .. defB.Name .. " can be mixed", plan and tostring(plan.Reason) or "no plan") then
							return
						end
						local mark = #Mock.RemoteLog
						click(find("FuseButton"))
						T.eq(#calls(mark), 0, tag .. ": FUSE! sends nothing")
						local _, box, list = parts()
						local _, _, textU = lineOf(list, "Used")
						local _, _, textS = lineOf(list, "Start")
						T.eq(textU and textU.Text, petName(a) .. " and " .. petName(b) .. ". Both are gone for good.", tag .. ": Used up names both long parents in full")
						T.eq(textS and textS.Text, "Lv 35 with no evolution stars. It can't be fused again.", tag .. ": Starts at Lv 35 (30 and 41)")
						if textU then
							local _, rows = wrappedH(textU)
							T.check(rows >= 2 and textU.TextWrapped and textU.TextTruncate == Enum.TextTruncate.None, tag .. ": the long names wrap (never cut)", fmt("%d rows", rows))
						end
						if view[1] == 1280 then
							T.check(box and box.Size.Y.Offset > h0, tag .. ": the box grows by the wrapped line", fmt("%d -> %d", h0, box and box.Size.Y.Offset or 0))
						end
						readable(tag)
						click(find("CancelFuse"))
						T.eq(#calls(mark), 0, tag .. ": Not yet sends nothing")
					end, true)
				end
			end
			-- the phones with the fixture's pair
			for _, view in ipairs({ { 844, 390 }, { 640, 360 }, { 390, 844 } }) do
				at(view[1], view[2], true, "fuse confirm phone", function(tag)
					feed()
					openMix("maple_fox", "storm_tabby")
					local mark = #Mock.RemoteLog
					click(find("FuseButton"))
					T.eq(#calls(mark), 0, tag .. ": FUSE! sends nothing")
					readable(tag)
					-- (fix round 2) a phone's shade keeps the whole window, its header too (under the 50 px header the 844x390
					-- sign would scroll), and the box is centred on the window
					local confirmP, boxP = parts()
					local pr = rect(find("Panel"))
					local bpr = boxP and rect(boxP)
					T.check(confirmP ~= nil and inside(pr, rect(confirmP), 1) and bpr ~= nil and math.abs((bpr.X + bpr.R) / 2 - (pr.X + pr.R) / 2) <= 1
						and math.abs((bpr.Y + bpr.B) / 2 - (pr.Y + pr.B) / 2) <= 1, tag .. ": a phone's shade dims the whole window and the box is centred on it",
						(bpr and show(bpr) or "-") .. " in " .. show(pr))
					local _, _, _, yes = parts()
					click(yes)
					T.eq(#calls(mark), 1, tag .. ": Fuse! sends the request once")
					quiet()
					if view[1] == 844 then
						-- the landscape phone's Mix info line (a slot empty) says the pets are used up
						FC.Select("maple_fox", nil)
						KC.advance(0.4)
						if PP.IsOpen() then
							PP.Close()
							KC.advance(0.3)
						end
						local info = find("Info")
						T.check(info ~= nil and shown(info) and info.Text == "Body first, then Style. Both pets are used up.", tag .. ": the Mix info line says both pets are used up",
							info and info.Text or "no Info")
					end
				end, true)
			end
		end)
		closeAll()
		quiet()
		lp:SetAttribute(Config.Attr.Tokens, attrs[1])
		lp:SetAttribute(Config.Attr.Gems, attrs[2])
		if before then
			KC.toClient("ProfileSync", before)
		end
		KC.advance(0.4)
		T.check(okRun, "fuse confirm: the scenario ran to its end", tostring(errRun))
		KC.flushErrors("hc_c14_fuse_confirm")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- C50: every NPC talks from the wide box on short landscape phones
	------------------------------------------------------------------------------------------------------------------
	local function npcSpots(ND, Config)
		local origin = (Config.Lobby and Config.Lobby.Origin) or Vector3.new(0, 10, 0)
		local spots = {}
		for i = 1, #ND.Npcs do
			local a = (i - 1) * math.pi * 2 / #ND.Npcs
			local pos = origin + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
			spots[i] = CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
		end
		return spots
	end
	local function menuTiles()
		local menu = pg():FindFirstChild("NimbusMenu")
		local n = 0
		for _, d in ipairs(menu and menu:GetDescendants() or {}) do
			if d:IsA("GuiObject") and d.Name:sub(1, 11) == "MenuButton_" and shown(d) and d.AbsoluteSize.X > 0 then
				n = n + 1
			end
		end
		return n
	end

	S.hc_c50_one_dialog_box = guarded("hc_c50_one_dialog_box", function()
		local ND = shared("NpcDialog")
		local Config = shared("Config")
		local Theme = shared("Theme")
		local NC = client("Controllers/NpcController")
		local NS = server("Services/NpcService")
		if not T.check(ND and type(ND.Npcs) == "table" and #ND.Npcs == 6 and NC and type(NC.Open) == "function" and NS and type(NS.Init) == "function",
			"one dialog box: (setup) NpcDialog's six NPCs, NpcController, NpcService") then
			return
		end
		local spots = npcSpots(ND, Config)
		if not workspace:FindFirstChild("NimbusNpcs") then
			NS.Init({ NpcSpots = spots })
			KC.advance(2)
		end
		-- the dialog weighs its speech's rows with the renderer's font metrics (as dump_gui's npc view and look_pins N1)
		local oldMeasure = NC.Metrics and NC.Metrics.MEASURE
		if type(NC.Metrics) == "table" and type(Mock.TextExtent) == "function" then
			local probe = Instance.new("TextLabel")
			NC.Metrics.MEASURE = function(label, text, width)
				probe.FontFace = label.FontFace
				probe.TextSize = label.TextSize
				probe.LineHeight = label.LineHeight
				probe.Text = tostring(text or "")
				local w, h = Mock.TextExtent(probe, width)
				return Vector2.new(w, h)
			end
		end
		local function openNpc(i)
			Mock.Teleport(lp, spots[i].Position + spots[i].LookVector * 7 + Vector3.new(0, 3, 0))
			KC.advance(0.5)
			NC.Open(ND.Npcs[i].Id)
			KC.advance(4)
			local gui = pg():FindFirstChild("NimbusNpcDialog")
			return gui and gui:FindFirstChild("NpcDialog")
		end
		local function closeNpc()
			pcall(NC.Close)
			KC.advance(0.8)
		end
		-- the plank: one row, its words whole at real widths -> ok, how, text as shown
		local function plank(root)
			local tab = root and root:FindFirstChild("NameTab", true)
			local name = tab and tab:FindFirstChild("Name", true)
			if not (tab and name) then
				return false, "no plank", ""
			end
			local shownText = Theme.Caps(name.Text)
			local k = scaleOf(name)
			local size = math.max(20, math.min(name.TextSize, 28)) * k
			if name.TextScaled then
				size = 20 * k -- (the floor: TextScaled shrinks the words to it before they would wrap)
			end
			local w = SmokeCommon.RealWidth(shownText, size, fontOf(name), true) or 0
			local okRow = tab:GetAttribute("Rows") == 1
			return okRow and w <= name.AbsoluteSize.X + 0.5, fmt("'%s' rows %s, %.1f px in %.1f", shownText, tostring(tab:GetAttribute("Rows")), w, name.AbsoluteSize.X), shownText
		end
		-- (fix round 2) the size the plank's TextScaled name draws at (design px), as Roblox and the renderer pick it: the
		-- largest whole size from its UITextSizeConstraint's max down to its min that fits its box at real widths -> size, max
		local function plankSize(root)
			local tab = root and root:FindFirstChild("NameTab", true)
			local name = tab and tab:FindFirstChild("Name", true)
			if not name then
				return nil
			end
			local k = scaleOf(name)
			local c = name:FindFirstChildOfClass("UITextSizeConstraint")
			local hi, lo = c and c.MaxTextSize or 100, c and c.MinTextSize or 1
			local boxW, boxH = name.AbsoluteSize.X / k, name.AbsoluteSize.Y / k
			local text = Theme.Caps(name.Text)
			local best = lo
			for s = math.floor(math.min(hi, boxH)), lo, -1 do
				local w = SmokeCommon.RealWidth(text, s, fontOf(name), true)
				if w and w <= boxW + 0.01 then
					best = s
					break
				end
			end
			return best, hi
		end
		local okRun, errRun = pcall(function()
			for _, view in ipairs({ { 640, 360 }, { 667, 375 } }) do
				at(view[1], view[2], true, "one dialog box", function(tag)
					local tilesBefore = menuTiles()
					T.check(tilesBefore > 0, tag .. ": (setup) the menu tiles show", tostring(tilesBefore))
					local lefts, widths, rows, sizes = {}, {}, {}, {}
					for i, npc in ipairs(ND.Npcs) do
						local root = openNpc(i)
						if T.check(root ~= nil and shown(root), tag .. ": (setup) " .. npc.Name .. "'s dialog opens") then
							local r = rect(root)
							lefts[#lefts + 1] = r.X
							widths[#widths + 1] = r.R - r.X
							rows[#rows + 1] = fmt("%s x %.1f w %.1f", npc.Name, r.X, r.R - r.X)
							local s = plankSize(root)
							sizes[#sizes + 1] = { npc.Name, s or -1 }
							T.check(menuTiles() == 0, tag .. ": the menu column steps aside while " .. npc.Name .. " talks", fmt("%d tiles shown", menuTiles()))
							local ok, how, text = plank(root)
							T.check(ok, tag .. ": " .. npc.Name .. "'s name plank is one row and whole", how)
							if npc.Id == "professor_axolotl" then
								T.eq(text, "PROF. AXOLOTL", tag .. ": Professor Axolotl's plank reads PROF. AXOLOTL")
							end
						end
						closeNpc()
						T.check(menuTiles() == tilesBefore, tag .. ": the menu tiles are back once " .. npc.Name .. "'s dialog closes", fmt("%d of %d", menuTiles(), tilesBefore))
					end
					local lo, hi, wlo, whi = math.huge, -math.huge, math.huge, -math.huge
					for i = 1, #lefts do
						lo, hi = math.min(lo, lefts[i]), math.max(hi, lefts[i])
						wlo, whi = math.min(wlo, widths[i]), math.max(whi, widths[i])
					end
					T.check(#lefts == 6 and hi - lo <= 2 and math.abs(lo - 20) <= 2, tag .. ": all six cards start at the left edge (the 20 px touch edge), within 2 px",
						table.concat(rows, "; "))
					T.check(#widths == 6 and whi - wlo <= 2, tag .. ": all six cards are one width (within 2 px)", table.concat(rows, "; "))
					-- (fix round 2) one plank, one name size: on the wide box a short name's TextScaled grew it 27 % taller than
					-- CAPTAIN PENGUIN at 667x375; every name now draws at the size the widest of the six gets
					local slo, shi, said = math.huge, -math.huge, {}
					for _, s in ipairs(sizes) do
						slo, shi = math.min(slo, s[2]), math.max(shi, s[2])
						said[#said + 1] = fmt("%s %d", s[1], s[2])
					end
					T.check(#sizes == 6 and slo >= 20 and shi - slo <= 0, tag .. ": all six plank names draw at one size (TextScaled at real widths, >= the 20 px floor)",
						table.concat(said, "; "))
				end, true)
			end
			at(1280, 720, false, "one dialog box desktop", function(tag)
				local index = nil
				for i, npc in ipairs(ND.Npcs) do
					if npc.Id == "professor_axolotl" then
						index = i
					end
				end
				local root = index and openNpc(index)
				if T.check(root ~= nil, tag .. ": (setup) Professor Axolotl's dialog opens") then
					local ok, how, text = plank(root)
					T.check(ok and text == "PROF. AXOLOTL", tag .. ": his plank is one row (the short name) on a PC too", how)
					-- (fix round 2) the shared plank size is the short landscape phone's only: a PC plank keeps its own
					-- TextScaled name up to K.NAME (28)
					local _, hi = plankSize(root)
					T.eq(hi, 28, tag .. ": a PC plank's name keeps its own TextScaled size (max 28, as before)")
				end
				closeNpc()
			end, true)
			-- his world name tag keeps the full name
			local holder = workspace:FindFirstChild("NimbusNpcs")
			local full = false
			for _, d in ipairs(holder and holder:GetDescendants() or {}) do
				if d:IsA("TextLabel") and d.Text == "Professor Axolotl" and d:FindFirstAncestorWhichIsA("BillboardGui") then
					full = true
				end
			end
			T.check(full, "one dialog box: Professor Axolotl's world name tag keeps 'Professor Axolotl'")
		end)
		closeNpc()
		if type(NC.Metrics) == "table" then
			NC.Metrics.MEASURE = oldMeasure
		end
		local holder = workspace:FindFirstChild("NimbusNpcs")
		if holder then
			holder:Destroy()
		end
		Mock.Teleport(lp, Vector3.new(0, 20, 0))
		KC.advance(0.5)
		T.check(okRun, "one dialog box: the scenario ran to its end", tostring(errRun))
		KC.flushErrors("hc_c50_one_dialog_box")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- I12: a home's name card at x0.8 on a phone
	------------------------------------------------------------------------------------------------------------------
	S.hc_i12_phone_scale = guarded("hc_i12_phone_scale", function()
		local LB = server("Services/LobbyBuilder")
		if not T.check(LB and type(LB.Build) == "function", "phone card: (setup) LobbyBuilder") then
			return
		end
		local before = {}
		for _, c in ipairs(workspace:GetChildren()) do
			before[c] = true
		end
		-- the server's card, built as the server builds it, cloned as a client has it
		local context = Mock.Context
		Mock.Context = "server"
		local lateCard
		local okB, plate = pcall(function()
			local lobby = LB.Build()
			local spot = type(lobby) == "table" and type(lobby.Spots) == "table" and lobby.Spots[1] or nil
			if spot and spot.NameLabel and spot.SubLabel then
				spot.NameLabel.Text, spot.SubLabel.Text = "Free home", "Claim it at the gate" -- (SpotService's free lines: the server lays the card out)
			end
			lateCard = spot and spot.Nameplate and spot.Nameplate:Clone() or nil -- (fix round 1: its Plate arrives late)
			return spot and spot.Nameplate and spot.Nameplate:Clone() or nil
		end)
		Mock.Context = context
		for _, c in ipairs(workspace:GetChildren()) do
			if not before[c] and not c:IsA("Camera") and not c:IsA("Terrain") then
				c:Destroy()
			end
		end
		KC.advance(0.3)
		if not T.check(okB and plate ~= nil, "phone card: (setup) a home's name card", tostring(okB and "" or plate)) then
			return
		end
		local anchor = Instance.new("Part")
		anchor.Name = "NameplateAnchor"
		anchor.Anchored = true
		anchor.Position = Vector3.new(0, 300, 0)
		anchor.Parent = workspace
		plate.Adornee = anchor
		plate.Parent = anchor
		local face = plate:FindFirstChild("Plate")
		local nameLabel = plate:FindFirstChild("NameLabel", true)
		local subLabel = plate:FindFirstChild("SubLabel", true)
		-- the as-built boxes (a free gate's), put back by a "free" as the server's layout puts them back
		local built = {}
		for _, o in ipairs({ face, nameLabel, subLabel, nameLabel and nameLabel.Parent }) do
			built[#built + 1] = { o, o and o.Size }
		end
		local function asBuilt()
			for _, b in ipairs(built) do
				if b[1] then
					b[1].Size = b[2]
				end
			end
		end
		-- (texts: the as-built card's; a clone has no server layout, so after a claim its labels keep the old boxes)
		local function check(tag, w, h, f, texts)
			KC.advance(1)
			local s = plate.Size
			T.check(s.X.Scale == 0 and s.Y.Scale == 0 and math.abs(s.X.Offset - w) <= 2 and math.abs(s.Y.Offset - h) <= 2, fmt("%s: the card is %dx%d px", tag, w, h),
				fmt("%s x %s", tostring(s.X.Offset), tostring(s.Y.Offset)))
			local scale = face and face:FindFirstChild("ReadScale")
			local k = (scale and scale:IsA("UIScale")) and scale.Scale or 1
			T.check(math.abs(k - f) < 0.001, fmt("%s: its plate is drawn at x%.1f", tag, f), fmt("x%.3f", k))
			for _, l in ipairs(texts and { nameLabel, subLabel } or {}) do
				if l then
					local ok, how = whole(l)
					T.check(ok, fmt("%s: its %s reads whole", tag, l.Name), how)
				end
			end
		end
		local okRun, errRun = pcall(function()
			if not T.check(face ~= nil and nameLabel ~= nil and subLabel ~= nil, "phone card: (setup) its Plate, NameLabel and SubLabel") then
				return
			end
			for _, view in ipairs({ { 390, 844, true, 368, 88, 0.8 }, { 844, 390, true, 368, 88, 0.8 }, { 1280, 720, false, 460, 110, 1 } }) do
				at(view[1], view[2], view[3], "phone card", function(tag)
					check(tag, view[4], view[5], view[6], true)
					if view[3] then
						-- a claim and a free: the server writes the texts, lays the plate out again and (worst case) the gui's size
						nameLabel.Text, subLabel.Text = "Alexandrovich_X", "Home Level 12"
						face.Size = UDim2.fromOffset(300, face.Size.Y.Offset)
						plate.Size = UDim2.fromOffset(460, 110)
						check(tag .. " after a claim", view[4], view[5], view[6])
						nameLabel.Text, subLabel.Text = "Free home", "Claim it at the gate"
						asBuilt()
						plate.Size = UDim2.fromOffset(460, 110)
						check(tag .. " after a free", view[4], view[5], view[6], true)
					end
					if view[1] == 390 then
						-- (fix round 1) join-time replication: a card's gui (and its tag) can arrive before its Plate child; the
						-- card is fitted once the Plate is there (x0.8), not left at the old size for the session
						local face2 = lateCard and lateCard:FindFirstChild("Plate")
						if T.check(face2 ~= nil, tag .. ": (setup) a second card, its Plate held back") then
							-- as the server sends it: no client fit yet (the build's tag can reach this client's pass during the
							-- build, so the server copy the clone was taken from may carry a ReadScale and a fitted Size)
							for _, d in ipairs(face2:GetChildren()) do
								if d:IsA("UIScale") and d.Name == "ReadScale" then
									d:Destroy()
								end
							end
							lateCard.Size = UDim2.fromOffset(460, 110)
							face2.Parent = nil
							lateCard.Adornee = anchor
							lateCard.Parent = anchor
							KC.advance(1)
							T.check(math.abs(lateCard.Size.X.Offset - view[4]) <= 2 and math.abs(lateCard.Size.Y.Offset - view[5]) <= 2,
								tag .. ": a card that arrives without its Plate is sized for the phone at once",
								fmt("%s x %s", tostring(lateCard.Size.X.Offset), tostring(lateCard.Size.Y.Offset)))
							face2.Parent = lateCard
							KC.advance(1)
							local s2 = face2:FindFirstChild("ReadScale")
							local k2 = (s2 and s2:IsA("UIScale")) and s2.Scale or 1
							T.check(math.abs(k2 - view[6]) < 0.001, fmt("%s: its Plate, arriving after the tag, is drawn at x%.1f", tag, view[6]), fmt("x%.3f", k2))
							lateCard:Destroy()
							KC.advance(0.3)
						end
					end
				end, true)
			end
		end)
		anchor:Destroy()
		KC.advance(0.3)
		T.check(okRun, "phone card: the scenario ran to its end", tostring(errRun))
		KC.flushErrors("hc_i12_phone_scale")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
