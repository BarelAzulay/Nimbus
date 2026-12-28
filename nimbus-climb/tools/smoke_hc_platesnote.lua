-- smoke_hc_platesnote.lua: the held-calls lane `hc-platesnote` (owner decision 82, .superpowers/held-calls/WAVE_hc-platesnote.md):
-- a player who had a home while the buy plates stood on it gets ONE toast, ONE time ever: "Upgrade your home from the Home
-- button". Loaded by tools/smoke.py in the server world (booted), the client world and the phone world:
--   hc_pn_who      (server) which saves owe the note: a home of its own in the STORED save (a station, a star, a plot);
--                  not a save without a home, not a new player, not on that player's second and third visit either
--   hc_pn_once     (server) the seen flag is in the save: never again after a rejoin; left before it showed = still owed;
--                  nothing else of the old save changes
--   hc_pn_safe     (server) a save that could not be read owes and marks nothing (until it is read); a new player whose
--                  save could not be read builds, leaves, comes back: no note; forged reports change nothing
--   hc_pn_taught   (server) the tutorial's arrow at a row of the Home window teaches it: no note after it
--   hc_pn_two      (server) two players: each their own
--   hc_pn_shows    (client) the toast comes at a calm moment, is reported once it could be read, and never twice
--   hc_pn_busy     (client) every busy moment holds it back; broken off before it could be read = not reported, it comes back
--   hc_pn_fits     (client; _phone) one toast, every word on it, on the screen, clear of the menu tiles and the Home glow
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"
local fmt = string.format
local TEXT = "Upgrade your home from the Home button" -- (the owner's words, decision 82)
local ATTR, EVENT, MARK = "PlatesNote", "PlatesNote", "PlatesNote"

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local advance, mod = K.advance, K.mod
	local seq = 0

	local function DS()
		return mod("DataService")
	end
	local function TSv()
		return mod("TutorialService")
	end
	local function newId()
		seq = seq + 1
		return 988200 + seq
	end
	local function key(id)
		return K.config().Tokens.DataStoreName .. "/u_" .. id
	end
	local function stored(id)
		return Mock.DataStore.Data[key(id)]
	end
	local function flag(id)
		local rec = stored(id)
		return rec and type(rec.Migrations) == "table" and rec.Migrations[MARK] or nil
	end
	-- a save as the build before this one wrote it (Migrations of that build, no PlatesNote)
	local function oldSave(id, home, tut, extra)
		local rec = {
			Version = 2, Tokens = 321, Pets = { pebble_pup = 2 }, Equipped = {}, Items = {},
			Stats = { Matches = 3, Wins = 2, TokensEarned = 400, Spins = 2, BestTimes = {} },
			Discovered = { pebble_pup = true }, IndexClaimed = {}, Tutorial = tut or { Step = 22, Done = true, Gifted = true },
			Cash = 5, Gems = 7, PetLevels = {}, Food = {},
			Migrations = { P4 = true, P5Dungeon = true, P5Home = true, P5MouseLock = true, B2GardenSolo = true, B3ItemsRefund = true, B4TeamFollow = true },
			Home = home or {},
		}
		for k, v in pairs(extra or {}) do
			rec[k] = v
		end
		Mock.DataStore.Data[key(id)] = rec
		return rec
	end
	local function join(id)
		local p = Mock.AddPlayer("Note" .. id, id)
		advance(1.5)
		return p
	end
	local function leave(p)
		Mock.RemovePlayer(p)
		advance(2)
	end
	local function owes(p)
		return p:GetAttribute(ATTR) == true
	end
	local function report(p, ...)
		Mock.FromClient(K.remoteFolder():FindFirstChild("TutorialEvent"), p, ...)
		advance(0.4)
	end
	local function build(p, id, level)
		DS().MutateHome(p, function(home)
			home.Stations[id] = level
			return true
		end)
		advance(0.6)
	end

	S.hc_pn_who = guarded("hc_pn_who", function()
		if not K.needBoot() then
			return
		end
		local cases = {
			{ "a built home, the tutorial finished", { Level = 4, Prestige = 0, Stations = { Garden = 1, Press1 = 3 } }, nil, nil, true },
			{ "a star and nothing built since", { Level = 0, Prestige = 1, Stations = {} }, nil, nil, true },
			{ "only an old station that was folded away", { Level = 2, Prestige = 0, Stations = { Collector = 2 } }, nil, nil, true },
			{ "a claimed plot, nothing built, the tutorial skipped", {}, { Step = 1000, Done = true, Gifted = true }, { SpotIndex = 4 }, true },
			{ "no home at all", {}, nil, nil, false },
			{ "stations at level 0", { Level = 0, Prestige = 0, Stations = { Press1 = 0 } }, nil, nil, false },
		}
		for _, c in ipairs(cases) do
			local id = newId()
			oldSave(id, c[2], c[3], c[4])
			local p = join(id)
			T.eq(owes(p), c[5], "who: " .. c[1] .. (c[5] and ": the note is owed" or ": no note"))
			leave(p)
			T.eq(flag(id) == true, not c[5], "who: " .. c[1] .. (c[5] and ": nothing marked before it was shown" or ": settled in the save, for good"))
		end
		-- a new player: first visit with a home built in it, second visit, third visit
		local id = newId()
		local p = join(id)
		T.eq(owes(p), false, "who: a new player's first visit: no note")
		build(p, "Garden", 1)
		build(p, "Press1", 5)
		T.eq(owes(p), false, "who: ...nor once the home is built")
		leave(p)
		local rec = stored(id)
		T.check(rec and rec.Home and rec.Home.Stations and rec.Home.Stations.Press1 == 5, "who: (setup) the new player's home is in the save")
		for visit = 2, 3 do
			p = join(id)
			T.eq(owes(p), false, "who: a new player's visit " .. visit .. ": no note")
			report(p, EVENT)
			leave(p)
		end
	end)

	S.hc_pn_once = guarded("hc_pn_once", function()
		if not K.needBoot() then
			return
		end
		local id = newId()
		oldSave(id, { Level = 4, Prestige = 1, Stations = { Garden = 2, Press1 = 9, Kitchen = 1 }, Garden = { "pebble_pup" } }, nil, { SpotIndex = 5, FutureField = { A = 1 } })
		local p = join(id)
		T.eq(owes(p), true, "once: an old save owes the note")
		leave(p)
		T.check(flag(id) == nil, "once: left before it showed: not marked", tostring(flag(id)))
		p = join(id)
		T.eq(owes(p), true, "once: ...so the next visit still owes it")
		report(p, EVENT)
		T.eq(owes(p), false, "once: shown: the player's flag goes")
		report(p, EVENT)
		leave(p)
		T.eq(flag(id), true, "once: ...and the save says so")
		local rec = stored(id)
		local h = rec.Home
		T.check(rec.Tokens == 321 and rec.Cash >= 5 and rec.Gems == 7 and rec.Pets.pebble_pup == 2 and rec.SpotIndex == 5 and rec.Version == 2 and rec.FutureField and rec.FutureField.A == 1
			and h.Prestige == 1 and h.Stations.Garden == 2 and h.Stations.Press1 == 9 and h.Stations.Kitchen == 1 and rec.Migrations.P4 == true and rec.Migrations.B4TeamFollow == true,
			"once: nothing else of the old save changed")
		for visit = 1, 2 do
			p = join(id)
			advance(3)
			T.eq(owes(p), false, "once: rejoin " .. visit .. ": never again")
			leave(p)
		end
		-- the same save read by another server's module copy: the flag travels with the save
		T.check(stored(id).Migrations[MARK] == true, "once: the flag stays in the save")
	end)

	S.hc_pn_safe = guarded("hc_pn_safe", function()
		if not K.needBoot() then
			return
		end
		local D = Mock.DataStore
		-- an old player, the store down at the join
		local id = newId()
		oldSave(id, { Level = 4, Prestige = 0, Stations = { Garden = 1, Press1 = 3 } })
		D.Fail = true
		local p = join(id)
		advance(6)
		T.check(DS().IsProvisional(p) == true, "safe: (setup) the save could not be read")
		T.eq(owes(p), false, "safe: an unread save owes nothing yet")
		report(p, EVENT)
		D.Fail = false
		advance(30)
		T.check(DS().IsProvisional(p) == false, "safe: (setup) the save is read at last")
		T.eq(owes(p), true, "safe: ...now it is owed: the report of before marked nothing")
		leave(p)
		T.check(flag(id) == nil and stored(id).Home.Stations.Press1 == 3, "safe: the save is whole and not marked")
		-- read, then taken over by another server in the middle of the visit (the session plays on a stand-in)
		id = newId()
		oldSave(id, { Level = 4, Prestige = 0, Stations = { Garden = 1, Press1 = 3 } })
		p = join(id)
		T.eq(owes(p), true, "safe: (setup) a second old player owes it")
		stored(id).Lock = { Id = "server-B", Job = "job-B", Place = 1, At = os.time() }
		DS().Save(p)
		advance(1)
		T.check(DS().IsProvisional(p) == true, "safe: (setup) another server took the save")
		T.eq(owes(p), false, "safe: a stand-in owes nothing")
		report(p, EVENT)
		stored(id).Lock = nil
		advance(30)
		T.check(DS().IsProvisional(p) == false and owes(p) and flag(id) == nil, "safe: the save is back: owed again, the report in between marked nothing", tostring(owes(p)) .. " " .. tostring(flag(id)))
		leave(p)
		-- a new player, the store down: builds, leaves; what is written later must not look like an old save
		local nid = newId()
		D.Fail = true
		local n = join(nid)
		advance(6)
		DS().AddTokens(n, 40)
		DS().GetProfile(n).SpotIndex = 6 -- (as SpotService.Claim remembers the plot)
		DS().MarkDirty(n)
		Mock.RemovePlayer(n)
		advance(4)
		D.Fail = false
		advance(60)
		local rec = stored(nid)
		T.check(rec and rec.SpotIndex == 6 and rec.Tokens == 40, "safe: (setup) the late save of the new player landed")
		n = join(nid)
		T.eq(owes(n), false, "safe: a new player whose first save landed late: no note on the second visit")
		-- forged reports
		local before = DS().GetTutorial(n)
		for _, junk in ipairs({ EVENT, 5, true, {}, string.rep("PlatesNote", 9), "platesnote" }) do
			report(n, junk)
		end
		report(n, EVENT, "extra", { Tokens = 1e9 })
		local after = DS().GetTutorial(n)
		T.check(before.Step == after.Step and before.Done == after.Done and DS().GetTokens(n) == DS().GetProfile(n).Tokens and not owes(n), "safe: forged reports change nothing")
		leave(n)
	end)

	S.hc_pn_taught = guarded("hc_pn_taught", function()
		if not K.needBoot() then
			return
		end
		-- saved at 'machine' with the Cash for the farm: the arrow stands at the Home button, the farm's row
		local id = newId()
		oldSave(id, { Level = 1, Prestige = 0, Stations = { Garden = 1 } }, { Step = 13, Done = true, Gifted = true }, { SpotIndex = 3, Cash = 500 })
		local p = join(id)
		T.eq(owes(p), true, "taught: at 'machine' without a plot yet: still owed (the arrow leads to a gate)")
		local SS = mod("SpotService")
		for i = 1, 12 do
			if SS.GetOwner(i) == nil and SS.Claim(p, i) then
				break
			end
		end
			advance(2)
		local st = TSv().GetState(p)
		T.check(st and st.Target and st.Target.Kind == "Menu" and st.Target.Id == "Home" and st.Target.Station ~= nil, "taught: (setup) the arrow stands at a row of the Home window", st and tostring(st.Target and st.Target.Kind) .. " " .. tostring(st.Hint))
		T.eq(owes(p), false, "taught: ...the tutorial says it: no note")
		leave(p)
		T.eq(flag(id), true, "taught: ...settled in the save")
		-- skipped before it came that far: nobody told this player
		local sid = newId()
		oldSave(sid, { Level = 3, Prestige = 0, Stations = { Garden = 1, Press1 = 2 } }, { Step = 3, Done = false, Gifted = false }, { SpotIndex = 3 })
		local q = join(sid)
		T.eq(owes(q), true, "taught: an old home with the tutorial still at the shop: owed")
		report(q, "Skip")
		advance(0.6)
		T.eq(owes(q), true, "taught: ...skipped there: still owed")
		report(q, EVENT)
		leave(q)
		T.eq(flag(sid), true, "taught: ...and marked once shown (the tutorial is over: the report still counts)")
	end)

	S.hc_pn_two = guarded("hc_pn_two", function()
		if not K.needBoot() then
			return
		end
		local ia, ib, ic = newId(), newId(), newId()
		oldSave(ia, { Level = 4, Prestige = 0, Stations = { Garden = 1, Press1 = 3 } })
		oldSave(ib, { Level = 4, Prestige = 0, Stations = { Garden = 1, Press1 = 3 } })
		local a, b, c = join(ia), join(ib), join(ic)
		T.check(owes(a) and owes(b) and not owes(c), "two: two old players owe it, the new one between them does not")
		report(c, EVENT)
		T.check(owes(a) and owes(b), "two: the new player's report touches nobody")
		report(a, EVENT)
		T.check(not owes(a) and owes(b), "two: one was shown it: only that one is done")
		leave(a)
		leave(b)
		leave(c)
		T.check(flag(ia) == true and flag(ib) == nil and flag(ic) == true, "two: ...in the saves too", tostring(flag(ia)) .. " " .. tostring(flag(ib)) .. " " .. tostring(flag(ic)))
	end)

	return S
end

----------------------------------------------------------------------------------------------------
-- client half
----------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local RS = game:GetService("ReplicatedStorage")
	local UIS = game:GetService("UserInputService")
	local Players = game:GetService("Players")
	local function advance(t)
		Mock.Advance(t)
	end
	local function shared(name)
		return require(RS:WaitForChild("Shared"):WaitForChild(name))
	end
	local function client(path)
		local ok, m = pcall(require, Mock.GetPath(ROOTS.client .. "/" .. path))
		return ok and m or nil
	end
	local function controller(name)
		return client("Controllers/" .. name)
	end
	local function me()
		return Players.LocalPlayer
	end
	local function pg()
		return me():FindFirstChildOfClass("PlayerGui")
	end
	local function toClient(name, ...)
		Mock.ToClient(RS:WaitForChild("Remotes"):FindFirstChild(name), ...)
	end
	local function boot()
		if not RS:FindFirstChild("Remotes") then
			local folder = Instance.new("Folder")
			folder.Name = "Remotes"
			for _, n in ipairs(shared("Config").Remotes) do
				local r = Instance.new("RemoteEvent")
				r.Name = n
				r.Parent = folder
			end
			folder.Parent = RS
		end
		if not (pg() and pg():FindFirstChild("NimbusMenu")) then
			Mock.RunScript(Mock.GetPath(ROOTS.client .. "/Main"))
			advance(3)
		end
		client("UiGate").MarkPlayed()
		advance(0.6)
	end
	-- the toast cards on the screen: { { Text, Card, Label } }
	local function cards()
		local out = {}
		local gui = pg():FindFirstChild("NimbusNotify")
		local stack = gui and gui:FindFirstChild("ToastStack", true)
		for _, slot in ipairs(stack and stack:GetChildren() or {}) do
			if slot:IsA("GuiObject") then
				for _, d in ipairs(slot:GetDescendants()) do
					if d:IsA("TextLabel") and #d.Text > 3 then
						local card = d
						while card.Parent ~= slot do
							card = card.Parent
						end
						out[#out + 1] = { Text = d.Text, Card = card, Label = d }
					end
				end
			end
		end
		return out
	end
	local function note()
		for _, c in ipairs(cards()) do
			if c.Text:sub(1, #TEXT) == TEXT then
				return c
			end
		end
		return nil
	end
	local function reports(mark)
		local n = 0
		for i = mark + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == "TutorialEvent" and e.args[1] == EVENT then
				n = n + 1
			end
		end
		return n
	end
	local function tutorial(step)
		local Steps = shared("TutorialSteps").Steps
		local s = Steps[step]
		toClient("TutorialState", { Step = step, Total = #Steps, Id = s.Id, Title = s.Title, Text = s.Text, CompleteOn = s.CompleteOn, Hint = s.Hint, Chapter = s.Chapter, Done = false })
		advance(0.3)
	end
	local function tutorialOff()
		local n = #shared("TutorialSteps").Steps
		toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		advance(0.6)
	end
	local function calm()
		local A = shared("Config").Attr
		me():SetAttribute(A.InMatch, false)
		me():SetAttribute(A.InBattle, nil)
		me():SetAttribute(A.OnPodium, nil)
		controller("MenuController").Close()
		tutorialOff()
		me():SetAttribute(ATTR, nil)
		advance(20) -- (the toasts of the scenarios before have gone)
	end
	-- the server's part: owed, and taken away once reported
	local function owe()
		me():SetAttribute(ATTR, true)
	end
	-- seconds until the note's card is there (limit: not within it)
	local function untilNote(limit)
		local t = 0
		while t < limit do
			if note() then
				return t
			end
			advance(0.25)
			t = t + 0.25
		end
		return nil
	end

	S.hc_pn_shows = guarded("hc_pn_shows", function()
		boot()
		calm()
		local mark = #Mock.RemoteLog
		advance(15)
		T.check(note() == nil and reports(mark) == 0, "shows: a player who is owed nothing sees nothing")
		owe()
		local t = untilNote(15)
		if not T.check(t ~= nil, "shows: an owed note comes at a calm moment") then
			me():SetAttribute(ATTR, nil)
			return
		end
		T.check(t >= 3, "shows: ...a few calm seconds after the player is there, not at once", tostring(t))
		T.eq(note().Text, TEXT, "shows: ...with the owner's words")
		T.eq(#cards(), 1, "shows: ...one toast")
		T.check(reports(mark) == 0, "shows: not reported the moment it slides in")
		advance(1.4)
		T.eq(reports(mark), 0, "shows: ...nor after a second and a half")
		advance(1.6)
		T.eq(reports(mark), 1, "shows: reported once it could be read")
		T.check(note() ~= nil, "shows: ...and it stays for its time")
		advance(1.5)
		T.eq(reports(mark), 1, "shows: ...one report, not one a tick")
		-- the server did not hear it: asked again, the toast never comes twice
		advance(12)
		T.check(note() == nil, "shows: it leaves by itself")
		T.check(reports(mark) >= 2, "shows: an unanswered report is sent again", tostring(reports(mark)))
		advance(20)
		T.check(note() == nil, "shows: ...but the toast is not shown twice")
		me():SetAttribute(ATTR, nil)
		advance(1)
		local now = #Mock.RemoteLog
		advance(20)
		T.check(note() == nil and reports(now) == 0, "shows: answered: nothing more")
		T.eq(#Mock.Errors, 0, "shows: no client script errors")
	end)

	S.hc_pn_busy = guarded("hc_pn_busy", function()
		boot()
		local A = shared("Config").Attr
		local MC, NC, Gate = controller("MenuController"), controller("NotifyController"), client("UiGate")
		local moments = {
			{ "the title screen", function()
				NC.SetHeld("MainMenu", true)
			end, function()
				NC.SetHeld("MainMenu", false)
			end },
			{ "before PLAY", function()
				Gate._ResetForTests()
			end, function()
				Gate.MarkPlayed()
			end },
			{ "an obby match", function()
				me():SetAttribute(A.InMatch, true)
			end, function()
				me():SetAttribute(A.InMatch, false)
			end },
			{ "a fight or a raid", function()
				me():SetAttribute(A.InBattle, "B7")
			end, function()
				me():SetAttribute(A.InBattle, nil)
			end },
			{ "a dungeon run", function()
				me():SetAttribute(A.InBattle, "D12")
			end, function()
				me():SetAttribute(A.InBattle, nil)
			end },
			{ "the ring's podium", function()
				me():SetAttribute(A.OnPodium, true)
			end, function()
				me():SetAttribute(A.OnPodium, nil)
			end },
			{ "the tutorial", function()
				tutorial(17)
			end, tutorialOff },
			{ "the open Home window", function()
				MC.Open("Home")
			end, function()
				MC.Close()
			end },
			{ "the open Pets window", function()
				MC.OpenTeam()
			end, function()
				MC.Close()
				controller("PetsController").Close()
			end },
			{ "a knocked out player", function()
				me().Character:FindFirstChildOfClass("Humanoid").Health = 0
			end, function()
				me().Character:FindFirstChildOfClass("Humanoid").Health = 100
			end, 6 }, -- (Roblox brings the character back by itself after a few seconds)
			{ "other toasts", function()
				for i = 1, 3 do
					NC.Toast("Something important " .. i, "good", 8)
				end
			end, function()
				advance(4)
			end, 6 },
		}
		for _, m in ipairs(moments) do
			calm()
			local mark = #Mock.RemoteLog
			m[2]()
			advance(0.2)
			owe()
			local seen = untilNote(m[4] or 12)
			T.check(seen == nil and reports(mark) == 0, "busy: " .. m[1] .. ": no note, no report", tostring(seen))
			m[3]()
			if not m[4] then
				T.check(untilNote(2) == nil, "busy: " .. m[1] .. ": just over: a few calm seconds first")
			end
			T.check(untilNote(20) ~= nil, "busy: " .. m[1] .. ": over: it comes")
			advance(3)
			T.eq(reports(mark), 1, "busy: " .. m[1] .. ": ...and is reported")
			me():SetAttribute(ATTR, nil)
		end
		-- broken off before it could be read
		calm()
		local mark = #Mock.RemoteLog
		owe()
		T.check(untilNote(15) ~= nil, "busy: (setup) the note is up")
		advance(0.5)
		me():SetAttribute(A.InBattle, "B8")
		advance(12)
		T.eq(reports(mark), 0, "busy: a fight half a second after it came: not reported")
		me():SetAttribute(A.InBattle, nil)
		T.check(untilNote(15) ~= nil, "busy: ...it comes again after the fight")
		advance(3)
		T.eq(reports(mark), 1, "busy: ...and is reported now")
		me():SetAttribute(ATTR, nil)
		-- taken back while it waits (the tutorial taught it)
		calm()
		mark = #Mock.RemoteLog
		owe()
		advance(1.5)
		me():SetAttribute(ATTR, nil)
		T.check(untilNote(12) == nil and reports(mark) == 0, "busy: settled by the server while it waited: it does not come")
		-- a second player's flag is not mine
		local other = Mock.AddPlayer("NoteOther", 988901)
		other:SetAttribute(ATTR, true)
		T.check(untilNote(12) == nil and reports(mark) == 0, "busy: another player's note does not show on my screen")
		Mock.RemovePlayer(other)
	end)

	local function box(g, by)
		by = by or 0
		return { g.AbsolutePosition.X - by, g.AbsolutePosition.Y - by, g.AbsolutePosition.X + g.AbsoluteSize.X + by, g.AbsolutePosition.Y + g.AbsoluteSize.Y + by }
	end
	local function meet(a, b)
		return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
	end
	local function fits(sizes, label)
		boot()
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local MC, A = controller("MenuController"), shared("Config").Attr
		local ok, err = pcall(function()
			for _, size in ipairs(sizes) do
				local touch = size[3] == true
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
				Mock.SetViewport(size[1], size[2])
				calm()
				local tag, tight = fmt("%s %dx%d", label, size[1], size[2]), size[4] == true
				-- a home with something to pay: the Home button glows
				me():SetAttribute(A.SpotIndex, 7)
				me():SetAttribute(A.Cash, 9000)
				toClient("ProfileSync", {
					Tokens = 100, Pets = { pebble_pup = 1 }, Equipped = {}, Items = {}, Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
					Perks = {}, Discovered = {}, IndexClaimed = {}, Tutorial = { Step = 22, Done = true, Gifted = true }, Cash = 9000, Gems = 12345, Berries = 0,
					Home = { Level = 2, Prestige = 0, Stations = { Garden = 1, Press1 = 1 }, Garden = {}, Gym = {}, CollectorCash = 0 },
					Food = {}, Tiers = {}, Hybrids = {}, PetLevels = {}, PetGrowth = {},
				})
				advance(0.6)
				T.check(MC.HomePay() == true, tag .. ": (setup) the Home button glows")
				owe()
				local up = untilNote(20)
				if T.check(up ~= nil, tag .. ": the note comes") then
					advance(0.8)
					local c = note()
					T.check(#cards() == 1 and c.Text == TEXT, tag .. ": one toast with every word", c.Text)
					local k = math.max(0.1, c.Label.AbsoluteSize.X / math.max(1, c.Label.Size.X.Offset))
					local b, l = c.Label.TextBounds, c.Label.AbsoluteSize
					T.check(c.Label.TextTruncate ~= Enum.TextTruncate.AtEnd or (b.X <= l.X + 1 and b.Y <= l.Y + 1), tag .. ": ...none of them cut", fmt("text %.0fx%.0f in %.0fx%.0f", b.X, b.Y, l.X, l.Y))
					T.check(b.X <= l.X + 1 and b.Y <= l.Y + 1, tag .. ": ...they fit their box", fmt("text %.0fx%.0f in %.0fx%.0f (%.2f)", b.X, b.Y, l.X, l.Y, k))
					local card = box(c.Card, 2)
					T.check(card[1] >= 0 and card[2] >= 0 and card[3] <= size[1] and card[4] <= size[2], tag .. ": ...whole on the screen", table.concat(card, " "))
					local on = {}
					for _, id in ipairs({ "Pets", "Index", "Home", "Stats" }) do
						local tile = MC.GetButton(id)
						if tile and tile.AbsoluteSize.X > 0 and meet(card, box(tile, 3)) then
							on[#on + 1] = id
						end
					end
					local tile = MC.GetButton("Home")
					for _, name in ipairs({ "PayRim", "PayChip" }) do
						local g = tile.Parent:FindFirstChild(name)
						if g and g.Visible and meet(card, box(g, 3)) then
							on[#on + 1] = name
						end
					end
					if tight then
						-- (a 320 px wide phone: the column has no room beside the menu tiles, every toast lies over them)
						advance(10)
						controller("NotifyController").Toast("+25 cloud tokens", "token", 3)
						advance(0.8)
						local other = cards()[1]
						T.check(#on > 0 and other and meet(box(other.Card, 2), box(MC.GetButton("Pets"), 3)), tag .. ": ...where the shortest toast of the game lies over the tiles too (known, as before)", table.concat(on, ", "))
						advance(4)
						on = {}
					end
					T.check(#on == 0, tag .. ": ...clear of the menu tiles and the Home button's glow", table.concat(on, ", "))
					T.check(MC.HomePay() == true, tag .. ": ...and the glow stays on")
				end
				me():SetAttribute(ATTR, nil)
			end
		end)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		calm()
		if not ok then
			error(err, 0)
		end
	end
	S.hc_pn_fits = guarded("hc_pn_fits", function()
		fits({ { 1920, 1080 }, { 1280, 720 } }, "fits")
	end)
	S.hc_pn_fits_phone = guarded("hc_pn_fits_phone", function()
		fits({ { 568, 320, true }, { 693, 320, true }, { 640, 360, true }, { 844, 390, true }, { 390, 844, true }, { 360, 640, true }, { 320, 568, true, true } }, "fits")
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
