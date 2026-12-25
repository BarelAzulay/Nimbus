-- smoke_hc_toast33.lua: the held-calls lane `hc-toast33` (owner decision 39: "B+ everywhere, all five parts; S9 B+, S10 Keep,
-- S11 B+"; .superpowers/held-calls/PLAN_hc-toast33.md). The pitch: pitch5/page/index.html, its measures
-- pitch5/bplus/bplus_measures.json (screen px, Roblox's top bar included) and the mock's rule (bplus_mock.option_BP).
-- Registered on its own hc(...) line in tools/smoke.py: the client world (PC, tablet, portrait) and the phone world.
--   hc_t33_home_top   (part 1) nothing docked, no battle, a short landscape touch phone: the slim line at the column's first
--                     slot (640x360 276,70..476; 667x375 303,70..503; 844x390 480,70..680), FightStrip / SlimHome "top", one line
--                     at a time (a second one waits), clear of the keys and the menu tiles; plain play at 568x320 .. 932x430
--                     inside the screen and clear; a phone turned to portrait and back shows every line in send order
--   hc_t33_home_dock  (part 1; S3, S4, S5, S15) beside a docked window that hides the thumbstick (footFree): from the menu
--                     box's left edge, 8 px under the menu tiles' ink, at most 320 px wide and 8 px off the window (568x320
--                     20,214.1..176; 640x360 20,234.1..200; 667x375 20,242.1..209; 736x414 20,320.3..238; 780x360
--                     20,234.1..282); a bare dock that keeps the thumbstick keeps the column; a line re-homes when the window
--                     opens and closes, never over the window
--   hc_t33_home_keep  (S10 Keep) PC, tablet and portrait: the column as built, its rects equal the base record
--                     (tools/fixtures/hc_t33_keep_base.txt, taken on held-calls 279393d1 by record mode NC_HC_T33_RECORD=1)
--   hc_t33_lines      (part 1, ifPicked 1-2) the real words at their homes: the pitch's line counts and forms (the strict
--                     measure: one-line widths of the Toast face with its spare), never "Power" / "Health" / "Speed", never a
--                     "...", never 3 lines, a 2-line line never ending on one word; a device-words change and a resize re-fit
--   hc_t33_live57     the 57 live toasts of smoke_pt_a.lua's LIVE (the copy guarded against the file) at the top and the dock
--                     home, 640x360 and 667x375: whole, TextFits, at most 2 lines, no "..."
--   hc_t33_lone_word  (#51, client world) the column's cards never end on one lone word where narrowing the label by up to
--                     24 design px gives the last line two words; never narrowed more
--   hc_t33_tier       (part 2) a level-up / evolve line: the face Sign.Selected, edge Sign.Gold, bevel GoldLight / GoldLip,
--                     the TierFrame (2 px Sign.GrassLip), Tier; the pop 0.9 -> 1.1 -> 1.0 in place about the centre; a repeat
--                     flashes back to Sign.Selected; plain lines keep the stone look
--   hc_t33_fade       (#55) the finish parts fade with the face: none shows while the face is clear
--   hc_t33_badge      (part 3) a shown level-up badges Pets (the 14 px block, the gold ring on frames 1, 3, 5), the Index-found
--                     line badges Index; not while Pets is open; one pulse run for a burst; the folded tab; a hidden tile
--   hc_t33_no_tap     (part 3) no toast takes a tap: no button and no Active part in NimbusNotify, none under the line
--   hc_t33_queue      (part 4) S14's burst: all five in order with the page's dwells; eight waiting: none dropped, the caps;
--                     lone times; never longer; the cap 8
--   hc_t33_addup      (part 5) Cloud Token gains add up (a shown line, a waiting entry), "x2" for the rest; no attribute moves
--   hc_t33_leftovers  (#17, #48) TutorialController's source pins; S11 (the dare panel, step 5) whole and clear
--   hc_t33_pc         (parts 2, 4, 5 on the column, 1280x720) the tier look on the column card, the column's times as built,
--                     the add-up on the column
-- Red on held-calls 279393d1 (evidence/toast33/t_*_red_on_base.log). Plain Lua 5.1 syntax only. Deterministic: mock clock
-- only; the viewport, the input, the windows and the tutorial are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

local RECORD = "tools/fixtures/hc_t33_keep_base.txt"
local RECORD_VAR = "NC_HC_T33_RECORD"

local function recordMode()
	return type(os) == "table" and type(os.getenv) == "function" and os.getenv(RECORD_VAR) == "1"
end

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

local function readFile(path)
	local fh = io.open(path, "rb")
	if not fh then
		return nil
	end
	local text = fh:read("*a")
	fh:close()
	return text
end

-- smoke_pt_a.lua's LIVE, copied in its order (hc_t33_live57 checks the copy against the file)
local LIVE = {
	"You're in the Easy climb! Press Leave to step out.", "Easy: Serpent course", "Go! Climb together.", "Checkpoint 1/4 reached!",
	"Checkpoint 2/4 reached!", "Checkpoint 3/4 reached!", "Checkpoint 4/4 reached!", "You made it! Wait for your team.",
	"Basics complete! +100 Tokens from Nimbus", "Built Pet Garden!", "Put pets in your Pet Garden: they eat and pop out rainbow coins!",
	"Not enough Cash: need $15K", "Mallow Kitten is working in your Garden! It left your side: one job at a time.", "Built Berry Farm! (-$15)",
	"Not enough Cash: need $120", "DEV: tokens needs a whole number, like /tokens 50000", "DEV: berries needs a whole number, like /berries 50000",
	"DEV: +50,000 Cloud Tokens", "DEV: +5,000 Berries", "Basket full! Feed your pets",
	"Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index.", "Pet Index: every Mythic pet found! Claim 5,000 tokens in the Index.",
	"Pet Index: every Secret pet found! Claim 10,000 tokens in the Index.", "DEV: you got 34 new pets: all 35 are yours!",
	"Phantom Kitsune is working in your Garden!", "Built Food Machine! (-$120)", "Home tutorial complete! +$1,000 Cash from Nimbus",
	"Mallow Kitten ate 40 berries: +5 XP (5/20 to Lv 2)", "Welcome to the Battle Arena!", "Team 1 saved.",
	"Stormfang reached Lv 2! Power 73, Health 416, Speed 215", "Obsidian Phoenix reached Lv 2! Power 67, Health 371, Speed 200",
	"Magma Cub reached Lv 2! Power 67, Health 405, Speed 129", "Battle tutorial complete! +500 Tokens from Nimbus",
	"You fight Frost Wyrm (Starter tier)! DASH out of glowing circles and lines.", "The boss won this time. +10 tokens",
	"+$6,213 Cash! Day 1 of 7", "+$3,106 Cash! 10 min played", "You're the trainer: cheer your pet on from the podium!",
	"Champion Ring, round 1: Pebble Pup! F = target, E = element, Q = special, Shift = dash", "Round 1 won! +$246, +33 XP (new record: x3 Cash!)",
	"Stormfang reached Lv 3! Power 82, Health 465, Speed 234", "Obsidian Phoenix reached Lv 3! Power 75, Health 414, Speed 218",
	"Magma Cub reached Lv 3! Power 75, Health 452, Speed 140", "Round 2 won! +$264, +56 XP (new record: x3 Cash!)",
	"Stormfang reached Lv 4! Power 91, Health 517, Speed 254", "Obsidian Phoenix reached Lv 4! Power 84, Health 461, Speed 237",
	"Magma Cub reached Lv 4! Power 84, Health 503, Speed 152", "Round 3 won! +$279, +79 XP (new record: x3 Cash!)",
	"Round 4 won! +$294, +102 XP (new record: x3 Cash!)", "Stormfang reached Lv 5! Power 101, Health 573, Speed 273",
	"Obsidian Phoenix reached Lv 5! Power 93, Health 511, Speed 255", "Magma Cub reached Lv 5! Power 93, Health 558, Speed 164",
	"Round 5 won! +$309, +125 XP (new record: x3 Cash!)", "Round 6 won! +$324, +148 XP (new record: x3 Cash!)", "You left the Champion Ring.",
	"Run over after round 7: 6 wins, +$1,716, +543 XP. New record: round 6!",
}

-- the dump_gui t33say keys (PLAN Task 0)
local SAY = {
	tok25 = { "+25 Cloud Tokens", "token" },
	tok30p = { "+30 Cloud Tokens (pets +5)", "token" },
	poor = { "Not enough Cloud Tokens", "bad" },
	cp = { "Checkpoint 2/4 reached!", "good" },
	lv = { "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "good" },
	evo = { "Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98", "good" },
	max = { "Frostling Penguin reached Lv 20 (max): Ready to evolve! Power 3.12K, Health 12.5K, Speed 980", "good" },
	index = { "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index.", "good" },
}

local function serverScenarios()
	return {}
end

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local lp = game:GetService("Players").LocalPlayer
	local MIN_GAP = 4 -- (look_pins' MIN_GAP: the kit's ink gap, screen px)
	local FRAME = 1 / 30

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
	local function ink(obj)
		local r = rect(obj)
		local st = obj:FindFirstChildOfClass("UIStroke")
		if st and st.Enabled and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and st.Transparency < 0.99 then
			local e = st.Thickness * scaleOf(obj)
			r = { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e }
		end
		return r
	end
	local function show(r)
		return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
	end
	local function air(a, b)
		return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
	end
	local function onScreen(r, w, h)
		return r.X >= -0.5 and r.Y >= -0.5 and r.R <= w + 0.5 and r.B <= h + 0.5
	end
	local function near(a, b, tol)
		return math.abs(a - b) <= (tol or 0.5) + 1e-6
	end
	local function draws(o)
		if o.BackgroundTransparency < 0.99 then
			return true
		end
		local st = o:FindFirstChildOfClass("UIStroke")
		if st and st.Enabled and st.Transparency < 0.99 then
			return true
		end
		if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.99 then
			return true
		end
		return (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 0.99
	end
	local function NC()
		return client("Controllers/NotifyController")
	end
	local function waiting()
		local nc = NC()
		local ok, n = pcall(function()
			return nc.Waiting()
		end)
		return (ok and tonumber(n)) or 0
	end

	-- the shown toast cards -> { { Card, Label, Text, Of (the whole text a slim line shortens), Box, Ink, Slim, Home, Lines,
	-- Tier } } (top to bottom)
	local function toasts()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.Y > 0 then
				local l = d:FindFirstChild("Text")
				out[#out + 1] = {
					Card = d, Label = l, Text = l and tostring(l.Text) or "", Of = d:GetAttribute("StripOf") or (l and tostring(l.Text)) or "",
					Box = rect(d), Ink = ink(d), Slim = d:GetAttribute("FightStrip") == true, Home = d:GetAttribute("SlimHome"),
					Lines = d:GetAttribute("SlimLines"), Tier = d:GetAttribute("Tier") == true,
				}
			end
		end
		table.sort(out, function(a, b)
			return a.Box.Y < b.Box.Y
		end)
		return out
	end
	local function send(key, dur)
		local s = SAY[key]
		if s then
			KC.toClient("Notify", s[1], s[2], dur or 8)
		else
			KC.toClient("Notify", key, "good", dur or 8)
		end
	end
	-- every toast gone (shown or waiting)
	local function clear()
		for _ = 1, 80 do
			if #toasts() == 0 and waiting() == 0 then
				break
			end
			KC.advance(0.5)
		end
		KC.advance(0.6)
	end

	-- (fix round 1) the widths Roblox draws: a face's em is TextSize / (its ascender + descender). The toast label is Nunito
	-- ExtraBold (/ 1.364; the advances below), Theme.Measure asks TextService for Builder Sans Bold (/ 1.26) and widens it x 1.06,
	-- so a label draws 0.86 to 0.92 of the measure. Checked on the 57 live TextBounds of
	-- .superpowers/slop-audit/playtest-1128/studio/toast_log_1274x580.txt (rms 1.07 px: evidence/toast33/
	-- o1look_text_scale_calibration.txt). WIDE = true: the older smoke scale (both at 1 em: a label the size of the measure
	-- less its spare, about 1.25 of what Roblox draws), which takes 2 lines far more often
	local NUNITO_EB = { 279, 260, 481, 600, 600, 954, 745, 256, 382, 382, 454, 600, 260, 440, 260, 331, 600, 600, 600, 600, 600, 600, 600, 600, 600, 600, 260, 260, 600, 600, 600, 468,
		952, 753, 695, 684, 774, 605, 570, 742, 780, 297, 372, 688, 573, 876, 753, 796, 664, 796, 696, 641, 632, 743, 727, 1120, 685, 631, 615, 377, 331, 377, 600, 500, 500, 557, 610, 478,
		610, 549, 382, 615, 595, 268, 273, 558, 333, 889, 595, 589, 610, 610, 412, 492, 404, 590, 534, 861, 559, 533, 480, 414, 302, 414, 600 }
	local WIDE = false
	local PROBE = 1 -- (hc_t33_guard) the controller's hidden measuring label reads this much of the real width
	local function drawnW(text, size)
		local em = 0
		for ch in tostring(text):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			local b = ch:byte()
			em = em + ((#ch == 1 and b >= 32 and b <= 126) and NUNITO_EB[b - 31] / 1000 or 0.6)
		end
		return em * (tonumber(size) or 14) / 1.364
	end
	local function faceName(font)
		return (typeof(font) == "EnumItem" and font.Name) or tostring(font)
	end
	local function faceScale(font)
		local n = faceName(font)
		return (WIDE and 1) or (n:find("^BuilderSans") and 1 / 1.26) or (n == "FredokaOne" and 1 / 1.21) or 1
	end
	-- the real text widths: Theme.Measure at the faces' advance widths (with each role's spare: the strict measure the
	-- pitch's mock used), and the labels wrap at the real widths (TextBounds / TextFits) -> restore()
	local function up(fn, name)
		if type(fn) ~= "function" or not debug or not debug.getupvalue then
			return nil
		end
		local i = 1
		while true do
			local n, v = debug.getupvalue(fn, i)
			if n == nil then
				return nil
			end
			if n == name then
				return v, i
			end
			i = i + 1
		end
	end
	local function flush()
		local j = rawget(_G, "jit")
		if type(j) == "table" and type(j.flush) == "function" then
			pcall(j.flush)
		end
	end
	local function realText()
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
				w = w and w * faceScale(font)
				if w then
					return Vector2.new(math.ceil(w * spare), tonumber(size) or 14)
				end
			end
			return mockMeasure(text, role, size, width)
		end
		local function realExtent(inst, limit)
			local text = tostring(inst.Text or "")
			if inst.RichText then
				text = text:gsub("<[^>]*>", "")
			end
			local size = tonumber(inst.TextSize) or 14
			local font = (type(Theme.FontOf) == "function" and Theme.FontOf(inst)) or inst.Font
			local function width(s)
				if not WIDE and faceName(font):find("^BuilderSans") then
					return drawnW(s, size) * (inst.Name == "Measure" and PROBE or 1) -- (a reading label: its face is Nunito ExtraBold, FontOf gives the Enum fallback)
				end
				return (SmokeCommon.RealWidth(s, size, font) or (#s * size * 0.5)) * faceScale(font)
			end
			local space = width(" ")
			local maxW, lines = 0, 0
			for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
				local full = width(raw)
				if limit and limit > 0 and full > limit + 0.01 then
					local cur, rows = 0, 1
					for word in raw:gmatch("%S+") do
						local wl = width(word)
						if cur > 0 and cur + space + wl > limit then
							rows = rows + 1
							maxW = math.max(maxW, cur)
							cur = 0
						end
						cur = (cur > 0) and (cur + space + wl) or wl
					end
					maxW = math.max(maxW, cur)
					lines = lines + rows
				else
					maxW = math.max(maxW, full)
					lines = lines + 1
				end
			end
			return maxW, lines * size * (tonumber(inst.LineHeight) or 1)
		end
		local computeBox = up(Mock.GuiBox, "computeBox")
		local placeIn = up(computeBox, "placeIn")
		local resolveSize = up(placeIn, "resolveSize")
		local measureContent = up(resolveSize, "measureContent")
		local original, index = up(measureContent, "textExtent")
		local originalPublic = Mock.TextExtent
		local oldClamp = Mock.ClampWrappedLines
		Mock.ClampWrappedLines = true
		if index then
			debug.setupvalue(measureContent, index, realExtent)
		end
		Mock.TextExtent = realExtent
		Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
		flush()
		-- (the controller keeps the widths it read: another scale here is another font there)
		local function forget()
			local nc = client("Controllers/NotifyController")
			local SLt = nc and nc.StripText and up(nc.StripText, "SL")
			if SLt and SLt.wMemo then
				SLt.wMemo, SLt.wN = {}, 0
			end
		end
		forget()
		return function()
			forget()
			if index then
				debug.setupvalue(measureContent, index, original)
			end
			Mock.TextExtent = originalPublic
			Mock.ClampWrappedLines = oldClamp
			Theme.Measure = mockMeasure
			Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
			flush()
		end
	end
	-- a text's one-line width at the toast's 18 px in design px (the strict measure: Theme.Measure, the face's spare)
	local function strictW(text)
		local Theme = shared("Theme")
		local ok, m = pcall(Theme.Measure, text, "Toast", 18)
		return (ok and typeof(m) == "Vector2") and m.X or (#text * 9)
	end
	-- (fix round 1) a text's one-line width as the toast label draws it (design px), in the scale in use
	local function ownW(text)
		if WIDE then
			return strictW(text) / math.max(1, shared("Theme").MeasureSpare.Toast or 1)
		end
		return drawnW(text, 18)
	end
	local function words(s)
		return select(2, tostring(s):gsub("%S+", ""))
	end
	-- `text` wrapped as the label wraps it (greedy, by its own one-line widths) -> its lines
	local function wrapOwn(text, room)
		local lines, cur = {}, ""
		for word in tostring(text):gmatch("%S+") do
			local try = (cur == "") and word or (cur .. " " .. word)
			if cur == "" or ownW(try) <= room + 0.01 then
				cur = try
			else
				lines[#lines + 1] = cur
				cur = word
			end
		end
		if cur ~= "" then
			lines[#lines + 1] = cur
		end
		return lines
	end
	-- (fix round 4) a last word in brackets, "(-$3.1K)", is a whole part, no lone word
	local function loneEnd(lines)
		local n = #lines
		return n >= 2 and words(lines[n]) == 1 and not lines[n]:find("^%b()$") and words(lines[n - 1]) >= 3
	end
	-- (fix round 4) "Lv" at a line's end, its number on the next line
	local function lvEnd(lines)
		for i = 1, #lines - 1 do
			if (" " .. lines[i]):find("%sLv$") and lines[i + 1]:find("^%d") then
				return true
			end
		end
		return false
	end
	-- a label `full` design px wide whose text ends on a lone word (or, fix round 4, parts "Lv" from its number) that a
	-- narrowing of up to `most` px mends with room to spare (1.5 px each way), its line count kept
	local function mendable(text, full, most)
		local first = wrapOwn(text, full)
		local n = #first
		if not (loneEnd(first) or lvEnd(first)) then
			return false
		end
		for cut = 1, math.floor(most) do
			local good = true
			for _, off in ipairs({ -1.5, 0, 1.5 }) do
				local again = wrapOwn(text, full - cut + off)
				if #again > n then
					return false
				end
				good = good and #again == n and not loneEnd(again) and not lvEnd(again)
			end
			if good then
				return true
			end
		end
		return false
	end
	-- the lines a label's text takes at its own width (the label's own wrap: Mock.TextExtent, real widths when realText is on)
	local function labelLines(l)
		if not l then
			return 0
		end
		local k = scaleOf(l)
		local _, h = Mock.TextExtent(l, l.AbsoluteSize.X / math.max(k, 1e-6))
		local lineH = l.TextSize * (l.LineHeight or 1)
		return math.max(1, math.floor(h / lineH + 0.5))
	end
	-- a label's design width (its AbsoluteSize over its scale)
	local function designW(l)
		return l.AbsoluteSize.X / math.max(scaleOf(l), 1e-6)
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
	local WINDOWS = {
		feed = function()
			client("Controllers/CareController").Open("Feed", { Slot = 4 })
		end,
		garden = function()
			client("Controllers/CareController").Open("Garden", { Slot = 4 })
		end,
		index = function()
			KC.toClient("OpenPanel", "Index", nil)
		end,
		dungeon = function()
			KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
		end,
		settings = function()
			KC.toClient("OpenPanel", "Settings", nil)
		end,
	}

	-- the tutorial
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
		text = (text:gsub("{RaidMinutes}", "20"))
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
		return { Gui = gui, Root = root, Main = find(root, "Main"), Fold = find(root, "Fold"), Portrait = find(root, "Portrait") }
	end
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
	local function tutorialState()
		local TC = client("Controllers/TutorialController")
		return (TC and type(TC.GetState) == "function") and TC.GetState() or nil
	end
	-- fn() with the tutorial off ("off") or folded on a step (a number), put back after
	local function withTutorial(mode, fn)
		local saved = tutorialState()
		if mode == "off" then
			tutorialOff()
		else
			tutorialFolded(mode)
		end
		local ok, err = pcall(fn)
		if saved then
			KC.toClient("TutorialState", saved)
			KC.advance(1)
		else
			tutorialOff()
		end
		if not ok then
			error(err, 0)
		end
	end

	-- a touch phone at w x h in the lobby (no match, no battle, every window closed), RUN and DASH up, the real text widths
	local function at(w, h, label, fn)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = true, false, false
		Mock.SetViewport(w, h)
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		closeAll()
		local MC = client("Controllers/MovementController")
		local mobile = pg():FindFirstChild("MobileControls")
		local keys = nil
		if not (mobile and mobile.Enabled) and MC and type(MC._TouchButtons) == "function" then
			keys = MC._TouchButtons(true)
		end
		local restore = realText()
		KC.advance(1.2)
		clear()
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		clear()
		restore()
		closeAll()
		if keys ~= nil then
			MC._TouchButtons(false)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end
	-- a screen of the client world (PC, tablet, portrait phone)
	local function atClient(w, h, touch, label, fn)
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		closeAll()
		local restore = realText()
		KC.advance(1.2)
		clear()
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		clear()
		restore()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	-- the things a line keeps MIN_GAP of ink off: the touch keys, the menu tiles (their roots' ink), the shown vitals -> problems
	local function menuTiles()
		local out = {}
		local gui = pg():FindFirstChild("NimbusMenu")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d:IsA("GuiObject") and (d.Name:sub(1, 6) == "Entry_" or d.Name:sub(1, 5) == "Gear_") and shown(d) and d.AbsoluteSize.X > 4 then
				out[#out + 1] = { Name = d.Name, Obj = d, Ink = ink(d) }
			end
		end
		return out
	end
	local function clearOf(x)
		local bad = {}
		local mobile = pg():FindFirstChild("MobileControls")
		for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 and air(x.Ink, ink(d)) < MIN_GAP - 0.05 then
				bad[#bad + 1] = fmt("key %s %s (%.1f)", d.Name, show(ink(d)), air(x.Ink, ink(d)))
			end
		end
		for _, t in ipairs(menuTiles()) do
			if air(x.Ink, t.Ink) < MIN_GAP - 0.05 then
				bad[#bad + 1] = fmt("tile %s %s (%.1f)", t.Name, show(t.Ink), air(x.Ink, t.Ink))
			end
		end
		local hud = pg():FindFirstChild("NimbusHud")
		local v = hud and hud:FindFirstChild("Vitals", true)
		if v and shown(v) and v.AbsoluteSize.X > 4 and air(x.Ink, ink(v)) < MIN_GAP - 0.05 then
			bad[#bad + 1] = fmt("vitals %s (%.1f)", show(ink(v)), air(x.Ink, ink(v)))
		end
		return bad
	end
	-- the menu box's left edge and the bottom of the menu tiles' drawn ink (their painted parts, edges included)
	local function menuRoom()
		local gui = pg():FindFirstChild("NimbusMenu")
		local column = gui and gui:FindFirstChild("MenuColumn", true)
		local x0, inkB = nil, nil
		for _, d in ipairs(column and column:GetDescendants() or {}) do
			if d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0.5 and d.AbsoluteSize.Y > 0.5 then
				if d.Name:sub(1, 6) == "Entry_" or d.Name:sub(1, 5) == "Gear_" then
					x0 = math.min(x0 or math.huge, rect(d).X)
				end
				if draws(d) then
					inkB = math.max(inkB or -math.huge, ink(d).B)
				end
			end
		end
		return x0, inkB
	end
	-- the whole-text checks of one line -> problems
	local function wholeLine(x)
		local bad = {}
		local text = x.Text
		if text:find("%.%.%.") then
			bad[#bad + 1] = "a '...'"
		end
		if text:find("Power %d") or text:find("Health %d") or text:find("Speed %d") then
			bad[#bad + 1] = "the stats"
		end
		if x.Label and x.Label.TextFits == false then
			bad[#bad + 1] = "TextFits false"
		end
		local n = labelLines(x.Label)
		if n > 2 and x.Slim then
			bad[#bad + 1] = n .. " lines"
		end
		if x.Slim and x.Label and n <= 2 then
			-- (fix round 1) by the label's own wrap, in the face it draws: no lone last word a narrowing mends, none a narrowing
			-- made, and a 2-line box only for words that do not fit one line
			local narrow = tonumber(x.Card:GetAttribute("Narrow")) or 0
			local full = designW(x.Label) + narrow
			local own = wrapOwn(text, designW(x.Label))
			if loneEnd(own) and (narrow > 0 or mendable(text, full, full / 2)) then
				bad[#bad + 1] = fmt("ends on the lone word '%s' by the label's own wrap (label %.1f design px, narrowed %g)", own[#own], designW(x.Label), narrow)
			end
			if lvEnd(own) then
				bad[#bad + 1] = fmt("'Lv' parted from its number: '%s'", table.concat(own, " / "))
			end
			if x.Lines == 2 and ownW(text) <= full - 2 then
				bad[#bad + 1] = fmt("a 2-line box for words that fit one line (%.1f in %.1f design px)", ownW(text), full)
			end
		end
		return bad
	end
	local function describe(x)
		return fmt("'%s' %s slim %s home %s lines %s/%d tier %s", x.Text, show(x.Box), tostring(x.Slim), tostring(x.Home), tostring(x.Lines),
			labelLines(x.Label), tostring(x.Tier))
	end
	-- one line at a home: send `key`, 0.9 s, the shown lines
	local function one(key, dur)
		send(key, dur or 8)
		KC.advance(0.9)
		return toasts()
	end

	-- every card in the notify gui, the leaving ones too -> { { Of, Text, Box, A (its face's transparency), Leaving, Card } }
	local function cards()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) then
				local l = d:FindFirstChild("Text")
				out[#out + 1] = { Card = d, Text = l and tostring(l.Text) or "", Of = d:GetAttribute("StripOf") or (l and tostring(l.Text)) or "",
					Box = rect(d), A = d.BackgroundTransparency, Leaving = d:GetAttribute("Leaving") == true }
			end
		end
		return out
	end
	-- fn() in a climb of n climbers (MatchState), or on the portal pad (n = "party"), put back after
	local function inClimb(n, fn)
		local Config = shared("Config")
		local ALL = { { UserId = lp.UserId, Name = lp.Name, Health = 0.45, Downed = false, Finished = false, Tokens = 3 },
			{ UserId = 77, Name = "Buddy", Health = 0.8, Downed = false, Finished = false, Tokens = 4 },
			{ UserId = 78, Name = "Cloudy", Health = 0.6, Downed = false, Finished = false, Tokens = 1 },
			{ UserId = 79, Name = "Mia", Health = 0.6, Downed = false, Finished = false, Tokens = 1 } }
		if n == "party" then
			KC.toClient("PartyState", { PortalId = "Obby", Level = "Medium", Stars = 2, LeaderUserId = lp.UserId, DifficultyName = "Medium",
				Players = { { UserId = lp.UserId, Name = lp.Name }, { UserId = 77, Name = "Buddy" } }, Max = 4, Countdown = 25, Locked = false })
		else
			lp:SetAttribute(Config.Attr.InMatch, true)
			local st = KC.matchState({})
			st.Members = {}
			for i = 1, n do
				st.Members[i] = ALL[i]
			end
			KC.toClient("MatchState", st)
		end
		KC.advance(2.5)
		local ok, err = pcall(fn)
		if n == "party" then
			KC.toClient("PartyState", nil)
		else
			KC.toClient("MatchState", nil)
			lp:SetAttribute(Config.Attr.InMatch, false)
		end
		KC.advance(0.6)
		if not ok then
			error(err, 0)
		end
	end
	-- the HUD parts a line may not lie on in a climb -> problems (the vitals bar, the match and party panels, the coins)
	local function hudOver(x)
		local out = {}
		local hud = pg():FindFirstChild("NimbusHud")
		for _, n in ipairs({ "Vitals", "MatchPanel", "PartyPanel", "TopRight", "CurrencyStack" }) do
			local o = hud and hud:FindFirstChild(n, true)
			if o and o:IsA("GuiObject") and shown(o) and o.AbsoluteSize.X > 4 and o.AbsoluteSize.Y > 4 and draws(o) and air(x.Ink, rect(o)) < 0 then
				out[#out + 1] = fmt("%s %s", n, show(rect(o)))
			end
		end
		local gui = hud
		local function at2(name)
			local v = gui and gui:GetAttribute(name)
			return type(v) == "number" and v or 0
		end
		-- (the corners HudController publishes, gui px)
		local dy = (gui and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		if at2("TopLeftRight") > 0 and x.Box.X < at2("TopLeftRight") and x.Box.Y - dy < at2("TopLeftBottom") then
			out[#out + 1] = fmt("the top-left card (to %.0f,%.0f)", at2("TopLeftRight"), at2("TopLeftBottom") + dy)
		end
		if at2("TopRightLeft") > 0 and x.Box.R > at2("TopRightLeft") and x.Box.Y - dy < at2("TopRightBottom") then
			out[#out + 1] = fmt("the coins (from %.0f, to %.0f)", at2("TopRightLeft"), at2("TopRightBottom") + dy)
		end
		return out
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_match (fix round 1): a climb. Under the top-left match card the top home stood on the climber's vitals (3 or 4
	-- climbers) or in the middle of the view (1 or 2) on phones 640 to 812 wide
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_match = guarded("hc_t33_match", function()
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 720, 360 }, { 736, 414 }, { 740, 360 }, { 780, 360 }, { 800, 360 }, { 812, 375 }, { 844, 390 }, { 851, 393 }, { 896, 414 },
			{ 932, 430 } }) do
			local gate = sz[1] == 640 or sz[1] == 667 or sz[1] == 780 or sz[1] == 800 or sz[1] == 844
			for _, n in ipairs(gate and { 1, 2, 3, 4 } or { 1, 4 }) do
				at(sz[1], sz[2], "t33 climb of " .. n, function(tag)
					withTutorial("off", function()
						inClimb(n, function()
							local place = nil
							for _, key in ipairs({ "tok25", "tok30p", "cp", "lv" }) do
								local x = one(key)[1]
								if T.check(x ~= nil, tag .. " " .. key .. ": the line shows") then
									T.info(tag .. " " .. key .. ": " .. describe(x))
									local bad = wholeLine(x)
									for _, b in ipairs(clearOf(x)) do
										bad[#bad + 1] = b
									end
									for _, b in ipairs(hudOver(x)) do
										bad[#bad + 1] = b
									end
									if not onScreen(x.Box, sz[1], sz[2]) then
										bad[#bad + 1] = "off the screen"
									end
									-- the middle of the view, where the climber stands: 35 % to 65 % of the width, 35 % to 72 % of the height
									if x.Box.X < sz[1] * 0.65 - 1 and x.Box.R > sz[1] * 0.35 + 1 and x.Box.B > sz[2] * 0.35 and x.Box.Y < sz[2] * 0.72 then
										bad[#bad + 1] = "in the middle of the view"
									end
									T.check(x.Slim and #bad == 0, tag .. " " .. key .. ": the slim line is whole, clear of the vitals, the keys, the HUD's cards and the middle of the view",
										describe(x) .. ": " .. table.concat(bad, "; "))
									place = place or x.Box
									T.check(near(place.X, x.Box.X) and near(place.Y, x.Box.Y) and near(place.R, x.Box.R), tag .. " " .. key .. ": every toast at the same place", show(x.Box) .. " / " .. show(place))
								end
								clear()
							end
						end)
					end)
				end)
			end
		end
		-- (the portal pad, the party card up: hc_t33_pad)
		KC.flushErrors("hc_t33_match")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (fix round 2) the portal pad: hc_t33_pad. A party of `n` (the player its leader or not), with the real wallet or the test
	-- world's Tokens only, with or without the level picker open: { w, h, n, leader, wallet, picker }
	------------------------------------------------------------------------------------------------------------------
	local function onPad(o, fn)
		local Config = shared("Config")
		local cashA, gemsA, levelA = Config.Attr.Cash or "Cash", Config.Attr.Gems or "Gems", Config.Attr.ObbyLevel or "ObbyLevel"
		local old = { lp:GetAttribute(cashA), lp:GetAttribute(gemsA), lp:GetAttribute(levelA), lp:GetAttribute("PortalLocked") }
		if o.wallet then
			lp:SetAttribute(cashA, 48200)
			lp:SetAttribute(gemsA, 320)
		end
		if o.picker then
			lp:SetAttribute(levelA, "Hard")
		end
		local names, players = { lp.Name, "Buddy", "Cloudy", "Pip" }, {}
		for i = 1, o.n do
			players[i] = { UserId = i == 1 and lp.UserId or 76 + i, Name = names[i] }
		end
		KC.toClient("PartyState", { PortalId = "Obby", Level = o.picker and "Hard" or "Easy", Stars = o.picker and 3 or 1, LeaderUserId = o.leader and lp.UserId or nil, DifficultyName = o.picker and "Hard" or "Easy",
			Players = players, Max = 4, Countdown = 25, Locked = o.picker == true })
		KC.advance(1.2)
		if o.picker then
			lp:SetAttribute("PortalLocked", "Obby")
			KC.advance(0.6)
			KC.toClient("OpenPanel", "Obby", {})
			KC.advance(1.4)
		end
		local ok, err = pcall(fn)
		clear()
		if o.picker then
			local OC = client("Controllers/ObbyController")
			if OC and type(OC.Close) == "function" then
				pcall(OC.Close, true)
			end
			closeAll()
		end
		KC.toClient("PartyState", nil)
		lp:SetAttribute(cashA, old[1])
		lp:SetAttribute(gemsA, old[2])
		lp:SetAttribute(levelA, old[3])
		lp:SetAttribute("PortalLocked", old[4])
		KC.advance(0.8)
		if not ok then
			error(err, 0)
		end
	end
	-- the pad's parts as boxes in screen px: { name, box, the ink gap a line keeps }
	local function padParts(w, h)
		local out = {}
		local hud = pg():FindFirstChild("NimbusHud")
		local party = hud and hud:FindFirstChild("PartyPanel", true)
		if party and shown(party) and party.AbsoluteSize.X > 4 then
			out[#out + 1] = { "the party card", rect(party) }
		end
		local v = hud and hud:FindFirstChild("Vitals", true)
		if v and shown(v) and v.AbsoluteSize.X > 4 then
			out[#out + 1] = { "the vitals", ink(v) }
		end
		local dy = (hud and not hud.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		local L, B = hud:GetAttribute("TopRightLeft") or 0, hud:GetAttribute("TopRightBottom") or 0
		if L > 0 then
			out[#out + 1] = { "the coins", { X = L, Y = dy, R = w, B = B + dy } }
		end
		local mobile = pg():FindFirstChild("MobileControls")
		for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 then
				out[#out + 1] = { d.Name, ink(d) }
			end
		end
		for _, t in ipairs(menuTiles()) do
			out[#out + 1] = { t.Name, t.Ink }
		end
		for _, d in ipairs(openDocks()) do
			out[#out + 1] = { "the window", d }
		end
		if game:GetService("GuiService").TouchControlsEnabled ~= false then
			out[#out + 1] = { "the jump button", { X = w - 115, Y = h - 90, R = w - 45, B = h - 20 } }
			out[#out + 1] = { "the thumbstick", { X = 25, Y = h - 90, R = 95, B = h - 20 } }
		end
		return out
	end
	-- one line on the pad against every part -> problems. A thin line (28 px: the gap under the party card is a hair too low for
	-- a whole one) may stand closer over and under, never on anything
	local function padBad(x, w, h)
		local bad = wholeLine(x)
		local thin = near(x.Box.B - x.Box.Y, 28)
		for _, p in ipairs(padParts(w, h)) do
			local a = air(x.Ink, p[2])
			-- (the card's box ends on a part of a px: 0.3 of slack there)
			local card = p[1] == "the party card"
			if a < ((thin and (card or p[1] == "the vitals")) and 0.15 or card and MIN_GAP - 0.3 or MIN_GAP) - 0.05 then
				bad[#bad + 1] = fmt("%s %s (%.1f)", p[1], show(p[2]), a)
			end
		end
		if not onScreen(x.Ink, w, h) then
			bad[#bad + 1] = "off the screen"
		end
		return bad
	end
	S.hc_t33_pad = guarded("hc_t33_pad", function()
		local LOCKED, BEAT = "You're locked in the portal. Press Leave to step out.", "Beat Cloudy Climb to unlock Stormy Climb"
		local MORE = "Frostling Penguin and 1 more are ready to evolve!"
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 720, 360 }, { 736, 414 }, { 740, 360 }, { 780, 360 }, { 800, 360 }, { 844, 390 }, { 851, 393 }, { 896, 414 }, { 932, 430 } }) do
			for _, o in ipairs({ { n = 1 }, { n = 2, wallet = true }, { n = 2, leader = true }, { n = 2, leader = true, wallet = true }, { n = 3, leader = true }, { n = 4, leader = true }, { n = 4, leader = true, wallet = true },
				{ n = 2, leader = true, picker = true }, { n = 2, leader = true, picker = true, wallet = true }, { n = 4, leader = true, picker = true } }) do
				at(sz[1], sz[2], fmt("t33 pad, a party of %d%s%s%s", o.n, o.leader and ", its leader" or "", o.wallet and ", the real wallet" or "", o.picker and ", the level picker open" or ""), function(tag)
					withTutorial("off", function()
						onPad(o, function()
							local place = nil
							for _, t in ipairs({ { "tok25", SAY.tok25[1] }, { LOCKED, LOCKED }, { BEAT, BEAT }, { MORE, MORE } }) do
								local x = one(t[1], 2)[1]
								local short = t[2]:sub(1, 12)
								if T.check(x ~= nil, tag .. " '" .. short .. "': the line shows") then
									T.info(tag .. " '" .. short .. "': " .. describe(x))
									local bad = padBad(x, sz[1], sz[2])
									T.check(x.Slim and #bad == 0, tag .. " '" .. short .. "': the slim line is whole, on the screen and on nothing (the party card, the picker, the vitals, the coins, the keys, the thumbstick)",
										describe(x) .. ": " .. table.concat(bad, "; "))
									-- (the party card counts from its own left edge: beside it, under the menu tiles, there is room for a whole line)
									if o.picker and (sz[1] == 800 and o.n == 2 or sz[1] == 568 and o.n == 4) then
										T.check(x.Box.B - x.Box.Y >= 31.5, tag .. " '" .. short .. "': a whole line under the menu tiles, not the thin one", describe(x))
									end
									place = place or x.Box
									T.check(near(place.X, x.Box.X) and near(place.Y, x.Box.Y) and near(place.R, x.Box.R), tag .. " '" .. short .. "': every toast at the same place", show(x.Box) .. " / " .. show(place))
								end
								clear()
							end
						end)
					end)
				end)
			end
		end
		KC.flushErrors("hc_t33_pad")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_home_top
	------------------------------------------------------------------------------------------------------------------
	local TOP_PINS = { ["640x360"] = { 276, 70, 476 }, ["667x375"] = { 303, 70, 503 }, ["844x390"] = { 480, 70, 680 } }
	local function checkTop(tag, w, h, xs, pin)
		if not T.check(#xs == 1, tag .. ": one line shows", tostring(#xs)) then
			return
		end
		local x = xs[1]
		-- (fix round 1: at 568x320 the 200 px line stood 2.4 px from the menu column's fold tab: the column's slot, 190 px, same row)
		local slot = w == 568 and x.Home == "slot"
		T.check(x.Slim and (x.Home == "top" or slot), tag .. ": (part 1) the slim line at the top home (FightStrip, SlimHome 'top')", describe(x))
		T.check(onScreen(x.Box, w, h), tag .. ": the line is inside the screen", show(x.Box))
		local bad = clearOf(x)
		T.check(#bad == 0, tag .. ": the line keeps 4 px of ink off the keys, the menu tiles and the vitals", table.concat(bad, "; "))
		if pin then
			T.check(near(x.Box.X, pin[1]) and near(x.Box.Y, pin[2]) and near(x.Box.R, pin[3]) and near(x.Box.B - x.Box.Y, 32),
				tag .. fmt(": the pitch's box %d,%d..%d,%d (32 tall: one line), +-0.5", pin[1], pin[2], pin[3], pin[2] + 32), show(x.Box))
		else
			T.check(near(x.Box.R - x.Box.X, slot and 190 or 200) and near(x.Box.Y, 70) and near(x.Box.B - x.Box.Y, 32), tag .. ": the top home's rule: the column's width (250 design px at 0.8: 200 px) at the top edge (y 70), one line (32 px)",
				show(x.Box))
		end
	end
	S.hc_t33_home_top = guarded("hc_t33_home_top", function()
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			for _, mode in ipairs({ "off", 14 }) do
				at(sz[1], sz[2], "t33 top (tutorial " .. tostring(mode) .. ")", function(tag)
					withTutorial(mode, function()
						local xs = one("tok25")
						T.info(tag .. ": " .. (xs[1] and describe(xs[1]) or "no line"))
						checkTop(tag, sz[1], sz[2], xs, TOP_PINS[sz[1] .. "x" .. sz[2]])
						-- (lane hc-toast33 render check, head2 R1: the coin's sparkle touched the "+" of "+25") a reward slim line's
						-- sparkle keeps off its text, as a toast of several lines does (C1 review)
						local x = xs[1]
						local icon = x and x.Card:FindFirstChild("Icon")
						local sp = icon and icon:FindFirstChild("Sparkle")
						if T.check(x ~= nil and x.Slim and sp ~= nil and x.Label ~= nil, tag .. ": (setup) the token slim line and its sparkle") then
							local sr, lr = rect(sp), rect(x.Label)
							T.check(sr.R <= lr.X + 0.01, tag .. ": the slim line's sparkle keeps off its text", "sparkle " .. show(sr) .. ", text " .. show(lr))
						end
						clear()
						-- one at a time: the second waits and shows after the first has gone
						send("tok25", 3)
						KC.advance(0.3)
						send("poor", 3)
						KC.advance(0.6)
						T.check(#toasts() == 1 and waiting() == 1, tag .. ": a second line 0.3 s later waits (one line at a time)",
							fmt("%d shown, %d waiting", #toasts(), waiting()))
						local both, seen = 0, {}
						for _ = 1, math.floor(8 / FRAME) do
							KC.advance(FRAME)
							local list = toasts()
							local a, b = false, false
							for _, x in ipairs(list) do
								a = a or x.Of:find("+25", 1, true) ~= nil
								b = b or x.Of:find("Not enough", 1, true) ~= nil
							end
							both = both + ((a and b) and 1 or 0)
							seen.b = seen.b or b
						end
						T.check(both == 0 and seen.b, tag .. ": the second line shows only after the first has gone", fmt("frames with both %d, second seen %s", both, tostring(seen.b)))
					end)
				end)
			end
		end
		-- plain play: inside the screen and clear
		for _, sz in ipairs({ { 568, 320 }, { 720, 360 }, { 780, 360 }, { 800, 360 }, { 896, 414 }, { 932, 430 } }) do
			at(sz[1], sz[2], "t33 top plain", function(tag)
				withTutorial("off", function()
					local xs = one("tok25")
					T.info(tag .. ": " .. (xs[1] and describe(xs[1]) or "no line"))
					checkTop(tag, sz[1], sz[2], xs, nil)
				end)
			end)
		end
		-- (Review Focus 1) turned to portrait and back: every line shows, in send order
		at(640, 360, "t33 top turn", function(tag)
			withTutorial("off", function()
				send("tok25", 4)
				KC.advance(0.27)
				send("cp", 4)
				KC.advance(0.27)
				send("poor", 4)
				KC.advance(0.6)
				local order, last = {}, nil
				local function note()
					for _, x in ipairs(toasts()) do
						local key = x.Of:find("+25", 1, true) and "tok25" or x.Of:find("Checkpoint", 1, true) and "cp" or x.Of:find("Not enough", 1, true) and "poor" or nil
						if key and not order[key] then
							order[key] = #order + 1
							order[#order + 1] = key
						end
					end
				end
				note()
				Mock.SetViewport(360, 640)
				KC.advance(1)
				local xs = toasts()
				local slim = false
				for _, x in ipairs(xs) do
					slim = slim or x.Slim
				end
				T.check(#xs >= 1 and not slim, tag .. ": in portrait the column shows (no slim line)", fmt("%d shown, slim %s", #xs, tostring(slim)))
				note()
				Mock.SetViewport(640, 360)
				KC.advance(1)
				xs = toasts()
				local allSlim = #xs >= 1
				for _, x in ipairs(xs) do
					allSlim = allSlim and x.Slim
				end
				note()
				T.check(allSlim or #xs == 0, tag .. ": back in landscape the slim line shows again", fmt("%d shown", #xs))
				for _ = 1, 60 do
					KC.advance(0.25)
					note()
					if #toasts() == 0 and waiting() == 0 then
						break
					end
				end
				-- (fix round 5, owner decision 45: a refused tap goes next in line; was tok25, cp, poor)
				T.check(order[1] == "tok25" and order[2] == "poor" and order[3] == "cp", tag .. ": all three lines show, the refused tap's next in line",
					table.concat(order, ", "))
			end)
		end)
		KC.flushErrors("hc_t33_home_top")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_home_dock
	------------------------------------------------------------------------------------------------------------------
	local DOCK_PINS = {
		["568x320"] = { 20, 214.1, 176 }, ["640x360"] = { 20, 234.1, 200 }, ["667x375"] = { 20, 242.1, 209 },
		["736x414"] = { 20, 320.3, 238 }, ["780x360"] = { 20, 234.1, 282 },
	}
	-- the dock home's rule against the room the screen shows -> the box it wants { X, Y, R }
	local function dockRule()
		local x0, inkB = menuRoom()
		local winX0 = nil
		for _, d in ipairs(openDocks()) do
			winX0 = math.min(winX0 or math.huge, d.X)
		end
		if not (x0 and inkB and winX0) then
			return nil
		end
		return { X = x0, Y = inkB + 8, R = math.min(x0 + 320, winX0 - 8) }, winX0
	end
	local function checkDock(tag, w, h, x, pin)
		local rule0 = dockRule()
		local hud = pg():FindFirstChild("NimbusHud")
		local v = hud and hud:FindFirstChild("Vitals", true)
		if rule0 and v and shown(v) and v.AbsoluteSize.X > 4 and rule0.Y + 32 + 2 + MIN_GAP > ink(v).Y then
			-- (fix round 1, "B+ everywhere": it was the old card with the stats) the slim line in the column's own slot
			local bad = wholeLine(x)
			for _, b in ipairs(clearOf(x)) do
				bad[#bad + 1] = b
			end
			for _, d in ipairs(openDocks()) do
				if air(x.Ink, d) < MIN_GAP - 0.05 then
					bad[#bad + 1] = fmt("window %s (%.1f)", show(d), air(x.Ink, d))
				end
			end
			T.info(fmt("%s: the dock home's line would reach the vitals (%s): %s", tag, show(ink(v)), describe(x)))
			T.check(x.Slim and x.Home == "slot" and onScreen(x.Box, w, h) and #bad == 0, tag .. ": where the dock home's line would meet the vitals, the slim line in the column's slot, whole and clear",
				describe(x) .. ": " .. table.concat(bad, "; "))
			return
		end
		T.check(x.Slim and x.Home == "dock", tag .. ": (part 1) the slim line at the dock home (FightStrip, SlimHome 'dock')", describe(x))
		local rule, winX0 = dockRule()
		if rule then
			T.check(near(x.Box.X, rule.X) and near(x.Box.Y, rule.Y) and near(x.Box.R, rule.R), tag .. ": the dock home's rule: x0 the menu box's, y0 8 px under the menu tiles' ink, x1 min(x0 + 320, window x0 - 8)",
				show(x.Box) .. " want " .. show({ X = rule.X, Y = rule.Y, R = rule.R, B = rule.Y + 32 }))
			T.check(winX0 - x.Box.R >= 8 - 0.5, tag .. ": the line's box 8 px off the window", fmt("x1 %.1f, window x0 %.1f", x.Box.R, winX0))
		else
			T.check(false, tag .. ": (setup) the menu tiles and the docked window are read")
		end
		if pin then
			T.check(near(x.Box.X, pin[1]) and near(x.Box.Y, pin[2]) and near(x.Box.R, pin[3]), tag .. fmt(": the pitch's box %g,%g..%g (+-0.5)", pin[1], pin[2], pin[3]), show(x.Box))
		end
		local bad = clearOf(x)
		for _, d in ipairs(openDocks()) do
			if air(x.Ink, d) < MIN_GAP - 0.05 then
				bad[#bad + 1] = fmt("window %s (%.1f)", show(d), air(x.Ink, d))
			end
		end
		T.check(onScreen(x.Box, w, h) and #bad == 0, tag .. ": inside the screen, 4 px of ink off the window, the keys and the menu tiles", table.concat(bad, "; "))
	end
	S.hc_t33_home_dock = guarded("hc_t33_home_dock", function()
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 720, 360 }, { 740, 360 }, { 800, 360 }, { 844, 390 },
			{ 851, 393 }, { 896, 414 }, { 926, 428 }, { 932, 430 } }) do
			for _, win in ipairs({ "feed", "garden", "index", "dungeon", "settings" }) do
				at(sz[1], sz[2], "t33 dock " .. win, function(tag)
					withTutorial("off", function()
						WINDOWS[win]()
						KC.advance(1.5)
						if not T.check(#openDocks() >= 1, tag .. ": (setup) the window is docked", tostring(#openDocks())) then
							return
						end
						local xs = one("tok25")
						T.info(tag .. ": " .. (xs[1] and describe(xs[1]) or "no line"))
						if T.check(#xs == 1, tag .. ": one line shows", tostring(#xs)) then
							checkDock(tag, sz[1], sz[2], xs[1], win == "feed" and DOCK_PINS[sz[1] .. "x" .. sz[2]] or nil)
							-- (fix round 1) it shows and goes in its place: a slide would cross the window
							T.check(xs[1].Card:GetAttribute("InPlace") == true, tag .. ": the line shows in its place beside the window (no slide)")
						end
						clear()
						local lv = one("lv")[1]
						local bad = lv and wholeLine(lv) or { "no line" }
						T.check(lv ~= nil and lv.Slim and #bad == 0, tag .. ": a level-up is the slim line too, no stats", (lv and describe(lv) or "") .. ": " .. table.concat(bad, "; "))
					end)
				end)
			end
		end
		-- (fix round 1) the menu column folded away beside a window: no menu tiles to stand under, still the slim line, one at a time
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 }, { 896, 414 } }) do
			for _, win in ipairs({ "feed", "index" }) do
				at(sz[1], sz[2], "t33 dock folded menu " .. win, function(tag)
					withTutorial("off", function()
						local MC = client("Controllers/MenuController")
						MC.SetColumnCollapsed(true)
						KC.advance(1)
						WINDOWS[win]()
						KC.advance(1.5)
						send("lv", 6)
						KC.advance(0.3)
						send("poor", 6)
						KC.advance(0.9)
						local xs = toasts()
						local x = xs[1]
						local bad = x and wholeLine(x) or { "no line" }
						for _, b in ipairs(x and clearOf(x) or {}) do
							bad[#bad + 1] = b
						end
						for _, d in ipairs(x and openDocks() or {}) do
							if air(x.Ink, d) < MIN_GAP - 0.05 then
								bad[#bad + 1] = fmt("window %s (%.1f)", show(d), air(x.Ink, d))
							end
						end
						T.info(tag .. ": " .. (x and describe(x) or "none"))
						T.check(x ~= nil and x.Home == "slot", tag .. ": not at the dock home (no menu tile shows to stand under)", x and describe(x) or "none")
						T.check(#xs == 1 and waiting() == 1 and x.Slim and #bad == 0, tag .. ": one slim line, whole and clear, the next one waiting",
							fmt("%d shown, %d waiting; %s: %s", #xs, waiting(), x and describe(x) or "none", table.concat(bad, "; ")))
						clear()
						closeAll()
						MC.SetColumnCollapsed(false)
						KC.advance(1)
					end)
				end)
			end
		end
		-- (fix round 1; owner decision 31's yielded path, mutant M2) the tutorial's lone tile beside a window, on every size: a line
		-- that fits rests 4 px or more off the tile's place, also while the tile is aside (a window that opens under a line)
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 }, { 896, 414 }, { 932, 430 } }) do
			at(sz[1], sz[2], "t33 dock tile", function(tag)
				withTutorial(14, function()
					WINDOWS.feed()
					KC.advance(1.6)
					local g = guideParts()
					local place = nil
					for _, o in ipairs({ g.Main, g.Portrait, find(g.Root, "QuestStrip") }) do
						if o and shown(o) and o.AbsoluteSize.X > 4 then
							place = ink(o)
							break
						end
					end
					if not T.check(place ~= nil, tag .. ": (setup) the tutorial's guide shows beside the window") then
						return
					end
					closeAll()
					send("tok25", 8)
					KC.advance(0.6)
					WINDOWS.feed()
					local near4, rests = 0, 0
					local last = nil
					for i = 1, 60 do
						KC.advance(FRAME)
						local x = toasts()[1]
						if x and i > 25 then
							rests = rests + 1
							last = x
							if air(x.Ink, place) < MIN_GAP - 0.05 then
								near4 = near4 + 1
							end
						end
					end
					T.info(fmt("%s: the guide's place %s; the line %s", tag, show(place), last and describe(last) or "none"))
					T.check(rests > 0 and near4 == 0, tag .. ": the line rests 4 px off the guide's place, also while the guide is aside", fmt("%d of %d frames within 4 px; %s", near4, rests, last and describe(last) or "none"))
					-- the yielded path itself (NotifyController's panelIn: a guide aside for a toast, ToastYield, still counts): where the
					-- line stands in the column's slot, kept off the guide, the guide stepping aside does not move it
					local x = toasts()[1]
					if x and x.Home == "slot" then
						local hidden = {}
						local tut = pg():FindFirstChild("NimbusTutorial")
						for _, n in ipairs({ "Slide" }) do -- (the holder TutorialController hides and stamps)
							local o = tut and tut:FindFirstChild(n, true)
							if o and shown(o) then
								hidden[#hidden + 1] = { o, o:GetAttribute("ToastYield") }
							end
						end
						local function place2()
							local nc = NC()
							nc.PlaceColumn()
							return rect(x.Card)
						end
						local before = place2()
						for _, h in ipairs(hidden) do
							h[1].Visible = false
						end
						local gone = place2()
						for _, h in ipairs(hidden) do
							h[1]:SetAttribute("ToastYield", true)
						end
						local aside = place2()
						for _, h in ipairs(hidden) do
							h[1].Visible = true
							h[1]:SetAttribute("ToastYield", h[2])
						end
						place2()
						T.check(#hidden > 0 and not (near(gone.X, before.X) and near(gone.Y, before.Y)), tag .. ": (setup) without the guide the line would stand elsewhere", show(gone) .. " / " .. show(before))
						T.check(near(aside.X, before.X) and near(aside.Y, before.Y) and near(aside.R, before.R), tag .. ": (decision 31, the yielded path) the guide aside for a toast still counts: the line stays where it is",
							show(aside) .. " / " .. show(before))
					end
				end)
			end)
		end
		-- a bare dock that keeps the thumbstick keeps the column
		at(640, 360, "t33 dock bare", function(tag)
			withTutorial("off", function()
				local NeonKit = client("UI/NeonKit")
				local gui = Instance.new("ScreenGui")
				gui.Name = "HcT33DockTest"
				gui.Parent = pg()
				local holder = Instance.new("Frame")
				holder.Name = "Holder"
				holder.Parent = gui
				local dock = NeonKit.Dock(holder, nil, 560, 560)
				KC.advance(0.3)
				local xs = one("tok25")
				local slim = false
				for _, x in ipairs(xs) do
					slim = slim or x.Slim
				end
				T.check(#xs >= 1 and not slim, tag .. ": a bare dock that keeps the thumbstick keeps the column (no slim line)", xs[1] and describe(xs[1]) or "none")
				clear()
				if dock and dock.Disconnect then
					pcall(dock.Disconnect)
				end
				gui:Destroy()
				KC.advance(0.2)
			end)
		end)
		-- (Review Focus 2) a line at the top home, then the Food Machine opens and closes
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 } }) do
			at(sz[1], sz[2], "t33 dock move", function(tag)
				withTutorial("off", function()
					local xs = one("tok25", 9)
					T.check(xs[1] ~= nil and xs[1].Home == "top", tag .. ": (setup) the line at the top home", xs[1] and describe(xs[1]) or "none")
					WINDOWS.feed()
					local listed, homed, over = nil, nil, 0
					for i = 1, 60 do
						KC.advance(FRAME)
						local docks = openDocks()
						if #docks >= 1 and not listed then
							listed = i
						end
						local x = toasts()[1]
						if x and listed and not homed and x.Home == "dock" then
							homed = i
						end
						for _, d in ipairs(docks) do
							if x and air(x.Ink, d) < 0 then
								over = over + 1
							end
						end
					end
					T.check(listed ~= nil and homed ~= nil and homed - listed <= 1, tag .. ": the line is at the dock home within one frame of the dock being listed",
						fmt("listed on frame %s, at the dock home on frame %s", tostring(listed), tostring(homed)))
					T.check(over == 0, tag .. ": the line is over the window on no frame", tostring(over))
					closeAll()
					KC.advance(0.6)
					local x = toasts()[1]
					T.check(x ~= nil and x.Home == "top", tag .. ": the window closed, the line is back at the top home", x and describe(x) or "none")
				end)
			end)
		end
		KC.flushErrors("hc_t33_home_dock")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_home_keep (client world): the column as built
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_home_keep = guarded("hc_t33_home_keep", function()
		local lines = {}
		-- (fix round 1) at the older smoke scale (the base record's) and at Roblox's widths, where "need $15K" is whole on one line
		for _, wide in ipairs({ true, false }) do
		WIDE = wide
		for _, c in ipairs({ { 900, 600, false }, { 1024, 768, true }, { 1280, 720, false }, { 1920, 1080, false }, { 390, 844, true }, { 360, 640, true } }) do
			atClient(c[1], c[2], c[3], (wide and "t33 keep" or "t33 keep, real widths") .. (c[3] and " touch" or ""), function(tag)
				withTutorial("off", function()
					send("tok25", 8)
					KC.advance(0.3)
					send("poor", 8)
					KC.advance(0.9)
					local xs = toasts()
					local slim = false
					for _, x in ipairs(xs) do
						slim = slim or x.Slim
					end
					T.check(#xs == 2 and not slim, tag .. ": the column as built: two toasts at once, no slim line", fmt("%d shown, slim %s", #xs, tostring(slim)))
					lines[#lines + 1] = fmt("%s | %d toasts", tag, #xs)
					for i, x in ipairs(xs) do
						lines[#lines + 1] = fmt("%s | toast %d %.1f,%.1f %.1fx%.1f '%s'", tag, i, x.Box.X, x.Box.Y, x.Box.R - x.Box.X, x.Box.B - x.Box.Y, x.Of)
					end
					if not wide then
						for _, t in ipairs({ "Not enough Cash: need $15K", "Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98" }) do
							clear()
							KC.toClient("Notify", t, "bad", 8)
							KC.advance(0.9)
							for _, x in ipairs(toasts()) do
								lines[#lines + 1] = fmt("%s | alone %.1f,%.1f %.1fx%.1f '%s'", tag, x.Box.X, x.Box.Y, x.Box.R - x.Box.X, x.Box.B - x.Box.Y, x.Of)
								T.check(x.Label.TextFits ~= false, tag .. ": '" .. t .. "' is whole in its card", describe(x))
							end
						end
					end
				end)
			end)
		end
		end
		WIDE = false
		if recordMode() then
			local fh = io.open(RECORD .. ".new", "wb")
			if fh then
				fh:write(table.concat(lines, "\n") .. "\n")
				fh:close()
			end
			T.check(false, "t33 keep: record mode wrote " .. RECORD .. ".new (move it onto the record by hand, on the base only)")
			return
		end
		local want = readLines(RECORD)
		if T.check(want ~= nil and #want > 0, "t33 keep: (same as base) the base record hc_t33_keep_base.txt exists") then
			local diff = {}
			for i = 1, math.max(#want, #lines) do
				if want[i] ~= lines[i] then
					diff[#diff + 1] = fmt("line %d: base '%s' head '%s'", i, tostring(want[i]), tostring(lines[i]))
				end
			end
			T.check(#diff == 0, "t33 keep: (S10 Keep) PC, tablet and portrait toast rects equal the base record (green on 279393d1 by design; red on mutant K1)",
				table.concat(diff, " | "))
		end
		KC.flushErrors("hc_t33_home_keep")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_lines
	------------------------------------------------------------------------------------------------------------------
	-- the pitch's forms and line counts (the strict measure): { size, home ("top" | window), key, text (whole form), lines }
	local LINES = {
		{ "640x360", "top", "tok25", "+25 Cloud Tokens", 1 }, { "667x375", "top", "tok25", "+25 Cloud Tokens", 1 }, { "844x390", "top", "tok25", "+25 Cloud Tokens", 1 },
		{ "640x360", "top", "tok30p", "+30 Cloud Tokens (pets +5)", 2 }, { "667x375", "top", "tok30p", "+30 Cloud Tokens (pets +5)", 2 },
		{ "844x390", "top", "tok30p", "+30 Cloud Tokens (pets +5)", 2 },
		{ "640x360", "top", "poor", "Not enough Cloud Tokens", 2 }, { "667x375", "top", "poor", "Not enough Cloud Tokens", 2 },
		{ "640x360", "top", "lv", "Biscuit Bear reached Lv 4!", 2 }, { "667x375", "top", "lv", "Biscuit Bear reached Lv 4!", 2 },
		{ "844x390", "top", "lv", "Biscuit Bear reached Lv 4!", 2 },
		{ "640x360", "top", "index", "Every Legendary pet found!", 2 }, { "667x375", "top", "index", "Every Legendary pet found!", 2 },
		{ "640x360", "feed", "tok25", "+25 Cloud Tokens", 2 }, { "640x360", "feed", "tok30p", "+30 Cloud Tokens (pets +5)", 2 },
		{ "568x320", "feed", "poor", "Not enough Cloud Tokens", 2 }, { "640x360", "feed", "poor", "Not enough Cloud Tokens", 2 },
		{ "667x375", "feed", "poor", "Not enough Cloud Tokens", 2 }, { "736x414", "feed", "poor", "Not enough Cloud Tokens", 2 },
		{ "780x360", "feed", "poor", "Not enough Cloud Tokens", 1 },
		{ "640x360", "feed", "lv", "Biscuit Bear reached Lv 4!", 2 }, { "667x375", "feed", "lv", "Biscuit Bear reached Lv 4!", 2 },
		{ "568x320", "feed", "evo", "Pebble Pup can evolve!", 2 }, { "736x414", "feed", "evo", "Pebble Pup can evolve!", 2 },
		{ "780x360", "feed", "evo", "Pebble Pup can evolve!", 1 },
		{ "640x360", "feed", "1/5 +25 Cloud Tokens", "1/5 +25 Cloud Tokens", 2 }, { "667x375", "feed", "1/5 +25 Cloud Tokens", "1/5 +25 Cloud Tokens", 2 },
	}
	S.hc_t33_lines = guarded("hc_t33_lines", function()
		local bySize = {}
		local order = {}
		for _, row in ipairs(LINES) do
			local k = row[1] .. "|" .. row[2]
			if not bySize[k] then
				bySize[k] = {}
				order[#order + 1] = k
			end
			table.insert(bySize[k], row)
		end
		-- (fix round 1) at Roblox's widths and at the wider smoke scale: the page's "the build takes the line's height from the
		-- real text size", so the pitch's 2-line rows (its strict card measure) are 1 line where the label holds the words
		local two = { [true] = 0, [false] = 0 }
		for _, wide in ipairs({ false, true }) do
			WIDE = wide
			for _, k in ipairs(order) do
				local sz, home = k:match("^(%d+x%d+)|(%a+)$")
				local w, h = sz:match("(%d+)x(%d+)")
				w, h = tonumber(w), tonumber(h)
				at(w, h, "t33 lines " .. home .. (wide and " (wide face)" or ""), function(tag)
					withTutorial("off", function()
						if home ~= "top" then
							WINDOWS[home]()
							KC.advance(1.5)
						end
						for _, row in ipairs(bySize[k]) do
							local xs = one(row[3])
							local x = xs[1]
							local t2 = tag .. " '" .. row[4] .. "'"
							if T.check(x ~= nil, t2 .. ": the line shows") then
								T.info(t2 .. ": " .. describe(x))
								local room = designW(x.Card) - 2 * 6 - (22 + 6)
								local want = ownW(row[4]) <= room and 1 or 2
								if want ~= row[5] then
									T.info(fmt("%s: %d line(s), the pitch's card measure drew %d: the label draws %.1f of %.1f design px", t2, want, row[5], ownW(row[4]), room))
								end
								two[wide] = two[wide] + (want == 2 and 1 or 0)
								T.check(x.Slim and x.Text == row[4] and x.Lines == want, t2 .. fmt(": the slim line reads '%s' on %d line(s): as many as the label draws", row[4], want), describe(x))
								local bad = wholeLine(x)
								T.check(#bad == 0, t2 .. ": whole (TextFits), no '...', no stats, at most 2 lines, no lone last word", table.concat(bad, "; "))
								T.check(near(x.Box.B - x.Box.Y, x.Lines == 2 and 52 or 32), t2 .. ": 32 px tall on 1 line, 52 on 2 (65 design px at 0.8)", show(x.Box))
							end
							clear()
						end
					end)
				end)
			end
		end
		WIDE = false
		T.check(two[true] >= 5, "t33 lines: (the check can fail) the wider face takes 2 lines for at least 5 rows", tostring(two[true]))
		-- (Review Focus 4) a 2-line line through a device-words change and a resize
		at(640, 360, "t33 lines reword", function(tag)
			withTutorial("off", function()
				local xs = one("Obsidian Phoenix left the garden and joined Team 2!", 12)
				T.check(xs[1] ~= nil and xs[1].Lines == 2, tag .. ": (setup) a 2-line line", xs[1] and describe(xs[1]) or "none")
				local steps = {
					{ "keyboard", function()
						UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = false, true, true
					end },
					{ "touch", function()
						UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = true, false, false
					end },
					{ "844x390", function()
						Mock.SetViewport(844, 390)
					end },
				}
				for _, st in ipairs(steps) do
					st[2]()
					KC.advance(0.7)
					local x = toasts()[1]
					if T.check(x ~= nil, tag .. " after " .. st[1] .. ": the line still shows") then
						local bad = wholeLine(x)
						T.check(#bad == 0, tag .. " after " .. st[1] .. ": the form is chosen again and stays whole", describe(x) .. " " .. table.concat(bad, "; "))
					end
				end
				Mock.SetViewport(640, 360)
			end)
		end)
		KC.flushErrors("hc_t33_lines")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_live57
	------------------------------------------------------------------------------------------------------------------
	-- (fix round 4) TycoonService's upgrade line at every station's name length and price length
	local UPGRADES = {}
	for _, u in ipairs({ { "Vault", 2, "$110K" }, { "Berry Farm", 8, "$3.1K" }, { "Berry Farm", 2, "$70" }, { "Food Machine", 2, "$22K" }, { "Pet Garden", 4, "$1.4K" }, { "Training Place", 2, "$140K" },
		{ "Training Place", 10, "$1.25M" }, { "Fusion Machine", 2, "$420K" } }) do
		UPGRADES[#UPGRADES + 1] = fmt("%s is now Lv %d! (-%s)", u[1], u[2], u[3])
	end
	-- hc_t33_lv (fix round 4): "Lv" and its number stay on one line on every slim line, and a price in brackets may stand alone:
	-- "Berry Farm is now Lv 8! / (-$3.1K)", as the column's card broke it
	-- (568x320, no gate size: the one where most of them would break there by their own width, 155 design px of text)
	S.hc_t33_lv = guarded("hc_t33_lv", function()
		local two = 0
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 800, 360 }, { 844, 390 } }) do
			for _, home in ipairs({ "home", "feed", "top" }) do
				at(sz[1], sz[2], "t33 lv " .. home, function(tag)
					withTutorial("off", function()
						if home == "home" then
							KC.toClient("OpenPanel", "Home", {})
						elseif home ~= "top" then
							WINDOWS[home]()
						end
						KC.advance(1.5)
						local bad = {}
						for i, text in ipairs(UPGRADES) do
							for _, n in ipairs({ 1, 2 }) do -- (with its "x2" too)
								for _ = 1, n do
									KC.toClient("Notify", text, "good", 6)
								end
								KC.advance(0.9)
								local x = toasts()[1]
								local rows = x and x.Label and wrapOwn(x.Text, designW(x.Label)) or {}
								two = two + (#rows == 2 and 1 or 0)
								if not x or not x.Slim or lvEnd(rows) or not x.Text:find("Lv %d+!") or (n == 1 and x.Text ~= text) then
									bad[#bad + 1] = "'" .. table.concat(rows, " / ") .. "'"
								elseif i == 2 and #rows == 2 and n == 1 and rows[2] ~= "(-$3.1K)" then
									bad[#bad + 1] = "'" .. table.concat(rows, " / ") .. "', want 'Berry Farm is now Lv 8! / (-$3.1K)'"
								end
								clear()
							end
						end
						T.check(#bad == 0, tag .. ": every station's upgrade line is whole, its 'Lv' beside its number", table.concat(bad, ", "))
					end)
				end)
			end
		end
		T.check(two >= 20, "t33 lv: (the check can fail) at least 20 of those lines take 2 lines", tostring(two))
		KC.flushErrors("hc_t33_lv")
	end)

	S.hc_t33_live57 = guarded("hc_t33_live57", function()
		local src = readFile("tools/smoke_pt_a.lua") or ""
		local pos, missing = 1, {}
		for i, s in ipairs(LIVE) do
			local a, b = src:find('"' .. s .. '"', pos, true)
			if a then
				pos = b + 1
			else
				missing[#missing + 1] = i .. " '" .. s .. "'"
			end
		end
		T.check(#LIVE == 57 and #missing == 0, "t33 live57: the copy is smoke_pt_a.lua's LIVE, in its order", table.concat(missing, "; "))
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 } }) do
			for _, home in ipairs({ "top", "feed" }) do
				at(sz[1], sz[2], "t33 live57 " .. home, function(tag)
					withTutorial("off", function()
						if home ~= "top" then
							WINDOWS[home]()
							KC.advance(1.5)
						end
						local misses = {}
						for i, text in ipairs(LIVE) do
							KC.toClient("Notify", text, "good", 2)
							KC.advance(0.9)
							local x = toasts()[1]
							if not x then
								misses[#misses + 1] = i .. " not shown"
							else
								local bad = wholeLine(x)
								if not x.Slim then
									bad[#bad + 1] = "not slim"
								end
								if #bad > 0 then
									misses[#misses + 1] = fmt("%d '%s' -> '%s' (%s)", i, text, x.Text, table.concat(bad, ", "))
								end
							end
							clear()
						end
						T.check(#misses == 0, tag .. ": every live toast is a whole slim line: TextFits, at most 2 lines, no '...'", table.concat(misses, " | "))
					end)
				end)
			end
		end
		KC.flushErrors("hc_t33_live57")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_lone_word (client world, the column)
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_lone_word = guarded("hc_t33_lone_word", function()
		local corpus = { SAY.evo[1], SAY.max[1], "Pet Index: Legendary complete! +2,000 Cloud Tokens", "Blossom Bunny reached Lv 10! Power 145, Health 710, Speed 130",
			"Not enough Cloud Tokens: this fusion costs 1,500 Cloud Tokens" }
		for _, s in ipairs(LIVE) do
			corpus[#corpus + 1] = s
		end
		-- (fix round 4) the home stations' upgrades: "Lv" stays with its number on a card too
		for _, u in ipairs(UPGRADES) do
			corpus[#corpus + 1] = u
		end
		local found = 0
		for _, c in ipairs({ { 1280, 720, false }, { 1920, 1080, false }, { 1024, 768, true }, { 390, 844, true }, { 360, 640, true } }) do
			atClient(c[1], c[2], c[3], "t33 lone word", function(tag)
				withTutorial("off", function()
					local misses = {}
					for i, text in ipairs(corpus) do
						KC.toClient("Notify", text, "good", 2)
						KC.advance(0.9)
						local x = toasts()[1]
						if x and x.Label then
							-- (fix round 1) read from what the label draws: never cut, never a line more or a lone word made by the
							-- narrowing, a lone word that a narrowing mends (1.5 px to spare) mended
							local narrow = tonumber(x.Card:GetAttribute("Narrow")) or 0
							local wNow = designW(x.Label)
							local wFull = wNow + narrow
							local full, now = wrapOwn(x.Text, wFull), wrapOwn(x.Text, wNow)
							local fixable = mendable(x.Text, wFull, 24)
							if fixable then
								found = found + 1
							end
							if narrow > 24 + 1e-6 then
								misses[#misses + 1] = fmt("%d narrowed %.1f > 24", i, narrow)
							elseif x.Label.TextFits == false or labelLines(x.Label) * 18 > x.Label.AbsoluteSize.Y / scaleOf(x.Label) + 0.5 then
								misses[#misses + 1] = fmt("%d '%s' is cut: '%s' in a %.0f px row (narrow %g)", i, x.Text, table.concat(now, " / "), x.Label.AbsoluteSize.Y, narrow)
							elseif #now > #full then
								misses[#misses + 1] = fmt("%d the narrowing (%g) takes a line more: '%s' of '%s'", i, narrow, table.concat(now, " / "), table.concat(full, " / "))
							elseif lvEnd(now) and (fixable or not lvEnd(full)) then
								misses[#misses + 1] = fmt("%d 'Lv' parted from its number: '%s'", i, table.concat(now, " / "))
							elseif loneEnd(now) and (fixable or narrow > 0) then
								misses[#misses + 1] = fmt("%d '%s' ends on '%s' (narrow %.1f; label %.1f design px)", i, x.Text, now[#now], narrow, wNow)
							end
						end
						clear()
					end
					T.check(#misses == 0, tag .. ": (#51) no card ends on one lone word where narrowing its label by up to 24 design px gives two; never narrowed more",
						table.concat(misses, " | "))
				end)
			end)
		end
		T.info(fmt("t33 lone word: %d card(s) of the corpus end on a lone word that a narrowing of up to 24 px mends", found))
		T.check(found > 0, "t33 lone word: (the pin can fail) the corpus has a card that ends on a fixable lone word at these widths", tostring(found))
		KC.flushErrors("hc_t33_lone_word")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_tier (and the column part in hc_t33_pc)
	------------------------------------------------------------------------------------------------------------------
	local function same(a, b)
		return a and b and math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004 and math.abs(a.B - b.B) < 0.004
	end
	local function c3(c)
		return c and fmt("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) or "nil"
	end
	-- the tier look of a shown card -> problems
	local function tierLook(card)
		local Sign = shared("Theme").Sign
		local bad = {}
		if card:GetAttribute("Tier") ~= true then
			bad[#bad + 1] = "no Tier"
		end
		if not same(card.BackgroundColor3, Sign.Selected) then
			bad[#bad + 1] = "face " .. c3(card.BackgroundColor3)
		end
		local st = card:FindFirstChildOfClass("UIStroke")
		if not (st and same(st.Color, Sign.Gold)) then
			bad[#bad + 1] = "edge " .. c3(st and st.Color)
		end
		local bevel = card:FindFirstChild("FinishBevel")
		for _, n in ipairs({ { "LitT", Sign.GoldLight }, { "LitL", Sign.GoldLight }, { "DarkB", Sign.GoldLip }, { "DarkR", Sign.GoldLip } }) do
			local p = bevel and bevel:FindFirstChild(n[1])
			if not (p and same(p.BackgroundColor3, n[2]) and shown(p)) then
				bad[#bad + 1] = n[1] .. " " .. c3(p and p.BackgroundColor3)
			end
		end
		local lip = card:FindFirstChild("Lip")
		if lip and not same(lip.BackgroundColor3, Sign.StoneLip) then
			bad[#bad + 1] = "lip " .. c3(lip.BackgroundColor3)
		end
		local frame = card:FindFirstChild("TierFrame")
		if not (frame and shown(frame)) then
			bad[#bad + 1] = "no TierFrame"
		else
			local cr = rect(card)
			for _, n in ipairs({ "T", "L", "R", "B" }) do
				local p = frame:FindFirstChild(n)
				local r = p and rect(p)
				if not (p and same(p.BackgroundColor3, Sign.GrassLip) and p.BackgroundTransparency < 0.01) then
					bad[#bad + 1] = "TierFrame." .. n .. " colour"
				elseif r then
					local thick = (n == "T" or n == "B") and (r.B - r.Y) or (r.R - r.X)
					if not near(thick, 2, 0.05) then
						bad[#bad + 1] = fmt("TierFrame.%s %.2f px", n, thick)
					end
					if r.X < cr.X - 0.05 or r.R > cr.R + 0.05 or r.Y < cr.Y - 0.05 or r.B > cr.B + 0.05 then
						bad[#bad + 1] = "TierFrame." .. n .. " outside the box " .. show(r)
					end
				end
			end
		end
		return bad
	end
	-- a plain toast's look -> problems
	local function plainLook(card)
		local Sign = shared("Theme").Sign
		local bad = {}
		if card:GetAttribute("Tier") then
			bad[#bad + 1] = "Tier set"
		end
		if not same(card.BackgroundColor3, Sign.Tile) then
			bad[#bad + 1] = "face " .. c3(card.BackgroundColor3)
		end
		local st = card:FindFirstChildOfClass("UIStroke")
		if not (st and same(st.Color, Sign.Wood)) then
			bad[#bad + 1] = "edge " .. c3(st and st.Color)
		end
		local frame = card:FindFirstChild("TierFrame")
		if frame and shown(frame) then
			bad[#bad + 1] = "a TierFrame"
		end
		return bad
	end
	-- the pop of a tier line sent now: per frame for 0.4 s -> { { T, Scale, PosX, Centre } }
	local function popFrames(key)
		send(key, 8)
		local out, t = {}, 0
		for i = 0, 12 do
			if i > 0 then -- (i = 0: the frame it shows on, the pop's start)
				KC.advance(FRAME)
				t = t + FRAME
			end
			if type(Mock.SnapTweens) == "function" then
				Mock.SnapTweens() -- (the mock's tweens land at their end: read them where they are this frame)
			end
			local x = toasts()[1]
			if x then
				local pop = x.Card:FindFirstChild("FxScale")
				out[#out + 1] = { T = t, Scale = pop and pop.Scale or 1, PosX = x.Card.Position.X.Offset, Card = x.Card,
					Cx = (x.Box.X + x.Box.R) / 2, Cy = (x.Box.Y + x.Box.B) / 2 }
			end
		end
		return out
	end
	local function checkPop(tag, fr)
		if not T.check(#fr >= 8, tag .. ": (setup) the line shows through the pop", tostring(#fr)) then
			return
		end
		local slide, peak, rest, drift = 0, false, true, 0
		for _, f in ipairs(fr) do
			if math.abs(f.PosX) > 0.5 and (f.PosX > 20) then
				slide = slide + 1
			end
			if f.T <= 0.12 + 1e-6 and f.Scale >= 1.09 then
				peak = true
			end
			if f.T >= 0.26 and math.abs(f.Scale - 1) > 0.005 then
				rest = false
			end
			drift = math.max(drift, math.abs(f.Cx - fr[#fr].Cx), math.abs(f.Cy - fr[#fr].Cy))
		end
		T.check(math.abs(fr[1].Scale - 0.9) <= 0.035 and peak and rest, tag .. ": (part 2) the pop: 0.9 on the first frame, at least 1.09 by 0.12 s, 1.0 from 0.25 s",
			fmt("first %.3f, peak by 0.12 s %s, rest %s; scales %s", fr[1].Scale, tostring(peak), tostring(rest), (function()
				local o = {}
				for _, f in ipairs(fr) do
					o[#o + 1] = fmt("%.3f", f.Scale)
				end
				return table.concat(o, " ")
			end)()))
		T.check(slide == 0, tag .. ": the tier line enters in place (no slide)", tostring(slide))
		T.check(drift <= 0.5 + 1e-6, tag .. ": the card's centre stays within 0.5 px through the pop", fmt("%.2f px", drift))
	end
	S.hc_t33_tier = guarded("hc_t33_tier", function()
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
			for _, home in ipairs({ "top", "feed" }) do
				at(sz[1], sz[2], "t33 tier " .. home, function(tag)
					withTutorial("off", function()
						if home ~= "top" then
							WINDOWS[home]()
							KC.advance(1.5)
						end
						for _, key in ipairs({ "lv", "evo" }) do
							local fr = popFrames(key)
							checkPop(tag .. " " .. key, fr)
							KC.advance(0.5)
							local x = toasts()[1]
							if T.check(x ~= nil, tag .. " " .. key .. ": the line shows") then
								local bad = tierLook(x.Card)
								T.check(#bad == 0, tag .. " " .. key .. ": (part 2) the tier look: face Selected, edge Gold, bevel GoldLight / GoldLip, lip stone, TierFrame 2 px GrassLip inside the box",
									table.concat(bad, "; "))
								if x.Slim or not (home == "feed" and sz[1] == 844) then
									T.check(near(x.Box.B - x.Box.Y, (x.Lines == 2) and 52 or 32), tag .. " " .. key .. ": the card's size as every slim line's (32 / 52 px)", describe(x))
								else
									-- (844 x 390 beside the Food Machine the dock home's box meets the vitals: the column as built, hc_t33_home_dock)
									T.info(tag .. " " .. key .. ": the column card (no dock home here): " .. describe(x))
								end
							end
							-- a repeat flashes back to the tier face
							send(key, 8)
							KC.advance(0.6)
							x = toasts()[1]
							local Sign = shared("Theme").Sign
							T.check(x ~= nil and same(x.Card.BackgroundColor3, Sign.Selected), tag .. " " .. key .. ": a repeat flashes and comes back to Sign.Selected",
								x and c3(x.Card.BackgroundColor3) or "none")
							clear()
						end
						for _, key in ipairs({ "tok25", "cp", "poor" }) do
							local xs = one(key)
							local x = xs[1]
							if T.check(x ~= nil, tag .. " " .. key .. ": the line shows") then
								local bad = plainLook(x.Card)
								T.check(#bad == 0, tag .. " " .. key .. ": a plain line keeps the stone face and the wood edge, no Tier", table.concat(bad, "; "))
							end
							clear()
						end
					end)
				end)
			end
		end
		-- (fix round 4) a refusal is never a celebration, whatever its words say: the stone face, no pop, no badge on Pets
		for _, w in ipairs({ { 640, 360 }, { 1280, 720 } }) do
			local run = w[1] == 640 and at or function(a, b, l, f)
				atClient(a, b, false, l, f)
			end
			run(w[1], w[2], "t33 tier refusal", function(tag)
				withTutorial("off", function()
					local menu = pg():FindFirstChild("NimbusMenu")
					local pets = menu and menu:FindFirstChild("Entry_Pets", true)
					local b = pets and pets:FindFirstChild("Badge", true)
					for _, text in ipairs({ "Biscuit Bear evolves at level 20 (Lv 4 now)", "Biscuit Bear is fully evolved", "Could not evolve right now, try again" }) do
						if b then
							b.Visible = false
						end
						KC.toClient("Notify", text, "bad", 3)
						local popped = false
						for _ = 1, 12 do
							KC.advance(FRAME)
							local x = toasts()[1]
							popped = popped or (x ~= nil and x.Card:FindFirstChild("FxScale") ~= nil)
						end
						KC.advance(0.5)
						local x = toasts()[1]
						local bad = x and plainLook(x.Card) or { "no line" }
						T.check(#bad == 0 and not popped and b ~= nil and not b.Visible, tag .. " '" .. text .. "': a plain red-X line: no gold, no pop, no badge on Pets",
							table.concat(bad, "; ") .. fmt(" pop %s, badge %s", tostring(popped), tostring(b and b.Visible)))
						clear()
					end
				end)
			end)
		end
		KC.flushErrors("hc_t33_tier")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_fade (#55)
	------------------------------------------------------------------------------------------------------------------
	local function finishParts(card)
		local out = {}
		for _, n in ipairs({ "FinishBevel", "FinishShadow", "FinishShine", "TierFrame" }) do
			local h = card:FindFirstChild(n)
			if h then
				for _, d in ipairs(h:GetDescendants()) do
					if d:IsA("GuiObject") then
						out[#out + 1] = d
					end
				end
			end
		end
		return out
	end
	local function fadeRun(tag, key)
		-- the first frame a card shows and the last frames before it goes: no finish part opaque while the face is clear
		send(key, 2)
		local ghosts, framesSeen, restBad = 0, 0, {}
		local card = nil
		for _ = 1, math.floor(4 / FRAME) do
			KC.advance(FRAME)
			local x = toasts()[1]
			if x then
				card = x.Card
				framesSeen = framesSeen + 1
				if card.BackgroundTransparency >= 0.99 then
					for _, p in ipairs(finishParts(card)) do
						if p.BackgroundTransparency < 0.99 and shown(p) then
							ghosts = ghosts + 1
							break
						end
					end
				end
				if framesSeen == 30 then
					for _, p in ipairs(finishParts(card)) do
						if p.BackgroundTransparency > 0.99 and p.Parent and p.Parent.Name ~= "TierFrame" and p.Name ~= "TierFrame" and shown(p) and p:GetAttribute("Finish") == nil then
							-- (a part hidden at rest by its kit is fine: recorded, not judged)
							restBad[#restBad + 1] = p.Name
						end
					end
				end
			end
		end
		T.check(framesSeen > 0, tag .. ": (setup) the toast showed", tostring(framesSeen))
		T.check(ghosts == 0, tag .. ": (#55) no finish part shows while the card's face is clear (the first and last frames)", fmt("%d ghost frame(s)", ghosts))
		T.info(tag .. ": parts clear at rest: " .. table.concat(restBad, ", "))
		clear()
	end
	S.hc_t33_fade = guarded("hc_t33_fade", function()
		at(640, 360, "t33 fade dock", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				fadeRun(tag .. " tok25", "tok25")
				fadeRun(tag .. " lv", "lv")
			end)
		end)
		at(640, 360, "t33 fade top", function(tag)
			withTutorial("off", function()
				fadeRun(tag .. " poor", "poor")
			end)
		end)
		atClient(1280, 720, false, "t33 fade column", function(tag)
			withTutorial("off", function()
				fadeRun(tag .. " cp", "cp")
				fadeRun(tag .. " lv", "lv")
			end)
		end)
		KC.flushErrors("hc_t33_fade")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_badge
	------------------------------------------------------------------------------------------------------------------
	local function entryRoot(id)
		local gui = pg():FindFirstChild("NimbusMenu")
		return gui and gui:FindFirstChild("Entry_" .. id, true)
	end
	local function badgeOf(root)
		local b = root and root:FindFirstChild("Badge", true)
		return b
	end
	local function ringOf(root)
		return root and root:FindFirstChild("AttnRing", true)
	end
	-- the ring's frames: shown on which of the next n reads, PULSE s apart (read mid-step)
	local function ringFrames(root, n)
		local out = {}
		KC.advance(0.175)
		for i = 1, n do
			local r = ringOf(root)
			out[i] = (r ~= nil and shown(r)) and 1 or 0
			KC.advance(0.35)
		end
		return out
	end
	local BADGE_PINS = {
		["640x360"] = { 60, 107, 74, 121 }, ["667x375"] = { 60, 115, 74, 129 }, ["736x414"] = { 60, 75, 74, 89 }, ["568x320"] = { 60, 87, 74, 101 },
		["844x390"] = { 55.3, 74, 69.3, 88 },
	}
	S.hc_t33_badge = guarded("hc_t33_badge", function()
		local MC = client("Controllers/MenuController")
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 }, { 736, 414 }, { 568, 320 }, { 932, 430 } }) do
			at(sz[1], sz[2], "t33 badge", function(tag)
				withTutorial("off", function()
					local pets = entryRoot("Pets")
					local b0 = badgeOf(pets)
					if b0 then
						b0.Visible = false
					end
					KC.advance(0.2)
					send("lv", 6)
					local shownAt = nil
					for i = 1, 12 do
						KC.advance(FRAME)
						if b0 and shown(b0) and not shownAt then
							shownAt = i
						end
					end
					T.check(shownAt ~= nil, tag .. ": (part 3) a shown level-up badges the Pets tile within 0.4 s", tostring(shownAt))
					local b = badgeOf(pets)
					if b and pets then
						local tr = rect(pets)
						local bi = ink(b)
						local want = { X = tr.R - 10, Y = tr.Y - 4, R = tr.R + 4, B = tr.Y + 10 }
						T.info(fmt("%s: the Pets tile %s, its badge's ink %s", tag, show(tr), show(bi)))
						T.check(near(bi.X, want.X, 1) and near(bi.Y, want.Y, 1) and near(bi.R, want.R, 1) and near(bi.B, want.B, 1),
							tag .. ": the badge's ink is [x1 - 10, y0 - 4, x1 + 4, y0 + 10] of the tile (+-1)", show(bi) .. " want " .. show(want))
						local pin = BADGE_PINS[sz[1] .. "x" .. sz[2]]
						if pin then
							T.check(near(bi.X, pin[1], 1) and near(bi.Y, pin[2], 1) and near(bi.R, pin[3], 1) and near(bi.B, pin[4], 1),
								tag .. fmt(": the pitch's badge %g,%g..%g,%g (+-1)", pin[1], pin[2], pin[3], pin[4]), show(bi))
						end
						local Sign = shared("Theme").Sign
						local mark = b:FindFirstChild("Mark")
						T.check(same(b.BackgroundColor3, Sign.Red) and mark ~= nil and not mark:IsA("TextLabel"), tag .. ": the badge: Sign.Red face, the kit's pixel bang (not a text '!')",
							c3(b.BackgroundColor3) .. " " .. tostring(mark and mark.ClassName))
						-- (fix round 1) the "!" in the middle of the face (an odd px: within 0.5), on the badge's own px
						local mr = nil
						for _, c in ipairs(mark and mark:GetChildren() or {}) do
							if c:IsA("GuiObject") and shown(c) and c.BackgroundTransparency < 0.99 then
								local r = rect(c)
								mr = mr and { X = math.min(mr.X, r.X), Y = math.min(mr.Y, r.Y), R = math.max(mr.R, r.R), B = math.max(mr.B, r.B) } or r
							end
						end
						local fr = rect(b)
						T.check(mr ~= nil and near((mr.X + mr.R) / 2, (fr.X + fr.R) / 2, 0.55) and near((mr.Y + mr.B) / 2, (fr.Y + fr.B) / 2, 0.55) and mr.Y >= fr.Y + 1 - 0.05
							and mr.B <= fr.B - 1 + 0.05 and near(mr.R - mr.X, 3, 0.05) and near(mr.B - mr.Y, 9, 0.05), tag .. ": the '!' (3 x 9 px) stands in the middle of the badge's face, 1 px or more inside it",
							"mark " .. show(mr) .. " face " .. show(fr))
						local idx = entryRoot("Index")
						if idx and shown(idx) then
							T.check(air(bi, ink(idx)) >= 2 - 0.05, tag .. ": the badge's ink 2 px off the Index tile's ink", fmt("%.1f", air(bi, ink(idx))))
						end
					end
					-- the pulse (a fresh flag: the badge cleared, a new level-up; the ring read every frame against its first shown one)
					clear()
					if b then
						b.Visible = false
					end
					send("lv", 3)
					local t0, line, tt = nil, {}, 0
					for _ = 1, math.floor(3.2 / FRAME) do
						KC.advance(FRAME)
						tt = tt + FRAME
						local r = ringOf(pets)
						local on = r ~= nil and shown(r)
						if on and not t0 then
							t0 = tt
						end
						if t0 then
							line[#line + 1] = { tt - t0, on }
						end
					end
					local fr = { 0, 0, 0, 0, 0, 0, 0 }
					for _, e in ipairs(line) do
						local step = math.floor((e[1] + 1e-6) / 0.35) + 1
						local mid = math.abs(((e[1] + 1e-6) % 0.35) - 0.175) < 0.1
						if step <= 7 and mid and e[2] then
							fr[step] = 1
						end
					end
					T.check(fr[1] == 1 and fr[2] == 0 and fr[3] == 1 and fr[4] == 0 and fr[5] == 1 and fr[6] == 0 and fr[7] == 0,
						tag .. ": the ring shows on frames 1, 3, 5 of six 0.35 s frames, then stays hidden", table.concat(fr, ""))
					local ring = ringOf(pets)
					if ring then
						-- (fix round 1) the badge paints over the ring: the ring under the branch of the tile that holds the badge,
						-- and over the tile's drop shadow (else its right and bottom sides go dark)
						local branch = b
						while branch and branch.Parent ~= ring.Parent do
							branch = branch.Parent
						end
						local dark = {}
						for _, p in ipairs(pets:GetDescendants()) do
							if p.Name == "FinishShadow" and p:IsA("GuiObject") then
								local a = p
								while a and a.Parent ~= ring.Parent and a ~= pets do
									a = a.Parent
								end
								if a and a.Parent == ring.Parent and a.ZIndex >= ring.ZIndex then
									dark[#dark + 1] = a.Name .. " " .. a.ZIndex
								end
							end
						end
						T.check(#dark == 0, tag .. ": the ring is painted over the tile's shadow", table.concat(dark, ", "))
						local over = branch ~= nil and branch.ZIndex > ring.ZIndex
						for _, p in ipairs(ring:GetChildren()) do
							over = over and (not p:IsA("GuiObject") or p.ZIndex <= ring.ZIndex)
						end
						T.check(over, tag .. ": the ring is painted under the tile's badge", fmt("ring ZIndex %s, the badge's %s %s", tostring(ring.ZIndex), tostring(branch and branch.Name), tostring(branch and branch.ZIndex)))
						local rr = rect(ring)
						local tr = rect(pets)
						T.check(near(tr.X - rr.X, 4, 0.5) and near(rr.R - tr.R, 4, 0.5), tag .. ": the ring 2..4 px outside the tile", show(rr) .. " tile " .. show(tr))
						local thin = {}
						for _, n in ipairs({ "T", "B", "L", "R" }) do -- (fix round 4: its strips' own width was never read)
							local p = ring:FindFirstChild(n)
							local q = p and rect(p)
							local wide = q and ((n == "T" or n == "B") and q.B - q.Y or q.R - q.X) or 0
							if not near(wide, 2, 0.05) then
								thin[#thin + 1] = fmt("%s %.2f px", n, wide)
							end
						end
						T.check(#thin == 0, tag .. ": the ring's four strips are 2 px wide", table.concat(thin, ", "))
						for _, t in ipairs(menuTiles()) do
							if t.Obj ~= pets and not t.Obj:IsDescendantOf(pets) and not pets:IsDescendantOf(t.Obj) then
								local a = air(rr, t.Ink)
								if a < 1 then
									T.check(false, tag .. ": the ring keeps 1 px of air off " .. t.Name, fmt("%.1f", a))
								end
							end
						end
					end
					-- three level-ups 0.1 s apart: one pulse run
					clear()
					if MC and MC.SetBadge then
						pcall(MC.SetBadge, "Pets", false)
					end
					if b then
						b.Visible = false
					end
					local runs, was = 0, false
					send("lv", 3)
					KC.advance(0.1)
					send("evo", 3)
					KC.advance(0.1)
					send("max", 3)
					for _ = 1, math.floor(9 / FRAME) do
						KC.advance(FRAME)
						local on = pets and pets:GetAttribute("Pulsing") == true
						if on and not was then
							runs = runs + 1
						end
						was = on
					end
					T.check(runs == 1, tag .. ": three level-ups 0.1 s apart give one pulse run", tostring(runs))
				end)
			end)
		end
		-- not while Pets is open; the badge goes when Pets opens
		at(640, 360, "t33 badge pets open", function(tag)
			withTutorial("off", function()
				local pets = entryRoot("Pets")
				local b = badgeOf(pets)
				if b then
					b.Visible = false
				end
				KC.toClient("OpenPanel", "Pets", nil)
				KC.advance(1)
				send("lv", 3)
				KC.advance(1)
				T.check(not (b and b.Visible) and not (pets and pets:GetAttribute("Pulsing")), tag .. ": a level-up while Pets is open gives no badge and no pulse")
				closeAll()
				clear()
				send("lv", 3)
				KC.advance(1)
				T.check(b ~= nil and b.Visible, tag .. ": (setup) the badge is up")
				KC.toClient("OpenPanel", "Pets", nil)
				KC.advance(1)
				closeAll()
				T.check(not (b and b.Visible), tag .. ": the badge stays until Pets opens; hidden after Pets opens and closes")
			end)
		end)
		-- the column folded: the tab's badge shows, no ring runs
		at(640, 360, "t33 badge folded", function(tag)
			withTutorial("off", function()
				local pets = entryRoot("Pets")
				local b = badgeOf(pets)
				if b then
					b.Visible = false
				end
				if MC and type(MC.SetColumnCollapsed) == "function" then
					MC.SetColumnCollapsed(true)
					KC.advance(1)
					send("lv", 3)
					local ringSeen = false
					for _ = 1, math.floor(3 / FRAME) do
						KC.advance(FRAME)
						local r = ringOf(pets)
						ringSeen = ringSeen or (r ~= nil and shown(r))
					end
					local gui = pg():FindFirstChild("NimbusMenu")
					-- (fix round 4: it looked for a part "TabBadge", which there is not, and passed with none) the tab's own Badge: the one
					-- in the menu column that is in no tile (the windows in this gui have parts of that name too)
					local tabBadge = nil
					local column = gui and gui:FindFirstChild("MenuColumn", true)
					for _, d in ipairs(column and column:GetDescendants() or {}) do
						if d.Name == "Badge" and d:IsA("GuiObject") then
							local inTile, cur = false, d
							while cur and cur ~= column do
								inTile = inTile or cur.Name:sub(1, 6) == "Entry_" or cur.Name:sub(1, 5) == "Gear_"
								cur = cur.Parent
							end
							if not inTile then
								tabBadge = d
							end
						end
					end
					T.check(not ringSeen and tabBadge ~= nil and shown(tabBadge), tag .. ": with the column folded the tab's badge shows and no ring runs",
						fmt("ring %s, tab badge %s", tostring(ringSeen), tostring(tabBadge and shown(tabBadge))))
					MC.SetColumnCollapsed(false)
					-- (fix round 1) the pulse owed while the tile was folded away runs once it shows
					local pulsed = 0
					local was = false
					for _ = 1, math.floor(4 / FRAME) do
						KC.advance(FRAME)
						local on = pets and pets:GetAttribute("Pulsing") == true
						if on and not was then
							pulsed = pulsed + 1
						end
						was = on
					end
					T.check(b ~= nil and b.Visible and pulsed == 1, tag .. ": the menu back, the badge is up and the owed pulse runs once", fmt("badge %s, runs %d", tostring(b and b.Visible), pulsed))
				else
					T.check(false, tag .. ": (setup) MenuController.SetColumnCollapsed")
				end
			end)
		end)
		-- the Index line badges the Index tile
		at(640, 360, "t33 badge index", function(tag)
			withTutorial("off", function()
				local idx = entryRoot("Index")
				local b = badgeOf(idx)
				if b then
					b.Visible = false
				end
				send("index", 5)
				local pulsed = false
				for _ = 1, math.floor(1 / FRAME) do
					KC.advance(FRAME)
					pulsed = pulsed or (idx and idx:GetAttribute("Pulsing") == true)
				end
				T.check(b ~= nil and b.Visible and pulsed, tag .. ": the Index line gives the Index tile the badge and the pulse", fmt("badge %s, pulse %s", tostring(b and b.Visible), tostring(pulsed)))
				if b then
					local bi = ink(b)
					T.check(near(bi.X, 119.1, 1) and near(bi.Y, 107, 1), tag .. ": the Index badge at 119.1,107 (+-1)", show(bi))
				end
			end)
		end)
		-- (fix round 4) the order the server sends them: the profile sync puts the Index badge up, then the toast comes: it pulses all
		-- the same. A level-up pulses Pets with its badge already up (page part 3: "After a level-up or evolve, the Pets tile gets a small
		-- red '!' badge and pulses a few times"), and a level-up that waits badges nothing before it shows
		at(640, 360, "t33 badge order", function(tag)
			withTutorial("off", function()
				local IC, St = client("Controllers/IndexController"), client("State")
				local idx, pets = entryRoot("Index"), entryRoot("Pets")
				local bi, bp = badgeOf(idx), badgeOf(pets)
				local function pulses(root, seconds)
					local n, was = 0, false
					for _ = 1, math.floor(seconds / FRAME) do
						KC.advance(FRAME)
						local on = root:GetAttribute("Pulsing") == true
						n = n + ((on and not was) and 1 or 0)
						was = on
					end
					return n
				end
				local real = IC and IC.ClaimableCount
				if T.check(type(real) == "function" and St ~= nil and St.Changed ~= nil and bi ~= nil and bp ~= nil, tag .. ": (setup) the Index's count, the profile's signal, the two tiles") then
					local count = 0
					IC.ClaimableCount = function()
						return count
					end
					St.Changed:Fire()
					KC.advance(8)
					local before = bi.Visible
					count = 1
					St.Changed:Fire()
					KC.advance(0.1)
					T.check(before == false and bi.Visible, tag .. ": (setup) the sync alone puts the Index badge up")
					send("index", 5)
					local n = pulses(idx, 4)
					T.check(n == 1 and bi.Visible, tag .. ": the Index line after the sync still gives the pulse", fmt("%d pulse run(s)", n))
					IC.ClaimableCount = real
					St.Changed:Fire()
				end
				clear()
				KC.advance(8)
				bp.Visible = true -- (a new pet's badge)
				send("lv", 3)
				local n = pulses(pets, 6)
				T.check(n == 1 and bp.Visible, tag .. ": a level-up pulses Pets with its badge already up", fmt("%d pulse run(s)", n))
				clear()
				KC.advance(8)
				bp.Visible = false
				send("cp", 3)
				KC.advance(0.3)
				send("lv", 3)
				KC.advance(0.5)
				local early = bp.Visible
				KC.advance(3)
				T.check(not early and bp.Visible, tag .. ": a level-up that waits badges Pets when it shows, not before", fmt("early %s, then %s", tostring(early), tostring(bp.Visible)))
			end)
		end)
		KC.flushErrors("hc_t33_badge")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_no_tap
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_no_tap = guarded("hc_t33_no_tap", function()
		for _, sz in ipairs({ { 640, 360 }, { 844, 390 } }) do
			for _, home in ipairs({ "top", "feed" }) do
				at(sz[1], sz[2], "t33 no tap " .. home, function(tag)
					withTutorial("off", function()
						if home ~= "top" then
							WINDOWS[home]()
							KC.advance(1.5)
						end
						local xs = one("lv")
						local notify = pg():FindFirstChild("NimbusNotify")
						local active = {}
						for _, d in ipairs(notify and notify:GetDescendants() or {}) do
							if d:IsA("GuiButton") or (d:IsA("GuiObject") and d.Active) then
								active[#active + 1] = d.Name .. " (" .. d.ClassName .. ")"
							end
						end
						T.check(#active == 0, tag .. ": (part 3) no button and no Active part in NimbusNotify", table.concat(active, ", "))
						local x = xs[1]
						if T.check(x ~= nil, tag .. ": the line shows") then
							local cx, cy = (x.Box.X + x.Box.R) / 2, (x.Box.Y + x.Box.B) / 2
							local hits = {}
							for _, gui in ipairs(pg():GetChildren()) do
								if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "NimbusNotify" then
									for _, d in ipairs(gui:GetDescendants()) do
										if d:IsA("GuiObject") and (d:IsA("GuiButton") or d.Active) and shown(d) then
											local r = rect(d)
											if cx >= r.X and cx <= r.R and cy >= r.Y and cy <= r.B then
												hits[#hits + 1] = gui.Name .. "/" .. d.Name
											end
										end
									end
								end
							end
							T.check(#hits == 0, tag .. ": no shown button or Active part of any gui under the line's centre", table.concat(hits, ", "))
						end
					end)
				end)
			end
		end
		KC.flushErrors("hc_t33_no_tap")
	end)

	-- (fix round 4) a fight as BattleService sends it (smoke_hc_fight.lua's battle, short): mode "Raid" | "Ring" | "Duel"; watch: seen
	-- from the stands. -> { Id, Hold() (its card stays: the same snapshot again), End(payload), Stop() }, or nil
	local fightNo = 0
	local function fightOf(mode, watch)
		local Sim, BCat, PetCatalog = shared("BattleSim"), shared("BattleCatalog"), shared("PetCatalog")
		if not (Sim and BCat and PetCatalog) then
			return nil
		end
		local function team(skip, level)
			local out = {}
			for _, def in ipairs(PetCatalog.Pets or {}) do
				if type(def.Special) == "table" and def.Role == "Combat" and def.Rarity ~= "Secret" and not def.EventOnly then
					if skip > 0 then
						skip = skip - 1
					elseif #out < 3 then
						out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = level + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
					end
				end
			end
			return out
		end
		fightNo = fightNo + 1
		local id, me = fmt("hct33_%s_%d", mode, fightNo), lp.UserId
		local first = { Owner = watch and 79 or me, Side = 1, Pets = team(0, 30), Auto = true }
		local setup, extra = { Seed = 11, Id = id, Mode = mode, Teams = { first } }, {}
		if mode == "Raid" then
			setup.Boss = "storm_titan"
			setup.Teams[2] = { Owner = 77, Side = 1, Pets = team(2, 26), Auto = true }
			setup.Teams[3] = { Owner = 78, Side = 1, Pets = team(4, 28), Auto = true }
			extra.Raid = { Tier = "Starter", BossId = "storm_titan" }
		elseif mode == "Duel" then
			setup.Teams[2] = { Owner = 78, Side = 2, Pets = team(3, 30), Auto = true }
		else
			setup.Round, setup.Zone, setup.TimeLimit = 3, { X = 44, Z = 44 }, 90
			setup.Teams[2] = BCat.ChampionTeam(3, 7)
			local ch = setup.Teams[2].Champion or {}
			extra.Ring = { Round = 3, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
		end
		local sim = Sim.new(setup)
		if not sim then
			return nil
		end
		local d = sim:Describe()
		d.BattleId, d.T, d.Side, d.Spectator = id, sim:Time(), watch and 0 or 1, watch == true
		d.Zone = { CFrame = CFrame.new(0, 300, 0), Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
		d.Names = { [tostring(me)] = lp.Name, ["77"] = "Buddy", ["78"] = "Rival", ["79"] = "Mia" }
		for k, v in pairs(extra) do
			d[k] = v
		end
		if not watch then
			local mine = sim:TeamOf(me)
			d.Team = { Fighter = mine.Fighter, Bench = mine.Bench, Lives = mine.Lives, Speed = mine.Speed,
				Cooldowns = { Element = mine.Cooldowns.Element, Dash = mine.Cooldowns.Dash, Swap = mine.Cooldowns.Swap, Buff = {} } }
			lp:SetAttribute("InBattle", id)
		end
		KC.toClient("BattleState", "Start", d, id)
		local b, n = { Id = id }, 0
		function b.Hold()
			n = n + 1
			if n % 3 == 1 then
				local snap = sim:Snapshot()
				snap.BattleId = id
				KC.toClient("BattleState", "Snapshot", snap, id)
			end
		end
		function b.End(payload)
			lp:SetAttribute("InBattle", nil)
			payload.BattleId, payload.Mode, payload.Spectator = id, mode, false
			KC.toClient("BattleState", "End", payload, id)
		end
		function b.Stop()
			lp:SetAttribute("InBattle", nil)
			KC.toClient("BattleState", "End", { BattleId = id, Mode = mode, Outcome = "Left", Won = false, Spectator = watch == true, Reason = "Forfeit", Rewards = { Won = false } }, id)
			KC.advance(0.3)
			local BC = client("Controllers/BattleController")
			if BC and type(BC.HideResult) == "function" then
				pcall(BC.HideResult)
			end
			KC.advance(1)
		end
		for _ = 1, 15 do
			b.Hold()
			KC.advance(0.1)
		end
		return b
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_queue
	------------------------------------------------------------------------------------------------------------------
	-- every line's shown time (from its first shown frame to its last), keyed by a part of its text, read per frame
	-- (atLeast: s read whatever shows: the title screen's held toasts are in no count while they come one by one)
	-- (each: called before every frame)
	local function dwellRun(seconds, keyOf, atLeast, each)
		local rows, order, prev = {}, {}, nil
		local t = 0
		for _ = 1, math.floor(seconds / FRAME) do
			if each then
				each()
			end
			KC.advance(FRAME)
			t = t + FRAME
			local x = nil
			for _, c in ipairs(toasts()) do
				if c.Card.BackgroundTransparency < 0.5 then
					x = c
					break
				end
			end
			local key = x and keyOf(x.Of) or nil
			if key then
				local r = rows[key]
				if not r then
					r = { First = t, Last = t, Key = key, Lines = x.Lines, Tier = x.Tier }
					rows[key] = r
					order[#order + 1] = key
				end
				r.Last = t
			end
			if key ~= prev and prev and rows[prev] and key and rows[key].First == t then
				rows[key].Gap = t - rows[prev].Last
			end
			prev = key or prev
			if t > (atLeast or 1) and #toasts() == 0 and waiting() == 0 then
				break
			end
		end
		return rows, order
	end
	S.hc_t33_queue = guarded("hc_t33_queue", function()
		-- S14: the Food Machine's burst
		local BURST = { { "1/5 +25 Cloud Tokens", "token" }, { "2/5 Checkpoint 2/4 reached!", "good" }, { "3/5 Biscuit Bear reached Lv 4!", "good" },
			{ "4/5 Not enough Cloud Tokens", "bad" }, { "5/5 Pebble Pup reached Lv 5!", "good" } }
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 } }) do
			at(sz[1], sz[2], "t33 queue S14", function(tag)
				withTutorial("off", function()
					WINDOWS.feed()
					KC.advance(1.5)
					for _, b in ipairs(BURST) do
						KC.toClient("Notify", b[1], b[2], 5)
						KC.advance(0.05)
					end
					local rows, order = dwellRun(30, function(of)
						return of:match("^(%d)/5")
					end)
					local got, dw = {}, {}
					for i, k in ipairs(order) do
						got[i] = k
						dw[i] = fmt("%s %.2f s", k, rows[k].Last - rows[k].First + FRAME)
					end
					-- (fix round 5, owner decision 45, was "1,2,3,4,5": "a refused tap's toast goes next in line, ahead of the waiting toasts,
					-- never cutting the one that shows short of its cap") 4 is the refusal, sent while 1 shows
					T.check(table.concat(got, ",") == "1,4,2,3,5", tag .. ": (S14, decision 45) all five show, the refused tap's next in line, the others in order, none lost", table.concat(got, ","))
					local off = {}
					-- (fix round 1: "2.0 s for one line, 2.5 s for 2 lines or a level-up": by the lines the label takes)
					local WANT = { 1.5, 0, 0, 0, 5.0 }
					for i = 2, 4 do
						local r = rows[tostring(i)]
						WANT[i] = (r and (r.Tier or r.Lines == 2)) and 2.5 or 2.0
					end
					T.check(WANT[2] == 2.0 and WANT[3] == 2.5, tag .. ": (setup) the burst has a one-line plain toast (2.0 s) and a level-up (2.5 s)", fmt("%g, %g", WANT[2], WANT[3]))
					for i = 1, 5 do
						local r = rows[tostring(i)]
						local d = r and (r.Last - r.First + FRAME) or -1
						-- (a hand-over's fade counts on the shown frames: the dwell is read from its first to its last shown frame,
						-- the 0.3 s flush and the fade-out about it)
						if not r or math.abs(d - WANT[i]) > 0.2 then
							off[#off + 1] = fmt("%d: %.2f s (want %.1f)", i, d, WANT[i])
						end
					end
					T.info(tag .. ": dwells " .. table.concat(dw, ", "))
					T.check(#off == 0, tag .. ": (part 4) the dwells 1.5 s with four behind, then 2.0 s a plain line / 2.5 s a level-up or 2-line one, the last its own 5.0 s (+- the fade)", table.concat(off, "; "))
				end)
			end)
		end
		-- eight waiting
		at(640, 360, "t33 queue eight", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				local texts = {}
				for i = 1, 9 do
					local t = (i >= 6 and i <= 8) and fmt("Pet %d reached Lv %d!", i, i + 1) or fmt("+%d Cloud Gems tally %d", i, i)
					texts[i] = t
					KC.toClient("Notify", t, "good", 20)
				end
				KC.advance(0.05)
				T.check(waiting() == 8, tag .. ": one shown and eight waiting (the cap 8)", tostring(waiting()))
				local rows, order = dwellRun(40, function(of)
					for i, t in ipairs(texts) do
						if of == t or of:find(t, 1, true) then
							return tostring(i)
						end
					end
					local n = of:match("tally (%d)") or of:match("^Pet (%d)")
					return n
				end)
				T.check(table.concat(order, ",") == "1,2,3,4,5,6,7,8,9", tag .. ": none dropped: all nine show in order", table.concat(order, ","))
				local nine = rows["9"]
				-- (as built, a hand-over is the 0.3 s flush and the slot's 0.5 s collapse; the page counted 0.32 s: WAVE 4)
				T.info(fmt("%s: the ninth first shown at %s s (the page's worst case 17.6 s)", tag, nine and fmt("%.2f", nine.First) or "never"))
				T.check(nine ~= nil, tag .. ": the ninth shows before its wait ends (none dropped)", nine and fmt("first shown at %.2f s", nine.First) or "never")
				local first = rows["1"]
				T.check(first ~= nil and math.abs((first.Last - first.First + FRAME) - 1.5) <= 0.2, tag .. ": with 4 or more waiting a line shows 1.5 s",
					first and fmt("%.2f s", first.Last - first.First + FRAME) or "never")
			end)
		end)
		-- lone times and never longer
		at(640, 360, "t33 queue lone", function(tag)
			withTutorial("off", function()
				for _, c in ipairs({ { "lv", 5 }, { "tok25", 2 }, { "cp", 3.5 } }) do
					send(c[1], c[2])
					local rows = dwellRun(c[2] + 3, function()
						return "x"
					end)
					local d = rows.x and (rows.x.Last - rows.x.First + FRAME) or -1
					T.check(math.abs(d - c[2]) <= 0.2, tag .. " " .. c[1] .. fmt(": alone it keeps its sender's time (%.1f s)", c[2]), fmt("%.2f s", d))
					clear()
				end
				-- a level-up shown 3.0 s goes within a frame or so when a toast arrives (its cap 2.5 s from when it showed)
				send("lv", 5)
				KC.advance(3.0)
				send("tok25", 2)
				local gone = nil
				for i = 1, 10 do
					KC.advance(FRAME)
					local x = toasts()[1]
					if not (x and x.Of:find("Biscuit", 1, true)) or x.Card:GetAttribute("Leaving") == true then
						gone = gone or i
					end
				end
				T.check(gone ~= nil and gone <= 2, tag .. ": a level-up shown 3.0 s starts to go within a frame when a toast arrives (its 2.5 s cap passed)", tostring(gone))
			end)
		end)
		-- (fix round 4) the same caps under a fight's card and under the card watched from the stands
		for _, c in ipairs({ { "Raid", false, "fight" }, { "Ring", false, "fight" }, { "Raid", true, "watch" }, { "Duel", true, "watch" } }) do
			at(844, 390, "t33 queue " .. c[1] .. (c[2] and " watched" or ""), function(tag)
				withTutorial("off", function()
					local b = fightOf(c[1], c[2])
					if not T.check(b ~= nil, tag .. ": (setup) the fight runs") then
						return
					end
					local homes = {}
					for _, t in ipairs({ "+$1 scooped!", "+$2 scooped!", "+$3 scooped!", "Pet 4 reached Lv 4!", "+$5 scooped!", "Pet 6 reached Lv 6!" }) do
						KC.toClient("Notify", t, "good", 5)
						KC.advance(0.02)
					end
					local rows, order = dwellRun(30, function(of)
						local x = toasts()[1]
						homes[tostring(x and x.Home)] = true
						return of:match("^%+$(%d)") or of:match("^Pet (%d)")
					end, 1, b.Hold)
					local WANT, off, got = { 1.5, 1.5, 2.0, 2.5, 2.0, 5.0 }, {}, {}
					for i = 1, 6 do
						local q = rows[tostring(i)]
						local d = q and (q.Last - q.First + FRAME) or -1
						got[i] = fmt("%.2f", d)
						if math.abs(d - WANT[i]) > 0.2 then
							off[#off + 1] = fmt("%d: %.2f s (want %.1f)", i, d, WANT[i])
						end
					end
					T.info(tag .. ": dwells " .. table.concat(got, ", "))
					local other = {}
					for k in pairs(homes) do
						if k ~= c[3] then
							other[#other + 1] = k
						end
					end
					T.check(#other == 0, tag .. ": (setup) every line at the " .. c[3] .. " home", table.concat(other, ", "))
					T.check(table.concat(order, ",") == "1,2,3,4,5,6" and #off == 0, tag .. ": (part 4) all six in order, 1.5 s with four behind, then 2.0 s / 2.5 s a level-up, the last its own 5 s", table.concat(order, ",") .. "; " .. table.concat(off, "; "))
					b.Stop()
				end)
			end)
		end
		-- (fix round 4) a toast leaves no connection behind
		at(640, 360, "t33 queue leak", function(tag)
			withTutorial("off", function()
				local function round()
					for i = 1, 4 do
						KC.toClient("Notify", fmt("+$%d scooped!", i), "good", 2)
						KC.advance(0.1)
					end
					clear()
					KC.advance(6)
				end
				round()
				local n0 = Mock.LiveConnections()
				round()
				round()
				T.check(Mock.LiveConnections() <= n0, tag .. ": twice four toasts later no connection more is live", fmt("%d -> %d", n0, Mock.LiveConnections()))
			end)
		end)
		KC.flushErrors("hc_t33_queue")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_order (fix round 1, part 4 / S14: "one line shows, the rest come one by one, none lost"): a toast that comes in
	-- the hand-over between two lines, or while others wait, waits its turn
	------------------------------------------------------------------------------------------------------------------
	-- runs `events` ({ { at (s), text, kind, duration } ... }) for `seconds`; -> { First = { [text] = s first drawn }, Order = {
	-- texts in the order first drawn }, Two = frames with two lines drawn, Pushed = px a leaving line moved down }
	local function play(events, seconds)
		local out = { First = {}, Order = {}, Two = 0, Pushed = 0 }
		local t, i, y0 = 0, 1, {}
		for _ = 1, math.floor(seconds / FRAME) do
			while events[i] and t >= events[i][1] - 1e-6 do
				KC.toClient("Notify", events[i][2], events[i][3], events[i][4])
				i = i + 1
			end
			KC.advance(FRAME)
			t = t + FRAME
			local drawn = 0
			for _, c in ipairs(cards()) do
				if c.A < 0.5 then
					drawn = drawn + 1
					if not out.First[c.Of] then
						out.First[c.Of] = t
						out.Order[#out.Order + 1] = c.Of
					end
				end
				if c.Leaving and c.A < 0.95 then
					y0[c.Card] = y0[c.Card] or c.Box.Y
					out.Pushed = math.max(out.Pushed, c.Box.Y - y0[c.Card])
				end
			end
			out.Two = out.Two + (drawn >= 2 and 1 or 0)
			if not events[i] and #toasts() == 0 and waiting() == 0 then
				break
			end
		end
		out.T = t
		return out
	end
	local function texts(events)
		local o = {}
		for _, e in ipairs(events) do
			o[#o + 1] = e[2]
		end
		return o
	end
	S.hc_t33_order = guarded("hc_t33_order", function()
		local A, B, B2, C = "Checkpoint 2/4 reached!", "Not enough Cloud Tokens", "Built Pet Garden!", "+$120 scooped!"
		for _, home in ipairs({ "top", "feed" }) do
			at(640, 360, "t33 order gap " .. home, function(tag)
				withTutorial("off", function()
					if home ~= "top" then
						WINDOWS[home]()
						KC.advance(1.5)
					end
					-- A shows (its 2.0 s cap: two wait), and C comes 0.02 .. 0.45 s after A starts to go
					for _, late in ipairs({ 0.02, 0.1, 0.2, 0.3, 0.45 }) do
						local ev = { { 0, A, "good", 3.5 }, { 0.1, B, "bad", 3 }, { 0.2, B2, "good", 3 }, { 2.05 + late, C, "good", 3 } }
						local r = play(ev, 20)
						T.check(table.concat(r.Order, " > ") == table.concat(texts(ev), " > "), tag .. fmt(" +%.2f: a toast in the hand-over waits behind the two waiting ones", late), table.concat(r.Order, " > "))
						T.check(r.Two == 0 and r.Pushed <= 0.5, tag .. fmt(" +%.2f: one line at a time, the leaving line stays in its row", late), fmt("%d frames with two, pushed %.1f px", r.Two, r.Pushed))
						clear()
					end
					-- nothing waits: the toast that comes as the only line leaves waits for its slot, about half a second
					local r = play({ { 0, A, "good", 2 }, { 2.1, C, "good", 3 } }, 12)
					T.check(r.First[C] ~= nil and r.First[C] - 2.1 <= 0.75 and r.Two == 0 and r.Pushed <= 0.5, tag .. ": a toast as the only line leaves shows within 0.75 s, one line at a time",
						fmt("%.2f s late, %d frames with two, pushed %.1f px", (r.First[C] or 99) - 2.1, r.Two, r.Pushed))
					clear()
				end)
			end)
		end
		at(640, 360, "t33 order stream", function(tag)
			withTutorial("off", function()
				for _, gap in ipairs({ 0.9, 1.3, 1.7 }) do
					local ev = {}
					for i = 1, 14 do
						ev[i] = { (i - 1) * gap, fmt("Prize %d is ready now!", i), "good", 3 }
					end
					local r = play(ev, 70)
					T.check(table.concat(r.Order, "|") == table.concat(texts(ev), "|"), tag .. fmt(": 14 toasts %.1f s apart all show, in the order sent", gap), table.concat(r.Order, " > "))
					clear()
				end
				-- token gains without end behind which one checkpoint waits
				for _, gap in ipairs({ 0.65, 0.75, 1.0, 1.25 }) do
					local ev = { { 0, "+25 Cloud Tokens", "token", 2 }, { 0.3, A, "good", 3.5 } }
					for i = 1, math.floor(12 / gap) do
						ev[#ev + 1] = { math.max(0.31, i * gap), "+25 Cloud Tokens", "token", 2 }
					end
					local r = play(ev, 30)
					T.check(r.First[A] ~= nil and r.First[A] <= 3.5, tag .. fmt(": '+25' every %.2f s: the checkpoint line behind it shows next (within 3.5 s)", gap), tostring(r.First[A]))
					clear()
				end
				-- two level-ups and the Index toast wait while a small toast comes every 1.7 s / 2.3 s
				for _, gap in ipairs({ 1.7, 2.3 }) do
					local lv1, lv2, idx = "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "Magma Cub reached Lv 5! Power 93, Health 558, Speed 164", SAY.index[1]
					local ev = { { 0, A, "good", 3.5 }, { 0.1, lv1, "good", 5 }, { 0.2, lv2, "good", 5 }, { 0.3, idx, "good", 5 } }
					for i = 1, 8 do
						ev[#ev + 1] = { 0.3 + i * gap, fmt("Gift %d is ready!", i), "good", 3 }
					end
					local r = play(ev, 60)
					T.check(table.concat(r.Order, "|") == table.concat(texts(ev), "|"), tag .. fmt(": a small toast every %.1f s never passes the waiting level-ups and the Index toast", gap), table.concat(r.Order, " > "))
					clear()
				end
			end)
		end)
		-- nine at once, then two small ones in the hand-overs: the ninth still shows
		at(640, 360, "t33 order nine", function(tag)
			withTutorial("off", function()
				local ev = {}
				for i = 1, 9 do
					ev[i] = { 0, (i % 3 == 0) and fmt("Pet %d reached Lv %d!", i, i + 1) or fmt("Prize %d is ready now!", i), "good", 5 }
				end
				ev[10] = { 2.0, "Gift 1 is ready!", "good", 3 }
				ev[11] = { 6.0, "Gift 2 is ready!", "good", 3 }
				local r = play(ev, 60)
				T.check(table.concat(r.Order, "|") == table.concat(texts(ev), "|"), tag .. ": nine at once and two small ones later: all eleven show, in order", table.concat(r.Order, " > "))
			end)
		end)
		-- the same refusal tapped again and again while another toast shows: one waiting line with its count
		for _, sz in ipairs({ { 736, 414 }, { 780, 360 } }) do
			at(sz[1], sz[2], "t33 order repeat", function(tag)
				withTutorial("off", function()
					WINDOWS.feed()
					KC.advance(1.5)
					local bad = "Not enough berries: a feed needs 120 (you have 40). Your garden pets grow more!"
					send("lv", 5)
					for _ = 1, 5 do
						KC.advance(0.3)
						KC.toClient("Notify", bad, "bad", 3)
					end
					T.check(waiting() == 1, tag .. ": five taps' refusal waits once", tostring(waiting()))
					local shows, was, five = 0, nil, false
					for _ = 1, math.floor(14 / FRAME) do
						KC.advance(FRAME)
						for _, c in ipairs(cards()) do
							if c.Of == bad and c.A < 0.5 then
								if c.Card ~= was then
									was = c.Card
									shows = shows + 1
								end
								five = five or c.Text:find("  x5$") ~= nil
							end
						end
					end
					T.check(shows == 1 and five, tag .. ": it shows once, counting x5", fmt("%d line(s), x5 %s", shows, tostring(five)))
				end)
			end)
		end
		KC.flushErrors("hc_t33_order")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_refusal (fix round 5, owner decision 45): a refused tap's line goes next in line, ahead of the lines that wait, never
	-- cutting the shown line short of its cap; refusals keep their own order; the lines it passed keep theirs, none lost but a full queue's
	-- oldest
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_refusal = guarded("hc_t33_refusal", function()
		local BAD, BAD2 = "Not enough Cloud Tokens", "Every home is taken right now."
		local function news(i)
			return fmt("Prize %d is ready now!", i)
		end
		-- the shown line, `behind` more, then the refusals 0.5 s in; -> the order shown, how long the first line showed, s from tap to answer
		local function run(behind, refusals, hold)
			for i = 1, behind + 1 do
				KC.toClient("Notify", news(i), "good", 5)
			end
			local t, order, first, last, was, sent = 0, {}, nil, 0, {}, 0
			local answered = {}
			for _ = 1, math.floor(45 / FRAME) do
				while refusals[sent + 1] and t >= 0.5 + 0.2 * sent - 1e-6 do
					sent = sent + 1
					KC.toClient("Notify", refusals[sent], "bad", 3)
				end
				if hold then
					hold()
				end
				KC.advance(FRAME)
				t = t + FRAME
				for _, x in ipairs(cards()) do
					if x.A < 0.5 and not x.Leaving then
						if not was[x.Of] then
							was[x.Of] = true
							order[#order + 1] = x.Of
							answered[x.Of] = t - 0.5
						end
						if x.Of == news(1) then
							first, last = first or t, t
						end
					end
				end
				if sent == #refusals and #toasts() == 0 and waiting() == 0 then
					break
				end
			end
			return order, first and last - first + FRAME or -1, answered
		end
		local function want(behind, refusals, lost)
			local o = { news(1) }
			for _, r in ipairs(refusals) do
				o[#o + 1] = r
			end
			for i = 2 + (lost or 0), behind + 1 do
				o[#o + 1] = news(i)
			end
			return table.concat(o, " > ")
		end
		local function cases(tag, hold)
			for _, c in ipairs({ { 1, { BAD }, 0, 2.0 }, { 4, { BAD }, 0, 1.5 }, { 8, { BAD }, 1, 1.5 }, { 3, { BAD, BAD2 }, 0, 1.5 } }) do
				local order, dwell, answered = run(c[1], c[2], hold)
				local name = tag .. fmt(": %d waiting, %d refused tap(s)", c[1], #c[2])
				T.check(table.concat(order, " > ") == want(c[1], c[2], c[3]), name .. ": the refusal next, in its own order, then the others in theirs", table.concat(order, " > "))
				T.check(math.abs(dwell - c[4]) <= 0.2, name .. fmt(": the shown line keeps its cap (%.1f s)", c[4]), fmt("%.2f s", dwell))
				T.check((answered[BAD] or 99) <= 2.6, name .. ": answered within 2.6 s (the shown line's cap and one hand-over)", answered[BAD] and fmt("%.2f s", answered[BAD]) or "never")
				clear()
			end
		end
		for _, sz in ipairs({ { 640, 360 }, { 844, 390 } }) do
			at(sz[1], sz[2], "t33 refusal top", function(tag)
				withTutorial("off", function()
					cases(tag)
				end)
			end)
		end
		at(667, 375, "t33 refusal feed", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				cases(tag)
				-- a tap refused in the hand-over between two lines is still the next line; the same one again adds to it
				KC.toClient("Notify", news(1), "good", 2)
				KC.toClient("Notify", news(2), "good", 5)
				KC.toClient("Notify", news(3), "good", 5)
				local t, order, was, sent = 0, {}, {}, 0
				for _ = 1, math.floor(20 / FRAME) do
					KC.advance(FRAME)
					t = t + FRAME
					for _, x in ipairs(cards()) do
						if x.Leaving and x.Of == news(1) and sent == 0 then
							sent = 2
							KC.toClient("Notify", BAD, "bad", 3)
							KC.toClient("Notify", BAD, "bad", 3)
						end
						if x.A < 0.5 and not x.Leaving and not was[x.Text] then
							was[x.Text] = true
							order[#order + 1] = x.Text
						end
					end
				end
				T.check(sent == 2 and table.concat(order, " > ") == news(1) .. " > " .. BAD .. "  x2 > " .. news(2) .. " > " .. news(3), tag .. ": refused twice in a hand-over: the next line, once, x2", table.concat(order, " > "))
			end)
		end)
		at(844, 390, "t33 refusal watched raid", function(tag)
			withTutorial("off", function()
				local b = fightOf("Raid", true)
				if T.check(b ~= nil, tag .. ": (setup) the fight runs") then
					cases(tag, b.Hold)
					b.Stop()
				end
			end)
		end)
		-- the column (portrait) shows it at once, as built
		at(390, 844, "t33 refusal portrait", function(tag)
			withTutorial("off", function()
				KC.toClient("Notify", news(1), "good", 5)
				KC.advance(0.5)
				KC.toClient("Notify", BAD, "bad", 3)
				KC.advance(0.5)
				local seen = false
				for _, x in ipairs(toasts()) do
					seen = seen or x.Of == BAD
				end
				T.check(seen, tag .. ": the column shows it at once, as built")
			end)
		end)
		KC.flushErrors("hc_t33_refusal")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_held (fix round 2, part 4): the toasts the title screen held, let go at PLAY, are a queue too
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_held = guarded("hc_t33_held", function()
		local FIVE = { { "1/5 Welcome to Nimbus!", "info", 6 }, { "2/5 Checkpoint 2/4 reached!", "good", 6 }, { "3/5 Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "good", 6 },
			{ "4/5 Built Pet Garden!", "good", 5 }, { "5/5 +$120 scooped!", "good", 3 } }
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 } }) do
			at(sz[1], sz[2], "t33 held", function(tag)
				withTutorial("off", function()
					local nc = NC()
					nc.SetHeld("HcT33", true)
					for _, t in ipairs(FIVE) do
						KC.toClient("Notify", t[1], t[2], t[3])
						KC.advance(0.05)
					end
					T.check(#toasts() == 0, tag .. ": (setup) the title screen holds them", tostring(#toasts()))
					nc.SetHeld("HcT33", false)
					local rows, order = dwellRun(40, function(of)
						return of:match("^(%d)/5")
					end, 17)
					T.check(table.concat(order, ",") == "1,2,3,4,5", tag .. ": all five show, in the order sent", table.concat(order, ","))
					local off, dw = {}, {}
					for i = 1, 5 do
						local r = rows[tostring(i)]
						local d = r and (r.Last - r.First + FRAME) or -1
						local want = i == 1 and 1.5 or i == 5 and 3 or (r and (r.Tier or r.Lines == 2)) and 2.5 or 2.0
						dw[i] = fmt("%.2f", d)
						if not r or math.abs(d - want) > 0.2 then
							off[#off + 1] = fmt("%d: %.2f s (want %.1f)", i, d, want)
						end
					end
					T.info(tag .. ": dwells " .. table.concat(dw, ", "))
					T.check(#off == 0, tag .. ": (part 4) 1.5 s with four behind it, then 2.0 s a plain line / 2.5 s a level-up or 2-line one, the last its own 3 s", table.concat(off, "; "))
					local last = rows["5"]
					T.check(last ~= nil and last.Last <= 16, tag .. ": the last one is gone within 16 s (it was 28.7 s)", last and fmt("%.1f s", last.Last) or "never")
				end)
			end)
		end
		-- held again while the drain runs (the /menu reopen): no one is behind the shown line then, it keeps its time
		at(640, 360, "t33 held again", function(tag)
			withTutorial("off", function()
				local nc = NC()
				nc.SetHeld("HcT33", true)
				for _, t in ipairs(FIVE) do
					KC.toClient("Notify", t[1], t[2], t[3])
				end
				nc.SetHeld("HcT33", false)
				KC.advance(0.3)
				nc.SetHeld("HcT33", true)
				KC.advance(1.6)
				clear()
				KC.toClient("Notify", "Not enough Gems", "bad", 3)
				local rows = dwellRun(8, function()
					return "x"
				end)
				local d = rows.x and (rows.x.Last - rows.x.First + FRAME) or -1
				T.check(math.abs(d - 3) <= 0.2, tag .. ": a refusal on the title screen keeps its own 3 s", fmt("%.2f s", d))
				nc.SetHeld("HcT33", false)
				local rest = dwellRun(40, function(of)
					return of:match("^(%d)/5")
				end, 17)
				T.check(rest["2"] ~= nil and rest["5"] ~= nil, tag .. ": the rest show when it lets go")
			end)
		end)
		KC.flushErrors("hc_t33_held")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_feed (fix round 2, part 5): one pet fed again and again at the docked Food Machine is one line that counts, its
	-- level-up the newest one, and the refused tap at the end is answered at once
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_feed = guarded("hc_t33_feed", function()
		local BAD = "Not enough berries: a feed needs 120 (you have 40). Your garden pets grow more!"
		local function berries(of)
			local pet, n = of:match("^(.-) ate (%d+) berries: ")
			return pet, tonumber(n)
		end
		for _, sz in ipairs({ { 640, 360 }, { 736, 414 }, { 780, 360 }, { 844, 390 } }) do
			for _, pace in ipairs({ 0.35, 0.7, 1.2 }) do
				at(sz[1], sz[2], fmt("t33 feed every %.2f s", pace), function(tag)
					withTutorial("off", function()
						WINDOWS.feed()
						KC.advance(1.5)
						-- 12 feeds, every third a level-up (the server sends one toast a feed), then a tap the empty basket refuses
						local ev, fed, lv, xp = {}, 0, 4, 0
						for i = 1, 12 do
							if i % 3 == 0 then
								lv, xp = lv + 1, 0
								ev[i] = { (i - 1) * pace, fmt("Pebble Pup reached Lv %d! Power %d, Health %d, Speed %d", lv, 40 + 7 * lv, 200 + 20 * lv, 30 + lv), "good", 5 }
							else
								xp = xp + 36
								fed = fed + 20 * lv
								ev[i] = { (i - 1) * pace, fmt("Pebble Pup ate %d berries: +36 XP (%d/100 to Lv %d)", 20 * lv, xp, lv + 1), "good", 3 }
							end
						end
						local lastTap, badAt = 11 * pace, 12 * pace
						local t, i, two, ends = 0, 1, 0, 0
						local badSeen, lvSeen, ate, lines, after = nil, nil, {}, 0, 0
						local was = {}
						for _ = 1, math.floor((badAt + 25) / FRAME) do
							while ev[i] and t >= ev[i][1] - 1e-6 do
								KC.toClient("Notify", ev[i][2], ev[i][3], ev[i][4])
								i = i + 1
							end
							if badAt and t >= badAt - 1e-6 and not badSeen and not was.Bad then
								was.Bad = true
								NC().Toast(BAD, "bad", 3)
							end
							KC.advance(FRAME)
							t = t + FRAME
							local drawn = 0
							for _, x in ipairs(cards()) do
								if x.A < 0.5 then
									drawn = drawn + 1
									if not was[x.Card] then
										was[x.Card] = true
										lines = lines + 1
										after = after + (t > badAt + 0.05 and 1 or 0)
									end
									local pet, n = berries(x.Of)
									if pet then
										ate[x.Card] = n
									end
									if x.Of:find("reached Lv " .. lv, 1, true) then
										lvSeen = lvSeen or t
									end
									if x.Of == BAD then
										badSeen = badSeen or t
									end
									ends = t
								end
							end
							two = two + (drawn >= 2 and 1 or 0)
							if was.Bad and #toasts() == 0 and waiting() == 0 then
								break
							end
						end
						local sum = 0
						for _, n in pairs(ate) do
							sum = sum + n
						end
						T.info(fmt("%s: %d lines; the last level-up %s s after its tap; the refusal %s s after its tap; %d lines after it; the last gone %.1f s after it; berries shown %d of %d", tag, lines,
							lvSeen and fmt("%.2f", lvSeen - lastTap) or "never", badSeen and fmt("%.2f", badSeen - badAt) or "never", after, ends - badAt, sum, fed))
						T.check(sum == fed, tag .. ": the feeds add up: every berry is on a line, none lost", fmt("%d of %d", sum, fed))
						-- (fix round 5, owner decision 45: a refusal goes ahead of the lines that wait: a level-up it passed comes one line later)
						local passed = lvSeen ~= nil and badSeen ~= nil and badSeen < lvSeen
						local most = passed and 6.1 or 3.5
						T.check(lvSeen ~= nil and lvSeen - lastTap <= most, tag .. fmt(": the last level-up shows within %.1f s of its tap%s", most, passed and " (the refusal answered before it)" or ""), lvSeen and fmt("%.2f s", lvSeen - lastTap) or "never")
						T.check(badSeen ~= nil and badSeen - badAt <= 5, tag .. ": the refused tap is answered within 5 s (a line or two still have their turn)", badSeen and fmt("%.2f s", badSeen - badAt) or "never")
						T.check(after <= 3 and ends - badAt <= 10, tag .. ": at most three lines come after the last tap, all gone within 10 s", fmt("%d lines, %.1f s", after, ends - badAt))
						T.check(two == 0, tag .. ": one line at a time", tostring(two))
					end)
				end)
			end
		end
		at(640, 360, "t33 feed kinds", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				-- the shown line counts, its text the newest
				KC.toClient("Notify", "Pebble Pup ate 120 berries: +36 XP (36/100 to Lv 5)", "good", 3)
				KC.advance(0.6)
				local a = toasts()[1]
				KC.toClient("Notify", "Pebble Pup ate 120 berries: +36 XP (72/100 to Lv 5)", "good", 3)
				KC.advance(0.1)
				local b = toasts()[1]
				T.check(a ~= nil and b ~= nil and a.Card == b.Card and b.Of == "Pebble Pup ate 240 berries: +72 XP (72/100 to Lv 5)" and waiting() == 0,
					tag .. ": a second feed adds to the shown line at once", (b and b.Of or "none") .. ", waiting " .. waiting())
				-- another pet is another line; its own feeds add up while it waits
				KC.toClient("Notify", "Magma Cub ate 80 berries: +20 XP (20/60 to Lv 3)", "good", 3)
				KC.toClient("Notify", "Magma Cub ate 80 berries: +20 XP (40/60 to Lv 3)", "good", 3)
				T.check(waiting() == 1, tag .. ": another pet's two feeds wait as one line", tostring(waiting()))
				local seen = nil
				for _ = 1, 120 do
					KC.advance(FRAME)
					local x = toasts()[1]
					if x and x.Of:find("Magma", 1, true) then
						seen = x.Of
						break
					end
				end
				T.check(seen == "Magma Cub ate 160 berries: +40 XP (40/60 to Lv 3)", tag .. ": ...and never join the first pet's", tostring(seen))
				clear()
				-- a level-up that says the pet can evolve is never replaced by one that does not; another pet's never
				KC.toClient("Notify", "Checkpoint 2/4 reached!", "good", 3)
				for _, l in ipairs({ "Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98", "Pebble Pup reached Lv 21! Power 320, Health 1.2K, Speed 99", "Magma Cub reached Lv 5! Power 93, Health 558, Speed 164",
					"Pebble Pup reached Lv 22! Power 330, Health 1.2K, Speed 99" }) do
					KC.toClient("Notify", l, "good", 5)
				end
				local rows, order = dwellRun(25, function(of)
					return of:match("reached (Lv %d+)")
				end)
				T.check(table.concat(order, ", ") == "Lv 20, Lv 22, Lv 5", tag .. ": 'can evolve' stays, the newer level-up takes the waiting one's place, another pet keeps its own", table.concat(order, ", "))
				-- a level-up shown when the next one comes: the same line, its time again
				KC.toClient("Notify", "Pebble Pup reached Lv 5! Power 52, Health 240, Speed 33", "good", 3)
				KC.advance(1)
				local c1 = toasts()[1]
				KC.toClient("Notify", "Pebble Pup reached Lv 6! Power 60, Health 260, Speed 34", "good", 3)
				KC.advance(0.1)
				local c2 = toasts()[1]
				T.check(c1 ~= nil and c2 ~= nil and c1.Card == c2.Card and c2.Text:find("Lv 6", 1, true) ~= nil and waiting() == 0, tag .. ": the next level-up takes the shown one's line at once", c2 and c2.Text or "none")
				clear()
				-- a full queue: nine level-ups of nine pets, then feed lines of three more: no level-up goes for a feed line
				local want = {}
				for i = 1, 9 do
					want[i] = tostring(i + 1)
					KC.toClient("Notify", fmt("Pet %d reached Lv %d! Power 45, Health 210, Speed 30", i, i + 1), "good", 5)
				end
				for i = 1, 3 do
					KC.toClient("Notify", fmt("Cub %d ate 80 berries: +20 XP (20/60 to Lv 3)", i), "good", 3)
				end
				local _, got = dwellRun(40, function(of)
					return of:match("reached Lv (%d+)")
				end)
				T.check(table.concat(got, ",") == table.concat(want, ","), tag .. ": a full queue never drops a level-up for a feed line", table.concat(got, ","))
			end)
		end)
		-- the column (portrait) as built: a card a feed
		at(390, 844, "t33 feed portrait", function(tag)
			withTutorial("off", function()
				KC.toClient("Notify", "Pebble Pup ate 120 berries: +36 XP (36/100 to Lv 5)", "good", 3)
				KC.toClient("Notify", "Pebble Pup ate 120 berries: +36 XP (72/100 to Lv 5)", "good", 3)
				KC.advance(0.6)
				local xs = toasts()
				T.check(#xs >= 1 and xs[1].Of:find("ate 120 berries", 1, true) ~= nil and not xs[1].Slim, tag .. ": the column's feed cards as built", xs[1] and xs[1].Of or "none")
			end)
		end)
		KC.flushErrors("hc_t33_feed")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_upgrade (fix round 3): one home station upgraded again and again (TycoonService sends "<Station> is now Lv N!
	-- (-$X)" an upgrade, the Home window lets a tap through every 0.3 s) is one line that names the newest level, never a line a
	-- tap behind the taps; every later toast has its turn
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_upgrade = guarded("hc_t33_upgrade", function()
		local PRICE = { "$15", "$70", "$160", "$450", "$520", "$1.4K", "$1.5K", "$3.1K", "$4.4K", "$7.5K", "$11K" }
		local BAD = "Not enough Cloud Tokens"
		local function up(level, station)
			return fmt("%s is now Lv %d! (-%s)", station or "Berry Farm", level, PRICE[level] or "$1")
		end
		-- the Home window open, `n` upgrades `pace` s apart, a tap the server refuses `after` s after the last; `extra` { at the
		-- upgrade i, text }. -> what showed
		local function spree(n, pace, after, extra)
			KC.toClient("OpenPanel", "Home", {})
			KC.advance(1.5)
			local docks = #openDocks()
			local lastTap = (n - 1) * pace
			local r = { Docks = docks, Stale = 0, After = 0, Two = 0, Popped = 0, Column = 0, Order = {} }
			local t, i, badSent, was = 0, 1, false, {}
			for _ = 1, math.floor((lastTap + after + 40) / FRAME) do
				while i <= n and t >= (i - 1) * pace - 1e-6 do
					KC.toClient("Notify", up(i + 1), "good", 3)
					if extra and extra[1] == i then
						KC.toClient("Notify", extra[2], "good", 5)
					end
					i = i + 1
				end
				if not badSent and t >= lastTap + after - 1e-6 then
					badSent = true
					KC.toClient("Notify", BAD, "bad", 3)
				end
				KC.advance(FRAME)
				t = t + FRAME
				local drawn = 0
				for _, x in ipairs(toasts()) do
					if x.Card.BackgroundTransparency < 0.5 then
						drawn = drawn + 1
						local lv = tonumber(x.Of:match("^Berry Farm is now Lv (%d+)!"))
						if not was[x.Card] then
							was[x.Card] = true
							r.Order[#r.Order + 1] = x.Of
							r.After = r.After + ((lv and t > lastTap + 0.1) and 1 or 0)
						end
						r.Column = r.Column + (x.Slim and 0 or 1)
						if lv then
							r.Stale = r.Stale + (lv < i and FRAME or 0) -- the farm's level now is i
							r.Popped = r.Popped + ((x.Tier or x.Card:FindFirstChild("FxScale")) and 1 or 0)
							if lv == n + 1 then
								r.Top = r.Top or t - lastTap
								r.TopText = x.Text
								r.TopLast = t - lastTap
							end
						elseif x.Of == BAD then
							r.Bad = r.Bad or t - (lastTap + after)
						end
					end
				end
				r.Two = r.Two + (drawn >= 2 and 1 or 0)
				if badSent and r.Bad and #toasts() == 0 and waiting() == 0 then
					break
				end
			end
			closeAll()
			clear()
			return r
		end
		local function s2(v)
			return v and fmt("%.2f s", v) or "never"
		end
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 800, 360 }, { 844, 390 } }) do
			at(sz[1], sz[2], "t33 upgrade", function(size)
				withTutorial("off", function()
					-- a new player's first cash: Lv 1 to 8, then a refused tap 3 s later; ten in a row; a slow hand on the pad
					for _, m in ipairs({ { 7, 0.45, 3 }, { 10, 0.45, 3 }, { 7, 0.7, 3 }, { 5, 1.2, 0.5 } }) do
						local tag = fmt("%s x%d every %.2f s", size, m[1], m[2])
						local r = spree(m[1], m[2], m[3])
						T.info(fmt("%s: %d lines; the last level %s after its tap (%s); an older level than the farm's on screen %.1f s; %d upgrade line(s) begin after the last tap; the refusal %s after its tap", tag, #r.Order, s2(r.Top), tostring(r.TopText), r.Stale, r.After, s2(r.Bad)))
						T.check(r.Docks >= 1 and r.Column == 0, tag .. ": (setup) beside the docked Home window, every line slim", fmt("%d docked, %d column frames", r.Docks, r.Column))
						T.check(r.Top ~= nil and r.Top <= 0.3, tag .. ": the last upgrade's level is on screen at once", s2(r.Top))
						T.check(r.TopText ~= nil and r.TopText:find("Lv " .. (m[1] + 1) .. "!", 1, true) ~= nil and r.TopLast - r.Top >= 1.9, tag .. ": ...in words, for its own 2 s, not what the first upgrade's line had left", tostring(r.TopText) .. ", " .. s2(r.TopLast and r.TopLast - r.Top))
						T.check(r.Stale <= 0.1 * m[1], tag .. ": no line names an older level than the station has", fmt("%.2f s", r.Stale))
						T.check(r.After == 0, tag .. ": no upgrade line begins after the last tap", tostring(r.After))
						-- (part 4: the shown line has its cap, 2.5 s for two lines, 3 s when nothing waits; then one hand-over, 0.85 s)
						local most = math.max(2.5 - m[3], 0) + 0.9
						T.check(r.Bad ~= nil and r.Bad <= most, tag .. fmt(": the refused tap waits for the one shown line only (%.1f s at most)", most), s2(r.Bad))
						T.check(r.Two == 0 and r.Popped == 0, tag .. ": one line at a time, a plain line (no tier look, no pop)", fmt("%d, %d", r.Two, r.Popped))
					end
					-- the house's milestone in the middle of a spree keeps its turn; the levels wait behind it as one line
					local MILE = "Home Level 10: the Villa can be built!"
					local r = spree(10, 0.45, 3, { 4, MILE })
					T.check(#r.Order == 4 and r.Order[1]:find("is now Lv", 1, true) ~= nil and r.Order[2] == MILE and ((r.Order[3] == BAD and r.Order[4] == up(11)) or (r.Order[3] == up(11) and r.Order[4] == BAD)), size .. ": a milestone in a spree has its turn, then the refusal and the newest level (decision 45: the refusal first where the level still waits)", table.concat(r.Order, " > "))
					T.check(r.Top ~= nil and r.Top <= (r.Order[3] == BAD and 6.6 or 4) and r.Bad ~= nil and r.Bad <= 3.4, size .. ": ...the refusal within 3.4 s of its tap (the shown line's cap, one hand-over), the newest level within 4 s of the last one, 6.6 s where the refusal goes first", s2(r.Top) .. ", " .. s2(r.Bad))
				end)
			end)
		end
		at(640, 360, "t33 upgrade kinds", function(tag)
			withTutorial("off", function()
				KC.toClient("OpenPanel", "Home", {})
				KC.advance(1.5)
				-- two stations in turn: one line each, both at their newest; a pet of a like name is another line; after a
				-- prestige the station starts low again: that is news, not an old level
				KC.toClient("Notify", "Checkpoint 2/4 reached!", "good", 3)
				for _, l in ipairs({ up(2), up(2, "Cloud Mill"), up(3), up(3, "Cloud Mill"), "Berry Farm reached Lv 9! Power 45, Health 210, Speed 30", up(4) }) do
					KC.toClient("Notify", l, "good", 3)
				end
				T.check(waiting() == 3, tag .. ": two stations and a pet named like one wait as three lines", tostring(waiting()))
				local _, order = dwellRun(30, function(of)
					return of:match("^(.- Lv %d+)")
				end, 3)
				T.check(table.concat(order, ", ") == "Berry Farm is now Lv 4, Cloud Mill is now Lv 3, Berry Farm reached Lv 9", tag .. ": ...each its own newest level, in the order they came", table.concat(order, ", "))
				clear()
				KC.toClient("Notify", up(8), "good", 3)
				KC.advance(0.5)
				KC.toClient("Notify", up(2), "good", 3)
				local _, again = dwellRun(20, function(of)
					return of:match("(Lv %d+)")
				end, 3)
				T.check(table.concat(again, ", ") == "Lv 8, Lv 2", tag .. ": a lower level (after a prestige) is a new line, never lost", table.concat(again, ", "))
				-- (fix round 4) two stations of one first word are two lines
				clear()
				KC.toClient("Notify", "Checkpoint 2/4 reached!", "good", 3)
				KC.toClient("Notify", up(2, "Cloud Mill"), "good", 3)
				KC.toClient("Notify", up(3, "Cloud Vault"), "good", 3)
				T.check(waiting() == 2, tag .. ": 'Cloud Mill' and 'Cloud Vault' wait as two lines", tostring(waiting()))
				clear()
				-- (fix round 4) two pets of one name reach Lv 5 ("x2"), one goes on to Lv 6: its line says no "x2", shown or waiting
				local l5, l6 = "Pebble Pup reached Lv 5! Power 52, Health 240, Speed 33", "Pebble Pup reached Lv 6! Power 60, Health 260, Speed 34"
				for _, behind in ipairs({ false, true }) do
					if behind then
						KC.toClient("Notify", "Checkpoint 2/4 reached!", "good", 3.5)
						KC.advance(0.1)
					end
					KC.toClient("Notify", l5, "good", 5)
					KC.advance(0.1)
					KC.toClient("Notify", l5, "good", 5)
					KC.advance(0.3)
					local x2 = behind or (toasts()[1] and toasts()[1].Text:find("x2", 1, true) ~= nil)
					KC.toClient("Notify", l6, "good", 5)
					local seen = {}
					for _ = 1, 100 do
						KC.advance(0.1)
						for _, x in ipairs(toasts()) do
							if x.Of:find("Lv 6", 1, true) and not seen[x.Text] then
								seen[x.Text] = true
								seen[#seen + 1] = x.Text
							end
						end
					end
					T.check(x2 and #seen == 1 and seen[1] == "Pebble Pup reached Lv 6!", tag .. (behind and " waiting" or " shown") .. ": the newer level's line drops the older one's 'x2'", table.concat(seen, " | "))
					clear()
				end
			end)
		end)
		-- the column (portrait) as built: a card an upgrade
		at(390, 844, "t33 upgrade portrait", function(tag)
			withTutorial("off", function()
				KC.toClient("Notify", up(2), "good", 3)
				KC.toClient("Notify", up(3), "good", 3)
				KC.advance(0.6)
				local xs = toasts()
				T.check(#xs == 2 and not xs[1].Slim and not xs[2].Slim, tag .. ": the column's cards as built, one an upgrade", tostring(#xs))
			end)
		end)
		KC.flushErrors("hc_t33_upgrade")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_close (fix round 2): a docked window closed by its own X while a line shows (and as a new one comes): every frame of
	-- the close shows the slim line. The window gives the thumbstick back at once but stays listed about 0.13 s
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_close = guarded("hc_t33_close", function()
		local function theX()
			for _, g in ipairs(pg():GetChildren()) do
				if g:IsA("ScreenGui") and g.Enabled then
					for _, d in ipairs(g:GetDescendants()) do
						if d:IsA("GuiButton") and (d.Name == "Close" or d.Name == "CloseButton" or d.Name == "X") and shown(d) then
							return d
						end
					end
				end
			end
			return nil
		end
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 800, 360 }, { 844, 390 } }) do
			for _, win in ipairs({ "feed", "garden", "index" }) do
				for _, late in ipairs({ false, true }) do
					at(sz[1], sz[2], "t33 close " .. win .. (late and ", a toast in the close" or ""), function(tag)
						withTutorial("off", function()
							WINDOWS[win]()
							KC.advance(1.5)
							if not late then
								send("lv", 5)
								KC.advance(1)
							end
							local x0 = toasts()[1]
							local b = theX()
							if not T.check(b ~= nil and (late or x0 ~= nil), tag .. ": (setup) the window's X shows" .. (late and "" or ", and the line")) then
								return
							end
							local place = x0 and x0.Box
							Mock.Click(b)
							local old, moves, closing, last, still = 0, 0, 0, place, nil
							for i = 1, 45 do
								if late and i == 2 then
									send("lv", 5)
								end
								KC.advance(1 / 60)
								local x = toasts()[1]
								local docked = #openDocks() > 0
								closing = closing + (docked and 1 or 0)
								if x then
									old = old + (x.Slim and 0 or 1)
									if last and not (near(x.Box.X, last.X, 1) and near(x.Box.Y, last.Y, 1)) and not late then
										moves = moves + 1
									end
									last = x.Box
									if docked and place and not (near(x.Box.X, place.X, 1) and near(x.Box.Y, place.Y, 1)) then
										still = show(x.Box)
									end
								end
							end
							local x = toasts()[1]
							T.check(closing >= 2, tag .. ": (setup) the window is still listed a few frames after its X", tostring(closing))
							T.check(old == 0, tag .. ": the slim line on every frame of the close, never the tall card", fmt("%d frames of the old card", old))
							T.check(still == nil and moves <= 1, tag .. ": it stays where it is while the window goes, and moves once", fmt("%d moves, %s", moves, still or "still"))
							T.check(x ~= nil and x.Slim and x.Home == "top", tag .. ": then it is at the top home", x and describe(x) or "none")
						end)
					end)
				end
			end
		end
		KC.flushErrors("hc_t33_close")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_families (fix round 1; PLAN Task 2 step 3): the senders' families. Each: { the file, the string as it stands in
	-- it (nil: a family whose text is made of parts), the toast, what must stay on the line }. No line is a "..." stub at the
	-- top home, beside a window or in a climb; a text without a STRIP_FORMS row shows whole where the label holds it in 2 lines
	------------------------------------------------------------------------------------------------------------------
	local SV = "src/server/Services/"
	local FAMILIES = {
		{ "src/client/Controllers/NotifyController.lua", " more are ready to evolve!", "Frostling Penguin and 1 more are ready to evolve!", "evolve!" },
		{ "src/client/Controllers/NotifyController.lua", " is ready to evolve!", "Obsidian Phoenix is ready to evolve!", "evolve!" },
		{ SV .. "PetCareService.lua", " evolves at level ", "Biscuit Bear evolves at level 20 (Lv 4 now)", "level 20" },
		{ SV .. "BattleService.lua", " challenges you to a practice duel (no trophies)! Answer in the Arena panel.", "SkyClimber challenges you to a practice duel (no trophies)! Answer in the Arena panel.", "ractice duel" },
		{ SV .. "BattleService.lua", " challenges you to a duel! Answer in the Arena panel.", "SkyClimber challenges you to a duel! Answer in the Arena panel.", "SkyClimber" },
		{ SV .. "BattleService.lua", "You two dueled a lot lately: no trophies or rewards this time.", "You two dueled a lot lately: no trophies or rewards this time.", "rewards" },
		{ SV .. "BattleService.lua", "'s team is far stronger. No trophies or rewards.", "Practice duel: SkyClimber's team is far stronger. No trophies or rewards.", "o rewards" },
		{ SV .. "BattleService.lua", "Your opponent left early: the win counts, no rewards.", "Your opponent left early: the win counts, no rewards.", "rewards" },
		{ SV .. "BattleService.lua", "Your opponent never fought back: the win counts, no rewards.", "Your opponent never fought back: the win counts, no rewards.", "rewards" },
		{ SV .. "BattleService.lua", "Victory! Low-trophy opponent: smaller trophy prize. +", "Victory! Low-trophy opponent: smaller trophy prize. +4 trophies, +30 tokens", "+4 trophies, +30 tokens" },
		{ SV .. "BattleService.lua", "Victory! You two dueled a lot lately: no rewards this time.", "Victory! You two dueled a lot lately: no rewards this time.", "rewards" },
		{ SV .. "BattleService.lua", "Boss defeated! ", "Boss defeated! Starter tier: +120 tokens, +5 gems", "+120 tokens, +5 gems" },
		{ SV .. "EventService.lua", " tier: +", "Boss defeated! Legendary tier: +1200 tokens, +15 gems", "+1200 tokens, +15 gems" },
		{ SV .. "BattleService.lua", "You sat out more than half the fight: no Boss Raid pet this time.", "You sat out more than half the fight: no Boss Raid pet this time.", "no raid pet" },
		{ SV .. "BattleService.lua", "No raid reward this time: your pets never hit the boss.", "No raid reward this time: your pets never hit the boss.", "o raid reward" },
		{ SV .. "BattleService.lua", "The server is restarting: this ", "The server is restarting: this ring run does not count.", "does not count" },
		{ SV .. "EventService.lua", " won the event pet ", "SkyClimber won the event pet Storm Titan Whelp!", "SkyClimber won" },
		{ SV .. "DungeonService.lua", " got you in room ", "Floor 12: the Obsidian Phoenix got you in room 4. Train your team and try again!", "Floor 12" },
		{ SV .. "DungeonService.lua", "The dungeon is full, try again in a minute", "The dungeon is full, try again in a minute", "dungeon is full" },
		{ SV .. "DungeonService.lua", "The dungeon could not open, try again", "The dungeon could not open, try again", "could not open" },
		{ SV .. "IndexService.lua", "You have an unclaimed Pet Index reward! Open the Index to claim it.", "You have an unclaimed Pet Index reward! Open the Index to claim it.", "Index reward" },
		{ SV .. "IndexService.lua", " unclaimed Pet Index rewards! Open the Index to claim them.", "You have 3 unclaimed Pet Index rewards! Open the Index to claim them.", "3 " },
		{ SV .. "IndexService.lua", " complete! +", "Pet Index: Legendary complete! +2,000 Cloud Tokens", "+2,000 Cloud Tokens" },
		{ SV .. "TroveService.lua", "The Sky Trove paid you $%s and %s Cloud Tokens!", "The Sky Trove paid you $1,200 and 50 Cloud Tokens!", "$1,200" },
		{ SV .. "TroveService.lua", "Roblox says you're not in the group yet.", "Roblox says you're not in the group yet. Joined for real? Rejoin the game and open the Trove again!", "in the group yet" },
		{ SV .. "PetCareService.lua", " started ", "Biscuit Bear started Power training (1:30:00)", "(1:30:00)" },
		{ SV .. "PetCareService.lua", " training: Rank ", "Obsidian Phoenix finished Attack Speed training: Rank 3!", "Rank 3!" },
		{ SV .. "PetCareService.lua", " stopped training: ", "Biscuit Bear stopped training: $1,200 back", "$1,200 back" },
		{ SV .. "PetCareService.lua", " ate ", "Biscuit Bear ate 12,000 berries: +360 XP (4/400 to Lv 5)", "+360 XP" },
		{ SV .. "TycoonService.lua", "Welcome back! Your pets made ", "Welcome back! Your pets made $12.4K while you were away: scoop it in your garden!", "$12.4K" },
		{ SV .. "TycoonService.lua", " while you were away: scoop it in your garden!", "Welcome back! Your pets made $12.4K and 340 berries while you were away: scoop it in your garden!", "$12.4K and 340 berries" },
		{ SV .. "TycoonService.lua", " left the garden and follows you now!", "Obsidian Phoenix left the garden and follows you now!", "follows you" },
		{ SV .. "TycoonService.lua", " left the garden and joined Team ", "Mallow Kitten left the garden and joined Team 2!", "joined Team 2!" },
		{ SV .. "TycoonService.lua", " is working in your Garden!", "Phantom Kitsune is working in your Garden! It left Team 1: one job at a time.", "in your Garden!" },
		{ SV .. "TycoonService.lua", " forever", "Prestige 2! Cash x1.5 forever, +20 Gems.", "Cash x1.5" },
		{ SV .. "FusionService.lua", "New hybrid: ", "New hybrid: Magma Phoenix (Legendary)! It follows you, so its garden place is free.", "Magma Phoenix" },
		{ SV .. "TutorialService.lua", " just for you: your very first pet buddy!", "Nimbus hatched a Pebble Pup just for you: your very first pet buddy!", "Pebble Pup" },
		{ SV .. "TutorialService.lua", " berries for your first feed!", "Nimbus filled your Berry Basket: 1,200 berries for your first feed!", "1,200 berries" },
		{ SV .. "TutorialService.lua", "Basics complete! +", "Basics complete! +100 Tokens from Nimbus", "+100 Tokens" },
		{ SV .. "TutorialService.lua", "Home tutorial complete! +", "Home tutorial complete! +$1,000 Cash from Nimbus", "+$1,000 Cash" },
		{ SV .. "TutorialService.lua", "Pets tutorial complete! +", "Pets tutorial complete! +500 Tokens", "+500 Tokens" },
		{ "src/server/Main.server.lua", "Your progress is still being saved by another server. Your pets and gems will show up in a moment.", "Your progress is still being saved by another server. Your pets and gems will show up in a moment.", "Still saving" },
		{ nil, nil, "Items are gone from Nimbus: your old ones were refunded, +1,200 Tokens!", "+1,200 Tokens!" },
		{ SV .. "MatchService.lua", "Beat %s to unlock %s", "Beat Cloudy Climb to unlock Stormy Climb", "Beat Cloudy Climb" },
		{ SV .. "MatchService.lua", "All sky arenas are busy, try again soon", "All sky arenas are busy, try again soon", "arenas are busy" },
		{ SV .. "PortalService.lua", " climb! Press Leave to step out.", "You're in the Medium climb! Press Leave to step out.", "Medium climb!" },
		{ SV .. "PortalService.lua", "You're locked in the portal. Press Leave to step out.", "You're locked in the portal. Press Leave to step out.", "locked in" },
		-- no row: whole where the label holds it, else the first sentence, the first clause
		{ SV .. "StoreService.lua", "Thank you! ", "Thank you! 500 Gems", "500 Gems" },
		{ SV .. "StoreService.lua", "Thank you! ", "Thank you! 30 min x2 Pet XP", "30 min x2 Pet XP" },
		{ SV .. "StoreService.lua", "Stack full: +%s Tokens instead", "Stack full: +500 Tokens instead", "+500 Tokens" },
		{ SV .. "StoreService.lua", "Token packs are not available on your account", "Token packs are not available on your account", "Token packs" },
		{ SV .. "StormAltar.lua", "The Storm Altar's Secret Roulette is not available on your account.", "The Storm Altar's Secret Roulette is not available on your account.", "Secret Roulette" },
		{ SV .. "PetCareService.lua", "Your save is still loading, try again in a moment", "Your save is still loading, try again in a moment", "Your save is still loading" },
		{ SV .. "FusionService.lua", "Build the Fusion Machine at your home first", "Build the Fusion Machine at your home first", "Fusion Machine" },
		{ SV .. "TycoonService.lua", "Prestige from the Home window (it shows what resets first)", "Prestige from the Home window (it shows what resets first)", "Prestige from the Home window" },
		{ SV .. "GemService.lua", " Gems! Thank you for your support!", "+1,200 Gems! Thank you for your support!", "+1,200 Gems!" },
		{ SV .. "BattleService.lua", "Event pet! ", "Event pet! Storm Cub joined your pets!", "Storm Cub" },
		{ SV .. "BattleService.lua", "Boss defeated! Rewards again in %d:%02d", "Boss defeated! Rewards again in 4:32", "4:32" },
		{ SV .. "BattleService.lua", "The boss won this time. +", "The boss won this time. +10 tokens", "+10 tokens" },
		{ SV .. "DailyService.lua", "WEEK DONE! %s is yours!", "WEEK DONE! Storm Cub is yours!", "Storm Cub" },
		{ SV .. "DailyService.lua", "Streak repaired! Day %d of 7", "Streak repaired! Day 4 of 7", "Day 4" },
		{ SV .. "DailyService.lua", "Play %d more min to unlock today's gift!", "Play 6 more min to unlock today's gift!", "6 more min" },
		{ SV .. "PetCareService.lua", " evolved! ", "Pebble Pup evolved! x1.5 power!", "evolved!" },
		{ SV .. "TycoonService.lua", " is now Lv ", "Training Place is now Lv 12! (-$1.25M)", "is now Lv 12!" },
		{ SV .. "TycoonService.lua", " built! Stations can level higher.", "Cloud Cottage built! Stations can level higher.", "Cloud Cottage built!" },
		{ SV .. "EventService.lua", "Double Rewards for ", "Double Rewards for 60 minutes! Battles pay x2 tokens.", "Double Rewards" },
		{ SV .. "MatchService.lua", "You made it! Wait for your team.", "You made it! Wait for your team.", "You made it!" },
		{ SV .. "MatchService.lua", " is down! Next flag revives.", "SkyClimber is down! Next flag revives.", "is down!" },
		{ SV .. "SpotService.lua", "Every home is taken right now.", "Every home is taken right now.", nil },
		{ SV .. "TutorialService.lua", "Tutorial skipped. Nimbus is cheering for you!", "Tutorial skipped. Nimbus is cheering for you!", "Tutorial skipped." },
		{ SV .. "StormAltar.lua", "The Storm Altar awakens soon: summon Secret pets with Gems!", "The Storm Altar awakens soon: summon Secret pets with Gems!", "Storm Altar" },
		{ SV .. "BattleService.lua", " expired.", "Your challenge to SkyClimber expired.", "expired" },
		{ SV .. "DungeonService.lua", "You were removed from the party", "You were removed from the party", nil },
		{ SV .. "TycoonService.lua", "Not enough ", "Not enough Cash: need $15K", "$15K" },
	}
	S.hc_t33_families = guarded("hc_t33_families", function()
		local nc = NC()
		-- (a) each family's string stands in its sender's file
		local srcs, gone = {}, {}
		for _, f in ipairs(FAMILIES) do
			if f[1] then
				srcs[f[1]] = srcs[f[1]] or readFile(f[1]) or ""
				if not srcs[f[1]]:find(f[2], 1, true) then
					gone[#gone + 1] = f[1] .. " '" .. f[2] .. "'"
				end
			end
		end
		T.check(#gone == 0, "t33 families: each family's string stands in its sender's file (a reworded sender needs its STRIP_FORMS row looked at)", table.concat(gone, " | "))
		local CU = client("UI/CloudUI")
		local function run(tag, home)
			local misses, whole = {}, 0
			for i, f in ipairs(FAMILIES) do
				KC.toClient("Notify", f[3], "good", 2)
				KC.advance(0.7)
				local x = toasts()[1]
				if not x then
					misses[#misses + 1] = i .. " not shown"
				else
					local bad = wholeLine(x)
					if not x.Slim then
						bad[#bad + 1] = "not slim"
					end
					if f[4] and not x.Text:find(f[4], 1, true) then
						bad[#bad + 1] = "without '" .. f[4] .. "'"
					end
					local okW, dev = pcall(CU.DeviceText, f[3])
					local text = (okW and type(dev) == "string") and dev or f[3]
					local room = designW(x.Card) - 2 * 6 - (22 + 6)
					if nc.StripRow(text) == nil and #wrapOwn(text, room - 2) <= 2 then
						whole = whole + 1
						if x.Text ~= text then
							bad[#bad + 1] = "cut though the whole text fits"
						end
					end
					if #bad > 0 then
						misses[#misses + 1] = fmt("'%s' -> '%s' (%s)", text, x.Text, table.concat(bad, ", "))
					end
				end
				clear()
			end
			T.info(fmt("%s: %d of %d families shown whole for having no row", tag, whole, #FAMILIES))
			T.check(#misses == 0, tag .. ": every family's line is whole, keeps what matters and is no '...' stub (" .. #FAMILIES .. " families, " .. home .. ")", table.concat(misses, " | "))
		end
		for _, c in ipairs({ { 640, 360, "top" }, { 640, 360, "feed" }, { 667, 375, "feed" }, { 568, 320, "feed" }, { 640, 360, "climb" } }) do
			at(c[1], c[2], "t33 families " .. c[3], function(tag)
				withTutorial("off", function()
					if c[3] == "climb" then
						inClimb(4, function()
							run(tag, c[3])
						end)
					else
						if c[3] ~= "top" then
							WINDOWS[c[3]]()
							KC.advance(1.5)
						end
						run(tag, c[3])
					end
				end)
			end)
		end
		KC.flushErrors("hc_t33_families")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_guard (fix round 1): the label decides. Where the hidden measuring label reads less than the toast's label draws
	-- (a rounding, a face that landed late), the line takes the next option rather than a cut one (TextFits); a 2-line box
	-- that would meet what the 1-line box clears is not taken (SL.wrapOk)
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_guard = guarded("hc_t33_guard", function()
		for _, home in ipairs({ "top", "feed" }) do
			PROBE = 0.8
			at(640, 360, "t33 guard " .. home, function(tag)
				withTutorial("off", function()
					if home ~= "top" then
						WINDOWS[home]()
						KC.advance(1.5)
					end
					local cutN, tight = {}, 0
					for _, text in ipairs({ "Obsidian Phoenix reached Lv 12! Power 1.2K, Health 4.5K, Speed 210", "Not enough Cloud Tokens today", "Every home is taken right now.", "Boss defeated! Rewards again in 4:32", "Obsidian Phoenix evolves at level 20!",
						"Nimbus hatched a Pebble Pup just for you: your very first pet buddy!", "Not enough Cash: need $15.25K" }) do
						local x = one(text)[1]
						if x then
							local room = designW(x.Card) - 2 * 6 - (22 + 6)
							if ownW(x.Text) > room and ownW(x.Text) * PROBE <= room then
								tight = tight + 1
							end
							if x.Label.TextFits == false or labelLines(x.Label) > (x.Lines or 1) then
								cutN[#cutN + 1] = describe(x)
							end
						end
						clear()
					end
					T.check(tight >= 1, tag .. ": (setup) a text the measuring label puts on one line and the label on two", tostring(tight))
					T.check(#cutN == 0, tag .. ": the label's own TextFits decides: no line is cut by its box", table.concat(cutN, " | "))
				end)
			end)
			PROBE = 1
		end
		-- (fix round 2: at 667x375; at 640x360 the pad's line is under the party card now)
		at(667, 375, "t33 guard two lines", function(tag)
			withTutorial("off", function()
				inClimb("party", function()
					local x = one("Your party is waiting for one more climber")[1]
					local mobile = pg():FindFirstChild("MobileControls")
					local dash = mobile and mobile:FindFirstChild("DashButton", true)
					if T.check(x ~= nil and dash ~= nil and shown(dash), tag .. ": (setup) a long toast on the portal pad, DASH up") then
						local tall = { X = x.Ink.X, Y = x.Ink.Y, R = x.Ink.R, B = x.Ink.B + (x.Lines == 2 and 0 or 20) }
						T.check(air(tall, ink(dash)) < MIN_GAP and air(x.Ink, ink(dash)) >= MIN_GAP - 0.05 and x.Lines == 1, tag .. ": (part 1) 2 lines only where the taller box meets nothing new: over DASH the line keeps 1",
							fmt("%s; DASH %s; a 2-line box %.1f px off it, the line %.1f", describe(x), show(ink(dash)), air(tall, ink(dash)), air(x.Ink, ink(dash))))
					end
				end)
			end)
		end)
		-- (fix round 4) the toast's own TextBounds handler while SL.apply tries its options: whenever the engine fires the signal (here:
		-- as the label's TextFits is read, before the answer), the same words on the same rows as with no signal at all
		local STATE = up(Mock.IsDestroyed, "STATE")
		local probe = Instance.new("TextLabel")
		local cls = STATE and probe[STATE] and probe[STATE].class
		probe:Destroy()
		if T.check(cls ~= nil and type(cls.getters) == "table" and type(cls.getters.TextFits) == "function", "t33 guard: (setup) the mock's TextLabel getters") then
			local gb, gf = cls.getters.TextBounds, cls.getters.TextFits
			for _, home in ipairs({ "top", "feed" }) do
				local want = {}
				for _, how in ipairs({ "quiet", "early" }) do
					at(640, 360, "t33 guard signal " .. home .. " " .. how, function(tag)
						withTutorial("off", function()
							if home ~= "top" then
								WINDOWS[home]()
								KC.advance(1.5)
							end
							local last, depth, fired = setmetatable({}, { __mode = "k" }), 0, 0
							cls.getters.TextFits = function(self, st)
								if how == "early" and self.Name == "Text" and self.Parent and self.Parent.Name == "Toast" and depth < 40 then
									local now = gb(self, st)
									if last[self] == nil or math.abs(now.X - last[self].X) > 0.01 or math.abs(now.Y - last[self].Y) > 0.01 then
										last[self] = now
										depth, fired = depth + 1, fired + 1
										self:GetPropertyChangedSignal("TextBounds"):Fire()
										depth = depth - 1
									end
								end
								return gf(self, st)
							end
							local differ = {}
							for i, f in ipairs(FAMILIES) do
								if i % 3 == 1 then
									KC.toClient("Notify", f[3], "good", 2)
									KC.advance(0.6)
									local x = toasts()[1]
									local k = x and fmt("%s [%s]", x.Text, tostring(x.Lines)) or "none"
									if how == "quiet" then
										want[i] = k
									elseif want[i] ~= k then
										differ[#differ + 1] = want[i] .. " -> " .. k
									end
									clear()
								end
							end
							cls.getters.TextFits = gf
							if how == "early" then
								T.check(#differ == 0 and fired > 20, tag .. ": the same words on the same rows, whenever the signal fires", fmt("%d signals; ", fired) .. table.concat(differ, " | "))
							end
						end)
					end)
					cls.getters.TextFits = gf
				end
			end
		end
		KC.flushErrors("hc_t33_guard")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_addup
	------------------------------------------------------------------------------------------------------------------
	local function wallet()
		return { lp:GetAttribute("Tokens"), lp:GetAttribute("Cash"), lp:GetAttribute("Gems") }
	end
	local function addupCases(tag)
		local cases = {
			{ "three", { { "+25 Cloud Tokens", "token" }, { "+25 Cloud Tokens", "token" }, { "+25 Cloud Tokens", "token" } }, { "+75 Cloud Tokens" } },
			{ "two amounts", { { "+25 Cloud Tokens", "token" }, { "+50 Cloud Tokens", "token" } }, { "+75 Cloud Tokens" } },
			{ "pets", { { "+30 Cloud Tokens (pets +5)", "token" }, { "+30 Cloud Tokens (pets +5)", "token" } }, { "+60 Cloud Tokens (pets +10)" } },
			{ "one token", { { "+1 Cloud Token", "token" }, { "+1 Cloud Token", "token" } }, { "+2 Cloud Tokens" } },
			{ "scoop", { { "+25 Cloud Tokens", "token" }, { "+$120 scooped!", "good" } }, { "+25 Cloud Tokens", "+$120 scooped!" } },
			{ "poor", { { "Not enough Cloud Tokens", "bad" }, { "Not enough Cloud Tokens", "bad" } }, { "Not enough Cloud Tokens  x2" } },
		}
		for _, c in ipairs(cases) do
			local before = wallet()
			for _, s in ipairs(c[2]) do
				KC.toClient("Notify", s[1], s[2], 6)
				KC.advance(0.3)
			end
			local seen = {}
			for _ = 1, math.floor(14 / 0.1) do
				KC.advance(0.1)
				for _, x in ipairs(toasts()) do
					local t = x.Slim and x.Of or x.Text
					if x.Slim and (x.Card:GetAttribute("StripOf") or "") ~= "" then
						t = x.Text:find("  x%d+$") and (x.Of .. x.Text:match("(  x%d+)$")) or x.Of
					end
					if not seen[t] then
						seen[t] = true
						seen[#seen + 1] = t
					end
				end
				if #toasts() == 0 and waiting() == 0 then
					break
				end
			end
			local want = table.concat(c[3], " | ")
			table.sort(seen)
			local w2 = {}
			for _, s in ipairs(c[3]) do
				w2[#w2 + 1] = s
			end
			table.sort(w2)
			-- every shown text was the final sum or a running part of it: the final must show and no "x" count on token lines
			local ok = true
			for _, s in ipairs(w2) do
				ok = ok and seen[s] == true
			end
			for _, s in ipairs(seen) do
				if s:find("^%+%d+ Cloud Token") and s:find("  x%d") then
					ok = false
				end
			end
			T.check(ok, tag .. " " .. c[1] .. ": shows " .. want, table.concat(seen, " | "))
			local after = wallet()
			T.check(after[1] == before[1] and after[2] == before[2] and after[3] == before[3], tag .. " " .. c[1] .. ": (display only) the Tokens, Cash and Gems attributes do not move",
				fmt("%s/%s/%s -> %s/%s/%s", tostring(before[1]), tostring(before[2]), tostring(before[3]), tostring(after[1]), tostring(after[2]), tostring(after[3])))
			clear()
		end
	end
	S.hc_t33_addup = guarded("hc_t33_addup", function()
		at(640, 360, "t33 addup top", function(tag)
			withTutorial("off", function()
				addupCases(tag)
				-- a token line waiting behind a level-up, then "+50": one waiting entry
				send("lv", 5)
				KC.advance(0.3)
				KC.toClient("Notify", "+25 Cloud Tokens", "token", 2)
				KC.advance(0.1)
				KC.toClient("Notify", "+50 Cloud Tokens", "token", 2)
				KC.advance(0.1)
				T.check(waiting() == 1, tag .. ": a token line waiting behind a level-up and '+50': one waiting entry", tostring(waiting()))
				local sum = false
				for _ = 1, 120 do
					KC.advance(0.1)
					for _, x in ipairs(toasts()) do
						sum = sum or x.Of == "+75 Cloud Tokens"
					end
				end
				T.check(sum, tag .. ": the waiting entry shows '+75 Cloud Tokens'")
				-- the 2-line sum at the top home
				clear()
				KC.toClient("Notify", "+30 Cloud Tokens (pets +5)", "token", 4)
				KC.advance(0.3)
				KC.toClient("Notify", "+30 Cloud Tokens (pets +5)", "token", 4)
				KC.advance(0.6)
				local x = toasts()[1]
				T.check(x ~= nil and x.Text == "+60 Cloud Tokens (pets +10)" and #wholeLine(x) == 0, tag .. ": '+60 Cloud Tokens (pets +10)' whole at the top home",
					x and describe(x) or "none")
				-- (fix round 4) the pets part sums on a waiting line too, and an added-up line has its time again
				clear()
				send("lv", 5)
				KC.advance(0.3)
				for _ = 1, 2 do
					KC.toClient("Notify", "+30 Cloud Tokens (pets +5)", "token", 2)
					KC.advance(0.1)
				end
				local both = nil
				for _ = 1, 80 do
					KC.advance(0.1)
					for _, y in ipairs(toasts()) do
						both = y.Of:find("Cloud Tokens", 1, true) and y.Of or both
					end
				end
				T.check(both == "+60 Cloud Tokens (pets +10)", tag .. ": a waiting token line sums the pets part too", tostring(both))
				clear()
				KC.toClient("Notify", "+25 Cloud Tokens", "token", 2)
				KC.advance(1.5)
				KC.toClient("Notify", "+50 Cloud Tokens", "token", 2)
				KC.advance(1.6)
				local again = toasts()[1]
				T.check(again ~= nil and again.Of == "+75 Cloud Tokens" and again.Card:GetAttribute("Leaving") ~= true, tag .. ": an added-up line has its 2 s again", again and again.Of or "gone")
			end)
		end)
		KC.flushErrors("hc_t33_addup")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_leftovers
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_leftovers = guarded("hc_t33_leftovers", function()
		local src = readFile("src/client/Controllers/TutorialController.lua") or ""
		src = src:gsub("\r\n", "\n")
		local body = src:match("\nfunction R%.toastOverStrip%(%)(.-)\nend\n")
		T.check(body ~= nil and not body:find('FindFirstChild("ToastStack", true)', 1, true), "t33 leftovers: (#17) R.toastOverStrip reads the stack through R.toastStack(), no recursive search each frame",
			body and "found" or "R.toastOverStrip not found")
		local step = src:match("\nfunction TutorialController%.Step%((.-)\nend\n")
		local bareWatch, bareYield = 0, 0
		for line in tostring(step or ""):gmatch("[^\n]+") do
			if line:find("R.watchColumn", 1, true) and not line:find("safe(", 1, true) then
				bareWatch = bareWatch + 1
			end
			if line:find("R.yieldWanted", 1, true) then
				bareYield = bareYield + 1
			end
		end
		T.check(step ~= nil and bareWatch == 0 and bareYield == 0 and step:find("R.yieldSafe(", 1, true) ~= nil,
			"t33 leftovers: (#48) TutorialController.Step calls R.watchColumn only inside safe( and R.yieldWanted only through R.yieldSafe",
			fmt("step %s, bare watchColumn %d, bare yieldWanted %d", tostring(step ~= nil), bareWatch, bareYield))
		-- (fix round 4: only its call was read) R.yieldSafe on an error: warns, answers false, the tile stays
		local TC = client("Controllers/TutorialController")
		local Rt = TC and up(TC.Step, "R")
		if T.check(type(Rt) == "table" and type(Rt.yieldSafe) == "function", "t33 leftovers: (setup) TutorialController's R is found") then
			local real = Rt.yieldWanted
			Rt.yieldWanted = function()
				error("t33 test", 0)
			end
			local ok, v = pcall(Rt.yieldSafe, true)
			Rt.yieldWanted = real
			T.check(ok and v == false, "t33 leftovers: (#48) a yield read that fails leaves the tile where it is", tostring(ok) .. " " .. tostring(v))
		end
		-- S11: the dare panel, open, on step 5 and with the tutorial off (fix round 1: it was never opened)
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
		for _, mode in ipairs({ 5, "off" }) do
			at(sz[1], sz[2], "t33 S11 (tutorial " .. tostring(mode) .. ")", function(tag)
				withTutorial(mode, function()
					local RG = client("Controllers/RaidGateController")
					pcall(RG.OpenDare)
					KC.advance(1.5)
					local docks = openDocks()
					T.check(#docks >= 1, tag .. ": (setup) the dare panel is open and docked", tostring(#docks))
					local xs = one("lv")
					local x = xs[1]
					if T.check(x ~= nil, tag .. ": the level-up line shows") then
						T.info(tag .. ": " .. describe(x))
						local bad = wholeLine(x)
						for _, b in ipairs(clearOf(x)) do
							bad[#bad + 1] = b
						end
						local tut = pg():FindFirstChild("NimbusTutorial")
						for _, d in ipairs(tut and tut:GetDescendants() or {}) do
							if d:IsA("GuiObject") and shown(d) and draws(d) and d.AbsoluteSize.X > 2 and air(x.Ink, ink(d)) < MIN_GAP - 0.05 then
								bad[#bad + 1] = fmt("guide %s %s (%.1f)", d.Name, show(ink(d)), air(x.Ink, ink(d)))
								break
							end
						end
						for _, d in ipairs(docks) do
							if air(x.Ink, d) < MIN_GAP - 0.05 then
								bad[#bad + 1] = fmt("the dare panel %s (%.1f)", show(d), air(x.Ink, d))
							end
						end
						T.check(x.Slim and #bad == 0, tag .. ": (S11) the line is whole and keeps 4 px of ink off the dare panel, the guide, the menu tiles and the keys", table.concat(bad, "; "))
					end
					pcall(RG.Close)
					KC.advance(0.5)
				end)
			end)
		end
		end
		KC.flushErrors("hc_t33_leftovers")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_pc (client world, 1280x720 column)
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_pc = guarded("hc_t33_pc", function()
		atClient(1280, 720, false, "t33 pc", function(tag)
			withTutorial("off", function()
				-- the tier look on the column
				local xs = one("lv")
				local x = xs[1]
				if T.check(x ~= nil, tag .. ": the level-up card shows") then
					local bad = tierLook(x.Card)
					T.check(#bad == 0 and not x.Slim, tag .. ": (part 2 everywhere) the column card takes the tier look", table.concat(bad, "; "))
				end
				clear()
				-- the column's times as built: two toasts sent together keep their own times
				send("tok25", 2)
				send("cp", 3.5)
				local rows = {}
				local tt = 0
				for _ = 1, math.floor(8 / FRAME) do
					KC.advance(FRAME)
					tt = tt + FRAME
					for _, c in ipairs(toasts()) do
						if c.Card.BackgroundTransparency < 0.5 then
							local k = c.Of:find("+25", 1, true) and "tok" or c.Of:find("Checkpoint", 1, true) and "cp" or nil
							if k then
								rows[k] = rows[k] or { First = tt }
								rows[k].Last = tt
							end
						end
					end
				end
				local function d(k)
					return rows[k] and (rows[k].Last - rows[k].First + FRAME) or -1
				end
				-- (the column shows both at once; dwellRun reads only the top card, so read each from its own rows)
				T.info(fmt("%s: tok %.2f s, cp %.2f s", tag, d("tok"), d("cp")))
				T.check(math.abs(d("tok") - 2) <= 0.2 and math.abs(d("cp") - 3.5) <= 0.2, tag .. ": (part 4 is phone-only) the column keeps its senders' times (2 s, 3.5 s; both at once)",
					fmt("tok %.2f s, cp %.2f s", d("tok"), d("cp")))
				clear()
				-- the add-up on the column
				for _ = 1, 3 do
					KC.toClient("Notify", "+25 Cloud Tokens", "token", 4)
					KC.advance(0.3)
				end
				KC.advance(0.3)
				xs = toasts()
				T.check(#xs == 1 and xs[1].Text == "+75 Cloud Tokens", tag .. ": (part 5 everywhere) three '+25' add up to one '+75 Cloud Tokens' card",
					#xs .. " " .. (xs[1] and xs[1].Text or ""))
			end)
		end)
		-- (fix round 1) part 4 is phone-only also while others wait: at 900x600 beside the Food Machine the column has room for a
		-- few, one more waits, and the shown ones keep their own times
		atClient(900, 600, false, "t33 pc waiting", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				local first, last, most, tq = {}, {}, 0, 0
				local function watch(seconds)
					for _ = 1, math.floor(seconds / FRAME) do
						KC.advance(FRAME)
						tq = tq + FRAME
						most = math.max(most, waiting())
						for _, c in ipairs(toasts()) do
							local k = c.Of:match("^Prize (%d)")
							if k and c.Card.BackgroundTransparency < 0.5 then
								first[k] = first[k] or tq
								last[k] = tq
							end
						end
					end
				end
				for i = 1, 4 do
					KC.toClient("Notify", fmt("Prize %d: your pets found a very long and rather heavy chest of gifts near the big old gate today!", i), "good", 5)
					watch(0.2)
				end
				watch(9)
				-- (the last sent stays up; the ones it pushed out before they could be read wait)
				local d = first["4"] and last["4"] - first["4"] or -1
				T.check(most >= 1, tag .. ": (setup) toasts wait behind the shown column", tostring(most))
				T.check(d >= 4.6, tag .. ": (part 4 is phone-only) with toasts waiting the shown card keeps its own 5 s", fmt("%.1f s", d))
			end)
		end)
		KC.flushErrors("hc_t33_pc")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_end_card (fix round 4, the page: the line "never touches a control, card or window"): a raid, a duel and a ring run end
	-- as the server ends them (the level-ups and the reward line in the frame of "End", the raid's event line right after): no line
	-- lies on the result card, nor on the Dungeon's end card
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_end_card = guarded("hc_t33_end_card", function()
		local UP1, UP2 = "Stormfang reached Lv 5! Power 101, Health 420, Speed 60", "Biscuit Bear reached Lv 9! Power 88, Health 510, Speed 41"
		local CASES = {
			raid = { Mode = "Raid", Card = { "NimbusBattle", "ResultCard" }, Before = { UP1, UP2, "Boss defeated! Gold tier: +420 tokens, +5 gems" },
				After = { "Storm Titan (Starter) was defeated by 3 raiders! Top damage: Mia, 41%" },
				End = { Outcome = "Win", Won = true, Reason = "BossDown", Rewards = { Tokens = 420, Gems = 5, Xp = 180, Trophies = 0, LevelUps = 2, Tier = "Gold", Share = 0.34, Damage = 5120 } } },
			["raid lost"] = { Mode = "Raid", Card = { "NimbusBattle", "ResultCard" }, Before = { UP1, "The boss won this time. +10 tokens" }, After = {},
				End = { Outcome = "Loss", Won = false, Reason = "Timeout", Rewards = { Tokens = 10, Gems = 0, Xp = 40, Trophies = 0, LevelUps = 1, Tier = "Bronze", Share = 0.34, Damage = 5120 } } },
			duel = { Mode = "Duel", Card = { "NimbusBattle", "ResultCard" }, Before = { UP1, UP2, "Victory! +25 trophies, +60 tokens" }, After = {},
				End = { Outcome = "Win", Won = true, Reason = "Wipe", Rewards = { Tokens = 60, Gems = 0, Xp = 50, Trophies = 25, LevelUps = 0 } } },
			ring = { Mode = "Ring", Card = { "NimbusBattle", "ResultCard" }, Before = { UP1, "Run over after round 7: 6 wins, +$1,716, +543 XP. New record: round 6!" }, After = {},
				End = { Outcome = "Left", Won = false, Reason = "Forfeit", Round = 7, Rewards = { Won = false, Final = true, Round = 7, Cash = 0, Xp = 0, LevelUps = 0,
					Run = { Wins = 6, Cash = 1716, Xp = 543, Tokens = 0, Round = 7, Start = 1, Best = 6 } } } },
			dungeon = { Card = { "NimbusDungeonRun", "EndCard" }, Before = { UP1 }, After = { "+170 Cloud Tokens" } },
		}
		local SIZES = { { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 800, 360 }, { 844, 390 }, { 851, 393 }, { 896, 414 }, { 932, 430 } }
		for _, sz in ipairs(SIZES) do
			for _, name in ipairs({ "raid", "duel", "raid lost", "ring", "dungeon" }) do
				local c = CASES[name]
				at(sz[1], sz[2], "t33 end " .. name, function(tag)
					withTutorial("off", function()
						local function sendAll(list)
							for _, t in ipairs(list) do
								KC.toClient("Notify", t, t:find("Cloud Tokens", 1, true) and "token" or "good", 5)
							end
						end
						local b = nil
						if c.Mode then
							b = fightOf(c.Mode, false)
							if not T.check(b ~= nil, tag .. ": (setup) the fight runs") then
								return
							end
							sendAll(c.Before)
							local p = {}
							for k, v in pairs(c.End) do
								p[k] = v
							end
							b.End(p)
						else
							KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
							lp:SetAttribute("InBattle", "Hct33D")
							KC.toClient("DungeonState", "Run", { RunId = "Hct33D", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 4, RoomCount = 4, Wave = 2, Waves = 2,
								State = "Treasure", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
							KC.advance(0.4)
							sendAll(c.Before)
							KC.toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = true, Reason = "Cleared", Room = 4, Totals = { Cash = 1630, Tokens = 170, Xp = 360, Gems = 0 } })
							lp:SetAttribute("InBattle", nil)
						end
						sendAll(c.After)
						local up2, on, seen, worst, order, cut, lastAt = 0, 0, {}, "", {}, {}, nil
						for _ = 1, math.floor(11 / FRAME) do
							KC.advance(FRAME)
							local gui = pg():FindFirstChild(c.Card[1])
							local card = gui and gui:FindFirstChild(c.Card[2], true)
							local cr = card and shown(card) and ink(card) or nil
							up2 = up2 + (cr and 1 or 0)
							for _, x in ipairs(toasts()) do
								if x.Card.BackgroundTransparency < 0.5 then
									if not seen[x.Of] then
										seen[x.Of] = true
										order[#order + 1] = x.Of
									end
									if cr and air(x.Ink, cr) < -2 then -- (2 px: a level-up's pop swells 8 px each way)
										on = on + 1
										worst = describe(x) .. ", card " .. show(cr)
									end
									if cr and x.Card.Position.X.Offset == 0 then
										for _, w in ipairs(wholeLine(x)) do
											cut[w .. " '" .. x.Text .. "'"] = true
										end
										if x.Card:GetAttribute("Leaving") ~= true and up2 > 30 then
											for _, w in ipairs(clearOf(x)) do
												cut["on the " .. w .. " " .. show(x.Box)] = true
											end
										end
										lastAt = describe(x)
									end
								end
							end
						end
						local cuts = {}
						for k in pairs(cut) do
							cuts[#cuts + 1] = k
						end
						T.info(fmt("%s: the card up %.1f s, a line on it %.2f s; %d lines, the last %s", tag, up2 * FRAME, on * FRAME, #order, tostring(lastAt)))
						T.check(up2 * FRAME >= 4 and #order >= 2, tag .. ": (setup) the card is up and lines show beside it", fmt("%.1f s, %d lines", up2 * FRAME, #order))
						-- (the frames until the line has moved off the card that has just come: 0.1 s at most)
						T.check(on * FRAME <= 0.1 + 1e-6, tag .. ": no line lies on the card the fight ends with", fmt("%.2f s, %s", on * FRAME, worst))
						T.check(#cuts == 0, tag .. ": the lines beside it are whole and off the keys, the menu tiles and the vitals", table.concat(cuts, "; "))
						if b then
							local BC = client("Controllers/BattleController")
							if BC and type(BC.HideResult) == "function" then
								pcall(BC.HideResult)
							end
						else
							local run = pg():FindFirstChild("NimbusDungeonRun")
							local card = run and run:FindFirstChild("EndCard", true)
							local okB = card and shown(card) and card:FindFirstChild("OkButton", true)
							if okB then
								Mock.Click(okB)
							end
						end
						KC.advance(1)
					end)
				end)
			end
		end
		KC.flushErrors("hc_t33_end_card")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_loss_card (fix round 5, the page: the line "never touches a control, card or window"): a lost Dungeon floor and a lost ring
	-- run end on the loss screen (NimbusLoss / LossCard), which opens in the same step as the server's "Floor N: ... got you in room R"
	-- line, InBattle let go 4 s later (DungeonService K.RETURN_DELAY). No line lies on its shown buttons at any time; where the screen
	-- has room beside the card none lies on the card; on the phones with none (360 px tall, 568x320) it stands off the card's words too
	-- (fix round 6) and the search for that place stays small: its time grows with the cube of the boxes it is given, and it is done
	-- again when one of them moves. No pet levels up (each XP block was two boxes: 93 to 95, over half a second on a phone) and a ring run
	-- with five reward tags. "drawn": the tweens drawn in between (Mock.SnapTweens), so the level numbers' pop moves what it moves in
	-- Roblox; the cases of round 5 stay without (a line held at the start of its slide lies on the Close: that read needs it)
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_loss_card = guarded("hc_t33_loss_card", function()
		local Config = shared("Config")
		local cashA, gemsA = Config.Attr.Cash or "Cash", Config.Attr.Gems or "Gems"
		local ROWS = {}
		for _, def in ipairs((shared("PetCatalog").Pets or {})) do
			if #ROWS < 3 and def.Role == "Combat" then
				ROWS[#ROWS + 1] = { Key = def.Id, PetId = def.Id, Before = 4 + #ROWS, After = 5 + #ROWS, XpFrac = 0.4, XpBefore = 0.7 }
			end
		end
		local READY, SAME = {}, {}
		for i, r in ipairs(ROWS) do
			READY[i] = { Key = r.Key, PetId = r.PetId, Before = 18 + i, After = 19 + i, XpFrac = 0.4, XpBefore = 0.7, Ready = i == 2 }
			SAME[i] = { Key = r.Key, PetId = r.PetId, Before = 23 + i, After = 23 + i, XpFrac = 0.6, XpBefore = 0.2 }
		end
		local function floorEnd(name, reason, room, rows)
			return { Text = fmt("Floor 5: the %s got you in room %d. Train your team and try again!", name, room), Name = name,
				End = { Floor = 5, Name = name, Cleared = false, Reason = reason, Room = room, Solo = true, Totals = { Cash = 520, Tokens = 52, Xp = 160, Gems = 0 }, Pets = rows } }
		end
		local CASES = {
			floor = floorEnd("Ember Forge", "Wipe", 3, ROWS),
			["floor, out of time"] = floorEnd("Flooded Vaults", "Timeout", 4, READY), -- (its line under the title is the longest)
			["floor, drawn"] = floorEnd("Ember Forge", "Wipe", 3, ROWS),
			["floor, no level-up, drawn"] = floorEnd("Ember Forge", "Wipe", 3, SAME),
			ring = { Pets = ROWS, Run = { Wins = 2, Cash = 540, Xp = 120, Tokens = 0, Round = 3, Start = 1, Best = 12 } },
			["ring, no level-up, five tags, drawn"] = { Pets = SAME, Tags = 5, Run = { Wins = 11, Cash = 5400, Xp = 1200, Tokens = 12, Round = 12, Start = 1, Best = 14 } },
		}
		local MOST_BOXES, MOST_SEARCHES = 24, 4 -- (measured: 16 to 20 boxes, 1 to 3 searches where the line lies on the card; before: up to 97 and 12)
		local SLt = up((NC() or {}).StripText, "SL")
		local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 720, 360 }, { 736, 414 }, { 780, 360 }, { 800, 360 }, { 844, 390 }, { 851, 393 }, { 896, 414 }, { 932, 430 } }
		-- the card's words as drawn (the title, the line under it) and its painted tiles (the pets' rows, the reward tags)
		local function wordsOf(card)
			local out = {}
			for _, d in ipairs(card:GetDescendants()) do
				if d:IsA("TextLabel") and (d.Name == "Title" or d.Name == "Sub") and shown(d) and d.Text ~= "" then
					local r = rect(d)
					out[#out + 1] = { d.Name, { X = r.X, Y = r.Y, R = math.min(r.R, r.X + d.TextBounds.X), B = r.B } }
				elseif (d.Name:find("^PetRow%d") or d.Name:find("^Line%d")) and shown(d) then
					out[#out + 1] = { d.Name, ink(d) }
				end
			end
			return out
		end
		for _, sz in ipairs(SIZES) do
			for _, name in ipairs({ "floor", "floor, out of time", "ring", "floor, drawn", "floor, no level-up, drawn", "ring, no level-up, five tags, drawn" }) do
				for _, wallet in ipairs(name == "floor" and { true, false } or { true }) do
					local c = CASES[name]
					at(sz[1], sz[2], "t33 lost " .. name .. (wallet and "" or ", Tokens only"), function(tag)
						withTutorial("off", function()
							local old = { lp:GetAttribute(cashA), lp:GetAttribute(gemsA) }
							if wallet then
								lp:SetAttribute(cashA, 48200)
								lp:SetAttribute(gemsA, 320)
								KC.advance(1)
							end
							local find, searches, boxes = SLt and SLt.find, 0, 0
							if find and SLt.onCard then
								SLt.onCard.Key = nil -- (each loss is worked out anew: not the answer kept from the last case)
								SLt.find = function(docks, parts)
									local k0, b0 = SLt.onCard.Key, SLt.onCard.Best
									local a = find(docks, parts)
									if parts and SLt.onCard.Key and (SLt.onCard.Key ~= k0 or SLt.onCard.Best ~= b0) then -- (worked out again)
										searches, boxes = searches + 1, math.max(boxes, select(2, SLt.onCard.Key:gsub("|", "")))
									end
									return a
								end
							end
							local b = nil
							if c.End then
								KC.toClient("DungeonState", "Lobby", { Parties = {}, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
								lp:SetAttribute("InBattle", "Hct33L")
								KC.toClient("DungeonState", "Run", { RunId = "Hct33L", Floor = 5, Name = c.Name, Element = "Fire", Room = c.End.Room, RoomCount = 4, Wave = 1, Waves = 2, State = "Fight",
									Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false } }, Joinable = false })
								KC.advance(0.4)
								KC.toClient("Notify", c.Text, "bad", 6)
								KC.toClient("DungeonState", "End", c.End)
							else
								b = fightOf("Ring", false)
								KC.toClient("BattleState", "End", { BattleId = b and b.Id, Mode = "Ring", Outcome = "Loss", Won = false, Spectator = false, Reason = "Wipe", Round = c.Run.Round,
									Rewards = { Won = false, Final = true, Round = c.Run.Round, Cash = 0, Xp = 40, LevelUps = c.Pets == ROWS and 1 or 0, Start = 1, Pets = c.Pets, Run = c.Run } }, b and b.Id)
								KC.toClient("Notify", "+25 Cloud Tokens", "token", 6)
							end
							local t, up2, lines, onKey, onCard, worst, worstCard, bad, rests, xUp, room = 0, 0, 0, 0, 0, "", "", {}, {}, 0, false
							local tags, bars = 0, 0
							for i = 1, math.floor(9 / FRAME) do
								if name:find("drawn", 1, true) then
									Mock.SnapTweens()
								end
								KC.advance(FRAME)
								t = t + FRAME
								if t >= 4 then
									lp:SetAttribute("InBattle", nil)
								end
								if i == math.floor(2.5 / FRAME) then
									KC.toClient("Notify", "Storm Titan (Starter) was defeated by 3 raiders! Top damage: Mia, 41%", "good", 5) -- (everyone's line)
								end
								local gui = pg():FindFirstChild("NimbusLoss")
								local card = gui and gui:FindFirstChild("LossCard", true)
								if card and shown(card) then
									local cr = ink(card)
									up2 = up2 + 1
									room = sz[2] - cr.B >= 40 -- (under it: its shadow, a slim line and its edges)
									if i == math.floor(2 / FRAME) then
										for _, d in ipairs(card:GetDescendants()) do
											tags = tags + ((d.Name:find("^Line%d") and shown(d)) and 1 or 0)
											bars = bars + ((d.Name == "XpBar" and shown(d)) and 1 or 0)
										end
									end
									local close = card:FindFirstChild("CloseButton", true)
									xUp = xUp + ((close and shown(close)) and 1 or 0)
									for _, x in ipairs(toasts()) do
										if x.Card.BackgroundTransparency < 0.5 then
											lines = lines + 1
											local hit = nil
											for _, d in ipairs(card:GetDescendants()) do
												if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 4 and air(x.Ink, ink(d)) < 0 then
													hit = d.Name .. " " .. show(ink(d))
												end
											end
											onKey = onKey + (hit and 1 or 0)
											worst = hit and (fmt("%.2f s ", t) .. describe(x) .. " on " .. hit) or worst
											if air(x.Ink, cr) < 0 then
												onCard = onCard + 1
												worstCard = describe(x) .. ", card " .. show(cr)
											end
											if x.Card.Position.X.Offset == 0 and x.Card:GetAttribute("Leaving") ~= true and t > 0.5 and x.Card.BackgroundTransparency < 0.05 then
												local key = fmt("'%s' %s %s", x.Text, tostring(x.Home), show(x.Box))
												if not rests[key] then
													rests[key] = true
													rests[#rests + 1] = fmt("%.1f s ", t) .. key
												end
												for _, w in ipairs(wholeLine(x)) do
													bad[w .. " '" .. x.Text .. "'"] = true
												end
												for _, w in ipairs(clearOf(x)) do
													bad["on the " .. w .. " " .. show(x.Box)] = true
												end
												if not room then
													for _, w in ipairs(wordsOf(card)) do
														if air(x.Ink, w[2]) < 0 then
															bad[fmt("on the card's %s %s, the line %s", w[1], show(w[2]), show(x.Ink))] = true
														end
													end
												end
												if not onScreen(x.Ink, sz[1], sz[2]) then
													bad["off the screen " .. show(x.Ink)] = true
												end
											end
										end
									end
								end
							end
							if find then
								SLt.find = find
							end
							local bads = {}
							for k in pairs(bad) do
								bads[#bads + 1] = k
							end
							local rows = c.Pets or c.End.Pets
							T.check(bars == (rows == SAME and #SAME or 0) and (not c.Tags or tags == c.Tags), tag .. ": (setup) the pets' XP bars and the reward tags are this card's", fmt("%d bars, %d tags", bars, tags))
							T.info(fmt("%s: %d tags, %d XP bars; %d searches for a place on the card, at most %d boxes", tag, tags, bars, searches, boxes))
							T.check(boxes <= MOST_BOXES, tag .. ": the search for a place on the card has few boxes to try", fmt("%d boxes, at most %d", boxes, MOST_BOXES))
							T.check(searches <= MOST_SEARCHES, tag .. ": the place on the card is not searched again while the card's parts move", fmt("%d searches, at most %d", searches, MOST_SEARCHES))
							T.info(fmt("%s: the card up %.1f s, room beside it %s; a line drawn %.1f s, on a button %.2f s, on the card %.2f s: %s", tag, up2 * FRAME, tostring(room), lines * FRAME, onKey * FRAME, onCard * FRAME, table.concat(rests, " | ")))
							T.check(up2 * FRAME >= 8 and xUp == up2 and lines * FRAME >= 4, tag .. ": (setup) the loss screen is up with its Close and lines show meanwhile", fmt("%.1f s, a line %.1f s", up2 * FRAME, lines * FRAME))
							T.check(onKey * FRAME <= 0.1 + 1e-6, tag .. ": no line covers the loss screen's Close, Fight again or Edit team", fmt("%.2f s, %s", onKey * FRAME, worst))
							if room then
								T.check(onCard * FRAME <= 0.1 + 1e-6, tag .. ": no line lies on the loss screen's card", fmt("%.2f s, %s", onCard * FRAME, worstCard))
							end
							T.check(#bads == 0, tag .. ": the lines are whole, off the keys and, on the card, off its words", table.concat(bads, "; "))
							pcall(client("Controllers/LossScreen").Hide)
							lp:SetAttribute("InBattle", nil)
							if b then
								b.Stop()
							end
							KC.toClient("DungeonState", "Lobby", { Parties = {}, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
							clear()
							lp:SetAttribute(cashA, old[1])
							lp:SetAttribute(gemsA, old[2])
							KC.advance(0.6)
						end)
					end)
				end
			end
		end
		KC.flushErrors("hc_t33_loss_card")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_chip (fix round 4, the approved picture): the slim line's chip holds its whole icon: no drawn px of the coin, the tick, the
	-- x or the bulb over the chip's wood edge; the coin's sparkle on no px of the coin, inside the line and off the text
	------------------------------------------------------------------------------------------------------------------
	-- the painted parts of a pixel icon (its shadow's see-through cells left out) -> boxes
	local function cells(host)
		local out = {}
		for _, d in ipairs(host and host:GetDescendants() or {}) do
			if d:IsA("ImageLabel") and shown(d) then
				local q = rect(d)
				out[#out + 1] = { X = q.X, Y = q.Y, R = q.R - 1, B = q.B - 1, Image = true } -- (the sheet's 19th row and column: the shadow)
			elseif d:IsA("Frame") and d.Name:find("^R%d") and shown(d) and (tonumber(d:GetAttribute("BaseT")) or 0) <= 0.3 then
				out[#out + 1] = rect(d)
			end
		end
		return out
	end
	S.hc_t33_chip = guarded("hc_t33_chip", function()
		local KINDS = { { "token", SAY.tok25[1] }, { "good", SAY.cp[1] }, { "good", SAY.lv[1] }, { "bad", SAY.poor[1] }, { "info", "SkyClimber challenges you to a duel! Answer in the Arena panel." },
			{ "token", SAY.tok30p[1] } }
		for _, sz in ipairs({ { 640, 360 }, { 667, 375 }, { 736, 414 }, { 780, 360 }, { 844, 390 }, { 932, 430 } }) do
			for _, home in ipairs({ "top", "feed" }) do
				at(sz[1], sz[2], "t33 chip " .. home, function(tag)
					withTutorial("off", function()
						if home ~= "top" then
							WINDOWS[home]()
							KC.advance(1.5)
						end
						for _, k in ipairs(KINDS) do
							KC.toClient("Notify", k[2], k[1], 6)
							KC.advance(0.9)
							local x = toasts()[1]
							local chip = x and x.Card:FindFirstChild("Icon")
							local t2 = tag .. " " .. k[1] .. " '" .. k[2]:sub(1, 18) .. "'"
							if T.check(x ~= nil and x.Slim and chip ~= nil, t2 .. ": (setup) a slim line with its chip") then
								local face, edge = rect(chip), ink(chip)
								local spark = chip:FindFirstChild("Sparkle")
								local glyph = nil
								for _, h in ipairs(chip:GetChildren()) do
									if h:GetAttribute("CrispCell") and h ~= spark then
										glyph = h
									end
								end
								local coin, star, bad = cells(glyph), cells(spark), {}
								for _, q in ipairs(coin) do
									if q.X < face.X - 0.05 or q.Y < face.Y - 0.05 or q.R > face.R + 0.05 or q.B > face.B + 0.05 then
										bad[#bad + 1] = "icon " .. show(q) .. " over the chip " .. show(face)
										break
									end
								end
								-- (the chip's own edge inside the line's face, 1 px or more off its wood edge / green frame and its lip)
								local tier = x.Tier and 2 or 0
								if edge.Y < x.Box.Y + tier + 0.95 or edge.X < x.Box.X + tier + 0.95 or edge.B > x.Box.B - 4 - tier - 0.95 then
									bad[#bad + 1] = "the chip " .. show(edge) .. " on the line's frame " .. show(x.Box)
								end
								local tx = rect(x.Label).X
								if edge.R > tx - 2 + 0.05 then
									bad[#bad + 1] = fmt("the chip %s under 2 px off the text (%.1f)", show(edge), tx)
								end
								for _, q in ipairs(star) do
									if q.X < x.Box.X or q.Y < x.Box.Y - 0.05 or q.R > tx + 0.05 then
										bad[#bad + 1] = "sparkle " .. show(q) .. " out of the line " .. show(x.Box) .. " or on its text"
										break
									end
								end
								local hits = 0
								for _, q in ipairs(star) do
									for _, p in ipairs(coin) do
										if not p.Image and q.X < p.R - 0.05 and q.R > p.X + 0.05 and q.Y < p.B - 0.05 and q.B > p.Y + 0.05 then
											hits = hits + 1
										end
									end
								end
								if hits > 0 then
									bad[#bad + 1] = hits .. " sparkle cell(s) on the coin"
								end
								T.info(fmt("%s: chip %s edge %s, %d icon parts, %d sparkle parts, text from %.1f", t2, show(face), show(edge), #coin, #star, tx))
								T.check(#coin >= 1 and (k[1] ~= "token" or #star >= 1), t2 .. ": (setup) the icon (and the coin's sparkle) is drawn", fmt("%d, %d", #coin, #star))
								T.check(#bad == 0, t2 .. ": the icon is whole inside its chip, the sparkle beside the coin and inside the line", table.concat(bad, "; "))
							end
							clear()
						end
					end)
				end)
			end
		end
		-- the column's card has its own chip back when the phone turns, and the slim line's on the way back
		at(640, 360, "t33 chip turn", function(tag)
			withTutorial("off", function()
				send("tok25", 8)
				KC.advance(0.9)
				Mock.SetViewport(360, 640)
				KC.advance(1.2)
				local x = toasts()[1]
				local chip = x and x.Card:FindFirstChild("Icon")
				local sp = chip and chip:FindFirstChild("Sparkle")
				T.check(x ~= nil and not x.Slim and chip.Size.X.Offset == 30 and sp ~= nil and near(rect(sp).R - rect(sp).X, 18, 0.05) and near(rect(chip).X - ink(chip).X, 2, 0.05),
					tag .. ": upright the card's own chip (30 design px, a 2 px edge, the 18 px sparkle)", sp and show(rect(sp)) or "none")
				Mock.SetViewport(640, 360)
				KC.advance(1.2)
				x = toasts()[1]
				chip = x and x.Card:FindFirstChild("Icon")
				sp = chip and chip:FindFirstChild("Sparkle")
				T.check(x ~= nil and x.Slim and sp ~= nil and near(rect(sp).R - rect(sp).X, 9, 0.05) and near(rect(chip).X - ink(chip).X, 1, 0.05), tag .. ": back sideways the slim line's again", sp and show(rect(sp)) or "none")
			end)
		end)
		KC.flushErrors("hc_t33_chip")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_sound (fix round 4): a refused tap's Error sound plays at the tap, once, also when its line has to wait its turn
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_sound = guarded("hc_t33_sound", function()
		local FX = client("SoundFx")
		if not T.check(FX ~= nil and type(FX.Play) == "function", "t33 sound: (setup) SoundFx.Play") then
			return
		end
		local real = FX.Play
		for _, sz in ipairs({ { 640, 360 }, { 390, 844 } }) do
			at(sz[1], sz[2], "t33 sound", function(tag)
				withTutorial("off", function()
					for _, behind in ipairs({ 0, 1, 4 }) do
						for i = 1, behind do
							KC.toClient("Notify", fmt("Prize %d is ready now!", i), "good", 3)
						end
						KC.advance(0.5)
						local t, played = 0, {}
						FX.Play = function(name, ...)
							if name == "Error" then
								played[#played + 1] = t
							end
							return real(name, ...)
						end
						KC.toClient("Notify", "Not enough Gems", "bad", 3)
						local seen = nil
						for _ = 1, math.floor(20 / FRAME) do
							KC.advance(FRAME)
							t = t + FRAME
							for _, x in ipairs(toasts()) do
								seen = seen or (x.Of == "Not enough Gems" and t or nil)
							end
						end
						FX.Play = real
						local at2 = {}
						for i, p in ipairs(played) do
							at2[i] = fmt("%.2f s", p)
						end
						T.check(#played == 1 and played[1] <= FRAME + 1e-6 and seen ~= nil, tag .. fmt(": with %d line(s) before it a refused tap sounds at the tap, once", behind), "sound at " .. table.concat(at2, ", ") .. fmt("; its line at %.2f s", seen or -1))
						clear()
					end
				end)
			end)
		end
		FX.Play = real
		KC.flushErrors("hc_t33_sound")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_tile (fix round 4; the page's room table, 736x414: "1 line: its shadow ends 3.7 px above the tile (under the 6 px air, so
	-- it steps aside for 1 line too)"): Nimbus' lone tile beside the Food Machine goes once for a burst and comes back once
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_tile = guarded("hc_t33_tile", function()
		local function tileUp()
			local gui = pg():FindFirstChild("NimbusTutorial")
			local slide = gui and gui:FindFirstChild("Slide", true)
			return slide ~= nil and shown(slide)
		end
		local BURST = { "+25 Cloud Tokens", "Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98", "Checkpoint 2/4 reached!",
			"Obsidian Phoenix left the garden and joined Team 2!", "Not enough Cloud Tokens" }
		for _, c in ipairs({ { 736, 414, true }, { 780, 360, false }, { 640, 360, false } }) do
			at(c[1], c[2], "t33 tile", function(tag)
				withTutorial(14, function()
					WINDOWS.feed()
					KC.advance(1.6)
					T.check(tileUp(), tag .. ": (setup) Nimbus' lone tile stands beside the window")
					send("tok25", 3)
					local gone, shownN = 0, 0
					for _ = 1, 75 do
						KC.advance(FRAME)
						local x = toasts()[1]
						if x and x.Card.BackgroundTransparency < 0.5 and x.Card:GetAttribute("Leaving") ~= true then
							shownN = shownN + 1
							gone = gone + (tileUp() and 0 or 1)
						end
					end
					if c[3] then
						T.check(shownN > 30 and gone == shownN, tag .. ": the tile steps aside for a one-line line too, all the while it shows", fmt("aside %d of %d frames", gone, shownN))
					else
						T.check(shownN > 30 and gone == 0, tag .. ": the tile stays for a one-line line with room over it", fmt("aside %d of %d frames", gone, shownN))
					end
					clear()
					T.check(tileUp(), tag .. ": and is back once the line has gone")
					if c[3] then
						local two = 0
						for i, t in ipairs(BURST) do
							KC.toClient("Notify", t, i == 1 and "token" or "good", 5)
							KC.advance(0.02)
						end
						local flips, was, t, log = 0, true, 0, {}
						local counted = nil
						for _ = 1, math.floor(25 / FRAME) do
							KC.advance(FRAME)
							t = t + FRAME
							local x = toasts()[1]
							if x and x.Lines == 2 and x.Of ~= counted then
								counted = x.Of
								two = two + 1
							end
							local now = tileUp()
							if now ~= was then
								flips = flips + 1
								log[#log + 1] = fmt("%s at %.2f s", now and "back" or "aside", t)
							end
							was = now
							if #toasts() == 0 and waiting() == 0 then
								break
							end
						end
						KC.advance(1)
						T.info(tag .. ": burst: " .. table.concat(log, ", ") .. fmt("; %d two-line line(s)", two))
						T.check(two >= 1, tag .. ": (setup) the burst mixes one-line and two-line lines", tostring(two))
						T.check(flips <= 2 and tileUp(), tag .. ": in a mixed burst the tile goes once and comes back once", table.concat(log, ", "))
					end
				end)
			end)
		end
		KC.flushErrors("hc_t33_tile")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_watch_tile (fix round 7; PLAN line 348 "on every frame the tile never steps aside for the line", owner decisions 22 / 35):
	-- a watched raid and duel with the tutorial on, Nimbus' lone tile beside the watch card, every slide and pop drawn in between
	-- (Mock.SnapTweens: hc_t33_home_watch reads the mock's held start, so it stayed green): the tile is out of sight on no frame,
	-- for one line and for a queue, and no line is drawn within 4 px of it. With a full wallet (three strips: the tile stands level
	-- with the line) and with Tokens only (one strip: over it). And the player's own won raid at 640x360: the level-ups' pop beside the
	-- quest strip does not fold it to the tile and back at each line
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_watch_tile = guarded("hc_t33_watch_tile", function()
		local LV = "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30"
		local function tileNow()
			local gui = pg():FindFirstChild("NimbusTutorial")
			local slide = gui and gui:FindFirstChild("Slide", true)
			local por, strip = slide and slide:FindFirstChild("Portrait", true), slide and slide:FindFirstChild("QuestStrip", true)
			if por and shown(por) and not (strip and shown(strip)) then
				return ink(por)
			end
			return nil
		end
		-- lines: { { s, text, kind, seconds } }; every frame until the last has gone -> what was seen
		local function watchRun(b, lines, tile)
			local r = { Gone = 0, Flips = 0, Near = 0, Slid = 0, Peak = 0, Rest = nil, Seen = {}, N = 0, Log = {} }
			local t, nextN, was = 0, 1, true
			for _ = 1, math.floor(30 / FRAME) do
				while lines[nextN] and lines[nextN][1] <= t + 1e-9 do
					KC.toClient("Notify", lines[nextN][2], lines[nextN][3], lines[nextN][4])
					nextN = nextN + 1
				end
				b.Hold()
				KC.advance(FRAME)
				Mock.SnapTweens()
				t = t + FRAME
				local now = tileNow()
				if tile and not now then
					r.Gone = r.Gone + 1
				end
				if tile and (now ~= nil) ~= was then
					r.Flips = r.Flips + 1
					r.Log[#r.Log + 1] = fmt("%.2f %s", t, now and "back" or "gone")
				end
				was = now ~= nil
				for _, x in ipairs(toasts()) do
					if x.Card.BackgroundTransparency < 0.99 then
						if not r.Seen[x.Of] then
							r.Seen[x.Of] = true
							r.N = r.N + 1
						end
						local fx = x.Card:FindFirstChild("FxScale")
						if fx then
							r.Peak, r.Rest = math.max(r.Peak, fx.Scale), fx.Scale
							r.At = fx.Scale == 1 and x.Box or r.At
						end
						if x.Card.Position.X.Offset > 20 then
							r.Slid = r.Slid + 1
						end
						if tile and air(x.Ink, tile) < MIN_GAP - 0.05 then
							r.Near = r.Near + 1
							r.Worst = r.Worst or fmt("t %.2f %s", t, show(x.Ink))
						end
					end
				end
				if not lines[nextN] and t > 1 and #toasts() == 0 and waiting() == 0 then
					break
				end
			end
			KC.advance(1)
			return r
		end
		local RUNS = {
			{ "a level-up", { { 0, LV, "good", 5 } } },
			{ "a plain line", { { 0, "+25 Cloud Tokens", "token", 2 } } },
			{ "a queue of four", { { 0, LV, "good", 5 }, { 0.2, "+25 Cloud Tokens", "token", 2 }, { 0.5, "Mia won the event pet Storm Cub!", "good", 6 },
				{ 0.9, "Not enough Cloud Tokens", "bad", 3 } } },
		}
		local Config = shared("Config")
		local cashA, gemsA = Config.Attr.Cash or "Cash", Config.Attr.Gems or "Gems"
		for _, sz in ipairs({ { 640, 360, true }, { 640, 360 }, { 667, 375, true }, { 720, 360, true }, { 736, 414, true }, { 780, 360, true }, { 800, 360, true }, { 844, 390, true } }) do
			at(sz[1], sz[2], "t33 watch tile" .. (sz[3] and "" or ", Tokens only"), function(tag)
				local old = { lp:GetAttribute(cashA), lp:GetAttribute(gemsA) }
				if sz[3] then
					lp:SetAttribute(cashA, 48200)
					lp:SetAttribute(gemsA, 320)
				end
				withTutorial(14, function()
					for _, mode in ipairs({ "Raid", "Duel" }) do
						local b = fightOf(mode, true)
						KC.advance(0.5)
						local tile = b and tileNow()
						if T.check(tile ~= nil, tag .. " " .. mode .. ": (setup) Nimbus' lone tile stands beside the watch card") then
							for _, run in ipairs(RUNS) do
								local r = watchRun(b, run[2], tile)
								local t2 = tag .. " " .. mode .. " " .. run[1]
								T.info(fmt("%s: tile %s; %d line(s), the pop to %.3f, drawn right of its place on %d frame(s)", t2, show(tile), r.N, r.Peak, r.Slid))
								T.check(r.N == #run[2], t2 .. ": (setup) every line shows", tostring(r.N))
								T.check(r.Gone == 0 and r.Flips == 0, t2 .. ": the tile is out of sight on no frame", fmt("%d frames, %d changes: %s", r.Gone, r.Flips, table.concat(r.Log, ", ")))
								T.check(r.Near == 0, t2 .. ": no line is drawn within 4 px of the tile", fmt("%d frames, first %s", r.Near, tostring(r.Worst)))
								if run[2][1][2] == LV then
									-- (whole, 1.1, where the tile stands over the line's rows, not beside them)
									local beside = r.At ~= nil and r.At.Y - 8 < tile.B and r.At.B + 8 > tile.Y
									T.check(r.At ~= nil and r.Peak >= (beside and 1.02 or 1.09) and r.Rest == 1, t2 .. ": the level-up still pops" .. (beside and "" or ", whole (1.1)") .. ", and rests at 1",
										fmt("%.3f, %s", r.Peak, tostring(r.Rest)))
								end
								clear()
							end
						end
						if b then
							b.Stop()
						end
					end
				end)
				-- (the tutorial off: no tile, a plain line slides in and the pop is whole, as built)
				if sz[1] == 640 and sz[3] then
					withTutorial("off", function()
						local b = fightOf("Raid", true)
						KC.advance(0.5)
						local r = watchRun(b, RUNS[2][2], nil)
						T.check(r.Slid > 0, tag .. ": with no tile there a plain line still slides in", tostring(r.Slid))
						clear()
						r = watchRun(b, RUNS[1][2], nil)
						T.check(r.Peak >= 1.09, tag .. ": with no tile there the pop is whole (1.1)", fmt("%.3f", r.Peak))
						-- the pop's largest size by the room to the guide's box: never within 4 px of its ink (the strip's edge is 2 px outside it), whole
						-- where there is room for it, or where the line rests within 4 px of the tile and it steps aside anyway
						local nc = client("Controllers/NotifyController")
						local SLt = nc and nc.StripText and up(nc.StripText, "SL")
						clear()
						send("tok25", 8)
						for _ = 1, 20 do
							b.Hold()
							KC.advance(FRAME)
						end
						local x = toasts()[1]
						if T.check(SLt ~= nil and type(SLt.peak) == "function" and x ~= nil, tag .. ": (setup) the pop's size can be asked") then
							local guides, dy = SLt.guides, Mock.TopInset or 0
							local half = (x.Box.R - x.Box.X) / 2
							for _, c in ipairs({ { 6, 1, 1 }, { 7, 1, 1 }, { 8, 1, 1 }, { 12, 1.01, 1.06 }, { 40, 1.1, 1.1 }, { 5, 1.1, 1.1 }, { -30, 1.1, 1.1 } }) do
								for _, side in ipairs({ 1, -1 }) do
									local g = side == 1 and { X0 = x.Box.R + c[1], X1 = x.Box.R + c[1] + 45 } or { X0 = x.Box.X - c[1] - 45, X1 = x.Box.X - c[1] }
									g.Y0, g.Y1 = x.Box.Y - dy - 20, x.Box.Y - dy + 25
									SLt.guides = function()
										return { g }
									end
									local okP, peak = pcall(SLt.peak)
									-- (12 px: half the width grows by what is left of them past the two edges and the air)
									T.check(okP and peak >= c[2] and peak <= c[3] and (c[1] ~= 12 or half * (peak - 1) + 2 * peak + 4 <= 12 - 2 + 0.01),
										fmt("%s: the guide %d px %s of the line: the pop goes to %g..%g", tag, c[1], side == 1 and "right" or "left", c[2], c[3]), tostring(peak))
								end
							end
							SLt.guides = guides
						end
						b.Stop()
					end)
					withTutorial(14, function()
						local b = fightOf("Raid", false)
						local list = { "Event pet! Storm Cub joined your pets!", "Stormfang reached Lv 5! Power 101, Health 420, Speed 60", "Obsidian Phoenix reached Lv 5! Power 93, Health 511, Speed 255",
							"Magma Cub reached Lv 20: Ready to evolve! Power 180, Health 600, Speed 50", "Boss defeated! Gold tier: +420 tokens, +5 gems" }
						for _, t in ipairs(list) do
							KC.toClient("Notify", t, "good", t:find("^Event") and 6 or 5)
						end
						b.End({ Outcome = "Win", Won = true, Reason = "BossDown", Rewards = { Tokens = 420, Gems = 5, Xp = 180, Trophies = 0, LevelUps = 3, Tier = "Gold", Share = 0.34, Damage = 5120, EventPet = "storm_cub" } })
						local was, log, seen, n, t = nil, {}, {}, 0, 0
						for _ = 1, math.floor(20 / FRAME) do
							KC.advance(FRAME)
							Mock.SnapTweens()
							t = t + FRAME
							local gui = pg():FindFirstChild("NimbusTutorial")
							local strip, por = find(gui, "QuestStrip"), find(gui, "Portrait")
							local kind = strip and shown(strip) and "strip" or por and shown(por) and "tile" or "gone"
							if kind ~= was then
								log[#log + 1] = fmt("%.2f %s", t, kind)
								was = kind
							end
							for _, x in ipairs(toasts()) do
								n = n + (seen[x.Of] and 0 or 1)
								seen[x.Of] = true
							end
							if t > 3 and #toasts() == 0 and waiting() == 0 then
								break
							end
						end
						T.check(n >= 5, tag .. " own raid won: (setup) five lines show", tostring(n))
						-- (the guide comes back after the fight, folds once for the last line on its place, unfolds)
						T.check(#log <= 4, tag .. " own raid won: the guide does not go back and forth between strip and tile", table.concat(log, ", "))
						b.Stop()
					end)
				end
				lp:SetAttribute(cashA, old[1])
				lp:SetAttribute(gemsA, old[2])
			end)
		end
		KC.flushErrors("hc_t33_watch_tile")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_boosts (fix round 7): the paid boost chips under the coins ("x2 XP - 58m", "x2 Cash", BoostBadgeController). On the portal pad
	-- at 720, 780 and 800 x 360 the line lay on the XP chip though a place as wide was free 24 px lower. Where none is (after a fight at
	-- 640x360, the pad at 667x375: owner question) a running boost costs the line no word: the same place as without one
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_boosts = guarded("hc_t33_boosts", function()
		local Config = shared("Config")
		local cashA, gemsA = Config.Attr.Cash or "Cash", Config.Attr.Gems or "Gems"
		local op, xb = Config.Attr.OwnedPasses or "OwnedPasses", Config.Attr.XpBoostEnds or "XpBoostEnds"
		local TEXTS = { "You're in the Easy climb! Press Leave to step out.", "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30", "+25 Cloud Tokens" }
		local function chips()
			local g, out = pg():FindFirstChild("NimbusBoosts"), {}
			for _, n in ipairs({ "Chip_Xp", "Chip_Cash" }) do
				local c = g and g:FindFirstChild(n, true)
				if c and shown(c) then
					out[#out + 1] = c
				end
			end
			return out
		end
		-- the three lines one after another at rest -> { { Text, Box, On (the chips under it), Bad } }
		local function lines(w, h)
			local out = {}
			for i, t in ipairs(TEXTS) do
				KC.toClient("Notify", t, i == 3 and "token" or "good", 2)
				KC.advance(0.9)
				local x = toasts()[1]
				if x then
					local on = {}
					for _, c in ipairs(chips()) do
						if air(x.Ink, ink(c)) < MIN_GAP - 0.05 then
							on[#on + 1] = c.Name .. " " .. show(ink(c))
						end
					end
					out[i] = { Text = x.Text, Box = x.Box, On = on, Bad = padBad(x, w, h) }
				end
				clear()
			end
			return out
		end
		for _, c in ipairs({ { 720, 360, true }, { 780, 360, true }, { 800, 360, true }, { 667, 375, false }, { 640, 360, false } }) do
			for _, n in ipairs({ 1, 2 }) do
				for _, tut in ipairs(n == 2 and { "off", 14 } or { "off" }) do
					at(c[1], c[2], fmt("t33 boosts, a party of %d%s", n, tut == "off" and "" or ", the tutorial on"), function(tag)
						local old = { lp:GetAttribute(cashA), lp:GetAttribute(gemsA), lp:GetAttribute(op), lp:GetAttribute(xb) }
						withTutorial(tut, function()
							onPad({ n = n, leader = n == 2, wallet = true }, function()
								local plain = lines(c[1], c[2])
								lp:SetAttribute(op, "Cash2x")
								lp:SetAttribute(xb, workspace:GetServerTimeNow() + 58 * 60)
								KC.advance(1.6)
								T.check(#chips() == 2, tag .. ": (setup) both chips show", tostring(#chips()))
								local with = lines(c[1], c[2])
								for i = 1, #TEXTS do
									local a, b = plain[i], with[i]
									if T.check(a ~= nil and b ~= nil, tag .. " " .. i .. ": (setup) the line shows with and without a boost") then
										T.info(fmt("%s '%s' %s -> with boosts '%s' %s on [%s]", tag, a.Text, show(a.Box), b.Text, show(b.Box), table.concat(b.On, ", ")))
										T.check(a.Text == b.Text and near(a.Box.R - a.Box.X, b.Box.R - b.Box.X), tag .. " " .. i .. ": a running boost costs the line no word", a.Text .. " / " .. b.Text)
										T.check(#b.Bad <= #a.Bad, tag .. " " .. i .. ": whole, and on nothing else for it", table.concat(b.Bad, "; "))
										if c[3] then
											T.check(#b.On == 0, tag .. " " .. i .. ": the line keeps off the running boosts' chips", show(b.Box) .. " on " .. table.concat(b.On, ", "))
										end
									end
								end
							end)
						end)
						lp:SetAttribute(cashA, old[1])
						lp:SetAttribute(gemsA, old[2])
						lp:SetAttribute(op, old[3])
						lp:SetAttribute(xb, old[4])
					end)
				end
			end
		end
		-- after a won raid at 640x360 there is no other place without cutting words: the same line as without a boost
		at(640, 360, "t33 boosts, a raid won", function(tag)
			local old = { lp:GetAttribute(cashA), lp:GetAttribute(gemsA), lp:GetAttribute(op), lp:GetAttribute(xb) }
			lp:SetAttribute(cashA, 48200)
			lp:SetAttribute(gemsA, 320)
			withTutorial("off", function()
				local got = {}
				for i = 1, 2 do
					if i == 2 then
						lp:SetAttribute(op, "Cash2x")
						lp:SetAttribute(xb, workspace:GetServerTimeNow() + 58 * 60)
					end
					local b = fightOf("Raid", false)
					KC.toClient("Notify", "Boss defeated! Gold tier: +420 tokens, +5 gems", "good", 5)
					b.End({ Outcome = "Win", Won = true, Reason = "BossDown", Rewards = { Tokens = 420, Gems = 5, Xp = 180, Trophies = 0, LevelUps = 0, Tier = "Gold", Share = 0.34, Damage = 5120 } })
					KC.advance(2.5)
					local x = toasts()[1]
					got[i] = x and (x.Text .. " " .. show(x.Box)) or "none"
					b.Stop()
					clear()
				end
				T.check(got[1] == got[2] and got[1]:find("gems", 1, true) ~= nil, tag .. ": a running boost costs the line no word", got[1] .. " / " .. got[2])
			end)
			lp:SetAttribute(cashA, old[1])
			lp:SetAttribute(gemsA, old[2])
			lp:SetAttribute(op, old[3])
			lp:SetAttribute(xb, old[4])
		end)
		KC.flushErrors("hc_t33_boosts")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_t33_perf (fix round 4): while a line shows in a fight NotifyController does not search the battle HUD (about 900 parts) by name
	-- on every frame. (fix round 8, Fable audit 1) And the 0.6 s it is placed on every frame, after a window docks or the card a fight
	-- ends with comes: how many engine calls (methods and computed properties: AbsolutePosition, IsA, Name, Parent ...) it makes a frame
	------------------------------------------------------------------------------------------------------------------
	S.hc_t33_perf = guarded("hc_t33_perf", function()
		local STATE = up(Mock.IsDestroyed, "STATE")
		-- the engine calls the game's own code makes with NotifyController on its call stack over `frames` frames (the mock's own reads
		-- are left out) -> the ones NotifyController's own lines make in the middle frame (one placing: how many layout passes fall in the
		-- first frame depends on what ran before), all in the busiest frame, all a frame on average, the members called most, and how often
		-- it asks the menu column / the touch keys for their parts in the middle frame
		local function calls(frames, hold)
			-- 0: not NotifyController's, 1: made for it by another module, 2: by its own line
			local function counted()
				local game1, own = false, false
				for level = 3, 40 do
					local info = debug.getinfo(level, "S")
					if not info then
						return 0
					end
					local src = tostring(info.source)
					if not game1 and info.what ~= "C" and not src:find("robloxmock", 1, true) then
						if src:find("smoke_", 1, true) then
							return 0
						end
						game1, own = true, src:find("NotifyController", 1, true) ~= nil
					end
					if game1 and src:find("NotifyController", 1, true) then
						return own and 2 or 1
					end
				end
				return 0
			end
			local seen, undo, n, mine2, by, on = {}, {}, 0, 0, {}, true
			local asked = { MenuColumn = {}, MobileControls = {} } -- [frame] = times
			local frame = 1
			local all = pg():GetDescendants()
			for _, o in ipairs({ pg(), lp, workspace, workspace.CurrentCamera, UIS, game:GetService("GuiService"), game:GetService("Players") }) do
				all[#all + 1] = o
			end
			for _, o in ipairs(all) do
				local c = o and o[STATE] and o[STATE].class
				if c and not seen[c] then
					seen[c] = true
					for _, tname in ipairs({ "methods", "getters" }) do
						local tbl, keys = c[tname], {}
						for k, f in pairs(tbl) do
							keys[#keys + 1] = type(f) == "function" and k or nil
						end
						for _, k in ipairs(keys) do
							local f = tbl[k]
							undo[#undo + 1] = { tbl, k, f }
							tbl[k] = function(...)
								local whose = on and counted() or 0
								if whose == 2 and (k == "GetChildren" or k == "GetDescendants") then
									local at2 = asked[(...).Name]
									if at2 then
										at2[frame] = (at2[frame] or 0) + 1
									end
								end
								if whose > 0 then
									n = n + 1
									mine2 = mine2 + (whose == 2 and 1 or 0)
									by[k] = (by[k] or 0) + 1
								end
								return f(...)
							end
						end
					end
				end
			end
			local each, own = {}, {}
			for i = 1, frames do
				local n0, m0 = n, mine2
				frame = i
				if hold then
					hold()
				end
				KC.advance(FRAME)
				each[i], own[i] = n - n0, mine2 - m0
			end
			table.sort(each)
			table.sort(own)
			for _, t in pairs(asked) do
				for i = 1, frames do
					t[i] = t[i] or 0
				end
				table.sort(t)
			end
			on = false
			for _, u in ipairs(undo) do
				u[1][u[2]] = u[3]
			end
			local list = {}
			for k, v in pairs(by) do
				list[#list + 1] = { k, v }
			end
			table.sort(list, function(x, y)
				return x[2] > y[2]
			end)
			for i = 1, #list do
				list[i] = i <= 5 and fmt("%s %.0f", tostring(list[i][1]), list[i][2] / frames) or nil
			end
			return own[math.ceil(frames / 2)], each[frames], n / frames, table.concat(list, ", "), asked.MenuColumn[math.ceil(frames / 2)], asked.MobileControls[math.ceil(frames / 2)]
		end
		local LIMIT = { Dock = 1300, End = 850 }
		for _, c in ipairs({ { 640, 360, "feed" }, { 667, 375, "feed" }, { 780, 360, "garden" }, { 800, 360, "feed" }, { 844, 390, "feed" }, { 844, 390, "index" } }) do
			at(c[1], c[2], "t33 perf dock " .. c[3], function(tag)
				withTutorial("off", function()
					send("tok25", 20)
					for _ = 1, 45 do
						KC.advance(FRAME)
					end
					WINDOWS[c[3]]()
					local mid, worst, mean, by, menu, keys = calls(18)
					local what = fmt("%d of its own in the middle frame; all: %d in the busiest, %.0f on average (%s)", mid, worst, mean, by)
					T.info(fmt("%s: engine calls a frame in the 0.6 s after the window docks: %s", tag, what))
					T.check(#toasts() == 1 and #openDocks() >= 1 and mean > 0, tag .. ": (setup) one line beside a docked window, the calls are counted",
						fmt("%d lines, %d windows, %.0f calls", #toasts(), #openDocks(), mean))
					-- (held-calls 6581b76b, on average / in the busiest: 1351 to 1446 / 21425 to 22245 on the 360 and 375 px tall phones, 204 to 415 /
					-- 3663 to 5594 at 844x390)
					T.check(mid <= LIMIT.Dock and worst <= 16000, tag .. ": placing the line beside a window that docks takes at most " .. LIMIT.Dock .. " engine calls of its own a frame, 16000 in all in the busiest", what)
					T.check(menu == 1 and keys <= 2, tag .. ": each placing reads the menu tiles once and the touch keys twice (their floor, their boxes)", fmt("%d and %d times in the middle frame", menu, keys))
					KC.advance(0.2)
					mid, worst, mean, by = calls(30)
					T.check(#toasts() == 1 and mid <= 60 and mean <= 300, tag .. ": then the line is left alone but for the half-second follow (at most 60 of its own a frame, 300 in all on average)",
						fmt("%d of its own in the middle frame; all: %d in the busiest, %.0f on average (%s)", mid, worst, mean, by))
				end)
			end)
		end
		for _, sz in ipairs({ { 640, 360 }, { 780, 360 }, { 844, 390 } }) do
			at(sz[1], sz[2], "t33 perf raid end", function(tag)
				withTutorial("off", function()
					local b = fightOf("Raid", false)
					if not T.check(b ~= nil, tag .. ": (setup) the raid runs") then
						return
					end
					send("tok25", 20)
					for _ = 1, 45 do
						b.Hold()
						KC.advance(FRAME)
					end
					b.End({ Outcome = "Win", Won = true, Reason = "BossDown", Rewards = { Tokens = 420, Gems = 5, Xp = 180, Trophies = 0, LevelUps = 2, Tier = "Gold", Share = 0.34, Damage = 5120 } })
					local mid, worst, mean, by, menu, keys = calls(18)
					local what = fmt("%d of its own in the middle frame; all: %d in the busiest, %.0f on average (%s)", mid, worst, mean, by)
					T.info(fmt("%s: engine calls a frame in the 0.6 s after the raid's end: %s", tag, what))
					T.check(#toasts() == 1 and mean > 0, tag .. ": (setup) one line shows, the calls are counted", tostring(#toasts()))
					T.check(mid <= LIMIT.End and worst <= 5000, tag .. ": placing the line beside the card a raid ends with takes at most " .. LIMIT.End .. " engine calls of its own a frame, 5000 in all in the busiest", what)
					b.Stop()
				end)
			end)
		end
		local function mine()
			for level = 3, 9 do
				local info = debug.getinfo(level, "S")
				if not info then
					return false
				end
				if tostring(info.source):find("NotifyController", 1, true) then
					return true
				end
			end
			return false
		end
		-- what is read once for a placing is never older than that placing, also for one that starts inside another (the tutorial's guide
		-- places the column again as its ColumnSeq moves)
		at(640, 360, "t33 perf fresh", function(tag)
			withTutorial("off", function()
				WINDOWS.feed()
				KC.advance(1.5)
				local x = one("tok25", 9)[1]
				T.check(x ~= nil and x.Home == "dock", tag .. ": (setup) the line under the menu tiles", x and describe(x) or "none")
				local column = find(pg():FindFirstChild("NimbusMenu"), "MenuColumn")
				local home, armed = nil, true
				local conn = pg():FindFirstChild("NimbusNotify"):GetAttributeChangedSignal("ColumnSeq"):Connect(function()
					if armed then
						armed = false
						column.Visible = false
						NC().PlaceColumn()
						local now = toasts()[1]
						home = now and now.Home or "none"
					end
				end)
				NC().PlaceColumn()
				conn:Disconnect()
				column.Visible = true
				T.check(home == "slot", tag .. ": the menu tiles gone in the middle of a placing: the placing inside it sees that", tostring(home))
				NC().PlaceColumn()
				x = toasts()[1]
				T.check(x ~= nil and x.Home == "dock", tag .. ": the tiles back: the next placing sees that", x and describe(x) or "none")
			end)
		end)
		for _, c in ipairs({ { "Raid", false }, { "Raid", true } }) do
			at(640, 360, "t33 perf " .. (c[2] and "watch" or "fight"), function(tag)
				withTutorial("off", function()
					local b = fightOf(c[1], c[2])
					local gui = pg():FindFirstChild("NimbusBattle")
					local cls = gui and STATE and gui[STATE] and gui[STATE].class
					if not T.check(b ~= nil and cls ~= nil and type(cls.methods.FindFirstChild) == "function", tag .. ": (setup) the fight and the mock's instance methods") then
						return
					end
					send("tok25", 8)
					for _ = 1, 45 do
						b.Hold()
						KC.advance(FRAME)
					end
					local ff, n, names, on = cls.methods.FindFirstChild, 0, {}, true
					cls.methods.FindFirstChild = function(self, name, rec)
						if on and rec and mine() then
							n = n + 1
							names[#names + 1] = self.Name .. "/" .. tostring(name)
						end
						return ff(self, name, rec)
					end
					KC.advance(FRAME) -- (warm: whatever is found once)
					n, names = 0, {}
					for _ = 1, 30 do
						KC.advance(FRAME)
					end
					on = false
					cls.methods.FindFirstChild = ff
					T.check(#toasts() == 1 and #pg():FindFirstChild("NimbusBattle"):GetDescendants() > 200, tag .. ": (setup) a line shows over a built battle HUD")
					T.check(n <= 3, tag .. ": at most 3 recursive searches in 30 frames (it was one a frame)", fmt("%d: %s", n, table.concat(names, ", "):sub(1, 200)))
					b.Stop()
				end)
			end)
		end
		KC.flushErrors("hc_t33_perf")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
