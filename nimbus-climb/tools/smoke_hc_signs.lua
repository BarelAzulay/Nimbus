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

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
