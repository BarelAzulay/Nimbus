-- smoke_hc_pc.lua: the held-calls lane `hc-pc` (owner decisions 91 and 92, .superpowers/held-calls/WAVE_hc-pc.md): the shared
-- piece of the PC round keys, written before the two builders (hc-pcfight, hc-pcmenu) branch. PC world (registered on its own
-- hc(...) line in tools/smoke.py as `client`).
--   hc_pc_desk   RoundKey.Desk: the whole-pixel step of a PC screen (1 / 1.5 / 2 / 3), its cell and text size
--   hc_pc_cell   a round key in a PC's cell: the phone's key block for block, every block, icon, number, halo and badge on
--                whole px; no icon and no pet behind a number (CountAlone); the phone's key is as it was
--   hc_pc_tag    UI/KeyTag: the keycap's size, look and place at 720 / 1080 / 1440: tucked into the key's edge, off the icon,
--                whole px, the letter at the text size without an outline, the wide Shift cap, a helper's swap arrows
--                (apart, on / faded), a gamepad's name, the same in every state of its key; the word chip at a PC's size
-- Plain Lua 5.1 syntax only; the screen is put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

if (ARGS and ARGS.context or "server") == "server" then
	return {}
end

local S = {}
local lp = game:GetService("Players").LocalPlayer

local function req(path)
	local inst = Mock.GetPath(path)
	local ok, mod = false, nil
	if inst then
		ok, mod = pcall(require, inst)
	end
	return (ok and type(mod) == "table") and mod or nil
end
local function whole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-6
end
local function box(o)
	local p, s = o.AbsolutePosition, o.AbsoluteSize
	return { X = p.X, Y = p.Y, R = p.X + s.X, B = p.Y + s.Y, W = s.X, H = s.Y }
end
-- every drawn Frame / label under `root` stands on whole px; -> how many, the first that does not
local function wholeTree(root)
	local n, bad = 0, nil
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiObject") then
			n = n + 1
			local b = box(d)
			if not (whole(b.X) and whole(b.Y) and whole(b.W) and whole(b.H)) then
				bad = bad or fmt("%s %.2f,%.2f %.2fx%.2f", d.Name, b.X, b.Y, b.W, b.H)
			end
		end
	end
	return n, bad
end
local function noScale(o)
	local cur = o
	while cur and not cur:IsA("LayerCollector") do
		if cur:FindFirstChildOfClass("UIScale") then
			return false
		end
		cur = cur.Parent
	end
	return true
end
local function stage(fn)
	local old = { Mock.Viewport.X, Mock.Viewport.Y }
	local gui = Instance.new("ScreenGui")
	gui.Name = "HcPcStage"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = lp:FindFirstChildOfClass("PlayerGui")
	local ok, err = pcall(fn, gui)
	gui:Destroy()
	Mock.SetViewport(old[1], old[2])
	T.check(ok, "hc-pc: the check ran", tostring(err))
end
local SCREENS = { { 1280, 720, 1, 2, 14.4 }, { 1920, 1080, 1.5, 3, 18 }, { 2560, 1440, 2, 4, 24 } }

S.hc_pc_desk = guarded("hc_pc_desk", function()
	local RoundKey = req(ROOTS.client .. "/UI/RoundKey")
	if not T.check(RoundKey ~= nil and type(RoundKey.Desk) == "function", "RoundKey.Desk is there") then
		return
	end
	for _, c in ipairs({ { 540, 1, 2, 14.4 }, { 720, 1, 2, 14.4 }, { 899, 1, 2, 14.4 }, { 900, 1.5, 3, 18 }, { 1080, 1.5, 3, 18 }, { 1200, 1.5, 3, 18 }, { 1259, 1.5, 3, 18 },
		{ 1260, 2, 4, 24 }, { 1440, 2, 4, 24 }, { 1600, 2, 4, 24 }, { 1979, 2, 4, 24 }, { 1980, 3, 6, 36 }, { 2160, 3, 6, 36 } }) do
		local d = RoundKey.Desk(c[1])
		T.check(d.S == c[2] and d.Cell == c[3] and math.abs(d.Text - c[4]) < 1e-6, fmt("a PC screen %d px tall: step %s, cell %d px, text %s px", c[1], tostring(c[2]), c[3], tostring(c[4])),
			fmt("%s / %s / %s", tostring(d.S), tostring(d.Cell), tostring(d.Text)))
		for _, u in ipairs({ 2, 12, 20, 32, 36, 40, 44, 48 }) do
			if not whole(u * d.S) then
				T.check(false, fmt("%d u is a whole number of px at %d", u, c[1]))
			end
		end
	end
	stage(function()
		Mock.SetViewport(1920, 1080)
		T.check(RoundKey.Desk().S == 1.5, "without a height it reads the camera's")
		T.check(RoundKey.TextPx() == 16, "the phones' text rule is as it was (16 px from 1000)")
	end)
end)

S.hc_pc_cell = guarded("hc_pc_cell", function()
	local RoundKey = req(ROOTS.client .. "/UI/RoundKey")
	local SIGN = req(ROOTS.shared .. "/Theme").Sign
	if not T.check(RoundKey ~= nil, "RoundKey loads") then
		return
	end
	stage(function(gui)
		-- the phone's key, as it was: 2 px cells, the icon dimmed under a number
		Mock.SetViewport(844, 390)
		local phone = RoundKey.New(gui, { Name = "Phone", D = 36, Tap = 44, Role = SIGN.Sky, Icon = "dash" })
		phone.Root.Position = UDim2.fromOffset(100, 100)
		local nPhone = 0
		for _, c in ipairs(phone.Disc:GetChildren()) do
			if c.Name:sub(1, 2) == "Px" then
				nPhone = nPhone + 1
				T.check(c.AbsoluteSize.X % 2 == 0 and c.AbsoluteSize.Y % 2 == 0 and (c.AbsolutePosition.X - phone.Disc.AbsolutePosition.X) % 2 == 0 or false, "a phone key's block is whole 2 px cells")
			end
		end
		phone:Set({ Look = "wait", Count = "3", Lit = 2 })
		T.check(phone.Icon.Visible == true and phone.Cell == 2, "a phone key keeps its (dimmed) icon under a number, cell 2")
		local l = phone.Disc:FindFirstChild("Count")
		T.check(l ~= nil and math.abs(l.TextSize - 14.4) < 1e-6 and l.AbsoluteSize.X == 40 and l.AbsoluteSize.Y == 20, "a phone key's number: 14.4 px in 40 x 20")
		phone:Set({ Badge = "bang" })
		local pb = phone.Root:FindFirstChild("Badge")
		T.check(pb ~= nil and pb.AbsoluteSize.X == 16 and pb.Face.AbsoluteSize.X == 14 and pb.Mark.Position.X.Offset == 4, "a phone key's badge: 16 px, face 14, mark at 4")

		for _, sc in ipairs(SCREENS) do
			Mock.SetViewport(sc[1], sc[2])
			local desk = RoundKey.Desk()
			local tag = fmt("%dx%d", sc[1], sc[2])
			for _, du in ipairs({ 32, 36, 40, 48 }) do
				local d = du * desk.S
				local key = RoundKey.New(gui, { Name = "K" .. du, D = d, Tap = d, Cell = desk.Cell, TextPx = desk.Text, CountAlone = true, Role = SIGN.Gold, Icon = "star", IconPx = 18 * desk.S })
				key.Root.Position = UDim2.fromOffset(200 * desk.S, 100 * desk.S)
				local n, cellsOk = 0, true
				local o = key.Disc.AbsolutePosition
				for _, c in ipairs(key.Disc:GetChildren()) do
					if c.Name:sub(1, 2) == "Px" then
						n = n + 1
						local b = box(c)
						if (b.X - o.X) % desk.Cell ~= 0 or (b.Y - o.Y) % desk.Cell ~= 0 or b.W % desk.Cell ~= 0 or b.H % desk.Cell ~= 0 or b.R > o.X + d or b.B > o.Y + d then
							cellsOk = false
						end
					end
				end
				T.check(cellsOk and n > 20, fmt("%s: a %d u key is %d px of whole %d px cells, inside its box", tag, du, d, desk.Cell), tostring(n))
				if du == 36 then
					T.check(n == nPhone, tag .. ": block for block the phone's 36 px key", fmt("%d / %d", n, nPhone))
				end
				T.check(key.Root.AbsoluteSize.X == d and key.Disc.AbsoluteSize.X == d and d >= 32 * desk.S, fmt("%s: the %d u key's click box is its disc, 32 u or more", tag, du))
				-- states: every part whole px
				key:Set({ Look = "want", Halo = true })
				key:Set({ Meter = 0.5 })
				local m = key.Root:GetAttribute("Meter") or -1
				T.check(m > 0 and m % desk.Cell == 0, fmt("%s: the %d u key's energy rises in whole cells", tag, du), tostring(m))
				key:Set({ Look = "wait", Count = "12", Lit = 3 })
				local cnt = key.Disc:FindFirstChild("Count")
				T.check(cnt ~= nil and cnt.Visible and math.abs(cnt.TextSize - sc[5]) < 1e-6 and cnt.Outline.Thickness == (sc[5] >= 16 and 2 or 1), fmt("%s: the number at %s px, outline in whole px", tag, tostring(sc[5])))
				T.check(key.Icon.Visible == false, fmt("%s: no icon behind the %d u key's number", tag, du))
				key:Set({ Look = "ready" })
				T.check(key.Icon.Visible == true and key.Icon.AbsoluteSize.X == 18 * desk.S, fmt("%s: the icon is back, 18 u", tag))
				-- an enemy's dot about to strike: a solid dark red face, its lip still its own colour
				key:Set({ Look = "alert" })
				T.check(key.Face[1].BackgroundColor3 == SIGN.RedLip and key.Face[1].BackgroundTransparency == 0 and key.Lip[1].BackgroundColor3 == SIGN.Gold and key.Root:GetAttribute("Look") == "alert",
					fmt("%s: the 'alert' look: a solid dark red face, the role's lip", tag))
				-- the whole edge in gold (the target's dot)
				key:Set({ Lit = 8 })
				local allGold = true
				for _, r in ipairs(key.Ring) do
					allGold = allGold and r.F.BackgroundColor3 == SIGN.Gold
				end
				T.check(allGold, fmt("%s: Lit = 8 turns the whole edge gold", tag))
				key:Set({ Look = "ready" })
				key:Set({ Badge = "bang" })
				local b = key.Root:FindFirstChild("Badge")
				T.check(b ~= nil and b.AbsoluteSize.X == 16 * desk.S, fmt("%s: the badge is 16 u", tag))
				key:Set({ Look = "want", Halo = true, Badge = "pay" })
				local count, bad = wholeTree(key.Root)
				T.check(bad == nil and count > 30, fmt("%s: every part of the %d u key on whole px", tag, du), tostring(bad))
				T.check(noScale(key.Root), tag .. ": no UIScale over the key")
				key:Destroy()
			end
			-- a face key: the pet's picture two cells in, gone behind a number
			local d = 36 * desk.S
			local face = RoundKey.New(gui, { Name = "Face", D = d, Tap = d, Cell = desk.Cell, TextPx = desk.Text, CountAlone = true, Role = SIGN.Grass, View = true })
			T.check(face.View.AbsoluteSize.X == d - 4 * desk.Cell and face.View.Visible, tag .. ": a pet's picture, two cells in")
			face:Set({ Look = "ko", Count = "KO" })
			T.check(face.View.Visible == false, tag .. ": no pet behind KO")
			face:Destroy()
			-- the word chip
			local w = RoundKey.Word(gui, "SPECIAL", desk)
			local t = w.Root:FindFirstChild("Text")
			T.check(w.H == 20 * desk.S and w.W % 2 == 0 and t ~= nil and math.abs(t.TextSize - sc[5]) < 1e-6, fmt("%s: a word chip is 20 u high, its text %s px", tag, tostring(sc[5])), fmt("%s x %s", tostring(w.W), tostring(w.H)))
			local _, badW = wholeTree(w.Root)
			T.check(badW == nil, tag .. ": the word chip on whole px", tostring(badW))
			w.Root:Destroy()
		end
		phone:Destroy()
	end)
end)

S.hc_pc_tag = guarded("hc_pc_tag", function()
	local RoundKey = req(ROOTS.client .. "/UI/RoundKey")
	local KeyTag = req(ROOTS.client .. "/UI/KeyTag")
	local SIGN = req(ROOTS.shared .. "/Theme").Sign
	if not T.check(RoundKey ~= nil and KeyTag ~= nil, "UI/KeyTag loads") then
		return
	end
	for _, c in ipairs({ { 32, 8 }, { 36, 10 }, { 40, 10 }, { 48, 12 } }) do
		T.check(KeyTag.In(c[1]) == c[2], fmt("a %d u key: the cap reaches %d u into its box", c[1], c[2]), tostring(KeyTag.In(c[1])))
	end
	stage(function(gui)
		for _, sc in ipairs(SCREENS) do
			Mock.SetViewport(sc[1], sc[2])
			local desk = RoundKey.Desk()
			local s, cell = desk.S, desk.Cell
			local tag = fmt("%dx%d", sc[1], sc[2])
			for _, du in ipairs({ 32, 36, 40, 48 }) do
				local d = du * s
				local key = RoundKey.New(gui, { Name = "K" .. du, D = d, Tap = d, Cell = cell, TextPx = desk.Text, CountAlone = true, Role = SIGN.Sky, Icon = "dash", IconPx = 18 * s })
				key.Root.Position = UDim2.fromOffset(300 * s, 200 * s)
				local cap = KeyTag.New(key, { Text = "Q", Desk = desk })
				local k, b = box(key.Disc), box(cap.Root)
				T.check(b.W == 20 * s and b.H == 20 * s, fmt("%s: a letter's cap on a %d u key is 20 x 20 u", tag, du), fmt("%.1f x %.1f", b.W, b.H))
				local into = KeyTag.In(du) * s
				T.check(b.R - k.X == into and b.B - k.Y == into, fmt("%s: it reaches %d u into the %d u key's box", tag, KeyTag.In(du), du), fmt("%.1f, %.1f", b.R - k.X, b.B - k.Y))
				-- tucked in: the cap's corner lies on the disc's own blocks (its edge and its face), not only beside them
				local onRing, onFace = false, false
				for _, c in ipairs(key.Disc:GetChildren()) do
					local cb = box(c)
					if math.min(cb.R, b.R) - math.max(cb.X, b.X) > 0 and math.min(cb.B, b.B) - math.max(cb.Y, b.Y) > 0 then
						onRing = onRing or c.Name == "PxRing"
						onFace = onFace or c.Name == "Px"
					end
				end
				T.check(onRing and onFace, fmt("%s: the cap is tucked into the %d u key: it lies on its edge and its face", tag, du))
				-- ... and stays off the icon's ink
				local ink = false
				for _, c in ipairs(key.Icon:GetDescendants()) do
					if c:IsA("Frame") and c.BackgroundTransparency < 1 then
						local cb = box(c)
						if cb.W > 0 and math.min(cb.R, b.R) - math.max(cb.X, b.X) > 0 and math.min(cb.B, b.B) - math.max(cb.Y, b.Y) > 0 then
							ink = true
						end
					end
				end
				T.check(not ink, fmt("%s: the cap is off the %d u key's icon", tag, du))
				-- the look
				local top, mid, face, letter = cap.Root:FindFirstChild("EdgeTop"), cap.Root:FindFirstChild("EdgeMid"), cap.Root:FindFirstChild("Face"), cap.Root:FindFirstChild("Letter")
				if T.check(top and mid and face and letter and true or false, tag .. ": the cap has its edge, face and letter") then
					T.check(top.BackgroundColor3 == SIGN.Wood and top.BackgroundTransparency == 0 and box(top).X - b.X == cell and box(top).W == b.W - 2 * cell and box(mid).W == b.W and box(mid).Y - b.Y == cell,
						tag .. ": a solid wood edge of one cell, the corner cells cut")
					T.check(face.BackgroundColor3 == SIGN.Navy and face.BackgroundTransparency == 0 and box(face).X - b.X == cell and box(face).W == b.W - 2 * cell and box(face).H == b.H - 2 * cell, tag .. ": a solid navy face, one cell in")
					T.check(letter.Text == "Q" and math.abs(letter.TextSize - sc[5]) < 1e-6 and letter.TextColor3 == SIGN.Stone and letter:FindFirstChildOfClass("UIStroke") == nil and letter.TextStrokeTransparency == 1,
						fmt("%s: the letter in stone at %s px, no outline", tag, tostring(sc[5])), tostring(letter.TextSize))
					local w = SmokeCommon.RealWidth("W", letter.TextSize, letter.Font, true) or 0
					T.check(w <= box(face).W, tag .. ": the widest letter fits the cap's face", fmt("%.1f in %.1f", w, box(face).W))
				end
				T.check(cap.Root.ZIndex > 4 and top.ZIndex > 7, tag .. ": the cap is drawn over the key's edge")
				local _, bad = wholeTree(cap.Root)
				T.check(bad == nil and whole(b.X) and whole(b.Y), fmt("%s: the cap of a %d u key on whole px", tag, du), tostring(bad))
				T.check(noScale(cap.Root) and cap.Root.Parent == key.Root, tag .. ": the cap belongs to its key, no UIScale")
				-- it never changes with the key's state
				local before = fmt("%.1f %.1f %s", b.X, b.Y, tostring(face.BackgroundColor3))
				for _, st in ipairs({ { Look = "wait", Count = "7", Lit = 4 }, { Look = "want", Halo = true }, { Look = "off" }, { Look = "on" }, { Look = "ready" } }) do
					key:Set(st)
					local nb = box(cap.Root)
					T.check(fmt("%.1f %.1f %s", nb.X, nb.Y, tostring(cap.Root.Face.BackgroundColor3)) == before and cap.Root.Visible, fmt("%s: the cap is the same while its key is '%s'", tag, st.Look))
				end
				-- the key moves, the cap with it; hidden with it
				key:Place(500 * s, 300 * s)
				local k2, b2 = box(key.Disc), box(cap.Root)
				T.check(b2.X - k2.X == b.X - k.X and b2.Y - k2.Y == b.Y - k.Y, tag .. ": the cap moves with its key")
				cap:Show(false)
				T.check(cap.Root.Visible == false, tag .. ": the cap can be hidden (a touch screen)")
				cap:Show(true)
				-- a gamepad's name: wider, whole cells, still tucked on the shoulder
				cap:Set({ Text = "RB" })
				local g = box(cap.Root)
				T.check(cap.Root.Letter.Text == "RB" and g.W >= 20 * s and g.W % (2 * cell) == 0 and g.X == b2.X and g.H == 20 * s, tag .. ": a gamepad's name on the same cap, as wide as it needs", fmt("%.1f", g.W))
				local wrb = SmokeCommon.RealWidth("RB", cap.Root.Letter.TextSize, cap.Root.Letter.Font, true) or 0
				T.check(wrb <= g.W - 2 * cell, tag .. ": 'RB' fits its cap", fmt("%.1f in %.1f", wrb, g.W - 2 * cell))
				-- a gamepad's D-pad arrow: the kit's icon in place of the letter, whole px, inside the face; the letter comes back
				cap:Set({ Icon = "down" })
				local glyph = cap.Root:FindFirstChild("Glyph")
				local gb, fb2 = glyph and box(glyph), box(cap.Root.Face)
				T.check(glyph ~= nil and cap.Root.Letter.Visible == false and box(cap.Root).W == 20 * s and gb.X >= fb2.X and gb.R <= fb2.R and gb.Y >= fb2.Y and gb.B <= fb2.B and whole(gb.X) and whole(gb.Y),
					tag .. ": a D-pad arrow in place of the letter, inside the cap's face", gb and fmt("%.1f,%.1f %.1f", gb.X - fb2.X, gb.Y - fb2.Y, gb.W) or "none")
				cap:Set({ Text = "Q" })
				T.check(cap.Root:FindFirstChild("Glyph") == nil and cap.Root.Letter.Visible and cap.Root.Letter.Text == "Q", tag .. ": the letter again")
				key:Destroy()
				T.check(cap.Root.Parent == nil, tag .. ": the cap goes with its key")
			end
			-- Shift: the word, 44 u, centred over a 36 u key, 16 u over its top
			local d = 36 * s
			local dash = RoundKey.New(gui, { Name = "Dash", D = d, Tap = d, Cell = cell, TextPx = desk.Text, CountAlone = true, Role = SIGN.Sky, Icon = "dash", IconPx = 18 * s })
			dash.Root.Position = UDim2.fromOffset(300 * s, 200 * s)
			local shift = KeyTag.New(dash, { Text = "Shift", Desk = desk, Over = true })
			local k, b = box(dash.Disc), box(shift.Root)
			T.check(b.W == 44 * s and b.H == 20 * s and (b.X + b.R) / 2 == (k.X + k.R) / 2 and k.Y - b.Y == 16 * s, tag .. ": the Shift cap is 44 x 20 u, centred over its key, 16 u over its top", fmt("%.1f x %.1f at %.1f, %.1f", b.W, b.H, b.X - k.X, b.Y - k.Y))
			T.check(b.B - k.Y == 2 * cell, tag .. ": it covers the key's top two cells only")
			local wS = SmokeCommon.RealWidth("Shift", shift.Label.TextSize, shift.Label.Font, true) or 0
			T.check(wS <= b.W - 2 * cell, tag .. ": 'Shift' fits its cap", fmt("%.1f in %.1f", wS, b.W - 2 * cell))
			local _, badS = wholeTree(shift.Root)
			T.check(badS == nil, tag .. ": the Shift cap on whole px", tostring(badS))
			dash:Destroy()
			-- a helper: the digit and the swap arrows
			local h1 = RoundKey.New(gui, { Name = "Helper1", D = d, Tap = d, Cell = cell, TextPx = desk.Text, CountAlone = true, Role = SIGN.Grass, View = true })
			h1.Root.Position = UDim2.fromOffset(300 * s, 200 * s)
			local sw = KeyTag.New(h1, { Text = "1", Desk = desk, Swap = "on" })
			k, b = box(h1.Disc), box(sw.Root)
			T.check(b.W == 40 * s and b.H == 20 * s and k.Y - b.Y == 16 * s and b.X - k.X == (KeyTag.In(36) - 20) * s, tag .. ": a helper's cap is 40 x 20 u on the key's shoulder", fmt("%.1f x %.1f at %.1f, %.1f", b.W, b.H, b.X - k.X, b.Y - k.Y))
			T.check(sw.Label.Text == "1" and box(sw.Label).W == 20 * s, tag .. ": its digit in the left 20 u")
			local rows, arrows, inside, minY, maxY = {}, 0, true, math.huge, -math.huge
			local fb = box(sw.Root.Face)
			for _, a in ipairs(sw.Root:GetChildren()) do
				if a.Name == "Swap" then
					arrows = arrows + 1
					local ab = box(a)
					rows[(ab.Y - b.Y)] = true
					minY, maxY = math.min(minY, ab.Y), math.max(maxY, ab.B)
					if ab.X < b.X + 20 * s or ab.R > fb.R or ab.Y < fb.Y or ab.B > fb.B or ab.W % cell ~= 0 or ab.H ~= cell or a.BackgroundTransparency ~= 0 or a.BackgroundColor3 ~= SIGN.Stone then
						inside = false
					end
				end
			end
			T.check(arrows == #KeyTag.SWAP and inside, tag .. ": the swap arrows in stone, whole cells, inside the face right of the digit", tostring(arrows))
			-- readable: two arrows 8 cells long with an empty row between their shafts
			local shafts = {}
			for _, a in ipairs(sw.Root:GetChildren()) do
				if a.Name == "Swap" and a.AbsoluteSize.X == 8 * cell then
					shafts[#shafts + 1] = a.AbsolutePosition.Y
				end
			end
			table.sort(shafts)
			T.check(#shafts == 2 and shafts[2] - shafts[1] == 2 * cell and maxY - minY == 7 * cell, tag .. ": two arrows 8 cells long, an empty row between them, 7 cells high", fmt("%d shafts, %s high", #shafts, tostring(maxY - minY)))
			sw:Set({ Swap = "off" })
			local faded = true
			for _, a in ipairs(sw.Root:GetChildren()) do
				if a.Name == "Swap" and math.abs(a.BackgroundTransparency - KeyTag.OFF_SEE) > 1e-6 then
					faded = false
				end
			end
			T.check(faded and sw.Root:GetAttribute("Swap") == "off" and sw.Label.TextTransparency == 0, tag .. ": no swap possible: the arrows faded, the digit not")
			sw:Set({ Text = "LB" })
			local wlb = SmokeCommon.RealWidth("LB", sw.Label.TextSize, sw.Label.Font, true) or 0
			local firstArrow = math.huge
			for _, a in ipairs(sw.Root:GetChildren()) do
				if a.Name == "Swap" then
					firstArrow = math.min(firstArrow, a.AbsolutePosition.X)
				end
			end
			T.check(sw.Root:GetAttribute("Swap") == "off" and sw.Label.Text == "LB" and box(sw.Root).W >= 40 * s and wlb <= box(sw.Label).W and firstArrow >= box(sw.Label).R, tag .. ": a gamepad's name keeps the arrows, beside its letters", fmt("%.1f in %.1f", wlb, box(sw.Label).W))
			local _, badW = wholeTree(sw.Root)
			T.check(badW == nil, tag .. ": the helper's cap on whole px", tostring(badW))
			-- two helpers 48 u apart and the key beside them (the corner ring's places): no cap on another cap
			local x1, y1, w1 = KeyTag.Box(36, desk, { Text = "1", Swap = "on" })
			local x2 = KeyTag.Box(40, desk, { Text = "E" })
			T.check(x1 + w1 + 8 * s <= 48 * s + x1, tag .. ": two helpers' caps stand 8 u apart")
			T.check(48 * s + x2 - (x1 + w1) >= 4 * s, tag .. ": the next key's cap stands clear of a helper's cap", fmt("%.1f", 48 * s + x2 - (x1 + w1)))
			h1:Destroy()
		end
	end)
end)

return S
