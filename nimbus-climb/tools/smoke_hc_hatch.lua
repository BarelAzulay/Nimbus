-- smoke_hc_hatch.lua: the held-calls lane `hc-hatch` (I8, I1; wave 1c, .superpowers/held-calls/PLAN.md section 5, with
-- the plan's reads 24 to 27 and design 7 / 19). Both worlds (ARGS.context picks the half); the two scenarios run in the
-- phone world (`mobile` on this lane's hc(...) line in tools/smoke.py), each setting its own size and touch flags:
--   hc_i8_copy_note    (I8, Gemini's version) EggStage.NoteText of a copy reads "1 of 3 Epic pets · copy 2" (x1 and an x3
--                      column alike; "Copy 2" without a pool size; a new pet, the stack-full line and "guaranteed" as
--                      before); a copy's reveal at 1920x1080 and 390x844 shows ONE green "GARDEN HELPER" tag (the kit's
--                      Primary look, its words in capitals) inside the nameplate, under the note and clear of it, of the
--                      name row and of the plate's edge, the EVOLVED tag's size (its height and its words' size, the pet
--                      evolved so both show), never under 14 px on a phone; the plate 40 px taller on PC and 26 px on a
--                      phone than a new pet's; a new pet shows no tag; an x3 reveal's columns show no tag, the copy's note
--                      "copy 2". Fails on 3c001a7c / c7a8e141 ("you have 2 <pet> now", no tag).
--   hc_i1_put_in_team  (I1, pick A) PetsController.TeamOffer / BaseName exist; a pet stronger than the active team's
--                      weakest shows the sign's line (Col1 > PowerLine: the sword mark, "Power <n> ·" on PC or "<n> ·" on a
--                      phone, then the gold "Stronger than <weakest>!") and the green "Put in team" plank (PC between Spin
--                      again and Done, Done stone: one green action); one armed tap fires BattleRequest("TeamSet", 1, keys)
--                      ONCE with the new key in the weakest's slot and the other two unchanged; the plank waits (disabled)
--                      and fires nothing more; the sync with the key in the team turns it to "In your team" (stone, the
--                      check mark) and Done green again; a weaker pet shows neither; an empty slot shows the Power part
--                      alone and the plank (the new key appended); an x3 reveal reads "Put best in team" and sends the
--                      strongest pull that beats the team, no line in its columns; a copy of a pet already in the team
--                      and a busy key show neither; a copy stronger than a team pet of another kind shows the GARDEN
--                      HELPER tag, the line and the plank, none of them on another; a "bad" Notify, and 3 s without the
--                      sync, put the green plank back (Done stone again); the offer is the same with the Pets window never
--                      opened and with it open; after the window cached a team pet's power and that pet levelled up, the
--                      offer compares against the new power; at 1920x1080, 1280x720, 390x844, 640x360, 667x375 and
--                      844x390 (x1 copy-and-stronger, the tallest sign, and x3) the three planks and the two chips never
--                      overlap, each is >= 44 px tall, its words whole (or Spin again's coin and price alone on a short
--                      landscape phone), the plate with its new rows whole on screen and above the planks; portrait puts
--                      the plank on its own row above Spin again / Done, a landscape phone keeps the three in one row;
--                      PetsController.BaseName(key) gives the name the phone Pets card shows for every catalog pet, its
--                      Golden and Rainbow copies and three hybrids. Fails on 3c001a7c / c7a8e141 (no line, no plank, no
--                      helpers).
--   (fix round, the pre-read) both also run 568x320, the shortest landscape phone the kit checks: hc_i8 at 844x390 and
--                      568x320 too (568x320 with the bar's check), the tag's drawn edge 2 px or more under the note's words
--                      and a phone's tag row 4 + 24 = 28 px; hc_i1 at 568x320 (the copy and stronger, the line alone; its x3
--                      held against the plain x3 of that size: the plain x3's own two-row bar covers its signs there, a
--                      base defect in base_reds.txt, so the offer may move no sign and add no row), the bar's drawn blocks
--                      >= 2 px apart at every size (hatch_fits_phone's rule), and the line's name ladder (a Rainbow
--                      Frostling Penguin the weakest: the gold words one of full / base name / initials / "Stronger!", whole,
--                      the longest that fits; the sizes show the full name and a fallback). Red on 4b8c569f:
--                      evidence\hc-hatch\fix_red_on_4b8c569f.log.
--   (fix round 1, the Opus stand-in review of 621246a3) hc_i8: the tag's drawn edge 2 px or more over the plate's lip (it sat
--                      flush on every phone and at 720p), 1280x720 added, the sign's growth = gap + tag + its 2 px edge (30
--                      on a phone, 42 at 1080p, 35 at 720p), a stack-full substitute shows no tag (M6). hc_i1: the ACTIVE
--                      preset 2 (M2), a sync without the key leaves the plank waiting (M3), a stack-full substitute shows
--                      neither (M4), a garden-busy key shows neither, the check mark in the words' ink, Put in team
--                      disabled while a Spin again is pending and roll B's plank always a fresh offer's (the race), a team
--                      changed under a standing offer reads it again (renamed, or gone with Done green), the line's drawn
--                      words centred on the plate (1 px) at every size, Spin again's words kept wherever a words form fits
--                      (all but 568x320), a tap on 568x320's greyed coin-and-price plank says why, the PC ladder drops
--                      "Power" before the name, a three-word name's initials one word at a time. Red on 621246a3:
--                      evidence\hc-hatch\fix1_red_on_621246a3.log.
--   (Fable gate 2 round 1, the live-measure finding) the game's two faces modelled: the stage measures with Builder Sans
--                      Bold (SmokeCommon's table, the middle dot at its own 0.264 em) and the engine's TextBounds give a Nunito
--                      ExtraBold label its drawn width (NUNITO_XB: the renderer's model). hc_i1, the compare line as drawn:
--                      the Power words >= 4 px after the sword, the gold words a space after the dot (3 px to twice the
--                      stage's space), centred on the plate (1 px), >= 4 px inside its gold edge, for the copy case, the line
--                      alone, an empty slot and the long name at the seven sizes; 568x320's inline GARDEN HELPER tag 8 to 9
--                      px after the note's drawn end; labels whose TextBounds read 0 at the reveal (a face still loading):
--                      no collision then, the sign placed again on the drawn widths when they arrive. Red on 4f78d61d:
--                      evidence\hc-hatch\fg1_red_on_4f78d61d.log.
-- Deterministic: mock clock only. The viewport, the touch flags, the attributes, the measure hook and the profile are
-- restored at the end. Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format
local abs = math.abs

local DOT = "\194\183"
local STEP = 1 / 30

local function serverScenarios()
	local S = {}
	return S
end

local function clientScenarios()
	local S = {}
	local H = {}
	local Players = game:GetService("Players")
	local LocalPlayer = Players.LocalPlayer

	local function KC()
		return _G.KC
	end
	function H.req(path)
		local root, rest = path:match("^(%a+)/(.+)$")
		local inst = Mock.GetPath(ROOTS[root] .. "/" .. rest)
		local ok, result = pcall(function()
			return inst and require(inst)
		end)
		return ok and type(result) == "table" and result or nil
	end
	function H.mod(name)
		local kc = KC()
		if kc and kc.M and kc.M[name] then
			return kc.M[name]
		end
		return H.req("client/Controllers/" .. name)
	end
	function H.shown(o)
		return o ~= nil and KC().isShown(o)
	end
	function H.rect(o)
		local p, s = o.AbsolutePosition, o.AbsoluteSize
		return { X = p.X, Y = p.Y, R = p.X + s.X, B = p.Y + s.Y, W = s.X, H = s.Y }
	end
	function H.show(r)
		return r and fmt("(%.1f,%.1f %.1fx%.1f)", r.X, r.Y, r.W, r.H) or "-"
	end
	function H.overlap(a, b)
		return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
	end
	function H.inside(a, b, m)
		m = m or 0
		return a.X >= b.X + m - 0.5 and a.Y >= b.Y + m - 0.5 and a.R <= b.R - m + 0.5 and a.B <= b.B - m + 0.5
	end
	function H.gui()
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		return pg and pg:FindFirstChild("NimbusHatch") or nil
	end
	function H.content()
		local gui = H.gui()
		local stage = gui and gui:FindFirstChild("Stage")
		return stage and stage:FindFirstChild("Content") or nil
	end
	function H.col(j)
		local c = H.content()
		local reveal = c and c:FindFirstChild("Reveal")
		return reveal and reveal:FindFirstChild("Col" .. j) or nil
	end
	function H.part(j, name)
		local col = H.col(j)
		return col and col:FindFirstChild(name, true) or nil
	end
	function H.bar(name)
		local c = H.content()
		local bar = c and c:FindFirstChild("BottomBar")
		return bar and bar:FindFirstChild(name) or nil
	end
	-- a plank's words (HatchLook.Pill: Face > Label)
	function H.label(btn)
		local face = btn and btn:FindFirstChild("Face")
		return face and face:FindFirstChild("Label") or nil
	end
	function H.has(root, attr, value)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:GetAttribute(attr) == value then
				return d
			end
		end
		return nil
	end
	-- the shown tag in a column whose words read `text` (HatchLook.Tag: a Frame and its "Text")
	function H.tagWith(j, text)
		local col = H.col(j)
		for _, d in ipairs(col and col:GetDescendants() or {}) do
			if d:IsA("TextLabel") and d.Name == "Text" and d.Text == text and d.Parent and H.shown(d.Parent) then
				return d.Parent, d
			end
		end
		return nil, nil
	end
	-- a label's text width at `size` screen px: the real advance widths of its face, widened by its role's spare
	function H.textW(label, text, size)
		local Theme = H.req("shared/Theme")
		local role = label:GetAttribute("FontRole")
		local spare = (role and Theme.MeasureSpare[role]) or 1
		local w = SmokeCommon.RealWidth(text, size, Theme.FontOf(label), true) or (#text * size * 0.6)
		return w * spare
	end
	-- the note's text box as the stage's nameplate reads it (EggStage H.placePlate): one line centred in the label's box at
	-- 1.15 x its size, two or more lines down to the label's bottom; (fix round) its width the widest line's (real widths,
	-- centred or left-aligned in the label), so a tag beside the words is not read as on them
	function H.noteBox(note)
		local r = H.rect(note)
		local lines, tw = 0, 0
		for line in (tostring(note.Text) .. "\n"):gmatch("(.-)\n") do
			lines = lines + 1
			tw = math.max(tw, H.textW(note, line, note.TextSize))
		end
		lines = math.max(1, lines)
		tw = math.min(r.W, tw)
		local th = math.min(r.H, lines * note.TextSize * 1.15)
		local top = lines > 1 and (r.B - th) or (r.Y + (r.H - th) / 2)
		local x = (note.TextXAlignment == Enum.TextXAlignment.Left) and r.X or (r.X + (r.W - tw) / 2)
		return { X = x, Y = top, R = x + tw, B = lines > 1 and r.B or (r.Y + (r.H + th) / 2), W = tw, H = th }
	end
	-- (fix round) a plank's or chip's drawn block grown by its kit edge (the SignEdge stroke outside the block), and the
	-- gap between two boxes (negative when they overlap): the kit's hatch_fits_phone rule keeps the blocks >= 2 px apart
	function H.blockBox(btn)
		local block = btn and (btn:FindFirstChild("Body", true) or btn:FindFirstChild("Pill", true))
		local r = H.rect(block or btn)
		local edge = block and block:FindFirstChild("SignEdge")
		local e = (edge and edge:IsA("UIStroke")) and edge.Thickness or 0
		return { X = r.X - e, Y = r.Y - e, R = r.R + e, B = r.B + e, W = r.W + 2 * e, H = r.H + 2 * e }
	end
	function H.apart(a, b)
		return math.max(b.X - a.R, a.X - b.R, b.Y - a.B, a.Y - b.B)
	end
	-- (fix round 1) the lit pixel cells of a PixelIcon (its Frames with a fill)
	function H.cells(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and #d:GetChildren() == 0 then
				out[#out + 1] = d
			end
		end
		return out
	end
	-- (Fable gate 2, round 1: the live-measure finding) the game MEASURES a Body text with its role's Enum font (EggStage
	-- H.textW -> Theme.Measure with an EnumItem: Builder Sans Bold, 1:1) and DRAWS it in Nunito ExtraBold (Theme.Faces.Body),
	-- which runs 0.99 to 1.19 x as wide (its digits are tabular). Fix round 1's check read the drawn width from the Builder
	-- table too, so it compared the layout with itself. The model here: the stage's measure is SmokeCommon's Builder table
	-- with the middle dot at Builder Sans Bold's own advance (0.264 em; the table counts any non-ASCII as 0.6 em), and the
	-- engine's TextBounds of a Nunito ExtraBold label is its drawn width from NUNITO_XB below: the renderer's model of that
	-- face (tools/render_gui.py: tools/fixtures/fonts/Nunito-Regular.ttf, faux weight x 1.07), the advances of ASCII 32..126
	-- in 1/1000 em, the x 1.07 included; the middle dot 245; any other character 0.6 em
	local NUNITO_XB = { 276, 245, 450, 642, 642, 995, 710, 236, 336, 336, 482, 642, 245, 455, 245, 303, 642, 642, 642, 642, 642, 642, 641, 642, 642, 642, 245, 245, 642, 642, 642, 474, 991, 778, 721, 724, 791, 623, 596, 775, 811, 274, 349, 672, 578, 900, 791, 817, 690, 817, 734, 660, 640, 775, 739, 1178, 691, 643, 631, 336, 302, 336, 642, 535, 321, 567, 623, 513, 623, 564, 351, 627, 608, 248, 248, 535, 248, 912, 608, 594, 623, 623, 378, 514, 364, 600, 550, 901, 554, 550, 538, 376, 279, 376, 642 }
	local NUNITO_DOT, BUILDER_DOT = 245, 264
	function H.nunitoW(text, size)
		local em = 0
		for ch in tostring(text):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			local b = ch:byte()
			if #ch == 1 then
				if b >= 32 and b <= 126 then
					em = em + NUNITO_XB[b - 31] / 1000
				end
			elseif ch == DOT then
				em = em + NUNITO_DOT / 1000
			else
				em = em + 0.6
			end
		end
		return em * (tonumber(size) or 14)
	end
	-- the game's measure (the stage's K.MEASURE hook): Builder Sans Bold for an Enum Builder font, the dot at its own width
	function H.gameW(text, size, font)
		text = tostring(text)
		local name = (typeof(font) == "EnumItem" and font.Name) or tostring(font)
		if SmokeCommon.Faces[name] == "Builder" then
			local plain, dots = text:gsub(DOT, "")
			return (SmokeCommon.RealWidth(plain, size, font, true) or 0) + dots * BUILDER_DOT / 1000 * (tonumber(size) or 14)
		end
		return SmokeCommon.RealWidth(text, size, font, true) or (#text * size * 0.6)
	end
	-- true when the engine draws `inst` in Nunito ExtraBold (the last font written is that FontFace: Mock.FontOf)
	function H.nunitoXB(inst)
		local ok, last = pcall(function()
			return Mock.FontOf and Mock.FontOf(inst)
		end)
		if not (ok and typeof(last) == "Font") then
			return false
		end
		local fam = tostring(last.Family or ""):match("families/([%w_]+)%.json")
		local w = last.Weight and tostring(last.Weight.Name or last.Weight) or ""
		local st = last.Style and tostring(last.Style.Name or last.Style) or ""
		return fam == "Nunito" and w == "ExtraBold" and st ~= "Italic"
	end
	-- a label's DRAWN width of `text` at `size`: Nunito ExtraBold's table for a Nunito-faced label, else its Enum font's
	function H.drawnW(label, text, size)
		if H.nunitoXB(label) then
			return H.nunitoW(text, size)
		end
		return SmokeCommon.RealWidth(text, size, H.req("shared/Theme").FontOf(label), true) or (#tostring(text) * size * 0.6)
	end
	-- Mock.TextExtent (the mock's TextBounds) as the engine reports it for a Nunito ExtraBold label: its drawn width, wrapped
	-- on spaces at `limit` as the mock wraps; every other label keeps the mock's own extent. H.zeroBounds[name] = true: that
	-- label's TextBounds read 0 (a face still loading), until the case clears it and fires TextBounds
	H.zeroBounds = {}
	function H.engineExtent(realExtent)
		return function(inst, limit)
			if H.zeroBounds[inst.Name] then
				return 0, 0
			end
			if not H.nunitoXB(inst) then
				return realExtent(inst, limit)
			end
			local text = tostring(inst.Text or "")
			if inst.RichText then
				text = text:gsub("<[^>]*>", "")
			end
			local size = tonumber(inst.TextSize) or 14
			local lineH = size * (tonumber(inst.LineHeight) or 1)
			local spaceW = H.nunitoW(" ", size)
			local maxW, lines = 0, 0
			for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
				local full = H.nunitoW(raw, size)
				if limit and limit > 0 and full > limit + 0.01 then
					local cur, rows = 0, 1
					for word in raw:gmatch("%S+") do
						local wl = H.nunitoW(word, size)
						if cur > 0 and cur + spaceW + wl > limit then
							rows = rows + 1
							maxW = math.max(maxW, cur)
							cur = 0
						end
						cur = (cur > 0) and (cur + spaceW + wl) or wl
					end
					maxW = math.max(maxW, cur)
					lines = lines + rows
				else
					maxW = math.max(maxW, full)
					lines = lines + 1
				end
			end
			return maxW, lines * lineH
		end
	end
	-- (fix round 1, the review's centring finding) a label's drawn words: their drawn width ((Fable gate 2 round 1) the face
	-- the engine draws: H.drawnW, no measure spare; fix round 1 read the Builder table here) placed by the label's
	-- alignment in its box -> { X, R }
	function H.ink(label)
		local r = H.rect(label)
		local w = H.drawnW(label, label.Text, label.TextSize)
		local a = label.TextXAlignment
		local x = (a == Enum.TextXAlignment.Left and r.X) or (a == Enum.TextXAlignment.Right and (r.R - w)) or (r.X + (r.W - w) / 2)
		return { X = x, R = x + w }
	end
	-- the compare line's drawn extent: the sword's leftmost lit cell to the last label's words' end -> { X, R, C }
	function H.lineInk(line)
		local left, right = math.huge, -math.huge
		for _, c in ipairs(H.cells(line:FindFirstChild("Mark"))) do
			local r = H.rect(c)
			left, right = math.min(left, r.X), math.max(right, r.R)
		end
		for _, nm in ipairs({ "Power", "Than" }) do
			local l = line:FindFirstChild(nm)
			if l and l.Visible and l.Text ~= "" then
				local k = H.ink(l)
				left, right = math.min(left, k.X), math.max(right, k.R)
			end
		end
		return { X = left, R = right, C = (left + right) / 2 }
	end
	-- (Fable gate 2 round 1, the live-measure finding) the compare line's parts as the engine draws them (H.ink: Nunito
	-- ExtraBold) while the stage measures with Builder Sans Bold: the Power words 4 px or more after the sword's last lit
	-- cell (meant 6), the gold words a space after the dot (3 px to twice the stage's space, max(3, floor(0.3 x size))), the
	-- drawn line 4 px or more inside the plate's gold edge (the plate frame: its 2 px edge is drawn outside it); the centring
	-- is the `centred` check of fix round 1 (1 px), now on the drawn face. -> true when every part held
	function H.lineParts(tag, line, plate)
		local swordR = -math.huge
		for _, c in ipairs(H.cells(line:FindFirstChild("Mark"))) do
			swordR = math.max(swordR, H.rect(c).R)
		end
		local pw, than = line:FindFirstChild("Power"), line:FindFirstChild("Than")
		if not T.check(swordR > -math.huge and pw ~= nil and pw.Text ~= "", tag .. ": (precondition) the line draws its sword and its Power words") then
			return false
		end
		local p = H.ink(pw)
		local ok = T.check(p.X - swordR >= 4 - 0.01, tag .. ": ...the Power words 4 px or more after the sword (drawn)",
			fmt("sword ends %.1f, %q starts %.1f: %.1f px", swordR, pw.Text, p.X, p.X - swordR))
		if than and than.Visible and than.Text ~= "" then
			local t = H.ink(than)
			local space = math.max(3, math.floor(pw.TextSize * 0.3))
			local gap = t.X - p.R
			ok = T.check(gap >= 3 - 0.01 and gap <= 2 * space + 0.01, fmt("%s: ...the gold words a space after the dot, 3 to %d px (drawn)", tag, 2 * space),
				fmt("%q ends %.1f, %q starts %.1f: %.1f px", pw.Text, p.R, than.Text, t.X, gap)) and ok
		end
		local ink, pr = H.lineInk(line), H.rect(plate)
		ok = T.check(ink.X - pr.X >= 4 - 0.01 and pr.R - ink.R >= 4 - 0.01, tag .. ": ...the drawn line 4 px or more inside the plate's gold edge",
			fmt("ink %.1f..%.1f in the plate %.1f..%.1f: %.1f / %.1f px", ink.X, ink.R, pr.X, pr.R, ink.X - pr.X, pr.R - ink.R)) and ok
		return ok
	end
	-- (fix round 1, the review's centring finding) the line's drawn words (the sword's first lit cell to the gold words' end)
	-- centred on the nameplate (1 px), as the note and the tag above it are; ((Fable gate 2 round 1) drawn in the engine's
	-- face, H.ink)
	function H.lineCentred(lbl, ln, pl)
		local ink, prr = H.lineInk(ln), H.rect(pl)
		local pcx = prr.X + prr.W / 2
		return T.check(abs(ink.C - pcx) <= 1, lbl .. ": ...the line's drawn words centred on the nameplate (1 px)",
			fmt("ink %.1f..%.1f (centre %.1f), the plate %.1f..%.1f (centre %.1f): %.1f px", ink.X, ink.R, ink.C, prr.X, prr.R, pcx, ink.C - pcx))
	end
	function H.calls(mark)
		local out = {}
		for _, call in ipairs(KC().serverCalls("BattleRequest", mark)) do
			if call.args[1] == "TeamSet" then
				out[#out + 1] = call
			end
		end
		return out
	end
	function H.list(t)
		local out = {}
		for i, v in ipairs(t or {}) do
			out[i] = tostring(v)
		end
		return "{" .. table.concat(out, ", ") .. "}"
	end

	-- the catalog's pets by rarity, in catalog order
	function H.pool(rarity)
		local PC = H.req("shared/PetCatalog")
		local out = {}
		for _, def in ipairs(PC.Pets or {}) do
			if def.Rarity == rarity then
				out[#out + 1] = def
			end
		end
		return out
	end
	function H.power(key, level)
		local Bits = H.req("client/UI/PetBits")
		local def = Bits.defOfKey(key)
		return def and (Bits.battlePower(key, def, level or Bits.petLevel(key)) or 0) or 0
	end

	-- a profile: spec = { Team = {key...}, Owned = {[petId] = count}, Levels = {[key] = level}, Growth = {[key] = {...}},
	-- Busy = {[key] = "Training"}, All = true (every catalog pet + its Golden / Rainbow copy + three hybrids) }
	local HYBRIDS = {
		hchatch1 = { Body = "hydralotl", Style = "stormfang", Tier = "Normal", Seed = 7 },
		hchatch2 = { Body = "hydralotl", Style = "stormfang", Tier = "Golden", Seed = 11 },
		hchatch3 = { Body = "hydralotl", Style = "stormfang", Tier = "Rainbow", Seed = 13 },
	}
	function H.snapshot(spec)
		local PC = H.req("shared/PetCatalog")
		local pets, tiers, levels, discovered, hybrids = {}, {}, {}, {}, {}
		if spec.All then
			for _, def in ipairs(PC.Pets or {}) do
				pets[def.Id] = 1
				tiers[def.Id] = { Golden = 1, Rainbow = 1 }
				levels[def.Id] = { Level = 5, Xp = 0 }
				discovered[def.Id] = true
			end
			for uid, rec in pairs(HYBRIDS) do
				hybrids[uid] = { Body = rec.Body, Style = rec.Style, Tier = rec.Tier, Seed = rec.Seed }
			end
		end
		for id, n in pairs(spec.Owned or {}) do
			pets[id] = n
			discovered[id] = true
		end
		for id, t in pairs(spec.Tiers or {}) do
			tiers[id] = t
			discovered[id] = true
		end
		for key, lvl in pairs(spec.Levels or {}) do
			levels[key] = { Level = lvl, Xp = 0 }
		end
		-- (fix round 1) spec.Hybrids = { [uid] = { Body, Style, Tier, Name } }: owned hybrids (their key "hyb:<uid>")
		for uid, rec in pairs(spec.Hybrids or {}) do
			hybrids[uid] = { Body = rec.Body, Style = rec.Style, Tier = rec.Tier or "Normal", Seed = rec.Seed or 5, Name = rec.Name }
		end
		local team = {}
		for i, key in ipairs(spec.Team or {}) do
			team[i] = key
		end
		-- (fix round 1, the review's M2) spec.Presets = { {keys}, {keys}, {keys} } and spec.Active: the three presets and the
		-- active one (default: Team in preset 1, active 1); Equipped is the active preset's keys
		local presets = { team, {}, {} }
		if spec.Presets then
			presets = {}
			for p = 1, 3 do
				presets[p] = {}
				for i, key in ipairs(spec.Presets[p] or {}) do
					presets[p][i] = key
				end
			end
		end
		local active = spec.Active or 1
		local act = presets[active] or {}
		return {
			Tokens = 50000, Pets = pets, Equipped = { act[1], act[2], act[3] }, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered, IndexClaimed = {},
			Tutorial = { Step = 1000, Done = true, Gifted = true },
			Cash = 1000, Gems = 5000,
			Home = { Level = 5, Prestige = 0, Stations = { Garden = 1 }, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = tiers, Hybrids = hybrids,
			PetLevels = levels,
			Teams = { Presets = presets, Active = active, Slots = 3, Busy = spec.Busy or {} },
			Battle = { Trophies = 120, TrialBest = 0, TrialCleared = {}, Raids = 0, RaidBestDamage = 0, PvPWins = 0, PvPLosses = 0, EventPets = {} },
			PetGrowth = spec.Growth or {},
			Ring = { Best = 0, Runs = 0 },
		}
	end
	function H.sync(spec)
		KC().toClient("ProfileSync", H.snapshot(spec))
		KC().advance(0.2)
	end

	-- a 40-cell strip with the winner at 34 (EggStage's window), and a result of these pulls
	function H.strip(rid, winnerId)
		local PC = H.req("shared/PetCatalog")
		local all = {}
		for _, def in ipairs(PC.PossiblePets(rid)) do
			all[#all + 1] = def.Id
		end
		local ids = {}
		for i = 1, 40 do
			ids[i] = all[((i * 7) % #all) + 1]
		end
		ids[34] = winnerId
		return ids
	end
	function H.pull(rid, def, opts)
		local PC = H.req("shared/PetCatalog")
		opts = opts or {}
		local isNew = opts.IsNew ~= false
		return {
			PetId = def.Id, Key = def.Id, Rarity = def.Rarity, IsNew = isNew, NewDiscovery = isNew, Count = opts.Count or 1,
			PoolSize = opts.PoolSize or #PC.RarityPool(rid, def.Rarity), Strip = H.strip(rid, def.Id),
		}
	end
	function H.result(rid, pulls)
		local p1 = pulls[1]
		return {
			Ok = true, RouletteId = rid, Currency = "Tokens", Spins = #pulls, UnitPrice = 50, Price = 50 * #pulls, Pulls = pulls, Tokens = 50000, Gems = 5000,
			PetId = p1.PetId, Key = p1.Key, IsNew = p1.IsNew, NewDiscovery = p1.NewDiscovery, Count = p1.Count, Strip = p1.Strip,
		}
	end
	-- plays a result to its reveal (Skip at t = 0) and waits until its planks are armed
	function H.reveal(ES, result)
		if ES.IsShowing() then
			ES.Close()
			KC().advance(0.2)
		end
		ES.Show(result)
		ES.Skip()
		KC().advance(STEP)
		KC().advance(2.2)
	end

	-- one size: the viewport, the touch flags, the real text widths for the stage's fits, the Shop / stage closed before
	-- and after, the token and gem attributes for Spin again
	function H.at(w, h, touch, label, fn)
		local kc = KC()
		local Config = kc.env()
		local ES = H.req("client/UI/EggStage")
		local SF = H.req("client/SoundFx")
		local CS = H.req("client/ClientSettings")
		if not T.check(type(ES) == "table" and type(ES.Show) == "function", label .. ": client/UI/EggStage loads") then
			return
		end
		local UIS = game:GetService("UserInputService")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local keep = {}
		for _, name in ipairs({ Config.Attr.Tokens, Config.Attr.Gems, "PaidRandomItemsRestricted", "GemsSettled", Config.Attr.InMatch }) do
			keep[name] = LocalPlayer:GetAttribute(name)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		LocalPlayer:SetAttribute(Config.Attr.Tokens, 50000)
		LocalPlayer:SetAttribute(Config.Attr.Gems, 5000)
		LocalPlayer:SetAttribute("PaidRandomItemsRestricted", false)
		LocalPlayer:SetAttribute("GemsSettled", true)
		LocalPlayer:SetAttribute(Config.Attr.InMatch, nil)
		if CS then
			CS.Set("FastHatch", false)
		end
		local realPlay = SF and SF.Play
		if SF then
			SF.Play = function()
				return nil
			end
		end
		local oldMeasure = ES.Metrics.MEASURE
		-- (Fable gate 2 round 1) the game's measure (Builder Sans Bold, the dot at its own width) and the engine's TextBounds
		-- (a Nunito ExtraBold label's drawn width), restored below
		ES.Metrics.MEASURE = function(text, size, font)
			return H.gameW(text, size, font)
		end
		local realExtent = Mock.TextExtent
		Mock.TextExtent = H.engineExtent(realExtent)
		H.zeroBounds = {}
		for _, name in ipairs({ "ShopController", "PetsController", "MenuController" }) do
			local m = H.mod(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		kc.advance(0.6)
		local ok, err = pcall(fn, ES, fmt("%s %dx%d", label, w, h))
		if not ok then
			T.fail(label .. fmt(" %dx%d: error", w, h), tostring(err))
		end
		if ES.IsShowing() then
			ES.Close()
		end
		local PCtl = H.mod("PetsController")
		if PCtl and type(PCtl.Close) == "function" then
			pcall(PCtl.Close, true)
		end
		ES.Metrics.MEASURE = oldMeasure
		Mock.TextExtent = realExtent
		H.zeroBounds = {}
		if SF then
			SF.Play = realPlay
		end
		for name, v in pairs(keep) do
			LocalPlayer:SetAttribute(name, v)
		end
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		kc.advance(0.6)
		kc.flushErrors(label)
	end

	----------------------------------------------------------------------
	-- I8: the copy's note and the GARDEN HELPER tag
	----------------------------------------------------------------------
	S.hc_i8_copy_note = guarded("hc_i8_copy_note", function()
		local ES = H.req("client/UI/EggStage")
		local PC = H.req("shared/PetCatalog")
		local Theme = H.req("shared/Theme")
		if not T.check(ES ~= nil and type(ES.NoteText) == "function", "hc_i8: EggStage.NoteText exists") then
			return
		end
		local epic = PC.RarityPool("Cloud", "Epic")[1]
		-- the words
		T.eq(ES.NoteText({ Count = 2, PoolSize = 3, IsNew = false, PetId = epic.Id }, "Epic"), "1 of 3 Epic pets " .. DOT .. " copy 2", "hc_i8: NoteText of a copy reads '1 of 3 Epic pets · copy 2'")
		T.eq(ES.NoteText({ Count = 2, PoolSize = 3, IsNew = false, PetId = epic.Id }, "Epic", true), "1 of 3 Epic pets " .. DOT .. " copy 2", "hc_i8: ...an x3 column's note the same short form")
		T.eq(ES.NoteText({ Count = 12, IsNew = false, PetId = epic.Id }, "Epic"), "Copy 12", "hc_i8: ...without a pool size 'Copy 12'")
		T.eq(ES.NoteText({ PoolSize = 3, IsNew = true, PetId = epic.Id }, "Epic"), "1 of 3 Epic pets " .. DOT .. " added to your pets", "hc_i8: a new pet's note is unchanged")
		T.eq(ES.NoteText({ PoolSize = 3, IsNew = false, Count = 99, PetId = epic.Id, Substitute = { Tokens = 800 } }, "Epic"), "Stack full: +800 Tokens instead", "hc_i8: the stack-full line is unchanged")
		local pity = ES.NoteText({ PoolSize = 4, IsNew = false, Count = 2, PetId = epic.Id, Pity = true }, "Epic")
		T.eq(pity, "1 of 4 Epic pets " .. DOT .. " copy 2 " .. DOT .. " guaranteed", "hc_i8: ...the 'guaranteed' suffix kept after the copy")

		-- the reveal: an evolved Epic (its EVOLVED tag beside the GARDEN HELPER one), in the team (no I1 offer)
		local spec = { Team = { epic.Id }, Owned = { [epic.Id] = 2 }, Levels = { [epic.Id] = 60 }, Growth = { [epic.Id] = { Evo = 1 } } }
		local GREEN = Theme.Sign.Grass
		-- (fix round, the pre-read: open point 1) a phone's tag row is 4 + 24 = 28 px (the plan's 26 had a 2 px gap: the
		-- tag's edge ran into the note's descenders); 844x390 and 568x320 (side by side) added, 568x320 with the bar's check
		-- (fix round 1, the review's I8 finding) the row counts the tag's 2 px edge under its box too (the edge sat flush on the
		-- plate's lip on every phone and at 720p): the sign grows by gap + tag + edge, 4 + 24 + 2 = 30 on a phone, 4 + 36 + 2 =
		-- 42 at 1080p, 4 + 29 + 2 = 35 at 1280x720 (added: its gap above the tag is at least the edge + 2, not H.px(4) = 3)
		for _, size in ipairs({ { 1920, 1080, false, 42, 20, 36 }, { 1280, 720, false, 35, 16, 29 }, { 390, 844, true, 30, 15, 24 }, { 844, 390, true, 30, 15, 24 }, { 568, 320, true, 30, 15, 24, "bar" } }) do
			H.at(size[1], size[2], size[3], "hc_i8_copy_note", function(ES2, tag)
				H.sync(spec)
				H.reveal(ES2, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = true, Count = 1 }) }))
				local plate, note0 = H.part(1, "Plate"), H.part(1, "Note")
				-- the plate's height under the note's text (its pad and lip: a new pet's note may take another line count)
				local newUnder = (plate and note0) and (H.rect(plate).B - H.noteBox(note0).B) or 0
				T.check(H.tagWith(1, "GARDEN HELPER") == nil, tag .. ": a new pet shows no GARDEN HELPER tag")
				H.reveal(ES2, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
				local note, name = H.part(1, "Note"), H.part(1, "Name")
				T.check(note ~= nil and note.Text:find("copy 2", 1, true) ~= nil and note.Text:find("you have", 1, true) == nil, tag .. ": the copy's note says 'copy 2' (not 'you have 2 ... now')", note and note.Text or "no Note")
				local tagF, words = H.tagWith(1, "GARDEN HELPER")
				if not T.check(tagF ~= nil, tag .. ": a copy's reveal shows a GARDEN HELPER tag") then
					return
				end
				local n = 0
				for _, d in ipairs(H.col(1):GetDescendants()) do
					if d:IsA("TextLabel") and d.Text == "GARDEN HELPER" and H.shown(d) then
						n = n + 1
					end
				end
				T.check(n == 1, tag .. ": ...one tag", tostring(n))
				T.check(tagF:GetAttribute("SignLook") == "Primary" and abs(tagF.BackgroundColor3.R - GREEN.R) < 0.01 and abs(tagF.BackgroundColor3.G - GREEN.G) < 0.01,
					tag .. ": ...the kit's green look (Primary)", tostring(tagF:GetAttribute("SignLook")))
				plate = H.part(1, "Plate")
				local pr, tr = H.rect(plate), H.rect(tagF)
				local edge = plate:FindFirstChild("SignEdge")
				local e = (edge and edge:IsA("UIStroke")) and edge.Thickness or 2
				T.check(H.inside(tr, pr, 2), tag .. ": ...inside the nameplate, clear of its edge", H.show(tr) .. " in " .. H.show(pr) .. fmt(" (edge %.0f)", e))
				local nb = H.noteBox(note)
				T.check(tr.Y >= nb.B - 0.5 and not H.overlap(tr, nb), tag .. ": ...under the note and clear of it", H.show(tr) .. " note text " .. H.show(nb))
				-- (fix round) its drawn edge (the SignEdge stroke outside its box) 2 px or more under the note's words
				local tagEdge = tagF:FindFirstChild("SignEdge")
				local te = (tagEdge and tagEdge:IsA("UIStroke")) and tagEdge.Thickness or 0
				T.check(tr.Y - te - nb.B >= 2 - 0.01, tag .. ": ...its edge 2 px or more under the note's words", fmt("edge top %.1f, the words end %.1f (edge %d px)", tr.Y - te, nb.B, te))
				-- (fix round 1, the review's I8 finding) and its drawn edge 2 px or more over the plate's lip (navy between them)
				local lip = plate:FindFirstChild("Lip")
				if T.check(lip ~= nil and H.shown(lip), tag .. ": (precondition) the nameplate draws its lip") then
					local lt = H.rect(lip).Y
					T.check(lt - (tr.B + te) >= 2 - 0.01, tag .. ": ...its drawn edge 2 px or more over the plate's lip", fmt("edge bottom %.1f, the lip from %.1f (edge %d px)", tr.B + te, lt, te))
				end
				local bad = {}
				for _, part in ipairs({ name, H.part(1, "New"), H.part(1, "EvolvedRibbon") }) do
					if part and H.shown(part) and H.overlap(tr, H.rect(part)) then
						bad[#bad + 1] = part.Name .. " " .. H.show(H.rect(part))
					end
				end
				T.check(#bad == 0, tag .. ": ...clear of the name row", table.concat(bad, ", "))
				local ribbon = H.part(1, "EvolvedRibbon")
				local rText = ribbon and ribbon:FindFirstChild("Text")
				if T.check(ribbon ~= nil and H.shown(ribbon) and rText ~= nil, tag .. ": the evolved copy shows its EVOLVED tag too") then
					T.check(abs(tr.H - H.rect(ribbon).H) <= 0.5 and words.TextSize == rText.TextSize, tag .. ": ...GARDEN HELPER is the EVOLVED tag's size (height and words)",
						fmt("tag %.1f px / %d px words, EVOLVED %.1f px / %d px", tr.H, words.TextSize, H.rect(ribbon).H, rText.TextSize))
				end
				T.check(words.TextSize == size[5] and abs(tr.H - size[6]) <= 0.5, fmt("%s: ...its words %d px, %d px tall", tag, size[5], size[6]), fmt("%d px, %.1f tall", words.TextSize, tr.H))
				T.check(H.textW(words, words.Text, words.TextSize) <= tr.W - 4 + 0.5, tag .. ": ...its words whole inside it", fmt("%.1f in %.1f", H.textW(words, words.Text, words.TextSize), tr.W))
				if size[3] then
					T.check(words.TextSize >= 14, tag .. ": ...never under 14 px on a phone", tostring(words.TextSize))
				end
				local under = pr.B - nb.B
				T.check(abs(under - newUnder - size[4]) <= 1, fmt("%s: the nameplate grows by the tag's row (%d px)", tag, size[4]), fmt("under the note %.1f -> %.1f", newUnder, under))
				T.check(H.inside(pr, { X = 0, Y = 0, R = size[1], B = size[2] }), tag .. ": the nameplate whole on screen", H.show(pr))
				if size[7] == "bar" then
					-- (fix round) a short landscape phone: the taller sign leaves Spin again / Done and the chips apart and clear of it
					H.checkBar(tag, { size[1], size[2], size[3], "row" }, { pr }, { NoTeam = true })
				end
			end)
		end

		-- x3: the columns show the short note only, no tag
		H.at(1920, 1080, false, "hc_i8_copy_note", function(ES2, tag)
			local storm = function(r)
				return PC.RarityPool("Storm", r)[1]
			end
			local a, b, c = storm("Rare") or epic, storm("Legendary") or epic, storm("Epic") or epic
			H.sync({ Team = { a.Id, b.Id, c.Id }, Owned = { [a.Id] = 1, [b.Id] = 1, [c.Id] = 2 }, Levels = { [a.Id] = 80, [b.Id] = 80, [c.Id] = 80 } })
			H.reveal(ES2, H.result("Storm", { H.pull("Storm", a), H.pull("Storm", b), H.pull("Storm", c, { IsNew = false, Count = 2 }) }))
			local tags = 0
			for j = 1, 3 do
				if H.tagWith(j, "GARDEN HELPER") then
					tags = tags + 1
				end
			end
			T.check(H.col(3) ~= nil and tags == 0, tag .. ": an x3 reveal's columns show no GARDEN HELPER tag", tostring(tags))
			local note = H.part(3, "Note")
			T.check(note ~= nil and note.Text:gsub("\n", " "):find("copy 2", 1, true) ~= nil, tag .. ": ...the copy's column says 'copy 2'", note and note.Text or "no Note")
			-- (fix round 1, the review's M6) a stack-full substitute (99 copies: the server paid Tokens instead) is no copy the
			-- garden gets: its x1 reveal shows the stack-full line and no GARDEN HELPER tag; the control: a copy shows one
			H.sync({ Team = { a.Id }, Owned = { [a.Id] = 1, [epic.Id] = 99 }, Levels = { [a.Id] = 80, [epic.Id] = 1 } })
			H.reveal(ES2, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
			T.check(H.tagWith(1, "GARDEN HELPER") ~= nil, tag .. ": (control) a copy's x1 reveal shows the GARDEN HELPER tag")
			local sub = H.pull("Cloud", epic, { IsNew = false, Count = 99 })
			sub.Substitute = { Tokens = 800 }
			H.reveal(ES2, H.result("Cloud", { sub }))
			local subNote = H.part(1, "Note")
			T.check(subNote ~= nil and subNote.Text:find("Stack full", 1, true) ~= nil, tag .. ": (precondition) the substitute's reveal reads its stack-full line", subNote and subNote.Text or "no Note")
			local subTag = H.tagWith(1, "GARDEN HELPER")
			T.check(subTag == nil, tag .. ": a stack-full substitute shows no GARDEN HELPER tag", subTag and H.show(H.rect(subTag)) or "none")
		end)
	end)

	----------------------------------------------------------------------
	-- I1: the compare line and the Put in team plank
	----------------------------------------------------------------------
	S.hc_i1_put_in_team = guarded("hc_i1_put_in_team", function()
		local PC = H.req("shared/PetCatalog")
		local Theme = H.req("shared/Theme")
		local Bits = H.req("client/UI/PetBits")
		local PCtl = H.mod("PetsController")
		T.check(type(PCtl) == "table" and type(PCtl.TeamOffer) == "function", "hc_i1: PetsController.TeamOffer(key) exists")
		T.check(type(PCtl) == "table" and type(PCtl.BaseName) == "function", "hc_i1: PetsController.BaseName(key) exists")
		local commons, epics, legends = H.pool("Common"), H.pool("Epic"), H.pool("Legendary")
		local epic = PC.RarityPool("Cloud", "Epic")[1]
		local weakTeam = { commons[1].Id, commons[2].Id, commons[3].Id }
		local strongTeam = { legends[1].Id, legends[2].Id, (legends[3] or epics[2]).Id }
		local function owned(list, extra)
			local o = {}
			for _, id in ipairs(list) do
				o[id] = 1
			end
			for id, n in pairs(extra or {}) do
				o[id] = n
			end
			return o
		end
		local weakLevels = { [weakTeam[1]] = 3, [weakTeam[2]] = 2, [weakTeam[3]] = 1, [epic.Id] = 1 }
		local strongLevels = { [strongTeam[1]] = 60, [strongTeam[2]] = 60, [strongTeam[3]] = 60 }
		local gold = Theme.Sign.Gold

		-- the weakest of the weak team (slot 3 at level 1: the later slot on a tie)
		local function weakest(team)
			local at, p = nil, math.huge
			for i = #team, 1, -1 do
				local v = H.power(team[i])
				if v < p then
					at, p = i, v
				end
			end
			return at, p
		end

		-- PC, 1920x1080: the line, the plank, the tap, the wait, the sync
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
			local wi, wp = weakest(weakTeam)
			local ep = H.power(epic.Id)
			if not T.check(ep > wp, tag .. ": (precondition) the hatched Epic beats the weakest team pet", fmt("%d vs %d", ep, wp)) then
				return
			end
			local wname = Bits.displayName(weakTeam[wi])
			if type(PCtl.TeamOffer) == "function" then
				local o = PCtl.TeamOffer(epic.Id)
				T.check(type(o) == "table" and o.Slot == wi and o.Power == ep and o.WeakestName == wname and type(o.Keys) == "table" and o.Keys[wi] == epic.Id,
					tag .. ": TeamOffer(key) = { Slot = the weakest's, Keys with the key there, WeakestName, Power }", o and fmt("slot %s keys %s name %s power %s", tostring(o.Slot), H.list(o.Keys), tostring(o.WeakestName), tostring(o.Power)) or "nil")
			end
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			local line = H.part(1, "PowerLine")
			local pw, than = line and line:FindFirstChild("Power"), line and line:FindFirstChild("Than")
			if T.check(line ~= nil and H.shown(line) and pw ~= nil and than ~= nil, tag .. ": the sign shows the compare line (Col1 > PowerLine: Power, Than)") then
				T.check(H.has(line, "PixelIcon", "sword") ~= nil, tag .. ": ...led by the sword mark")
				T.eq(pw.Text, "Power " .. Theme.Short(ep) .. " " .. DOT, tag .. ": ...'Power <n> ·' on PC")
				T.eq(than.Text, "Stronger than " .. wname .. "!", tag .. ": ...then 'Stronger than <weakest>!'")
				T.check(abs(than.TextColor3.R - gold.R) < 0.01 and abs(than.TextColor3.G - gold.G) < 0.01 and abs(than.TextColor3.B - gold.B) < 0.01, tag .. ": ...in gold")
				T.check(H.inside(H.rect(line), H.rect(H.part(1, "Plate")), 2), tag .. ": ...inside the nameplate", H.show(H.rect(line)))
				-- (Fable gate 2 round 1, the CanvasGroup minor) the line's words are drawn as plain labels, as the note right above
				-- them (text through a CanvasGroup's texture can look softer), and the chain's text fade still reaches every part:
				-- at the rise's start (TextIn 0) the two labels and the sword's lit cells are clear, at its end (1) shown again
				T.check(not line:IsA("CanvasGroup"), tag .. ": ...its words plain labels, no CanvasGroup (as the note)", line.ClassName)
				local reveal = H.content() and H.content():FindFirstChild("Reveal")
				local textIn = reveal and reveal:FindFirstChild("TextIn")
				if T.check(textIn ~= nil and textIn:IsA("NumberValue"), tag .. ": (precondition) the reveal's text rise (Reveal > TextIn)") then
					local function faded()
						local out = {}
						for _, l in ipairs({ pw, than }) do
							out[#out + 1] = fmt("%s %.2f", l.Name, l.TextTransparency)
						end
						local cells = H.cells(line:FindFirstChild("Mark"))
						local lit = 0
						for _, c in ipairs(line:FindFirstChild("Mark") and line:FindFirstChild("Mark"):GetDescendants() or {}) do
							if c:IsA("Frame") and #c:GetChildren() == 0 and c.BackgroundTransparency < 0.99 then
								lit = lit + 1
							end
						end
						return pw.TextTransparency, than.TextTransparency, lit, #cells, table.concat(out, ", ")
					end
					textIn.Value = 0
					local p0, t0, lit0, _, s0 = faded()
					textIn.Value = 1
					local p1, t1, lit1, n1, s1 = faded()
					T.check(p0 > 0.99 and t0 > 0.99 and lit0 == 0, tag .. ": ...the chain's fade clears the Power words, the gold words and the sword (TextIn 0)", fmt("%s, %d sword cells lit", s0, lit0))
					T.check(p1 < 0.01 and t1 < 0.01 and lit1 > 0 and lit1 == n1, tag .. ": ...and shows them again (TextIn 1)", fmt("%s, %d of %d sword cells lit", s1, lit1, n1))
				end
			end
			local put, again, done = H.bar("PutTeam"), H.bar("SpinAgain"), H.bar("Done")
			if not T.check(put ~= nil and H.shown(put) and H.label(put) ~= nil, tag .. ": the bar shows the Put in team plank (BottomBar > PutTeam)") then
				return
			end
			T.eq(H.label(put).Text, "Put in team", tag .. ": ...reading 'Put in team'")
			T.check(put:GetAttribute("Kind") == "Green" and done:GetAttribute("Kind") == "Stone", tag .. ": ...green, Done stone (one green action)", fmt("put %s, done %s", tostring(put:GetAttribute("Kind")), tostring(done:GetAttribute("Kind"))))
			T.check(H.rect(again).R <= H.rect(put).X + 0.5 and H.rect(put).R <= H.rect(done).X + 0.5, tag .. ": ...between Spin again and Done", H.show(H.rect(again)) .. " " .. H.show(H.rect(put)) .. " " .. H.show(H.rect(done)))
			local mark = #Mock.RemoteLog
			Mock.Click(put)
			KC().advance(0.1)
			local calls = H.calls(mark)
			local want = { weakTeam[1], weakTeam[2], weakTeam[3] }
			want[wi] = epic.Id
			local sent = calls[1] and calls[1].args[3]
			T.check(#calls == 1 and calls[1].args[2] == 1 and type(sent) == "table" and #sent == 3 and sent[1] == want[1] and sent[2] == want[2] and sent[3] == want[3],
				tag .. ": one tap sends TeamSet(1, keys) once, the new key in the weakest's slot, the other two unchanged", fmt("%d call(s), keys %s (want %s)", #calls, H.list(sent), H.list(want)))
			T.check(put:GetAttribute("Disabled") == true and H.label(put).Text ~= "In your team", tag .. ": ...the plank waits (disabled) until the sync shows it", fmt("disabled %s, %q", tostring(put:GetAttribute("Disabled")), H.label(put).Text))
			mark = #Mock.RemoteLog
			Mock.Click(put)
			KC().advance(0.6)
			Mock.Click(put)
			KC().advance(0.1)
			T.check(#H.calls(mark) == 0, tag .. ": ...and fires nothing more while it waits", tostring(#H.calls(mark)))
			H.sync({ Team = want, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
			T.eq(H.label(put).Text, "In your team", tag .. ": the sync with the key in the team: 'In your team'")
			T.check(put:GetAttribute("Kind") == "Stone" and H.has(put, "PixelIcon", "check") ~= nil, tag .. ": ...stone, with the check mark", tostring(put:GetAttribute("Kind")))
			T.check(done:GetAttribute("Kind") == "Green", tag .. ": ...Done green again", tostring(done:GetAttribute("Kind")))
			KC().advance(0.6)
			mark = #Mock.RemoteLog
			local inInk = H.label(put).TextColor3
			Mock.Click(put)
			-- (fix round 1, the review's tick finding) the tap restarts ARM_QUIET: the plank shows disabled for 0.5 s, its words
			-- in the Off ink; the check mark takes the words' ink with them (it kept the stone ink before)
			KC().advance(0.2)
			local function tickInk(when)
				local box = H.has(put, "PixelIcon", "check")
				local cells = H.cells(box)
				local ink = H.label(put).TextColor3
				local off = {}
				for _, c in ipairs(cells) do
					local col = c.BackgroundColor3
					if abs(col.R - ink.R) > 0.01 or abs(col.G - ink.G) > 0.01 or abs(col.B - ink.B) > 0.01 then
						off[#off + 1] = fmt("(%.2f,%.2f,%.2f)", col.R, col.G, col.B)
					end
				end
				T.check(#cells > 0 and #off == 0, tag .. ": ...the check mark in the words' ink " .. when, fmt("%d cells, %d off the ink (%.2f,%.2f,%.2f): %s", #cells, #off, ink.R, ink.G, ink.B, table.concat(off, " ", 1, math.min(#off, 3))))
			end
			local quietInk = H.label(put).TextColor3
			T.check(put:GetAttribute("Disabled") == true and (abs(quietInk.R - inInk.R) + abs(quietInk.G - inInk.G) + abs(quietInk.B - inInk.B)) > 0.03,
				tag .. ": (precondition) a tap's quiet time shows the plank disabled, its words in another ink", fmt("disabled %s", tostring(put:GetAttribute("Disabled"))))
			tickInk("while it is disabled")
			KC().advance(0.6)
			tickInk("armed again")
			T.check(#H.calls(mark) == 0, tag .. ": ...'In your team' fires nothing", tostring(#H.calls(mark)))

			-- a refusal: a "bad" Notify puts the green plank back
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			put, done = H.bar("PutTeam"), H.bar("Done")
			if put then
				Mock.Click(put)
				KC().advance(0.2)
				KC().toClient("Notify", "That team is not valid", "bad", 3)
				-- (past the stage's ARM_QUIET 0.5 s after a tap: every plank re-arms then)
				KC().advance(0.5)
				T.check(H.label(put).Text == "Put in team" and put:GetAttribute("Disabled") ~= true and put:GetAttribute("Kind") == "Green" and done:GetAttribute("Kind") == "Stone",
					tag .. ": a 'bad' Notify puts the green plank back (Done stone)", fmt("%q disabled %s kind %s done %s", H.label(put).Text, tostring(put:GetAttribute("Disabled")), tostring(put:GetAttribute("Kind")), tostring(done:GetAttribute("Kind"))))
				-- no sync for 3 s: the same
				KC().advance(0.6)
				Mock.Click(put)
				KC().advance(3.2)
				T.check(H.label(put).Text == "Put in team" and put:GetAttribute("Disabled") ~= true and put:GetAttribute("Kind") == "Green",
					tag .. ": 3 s without the sync put the green plank back", fmt("%q disabled %s", H.label(put).Text, tostring(put:GetAttribute("Disabled"))))
			else
				T.fail(tag .. ": a 'bad' Notify puts the green plank back (Done stone)", "no plank")
			end

			-- (fix round 1, the review's M3) a sync WITHOUT the key while the plank waits (any other profile change, or the
			-- refusal's own sync) leaves it waiting: only the key in the team says "In your team"; the refusal after it puts the
			-- green plank back
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			put, done = H.bar("PutTeam"), H.bar("Done")
			if T.check(put ~= nil and H.shown(put), tag .. " sync-wait: (setup) the plank shows") then
				mark = #Mock.RemoteLog
				Mock.Click(put)
				KC().advance(0.1)
				T.check(#H.calls(mark) == 1, tag .. " sync-wait: (step) the tap sends TeamSet", tostring(#H.calls(mark)))
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
				T.check(H.label(put).Text ~= "In your team" and put:GetAttribute("Disabled") == true and done:GetAttribute("Kind") == "Stone",
					tag .. " sync-wait: a sync without the key leaves the plank waiting (disabled, not 'In your team', Done stone)", fmt("%q disabled %s done %s", H.label(put).Text, tostring(put:GetAttribute("Disabled")), tostring(done:GetAttribute("Kind"))))
				KC().toClient("Notify", "That team is not valid", "bad", 3)
				KC().advance(0.5)
				T.check(H.label(put).Text == "Put in team" and put:GetAttribute("Disabled") ~= true and put:GetAttribute("Kind") == "Green",
					tag .. " sync-wait: ...and the refusal after it puts the green plank back", fmt("%q disabled %s kind %s", H.label(put).Text, tostring(put:GetAttribute("Disabled")), tostring(put:GetAttribute("Kind"))))
			end

			-- (fix round 1, the review's M4) a stack-full substitute of a pet stronger than the weakest team pet: the server
			-- paid Tokens and granted no pet, so neither the line nor the plank shows; the control: the same pet as a copy shows both
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 99 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 99 }) }))
			T.check(H.shown(H.part(1, "PowerLine")) and H.shown(H.bar("PutTeam")), tag .. " substitute: (control) a copy of the same stronger pet shows the line and the plank")
			local subPull = H.pull("Cloud", epic, { IsNew = false, Count = 99 })
			subPull.Substitute = { Tokens = 800 }
			H.reveal(ES, H.result("Cloud", { subPull }))
			T.check(not H.shown(H.part(1, "PowerLine")) and not H.shown(H.bar("PutTeam")), tag .. " substitute: a stack-full substitute shows no line and no plank")
			T.check(H.bar("Done") ~= nil and H.bar("Done"):GetAttribute("Kind") == "Green", tag .. " substitute: ...Done stays green")

			-- a weaker pet: neither
			H.sync({ Team = strongTeam, Owned = owned(strongTeam, { [commons[1].Id] = 1 }), Levels = strongLevels })
			T.check(H.power(commons[1].Id) < select(2, weakest(strongTeam)), tag .. ": (precondition) the Common is weaker than every team pet", fmt("%d vs %d", H.power(commons[1].Id), select(2, weakest(strongTeam))))
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", commons[1]) }))
			T.check(not H.shown(H.part(1, "PowerLine")) and not H.shown(H.bar("PutTeam")), tag .. ": a weaker pet shows no line and no plank")
			T.check(H.bar("Done") ~= nil and H.bar("Done"):GetAttribute("Kind") == "Green", tag .. ": ...Done stays green")

			-- an empty slot: the Power part alone and the plank (the key appended)
			local two = { weakTeam[1], weakTeam[2] }
			H.sync({ Team = two, Owned = owned(two, { [epic.Id] = 1 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			line = H.part(1, "PowerLine")
			than = line and line:FindFirstChild("Than")
			T.check(line ~= nil and H.shown(line) and not (than and H.shown(than) and than.Text ~= ""), tag .. ": an empty slot: the Power part alone")
			put = H.bar("PutTeam")
			if T.check(put ~= nil and H.shown(put), tag .. ": ...and the plank") then
				mark = #Mock.RemoteLog
				Mock.Click(put)
				KC().advance(0.1)
				calls = H.calls(mark)
				sent = calls[1] and calls[1].args[3]
				T.check(#calls == 1 and type(sent) == "table" and #sent == 3 and sent[1] == two[1] and sent[2] == two[2] and sent[3] == epic.Id, tag .. ": ...its tap fills the empty slot", H.list(sent))
			end

			-- a copy of a pet already in the team: neither
			local inTeam = { epic.Id, weakTeam[1], weakTeam[2] }
			H.sync({ Team = inTeam, Owned = owned(inTeam, { [epic.Id] = 2 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
			T.check(not H.shown(H.part(1, "PowerLine")) and not H.shown(H.bar("PutTeam")), tag .. ": a copy of a pet already in the team shows no line and no plank")

			-- a busy key: neither
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 2 }), Levels = weakLevels, Busy = { [epic.Id] = "Training" } })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
			T.check(not H.shown(H.part(1, "PowerLine")) and not H.shown(H.bar("PutTeam")), tag .. ": a busy key (in training) shows no line and no plank")
			-- (fix round 1) and busy in the garden (State.Busy "Garden": the server marks it only when no copy is free)
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 2 }), Levels = weakLevels, Busy = { [epic.Id] = "Garden" } })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
			T.check(not H.shown(H.part(1, "PowerLine")) and not H.shown(H.bar("PutTeam")), tag .. ": a busy key (in the garden) shows no line and no plank")
			-- (the control: the same copy, not busy, shows both)
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 2 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
			T.check(H.shown(H.part(1, "PowerLine")) and H.shown(H.bar("PutTeam")), tag .. ": (control) the same copy, not busy, shows the line and the plank")

			-- the offer with the Pets window never opened, then open; then the window's cache after a level-up
			if type(PCtl.TeamOffer) == "function" then
				-- (the stage refuses the Pets window while it shows)
				if ES.IsShowing() then
					ES.Close()
					KC().advance(0.3)
				end
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
				local closed = PCtl.TeamOffer(epic.Id)
				PCtl.Open({})
				KC().advance(0.6)
				T.check(PCtl.IsOpen() == true, tag .. ": (precondition) the Pets window opens (its power cache fills)")
				local open = PCtl.TeamOffer(epic.Id)
				T.check(closed ~= nil and open ~= nil and closed.Slot == open.Slot and closed.Power == open.Power and closed.WeakestName == open.WeakestName and H.list(closed.Keys) == H.list(open.Keys),
					tag .. ": the offer is the same with the Pets window never opened and with it open", fmt("%s / %s", closed and H.list(closed.Keys) or "nil", open and H.list(open.Keys) or "nil"))
				PCtl.Close(true)
				KC().advance(0.4)
				-- the window cached every team pet's power; the weakest levels up past the Epic while it is closed
				local up = {}
				for k, v in pairs(weakLevels) do
					up[k] = v
				end
				for i = 1, 3 do
					up[weakTeam[i]] = 100
				end
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = up })
				local fresh = math.huge
				for i = 1, 3 do
					fresh = math.min(fresh, H.power(weakTeam[i], 100))
				end
				local after = PCtl.TeamOffer(epic.Id)
				if fresh >= ep then
					T.check(after == nil, tag .. ": after the team levelled up (the window's cache holding the old power) the offer reads the new power: none", fmt("weakest now %d, the Epic %d, offer %s", fresh, ep, after and H.list(after.Keys) or "nil"))
				else
					T.check(after ~= nil and after.WeakestName ~= nil, tag .. ": after a level-up the offer reads the new power", fmt("weakest now %d, the Epic %d", fresh, ep))
				end
			end
		end)

		-- x3: "Put best in team", the strongest pull that beats the team, no line in the columns
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			local storm = function(r)
				return PC.RarityPool("Storm", r)
			end
			local lo = storm("Common")[1] or storm("Uncommon")[1] or commons[1]
			local mid = storm("Rare")[1] or storm("Epic")[1]
			local hi = storm("Legendary")[1]
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [lo.Id] = 1, [mid.Id] = 1, [hi.Id] = 1 }), Levels = weakLevels })
			local wi = weakest(weakTeam)
			T.check(H.power(hi.Id) > H.power(mid.Id) and H.power(mid.Id) > select(2, weakest(weakTeam)), tag .. ": (precondition) two of the three pulls beat the team, the Legendary the most",
				fmt("%d / %d / weakest %d", H.power(hi.Id), H.power(mid.Id), select(2, weakest(weakTeam))))
			H.reveal(ES, H.result("Storm", { H.pull("Storm", lo), H.pull("Storm", hi), H.pull("Storm", mid) }))
			local put = H.bar("PutTeam")
			if T.check(put ~= nil and H.shown(put) and H.label(put) ~= nil, tag .. ": an x3 reveal shows the plank") then
				T.eq(H.label(put).Text, "Put best in team", tag .. ": ...reading 'Put best in team'")
				local mark = #Mock.RemoteLog
				Mock.Click(put)
				KC().advance(0.1)
				local calls = H.calls(mark)
				local sent = calls[1] and calls[1].args[3]
				T.check(#calls == 1 and type(sent) == "table" and sent[wi] == hi.Id, tag .. ": ...its tap sends the strongest pull that beats the team", H.list(sent))
			end
			local lines = 0
			for j = 1, 3 do
				if H.shown(H.part(j, "PowerLine")) then
					lines = lines + 1
				end
			end
			T.check(H.col(3) ~= nil and lines == 0, tag .. ": ...no compare line in its columns", tostring(lines))
		end)

		-- (fix round 1, the review's M2) the ACTIVE preset (the plan: "the active preset from State"), not preset 1: a weak
		-- active preset 2 beside a strong preset 1 gets the offer, its tap sends TeamSet(2, preset 2's team with the key) and
		-- the sync with the key in preset 2 says "In your team"; a strong active preset 2 beside a weak preset 1 gets none
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			local all = owned(weakTeam, { [epic.Id] = 1 })
			local levels = { [epic.Id] = 1 }
			for _, list in ipairs({ weakTeam, strongTeam }) do
				for _, k in ipairs(list) do
					all[k] = 1
				end
			end
			for k, v in pairs(weakLevels) do
				levels[k] = v
			end
			for k, v in pairs(strongLevels) do
				levels[k] = v
			end
			H.sync({ Presets = { strongTeam, weakTeam }, Active = 2, Owned = all, Levels = levels })
			local wi = weakest(weakTeam)
			if type(PCtl.TeamOffer) == "function" then
				local o = PCtl.TeamOffer(epic.Id)
				T.check(type(o) == "table" and o.Preset == 2 and o.Slot == wi, tag .. " preset 2: TeamOffer reads the active preset (2)", o and fmt("preset %s slot %s keys %s", tostring(o.Preset), tostring(o.Slot), H.list(o.Keys)) or "nil")
			end
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			local put = H.bar("PutTeam")
			if T.check(put ~= nil and H.shown(put) and H.shown(H.part(1, "PowerLine")), tag .. " preset 2: a weak active preset 2 (preset 1 strong) shows the line and the plank") then
				local mark = #Mock.RemoteLog
				Mock.Click(put)
				KC().advance(0.1)
				local calls = H.calls(mark)
				local sent = calls[1] and calls[1].args[3]
				local want = { weakTeam[1], weakTeam[2], weakTeam[3] }
				want[wi] = epic.Id
				T.check(#calls == 1 and calls[1].args[2] == 2 and H.list(sent) == H.list(want), tag .. " preset 2: the tap sends TeamSet(2, preset 2's team with the key)",
					fmt("%d call(s), preset %s, keys %s (want %s)", #calls, tostring(calls[1] and calls[1].args[2]), H.list(sent), H.list(want)))
				-- the sync puts the key in preset 2 (preset 1 keeps its strong team)
				H.sync({ Presets = { strongTeam, want }, Active = 2, Owned = all, Levels = levels })
				T.eq(H.label(put).Text, "In your team", tag .. " preset 2: the sync with the key in the active preset 2 says 'In your team'")
			end
			-- preset 1 weak, the active preset 2 strong: none
			H.sync({ Presets = { weakTeam, strongTeam }, Active = 2, Owned = all, Levels = levels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			T.check(not H.shown(H.bar("PutTeam")) and not H.shown(H.part(1, "PowerLine")), tag .. " preset 2: a strong active preset 2 (preset 1 weak) shows no line and no plank")
			-- and a weak preset 1 with the key already in the active preset 2: none (the key is in the active team)
			H.sync({ Presets = { weakTeam, { epic.Id, weakTeam[1], weakTeam[2] } }, Active = 2, Owned = all, Levels = levels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			T.check(not H.shown(H.bar("PutTeam")) and not H.shown(H.part(1, "PowerLine")), tag .. " preset 2: the key in the active preset 2 shows no line and no plank")
		end)

		-- (fix round 1, the review's race finding) Spin again first, then Put in team while the spin waits for its answer:
		-- the plank shows disabled while the spin is pending and a tap on it sends nothing, so the next roll's offer is read
		-- against the team the player really has. The server's order is played as it runs (BuyRoulette is one step: its sync
		-- with the team as it stands, then RouletteResult; a TeamSet sent after it lands after it): roll B's line and plank
		-- always match a fresh TeamOffer(B), and its tap never throws out a pet put in a moment before
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
			local wp = select(2, weakest(weakTeam))
			local ep = H.power(epic.Id)
			-- roll B: a pull that beats the weakest team pet but not the Epic (puddle_frog in today's catalog)
			local B = nil
			for _, def in ipairs(PC.PossiblePets("Cloud")) do
				local p = H.power(def.Id)
				if not B and def.Id ~= epic.Id and p > wp and p < ep and def.Id ~= weakTeam[1] and def.Id ~= weakTeam[2] and def.Id ~= weakTeam[3] then
					B = def
				end
			end
			if not T.check(B ~= nil, tag .. " race: (precondition) a Cloud pull B between the weakest team pet and the Epic") then
				return
			end
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			local again, put = H.bar("SpinAgain"), H.bar("PutTeam")
			if not T.check(again ~= nil and put ~= nil and H.shown(put), tag .. " race: (setup) roll A shows Spin again and Put in team") then
				return
			end
			local m0 = #Mock.RemoteLog
			Mock.Click(again)
			KC().advance(0.1)
			T.check(#KC().serverCalls("BuyRoulette", m0) == 1 and ES.IsPending(), tag .. " race: (step) Spin again sent BuyRoulette, the stage waits for its answer")
			-- past ARM_QUIET: every other plank would be armed again
			KC().advance(0.6)
			T.check(put:GetAttribute("Disabled") == true, tag .. " race: Put in team shows disabled while the spin is pending", fmt("disabled %s", tostring(put:GetAttribute("Disabled"))))
			local m1 = #Mock.RemoteLog
			Mock.Click(put)
			KC().advance(0.1)
			local setsA = H.calls(m1)
			T.check(#setsA == 0, tag .. " race: ...and a tap on it sends nothing", fmt("%d TeamSet %s", #setsA, setsA[1] and H.list(setsA[1].args[3]) or ""))
			-- the server: BuyRoulette's sync (the team as it stands, B owned), then RouletteResult B; then any TeamSet sent
			local ownedB = owned(weakTeam, { [epic.Id] = 1, [B.Id] = 1 })
			H.sync({ Team = weakTeam, Owned = ownedB, Levels = weakLevels })
			local resB = H.result("Cloud", { H.pull("Cloud", B) })
			KC().toClient("RouletteResult", resB)
			KC().advance(0.1)
			if ES.IsPending() then
				ES._Answer(resB)
				KC().advance(0.1)
			end
			local teamNow = weakTeam
			if setsA[1] and type(setsA[1].args[3]) == "table" then
				teamNow = setsA[1].args[3]
				H.sync({ Team = teamNow, Owned = ownedB, Levels = weakLevels })
			end
			ES.Skip()
			KC().advance(STEP)
			KC().advance(2.2)
			local nameB = H.part(1, "Name")
			T.check(nameB ~= nil and nameB.Text:lower():find(B.Name:lower(), 1, true) ~= nil, tag .. " race: (step) roll B is revealed", nameB and nameB.Text or "-")
			local fresh = PCtl.TeamOffer(B.Id)
			local putB, lineB = H.bar("PutTeam"), H.part(1, "PowerLine")
			local thanB = lineB and lineB:FindFirstChild("Than")
			T.check((fresh ~= nil) == (putB ~= nil and H.shown(putB)), tag .. " race: roll B shows Put in team exactly when a fresh offer exists",
				fmt("plank shown %s, a fresh TeamOffer(B) %s (team %s)", tostring(putB ~= nil and H.shown(putB)), fresh and H.list(fresh.Keys) or "nil", H.list(teamNow)))
			if fresh and thanB and H.shown(lineB) then
				T.check(thanB.Text:find(tostring(fresh.WeakestName), 1, true) ~= nil or thanB.Text == "Stronger!", tag .. " race: ...its line names the team's weakest pet now",
					fmt("line %q, the weakest now %s", thanB.Text, tostring(fresh.WeakestName)))
			end
			if putB and H.shown(putB) then
				KC().advance(0.6)
				local m2 = #Mock.RemoteLog
				Mock.Click(putB)
				KC().advance(0.1)
				local setsB = H.calls(m2)
				local sent = setsB[1] and setsB[1].args[3]
				T.check(#setsB == 1 and fresh ~= nil and H.list(sent) == H.list(fresh.Keys), tag .. " race: ...its tap sends the fresh offer's team",
					fmt("%d TeamSet, keys %s (fresh %s)", #setsB, H.list(sent), fresh and H.list(fresh.Keys) or "nil"))
			end
		end)

		-- (fix round 1, the review's race finding, part 2) a sync that changes the active team while the plank offers (any
		-- other path: a team set elsewhere, a pet levelled) reads the offer again: a new weakest pet renames the line and
		-- changes what the tap sends; a team that no longer loses to the pet hides the line and the plank (Done green)
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
			H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
			local put, line = H.bar("PutTeam"), H.part(1, "PowerLine")
			local than = line and line:FindFirstChild("Than")
			if not T.check(put ~= nil and H.shown(put) and than ~= nil, tag .. " re-offer: (setup) the line and the plank show") then
				return
			end
			-- the weakest pet levels up past the second weakest: the offer's weakest changes
			local wi = weakest(weakTeam)
			local up = {}
			for k, v in pairs(weakLevels) do
				up[k] = v
			end
			up[weakTeam[wi]] = 10
			local cut = {}
			for i = 1, 3 do
				cut[i] = H.power(weakTeam[i], up[weakTeam[i]])
			end
			local wj, wpj = nil, math.huge
			for i = 3, 1, -1 do
				if cut[i] < wpj then
					wj, wpj = i, cut[i]
				end
			end
			if T.check(wj ~= wi and wpj < H.power(epic.Id), tag .. " re-offer: (precondition) the level-up moves the weakest to another slot, still weaker than the Epic", fmt("slot %s -> %s", tostring(wi), tostring(wj))) then
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = up })
				local newName = Bits.displayName(weakTeam[wj])
				line = H.part(1, "PowerLine")
				than = line and line:FindFirstChild("Than")
				T.check(than ~= nil and H.shown(line) and than.Text == "Stronger than " .. newName .. "!", tag .. " re-offer: the line names the new weakest pet", fmt("%q (want %s)", than and than.Text or "-", newName))
				KC().advance(0.6)
				local mark = #Mock.RemoteLog
				Mock.Click(H.bar("PutTeam"))
				KC().advance(0.1)
				local calls = H.calls(mark)
				local sent = calls[1] and calls[1].args[3]
				T.check(#calls == 1 and type(sent) == "table" and sent[wj] == epic.Id and sent[wi] == weakTeam[wi], tag .. " re-offer: ...and the tap puts the key in its slot", H.list(sent))
				KC().toClient("Notify", "That team is not valid", "bad", 3)
				KC().advance(0.6)
			end
			-- the team grows strong while the plank offers: the line and the plank go, Done turns green
			H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = { [weakTeam[1]] = 100, [weakTeam[2]] = 100, [weakTeam[3]] = 100, [epic.Id] = 1 } })
			T.check(PCtl.TeamOffer(epic.Id) == nil, tag .. " re-offer: (precondition) the levelled team gets no offer")
			T.check(not H.shown(H.bar("PutTeam")) and not H.shown(H.part(1, "PowerLine")), tag .. " re-offer: a team that no longer loses to the pet hides the line and the plank",
				fmt("plank %s, line %s", tostring(H.shown(H.bar("PutTeam"))), tostring(H.shown(H.part(1, "PowerLine")))))
			T.check(H.bar("Done") ~= nil and H.bar("Done"):GetAttribute("Kind") == "Green", tag .. " re-offer: ...and Done is the green action again", tostring(H.bar("Done") and H.bar("Done"):GetAttribute("Kind")))
		end)

		-- the sizes: a copy stronger than a team pet of another kind (the tag, the line and the plank: the tallest sign), x1
		-- and x3; the bar's planks and chips apart, 44 px, words whole; the plate whole on screen
		-- (fix round, the pre-read) + 568x320, the shortest landscape phone the kit checks (hatch_fits_phone): there the x1 copy
		-- and stronger put its planks over Fast hatch; its x3 is checked against the plain x3 of that size (below)
		local sizes = { { 1920, 1080, false, "pc" }, { 1280, 720, false, "pc" }, { 390, 844, true, "portrait" }, { 640, 360, true, "row" }, { 667, 375, true, "row" }, { 844, 390, true, "row" }, { 568, 320, true, "row", "short" } }
		for _, size in ipairs(sizes) do
			H.at(size[1], size[2], size[3], "hc_i1_put_in_team", function(ES, tag)
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 2 }), Levels = weakLevels })
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
				local tagF = H.tagWith(1, "GARDEN HELPER")
				local line, note, name, plate = H.part(1, "PowerLine"), H.part(1, "Note"), H.part(1, "Name"), H.part(1, "Plate")
				local put = H.bar("PutTeam")
				if not T.check(tagF ~= nil and line ~= nil and H.shown(line) and put ~= nil and H.shown(put), tag .. ": a copy stronger than another team pet shows the GARDEN HELPER tag, the line and the plank") then
					return
				end
				local parts = { { "tag", H.rect(tagF) }, { "line", H.rect(line) }, { "note", H.noteBox(note) }, { "name", H.rect(name) } }
				local bad = {}
				for i = 1, #parts do
					for k = i + 1, #parts do
						if H.overlap(parts[i][2], parts[k][2]) then
							bad[#bad + 1] = parts[i][1] .. " on " .. parts[k][1]
						end
					end
				end
				T.check(#bad == 0, tag .. ": ...the name, the note, the tag and the line apart", table.concat(bad, ", "))
				local pr = H.rect(plate)
				T.check(H.inside(H.rect(tagF), pr, 2) and H.inside(H.rect(line), pr, 2), tag .. ": ...the tag and the line inside the nameplate", H.show(H.rect(line)) .. " in " .. H.show(pr))
				-- the line's words whole: the line inside the plate, its gold words whole
				-- ((Fable gate 2 round 1) the drawn words, H.ink: fix round 1 read them in the measure's face)
				local than = line:FindFirstChild("Than")
				if than and than.Text ~= "" then
					local tr, ti = H.rect(than), H.ink(than)
					T.check(ti.X >= tr.X - 1 and ti.R <= tr.R + 1 and ti.R <= pr.R + 0.5, tag .. ": ...'" .. than.Text .. "' whole", fmt("drawn %.1f..%.1f in its box %.1f..%.1f", ti.X, ti.R, tr.X, tr.R))
				end
				local pw = line:FindFirstChild("Power")
				if pw then
					T.check(pw.Text == (size[4] == "pc" and ("Power " .. Theme.Short(H.power(epic.Id)) .. " " .. DOT) or (Theme.Short(H.power(epic.Id)) .. " " .. DOT)),
						tag .. ": ..." .. (size[4] == "pc" and "'Power <n> ·' on PC" or "'<n> ·' on a phone (the sword mark and the number)"), pw.Text)
				end
				T.check(pr.X >= -0.5 and pr.Y >= -0.5 and pr.R <= size[1] + 0.5 and pr.B <= size[2] + 0.5, tag .. ": ...the sign whole on screen", H.show(pr))
				-- (fix round 1, the review's centring finding) the line's drawn words (the sword's first lit cell to the gold words'
				-- end) centred on the nameplate, as the note and the tag above it are (they had sat 8 to 13 px left of it)
				local centred = H.lineCentred
				centred(tag, line, plate)
				H.lineParts(tag, line, plate)
				-- (Fable gate 2 round 1) 568x320's GARDEN HELPER tag on the note's line: 8 px after the note's DRAWN end (8 to 9:
				-- whole px), the tag's box from the words' last letter (fix round 1 measured the words in the Enum font)
				if size[5] == "short" then
					local nr = H.rect(note)
					local tr = H.rect(tagF)
					if T.check(abs((tr.Y + tr.H / 2) - (nr.Y + nr.H / 2)) <= 1 and not note.Text:find("\n", 1, true), tag .. ": (precondition) the GARDEN HELPER tag sits on the note's one line (inline)", H.show(tr) .. " note " .. H.show(nr)) then
						local drawnEnd = nr.X + (nr.W + H.drawnW(note, note.Text, note.TextSize)) / 2
						local gap = tr.X - drawnEnd
						T.check(gap >= 8 - 0.01 and gap <= 9 + 0.01, tag .. ": ...the tag 8 px after the note's drawn words (8 to 9)", fmt("words end %.1f, tag from %.1f: %.1f px", drawnEnd, tr.X, gap))
					end
				end
				-- (fix round 1, the review's words finding) Spin again keeps its words wherever a words form fits: every size but the
				-- shortest phone (568x320), whose x1 has no room for them (its coin and price alone)
				H.checkBar(tag, size, { pr }, { Words = size[5] ~= "short" })
				-- (fix round) the line alone (a new pet stronger than the team): its sign over the planks, the planks over the chips
				-- (fix round 1: at every size, for the centring and the words; the note sets the plate's width there)
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
				local line1, plate1 = H.part(1, "PowerLine"), H.part(1, "Plate")
				if T.check(line1 ~= nil and H.shown(line1) and H.shown(H.bar("PutTeam")), tag .. " line: a new pet stronger than the team shows the line and the plank") then
					T.check(H.inside(H.rect(line1), H.rect(plate1), 2), tag .. " line: ...the line inside the nameplate", H.show(H.rect(line1)) .. " in " .. H.show(H.rect(plate1)))
					centred(tag .. " line", line1, plate1)
					H.lineParts(tag .. " line", line1, plate1)
					H.checkBar(tag .. " line", size, { H.rect(plate1) }, { Words = size[5] ~= "short" })
				end
				-- x3
				local storm = function(r)
					return PC.RarityPool("Storm", r)
				end
				local lo, hi = storm("Common")[1] or storm("Uncommon")[1] or commons[1], storm("Legendary")[1]
				local x3pulls = function()
					return { H.pull("Storm", lo), H.pull("Storm", hi), H.pull("Storm", lo, { IsNew = false, Count = 2 }) }
				end
				-- the plain x3 of this size first (the strong team: no offer), to hold the offer's x3 against
				local plain = nil
				if size[5] == "short" then
					H.sync({ Team = strongTeam, Owned = owned(strongTeam, { [lo.Id] = 2, [hi.Id] = 1 }), Levels = strongLevels })
					H.reveal(ES, H.result("Storm", x3pulls()))
					plain = { Plates = {} }
					for j = 1, 3 do
						local pj = H.part(j, "Plate")
						plain.Plates[j] = pj and H.shown(pj) and H.rect(pj) or nil
					end
					for _, nm in ipairs({ "SpinAgain", "Done", "Skip", "FastHatch" }) do
						plain[nm] = H.shown(H.bar(nm)) and H.rect(H.bar(nm)) or nil
					end
					T.check(not H.shown(H.bar("PutTeam")) and plain.SpinAgain ~= nil, tag .. " x3: (precondition) the strong team's x3 has no offer")
				end
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [lo.Id] = 1, [hi.Id] = 1 }), Levels = weakLevels })
				H.reveal(ES, H.result("Storm", x3pulls()))
				put = H.bar("PutTeam")
				if T.check(put ~= nil and H.shown(put), tag .. " x3: the plank shows") then
					-- (every column's nameplate: the x3 bar's rows never cover a sign)
					local plates = {}
					for j = 1, 3 do
						local pj = H.part(j, "Plate")
						if pj and H.shown(pj) then
							plates[#plates + 1] = H.rect(pj)
						end
					end
					T.check(#plates == 3, tag .. " x3: (precondition) the three nameplates show", tostring(#plates))
					if plain then
						-- (fix round) 568x320: the plain x3's own two-row bar already covers its three nameplates (on the base too: a
						-- base defect, evidence\hc-hatch\base_reds.txt); the offer must not make it worse: it moves no sign and
						-- adds no row (Put best in team joins Spin again and Done in their row; the chips stay)
						H.checkBar(tag .. " x3", size, nil)
						local moved = {}
						for j = 1, 3 do
							local a, b = plain.Plates[j], plates[j]
							if not (a and b and abs(a.X - b.X) <= 0.5 and abs(a.Y - b.Y) <= 0.5 and abs(a.W - b.W) <= 0.5 and abs(a.H - b.H) <= 0.5) then
								moved[#moved + 1] = fmt("sign %d %s -> %s", j, H.show(a), H.show(b))
							end
						end
						local cy = function(r)
							return r.Y + r.H / 2
						end
						for _, nm in ipairs({ "PutTeam", "SpinAgain", "Done" }) do
							local r = H.rect(H.bar(nm))
							if plain.SpinAgain and abs(cy(r) - cy(plain.SpinAgain)) > 1 then
								moved[#moved + 1] = fmt("%s row %s (plain %s)", nm, H.show(r), H.show(plain.SpinAgain))
							end
						end
						for _, nm in ipairs({ "Skip", "FastHatch" }) do
							local a, b = plain[nm], H.rect(H.bar(nm))
							if not (a and abs(a.Y - b.Y) <= 0.5 and abs(a.H - b.H) <= 0.5) then
								moved[#moved + 1] = fmt("%s %s (plain %s)", nm, H.show(b), H.show(a))
							end
						end
						T.check(#moved == 0, tag .. " x3: the offer moves no sign and adds no bar row (the plain x3's bar covers its signs at this size: a base defect)", table.concat(moved, "; "))
					else
						H.checkBar(tag .. " x3", size, plates, { Words = true })
					end
				end
			end)
		end

		-- (fix round 1, the reviews' icon-form findings) the shortest phone keeps Spin again's coin and price alone with an
		-- offer: a spin it cannot pay greys the plank with no words to say why, so a tap on it says why (the reason as a hint)
		-- and buys nothing; the control: the plain view (no offer) still writes the reason on the plank
		H.at(568, 320, true, "hc_i1_put_in_team", function(ES, tag)
			local Config = KC().env()
			local mc = H.mod("MenuController")
			local hints = {}
			local realHint = mc and mc.Hint
			if not T.check(type(realHint) == "function", tag .. " poor: (precondition) MenuController.Hint exists") then
				return
			end
			mc.Hint = function(text, ...)
				hints[#hints + 1] = tostring(text)
				return realHint(text, ...)
			end
			local ok, err = pcall(function()
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
				LocalPlayer:SetAttribute(Config.Attr.Tokens, 10)
				KC().advance(0.2)
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
				local again = H.bar("SpinAgain")
				local lab = H.label(again)
				if T.check(again ~= nil and H.shown(H.bar("PutTeam")) and lab ~= nil and lab.Text == "" and again:GetAttribute("Disabled") == true,
					tag .. " poor: (setup) an offer at 568x320: Spin again its coin and price alone, greyed (10 Tokens)", fmt("words %q disabled %s", lab and lab.Text or "-", tostring(again and again:GetAttribute("Disabled")))) then
					local m0, h0 = #Mock.RemoteLog, #hints
					Mock.Click(again)
					KC().advance(0.2)
					local said = table.concat(hints, " | ", h0 + 1)
					T.check(#hints > h0 and said:find("Not enough Tokens", 1, true) ~= nil, tag .. " poor: a tap on the greyed coin-and-price plank says why ('Not enough Tokens')", said)
					T.check(#KC().serverCalls("BuyRoulette", m0) == 0, tag .. " poor: ...and buys nothing")
				end
				-- the control: no offer (a strong team), the plank's words say it
				H.sync({ Team = strongTeam, Owned = owned(strongTeam, { [epic.Id] = 1 }), Levels = strongLevels })
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
				lab = H.label(H.bar("SpinAgain"))
				T.check(not H.shown(H.bar("PutTeam")) and lab ~= nil and lab.Text == "Not enough Tokens", tag .. " poor: (control) without an offer the plank reads 'Not enough Tokens'", lab and lab.Text or "-")
			end)
			mc.Hint = realHint
			if not ok then
				T.fail(tag .. " poor: error", tostring(err))
			end
		end)
		-- (fix round 1, the review's "the icon-only Spin again loses its reason at 640x360") where the words form fits, a
		-- spin the player cannot pay writes its reason on the plank with an offer too, whole, the bar still clear
		for _, size in ipairs({ { 640, 360, true, "row" }, { 667, 375, true, "row" } }) do
			H.at(size[1], size[2], size[3], "hc_i1_put_in_team", function(ES, tag)
				local Config = KC().env()
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 1 }), Levels = weakLevels })
				LocalPlayer:SetAttribute(Config.Attr.Tokens, 10)
				KC().advance(0.2)
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
				local again = H.bar("SpinAgain")
				local lab = H.label(again)
				T.check(H.shown(H.bar("PutTeam")) and again ~= nil and again:GetAttribute("Disabled") == true, tag .. " poor: (precondition) an offer, Spin again greyed (10 Tokens)")
				T.check(lab ~= nil and lab.Text == "Not enough Tokens", tag .. " poor: with an offer the plank still says why ('Not enough Tokens')", lab and fmt("%q", lab.Text) or "no label")
				H.checkBar(tag .. " poor", size, nil, {})
			end)
		end

		-- (fix round, the pre-read: design 7e) the compare line's name ladder: the weakest team pet a Rainbow Frostling
		-- Penguin (the longest catalog name, its tier word on top); on a narrow sign the line takes its base name ("Stronger
		-- than Frostling Penguin!"), then its initials ("F. Penguin"), then "Stronger!": the gold words are always one of
		-- those forms, whole, and the longest form that fits the sign's row (the note's box: the rows' width)
		local LONG = "frostling_penguin"
		local longKey = LONG .. "@Rainbow"
		local hatchLeg = PC.RarityPool("Storm", "Legendary")[1]
		local mates = {}
		for _, d in ipairs(legends) do
			if d.Id ~= hatchLeg.Id and #mates < 2 then
				mates[#mates + 1] = d.Id
			end
		end
		local longTeam = { longKey, mates[1], mates[2] }
		local longLevels = { [longKey] = 1, [mates[1]] = 100, [mates[2]] = 100, [hatchLeg.Id] = 60 }
		local shownForms = {}
		for _, size in ipairs({ { 390, 844 }, { 360, 640 }, { 320, 568 }, { 640, 360 }, { 568, 320 } }) do
			H.at(size[1], size[2], true, "hc_i1_put_in_team", function(ES, tag)
				H.sync({ Team = longTeam, Owned = owned({ mates[1], mates[2] }, { [hatchLeg.Id] = 1 }), Tiers = { [LONG] = { Golden = 0, Rainbow = 1 } }, Levels = longLevels })
				local wi, wp = weakest(longTeam)
				if not T.check(#mates == 2 and wi == 1 and H.power(hatchLeg.Id) > wp, tag .. " ladder: (precondition) the Rainbow Frostling Penguin is the weakest and the hatched Legendary beats it",
					fmt("weakest slot %s (%d), the Legendary %d", tostring(wi), wp, H.power(hatchLeg.Id))) then
					return
				end
				-- (fix round 1, the review's red-base note) a named failure where BaseName is missing (the cut commit), not a Lua error
				if not T.check(type(PCtl.BaseName) == "function", tag .. " ladder: (precondition) PetsController.BaseName exists") then
					return
				end
				local full = Bits.displayName(longKey)
				local _, base = PCtl.BaseName(longKey)
				local words = {}
				for wd in tostring(base):gmatch("%S+") do
					words[#words + 1] = wd
				end
				local initials = {}
				for i = 1, #words - 1 do
					initials[i] = words[i]:sub(1, 1) .. "."
				end
				initials[#initials + 1] = words[#words]
				local forms = { "Stronger than " .. full .. "!", "Stronger than " .. base .. "!", "Stronger than " .. table.concat(initials, " ") .. "!", "Stronger!" }
				T.check(full ~= base and base == "Frostling Penguin", tag .. " ladder: (precondition) the display name carries its tier word, the base name does not", fmt("%q / %q", tostring(full), tostring(base)))
				H.reveal(ES, H.result("Storm", { H.pull("Storm", hatchLeg) }))
				local line, note = H.part(1, "PowerLine"), H.part(1, "Note")
				local than = line and line:FindFirstChild("Than")
				if not T.check(line ~= nil and H.shown(line) and than ~= nil and than.Text ~= "", tag .. " ladder: the line shows its gold words") then
					return
				end
				local at = nil
				for i, f in ipairs(forms) do
					if than.Text == f then
						at = i
					end
				end
				T.check(at ~= nil, tag .. " ladder: the gold words are one of the ladder's forms (never a cut word)", than.Text)
				local tr, lr, nw = H.rect(than), H.rect(line), H.rect(note).W
				-- ((Fable gate 2 round 1) the drawn width, H.drawnW: the engine's face; fix round 1 used the measure's)
				local w = H.drawnW(than, than.Text, than.TextSize)
				T.check(w <= tr.W + 1 and tr.R <= lr.R + 0.5 and H.inside(lr, H.rect(H.part(1, "Plate")), 2), tag .. " ladder: ...whole, inside the line and the nameplate", fmt("%.1f in %.1f", w, tr.W))
				if at then
					shownForms[at] = (shownForms[at] or 0) + 1
					-- the line's lead (the sword, the Power part, the space) as drawn, then each longer form at the same place
					-- (fix round 1: the gold words' drawn start; their label is right-aligned, its box's spare before the words)
					local lead = H.ink(than).X - lr.X
					local fits = {}
					for i = 1, at - 1 do
						local need = lead + H.drawnW(than, forms[i], than.TextSize) + 4
						if need <= nw - 1 then
							fits[#fits + 1] = fmt("%q needs %.0f of %.0f", forms[i], need, nw)
						end
					end
					T.check(#fits == 0, tag .. " ladder: ...the longest form that fits the row (" .. than.Text .. ")", table.concat(fits, "; "))
				end
			end)
		end
		T.check((shownForms[2] or 0) + (shownForms[3] or 0) >= 1 and (shownForms[1] or 0) >= 1, "hc_i1_put_in_team ladder: the sizes show the full name and at least one fallback (the base name or the initials)",
			fmt("full %d, base %d, initials %d, Stronger! %d", shownForms[1] or 0, shownForms[2] or 0, shownForms[3] or 0, shownForms[4] or 0))

		-- (Fable gate 2 round 1, the live-measure finding) the two line cases the seven-size loop above does not show: an empty
		-- slot (the Power part alone) and the long name (the Rainbow Frostling Penguin the weakest), each drawn in the engine's
		-- face with the game's measure: the parts apart (H.lineParts) and the line centred (1 px)
		for _, size in ipairs(sizes) do
			H.at(size[1], size[2], size[3], "hc_i1_put_in_team", function(ES, tag)
				local two = { weakTeam[1], weakTeam[2] }
				H.sync({ Team = two, Owned = owned(two, { [epic.Id] = 1 }), Levels = weakLevels })
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic) }))
				local line, plate = H.part(1, "PowerLine"), H.part(1, "Plate")
				local than = line and line:FindFirstChild("Than")
				if T.check(line ~= nil and H.shown(line) and plate ~= nil and not (than and H.shown(than) and than.Text ~= ""), tag .. " slot: (setup) an empty slot shows the Power part alone") then
					H.lineCentred(tag .. " slot", line, plate)
					H.lineParts(tag .. " slot", line, plate)
				end
				H.sync({ Team = longTeam, Owned = owned({ mates[1], mates[2] }, { [hatchLeg.Id] = 1 }), Tiers = { [LONG] = { Golden = 0, Rainbow = 1 } }, Levels = longLevels })
				H.reveal(ES, H.result("Storm", { H.pull("Storm", hatchLeg) }))
				line, plate = H.part(1, "PowerLine"), H.part(1, "Plate")
				than = line and line:FindFirstChild("Than")
				if T.check(line ~= nil and H.shown(line) and plate ~= nil and than ~= nil and than.Text ~= "", tag .. " long: (setup) the Frostling Penguin team shows the line with its gold words") then
					H.lineCentred(tag .. " long (" .. than.Text .. ")", line, plate)
					H.lineParts(tag .. " long (" .. than.Text .. ")", line, plate)
				end
			end)
		end
		-- a face that loads after the first layout: the line's labels' TextBounds read 0 at the reveal (the stage places them
		-- from its measure: the parts never collide, the line stays inside the plate), then they arrive (TextBounds fires) and
		-- the sign is placed again on the drawn widths (the parts and the centring as above)
		for _, size in ipairs({ { 1920, 1080, false }, { 640, 360, true } }) do
			H.at(size[1], size[2], size[3], "hc_i1_put_in_team", function(ES, tag)
				H.sync({ Team = weakTeam, Owned = owned(weakTeam, { [epic.Id] = 2 }), Levels = weakLevels })
				H.zeroBounds = { Power = true, Than = true }
				H.reveal(ES, H.result("Cloud", { H.pull("Cloud", epic, { IsNew = false, Count = 2 }) }))
				local line, plate = H.part(1, "PowerLine"), H.part(1, "Plate")
				local pw, than = line and line:FindFirstChild("Power"), line and line:FindFirstChild("Than")
				if not T.check(line ~= nil and H.shown(line) and pw ~= nil and than ~= nil and than.Text ~= "" and pw.TextBounds.X == 0, tag .. " loading: (setup) the line shows while its labels' TextBounds read 0") then
					H.zeroBounds = {}
					return
				end
				local swordR = -math.huge
				for _, c in ipairs(H.cells(line:FindFirstChild("Mark"))) do
					swordR = math.max(swordR, H.rect(c).R)
				end
				local p, t, ink, pr = H.ink(pw), H.ink(than), H.lineInk(line), H.rect(plate)
				T.check(p.X - swordR >= 4 - 0.01 and t.X - p.R >= 3 - 0.01 and ink.X - pr.X >= 4 - 0.01 and pr.R - ink.R >= 4 - 0.01,
					tag .. " loading: before the face's bounds: the sword, the Power words and the gold words apart, the line inside the plate",
					fmt("sword..words %.1f, dot..gold %.1f, plate margins %.1f / %.1f", p.X - swordR, t.X - p.R, ink.X - pr.X, pr.R - ink.R))
				H.zeroBounds = {}
				pw:GetPropertyChangedSignal("TextBounds"):Fire()
				than:GetPropertyChangedSignal("TextBounds"):Fire()
				KC().advance(STEP)
				H.lineCentred(tag .. " loading: the bounds arrive", line, plate)
				H.lineParts(tag .. " loading: the bounds arrive", line, plate)
			end)
		end

		-- (fix round 1, the review's ladder findings) the line's pick in a row narrower than any real screen gives it (a PC row
		-- is 1000 px or more, so the stage's own layouts never reach these steps): the row's maker (EggStage.Metrics.ROWS
		-- .PowerLine) run on the shown line with a chosen width. (1) PC: the "Power" word goes before the name does ("<n> ·
		-- Stronger than Rainbow Frostling Penguin!", not "Power <n> · Stronger than Frostling Penguin!"). (2) A name of three
		-- words or more takes the phone card's initials one word at a time ("S. Fang Hydra" before "S. F. Hydra")
		local PIc = H.req("shared/PixelIcon")
		-- the row a form needs: the sword, 6 px, the Power part's words, a space, the gold words, 4 px ((Fable gate 2 round 1)
		-- each part at its drawn width, the engine's TextBounds: H.nunitoW; fix round 1's rule measured the Power part in the
		-- Enum font and the gold words with the measure's spare)
		local function need(pre, t, size)
			local lead = PIc.Snap(size * 0.9) + 6
			local space = math.max(3, math.floor(size * 0.3))
			return lead + H.nunitoW(pre .. " " .. DOT, size) + (t and (space + H.nunitoW(t, size)) or 0) + 4
		end
		local function runRow(ES, lay, nw)
			local rows = ES.Metrics.ROWS
			local line, note = H.part(1, "PowerLine"), H.part(1, "Note")
			if not (rows and type(rows.PowerLine) == "function" and line and note) then
				return nil
			end
			local ok, err = pcall(rows.PowerLine, { Note = note }, line, lay, { H = 34 }, nw)
			if not ok then
				T.fail("hc_i1_put_in_team ladder: the row maker runs", tostring(err))
				return nil
			end
			return line:FindFirstChild("Power"), line:FindFirstChild("Than")
		end
		H.at(1920, 1080, false, "hc_i1_put_in_team", function(ES, tag)
			H.sync({ Team = longTeam, Owned = owned({ mates[1], mates[2] }, { [hatchLeg.Id] = 1 }), Tiers = { [LONG] = { Golden = 0, Rainbow = 1 } }, Levels = longLevels })
			H.reveal(ES, H.result("Storm", { H.pull("Storm", hatchLeg) }))
			local note = H.part(1, "Note")
			if not T.check(type(PCtl.BaseName) == "function", tag .. " PC ladder: (precondition) PetsController.BaseName exists") then
				return
			end
			local full = Bits.displayName(longKey)
			local _, base = PCtl.BaseName(longKey)
			if not T.check(note ~= nil and H.shown(H.part(1, "PowerLine")) and full ~= base, tag .. " PC ladder: (setup) the line shows, the weakest's name carries its tier word") then
				return
			end
			local size = note.TextSize
			local num = Theme.Short(H.power(hatchLeg.Id))
			local pf = need("Power " .. num, "Stronger than " .. full .. "!", size)
			local pb = need("Power " .. num, "Stronger than " .. base .. "!", size)
			local nf = need(num, "Stronger than " .. full .. "!", size)
			local nw = math.ceil(math.max(nf, pb)) + 1
			if T.check(pb <= nw and nf <= nw and nw < pf - 1, tag .. " PC ladder: (precondition) a row where '<n> · <full name>' and 'Power <n> · <base name>' fit and 'Power <n> · <full name>' does not",
				fmt("row %d: power+full %.0f, power+base %.0f, number+full %.0f", nw, pf, pb, nf)) then
				local pw, than = runRow(ES, { PC = true, F = 1 }, nw)
				T.check(pw ~= nil and than ~= nil and pw.Text == num .. " " .. DOT and than.Text == "Stronger than " .. full .. "!", tag .. " PC ladder: the 'Power' word goes before the name is shortened",
					fmt("%q + %q", pw and pw.Text or "-", than and than.Text or "-"))
			end
		end)
		H.at(844, 390, true, "hc_i1_put_in_team", function(ES, tag)
			local hyb = "hyb:hcname1"
			local three = "Storm Fang Hydra"
			local team3 = { hyb, mates[1], mates[2] }
			local lv = { [hyb] = 1, [mates[1]] = 100, [mates[2]] = 100, [hatchLeg.Id] = 60 }
			H.sync({ Team = team3, Owned = owned({ mates[1], mates[2] }, { [hatchLeg.Id] = 1 }), Levels = lv, Hybrids = { hcname1 = { Body = "hydralotl", Style = "stormfang", Name = three } } })
			local wi, wp = weakest(team3)
			if not T.check(wi == 1 and H.power(hatchLeg.Id) > wp and Bits.displayName(hyb) == three, tag .. " initials: (precondition) the hybrid '" .. three .. "' is the weakest and the Legendary beats it",
				fmt("weakest slot %s (%d), the Legendary %d, its name %q", tostring(wi), wp, H.power(hatchLeg.Id), tostring(Bits.displayName(hyb)))) then
				return
			end
			H.reveal(ES, H.result("Storm", { H.pull("Storm", hatchLeg) }))
			local note = H.part(1, "Note")
			if not T.check(note ~= nil and H.shown(H.part(1, "PowerLine")), tag .. " initials: (setup) the line shows") then
				return
			end
			local size = note.TextSize
			local num = Theme.Short(H.power(hatchLeg.Id))
			local one = need(num, "Stronger than S. Fang Hydra!", size)
			local whole = need(num, "Stronger than " .. three .. "!", size)
			local nw = math.ceil(one) + 1
			if T.check(nw < whole - 1, tag .. " initials: (precondition) a row where 'S. Fang Hydra' fits and the whole name does not", fmt("row %d: whole %.0f, one initial %.0f", nw, whole, one)) then
				local _, than = runRow(ES, { PC = false }, nw)
				T.eq(than and than.Text or "-", "Stronger than S. Fang Hydra!", tag .. " initials: a three-word name drops one word to its initial first (the phone card's rule)")
			end
		end)

		-- BaseName: the phone Pets card's name for every catalog pet, its Golden and Rainbow copies and three hybrids
		H.at(844, 390, true, "hc_i1_put_in_team", function(_, tag)
			if type(PCtl.BaseName) ~= "function" then
				T.fail(tag .. ": BaseName gives the phone card's name", "no PetsController.BaseName")
				return
			end
			H.sync({ All = true, Team = { epic.Id } })
			PCtl.Open({})
			KC().advance(0.6)
			local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui"):FindFirstChild("NimbusPets")
			local grid = gui and gui:FindFirstChild("Grid", true)
			local t = T.tally(tag .. ": BaseName(key) gives the name the phone Pets card shows (every catalog pet, its Golden and Rainbow copies, three hybrids)", 5)
			local tn = T.tally(tag .. ": ...and BaseName's first value is the pet's display name", 3)
			local n = 0
			for _, card in ipairs(grid and grid:GetChildren() or {}) do
				if card.Name:sub(1, 5) == "Card_" then
					local key = card.Name:sub(6)
					local label = card:FindFirstChild("Name")
					local full, base = PCtl.BaseName(key)
					n = n + 1
					t:case(label ~= nil and label.Text == base, fmt("%s: card %q, BaseName %q", key, label and label.Text or "-", tostring(base)))
					tn:case(full == Bits.displayName(key), fmt("%s: %q", key, tostring(full)))
				end
			end
			t:report()
			tn:report()
			T.check(n >= 108, tag .. ": ...over every card (catalog x3 + the hybrids)", tostring(n))
		end)
	end)

	-- the bar at one size: the three planks and the two chips apart, >= 44 px, words whole (Spin again: its words, or its coin
	-- and price alone), above the sign; portrait: Put in team on its own row above Spin again / Done; a landscape phone: one row
	-- (fix round) opts.NoTeam: a reveal without an offer (Spin again, Done and the two chips); every size: the drawn blocks
	-- (their kit edges included) >= 2 px apart, the kit's hatch_fits_phone rule (touching tap boxes put two edges on one line)
	function H.checkBar(tag, size, plates, opts)
		opts = opts or {}
		local names = opts.NoTeam and { "SpinAgain", "Done", "Skip", "FastHatch" } or { "PutTeam", "SpinAgain", "Done", "Skip", "FastHatch" }
		local boxes, missing = {}, {}
		for _, nm in ipairs(names) do
			local b = H.bar(nm)
			if b and H.shown(b) then
				boxes[nm] = H.rect(b)
			else
				missing[#missing + 1] = nm
			end
		end
		T.check(#missing == 0, tag .. ": the three planks and the two chips show", table.concat(missing, ", "))
		local bad, short = {}, {}
		for i = 1, #names do
			local a = boxes[names[i]]
			if a then
				if a.H < 44 - 0.01 then
					short[#short + 1] = fmt("%s %.1f", names[i], a.H)
				end
				for k = i + 1, #names do
					local b = boxes[names[k]]
					if b and H.overlap(a, b) then
						bad[#bad + 1] = names[i] .. " on " .. names[k]
					end
				end
				if a.X < -0.5 or a.R > size[1] + 0.5 or a.B > size[2] + 0.5 then
					bad[#bad + 1] = names[i] .. " off screen " .. H.show(a)
				end
			end
		end
		T.check(#bad == 0, tag .. ": ...none on another, all on screen", table.concat(bad, ", "))
		T.check(#short == 0, tag .. ": ...each >= 44 px tall", table.concat(short, ", "))
		local near = {}
		for i = 1, #names do
			for k = i + 1, #names do
				local a, b = H.bar(names[i]), H.bar(names[k])
				if boxes[names[i]] and boxes[names[k]] then
					local gap = H.apart(H.blockBox(a), H.blockBox(b))
					if gap < 2 - 0.01 then
						near[#near + 1] = fmt("%s / %s %.1f px", names[i], names[k], gap)
					end
				end
			end
		end
		T.check(#near == 0, tag .. ": ...their drawn blocks (kit edges included) >= 2 px apart", table.concat(near, ", "))
		local cut = {}
		for _, nm in ipairs(opts.NoTeam and { "SpinAgain", "Done" } or { "PutTeam", "SpinAgain", "Done" }) do
			local btn = H.bar(nm)
			local lab = H.label(btn)
			if lab and lab.Text ~= "" then
				local w = H.textW(lab, lab.Text, lab.TextSize)
				local lr = H.rect(lab)
				if w > lr.W + 1 or lr.R > H.rect(btn).R + 0.5 then
					cut[#cut + 1] = fmt("%s %q %.1f in %.1f", nm, lab.Text, w, lr.W)
				end
			elseif nm == "SpinAgain" then
				local price = btn and btn:FindFirstChild("Price", true)
				if opts.Words then
					-- (fix round 1) where a words form fits, Spin again keeps its words
					cut[#cut + 1] = fmt("SpinAgain: its words gone (the coin and price %q alone)", price and price.Text or "-")
				elseif not (price and price.Text ~= "" and H.shown(price)) then
					cut[#cut + 1] = "SpinAgain: no words and no price"
				end
			end
		end
		T.check(#cut == 0, tag .. (opts.Words and ": ...every plank's words whole, Spin again's too" or ": ...every plank's words whole (Spin again may be its coin and price alone)"), table.concat(cut, "; "))
		if opts.Words then
			local lab = H.label(H.bar("SpinAgain"))
			T.check(lab ~= nil and (lab.Text == "Spin again" or lab.Text == "Spin again x3"), tag .. ": ...Spin again reads its words", lab and fmt("%q", lab.Text) or "no label")
		end
		local put, again, done = boxes.PutTeam, boxes.SpinAgain, boxes.Done
		if put and again and done then
			if size[4] == "portrait" then
				T.check(put.B <= math.min(again.Y, done.Y) + 0.5, tag .. ": ...portrait: Put in team on its own row above Spin again / Done", H.show(put) .. " / " .. H.show(again))
			elseif size[4] == "row" then
				local cy = function(r)
					return r.Y + r.H / 2
				end
				T.check(abs(cy(put) - cy(again)) <= 1 and abs(cy(put) - cy(done)) <= 1, tag .. ": ...a landscape phone: the three planks in one row", H.show(put) .. " " .. H.show(again) .. " " .. H.show(done))
			end
		end
		if plates then
			local onSign = {}
			for _, nm in ipairs(names) do
				for j, pr in ipairs(plates) do
					if boxes[nm] and H.overlap(boxes[nm], pr) then
						onSign[#onSign + 1] = fmt("%s on sign %d (%s / %s)", nm, j, H.show(boxes[nm]), H.show(pr))
					end
				end
			end
			T.check(#onSign == 0, tag .. ": ...no plank or chip on the sign" .. (#plates > 1 and "s" or ""), table.concat(onSign, ", "))
		end
	end

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
