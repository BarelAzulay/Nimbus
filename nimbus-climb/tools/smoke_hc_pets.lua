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
--   hc_c61_three_columns  (C61) at 360x640, 375x667 and 390x844 the first grid row holds three cards lined up under the
--                         three team slots (left edges within 2 px), one width (<= 104 px, the room from slot 1's left
--                         edge to the scroll bar in three, never wider than a slot), the third card clear of the scroll
--                         bar and inside the grid, the evolution stars of the fighter's card clear of its element and
--                         team-number chips. Fails on 3c001a7c (two cards and an empty column at 360x640).
--   hc_c37_back_left      (C37) pick mode at 844x390, 640x360, 390x844, 360x640 (touch) and 1280x720 (mouse): the cancel is
--                         a stone "Back" chip (not Red) with the left-arrow lead icon at the LEFT of the banner (its right
--                         edge left of the banner's left edge), >= 200 px from the window's close X on a phone (360x640's
--                         336 px window: half its width), >= 44 px
--                         tall on touch, 16 px text on a phone and 20 on PC; "Back" and the banner's line whole; a tap
--                         ends pick mode and leaves the window open. Fails on 3c001a7c (a red X 4 px from the close X).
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

	-- C61: three columns under the team slots in portrait
	S.hc_c61_three_columns = guarded("hc_c61_three_columns", function()
		for _, size in ipairs({ { 360, 640 }, { 375, 667 }, { 390, 844 } }) do
			H.at(size[1], size[2], true, "hc_c61_three_columns", function(PC, tag)
				PC.Open({})
				KC().advance(0.6)
				local win = H.win()
				if not T.check(H.shown(win) and PC.Layout() == "Phone", tag .. ": the Pets window opens in the Phone layout", tostring(PC.Layout())) then
					return
				end
				local grid = H.find(win, "Grid")
				local cards = H.cards()
				if not T.check(grid ~= nil and #cards >= 4, tag .. ": the grid holds the cards", tostring(#cards)) then
					return
				end
				local y0 = H.rect(cards[1]).Y
				local row = {}
				for _, c in ipairs(cards) do
					if math.abs(H.rect(c).Y - y0) <= 0.5 then
						row[#row + 1] = H.rect(c)
					end
				end
				T.check(#row == 3, tag .. ": the first grid row holds three cards", fmt("%d: %s", #row, table.concat((function()
					local s = {}
					for i, r in ipairs(row) do
						s[i] = H.show(r)
					end
					return s
				end)(), " ")))
				local slots = {}
				for i = 1, 3 do
					local s = H.find(win, "Slot" .. i)
					slots[i] = s and H.rect(s)
				end
				local g = H.rect(grid)
				local barL = g.R - grid.ScrollBarThickness * H.scaleOf(grid)
				if #row == 3 and slots[1] and slots[2] and slots[3] then
					local off = {}
					local okLeft = true
					for i = 1, 3 do
						off[i] = row[i].X - slots[i].X
						okLeft = okLeft and math.abs(off[i]) <= 2
					end
					T.check(okLeft, tag .. ": ...lined up under the three team slots (left edges within 2 px)", fmt("%.1f, %.1f, %.1f px off", off[1], off[2], off[3]))
					-- the room the third slot's column leaves before the scroll bar, never over a slot's width or 104 px
					local want = math.min(104, slots[1].W, math.floor(barL - slots[3].X + 0.001))
					local sameW = math.abs(row[1].W - row[2].W) <= 0.5 and math.abs(row[2].W - row[3].W) <= 0.5
					T.check(sameW and math.abs(row[1].W - want) <= 1 and row[1].W <= 104 + 0.5,
						tag .. ": ...one width: the room the third column leaves before the scroll bar, never over a slot's width or 104 px",
						fmt("%.1f / %.1f / %.1f px, want %d (slot %.1f, bar at %.1f)", row[1].W, row[2].W, row[3].W, want, slots[1].W, barL))
					T.check(row[3].R <= barL + 0.5 and row[3].R <= g.R + 0.5, tag .. ": ...the third card clear of the scroll bar, inside the grid",
						fmt("card ends %.1f, bar from %.1f, grid ends %.1f", row[3].R, barL, g.R))
				end
				-- (the pick's own risk: the narrower card puts the star row tighter against the team-number chip) the fighter's
				-- card: evolved twice, in slot 1
				local fighter = H.find(win, "Card_" .. TEAM[1])
				local stars, number, element = fighter and fighter:FindFirstChild("Stars"), fighter and fighter:FindFirstChild("Number"), fighter and fighter:FindFirstChild("Element")
				if T.check(stars ~= nil and H.shown(stars) and number ~= nil and H.shown(number), tag .. ": the fighter's card shows its stars and its team number") then
					local sr = H.rect(stars)
					local clear = not H.overlap(sr, H.rect(number)) and not (element and H.shown(element) and H.overlap(sr, H.rect(element)))
					T.check(clear, tag .. ": ...the star row clear of the team-number and element chips",
						fmt("stars %s, number %s, element %s", H.show(sr), H.show(H.rect(number)), element and H.show(H.rect(element)) or "-"))
				end
			end)
		end
		KC().flushErrors("hc_c61_three_columns")
	end)

	-- C37: the Back chip on the left in pick mode, the close X alone in its corner
	S.hc_c37_back_left = guarded("hc_c37_back_left", function()
		for _, size in ipairs({ { 844, 390, true }, { 640, 360, true }, { 390, 844, true }, { 360, 640, true }, { 1280, 720, false } }) do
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
				T.check(cancel.Text == "Back" and cancel:GetAttribute("Style") ~= "Red" and icon ~= nil,
					tag .. ": the cancel is a stone Back chip with the left arrow (not a red X)", fmt("%q style %s, arrow %s", cancel.Text, tostring(cancel:GetAttribute("Style")), tostring(icon ~= nil)))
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
				if not phone then
					local sort = H.find(win, "SortButton")
					local sr = sort and H.rect(sort)
					T.check(sr ~= nil and cr.X >= sr.R - 0.5 and cr.X - sr.R <= 16, tag .. ": on PC the Back chip comes right after the sort chip",
						sr and (H.show(sr) .. " then " .. H.show(cr)) or "no SortButton")
				end
				Mock.Click(cancel)
				KC().advance(0.2)
				local ring = H.find(H.find(win, "Slot2"), "PickRing")
				T.check(not H.shown(banner) and not (ring and H.shown(ring)) and PC.IsOpen() and H.shown(win),
					tag .. ": a tap on Back ends pick mode and leaves the window open")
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
