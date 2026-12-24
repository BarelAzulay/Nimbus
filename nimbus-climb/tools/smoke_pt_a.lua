-- smoke_pt_a.lua: the playtest of 2026-11-28 (.superpowers/slop-audit/playtest-1128/REPORT.md), group a "toasts and device
-- words" (branch pt-a). Both worlds (ARGS.context picks the half); registered on its own line in tools/smoke.py.
--   pta_toast_lines      C1: a side toast keeps every line. Roblox keeps only the wrapped lines a fixed box has room for
--                        (TextBounds.Y = those lines, TextFits false; the mock's Mock.ClampWrappedLines does the same
--                        here): the toast's text row was built one line tall and sized from that clamped TextBounds, so 38
--                        of 57 live toasts lost their second half. A 70-character toast at 1274x580, 1920x1080, 667x375
--                        and 360x640; the 57 toasts of the live log (studio/toast_log_1274x580.txt) one by one at 1274x580
--                        (keyboard) and 667x375 (touch); a 90-character toast in the column narrowed beside the 360x640
--                        menu tiles: the label fits its text (TextFits), shows it whole (no "..."), and the card holds it.
--                        (review) A 120-character toast there too; the ring's 92-character start toast for a keyboard
--                        whole (the cap was 90); a reward's sparkle off the text of a toast of several lines
--   pta_toast_clear      C7: the toast column draws over no live game panel: a dungeon run card ("NimbusDungeonRun".
--                        "RunCard") under the currency strips, the ring's between-round card ("NimbusBattle".
--                        "NextRoundCard"), a docked window (NeonKit.Dock: the Care, Arena, Dungeon windows) on the right,
--                        and the menu tiles (NimbusMenu "MenuColumn") on a 360x640 phone; every toast still inside the
--                        screen and at least one shown. (review) On phones with their touch keys: (a docked window beside
--                        the menu tiles at 640x360 moved to smoke_hc_dock_o1.lua hc_o1_pta_dock_case, the phone world:
--                        held-calls O1) the real battle HUD between two ring rounds and in a dungeon room at
--                        844x390, 667x375, 640x360, 390x844 and 360x640, the currency strips pinned (a player's full HUD;
--                        the tokens strip alone): where a free spot is left (390x844 between rounds, tokens strip) no toast
--                        on a panel, the fighter and helper cards included; everywhere every toast inside the screen and
--                        none on the between-round card's Leave (those waiting come back once the card goes).
--                        (review 2) A ring fight at 667x375 and 640x360 with its keys shown: the round's start toast and
--                        a level-up toast (three lines) on no battle key (Commands) or touch button (MobileControls),
--                        nor the toasts that waited behind the between-round card, back in the next round's fight; at
--                        844x390 between two rounds a tall toast with no room above the Leave waits alone (the reward
--                        toast above the Leave stays) and comes back after the card. (review 3) The reward toast keeps its
--                        place while the tall toast is sent to wait; a ring round's four toasts (three level-ups and "Round
--                        N won!") in one tick at 844x390, 667x375 and 640x360 with a full HUD, the card before and after
--                        them: once the card has gone each is read 1.5 s or more
--   pta_device_words     C4: DeviceWords.Text per device (keyboard unchanged; touch "tap" (held-calls TOUCHWORDS: was
--                        "tap the button") and the touch
--                        phrases; gamepad "press X"); on a touch-only screen the toasts, the tutorial card's body and
--                        objective, an NPC's lines (and the highlighted key words), the update notes and the loading tips
--                        name no key ("press E", Shift, Ctrl, a lone Q / F); a keyboard screen keeps "press E". (review
--                        2) On a touch-only 360x640 phone every step that names a key opens its card and reads no key
--   pta_device_switch    C4: the words follow the device in use: on a touch laptop (touch + keyboard + mouse) a tap
--                        (LastInputTypeChanged Touch) turns a live toast, a new toast, the tutorial card, an open NPC
--                        dialog and the world signs to touch words, the keyboard (Keyboard) turns them back. (review 2)
--                        A card the player folded stays folded, its body not typed out again
--   pta_world_signs      C4: (held-calls TOUCHWORDS: no real sign is marked now; synthetic marked signs with test-only touch
--                        words longer than the keyboard's keep the resize logic tested) the world signs marked by the
--                        server (DeviceWords.Tag, attribute DeviceText) read touch words
--                        on a phone and fit: a gate nameplate's plate and a pixel tag's card grow by the longer words,
--                        a fixed board's text steps down (never under 14 px); back on a keyboard the sign is as built; a
--                        line the server writes (a claimed gate's owner) stands as written. (review) A sign that leaves
--                        the game is forgotten (DeviceWords._Watched) and put back as built, streamed in again it reads the
--                        device's words; a line laid out after its words were set grows its plate by the overflow only.
--                        (review 2) A gate freed again, laid out by the server after its line, fits its touch words.
--                        (review 3) The real free gate's nameplate (LobbyBuilder, cloned as a client has it) on five
--                        phones and turned back to 360x640: its plate keeps 12 px clear of each screen side, its words fit
--                        at 14 px or more; back on a keyboard it is as the server laid it out
--   pta_sign_marks       C4 (server world; held-calls TOUCHWORDS: was "carry the mark"): the free gates' nameplate line and
--                        the FREE HOME board's line read "Claim it at the gate", the Food Machine sign names no key at
--                        every level, and none of them carries the mark
-- Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input and the mock's clamp are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format
local TAG, ATTR = "NC_DeviceWords", "DeviceText"

----------------------------------------------------------------------------------------------------------------------
-- server world: the marks on the real signs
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

	-- (held-calls TOUCHWORDS) the signs name no key now, one text on every device: nothing on them is marked, so no client
	-- re-words or resizes them (was: each "press E" line carried the mark)
	local function unmarked(label)
		return label ~= nil and not CS:HasTag(label, TAG) and label:GetAttribute(ATTR) == nil
	end
	local function noKey(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("TextLabel") and (d.Text:find("press E", 1, true) or d.Text:find("Press E", 1, true) or not unmarked(d)) then
				out[#out + 1] = d.Name .. " '" .. d.Text .. "'"
			end
		end
		return out
	end

	S.pta_sign_marks = guarded("pta_sign_marks", function()
		-- the lobby's free gates (SpotService: "Free home" / "Claim it at the gate")
		local free, bad = 0, {}
		for _, d in ipairs(workspace:GetDescendants()) do
			if d.Name == "SubLabel" and d:IsA("TextLabel") and d.Text == "Claim it at the gate" then
				free = free + 1
				if not unmarked(d) then
					bad[#bad + 1] = d:GetFullName()
				end
			end
		end
		T.check(free >= 1, "sign marks: (setup) the lobby's free gates read 'Claim it at the gate'", tostring(free))
		T.check(#bad == 0, "sign marks: no free gate's nameplate line is marked (no DeviceWords.Tag, no DeviceText)", table.concat(bad, "; "))

		local HB = requireAt("server/Services/HomeBuilder")
		local TC = requireAt("shared/TycoonCatalog")
		if not T.check(HB and TC and type(HB.PreparePlot) == "function", "sign marks: (setup) HomeBuilder and TycoonCatalog") then
			return
		end
		-- the FREE HOME board beside a free plot's gate (a private plot far from the lobby)
		local root = Instance.new("Folder")
		root.Name = "SmokePtaHomes"
		root.Parent = workspace
		local spotFolder = Instance.new("Folder")
		spotFolder.Name = "Spot_87"
		spotFolder.Parent = root
		local plotCF = CFrame.new(-4000, 300, -4000)
		local ok, err = pcall(HB.PreparePlot, { Index = 87, PlotCFrame = plotCF, PlotSize = TC.PlotSize, Center = plotCF.Position, Folder = spotFolder })
		T.check(ok, "sign marks: (setup) a plot prepares", tostring(err))
		local info = nil
		for _, d in ipairs(spotFolder:GetDescendants()) do
			if d.Name == "Info" and d:IsA("TextLabel") and d:FindFirstAncestor("ClaimGui") then
				info = d
			end
		end
		T.check(info ~= nil and info.Text == "Claim it at the gate" and unmarked(info),
			"sign marks: the FREE HOME board's line reads 'Claim it at the gate', unmarked", info and info.Text or "no ClaimGui Info")
		root:Destroy()
		-- the Food Machine's sign at every level
		if type(HB.BuildStationModel) == "function" and TC.Get("Kitchen") then
			local misses = {}
			for level = 1, TC.Get("Kitchen").MaxLevel do
				local okM, m = pcall(HB.BuildStationModel, "Kitchen", level)
				local sign = okM and m and m:FindFirstChild("MachineSign", true)
				local line = sign and sign:FindFirstChild("Info", true)
				local left = noKey(sign)
				if not line or #left > 0 then
					misses[#misses + 1] = "level " .. level .. ": " .. (line and table.concat(left, ", ") or "no Info")
				end
				if okM and typeof(m) == "Instance" then
					m:Destroy()
				end
			end
			T.check(#misses == 0, "sign marks: the Food Machine sign names no key and is unmarked at every level", table.concat(misses, "; "))
		end
		K.flushErrors("pta_sign_marks")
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
	return ok and mod or nil
end
local function shared(name)
	return req(ROOTS.shared .. "/" .. name)
end
local function client(path)
	return req(ROOTS["client"] .. "/" .. path)
end
local function overlap(a, b)
	return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
end
local function show(r)
	return r and fmt("%.0f,%.0f .. %.0f,%.0f", r.X, r.Y, r.R, r.B) or "nil"
end
local function pg()
	return game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
end
-- an object's box in screen px (the top bar included)
local function rect(obj)
	local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
	local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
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
-- the key words a touch player must not read ("press E", Shift, Ctrl, a lone Q / F)
local function keyWords(text)
	text = tostring(text or "")
	local hits = {}
	if text:find("[Pp]ress E%f[%W]") then
		hits[#hits + 1] = "press E"
	end
	for _, k in ipairs({ "Shift", "Ctrl", "Q", "F" }) do
		if text:find("%f[%w]" .. k .. "%f[%W]") then
			hits[#hits + 1] = k
		end
	end
	return hits
end

-- the 57 side toasts of the live playtest (studio/toast_log_1274x580.txt), in order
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

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")

	-- runs fn(tag) at a screen size and input in the lobby, the toasts cleared before and after
	local function at(w, h, touch, label, fn)
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		KC.advance(9) -- the HUD's layout poll; every earlier toast gone
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		KC.advance(9)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end
	-- (C7 review) at() on a touch phone with its touch RUN / DASH (MobileControls), as a phone boot builds them (this world
	-- booted as a desktop): the column's floor over them is part of a phone's layout
	local function phoneAt(w, h, label, fn)
		at(w, h, true, label, function(tag)
			local MC = client("Controllers/MovementController")
			if MC and MC._TouchButtons then
				MC._TouchButtons(true)
				KC.advance(0.6)
			end
			local ok, err = pcall(fn, tag)
			if MC and MC._TouchButtons then
				MC._TouchButtons(false)
			end
			if not ok then
				error(err, 0)
			end
		end)
	end
	-- the shown toast cards -> { { Card, Label } }
	local function toasts()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		for _, d in ipairs(gui and gui:GetDescendants() or {}) do
			if d.Name == "Toast" and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.Y > 0 then
				out[#out + 1] = { Card = d, Label = d:FindFirstChild("Text") }
			end
		end
		return out
	end
	local function send(list)
		for _, t in ipairs(list) do
			KC.toClient("Notify", t[1], t[2] or "info", t[3] or 6)
			KC.advance(0.15)
		end
		KC.advance(1)
	end
	-- (lane hc-toast33) a B+ slim line (owner decision 39 part 1) shows a form of its text: its card's StripOf is the whole
	local function toastWith(text)
		local found = nil
		for _, t in ipairs(toasts()) do
			if t.Label and (t.Label.Text == text or (t.Card and t.Card:GetAttribute("StripOf") == text)) then
				found = t
			end
		end
		return found
	end
	-- a slim line read as B+ reads it ("the slim line: a whole form, at most 2 lines, no '...'", PLAN_hc-toast33 Flips) -> ok, how
	local function slimWhole(t)
		local lines = tonumber(t.Card:GetAttribute("SlimLines")) or 0
		local text = tostring(t.Label.Text)
		local ok = t.Label.TextFits ~= false and lines >= 1 and lines <= 2 and not text:find("...", 1, true) and not text:find("\226\128\166", 1, true)
		return ok, fmt("slim '%s' %s line(s), TextFits %s", text, tostring(lines), tostring(t.Label.TextFits))
	end
	local FOUR = { { "Magma Cub reached Lv 2!", "good" }, { "Obsidian Phoenix reached Lv 3!", "good" },
		{ "Room 1 cleared! +$155 +5 tokens", "token" }, { "Stormfang reached Lv 2!", "good" } }

	-- (C7 review) the real battle HUD on a phone: a battle sent the way BattleService sends it (BattleState Start / Snapshot /
	-- End), as tools/dump_gui.lua's battle:ring:next<n> and dungeon:run draw it. -> { start, finish(payload) } or nil
	local function petTeam(count, skip)
		local PetCatalog = shared("PetCatalog")
		local out, kinds = {}, {}
		skip = skip or 0
		for _, def in ipairs(PetCatalog and PetCatalog.Pets or {}) do
			local sp = type(def.Special) == "table" and def.Special.Kind or nil
			if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
				if skip > 0 then
					skip = skip - 1
				else
					kinds[sp] = true
					out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = 30 + 2 * #out, Tier = "Normal", Slot = #out + 1, Xp = 100, XpNext = 6000 }
					if #out >= count then
						break
					end
				end
			end
		end
		return out
	end
	local function newBattle(mode, round)
		local Sim, BCat = shared("BattleSim"), shared("BattleCatalog")
		if not Sim or not BCat then
			return nil
		end
		local LP = game:GetService("Players").LocalPlayer
		local me = LP.UserId
		local id = "pta_" .. mode .. "_" .. tostring(round or 0)
		local opts = { Mode = mode, Seed = 11, Id = id, Zone = { X = 44, Z = 44 }, TimeLimit = 90, Teams = { { Owner = me, Side = 1, Pets = petTeam(3) } } }
		local extra = {}
		local wave = nil
		if mode == "Ring" then
			local spec = BCat.ChampionTeam(round, 7)
			local ch = spec.Champion or {}
			opts.Round = round
			opts.Teams[2] = spec
			extra.Ring = { Round = round, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
		else
			extra.Dungeon = { Floor = 3, Room = 2, Wave = 1, Waves = 3, Name = "Ember Hall", Boss = false }
			wave = petTeam(4, 3)
			for _, p in ipairs(wave) do
				p.Wild = true
			end
			if wave[4] then
				wave[4].Boss = true
			end
		end
		local sim = Sim.new(opts)
		if not sim then
			return nil
		end
		if wave then
			sim:SpawnEnemies(wave, { Wave = 1, Anchor = { 0, 12 } })
		end
		local d = { id = id }
		function d.start()
			local p = sim:Describe()
			p.BattleId = id
			p.Zone = { CFrame = CFrame.new(0, 200, 0), Size = Vector3.new(p.Zone.X, 30, p.Zone.Z), X = p.Zone.X, Z = p.Zone.Z }
			p.Names = { [tostring(me)] = LP.Name }
			p.Side, p.Spectator, p.T = 1, false, sim:Time()
			p.Ring, p.Dungeon = extra.Ring, extra.Dungeon
			LP:SetAttribute("InBattle", id)
			KC.toClient("BattleState", "Start", p, id)
			for _ = 1, 3 do
				sim:Step(0.1)
				local snap = sim:Snapshot()
				snap.BattleId = id
				KC.toClient("BattleState", "Snapshot", snap, id)
				KC.advance(0.1)
			end
		end
		function d.finish(payload)
			payload.BattleId = id
			KC.toClient("BattleState", "End", payload, id)
			KC.advance(0.1)
		end
		return d
	end
	local function ringWon(round)
		return { Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe",
			Rewards = { Won = true, Next = round + 1, Round = round, Cash = 428, Xp = 20 + 6 * round, Tokens = 0, Record = false, LevelUps = 0 } }
	end
	local function ringFinal(round)
		return { Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Forfeit", Round = round,
			Rewards = { Won = false, Final = true, Round = round, Cash = 0, Xp = 0, Run = { Wins = 1, Cash = 428, Xp = 68, Tokens = 0, Round = round, Start = 1, Best = 12 } } }
	end
	-- the battle over: no InBattle, the result card's OK
	local function closeBattle()
		game:GetService("Players").LocalPlayer:SetAttribute("InBattle", nil)
		KC.advance(4)
		local bg = pg():FindFirstChild("NimbusBattle")
		local ok = bg and bg:FindFirstChild("OkButton", true)
		if ok and shown(ok) then
			Mock.Click(ok)
		end
		KC.advance(0.5)
	end
	-- the shown parts of a battle HUD holder (Root.Team: the fighter card and the helper cards)
	local function battleParts(name)
		local bg = pg():FindFirstChild("NimbusBattle")
		local holder = bg and bg:FindFirstChild(name, true)
		local out = {}
		for _, part in ipairs(holder and shown(holder) and holder:GetChildren() or {}) do
			if part:IsA("GuiObject") and shown(part) and part.AbsoluteSize.X > 4 then
				out[#out + 1] = part
			end
		end
		return out
	end
	-- the four toasts tools/dump_gui.lua's toasts:<scenario> lays over a scene
	local DUMP_FOUR = { { "Welcome back to Nimbus Climb!", "info", 8 }, { "Checkpoint 2/4 reached!", "good", 8 }, { "Not enough cloud tokens", "bad", 8 },
		{ "+25 cloud tokens", "token", 8 } }

	----------------------------------------------------------------------------------------------------------------
	-- C1 pta_toast_lines
	----------------------------------------------------------------------------------------------------------------
	-- the toast with `text` keeps every line: its label fits the text (Mock.ClampWrappedLines: Roblox's clamped
	-- TextBounds) and its card holds the drawn lines. -> true when all held
	local function checkLines(tag, found, quiet)
		local label, card = found.Label, found.Card
		local lr, cr = rect(label), rect(card)
		local fits = label.TextFits == true
		-- a one-line toast's card is 50 design px (NotifyController: 2 pads, the lip, one 25 px text row); k = the
		-- UIScales above the card (the column's ViewportScale)
		local k = 1
		local cur = card.Parent
		while cur and not cur:IsA("LayerCollector") do
			local s = cur:FindFirstChildOfClass("UIScale")
			if s then
				k = k * s.Scale
			end
			cur = cur.Parent
		end
		-- its drawn lines (TextBounds, centred in the label as TextYAlignment Center draws them) inside the card. The
		-- label's box as Roblox sizes it: AutomaticSize Y = max(its row, its text); the mock's AutomaticSize measures a
		-- text in unscaled px under a UIScale (taller than Roblox at 0.8), so the box is worked out, not read
		local tb = label.TextBounds.Y
		local rowH = math.max(label.Size.Y.Offset * k, tb)
		local ty = lr.Y + (rowH - tb) / 2
		local held = ty >= cr.Y - 0.5 and ty + tb <= cr.B + 0.5
		if not quiet then
			T.check(fits, tag .. ": the toast's text fits its label (no line dropped)", fmt("label %s, bounds %.0f", show(lr), tb))
			T.check(held, tag .. ": the card holds the toast's lines", fmt("lines %.0f .. %.0f in %s", ty, ty + tb, show(cr)))
		end
		return fits and held, fmt("fits %s, lines %.0f .. %.0f in %s", tostring(fits), ty, ty + tb, show(cr)), k
	end

	S.pta_toast_lines = guarded("pta_toast_lines", function()
		local DW = shared("DeviceWords")
		local LONG = "Mallow Kitten is working in your Garden! It left your side: one job at a time."
		for _, s in ipairs({ { 1274, 580, false }, { 1920, 1080, false }, { 667, 375, true }, { 844, 390, true }, { 360, 640, true } }) do
			at(s[1], s[2], s[3], "toast lines", function(tag)
				Mock.ClampWrappedLines = true
				-- (the touch RUN / DASH keys, as a phone boot builds them: this world booted as a desktop)
				local MC = s[3] and client("Controllers/MovementController")
				if MC and MC._TouchButtons then
					MC._TouchButtons(true)
					KC.advance(0.6)
				end
				local ok, err = pcall(function()
					send({ { LONG, "info" } })
					local found = toastWith(LONG)
					if not T.check(found ~= nil, tag .. ": the long toast shows") then
						return
					end
					if found.Card:GetAttribute("SlimHome") ~= nil then
						local okS, how = slimWhole(found)
						T.check(okS, tag .. ": (decision 39) the long toast is a slim line: a whole form, at most 2 lines, no '...'", how)
						return
					end
					local _, _, k = checkLines(tag .. " long toast", found)
					T.check(found.Card.AbsoluteSize.Y >= (50 + 0.6 * found.Label.TextSize) * k, tag .. ": the long toast's card is taller than a one-line toast's (its lines kept)",
						fmt("long %.0f, one line %.0f", found.Card.AbsoluteSize.Y, 50 * k))
					-- the taller card still keeps off the touch RUN / DASH (MobileControls) and Roblox's jump button (as
					-- NotifyController.jumpButton places it): a 4-line toast at 844x390 reached over DASH
					if s[3] then
						local cr, bad = rect(found.Card), {}
						local mobile = pg():FindFirstChild("MobileControls")
						for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
							if (d:IsA("TextButton") or d:IsA("ImageButton")) and shown(d) and d.AbsoluteSize.X > 0 and overlap(cr, rect(d)) then
								bad[#bad + 1] = d.Name .. " " .. show(rect(d))
							end
						end
						local vp, small = Mock.Viewport, math.min(Mock.Viewport.X, Mock.Viewport.Y) <= 500
						local jump = { X = vp.X - (small and 115 or 190), R = vp.X - (small and 45 or 50), Y = vp.Y - (small and 90 or 210), B = vp.Y }
						if overlap(cr, jump) then
							bad[#bad + 1] = "jump " .. show(jump)
						end
						T.check(mobile ~= nil, tag .. ": (setup) the touch buttons show")
						T.check(#bad == 0, tag .. ": the long toast keeps off the touch buttons", table.concat(bad, "; ") .. " | toast " .. show(cr))
					end
				end)
				Mock.ClampWrappedLines = false
				if MC and MC._TouchButtons then
					MC._TouchButtons(false)
				end
				if not ok then
					error(err, 0)
				end
			end)
		end

		-- the live log's 57 toasts, one at a time, on the playtest's PC view and on a landscape phone
		for _, s in ipairs({ { 1274, 580, false }, { 667, 375, true } }) do
			at(s[1], s[2], s[3], "live toasts", function(tag)
				Mock.ClampWrappedLines = true
				local ok, err = pcall(function()
					local misses, held = {}, 0
					for i, raw in ipairs(LIVE) do
						local want = raw
						if s[3] and DW and type(DW.Text) == "function" then
							want = DW.Text(raw) -- (a phone reads the ring's keys in touch words: pta_device_words)
						end
						KC.toClient("Notify", raw, "info", 1.5)
						KC.advance(0.6)
						local found = toastWith(want)
						if not found then
							local texts = {}
							for _, t in ipairs(toasts()) do
								texts[#texts + 1] = t.Label and t.Label.Text or "?"
							end
							misses[#misses + 1] = fmt("#%d '%s' not shown whole (shown: %s)", i, want, table.concat(texts, " | "))
						else
							local good, why
							if found.Card:GetAttribute("SlimHome") ~= nil then
								good, why = slimWhole(found) -- (decision 39: the slim line's whole form)
							else
								good, why = checkLines(tag, found, true)
							end
							if good then
								held = held + 1
							else
								misses[#misses + 1] = fmt("#%d '%s': %s", i, want, why)
							end
						end
						KC.advance(2.2)
					end
					T.check(#misses == 0, tag .. ": every one of the 57 live toasts shows its whole text, every line in its card (" .. held .. " of " .. #LIVE .. ")",
						table.concat(misses, " || "))
				end)
				Mock.ClampWrappedLines = false
				if not ok then
					error(err, 0)
				end
			end)
		end

		-- (C1 review) a server toast over 90 characters shows whole (the cap was 90): the ring's start toast for a keyboard with
		-- a 16-letter champion (BattleService.EnterRing, 92 characters; it read "... Shift = da..."); and a reward's sparkle
		-- keeps off the text of a toast of several lines (its tip touched "Legendary" beside the chip's corner)
		for _, s in ipairs({ { 1274, 580 }, { 1920, 1080 } }) do
			at(s[1], s[2], false, "long server toast", function(tag)
				Mock.ClampWrappedLines = true
				local ok, err = pcall(function()
					local RING = "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash"
					T.check(#RING == 92, "long server toast: (setup) the ring's start toast is 92 characters", tostring(#RING))
					local TOKEN = "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index."
					send({ { RING, "info", 8 }, { TOKEN, "token", 8 } })
					local found = toastWith(RING)
					if T.check(found ~= nil, tag .. ": the 92-character ring toast shows its whole text (no '...')") then
						checkLines(tag .. " ring toast", found)
					end
					local token = toastWith(TOKEN)
					local icon = token and token.Card:FindFirstChild("Icon")
					local sparkle = icon and icon:FindFirstChild("Sparkle")
					if T.check(sparkle ~= nil and token.Label ~= nil, tag .. ": (setup) the token toast and its sparkle") then
						local sr, lr = rect(sparkle), rect(token.Label)
						T.check(lr.B - lr.Y > 1.5 * token.Label.TextSize * (token.Card.AbsoluteSize.Y / math.max(1, token.Card.Size.Y.Offset)),
							tag .. ": (setup) the token toast takes more than one line", show(lr))
						T.check(sr.R <= lr.X + 0.01, tag .. ": the sparkle keeps off the text column of a toast of several lines",
							"sparkle " .. show(sr) .. ", text " .. show(lr))
					end
				end)
				Mock.ClampWrappedLines = false
				if not ok then
					error(err, 0)
				end
			end)
		end

		-- the column narrowed beside the 360x640 menu tiles (C7): a 90-character toast keeps every line there too
		at(360, 640, true, "narrow toast", function(tag)
			Mock.ClampWrappedLines = true
			local ok, err = pcall(function()
				local NINETY = "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index. Your team cheers!!!"
				T.check(#NINETY == 90, "narrow toast: (setup) the toast is 90 characters", tostring(#NINETY))
				-- (C1 review) the longest a toast may be now (NotifyController MAX_TOAST_CHARS 120): whole in the narrowest column
				local MOST = NINETY .. " Each one of them is yours now"
				T.check(#MOST == 120, "narrow toast: (setup) the longest toast is 120 characters", tostring(#MOST))
				send({ { MOST, "info" } })
				local most = toastWith(MOST)
				if T.check(most ~= nil, tag .. ": a 120-character toast shows whole in the narrowest column") then
					checkLines(tag .. " 120 characters", most)
				end
				KC.advance(9)
				send({ { NINETY, "token" } })
				local found = toastWith(NINETY)
				if T.check(found ~= nil, tag .. ": the 90-character toast shows whole") then
					checkLines(tag .. " 90 characters", found)
					local menu = pg():FindFirstChild("NimbusMenu")
					local column = menu and menu:FindFirstChild("MenuColumn", true)
					local cr, bad = rect(found.Card), {}
					for _, d in ipairs(column and column:GetDescendants() or {}) do
						if d:IsA("GuiObject") and d.Name:sub(1, 6) == "Entry_" and shown(d) and overlap(cr, rect(d)) then
							bad[#bad + 1] = d.Name
						end
					end
					T.check(column ~= nil and #bad == 0, tag .. ": the tall toast clear of the menu tiles", table.concat(bad, ", ") .. " | " .. show(cr))
				end
			end)
			Mock.ClampWrappedLines = false
			if not ok then
				error(err, 0)
			end
		end)
		KC.flushErrors("pta_toast_lines")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C7 pta_toast_clear
	----------------------------------------------------------------------------------------------------------------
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
	-- a panel `name` in a ScreenGui `guiName` at the right edge under the currency strips (as the playtest found the dungeon
	-- run card at 1274x580: x 998..1262, from just under the strips; the ring's between-round card on the same column)
	local function rightPanel(guiName, name, w, h)
		local hud = pg():FindFirstChild("NimbusHud")
		local top = (hud and tonumber(hud:GetAttribute("TopRightBottom")) or 120) + 16
		local gui = Instance.new("ScreenGui")
		gui.Name = guiName
		gui.IgnoreGuiInset = false
		gui.Parent = pg()
		local card = Instance.new("Frame")
		card.Name = name
		card.Size = UDim2.fromOffset(w, h)
		card.Position = UDim2.fromOffset(Mock.Viewport.X - 12 - w, top)
		card.Parent = gui
		return gui, card
	end
	S.pta_toast_clear = guarded("pta_toast_clear", function()
		local NeonKit = client("UI/NeonKit")
		for _, panel in ipairs({ { "NimbusDungeonRun", "RunCard", 264, 163, "run card" }, { "NimbusBattle", "NextRoundCard", 300, 150, "ring between-round card" } }) do
			for _, s in ipairs({ { 1274, 580 }, { 1280, 720 }, { 1920, 1080 } }) do
				at(s[1], s[2], false, "toasts vs " .. panel[5], function(tag)
					local gui, card = rightPanel(panel[1], panel[2], panel[3], panel[4])
					KC.advance(0.1)
					local ok, err = pcall(function()
						send(FOUR)
						checkClear(tag, panel[5], rect(card))
					end)
					gui:Destroy()
					if not ok then
						error(err, 0)
					end
				end)
			end
		end
		-- the ring's between-round card showing a moment after its round's toasts (the column follows it)
		at(1274, 580, false, "toasts then ring card", function(tag)
			send(FOUR)
			local gui, card = rightPanel("NimbusBattle", "NextRoundCard", 300, 150)
			KC.advance(1.2)
			local ok, err = pcall(checkClear, tag, "ring between-round card shown after the toasts", rect(card))
			gui:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
		-- a docked window (the Care / Arena / Dungeon windows dock with NeonKit.Dock)
		if T.check(NeonKit and type(NeonKit.Dock) == "function", "toasts vs dock: (setup) NeonKit.Dock") then
			for _, s in ipairs({ { 1274, 580 }, { 1280, 720 }, { 1920, 1080 } }) do
				at(s[1], s[2], false, "toasts vs docked window", function(tag)
					local gui = Instance.new("ScreenGui")
					gui.Name = "PtaDockTest"
					gui.IgnoreGuiInset = false
					gui.Parent = pg()
					local holder = Instance.new("Frame")
					holder.Name = "Holder"
					holder.Parent = gui
					local dock = NeonKit.Dock(holder, nil, 560, 560)
					KC.advance(0.2)
					local ok, err = pcall(function()
						send(FOUR)
						checkClear(tag, "docked window", rect(holder))
					end)
					if dock and dock.Disconnect then
						pcall(dock.Disconnect)
					end
					gui:Destroy()
					KC.advance(0.1)
					if not ok then
						error(err, 0)
					end
				end)
			end
		end
		-- the menu tiles on a 360x640 phone (the toasts lay over the Index tile)
		at(360, 640, true, "toasts vs menu tiles", function(tag)
			local menu = pg():FindFirstChild("NimbusMenu")
			local column = menu and menu:FindFirstChild("MenuColumn", true)
			if not T.check(column ~= nil and shown(column), tag .. ": (setup) the menu tiles show") then
				return
			end
			local tiles = {}
			for _, d in ipairs(column:GetDescendants()) do
				if d:IsA("GuiObject") and d.Name:sub(1, 6) == "Entry_" and shown(d) then
					tiles[#tiles + 1] = d
				end
			end
			send({ { "+25 cloud tokens", "token" }, { "Not enough cloud tokens", "bad" } })
			for _, tile in ipairs(tiles) do
				checkClear(tag, tile.Name, rect(tile))
			end
			T.check(#tiles >= 2, tag .. ": (setup) the menu's tiles found", tostring(#tiles))
		end)

		-- (C7 review, finding 2) a 640x360 phone with a docked window beside the real menu tiles: MOVED (held-calls hc-dock-o1,
		-- the owner's call O1 = DOCK-A A; PLAN.md section 4b) to tools/smoke_hc_dock_o1.lua hc_o1_pta_dock_case, the phone
		-- world. This world boots as a desktop (phoneAt's comment above): the touch flags came on afterwards, the menu tiles
		-- stood in one column as on a PC and the "window" was a bare test frame that did not hide the thumbstick, a screen no
		-- phone shows. The new home keeps its assertions word for word (the menu tiles show; at least the newest toast shows;
		-- no toast over the docked window; every toast inside the screen; the same for every menu tile) with a real docked
		-- window opened by a tap on the Index tile, at 568x320, 640x360, 667x375 and 844x390

		-- (C7 review, finding 1) the real battle HUD on phones (tools/dump_gui.lua toasts:battle:ring:next8 and
		-- toasts:dungeon:run), its currency strips pinned (withStrips). Where a free spot is left (390x844 between two ring
		-- rounds with the tokens strip alone: under the strips, right of the fighter card) no toast lies on a live panel, the
		-- player's own fighter and helper cards included. Where none is (every phone with a player's full HUD, the landscape
		-- phones and 360x640 between rounds, every phone in a dungeon room: which panel a toast may then cover is the owner's
		-- call, held) every toast stays inside the screen and off the between-round card's Leave (a toast with no room above
		-- it waits, and comes back once the card has gone)
		local PHONES = { { 844, 390 }, { 667, 375 }, { 640, 360 }, { 390, 844 }, { 360, 640 } }
		local FREE = { ["390x844"] = true }
		-- the HUD's currency strips, pinned (they set the column's top, so the room a free spot has): "full" = Cash, Gems
		-- and Tokens, as the server writes them for every player; "tokens" = the Tokens strip alone (the smoke world's boot,
		-- where 390x844 keeps a free spot). Left as found afterwards (another section may have set them)
		local Cfg = shared("Config")
		local CASH, GEMS = (Cfg and Cfg.Attr.Cash) or "Cash", (Cfg and Cfg.Attr.Gems) or "Gems"
		local function withStrips(full, fn)
			local LPs = game:GetService("Players").LocalPlayer
			local old = { LPs:GetAttribute(CASH), LPs:GetAttribute(GEMS) }
			LPs:SetAttribute(CASH, full and 48200 or nil)
			LPs:SetAttribute(GEMS, full and 320 or nil)
			KC.advance(0.3)
			local ok, err = pcall(fn)
			LPs:SetAttribute(CASH, old[1])
			LPs:SetAttribute(GEMS, old[2])
			KC.advance(0.3)
			if not ok then
				error(err, 0)
			end
		end
		local function teamClear(tag)
			local parts = battleParts("Team")
			T.check(#parts >= 2, tag .. ": (setup) the fighter card and the helper cards show", tostring(#parts))
			for _, part in ipairs(parts) do
				checkClear(tag, "team " .. part.Name, rect(part))
			end
		end
		-- every toast inside the screen (the held cases: no free spot)
		local function onScreen(tag, what)
			local list, out = toasts(), {}
			for _, t in ipairs(list) do
				local r = rect(t.Card)
				if r.X < -0.5 or r.R > Mock.Viewport.X + 0.5 or r.Y < -0.5 or r.B > Mock.Viewport.Y + 0.5 then
					out[#out + 1] = show(r)
				end
			end
			T.check(#list >= 1, tag .. ": at least the newest toast shows (" .. what .. ")", tostring(#list))
			T.check(#out == 0, tag .. ": every toast inside the screen (" .. what .. ")", table.concat(out, "; "))
		end
		for _, s in ipairs(PHONES) do
		for _, full in ipairs({ false, true }) do
			phoneAt(s[1], s[2], full and "ring between rounds, full HUD" or "ring between rounds, tokens strip", function(tag)
			withStrips(full, function()
				local d = newBattle("Ring", 8)
				if not T.check(d ~= nil, tag .. ": (setup) a ring round (BattleSim + ChampionTeam)") then
					return
				end
				local ok, err = pcall(function()
					d.start()
					d.finish(ringWon(8))
					KC.advance(0.9)
					local bg = pg():FindFirstChild("NimbusBattle")
					local card = bg and bg:FindFirstChild("NextRoundCard", true)
					local leave = card and card:FindFirstChild("LeaveButton", true)
					if not T.check(card ~= nil and shown(card) and leave ~= nil and shown(leave), tag .. ": (setup) the between-round card and its Leave show") then
						return
					end
					send(DUMP_FOUR)
					checkClear(tag, "between-round card's Leave", rect(leave))
					if FREE[s[1] .. "x" .. s[2]] and not full then
						teamClear(tag)
						checkClear(tag, "between-round card (a free spot is left)", rect(card))
						local top = bg:FindFirstChild("TopCard", true)
						if top and shown(top) then
							checkClear(tag, "top card (a free spot is left)", rect(top))
						end
					end
					-- the card goes (the run ends here): a toast that waited comes back. With the tokens strip the column has room
					-- for it at once (within the half-second follow: 4c871365 kept it waiting until a shown toast left, about 7 s);
					-- with the full HUD the column holds one toast in that corner, so it comes back when the shown one leaves
					local seen, before = {}, #toasts()
					for _, t in ipairs(toasts()) do
						seen[t.Label and t.Label.Text or ""] = true
					end
					d.finish(ringFinal(8))
					local back, waited, limit = false, 0, full and 9.5 or 2.2
					while not back and waited < limit - 1e-6 do
						local step = math.min(0.5, limit - waited)
						KC.advance(step)
						waited = waited + step
						for _, t in ipairs(toasts()) do
							if not seen[t.Label and t.Label.Text or ""] then
								back = true
							end
						end
					end
					T.check(not shown(card) and back, tag .. (full and ": a toast that waited shows once there is room (after the card)"
						or ": the toasts that waited come back once the card has gone"),
						before .. " shown with the card, " .. #toasts() .. " after " .. waited .. " s, a new one: " .. tostring(back))
				end)
				pcall(closeBattle)
				if not ok then
					error(err, 0)
				end
			end)
			end)
		end
		end
		-- the real order of a won round: its toasts first, the card a moment later (the column follows; at 844x390 no toast
		-- stays on the card's Leave, not even the newest)
		phoneAt(844, 390, "ring toasts then card", function(tag)
		withStrips(true, function()
			local d = newBattle("Ring", 8)
			if not T.check(d ~= nil, tag .. ": (setup) a ring round") then
				return
			end
			local ok, err = pcall(function()
				d.start()
				send({ { "Round 8 won! +$428, +68 XP (new record: x3 Cash!)", "token", 8 }, { "Stormfang reached Lv 5! Power 101, Health 573, Speed 273", "good", 8 } })
				d.finish(ringWon(8))
				KC.advance(1.2)
				local bg = pg():FindFirstChild("NimbusBattle")
				local card = bg and bg:FindFirstChild("NextRoundCard", true)
				local leave = card and card:FindFirstChild("LeaveButton", true)
				if T.check(leave ~= nil and shown(leave), tag .. ": (setup) the between-round card's Leave shows") then
					local list, bad = toasts(), {}
					for _, t in ipairs(list) do
						if overlap(rect(t.Card), rect(leave)) then
							bad[#bad + 1] = show(rect(t.Card))
						end
					end
					T.check(#bad == 0, tag .. ": no toast on the between-round card's Leave after the column followed the card", table.concat(bad, "; ") .. " | Leave " .. show(rect(leave)))
				end
				d.finish(ringFinal(8))
			end)
			pcall(closeBattle)
			if not ok then
				error(err, 0)
			end
		end)
		end)
		local RING_START = "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash"
		local LEVEL_UP = "Stormfang reached Lv 5! Power 101, Health 573, Speed 273"
		local REWARD = "+25 cloud tokens"
		-- (C7 review 2) between two ring rounds at 844x390: a reward toast showing above the Leave, then a three-line level-up
		-- toast with no room above the Leave. Only the level-up waits (00688a4e sent both away, and the reward, shown 2.3 s,
		-- never came back); it comes back once the card has gone
		phoneAt(844, 390, "ring between rounds, a tall toast", function(tag)
		withStrips(true, function()
			local d = newBattle("Ring", 8)
			if not T.check(d ~= nil, tag .. ": (setup) a ring round") then
				return
			end
			Mock.ClampWrappedLines = true
			local ok, err = pcall(function()
				d.start()
				d.finish(ringWon(8))
				KC.advance(0.9)
				local bg = pg():FindFirstChild("NimbusBattle")
				local card = bg and bg:FindFirstChild("NextRoundCard", true)
				local leave = card and card:FindFirstChild("LeaveButton", true)
				if not T.check(leave ~= nil and shown(leave), tag .. ": (setup) the between-round card and its Leave show") then
					return
				end
				send({ { REWARD, "token", 8 } })
				KC.advance(1.15) -- (shown 2.3 s)
				T.check(toastWith(REWARD) ~= nil, tag .. ": (setup) the reward toast shows above the Leave")
				-- (C7 review 3) the reward toast keeps its place while the level-up is sent to wait: cee01757 left the waiting
				-- toast's empty slot at the top of the list for 0.4 s, so the reward toast went 88 px down (over the Leave's
				-- rows) and back. As send() would, 1.15 s in all, looked at 0.05, 0.2 and 0.35 s after the level-up arrives
				local r0 = toastWith(REWARD) and rect(toastWith(REWARD).Card)
				-- (hc-toast33 fix round 4: read from the reward's own card, before the level-up is sent; read from whether the level-up
				-- already showed, a build with no caps at all fell into the column's branch and passed)
				local slim0 = toastWith(REWARD) ~= nil and toastWith(REWARD).Card:GetAttribute("SlimHome") ~= nil
				KC.toClient("Notify", LEVEL_UP, "good", 8)
				local moved = {}
				for _, step in ipairs({ 0.05, 0.15, 0.15 }) do
					KC.advance(step)
					local now = toastWith(REWARD)
					local r = now and rect(now.Card)
					if r0 and (not r or math.abs(r.X - r0.X) > 0.5 or math.abs(r.Y - r0.Y) > 0.5) then
						moved[#moved + 1] = r and show(r) or "gone"
					end
				end
				KC.advance(0.8)
				if slim0 then
					-- (lane hc-toast33, owner decision 39 parts 1 and 4: "2.0 s / 2.5 s cap a toast only while others wait behind it",
					-- one line at a time) the reward line, shown 2.3 s, is past its 2.0 s cap once the level-up waits: it goes, and the
					-- level-up shows next at the fight home (clear of the card and its Leave: checkClear below)
					T.check(toastWith(REWARD) == nil and #toasts() == 1, tag .. ": (decision 39) the reward line goes by its cap, the level-up line shows next",
						"shown: " .. #toasts() .. ", the reward: " .. tostring(toastWith(REWARD) ~= nil))
				else
					T.check(r0 ~= nil and #moved == 0, tag .. ": the reward toast keeps its place while the tall toast is sent to wait",
						"at first " .. show(r0) .. ", then " .. table.concat(moved, "; "))
					T.check(toastWith(REWARD) ~= nil, tag .. ": the reward toast that fits stays when a taller toast has no room above the Leave",
						"shown: " .. #toasts() .. ", the level-up: " .. tostring(toastWith(LEVEL_UP) ~= nil))
				end
				checkClear(tag, "between-round card's Leave (a tall toast)", rect(leave))
				d.finish(ringFinal(8))
				local waited = 0
				while not toastWith(LEVEL_UP) and waited < 9.5 do
					KC.advance(0.5)
					waited = waited + 0.5
				end
				T.check(toastWith(LEVEL_UP) ~= nil, tag .. ": the tall toast comes back once the card has gone", "after " .. waited .. " s")
			end)
			Mock.ClampWrappedLines = false
			pcall(closeBattle)
			if not ok then
				error(err, 0)
			end
		end)
		end)
		-- (C7 review 3) a ring round's usual burst on a landscape phone with a player's full HUD: three level-ups (PetCareService,
		-- 5 s) and "Round N won!" (BattleService, 4 s) in one tick with the round's End, the between-round card shown before
		-- them and after them. None has room above the Leave, so all four wait; the queue held three (WAIT_MAX), so the
		-- fourth was dismissed unread (cee01757: 0.0 .. 0.3 s; 91aa9a7a showed all four, over the card). Once the card has
		-- gone (the next round's Start, BattleCatalog.Ring.Intermission later) each of the four is read 1.5 s or more,
		-- on the screen and faded in
		local BCat = shared("BattleCatalog")
		local GAP = (BCat and type(BCat.Ring) == "table" and tonumber(BCat.Ring.Intermission)) or 3
		-- the burst with its level-ups shown `lv` s and the round toast `rd` s
		local function burstOf(lv, rd)
			return {
				{ "Stormfang reached Lv 4! Power 91, Health 517, Speed 254", "good", lv },
				{ "Obsidian Phoenix reached Lv 4! Power 84, Health 461, Speed 237", "good", lv },
				{ "Magma Cub reached Lv 4! Power 84, Health 503, Speed 152", "good", lv },
				{ "Round 3 won! +$279, +79 XP (new record: x3 Cash!)", "good", rd },
			}
		end
		-- (C7 review 3c) the usual burst; its durations 0.2 s later (the hand-overs then fall between the half-second follow's
		-- ticks: the follow tick brings the waiting toast back, not the 0.3 s flush); and with 6 s level-ups, where the
		-- collapse gate's wait (0.73 s a hand-over, not 0.50) was not credited to the waiting toasts' WAIT_SECONDS: 39c93820
		-- dropped the fourth toast unread at 844x390, 667x375 and 640x360 (2398361b read it 3.4 to 3.8 s here)
		local BURSTS = {
			{ "", burstOf(5, 4) },
			{ ", phase-shifted +0.2 s", burstOf(5.2, 4.2) },
			{ ", 6 s level-ups", burstOf(6, 4) },
		}
		-- (held calls TOASTFIGHT, hc-fight stage C: on these landscape phones a toast in a fight is the one-line fight strip
		-- under the top card, its text the strip form, "Stormfang reached Lv 4!"; one at a time. A strip counts as its whole
		-- text read: the card's StripOf attribute names it)
		local function readable()
			local out = {}
			for _, t in ipairs(toasts()) do
				local r = rect(t.Card)
				if t.Label and t.Label.TextTransparency < 0.5 and r.X >= -0.5 and r.R <= Mock.Viewport.X + 0.5 and r.Y >= -0.5 and r.B <= Mock.Viewport.Y + 0.5 then
					out[t.Card:GetAttribute("StripOf") or t.Label.Text] = t.Card:GetAttribute("SlimHome") ~= nil and "slim" or true
				end
			end
			return out
		end
		for _, s in ipairs({ { 844, 390 }, { 667, 375 }, { 640, 360 } }) do
		for _, variant in ipairs(BURSTS) do
		local BURST = variant[2]
		for _, cardFirst in ipairs({ false, true }) do
			phoneAt(s[1], s[2], (cardFirst and "ring round burst, card first" or "ring round burst, toasts first") .. variant[1], function(tag)
			withStrips(true, function()
				local d = newBattle("Ring", 3)
				if not T.check(d ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				Mock.ClampWrappedLines = true
				local ok, err = pcall(function()
					d.start()
					KC.advance(0.6)
					local function burst()
						for _, t in ipairs(BURST) do
							KC.toClient("Notify", t[1], t[2], t[3])
						end
					end
					if cardFirst then
						d.finish(ringWon(3))
						burst()
					else
						burst()
						d.finish(ringWon(3))
					end
					local bg = pg():FindFirstChild("NimbusBattle")
					local card = bg and bg:FindFirstChild("NextRoundCard", true)
					local leave = card and card:FindFirstChild("LeaveButton", true)
					-- the intermission: the card and its Leave show, no toast on the Leave once the column has followed the card
					-- (it looks twice a second: a toast shown in the fight before the card came slides off within the first second,
					-- as "ring toasts then card" allows)
					local onLeave, waited = {}, 0.1
					-- (lane hc-toast33, owner decision 39 parts 1 and 4) a B+ slim line at the fight home stands clear of the card and
					-- its Leave (the line above), so it is read through the intermission too: one line at a time, each its 2.5 s / 2.0 s
					-- cap while others wait. Its time read there counts (only a slim line's: the column's toasts wait, as before)
					local slimRead, slimFirst = {}, {}
					while waited < GAP - 0.3 - 1e-6 do
						KC.advance(0.2)
						waited = waited + 0.2
						for text, how in pairs(readable()) do
							if how == "slim" then
								slimRead[text] = (slimRead[text] or 0) + 0.2
								slimFirst[text] = slimFirst[text] or (waited - GAP)
							end
						end
						for _, t in ipairs(waited >= 1.1 - 1e-6 and toasts() or {}) do
							if leave and shown(leave) and overlap(rect(t.Card), rect(leave)) and t.Label and t.Label.TextTransparency < 0.5 then
								onLeave[#onLeave + 1] = fmt("%.1f s %s", waited, show(rect(t.Card)))
							end
						end
					end
					T.check(card ~= nil and leave ~= nil and shown(leave), tag .. ": (setup) the between-round card and its Leave show through the intermission")
					T.check(#onLeave == 0, tag .. ": no toast on the between-round card's Leave through the intermission", table.concat(onLeave, "; "))
					local d2 = newBattle("Ring", 4)
					if not T.check(d2 ~= nil, tag .. ": (setup) the next ring round") then
						return
					end
					d2.start()
					T.check(not (card and shown(card)), tag .. ": (setup) the card has gone with the next round's start")
					local read, first = slimRead, slimFirst
					-- (C7 review 3b) frame by frame through the hand-overs: a dismissed toast (sliding out, its slot collapsing)
					-- never moves down. 2398361b brought a waiting toast back on top while the leaving toast's slot was still
					-- there (the 0.3 s flush, or the half-second follow), so the leaving one went a slot down as it faded (at
					-- 667x375 onto the DASH / RUN for about 0.10 s); and the last toast leaving, the column went back to the
					-- corner under the strips at once, taking the leaving one 38 to 75 px down with it
					-- (a hand-over: a toast slides in within a second of one starting to leave)
					-- (C7 review 3c) every frame from the first frame a card is seen whole: the mock applies a tween's goal only
					-- at its end, so a card's alpha and slide only told it was leaving 0.22 s (about 7 frames) after its
					-- dismissal, and a push-down in that time went unseen. The burst shows one toast at a time, so a seen card
					-- never has a reason to move down. And on no frame does a toast lie on the touch DASH or RUN
					local cards, frame, handovers, down, lastGone, onKeys, keyNames = {}, 0, 0, {}, -math.huge, {}, {}
					local function track()
						frame = frame + 1
						local gui = pg():FindFirstChild("NimbusNotify")
						local mobile = pg():FindFirstChild("MobileControls")
						local keys = {}
						for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
							if (d.Name == "DashButton" or d.Name == "RunButton") and d:IsA("GuiObject") and shown(d) and d.AbsoluteSize.X > 0 then
								keys[#keys + 1] = d
								keyNames[d.Name] = true
							end
						end
						-- (a hand-over: a card seen whole still there, or one gone within the last second, as a new one comes)
						local seenAlive = false
						for c, st in pairs(cards) do
							if st.seen and c.Parent then
								seenAlive = true
							end
						end
						for _, c in ipairs(gui and gui:GetDescendants() or {}) do
							if c.Name == "Toast" and c:IsA("GuiObject") then
								local label = c:FindFirstChild("Text")
								local alpha = label and label.TextTransparency or 0
								local r = rect(c)
								local st = cards[c]
								if not st then
									st = { card = c, text = label and label.Text or "?" }
									cards[c] = st
									if seenAlive or frame - lastGone <= 30 then
										handovers = handovers + 1
									end
								end
								-- (lane hc-toast33, owner decision 39 part 2) a tier line's pop scales its card round its centre for 0.27 s:
								-- no move (its rest box is read once FxScale is back at 1)
								local fx = c:FindFirstChild("FxScale")
								local popping = fx ~= nil and math.abs(fx.Scale - 1) > 1e-3
								if st.seen and st.y ~= nil and not popping and not st.popped and r.Y > st.y + 0.5 then
									down[#down + 1] = fmt("%.2f s '%s...' y %.0f -> %.0f%s", frame / 30, st.text:sub(1, 18), st.y, r.Y, st.gone and " (leaving)" or "")
								end
								if shown(c) and c.AbsoluteSize.Y > 0 then
									for _, key in ipairs(keys) do
										if overlap(r, rect(key)) then
											onKeys[#onKeys + 1] = fmt("%.2f s '%s...' %s on %s %s", frame / 30, st.text:sub(1, 18), show(r), key.Name, show(rect(key)))
										end
									end
								end
								if not st.seen and alpha < 0.05 and c.Position.X.Offset < 0.5 then
									st.seen = true
								elseif st.seen and not st.gone and not (alpha < 0.05 and c.Position.X.Offset < 0.5) then
									st.gone = true
									lastGone = frame
								end
								if st.seen and not popping then
									st.y = r.Y
								end
								st.popped = popping
							end
						end
					end
					for i = 1, 150 do
						for _ = 1, 6 do
							KC.advance(1 / 30) -- as KC.advance(0.2): six steps of the mock's 1/30 s
							track()
						end
						for text in pairs(readable()) do
							read[text] = (read[text] or 0) + 0.2
							first[text] = first[text] or 0.2 * i
						end
					end
					local short, all = 0, {}
					for _, t in ipairs(BURST) do
						if (read[t[1]] or 0) < 1.5 - 1e-6 then
							short = short + 1
						end
						all[#all + 1] = fmt("'%s...' %.1f s (from %.1f s)", t[1]:sub(1, 22), read[t[1]] or 0, first[t[1]] or -1)
					end
					T.check(short == 0, tag .. ": after the card has gone each of the round's four toasts is read 1.5 s or more (a B+ slim line: from its first show, the intermission included)",
						table.concat(all, "; "))
					T.check(handovers >= 1, tag .. ": (setup) a waiting toast came back while a shown one was leaving", tostring(handovers))
					T.check(#down == 0, tag .. ": frame by frame through the hand-overs no leaving toast moves down",
						handovers .. " hand-overs; " .. table.concat(down, "; "))
					local named = {}
					for name in pairs(keyNames) do
						named[#named + 1] = name
					end
					table.sort(named)
					T.check(#named >= 1, tag .. ": (setup) the touch DASH or RUN shows through the hand-overs", table.concat(named, ", "))
					T.check(#onKeys == 0, tag .. ": frame by frame no toast lies on the touch DASH or RUN",
						#onKeys .. " hits; " .. table.concat(onKeys, "; ", 1, math.min(#onKeys, 6)))
					if type(T.info) == "function" then
						T.info(tag .. ": read after the card: " .. table.concat(all, "; "))
					end
					d2.finish(ringFinal(4))
				end)
				Mock.ClampWrappedLines = false
				pcall(closeBattle)
				if not ok then
					error(err, 0)
				end
			end)
			end)
		end
		end
		end
		-- (C7 review 2) a ring fight on a landscape phone, its keys shown: the round's start toast as the server sends it
		-- (BattleService.EnterRing, the 92-character one; touch words here) and a level-up toast, three lines each. A spot under
		-- the top card was taken for its room for a one-line toast (50 px), so both ran onto the touch DASH and RUN (00688a4e:
		-- 447,145 .. 647,225 at 667x375). No toast on a battle key (NimbusBattle Commands) or a touch button (MobileControls),
		-- every toast inside the screen. Then the toasts that waited behind the between-round card, back in the next round's
		-- fight: on no key either
		local function keysClear(tag, what)
			local keys = {}
			for _, part in ipairs(battleParts("Commands")) do
				keys[#keys + 1] = { Name = "Commands." .. part.Name, Rect = rect(part) }
			end
			local mobile = pg():FindFirstChild("MobileControls")
			local touch = 0
			for _, d in ipairs(mobile and mobile:GetDescendants() or {}) do
				if (d:IsA("TextButton") or d:IsA("ImageButton")) and shown(d) and d.AbsoluteSize.X > 0 then
					keys[#keys + 1] = { Name = "MobileControls." .. d.Name, Rect = rect(d) }
					touch = touch + 1
				end
			end
			-- (in a fight the touch DASH hides: the battle keys' own DASH takes its place)
			T.check(#keys > touch and touch >= 1, tag .. ": (setup) the battle keys and the touch RUN show (" .. what .. ")", #keys - touch .. " keys, " .. touch .. " touch buttons")
			local list, bad, out = toasts(), {}, {}
			for _, t in ipairs(list) do
				local r = rect(t.Card)
				for _, key in ipairs(keys) do
					if overlap(r, key.Rect) then
						bad[#bad + 1] = "'" .. (t.Label and t.Label.Text or "?") .. "' " .. show(r) .. " on " .. key.Name .. " " .. show(key.Rect)
					end
				end
				if r.X < -0.5 or r.R > Mock.Viewport.X + 0.5 or r.Y < -0.5 or r.B > Mock.Viewport.Y + 0.5 then
					out[#out + 1] = show(r)
				end
			end
			T.check(#list >= 1, tag .. ": at least the newest toast shows (" .. what .. ")", tostring(#list))
			T.check(#bad == 0, tag .. ": no toast on a battle key or a touch button (" .. what .. ")", table.concat(bad, "; "))
			T.check(#out == 0, tag .. ": every toast inside the screen (" .. what .. ")", table.concat(out, "; "))
		end
		for _, s in ipairs({ { 667, 375 }, { 640, 360 } }) do
		for _, full in ipairs({ false, true }) do
			phoneAt(s[1], s[2], full and "ring fight, full HUD" or "ring fight, tokens strip", function(tag)
			withStrips(full, function()
				local d = newBattle("Ring", 1)
				if not T.check(d ~= nil, tag .. ": (setup) a ring round") then
					return
				end
				Mock.ClampWrappedLines = true
				local ok, err = pcall(function()
					d.start()
					KC.advance(0.6)
					send({ { RING_START, "info", 4 }, { LEVEL_UP, "good", 8 } })
					keysClear(tag, "the round's start and a level-up toast in a fight")
					-- the round won, the between-round card's toasts (some wait for room), then the next round's fight
					d.finish(ringWon(1))
					KC.advance(0.9)
					send(DUMP_FOUR)
					local d2 = newBattle("Ring", 2)
					if T.check(d2 ~= nil, tag .. ": (setup) the next ring round") then
						d2.start()
						KC.advance(1.2)
						keysClear(tag, "the toasts that waited, back in the next round's fight")
						d2.finish(ringFinal(2))
					end
				end)
				Mock.ClampWrappedLines = false
				pcall(closeBattle)
				if not ok then
					error(err, 0)
				end
			end)
			end)
		end
		end
		for _, s in ipairs(PHONES) do
			phoneAt(s[1], s[2], "dungeon run", function(tag)
			withStrips(true, function()
				local d = newBattle("Dungeon")
				if not T.check(d ~= nil, tag .. ": (setup) a dungeon room (BattleSim + a wild wave)") then
					return
				end
				local LP = game:GetService("Players").LocalPlayer
				local ok, err = pcall(function()
					d.start()
					KC.toClient("DungeonState", "Lobby", { Parties = {}, Mine = nil, Record = { Best = 4, Cleared = {}, Runs = 1, Clears = 0 } })
					LP:SetAttribute("InBattle", "PtaD7")
					KC.toClient("DungeonState", "Run", { RunId = "PtaD7", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
						State = "Fight", Members = { { UserId = LP.UserId, Name = LP.Name, Downed = false, Left = false } }, Joinable = true })
					KC.advance(0.6)
					local rg = pg():FindFirstChild("NimbusDungeonRun")
					local chip = rg and rg:FindFirstChild("RunChip", true)
					T.check(chip ~= nil and shown(chip) and #battleParts("Team") >= 2, tag .. ": (setup) the run chip and the fighter and helper cards show")
					send(DUMP_FOUR)
					onScreen(tag, "a dungeon room on a phone")
					d.finish({ Mode = "Dungeon", Outcome = "Win", Won = true, Spectator = false, Reason = "Cleared", Rewards = { Dungeon = true } })
				end)
				LP:SetAttribute("InBattle", nil)
				KC.advance(4.5) -- (DungeonController R.check: a run gone without an End is cleared after 3 s)
				pcall(closeBattle)
				if not ok then
					error(err, 0)
				end
			end)
			end)
		end
		KC.flushErrors("pta_toast_clear")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C4 pta_device_words
	----------------------------------------------------------------------------------------------------------------
	local function device(touch, keyboard, gamepad)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = touch, keyboard, keyboard, gamepad
	end
	-- the tutorial step whose body and objective say "press E" (the claim step); index, step
	local function claimStep()
		local Steps = shared("TutorialSteps")
		for i, st in ipairs(Steps and Steps.Steps or {}) do
			if type(st.Text) == "string" and st.Text:find("press E", 1, true) and type(st.Hint) == "string" and st.Hint:find("Press E", 1, true) then
				return i, st, #Steps.Steps
			end
		end
		return nil
	end
	local function sendStep(index, st, total)
		KC.toClient("TutorialState", { Step = index, Total = total, Id = st.Id, Title = st.Title, Text = st.Text, Target = st.Target,
			Chapter = st.Chapter or 1, CompleteOn = st.CompleteOn, Hint = st.Hint, Button = st.Button, Done = false, Completed = false, Skipped = false, Reward = 0 })
	end
	local function endTutorial(total)
		KC.toClient("TutorialState", { Step = total, Total = total, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		KC.advance(1)
	end
	local function tutorialTexts()
		local gui = pg():FindFirstChild("NimbusTutorial")
		local body = gui and gui:FindFirstChild("Body", true)
		local hint = gui and gui:FindFirstChild("Hint", true)
		return gui, body, hint
	end

	S.pta_device_words = guarded("pta_device_words", function()
		local DW = shared("DeviceWords")
		local CloudUI = client("UI/CloudUI")
		local old = { UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		if T.check(DW and type(DW.Text) == "function" and CloudUI and type(CloudUI.DeviceText) == "function",
			"device words: (setup) DeviceWords.Text and CloudUI.DeviceText") then
			local ok, err = pcall(function()
				-- the pure words
				device(false, true, false)
				T.check(DW.Text("Press E at the gate to claim this home!") == "Press E at the gate to claim this home!" and CloudUI.PromptWords(true) == "Press E",
					"device words: a keyboard keeps 'Press E'")
				device(true, false, false)
				local a = DW.Text("Press E at the gate to claim this home!")
				local b = DW.Text("Pick a free home: press E at its gate!")
				-- (held-calls TOUCHWORDS) "press E" reads "tap" (was "tap the button")
				T.check(a == "Tap at the gate to claim this home!" and b == "Pick a free home: tap at its gate!",
					"device words: a touch screen reads 'tap' (case kept)", a .. " | " .. b)
				local c = DW.Text("Duel vs Bob! F = target, E = element, Q = special, Shift = dash")
				T.check(#keyWords(c) == 0, "device words: the duel toast names no key on a touch screen", c)
				local _, kb = DW.Text("In a battle Shift makes your pet dash, for free. Outside a battle DASH is Q and costs stamina.")
				T.check(kb == true, "device words: a keyboard-only tip is flagged on a touch screen")
				T.check(CloudUI.DeviceText("press E") == "tap" and CloudUI.PromptWords(false) == "tap", "device words: CloudUI.DeviceText / PromptWords = DeviceWords")
				device(false, false, true)
				T.check(DW.Text("press E at it") == "press X at it", "device words: a gamepad reads 'press X'", DW.Text("press E at it"))
				-- every NpcDialog line, TutorialSteps text and hint and update note line on a touch screen: no key named
				device(true, false, false)
				local ND = shared("NpcDialog")
				local left = {}
				for _, npc in ipairs(ND and ND.Npcs or {}) do
					for _, line in ipairs(npc.Lines or {}) do
						local hits = keyWords(DW.Text(line))
						if #hits > 0 then
							left[#left + 1] = npc.Id .. ": " .. table.concat(hits, ",") .. " in '" .. DW.Text(line) .. "'"
						end
					end
				end
				T.check(ND ~= nil and #left == 0, "device words: no NPC line names a key on a touch screen", table.concat(left, " || "))
				local Steps = shared("TutorialSteps")
				left = {}
				for _, st in ipairs(Steps and Steps.Steps or {}) do
					for _, field in ipairs({ "Text", "Hint" }) do
						local hits = keyWords(DW.Text(st[field]))
						if #hits > 0 then
							left[#left + 1] = tostring(st.Id) .. "." .. field .. ": " .. table.concat(hits, ",")
						end
					end
				end
				T.check(Steps ~= nil and #left == 0, "device words: no tutorial step names a key on a touch screen", table.concat(left, "; "))
				local UN = shared("UpdateNotes")
				left = {}
				for _, note in ipairs(UN and UN.Notes or {}) do
					for _, line in ipairs(note.Lines or {}) do
						if #keyWords(DW.Text(line)) > 0 then
							left[#left + 1] = "v" .. tostring(note.Version) .. ": " .. DW.Text(line)
						end
					end
				end
				T.check(UN ~= nil and #left == 0, "device words: no update note line names a key on a touch screen (the UPDATES window)", table.concat(left, " || "))
			end)
			T.check(ok, "device words: the pure checks ran", tostring(err))
		end
		device(old[1], old[2], old[4])
		UIS.MouseEnabled = old[3]

		-- the display points on a touch-only 667x375 phone
		at(667, 375, true, "device words", function(tag)
			-- a server toast
			send({ { "Press E at the gate to claim this home!", "info" } })
			local texts = {}
			for _, t in ipairs(toasts()) do
				texts[#texts + 1] = t.Label and t.Label.Text or ""
			end
			local joined = table.concat(texts, " | ")
			T.check(joined:find("Tap at the gate", 1, true) ~= nil and #keyWords(joined) == 0, tag .. ": the toast reads 'Tap at the gate'", joined)
			KC.advance(8)
			-- the tutorial card: step "claim" (body + objective "Press E at a free gate")
			local index, st, total = claimStep()
			if T.check(index ~= nil, tag .. ": (setup) a tutorial step with 'press E' in its text and objective") then
				sendStep(index, st, total)
				KC.advance(12) -- the typewriter runs out
				local gui, body, hint = tutorialTexts()
				local seen = {}
				for _, d in ipairs(gui and gui:GetDescendants() or {}) do
					if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and #keyWords(d.Text) > 0 then
						seen[#seen + 1] = d.Name .. ": " .. d.Text
					end
				end
				T.check(gui ~= nil and #seen == 0, tag .. ": the tutorial card names no key", table.concat(seen, " || "))
				T.check(hint and hint.Text:find("Tap at a free gate", 1, true) ~= nil, tag .. ": the objective reads 'Tap at a free gate'", hint and hint.Text or "no Hint")
				T.check(body == nil or body.Text:find("free gate and tap to make it yours", 1, true) ~= nil, tag .. ": the body reads '...a free gate and tap to make it yours'", body and body.Text or "")
				endTutorial(total)
			end
		end)

		-- (C4 review 2) a touch-only 360x640 phone (its RUN / DASH shown): every step whose text or objective names a key opens
		-- its card when the player taps the guide, and the card names no key. The touch words take a line more, and at steps
		-- 10, 15 and 17 no spot held the compact card at 0.7 (00688a4e: only the quest strip, its "+" gone, the step unread)
		phoneAt(360, 640, "tutorial on a small phone", function(tag)
			local Steps = shared("TutorialSteps")
			local list = Steps and Steps.Steps or {}
			local total, tried, shut, named = #list, 0, {}, {}
			for i, st in ipairs(list) do
				if #keyWords(st.Text) > 0 or #keyWords(st.Hint) > 0 then
					tried = tried + 1
					sendStep(i, st, total)
					KC.advance(12) -- the typewriter runs out
					local gui = pg():FindFirstChild("NimbusTutorial")
					local main = gui and gui:FindFirstChild("Main", true)
					local toggle = gui and gui:FindFirstChild("Toggle", true)
					if main and not shown(main) and toggle then
						Mock.Click(toggle) -- the player taps the guide
						KC.advance(1)
					end
					if not (main and shown(main)) then
						shut[#shut + 1] = fmt("%d (%s)", i, tostring(st.Title))
					else
						for _, d in ipairs(gui:GetDescendants()) do
							if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and shown(d) and #keyWords(d.Text) > 0 then
								named[#named + 1] = fmt("%d %s: %s", i, d.Name, d.Text)
							end
						end
					end
				end
			end
			T.check(tried >= 5, tag .. ": (setup) the steps that name a key", tostring(tried))
			T.check(#shut == 0, tag .. ": every step that names a key opens its card when the guide is tapped", table.concat(shut, ", "))
			T.check(#named == 0, tag .. ": ...and the open card names no key", table.concat(named, " || "))
			endTutorial(total)
		end)

		-- the loading tips on a touch-only phone: every tip shown names no key (a keyboard-only one is skipped)
		local folder = ROOTS["first"] and Mock.GetPath(ROOTS["first"]) or nil
		local script = folder and folder:FindFirstChild("LoadingScreen") or nil
		local Config = shared("Config")
		local attr = (Config and Config.Attr and Config.Attr.ProfileLoaded) or "ProfileLoaded"
		if T.check(script ~= nil, "device words: (setup) the loading screen script") then
			local o = { UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
			UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = true, false, false
			local lp = game:GetService("Players").LocalPlayer
			local before = {}
			for _, g in ipairs(pg():GetChildren()) do
				before[g] = true
			end
			lp:SetAttribute(attr, nil)
			Mock.RunScript(script)
			KC.advance(0.6)
			local gui = nil
			for _, g in ipairs(pg():GetChildren()) do
				if not before[g] and g.Name == "NimbusLoading" then
					gui = g
				end
			end
			local tip = gui and gui:FindFirstChild("Tip", true)
			local UN = shared("UpdateNotes")
			local seen, bad = {}, {}
			for _ = 1, 2 * #(UN and UN.Tips or {}) + 2 do
				if tip then
					seen[tip.Text] = true
					if #keyWords(tip.Text) > 0 then
						bad[tip.Text] = true
					end
				end
				KC.advance(5.1)
			end
			local list, n = {}, 0
			for text in pairs(bad) do
				list[#list + 1] = text
			end
			for _ in pairs(seen) do
				n = n + 1
			end
			T.check(tip ~= nil and n >= 3, "device words: (setup) the loading screen shows its tips", tostring(n))
			T.check(#list == 0, "device words: no loading tip names a key on a touch screen", table.concat(list, " || "))
			lp:SetAttribute(attr, true)
			KC.advance(4)
			UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = o[1], o[2], o[3]
			Mock.SetViewport(1920, 1080)
			KC.advance(0.1)
		end
		KC.flushErrors("pta_device_words")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C4 world signs: synthetic copies of the three marked signs (the tag and attribute as DeviceWords.Mark sets them)
	----------------------------------------------------------------------------------------------------------------
	local WorldTag = shared("WorldTag")
	local function signText(parent, name, text, role, px, props)
		local label
		if WorldTag and type(WorldTag.Text) == "function" then
			label = WorldTag.Text(parent, name, text, role, px, nil, props)
		else
			label = Instance.new("TextLabel")
			label.Name, label.Text, label.TextSize = name, text, px
			for k, v in pairs(props or {}) do
				label[k] = v
			end
			label.Parent = parent
		end
		label:SetAttribute(ATTR, text)
		game:GetService("CollectionService"):AddTag(label, TAG)
		return label
	end
	local function frame(parent, name, props)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		for k, v in pairs(props) do
			f[k] = v
		end
		f.Parent = parent
		return f
	end
	-- -> { Root, Nameplate = { Gui, Plate, Sub, LineW }, Board = { Gui, Info }, Card = { Gui, Plate, Info } }. late: the
	-- nameplate's line has no width yet when the sign enters the game (as a billboard not laid out reads AbsoluteSize 0);
	-- the caller gives it LineW
	local function buildSigns(late)
		local root = Instance.new("Model")
		root.Name = "PtaSigns"
		local part = Instance.new("Part")
		part.Name = "Board"
		part.Anchored = true
		part.Size = Vector3.new(7, 2.6, 0.4)
		part.Position = Vector3.new(0, 300, 0)
		part.Parent = root
		-- the gate nameplate (LobbyBuilder homeNameplate: a 460 x 110 pixel tag, the plate as wide as its longer line)
		local npGui = Instance.new("BillboardGui")
		npGui.Name = "Nameplate"
		npGui.Size = UDim2.fromOffset(460, 110)
		npGui.Adornee = part
		npGui.Parent = part
		local plate = frame(npGui, "Plate", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(282, 83) })
		local texts = frame(plate, "Texts", { Position = UDim2.fromOffset(83, 0), Size = UDim2.new(0, 183, 1, -5) })
		frame(texts, "NameLabel", { Size = UDim2.fromOffset(183, 32), Position = UDim2.fromOffset(0, 8) })
		local sub = signText(texts, "SubLabel", "Press E at the gate", "Body", 20, { Position = UDim2.fromOffset(0, 41), Size = UDim2.fromOffset(183, 26),
			TextXAlignment = Enum.TextXAlignment.Left })
		-- (LobbyBuilder's layout: the texts as wide as the line, the plate 83 + that + 16, never under 230)
		local lineW = math.ceil(sub.TextBounds.X)
		sub.Size = UDim2.fromOffset(lineW, 26)
		texts.Size = UDim2.new(0, lineW, 1, -5)
		plate.Size = UDim2.fromOffset(math.max(230, 83 + lineW + 16), 83)
		-- the FREE HOME board (HomeBuilder buildClaimSign: a 7 x 2.6 stud SurfaceGui at 50 px a stud, a 340 x 40 line at 30 px)
		local bGui = Instance.new("SurfaceGui")
		bGui.Name = "ClaimGui"
		bGui.Face = Enum.NormalId.Back
		bGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		bGui.PixelsPerStud = 50
		bGui.Adornee = part
		bGui.Parent = part
		local panel = frame(bGui, "Panel", { Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10) })
		local info = signText(panel, "Info", "Press E at the gate", "Body", 30, { Position = UDim2.fromOffset(0, 66), Size = UDim2.fromOffset(340, 40),
			TextXAlignment = Enum.TextXAlignment.Center })
		-- the Food Machine's card (HomeBuilder Kit.sign: a 360 x 120 tag, rows as wide as the plate less its padding)
		local cGui = Instance.new("BillboardGui")
		cGui.Name = "MachineSign"
		cGui.Size = UDim2.fromOffset(360, 120)
		cGui.Adornee = part
		cGui.Parent = part
		local cPlate = frame(cGui, "Plate", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(250, 90) })
		local row = signText(cPlate, "Info", "Berries -> XP: press E", "Body", 20, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40),
			Size = UDim2.new(1, -24, 0, 24), TextXAlignment = Enum.TextXAlignment.Center })
		-- (tagFit: the card as wide as its widest row and its padding)
		cPlate.Size = UDim2.fromOffset(math.max(250, math.ceil(row.TextBounds.X) + 24), 90)
		if late then
			sub.Size = UDim2.fromOffset(0, 26)
		end
		root.Parent = workspace
		return { Root = root, Nameplate = { Gui = npGui, Plate = plate, Texts = texts, Sub = sub, LineW = lineW }, Board = { Gui = bGui, Info = info },
			Card = { Gui = cGui, Plate = cPlate, Info = row } }
	end
	-- the sign's words fit: the text inside its label, the label inside every box above it
	local function signFits(label)
		local issues = {}
		local tb = label.TextBounds
		if tb.X > label.AbsoluteSize.X + 1 then
			issues[#issues + 1] = fmt("text %.0f px in a %.0f px label", tb.X, label.AbsoluteSize.X)
		end
		local textR = label.AbsolutePosition.X + (label.AbsoluteSize.X + tb.X) / 2 -- (centred text: the worst side)
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			textR = label.AbsolutePosition.X + tb.X
		end
		local cur = label.Parent
		while cur and cur:IsA("GuiObject") do
			local r = cur.AbsolutePosition.X + cur.AbsoluteSize.X
			if textR > r + 1 then
				issues[#issues + 1] = fmt("text right %.0f past %s right %.0f", textR, cur.Name, r)
			end
			cur = cur.Parent
		end
		return #issues == 0, table.concat(issues, "; ")
	end
	local function tapped(kind)
		Mock.FireSignal(UIS, "LastInputTypeChanged", Enum.UserInputType[kind])
		KC.advance(0.2)
	end

	S.pta_world_signs = guarded("pta_world_signs", function()
		-- (held-calls TOUCHWORDS) no real sign is marked any more and "press E" reads the shorter "tap": the resize logic
		-- (DeviceWords.Mark / Watch, kept for a future sign) is tested on these synthetic marked signs and on the real
		-- nameplate's plate (ok4) with test-only touch words longer than the keyboard's (the old "tap the button" lines),
		-- put at the front of DeviceWords.Touch for this scenario and taken off after it
		local DWT = shared("DeviceWords")
		local LONG = { { "Press E at the gate", "Tap the button at the gate" }, { "Berries -> XP: press E", "Berries -> XP: tap the button" } }
		if not T.check(DWT ~= nil and type(DWT.Touch) == "table", "world signs: (setup) DeviceWords.Touch") then
			return
		end
		for i, pair in ipairs(LONG) do
			table.insert(DWT.Touch, i, pair)
		end
		local old = { UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		local signs = buildSigns()
		local built = {
			plate = signs.Nameplate.Plate.Size, texts = signs.Nameplate.Texts.Size, sub = signs.Nameplate.Sub.Size, npGui = signs.Nameplate.Gui.Size,
			cPlate = signs.Card.Plate.Size, info = signs.Board.Info.TextSize,
		}
		local ok, err = pcall(function()
			-- a phone
			device(true, false, false)
			tapped("Touch")
			for _, s in ipairs({ { "gate nameplate", signs.Nameplate.Sub, "Tap the button at the gate" }, { "FREE HOME board", signs.Board.Info, "Tap the button at the gate" },
				{ "Food Machine sign", signs.Card.Info, "Berries -> XP: tap the button" } }) do
				local label = s[2]
				T.check(label.Text == s[3] and #keyWords(label.Text) == 0, "world signs: the " .. s[1] .. " reads '" .. s[3] .. "' on a phone", label.Text)
				local fits, why = signFits(label)
				T.check(fits, "world signs: the " .. s[1] .. "'s touch words fit the sign", why)
			end
			T.check(signs.Board.Info.TextSize >= 14 and signs.Board.Info.TextSize < built.info, "world signs: the fixed board's line steps down to fit, never under 14 px",
				tostring(signs.Board.Info.TextSize))
			T.check(signs.Nameplate.Sub.TextSize == 20 and signs.Card.Info.TextSize == 20, "world signs: the pixel tags keep their text size (their cards grow)",
				signs.Nameplate.Sub.TextSize .. " / " .. signs.Card.Info.TextSize)
			-- a line the server writes stands as written; the free line comes back in touch words
			signs.Nameplate.Sub.Text = "Home Level 3"
			KC.advance(0.2)
			T.check(signs.Nameplate.Sub.Text == "Home Level 3" and signs.Nameplate.Plate.Size == built.plate,
				"world signs: an owner's line (written by the server) stands as written, the plate as built", signs.Nameplate.Sub.Text .. " " .. tostring(signs.Nameplate.Plate.Size))
			signs.Nameplate.Sub.Text = "Press E at the gate"
			KC.advance(0.2)
			T.check(signs.Nameplate.Sub.Text == "Tap the button at the gate", "world signs: a gate freed again reads touch words", signs.Nameplate.Sub.Text)
			-- (C4 review 2) the server lays the nameplate out after each line it writes (LobbyBuilder homeNameplate layout: the
			-- line, the texts and the plate as wide as the line it wrote), and those sizes reach the client after the line: a
			-- gate claimed, then freed again, its plate laid out for "Press E at the gate" over the plate grown for the touch
			-- words. The sign is fitted again from the server's sizes (00688a4e left the touch words 54 px past the plate)
			local np = signs.Nameplate
			local function serverLayout(line)
				local w = math.ceil(Mock.TextExtentOf(line, np.Sub.TextSize, np.Sub.TextSize))
				np.Sub.Size = UDim2.fromOffset(w, 26)
				np.Texts.Size = UDim2.new(0, w, 1, -5)
				np.Plate.Size = UDim2.fromOffset(math.max(230, 83 + w + 16), 83)
				pcall(function()
					np.Sub:GetPropertyChangedSignal("AbsoluteSize"):Fire() -- (the mock fires it only when asked)
				end)
				KC.advance(0.2)
			end
			np.Sub.Text = "Home Level 3"
			KC.advance(0.2)
			serverLayout("Home Level 3")
			np.Sub.Text = "Press E at the gate"
			KC.advance(0.2)
			serverLayout("Press E at the gate")
			local fitsFreed, whyFreed = signFits(np.Sub)
			T.check(np.Sub.Text == "Tap the button at the gate" and fitsFreed, "world signs: a gate freed again, laid out by the server after its line, fits its touch words",
				np.Sub.Text .. ": " .. whyFreed .. " (plate " .. tostring(np.Plate.Size) .. ")")
			-- the keyboard words afterwards: the plate as the server laid it out
			device(false, true, false)
			tapped("Keyboard")
			T.check(np.Sub.Text == "Press E at the gate" and np.Plate.Size == built.plate, "world signs: ...and back on a keyboard the plate is as the server laid it out",
				np.Sub.Text .. " " .. tostring(np.Plate.Size))
			device(true, false, false)
			tapped("Touch")
			-- a sign streamed in while on touch
			local late = buildSigns()
			KC.advance(0.2)
			T.check(late.Nameplate.Sub.Text == "Tap the button at the gate", "world signs: a sign streamed in on a phone reads touch words", late.Nameplate.Sub.Text)
			late.Root:Destroy()
			-- a pad on a console
			device(false, false, true)
			tapped("Gamepad1")
			T.check(signs.Nameplate.Sub.Text == "Press X at the gate" and signs.Card.Info.Text == "Berries -> XP: press X", "world signs: a gamepad reads 'press X'",
				signs.Nameplate.Sub.Text .. " / " .. signs.Card.Info.Text)
			-- the keyboard: the signs as built
			device(false, true, false)
			tapped("Keyboard")
			T.check(signs.Nameplate.Sub.Text == "Press E at the gate" and signs.Board.Info.Text == "Press E at the gate" and signs.Card.Info.Text == "Berries -> XP: press E",
				"world signs: a keyboard reads 'press E'", signs.Nameplate.Sub.Text .. " / " .. signs.Card.Info.Text)
			T.check(signs.Nameplate.Plate.Size == built.plate and signs.Nameplate.Texts.Size == built.texts and signs.Nameplate.Sub.Size == built.sub
				and signs.Nameplate.Gui.Size == built.npGui and signs.Card.Plate.Size == built.cPlate and signs.Board.Info.TextSize == built.info,
				"world signs: back on a keyboard every sign is as built (sizes, text size)")
		end)
		signs.Root:Destroy()

		-- (C4 review) the per-sign state: a sign that leaves the game (streamed out, a Food Machine sign rebuilt) is forgotten
		-- (its state held the label, so it was kept for the whole session) and put back as built; streamed in again it reads
		-- this device's words afresh. A line laid out only after its words were set (AbsoluteSize 0) grows its plate by the
		-- overflow, not by the whole line
		local DW = shared("DeviceWords")
		local ok2, err2 = pcall(function()
			if not T.check(DW ~= nil and type(DW._Watched) == "function", "world signs: (setup) DeviceWords._Watched") then
				return
			end
			device(true, false, false)
			tapped("Touch")
			local n0 = DW._Watched()
			local again = buildSigns()
			KC.advance(0.2)
			local sub = again.Nameplate.Sub
			T.check(DW._Watched() == n0 + 3 and sub.Text == "Tap the button at the gate", "world signs: (setup) the three signs are watched, in touch words",
				n0 .. " -> " .. DW._Watched() .. ", " .. sub.Text)
			again.Root.Parent = nil
			KC.advance(0.2)
			T.check(DW._Watched() == n0, "world signs: a sign that leaves the game is forgotten (no state kept for it)", n0 .. " -> " .. DW._Watched())
			T.check(sub.Text == "Press E at the gate" and again.Nameplate.Plate.Size == UDim2.fromOffset(math.max(230, 83 + again.Nameplate.LineW + 16), 83),
				"world signs: ...and put back as built", sub.Text .. " " .. tostring(again.Nameplate.Plate.Size))
			again.Root.Parent = workspace
			KC.advance(0.2)
			T.check(sub.Text == "Tap the button at the gate" and DW._Watched() == n0 + 3, "world signs: the same sign streamed in again reads touch words",
				sub.Text .. ", " .. DW._Watched())
			device(false, true, false)
			tapped("Keyboard")
			T.check(sub.Text == "Press E at the gate", "world signs: ...and follows the device after that", sub.Text)
			again.Root:Destroy()
			KC.advance(0.2)
			T.check(DW._Watched() == n0, "world signs: a destroyed sign is forgotten", n0 .. " -> " .. DW._Watched())
		end)
		local ok3, err3 = pcall(function()
			device(true, false, false)
			tapped("Touch")
			local ref = buildSigns()
			KC.advance(0.2)
			local wantW = ref.Nameplate.Plate.Size.X.Offset
			ref.Root:Destroy()
			local late = buildSigns(true)
			KC.advance(0.2)
			T.check(late.Nameplate.Sub.AbsoluteSize.X == 0 and late.Nameplate.Sub.Text == "Tap the button at the gate",
				"world signs: (setup) a line with no width yet when its touch words are set", tostring(late.Nameplate.Sub.AbsoluteSize.X))
			-- the engine lays it out (the mock fires a label's AbsoluteSize change only when asked)
			late.Nameplate.Sub.Size = UDim2.fromOffset(late.Nameplate.LineW, 26)
			pcall(function()
				late.Nameplate.Sub:GetPropertyChangedSignal("AbsoluteSize"):Fire()
			end)
			KC.advance(0.2)
			local gotW = late.Nameplate.Plate.Size.X.Offset
			T.check(math.abs(gotW - wantW) <= 1, "world signs: a line laid out late grows its plate by the overflow only (as a line laid out at once)",
				"plate " .. gotW .. " px, laid out at once " .. wantW .. " px")
			local fits, why = signFits(late.Nameplate.Sub)
			T.check(fits, "world signs: ...and its touch words fit", why)
			late.Root:Destroy()
		end)
		-- (C4 review 3) the real free gate's nameplate (LobbyBuilder homeNameplate, laid out by the server for SpotService's
		-- free lines, cloned so the server's layout listeners stay behind as they do for a client, marked as SpotService marks
		-- it) on phones: a grown plate keeps 12 px clear of each screen side and its touch words fit it at 14 px or more.
		-- cee01757 grew it by the whole overflow with no screen cap (301 -> 359 px in this mock, 293 -> 349 px with the
		-- renderer's fonts: half a pixel and 5 px from the sides of a 360 px phone). A turn of the phone fits it again; back
		-- on a keyboard it is as the server laid it out
		local vp0 = { Mock.Viewport.X, Mock.Viewport.Y }
		local ok4, err4 = pcall(function()
			local LB = req(ROOTS["server"] .. "/Services/LobbyBuilder")
			if not T.check(LB and type(LB.Build) == "function", "world signs: (setup) LobbyBuilder") then
				return
			end
			local before = {}
			for _, c in ipairs(workspace:GetChildren()) do
				before[c] = true
			end
			local context = Mock.Context
			Mock.Context = "server"
			local okB, info = pcall(function()
				local lobby = LB.Build()
				local spot = type(lobby) == "table" and type(lobby.Spots) == "table" and lobby.Spots[1] or nil
				if spot and spot.NameLabel and spot.SubLabel then
					spot.NameLabel.Text, spot.SubLabel.Text = "Free home", "Press E at the gate"
				end
				return spot
			end)
			Mock.Context = context
			local gui = okB and info and info.Nameplate and info.Nameplate:Clone() or nil
			for _, c in ipairs(workspace:GetChildren()) do
				if not before[c] and not c:IsA("Camera") and not c:IsA("Terrain") then
					c:Destroy()
				end
			end
			KC.advance(0.3)
			local sub = gui and gui:FindFirstChild("SubLabel", true)
			local plate = gui and gui:FindFirstChild("Plate", true)
			if not T.check(sub ~= nil and plate ~= nil and sub.Text == "Press E at the gate", "world signs: (setup) the real gate nameplate, laid out for the free lines",
				tostring(okB) .. " " .. tostring(info and info.SubLabel and info.SubLabel.Text or info)) then
				return
			end
			local anchor = Instance.new("Part")
			anchor.Name = "PtaRealNameplate"
			anchor.Anchored = true
			anchor.Position = Vector3.new(0, 300, 0)
			anchor.Parent = workspace
			gui.Adornee = anchor
			gui.Parent = anchor
			local built = { plate = plate.Size, sub = sub.Size, px = sub.TextSize }
			local DW2 = shared("DeviceWords")
			DW2.Mark(sub, "Press E at the gate")
			device(true, false, false)
			tapped("Touch")
			local function phone(w, h, how)
				local tagS = fmt("world signs: the real gate nameplate at %dx%d%s", w, h, how or "")
				local pw = plate.AbsoluteSize.X
				T.check(sub.Text == "Tap the button at the gate" and pw <= w - 24 + 0.5, tagS .. ": its plate keeps 12 px clear of each screen side",
					fmt("plate %.0f px on a %d px screen (built %d px), '%s'", pw, w, built.plate.X.Offset, sub.Text))
				local fits, why = signFits(sub)
				T.check(fits and sub.TextSize >= 14, tagS .. ": its touch words fit the plate at 14 px or more", why .. " (" .. sub.TextSize .. " px)")
			end
			for _, s in ipairs({ { 360, 640 }, { 390, 844 }, { 640, 360 }, { 667, 375 }, { 844, 390 } }) do
				Mock.SetViewport(s[1], s[2])
				KC.advance(0.2)
				phone(s[1], s[2])
			end
			-- turned back to portrait on the same sign (no new words, no new layout: the screen alone changed)
			Mock.SetViewport(360, 640)
			KC.advance(0.2)
			phone(360, 640, ", turned from 844x390")
			device(false, true, false)
			tapped("Keyboard")
			T.check(sub.Text == "Press E at the gate" and plate.Size == built.plate and sub.Size == built.sub and sub.TextSize == built.px,
				"world signs: ...and back on a keyboard the real nameplate is as the server laid it out", sub.Text .. " " .. tostring(plate.Size) .. " " .. sub.TextSize)
			anchor:Destroy()
		end)
		Mock.SetViewport(vp0[1], vp0[2])
		device(old[1], old[2], old[4])
		UIS.MouseEnabled = old[3]
		tapped("Keyboard")
		for _, pair in ipairs(LONG) do
			for i = #DWT.Touch, 1, -1 do
				if DWT.Touch[i] == pair then
					table.remove(DWT.Touch, i)
				end
			end
		end
		T.check(ok, "world signs: the checks ran", tostring(err))
		T.check(ok2, "world signs: the state checks ran", tostring(err2))
		T.check(ok3, "world signs: the late layout checks ran", tostring(err3))
		T.check(ok4, "world signs: the real nameplate checks ran", tostring(err4))
		KC.flushErrors("pta_world_signs")
	end)

	----------------------------------------------------------------------------------------------------------------
	-- C4 pta_device_switch: a touch laptop, tapped then typed on
	----------------------------------------------------------------------------------------------------------------
	S.pta_device_switch = guarded("pta_device_switch", function()
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled }
		Mock.SetViewport(1280, 720)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = true, true, true, false
		tapped("Keyboard")
		KC.advance(9)
		local signs = buildSigns()
		local NpcController = client("Controllers/NpcController")
		local index, st, total = claimStep()
		local ok, err = pcall(function()
			-- typed on: keyboard words (the tutorial card, Sparky Fox's dialog, a live toast, the signs)
			if index then
				sendStep(index, st, total)
				KC.advance(12)
			end
			-- Sparky Fox (the run / dash / battle keys), built here as the world-sign audits do when the run has no NPCs
			local CS = game:GetService("CollectionService")
			if #CS:GetTagged("NC_Npc") == 0 then
				local NS = req(ROOTS["server"] .. "/Services/NpcService")
				local Config = shared("Config")
				if NS and type(NS.Init) == "function" and Config then
					local spots = {}
					for i = 1, 6 do
						local a = (i - 1) * math.pi / 3
						local pos = Config.Lobby.Origin + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
						spots[i] = CFrame.new(pos, Vector3.new(Config.Lobby.Origin.X, pos.Y, Config.Lobby.Origin.Z))
					end
					pcall(NS.Init, { NpcSpots = spots })
					KC.advance(1.5)
				end
			end
			local sparky = nil
			for _, m in ipairs(CS:GetTagged("NC_Npc")) do
				if m:GetAttribute("NpcId") == "sparky_fox" or m.Name:lower():find("sparky", 1, true) then
					sparky = m
				end
			end
			if sparky then
				local lp = game:GetService("Players").LocalPlayer
				local at = sparky:GetPivot()
				pcall(Mock.Teleport, lp, at.Position + at.LookVector * 6 + Vector3.new(0, 3, 0))
				KC.advance(0.5)
			end
			local opened = NpcController and type(NpcController.Open) == "function" and NpcController.Open("sparky_fox")
			KC.advance(1)
			send({ { "Press E at the gate to claim this home!", "info", 8 } })
			T.check(toastWith("Press E at the gate to claim this home!") ~= nil and signs.Nameplate.Sub.Text == "Press E at the gate",
				"device switch: a touch laptop typed on reads 'Press E' (toast, sign)")
			-- tapped: the live toast, a new toast, the tutorial card, the open NPC dialog and the signs in touch words
			tapped("Touch")
			KC.advance(1)
			-- (held-calls TOUCHWORDS) "press E" reads "tap" (was "tap the button"); the signs here are synthetic marked ones
			T.check(toastWith("Tap at the gate to claim this home!") ~= nil, "device switch: a tap re-words the live toast")
			send({ { "Pick a free home: press E at its gate!", "info", 8 } })
			T.check(toastWith("Pick a free home: tap at its gate!") ~= nil, "device switch: a new toast after a tap reads 'tap'")
			T.check(signs.Nameplate.Sub.Text == "Tap at the gate" and signs.Card.Info.Text == "Berries -> XP: tap", "device switch: a tap re-words the (marked) world signs",
				signs.Nameplate.Sub.Text)
			if T.check(index ~= nil, "device switch: (setup) the claim step") then
				KC.advance(12)
				local _, body, hint = tutorialTexts()
				T.check(hint and hint.Text:find("Tap at a free gate", 1, true) ~= nil and body and #keyWords(body.Text) == 0, "device switch: a tap re-words the tutorial card",
					(hint and hint.Text or "no Hint") .. " | " .. (body and body.Text or "no Body"))
			end
			if T.check(opened == true, "device switch: (setup) Sparky Fox's dialog opens") then
				local dgui = pg():FindFirstChild("NimbusNpcDialog")
				local line = dgui and dgui:FindFirstChild("Line", true)
				KC.advance(6)
				T.check(line and #keyWords(line.ContentText or line.Text) == 0, "device switch: a tap re-words the open NPC dialog", line and (line.ContentText or line.Text) or "no Line")
				NpcController.Close()
				KC.advance(0.5)
			end
			-- typed on again: keyboard words
			tapped("Keyboard")
			KC.advance(12)
			T.check(signs.Nameplate.Sub.Text == "Press E at the gate", "device switch: typing turns the signs back to 'Press E'", signs.Nameplate.Sub.Text)
			if index then
				local _, _, hint = tutorialTexts()
				T.check(hint and hint.Text:find("Press E", 1, true) ~= nil, "device switch: typing turns the tutorial card back to 'Press E'", hint and hint.Text or "no Hint")
				-- (C4 review 2) a card the player folded stays folded, and the body is not typed out again, when the device
				-- changes (00688a4e read the re-worded step as new words from Nimbus: the card unfolded, the body re-typed)
				local gui, body = tutorialTexts()
				local main = gui and gui:FindFirstChild("Main", true)
				local fold = gui and gui:FindFirstChild("Fold", true)
				if main and shown(main) and fold then
					Mock.Click(fold)
					KC.advance(1)
				end
				if T.check(main ~= nil and not shown(main), "device switch: (setup) the player folds the tutorial card") then
					tapped("Touch")
					KC.advance(0.3)
					local _, _, hint2 = tutorialTexts()
					T.check(not shown(main), "device switch: a card the player folded stays folded when the device changes")
					T.check(hint2 and hint2.Text:find("Tap at a free gate", 1, true) ~= nil and body and #keyWords(body.Text) == 0,
						"device switch: ...its words re-worded all the same", (hint2 and hint2.Text or "no Hint") .. " | " .. (body and body.Text or "no Body"))
					T.check(body and body.MaxVisibleGraphemes == -1, "device switch: ...and its body is not typed out again",
						tostring(body and body.MaxVisibleGraphemes))
					tapped("Keyboard")
					KC.advance(0.3)
				end
			end
		end)
		if index then
			pcall(endTutorial, total)
		end
		signs.Root:Destroy()
		-- (C4 review 3) a toast that waited is worded again for the device in use when it comes back: on a touch laptop at
		-- 844x390 (a player's full HUD) the ring's start toast, sent after a tap, waits behind the between-round card; a key is
		-- pressed; the card goes. 2398361b queued the shown words, so it came back as "... Tap the battle buttons" on a keyboard
		-- (held-calls TOUCHWORDS: a phone's start toast now drops the key list)
		local RING_KEYS = "Champion Ring, round 9: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash"
		local RING_TAP = "Champion Ring, round 9: Obsidian Phoenix!"
		local Cfg = shared("Config")
		local CASH, GEMS = (Cfg and Cfg.Attr.Cash) or "Cash", (Cfg and Cfg.Attr.Gems) or "Gems"
		local LPs = game:GetService("Players").LocalPlayer
		local oldStrips = { LPs:GetAttribute(CASH), LPs:GetAttribute(GEMS) }
		local function ringToast()
			for _, t in ipairs(toasts()) do
				if t.Label and t.Label.Text:sub(1, 22) == RING_KEYS:sub(1, 22) then
					return t.Label.Text
				end
			end
			return nil
		end
		Mock.SetViewport(844, 390)
		LPs:SetAttribute(CASH, 48200)
		LPs:SetAttribute(GEMS, 320)
		tapped("Touch")
		KC.advance(9)
		local d = newBattle("Ring", 8)
		local ok2, err2 = pcall(function()
			if not T.check(d ~= nil, "device switch: (setup) a ring round") then
				return
			end
			d.start()
			d.finish(ringWon(8))
			KC.advance(0.9)
			local bg = pg():FindFirstChild("NimbusBattle")
			local card = bg and bg:FindFirstChild("NextRoundCard", true)
			if not T.check(card ~= nil and shown(card), "device switch: (setup) the between-round card shows") then
				return
			end
			send({ { RING_KEYS, "info", 8 } })
			T.check(ringToast() == nil, "device switch: (setup) the ring's start toast waits behind the between-round card", tostring(ringToast()))
			tapped("Keyboard")
			KC.advance(0.5)
			d.finish(ringFinal(8))
			local waited = 0
			while not ringToast() and waited < 9.5 do
				KC.advance(0.5)
				waited = waited + 0.5
			end
			T.check(ringToast() == RING_KEYS, "device switch: a toast that waited behind the card, a key pressed meanwhile, comes back in keyboard words",
				tostring(ringToast()) .. " (touch words: " .. RING_TAP .. ") after " .. waited .. " s")
		end)
		pcall(closeBattle)
		LPs:SetAttribute(CASH, oldStrips[1])
		LPs:SetAttribute(GEMS, oldStrips[2])
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = old[3], old[4], old[5], old[6]
		tapped("Keyboard")
		Mock.SetViewport(old[1], old[2])
		KC.advance(9)
		T.check(ok, "device switch: the checks ran", tostring(err))
		T.check(ok2, "device switch: the waiting toast checks ran", tostring(err2))
		KC.flushErrors("pta_device_switch")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
