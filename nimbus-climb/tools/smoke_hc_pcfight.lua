-- smoke_hc_pcfight.lua: the held-calls lane `hc-pcfight` (owner decision 92, .superpowers/held-calls/WAVE_hc-pc.md section 4): the
-- fight on a PC, and the enemies' dots on a PC and a phone. tools/smoke.py scans this file: every `S.<name> = guarded(` runs, a
-- name that ends in _phone in the phone world, every other in the PC world. The battle's own helpers are smoke_hc_hud3.lua's (_G.HcH3).
--   hc_pcf_ring_places   the eight round keys at their places at every PC size, on whole px, a click box of 32 u, nothing on another
--   hc_pcf_ring_sets     which keys each fight has; one helper alone; none; the set stays
--   hc_pcf_caps          every key's cap, tucked in; the helpers' swap arrows; a gamepad's names and back
--   hc_pcf_states        ready, waiting, wanted, off, KO, on; the energy; nothing behind a number; a key pressed on the keyboard goes down
--   hc_pcf_do            the mouse and the keyboard do the same, once; a held 1 / 2 swaps; a refused press shakes
--   hc_pcf_cheer_key     C cheers, only in a fight that has Cheer up!, never while typing, walking, watching or before the title is passed
--   hc_pcf_words         a new player's first three fights; none later; the word under a free mouse
--   hc_pcf_nocard        no pet card, helper cell, plank or stone row; my pet wears its health over its head
--   hc_pcf_foot          the line at the foot: only while my pet is nearly down
--   hc_pcf_dots, hc_pcf_dots_phone   the enemies' dots
--   hc_pcf_under_dots, hc_pcf_under_dots_phone   the dungeon's run card / chip hangs under them
--   hc_pcf_resize        another screen in the middle of a fight
--   hc_pcf_watch         a spectator has none of it
-- Red on 8c485a36: .superpowers/held-calls/evidence/pc/fight/red_base.log. Plain Lua 5.1 syntax only.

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
local H -- _G.HcH3, once every file is loaded
local function ready()
	H = _G.HcH3
	return T.check(H ~= nil, "hc-pcfight: smoke_hc_hud3.lua's helpers are there")
end

local PC = { { 1280, 720, false }, { 1920, 1080, false }, { 2560, 1440, false } }
local MORE = { { 960, 540, false }, { 800, 600, false }, { 3440, 1440, false }, { 3840, 2160, false } }
local PHONES = { { 640, 360, true }, { 844, 390, true }, { 568, 320, true }, { 360, 640, true }, { 390, 844, true }, { 1024, 768, true } }
local function step(h)
	return h < 900 and 1 or (h < 1260 and 1.5 or (h < 1980 and 2 or 3))
end
-- { button's name, disc u, its middle from the right and from the foot, its letter }
local KEYS = {
	SPECIAL = { "SpecialButton", 48, 48, 52, "Q" }, ATTACK = { "ElementButton", 40, 104, 48, "E" }, DASH = { "DashButton", 36, 48, 106, "Shift" },
	TARGET = { "TargetButton", 36, 100, 100, "F" }, H2 = { "Helper2", 36, 154, 46, "2" }, H1 = { "Helper1", 36, 202, 46, "1" },
	CHEER = { "Cheer", 32, 248, 44, "C" }, BACK = { "Retreat", 32, 304, 44, "R" },
}
local ORDER = { "BACK", "CHEER", "H1", "H2", "ATTACK", "SPECIAL", "DASH", "TARGET" }
local function BC()
	return H.client("Controllers/BattleController")
end
local function bgui()
	return H.pg():FindFirstChild("NimbusBattle")
end
local function ring()
	return bgui() and bgui():FindFirstChild("RingKeys")
end
local function key(id)
	return ring() and ring():FindFirstChild(KEYS[id][1]) or nil
end
local function on(o)
	return o ~= nil and H.shown(o)
end
local function capOf(id)
	local k = key(id)
	return k and k:FindFirstChild("KeyTag") or nil
end
local function capText(id)
	local c = capOf(id)
	return c and H.shown(c) and (c:GetAttribute("Icon") or c:GetAttribute("Text")) or nil
end
local function look(id)
	return on(key(id)) and key(id):GetAttribute("Look") or nil
end
local function whole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-6
end
local function ragged(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiObject") and not (whole(d.AbsolutePosition.X) and whole(d.AbsolutePosition.Y) and whole(d.AbsoluteSize.X) and whole(d.AbsoluteSize.Y)) then
			return d:GetFullName() .. " " .. tostring(d.AbsolutePosition) .. " " .. tostring(d.AbsoluteSize)
		end
	end
	return nil
end
local function text(k, name)
	return H.H3.text(k, name)
end
-- the HUD's next 10 Hz look after fn
local function tick(fn)
	if fn then
		fn()
	end
	BC()._Hud.ringAt = 0
	KC.advance(0.12)
end
local function calm(B)
	for _, c in ipairs({ "Element", "Dash", "Swap", "Cheer", "Retreat" }) do
		B.cd[c] = 0
	end
	for i = 1, 4 do
		B.cd.Buff[i] = 0
	end
	B.retreated, B.cheerUntil, B.cue = false, nil, nil
end
local ACTION = { Q = "NimbusBattleSpecial", E = "NimbusBattleElement", R = "NimbusBattleRetreat", C = "NimbusBattleCheer" }
-- a key of the keyboard as Roblox sends it: to whichever action has it bound
local function press(code, state)
	local code_ = Enum.KeyCode[code]
	for name, a in pairs(Mock.BoundActions) do
		for i = 1, #a.inputs do
			if a.inputs[i] == code_ then
				Mock.TriggerAction(name, state, Mock.NewInput(code, "Keyboard", state))
				return name
			end
		end
	end
	return nil
end
local function is(tag, got, want, what)
	T.check(got == want, tag .. ": " .. what, "got '" .. tostring(got) .. "', wanted '" .. tostring(want) .. "'")
end
local function fight(s, label, mode, opts, fn)
	H.H3.fight(s, "pcf " .. label, mode, opts or {}, fn)
end

----------------------------------------------------------------------------------------------------
S.hc_pcf_ring_places = guarded("hc_pcf_ring_places", function()
	if not ready() then
		return
	end
	local sizes = {}
	for _, l in ipairs({ PC, MORE }) do
		for _, s in ipairs(l) do
			sizes[#sizes + 1] = s
		end
	end
	for _, s in ipairs(sizes) do
		fight(s, "places", "Raid", { Full = true }, function(tag, b, B)
			local u = step(s[2])
			local bad, list = {}, {}
			for _, id in ipairs(ORDER) do
				local k, d = key(id), KEYS[id]
				if not on(k) then
					bad[#bad + 1] = id .. " missing"
				else
					local r, dr = H.rect(k), H.rect(k.Disc)
					local x, y = s[1] - d[3] * u - d[2] * u / 2, s[2] - d[4] * u - d[2] * u / 2
					if math.abs(r.X - x) > 1e-6 or math.abs(r.Y - y) > 1e-6 or r.R - r.X ~= d[2] * u or r.B - r.Y ~= d[2] * u or dr.X ~= r.X or dr.R ~= r.R or d[2] < 32 or H.scaleOf(k) ~= 1 then
						bad[#bad + 1] = fmt("%s at %s, wanted %.1f,%.1f %d", id, H.show(r), x, y, d[2] * u)
					end
					list[#list + 1] = { id, r }
				end
			end
			T.check(#bad == 0, tag .. ": the eight round keys on their places, the click box the whole disc (32 u or more), no scale", table.concat(bad, "; "))
			if #list < 8 then
				return
			end
			T.eq(ragged(ring()), nil, tag .. ": every part of them on whole px")
			for _, id in ipairs(ORDER) do
				local c = capOf(id)
				if c then
					local r = H.rect(c)
					T.check(r.X >= 0 and r.Y >= 58 and r.R <= s[1] and r.B <= s[2], tag .. ": " .. id .. "'s cap on the screen", H.show(r))
					for _, o in ipairs(list) do
						if o[1] ~= id and H.over(r, o[2]) then
							T.check(false, tag .. ": " .. id .. "'s cap off " .. o[1], H.show(r) .. " / " .. H.show(o[2]))
						end
					end
				end
			end
			local root = bgui().Root
			local function add(name, o)
				if on(o) and o.AbsoluteSize.X > 1 and o.AbsoluteSize.Y > 1 then
					list[#list + 1] = { name, H.rect(o) }
				end
			end
			add("line", root:FindFirstChild("TopCard"))
			add("dots", bgui():FindFirstChild("Enemies"))
			add("wallet", H.find("NimbusHud", "Currency"))
			for _, id in ipairs({ "Pets", "Index", "Home", "Spot", "Stats" }) do
				add("menu " .. id, H.find("NimbusMenu", "MenuButton_" .. id))
			end
			H.apart(tag, list)
			T.check(not on(root:FindFirstChild("Commands")) and not on(root:FindFirstChild("Cheer")) and not on(root:FindFirstChild("Retreat")) and not on(root:FindFirstChild("Helpers", true)), tag .. ": no stone key, plank or helper cell is left")
			local rects = BC().KeyRects()
			local names = {}
			for _, r in ipairs(rects) do
				names[r.name] = r
			end
			T.check(#rects == 8 and names.SPECIAL ~= nil and names.BACK ~= nil and names.BACK.x0 < H.rect(key("BACK")).X, tag .. ": KeyRects tells them with their caps", tostring(#rects))
			T.check(BC().IsHudVisible(), tag .. ": the battle HUD counts as shown")
		end)
	end
	KC.flushErrors("hc_pcf_ring_places")
end)

S.hc_pcf_ring_sets = guarded("hc_pcf_ring_sets", function()
	if not ready() then
		return
	end
	local function set()
		local out = {}
		for _, id in ipairs(ORDER) do
			if on(key(id)) then
				out[#out + 1] = id
			end
		end
		return table.concat(out, " ")
	end
	local all = "H1 H2 ATTACK SPECIAL DASH TARGET"
	for _, c in ipairs({ { "Raid", {}, "BACK CHEER " .. all }, { "Dungeon", {}, "CHEER " .. all }, { "Duel", {}, all }, { "Ring", {}, all },
		{ "Raid", { Pets = 2 }, "BACK CHEER H1 ATTACK SPECIAL DASH TARGET" }, { "Raid", { Pets = 1 }, "BACK CHEER ATTACK SPECIAL DASH TARGET" } }) do
		fight(PC[1], "set " .. c[1] .. (c[2].Pets or ""), c[1], c[2], function(tag, b, B)
			is(tag, set(), c[3], "its keys")
			if c[2].Pets == 2 and on(key("H1")) then
				T.check(math.abs(H.rect(key("H1")).X - (1280 - 154 - 18)) < 0.01 and capText("H1") == "1", tag .. ": one helper stands beside ATTACK and is 1", H.show(H.rect(key("H1"))) .. " " .. tostring(capText("H1")))
			end
			b.Run(1.5)
			is(tag, set(), c[3], "the same keys later in the fight")
		end)
	end
	KC.flushErrors("hc_pcf_ring_sets")
end)

S.hc_pcf_caps = guarded("hc_pcf_caps", function()
	if not ready() then
		return
	end
	for _, s in ipairs(PC) do
		fight(s, "caps", "Raid", {}, function(tag, b, B, Hud)
			if not T.check(on(key("SPECIAL")), tag .. ": the round keys are there") then
				return
			end
			calm(B)
			tick()
			for _, id in ipairs(ORDER) do
				is(tag, capText(id), KEYS[id][5], id .. "'s cap")
				local c, d = capOf(id), H.rect(key(id).Disc)
				local r = H.rect(c)
				T.check(H.over(r, d) and r.Y < d.Y, tag .. ": " .. id .. "'s cap is tucked into the key's edge", H.show(r) .. " / " .. H.show(d))
				local l = c:FindFirstChild("Letter")
				H.whole(tag, l)
			end
			local d, c = H.rect(key("DASH")), H.rect(capOf("DASH"))
			T.check(math.abs((d.X + d.R) - (c.X + c.R)) < 0.01, tag .. ": Shift stands over the middle of DASH")
			is(tag, capOf("H1"):GetAttribute("Swap"), "on", "a helper's cap has its swap arrows")
			is(tag, capOf("CHEER"):GetAttribute("Swap"), nil, "no other cap has")
			tick(function()
				B.cd.Swap = os.clock() + 5
			end)
			T.check(capOf("H1"):GetAttribute("Swap") == "off" and capOf("H2"):GetAttribute("Swap") == "off", tag .. ": faded while no swap can be made")
			B.cd.Swap = 0
			Hud.Bench(B)[1].hp = 0
			Hud.RingUpdate(B, os.clock(), B.units[B.fighterId]) -- (before the next snapshot heals it)
			T.check(capOf("H1"):GetAttribute("Swap") == "off" and capOf("H2"):GetAttribute("Swap") == "on", tag .. ": faded for a helper that is down, only that one")
			-- a gamepad
			Mock.FireSignal(UIS, "LastInputTypeChanged", Enum.UserInputType.Gamepad1)
			KC.advance(0.1)
			for id, want in pairs({ SPECIAL = "RB", ATTACK = "Y", DASH = "B", TARGET = "X", H1 = "LB", H2 = "up", BACK = "down" }) do
				is(tag, capText(id), want, "a gamepad: " .. id)
			end
			T.check(not on(capOf("CHEER")), tag .. ": CHEER has no gamepad button, so no cap")
			T.eq(ragged(ring()), nil, tag .. ": a gamepad's caps on whole px")
			Mock.FireSignal(UIS, "LastInputTypeChanged", Enum.UserInputType.Keyboard)
			KC.advance(0.1)
			T.check(capText("SPECIAL") == "Q" and capText("CHEER") == "C" and capText("H2") == "2", tag .. ": the keyboard's again")
		end)
	end
	KC.flushErrors("hc_pcf_caps")
end)

S.hc_pcf_states = guarded("hc_pcf_states", function()
	if not ready() then
		return
	end
	local SIGN = H.shared("Theme").Sign
	local now = os.clock
	for _, s in ipairs(PC) do
		fight(s, "states", "Raid", {}, function(tag, b, B, Hud)
			if not T.check(on(key("SPECIAL")), tag .. ": the round keys are there") then
				return
			end
			local u = step(s[2])
			local f, bench = B.units[B.fighterId], Hud.Bench(B)
			b.Energy(0)
			tick(function()
				calm(B)
			end)
			for _, id in ipairs(ORDER) do
				T.check(look(id) == "ready" and text(key(id), "Count") == nil, tag .. ": " .. id .. " ready, no number", tostring(look(id)))
			end
			-- waiting: the seconds alone in the key
			tick(function()
				B.cd.Element = now() + B.cdLen.Element / 2 - 0.2
				B.cd.Dash = now() + 1.5
				B.cd.Buff[bench[1].slot] = now() + 11.5
				B.cd.Retreat = now() + 8
				B.cd.Cheer = now() + 15
			end)
			for id, want in pairs({ ATTACK = tostring(math.ceil(B.cdLen.Element / 2 - 0.4)), DASH = "2", H1 = "12", BACK = "8", CHEER = "15" }) do
				local k = key(id)
				is(tag, look(id), "wait", id .. " waits")
				is(tag, text(k, "Count"), want, id .. "'s seconds")
				local l = k:FindFirstChild("Count", true)
				if l then
					H.whole(tag, l)
					local w = SmokeCommon.RealWidth(l.Text, l.TextSize, l.Font, true) or 0
					T.check(w <= k.Disc.AbsoluteSize.X - 6 * u, tag .. ": " .. id .. "'s number inside its disc", fmt("%.1f", w))
				end
				local behind = nil
				for _, c in ipairs(k.Disc:GetChildren()) do
					if c.Visible and (c.Name == "View" or c.Name == "Initial" or c:GetAttribute("Icon") ~= nil or c.Name == "PixelIcon") then
						behind = c.Name
					end
				end
				T.eq(behind, nil, tag .. ": nothing behind " .. id .. "'s number")
			end
			T.check(key("ATTACK"):GetAttribute("Lit") == 4 and H.H3.gold(key("ATTACK")) > 0, tag .. ": half of ATTACK's edge is gold again")
			T.check(not key("SPECIAL"):GetAttribute("Lit") and look("SPECIAL") == "ready", tag .. ": SPECIAL does not wait with it")
			tick(function()
				calm(B)
			end)
			-- the energy rises in SPECIAL
			local last = -1
			for _, m in ipairs({ 0, 25, 50, 90 }) do
				b.Energy(m)
				tick()
				local h = key("SPECIAL"):GetAttribute("Meter") or 0
				T.check(h % (2 * u) == 0 and h > last and key("ATTACK"):GetAttribute("Meter") == nil, tag .. ": the energy at " .. m .. " %, whole cells, in SPECIAL alone", fmt("%s px", tostring(h)))
				last = h
			end
			b.Energy(100)
			tick(function()
				B.cd.Element = now() + 3
			end)
			T.check(look("SPECIAL") == "want" and look("ATTACK") == "wait", tag .. ": full: SPECIAL lights, ATTACK keeps its own wait", tostring(look("SPECIAL")) .. " " .. tostring(look("ATTACK")))
			local blinked = {}
			for i = 0, 9 do
				Hud.RingUpdate(B, i * 0.1, f)
				local halo = key("SPECIAL").Disc:FindFirstChild("Halo")
				blinked[halo ~= nil and halo.Visible] = true
			end
			T.check(blinked[true] and blinked[false], tag .. ": its ring of light steps on and off")
			b.Energy(0)
			local sp = f.special
			f.special = nil
			tick()
			is(tag, look("SPECIAL"), "off", "a pet with no special: the key is off")
			f.special = sp
			-- DASH in danger
			B.cd.Dash, B.cue = 0, "Dash"
			Hud.RingUpdate(B, now(), f)
			is(tag, look("DASH"), "want", "a coming attack lights DASH")
			B.cd.Dash = now() + 2
			Hud.RingUpdate(B, now(), f)
			is(tag, look("DASH"), "wait", "a DASH that must wait never says 'now'")
			calm(B)
			B.cheerUntil = now() + 5
			B.retreated = true
			bench[2].hp = 0
			Hud.RingUpdate(B, now(), f)
			is(tag, look("CHEER"), "on", "CHEER glows while it works")
			is(tag, look("BACK"), "want", "stepped out, BACK is the red way in")
			T.check(look("H2") == "ko" and text(key("H2"), "Count") == "KO", tag .. ": a helper that is down says KO", tostring(look("H2")))
			tick(function()
				calm(B)
			end)
			-- a pressed key of the keyboard goes down with it
			H.H3.sent(function()
				for code, id in pairs({ E = "ATTACK", Q = "SPECIAL", F = "TARGET", One = "H1", C = "CHEER", R = "BACK" }) do
					local function down()
						local p = key(id).Disc:FindFirstChild("Px")
						return p.BackgroundTransparency < 0.3 and p.BackgroundColor3 ~= SIGN.PetWell or (id == "H1" and key(id).Disc.View.Position.Y.Offset > 2 * 2 * u)
					end
					T.check(not down(), tag .. ": " .. id .. " is up")
					T.check(press(code, "Begin") ~= nil and down(), tag .. ": " .. code .. " held: " .. id .. " goes down")
					press(code, "End")
					T.check(not down(), tag .. ": and up again")
				end
			end)
			T.eq(ragged(ring()), nil, tag .. ": every part on whole px in every state")
			local before = #ring():GetDescendants()
			for i = 1, 20 do
				B.cd.Dash, B.cd.Element = now() + i % 3, now() + i % 4
				KC.advance(0.1)
			end
			T.eq(#ring():GetDescendants(), before, tag .. ": a state builds no parts")
		end)
	end
	KC.flushErrors("hc_pcf_states")
end)

S.hc_pcf_do = guarded("hc_pcf_do", function()
	if not ready() then
		return
	end
	fight(PC[2], "do", "Raid", { Full = true }, function(tag, b, B, Hud)
		if not T.check(on(key("SPECIAL")), tag .. ": the round keys are there") then
			return
		end
		local slots, H3 = {}, H.H3
		for i, u in ipairs(Hud.Bench(B)) do
			slots[i] = u.slot
		end
		local function mouse(id, held)
			return H3.sent(function()
				local r = H.rect(key(id))
				local at = Vector3.new((r.X + r.R) / 2, (r.Y + r.B) / 2 - 58, 0)
				local down = Mock.NewInput("Unknown", "MouseButton1", "Begin", { Position = at })
				Mock.FireSignal(key(id), "InputBegan", down, false)
				Mock.FireSignal(UIS, "InputBegan", down, true)
				KC.advance(held or 0.1)
				down.UserInputState = Enum.UserInputState.End
				Mock.FireSignal(key(id), "Activated", down, 1)
				Mock.FireSignal(key(id), "InputEnded", down, false)
				Mock.FireSignal(UIS, "InputEnded", down, true)
				KC.advance(0.1)
			end)
		end
		local function keyb(code, held)
			return H3.sent(function()
				press(code, "Begin")
				KC.advance(held or 0.1)
				press(code, "End")
				KC.advance(0.1)
			end)
		end
		b.Energy(10)
		for _, c in ipairs({ { "ATTACK", "E", "Element" }, { "SPECIAL", "Q", "Special" }, { "H1", "One", "Buff:" .. slots[1] }, { "H2", "Two", "Buff:" .. slots[2] }, { "CHEER", "C", "Cheer" }, { "BACK", "R", "Retreat" } }) do
			is(tag, mouse(c[1]), c[3], "a click on " .. c[1])
			is(tag, keyb(c[2]), c[3], "the key " .. c[2])
		end
		is(tag, mouse("DASH"), "Dash", "a click on DASH")
		is(tag, H3.sent(function()
			BC()._Input.PetDash()
		end), "Dash", "Shift (MovementController's pet dash)")
		is(tag, mouse("H2", 0.7), "Swap:" .. slots[2], "a held click on a helper = the swap, no buff with it")
		is(tag, keyb("One", 0.7), "Swap:" .. slots[1], "a held 1 = the swap")
		local picks, real = {}, BC().Focus
		BC().Focus = function(id)
			picks[#picks + 1] = tostring(id)
			return true
		end
		mouse("TARGET")
		local byMouse = #picks
		keyb("F")
		T.check(byMouse == 1 and #picks == 2 and picks[1] ~= "nil" and picks[2] ~= "nil", tag .. ": TARGET and F pick the next enemy, once each", table.concat(picks, ","))
		picks = {}
		mouse("TARGET", 0.6)
		is(tag, table.concat(picks, ","), "nil", "a held TARGET = automatic again")
		BC().Focus = real
		-- refused: the key shakes, nothing goes out
		local remote = 0
		local sent = BC()._St.sent or 0
		B.cd.Element = os.clock() + 4
		local n = key("ATTACK"):GetAttribute("Shakes") or 0
		press("E", "Begin")
		press("E", "End")
		T.check((key("ATTACK"):GetAttribute("Shakes") or 0) == n + 1 and (BC()._St.sent or 0) == sent, tag .. ": E while it waits: a shake, nothing sent", tostring(remote))
		KC.advance(0.5)
		B.cd.Swap = os.clock() + 7
		mouse("H1", 0.1)
		n = key("H1"):GetAttribute("Shakes") or 0
		press("One", "Begin")
		KC.advance(0.65)
		local said = text(key("H1"), "Count")
		press("One", "End")
		T.check(said == "7" and key("H1"):GetAttribute("Shakes") == n + 1, tag .. ": a swap that must wait: a shake and the swap's own seconds", tostring(said))
	end)
	KC.flushErrors("hc_pcf_do")
end)

S.hc_pcf_cheer_key = guarded("hc_pcf_cheer_key", function()
	if not ready() then
		return
	end
	local H3 = H.H3
	T.check(Mock.BoundActions[ACTION.C] == nil, "pcf cheer: C is free while nobody fights")
	for _, mode in ipairs({ "Raid", "Dungeon" }) do
		fight(PC[1], "cheer " .. mode, mode, {}, function(tag, b, B)
			B.cd.Cheer = 0
			local sent = BC()._St.sent or 0
			is(tag, press("C", "Begin"), ACTION.C, "C is bound")
			press("C", "End")
			T.eq((BC()._St.sent or 0) - sent, 1, tag .. ": C sends one Cheer up!")
			KC.advance(0.4)
			if not on(key("CHEER")) then
				return
			end
			local n = key("CHEER"):GetAttribute("Shakes") or 0
			B.cd.Cheer = os.clock() + 12
			press("C", "Begin")
			press("C", "End")
			T.check((BC()._St.sent or 0) - sent == 1 and key("CHEER"):GetAttribute("Shakes") == n + 1, tag .. ": a second C while it waits: a shake, nothing sent")
			B.cd.Cheer = 0
			local real = UIS.GetFocusedTextBox
			local ok = pcall(function()
				UIS.GetFocusedTextBox = function()
					return Instance.new("TextBox")
				end
			end)
			if ok then
				is(tag, H3.sent(function()
					press("C", "Begin")
					press("C", "End")
				end), "", "a c typed in a text box does nothing")
				UIS.GetFocusedTextBox = real
			end
			local gate = BC().Hooks.Gate
			BC().Hooks.Gate = function()
				return false
			end
			is(tag, H3.sent(function()
				press("C", "Begin")
			end), "", "nothing before the title screen is passed")
			BC().Hooks.Gate = gate
		end)
		T.check(Mock.BoundActions[ACTION.C] == nil, "pcf cheer " .. mode .. ": C is free again after the fight")
	end
	fight(PC[1], "cheer duel", "Duel", {}, function(tag)
		T.check(press("C", "Begin") == nil and Mock.BoundActions[ACTION.E] ~= nil, tag .. ": a duel has no Cheer up!: C stays free")
	end)
	KC.flushErrors("hc_pcf_cheer_key")
end)

-- the words shown now: { id = Frame }
local function words()
	local out, n = {}, 0
	for _, c in ipairs(ring() and ring():GetChildren() or {}) do
		local id = c.Name:match("^Word(%u%w*)$")
		if id and H.shown(c) then
			out[id] = c
			n = n + 1
		end
	end
	return out, n
end
local function newPlayer(isNew)
	return function()
		local St = BC()._St
		St.newPlayer, St.fights = nil, 0
		H.tutorial(isNew and 1 or nil)
		KC.advance(0.2)
	end
end

S.hc_pcf_words = guarded("hc_pcf_words", function()
	if not ready() then
		return
	end
	for _, s in ipairs(PC) do
		local u = step(s[2])
		fight(s, "words", "Raid", { Before = newPlayer(true), Seconds = 0.2 }, function(tag, b, B, Hud)
			local seen, bad = {}, {}
			local function watch(seconds)
				for _ = 1, math.floor(seconds / 0.1) do
					local w = words()
					for i, id in ipairs(ORDER) do
						if w[id] then
							seen[id] = (seen[id] or 0) + 1
							if w[ORDER[i + 1]] then
								bad[#bad + 1] = id .. " beside " .. ORDER[i + 1]
							end
							local r = H.rect(w[id])
							local l = w[id]:FindFirstChild("Text")
							if r.X < 0 or r.R > s[1] - 2 * u + 0.01 or r.B > s[2] or r.B - r.Y ~= 20 * u then
								bad[#bad + 1] = id .. " at " .. H.show(r)
							end
							for _, o in ipairs(ORDER) do
								if on(key(o)) and (H.over(r, H.rect(key(o))) or H.over(r, H.rect(capOf(o)))) then
									bad[#bad + 1] = id .. "'s word on " .. o
								end
							end
							if not (whole(r.X) and whole(r.Y)) or l.Text == "" then
								bad[#bad + 1] = id .. " not on whole px"
							end
						end
					end
					calm(B)
					KC.advance(0.1)
				end
			end
			watch(9)
			T.check(#bad == 0, tag .. ": a word stands in its place, never beside its neighbour's, never on a key", bad[1])
			for _, id in ipairs(ORDER) do
				if id ~= "SPECIAL" then
					T.check((seen[id] or 0) >= 32 and seen[id] <= 42, tag .. ": " .. id .. " says its word for 4 s", tostring(seen[id]))
				end
			end
			T.eq(seen.SPECIAL, nil, tag .. ": SPECIAL waits until it is full")
			seen = {}
			b.Energy(100)
			watch(0.5)
			T.check((seen.SPECIAL or 0) > 0, tag .. ": then it says SPECIAL")
			b.Energy(0)
			KC.advance(4.5) -- (SPECIAL is DASH's neighbour)
			-- three times in one fight, then no more
			for round = 1, 3 do
				tick(function()
					B.cd.Dash = os.clock() + 1
				end)
				tick(function()
					B.cd.Dash = 0
				end)
				KC.advance(0.2)
				local w = words()
				T.check((w.DASH ~= nil) == (round <= 2), tag .. ": DASH ready again, time " .. (round + 1) .. (round <= 2 and ": its word" or ": enough, no word"))
				KC.advance(4.2)
			end
		end)
	end
	-- fights two, three and four; an old player
	for i = 1, 5 do
		fight(PC[1], "words fight " .. i, "Raid", { Before = i == 1 and newPlayer(true) or (i == 5 and newPlayer(false)) or nil, Seconds = 0.4 }, function(tag, b, B)
			local _, n = words()
			T.check((n > 0) == (i <= 3), tag .. (i <= 3 and ": the words are there" or (i == 4 and ": the fourth fight has none" or ": an old player gets none")), tostring(n))
			if i ~= 5 then
				return
			end
			-- the mouse over a key
			local k = key("CHEER")
			local In = BC()._Input
			local real, locked = In.MouseLocked, true
			In.MouseLocked = function()
				return locked
			end
			Mock.FireSignal(k, "MouseEnter", 1, 1)
			tick()
			T.eq(select(2, words()), 0, tag .. ": a locked mouse points at nothing")
			locked = false
			tick()
			local w, m = words()
			T.check(m == 1 and w.CHEER ~= nil and w.CHEER.Text.Text == "CHEER", tag .. ": a free mouse over the heart: CHEER, that word alone")
			Mock.FireSignal(k, "MouseLeave", 1, 1)
			tick()
			T.eq(select(2, words()), 0, tag .. ": and away with the mouse")
			In.MouseLocked = real
		end)
	end
	newPlayer(false)()
	KC.flushErrors("hc_pcf_words")
end)

S.hc_pcf_nocard = guarded("hc_pcf_nocard", function()
	if not ready() then
		return
	end
	local H3 = H.H3
	for _, s in ipairs({ PC[1], PC[2], PC[3], MORE[1] }) do
		for _, mode in ipairs({ "Raid", "Dungeon", "Duel", "Ring" }) do
			fight(s, "nocard " .. mode, mode, {}, function(tag, b, B, Hud)
				local old = {}
				for _, d in ipairs(bgui():GetDescendants()) do
					local n = d.Name
					if d:IsA("GuiObject") and H.shown(d) and (n == "Fighter" or n == "Team" or n == "Helpers" or n == "Swap" and d:IsA("GuiButton") or n:match("^Row%d") or n == "NamePlate" or n == "Commands") then
						old[#old + 1] = n
					end
				end
				T.check(#old == 0, tag .. ": no pet card, helper cell, name tag or stone row", table.concat(old, ","))
				local g = H3.plate(B.units[B.fighterId])
				local bar, hearts = g and g:FindFirstChild("Bar"), g and g:FindFirstChild("Hearts")
				T.check(g and g.Enabled and bar and bar.Visible and hearts and hearts.Visible and g.Arrow.Visible, tag .. ": my pet wears the arrow, its hearts and its health")
			end)
		end
	end
	KC.flushErrors("hc_pcf_nocard")
end)

S.hc_pcf_foot = guarded("hc_pcf_foot", function()
	if not ready() then
		return
	end
	local H3 = H.H3
	local Theme = H.shared("Theme")
	for _, s in ipairs({ PC[1], PC[2], PC[3], MORE[1], MORE[2], MORE[4] }) do
		fight(s, "foot", "Raid", {}, function(tag, b, B, Hud)
			local u, me = step(s[2]), B.fighterId
			local line = ring() and ring():FindFirstChild("FootLine")
			if not T.check(line ~= nil, tag .. ": the line is there") then
				return
			end
			H3.heal(b)
			T.check(not on(line), tag .. ": all is well: no line")
			H3.down(b, Hud.Bench(B)[2].id)
			H3.quiet(b, 0.6)
			T.check(not on(line), tag .. ": a lost heart alone does not bring it")
			H3.hp(b, me, 0.31)
			H3.quiet(b, 0.4)
			T.check(not on(line), tag .. ": 31 %: not yet")
			H3.hp(b, me, 0.18)
			H3.quiet(b, 0.6)
			if not T.check(on(line) and line.Rim.Visible, tag .. ": under 30 %: the line in its red rim") then
				return
			end
			local r = H.rect(line)
			local x = math.floor(s[1] / 2 - 108 * u)
			if s[1] >= 1280 then
				T.check(math.abs(r.X - x) < 0.01, tag .. ": in the middle", H.show(r))
			end
			T.check(r.R - r.X == 216 * u and r.B - r.Y == 20 * u and r.Y == s[2] - 24 * u, tag .. ": 216 x 20 u, 24 u over the foot", H.show(r))
			local list = { { "line", r } }
			for _, id in ipairs(ORDER) do
				list[#list + 1] = { id, H.rect(key(id)) }
				if H.over(r, H.rect(capOf(id))) then
					T.check(false, tag .. ": off " .. id .. "'s cap", H.show(r))
				end
			end
			H.apart(tag, list)
			local num = line:FindFirstChild("Hp")
			H.whole(tag, num)
			is(tag, num.Text, Theme.Short(math.ceil(H3.sim(b, me).hp - 0.0001)), "it says the health")
			local n = H3.lit(line.Bar)
			local hr, br, nr = H.rect(line.Hearts), H.rect(line.Bar), H.rect(num)
			T.check(n == 2 and hr.X >= r.X and hr.R < br.X and br.R <= nr.X + 0.5 and nr.R <= r.R and br.Y >= r.Y + 2 * u and br.B <= r.B - 2 * u, tag .. ": hearts, two red blocks, the number side by side in it", H.show(hr) .. H.show(br) .. H.show(nr))
			T.eq(ragged(line), nil, tag .. ": on whole px")
			H3.hp(b, me, 0.31)
			H3.quiet(b, 0.6)
			T.check(not on(line), tag .. ": gone above 30 %")
		end)
	end
	KC.flushErrors("hc_pcf_foot")
end)

----------------------------------------------------------------------------------------------------
-- the enemies' dots
----------------------------------------------------------------------------------------------------
local function dotsBox()
	return bgui():FindFirstChild("Enemies")
end
-- the shown dots from the left: { Button, Id, R (its disc), Tap }
local function dots()
	local out = {}
	for _, c in ipairs(dotsBox():GetChildren()) do
		local id = c.Name:match("^Dot(.+)$")
		if id and H.shown(c) then
			out[#out + 1] = { Button = c, Id = id, R = H.rect(c.Disc), Tap = H.rect(c) }
		end
	end
	table.sort(out, function(a, b)
		return a.R.X < b.R.X
	end)
	return out
end
local function ids(list)
	local out = {}
	for i, d in ipairs(list) do
		out[i] = d.Id
	end
	return table.concat(out, ",")
end
-- `n` enemies of the drawn battle stand (more are copies of the first with ids of their own)
local function crowd(B, n)
	local foes = {}
	for _, u in ipairs(B.list) do
		if not u.ally and not u.isBoss then
			foes[#foes + 1] = u
		end
	end
	for i = #foes + 1, n do
		local c = {}
		for k, v in pairs(foes[1]) do
			c[k] = v
		end
		c.id, c.windupUntil, c.card = 900 + i, nil, nil
		c.model, c.root = nil, nil
		foes[i] = c
		B.list[#B.list + 1] = c
		B.units[c.id] = c
	end
	for i, u in ipairs(foes) do
		u.hp = i <= n and u.maxHp or 0
	end
	table.sort(foes, function(a, b)
		return a.id < b.id
	end)
	local out = {}
	for _, u in ipairs(foes) do
		if u.hp > 0 then
			out[#out + 1] = u
		end
	end
	return out
end
local function uncrowd(B)
	for i = #B.list, 1, -1 do
		if type(B.list[i].id) == "number" and B.list[i].id > 900 then
			B.units[B.list[i].id] = nil
			table.remove(B.list, i)
		end
	end
end
local function dirty()
	BC()._Hud.enemyDirty = true
	BC()._Hud.ringAt = 0
	BC()._Hud.Update(BC()._St.battle, os.clock())
end

local function dotChecks(s, phone)
	local u = phone and 1 or step(s[2])
	local SIGN = H.shared("Theme").Sign
	local Info = H.shared("Config").Elements.Info
	fight(s, "dots", "Dungeon", {}, function(tag, b, B, Hud)
		local most = phone and 4 or 8
		local stepX, tapW = phone and 44 or 38 * u, phone and 44 or 32 * u
		local endX = s[1] - (phone and 8 or 12 * u)
		for _, n in ipairs({ 1, 2, 4, 8, 9 }) do
			local foes = crowd(B, n)
			B.lock = foes[1].id
			dirty()
			local list = dots()
			local want = n > most and most - 1 or n
			T.eq(#list, want, tag .. " " .. n .. " enemies: dots")
			if #list ~= want then
				return
			end
			local bad = {}
			for i, d in ipairs(list) do
				local slot = want - i + (n > most and 1 or 0)
				local tapR = endX - slot * stepX
				if math.abs(d.Tap.R - tapR) > 0.01 or d.Tap.R - d.Tap.X ~= tapW or d.R.R - d.R.X ~= 32 * u or not whole(d.R.X) or not whole(d.R.Y) or d.Id ~= tostring(foes[i].id) or d.R.Y ~= list[1].R.Y or H.scaleOf(d.Button) ~= 1 then
					bad[#bad + 1] = fmt("%s tap %s disc %s, wanted right end %.1f", d.Id, H.show(d.Tap), H.show(d.R), tapR)
				end
			end
			T.check(#bad == 0, tag .. " " .. n .. " enemies: each on its place, in the order of their ids", bad[1])
			local more = dotsBox():FindFirstChild("More")
			if n > most then
				local r = more and H.rect(more)
				T.check(more and H.shown(more) and more.Text.Text == "+" .. (n - want) and r.R == endX and r.X >= list[#list].R.R and r.B - r.Y == 20 * u, tag .. " " .. n .. ": the last place says how many more", r and H.show(r) .. " " .. more.Text.Text)
			else
				T.eq(more, nil, tag .. " " .. n .. ": no +n")
			end
			T.eq(ragged(dotsBox()), nil, tag .. " " .. n .. ": on whole px")
		end
		local foes = crowd(B, 4)
		B.lock = foes[2].id
		dirty()
		local list = dots()
		local places = ids(list)
		-- the place: under the band, under the wallet, off everything
		local top = list[1].R.Y
		local wallet = H.find("NimbusHud", "Currency")
		if not phone then
			local foot = on(wallet) and H.rect(wallet).B or 58
			T.check(top >= foot + 12 * u - 0.01 and top <= foot + 12 * u + 14 * u, tag .. ": the row hangs 12 u under the wallet", fmt("%.1f under %.1f", top, foot))
		elseif s[1] > s[2] and s[2] < 500 then
			T.eq(top, 66, tag .. ": right under the band")
		end
		-- a target: a gold edge, the arrow, the one name
		local function gold(d)
			local n, all = 0, 0
			for _, c in ipairs(d.Button.Disc:GetChildren()) do
				if c.Name == "PxRing" then
					all = all + 1
					n = n + (c.BackgroundColor3 == SIGN.Gold and 1 or 0)
				end
			end
			return n == all and "gold" or (n == 0 and "plain" or "part")
		end
		local function marks()
			local out = {}
			for i, d in ipairs(dots()) do
				out[i] = gold(d) .. (H.shown(d.Button.Arrow) and "^" or "")
			end
			return table.concat(out, " ")
		end
		is(tag, marks(), "plain gold^ plain plain", "the target alone is gold with the arrow over it")
		local name = dotsBox():FindFirstChild("TargetName")
		if not T.check(name ~= nil and H.shown(name), tag .. ": its name is written") then
			return
		end
		is(tag, name.Text.Text, "Wild " .. foes[2].name, "whole, 'Wild' first")
		H.whole(tag, name.Text)
		local nr, dr = H.rect(name), list[2].R
		T.check(nr.Y == dr.B + 10 * u and nr.B - nr.Y == 20 * u and nr.X >= 8 and nr.R <= endX + 0.01, tag .. ": on a chip under the row", H.show(nr) .. " / " .. H.show(dr))
		local a = H.rect(list[2].Button.Arrow)
		T.check(math.abs((a.X + a.R) - (dr.X + dr.R)) < 0.01 and a.B == dr.Y + 4 * u and a.Y == dr.Y - 6 * u and a.Y >= 58, tag .. ": the arrow stands on the disc's edge", H.show(a))
		if not phone and on(wallet) then
			T.check(a.Y >= H.rect(wallet).B + 4, tag .. ": the arrow keeps off the wallet", H.show(a))
		end
		local texts = 0
		for _, d in ipairs(dotsBox():GetDescendants()) do
			if d:IsA("TextLabel") and H.shown(d) and d.Text ~= "" then
				texts = texts + 1
			end
		end
		T.eq(texts, 1, tag .. ": no other word in the row")
		-- a new target moves no dot
		B.lock = foes[4].id
		dirty()
		T.check(ids(dots()) == places and dots()[1].R.X == list[1].R.X and marks() == "plain plain plain gold^", tag .. ": another target: the gold goes, no dot moves", ids(dots()) .. " " .. marks())
		is(tag, dotsBox():FindFirstChild("TargetName").Text.Text, "Wild " .. foes[4].name, "and the name with it")
		-- my pet's own pick
		B.lock = nil
		B.units[B.fighterId].target = foes[3].id
		dirty()
		is(tag, marks(), "plain plain gold^ plain", "no lock: the enemy my pet picked")
		-- the lip and the health
		for i, d in ipairs(list) do
			local lip = d.Button.Disc:FindFirstChild("PxLip")
			local color = Info[foes[i].element] and Info[foes[i].element].Color
			T.check(lip ~= nil and lip.BackgroundColor3 == color, tag .. ": dot " .. i .. "'s lip is its element's colour")
		end
		for _, c in ipairs({ { 1, 14 }, { 0.99, 13 }, { 0.5, 7 }, { 0.01, 1 } }) do
			foes[1].hp = foes[1].maxHp * c[1]
			dirty()
			local fill, track = list[1].Button.Fill, list[1].Button.Track
			T.check(fill.AbsoluteSize.X == c[2] * 2 * u and track.AbsoluteSize.X == 28 * u and H.rect(track).Y == list[1].R.B + 2 * u and fill.AbsoluteSize.Y == 4 * u, tag .. fmt(": %d %% health = %d cells", c[1] * 100, c[2]), tostring(fill.AbsoluteSize.X))
		end
		-- about to strike
		foes[1].windupUntil = os.clock() + 1
		dirty()
		local face = list[1].Button.Disc:FindFirstChild("Px")
		T.check(list[1].Button:GetAttribute("Look") == "alert" and face.BackgroundColor3 == SIGN.RedLip, tag .. ": an enemy about to strike: the dark red face")
		foes[1].windupUntil = nil
		dirty()
		is(tag, list[1].Button:GetAttribute("Look"), "ready", "and back")
		-- a click / tap
		local picks, real = {}, BC().Focus
		BC().Focus = function(id)
			picks[#picks + 1] = tostring(id)
			return true
		end
		Mock.FireSignal(list[3].Button, "Activated", Mock.NewInput("Unknown", phone and "Touch" or "MouseButton1", "End"), 1)
		BC().Focus = real
		is(tag, table.concat(picks, ","), tostring(foes[3].id), "a click on a dot picks that enemy")
		-- a beaten one goes, the row closes up to the right
		local x4 = list[4].R.X
		foes[2].hp = 0
		dirty()
		local after = dots()
		T.check(#after == 3 and after[3].R.X == x4 and after[1].Id == tostring(foes[1].id) and after[1].R.X == list[2].R.X, tag .. ": a beaten enemy's dot goes, the row closes up", ids(after))
		-- a target behind the +n gets a dot
		foes = crowd(B, most + 2)
		B.lock = foes[most + 2].id
		dirty()
		local l2 = dots()
		T.check(#l2 == most - 1 and l2[#l2].Id == tostring(foes[most + 2].id) and gold(l2[#l2]) == "gold" and l2[1].Id == tostring(foes[1].id), tag .. ": the target always has a dot", ids(l2))
		-- off the other parts
		foes = crowd(B, most)
		B.lock = foes[1].id
		dirty()
		local parts = { { "dots", H.rect(dotsBox()) } }
		local line = bgui().Root:FindFirstChild("TopCard")
		if on(line) then
			parts[#parts + 1] = { "line", H.rect(line) }
		elseif phone then
			parts[#parts + 1] = { "band", { X = 0, Y = 0, R = s[1], B = 58 } }
		end
		for _, r in ipairs(BC().KeyRects()) do
			parts[#parts + 1] = { "key " .. r.name, { X = r.x0, Y = r.y0, R = r.x1, B = r.y1 } }
		end
		if on(wallet) then
			parts[#parts + 1] = { "wallet", H.rect(wallet) }
		end
		H.apart(tag, parts)
		crowd(B, 0)
		B.lock = nil
		dirty()
		T.check(#dots() == 0 and dotsBox():FindFirstChild("TargetName") == nil and dotsBox().AbsoluteSize.X == 0, tag .. ": nobody left: nothing there")
		uncrowd(B)
	end)
	T.check(dotsBox() == nil or #dots() == 0, fmt("pcf dots %dx%d: none after the fight", s[1], s[2]))
	-- the first fights say how to pick another
	for i = 1, 4 do
		fight(s, "dots hint " .. i, "Dungeon", { Before = i == 1 and newPlayer(true) or nil, Seconds = 0.3 }, function(tag, b, B)
			local foes = crowd(B, 4)
			B.lock = foes[2].id
			dirty()
			local name = dotsBox():FindFirstChild("TargetName")
			local hint = phone and " · tap to target" or " · F: next"
			local said = name and name.Text.Text:sub(-#hint) == hint
			T.check((said == true) == (i <= 3), tag .. (i <= 3 and ": the name says how to pick another" or ": the fourth fight does not"), name and name.Text.Text)
			if i == 1 then
				local r = H.rect(name)
				T.check(r.X >= 8 and r.R <= s[1] - 8, tag .. ": on the screen", H.show(r))
				b.Run(4)
				dirty()
				name = dotsBox():FindFirstChild("TargetName")
				T.check(name == nil or name.Text.Text:sub(-#hint) ~= hint, tag .. ": for 4 s", name and name.Text.Text)
			end
		end)
	end
	newPlayer(false)()
end

S.hc_pcf_dots = guarded("hc_pcf_dots", function()
	if not ready() then
		return
	end
	for _, s in ipairs({ PC[1], PC[2], PC[3], MORE[1] }) do
		dotChecks(s, false)
	end
	-- a raid's boss is not in the row; a duel's enemies are
	fight(PC[1], "dots duel", "Duel", {}, function(tag)
		T.check(#dots() >= 1, tag .. ": the other fighter has a dot")
	end)
	KC.flushErrors("hc_pcf_dots")
end)

S.hc_pcf_dots_phone = guarded("hc_pcf_dots_phone", function()
	if not ready() then
		return
	end
	for _, s in ipairs(PHONES) do
		dotChecks(s, true)
	end
	for _, s in ipairs(PHONES) do
		for _, mode in ipairs({ "Raid", "Duel", "Ring" }) do
			fight(s, "dots " .. mode, mode, { Full = true }, function(tag, b, B, Hud)
				local parts = {}
				local box = dotsBox()
				if box.AbsoluteSize.X > 1 then
					parts[1] = { "dots", H.rect(box) }
				end
				for _, n in ipairs({ { "line", bgui().Root:FindFirstChild("TopCard") }, { "wallet", H.find("NimbusHud", "Currency") } }) do
					if on(n[2]) then
						parts[#parts + 1] = { n[1], H.rect(n[2]) }
					end
				end
				for _, r in ipairs(BC().KeyRects()) do
					parts[#parts + 1] = { "key " .. r.name, { X = r.x0, Y = r.y0, R = r.x1, B = r.y1 } }
				end
				H.apart(tag, parts)
				T.eq(bgui().Root:FindFirstChild("Row1", true), nil, tag .. ": no stone row")
			end)
		end
	end
	KC.flushErrors("hc_pcf_dots_phone")
end)

-- the dungeon's run card (a PC) / its Leave chip (a phone) under the dots
local function underDots(s, phone)
	local DC = H.client("Controllers/DungeonController")
	fight(s, "under", "Dungeon", {}, function(tag, b, B)
		crowd(B, 4)
		B.lock = dots()[2] and tonumber(dots()[2].Id) or nil
		dirty()
		local restore = H.H3.dungeonRun and H.H3.dungeonRun(DC)
		KC.advance(0.6)
		local part = H.find("NimbusDungeonRun", "RunCard")
		if not on(part) then
			part = H.find("NimbusDungeonRun", "RunChip")
		end
		if T.check(on(part), tag .. ": (setup) the run's card or chip is up") then
			local r, d = H.rect(part), H.rect(dotsBox())
			T.check(r.Y >= d.B - 0.01 or r.R <= d.X or r.X >= d.R, tag .. ": under the dots and the name", H.show(r) .. " / " .. H.show(d))
			for _, k in ipairs(BC().KeyRects()) do
				T.check(not H.over(r, { X = k.x0, Y = k.y0, R = k.x1, B = k.y1 }), tag .. ": off " .. k.name, H.show(r))
			end
		end
		if restore then
			restore()
		end
		uncrowd(B)
	end)
end
S.hc_pcf_under_dots = guarded("hc_pcf_under_dots", function()
	if not ready() then
		return
	end
	for _, s in ipairs({ PC[1], PC[2], PC[3] }) do
		underDots(s, false)
	end
	KC.flushErrors("hc_pcf_under_dots")
end)
S.hc_pcf_under_dots_phone = guarded("hc_pcf_under_dots_phone", function()
	if not ready() then
		return
	end
	for _, s in ipairs(PHONES) do
		underDots(s, true)
	end
	KC.flushErrors("hc_pcf_under_dots_phone")
end)

S.hc_pcf_resize = guarded("hc_pcf_resize", function()
	if not ready() then
		return
	end
	fight(PC[1], "resize", "Raid", { Full = true }, function(tag, b, B, Hud)
		if not T.check(on(key("SPECIAL")), tag .. ": the round keys are there") then
			return
		end
		b.Energy(50)
		tick(function()
			calm(B)
			B.cd.Cheer = os.clock() + 60
		end)
		local parts = #bgui():GetDescendants()
		press("One", "Begin") -- (held while the screen changes)
		for _, s in ipairs({ { 2560, 1440 }, { 1280, 720 }, { 1920, 1080 }, { 1280, 720 } }) do
			Mock.SetViewport(s[1], s[2])
			KC.advance(0.8)
			local u = step(s[2])
			local t = tag .. fmt(" -> %dx%d", s[1], s[2])
			local r = H.rect(key("SPECIAL"))
			T.check(r.R - r.X == 48 * u and r.X == s[1] - 72 * u and r.Y == s[2] - 76 * u, t .. ": the keys in this screen's cells", H.show(r))
			T.check(look("CHEER") == "wait" and (key("SPECIAL"):GetAttribute("Meter") or 0) > 0 and capText("DASH") == "Shift", t .. ": what they showed stays")
			local n = 0
			for _, c in ipairs(bgui():GetChildren()) do
				n = n + ((c.Name == "RingKeys" or c.Name == "Enemies") and 1 or 0)
			end
			T.eq(n, 2, t .. ": one ring, one row of dots")
			T.check(ragged(ring()) == nil and ragged(dotsBox()) == nil, t .. ": on whole px", tostring(ragged(ring())))
		end
		press("One", "End")
		KC.advance(0.3)
		T.check(math.abs(#bgui():GetDescendants() - parts) <= 40, tag .. ": nothing is left over", fmt("%d, was %d", #bgui():GetDescendants(), parts))
		-- a keyboard unplugged / plugged: the phone's ring and back
		UIS.TouchEnabled, UIS.KeyboardEnabled = true, false
		Mock.SetViewport(844, 390)
		KC.advance(0.8)
		T.check(ring():FindFirstChild("SpecialButton") == nil and on(key("ATTACK")) and capOf("ATTACK") == nil, tag .. ": a touch screen's ring has no caps and no SPECIAL key")
		UIS.TouchEnabled, UIS.KeyboardEnabled = false, true
		Mock.SetViewport(1280, 720)
		KC.advance(0.8)
		T.check(on(key("SPECIAL")) and capText("ATTACK") == "E", tag .. ": and the PC's again")
	end)
	KC.flushErrors("hc_pcf_resize")
end)

S.hc_pcf_watch = guarded("hc_pcf_watch", function()
	if not ready() then
		return
	end
	for _, s in ipairs({ PC[1], PC[3] }) do
		fight(s, "watch", "Raid", { Watch = true }, function(tag, b, B)
			T.check(B.Fighter ~= true, tag .. ": (setup) a spectator")
			T.check(not on(ring()) and (dotsBox() == nil or #dots() == 0), tag .. ": no round key, no dot, no line at the foot")
			T.check(Mock.BoundActions[ACTION.C] == nil and Mock.BoundActions[ACTION.E] == nil, tag .. ": no fight key is bound")
			T.check(on(bgui().Root:FindFirstChild("TopCard")), tag .. ": the watching card is up")
		end)
	end
	KC.flushErrors("hc_pcf_watch")
end)

return S
