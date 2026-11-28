-- smoke_hc_signs.lua: the held-calls lane `hc-signs` (TOUCHWORDS, C54, C56, C55; wave 1a, .superpowers/held-calls/PLAN.md section 3,
-- with the findings of REVIEW_design.md 16 / 19 and REVIEW_builder.md 23 / 27). Both worlds (ARGS.context picks the half; the
-- phone world loads the client half); registered on its own hc(...) line in tools/smoke.py.
--   hc_touch_signs          TOUCHWORDS (server world, booted): the free gates' nameplate line and the FREE HOME board read
--                           "Claim it at the gate", the Food Machine sign "Berries -> XP" (C54 draws the arrow as the kit's
--                           icon: read here as "->") at every level, one text for every device: none of them, and no label in
--                           the world at all, carries DeviceWords' mark (the tag NC_DeviceWords, the attribute DeviceText)
--   hc_touch_signs_client   TOUCHWORDS (client world): the real signs as the server builds them (LobbyBuilder's free gate
--                           nameplate with the free lines, HomeBuilder's FREE HOME board and Food Machine sign) on a 360x640
--                           touch phone and on a keyboard: the same words, no mark, nothing resized by DeviceWords (the Size and
--                           TextSize properties as built; design review 16: hc-windows' I12 may scale a phone's nameplate with
--                           a UIScale, so the boxes on the screen are not pinned), every line whole in its box and the
--                           nameplate inside the phone's width with 12 px clear each side
--   hc_touch_words          TOUCHWORDS (client world): DeviceWords.Text in touch words ("press E" reads "tap", the ring / duel
--                           start toast with no key list, "TARGET picks the enemy, DASH dodges", the lines a bare "tap" made
--                           wrong name what to tap), keyboard words unchanged, gamepad "press X"; CloudUI's prompt words; no
--                           tutorial step, NPC line, update note or server toast that names a key ends a clause on a bare "tap"
--   hc_c54_sign_arrows      C54 (server world, booted): every pad sign with a level line ("Lv 1 -> 2", the Prestige pad's "0 ->
--                           1 star") shows the kit's pixel arrow between LevelLabel and NextLabel (PixelIcon "arrow"), no
--                           label holds "->", the words kept, the row as wide as the typed arrow's (within 4 px); a Build or
--                           locked sign has no arrow; the Food Machine sign's Info row reads "Berries", the arrow, "XP" at
--                           every level
--   hc_c56_footer_words     C56 (client world): the lobby board's footer "New scores in 3:12 \194\183 next page in 0:15, or tap a
--                           tab" (and "Next page in 0:15, or tap a tab" with no refresh clock), on one line, 20 px or more clear
--                           of each side of the 800 px canvas
--   hc_c55_time_format      C55 (client world): DailyController.ClockText / TierCountdown read like the tier names ("13m",
--                           "43m", "1h 13m", "45s"; whole minutes rounded up: 59:01 reads "1h 0m", as the hour form); at
--                           1280x720 and 390x844 every Play time box with a countdown shows its clock mark (a whole PixelIcon
--                           size, 9 px or more: design review 19; one size for the whole row) beside its text, both inside
--                           the box; a claimed Tokens day and a claimed Gems day show a token / gem mark (the Play page's
--                           currency marks) before the number, a claimed Cash day and an open day none (builder finding 27)
-- Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input and the windows are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

local TAG, ATTR = "NC_DeviceWords", "DeviceText"
local FREE_LINE = "Claim it at the gate"
local MACHINE_LINE = "Berries -> XP"

-- a row's words as they show: a label's text, or a row Frame's labels in LayoutOrder, the kit's arrow icon read as "->"
local function shownWords(row)
	if not row then
		return nil
	end
	if row:IsA("TextLabel") then
		return row.Text
	end
	local kids = {}
	for _, c in ipairs(row:GetChildren()) do
		if c:IsA("TextLabel") then
			kids[#kids + 1] = c
		end
	end
	table.sort(kids, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local out = {}
	for _, c in ipairs(kids) do
		if c.Text ~= "" then
			out[#out + 1] = c.Text
		elseif SmokeCommon.IconOn(c) == "arrow" then
			out[#out + 1] = "->"
		end
	end
	return table.concat(out, " ")
end

-- the labels under root that carry DeviceWords' mark
local function markedUnder(root)
	local CS = game:GetService("CollectionService")
	local out = {}
	for _, d in ipairs(root and root:GetDescendants() or {}) do
		if d:IsA("TextLabel") and (CS:HasTag(d, TAG) or d:GetAttribute(ATTR) ~= nil) then
			out[#out + 1] = d.Name .. " '" .. d.Text .. "'"
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------------------------
-- server world
----------------------------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local CS = game:GetService("CollectionService")
	local function requireAt(key)
		local inst = K.moduleInstance(key)
		local ok, mod = false, nil
		if inst then
			ok, mod = pcall(require, inst)
		end
		return (ok and type(mod) == "table") and mod or nil
	end
	-- a private plot far from the lobby (no service manages it) -> spot, home, root
	local function privatePlot(index, at)
		local TC = requireAt("shared/TycoonCatalog")
		local HB = requireAt("server/Services/HomeBuilder")
		local root = Instance.new("Folder")
		root.Name = "SmokeHcSigns" .. index
		root.Parent = workspace
		local folder = Instance.new("Folder")
		folder.Name = "Spot_" .. index
		folder.Parent = root
		local spot = { Index = index, PlotCFrame = at, PlotSize = TC.PlotSize, Center = at.Position, Folder = folder }
		local home = HB.PreparePlot(spot)
		return spot, home, root
	end

	S.hc_touch_signs = guarded("hc_touch_signs", function()
		-- the lobby's free gates (SpotService's free lines on LobbyBuilder's nameplates)
		local SS = requireAt("server/Services/SpotService")
		local spots = (K.W and K.W.lobbyInfo and K.W.lobbyInfo.Spots) or {}
		local free, bad = 0, {}
		for i, info in pairs(spots) do
			local sub = info.SubLabel
			local owned = SS and type(SS.GetOwner) == "function" and SS.GetOwner(i) ~= nil
			if sub and not owned then
				free = free + 1
				local marks = markedUnder(info.Nameplate or sub.Parent)
				if sub.Text ~= FREE_LINE or #marks > 0 or CS:HasTag(sub, TAG) then
					bad[#bad + 1] = fmt("spot %s: '%s'%s", tostring(i), sub.Text, (#marks > 0 or CS:HasTag(sub, TAG)) and " (marked)" or "")
				end
			end
		end
		T.check(free >= 1, "touch signs: (setup) the lobby has free gates", tostring(free))
		T.check(#bad == 0, "touch signs: every free gate's nameplate reads 'Claim it at the gate' on every device (no DeviceWords mark)",
			table.concat(bad, "; "))

		local HB = requireAt("server/Services/HomeBuilder")
		local TC = requireAt("shared/TycoonCatalog")
		if not T.check(HB and TC and type(HB.PreparePlot) == "function" and type(HB.BuildStationModel) == "function",
			"touch signs: (setup) HomeBuilder and TycoonCatalog") then
			return
		end
		-- the FREE HOME board beside a free plot's gate
		local _, _, root = privatePlot(88, CFrame.new(-4200, 300, -4000))
		local board = root:FindFirstChild("ClaimGui", true)
		local info = board and board:FindFirstChild("Info", true)
		local marks = markedUnder(board)
		T.check(info ~= nil and info.Text == FREE_LINE and #marks == 0, "touch signs: the FREE HOME board reads 'Claim it at the gate', unmarked",
			(info and info.Text or "no ClaimGui Info") .. " " .. table.concat(marks, ", "))
		root:Destroy()
		-- the Food Machine's sign at every level
		local misses = {}
		local kitchen = TC.Get("Kitchen")
		for level = 1, (kitchen and kitchen.MaxLevel or 1) do
			local okM, m = pcall(HB.BuildStationModel, "Kitchen", level)
			local sign = okM and m and m:FindFirstChild("MachineSign", true)
			local row = sign and sign:FindFirstChild("Info", true)
			local words = shownWords(row)
			local left = markedUnder(sign)
			if words ~= MACHINE_LINE or #left > 0 then
				misses[#misses + 1] = fmt("level %d: '%s'%s", level, tostring(words), #left > 0 and (" marked " .. table.concat(left, ", ")) or "")
			end
			if okM and typeof(m) == "Instance" then
				m:Destroy()
			end
		end
		T.check(kitchen ~= nil and #misses == 0, "touch signs: the Food Machine sign reads 'Berries -> XP' at every level, unmarked",
			table.concat(misses, "; "))
		-- no label anywhere in the world carries the mark (DeviceWords.Mark stays in the module for a future sign)
		local tagged = CS:GetTagged(TAG)
		local attr = {}
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("TextLabel") and d:GetAttribute(ATTR) ~= nil then
				attr[#attr + 1] = d:GetFullName()
			end
		end
		T.check(#tagged == 0 and #attr == 0, "touch signs: no world sign is marked (no NC_DeviceWords tag, no DeviceText attribute)",
			fmt("%d tagged, %d with the attribute: %s", #tagged, #attr, table.concat(attr, "; "):sub(1, 400)))
		K.flushErrors("hc_touch_signs")
	end)

	S.hc_c54_sign_arrows = guarded("hc_c54_sign_arrows", function()
		local HB = requireAt("server/Services/HomeBuilder")
		local TC = requireAt("shared/TycoonCatalog")
		local Theme = requireAt("shared/Theme")
		if not T.check(HB and TC and Theme and type(HB.SetPads) == "function" and type(TC.AvailablePads) == "function" and type(Theme.Measure) == "function",
			"sign arrows: (setup) HomeBuilder, TycoonCatalog, Theme") then
			return
		end
		-- the width a text draws at in Roblox (SmokeCommon.RealWidth: the stand-in font's real advances; the mock's
		-- Theme.Measure keeps a spare that is not drawn)
		local function measure(text, role, size)
			local w = SmokeCommon.RealWidth(text, size, Theme.Fonts[role] or Theme.Fonts.Body)
			if w then
				return w
			end
			local ok, v = pcall(Theme.Measure, text, role, size)
			return (ok and typeof(v) == "Vector2") and math.ceil(v.X) or 0
		end
		-- a label's width as HomeBuilder lays it out (labelW): a fixed box its own width, else its text in its role plus
		-- its UIPadding
		local function labelW(label)
			if label.AutomaticSize == Enum.AutomaticSize.None then
				return label.Size.X.Offset
			end
			local pad = label:FindFirstChildOfClass("UIPadding")
			local padW = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
			return (label.Text == "" and 0 or measure(label.Text, label:GetAttribute("FontRole") or "Body", label.TextSize)) + padW
		end
		local function rowW(row)
			local layout = row:FindFirstChildOfClass("UIListLayout")
			local gap = layout and layout.Padding.Offset or 0
			local w, n = 0, 0
			for _, c in ipairs(row:GetChildren()) do
				if c:IsA("TextLabel") then
					w = w + labelW(c) + ((n > 0) and gap or 0)
					n = n + 1
				end
			end
			return w
		end
		local function arrowsIn(root)
			local n = 0
			for _, d in ipairs(root and root:GetDescendants() or {}) do
				if d:IsA("TextLabel") and SmokeCommon.IconOn(d) == "arrow" then
					n = n + 1
				end
			end
			return n
		end
		local function typed(root)
			local out = {}
			for _, d in ipairs(root and root:GetDescendants() or {}) do
				if d:IsA("TextLabel") and d.Text:find("->", 1, true) then
					out[#out + 1] = d.Name .. " '" .. d.Text .. "'"
				end
			end
			return out
		end

		local spot, home, root = privatePlot(92, CFrame.new(-4600, 300, -4000))
		-- two yards: every station at level 1 (the upgrade signs "Lv 1 -> 2"), and every station one short of its top with
		-- the house at the top (the Prestige pad: "0 -> 1 star")
		local low, high = { Stations = {}, Prestige = 0 }, { Stations = {}, Prestige = 0 }
		for _, def in ipairs(TC.Stations or {}) do
			if def.Kind ~= "Prestige" and not def.ComingSoon then
				low.Stations[def.Id] = 1
				high.Stations[def.Id] = (def.Kind == "House") and def.MaxLevel or math.max(1, def.MaxLevel - 1)
			end
		end
		local arrowed, plain, problems, seenPrestige = 0, 0, {}, false
		for _, state in ipairs({ low, high }) do
			local pads = TC.AvailablePads(state)
			local list = {}
			for _, pad in ipairs(pads) do
				local copy = {}
				for k, v in pairs(pad) do
					copy[k] = v
				end
				-- the Prestige pad's sign shows its level line once it is unlocked
				if copy.StationId == "Prestige" then
					copy.Locked = nil
				end
				list[#list + 1] = copy
			end
			HB.SetPads(spot, list)
			local padFolder = home and home:FindFirstChild("Pads")
			for _, pad in ipairs(list) do
				local m = padFolder and padFolder:FindFirstChild("Pad_" .. pad.StationId)
				local gui = m and m:FindFirstChild("PadSign", true)
				local locked = pad.Locked ~= nil and pad.Locked ~= ""
				local levelText = tostring(pad.LevelText or "")
				local cur, nxt = levelText:match("^(.-) %-> (.+)$")
				if not gui then
					problems[#problems + 1] = pad.StationId .. ": no PadSign"
				elseif locked or not cur then
					plain = plain + 1
					if arrowsIn(gui) > 0 then
						problems[#problems + 1] = pad.StationId .. ": an arrow on a sign with no level line ('" .. (locked and tostring(pad.Locked) or levelText) .. "')"
					end
				else
					arrowed = arrowed + 1
					seenPrestige = seenPrestige or pad.StationId == "Prestige"
					local row = gui:FindFirstChild("InfoRow", true)
					local lv = row and row:FindFirstChild("LevelLabel")
					local arrow = row and row:FindFirstChild("Arrow")
					local nx = row and row:FindFirstChild("NextLabel")
					local price = row and row:FindFirstChild("PriceLabel")
					local left = typed(gui)
					if not (lv and arrow and nx and price) then
						problems[#problems + 1] = fmt("%s: InfoRow %s / %s / %s / %s", pad.StationId, tostring(lv and lv.Text), arrow and "Arrow" or "no Arrow",
							tostring(nx and nx.Text), tostring(price and price.Text))
					elseif SmokeCommon.IconOn(arrow) ~= "arrow" or arrow.Text ~= "" then
						problems[#problems + 1] = pad.StationId .. ": the Arrow hosts " .. tostring(SmokeCommon.IconOn(arrow)) .. " ('" .. arrow.Text .. "')"
					elseif not (lv.LayoutOrder < arrow.LayoutOrder and arrow.LayoutOrder < nx.LayoutOrder and nx.LayoutOrder < price.LayoutOrder) then
						problems[#problems + 1] = pad.StationId .. ": not in the order LevelLabel, Arrow, NextLabel, PriceLabel"
					elseif lv.Text ~= cur or nx.Text ~= nxt then
						problems[#problems + 1] = fmt("%s: reads '%s' [arrow] '%s', want '%s' [arrow] '%s'", pad.StationId, lv.Text, nx.Text, cur, nxt)
					elseif #left > 0 then
						problems[#problems + 1] = pad.StationId .. ": a typed arrow left: " .. table.concat(left, ", ")
					else
						-- the row as wide as the typed one was (HomeBuilder's old row: the level text, 10 px, the price)
						local was = measure(levelText, "Body", lv.TextSize) + 10 + labelW(price)
						local now = rowW(row)
						if math.abs(now - was) > 4 then
							problems[#problems + 1] = fmt("%s: the row is %d px, the typed arrow's was %d px", pad.StationId, now, was)
						end
					end
				end
			end
		end
		T.check(arrowed >= 5 and seenPrestige, "sign arrows: (setup) upgrade signs with a level line, the Prestige pad among them",
			fmt("%d with a level line, %d without, Prestige %s", arrowed, plain, tostring(seenPrestige)))
		T.check(#problems == 0, "sign arrows: every pad sign's level line shows the kit's pixel arrow (LevelLabel, Arrow, NextLabel; no '->'; the words kept; the row within 4 px of the typed one's width); no arrow on a Build or locked sign",
			table.concat(problems, "; "):sub(1, 900))
		root:Destroy()

		-- the Food Machine's sign at every level: "Berries", the arrow, "XP" in one row
		local misses = {}
		local kitchen = TC.Get("Kitchen")
		for level = 1, (kitchen and kitchen.MaxLevel or 1) do
			local okM, m = pcall(HB.BuildStationModel, "Kitchen", level)
			local sign = okM and m and m:FindFirstChild("MachineSign", true)
			local row = sign and sign:FindFirstChild("Info", true)
			local left = typed(sign)
			if not (row and row:IsA("Frame") and arrowsIn(row) == 1 and shownWords(row) == MACHINE_LINE and #left == 0) then
				misses[#misses + 1] = fmt("level %d: %s '%s'%s", level, row and row.ClassName or "no Info", tostring(shownWords(row)),
					#left > 0 and (" typed: " .. table.concat(left, ", ")) or "")
			end
			if okM and typeof(m) == "Instance" then
				m:Destroy()
			end
		end
		T.check(kitchen ~= nil and #misses == 0, "sign arrows: the Food Machine sign's Info row reads 'Berries', the kit's arrow, 'XP' at every level (no typed '->')",
			table.concat(misses, "; "))
		K.flushErrors("hc_c54_sign_arrows")
	end)
	return S
end

----------------------------------------------------------------------------------------------------------------------
-- client world
----------------------------------------------------------------------------------------------------------------------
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
	return req(ROOTS["client"] .. "/" .. path)
end
local function server(path)
	return req(ROOTS["server"] .. "/" .. path)
end
local function find(root, name)
	if not root then
		return nil
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d.Name == name then
			return d
		end
	end
	return nil
end

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local LocalPlayer = game:GetService("Players").LocalPlayer
	local function device(touch, keyboard, gamepad)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = touch, keyboard, keyboard, gamepad
	end
	local function tapped(kind)
		Mock.FireSignal(UIS, "LastInputTypeChanged", Enum.UserInputType[kind])
		KC.advance(0.2)
	end

	S.hc_touch_signs_client = guarded("hc_touch_signs_client", function()
		local LB = server("Services/LobbyBuilder")
		local HB = server("Services/HomeBuilder")
		local TC = shared("TycoonCatalog")
		if not T.check(LB and HB and TC and type(LB.Build) == "function", "touch signs client: (setup) LobbyBuilder, HomeBuilder, TycoonCatalog") then
			return
		end
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		local before = {}
		for _, c in ipairs(workspace:GetChildren()) do
			before[c] = true
		end
		-- the server's signs, built as the server builds them (the free lines written as SpotService writes them: the
		-- server half checks SpotService's own words), the nameplate cloned as a client has it
		local context = Mock.Context
		Mock.Context = "server"
		local okB, built = pcall(function()
			local lobby = LB.Build()
			local spot = type(lobby) == "table" and type(lobby.Spots) == "table" and lobby.Spots[1] or nil
			if spot and spot.NameLabel and spot.SubLabel then
				spot.NameLabel.Text, spot.SubLabel.Text = "Free home", FREE_LINE
			end
			local plate = spot and spot.Nameplate and spot.Nameplate:Clone() or nil
			local folder = Instance.new("Folder")
			folder.Name = "Spot_89"
			local cf = CFrame.new(-4400, 300, -4400)
			HB.PreparePlot({ Index = 89, PlotCFrame = cf, PlotSize = TC.PlotSize, Center = cf.Position, Folder = folder })
			local m = HB.BuildStationModel("Kitchen", 1)
			return { Nameplate = plate, Folder = folder, Machine = m }
		end)
		Mock.Context = context
		for _, c in ipairs(workspace:GetChildren()) do
			if not before[c] and not c:IsA("Camera") and not c:IsA("Terrain") then
				c:Destroy()
			end
		end
		KC.advance(0.3)
		if not T.check(okB and built and built.Nameplate and built.Machine, "touch signs client: (setup) the free gate's nameplate, the FREE HOME board, the Food Machine sign",
			tostring(okB and "" or built)) then
			return
		end
		local anchor = Instance.new("Part")
		anchor.Name = "HcSignsAnchor"
		anchor.Anchored = true
		anchor.Position = Vector3.new(0, 300, 0)
		anchor.Parent = workspace
		local np = built.Nameplate
		np.Adornee = anchor
		np.Parent = anchor
		built.Folder.Parent = workspace
		built.Machine.Parent = workspace
		local signs = {
			{ "the free gate's nameplate", np, find(np, "SubLabel"), FREE_LINE },
			{ "the FREE HOME board", find(built.Folder, "ClaimGui"), find(find(built.Folder, "ClaimGui"), "Info"), FREE_LINE },
			{ "the Food Machine sign", find(built.Machine, "MachineSign"), find(find(built.Machine, "MachineSign"), "Info"), MACHINE_LINE },
		}
		-- every box's Size and every label's text and TextSize under a sign
		local function snapshot(root)
			local out = {}
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("GuiObject") then
					out[#out + 1] = d.Name .. "=" .. tostring(d.Size) .. (d:IsA("TextLabel") and ("|" .. d.Text .. "|" .. d.TextSize) or "")
				end
			end
			if root:IsA("LayerCollector") then
				out[#out + 1] = "gui=" .. tostring(root.Size)
			end
			return table.concat(out, ";")
		end
		local ok, err = pcall(function()
			Mock.SetViewport(1280, 720)
			device(false, true, false)
			tapped("Keyboard")
			KC.advance(0.3)
			local asBuilt = {}
			for i, s in ipairs(signs) do
				if not T.check(s[2] ~= nil and s[3] ~= nil, "touch signs client: (setup) " .. s[1]) then
					return
				end
				asBuilt[i] = snapshot(s[2])
				T.check(shownWords(s[3]) == s[4], "touch signs client: on a keyboard " .. s[1] .. " reads '" .. s[4] .. "'", tostring(shownWords(s[3])))
			end
			for _, view in ipairs({ { 360, 640, true, "a 360x640 touch phone" }, { 1280, 720, false, "a keyboard again" } }) do
				Mock.SetViewport(view[1], view[2])
				device(view[3], not view[3], false)
				tapped(view[3] and "Touch" or "Keyboard")
				KC.advance(0.5)
				for i, s in ipairs(signs) do
					local tag = fmt("touch signs client: on %s %s", view[4], s[1])
					local marks = markedUnder(s[2])
					T.check(shownWords(s[3]) == s[4] and #marks == 0, tag .. " reads '" .. s[4] .. "', unmarked", tostring(shownWords(s[3])) .. " " .. table.concat(marks, ", "))
					T.check(snapshot(s[2]) == asBuilt[i], tag .. " is as the server built it (no DeviceWords resize: sizes and text sizes)")
					local label = s[3]
					if label:IsA("TextLabel") then
						T.check(label.TextBounds.X <= label.AbsoluteSize.X + 1, tag .. ": its line is whole in its box",
							fmt("%.0f px of text in a %.0f px box", label.TextBounds.X, label.AbsoluteSize.X))
					end
				end
				if view[3] then
					local plate = find(np, "Plate")
					local pw = plate and plate.AbsoluteSize.X or math.huge
					T.check(pw <= view[1] - 24 + 0.5, fmt("touch signs client: on %s the nameplate keeps 12 px clear of each screen side", view[4]),
						fmt("plate %.0f px on a %d px screen", pw, view[1]))
				end
			end
		end)
		anchor:Destroy()
		built.Folder:Destroy()
		built.Machine:Destroy()
		Mock.SetViewport(old[1], old[2])
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = old[3], old[4], old[5], old[6]
		tapped("Keyboard")
		T.check(ok, "touch signs client: the checks ran", tostring(err))
		KC.flushErrors("hc_touch_signs_client")
	end)

	S.hc_touch_words = guarded("hc_touch_words", function()
		local DW = shared("DeviceWords")
		local CloudUI = client("UI/CloudUI")
		if not T.check(DW and type(DW.Text) == "function" and CloudUI and type(CloudUI.PromptWords) == "function", "touch words: (setup) DeviceWords, CloudUI") then
			return
		end
		local function touch(text)
			return (DW.Text(text, "touch"))
		end
		-- the server's toasts and lines as written (keyboard words) -> what a phone reads
		local LINES = {
			{ "Press E at the gate to claim this home!", "Tap at the gate to claim this home!" },
			{ "Pick a free home: press E at its gate!", "Pick a free home: tap at its gate!" },
			{ "Welcome back! Press E at your gate (#3).", "Welcome back! Tap at your gate (#3)." },
			{ "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash", "Champion Ring, round 1: Obsidian Phoenix!" },
			{ "Duel vs Bob! F = target, E = element, Q = special, Shift = dash", "Duel vs Bob!" },
			{ "Pick a chest: walk to one and press E", "Pick a chest: walk to one and tap it" },
			{ "The Kitchen is now the Food Machine: press E at it to feed your pets", "The Kitchen is now the Food Machine: tap it to feed your pets" },
			{ "The Gym is now the Training Place: press E at it to train a pet", "The Gym is now the Training Place: tap it to train a pet" },
			{ "Press E on a pet bed", "Tap on a pet bed" },
			{ "Press E at the Training Place", "Tap at the Training Place" },
		}
		local wrong = {}
		for _, l in ipairs(LINES) do
			local got = touch(l[1])
			if got ~= l[2] then
				wrong[#wrong + 1] = "'" .. got .. "' (want '" .. l[2] .. "')"
			end
		end
		T.check(#wrong == 0, "touch words: a phone reads the short words ('tap', no key list, what to tap)", table.concat(wrong, " || "))
		-- the lines of the shared modules, found by a piece of their keyboard words
		local Steps, ND, UN = shared("TutorialSteps"), shared("NpcDialog"), shared("UpdateNotes")
		local all = {}
		for _, st in ipairs(Steps and Steps.Steps or {}) do
			all[#all + 1] = st.Text
			all[#all + 1] = st.Hint
		end
		for _, npc in ipairs(ND and ND.Npcs or {}) do
			for _, line in ipairs(npc.Lines or {}) do
				all[#all + 1] = line
			end
		end
		for _, note in ipairs(UN and UN.Notes or {}) do
			for _, line in ipairs(note.Lines or {}) do
				all[#all + 1] = line
			end
		end
		local function lineWith(piece)
			for _, line in ipairs(all) do
				if type(line) == "string" and line:find(piece, 1, true) then
					return line
				end
			end
			return nil
		end
		local MODULE = {
			{ "golden arrow to a free gate and press E", "to a free gate and tap to make it yours." },
			{ "Walk up to a free gate and press E.", "Walk up to a free gate and tap Claim Home." },
			{ "Walk in and press E there!", "Walk in and tap Claim Home!" },
			{ "F picks who, and Shift makes your pet dash", "TARGET picks the enemy, DASH dodges." },
			{ "Hold Shift to run (the RUN button on phones; Ctrl in a battle)", "Hold RUN to run." },
			{ "Press Q to dash (DASH on phones)", "Tap DASH to dash." },
		}
		wrong = {}
		for _, m in ipairs(MODULE) do
			local line = lineWith(m[1])
			if not line then
				wrong[#wrong + 1] = "no line with '" .. m[1] .. "'"
			elseif not touch(line):find(m[2], 1, true) then
				wrong[#wrong + 1] = "'" .. touch(line) .. "' (want '" .. m[2] .. "')"
			end
		end
		T.check(Steps and ND and UN and #wrong == 0, "touch words: the tutorial, NPC and update-note lines read the short words on a phone", table.concat(wrong, " || "))
		local hint = lineWith("Press E at a free gate")
		T.check(hint ~= nil and touch(hint) == "Tap at a free gate", "touch words: the claim step's objective reads 'Tap at a free gate'", tostring(hint and touch(hint)))
		-- (design review 19) no line ends a clause on a bare "tap" ("walk to one and tap", "Walk in and tap there!")
		local bare = {}
		local function isBare(text)
			return text:find("%f[%a][Tt]ap%s*[%.!%?,;:%)]") ~= nil or text:find("%f[%a][Tt]ap%s*$") ~= nil or text:find("%f[%a][Tt]ap there") ~= nil
		end
		for _, line in ipairs(all) do
			if type(line) == "string" and isBare(touch(line)) then
				bare[#bare + 1] = touch(line)
			end
		end
		for _, l in ipairs(LINES) do
			if isBare(touch(l[1])) then
				bare[#bare + 1] = touch(l[1])
			end
		end
		T.check(#bare == 0, "touch words: no line ends a clause on a bare 'tap' on a phone", table.concat(bare, " || "))
		-- the keyboard keeps its words, a gamepad reads "press X" (the key list kept: the pad has those buttons)
		local kb = {}
		for _, l in ipairs(LINES) do
			if (DW.Text(l[1], "keyboard")) ~= l[1] then
				kb[#kb + 1] = l[1]
			end
		end
		T.check(#kb == 0, "touch words: a keyboard reads every line as written", table.concat(kb, " || "))
		T.check(DW.Text("Press E at the gate to claim this home!", "gamepad") == "Press X at the gate to claim this home!"
			and DW.Text("The Kitchen is now the Food Machine: press E at it to feed your pets", "gamepad") == "The Kitchen is now the Food Machine: press X at it to feed your pets",
			"touch words: a gamepad reads 'press X'", tostring(DW.Text("The Kitchen is now the Food Machine: press E at it to feed your pets", "gamepad")))
		-- the prompt words on a touch screen
		local old = { UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		device(true, false, false)
		tapped("Touch")
		local a, b, c = CloudUI.PromptWords(true), CloudUI.PromptWords(false), type(CloudUI.DeviceText) == "function" and CloudUI.DeviceText("press E") or nil
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = old[1], old[2], old[3], old[4]
		tapped("Keyboard")
		T.check(a == "Tap" and b == "tap" and c == "tap", "touch words: a phone's prompt words are 'Tap' / 'tap'", fmt("%s / %s / %s", tostring(a), tostring(b), tostring(c)))
		KC.flushErrors("hc_touch_words")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C56: the lobby board's footer
	----------------------------------------------------------------------------------------------------------------
	S.hc_c56_footer_words = guarded("hc_c56_footer_words", function()
		local LC = client("Controllers/LeaderboardController")
		local Config = shared("Config")
		if not T.check(LC and type(LC.SetPage) == "function" and type(LC._S) == "table" and Config, "footer words: (setup) LeaderboardController and its _S") then
			return
		end
		local CS = game:GetService("CollectionService")
		local faceTag = (Config.Tags and Config.Tags.LeaderboardFace) or "NC_LeaderboardFace"
		-- a cold controller (smoke_lb_ui.lua G.cold) and a board of our own
		local function cold()
			local st = LC._S
			local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			for _, g in ipairs(pg and pg:GetChildren() or {}) do
				if g.Name == "LobbyLeaderboard" and g:IsA("SurfaceGui") then
					g:Destroy()
				end
			end
			if st.Gui then
				pcall(function()
					st.Gui:Destroy()
				end)
			end
			st.Gui, st.Face, st.Ui, st.State, st.Page, st.Icon = nil, nil, nil, nil, nil, nil
			st.Heads, st.HeadCount, st.TurnAt = {}, 0, 0
		end
		cold()
		local model = Instance.new("Model")
		model.Name = "LobbyLeaderboard"
		local face = Instance.new("Part")
		face.Name = "Face"
		face.Size = Vector3.new(16, 13, 0.4)
		face.Anchored = true
		face.CFrame = CFrame.new(60, 9.5, -43.5)
		CS:AddTag(face, faceTag)
		face.Parent = model
		model.Parent = workspace
		KC.advance(0.6)
		local ok, err = pcall(function()
			local function state(nextIn)
				local now = workspace:GetServerTimeNow()
				local rows = {}
				for i = 1, 10 do
					rows[i] = { UserId = 975000 + i, Name = "Climber" .. i, Value = 5000 - i * 100 }
				end
				return {
					Stats = { Trophies = { Top = rows, You = { Rank = 37, Value = 1240 } }, Pets = { Top = rows, You = { Rank = 5, Value = 31 } },
						Ring = { Top = {}, You = { Rank = nil, Value = 0 } } },
					Scope = "Global", NextAt = nextIn and (now + nextIn) or nil, UpdatedAt = now,
				}
			end
			local function footer()
				local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
				local gui = pg and pg:FindFirstChild("LobbyLeaderboard")
				return find(gui, "Footer"), gui
			end
			local DOT = "\194\183"
			for _, case in ipairs({
				{ 192, "^New scores in %d+:%d%d " .. DOT .. " next page in %d+:%d%d, or tap a tab$", "New scores in 3:12 " .. DOT .. " next page in 0:15, or tap a tab" },
				{ nil, "^Next page in %d+:%d%d, or tap a tab$", "Next page in 0:15, or tap a tab" },
			}) do
				KC.toClient("LeaderboardState", state(case[1]))
				LC.SetPage("Trophies")
				KC.advance(0.3)
				local label, gui = footer()
				local text = label and label.Text or ""
				local what = case[1] and "the footer" or "the footer with no refresh clock"
				T.check(text:find(case[2]) ~= nil, "footer words: " .. what .. " reads '" .. case[3] .. "' (each clock named)", text)
				T.check(not text:find("turns", 1, true) and not text:find("Refreshes", 1, true), "footer words: " .. what .. " says neither 'it turns' nor 'Refreshes'", text)
				if label and gui then
					-- the width the line draws at in Roblox (RedoGeom's real font widths: the mock's own measure keeps a spare that
					-- wraps even the old footer, which the render shows on one line)
					local Theme = shared("Theme")
					local canvas = face.Size.X * (gui.PixelsPerStud or 50)
					local tw = (type(RedoGeom) == "table" and Theme) and RedoGeom.realWidth(text, label.TextSize, Theme.FontOf(label)) or label.TextBounds.X
					local air = (canvas - tw) / 2
					T.check(tw <= label.Size.X.Offset - 2 and air >= 20, "footer words: " .. what .. " is one line with 20 px or more clear of each side of the canvas",
						fmt("%.0f px of text at %d px in a %d px box on a %.0f px canvas: %.0f px a side", tw, label.TextSize, label.Size.X.Offset, canvas, air))
				end
			end
		end)
		model:Destroy()
		cold()
		KC.advance(0.3)
		T.check(ok, "footer words: the checks ran", tostring(err))
		KC.flushErrors("hc_c56_footer_words")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C55: the Daily and Play time tiles
	----------------------------------------------------------------------------------------------------------------
	S.hc_c55_time_format = guarded("hc_c55_time_format", function()
		local DC = (KC.M and KC.M.DailyController) or client("Controllers/DailyController")
		if not T.check(DC and type(DC.TierCountdown) == "function" and type(DC.Open) == "function", "time format: (setup) DailyController") then
			return
		end
		-- the pure format
		T.check(type(DC.ClockText) == "function", "time format: DailyController.ClockText(seconds) exists (the countdown's one format)")
		if type(DC.ClockText) == "function" then
			local want = { { 780, "13m" }, { 2580, "43m" }, { 4380, "1h 13m" }, { 7980, "2h 13m" }, { 45, "45s" }, { 1, "1s" }, { 59, "59s" }, { 60, "1m" },
				{ 61, "2m" }, { 3540, "59m" }, { 3541, "1h 0m" }, { 3599, "1h 0m" }, { 3600, "1h 0m" }, { 3601, "1h 1m" } }
			local bad = {}
			for _, w in ipairs(want) do
				local okC, got = pcall(DC.ClockText, w[1])
				if not okC or got ~= w[2] then
					bad[#bad + 1] = fmt("%d s -> '%s' (want '%s')", w[1], tostring(got), w[2])
				end
			end
			T.check(#bad == 0, "time format: ClockText reads like the tier names ('13m', '1h 13m', '45s'; whole minutes rounded up, 59:01 -> '1h 0m')",
				table.concat(bad, "; "))
		end
		-- TierCountdown on a payload: 47 min played (the 60 / 90 / 120 / 180 min gifts), then 59:15 played
		local now = 1000000
		local function payload(seconds, days, at)
			local now = at or now
			local tiers = {
				{ Min = 10, Kind = "Cash", Amount = 200, Claimed = true, Ready = false },
				{ Min = 20, Kind = "Tokens", Amount = 40, Claimed = true, Ready = false },
				{ Min = 30, Kind = "Cash", Amount = 600, Claimed = false, Ready = true },
				{ Min = 60, Kind = "Gems", Amount = 10, Claimed = false, Ready = false },
				{ Min = 90, Kind = "Tokens", Amount = 150, Claimed = false, Ready = false },
				{ Min = 120, Kind = "Berries", Claimed = false, Ready = false },
				{ Min = 180, Kind = "Gems", Amount = 25, Claimed = false, Ready = false },
			}
			return {
				Loading = false, Streak = 3, Paid = 3, Weeks = 1, Pet = false, ReadyAt = now - 1, KeepUntil = now + 28 * 3600,
				Cell = 4, Vip = false, StepBack = 0, Days = days, ServerNow = now, StaleAt = 0, Unlock = { Need = 600, Left = 0 },
				Play = { Seconds = seconds, DayEnds = now + 5 * 3600, Active = true, Tiers = tiers },
			}
		end
		local days = {
			{ Kind = "Cash", Amount = 400, Claimed = true, Today = false },
			{ Kind = "Tokens", Amount = 50, Claimed = true, Today = false },
			{ Kind = "Gems", Amount = 25, Claimed = true, Today = false },
			{ Kind = "Cash", Amount = 1450, Claimed = false, Today = true },
			{ Kind = "Tokens", Amount = 250, Claimed = false, Today = false },
			{ Kind = "Gems", Amount = 25, Claimed = false, Today = false },
			{ Kind = "Pet", PetId = "week_wisp", Claimed = false, Today = false },
		}
		local st = payload(47 * 60, days)
		local function cd(i, s, at)
			local okC, v = pcall(DC.TierCountdown, i, s or st, at or now)
			return okC and v or ("error: " .. tostring(v))
		end
		T.check(cd(4) == "13m" and cd(5) == "43m" and cd(6) == "1h 13m" and cd(7) == "2h 13m",
			"time format: the Play time countdowns read '13m', '43m', '1h 13m', '2h 13m' at 47 min played", fmt("%s, %s, %s, %s", cd(4), cd(5), cd(6), cd(7)))
		local late = payload(59 * 60 + 15, days)
		T.check(cd(4, late) == "45s", "time format: 45 s before the 60 min gift reads '45s'", cd(4, late))

		-- the window: every box with a countdown keeps its clock mark; the claimed Tokens / Gems days their coin / gem mark
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local function box(o)
			return o.AbsolutePosition.X, o.AbsolutePosition.Y, o.AbsoluteSize.X, o.AbsoluteSize.Y
		end
		local function inside(o, outer)
			local x, y, w, h = box(o)
			local X, Y, W, H = box(outer)
			return x >= X - 1 and y >= Y - 1 and x + w <= X + W + 1 and y + h <= Y + H + 1
		end
		-- (smoke_redo_daily_ui.lua H.realMeasure) TextService measures with the real font widths meanwhile, so the window picks
		-- what Roblox would (the mock's own widths are narrower: "1h 13m" kept its mark there while the render dropped it)
		local real = type(RedoGeom) == "table" and type(RedoGeom.realWidth) == "function"
		game:GetService("TextService")
		local methods = Mock.Classes.TextService.methods
		local oldMeasure = methods.GetTextSize
		if real then
			methods.GetTextSize = function(_, text, size, font, frame)
				local w = RedoGeom.realWidth(text, size, font)
				local limit = (typeof(frame) == "Vector2" and frame.X > 0) and frame.X or math.huge
				if w <= limit then
					return Vector2.new(w, size)
				end
				return Vector2.new(limit, 2 * size)
			end
		end
		local function inkW(label)
			if real then
				local s = label.AbsoluteSize.X / math.max(1, label.Size.X.Offset)
				return RedoGeom.realWidth(label.Text, label.TextSize, shared("Theme").FontOf(label)) * s
			end
			return label.TextBounds.X
		end
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		local ok, err = pcall(function()
			T.check(real, "time format: (setup) RedoGeom's real font widths (smoke_redo_geom.lua)")
			for _, view in ipairs({ { 1280, 720, false }, { 390, 844, true } }) do
				Mock.SetViewport(view[1], view[2])
				device(view[3], not view[3], false)
				tapped(view[3] and "Touch" or "Keyboard")
				KC.advance(0.5)
				local tag = fmt("time format %dx%d", view[1], view[2])
				KC.toClient("DailyState", payload(47 * 60, days, workspace:GetServerTimeNow()))
				KC.advance(0.05)
				DC.Close()
				KC.advance(0.2)
				DC.Open({ Tab = "Play" })
				KC.advance(1.2)
				local gui = pg:FindFirstChild("NimbusDaily")
				local tiers = find(gui, "Tiers")
				local counted, problems, sizes = 0, {}, {}
				for i = 1, 7 do
					local tier = find(tiers, "Tier" .. i)
					local clock = find(tier, "Clock")
					local glyph = find(tier, "ClockGlyph")
					if tier and clock and KC.isShown(clock) and clock.Text ~= "" then
						counted = counted + 1
						local icon = glyph and glyph:FindFirstChild("Icon")
						local px = icon and icon.Size.X.Offset or 0
						if icon then
							sizes[px] = true
						end
						if not (glyph and KC.isShown(glyph) and icon) then
							problems[#problems + 1] = fmt("Tier%d '%s': no clock mark", i, clock.Text)
						elseif px < 9 or px % 9 ~= 0 then
							problems[#problems + 1] = fmt("Tier%d '%s': the mark draws %d px (a PixelIcon is a multiple of 9)", i, clock.Text, px)
						else
							local tw = inkW(clock)
							local textL = clock.AbsolutePosition.X + (clock.AbsoluteSize.X - tw) / 2
							local textR = textL + tw
							local ix, _, iw = box(icon)
							if not (inside(icon, tier) and inside(clock, tier)) or textL < ix + iw - 0.5 or textR > tier.AbsolutePosition.X + tier.AbsoluteSize.X then
								problems[#problems + 1] = fmt("Tier%d '%s': mark %.0f..%.0f, text %.0f..%.0f, box %.0f..%.0f", i, clock.Text, ix, ix + iw, textL, textR,
									tier.AbsolutePosition.X, tier.AbsolutePosition.X + tier.AbsoluteSize.X)
							end
						end
					end
				end
				T.check(counted >= 4, tag .. ": (setup) the boxes with a countdown", tostring(counted))
				T.check(#problems == 0, tag .. ": every countdown keeps its clock mark (a whole PixelIcon size), beside its text, both inside the box", table.concat(problems, "; "))
				local list = {}
				for px in pairs(sizes) do
					list[#list + 1] = tostring(px)
				end
				T.check(#list <= 1, tag .. ": the row's clock marks are one size", table.concat(list, ", "))
				-- the Daily page: claimed days
				DC.Close()
				KC.advance(0.2)
				DC.Open({ Tab = "Daily" })
				KC.advance(1.2)
				gui = pg:FindFirstChild("NimbusDaily")
				local cells = find(gui, "Cells")
				local function lead(i)
					local amount = find(find(cells, "Cell" .. i), "Amount")
					local icon = amount and amount:FindFirstChild("LeadIcon")
					return icon and icon:GetAttribute("PixelIcon") or nil, amount and amount.Text or "?"
				end
				local c1, t1 = lead(1)
				local c2, t2 = lead(2)
				local c3, t3 = lead(3)
				local c5, t5 = lead(5)
				T.check(c2 == "token" and t2 == "50", tag .. ": a claimed Tokens day shows the token mark (the Cloud Token coin) before '50'", tostring(c2) .. " " .. t2)
				T.check(c3 == "gem" and t3 == "25", tag .. ": a claimed Gems day shows the gem mark before '25'", tostring(c3) .. " " .. t3)
				T.check(c1 == nil and t1 == "$400" and c5 == nil, tag .. ": a claimed Cash day keeps '$400' and an open Tokens day has no mark", fmt("%s %s / %s %s", tostring(c1), t1, tostring(c5), t5))
				DC.Close()
				KC.advance(0.3)
			end
		end)
		pcall(DC.Close)
		methods.GetTextSize = oldMeasure
		Mock.SetViewport(old[1], old[2])
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = old[3], old[4], old[5], old[6]
		tapped("Keyboard")
		KC.advance(0.5)
		T.check(ok, "time format: the window checks ran", tostring(err))
		KC.flushErrors("hc_c55_time_format")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
