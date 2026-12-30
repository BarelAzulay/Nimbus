-- smoke_hc_pcmenu.lua: the held-calls lane `hc-pcmenu` (owner decision 92, .superpowers/held-calls/WAVE_hc-pc.md section 5): the
-- walking screen of a PC in the round keys' family. PC world (tools/smoke.py registers every scenario of this file).
--   hc_pcm_menu_places   the four round menu keys and the fold key: places, sizes, whole px, no scale, band and health card
--   hc_pcm_menu_states   gold / "!" / "can be paid" / grey, folding and unfolding, the fold key's badge
--   hc_pcm_caps          the letters P B H M G on their keys: tucked, off the screen's edge, off the key above; away in my fight
--                        and with a gamepad in the hand
--   hc_pcm_keys_open     each letter opens its window, the second press closes it, H in a match only says why
--   hc_pcm_keys_off      every reason for a letter to do nothing, one by one
--   hc_pcm_keys_free     the letters fire nothing else; the fight's and the camera's keys open no window
--   hc_pcm_wallet        the money chips: place, size, "+7", three moneys, the published box
--   hc_pcm_gift          the Gift key: its right edge is the coin line's, its place, badge, clock, hidden in a match, G
--   hc_pcm_goal          the goal line: place, whole words, count, track, "+"; one click opens the card, clear of the words
--   hc_pcm_words         the first visits' words, the pointed key's word with a free cursor, none in my fight
--   hc_pcm_clear         no two parts on each other at every PC size: the card open, the line, a match
--   hc_pcm_resize        720 -> 1440 -> 1080 -> 720: keys built again at the new cell, states kept, nothing left over
--   hc_pcm_touch_same    a touch laptop with Roblox's thumbstick: the phone's keys, no caps, no letters
-- Plain Lua 5.1 syntax only; the screen, the input and the state are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local fmt = string.format

if (ARGS and ARGS.context or "server") == "server" then
	return {}
end

local S = {}
local KC = _G.KC
local UIS = game:GetService("UserInputService")
local lp = game:GetService("Players").LocalPlayer
local BAND = 58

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
local function rect(obj)
	local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
	local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
end
local function show(r)
	return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
end
local function is(r, x, y, w, h)
	return r ~= nil and math.abs(r.X - x) < 0.01 and math.abs(r.Y - y) < 0.01 and math.abs(r.R - r.X - w) < 0.01 and math.abs(r.B - r.Y - h) < 0.01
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
local function noScale(o)
	local cur = o
	while cur and not cur:IsA("LayerCollector") do
		local s = cur:FindFirstChildOfClass("UIScale")
		if s and s.Scale ~= 1 then
			return false
		end
		cur = cur.Parent
	end
	return true
end
-- every drawn part under `root` on whole px -> the first that is not
local function half(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiObject") and shown(d) then
			local r = rect(d)
			for _, v in pairs(r) do
				if math.abs(v - math.floor(v + 0.5)) > 1e-4 then
					return d.Name .. " " .. show(r)
				end
			end
		end
	end
	return nil
end
-- Theme.Measure at real widths for one-line texts (smoke_hc_hud3.lua's); returns the function that puts the mock's back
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

-- { width, height, S, cell, text }
local MAIN = { { 1280, 720, 1, 2, 14.4 }, { 1920, 1080, 1.5, 3, 18 }, { 2560, 1440, 2, 4, 24 } }
local ALL = { MAIN[1], MAIN[2], MAIN[3], { 3840, 2160, 3, 6, 36 }, { 3440, 1440, 2, 4, 24 }, { 960, 540, 1, 2, 14.4 }, { 1024, 576, 1, 2, 14.4 }, { 800, 600, 1, 2, 14.4 } }
local MENU = { { "Pets", "P", "Pets" }, { "Index", "B", "Index" }, { "Spot", "H", "Home" }, { "Stats", "M", "Stats" } }

local function gui(name)
	return pg():FindFirstChild(name)
end
local function find(name, part)
	local g = gui(name)
	return g and g.Enabled and g:FindFirstChild(part, true) or nil
end
local function key(id)
	return find("NimbusMenu", "MenuButton_" .. id)
end
local function foldKey()
	return find("NimbusMenu", "Toggle")
end
local function gift()
	return find("NimbusDaily", "GiftsButton")
end
local function cap(b)
	return b and b:FindFirstChild("KeyTag")
end
local function word(id)
	local e = id == "Gift" and gift() or find("NimbusMenu", "Entry_" .. id)
	return e and e:FindFirstChild("Word")
end
local function isRound(b)
	return b ~= nil and shown(b) and b:GetAttribute("Round") == true
end
local function columnTop(s)
	return 2 * math.floor((0.54 * s[2] / s[3] - 84) / 2 + 0.5)
end
local function tutorial(index)
	local Steps = shared("TutorialSteps").Steps
	local n = #Steps
	if not index then
		KC.toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		return
	end
	local step = Steps[index]
	KC.toClient("TutorialState", { Step = index, Total = n, Id = step.Id, Title = step.Title, Text = tostring(step.Text or ""), Target = step.Target,
		Chapter = step.Chapter or 1, CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, Gift = false, Done = false, Completed = false,
		Skipped = false, Reward = 0 })
end
local function closeAll()
	client("Controllers/MainMenuController").CloseWindows()
	for _, name in ipairs({ "MenuController", "ShopController", "DailyController", "PetsController", "IndexController" }) do
		local c = client("Controllers/" .. name)
		if c and type(c.Close) == "function" then
			pcall(c.Close, true)
		end
	end
end
local function lobby()
	local Config = shared("Config")
	lp:SetAttribute(Config.Attr.InMatch, false)
	lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
	KC.toClient("MatchState", nil)
	KC.toClient("PartyState", nil)
	closeAll()
	client("Controllers/MenuController").SetColumnCollapsed(false, false)
	tutorial(nil)
end
local function match()
	lp:SetAttribute(shared("Config").Attr.InMatch, true)
	KC.toClient("MatchState", KC.matchState({}))
	KC.advance(1.5)
end
local function money(cash, gems, tokens)
	local A = shared("Config").Attr
	lp:SetAttribute(A.Cash, cash)
	lp:SetAttribute(A.Gems, gems)
	lp:SetAttribute(A.Tokens, tokens)
end
local function daily(seconds, ready)
	local now = workspace:GetServerTimeNow()
	local days, tiers = {}, {}
	for i = 1, 7 do
		days[i] = { Kind = "Cash", Amount = 100, Claimed = false, Today = i == 1 }
		tiers[i] = { Min = i * 60, Kind = "Cash", Amount = 100, Claimed = false, Ready = ready == true and i == 1 }
	end
	KC.toClient("DailyState", { Loading = false, Streak = 0, Paid = 0, Weeks = 0, Pet = "week_wisp", ReadyAt = now + 9000, KeepUntil = now + 90000, Cell = 1, Repair = false,
		StaleAt = 0, Vip = false, StepBack = 0, Unlock = { Need = 600, Left = 0 }, Days = days,
		Play = { Seconds = seconds, DayEnds = now + 40000, Active = false, Tiers = tiers }, ServerNow = now })
end
-- runs fn(tag, s) in the lobby on a PC's screen; `input` = { touch, keyboard, mouse }, a PC's if none
local function at(s, label, fn, input)
	local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled, Mock.TopbarInset, Mock.TopInset }
	local A = shared("Config").Attr
	local wallet = { lp:GetAttribute(A.Cash), lp:GetAttribute(A.Gems), lp:GetAttribute(A.Tokens) }
	local restore = measureReal()
	input = input or { false, true, true }
	Mock.TopInset, Mock.TopbarInset = BAND, nil
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = input[1], input[2], input[3]
	Mock.SetViewport(s[1], s[2])
	client("Controllers/TopBarController").Refresh()
	money(nil, nil, 1250)
	lobby()
	KC.advance(1.6)
	local tag = fmt("pcm %s %dx%d", label, s[1], s[2])
	local ok, err = pcall(fn, tag, s)
	T.check(ok, tag .. ": the check ran", tostring(err))
	lobby()
	restore()
	money(wallet[1], wallet[2], wallet[3])
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
	Mock.TopbarInset, Mock.TopInset = old[6], old[7]
	Mock.SetViewport(old[1], old[2])
	KC.advance(0.6)
end
local function over(a, b)
	return math.min(a.R, b.R) - math.max(a.X, b.X) > 0.05 and math.min(a.B, b.B) - math.max(a.Y, b.Y) > 0.05
end
-- every two of `list` ({ name, rect, owner }) stand apart; a cap and a word belong to their key (the same owner)
local function apart(tag, list, least)
	local bad = {}
	for i = 1, #list do
		for j = i + 1, #list do
			if (list[i][3] == nil or list[i][3] ~= list[j][3]) and over(list[i][2], list[j][2]) then
				bad[#bad + 1] = fmt("%s %s / %s %s", list[i][1], show(list[i][2]), list[j][1], show(list[j][2]))
			end
		end
	end
	T.check(#list >= (least or 2) and #bad == 0, tag .. ": nothing lies on another", fmt("%d parts; %s", #list, table.concat(bad, "; ")))
end
local function whole(tag, label, floor)
	local w = SmokeCommon.RealWidth(label.Text, label.TextSize, label.Font, true) or 0
	T.check(label.TextSize >= floor - 0.01 and w <= label.AbsoluteSize.X + 0.5, tag .. ": '" .. label.Text .. "' is at the screen's text size and whole", fmt("%.1f px, %.1f in %.1f", label.TextSize, w, label.AbsoluteSize.X))
end
local function press(name, processed)
	Mock.FireSignal(UIS, "InputBegan", Mock.NewInput(name, "Keyboard", "Begin"), processed or false)
end
local function run(seconds)
	for _ = 1, math.ceil(seconds * 10) do
		KC.advance(0.1)
	end
end
-- `fn` with a table's function replaced
local function with(mod, name, fake, fn)
	local real = mod[name]
	mod[name] = fake
	local ok, err = pcall(fn)
	mod[name] = real
	if not ok then
		error(err, 0)
	end
end
local function myFight(fn, watch)
	with(client("Controllers/BattleController"), "GetBattle", function()
		return { Id = "pcm", Mode = "Raid", Fighter = not watch, Spectator = watch == true, Ended = false }
	end, fn)
end
local function isOpen(id)
	if id == "Pets" then
		return client("Controllers/PetsController").IsOpen() == true
	elseif id == "Index" then
		return client("Controllers/IndexController").IsOpen() == true
	elseif id == "Gift" then
		return client("Controllers/DailyController").IsOpen() == true
	end
	local w = find("NimbusMenu", "Window_" .. (id == "Spot" and "Home" or id))
	return w ~= nil and shown(w)
end
local LETTERS = { { "Pets", "P" }, { "Index", "B" }, { "Spot", "H" }, { "Stats", "M" }, { "Gift", "G" } }
local function anyOpen()
	for _, l in ipairs(LETTERS) do
		if isOpen(l[1]) then
			return l[1]
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- the menu keys
----------------------------------------------------------------------------------------------------
S.hc_pcm_menu_places = guarded("hc_pcm_menu_places", function()
	for _, s in ipairs(ALL) do
		at(s, "places", function(tag)
			local u, y0 = s[3], columnTop(s)
			for i, m in ipairs(MENU) do
				local b = key(m[1])
				if not T.check(isRound(b), tag .. ": " .. m[1] .. " is a round key") then
					return
				end
				local r = rect(b)
				T.check(is(r, 20 * u, (y0 + (i - 1) * 44) * u, 36 * u, 36 * u), tag .. ": " .. m[1] .. " in its place, its click box its 36 u disc", show(r))
				T.check(is(rect(b.Disc), r.X, r.Y, 36 * u, 36 * u) and noScale(b) and half(b) == nil, tag .. ": " .. m[1] .. " whole px, no scale", tostring(half(b)))
				T.check(b:FindFirstChild("Lip") == nil and find("NimbusMenu", "Entry_" .. m[1]):FindFirstChild("PayRim") == nil, tag .. ": " .. m[1] .. ": no stone tile")
				T.check(r.Y - 10 * u >= BAND, tag .. ": " .. m[1] .. " and its cap under the band")
			end
			local f = foldKey()
			if T.check(isRound(f), tag .. ": the fold key is a round key") then
				local r = rect(f)
				T.check(is(r, 22 * u, (y0 + 176) * u, 32 * u, 32 * u) and noScale(f) and half(f) == nil, tag .. ": the fold key in its place, 32 u", show(r))
				local vit = find("NimbusHud", "Vitals")
				T.check(r.B <= s[2] and not (vit and shown(vit) and over(r, rect(vit))), tag .. ": the column ends on the screen, off the health card", show(r))
			end
			local col = rect(find("NimbusMenu", "MenuColumn"))
			T.check(is(col, 20 * u, y0 * u, 36 * u, 208 * u), tag .. ": the column's box is its keys'", show(col))
		end)
	end
	-- the numbers of the spec's table, so that a wrong rule above cannot hide
	for _, n in ipairs({ { MAIN[1], 304 }, { MAIN[2], 456 }, { MAIN[3], 608 } }) do
		T.eq(columnTop(n[1]) * n[1][3], n[2], fmt("the column's top at %d", n[1][2]))
	end
	KC.flushErrors("hc_pcm_menu_places")
end)

S.hc_pcm_menu_states = guarded("hc_pcm_menu_states", function()
	local MC = client("Controllers/MenuController")
	local SIGN = shared("Theme").Sign
	for _, s in ipairs({ MAIN[1], MAIN[3] }) do
		at(s, "states", function(tag)
			if not T.check(isRound(key("Stats")) and isRound(foldKey()), tag .. ": (setup) round keys") then
				return
			end
			local u, y0 = s[3], columnTop(s)
			local function look(id)
				return key(id):GetAttribute("Look")
			end
			T.eq(look("Stats"), "ready", tag .. ": at rest")
			Mock.Click(key("Stats"))
			KC.advance(0.6)
			T.check(isOpen("Stats") and look("Stats") == "on" and look("Pets") == "ready", tag .. ": a click opens the window and its key turns gold")
			Mock.Click(key("Stats"))
			KC.advance(0.6)
			T.check(not isOpen("Stats") and look("Stats") == "ready", tag .. ": a second click closes it")
			MC.SetPointed("Home", true)
			T.eq(look("Spot"), "on", tag .. ": the tutorial's target is gold")
			MC.SetPointed("Home", false)
			-- a reward waits; folded, the fold key says so
			local Index, State = client("Controllers/IndexController"), client("State")
			with(Index, "ClaimableCount", function()
				return 1
			end, function()
				State.Changed:Fire()
				KC.advance(1)
				local b = key("Index"):FindFirstChild("Badge")
				T.check(b ~= nil and shown(b) and b.Face.BackgroundColor3 == SIGN.Gold, tag .. ": a waiting reward puts the gold '!' on Index")
				local fb = foldKey():FindFirstChild("Badge")
				T.check(fb == nil or not shown(fb), tag .. ": the open column's fold key has none")
				Mock.Click(foldKey())
				KC.advance(1)
				fb = foldKey():FindFirstChild("Badge")
				T.check(not shown(key("Pets")) and not shown(key("Stats")) and MC.IsColumnCollapsed(), tag .. ": a click folds the four keys away")
				T.check(is(rect(foldKey()), 22 * u, (y0 + 134) * u, 32 * u, 32 * u) and half(foldKey()) == nil, tag .. ": the fold key alone, at Stats' place", show(rect(foldKey())))
				T.check(fb ~= nil and shown(fb), tag .. ": ...with the '!' of what waits")
			end)
			State.Changed:Fire()
			KC.advance(1)
			local fb = foldKey():FindFirstChild("Badge")
			T.check(fb == nil or not shown(fb), tag .. ": ...gone with it")
			-- a lesson that points at a key brings the column back
			for i, step in ipairs(shared("TutorialSteps").Steps) do
				if type(step.Target) == "table" and step.Target.Kind == "Menu" then
					tutorial(i)
					break
				end
			end
			run(1.5)
			T.check(not MC.IsColumnCollapsed() and shown(key("Pets")), tag .. ": a lesson that points at a key unfolds them")
			tutorial(nil)
			run(1)
			T.check(is(rect(key("Pets")), 20 * u, y0 * u, 36 * u, 36 * u) and is(rect(foldKey()), 22 * u, (y0 + 176) * u, 32 * u, 32 * u), tag .. ": ...back in their places", show(rect(key("Pets"))))
			match()
			T.check(look("Spot") == "off" and key("Spot"):GetAttribute("Disabled") == true and look("Pets") == "ready", tag .. ": in a match Home is the faint grey key")
		end)
	end
	KC.flushErrors("hc_pcm_menu_states")
end)

S.hc_pcm_caps = guarded("hc_pcm_caps", function()
	local KeyTag = client("UI/KeyTag")
	for _, s in ipairs(MAIN) do
		at(s, "caps", function(tag)
			local u = s[3]
			local list = {}
			for _, m in ipairs(MENU) do
				list[#list + 1] = { m[1], key(m[1]), m[2], 36 }
			end
			list[#list + 1] = { "Gift", gift(), "G", 32 }
			local above = nil
			for _, l in ipairs(list) do
				local c = cap(l[2])
				if not T.check(c ~= nil and shown(c), tag .. ": " .. l[1] .. " wears its key") then
					return
				end
				local r, b = rect(c), rect(l[2])
				local into = KeyTag.In(l[4])
				T.check(c:GetAttribute("Text") == l[3] and c.Letter.Text == l[3] and math.abs(c.Letter.TextSize - s[5]) < 0.01, tag .. ": " .. l[1] .. ": the letter " .. l[3], tostring(c.Letter.Text))
				T.check(is(r, b.X + (into - 20) * u, b.Y + (into - 20) * u, 20 * u, 20 * u) and half(c) == nil, tag .. ": " .. l[1] .. ": tucked into the key's shoulder", show(r))
				if l[1] ~= "Gift" then
					T.check(r.X == 10 * u, tag .. ": " .. l[1] .. ": 10 u off the screen's edge", show(r))
					if above then
						local hit = 0
						for _, d in ipairs(above.Disc:GetDescendants()) do
							if d:IsA("Frame") and shown(d) and d.BackgroundTransparency < 1 then
								for _, p in ipairs(c:GetChildren()) do
									if p:IsA("Frame") and over(rect(d), rect(p)) then
										hit = hit + 1
									end
								end
							end
						end
						T.eq(hit, 0, tag .. ": " .. l[1] .. ": its cap's ink on no ink of the key above")
					end
					above = l[2]
				end
			end
			T.check(cap(foldKey()) == nil, tag .. ": the fold key has no letter")
			local function caps()
				local n = 0
				for _, l in ipairs(LETTERS) do
					local c = cap(l[1] == "Gift" and gift() or key(l[1]))
					n = n + ((c and shown(c)) and 1 or 0)
				end
				return n
			end
			T.eq(caps(), 5, tag .. ": five letters when walking")
			myFight(function()
				run(1)
				T.eq(caps(), 0, tag .. ": none in my own fight")
				T.check(shown(key("Pets")), tag .. ": ...the keys stay")
			end)
			run(1)
			T.eq(caps(), 5, tag .. ": back after it")
			myFight(function()
				run(1)
				T.eq(caps(), 5, tag .. ": a spectator keeps them")
			end, true)
			with(Mock.Classes.UserInputService.methods, "GetLastInputType", function()
				return Enum.UserInputType.Gamepad1
			end, function()
				run(1)
				T.eq(caps(), 0, tag .. ": none with a gamepad in the hand")
			end)
			run(1)
			T.eq(caps(), 5, tag .. ": and back on the keyboard")
		end)
	end
	KC.flushErrors("hc_pcm_caps")
end)

----------------------------------------------------------------------------------------------------
-- the letters
----------------------------------------------------------------------------------------------------
S.hc_pcm_keys_open = guarded("hc_pcm_keys_open", function()
	for _, s in ipairs({ MAIN[1], MAIN[2] }) do
		at(s, "open", function(tag)
			for _, l in ipairs(LETTERS) do
				T.check(anyOpen() == nil, tag .. ": (setup) nothing open before " .. l[2], tostring(anyOpen()))
				press(l[2])
				KC.advance(0.8)
				T.eq(anyOpen(), l[1], tag .. ": " .. l[2] .. " opens " .. l[1])
				press(l[2])
				KC.advance(0.8)
				T.check(not isOpen(l[1]), tag .. ": " .. l[2] .. " again closes it")
				closeAll()
				KC.advance(0.6)
			end
			-- another window open: as the click does, this one instead
			press("M")
			KC.advance(0.8)
			press("H")
			KC.advance(0.8)
			T.check(isOpen("Spot") and not isOpen("Stats"), tag .. ": H with Stats open: Home instead of it")
			press("H")
			KC.advance(0.8)
			-- the press shows on the key
			press("M")
			local st = key("Stats"):GetAttribute("KeyPress")
			KC.advance(0.8)
			T.check(st == true and key("Stats"):GetAttribute("KeyPress") == nil, tag .. ": the key looks pressed for a moment", tostring(st))
			press("M")
			KC.advance(0.8)
			-- folded: the letters still work
			client("Controllers/MenuController").SetColumnCollapsed(true, false)
			KC.advance(0.6)
			press("M")
			KC.advance(0.8)
			T.check(isOpen("Stats"), tag .. ": M opens Stats with the column folded")
			press("M")
			KC.advance(0.8)
			client("Controllers/MenuController").SetColumnCollapsed(false, false)
			match()
			press("H")
			KC.advance(0.5)
			local hint = find("NimbusMenu", "MenuHint")
			local text = hint and hint:FindFirstChild("Text")
			T.check(not isOpen("Spot") and text ~= nil and shown(hint) and text.Text:find("during a match") ~= nil, tag .. ": H in a match says why not", text and text.Text)
		end)
	end
	KC.flushErrors("hc_pcm_keys_open")
end)

S.hc_pcm_keys_off = guarded("hc_pcm_keys_off", function()
	at(MAIN[2], "off", function(tag)
		local methods = Mock.Classes.UserInputService.methods
		local GuiService = game:GetService("GuiService")
		local MC, ML = client("Controllers/MenuController"), client("MouseLock")
		local function none(why, processed)
			local bad = {}
			for _, l in ipairs(LETTERS) do
				press(l[2], processed)
				KC.advance(0.3)
				if anyOpen() then
					bad[#bad + 1] = l[2]
					closeAll()
					KC.advance(0.6)
				end
			end
			T.check(#bad == 0, tag .. ": no letter does anything " .. why, table.concat(bad, ","))
		end
		local function all(why)
			local bad = {}
			for _, l in ipairs(LETTERS) do
				press(l[2])
				KC.advance(0.6)
				if anyOpen() ~= l[1] then
					bad[#bad + 1] = l[2]
				end
				closeAll()
				KC.advance(0.6)
			end
			T.check(#bad == 0, tag .. ": every letter works " .. why, table.concat(bad, ","))
		end
		all("at first")
		none("while Roblox took the key (the chat)", true)
		with(methods, "GetFocusedTextBox", function()
			return Instance.new("TextBox")
		end, function()
			none("while a text box has the keyboard")
		end)
		for _, mod in ipairs({ "LeftControl", "RightControl", "LeftAlt", "RightAlt", "LeftMeta", "RightMeta" }) do
			Mock.KeysDown[mod] = true
			press("P")
			press("G")
			KC.advance(0.3)
			T.check(anyOpen() == nil, tag .. ": " .. mod .. " + P or G does nothing")
			Mock.KeysDown[mod] = nil
			closeAll()
		end
		KC.advance(0.6)
		with(methods, "GetLastInputType", function()
			return Enum.UserInputType.Gamepad1
		end, function()
			none("while a gamepad is in the hand")
		end)
		with(client("UiGate"), "HasPlayed", function()
			return false
		end, function()
			none("on the title screen")
		end)
		myFight(function()
			none("in my own fight")
			Mock.Click(key("Stats"))
			KC.advance(0.6)
			T.check(isOpen("Stats"), tag .. ": ...a mouse click still does")
			closeAll()
			KC.advance(0.6)
		end)
		myFight(function()
			all("for a spectator")
		end, true)
		GuiService.MenuIsOpen = true
		none("behind Roblox's own menu")
		GuiService.MenuIsOpen = false
		MC.SetColumnHidden(true)
		KC.advance(0.3)
		for _, m in ipairs(MENU) do
			press(m[2])
			KC.advance(0.3)
			T.check(anyOpen() == nil, tag .. ": " .. m[2] .. " does nothing while its key is away")
		end
		MC.SetColumnHidden(false)
		with(client("UI/EggStage"), "IsShowing", function()
			return true
		end, function()
			none("while an egg hatches")
		end)
		for _, hold in ipairs({ "BattleResult", "BattleLeave", "auto:ResultCard", "LossScreen#1", "auto:Loading" }) do
			ML.Hold(hold)
			none("under " .. hold)
			ML.Release(hold)
		end
		all("again at the end")
		-- the window's own letter closes it although its key hides under it
		press("P")
		KC.advance(0.8)
		MC.SetColumnCovered(0, "Pets")
		press("P")
		KC.advance(0.8)
		T.check(not isOpen("Pets"), tag .. ": P closes the Pets window that covers its key")
		MC.SetColumnCovered(nil, "Pets")
	end)
	KC.flushErrors("hc_pcm_keys_off")
end)

S.hc_pcm_keys_free = guarded("hc_pcm_keys_free", function()
	at(MAIN[1], "free", function(tag)
		-- nothing else of the game listens to the letters
		local mine = { P = true, B = true, H = true, M = true, G = true }
		local bound = {}
		for name, a in pairs(Mock.BoundActions) do
			for i = 1, (a.inputs.n or #a.inputs) do
				local k = a.inputs[i]
				if typeof(k) == "EnumItem" and mine[k.Name] then
					bound[#bound + 1] = name .. "=" .. k.Name
				end
			end
		end
		T.check(#bound == 0, tag .. ": no other action is bound to P B H M G", table.concat(bound, ","))
		local fired, undo = {}, {}
		for _, spec in ipairs({ { "MovementController", "Dash" }, { "MovementController", "SetRunning" }, { "BattleController", "Focus" }, { "BattleController", "Cheer" }, { "BattleController", "Retreat" } }) do
			local mod, name = client("Controllers/" .. spec[1]), spec[2]
			local real = mod[name]
			if type(real) == "function" then
				mod[name] = function(...)
					fired[#fired + 1] = name
					return real(...)
				end
				undo[#undo + 1] = function()
					mod[name] = real
				end
			end
		end
		for _, l in ipairs(LETTERS) do
			press(l[2])
			KC.advance(0.4)
			press(l[2])
			KC.advance(0.4)
		end
		for _, f in ipairs(undo) do
			f()
		end
		T.check(#fired == 0, tag .. ": the letters start no dash, run or fight action", table.concat(fired, ","))
		closeAll()
		KC.advance(0.6)
		local bad = {}
		for _, k in ipairs({ "C", "Q", "E", "F", "R", "T", "One", "Two", "L", "L", "LeftShift", "Tab", "I", "O" }) do -- (L twice: the mouse lock back)
			press(k)
			KC.advance(0.3)
			if anyOpen() then
				bad[#bad + 1] = k
				closeAll()
				KC.advance(0.6)
			end
		end
		T.check(#bad == 0, tag .. ": the fight's and the camera's keys open no window", table.concat(bad, ","))
	end)
	KC.flushErrors("hc_pcm_keys_free")
end)

----------------------------------------------------------------------------------------------------
-- the moneys and Gift
----------------------------------------------------------------------------------------------------
local function chips()
	local out = {}
	for _, id in ipairs({ "Cash", "Gems", "Tokens" }) do
		local r = find("NimbusHud", "Currency_" .. id)
		if r and shown(r) then
			out[#out + 1] = r
		end
	end
	return out
end

S.hc_pcm_wallet = guarded("hc_pcm_wallet", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs(ALL) do
		at(s, "wallet", function(tag)
			local u, hud = s[3], gui("NimbusHud")
			for _, m in ipairs({ { nil, nil, 1250 }, { 48200, 320, 1250 }, { 999900000, 1, 7 } }) do
				money(m[1], m[2], m[3])
				KC.advance(3)
				local list, foot, left = chips(), 0, math.huge
				T.eq(#list, m[1] and 3 or 1, tag .. ": the moneys show")
				for i, r in ipairs(list) do
					local b, t = rect(r), tag .. " " .. r.Name
					local back = r:FindFirstChild("ChipBack")
					if not T.check(back ~= nil and shown(back) and not r.Body.Visible and not r.Coin.Visible, t .. ": a see-through chip, no stone") then
						return
					end
					T.check(b.R == s[1] - 12 * u and b.Y == BAND + 12 * u + (i - 1) * 26 * u and b.B - b.Y == 22 * u and b.R - b.X >= 84 * u, t .. ": in its place", show(b))
					T.check(half(r) == nil and noScale(r), t .. ": whole px, no scale", tostring(half(r)))
					T.check(is(rect(r.ChipIcon), b.X + 2 * u, b.Y + 2 * u, 18 * u, 18 * u), t .. ": its coin, 18 u", show(rect(r.ChipIcon)))
					whole(t, r.Amount, s[5])
					local w = SmokeCommon.RealWidth(r.Amount.Text, r.Amount.TextSize, r.Amount.Font, true)
					T.check(rect(r.Amount).R - w >= rect(r.ChipIcon).R, t .. ": the number clear of its coin")
					foot, left = math.max(foot, b.B), math.min(left, b.X)
				end
				T.check(math.abs(hud:GetAttribute("TopRightLeft") - left) <= 1 and hud:GetAttribute("TopRightBottom") + BAND >= foot, tag .. ": the published box holds them", tostring(hud:GetAttribute("TopRightLeft")))
			end
			lp:SetAttribute("InBattle", "raid")
			KC.advance(0.6)
			local list = chips()
			T.eq(client("Controllers/HudController").GetLayout().TopRightBottom + BAND, rect(list[#list]).B, tag .. ": in a fight TopRightBottom is the last chip's foot (the dots stand under it)")
			lp:SetAttribute("InBattle", nil)
		end)
	end
	for _, s in ipairs(MAIN) do
		at(s, "wallet run", function(tag)
			money(48200, 320, 1250)
			match()
			lp:SetAttribute(shared("Config").Attr.MatchTokens, 7)
			KC.advance(1)
			local r = find("NimbusHud", "Currency_Tokens")
			local seven = r and r:FindFirstChild("ChipRun")
			if T.check(seven ~= nil and shown(seven) and seven.Text == "+7" and not r.RunChip.Visible, tag .. ": the token chip with its +7") then
				whole(tag, seven, s[5])
				local w = SmokeCommon.RealWidth(r.Amount.Text, r.Amount.TextSize, r.Amount.Font, true)
				T.check(seven.TextColor3 == SIGN.Gold and rect(seven).R <= rect(r.Amount).R - w - 4 and rect(seven).X >= rect(r.ChipIcon).R, tag .. ": in gold beside the sum, not on it", show(rect(seven)))
				T.eq(rect(r).R, s[1] - 12 * s[3], tag .. ": the same right edge")
			end
			lp:SetAttribute(shared("Config").Attr.MatchTokens, 0)
		end)
	end
	KC.flushErrors("hc_pcm_wallet")
end)

S.hc_pcm_gift = guarded("hc_pcm_gift", function()
	local SIGN = shared("Theme").Sign
	local DC = client("Controllers/DailyController")
	for _, s in ipairs(ALL) do
		at(s, "gift", function(tag)
			local u = s[3]
			daily(1800, false)
			for _, m in ipairs({ { nil, nil, 1250 }, { 48200, 320, 1250 } }) do
				money(m[1], m[2], m[3])
				KC.advance(2)
				local b, list = gift(), chips()
				if not T.check(isRound(b), tag .. ": the round Gift key") then
					return
				end
				local r, last = rect(b), rect(list[#list])
				T.check(r.R - r.X == 32 * u and r.B - r.Y == 32 * u and half(b) == nil and noScale(b), tag .. ": 32 u, whole px", show(r) .. " " .. tostring(half(b)))
				T.check(r.R == last.R and r.R == s[1] - 12 * u, tag .. ": its right edge is the coin line's", show(r) .. " / " .. show(last))
				T.eq(r.Y, last.B + 14 * u, tag .. ": 14 u under the coin line")
				T.check(cap(b) ~= nil and rect(cap(b)).Y >= last.B, tag .. ": its cap clear of the coin line")
			end
			local b = gift()
			local n = { wood = 0, lit = 0 }
			for _, d in ipairs(b.Disc:GetChildren()) do
				if d.Name == "PxRing" then
					local k = d.BackgroundColor3 == SIGN.Wood and "wood" or "lit"
					n[k] = n[k] + 1
				end
			end
			T.check(b:GetAttribute("Fill") == 0.5 and b:GetAttribute("Lit") == 4 and n.lit > 0 and n.wood > 0, tag .. ": half the play clock lights half the edge", tostring(b:GetAttribute("Lit")))
			daily(3700, true)
			KC.advance(25)
			b = gift()
			T.check(DC.PipShown() and b:FindFirstChild("Badge") ~= nil and shown(b.Badge), tag .. ": a gift that waits puts the '!' on it")
			Mock.Click(b)
			KC.advance(0.6)
			T.check(DC.IsOpen() and not shown(gift()), tag .. ": a click opens the window")
			press("G")
			KC.advance(0.8)
			T.check(not DC.IsOpen() and shown(gift()), tag .. ": G closes it")
			press("G")
			KC.advance(0.8)
			T.check(DC.IsOpen(), tag .. ": G opens it")
			DC.Close()
			KC.advance(0.6)
			match()
			T.check(not shown(gift()), tag .. ": gone in a match")
			press("G")
			KC.advance(0.6)
			T.check(not DC.IsOpen(), tag .. ": ...and G opens nothing there")
		end)
	end
	KC.toClient("DailyState", { Loading = true })
	KC.flushErrors("hc_pcm_gift")
end)

----------------------------------------------------------------------------------------------------
-- the goal
----------------------------------------------------------------------------------------------------
local function fold()
	local main = find("NimbusTutorial", "Main")
	if main and shown(main) then
		Mock.Click(find("NimbusTutorial", "Fold"))
		run(0.6)
	end
end

S.hc_pcm_goal = guarded("hc_pcm_goal", function()
	local SIGN = shared("Theme").Sign
	for _, s in ipairs(ALL) do
		at(s, "goal", function(tag)
			local u = s[3]
			for _, step in ipairs({ 1, 9, 20 }) do -- (20: the longest title)
				tutorial(step)
				run(2.5)
				fold()
				local t = tag .. " step " .. step
				local strip, line, main = find("NimbusTutorial", "QuestStrip"), find("NimbusTutorial", "QuestLine"), find("NimbusTutorial", "Main")
				if not T.check(line ~= nil and shown(line) and not shown(strip) and not shown(main), t .. ": folded, one thin line") then
					return
				end
				local r = rect(line)
				T.check(r.B - r.Y == 24 * u and r.R - r.X <= 244 * u and r.Y == BAND + 4 * u and half(line) == nil and noScale(line), t .. ": 24 u high, 4 u under the band, whole px", show(r) .. " " .. tostring(half(line)))
				T.check(math.abs((r.X + r.R) / 2 - s[1] / 2) <= u, t .. ": in the middle", show(r))
				local title, count = line:FindFirstChild("QuestTitle"), line:FindFirstChild("QuestCount")
				whole(t, count, s[5])
				whole(t, title, s[5])
				T.check(shown(title) and rect(title).R <= rect(count).X and count.TextColor3 == SIGN.Gold and count.Text == strip.QuestCount.Text, t .. ": the title, then the count in gold", count.Text)
				local plus = line:FindFirstChild("Plus")
				if T.check(plus ~= nil and shown(plus), t .. ": it keeps its '+'") then
					T.check(is(rect(plus), r.R - 22 * u, r.Y + 2 * u, 20 * u, 20 * u) and rect(count).R <= rect(plus).X, t .. ": a 20 u block at its right end", show(rect(plus)))
				end
				local a, b = count.Text:match("(%d+)/(%d+)")
				local done, track = rect(line:FindFirstChild("Done")), rect(line:FindFirstChild("Track"))
				T.check(track.B - track.Y == 2 * u and math.abs((done.R - done.X) / (track.R - track.X) - a / b) < 0.02 and track.R <= rect(plus or line).R, t .. ": the thin progress along its foot", show(done))
				local tap = line:FindFirstChild("Tap")
				local tr = rect(tap)
				T.check(shown(tap) and is(tr, r.X, BAND, r.R - r.X, 32 * u), t .. ": one click box, the whole line, 32 u high", show(tr))
				Mock.Click(tap)
				run(0.6)
				T.check(shown(main) and not shown(line) and not shown(strip), t .. ": one click opens Nimbus' card")
				run(6)
				T.check(shown(main), t .. ": ...which stays")
				local card = rect(find("NimbusTutorial", "TutorialPanel"))
				local on = {}
				for _, m in ipairs(MENU) do
					for _, o in ipairs({ key(m[1]), cap(key(m[1])) or false, word(m[1]) or false }) do
						if o and shown(o) and over(rect(o), card) then
							on[#on + 1] = m[1] .. " " .. o.Name
						end
					end
				end
				T.check(#on == 0, t .. ": the card stands clear of the menu keys and their words", table.concat(on, ",") .. " " .. show(card))
				fold()
				T.check(shown(line) and show(rect(line)) == show(r), t .. ": folded, the line again")
			end
		end)
	end
	-- it gives way to a toast over its place and to a docked window, and is back after them
	at({ 800, 600, 1, 2, 14.4 }, "goal aside", function(tag)
		tutorial(3)
		run(2)
		fold()
		local line = find("NimbusTutorial", "QuestLine")
		if not T.check(line ~= nil and shown(line), tag .. ": (setup) the line") then
			return
		end
		local before, both = rect(line), 0
		KC.toClient("Notify", "Mallow Kitten is working in your Garden! It left your side: one job at a time.", "info", 4)
		for _ = 1, 90 do
			KC.advance(0.1)
			local card = find("NimbusNotify", "Toast")
			if card and shown(card) and over(rect(card), before) and shown(line) then
				both = both + 1
			end
		end
		T.eq(both, 0, tag .. ": never the line under a toast")
		run(3)
		T.check(shown(line) and show(rect(line)) == show(before), tag .. ": back in its place after it")
		press("M")
		run(1.5)
		local win = find("NimbusMenu", "Window_Stats")
		T.check(win ~= nil and shown(win) and (not shown(line) or not over(rect(line), rect(win))), tag .. ": beside a docked window it is off it", show(rect(line)))
		press("M")
		run(1.5)
		T.check(shown(line), tag .. ": ...and back")
	end)
	KC.flushErrors("hc_pcm_goal")
end)

----------------------------------------------------------------------------------------------------
-- words
----------------------------------------------------------------------------------------------------
S.hc_pcm_words = guarded("hc_pcm_words", function()
	local ML = client("MouseLock")
	local function words()
		local out = {}
		for _, id in ipairs({ "Pets", "Index", "Spot", "Stats", "Gift" }) do
			local w = word(id)
			if w and shown(w) then
				out[#out + 1] = id
			end
		end
		return table.concat(out, ",")
	end
	for _, s in ipairs(MAIN) do
		at(s, "words", function(tag)
			local u = s[3]
			run(13)
			T.eq(words(), "", tag .. ": an old player sees no words")
			tutorial(1)
			run(2.5)
			fold()
			run(0.6)
			if not T.eq(words(), "Pets,Index,Spot,Stats,Gift", tag .. ": a new player sees them all") then
				return
			end
			for _, m in ipairs(MENU) do
				local w, b = word(m[1]), rect(key(m[1]))
				local r = rect(w)
				T.check(r.X == b.R + 6 * u and r.Y == b.Y + 8 * u and r.B - r.Y == 20 * u and half(w) == nil and w.Text.Text == m[3], tag .. ": '" .. m[3] .. "' beside its key", show(r))
				whole(tag, w.Text, s[5])
			end
			local w, b = word("Gift"), rect(gift())
			T.check(rect(w).R == b.X - 16 * u and rect(w).Y == b.Y + 6 * u and not over(rect(w), rect(cap(gift()))), tag .. ": 'Gift' left of its cap", show(rect(w)))
			myFight(function()
				run(0.6)
				T.eq(words(), "", tag .. ": none in my own fight")
			end)
			run(0.6)
			-- (look pin N1) an NPC's dialog stands right of the keys, on the words' place
			local real = gui("NimbusNpcDialog")
			if real then
				real.Name = "NpcAside"
			end
			local talk, card = Instance.new("ScreenGui"), Instance.new("Frame")
			talk.Name, card.Name = "NimbusNpcDialog", "NpcDialog"
			card.Position, card.Size = UDim2.fromOffset(66 * u, 355 * u), UDim2.fromOffset(438 * u, 210 * u)
			card.Parent, talk.Parent = talk, pg()
			run(0.6)
			T.eq(words(), "Gift", tag .. ": none under an NPC's dialog")
			talk:Destroy()
			if real then
				real.Name = "NimbusNpcDialog"
			end
			run(0.6)
			T.eq(words(), "Pets,Index,Spot,Stats,Gift", tag .. ": ...back after it")
			tutorial(nil)
			run(1)
			T.eq(words(), "", tag .. ": gone when the lessons are done")
			-- the mouse on a key, the cursor free
			local free = false
			with(ML, "IsLocked", function()
				return not free
			end, function()
				Mock.FireSignal(key("Index"), "MouseEnter", 1, 1)
				run(0.6)
				T.eq(words(), "", tag .. ": a locked cursor names nothing")
				free = true
				run(0.6)
				T.eq(words(), "Index", tag .. ": a free cursor on a key: that key's word alone")
				Mock.FireSignal(key("Index"), "MouseLeave", 1, 1)
				run(0.6)
				T.eq(words(), "", tag .. ": gone with the mouse")
				Mock.FireSignal(gift(), "MouseEnter", 1, 1)
				run(0.6)
				T.eq(words(), "Gift", tag .. ": the same for Gift")
				Mock.FireSignal(gift(), "MouseLeave", 1, 1)
				run(0.6)
				T.eq(words(), "", tag .. ": ...and gone")
			end)
		end)
	end
	KC.flushErrors("hc_pcm_words")
end)

----------------------------------------------------------------------------------------------------
-- all of it together
----------------------------------------------------------------------------------------------------
local function parts()
	local list = {}
	local function add(name, o, owner)
		if o and shown(o) and o.AbsoluteSize.X > 0 then
			list[#list + 1] = { name, rect(o), owner }
		end
	end
	for _, id in ipairs({ "Shop", "Travel", "Settings" }) do
		add(id, find("NimbusTopBar", "PillButton_" .. id))
	end
	for _, m in ipairs(MENU) do
		add(m[1], key(m[1]), m[1])
		local c = cap(key(m[1]))
		add("cap " .. m[1], c, m[1])
		if c and shown(c) then
			list[#list][2].Y = list[#list][2].Y + 6 -- (its box reaches 2 u into the key above; the ink check is hc_pcm_caps')
		end
		add("word " .. m[1], word(m[1]), m[1])
	end
	add("fold", foldKey())
	for _, r in ipairs(chips()) do
		add(r.Name, r)
	end
	add("Gift", gift(), "Gift")
	add("cap Gift", cap(gift()), "Gift")
	add("word Gift", word("Gift"), "Gift")
	add("goal", find("NimbusTutorial", "QuestLine"))
	local main = find("NimbusTutorial", "Main")
	if main and shown(main) then
		add("goal card", find("NimbusTutorial", "TutorialPanel"))
	end
	add("health card", find("NimbusHud", "Vitals"))
	for _, n in ipairs({ "MatchPanel", "PartyPanel" }) do
		add(n, find("NimbusHud", n))
	end
	return list
end

S.hc_pcm_clear = guarded("hc_pcm_clear", function()
	for _, s in ipairs(ALL) do
		at(s, "clear", function(tag)
			money(48200, 320, 1250)
			daily(1800, true)
			tutorial(1)
			run(2.5)
			apart(tag .. " card open", parts(), 18)
			fold()
			run(0.6)
			apart(tag .. " line", parts(), 22)
			match()
			apart(tag .. " match", parts(), 14)
		end)
	end
	KC.toClient("DailyState", { Loading = true })
	KC.flushErrors("hc_pcm_clear")
end)

S.hc_pcm_resize = guarded("hc_pcm_resize", function()
	at(MAIN[1], "resize", function(tag)
		local function count()
			local n = 0
			for _, g in ipairs({ find("NimbusMenu", "MenuColumn"), gui("NimbusDaily") }) do
				for _, d in ipairs(g and g:GetDescendants() or {}) do
					if d:GetAttribute("Round") then
						n = n + 1
					end
				end
			end
			return n
		end
		if not T.check(isRound(key("Pets")), tag .. ": (setup) round keys") then
			return
		end
		press("M")
		KC.advance(0.8)
		local before = count()
		for _, s in ipairs({ MAIN[3], MAIN[2], MAIN[1] }) do
			Mock.SetViewport(s[1], s[2])
			run(1)
			local u, t = s[3], fmt("%s -> %d", tag, s[2])
			T.check(is(rect(key("Pets")), 20 * u, columnTop(s) * u, 36 * u, 36 * u) and half(key("Pets")) == nil, t .. ": built again at the new cell", show(rect(key("Pets"))))
			local c = cap(key("Pets"))
			T.check(c ~= nil and rect(c).R - rect(c).X == 20 * u and c.Letter.Text == "P", t .. ": with its cap")
			T.check(isOpen("Stats") and key("Stats"):GetAttribute("Look") == "on", t .. ": the open window's key still gold")
			T.eq(count(), before, t .. ": no key left over")
		end
		press("M")
		KC.advance(0.8)
	end)
	KC.flushErrors("hc_pcm_resize")
end)

S.hc_pcm_touch_same = guarded("hc_pcm_touch_same", function()
	local MC = client("Controllers/MenuController")
	-- a touch laptop: a keyboard AND Roblox's thumbstick on the screen (MenuController's own rule: the phone's family)
	at(MAIN[1], "touch laptop", function(tag)
		local g, frame, stick = Instance.new("ScreenGui"), Instance.new("Frame"), Instance.new("Frame")
		local old = pg():FindFirstChild("TouchGui")
		if old then
			old.Name = "TouchGuiAside"
		end
		g.Name, frame.Name, stick.Name = "TouchGui", "TouchControlFrame", "DynamicThumbstickFrame"
		frame.Size, stick.Size = UDim2.fromScale(1, 1), UDim2.fromOffset(200, 200)
		stick.Parent, frame.Parent, g.Parent = frame, g, pg()
		run(1)
		local b = key("Pets")
		T.check(isRound(b) and rect(b).R - rect(b).X >= 44, tag .. ": the phone's keys, 44 px to tap", show(rect(b)))
		T.check(not shown(foldKey()), tag .. ": no fold key")
		local n = 0
		for _, l in ipairs(LETTERS) do
			local c = cap(l[1] == "Gift" and gift() or key(l[1]))
			n = n + ((c and shown(c)) and 1 or 0)
			press(l[2])
			KC.advance(0.4)
			T.check(anyOpen() == nil, tag .. ": " .. l[2] .. " does nothing")
			closeAll()
			KC.advance(0.4)
		end
		T.eq(n, 0, tag .. ": no letters")
		g:Destroy()
		if old then
			old.Name = "TouchGui"
		end
		MC.ResetStickSeen()
		run(1)
		T.check(cap(key("Pets")) ~= nil and shown(cap(key("Pets"))) and shown(foldKey()), tag .. ": without it the PC's keys again")
	end, { true, true, true })
	KC.flushErrors("hc_pcm_touch_same")
end)

return S
