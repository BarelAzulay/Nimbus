-- smoke_hc_pets.lua: the held-calls lane `hc-pets` (C61, C37, I10; wave 1a, .superpowers/held-calls/PLAN.md section 3,
-- with the design review's finding 13 and the builder read's finding 22). Both worlds (ARGS.context picks the half); the
-- three scenarios run in the phone world (`mobile` on this lane's hc(...) line in tools/smoke.py), each at its own sizes:
--   hc_i10_card_names     (I10) every Pets card in the Phone layout shows the pet's name under its picture: at 844x390,
--                         640x360, 390x844 and 360x640 every Card_* of a collection with EVERY catalog pet, a Golden and a
--                         Rainbow copy of each and three hybrids with the longest blended name ("Hydrafang", a Golden and a
--                         Rainbow one) has a visible Name reading the whole name (a Golden / Rainbow copy of a catalog pet
--                         its pet's name: the card's G / R tier chip shows the finish), at >= 14 px on screen, wrapped at
--                         spaces into at most two lines (each word whole on its line, measured with the face's real
--                         widths), inside the card, under the picture and clear of Level and Power; the cards are 160 px
--                         tall. Fails on 3c001a7c (the phone card hides its name).
--   hc_c61_three_columns  (C61) portrait, at 360x640, 375x667 and 390x844 (phones) and 480x854 and 768x1024 (wider portrait
--                         windows, review round 1): the first grid row holds three cards or more, and at least as many as
--                         the old 104 px grid fit (4 at 480x854, 6 at 768x1024); one width, <= 104 px, the widest the
--                         room from slot 1's left edge to the scroll bar gives that many cards; every two neighbours 6 px
--                         apart (the kit's shared divider: their 5 px wood edges overlap into one line, no double edge and
--                         no hole); the first card on slot 1's left edge, the second and third within 6 px of theirs at
--                         360x640 and 375x667; the last card's wood edge (its SignEdge, outside the face) ends 1 px or more
--                         before the scroll bar; the fighter's two drawn stars (the LeadIcon, not the label's box) centred
--                         between its element chip and team-number chip (clearances within 1 px) and at most 2 px into
--                         either. Fails on 3c001a7c (two cards and an empty column at 360x640) and on a0173338 (a divider of
--                         two wood edges, the third card's edge on the bar, three cards on a wide portrait, the stars 2 px
--                         clear of the element chip and 2 px under the number).
--   hc_c37_back_left      (C37) pick mode at 844x390, 640x360, 390x844, 360x640 and 1024x768 (touch), 1280x720, 960x640 and
--                         948x640 (mouse): the cancel is a stone "Back" chip (its SignLook "Stone", not "Danger") with the
--                         left-arrow lead icon at the LEFT of the banner (its right edge left of the banner's left edge),
--                         >= 200 px from the window's close X on a phone (360x640's 336 px window: half its width), >= 44
--                         px tall on touch, 16 px text on a phone and 20 on PC; on PC right after the sort chip where the
--                         banner has the room (1280x720, the approved form), else in the sort's place with the sort put
--                         away while picking (960x640, 948x640: review round 1); "Back" and the banner's line whole (>= 14
--                         px on screen, 4 px spare); a tap ends pick mode, leaves the window open and brings the sort back;
--                         on a landscape phone a second tap right after it on the team chip Back covered sends no
--                         TeamSelect, one 0.5 s later does. Fails on 3c001a7c (a red X 4 px from the close X) and on
--                         a0173338 (the banner's line over its sign at 960x640 and 948x640; the quick second tap changed
--                         the active team).
-- Deterministic: mock clock only. The viewport, the touch flags and the profile are restored at the end.
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

local function serverScenarios()
	local S = {}
	return S
end

local function clientScenarios()
	local S = {}
	local H = {}
	local Players = game:GetService("Players")
	local LocalPlayer = Players.LocalPlayer

	-- the team: an evolved Legendary fighter (its card shows the stars beside the element and team-number chips), two helpers
	local TEAM = { "candy_unicorn", "aurora_fox", "biscuit_bear" }
	-- three hybrids with the longest blended name of the catalog (PetKeys.BlendName("Hydralotl", "Stormfang") = "Hydrafang"),
	-- one Normal, one Golden, one Rainbow ("Golden Hydrafang", "Rainbow Hydrafang": two words on a phone card's two lines)
	local HYBRIDS = {
		hcpets1 = { Body = "hydralotl", Style = "stormfang", Tier = "Normal", Seed = 7 },
		hcpets2 = { Body = "hydralotl", Style = "stormfang", Tier = "Golden", Seed = 11 },
		hcpets3 = { Body = "hydralotl", Style = "stormfang", Tier = "Rainbow", Seed = 13 },
	}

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
	function H.pg()
		return LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	function H.win()
		local gui = H.pg():FindFirstChild("NimbusPets")
		return gui and gui:FindFirstChild("PetsWindow", true)
	end
	function H.find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end
	function H.shown(obj)
		return obj ~= nil and KC().isShown(obj)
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
	function H.inside(a, b)
		return a.X >= b.X - 0.5 and a.Y >= b.Y - 0.5 and a.R <= b.R + 0.5 and a.B <= b.B + 0.5
	end
	-- the on-screen scale of a label (its UIScales: the PC layout's Fit; 1 in the Phone layout)
	function H.scaleOf(o)
		local s = o.Size.Y.Offset
		return (s and s > 0) and (o.AbsoluteSize.Y / s) or 1
	end
	function H.cards()
		local out = {}
		local grid = H.find(H.win(), "Grid")
		for _, c in ipairs(grid and grid:GetChildren() or {}) do
			if c.Name:sub(1, 5) == "Card_" then
				out[#out + 1] = c
			end
		end
		table.sort(out, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		return out
	end

	-- the profile: every catalog pet, a Golden and a Rainbow copy of each, the three hybrids, the team in slots 1..3
	function H.snapshot()
		local PetCatalog = H.req("shared/PetCatalog")
		local pets, tiers, levels, discovered = {}, {}, {}, {}
		for _, def in ipairs(PetCatalog.Pets or {}) do
			pets[def.Id] = 1
			tiers[def.Id] = { Golden = 1, Rainbow = 1 }
			levels[def.Id] = { Level = 5, Xp = 0 }
			levels[def.Id .. "@Golden"] = { Level = 5, Xp = 0 }
			levels[def.Id .. "@Rainbow"] = { Level = 5, Xp = 0 }
			discovered[def.Id] = true
		end
		local hybrids = {}
		for uid, rec in pairs(HYBRIDS) do
			hybrids[uid] = { Body = rec.Body, Style = rec.Style, Tier = rec.Tier, Seed = rec.Seed }
			levels["hyb:" .. uid .. (rec.Tier ~= "Normal" and ("@" .. rec.Tier) or "")] = { Level = 9, Xp = 0 }
		end
		levels[TEAM[1]] = { Level = 100, Xp = 0 }
		levels[TEAM[2]] = { Level = 57, Xp = 9000 }
		levels[TEAM[3]] = { Level = 20, Xp = 10 }
		return {
			Tokens = 900, Pets = pets, Equipped = { TEAM[1], TEAM[2], TEAM[3] }, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Discovered = discovered, IndexClaimed = {},
			Tutorial = { Step = 1000, Done = true, Gifted = true },
			Cash = 1000, Gems = 0,
			Home = { Level = 5, Prestige = 0, Stations = { Garden = 1 }, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = tiers, Hybrids = hybrids,
			PetLevels = levels,
			Teams = { Presets = { { TEAM[1], TEAM[2], TEAM[3] }, {}, {} }, Active = 1, Slots = 3, Busy = {} },
			Battle = { Trophies = 120, TrialBest = 0, TrialCleared = {}, Raids = 0, RaidBestDamage = 0, PvPWins = 0, PvPLosses = 0, EventPets = {} },
			PetGrowth = { [TEAM[1]] = { Evo = 2 }, [TEAM[2]] = { Evo = 1 } },
			Ring = { Best = 0, Runs = 0 },
		}
	end
	function H.closeAll()
		for _, name in ipairs({ "CareController", "PetsController", "MenuController", "ArenaController", "DungeonController" }) do
			local m = H.mod(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		KC().advance(0.4)
	end
	-- Theme.Measure on the real advance widths (the mock's flat 0.5 em measure is narrower than the faces), so the window's
	-- own fit decisions run on the widths this file checks with; returns the restore
	function H.measureReal()
		local Theme = H.req("shared/Theme")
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
	-- a label's text width in screen px at `size` screen px: the real advance widths of its face, widened by its role's
	-- spare (Body / Label / Toast draw Nunito ExtraBold, about 6 % wider than the Builder Sans widths)
	function H.textW(label, text, size)
		local Theme = H.req("shared/Theme")
		local role = label:GetAttribute("FontRole")
		local spare = (role and Theme.MeasureSpare[role]) or 1
		local w = SmokeCommon.RealWidth(text, size, Theme.FontOf(label), true) or (#text * size * 0.6)
		return w * spare
	end
	-- greedy wrap at spaces as Roblox wraps: the lines `text` takes in `width` px, and the first word wider than a line
	function H.wrap(label, text, size, width)
		local lines, cur = 0, nil
		for word in tostring(text):gmatch("%S+") do
			if H.textW(label, word, size) > width + 0.01 then
				return math.huge, word
			end
			if cur and H.textW(label, cur .. " " .. word, size) <= width + 0.01 then
				cur = cur .. " " .. word
			else
				if cur then
					lines = lines + 1
				end
				cur = word
			end
		end
		if cur then
			lines = lines + 1
		end
		return lines, nil
	end
	-- the size, the touch flags and the profile for one case; the window closed before and after
	function H.at(w, h, touch, label, fn)
		local kc = KC()
		local PC = H.mod("PetsController")
		if not T.check(type(PC) == "table" and type(PC.Open) == "function", label .. ": client/Controllers/PetsController loads") then
			return
		end
		local UIS = game:GetService("UserInputService")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		kc.advance(0.6)
		H.closeAll()
		kc.toClient("ProfileSync", H.snapshot())
		kc.advance(0.3)
		local restore = H.measureReal()
		local ok, err = pcall(fn, PC, fmt("%s %dx%d", label, w, h))
		restore()
		if not ok then
			T.fail(label .. fmt(" %dx%d: error", w, h), tostring(err))
		end
		H.closeAll()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		kc.advance(0.6)
		kc.flushErrors(label)
	end

	-- I10: the name row of every phone card
	S.hc_i10_card_names = guarded("hc_i10_card_names", function()
		local State = H.req("client/State")
		local Bits = H.req("client/UI/PetBits")
		for _, size in ipairs({ { 844, 390 }, { 640, 360 }, { 390, 844 }, { 360, 640 } }) do
			H.at(size[1], size[2], true, "hc_i10_card_names", function(PC, tag)
				PC.Open({})
				KC().advance(0.6)
				local win = H.win()
				if not T.check(H.shown(win) and PC.Layout() == "Phone", tag .. ": the Pets window opens in the Phone layout", tostring(PC.Layout())) then
					return
				end
				local cards = H.cards()
				T.check(#cards >= 108, tag .. ": a card for every catalog pet, its Golden and Rainbow copies and the three hybrids", tostring(#cards))
				local tName = T.tally(tag .. ": every card shows a visible Name reading the pet's whole name (a Golden / Rainbow catalog copy its pet's name, its G / R chip shown)", 4)
				local tSize = T.tally(tag .. ": ...at >= 14 px on screen", 3)
				local tWrap = T.tally(tag .. ": ...wrapped at spaces into at most two lines, every word whole on its line, the lines inside the name's box", 4)
				local tBox = T.tally(tag .. ": ...the name inside the card, under the picture, clear of Level and Power", 4)
				local tTall = T.tally(tag .. ": ...the cards are 160 px tall", 2)
				for _, card in ipairs(cards) do
					local key = card.Name:sub(6)
					local def = State.DefOf(key)
					local name = card:FindFirstChild("Name")
					local tier = Bits.tierOf(key, def)
					local hybrid = Bits.isHybrid(key, def)
					local want = Bits.displayName(key, def)
					local chipOk = true
					if def and not hybrid and (tier == "Golden" or tier == "Rainbow") then
						want = (def.CatalogDef and def.CatalogDef.Name) or want
						local chip = card:FindFirstChild("Tier")
						local mark = chip and chip:FindFirstChild("Mark")
						chipOk = chip ~= nil and H.shown(chip) and mark ~= nil and mark.Text == tier:sub(1, 1)
					end
					local shown = name ~= nil and H.shown(name) and name.Text ~= ""
					tName:case(shown and name.Text == want and chipOk, fmt("%s: %q (want %q, tier chip %s)", key, name and name.Text or "-", want, tostring(chipOk)))
					if shown then
						local k = H.scaleOf(name)
						local px = name.TextSize * k
						tSize:case(px >= 14 - 0.01, fmt("%s: %.1f px", key, px))
						local r = H.rect(name)
						local lines, wide = H.wrap(name, name.Text, px, r.W)
						local lineH = px * (name.LineHeight or 1)
						tWrap:case(name.TextWrapped and lines <= 2 and lines * lineH <= r.H + 0.5,
							fmt("%s: %q %s in %.0fx%.0f px", key, name.Text, wide and ("'" .. wide .. "' wider than a line") or (tostring(lines) .. " line(s)"), r.W, r.H))
						local c, pic = H.rect(card), card:FindFirstChild("Picture")
						local level, power = card:FindFirstChild("Level"), card:FindFirstChild("Power")
						local bad = {}
						if not H.inside(r, c) then
							bad[#bad + 1] = "outside the card " .. H.show(c)
						end
						if pic and r.Y < H.rect(pic).B - 0.5 then
							bad[#bad + 1] = "over the picture " .. H.show(H.rect(pic))
						end
						for _, part in ipairs({ level, power }) do
							if part and H.shown(part) and H.overlap(r, H.rect(part)) then
								bad[#bad + 1] = "on " .. part.Name .. " " .. H.show(H.rect(part))
							end
						end
						tBox:case(#bad == 0, key .. " " .. H.show(r) .. ": " .. table.concat(bad, ", "))
					end
					tTall:case(math.abs(card.AbsoluteSize.Y - 160) <= 1, fmt("%s: %.1f px", key, card.AbsoluteSize.Y))
				end
				tName:report()
				tSize:report()
				tWrap:report()
				tBox:report()
				tTall:report()
			end)
		end
		KC().flushErrors("hc_i10_card_names")
	end)

	-- C61: three columns (or more) from slot 1 to the scroll bar in portrait, on the kit's shared divider
	S.hc_c61_three_columns = guarded("hc_c61_three_columns", function()
		local GAP, CAP = 6, 104 -- the kit's divider between two cards (K.PHONE_CARD[3]) and the widest card
		-- the sizes; `slots`: the second and third columns' greatest distance from their team slots (nil: not pinned)
		for _, size in ipairs({ { 360, 640, 6 }, { 375, 667, 6 }, { 390, 844 }, { 480, 854 }, { 768, 1024 } }) do
			H.at(size[1], size[2], true, "hc_c61_three_columns", function(PC, tag)
				PC.Open({})
				KC().advance(0.6)
				local win = H.win()
				if not T.check(H.shown(win) and PC.Layout() == "Phone", tag .. ": the Pets window opens in the Phone layout (portrait)", tostring(PC.Layout())) then
					return
				end
				local grid = H.find(win, "Grid")
				local cards = H.cards()
				if not T.check(grid ~= nil and #cards >= 8, tag .. ": the grid holds the cards", tostring(#cards)) then
					return
				end
				local y0 = H.rect(cards[1]).Y
				local row, rowCards = {}, {}
				for _, c in ipairs(cards) do
					if math.abs(H.rect(c).Y - y0) <= 0.5 then
						row[#row + 1] = H.rect(c)
						rowCards[#rowCards + 1] = c
					end
				end
				local shown = {}
				for i, r in ipairs(row) do
					shown[i] = H.show(r)
				end
				local n = #row
				local g = H.rect(grid)
				local barL = g.R - grid.ScrollBarThickness * H.scaleOf(grid)
				-- the old grid's count: 104 px cells on 6 px gaps in the grid less its 2 px padding each side
				local old = math.floor((g.W - 4 + GAP) / (CAP + GAP) + 1e-6)
				T.check(n >= 3 and n >= old, fmt("%s: the first grid row holds three cards or more, and at least the %d the old 104 px grid fit", tag, old),
					fmt("%d: %s", n, table.concat(shown, " ")))
				if n < 2 then
					return
				end
				local sameW, gaps, worst = true, {}, 0
				for i = 2, n do
					sameW = sameW and math.abs(row[i].W - row[1].W) <= 0.5
					gaps[#gaps + 1] = fmt("%.1f", row[i].X - row[i - 1].R)
					worst = math.max(worst, math.abs(row[i].X - row[i - 1].R - GAP))
				end
				T.check(worst <= 0.5, tag .. ": ...every two neighbours 6 px apart (the kit's shared divider: no double wood edge, no hole)", table.concat(gaps, ", ") .. " px")
				-- the last card's wood edge (outside its face) and 1 px before the bar: the room n cards share
				local edge = rowCards[n]:FindFirstChild("SignEdge")
				local edgePx = (edge and edge:IsA("UIStroke")) and edge.Thickness * H.scaleOf(grid) or 0
				local want = math.min(CAP, math.floor((barL - 1 - edgePx - row[1].X - (n - 1) * GAP) / n + 1e-6))
				T.check(sameW and row[1].W <= CAP + 0.5 and math.abs(row[1].W - want) <= 1,
					tag .. ": ...one width, <= 104 px, the widest the room from slot 1 to the scroll bar gives them",
					fmt("%.1f px (want %d: the row from %.1f, the bar at %.1f, the edge %.1f px)", row[1].W, want, row[1].X, barL, edgePx))
				T.check(edge ~= nil and edgePx > 0 and row[n].R + edgePx <= barL - 1 + 0.5 and row[n].R <= g.R + 0.5,
					tag .. ": ...the last card's wood edge ends 1 px or more before the scroll bar",
					fmt("face ends %.1f + edge %.1f, bar from %.1f", row[n].R, edgePx, barL))
				local slots = {}
				for i = 1, 3 do
					local s = H.find(win, "Slot" .. i)
					slots[i] = s and H.rect(s)
				end
				if T.check(slots[1] ~= nil and slots[2] ~= nil and slots[3] ~= nil and n >= 3, tag .. ": the three team slots and three columns") then
					local off = {}
					for i = 1, 3 do
						off[i] = row[i].X - slots[i].X
					end
					T.check(math.abs(off[1]) <= 0.5, tag .. ": ...the first card on slot 1's left edge", fmt("%.1f px off", off[1]))
					if size[3] then
						T.check(math.abs(off[2]) <= size[3] and math.abs(off[3]) <= size[3], fmt("%s: ...the second and third within %d px of their slots", tag, size[3]),
							fmt("%.1f, %.1f px off", off[2], off[3]))
					end
				end
				-- (the pick's own risk: a narrower card puts the stars against the chips) the fighter's card, evolved twice: its
				-- two DRAWN stars (the LeadIcon box, wider than the Stars label), centred between the element chip's box and the
				-- team number's (their clearances within 1 px of each other) and at most 2 px into either (review round 1: the
				-- label's box was checked, and the stars sat 1 px clear of the 22 px element chip and 3 px under the number)
				local fighter = H.find(win, "Card_" .. TEAM[1])
				local stars, number, element = fighter and fighter:FindFirstChild("Stars"), fighter and fighter:FindFirstChild("Number"), fighter and fighter:FindFirstChild("Element")
				local drawn = stars and stars:FindFirstChild("LeadIcon")
				if T.check(drawn ~= nil and H.shown(stars) and number ~= nil and H.shown(number) and element ~= nil and H.shown(element),
					tag .. ": the fighter's card shows its two stars, its element chip and its team number") then
					local d, e, k = H.rect(drawn), H.rect(element), H.rect(number)
					local clearE, clearN = d.X - e.R, k.X - d.R -- px between the drawn stars and each chip's box (< 0: into it)
					T.check(math.abs(clearE - clearN) <= 1 + 0.01 and math.min(clearE, clearN) >= -2 - 0.01,
						tag .. ": ...the drawn stars centred between the element chip and the team number, at most 2 px into either",
						fmt("stars %s, element %s (%.1f px clear), number %s (%.1f px clear)", H.show(d), H.show(e), clearE, H.show(k), clearN))
				end
			end)
		end
		KC().flushErrors("hc_c61_three_columns")
	end)

	-- C37: the Back chip on the left in pick mode, the close X alone in its corner
	S.hc_c37_back_left = guarded("hc_c37_back_left", function()
		-- { w, h, touch, PC form: "after" = Back right after the shown sort chip (the approved form), "sort" = in its place }
		local sizes = { { 844, 390, true }, { 640, 360, true }, { 390, 844, true }, { 360, 640, true }, { 1024, 768, true },
			{ 1280, 720, false, "after" }, { 960, 640, false, "sort" }, { 948, 640, false, "sort" } }
		for _, size in ipairs(sizes) do
			H.at(size[1], size[2], size[3], "hc_c37_back_left", function(PC, tag)
				PC.Open({ Pick = 2 })
				KC().advance(0.6)
				local win = H.win()
				local phone = PC.Layout() == "Phone"
				if not T.check(H.shown(win), tag .. ": the Pets window opens in pick mode") then
					return
				end
				local cancel, banner, close = H.find(win, "PickCancel"), H.find(win, "PickBanner"), win:FindFirstChild("Close", true)
				if not T.check(cancel ~= nil and H.shown(cancel) and banner ~= nil and H.shown(banner) and close ~= nil and H.shown(close),
					tag .. ": pick mode shows the banner, the cancel chip and the close X") then
					return
				end
				T.check(banner.Text == "Pick a helper for slot 2", tag .. ": the banner asks for slot 2", banner.Text)
				local icon = nil
				for _, d in ipairs(cancel:GetDescendants()) do
					icon = icon or (d:GetAttribute("PixelIcon") == "left" and d or nil)
				end
				-- (review round 1) the look CloudUI.SignBlock stamps (a Gray chip "Stone", a Red one "Danger"); CloudUI.Button never
				-- sets "Style", so the old read could not fail
				T.check(cancel.Text == "Back" and cancel:GetAttribute("SignLook") == "Stone" and icon ~= nil,
					tag .. ": the cancel is a stone Back chip with the left arrow (not a red X)", fmt("%q look %s, arrow %s", cancel.Text, tostring(cancel:GetAttribute("SignLook")), tostring(icon ~= nil)))
				local cr, br, xr = H.rect(cancel), H.rect(banner), H.rect(close)
				T.check(cr.R <= br.X + 0.5, tag .. ": ...at the banner's left (its right edge left of the banner)", H.show(cr) .. " vs banner " .. H.show(br))
				if phone then
					-- the plan's phone sizes: 200 px or more; 360x640 (added here: a 336 px window, Back on the second row under
					-- the X's row) half the window's width or more
					local ww = H.rect(win).W
					local need = ww >= 360 and 200 or math.floor(ww / 2)
					T.check(xr.X - cr.R >= need, fmt("%s: ...%d px or more from the close X", tag, need), fmt("%.1f px (Back ends %.1f, X starts %.1f)", xr.X - cr.R, cr.R, xr.X))
				end
				if size[3] then
					T.check(cr.H >= 44 - 0.01 and cr.W >= 44 - 0.01, tag .. ": ...a 44 px touch target or more", H.show(cr))
				end
				local k = H.scaleOf(cancel)
				T.check(cancel.TextSize == (phone and 16 or 20), tag .. ": ...its word at " .. (phone and "16 px (a phone)" or "20 px (PC)"), tostring(cancel.TextSize))
				-- the word and its arrow inside the chip: the word centred in the box right of the padding the arrow takes
				local pad = cancel:FindFirstChildOfClass("UIPadding")
				local padL = pad and pad.PaddingLeft.Offset * k or 0
				local padR = pad and pad.PaddingRight.Offset * k or 0
				local tw = H.textW(cancel, cancel.Text, cancel.TextSize * k)
				T.check(tw + padL + padR + 4 <= cr.W + 0.5 and icon ~= nil and H.rect(icon).X >= cr.X - 0.5,
					tag .. ": ...'Back' and its arrow whole inside the chip", fmt("word %.1f + pads %.1f / %.1f in %.1f", tw, padL, padR, cr.W))
				local bk = H.scaleOf(banner)
				local bw = H.textW(banner, banner.Text, banner.TextSize * bk)
				T.check(banner.TextSize * bk >= 14 - 0.01 and bw <= br.W - 4, tag .. ": the banner's line is whole (>= 14 px)",
					fmt("%.1f px text at %.1f px in %.1f", bw, banner.TextSize * bk, br.W))
				local sort = H.find(win, "SortButton")
				local sortX = sort and H.rect(sort).X
				if not phone then
					-- (review round 1) where the banner has the room Back comes right after the sort chip (1280x720, the approved
					-- form); on a narrow well it takes the sort's place and the sort steps aside while picking
					local sr = sort and H.rect(sort)
					local form = (sort and H.shown(sort)) and "after" or "sort"
					if form == "after" then
						T.check(sr ~= nil and cr.X >= sr.R - 0.5 and cr.X - sr.R <= 16, tag .. ": on PC the Back chip comes right after the shown sort chip",
							sr and (H.show(sr) .. " then " .. H.show(cr)) or "no SortButton")
					else
						T.check(sr ~= nil and math.abs(cr.X - sr.X) <= 0.5, tag .. ": on PC the Back chip takes the put-away sort chip's place",
							sr and (H.show(sr) .. " / " .. H.show(cr)) or "no SortButton")
					end
					if size[4] then
						T.check(form == size[4], fmt("%s: ...%s", tag, size[4] == "after" and "right after the sort chip here (the approved form)" or "in the sort's place here (a narrow well)"), form)
					end
				end
				Mock.Click(cancel)
				KC().advance(0.2)
				local ring = H.find(H.find(win, "Slot2"), "PickRing")
				T.check(not H.shown(banner) and not (ring and H.shown(ring)) and PC.IsOpen() and H.shown(win),
					tag .. ": a tap on Back ends pick mode and leaves the window open")
				T.check(sort ~= nil and H.shown(sort), tag .. ": ...and the sort chip is back")
				if phone and H.rect(win).W > H.rect(win).H then
					-- (review round 1) a landscape phone: Back sits over the hidden A / B chips; the second tap of a quick double
					-- tap lands on B, which pick mode just uncovered, and must not change the active team. Pick mode again (a tap
					-- on slot 2), Back, B 0.1 s later: no TeamSelect; B 0.5 s later: TeamSelect(2)
					local b = H.find(win, "PresetB")
					Mock.Click(H.find(win, "Slot2"))
					KC().advance(0.3)
					cr = H.rect(cancel)
					if T.check(b ~= nil and H.shown(cancel) and H.overlap(cr, H.rect(b)), tag .. ": Back covers the B chip while picking", b and (H.show(cr) .. " / B " .. H.show(H.rect(b))) or "no PresetB") then
						Mock.Click(cancel)
						KC().advance(0.1)
						local mark = #Mock.RemoteLog
						Mock.Click(b)
						KC().advance(0.05)
						local sent = {}
						for _, call in ipairs(KC().serverCalls("BattleRequest", mark)) do
							sent[#sent + 1] = tostring(call.args[1]) .. "(" .. tostring(call.args[2]) .. ")"
						end
						T.check(#sent == 0 and b:GetAttribute("Selected") ~= true, tag .. ": ...a second tap 0.1 s after Back, on the uncovered B, changes no team", table.concat(sent, " "))
						KC().advance(0.5)
						mark = #Mock.RemoteLog
						Mock.Click(b)
						local calls = KC().serverCalls("BattleRequest", mark)
						T.check(#calls == 1 and calls[1].args[1] == "TeamSelect" and calls[1].args[2] == 2, tag .. ": ...a tap on B 0.5 s later picks team B", tostring(#calls))
						local snap = H.snapshot()
						snap.Teams.Active = 2 -- the server's answer, so the window has no team change left waiting
						KC().toClient("ProfileSync", snap)
						KC().advance(0.2)
					end
				end
			end)
		end
		KC().flushErrors("hc_c37_back_left")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
