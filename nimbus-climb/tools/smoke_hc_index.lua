-- smoke_hc_index.lua: the held-calls lane `hc-index` (IDX; micro after wave 1b, .superpowers/held-calls/PLAN.md section 5b:
-- the owner's pick C, the Pet Index's rarity tabs as a rail down the window's left side on landscape screens).
-- Both worlds: the records' control runs in the server world (pure), the phone checks in the phone world (`mobile`), the PC
-- check in the client world (`client`); registered on its own hc(...) line in tools/smoke.py.
--   hc_idx_record_safe   (pure) record mode never writes a record: no scratch record is left in the folder; with the
--                        variable answered "1" the one writing helper writes <name>.txt.new and the four records stay
--                        byte for byte; without it nothing is written; the file holds exactly one writing open, the helper's
--   hc_idx_rail          (phone sizes) the eight tabs stand in order down the rail, 144 design px wide, 44 px tall or more,
--                        none cut at the side or under the bar, names whole at 18 or more; the tabs overflow and the bar is
--                        the kit's; no page dots; each group opened shows its tab gold and whole, and (design read) unless
--                        the rail is then at its end the view starts on a whole tab and the foot shows the cue; Fusions
--                        whole at the canvas's end; the canvas's X 0; the chip 24 / 19 and the tick 24 on every cue height;
--                        the pets' well takes the strip's height (the table of 5b.2), two tiles a row or more, whole; every
--                        found pet's name whole at 14 px or more (568x320, all seven groups); nothing of the window off its
--                        dock
--   hc_idx_no_snap       (844x390, 640x360) the rail put between two tabs stays there after 0.3, 0.8 and 2 s, a
--                        ProfileSync, a claim's answer, the Fusions list rebuilding, a tap on a whole tab; a tap on the cut
--                        tab at the foot brings it whole by whole tabs and no further (design read: the next tab cut as at
--                        the top); a same-layout relayout (Open() on the open window, the gui 1 px wider) keeps it there,
--                        and clamps it to its end from 40 px past it (fix round); with no fused pet, neither an Open on the
--                        open Fusions tab nor the ProfileSync of the first fused pet moves it (design read).
--                        Positive control: the portrait strip still snaps
--   hc_idx_head          (phone sizes) Elements beside the X: a child of the panel's root, 44 px or more, 8 px clear of
--                        the X, its top and foot within 1 px of the X's; the word at 812 px wide and up, the icon alone
--                        below; the icon opens the chart and Esc comes back; the title whole with 4 px to spare, 8 px clear
--                        of Elements, its count from 640x360 up, "Pet Index" at 568x320; by measure (1.3 x drops the count);
--                        the count measured at its widest (design read: a "2" made wider)
--   hc_idx_claim_row     (phone sizes, seven groups and Fusions; six states: nothing to claim, a reward waiting, claimed,
--                        Prestige 1 with no machine, a Fusion Machine at home ("Fuse pets"), a claim waiting for its answer
--                        ("...")) the amount's ink 6 px clear of Claim; Claim 44 x 88 px or more, its word whole at 14 px or
--                        more in every state; 112 wide at 568x320, 150 from 640x360; the Fusions line whole or hidden, and
--                        with no fused pet whole in the row or the empty card wherever either holds it (always with no
--                        machine), kept by a same-layout relayout (design read); the one green is Claim. Same as base: the
--                        send. (Fable gate 1 round 1) the rail's floor on touch landscape windows (800x600, 853x533,
--                        900x600, 960x540, 1024x768, 480x320, 1180x820, 1366x1024): the rail does not stand, or its centre
--                        holds its rows in five states (rowsHold: the title left of its meter, the amount and caption 6 px
--                        clear of Claim, the lines whole in the row, every text 14 px or more, none outside the window); it
--                        stands at 1366x1024
--   hc_idx_marker        (568x320, 640x360, 844x390) the off-screen reward marker: up / down / both / none, on the gold
--                        block with the token and the arrow, clear of the bar, gone once claimed; the two icons' drawn
--                        cells inside the block's face above its lip, a cell or more apart (fix round); it takes no input;
--                        never on the portrait strip, never at 1280x720
--   hc_idx_more_below    (phone sizes; 844 wide from 320 to 453 tall) the cue: exactly one tab crosses the rail's foot,
--                        12 px or more of it shown and hidden, its name in view down to its baseline (design read);
--                        all tabs one height, the smallest from the base up by
--                        K.RAIL_TAB_GROW that meets it; the gap K.RAIL_TAB_GAP, never under the drawn edge; the bar draws
--   hc_idx_portrait_same (390x844, 360x640) same as base: the portrait window's tree equals the base record
--   hc_idx_turn          844x390 -> 390x844 -> 844x390 with the window open: the portrait tree is the record's, the second
--                        landscape tree the first's; scrolled to the ends before each turn: the canvas reset, the open
--                        tab whole
--   hc_idx_pc            (client world) 1280x720: the rail with all eight tabs whole and nothing to scroll, the 1080p tab's
--                        sizes, Elements' word on the band, the title "Pet Index" and the footer's count, the header, the
--                        reward line and the detail card whole, three tiles a row; 995x453: the rail overflows with its
--                        thumb, hc_c11_short_dock's three Index rules; 1920x1080 same as base (the record). (Fable gate 1
--                        round 1) the rail's floor: a width sweep at 600 px tall (800 to 1366, through 800x600 and 900x600):
--                        the rail does not stand, or its centre holds its rows (rowsHold); it stands at 1280x600 and
--                        1366x600, and once it stands at a width it stands at every wider one
-- (hc-indexrail, PLAN_pitch4 Task 2: owner decisions 26 C and 38) the rail on small tablets and PC windows with the reward
-- row's short words: hc_idx_rail (1024x768, 1080x810, 1133x744 touch, and 1133x744 with Roblox's Body measure: the rail, its
-- rows, Elements' word; every pet's card at 1024x768 with its tags and name whole, the card's share kept; 1180x820 same as
-- today), hc_idx_claim_row (the short words exactly, whole by real widths and 4% wider, Claim 120 x 44.8 px), hc_idx_pc
-- (1100x700 and 1200x700 the rail, 1000x700 the strip, 1280x720 same as today, and again after a phone opened the Index
-- first: fix round 1, the X's history no longer moves Elements or the title), hc_idx_turn (1180x820 -> 1024x768 -> back
-- with the window open: the fresh-open trees). Fix round 1 after the Fable gate: hc_idx_rail's meter line (1080x810 and
-- 1024x768, FredokaOne's real widths: every group's boxes 8 screen px or more with their edge) and fused pets on the card
-- line (a Rainbow copy, a Golden hybrid); hc_idx_pc's short-words line (PC 1040..1100x700, Body 10% narrower: the rail on
-- its short words always with its line, never the caption), the X's own size after a phone (and K.CLOSE = CloudUI's
-- SIGN_CLOSE) and five PC resizes with the window open; hc_idx_turn's two iPad turns (resizedLikeFresh: the fresh-open
-- trees, every FitBlocks block's split folded)
-- The base records (PLAN 5b.5): tools/fixtures/hc_index_base/{portrait_390x844, portrait_360x640, pc_1920x1080, claim_send}.txt,
-- taken on the lane's cut by record mode (NC_HC_INDEX_RECORD=1 for one command): each "same as base" check then writes the
-- scratch file <name>.txt.new and FAILS; the builder moves the scratch onto the record by hand. No check ever writes a record.
-- The comparison folds the history two kit parts carry in the mock (the footer's FitBlocks split, the X's grown box: see
-- folded()), and each pin shows it can fail, on a rectangle and on a folded part's name.
-- Every check's first line is its setup ("the rail stands"; the portrait and 1920x1080 pins: it does not), so none passes on
-- a strip. Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input and the measures are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

----------------------------------------------------------------------------------------------------------------------
-- the base records (both worlds)
----------------------------------------------------------------------------------------------------------------------
local RECORD_DIR = "tools/fixtures/hc_index_base/"
local RECORD_VAR = "NC_HC_INDEX_RECORD"
-- (hc-indexrail) the built rail at 1180x820 and 1280x720 in the pitch's three states: same as today (PLAN_pitch4 Task 2)
local RECORD_NAMES = { "portrait_390x844", "portrait_360x640", "pc_1920x1080", "claim_send", "rail_1180x820", "rail_1280x720", "cards_pc", "header_pc" } -- (hc-small: cards_pc, header_pc)
local SELF_PATH = "tools/smoke_hc_index.lua"

local function recordMode()
	return type(os) == "table" and type(os.getenv) == "function" and os.getenv(RECORD_VAR) == "1"
end

-- a text file's bytes, or nil (read only)
local function readBytes(path)
	local fh = io.open(path, "rb")
	if not fh then
		return nil
	end
	local text = fh:read("*a") or ""
	fh:close()
	return text
end

-- a text file as lines (CRLF read as LF), or nil
local function readLines(path)
	local text = readBytes(path)
	if not text then
		return nil
	end
	text = text:gsub("\r\n", "\n")
	if text ~= "" and text:sub(-1) ~= "\n" then
		text = text .. "\n"
	end
	local out = {}
	for line in text:gmatch("([^\n]*)\n") do
		out[#out + 1] = line
	end
	return out
end

-- THE writing helper (the file's one writing open, hc_idx_record_safe (e)): record mode writes the scratch file
-- <name>.txt.new beside the record and never the record itself (PLAN 5b.5, 15.7); binary, so its lines end in LF on
-- every system (the comparison reads CRLF as LF). -> ok, path or why not
local function writeScratch(name, lines)
	if not recordMode() then
		return false, "record mode is off"
	end
	local path = RECORD_DIR .. name .. ".txt.new"
	local fh = io.open(path, "wb")
	if not fh then
		return false, "could not write " .. path
	end
	fh:write(table.concat(lines, "\n") .. "\n")
	fh:close()
	return true, path
end

-- (found in task 1, PLAN 5b.5; narrowed in the fix round, the Opus pre-read's finding 6) two kit parts carry the run's
-- history in the mock; the pins read all of them but that history:
-- * the footer's progress bar is a SignKit.FitBlocks row: the kit lays its blocks' whole-px split when the block count
--   changes and on the row's own AbsoluteSize signal, and the mock signals no size but the ScreenGuis' (Mock.SetViewport).
--   So the split keeps the run's history: the base itself gives 0.1 px other blocks at 1920x1080 after two kit-b scenarios
--   (evidence hc-index/probe_base_pc_order.log), and a turn lays the row's blocks, their faces and lips other widths,
--   heights and places than a fresh window does. The row's own line is read as it is; every line of a block and its parts
--   by its name path, class and text, never by its rectangle.
-- * the window's X: NeonKit.CloseBlock grows it about its centre to CloseMin screen px under the smallest window scale it
--   has seen and never shrinks it (the kit's rule), so its box is the run's history too (the base at 1920x1080: 51.8 px
--   after a run at 0.85, 55.0 after one at 0.8, the same centre). The X is read by its centre to the whole px, its class,
--   text and text size; a part drawn at its size (its lip, its shine) by name path, class, height and text; its mark and
--   the mark's cells (centred on it: the same in both) as they are.
-- Every other line is read as it is
local FOLD = "/Footer/Bar/Block%d"
local CLOSE = "/IndexPanel/Close"
local RECT = "^(.-) (%-?%d+%.%d),(%-?%d+%.%d) (%d+%.%d)x(%d+%.%d)(.*)$"
local function folded(lines)
	local out = {}
	for _, line in ipairs(lines) do
		local a, x, y, w, h, b = line:match(RECT)
		if not a then
			out[#out + 1] = line
		elseif line:find(FOLD) then
			out[#out + 1] = a .. " (the FitBlocks row's split)" .. b
		elseif line:find(CLOSE .. "/CloseMark", 1, true) then
			out[#out + 1] = line
		elseif line:find(CLOSE .. "/", 1, true) then
			out[#out + 1] = fmt("%s (at the X's size) h %s%s", a, h, b)
		elseif line:find(CLOSE .. " ", 1, true) then
			out[#out + 1] = fmt("%s (its centre %.0f,%.0f)%s", a, tonumber(x) + tonumber(w) / 2, tonumber(y) + tonumber(h) / 2, b)
		else
			out[#out + 1] = line
		end
	end
	return out
end

-- two line lists: equal? and the first differences (the footer's blocks folded on both sides)
local function sameLines(want, got)
	want, got = folded(want), folded(got)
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

-- a copy of a record with one thing changed (a rectangle's x, or the send's id): the pin must call it different
local function planted(want)
	local copy = {}
	for i, line in ipairs(want) do
		copy[i] = line
	end
	for i = #copy, 1, -1 do
		local a, x, b = copy[i]:match("^(.- )(%-?%d+%.%d)(,%-?%d+%.%d %d+%.%dx%d+%.%d.*)$")
		if a and not copy[i]:find(FOLD) and not copy[i]:find(CLOSE, 1, true) then -- (a line the comparison reads as it is)
			copy[i] = a .. fmt("%.1f", tonumber(x) + 3) .. b
			return copy
		end
	end
	if #copy > 0 then
		copy[#copy] = copy[#copy] .. "X"
	else
		copy[1] = "planted"
	end
	return copy
end

-- (fix round, the Opus pre-read's finding 6) a copy of a record with the first line that matches `pat` renamed (an "X" after
-- its name path): -> the copy, that line (nil where none matches)
local function plantedName(want, pat, plain)
	local copy, hit = {}, nil
	for i, line in ipairs(want) do
		copy[i] = line
		if not hit and line:find(pat, 1, plain) then
			copy[i] = (line:gsub("^(%S+)", "%1X", 1))
			hit = line
		end
	end
	return copy, hit
end

-- a "same as base" pin: in record mode the scratch file and a failure; else the record compared (and shown to be able to
-- fail with a planted copy)
local function asBase(tag, name, lines)
	if recordMode() then
		local ok, how = writeScratch(name, lines)
		T.check(false, tag .. ": " .. (ok and ("recorded to " .. how .. ", not compared") or how), fmt("%d lines", #lines))
		return
	end
	local want = readLines(RECORD_DIR .. name .. ".txt")
	if not T.check(want ~= nil and #want > 0, tag .. ": (same as base) the base record " .. name .. ".txt exists", "no record: it is taken in task 0 or a retake, never by a check") then
		return
	end
	local ok, how = sameLines(want, lines)
	T.check(ok, tag .. ": same as base: equals the base record " .. name .. ".txt", how)
	local okP = sameLines(planted(want), want)
	T.check(not okP, tag .. ": (the pin can fail) a copy of the record with one rectangle or id changed reads as different")
	-- (fix round, the Opus pre-read's finding 6) the folded parts are still read: their names, classes and texts
	for _, which in ipairs({ { FOLD .. "/", false, "a footer block's part" }, { CLOSE .. "/", true, "one of the X's parts" } }) do
		local copy, hit = plantedName(want, which[1], which[2])
		if hit then
			local okN = sameLines(copy, want)
			T.check(not okN, tag .. ": (the pin can fail) a copy of the record with " .. which[3] .. " renamed reads as different", hit)
		end
	end
end

----------------------------------------------------------------------------------------------------------------------
-- server world: the records' control
----------------------------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}

	-- (PLAN 5b.5, 15.7) record mode writes scratch files only; a record is only ever a whole scratch file moved by hand
	S.hc_idx_record_safe = guarded("hc_idx_record_safe", function()
		-- (a) no scratch record lies in the folder (a real one is left alone: nothing more is written)
		local left = {}
		for _, name in ipairs(RECORD_NAMES) do
			if readBytes(RECORD_DIR .. name .. ".txt.new") then
				left[#left + 1] = name .. ".txt.new"
			end
		end
		if not T.check(#left == 0, "idx record safe: no scratch record lies in tools/fixtures/hc_index_base (a scratch record was left: move it in task 0 or a retake, or delete it)",
			table.concat(left, ", ")) then
			return
		end
		-- (b) record mode on: the helper writes the scratch files and the records stay byte for byte
		local before = {}
		for _, name in ipairs(RECORD_NAMES) do
			before[name] = readBytes(RECORD_DIR .. name .. ".txt")
		end
		local getenv = os.getenv
		local plantedText = { "hc_idx_record_safe planted line 1", "hc_idx_record_safe planted line 2" }
		local wrote = {}
		local okRun, err = pcall(function()
			os.getenv = function(var)
				if var == RECORD_VAR then
					return "1"
				end
				return getenv(var)
			end
			for _, name in ipairs(RECORD_NAMES) do
				local ok, how = writeScratch(name, plantedText)
				wrote[name] = { ok = ok, how = how }
			end
		end)
		os.getenv = getenv
		T.check(okRun, "idx record safe: record mode ran", tostring(err))
		local moved = {}
		for _, name in ipairs(RECORD_NAMES) do
			local now = readBytes(RECORD_DIR .. name .. ".txt")
			if now ~= before[name] then
				moved[#moved + 1] = name .. ".txt"
			end
		end
		T.check(#moved == 0, fmt("idx record safe: (b) with record mode on, the %d records are byte for byte what they were", #RECORD_NAMES), table.concat(moved, ", "))
		-- the byte comparison can say "different": the planted text against a record
		local some = before[RECORD_NAMES[1]]
		T.check(some == nil or some ~= table.concat(plantedText, "\n") .. "\n", "idx record safe: (b) the byte comparison tells the planted text from a record")
		-- (c) the write did happen, somewhere else: each scratch file holds the planted text; then they go again
		local missing = {}
		for _, name in ipairs(RECORD_NAMES) do
			local got = readBytes(RECORD_DIR .. name .. ".txt.new")
			if got ~= table.concat(plantedText, "\n") .. "\n" then
				missing[#missing + 1] = name .. ".txt.new (" .. tostring(wrote[name] and wrote[name].how) .. ")"
			end
			os.remove(RECORD_DIR .. name .. ".txt.new")
		end
		T.check(#missing == 0, "idx record safe: (c) record mode wrote each <name>.txt.new with the planted text (and they are removed again)", table.concat(missing, "; "))
		-- (d) record mode off: the same call writes no file
		local okOff, howOff = writeScratch(RECORD_NAMES[1], plantedText)
		local stray = readBytes(RECORD_DIR .. RECORD_NAMES[1] .. ".txt.new")
		if stray then
			os.remove(RECORD_DIR .. RECORD_NAMES[1] .. ".txt.new")
		end
		T.check(okOff == false and stray == nil, "idx record safe: (d) without the variable the helper writes nothing", tostring(howOff))
		-- (e) the file's own text: exactly one writing open, and it is the helper's
		local src = readLines(SELF_PATH)
		if T.check(src ~= nil, "idx record safe: (e) the smoke file reads (" .. SELF_PATH .. ")") then
			local writes, where = {}, {}
			local helperFrom, helperTo = nil, nil
			for i, line in ipairs(src) do
				if line:match("^local function writeScratch%(") then
					helperFrom = i
				elseif helperFrom and not helperTo and line:match("^end%s*$") then
					helperTo = i
				end
				local code = line:gsub("%-%-.*$", "")
				for args in code:gmatch("io%.open%s*(%b())") do
					local mode = args:match("^%([^,]*,%s*\"([^\"]*)\"")
					if not (mode == "r" or mode == "rb") then
						writes[#writes + 1] = i
						where[#where + 1] = fmt("line %d: %s", i, line:gsub("^%s+", ""))
					end
				end
			end
			T.check(#writes == 1 and helperFrom ~= nil and helperTo ~= nil and writes[1] > helperFrom and writes[1] < helperTo,
				"idx record safe: (e) the smoke file holds exactly one io.open that is not a read, inside writeScratch",
				table.concat(where, "; ") .. fmt(" | helper %s..%s", tostring(helperFrom), tostring(helperTo)))
		end
	end)

	return S
end

----------------------------------------------------------------------------------------------------------------------
-- client worlds: the window
----------------------------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local lp = game:GetService("Players").LocalPlayer

	local PHONES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 740, 360 }, { 812, 375 }, { 844, 390 }, { 896, 414 }, { 932, 430 } }
	local WORD_AT = { [812] = true, [844] = true, [896] = true, [932] = true } -- the screens whose Elements block has its word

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
	local function IC()
		return client("Controllers/IndexController")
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
	local function inside(a, b, slack)
		slack = slack or 0.5
		return a.X >= b.X - slack and a.R <= b.R + slack and a.Y >= b.Y - slack and a.B <= b.B + slack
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
	-- (hc-indexrail) gameFaces: a label in a face role (Body, Label: Nunito ExtraBold) reads Enum.Font.Unknown, which
	-- SmokeCommon.RealWidth measures as Gotham (Montserrat Black widths, far wider than the game's measure). Inside atGame
	-- (the lines this lane adds) such a text measures as Roblox measures it, Theme.Measure's way: TextService's Builder Sans
	-- Bold and the role's spare (Theme.MeasureSpare.Body). The older lines keep the Gotham stand-in
	local gameFaces = false
	-- (fix round 1 after the Fable gate, minor 3) a face role's text times faceFactor under atGame: 1 but where a line
	-- measures the window's rules with a narrower Body (the offline renderer's Nunito reads about 2% narrower than Roblox)
	local faceFactor = 1
	local function realW(text, size, font)
		if gameFaces and font == Enum.Font.Unknown then
			local spare = (shared("Theme").MeasureSpare or {}).Body or 1.06
			return (SmokeCommon.RealWidth(tostring(text or ""), tonumber(size) or 14, Enum.Font.BuilderSansBold) or 0) * spare * faceFactor
		end
		return SmokeCommon.RealWidth(tostring(text or ""), tonumber(size) or 14, font) or 0
	end
	-- Theme.Measure at real widths for one-line texts (smoke_hc_hud.lua's measureReal): returns the function that puts it back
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
	-- a one-line label's ink at its real width (screen px): its box's height, the text placed by its padding and alignment;
	-- with its lead icon when it has one
	local function inkBox(label)
		local k = scaleOf(label)
		local r = rect(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local l = r.X + (pad and pad.PaddingLeft.Offset * k or 0)
		local rr = r.R - (pad and pad.PaddingRight.Offset * k or 0)
		local w = realW(label.Text, label.TextSize * k, label.Font)
		local x
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			x = l
		elseif label.TextXAlignment == Enum.TextXAlignment.Right then
			x = rr - w
		else
			x = (l + rr) / 2 - w / 2
		end
		local out = { X = x, Y = r.Y, R = x + w, B = r.B }
		local lead = label:FindFirstChild("LeadIcon")
		if lead and shown(lead) then
			local lr = rect(lead)
			out.X = math.min(out.X, lr.X)
			out.R = math.max(out.R, lr.R)
		end
		return out
	end
	-- a wrapped label's lines at real widths (greedy word wrap in its padded box): lines, widest word, fits
	local function wrapped(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local room = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local size = label.TextSize * k
		local lines, line, widest = 1, "", 0
		for word in tostring(label.Text):gmatch("%S+") do
			widest = math.max(widest, realW(word, size, label.Font))
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and realW(try, size, label.Font) > room + 0.01 then
				lines, line = lines + 1, word
			else
				line = try
			end
		end
		return lines, widest, room
	end
	local function press(key)
		Mock.FireSignal(UIS, "InputBegan", Mock.NewInput(key, "Keyboard", "Begin"), false)
	end

	-- a profile like dump_gui.lua's snapshot (two owned pets of every rarity but Secret), plus the given groups' pets all
	-- found (complete), claimed groups, every pet found (all), fused copies (Tiers), a home (home)
	local function profile(opts)
		opts = opts or {}
		local PC = shared("PetCatalog")
		local pets, disc, per, owned = {}, {}, {}, {}
		for _, def in ipairs(PC.Pets) do
			local r = tostring(def.Rarity)
			if r ~= "Secret" and (per[r] or 0) < 2 then
				per[r] = (per[r] or 0) + 1
				pets[def.Id] = (#owned % 3) + 1
				disc[def.Id] = true
				owned[#owned + 1] = def.Id
			end
		end
		for _, g in ipairs(PC.IndexGroups()) do
			if opts.all or (opts.complete and opts.complete[g.Id]) or (opts.claimed and opts.claimed[g.Id]) then
				for _, def in ipairs(g.Pets) do
					disc[def.Id] = true
				end
			end
		end
		local snap = {
			Tokens = 1250, Pets = pets, Equipped = { owned[1], owned[2] },
			Stats = { Matches = 12, Wins = 7, TokensEarned = 900, Spins = 5, BestTimes = { Easy = 123.4 } },
			SpotIndex = 3, Perks = { MaxHealth = 0.12, TokenBonus = 0.25, StaminaRegen = 0, CheckpointHeal = 0.02 },
			Discovered = disc, IndexClaimed = opts.claimed or {}, Tutorial = { Step = 9, Done = true, Gifted = true },
		}
		if opts.tiers then
			snap.Tiers = opts.tiers
		end
		if opts.hybrids then
			snap.Hybrids = opts.hybrids -- (fix round 1 after the Fable gate) mixed pets, dump_gui's pets:names records
		end
		if opts.home then
			snap.Home = opts.home -- (fix round) a home with stations: the Fusions tab's "Fuse pets"
		end
		return snap
	end
	local function feed(opts)
		lp:SetAttribute("CloudTokens", 1250)
		KC.toClient("ProfileSync", profile(opts))
		KC.advance(0.5)
	end
	-- the render's fixture (dump_gui menu:Index:<Tab>:rewards): Common's reward waits, Uncommon is claimed
	local REWARDS = { complete = { Common = true }, claimed = { Uncommon = true } }

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		KC.advance(0.4)
	end
	-- runs fn(tag) at a screen size and input in the lobby, every window closed, real text widths (Theme.Measure and the
	-- Index's own MEASURE hook, as the renderer gives them)
	local function at(w, h, touch, label, fn)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local restore = measureReal()
		local ic = IC()
		local oldMeasure = ic and ic.Metrics and ic.Metrics.MEASURE
		if ic and type(ic.Metrics) == "table" then
			ic.Metrics.MEASURE = function(text, size, font)
				return realW(text, size, font)
			end
		end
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
		if ic and type(ic.Metrics) == "table" then
			ic.Metrics.MEASURE = oldMeasure
		end
		restore()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end
	-- (hc-indexrail) `at` with the game's measure of a face role's text (gameFaces): the decisions (the Index's MEASURE hook)
	-- and this lane's checks read it as Roblox does
	local function atGame(w, h, touch, label, fn)
		gameFaces = true
		local ok, err = pcall(at, w, h, touch, label, fn)
		gameFaces = false
		T.check(ok, label .. fmt(" %dx%d: the game-measure run ran", w, h), tostring(err))
	end

	-- the window's parts (nil where missing)
	local function parts()
		local gui = pg():FindFirstChild("NimbusIndex")
		local holder = gui and gui:FindFirstChild("Window_Index", true)
		local P = { Gui = gui, Holder = holder }
		if not holder then
			return P
		end
		P.Panel = holder:FindFirstChild("IndexPanel", true)
		P.Main = holder:FindFirstChild("Main", true)
		P.Groups = P.Main and P.Main:FindFirstChild("Groups")
		P.List = P.Groups and P.Groups:FindFirstChild("GroupList")
		P.Pad = P.List and P.List:FindFirstChildOfClass("UIPadding")
		P.Centre = P.Main and P.Main:FindFirstChild("Centre")
		P.Well = P.Centre and P.Centre:FindFirstChild("GridWell")
		P.Rewards = P.Centre and P.Centre:FindFirstChild("Rewards")
		P.Claim = P.Rewards and P.Rewards:FindFirstChild("Claim")
		P.Amount = P.Rewards and P.Rewards:FindFirstChild("Amount")
		P.Sub = P.Rewards and P.Rewards:FindFirstChild("Sub")
		P.Header = P.Centre and P.Centre:FindFirstChild("GroupHeader")
		P.Detail = P.Main and P.Main:FindFirstChild("Detail")
		P.Dots = P.Groups and P.Groups:FindFirstChild("PageDots")
		P.Up = P.Groups and P.Groups:FindFirstChild("RewardUp")
		P.Down = P.Groups and P.Groups:FindFirstChild("RewardDown")
		local head = P.Panel and P.Panel:FindFirstChild("TitleBar", true)
		P.Plate = head and head:FindFirstChild("Plate")
		P.Title = P.Plate and P.Plate:FindFirstChild("Title")
		P.Close = P.Panel and P.Panel:FindFirstChild("Close") -- (CloudUI.Panel puts the X on the panel's root)
		for _, d in ipairs(holder:GetDescendants()) do
			if d:IsA("GuiButton") and d.Name == "Elements" then
				P.Elements = d
			end
		end
		P.Footer = holder:FindFirstChild("Footer", true)
		return P
	end
	-- the rail's tabs in LayoutOrder (Common .. Secret, Fusions)
	local function tabs(P)
		local out = {}
		for _, c in ipairs(P.List and P.List:GetChildren() or {}) do
			if c:IsA("GuiButton") and c.Name:match("^Group_") then
				out[#out + 1] = c
			end
		end
		table.sort(out, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		return out
	end
	local function wantOrder()
		local out = {}
		for _, g in ipairs(shared("PetCatalog").IndexGroups()) do
			out[#out + 1] = "Group_" .. g.Id
		end
		out[#out + 1] = "Group_Fusions"
		return out
	end
	-- (5b.5) "the rail stands": Groups has Rail = true, the list scrolls up and down, Groups at Main's left, K.RAIL_W wide
	local function railStands(tag, P)
		local K = IC().Metrics
		local ok = P.Groups ~= nil and P.List ~= nil and P.Main ~= nil and P.Groups:GetAttribute("Rail") == true
			and P.List.ScrollingDirection == Enum.ScrollingDirection.Y and type(K.RAIL_W) == "number"
			and math.abs(rect(P.Groups).X - rect(P.Main).X) <= 0.5 and math.abs(P.Groups.AbsoluteSize.X - K.RAIL_W * scaleOf(P.Groups)) <= 0.5
		return T.check(ok, tag .. ": (setup) the rail stands: Groups has Rail = true, the list scrolls up and down, Groups at Main's left and K.RAIL_W wide",
			P.Groups and fmt("Rail %s, dir %s, groups %s, main %s, K.RAIL_W %s", tostring(P.Groups:GetAttribute("Rail")), tostring(P.List and P.List.ScrollingDirection),
				show(rect(P.Groups)), P.Main and show(rect(P.Main)) or "-", tostring(K.RAIL_W)) or "no Groups")
	end
	-- the rail's numbers from the rects with the canvas where it is: pads (screen px), the content's extent, the view
	local function railGeom(P)
		local k = scaleOf(P.List)
		local list = rect(P.List)
		local ts = tabs(P)
		local padT = (P.Pad and P.Pad.PaddingTop.Offset or 0) * k
		local padB = (P.Pad and P.Pad.PaddingBottom.Offset or 0) * k
		local first, last = ts[1] and rect(ts[1]), ts[#ts] and rect(ts[#ts])
		local content = (first and last) and ((last.B + padB) - (first.Y - padT)) or 0
		local cp = P.List.CanvasPosition
		return {
			k = k, list = list, tabs = ts, padT = padT, padB = padB, content = content, view = list.B - list.Y,
			-- the canvas's end (5b.5: the mock moves the children by exactly CanvasPosition)
			endY = (first and last) and ((last.B + padB) - list.B + cp.Y) or 0,
		}
	end
	local function setCanvasY(P, y)
		P.List.CanvasPosition = Vector2.new(0, y)
		KC.advance(0.05)
	end
	-- (design read, Opus stand-in for Fable, owner decision 16) the "more below" cue as 5b.2 now rules it: the one tab that
	-- crosses the rail's foot shows 12 px or more of itself and its name down to its baseline (the name label's top plus
	-- its text size), and hides 12 px or more. -> ok, how
	local function cueAtFoot(P, G)
		local crossing = {}
		for _, t in ipairs(G.tabs) do
			local r = rect(t)
			if r.Y < G.list.B - 0.01 and r.B > G.list.B + 0.01 then
				crossing[#crossing + 1] = t
			end
		end
		if #crossing ~= 1 then
			return false, fmt("%d tabs cross the foot", #crossing)
		end
		local t = crossing[1]
		local r = rect(t)
		local name = t:FindFirstChild("GroupName", true)
		local base = name and (rect(name).Y + name.TextSize * scaleOf(name)) or math.huge
		local shownPx, hiddenPx = G.list.B - r.Y, r.B - G.list.B
		return shownPx >= 12 - 0.01 and hiddenPx >= 12 - 0.01 and base <= G.list.B + 0.01,
			fmt("%s: %.1f shown, %.1f hidden, its name's baseline at %.1f, the foot at %.1f", t.Name, shownPx, hiddenPx, base, G.list.B)
	end
	-- the tab cut by the rail's top, or nil
	local function cutAtTop(G)
		for _, t in ipairs(G.tabs) do
			local r = rect(t)
			if r.Y < G.list.Y - 0.01 and r.B > G.list.Y + 0.01 then
				return t
			end
		end
		return nil
	end
	local function barIsKits(P)
		local Theme = shared("Theme")
		local SignKit = shared("SignKit")
		local L = P.List
		return L:GetAttribute("SignBar") == true and L.ScrollBarThickness == SignKit.Sizes.ScrollBar and L.ScrollBarImageTransparency == 0
			and L.ScrollBarImageColor3 == Theme.Sign.Wood and L.ScrollingEnabled == true,
			fmt("SignBar %s, thickness %s (kit %s), transparency %s, colour %s, enabled %s", tostring(L:GetAttribute("SignBar")), tostring(L.ScrollBarThickness),
				tostring(SignKit.Sizes.ScrollBar), tostring(L.ScrollBarImageTransparency), tostring(L.ScrollBarImageColor3), tostring(L.ScrollingEnabled))
	end
	local function open(group)
		IC().Open(group)
		KC.advance(2.5)
	end
	-- a whole open on `group` from another group first (a group change resets the grid; the default pet is selected)
	local function openFresh(group, other)
		open(other or (group == "Common" and "Rare" or "Common"))
		open(group)
		local ic = IC()
		local P = parts()
		-- the shown group's default pet (its first found pet, else its first): a tap on its tile, so the card does not carry a
		-- pet an earlier case selected
		local PC = shared("PetCatalog")
		local State = client("State")
		for _, g in ipairs(PC.IndexGroups()) do
			if g.Id == group then
				local id = g.Pets[1] and g.Pets[1].Id
				for _, def in ipairs(g.Pets) do
					if State.IsDiscovered(def.Id) then
						id = def.Id
						break
					end
				end
				local tile = id and P.Holder and P.Holder:FindFirstChild("IndexPet_" .. id, true)
				if tile then
					Mock.Click(tile)
					KC.advance(0.5)
				end
			end
		end
		return ic
	end
	-- the window's tree (5b.5 "The base records"): one line a shown GuiObject under the Index window, in child order: its name
	-- path (#n for a repeated name among siblings), its class, abs x,y wxh to one decimal, a text object's text and size
	local function tree(holder)
		local out = {}
		local function walk(inst, path)
			local seen = {}
			for _, c in ipairs(inst:GetChildren()) do
				if c:IsA("GuiObject") then
					seen[c.Name] = (seen[c.Name] or 0) + 1
					local name = c.Name .. ((seen[c.Name] > 1) and ("#" .. seen[c.Name]) or "")
					if c.Visible then
						local p, s = c.AbsolutePosition, c.AbsoluteSize
						local line = fmt("%s/%s %s %.1f,%.1f %.1fx%.1f", path, name, c.ClassName, p.X, p.Y, s.X, s.Y)
						if c:IsA("TextLabel") or c:IsA("TextButton") or c:IsA("TextBox") then
							line = line .. fmt(" %q %s", tostring(c.Text), tostring(c.TextSize))
						end
						out[#out + 1] = line
						walk(c, path .. "/" .. name)
					end
				end
			end
		end
		if holder then
			walk(holder, holder.Name)
		end
		return out
	end
	-- (fix round 1 after the Fable gate) the group header's meter, a SignKit.FitBlocks row, split again at the size it has
	-- now, as Roblox does on the row's AbsoluteSize signal (the kit's own layFit, through SetBlockCount with the row's own
	-- count, its lit blocks put back): the mock fires that signal for no Frame, and the window renders the meter (and the
	-- kit splits it) before fitHeader sizes it. It leaves no trace: every group render splits the meter again. The tabs'
	-- rows are never touched (the base records hold them in the kit's first shares)
	local function relayMeter(row)
		local SK = shared("SignKit")
		local lit = row:GetAttribute("Filled") or 0
		SK.SetBlockCount(row, row:GetAttribute("Count"))
		SK.FillBlocks(row, lit)
	end
	-- a window's tree with every FitBlocks block's rect folded (its name path, class and text kept; each row's own line as it
	-- is), as hc_idx_turn folds the meter's and the records the footer's: after a resize the mock keeps each row's split of
	-- the size before, where Roblox splits it again
	local function blocksFolded(lines)
		local out = {}
		for i, line in ipairs(lines) do
			local a, _, _, _, _, b = line:match(RECT)
			out[i] = (a and a:find("/Block%d+")) and (a .. " (a FitBlocks row's split)" .. b) or line
		end
		return out
	end
	local function claimSends(from)
		local out = {}
		for i = (from or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == "IndexClaim" then
				local args = {}
				for j, a in ipairs(e.args or {}) do
					args[j] = tostring(a)
				end
				out[#out + 1] = "IndexClaim " .. table.concat(args, " ")
			end
		end
		return out
	end
	local function tabByName(P, name)
		return P.List and P.List:FindFirstChild(name)
	end

	-- (Fable gate 1 round 1; 5b.2 "When the rail stands", sharpened) the rail's floor. On a landscape window either the rail
	-- does not stand and the strip does (its tabs a sideways strip, as on the base), or the centre beside the rail holds its
	-- rows on every group and Fusions, in five fixture states (nothing to claim, a reward waiting, claimed, Prestige 1 with no
	-- Fusion Machine, the machine; Prestige 0 is the first): the group title's ink inside its box and left of its meter; the
	-- amount's ink and its caption's 6 px or more left of Claim; the line under the amount and the Fusions line whole inside
	-- the row; every text of the window at 14 px or more; no text of the window outside it (a text in a scrolling frame is
	-- clipped by it and left out). The window is open when it is called. -> whether the rail stood
	-- a text's drawn box at real widths: a one-line text by its ink (inkBox) at its vertical alignment, a wrapped one by its
	-- greedy lines from its padded box's left
	local function textBox(d)
		local r = rect(d)
		local px = d.TextSize * scaleOf(d)
		local x, xr, h
		if d.TextWrapped then
			local lines, widest = wrapped(d)
			local pad = d:FindFirstChildOfClass("UIPadding")
			x = r.X + (pad and pad.PaddingLeft.Offset * scaleOf(d) or 0)
			xr = math.max(r.R, x + widest)
			h = lines * px * (tonumber(d.LineHeight) or 1)
		else
			local ink = inkBox(d)
			x, xr, h = ink.X, ink.R, px
		end
		local y
		if d.TextYAlignment == Enum.TextYAlignment.Top then
			y = r.Y
		elseif d.TextYAlignment == Enum.TextYAlignment.Bottom then
			y = r.B - h
		else
			y = (r.Y + r.B - h) / 2
		end
		return { X = x, R = xr, Y = y, B = y + h }
	end
	-- Theme.MeasureLabel at real widths for a one-line text with an Enum font, as measureReal does for Theme.Measure: the group
	-- header's fitHeader sizes its title's box with it (TextService, a flat 0.5 em in the mock, where Roblox and the renderer
	-- measure the font; the first run of rowsHold read "RARE PETS" at 24 in a box fitted to 0.5 em, `fix1_a_red_green.log`).
	-- Returns the function that puts it back
	local function measureLabelReal()
		local Theme = shared("Theme")
		local mock = Theme.MeasureLabel
		Theme.MeasureLabel = function(obj, text, size, width)
			local f = obj and obj.Font
			if f and f ~= Enum.Font.Unknown and (tonumber(width) == nil or tonumber(width) >= 4096) then
				local t = tostring(text == nil and obj.Text or text)
				if not t:find("\n") then
					local okR, role = pcall(function()
						return obj:GetAttribute("FontRole")
					end)
					if okR and Theme.CapsRoles[role] then
						t = Theme.Caps(t)
					end
					local sz = tonumber(size) or obj.TextSize
					local w = SmokeCommon.RealWidth(t, sz, f, true)
					if w then
						return Vector2.new(math.ceil(w), sz)
					end
				end
			end
			return mock(obj, text, size, width)
		end
		return function()
			Theme.MeasureLabel = mock
		end
	end
	local rowsHoldIn
	local function rowsHold(tag)
		local undo = measureLabelReal()
		local ok, res = pcall(rowsHoldIn, tag)
		undo()
		if not ok then
			error(res, 0)
		end
		return res
	end
	function rowsHoldIn(tag)
		local P = parts()
		if not T.check(P.Groups ~= nil and P.List ~= nil and P.Panel ~= nil, tag .. ": (setup) the Index window is open") then
			return false
		end
		if P.Groups:GetAttribute("Rail") ~= true then
			T.check(P.List.ScrollingDirection == Enum.ScrollingDirection.X and not (P.Up and shown(P.Up)) and not (P.Down and shown(P.Down)),
				tag .. ": (the rail's floor) the rail does not stand here: the strip stands, its tabs a sideways strip, no marker",
				fmt("direction %s", tostring(P.List.ScrollingDirection)))
			return false
		end
		local groups = shared("PetCatalog").IndexGroups()
		local ids, all = {}, {}
		for _, g in ipairs(groups) do
			ids[#ids + 1] = g.Id
			all[g.Id] = true
		end
		local states = {
			{ "nothing to claim", {}, true },
			{ "a reward waiting", { complete = all }, false },
			{ "claimed", { claimed = all }, false },
			{ "Prestige 1, no Fusion Machine", { home = { Level = 1, Prestige = 1, Stations = {} } }, "fusions" },
			{ "a Fusion Machine at home", { home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 } } }, "fusions" },
		}
		local bad = { head = {}, claim = {}, lines = {}, small = {}, out = {} }
		local function note(list, s)
			list.n = (list.n or 0) + 1
			if #list < 5 then
				list[#list + 1] = s
			end
		end
		local panel = rect(P.Panel)
		local function measure(where)
			if P.Header and shown(P.Header) then
				local gt, meter = P.Header:FindFirstChild("GroupTitle"), P.Header:FindFirstChild("Progress")
				if gt and meter and shown(gt) and gt.Text ~= "" then
					local ink, box, m = inkBox(gt), rect(gt), rect(meter)
					if ink.R > box.R + 0.5 or ink.R > m.X + 0.5 then
						note(bad.head, fmt("%s: %q ink to %.1f, its box to %.1f, its meter from %.1f", where, gt.Text, ink.R, box.R, m.X))
					end
				end
			end
			local cr = rect(P.Claim)
			for _, lab in ipairs({ P.Amount, P.Rewards:FindFirstChild("AmountCaption") }) do
				if lab and shown(lab) and lab.Text ~= "" then
					local ink = inkBox(lab)
					if ink.R > cr.X - 6 + 0.01 then
						note(bad.claim, fmt("%s: %s %q ink to %.1f, Claim from %.1f", where, lab.Name, lab.Text, ink.R, cr.X))
					end
				end
			end
			if P.Sub and shown(P.Sub) and P.Sub.Text ~= "" then
				local lines, widest, room = wrapped(P.Sub)
				local tall = lines * P.Sub.TextSize * scaleOf(P.Sub) * (tonumber(P.Sub.LineHeight) or 1)
				if widest > room + 0.5 or tall > P.Sub.AbsoluteSize.Y + 0.5 or not inside(rect(P.Sub), rect(P.Rewards)) then
					note(bad.lines, fmt("%s: %q %d lines, widest %.1f in %.1f, %.1f tall in %.1f", where, P.Sub.Text, lines, widest, room, tall, P.Sub.AbsoluteSize.Y))
				end
			end
			for _, d in ipairs(P.Holder:GetDescendants()) do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and not d.TextScaled and shown(d) then
					local px = d.TextSize * scaleOf(d)
					if px < 14 - 0.01 then
						note(bad.small, fmt("%s: %s %q at %.1f px", where, d.Name, d.Text, px))
					end
					if not d:FindFirstAncestorWhichIsA("ScrollingFrame") then
						local b = textBox(d)
						if not inside(b, panel) then
							note(bad.out, fmt("%s: %s %q drawn %s, the window %s", where, d.Name, d.Text, show(b), show(panel)))
						end
					end
				end
			end
		end
		for _, st in ipairs(states) do
			feed(st[2])
			local tabsNow = (st[3] == "fusions") and { "Fusions" } or ids
			if st[3] == true then
				tabsNow = {}
				for _, id in ipairs(ids) do
					tabsNow[#tabsNow + 1] = id
				end
				tabsNow[#tabsNow + 1] = "Fusions"
			end
			for _, gid in ipairs(tabsNow) do
				IC().Open(gid)
				KC.advance(0.5)
				measure(st[1] .. " / " .. gid)
			end
		end
		local function why(list)
			return table.concat(list, " ;; ") .. fmt(" (%d)", list.n or 0)
		end
		T.check(#bad.head == 0, tag .. ": (the rail stands) each group's title reads inside its box, its ink left of its meter", why(bad.head))
		T.check(#bad.claim == 0, tag .. ": (the rail stands) the amount's ink and its caption's end 6 px or more left of Claim", why(bad.claim))
		T.check(#bad.lines == 0, tag .. ": (the rail stands) the line under the amount and the Fusions line read whole inside the row", why(bad.lines))
		T.check(#bad.small == 0, tag .. ": (the rail stands) every text of the window at 14 px or more", why(bad.small))
		T.check(#bad.out == 0, tag .. ": (the rail stands) no text of the window outside it", why(bad.out))
		return true
	end

	-- (hc-indexrail, PLAN_pitch4 Task 2, owner decisions 26 C and 38) the rail on small tablets and PC windows with the row's
	-- short words, every line under atGame (Roblox's measure of a face role's text). ROBLOX_BODY: the pitch read every Body
	-- text 4% wider than its renderer (whose Nunito measures about 2% narrower than Roblox: Fable gate 2 round 1 put Roblox's
	-- floor at a centre of 420 design px, the renderer's 411); these lines take a further 4% on Roblox's measure where they say so
	local ROBLOX_BODY = 1.04
	-- the Index's own measure with face-role texts ROBLOX_BODY wider still; `at` puts the measure back afterwards. Reopens
	-- the window so the layout is decided again
	local function robloxBody(group)
		IC().Metrics.MEASURE = function(text, size, font)
			local w = realW(text, size, font)
			if font == Enum.Font.Unknown then
				w = w * ROBLOX_BODY
			end
			return w
		end
		closeAll()
		KC.advance(0.6)
		open(group)
	end
	-- a wrapped label's lines at real widths times `factor` in its padded box: lines, every word fits
	local function linesAt(label, factor)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local room = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local size = label.TextSize * k
		local lines, line, ok = 1, "", true
		for word in tostring(label.Text):gmatch("%S+") do
			if realW(word, size, label.Font) * factor > room + 0.01 then
				ok = false
			end
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and realW(try, size, label.Font) * factor > room + 0.01 then
				lines, line = lines + 1, word
			else
				line = try
			end
		end
		return lines, ok
	end
	-- (decision 38) Elements on a window that is not short with the rail: the word whole on its block where the full plank
	-- (K.HEAD_PLANK_W) leaves the title "Pet Index" whole and 8 px or more clear of it, the icon alone only where it does
	-- not (measured: the title's real width beside a plank of that width at the block's right end). -> the word shown
	local function elementsWord(tag, P)
		local K = IC().Metrics
		local E, t = P.Elements, P.Title
		if not T.check(E ~= nil and shown(E) and t ~= nil and E.Parent == P.Panel, tag .. ": (setup) Elements stands in the header beside the X, the title shows") then
			return false
		end
		local Theme = shared("Theme")
		local k = scaleOf(t)
		local tr, er = rect(t), rect(E)
		local titleR = tr.X + realW(Theme.Caps(t.Text), t.TextSize * k, t.Font)
		if E.Text == "Elements" then
			local ink = inkBox(E)
			T.check(ink.X >= er.X - 0.5 and ink.R <= er.R + 0.5 and titleR + 8 <= er.X + 0.01 and titleR <= tr.R + 0.5,
				tag .. ": Elements shows its word whole on its block (icon and word inside it), the title whole and 8 px or more clear of it",
				fmt("word %s in %s; the title %q to %.1f in %s", show(ink), show(er), t.Text, titleR, show(tr)))
			return true
		end
		local plankX = er.R - K.HEAD_PLANK_W * scaleOf(E)
		T.check(E.Text == "" and titleR + 8 > plankX - 0.01,
			tag .. ": Elements shows the icon alone only where the full plank would not leave the title whole and 8 px clear (measured)",
			fmt("text %q; the title to %.1f, a full plank from %.1f", E.Text, titleR, plankX))
		return false
	end
	-- (decision 38) the selected pet's card: its tags (the Meta row's children) whole inside the card's body with the body
	-- scrolled to its top, the name whole at its smallest size. -> ok, how, the tags' names
	local function cardWhole(P)
		local body = P.Detail and P.Detail:FindFirstChild("DetailBody")
		local meta = body and body:FindFirstChild("Meta")
		local name = body and body:FindFirstChild("Name")
		if not (body and meta and name and shown(body)) then
			return false, "no card body", {}
		end
		local br = rect(body)
		local tags, bad = {}, {}
		for _, c in ipairs(meta:GetChildren()) do
			if c:IsA("GuiObject") and shown(c) then
				local label = c:IsA("TextLabel") and c or c:FindFirstChild("Label")
				local txt = label and label.Text or c.Name
				tags[#tags + 1] = txt
				local r = rect(c)
				if not inside(r, br) then
					bad[#bad + 1] = fmt("%q %s", txt, show(r))
				end
				if label then
					local ink = inkBox(label)
					if ink.X < rect(label).X - 0.5 or ink.R > rect(label).R + 0.5 then
						bad[#bad + 1] = fmt("%q ink %s in %s", txt, show(ink), show(rect(label)))
					end
				end
			end
		end
		local k = scaleOf(name)
		local nameW = realW(shared("Theme").Caps(name.Text), 18 * k, name.Font)
		if not inside(rect(name), br) or nameW > name.AbsoluteSize.X + 0.5 then
			bad[#bad + 1] = fmt("the name %q %.1f px at 18 in %s", name.Text, nameW, show(rect(name)))
		end
		if math.abs(body.CanvasPosition.Y) > 0.01 then
			bad[#bad + 1] = "scrolled to " .. tostring(body.CanvasPosition.Y)
		end
		return #bad == 0, table.concat(bad, "; ") .. " | body " .. show(br), tags
	end
	-- the window's trees in the pitch's three states (a set not done: Uncommon 2/6; a set to claim: Common; the Fusions tab
	-- with the Fusion Machine built), one record (a heading line before each)
	local function threeTrees()
		local out = {}
		for _, st in ipairs({ { "Uncommon", {} }, { "Common", { complete = { Common = true } } }, { "Fusions", { home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 } } } } }) do
			feed(st[2])
			openFresh(st[1])
			out[#out + 1] = "== " .. st[1]
			for _, line in ipairs(tree(parts().Holder)) do
				out[#out + 1] = line
			end
		end
		return out
	end
	-- (fix round 1 after the Fable gate, minors 4 and 6: the base's own) the window resized or turned with the Index open
	-- lands on the tree of a fresh open at the new size: relayout lays the reward row again whenever its layout or its
	-- line's room changes, not only when the words change form (before: 1920x1080 -> 1280x720 left the caption 'at 6 / 6'
	-- over the long line; 1200x700 -> 1080x700 'All found. Claim it!' on one line 2.1 px from Claim; 1000x700 -> 1280x720
	-- the line 241.4 px wide, a fresh open's 221.8). Each pair { from, to } in two states, a set not done (Uncommon: the
	-- caption's case) and a set to claim (Common); the kit's block rows' splits folded (blocksFolded)
	local function resizedLikeFresh(sizePairs, touch, label)
		local STATES = { { "Uncommon", {} }, { "Common", { complete = { Common = true } } } }
		for _, pair in ipairs(sizePairs) do
			local from, to = pair[1], pair[2]
			atGame(to[1], to[2], touch, fmt("%s from %dx%d to", label, from[1], from[2]), function(tag)
				local fresh = {}
				for i, st in ipairs(STATES) do
					feed(st[2])
					openFresh(st[1])
					fresh[i] = blocksFolded(tree(parts().Holder))
				end
				for i, st in ipairs(STATES) do
					closeAll()
					Mock.SetViewport(from[1], from[2])
					KC.advance(1.5)
					feed(st[2])
					openFresh(st[1])
					Mock.SetViewport(to[1], to[2])
					KC.advance(1.5)
					local ok, how = sameLines(fresh[i], blocksFolded(tree(parts().Holder)))
					T.check(#fresh[i] > 0 and ok, tag .. ": " .. st[1] .. " open, resized: the window's tree equals a fresh open at this size", how)
				end
			end)
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_rail
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_rail = guarded("hc_idx_rail", function()
		local Theme = shared("Theme")
		local SPARE = 2
		local WELL = { [568] = 106, [640] = 146, [844] = 175, [932] = 215 } -- 5b.2's table, screen px
		for _, s in ipairs(PHONES) do
			at(s[1], s[2], true, "idx rail", function(tag)
				feed(REWARDS)
				open("Rare")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local K = IC().Metrics
				local k = scaleOf(P.List)
				local G = railGeom(P)
				-- the eight tabs in order, down the rail
				local names, ys, want = {}, {}, wantOrder()
				for i, t in ipairs(G.tabs) do
					names[i] = t.Name
					ys[i] = rect(t).Y
				end
				local ordered = #names == #want
				for i = 1, #want do
					ordered = ordered and names[i] == want[i] and (i == 1 or ys[i] > ys[i - 1])
				end
				T.check(ordered, tag .. ": the eight tabs stand in order down the rail (Common to Secret, then Fusions)", table.concat(names, ", "))
				-- their boxes: 144 design px wide, 44 px tall or more, never cut at the side, never under the bar's lane
				local bad, lane = {}, G.list.R - P.List.ScrollBarThickness * k
				for _, t in ipairs(G.tabs) do
					local r = rect(t)
					if math.abs((r.R - r.X) - 144 * k) > 0.5 or (r.B - r.Y) < 44 - 0.01 or r.X < G.list.X - 0.5 or r.R > lane + 0.5 then
						bad[#bad + 1] = t.Name .. " " .. show(r)
					end
				end
				T.check(#bad == 0, tag .. ": every tab is 144 design px wide and 44 px tall or more, none cut at its left or right, none under the bar's lane",
					table.concat(bad, "; ") .. fmt(" | list %s, lane from %.1f", show(G.list), lane))
				-- names whole (index_tabs_fit_phone's rule) and clear of the count, the chip and the tick
				local tight, meets = {}, {}
				for _, t in ipairs(G.tabs) do
					local name = t:FindFirstChild("GroupName", true)
					if name then
						local sc = scaleOf(name)
						local pad = name:FindFirstChildOfClass("UIPadding")
						local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
						local w = realW(name.Text, name.TextSize, name.Font)
						local room = name.AbsoluteSize.X / sc
						if name.TextScaled or inset + w + SPARE > room + 0.01 or name.TextSize < 18 then
							tight[#tight + 1] = fmt("%s %q %.1f + %d in %.1f at %s", t.Name, name.Text, w, inset, room, tostring(name.TextSize))
						end
						local nr = inkBox(name)
						local half = name.TextSize * sc / 2
						local cy = (rect(name).Y + rect(name).B) / 2
						nr.Y, nr.B = cy - half, cy + half
						for _, other in ipairs({ "Progress", "Reward", "Claimed" }) do
							local o = t:FindFirstChild(other)
							if o and shown(o) then
								local orr = (other == "Progress") and inkBox(o) or rect(o)
								if overlap(nr, orr) then
									meets[#meets + 1] = fmt("%s %q meets its %s", t.Name, name.Text, other)
								end
							end
						end
					end
				end
				T.check(#tight == 0, tag .. ": every tab's name fits it at 18 px or more (real FredokaOne widths, its inset and 2 px to spare)", table.concat(tight, "; "))
				T.check(#meets == 0, tag .. ": no tab's name meets its count, its chip or its tick", table.concat(meets, "; "))
				-- the tabs overflow, and the bar is the kit's
				local okBar, howBar = barIsKits(P)
				T.check(G.content > G.view + 0.5 and okBar, tag .. ": the tabs overflow the rail and its bar is the kit's (SignBar, the kit's thickness, opaque, in the wood)",
					fmt("content %.1f, view %.1f | %s", G.content, G.view, howBar))
				T.check(not (P.Dots and shown(P.Dots)), tag .. ": the rail has no page dots")
				T.check(math.abs(P.List.CanvasPosition.X) < 0.01, tag .. ": the list's CanvasPosition.X is 0", tostring(P.List.CanvasPosition))
				-- the chip and the tick at the 1080p column's sizes on this cue height (S.TabH is the rail tab's)
				local common, unc = tabByName(P, "Group_Common"), tabByName(P, "Group_Uncommon")
				local chip, tick = common and common:FindFirstChild("Reward"), unc and unc:FindFirstChild("Claimed")
				local tabH = common and (common.AbsoluteSize.Y / k) or 0
				T.check(chip ~= nil and shown(chip) and chip.Size.Y.Offset == 24 and chip.TextSize == 19,
					tag .. fmt(": a waiting reward's chip is 24 design px tall with 19 px text (tab %.0f design px)", tabH),
					chip and fmt("%s tall, %s px text", tostring(chip.Size.Y.Offset), tostring(chip.TextSize)) or "no chip")
				T.check(tick ~= nil and shown(tick) and tick.Size.X.Offset == 24 and tick.Size.Y.Offset == 24,
					tag .. fmt(": a claimed set's tick is 24 design px square (tab %.0f design px)", tabH), tick and tostring(tick.Size) or "no tick")
				-- opened on each group: its tab gold-faced and whole in view; (design read, Opus stand-in for Fable: a reveal at the
				-- foot left the open tab flush on it and no tab below, so nothing said "more") and unless the rail is then at its
				-- end, the view starts on a whole tab and the foot shows the cue as it does with the rail at its top
				local wrong, nocue = {}, {}
				for i, name in ipairs(want) do
					local id = name:gsub("^Group_", "")
					IC().Open(id)
					KC.advance(0.8)
					local t = tabByName(P, name)
					local r = t and rect(t)
					local gold = t and t:GetAttribute("Selected") == true and t.BackgroundColor3 == Theme.Sign.Selected
					if not (t and gold and inside(r, rect(P.List))) then
						wrong[#wrong + 1] = fmt("%s gold %s %s", id, tostring(gold), r and show(r) or "-")
					end
					local Gi = railGeom(P)
					if P.List.CanvasPosition.Y < Gi.endY - 0.6 then
						local top = cutAtTop(Gi)
						local okCue, howCue = cueAtFoot(P, Gi)
						if top or not okCue then
							nocue[#nocue + 1] = fmt("%s (canvas %.1f, its end %.1f): %s%s", id, P.List.CanvasPosition.Y, Gi.endY, howCue, top and ("; " .. top.Name .. " cut by the top") or "")
						end
					end
				end
				T.check(#wrong == 0, tag .. ": opened on each of the eight groups in turn, that tab is gold-faced and whole in view", table.concat(wrong, "; ") .. " | list " .. show(rect(P.List)))
				T.check(#nocue == 0, tag .. ": opened on each of the eight groups in turn, unless the rail is then at its end the view starts on a whole tab and the tab after the last whole one crosses the foot as the cue does at the top (12 px or more shown, its name to its baseline, 12 px or more hidden)",
					table.concat(nocue, " ;; ") .. " | list " .. show(rect(P.List)))
				-- at the canvas's end Fusions is whole in view
				IC().Open("Rare")
				KC.advance(0.8)
				setCanvasY(P, 0)
				G = railGeom(P)
				setCanvasY(P, G.endY)
				local fus = tabByName(P, "Group_Fusions")
				T.check(fus ~= nil and inside(rect(fus), rect(P.List)), tag .. ": at the canvas's end Fusions is whole in view",
					fus and (show(rect(fus)) .. " | list " .. show(rect(P.List)) .. fmt(", canvas %.1f", G.endY)) or "no Fusions tab")
				setCanvasY(P, 0)
				-- the pets' well: as tall as the centre less the reward row (the strip's height given to it), the table's numbers
				local well, centre, rewards = rect(P.Well), rect(P.Centre), rect(P.Rewards)
				local wellH = well.B - well.Y
				local wantH = (rewards.Y - 8 * scaleOf(P.Centre)) - centre.Y
				T.check(math.abs(wellH - wantH) <= 1 and math.abs((centre.B - centre.Y) - (rect(P.Main).B - rect(P.Main).Y)) <= 1,
					tag .. ": the pets' well takes the height the strip used (the centre the rail's full height, the well all of it above the reward row)",
					fmt("well %.1f, want %.1f; centre %s, main %s", wellH, wantH, show(centre), show(rect(P.Main))))
				if WELL[s[1]] then
					T.check(math.abs(wellH - WELL[s[1]]) <= 1, tag .. fmt(": the pets' well is %d px tall (5b.2's table), within 1 px", WELL[s[1]]), fmt("%.1f px", wellH))
				end
				-- the first row: two tiles or more, each whole in the well's width
				local cards = {}
				for _, d in ipairs(P.Well:GetDescendants()) do
					if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
						cards[#cards + 1] = rect(d)
					end
				end
				table.sort(cards, function(a, b)
					return a.Y < b.Y or (a.Y == b.Y and a.X < b.X)
				end)
				local row, cut = 0, {}
				for _, c in ipairs(cards) do
					if math.abs(c.Y - cards[1].Y) < 1 then
						row = row + 1
						if c.X < well.X - 0.5 or c.R > well.R + 0.5 then
							cut[#cut + 1] = show(c)
						end
					end
				end
				T.check(row >= 2 and #cut == 0, tag .. ": the grid's first row holds two tiles or more, each whole in the well's width", fmt("%d in the first row; cut %s | well %s", row, table.concat(cut, ", "), show(well)))
				-- nothing of the window outside its dock's box (a scrolled list's rows are judged by their list)
				local box, out = rect(P.Holder), {}
				local function walk(o)
					for _, c in ipairs(o:GetChildren()) do
						if c:IsA("GuiObject") and c.Visible then
							local r = rect(c)
							if c.AbsoluteSize.X > 0 and c.AbsoluteSize.Y > 0 and not inside(r, box) then
								out[#out + 1] = c.Name .. " " .. show(r)
							end
							if not c:IsA("ScrollingFrame") then
								walk(c)
							end
						end
					end
				end
				walk(P.Main)
				T.check(#out == 0, tag .. ": nothing of the window lies outside its dock's box", table.concat(out, "; ", 1, math.min(#out, 6)) .. " | box " .. show(box))
			end)
		end
		-- every found pet's name on a tile reads whole at 14 px or more, all seven groups at 568x320
		at(568, 320, true, "idx rail names", function(tag)
			feed({ all = true, claimed = { Uncommon = true } })
			open("Common")
			local P = parts()
			if not railStands(tag, P) then
				return
			end
			local bad, n = {}, 0
			for _, g in ipairs(shared("PetCatalog").IndexGroups()) do
				IC().Open(g.Id)
				KC.advance(1.5)
				for _, d in ipairs(P.Well:GetDescendants()) do
					if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
						local cap = d:FindFirstChild("Caption", true)
						if cap and shown(cap) then
							n = n + 1
							local k = scaleOf(cap)
							local lines, widest, room = wrapped(cap)
							local tall = lines * cap.TextSize * k * (tonumber(cap.LineHeight) or 1)
							if cap.TextSize * k < 14 - 0.01 or widest > room + 0.5 or tall > cap.AbsoluteSize.Y + 0.5 or cap.Text:find("%.%.%.$") then
								bad[#bad + 1] = fmt("%s %q %d lines, widest %.1f in %.1f, %.1f tall in %.1f", g.Id, cap.Text, lines, widest, room, tall, cap.AbsoluteSize.Y)
							end
						end
					end
				end
			end
			T.check(n > 0 and #bad == 0, tag .. fmt(": every found pet's name on a tile reads whole at 14 px or more (%d names, all seven groups)", n), table.concat(bad, "; ", 1, math.min(#bad, 6)))
		end)
		-- (hc-indexrail, decision 26 C) the rail on the touch tablets under the old floor: an iPad at 1024x768 and 1080x810, the
		-- iPad mini at 1133x744 (here by real widths; with Roblox's Body measure below). Where it stands the centre holds its
		-- rows in every state (rowsHold: the titles beside their meters, the amount 6 px clear of Claim, the lines whole in the
		-- row, every text 14 px or more, none outside the window), and Elements has its word where it fits (decision 38)
		for _, s in ipairs({ { 1024, 768 }, { 1080, 810 }, { 1133, 744 } }) do
			atGame(s[1], s[2], true, "idx rail tablet", function(tag)
				feed(REWARDS)
				open("Rare")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local word = elementsWord(tag, P)
				if s[1] == 1024 then
					T.check(word, tag .. ": Elements shows its word 'Elements' at 1024x768 (decision 38)")
				end
				rowsHold(tag)
			end)
		end
		-- (fix round 1 after the Fable gate, major 1) the group meter keeps outlined boxes on the touch tablets: at 1080x810 the
		-- Uncommon meter drew six 7 px pips (the look turned down in Pitch 2 fix round B, T1 look leftover 7). fitHeader counted
		-- the meter's least room in design px (K.HEADER_BLOCK_MIN), and at the window's 0.8 the kit's whole-px split (its gap
		-- rounded up to 2 px) left each box 7 px, a 3 px face under the kit's 4: no edge. Here the title and its count measure
		-- as Roblox measures them (measureLabelReal: FredokaOne's real widths; the mock's flat 0.5 em read "UNCOMMON PETS" at 24
		-- as 156 px against the font's 215.3, so the meter's room was never tight in this world), the kit's split is laid at
		-- the row's size (relayMeter), and on every group's tab each box is 8 screen px or more with its edge (no pips), and
		-- the title reads whole in its box, clear of the meter. 1024x768: 8 px edged on the base of this round (a control)
		for _, s in ipairs({ { 1080, 810 }, { 1024, 768 } }) do
			atGame(s[1], s[2], true, "idx rail meter", function(tag)
				local undo = measureLabelReal()
				local ok, err = pcall(function()
					feed({})
					openFresh("Uncommon")
					local P = parts()
					if not railStands(tag, P) then
						return
					end
					local bad, seen, uncommon = {}, {}, "-"
					for _, g in ipairs(shared("PetCatalog").IndexGroups()) do
						IC().Open(g.Id)
						KC.advance(0.5)
						local gt = P.Header and P.Header:FindFirstChild("GroupTitle")
						local track = P.Header and P.Header:FindFirstChild("Progress")
						local row = track and track:FindFirstChild("BlockRow")
						if row then
							relayMeter(row)
						end
						if not (gt and row and shown(gt) and shown(row)) then
							bad[#bad + 1] = g.Id .. ": no title or meter shown"
						else
							local n = row:GetAttribute("Count") or 0
							local small = {}
							for i = 1, n do
								local b = row:FindFirstChild("Block" .. i)
								if not b or b.AbsoluteSize.X < 8 - 0.01 or b.BackgroundTransparency >= 1 then
									small[#small + 1] = b and fmt("Block%d %.1f px%s", i, b.AbsoluteSize.X, b.BackgroundTransparency >= 1 and " without its edge" or "") or ("Block" .. i .. " missing")
								end
							end
							local ink = inkBox(gt)
							seen[#seen + 1] = fmt("%s %q at %s, %d boxes of %s px", g.Id, gt.Text, tostring(gt.TextSize), n, tostring(row:GetAttribute("BlockPx")))
							if g.Id == "Uncommon" then
								uncommon = seen[#seen]
							end
							if row:GetAttribute("Pips") == true or #small > 0 or n < 1 then
								bad[#bad + 1] = fmt("%s: %s%s", g.Id, row:GetAttribute("Pips") == true and "pips: " or "", table.concat(small, ", "))
							end
							if ink.R > rect(gt).R + 0.5 or ink.R > rect(row).X + 0.5 then
								bad[#bad + 1] = fmt("%s: the title %q ink to %.1f, its box to %.1f, the meter from %.1f", g.Id, gt.Text, ink.R, rect(gt).R, rect(row).X)
							end
						end
					end
					T.check(#bad == 0, tag .. ": on every group's tab the meter's boxes are 8 screen px or more with their edge (no pips), the title whole in its box and clear of them (" .. uncommon .. ")",
						table.concat(bad, " ;; ") .. " | " .. table.concat(seen, "; "))
				end)
				undo()
				if not ok then
					error(err, 0)
				end
			end)
		end
		-- the iPad mini with Roblox's Body measure (the pitch's 4%): the built row does not hold there in Roblox, the short words do
		atGame(1133, 744, true, "idx rail roblox body", function(tag)
			feed(REWARDS)
			robloxBody("Rare")
			local P = parts()
			if railStands(tag, P) then
				T.check(P.Rewards:GetAttribute("ShortWords") == true, tag .. ": with Body texts measured 4% wider (Roblox) the row has its short words (ShortWords)",
					tostring(P.Rewards:GetAttribute("ShortWords")))
				rowsHold(tag)
			end
		end)
		-- (decision 38) the pet card at 1024x768 beside the rail: every pet found, each one's card shows its rarity, element and
		-- role tags and its name whole inside the card without scrolling (the catalog's longest name among them); the card
		-- keeps its share of the window, so the grid's well keeps its height (its own line above)
		atGame(1024, 768, true, "idx rail card", function(tag)
			-- (fix round 1 after the Fable gate, minor 8) with fused pets too: a Rainbow copy (the longest card name, "Rainbow
			-- Frostling Penguin") and a Golden hybrid, the cards with the most tags (4 to 6, on two lines)
			feed({ all = true, tiers = { frostling_penguin = { Rainbow = 1 } },
				hybrids = { hcidxfused = { Body = "frostling_penguin", Style = "obsidian_phoenix", Tier = "Golden", Seed = 11 } } })
			open("Common")
			local P = parts()
			if not railStands(tag, P) then
				return
			end
			local PC = shared("PetCatalog")
			local longest, n, bad, few, arts = "", 0, {}, {}, 0
			for _, g in ipairs(PC.IndexGroups()) do
				IC().Open(g.Id)
				KC.advance(0.8)
				for _, def in ipairs(g.Pets) do
					local shownName = def.DisplayName or def.Name or def.Id
					if #shownName > #longest then
						longest = shownName
					end
					local tile = P.Holder:FindFirstChild("IndexPet_" .. def.Id, true)
					if tile then
						Mock.Click(tile)
						KC.advance(0.4)
						n = n + 1
						local ok, how, tags = cardWhole(P)
						if not ok then
							bad[#bad + 1] = fmt("%s: %s", def.Id, how)
						end
						if def.Role and #tags < 3 then
							few[#few + 1] = fmt("%s: %s", def.Id, table.concat(tags, ", "))
						end
						-- (Stormfang's art: the card's one picture there, whole inside the card's body)
						local art = P.Holder:FindFirstChild("ArtBanner", true)
						if art and shown(art) then
							arts = arts + 1
							local body = P.Holder:FindFirstChild("DetailBody", true)
							local view = P.Holder:FindFirstChild("View", true)
							if not (body and inside(rect(art), rect(body)) and not (view and shown(view))) then
								bad[#bad + 1] = fmt("%s: its art %s, the View shown %s, the body %s", def.Id, show(rect(art)), tostring(view and shown(view)), body and show(rect(body)) or "none")
							end
						end
					end
				end
			end
			T.check(n >= 30 and #bad == 0, tag .. fmt(": every pet's card (%d found, the longest name %q among them) shows its tags whole inside the card with the body at its top, and its name whole at 18", n, longest),
				table.concat(bad, " ;; ", 1, math.min(#bad, 4)) .. fmt(" (%d)", #bad))
			T.check(#few == 0, tag .. ": a pet with a role shows three tags or more (rarity, element, role)", table.concat(few, " ;; ", 1, math.min(#few, 4)))
			T.check(arts >= 1, tag .. fmt(": (setup) a card with Stormfang's art was among them (%d): it shows the art in the picture's place, whole inside the card", arts))
			-- (fix round 1 after the Fable gate, minor 8) the Fusions tab's cards: every fused pet's card whole as above, its
			-- tags 4 or more; the picture's height on each is read out (two tag lines: about 71 screen px)
			IC().Open("Fusions")
			KC.advance(0.8)
			local fused, fbad, fnames, views = 0, {}, {}, {}
			for _, d in ipairs(P.Well:GetDescendants()) do
				if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
					Mock.Click(d)
					KC.advance(0.4)
					fused = fused + 1
					local ok, how, tags = cardWhole(P)
					local dbody = P.Detail:FindFirstChild("DetailBody")
					local name = dbody and dbody:FindFirstChild("Name")
					fnames[#fnames + 1] = name and name.Text or d.Name
					local view = P.Holder:FindFirstChild("View", true)
					views[#views + 1] = fmt("%s %s tags, picture %s", fnames[#fnames], tostring(#tags), view and shown(view) and fmt("%.1f px", view.AbsoluteSize.Y) or "hidden")
					if not ok then
						fbad[#fbad + 1] = fmt("%s: %s", d.Name, how)
					elseif #tags < 4 then
						fbad[#fbad + 1] = fmt("%s: %d tags (%s)", d.Name, #tags, table.concat(tags, ", "))
					end
				end
			end
			T.check(fused >= 2 and #fbad == 0, tag .. fmt(": every fused pet's card (%d: %s) shows its 4 or more tags and its name whole inside the card, the body at its top (%s)", fused, table.concat(fnames, ", "), table.concat(views, "; ")),
				table.concat(fbad, " ;; ", 1, math.min(#fbad, 4)) .. " | " .. table.concat(views, "; "))
			-- (relayout's share: 0.34 of Main less 8 design px, as without the fit)
			local main = rect(P.Main)
			local k = scaleOf(P.Detail)
			local want = ((main.B - main.Y) / k * 0.34 - 8) * k
			T.check(math.abs((rect(P.Detail).B - rect(P.Detail).Y) - want) <= 1, tag .. ": the card keeps its share of the window (0.34 of Main less 8: the grid's well keeps its height)",
				fmt("card %s, want %.1f tall", show(rect(P.Detail)), want))
		end)
		-- same as today: the built rail at 1180x820 (iPad Air), the pitch's three states
		atGame(1180, 820, true, "idx rail same 1180", function(tag)
			asBase(tag, "rail_1180x820", threeTrees())
			local P = parts()
			if P.Groups and P.Groups:GetAttribute("Rail") == true then
				elementsWord(tag, P)
			end
		end)
		KC.flushErrors("hc_idx_rail")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_no_snap
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_no_snap = guarded("hc_idx_no_snap", function()
		for _, s in ipairs({ { 844, 390 }, { 640, 360 } }) do
			at(s[1], s[2], true, "idx no snap", function(tag)
				feed({ complete = { Common = true }, tiers = { pebble_pup = { Golden = 2 } } })
				open("Common")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local function still(what)
					T.check(math.abs(P.List.CanvasPosition.Y - 37) <= 0.5 and math.abs(P.List.CanvasPosition.X) <= 0.01,
						tag .. ": the rail put between two tabs (CanvasPosition.Y 37) is still there " .. what, tostring(P.List.CanvasPosition))
				end
				setCanvasY(P, 37)
				KC.advance(0.25)
				still("after 0.3 s")
				KC.advance(0.5)
				still("after 0.8 s")
				KC.advance(1.2)
				still("after 2 s")
				feed({ complete = { Common = true }, tiers = { pebble_pup = { Golden = 2 } } })
				still("after a ProfileSync")
				-- a claim's answer
				local before = #Mock.RemoteLog
				if P.Claim then
					Mock.Click(P.Claim)
				end
				KC.advance(0.3)
				T.check(#claimSends(before) == 1, tag .. ": (setup) Claim on Common sent IndexClaim", table.concat(claimSends(before), "; "))
				still("after the claim's send")
				feed({ complete = { Common = true }, claimed = { Common = true }, tiers = { pebble_pup = { Golden = 2 } } })
				still("after the claim's answer")
				-- the Fusions list rebuilding itself while it is shown
				IC().Open("Fusions")
				KC.advance(0.8)
				setCanvasY(P, 37)
				feed({ complete = { Common = true }, claimed = { Common = true }, tiers = { pebble_pup = { Golden = 2 }, maple_fox = { Golden = 1 } } })
				KC.advance(0.8)
				still("after the Fusions list rebuilds")
				-- a tap on a tab whole in view
				local G = railGeom(P)
				local whole, cutTab = nil, nil
				for _, t in ipairs(G.tabs) do
					local r = rect(t)
					if inside(r, G.list) and not whole and t.Name ~= "Group_Fusions" then
						whole = t
					elseif overlap(r, G.list) and not inside(r, G.list) and r.B > G.list.B then
						cutTab = t
					end
				end
				if T.check(whole ~= nil, tag .. ": (setup) a tab is whole in view") then
					Mock.Click(whole)
					KC.advance(0.8)
					still("after a tap on a tab that is whole in view (" .. whole.Name .. ")")
				end
				-- a tap on the cut tab at the foot: whole into view, and no further. (design read, Opus stand-in for Fable: 5b.2 (b)
				-- raised, this line changed in the same commit, not loosened) a downward reveal moves the rail by whole tabs: the
				-- view then starts on a whole tab at the padding, the next tab is cut as at the rail's top (or the rail is at its
				-- end), and one tab's step less would have left the tapped tab cut
				if T.check(cutTab ~= nil, tag .. ": (setup) a tab is cut by the rail's foot") then
					Mock.Click(cutTab)
					KC.advance(0.8)
					local r = rect(cutTab)
					local G2 = railGeom(P)
					local atEnd = P.List.CanvasPosition.Y >= G2.endY - 0.6
					local first = nil
					for _, t2 in ipairs(G2.tabs) do
						local r2 = rect(t2)
						if not first and r2.B > G2.list.Y + 0.01 then
							first = r2
						end
					end
					local onWhole = first ~= nil and math.abs(first.Y - (G2.list.Y + G2.padT)) <= 0.6
					local okCue, howCue = cueAtFoot(P, G2)
					local stepPx = (r.B - r.Y) + (IC().Metrics.RAIL_TAB_GAP or 0) * G2.k
					local further = r.B + stepPx <= G2.list.B + 0.01
					T.check(inside(r, rect(P.List)) and (atEnd or (onWhole and okCue and not further)),
						tag .. ": a tap on the cut tab at the foot (" .. cutTab.Name .. ") brings it whole into view by whole tabs and no further: the view starts on a whole tab at the padding, the next tab is cut as at the rail's top (or the rail is at its end), and one tab's step less would leave it cut",
						fmt("%s in %s; canvas %.1f (end %.1f); first tab in view %s; %s; one step less %s", show(r), show(rect(P.List)), P.List.CanvasPosition.Y, G2.endY,
							first and show(first) or "-", howCue, further and "still whole" or "cut"))
				end
				-- (fix round, the Opus pre-read's finding 1; 5b.2 "never a reset there", 15.6 point 3) a same-layout relayout keeps
				-- the rail where the player left it and only clamps it. Two such runs: an Open on the open window with no group
				-- named (it keeps the open group and reveals nothing), and the gui's size changed by 1 px (845 wide: the same
				-- layout). No group is named, so no reveal can hide a reset; the rail is put at 37 and 40 px past its end by hand
				local function selectedTab()
					for _, t in ipairs(tabs(P)) do
						if t:GetAttribute("Selected") == true then
							return t.Name
						end
					end
					return "none"
				end
				local function relaid(how)
					if how == "open" then
						IC().Open()
					else
						Mock.SetViewport(s[1] + 1, s[2])
					end
					KC.advance(0.5)
				end
				for _, how in ipairs({ "open", "nudge" }) do
					local what = (how == "open") and "Open() on the open window, no group named" or fmt("the gui's size changed by 1 px (%dx%d)", s[1] + 1, s[2])
					local openTab = selectedTab()
					setCanvasY(P, 37)
					relaid(how)
					T.check(P.Groups:GetAttribute("Rail") == true and selectedTab() == openTab, tag .. ": (setup) " .. what .. " keeps the rail and the open group",
						fmt("Rail %s, open %s then %s", tostring(P.Groups:GetAttribute("Rail")), openTab, selectedTab()))
					still("after a same-layout relayout: " .. what)
					if how == "nudge" then
						Mock.SetViewport(s[1], s[2])
						KC.advance(0.5)
						still(fmt("after the gui's size went back to %dx%d", s[1], s[2]))
					end
					setCanvasY(P, railGeom(P).endY + 40)
					relaid(how)
					local G2 = railGeom(P)
					local fus = tabByName(P, "Group_Fusions")
					T.check(math.abs(P.List.CanvasPosition.Y - G2.endY) <= 0.6 and math.abs(P.List.CanvasPosition.X) <= 0.01 and fus ~= nil and inside(rect(fus), rect(P.List)),
						tag .. ": the rail put 40 px past its end is clamped to its end by a same-layout relayout (" .. what .. "), Fusions whole in view",
						fmt("canvas %s, the end %.1f; Fusions %s, list %s", tostring(P.List.CanvasPosition), G2.endY, fus and show(rect(fus)) or "-", show(rect(P.List))))
					if how == "nudge" then
						Mock.SetViewport(s[1], s[2])
						KC.advance(0.5)
					end
				end
			end)
			-- (design read, Opus stand-in for Fable, gap 3) the Fusions tab with no fused pet, every new player's: an empty
			-- grid read as a changed group and moved the rail on an Open of the open window and on the ProfileSync that brings
			-- the first fused pet (5b.2: "an Open on an open window ... must not move the rail", "never by a data refresh")
			at(s[1], s[2], true, "idx no snap empty fusions", function(tag)
				feed({ complete = { Common = true } })
				open("Fusions")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local empty = P.Well and P.Well:FindFirstChild("FusionEmpty")
				T.check(empty ~= nil and shown(empty), tag .. ": (setup) Fusions open with no fused pet (the empty card shows)")
				local function still(what)
					T.check(math.abs(P.List.CanvasPosition.Y - 37) <= 0.5 and math.abs(P.List.CanvasPosition.X) <= 0.01,
						tag .. ": the rail put between two tabs (CanvasPosition.Y 37) is still there " .. what, tostring(P.List.CanvasPosition))
				end
				setCanvasY(P, 37)
				IC().Open()
				KC.advance(0.5)
				still("after Open() on the open window with no fused pet, no group named")
				setCanvasY(P, 37)
				feed({ complete = { Common = true }, tiers = { pebble_pup = { Golden = 1 } } })
				KC.advance(0.5)
				T.check(empty ~= nil and not shown(empty), tag .. ": (setup) the ProfileSync brought the first fused pet (the empty card is gone)")
				still("after the ProfileSync that brings the first fused pet")
			end)
		end
		-- positive control: the portrait strip still snaps to whole tabs (the base's snap lives, and it is the strip's alone)
		at(390, 844, true, "idx no snap strip", function(tag)
			feed(REWARDS)
			open("Common")
			local P = parts()
			T.check(P.Groups and P.Groups:GetAttribute("Rail") ~= true, tag .. ": (setup) portrait keeps the strip (no rail)")
			P.List.CanvasPosition = Vector2.new(37, 0)
			KC.advance(0.8)
			local view, cut = rect(P.List), {}
			for _, t in ipairs(tabs(P)) do
				local r = rect(t)
				if shown(t) and overlap(r, view) and not inside(r, view) then
					cut[#cut + 1] = t.Name .. " " .. show(r)
				end
			end
			T.check(math.abs(P.List.CanvasPosition.X - 37) > 0.5 and #cut == 0, tag .. ": (positive control) the strip put at X = 37 is on whole tabs 0.8 s later",
				tostring(P.List.CanvasPosition) .. " | " .. table.concat(cut, "; "))
		end)
		KC.flushErrors("hc_idx_no_snap")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_head
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_head = guarded("hc_idx_head", function()
		local Theme = shared("Theme")
		local function titleCheck(tag, P, wantCount)
			local t = P.Title
			local k = scaleOf(t)
			local text = Theme.Caps(t.Text)
			local w = realW(text, t.TextSize * k, t.Font)
			local tr, er = rect(t), rect(P.Elements)
			T.check(w + 4 <= (tr.R - tr.X) + 0.01 and tr.R <= er.X - 8 + 0.01, tag .. ": the title '" .. t.Text .. "' reads whole (its measured width and 4 px inside its box) and ends 8 px or more left of Elements",
				fmt("text %.1f in a box of %.1f; box ends %.1f, Elements at %.1f", w, tr.R - tr.X, tr.R, er.X))
			if wantCount ~= nil then
				local has = t.Text:upper():match("^PET INDEX %d+/%d+$") ~= nil -- (the Title role stores its capitals)
				T.check(has == wantCount and (has or t.Text:upper() == "PET INDEX"), tag .. (wantCount and ": the title has its count" or ": the title reads \"Pet Index\" (no count)"), t.Text)
			end
		end
		for _, s in ipairs(PHONES) do
			at(s[1], s[2], true, "idx head", function(tag)
				feed(REWARDS)
				open("Rare")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local E, X = P.Elements, P.Close
				if not T.check(E ~= nil and X ~= nil and shown(E), tag .. ": (setup) Elements and the X show") then
					return
				end
				T.check(E.Parent == P.Panel and not E:IsDescendantOf(P.Groups), tag .. ": Elements is a child of the panel's root, not of Groups", E.Parent and E.Parent:GetFullName() or "-")
				local er, xr = rect(E), rect(X)
				T.check((er.R - er.X) >= 44 - 0.01 and (er.B - er.Y) >= 44 - 0.01, tag .. ": Elements' box is 44 x 44 px or more", show(er))
				T.check(er.R <= xr.X - 8 + 0.01, tag .. ": Elements ends 8 px or more left of the X", fmt("Elements %s, X %s", show(er), show(xr)))
				T.check(math.abs(er.Y - xr.Y) <= 1 and math.abs(er.B - xr.B) <= 1, tag .. ": Elements' top and foot are within 1 px of the X's (one row of two blocks)",
					fmt("Elements %s, X %s", show(er), show(xr)))
				local lead = E:FindFirstChild("LeadIcon")
				local icon = nil
				for _, d in ipairs(E:GetDescendants()) do
					if d:GetAttribute("PixelIcon") == "swap" and shown(d) then
						icon = d
					end
				end
				if WORD_AT[s[1]] then
					T.check(E.Text == "Elements" and lead ~= nil and icon ~= nil, tag .. ": Elements carries its word and the swap icon", fmt("text %q, lead %s, icon %s", E.Text, tostring(lead ~= nil), tostring(icon ~= nil)))
				else
					T.check(E.Text == "" and icon ~= nil, tag .. ": Elements is the swap icon alone", fmt("text %q, icon %s", E.Text, tostring(icon ~= nil)))
				end
				titleCheck(tag, P, s[1] ~= 568)
				if s[1] == 568 or s[1] == 640 then
					-- the icon alone opens the chart; Esc comes back to the open Index
					Mock.Click(E)
					KC.advance(0.8)
					local win = P.Gui:FindFirstChild("Window_Elements", true)
					T.check(win ~= nil and shown(win), tag .. ": the icon opens the element chart")
					press("Escape")
					KC.advance(0.5)
					T.check(not (win and shown(win)) and IC().IsOpen() and shown(P.Holder), tag .. ": Esc closes the chart and comes back to the open Index",
						fmt("chart %s, open %s, window shown %s", tostring(win and shown(win)), tostring(IC().IsOpen()), tostring(shown(P.Holder))))
				end
				if s[1] == 640 then
					-- by measure: a title 1.3 times as wide gives its count up and still reads whole
					local ic = IC()
					local real = ic.Metrics.MEASURE
					ic.Metrics.MEASURE = function(text, size, font)
						return 1.3 * real(text, size, font)
					end
					local ok, err = pcall(function()
						ic.Open("Rare")
						KC.advance(0.8)
						local t = P.Title
						local k = scaleOf(t)
						local w = 1.3 * realW(Theme.Caps(t.Text), t.TextSize * k, t.Font)
						local tr = rect(t)
						T.check(t.Text:upper() == "PET INDEX" and w + 4 <= (tr.R - tr.X) + 0.01, tag .. ": by measure: with MEASURE at 1.3 x the count goes at 640x360 too and the title still reads whole",
							fmt("%q, %.1f px in %.1f", t.Text, w, tr.R - tr.X))
					end)
					ic.Metrics.MEASURE = real
					T.check(ok, tag .. ": the 1.3 x case ran", tostring(err))
					-- (design read, Opus stand-in for Fable, gap 6) the count is measured at its widest: FredokaOne's digits are not
					-- one width ("22/35" is 0.08 em wider than "35/35"). With every "2" made 40 design px wider by MEASURE, the title
					-- keeps its count only where its widest count reads whole, so the title shown reads whole by that measure
					local function twos(text)
						local _, n = tostring(text):gsub("2", "")
						return n
					end
					ic.Metrics.MEASURE = function(text, size, font)
						return real(text, size, font) + 40 * twos(text)
					end
					local ok2, err2 = pcall(function()
						ic.Open("Rare")
						KC.advance(0.8)
						local t = P.Title
						local k = scaleOf(t)
						local w = realW(Theme.Caps(t.Text), t.TextSize * k, t.Font) + 40 * k * twos(t.Text)
						local tr = rect(t)
						T.check(w + 4 <= (tr.R - tr.X) + 0.01, tag .. ": the count is measured at its widest: with every \"2\" 40 design px wider by MEASURE, the title shown still reads whole with 4 px to spare",
							fmt("%q, %.1f px in %.1f", t.Text, w, tr.R - tr.X))
					end)
					ic.Metrics.MEASURE = real
					T.check(ok2, tag .. ": the widest-count case ran", tostring(err2))
				end
			end)
		end
		KC.flushErrors("hc_idx_head")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_claim_row
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_claim_row = guarded("hc_idx_claim_row", function()
		local Theme = shared("Theme")
		local groups = shared("PetCatalog").IndexGroups()
		local all, claimedAll = {}, {}
		for _, g in ipairs(groups) do
			all[g.Id] = true
			claimedAll[g.Id] = true
		end
		-- (fix round, the Opus pre-read's finding 3) a fourth fixture: a Fusion Machine at home, so the Fusions tab's button reads
		-- "Fuse pets" (5b.2 names it among Claim's longer words; H_fitClaimRow sizes for it). The fifth state, "..." (a claim
		-- waiting for its answer), is a tap on a waiting reward's Claim, measured before the answer (below)
		-- (design read, Opus stand-in for Fable, gap 10) the Fusions tab's three how-to lines each have a fixture with no fused
		-- pet: Prestige 0 (the first state), Prestige 1 with no machine, and the machine
		local STATES = {
			{ "nothing to claim", {} },
			{ "a reward waiting", { complete = all } },
			{ "claimed", { claimed = claimedAll } },
			{ "Prestige 1 and no Fusion Machine", { home = { Level = 1, Prestige = 1, Stations = {} } } },
			{ "a Fusion Machine at home", { home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 } } } },
		}
		-- a text's lines at real widths, greedy as the engine wraps, at `sizePx` in `width` px: lines, every word fits
		local function wrapText(text, font, sizePx, width)
			local lines, line, ok = 1, "", true
			for word in tostring(text):gmatch("%S+") do
				if realW(word, sizePx, font) > width + 0.01 then
					ok = false
				end
				local try = (line == "") and word or (line .. " " .. word)
				if line ~= "" and realW(try, sizePx, font) > width + 0.01 then
					lines, line = lines + 1, word
				else
					line = try
				end
			end
			return lines, ok
		end
		-- where the Fusions line reads now: "row" (the reward row's Sub), "card" (the empty card's Body carrying the row's
		-- text), or "none"; and whether the row or the card could hold it whole, by this check's own measure: the row's box at
		-- its text size, as many lines as its height holds; the card's room (the well less the title's own text height with
		-- its 4 px of air, and the list's gap) at the smallest whole size of 14 screen px or more, in the Body's width
		local function fusionLine(P)
			local empty = P.Well and P.Well:FindFirstChild("FusionEmpty")
			local body = empty and empty:FindFirstChild("Body")
			local text = P.Sub and P.Sub.Text or ""
			local where = "none"
			if P.Sub and shown(P.Sub) then
				where = "row"
			elseif body and shown(body) and body.Text == text then
				where = "card"
			end
			local k = scaleOf(P.Sub)
			local pad = P.Sub:FindFirstChildOfClass("UIPadding")
			local rowW = P.Sub.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
			local rowSize = P.Sub.TextSize * k
			local rowLines, rowWords = wrapText(text, P.Sub.Font, rowSize, rowW)
			local rowHolds = rowSize >= 14 - 0.01 and rowWords and rowLines * rowSize <= P.Sub.AbsoluteSize.Y + 0.5
			local cardHolds = false
			if empty and shown(empty) and body then
				local title = empty:FindFirstChild("Title")
				local list = empty:FindFirstChildOfClass("UIListLayout")
				local room = rect(P.Well).B - rect(P.Well).Y - (title and (title.TextSize + 4) * k or 0) - (list and list.Padding.Offset * k or 0)
				local size = math.ceil(14 / k - 0.001) * k
				local cardLines, cardWords = wrapText(text, body.Font, size, body.AbsoluteSize.X)
				cardHolds = cardWords and cardLines * size <= room + 0.5
			end
			return where, rowHolds, cardHolds, text
		end
		local function green(c)
			return c and c.G > c.R + 0.2 and c.G > c.B + 0.2
		end
		local function faceOf(b)
			if b.BackgroundTransparency < 0.5 then
				return b.BackgroundColor3
			end
			local face = b:FindFirstChild("Face", true)
			return face and face:IsA("GuiObject") and face.BackgroundTransparency < 0.5 and face.BackgroundColor3 or nil
		end
		for _, s in ipairs(PHONES) do
			at(s[1], s[2], true, "idx claim row", function(tag)
				feed({})
				open("Rare")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local K = IC().Metrics
				local bad, seen, fusionMiss = {}, {}, {}
				-- one row, measured as shown now: `where` names the state and the group
				local function measureRow(where, gid)
					local c = P.Claim
					seen[c.Text] = true
					local k = scaleOf(c)
					local cr = rect(c)
					if not (shown(c) and (cr.B - cr.Y) >= 44 - 0.01 and (cr.R - cr.X) >= 88 - 0.01 and inside(cr, rect(P.Rewards))) then
						bad[#bad + 1] = where .. ": Claim " .. show(cr)
					end
					local pad = c:FindFirstChildOfClass("UIPadding")
					local inner = (cr.R - cr.X) - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
					local tw = realW(c.Text, c.TextSize * k, c.Font)
					if c.TextSize * k < 14 - 0.01 or tw > inner + 0.01 or c.TextScaled then
						bad[#bad + 1] = fmt("%s: Claim's %q %.1f px in %.1f at %.1f px", where, c.Text, tw, inner, c.TextSize * k)
					end
					local wantW = (s[1] == 568) and K.CLAIM_W_SLIM or 150
					if type(wantW) ~= "number" or math.abs((cr.R - cr.X) - wantW * k) > 0.5 then
						bad[#bad + 1] = fmt("%s: Claim %.1f px wide, want %s design px", where, cr.R - cr.X, tostring(wantW))
					end
					if gid ~= "Fusions" then
						if shown(P.Amount) then
							local ink = inkBox(P.Amount)
							if ink.R > cr.X - 6 + 0.01 then
								bad[#bad + 1] = fmt("%s: the amount %q ends %.1f, Claim at %.1f", where, P.Amount.Text, ink.R, cr.X)
							end
						end
					else
						-- (design read, Opus stand-in for Fable, gap 10: 5b.3 point 2's "two lines at most" became "the lines its box
						-- holds", the rule changed with this line in the same commit; the base itself draws three in this row) the
						-- line reads whole: every word in its box, its lines within the box's height, at 14 px or more
						if shown(P.Sub) then
							local lines, widest, room = wrapped(P.Sub)
							local tall = lines * P.Sub.TextSize * scaleOf(P.Sub) * (tonumber(P.Sub.LineHeight) or 1)
							if widest > room + 0.5 or P.Sub.TextSize * scaleOf(P.Sub) < 14 - 0.01 or tall > P.Sub.AbsoluteSize.Y + 0.5 or not inside(rect(P.Sub), rect(P.Rewards)) then
								bad[#bad + 1] = fmt("%s: the Fusions line %d lines, widest %.1f in %.1f, %.1f tall in %.1f", where, lines, widest, room, tall, P.Sub.AbsoluteSize.Y)
							end
						end
						-- (gap 10) with no fused pet the line reads whole in the row or in the empty card, wherever either can hold it;
						-- and with no machine yet (the button reads "My Home": the Prestige 0 and Prestige 1 lines) at every phone size
						-- (5b.3 point 2, as ruled)
						local empty = P.Well and P.Well:FindFirstChild("FusionEmpty")
						if empty and shown(empty) then
							local at, rowHolds, cardHolds, text = fusionLine(P)
							if (rowHolds or cardHolds or P.Claim.Text == "My Home") and at == "none" then
								fusionMiss[#fusionMiss + 1] = fmt("%s: %q shows nowhere (the row could hold it: %s, the card: %s)", where, text, tostring(rowHolds), tostring(cardHolds))
							end
						end
						-- (found in task 4's renders: "No fused pets yet" ran out of the narrowed well at 568x320) the empty
						-- card's shown words read whole: each word inside its label by measure, one line unless the label
						-- wraps, as tall as its box holds, at 14 px or more, the label inside the well
						local empty = P.Well and P.Well:FindFirstChild("FusionEmpty")
						if empty and shown(empty) then
							for _, d in ipairs(empty:GetChildren()) do
								if d:IsA("TextLabel") and shown(d) and d.Text ~= "" then
									local lines, widest, room = wrapped(d)
									local size = d.TextSize * scaleOf(d)
									local tall = lines * size * (tonumber(d.LineHeight) or 1)
									if widest > room + 0.5 or (lines > 1 and not d.TextWrapped) or tall > d.AbsoluteSize.Y + 0.5 or size < 14 - 0.01 or not inside(rect(d), rect(P.Well)) then
										bad[#bad + 1] = fmt("%s: the empty card's %s %q %d line(s), widest %.1f in %.1f, %.1f tall in %.1f, at %.1f px", where, d.Name, d.Text, lines, widest, room, tall, d.AbsoluteSize.Y, size)
									end
								end
							end
						end
					end
					local greens = {}
					for _, d in ipairs(P.Gui:GetDescendants()) do
						if d:IsA("GuiButton") and shown(d) and green(faceOf(d)) then
							greens[#greens + 1] = d.Name
						end
					end
					if not (#greens == 0 or (#greens == 1 and greens[1] == "Claim")) then
						bad[#bad + 1] = where .. ": greens " .. table.concat(greens, ", ")
					end
				end
				for _, st in ipairs(STATES) do
					feed(st[2])
					for _, gid in ipairs((function()
						local ids = {}
						for _, g in ipairs(groups) do
							ids[#ids + 1] = g.Id
						end
						ids[#ids + 1] = "Fusions"
						return ids
					end)()) do
						IC().Open(gid)
						KC.advance(0.5)
						measureRow(fmt("%s / %s", st[1], gid), gid)
					end
				end
				T.check(seen["Fuse pets"] == true, tag .. ": (setup) with a Fusion Machine at home the Fusions tab's button reads \"Fuse pets\"")
				T.check(#fusionMiss == 0, tag .. ": with no fused pet the Fusions line reads whole in the row or in the empty card, wherever either can hold it, and with no machine yet (Prestige 0, Prestige 1) at every phone size",
					table.concat(fusionMiss, " ;; ", 1, math.min(#fusionMiss, 4)) .. fmt(" (%d)", #fusionMiss))
				-- (design read, gap 2's second half) a same-layout relayout (the gui 1 px wider, then back) leaves the Fusions line
				-- where it was: relayout hid it on every run of a short window until the next data refresh
				feed({})
				IC().Open("Fusions")
				KC.advance(0.5)
				local where0 = fusionLine(P)
				Mock.SetViewport(s[1] + 1, s[2])
				KC.advance(0.5)
				local where1 = fusionLine(P)
				Mock.SetViewport(s[1], s[2])
				KC.advance(0.5)
				local where2 = fusionLine(P)
				T.check(where0 ~= "none" and where1 == where0 and where2 == where0, tag .. ": a same-layout relayout (the gui 1 px wider, then back) leaves the Fusions line where it was (Prestige 0, no fused pet)",
					fmt("before %s, 1 px wider %s, back %s", where0, where1, where2))
				-- the fifth state: a tap on a waiting reward's Claim, measured before the answer ("..."); the claim then times out
				feed({ complete = all })
				IC().Open("Common")
				KC.advance(0.5)
				local before = #Mock.RemoteLog
				Mock.Click(P.Claim)
				KC.advance(0.1)
				T.check(#claimSends(before) == 1 and P.Claim.Text == "...", tag .. ": (setup) a tap on Common's waiting reward sends IndexClaim and Claim reads \"...\" before the answer",
					fmt("%d sends, Claim %q", #claimSends(before), P.Claim.Text))
				measureRow("a claim waiting for its answer / Common", "Common")
				KC.advance((K.CLAIM_TIMEOUT or 5) + 0.5)
				T.check(#bad == 0, tag .. ": in every state (nothing to claim, a reward waiting, claimed, a Fusion Machine at home, a claim waiting for its answer) and on every group and Fusions: Claim 44 px tall and 88 wide or more, its word whole at 14 px or more, "
					.. (s[1] == 568 and "K.CLAIM_W_SLIM" or "150") .. " wide; the amount's ink 6 px or more left of Claim; the Fusions line whole or not shown; the empty Fusions card's words whole in the well; the one green is Claim",
					table.concat(bad, " ;; ", 1, math.min(#bad, 6)) .. fmt(" (%d)", #bad))
			end)
		end
		-- (Fable gate 1 round 1) the rail's floor on touch landscape windows: 800x600 (the gate's red: the title into its
		-- meter, the amount and its caption under Claim), 853x533 and 900x600 (the amount and caption 2 to 4 px from Claim),
		-- 960x540 (the caption at 13.6 px), 1024x768 (the line under the amount and the Fusions line past their box), 480x320
		-- (a short window under the one-line row's measure: the amount cut by Claim), 1180x820 (the Fusions machine line in five
		-- lines and "Discover all 6 Uncommon pets" in three) and 1366x1024. At each either the rail does not stand or the centre
		-- holds its rows (rowsHold); control: the rail stands at 1366x1024 (the floor is no "never" on a touch tablet)
		local touchStood = {}
		for _, s in ipairs({ { 800, 600 }, { 853, 533 }, { 900, 600 }, { 960, 540 }, { 1024, 768 }, { 480, 320 }, { 1180, 820 }, { 1366, 1024 } }) do
			at(s[1], s[2], true, "idx claim floor", function(tag)
				feed(REWARDS)
				open("Rare")
				touchStood[s[1]] = rowsHold(tag)
			end)
		end
		T.check(touchStood[1366] == true, "idx claim floor: (control) the rail stands at 1366x1024 on touch")
		-- (hc-indexrail, decision 26 C) the short words where the narrow form is used (the row's ShortWords): at 1024x768 and
		-- 1080x810 by real widths, at 1133x744 with Roblox's Body measure. The line reads exactly the short words in each state
		-- (nothing to claim: "<n> more to find!"; a reward waiting; claimed; a claim waiting for its answer; the Fusions tab's
		-- three how-to lines), whole in its box by real widths and with Body texts 4% wider (the pitch's margin); Claim on touch
		-- 150 x 56 design px or more (120 x 44.8 screen px at the window's 0.8: the plan's "120x45" rounded; 44 the touch floor)
		local SHORT_FUSION = {
			Prestige = "Reach Prestige 1 at home to unlock fusing!",
			Build = "Build the Fusion Machine at home!",
			Machine = "Fuse 3 copies for Golden, 3 Golden for Rainbow, or mix two pets!",
		}
		for _, s in ipairs({ { 1024, 768, false }, { 1080, 810, false }, { 1133, 744, true } }) do
			atGame(s[1], s[2], true, "idx claim short", function(tag)
				feed({})
				if s[3] then
					robloxBody("Rare")
					tag = tag .. " (Roblox's Body measure)"
				else
					open("Rare")
				end
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				if not T.check(P.Rewards:GetAttribute("ShortWords") == true, tag .. ": (setup) the row has its short words here (ShortWords)", tostring(P.Rewards:GetAttribute("ShortWords"))) then
					return
				end
				local wrong, cut, claim = {}, {}, {}
				local function look(where, want)
					if P.Sub.Text ~= want or not shown(P.Sub) then
						wrong[#wrong + 1] = fmt("%s: %q (shown %s), want %q", where, P.Sub.Text, tostring(shown(P.Sub)), want)
					end
					local k = scaleOf(P.Sub)
					local fit = math.max(1, math.floor(P.Sub.AbsoluteSize.Y / (P.Sub.TextSize * k) + 1e-6))
					local l1, ok1 = linesAt(P.Sub, 1)
					local l2, ok2 = linesAt(P.Sub, ROBLOX_BODY)
					if not (ok1 and ok2 and l1 <= fit and l2 <= fit and inside(rect(P.Sub), rect(P.Rewards))) then
						cut[#cut + 1] = fmt("%s: %q %d / %d lines (real / 4%% wider) in %d", where, P.Sub.Text, l1, l2, fit)
					end
					local cr = rect(P.Claim)
					if (cr.R - cr.X) < 120 - 0.01 or (cr.B - cr.Y) < 44.8 - 0.01 then
						claim[#claim + 1] = fmt("%s: Claim %s", where, show(cr))
					end
				end
				local groups = shared("PetCatalog").IndexGroups()
				local all = {}
				for _, g in ipairs(groups) do
					all[g.Id] = true
				end
				local State = client("State")
				for _, st in ipairs({ { "nothing to claim", {} }, { "a reward waiting", { complete = all } }, { "claimed", { claimed = all } } }) do
					feed(st[2])
					for _, g in ipairs(groups) do
						IC().Open(g.Id)
						KC.advance(0.5)
						local found = 0
						for _, def in ipairs(g.Pets) do
							if State.IsDiscovered(def.Id) then
								found = found + 1
							end
						end
						local want = (st[1] == "claimed" and "Reward claimed!") or (found >= #g.Pets and "All found. Claim it!") or fmt("%d more to find!", #g.Pets - found)
						look(st[1] .. " / " .. g.Id, want)
					end
				end
				feed({ complete = all })
				IC().Open("Common")
				KC.advance(0.5)
				Mock.Click(P.Claim)
				KC.advance(0.1)
				look("a claim waiting for its answer / Common", "Claiming...")
				KC.advance(5.5)
				for _, st in ipairs({ { "Prestige", {} }, { "Build", { home = { Level = 1, Prestige = 1, Stations = {} } } }, { "Machine", { home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 } } } } }) do
					feed(st[2])
					IC().Open("Fusions")
					KC.advance(0.5)
					look("Fusions / " .. st[1], SHORT_FUSION[st[1]])
				end
				T.check(#wrong == 0, tag .. ": the line reads exactly the short words in every state ('<n> more to find!', 'All found. Claim it!', 'Reward claimed!', 'Claiming...', the three Fusions lines)",
					table.concat(wrong, " ;; ", 1, math.min(#wrong, 4)) .. fmt(" (%d)", #wrong))
				T.check(#cut == 0, tag .. ": the line reads whole in its box, by real widths and with Body texts 4% wider", table.concat(cut, " ;; ", 1, math.min(#cut, 4)) .. fmt(" (%d)", #cut))
				T.check(#claim == 0, tag .. ": Claim is 120 x 44.8 screen px or more in every state", table.concat(claim, " ;; ", 1, math.min(#claim, 4)))
			end)
		end
		-- same as base: a tap on the green Claim sends IndexClaim once with the group's id (recorded on the base, whatever the
		-- setup line says)
		at(844, 390, true, "idx claim send", function(tag)
			feed({ complete = { Common = true } })
			open("Common")
			local P = parts()
			local before = #Mock.RemoteLog
			if T.check(P.Claim ~= nil and shown(P.Claim), tag .. ": (setup) Claim shows") then
				Mock.Click(P.Claim)
				KC.advance(0.3)
			end
			asBase(tag, "claim_send", claimSends(before))
		end)
		KC.flushErrors("hc_idx_claim_row")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_marker
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_marker = guarded("hc_idx_marker", function()
		local Theme = shared("Theme")
		local function iconsOf(m)
			local have = {}
			for _, d in ipairs(m and m:GetDescendants() or {}) do
				local n = d:GetAttribute("PixelIcon")
				if n and shown(d) then
					have[n] = true
				end
			end
			return have
		end
		local function states(P)
			return P.Up ~= nil and shown(P.Up), P.Down ~= nil and shown(P.Down)
		end
		-- (fix round, the Opus pre-read's finding 2) the marker's two icons as they draw: PixelIcon puts an 18 px icon's cells on
		-- whole screen px (2 px cells under the phone's 0.8 window: 18 screen px, not 14.4), so their boxes say nothing; their
		-- drawn cells (the R frames, the token's hard shadow too, or a sheet's art) are what the player sees
		local function cellsOf(icon)
			local box = nil
			for _, c in ipairs(icon and icon:GetChildren() or {}) do
				if c:IsA("GuiObject") and shown(c) and c.AbsoluteSize.X > 0 and c.AbsoluteSize.Y > 0 then
					local r = rect(c)
					box = box and { X = math.min(box.X, r.X), Y = math.min(box.Y, r.Y), R = math.max(box.R, r.R), B = math.max(box.B, r.B) } or r
				end
			end
			return box
		end
		local function drawnClean(tag, m, arrowName)
			local token, arrow = nil, nil
			for _, d in ipairs(m:GetChildren()) do
				local n = d:GetAttribute("PixelIcon")
				if n == "token" then
					token = d
				elseif n == arrowName then
					arrow = d
				end
			end
			local tr, ar = cellsOf(token), cellsOf(arrow)
			local box = rect(m)
			local lip = m:FindFirstChild("Lip")
			local face = { X = box.X, Y = box.Y, R = box.R, B = (lip and shown(lip)) and rect(lip).Y or box.B }
			local cell = (token and tonumber(token:GetAttribute("CellPx"))) or 2
			local apart = tr ~= nil and ar ~= nil and (ar.X >= tr.R + cell - 0.05 or tr.X >= ar.R + cell - 0.05)
			T.check(apart and inside(tr, face, 0.05) and inside(ar, face, 0.05),
				tag .. ": " .. m.Name .. "'s token and arrow draw inside the block's face above its lip, a cell or more apart (their whole-px cells, the token's shadow too)",
				fmt("token cells %s, arrow cells %s, face %s, a cell %s px", show(tr), show(ar), show(face), tostring(cell)))
		end
		for _, s in ipairs({ { 568, 320 }, { 640, 360 }, { 844, 390 } }) do
			at(s[1], s[2], true, "idx marker", function(tag)
				feed({ complete = { Common = true } })
				open("Rare")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local k = scaleOf(P.List)
				local G0 = railGeom(P)
				local endY = G0.endY
				local lane = rect(P.List).R - P.List.ScrollBarThickness * k
				-- the tabs' column's middle (a tab's box, from the rects)
				local t1 = G0.tabs[1] and rect(G0.tabs[1])
				local colMid = t1 and (t1.X + t1.R) / 2 or 0
				-- Common waits, the rail at its end: the up marker
				setCanvasY(P, endY)
				local up, down = states(P)
				if T.check(up and not down, tag .. ": a reward waits on Common and the rail is at its end: RewardUp shows, RewardDown does not",
					fmt("up %s, down %s", tostring(up), tostring(down))) then
					local r, g = rect(P.Up), rect(P.Groups)
					local have = iconsOf(P.Up)
					T.check(inside(r, g) and math.abs(r.Y - (rect(P.List).Y + 2 * k)) <= 0.6 and r.R <= lane + 0.5 and math.abs((r.X + r.R) / 2 - colMid) <= 1,
						tag .. ": RewardUp sits 2 px inside the rail's top, whole inside the rail, centred on the tabs' column, clear of the bar",
						fmt("%s in %s, the column's middle %.1f, lane from %.1f", show(r), show(g), colMid, lane))
					T.check(have.token and have.arrowup and P.Up.BackgroundColor3 == Theme.Sign.Gold, tag .. ": RewardUp is the token and the up arrow on the gold block",
						fmt("token %s, arrowup %s, face %s", tostring(have.token), tostring(have.arrowup), tostring(P.Up.BackgroundColor3)))
					drawnClean(tag, P.Up, "arrowup")
				end
				-- the marker takes no input: a child of Groups, no button in it, Active false on every part; the tab under it opens
				local buttons, active = {}, {}
				for _, m in ipairs({ P.Up, P.Down }) do
					if m then
						if m:IsA("GuiButton") then
							buttons[#buttons + 1] = m.Name
						end
						if m.Active then
							active[#active + 1] = m.Name
						end
						for _, d in ipairs(m:GetDescendants()) do
							if d:IsA("GuiButton") then
								buttons[#buttons + 1] = d.Name
							end
							if d:IsA("GuiObject") and d.Active then
								active[#active + 1] = d.Name
							end
						end
					end
				end
				T.check(P.Up ~= nil and P.Down ~= nil and P.Up.Parent == P.Groups and P.Down.Parent == P.Groups and #buttons == 0 and #active == 0,
					tag .. ": the markers take no input: children of Groups (not of the list), no GuiButton in them, Active false on every part",
					fmt("buttons %s; active %s", table.concat(buttons, ","), table.concat(active, ",")))
				if up then
					local r = rect(P.Up)
					local cx, cy = (r.X + r.R) / 2, (r.Y + r.B) / 2
					local under = nil
					for _, t in ipairs(tabs(P)) do
						local tr = rect(t)
						if cx >= tr.X and cx <= tr.R and cy >= tr.Y and cy <= tr.B then
							under = t
						end
					end
					if T.check(under ~= nil, tag .. ": (setup) a tab lies under the marker's centre") then
						Mock.Click(under)
						KC.advance(0.5)
						T.check(under:GetAttribute("Selected") == true, tag .. ": the tab under the marker (" .. under.Name .. ") still opens its group by a tap")
						IC().Open("Rare")
						KC.advance(0.5)
						setCanvasY(P, endY)
					end
				end
				-- the reward is claimed: its marker gone on the next step
				feed({ complete = { Common = true }, claimed = { Common = true } })
				up, down = states(P)
				T.check(not up and not down, tag .. ": the reward claimed, its marker is gone on the next step", fmt("up %s, down %s", tostring(up), tostring(down)))
				-- nothing waits: none, at the end and at the top
				setCanvasY(P, 0)
				up, down = states(P)
				T.check(not up and not down, tag .. ": nothing waits: no marker", fmt("up %s, down %s", tostring(up), tostring(down)))
				-- Mythic waits, the rail at its top: the down marker
				feed({ complete = { Mythic = true } })
				setCanvasY(P, 0)
				up, down = states(P)
				if T.check(down and not up, tag .. ": a reward waits on Mythic and the rail is at its top: RewardDown shows, RewardUp does not",
					fmt("up %s, down %s", tostring(up), tostring(down))) then
					local r = rect(P.Down)
					local have = iconsOf(P.Down)
					T.check(inside(r, rect(P.Groups)) and math.abs(r.B - (rect(P.List).B - 2 * k)) <= 0.6 and r.R <= lane + 0.5 and math.abs((r.X + r.R) / 2 - colMid) <= 1
						and have.token and have.arrowdown and P.Down.BackgroundColor3 == Theme.Sign.Gold,
						tag .. ": RewardDown sits 2 px inside the rail's foot, whole, centred on the tabs' column, clear of the bar: the token and the down arrow on the gold block",
						fmt("%s, the column's middle %.1f, token %s, arrowdown %s", show(r), colMid, tostring(have.token), tostring(have.arrowdown)))
					drawnClean(tag, P.Down, "arrowdown")
				end
				-- the state one step after the canvas moves: Mythic's chip whole in view -> none
				local my = tabByName(P, "Group_Mythic")
				local chip = my and my:FindFirstChild("Reward")
				if chip then
					local cr = rect(chip)
					setCanvasY(P, math.max(0, cr.B - rect(P.List).B + 4 * k))
					up, down = states(P)
					T.check(inside(rect(chip), rect(P.List)) and not up and not down, tag .. ": the reward's chip whole in view: no marker (one step after the canvas moved)",
						fmt("chip %s, list %s, up %s, down %s", show(rect(chip)), show(rect(P.List)), tostring(up), tostring(down)))
					-- the chip cut by the rail's foot: the down marker shows
					cr = rect(chip)
					local mid = (cr.Y + cr.B) / 2
					setCanvasY(P, P.List.CanvasPosition.Y + (mid - rect(P.List).B))
					up, down = states(P)
					T.check(down and not up, tag .. ": the reward's chip cut by the rail's foot: that edge's marker shows", fmt("chip %s, list %s, up %s, down %s",
						show(rect(chip)), show(rect(P.List)), tostring(up), tostring(down)))
				end
				-- both wait (Common and Secret) and the rail stands in the middle: both show
				feed({ complete = { Common = true, Secret = true } })
				setCanvasY(P, 0)
				local G = railGeom(P)
				setCanvasY(P, G.endY / 2)
				up, down = states(P)
				T.check(up and down, tag .. ": rewards wait on Common and Secret and the rail stands in the middle: both markers show", fmt("up %s, down %s, canvas %.1f", tostring(up), tostring(down), G.endY / 2))
				-- the chip cut by the rail's top: the up marker
				feed({ complete = { Common = true } })
				setCanvasY(P, 0)
				local cm = tabByName(P, "Group_Common")
				local cc = cm and cm:FindFirstChild("Reward")
				if cc then
					local cr = rect(cc)
					setCanvasY(P, (cr.Y + cr.B) / 2 - rect(P.List).Y)
					up, down = states(P)
					T.check(up and not down, tag .. ": the reward's chip cut by the rail's top: the up marker shows", fmt("chip %s, list %s", show(rect(cc)), show(rect(P.List))))
				end
				setCanvasY(P, 0)
			end)
		end
		-- never on the portrait strip, never where all eight tabs fit
		for _, s in ipairs({ { 390, 844, true }, { 1280, 720, false } }) do
			at(s[1], s[2], s[3], "idx marker none", function(tag)
				feed({ complete = { Common = true, Secret = true } })
				open("Rare")
				local P = parts()
				if P.List then
					for _, y in ipairs({ 0, 200 }) do
						P.List.CanvasPosition = Vector2.new(P.List.ScrollingDirection == Enum.ScrollingDirection.X and y or 0, P.List.ScrollingDirection == Enum.ScrollingDirection.X and 0 or y)
						KC.advance(0.1)
						T.check(not (P.Up and shown(P.Up)) and not (P.Down and shown(P.Down)), tag .. fmt(": no reward marker (canvas %d)", y))
					end
				end
			end)
		end
		KC.flushErrors("hc_idx_marker")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_more_below
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_more_below = guarded("hc_idx_more_below", function()
		-- (design read, Opus stand-in for Fable, gap 9: the cut tab shows its name down to its baseline, K.RAIL_TAB_GROW 15)
		-- 667x375 and 812x375 (a 270 design px rail): 66, three whole tabs and 48 of the fourth, its name whole and its pips cut
		local EXPECT = { ["568x320"] = 67, ["640x360"] = 61, ["667x375"] = 66, ["740x360"] = 61, ["812x375"] = 66, ["844x390"] = 56, ["896x414"] = 61, ["932x430"] = 56 }
		local cases = {}
		for _, s in ipairs(PHONES) do
			cases[#cases + 1] = s
		end
		for hgt = 320, 450, 10 do
			cases[#cases + 1] = { 844, hgt }
		end
		cases[#cases + 1] = { 844, 453 }
		-- (design read, gap 9) a rail inside the band (207 to 214 design px) where the name rule has no answer under a grow of
		-- 12: 327 px tall gives a 210 design px rail (the sweep's 330 gives 214, just past it)
		cases[#cases + 1] = { 844, 327 }
		for _, s in ipairs(cases) do
			at(s[1], s[2], true, "idx more below", function(tag)
				feed(REWARDS)
				open("Common")
				local P = parts()
				if not railStands(tag, P) then
					return
				end
				local K = IC().Metrics
				setCanvasY(P, 0)
				local G = railGeom(P)
				local k = G.k
				local list = G.list
				-- the tabs' heights: all one, in [base, base + grow], 44 px or more
				local hs = {}
				local same = true
				for i, t in ipairs(G.tabs) do
					hs[i] = t.AbsoluteSize.Y / k
					same = same and math.abs(hs[i] - hs[1]) < 0.01
				end
				local h = hs[1] or 0
				local base = K.TOUCH_H
				local grow = K.RAIL_TAB_GROW
				T.check(same and type(grow) == "number" and h >= base - 0.01 and h <= base + grow + 0.01 and h * k >= 44 - 0.01,
					tag .. fmt(": all eight tabs one height (%.1f design px), from the base %s to the base + K.RAIL_TAB_GROW %s, 44 px or more", h, tostring(base), tostring(grow)), table.concat(hs, ", "))
				if EXPECT[s[1] .. "x" .. s[2]] then
					T.check(math.abs(h - EXPECT[s[1] .. "x" .. s[2]]) < 0.01, tag .. fmt(": the tabs are %d design px tall (5b.2's expected height)", EXPECT[s[1] .. "x" .. s[2]]), fmt("%.1f", h))
				end
				-- the gap: the same for all, K.RAIL_TAB_GAP, never under the drawn edge; the first tab that far or more under the top
				local gaps, gapOk = {}, true
				local edgeMax = 0
				for i, t in ipairs(G.tabs) do
					local e = t:FindFirstChild("SignEdge")
					edgeMax = math.max(edgeMax, e and e.Thickness * k or 0)
					if i > 1 then
						gaps[#gaps + 1] = rect(t).Y - rect(G.tabs[i - 1]).B
					end
				end
				for _, gp in ipairs(gaps) do
					gapOk = gapOk and type(K.RAIL_TAB_GAP) == "number" and math.abs(gp - K.RAIL_TAB_GAP * k) <= 0.05 and gp >= edgeMax - 0.01
				end
				local firstTop = G.tabs[1] and (rect(G.tabs[1]).Y - list.Y) or 0
				T.check(gapOk and firstTop >= edgeMax - 0.01, tag .. ": every gap between two tabs' boxes is K.RAIL_TAB_GAP and no less than the drawn edge; the first tab's top that far or more under the list's top",
					fmt("gaps %s; edge %.1f px; first tab %.1f px under the top", table.concat((function()
						local o = {}
						for i, gp in ipairs(gaps) do
							o[i] = fmt("%.2f", gp)
						end
						return o
					end)(), " "), edgeMax, firstTop))
				local okBar, howBar = barIsKits(P)
				if G.content > G.view + 0.5 then
					-- exactly one tab crosses the foot, 12 px or more of it shown and hidden
					local crossing = {}
					for _, t in ipairs(G.tabs) do
						local r = rect(t)
						if r.Y < list.B - 0.01 and r.B > list.B + 0.01 then
							crossing[#crossing + 1] = { t.Name, list.B - r.Y, r.B - list.B }
						end
					end
					local c = crossing[1]
					T.check(#crossing == 1 and c[2] >= 12 - 0.01 and c[3] >= 12 - 0.01, tag .. ": the rail at its top: exactly one tab crosses its foot, 12 px or more of it shown and 12 or more hidden",
						#crossing == 1 and fmt("%s: %.1f shown, %.1f hidden", c[1], c[2], c[3]) or fmt("%d tabs cross the foot", #crossing))
					-- (design read, gap 9: the 12/12 cut sliced "Legendary" across its letters at 667x375 and 812x375, the look the
					-- lane's Gemini consult called a clipping bug) the cut tab's name label is in view down to its baseline: its
					-- top plus its text size
					local okName, howName = cueAtFoot(P, G)
					T.check(okName, tag .. ": the rail at its top: the cut tab's name label is in view down to its baseline (its top plus its text size)", howName)
					-- the smallest such height: the rule worked out again from the list's height for every whole height below; the
					-- name's foot in design px is read off the tabs (the label's top in its tab plus its text size)
					local L = G.view / k
					local pad = (P.Pad and P.Pad.PaddingTop.Offset or 0)
					local gap = K.RAIL_TAB_GAP or 0
					local peek = 12 / k
					local nameFoot = 0
					for _, t in ipairs(G.tabs) do
						local nm = t:FindFirstChild("GroupName", true)
						if nm then
							nameFoot = math.max(nameFoot, (rect(nm).Y - rect(t).Y) / k + nm.TextSize)
						end
					end
					local function holds(hh)
						for i = 0, #G.tabs - 1 do
							local top = pad + i * (hh + gap)
							if top < L and top + hh > L then
								return L - top >= math.max(peek, nameFoot) - 1e-6 and top + hh - L >= peek - 1e-6
							end
						end
						return false
					end
					local smaller = {}
					for hh = base, math.floor(h + 0.5) - 1 do
						if holds(hh) then
							smaller[#smaller + 1] = tostring(hh)
						end
					end
					T.check(#smaller == 0, tag .. ": it is the smallest height that meets the rule (each whole height from the base up to it breaks it)", "would hold at " .. table.concat(smaller, ", "))
					T.check(okBar, tag .. ": the bar draws (the kit's)", howBar)
				end
			end)
		end
		KC.flushErrors("hc_idx_more_below")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_portrait_same
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_portrait_same = guarded("hc_idx_portrait_same", function()
		for _, s in ipairs({ { 390, 844 }, { 360, 640 } }) do
			at(s[1], s[2], true, "idx portrait same", function(tag)
				feed(REWARDS)
				openFresh("Rare")
				local P = parts()
				T.check(P.Groups ~= nil and P.Groups:GetAttribute("Rail") ~= true, tag .. ": (setup) portrait keeps the strip: Rail is not true")
				asBase(tag, fmt("portrait_%dx%d", s[1], s[2]), tree(P.Holder))
			end)
		end
		KC.flushErrors("hc_idx_portrait_same")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_turn
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_turn = guarded("hc_idx_turn", function()
		local function turn(w, h)
			Mock.SetViewport(w, h)
			KC.advance(1.5)
		end
		at(844, 390, true, "idx turn", function(tag)
			feed(REWARDS)
			openFresh("Rare")
			local P = parts()
			local first = tree(P.Holder)
			-- (its line of its own, on the base too: the comparison of the two landscape trees can answer "different")
			T.check(#first > 0 and not sameLines(planted(first), first), tag .. ": (the pin can fail) the landscape tree with one planted rectangle reads as different", fmt("%d lines", #first))
			if railStands(tag, P) then
				turn(390, 844)
				T.check(P.Groups:GetAttribute("Rail") ~= true, tag .. ": turned to 390x844 with the window open, the strip stands")
				local want = readLines(RECORD_DIR .. "portrait_390x844.txt")
				if T.check(want ~= nil, tag .. ": (setup) the portrait record exists") then
					local ok, how = sameLines(want, tree(P.Holder))
					T.check(ok, tag .. ": turned to portrait, the window's tree equals hc_idx_portrait_same's record (nothing of the rail left on the strip)", how)
				end
				turn(844, 390)
				local ok2, how2 = sameLines(first, tree(P.Holder))
				T.check(P.Groups:GetAttribute("Rail") == true and ok2, tag .. ": turned back to 844x390, the rail stands and its tree equals the first landscape tree (nothing of the strip left on the rail)", how2)
			end
		end)
		-- scrolled to the ends before each turn: the lane sets the canvas on a switch (the mock clamps nothing)
		at(844, 390, true, "idx turn scrolled", function(tag)
			feed(REWARDS)
			openFresh("Rare")
			local P = parts()
			if not railStands(tag, P) then
				return
			end
			-- wantDir "X": the strip (its CanvasPosition.Y 0); "Y": the rail (its X 0). In both no tab in view is cut at its
			-- left or right, and the open tab is whole in view
			local function check(what, wantDir)
				local view, cutSide, open = rect(P.List), {}, nil
				for _, t in ipairs(tabs(P)) do
					local r = rect(t)
					if shown(t) and overlap(r, view) and (r.X < view.X - 0.5 or r.R > view.R + 0.5) then
						cutSide[#cutSide + 1] = t.Name .. " " .. show(r)
					end
					if t:GetAttribute("Selected") == true then
						open = t
					end
				end
				local cp = P.List.CanvasPosition
				local okCanvas
				if wantDir == "X" then
					okCanvas = math.abs(cp.Y) < 0.01 and P.Groups:GetAttribute("Rail") ~= true
				else
					okCanvas = math.abs(cp.X) < 0.01 and P.Groups:GetAttribute("Rail") == true
				end
				T.check(okCanvas and #cutSide == 0 and open ~= nil and inside(rect(open), view),
					tag .. ": " .. what .. ": " .. (wantDir == "X" and "the strip's CanvasPosition.Y is 0" or "the rail's CanvasPosition.X is 0") .. ", no tab cut at its left or right, the open tab whole in view",
					fmt("canvas %s; cut %s; open %s | view %s", tostring(cp), table.concat(cutSide, "; "), open and show(rect(open)) or "none", show(view)))
			end
			setCanvasY(P, 0)
			setCanvasY(P, railGeom(P).endY)
			turn(390, 844)
			check("turned to 390x844 from the rail's end", "X")
			local sw = 0
			for _, t in ipairs(tabs(P)) do
				sw = math.max(sw, rect(t).R)
			end
			P.List.CanvasPosition = Vector2.new(math.max(0, sw - rect(P.List).R), 0)
			KC.advance(1)
			turn(844, 390)
			check("turned back to 844x390 from the strip's end", "Y")
		end)
		-- (hc-indexrail, Review Focus 1) a resize with the window open, 1180x820 -> 1024x768 -> 1180x820 (the built rail, the
		-- short-words rail, back): the layout re-decides and lands on the trees of a fresh open at each size (the row's words,
		-- the card's tags and picture, Elements' word). The group meter is a SignKit.FitBlocks row like the footer's (the
		-- file's head): the window sizes the row, and the kit splits it into blocks on the row's AbsoluteSize signal, which
		-- the mock never fires for a Frame. So here the meter's blocks and their parts are read by name, class and text, as
		-- the footer's are; the row's own line (the size the window gives it) is read as it is
		local METER = "/GroupHeader/Progress/BlockRow/Block%d"
		local function meterFolded(lines)
			local out = {}
			for i, line in ipairs(lines) do
				local a, _, _, _, _, b = line:match(RECT)
				out[i] = (a and line:find(METER)) and (a .. " (the FitBlocks row's split)" .. b) or line
			end
			return out
		end
		atGame(1024, 768, true, "idx turn tablet", function(tag)
			feed({})
			openFresh("Uncommon")
			local P = parts()
			local fresh1024 = tree(P.Holder)
			local stood = P.Groups:GetAttribute("Rail") == true and P.Rewards:GetAttribute("ShortWords") == true
			local how0 = fmt("1024: rail %s, short words %s", tostring(P.Groups:GetAttribute("Rail")), tostring(P.Rewards:GetAttribute("ShortWords")))
			closeAll()
			turn(1180, 820)
			openFresh("Uncommon")
			P = parts()
			local fresh1180 = tree(P.Holder)
			T.check(stood and P.Groups:GetAttribute("Rail") == true and P.Rewards:GetAttribute("ShortWords") ~= true,
				tag .. ": (setup) the short-words rail at 1024x768, the built rail at 1180x820", how0)
			turn(1024, 768)
			local ok1, how1 = sameLines(meterFolded(fresh1024), meterFolded(tree(P.Holder)))
			T.check(ok1, tag .. ": resized 1180x820 -> 1024x768 with the window open, the tree equals a fresh open at 1024x768", how1)
			turn(1180, 820)
			local ok2, how2 = sameLines(meterFolded(fresh1180), meterFolded(tree(P.Holder)))
			T.check(ok2, tag .. ": resized back to 1180x820, the tree equals a fresh open at 1180x820", how2)
		end)
		-- (fix round 1 after the Fable gate, minors 4 and 6) an iPad Air turned to landscape (the strip to the built rail) and
		-- the built rail resized to an iPad's portrait: the fresh-open trees
		resizedLikeFresh({ { { 820, 1180 }, { 1180, 820 } }, { { 1180, 820 }, { 768, 1024 } } }, true, "idx turn ipad")
		KC.flushErrors("hc_idx_turn")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_pc
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_pc = guarded("hc_idx_pc", function()
		local Theme = shared("Theme")
		at(1280, 720, false, "idx pc", function(tag)
			feed(REWARDS)
			open("Rare")
			local P = parts()
			-- all eight whole in view with nothing to scroll (asked before the setup line: the base's strip shows three)
			local view, seen, cut = P.List and rect(P.List), 0, {}
			for _, t in ipairs(tabs(P)) do
				local r = rect(t)
				if view and shown(t) and inside(r, view) then
					seen = seen + 1
				elseif view and shown(t) and overlap(r, view) then
					cut[#cut + 1] = t.Name
				end
			end
			T.check(seen == 8 and #cut == 0, tag .. ": all eight tabs whole in view", fmt("%d whole; cut %s", seen, table.concat(cut, ", ")))
			if not railStands(tag, P) then
				return
			end
			local K = IC().Metrics
			local k = scaleOf(P.List)
			local G = railGeom(P)
			T.check(G.content <= G.view + 0.5 and math.abs(P.List.CanvasPosition.Y) < 0.01 and not (P.Up and shown(P.Up)) and not (P.Down and shown(P.Down)),
				tag .. ": nothing to scroll: no thumb (the content fits), the canvas at 0, no marker", fmt("content %.1f, view %.1f, canvas %s", G.content, G.view, tostring(P.List.CanvasPosition)))
			local common, unc = tabByName(P, "Group_Common"), tabByName(P, "Group_Uncommon")
			T.check(common ~= nil and math.abs(common.AbsoluteSize.Y / k - K.GROUP_TILE_H) < 0.01, tag .. ": a tab is K.GROUP_TILE_H tall", common and fmt("%.1f", common.AbsoluteSize.Y / k) or "-")
			local chip, tick = common and common:FindFirstChild("Reward"), unc and unc:FindFirstChild("Claimed")
			T.check(chip ~= nil and shown(chip) and chip.Size.Y.Offset == 24 and chip.TextSize == 19 and tick ~= nil and shown(tick) and tick.Size.X.Offset == 24 and tick.Size.Y.Offset == 24,
				tag .. ": on it a waiting reward's chip is 24 design px tall with 19 px text and a claimed set's tick 24 square",
				fmt("chip %s / %s, tick %s", chip and tostring(chip.Size.Y.Offset) or "-", chip and tostring(chip.TextSize) or "-", tick and tostring(tick.Size) or "-"))
			-- Elements: the word, K.HEAD_PLANK_H tall, its edge and shadow on the navy band
			local E = P.Elements
			if T.check(E ~= nil and shown(E) and E.Parent == P.Panel, tag .. ": (setup) Elements stands in the header") then
				local low = rect(E).B
				for _, d in ipairs(E:GetDescendants()) do
					if d:IsA("GuiObject") and shown(d) and d.BackgroundTransparency < 1 and d.AbsoluteSize.Y > 0 then
						low = math.max(low, rect(d).B)
					end
				end
				T.check(E.Text == "Elements" and math.abs(E.AbsoluteSize.Y / scaleOf(E) - K.HEAD_PLANK_H) < 0.01 and P.Plate ~= nil and low <= rect(P.Plate).B + 0.5,
					tag .. ": Elements has its word, is K.HEAD_PLANK_H tall and its edge and shadow are on the navy band", fmt("%q %.1f tall, drawn to %.1f, band ends %.1f", E.Text,
						E.AbsoluteSize.Y / scaleOf(E), low, P.Plate and rect(P.Plate).B or -1))
				T.check(P.Close ~= nil and rect(E).R <= rect(P.Close).X - 8 + 0.01, tag .. ": Elements ends 8 px or more left of the X", show(rect(E)) .. " / " .. (P.Close and show(rect(P.Close)) or "-"))
			end
			-- (both in the Title role, which stores its capitals)
			local unlockedText = P.Footer and P.Footer:FindFirstChild("Unlocked") and P.Footer:FindFirstChild("Unlocked").Text or ""
			T.check(P.Title ~= nil and P.Title.Text:upper() == "PET INDEX" and P.Footer ~= nil and shown(P.Footer) and unlockedText:upper():match("^UNLOCKED: %d+/%d+$") ~= nil,
				tag .. ": the title reads \"Pet Index\" and the footer has the count", fmt("%s; footer %s %q", P.Title and P.Title.Text or "-", tostring(P.Footer ~= nil and shown(P.Footer)), unlockedText))
			local main = rect(P.Main)
			local okParts = P.Header and shown(P.Header) and inside(rect(P.Header), main) and P.Sub and shown(P.Sub) and P.Sub.Text ~= "" and inside(rect(P.Sub), rect(P.Rewards))
				and inside(rect(P.Rewards), main) and P.Detail and shown(P.Detail) and inside(rect(P.Detail), main)
			T.check(okParts == true, tag .. ": the group's header, the reward row with its line and the detail card are whole",
				fmt("header %s, sub %s (%q), rewards %s, detail %s, main %s", P.Header and show(rect(P.Header)) or "-", P.Sub and show(rect(P.Sub)) or "-", P.Sub and P.Sub.Text or "",
					show(rect(P.Rewards)), P.Detail and show(rect(P.Detail)) or "-", show(main)))
			local cards = {}
			for _, d in ipairs(P.Well:GetDescendants()) do
				if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
					cards[#cards + 1] = rect(d)
				end
			end
			table.sort(cards, function(a, b)
				return a.Y < b.Y or (a.Y == b.Y and a.X < b.X)
			end)
			local row = 0
			for _, c in ipairs(cards) do
				if math.abs(c.Y - cards[1].Y) < 1 then
					row = row + 1
				end
			end
			T.check(row >= 3, tag .. ": three tiles or more a row", fmt("%d", row))
		end)
		at(995, 453, false, "idx pc short", function(tag)
			feed(REWARDS)
			open("Rare")
			local P = parts()
			if not railStands(tag, P) then
				return
			end
			local G = railGeom(P)
			local okBar, howBar = barIsKits(P)
			T.check(G.content > G.view + 0.5 and okBar, tag .. ": the tabs overflow and the thumb draws", fmt("content %.1f, view %.1f | %s", G.content, G.view, howBar))
			-- hc_c11_short_dock's three Index rules
			local t, E = P.Title, P.Elements
			if T.check(t ~= nil and E ~= nil and shown(E), tag .. ": (setup) the title and Elements show") then
				local k = scaleOf(t)
				local w = realW(Theme.Caps(t.Text), t.TextSize * k, t.Font)
				local tr = rect(t)
				T.check(w <= (tr.R - tr.X) + 0.5 and tr.X + w <= rect(E).X + 0.5, tag .. ": the title '" .. t.Text .. "' reads whole, clear of Elements", fmt("%.1f px in %s, Elements %s", w, show(tr), show(rect(E))))
			end
			if P.Header and shown(P.Header) then
				local gt, pips = P.Header:FindFirstChild("GroupTitle"), P.Header:FindFirstChild("Progress")
				local ink = inkBox(gt)
				T.check(ink.R <= (gt.AbsolutePosition.X + gt.AbsoluteSize.X) + 0.5 and ink.R <= rect(pips).X + 0.5, tag .. ": the group header's name reads whole, clear of its pips", show(ink) .. " / " .. show(rect(pips)))
			end
			local cards = {}
			for _, d in ipairs(P.Well:GetDescendants()) do
				if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
					cards[#cards + 1] = rect(d)
				end
			end
			table.sort(cards, function(a, b)
				return a.Y < b.Y or (a.Y == b.Y and a.X < b.X)
			end)
			local row = 0
			for _, c in ipairs(cards) do
				if math.abs(c.Y - cards[1].Y) < 1 then
					row = row + 1
				end
			end
			T.check(row >= 2, tag .. ": the grid's first row holds more than one card", tostring(row))
		end)
		-- (Fable gate 1 round 1) the rail's floor on PC windows that are not short: a width sweep at 600 px tall, as
		-- hc_idx_more_below sweeps heights, through 800x600 and 900x600 (the gate's reds on a628c639: the title over its pips,
		-- the amount and its caption under Claim, the Fusions line out of the window's foot) and 960x600 and 1024x600. At each
		-- width either the rail does not stand or the centre holds its rows (rowsHold). Controls: the rail stands at 1280x600
		-- and 1366x600 (the floor is no "never"), and once it stands it stands at every wider width of the sweep
		local stood, flips = {}, {}
		local SWEEP = { 800, 850, 900, 960, 1024, 1100, 1180, 1280, 1366 }
		for _, wd in ipairs(SWEEP) do
			at(wd, 600, false, "idx pc floor", function(tag)
				feed(REWARDS)
				open("Rare")
				stood[wd] = rowsHold(tag)
			end)
		end
		for i = 2, #SWEEP do
			if stood[SWEEP[i - 1]] and not stood[SWEEP[i]] then
				flips[#flips + 1] = fmt("%d stands, %d not", SWEEP[i - 1], SWEEP[i])
			end
		end
		local seen = {}
		for _, wd in ipairs(SWEEP) do
			seen[#seen + 1] = fmt("%d %s", wd, stood[wd] and "rail" or "no rail")
		end
		T.check(stood[1280] == true and stood[1366] == true, "idx pc floor: (control) the rail stands at 1280x600 and 1366x600", table.concat(seen, ", "))
		T.check(#flips == 0, "idx pc floor: once the rail stands at a width of the sweep it stands at every wider one", table.concat(flips, "; "))
		-- (hc-indexrail, decision 26 C) PC windows under the old floor: the rail at 1100x700 and 1200x700, its rows holding
		-- (rowsHold) and Elements' word where it fits (decision 38); 1000x700 keeps the strip (the group titles beside their
		-- meters are then the limit, by measure)
		for _, wd in ipairs({ 1100, 1200 }) do
			atGame(wd, 700, false, "idx pc rail", function(tag)
				feed(REWARDS)
				open("Rare")
				local P = parts()
				if railStands(tag, P) then
					elementsWord(tag, P)
					rowsHold(tag)
				end
			end)
		end
		atGame(1000, 700, false, "idx pc strip", function(tag)
			feed(REWARDS)
			open("Rare")
			local P = parts()
			T.check(P.Groups ~= nil and P.Groups:GetAttribute("Rail") ~= true and P.List.ScrollingDirection == Enum.ScrollingDirection.X,
				tag .. ": the strip stands (the rail does not)", P.Groups and tostring(P.Groups:GetAttribute("Rail")) or "no Groups")
		end)
		-- same as today: the built rail at 1280x720, the pitch's three states; Elements' word there
		atGame(1280, 720, false, "idx pc same 1280", function(tag)
			asBase(tag, "rail_1280x720", threeTrees())
			local P = parts()
			if P.Groups and P.Groups:GetAttribute("Rail") == true then
				elementsWord(tag, P)
			end
		end)
		-- (hc-indexrail fix round 1, the merge gate's STOP) the same pin after a phone opened the Index first: the window's
		-- rects at 1280x720 do not depend on what opened it before. NeonKit.CloseBlock grows the X to CloseMin screen px under
		-- the smallest scale it has seen and never shrinks it: after the phone's 0.8 it stayed 55 design px at 1280x720's
		-- 0.85 (a fresh open: 51.8), and H_fitHead placed Elements and sized the title from it (pets_rarity_on_lip, then
		-- hc_idx_pc: Elements 1.6 px left, the title 1.7 px narrower). Compared only: record mode takes the record from the
		-- case above, never from this one
		if not recordMode() then
			at(844, 390, true, "idx pc phone first", function(tag)
				feed(REWARDS)
				open("Rare")
				local P = parts()
				local grown = P.Close and P.Close.Size.X.Offset
				T.check(P.Close ~= nil and shown(P.Close) and P.Groups ~= nil and P.Groups:GetAttribute("Rail") == true,
					tag .. ": (setup) the Index stands on the phone's rail with its X", fmt("X %s design px", tostring(grown)))
			end)
			atGame(1280, 720, false, "idx pc same 1280 after a phone", function(tag)
				asBase(tag, "rail_1280x720", threeTrees())
				-- (fix round 1 after the Fable gate, minor 9) the X's own size, which the record reads by its centre only:
				-- after the phone's 0.8 it is the Signboard's K.CLOSE design px or CloseMin screen px, whichever is larger,
				-- as a fresh window's (e1be2b62: 55 design px, the phone's); and K.CLOSE is CloudUI's SIGN_CLOSE (a local
				-- there: read from its source, so a change in CloudUI turns this red)
				local P = parts()
				local K = IC().Metrics
				local s = P.Close and scaleOf(P.Close) or 1
				local want = math.max(K.CLOSE, shared("SignKit").Sizes.CloseMin / s)
				T.check(P.Close ~= nil and math.abs(P.Close.Size.X.Offset - want) < 0.01 and math.abs(P.Close.Size.Y.Offset - want) < 0.01
					and math.abs(P.Close.AbsoluteSize.X - want * s) < 0.05,
					tag .. ": the X is max(K.CLOSE, CloseMin / scale) design px square, as a fresh window's",
					P.Close and fmt("X %s design px, %.2f screen px; want %.3f at scale %.3f", tostring(P.Close.Size), P.Close.AbsoluteSize.X, want, s) or "no X")
				local src = readBytes("src/client/UI/CloudUI.lua") or ""
				local signClose = tonumber(src:match("\nlocal SIGN_CLOSE = (%d+)"))
				T.check(signClose ~= nil and signClose == K.CLOSE, tag .. ": K.CLOSE is CloudUI's SIGN_CLOSE (read from its source)",
					fmt("K.CLOSE %s, SIGN_CLOSE %s", tostring(K.CLOSE), tostring(signClose)))
			end)
		end
		-- (fix round 1 after the Fable gate, minor 3) the short words stand only with their line under the amount: never the
		-- rail with the caption 'at 6 / 6' in the line's place (the look of the pitch's option A, not picked). The game's
		-- measure never reaches that case (the line shows wherever the short words do), the renderer's Body, about 2%
		-- narrower, did: PC 1040..1066x700 stood on the short words with the line's box under K.REWARD_SUB_MIN_W, so the
		-- caption showed. Here every Body text measures 10% narrower than the game's, so the floor's word rules hold from
		-- narrower windows: across PC widths at 700 tall, wherever the rail stands on its short words the line shows, its box
		-- K.REWARD_SUB_MIN_W design px or more, and the caption does not. (setup) it stands on them somewhere in the sweep
		local stoodShort = {}
		for _, wd in ipairs({ 1040, 1050, 1060, 1066, 1072, 1100 }) do
			faceFactor = 0.9
			atGame(wd, 700, false, "idx pc short words line", function(tag)
				feed({})
				open("Uncommon")
				local P = parts()
				local K = IC().Metrics
				if P.Groups and P.Groups:GetAttribute("Rail") == true and P.Rewards and P.Rewards:GetAttribute("ShortWords") == true then
					stoodShort[#stoodShort + 1] = tostring(wd)
					local cap = P.Rewards:FindFirstChild("AmountCaption")
					local subW = P.Sub and P.Sub.AbsoluteSize.X / scaleOf(P.Sub) or 0
					T.check(P.Sub ~= nil and shown(P.Sub) and P.Sub.Text ~= "" and subW >= K.REWARD_SUB_MIN_W - 0.01 and not (cap and shown(cap)),
						tag .. ": the rail on its short words shows the line under the amount (its box K.REWARD_SUB_MIN_W design px or more), never the caption",
						fmt("line %s %q %.1f design px; caption %s %q", tostring(P.Sub and shown(P.Sub)), P.Sub and P.Sub.Text or "", subW, tostring(cap and shown(cap)), cap and cap.Text or ""))
				end
			end)
			faceFactor = 1
		end
		T.check(#stoodShort >= 1, "idx pc short words line: (setup) the rail stood on its short words at a width of the sweep", table.concat(stoodShort, ", "))
		-- (fix round 1 after the Fable gate, minors 4 and 6) PC windows resized with the Index open: the fresh-open trees
		resizedLikeFresh({ { { 1920, 1080 }, { 1280, 720 } }, { { 1920, 1080 }, { 1000, 700 } }, { { 1000, 700 }, { 1280, 720 } },
			{ { 1200, 700 }, { 1080, 700 } }, { { 1100, 700 }, { 1920, 1080 } } }, false, "idx pc resized")
		-- 1920x1080: the three-column window as on the base
		at(1920, 1080, false, "idx pc wide", function(tag)
			-- (hc-small, PLAN_hc-small 3.3) the record was taken in a wallet this scenario never pinned; with the 1080p floor
			-- under three strips (R3) the docked window depends on it. Pinned: the Tokens strip alone (Cash nil, Gems nil),
			-- under which the floor never bites, so the record stays byte for byte; the wallet is put back after
			local Attr = shared("Config").Attr
			local was = { lp:GetAttribute(Attr.Cash), lp:GetAttribute(Attr.Gems) }
			lp:SetAttribute(Attr.Cash, nil)
			lp:SetAttribute(Attr.Gems, nil)
			KC.advance(1.2)
			local okW, errW = pcall(function()
				local hud = pg():FindFirstChild("NimbusHud")
				local rows = {}
				for _, d in ipairs(hud and hud:GetDescendants() or {}) do
					if d.Name:match("^Currency_") and d:IsA("GuiObject") and shown(d) then
						rows[#rows + 1] = d.Name
					end
				end
				table.sort(rows)
				T.check(table.concat(rows, ", ") == "Currency_Tokens", tag .. ": (setup) the HUD shows the Tokens strip alone (Cash and Gems unset: the record's wallet)", table.concat(rows, ", "))
				feed(REWARDS)
				openFresh("Rare")
				local P = parts()
				T.check(P.Groups ~= nil and P.Groups:GetAttribute("Rail") ~= true, tag .. ": (setup) the three columns: Rail is not true")
				asBase(tag, "pc_1920x1080", tree(P.Holder))
			end)
			lp:SetAttribute(Attr.Cash, was[1])
			lp:SetAttribute(Attr.Gems, was[2])
			KC.advance(1.2)
			T.check(okW, tag .. ": the pinned-wallet case ran", tostring(errW))
		end)
		KC.flushErrors("hc_idx_pc")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (lane hc-small, PLAN_hc-small.md 4.3 and 5.3; owner answers Index 1 and Index 6 of 2026-12-17)
	------------------------------------------------------------------------------------------------------------------
	local SMALL = {}
	-- every catalog pet found, the fused copies and hybrids of the FV probe, the Fusion Machine built
	function SMALL.feedFused()
		local snap = profile({ all = true, home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 } },
			tiers = { starlight_unicorn = { Golden = 1 }, frostling_penguin = { Rainbow = 1 }, pebble_pup = { Golden = 2 } },
			hybrids = {
				fvh1 = { Body = "hydralotl", Style = "stormfang", Tier = "Normal", Seed = 7 },
				fvh2 = { Body = "frostling_penguin", Style = "obsidian_phoenix", Tier = "Golden", Seed = 11 },
				fvh3 = { Body = "starlight_unicorn", Style = "frostling_penguin", Tier = "Rainbow", Seed = 3 },
			} })
		snap.PetLevels = { ["starlight_unicorn@Golden"] = { Level = 90, Xp = 0 }, ["frostling_penguin@Rainbow"] = { Level = 95, Xp = 0 },
			["hyb:fvh1"] = { Level = 85, Xp = 0 }, ["hyb:fvh2@Golden"] = { Level = 80, Xp = 0 }, ["hyb:fvh3@Rainbow"] = { Level = 80, Xp = 0 } }
		lp:SetAttribute("CloudTokens", 1250)
		KC.toClient("ProfileSync", snap)
		KC.advance(0.5)
	end
	-- the shown card, read: -> { id, whole, how, view (design px), banner (design px or "-"), art, lines, slack (design px from the
	-- last tag's foot to the body's foot), body (rect text), k }
	function SMALL.card(P, id)
		local body = P.Detail and P.Detail:FindFirstChild("DetailBody")
		local meta = body and body:FindFirstChild("Meta")
		local view = body and body:FindFirstChild("View")
		local banner = body and body:FindFirstChild("ArtBanner")
		local ok, how = cardWhole(P)
		local c = { id = id, whole = ok, how = how, k = body and scaleOf(body) or 1 }
		c.view = view and view.Size.Y.Offset or -1
		c.viewShown = view ~= nil and shown(view)
		c.art = banner ~= nil and shown(banner)
		c.banner = banner and banner.Size.Y.Offset or -1
		local rows, foot = {}, nil
		for _, ch in ipairs(meta and meta:GetChildren() or {}) do
			if ch:IsA("GuiObject") and shown(ch) then
				local r = rect(ch)
				rows[fmt("%.0f", r.Y)] = true
				foot = math.max(foot or r.B, r.B)
			end
		end
		c.lines = 0
		for _ in pairs(rows) do
			c.lines = c.lines + 1
		end
		local br = body and rect(body)
		c.slack = (br and foot) and (br.B - foot) / c.k or 0
		c.body = br and fmt("%.1f,%.1f %.1fx%.1f", br.X, br.Y, br.R - br.X, br.B - br.Y) or "-"
		return c
	end
	-- every card of every group and the Fusions tab, selected in turn -> list of cards (in a fixed order)
	function SMALL.cards(P)
		local PC = shared("PetCatalog")
		local out = {}
		local function one(tile)
			Mock.Click(tile)
			KC.advance(0.4)
			out[#out + 1] = SMALL.card(P, (tile.Name:gsub("^IndexPet_", "")))
		end
		for _, g in ipairs(PC.IndexGroups()) do
			IC().Open(g.Id)
			KC.advance(0.8)
			for _, def in ipairs(g.Pets) do
				local tile = P.Holder:FindFirstChild("IndexPet_" .. def.Id, true)
				if tile then
					one(tile)
				end
			end
		end
		IC().Open("Fusions")
		KC.advance(0.8)
		local fused = {}
		for _, d in ipairs(P.Holder:GetDescendants()) do
			if d:IsA("GuiButton") and d.Name:match("^IndexPet_") and shown(d) then
				fused[#fused + 1] = d
			end
		end
		table.sort(fused, function(a, b)
			return a.Name < b.Name
		end)
		for _, tile in ipairs(fused) do
			one(tile)
			out[#out].id = "fused:" .. out[#out].id
		end
		return out
	end
	function SMALL.cardLine(pre, c)
		return fmt("%s %s view %.1f banner %.1f%s lines %d %s body %s", pre, c.id, c.view, c.banner, c.art and " art" or "", c.lines, c.whole and "whole" or "cut", c.body)
	end
	-- a record line -> { pre, id, view, banner, art, lines, whole, body }
	function SMALL.parseCard(line)
		local pre, id, view, banner, rest = line:match("^(%S+ %S+) (%S+) view (%-?[%d%.]+) banner (%-?[%d%.]+)(.*)$")
		if not pre then
			return nil
		end
		local art = rest:match("^ art") ~= nil
		local lines, wc, body = rest:match("lines (%d+) (%a+) body (.*)$")
		return { pre = pre, id = id, view = tonumber(view), banner = tonumber(banner), art = art, lines = tonumber(lines), whole = wc == "whole", body = body }
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_cards_pc (client world; hc-small item 3, owner answer Index 1): on small PC windows the short-words rail's
	-- detail card gives the pet's picture up only on the cards whose last tag was cut at its foot (the old 72 design px
	-- floor), down to K.VIEW_H_CARD_TIGHT, so every tag shows; every other card keeps its exact picture. Every card (the
	-- 33 catalog pets, the fused copies and hybrids) at 1066..1220 x 700, 1100x720, 1200x720 and 1100x740, with the mock's
	-- and the game's measure. c1 (R) every card's tags and name whole inside its body; c2 a card the base record marks whole
	-- keeps its View and banner heights exactly; c3 a card it marks cut: a View under 72 and at least TIGHT, the picture
	-- still shown, and no more picture given up than the tags need (its last tag ends as near the body's foot as a card whose
	-- View the rule sizes from its tags, within 1 design px, unless it is at TIGHT); c4 the body's rect as the record's
	-- (the 0.34 share). Base record tools/fixtures/hc_index_base/cards_pc.txt (record mode on the lane's C3, src = 61fd9f2d)
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_cards_pc = guarded("hc_idx_cards_pc", function()
		local SIZES = { { 1066, 700 }, { 1072, 700 }, { 1100, 700 }, { 1150, 700 }, { 1200, 700 }, { 1216, 700 }, { 1220, 700 }, { 1100, 720 }, { 1200, 720 }, { 1100, 740 } }
		local K = IC().Metrics
		local TIGHT = K.VIEW_H_CARD_TIGHT or 44 -- (the plan's value; the base has no such constant)
		local MIN = K.VIEW_H_CARD_MIN
		local lines, runs = {}, {}
		for _, measure in ipairs({ "mock", "game" }) do
			for _, s in ipairs(SIZES) do
				local run = measure == "game" and atGame or at
				run(s[1], s[2], false, "idx cards pc " .. measure, function(tag)
					SMALL.feedFused()
					open("Common")
					local P = parts()
					local short = P.Groups and P.Groups:GetAttribute("Rail") == true and P.Rewards and P.Rewards:GetAttribute("ShortWords") == true
					if not (short and P.Detail and shown(P.Detail)) then
						T.info(fmt("%s: the short-words rail does not stand here (no judged card)", tag))
						return
					end
					local cs = SMALL.cards(P)
					runs[#runs + 1] = { tag = tag, measure = measure, size = s, cards = cs }
					for _, c in ipairs(cs) do
						lines[#lines + 1] = SMALL.cardLine(fmt("%s %dx%d", measure, s[1], s[2]), c)
					end
				end)
			end
		end
		T.check(#runs >= 16, "idx cards pc: (setup) the short-words rail stood with its card at 16 or more of the 20 (measure, size) cases", tostring(#runs))
		-- c1: every tag whole
		local cut = {}
		for _, r in ipairs(runs) do
			local n = 0
			for _, c in ipairs(r.cards) do
				if not c.whole then
					n = n + 1
					if #cut < 6 then
						cut[#cut + 1] = fmt("%s %s view %.1f: %s", r.tag, c.id, c.view, c.how)
					end
				end
			end
			T.check(n == 0 and #r.cards >= 38, r.tag .. fmt(": (R) every card (%d) shows its name and every tag whole inside the card's body, unscrolled (hc-small c1)", #r.cards), fmt("%d cut: %s", n, table.concat(cut, " ;; ")))
			cut = {}
		end
		-- the record
		if recordMode() then
			asBase("idx cards pc", "cards_pc", lines)
			return
		end
		local want = readLines(RECORD_DIR .. "cards_pc.txt")
		if not T.check(want ~= nil and #want > 0, "idx cards pc: (same as base) the base record cards_pc.txt exists") then
			return
		end
		local base = {}
		for _, line in ipairs(want) do
			local b = SMALL.parseCard(line)
			if b then
				base[b.pre .. " " .. b.id] = b
			end
		end
		local missing, c2bad, c3bad, c4bad, c2n, c3n = {}, {}, {}, {}, 0, 0
		for _, r in ipairs(runs) do
			local pre = fmt("%s %dx%d", r.measure, r.size[1], r.size[2])
			-- the slack of the cards whose View the rule sizes from their tags (strictly between the floor and the build's)
			local ref = {}
			for _, c in ipairs(r.cards) do
				local b = base[pre .. " " .. c.id]
				if b and b.whole and b.view > MIN + 0.5 and b.view < (K.VIEW_H_SHORT or 140) - 0.5 and c.whole and not c.art then
					ref[#ref + 1] = c.slack
				end
			end
			table.sort(ref)
			local refSlack = ref[math.max(1, math.floor((#ref + 1) / 2))]
			for _, c in ipairs(r.cards) do
				local b = base[pre .. " " .. c.id]
				if not b then
					missing[#missing + 1] = pre .. " " .. c.id
				elseif b.whole then
					c2n = c2n + 1
					if math.abs(b.view - c.view) > 0.05 or math.abs(b.banner - c.banner) > 0.05 or b.art ~= c.art then
						c2bad[#c2bad + 1] = fmt("%s %s view %.1f -> %.1f, banner %.1f -> %.1f", pre, c.id, b.view, c.view, b.banner, c.banner)
					end
				else
					c3n = c3n + 1
					local h = c.art and c.banner or c.view
					T.info(fmt("idx cards pc %s %s: cut on the base, now picture %.1f design px (%.1f screen px), %d distinct tag tops, last tag %.2f design px off the foot (a tag-sized card's %s)%s",
						pre, c.id, h, h * c.k, c.lines, c.slack, refSlack and fmt("%.2f", refSlack) or "none", c.whole and "" or ", NOT whole"))
					local shownPic = (c.art and c.banner > 0) or (c.viewShown and c.view > 0)
					local nearFoot = (h <= TIGHT + 0.05) or (refSlack ~= nil and math.abs(c.slack - refSlack) <= 1.0)
					if not (h < MIN - 0.05 and h >= TIGHT - 0.05 and shownPic and nearFoot) then
						c3bad[#c3bad + 1] = fmt("%s %s picture %.1f design px (floor %s, tight %s), shown %s, last tag %.2f design px off the foot (a tag-sized card's %s)", pre, c.id, h, tostring(MIN), tostring(TIGHT),
							tostring(shownPic), c.slack, refSlack and fmt("%.2f", refSlack) or "none")
					end
				end
				if b and b.body ~= c.body then
					c4bad[#c4bad + 1] = fmt("%s %s body %s -> %s", pre, c.id, b.body, c.body)
				end
			end
		end
		T.check(#missing == 0, "idx cards pc: (setup) every card read now is in the base record", table.concat(missing, ", ", 1, math.min(#missing, 6)))
		T.check(c2n > 100 and #c2bad == 0, fmt("idx cards pc: (S) every card the base record marks whole (%d) keeps its picture's height (View and banner) exactly (hc-small c2)", c2n),
			table.concat(c2bad, " ;; ", 1, math.min(#c2bad, 6)))
		T.check(c3n > 0 and #c3bad == 0, fmt("idx cards pc: (R) every card the base record marks cut (%d) gets a picture under %s design px and at least %s, still shown, giving up no more than its tags need (hc-small c3)", c3n, tostring(MIN), tostring(TIGHT)),
			table.concat(c3bad, " ;; ", 1, math.min(#c3bad, 6)))
		T.check(#c4bad == 0, "idx cards pc: (S) every card keeps the base's body rect (the detail's 0.34 share of the window) (hc-small c4)", table.concat(c4bad, " ;; ", 1, math.min(#c4bad, 4)))
		-- the pin can fail: the record with one whole card's View changed reads as different
		local planted = false
		for _, line in ipairs(want) do
			local b = SMALL.parseCard(line)
			if b and b.whole then
				local hit
				for _, r in ipairs(runs) do
					for _, c in ipairs(r.cards) do
						if fmt("%s %dx%d", r.measure, r.size[1], r.size[2]) == b.pre and c.id == b.id then
							hit = c
						end
					end
				end
				if hit then
					planted = math.abs((b.view + 3) - hit.view) > 0.05
					break
				end
			end
		end
		T.check(planted, "idx cards pc: (the pin can fail) a whole card's View 3 design px off its record reads as different")
		KC.flushErrors("hc_idx_cards_pc")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_idx_header_pc (client world; hc-small item 4, owner answer Index 6): the group header where the title does not fit
	-- beside the little progress boxes: the boxes hide, the count ("2/6") stays. Every group at PC 1280x800 .. 2560x1440 and
	-- touch 1024x768 .. 1366x1024, the title and the count at the game's real widths (measureLabelReal, the meter split by the
	-- kit at its size). h1 (R) where boxes show the title's ink ends 4 screen px or more before them; h2 (R) the count's ink
	-- whole and 4 px or more clear of them; h3 boxes hidden: the count whole at the track's right end and the title 4 px or
	-- more clear of it; h4 never the old fill or pips; h5 (S) every (size, group) the base record marks "ok" keeps its
	-- title size, title box, boxes and count exactly (tools/fixtures/hc_index_base/header_pc.txt); h6 1536x864 -> 1920x1080
	-- -> 1536x864 with the Index open lands on a fresh open's tree each step
	------------------------------------------------------------------------------------------------------------------
	S.hc_idx_header_pc = guarded("hc_idx_header_pc", function()
		local SIZES = { { 1280, 800, false }, { 1366, 768, false }, { 1440, 900, false }, { 1536, 864, false }, { 1600, 900, false }, { 1680, 1050, false },
			{ 1920, 1080, false }, { 1920, 1200, false }, { 2560, 1440, false }, { 1024, 768, true }, { 1080, 810, true }, { 1180, 820, true }, { 1366, 1024, true } }
		local rec, judged = {}, {}
		for _, s in ipairs(SIZES) do
			atGame(s[1], s[2], s[3], "idx header " .. (s[3] and "touch" or "pc"), function(tag)
				local undo = measureLabelReal()
				local ok, err = pcall(function()
					feed({})
					open("Uncommon")
					local P = parts()
					local gt = P.Header and P.Header:FindFirstChild("GroupTitle")
					local track = P.Header and P.Header:FindFirstChild("Progress")
					local row = track and track:FindFirstChild("BlockRow")
					local count = track and track:FindFirstChild("Count")
					if not (P.Header and shown(P.Header) and gt and row and count) then
						T.info(tag .. ": the group header does not show here (no judged line)")
						return
					end
					local ids = {}
					for _, g in ipairs(shared("PetCatalog").IndexGroups()) do
						ids[#ids + 1] = g.Id
					end
					ids[#ids + 1] = "Fusions"
					for _, id in ipairs(ids) do
						IC().Open(id)
						KC.advance(0.5)
						relayMeter(row)
						local boxes = shown(row)
						local ink = inkBox(gt)
						local cink = (shown(count) and count.Text ~= "") and inkBox(count) or nil
						local tr = rect(track)
						local rr = boxes and rect(row) or nil
						local flags = {}
						local fill = row.Size.X.Scale ~= 0
						local edgeless = 0
						for i = 1, (row:GetAttribute("Count") or 0) do
							local b = row:FindFirstChild("Block" .. i)
							if b and b.BackgroundTransparency >= 1 then
								edgeless = edgeless + 1
							end
						end
						local g = rect(gt)
						-- h1: the title whole in its own box, always (its text overran the box at 1536x864: Mythic, Secret)
						if ink.R > g.R + 0.5 then
							flags[#flags + 1] = fmt("h1 title ink %.1f past its box %.1f", ink.R, g.R)
						end
						if boxes then
							if ink.R > rr.X - 4 + 0.01 then
								flags[#flags + 1] = fmt("h1 title ink %.1f within 4 px of the boxes %.1f", ink.R, rr.X)
							end
							if not cink or rr.R > cink.X - 4 + 0.01 then
								flags[#flags + 1] = fmt("h2 boxes end %.1f within 4 px of the count's ink %s", rr.R, cink and fmt("%.1f", cink.X) or "none")
							end
							if fill or row:GetAttribute("Pips") == true or edgeless > 0 then
								flags[#flags + 1] = "h4 the old fill or pips"
							end
						else
							if not cink or cink.R > tr.R + 0.5 or cink.X < tr.X - 0.5 then
								flags[#flags + 1] = fmt("h3 the count %s not whole in the track %s", cink and show(cink) or "none", show(tr))
							elseif ink.R > cink.X - 4 + 0.01 then
								flags[#flags + 1] = fmt("h3 title ink %.1f within 4 px of the count's ink %.1f", ink.R, cink.X)
							end
						end
						if cink and (cink.X < tr.X - 0.5 or cink.R > tr.R + 0.5) then
							flags[#flags + 1] = fmt("h2 the count's ink %s outside its track %s", show(cink), show(tr))
						end
						local key = fmt("%s %dx%d %s", s[3] and "touch" or "pc", s[1], s[2], id)
						local line = fmt("%s size %s title %.1f,%.1f %.1fx%.1f boxes %s count %s %q", key, tostring(gt.TextSize), g.X, g.Y, g.R - g.X, g.B - g.Y,
							rr and fmt("%.1f,%.1f %.1fx%.1f", rr.X, rr.Y, rr.R - rr.X, rr.B - rr.Y) or "hidden", show(rect(count)), count.Text)
						-- the record's line carries the verdict ("ok" or "!!"): h5 compares only the base's ok lines
						rec[#rec + 1] = line .. " | " .. (#flags == 0 and "ok" or "!!")
						judged[#judged + 1] = { key = key, line = line, flags = flags }
					end
				end)
				undo()
				if not ok then
					error(err, 0)
				end
			end)
		end
		T.check(#judged >= 13 * 8 - 16, "idx header pc: (setup) the header showed at most sizes (every group read there)", tostring(#judged))
		for _, j in ipairs(judged) do
			T.check(#j.flags == 0, "idx header pc " .. j.key .. ": (R) the title, the boxes and the count apart and whole: the title's ink inside its box and 4 px or more before the boxes, the boxes 4 px or more before the count's ink, or the boxes hidden and the count whole at the right end 4 px or more from the title (hc-small h1-h4)",
				table.concat(j.flags, "; "))
		end
		if recordMode() then
			asBase("idx header pc", "header_pc", rec)
		else
			local want = readLines(RECORD_DIR .. "header_pc.txt")
			if T.check(want ~= nil and #want > 0, "idx header pc: (same as base) the base record header_pc.txt exists") then
				-- the record's lines carry the base's verdict: "<line> | ok" or "<line> | !!"
				local base = {}
				for _, line in ipairs(want) do
					local l, v = line:match("^(.-) | (%S+)$")
					if l then
						base[l:match("^(%S+ %S+ %S+)")] = { line = l, ok = v == "ok" }
					end
				end
				local diffs, n = {}, 0
				for _, j in ipairs(judged) do
					local b = base[j.key]
					if b and b.ok then
						n = n + 1
						if b.line ~= j.line then
							diffs[#diffs + 1] = fmt("record %s | now %s", b.line, j.line)
						end
					end
				end
				T.check(n >= 80 and #diffs == 0, fmt("idx header pc: (S) every (size, group) the base record marks ok (%d) keeps its title size, title box, boxes and count exactly (hc-small h5)", n),
					table.concat(diffs, " ;; ", 1, math.min(#diffs, 4)))
				local planted = want[1] and (want[1]:gsub("size (%d+)", "size 99", 1)) or nil
				T.check(planted ~= nil and planted ~= want[1], "idx header pc: (the pin can fail) a record line with the title's size changed reads as different")
			end
		end
		-- h6: resized with the Index open (Uncommon: its boxes hide at 1536x864 and show at 1920x1080; Common)
		resizedLikeFresh({ { { 1536, 864 }, { 1920, 1080 } }, { { 1920, 1080 }, { 1536, 864 } } }, false, "idx header resized")
		KC.flushErrors("hc_idx_header_pc")
	end)
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
