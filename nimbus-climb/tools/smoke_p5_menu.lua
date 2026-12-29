-- smoke_p5_menu.lua: Phase 5 loading screen, main menu before spawning, settings (ARCHITECTURE_V3.md "Phase 5 build
-- contract" 7.1-7.3; menu W3). Loaded by tools/smoke.py in the server world and the client world:
--   p5menu_spawn       (server) with Config.MainMenu.Enabled a joining player has no Character until MenuPlay; a second
--                      MenuPlay (and junk arguments) does nothing; no remote -> the character appears after the 90 s
--                      fallback on the mock clock; death -> a new character after Players.RespawnTime; a player leaving
--                      before PLAY leaves nothing behind; Enabled false -> the character spawns at once; CharacterAutoLoads
--                      stays false
--   client_p5loading   the ReplicatedFirst screen: RemoveDefaultLoadingScreen called, no text before Shared.Theme, the bar
--                      never goes back, 85% while the profile is not loaded, SKIP only after 6 s, tips rotate every 5 s,
--                      Done at 100% (ProfileLoaded), at MaxSeconds and on SKIP, gone after the fade; (quick wins, win 7)
--                      the tag line is Config.Tagline and the first tip is random (math.random stubbed to k shows tips[k]
--                      for two k with the same UserId), not UserId % #tips
--   client_p5menu      with the menu enabled: every ScreenGui except NimbusLoading / NimbusMainMenu / NimbusNotify is off until
--                      PLAY (incl. one created later and NimbusDash / NimbusRun / NimbusIndex / NimbusNpcDialog /
--                      NimbusTutorialPointer by name), Shift / Q do nothing before PLAY, no character before PLAY, MenuPlay
--                      fired once, camera Scriptable then Custom, Played once, the tutorial gui off before / on after, the
--                      loading screen faded by the menu, the UPDATES badge, /menu reopens it without a second MenuPlay;
--                      (quick wins, win 1) the world cards (BillboardGuis named in Config.MainMenu.HideCards) are off on
--                      the title screen (one added or switched on meanwhile too) and back as their owner left them after
--                      PLAY, other BillboardGuis (a player's TitleTag) untouched; gameplay toasts wait for PLAY
--                      (NotifyController.SetHeld / IsHeld, owner-keyed; review round 1: all six shown after PLAY, in
--                      order, one by one), a "bad" toast shows at once; the release after PLAY always runs to the end (a
--                      throwing Orbit.stop / Gate.open still lets the toasts go and brings the cards back); (win 7) the
--                      tag line is Config.Tagline; (credits look B) the Credits window shows the owner's texts from
--                      UpdateNotes.Credits ("CREATED BY" / "St.Gavin" / "the boss" / the thank-you line), no Claude
--   client_p5credits   (credits look B "Signed by the Maker", desktop 1920x1080 + 1280x720) the Signboard window: the fixed
--                      roof (never stretched: same design size while the window resizes), navy header + CREDITS (Theme
--                      Sign = LuckiestGuy), wood frame, cream body; the polaroid (-5 deg, pin, the creator's headshot
--                      rbxthumb on the sky gradient, "the boss"), the navy plank with the SAINTSFIELD wordmark (TextureIds
--                      saintsfield_wordmark, aspect kept), CREATED BY, the signature (Theme.Fonts.Signature =
--                      PermanentMarker, -3 deg, a swash), the italic gold thank-you line, the round SF emblem sticker
--                      (TextureIds saintsfield_emblem, gold ring, ~12 deg) covering no text; nothing outside the body, no
--                      text under the floor; the texts come from UpdateNotes.Credits alone; the id = game.CreatorId for a
--                      user-owned game, else Config.CreatorUserId; X / Esc / gamepad B / CloseWindows close it; opening
--                      it hides what peeked out behind it (the DEV panel's Restart / Skip tutorial buttons) and fires
--                      MenuController.WindowOpened("Credits") like the other windows
--   client_p5credits_mobile  the same window on a landscape phone 844x390 (side by side) and a portrait one 390x844
--                      (the polaroid stacked above the text)
--   p5menu_orbit_cards (server; review round 1) the title screen census in the built lobby: every BillboardGui the menu's
--                      camera orbit comes within MaxDistance of (the client-built RaidGateTag too) is in HideCards
--   client_p5menu_mobile (phone 390x844) PLAY >= 56 px and on screen, no menu text under 14 px or off screen, SETTINGS is
--                      a bottom sheet below 0.44 H, a tap sends MenuPlay once
--   client_p5settings  sliders -> ONE SettingsSet after the 0.4 s debounce with clamped whole numbers; Graphics Low hides
--                      NC_Detail decor (emitters off) and pushes GfxLow, High restores; Shake OFF; Mouse lock starts ON (bug batch 2 #21), OFF / ON
--                      (one SettingsSet each, the row names the L key); SeenNotes on UPDATES
--
-- Every OTHER scenario runs with the menu DISABLED (contract 7.2: "what every existing smoke scenario and the mock get
-- unless a test sets Enabled"): smoke_common.lua sets Config.MainMenu.Enabled = false in every world's boot, and on the
-- client it plays DataService's part for the loading screen (the player attribute ProfileLoaded = true) and gives the
-- mock ReplicatedFirst:RemoveDefaultLoadingScreen. Deterministic: no RNG, mock clock only. Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"

local function sharedModule(name)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local inst = shared and shared:FindFirstChild(name)
	return inst and require(inst) or nil
end

-- the default for every scenario (the menu off: today's instant spawn, nothing gated) is set by smoke_common.lua's boot

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local Players = game:GetService("Players")

	S.p5menu_spawn = guarded("p5menu_spawn", function()
		local advance, mod = K.advance, K.mod
		local Config = K.config()
		local PS = mod("PlayerService")
		if not T.check(PS and type(PS.SpawnPlayer) == "function" and type(PS.HasSpawned) == "function",
			"p5menu: PlayerService.SpawnPlayer / HasSpawned exist") then
			return
		end
		T.eq(Players.CharacterAutoLoads, false, "p5menu: Players.CharacterAutoLoads stays false (PlayerService spawns every character)")
		local folder = K.remoteFolder and K.remoteFolder() or game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
		local menuPlay = folder and folder:FindFirstChild("MenuPlay")
		if not T.check(menuPlay ~= nil, "p5menu: the MenuPlay remote exists") then
			return
		end
		local St = PS._St
		local cfg = Config.MainMenu
		local was = cfg.Enabled
		local made = {}
		local ok, err = pcall(function()
			cfg.Enabled = true
			-- 1. held until MenuPlay
			local a = Mock.AddPlayer("MenuAva", 870001)
			made[#made + 1] = a
			advance(0.6)
			T.check(a.Character == nil, "p5menu: a joining player has no character before PLAY")
			T.eq(PS.HasSpawned(a), false, "p5menu: HasSpawned is false before PLAY")
			T.check(St and St.waiting[a] == true, "p5menu: the player is recorded as waiting")
			T.eq(a:GetAttribute((Config.Attr and Config.Attr.ProfileLoaded) or "ProfileLoaded"), true,
				"p5menu: the ProfileLoaded attribute is set once the profile loaded (the loading screen's last stage)")
			Mock.FromClient(menuPlay, a)
			advance(0.5)
			local char = a.Character
			T.check(char ~= nil and char.Parent ~= nil, "p5menu: MenuPlay spawns the character")
			T.eq(PS.HasSpawned(a), true, "p5menu: HasSpawned after MenuPlay")
			T.check(St.waiting[a] == nil and St.timers[a] == nil, "p5menu: no waiting mark / fallback timer left after the spawn")
			-- 2. a second MenuPlay (also with junk) does nothing
			advance(1.5)
			Mock.FromClient(menuPlay, a)
			Mock.FromClient(menuPlay, a, "junk", 1e300, {})
			advance(0.5)
			T.check(a.Character == char, "p5menu: a second MenuPlay (or junk arguments) loads no new character")
			-- 3. death -> respawn after RespawnTime
			local hum = char:FindFirstChildOfClass("Humanoid")
			local respawn = Players.RespawnTime
			if T.check(hum ~= nil, "p5menu: the character has a Humanoid") then
				hum.Health = 0
				advance(math.max(0.2, respawn - 1))
				T.check(a.Character == char, "p5menu: no instant respawn (waits RespawnTime)")
				advance(1.6)
				local fresh = a.Character
				T.check(fresh ~= nil and fresh ~= char and fresh.Parent ~= nil, "p5menu: a dead player gets a new character after RespawnTime (" .. tostring(respawn) .. " s)")
			end
			-- 4. no MenuPlay -> the 90 s fallback
			local b = Mock.AddPlayer("MenuBen", 870002)
			made[#made + 1] = b
			advance(0.6)
			T.check(b.Character == nil, "p5menu: a player who never presses PLAY waits...")
			advance((tonumber(cfg.FallbackSeconds) or 90) - 2)
			T.check(b.Character == nil, "p5menu: ...still no character 2 s before the fallback")
			advance(2.5)
			T.check(b.Character ~= nil, "p5menu: the server spawns the character after FallbackSeconds without MenuPlay (Y13)")
			T.eq(PS.HasSpawned(b), true, "p5menu: HasSpawned after the fallback")
			Mock.FromClient(menuPlay, b)
			advance(0.4)
			-- 5. leaving before PLAY leaves nothing behind
			local c = Mock.AddPlayer("MenuCy", 870003)
			advance(0.6)
			Mock.RemovePlayer(c)
			advance(0.2)
			local left = {}
			for name, map in pairs(St) do
				if map[c] ~= nil then
					left[#left + 1] = name
				end
			end
			table.sort(left)
			T.check(#left == 0, "p5menu: a player who leaves before PLAY leaves nothing in the spawn state", table.concat(left, ", "))
			Mock.FromClient(menuPlay, c)
			advance(0.2)
			T.check(c.Character == nil, "p5menu: a MenuPlay from a player who left spawns nothing")
			-- 6. menu disabled: the character at once
			cfg.Enabled = false
			local d = Mock.AddPlayer("MenuDee", 870004)
			made[#made + 1] = d
			T.check(d.Character ~= nil, "p5menu: with Config.MainMenu.Enabled = false the character spawns at once on join")
			T.eq(PS.HasSpawned(d), true, "p5menu: HasSpawned at once with the menu disabled")
		end)
		cfg.Enabled = was
		if not ok then
			T.fail("p5menu: the spawn scenario crashed", tostring(err))
		end
		K.removePlayers(made)
		advance(0.5)
		K.flushErrors("p5menu_spawn")
	end)

	-- (quick wins, review round 1) the title screen census in the built lobby: every BillboardGui (on or off now) the
	-- menu's camera orbit comes within MaxDistance of (MainMenuController Orbit: Lobby.Origin + GateArcRadius towards GateFacing,
	-- Config.MainMenu OrbitRadius / OrbitHeight; 72 points) carries a name the menu hides (Config.MainMenu.HideCards)
	S.p5menu_orbit_cards = guarded("p5menu_orbit_cards", function()
		local Config = K.config()
		local lobby, cfg = Config.Lobby, Config.MainMenu
		local a0 = math.rad(lobby.GateFacing)
		local c = lobby.Origin + Vector3.new(math.cos(a0) * lobby.GateArcRadius, 0, math.sin(a0) * lobby.GateArcRadius)
		local orbit = {}
		for i = 0, 71 do
			local a = i / 72 * math.pi * 2
			orbit[#orbit + 1] = Vector3.new(c.X + math.cos(a) * cfg.OrbitRadius, c.Y + cfg.OrbitHeight, c.Z + math.sin(a) * cfg.OrbitRadius)
		end
		-- (kit B U4) the two authored title shots behind Config.Preview.TitleShots: Key A and Key P along their whole drift
		-- (MainMenuController Orbit.shot: Back studs before the Welcome Arch, Up studs up, Drift studs sideways)
		local shots = cfg.Shots
		if T.check(type(shots) == "table" and type(shots.A) == "table" and type(shots.P) == "table", "p5menu orbit: (U4) Config.MainMenu.Shots holds Key A and Key P") then
			local dir = Vector3.new(math.cos(a0), 0, math.sin(a0))
			local right = Vector3.new(-dir.Z, 0, dir.X)
			local arch = lobby.Origin + dir * shots.Arch
			for _, key in ipairs({ shots.A, shots.P }) do
				for i = 0, 8 do
					local s = key.Drift * (i / 8) - key.Drift / 2
					orbit[#orbit + 1] = arch - dir * key.Back + Vector3.new(0, key.Up, 0) + right * s
				end
			end
		end
		-- (ring12) a home builds its showcase tag when it is claimed, so claim them all: without this the census saw the tags only
		-- when an earlier scenario happened to leave some
		local SS, made = K.mod("SpotService"), {}
		local function freeHome()
			for i = 1, lobby.SpotCount do
				if SS.GetOwner(i) == nil then
					return i
				end
			end
			return nil
		end
		while freeHome() and #made < lobby.SpotCount do
			local p = K.freshPlayers(1, "Orbit")[1]
			made[#made + 1] = p
			SS.Claim(p, freeHome())
		end
		local hide = {}
		for _, name in ipairs(type(cfg.HideCards) == "table" and cfg.HideCards or {}) do
			hide[name] = true
		end
		local function at(b)
			local a = b.Adornee or b.Parent
			local p = nil
			if a and a:IsA("BasePart") then
				p = a.Position
			elseif a and a:IsA("Attachment") then
				p = a.WorldPosition
			elseif a and a:IsA("Model") then
				p = a:GetPivot().Position
			end
			return p and (p + b.StudsOffsetWorldSpace + b.StudsOffset) or nil
		end
		-- every card, the ones off right now too (an owner may switch one on while the menu is up: a home's showcase tag)
		local total, inRange, shown = 0, {}, {}
		local tags = 0
		for _, b in ipairs(workspace:GetDescendants()) do
			if b:IsA("BillboardGui") then
				total = total + 1
				local p = at(b)
				local range = b.MaxDistance
				local near = math.huge
				-- (a showcase tag floats over its pet, and pets differ in height: at any height it stays out of range)
				local flat = b.Name == "ShowcaseTag"
				tags = tags + (flat and 1 or 0)
				for _, q in ipairs(p and orbit or {}) do
					near = math.min(near, flat and Vector3.new(q.X - p.X, 0, q.Z - p.Z).Magnitude or (q - p).Magnitude)
				end
				if p and (range <= 0 or near <= range) then
					local line = string.format("%s %.0f/%s (%s%s)", b.Name, near, tostring(range), b.Parent and b.Parent.Name or "?", b.Enabled and "" or ", off now")
					inRange[#inRange + 1] = line
					if not hide[b.Name] then
						shown[#shown + 1] = line
					end
				end
			end
		end
		-- the client-built raid gate card (RaidGateController: "RaidGateTag", 5 studs over the NC_RaidGateCrest / NC_RaidGate
		-- part, MaxDistance 120) is not in this world: counted from its adornee
		local CS = game:GetService("CollectionService")
		local crest = CS:GetTagged("NC_RaidGateCrest")[1] or CS:GetTagged("NC_RaidGate")[1]
		if crest then
			total = total + 1
			local p = crest.Position + Vector3.new(0, 5, 0)
			local near = math.huge
			for _, q in ipairs(orbit) do
				near = math.min(near, (q - p).Magnitude)
			end
			if near <= 120 then
				local line = string.format("RaidGateTag %.0f/120 (client, %s)", near, crest.Name)
				inRange[#inRange + 1] = line
				if not hide.RaidGateTag then
					shown[#shown + 1] = line
				end
			end
		end
		table.sort(inRange)
		T.info("p5menu orbit: world BillboardGuis in range of the title screen's orbit (name nearest/MaxDistance)", #inRange .. " of " .. total .. ": " .. table.concat(inRange, ", "))
		T.check(total > 0, "p5menu orbit: (setup) the built lobby has world BillboardGuis", tostring(total))
		T.check(tags >= lobby.SpotCount, "p5menu orbit: (setup) every home has its showcase tag", tags .. " of " .. lobby.SpotCount)
		T.check(#shown == 0, "p5menu orbit: every world card in range of the title screen's camera orbit is one the menu hides (Config.MainMenu.HideCards)", table.concat(shown, ", "))
		K.removePlayers(made)
		K.advance(2)
		K.flushErrors("p5menu_orbit_cards")
	end)

	return S
end

----------------------------------------------------------------------------------------------------
-- client half
----------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	local LocalPlayer = Players.LocalPlayer
	local Config = sharedModule("Config")
	local ATTR = (Config and Config.Attr and Config.Attr.ProfileLoaded) or "ProfileLoaded"
	local H = { RemoveCalls = 0 }

	-- the mock has no ReplicatedFirst:RemoveDefaultLoadingScreen: count the calls (the script pcalls it anyway)
	do
		local rf = Mock.Classes and Mock.Classes.ReplicatedFirst
		local function shim()
			H.RemoveCalls = H.RemoveCalls + 1
		end
		if rf then
			if type(rf.methods) == "table" then
				rf.methods.RemoveDefaultLoadingScreen = shim
			end
			if type(rf.own) == "table" then
				rf.own.methods = rf.own.methods or {}
				rf.own.methods.RemoveDefaultLoadingScreen = shim
			end
		end
		-- DataService's part: the profile is loaded (the loading screen finishes in the client boot)
		if LocalPlayer then
			LocalPlayer:SetAttribute(ATTR, true)
		end
	end

	function H.advance(seconds)
		if KC and KC.advance then
			KC.advance(seconds)
		else
			Mock.Advance(seconds)
		end
	end
	function H.client(name)
		return require(Mock.GetPath(ROOTS["client"] .. "/" .. name))
	end
	function H.pg()
		return LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	function H.loadingScript()
		local folder = ROOTS["first"] and Mock.GetPath(ROOTS["first"]) or nil
		return folder and folder:FindFirstChild("LoadingScreen") or nil
	end
	function H.calls(name, from)
		local n = {}
		for i = (from or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == name then
				n[#n + 1] = e
			end
		end
		return n
	end
	function H.texts(root)
		local out = {}
		for _, d in ipairs(root:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
				out[#out + 1] = d
			end
		end
		return out
	end
	function H.find(root, name)
		return root and root:FindFirstChild(name, true) or nil
	end
	-- (quick wins, win 1) the texts of the NimbusNotify toast stack that start with `prefix`, oldest first
	-- (NotifyController: one ToastSlot per toast, LayoutOrder = -serial, newest on top)
	function H.toasts(prefix)
		local notify = H.pg():FindFirstChild("NimbusNotify")
		local stack = notify and H.find(notify, "ToastStack")
		local list = {}
		for _, slot in ipairs(stack and stack:GetChildren() or {}) do
			local label = slot.Name == "ToastSlot" and H.find(slot, "Text") or nil
			if label and string.sub(label.Text, 1, #prefix) == prefix then
				list[#list + 1] = { Order = slot.LayoutOrder, Text = label.Text }
			end
		end
		table.sort(list, function(a, b)
			return a.Order > b.Order
		end)
		local out = {}
		for i, e in ipairs(list) do
			out[i] = e.Text
		end
		return out
	end

	------------------------------------------------------------------------------------------------
	S.client_p5loading = guarded("client_p5loading", function()
		local pg = H.pg()
		local script = H.loadingScript()
		if not T.check(script ~= nil and script:IsA("LocalScript"), "p5loading: src/first/LoadingScreen.client.lua is mounted in ReplicatedFirst") then
			return
		end
		T.check(H.RemoveCalls >= 1, "p5loading: the boot called ReplicatedFirst:RemoveDefaultLoadingScreen()", tostring(H.RemoveCalls))
		T.check(pg:FindFirstChild("NimbusLoading") == nil, "p5loading: the boot's loading screen is gone (Done, faded, destroyed)")

		-- a fresh run: Theme missing at first, profile not loaded
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local theme = shared:FindFirstChild("Theme")
		LocalPlayer:SetAttribute(ATTR, nil)
		theme.Parent = nil
		local calls0 = H.RemoveCalls
		Mock.RunScript(script)
		H.advance(0.6)
		local gui = pg:FindFirstChild("NimbusLoading")
		if not T.check(gui ~= nil, "p5loading: ScreenGui NimbusLoading is built") then
			theme.Parent = shared
			LocalPlayer:SetAttribute(ATTR, true)
			return
		end
		T.check(H.RemoveCalls == calls0 + 1, "p5loading: RemoveDefaultLoadingScreen is called first thing")
		T.check(gui.DisplayOrder == 100 and gui.IgnoreGuiInset == true and gui.ResetOnSpawn == false,
			"p5loading: DisplayOrder 100, IgnoreGuiInset, ResetOnSpawn false")
		T.eq(#H.texts(gui), 0, "p5loading: no text before Shared.Theme exists (fonts only through Theme roles)")
		theme.Parent = shared
		H.advance(0.6)
		T.check(#H.texts(gui) >= 4, "p5loading: the logo, tag line, caption and tip appear once Theme arrives", tostring(#H.texts(gui)))
		local caption = H.find(gui, "Caption")
		local skip = H.find(gui, "Skip")
		local tip = H.find(gui, "Tip")
		T.check(caption ~= nil and caption.Text:find("Loading the sky", 1, true) ~= nil, "p5loading: the caption reads 'Loading the sky... n%'", caption and caption.Text or "missing")
		T.check(skip ~= nil and skip.Visible == false, "p5loading: no SKIP at first")

		-- the bar: forward only, 85% while the profile is not loaded (the clock is ~1.2 s into the run here)
		local backwards, last = false, -1
		local tip0 = tip and tip.Text or ""
		for _ = 1, 16 do -- to ~5.2 s
			H.advance(0.25)
			local p = gui:GetAttribute("Progress") or 0
			if p < last - 1e-9 then
				backwards = true
			end
			last = p
		end
		T.check(not backwards, "p5loading: the bar never goes backwards")
		T.near(last, 0.85, 0.011, "p5loading: 85% while the profile is not loaded (the other four stages done)")
		T.check(gui:GetAttribute("Done") ~= true, "p5loading: not Done without the profile")
		T.check(skip and skip.Visible == false, "p5loading: still no SKIP at ~5 s")
		H.advance(1.2)
		T.check(skip and skip.Visible == true, "p5loading: SKIP shows after Config.Loading.SkipAfter (6 s)")
		T.check(tip and tip.Text ~= "" and tip.Text ~= tip0, "p5loading: the tip changes every 5 s", tip0)
		-- (kit B U3) the neon bar became the board's 12 blocks: the gold count only grows
		local fill = H.find(gui, "BlockRow")
		local w1 = fill and fill:GetAttribute("Filled") or 0
		-- the profile arrives -> 100% -> Done -> (menu disabled) faded and destroyed 2 s later
		LocalPlayer:SetAttribute(ATTR, true)
		H.advance(0.5)
		T.eq(gui:GetAttribute("Done"), true, "p5loading: Done = true at 100% (ProfileLoaded)")
		T.near(gui:GetAttribute("Progress") or 0, 1, 1e-6, "p5loading: the bar reaches 100%")
		T.check(fill and (fill:GetAttribute("Filled") or 0) >= w1, "p5loading: the gold blocks only grow", tostring(w1))
		T.check(caption and caption.Text:find("100%", 1, true) ~= nil, "p5loading: the caption says 100%", caption and caption.Text or "")
		T.check(gui.Parent ~= nil, "p5loading: still there right after Done")
		H.advance(2.8)
		T.check(gui.Parent == nil, "p5loading: with the menu disabled the screen fades and is destroyed ~2.4 s after Done")

		-- MaxSeconds without a profile
		LocalPlayer:SetAttribute(ATTR, nil)
		Mock.RunScript(script)
		H.advance(0.5)
		local g2 = pg:FindFirstChild("NimbusLoading")
		H.advance((tonumber(Config.Loading and Config.Loading.MaxSeconds) or 25) - 1.5)
		T.check(g2 and g2:GetAttribute("Done") ~= true, "p5loading: not Done before MaxSeconds")
		H.advance(1.5)
		T.check(g2 and g2:GetAttribute("Done") == true, "p5loading: Done at Config.Loading.MaxSeconds (25 s) even without the profile")
		H.advance(3)
		T.check(g2 == nil or g2.Parent == nil, "p5loading: ...and gone after the fade")

		-- SKIP
		Mock.RunScript(script)
		H.advance(6.6)
		local g3 = pg:FindFirstChild("NimbusLoading")
		local skip3 = g3 and H.find(g3, "Skip")
		if T.check(skip3 ~= nil and skip3.Visible, "p5loading: SKIP visible on the third run") then
			Mock.Click(skip3)
			H.advance(0.3)
			T.eq(g3:GetAttribute("Done"), true, "p5loading: SKIP finishes the loading screen")
		end
		LocalPlayer:SetAttribute(ATTR, true)
		H.advance(3)
		T.check(pg:FindFirstChild("NimbusLoading") == nil, "p5loading: no loading screen left behind")

		-- (quick wins, win 7) the tag line is Config.Tagline, and the first tip is random: math.random stubbed to k
		-- shows tips[k] first, for two different k with the same UserId (UserId % #tips showed one tip forever)
		local notes = sharedModule("UpdateNotes")
		local tips = notes and type(notes.Tips) == "table" and notes.Tips or {}
		if T.check(#tips >= 5, "p5loading: (setup) UpdateNotes.Tips has at least 5 tips", tostring(#tips)) then
			local realRandom = math.random
			for round, k in ipairs({ 2, 5 }) do
				local okRun, runErr = pcall(function()
					math.random = function(a, b)
						if a ~= nil and b ~= nil and k >= a and k <= b then
							return k
						end
						if a == nil then
							return realRandom()
						elseif b == nil then
							return realRandom(a)
						end
						return realRandom(a, b)
					end
					Mock.RunScript(script)
					H.advance(0.4)
				end)
				math.random = realRandom -- restored also when the run failed
				T.check(okRun, "p5loading: (setup) the loading script ran with math.random stubbed to " .. k, tostring(runErr))
				local g4 = pg:FindFirstChild("NimbusLoading")
				local tip4 = g4 and H.find(g4, "Tip")
				T.eq(tip4 and tip4.Text, tips[k], "p5loading: with math.random -> " .. k .. " the first tip shown is tips[" .. k .. "] (same UserId "
					.. tostring(LocalPlayer.UserId) .. ")")
				if round == 1 then
					local tagline = g4 and H.find(g4, "Tagline")
					T.eq(tagline and tagline.Text, "Climb the storm. Together.", "p5loading: the tag line reads 'Climb the storm. Together.'")
					T.eq(tagline and tagline.Text, Config and Config.Tagline, "p5loading: the tag line is Config.Tagline (not the feature list)")
				end
				H.advance(3) -- the profile is loaded: Done at 100%, faded and destroyed 2 s later (menu disabled)
				T.check(g4 == nil or g4.Parent == nil, "p5loading: the tip run " .. round .. " leaves no loading screen behind")
			end
			math.random = realRandom
		end
		KC.flushErrors("client_p5loading")
	end)

	------------------------------------------------------------------------------------------------
	S.client_p5menu = guarded("client_p5menu", function()
		local pg = H.pg()
		local UiGate = H.client("UiGate")
		local MMC = H.client("Controllers/MainMenuController")
		local CS = H.client("ClientSettings")
		if not T.check(type(MMC.Open) == "function" and type(MMC.Play) == "function" and type(UiGate.MarkPlayed) == "function",
			"p5menu: MainMenuController.Open / Play and UiGate load") then
			return
		end
		T.eq(UiGate.HasPlayed(), true, "p5menu: with the menu disabled the boot marks PLAY at once")
		local same = true
		for i, name in ipairs({ "NimbusLoading", "NimbusMainMenu", "NimbusNotify" }) do
			same = same and UiGate.ALLOW[i] == name
		end
		T.check(same and #UiGate.ALLOW == 3, "p5menu: UiGate.ALLOW = { NimbusLoading, NimbusMainMenu, NimbusNotify }")

		-- fake guis the gate must catch by name (whatever their controllers do), enabled
		local fakes = {}
		for _, name in ipairs({ "NimbusDash", "NimbusRun", "NimbusIndex", "NimbusNpcDialog", "NimbusTutorialPointer", "NimbusTutorial" }) do
			local g = pg:FindFirstChild(name)
			if not g then
				g = Instance.new("ScreenGui")
				g.Name = name
				g.Parent = pg
				fakes[#fakes + 1] = g
			end
			g.Enabled = true
		end
		local wasOn = {}
		for _, g in ipairs(pg:GetChildren()) do
			if g:IsA("ScreenGui") then
				wasOn[g] = g.Enabled
			end
		end
		-- a loading screen for the menu to take away
		local loading = Instance.new("ScreenGui")
		loading.Name = "NimbusLoading"
		loading:SetAttribute("Done", false)
		local plate = Instance.new("Frame")
		plate.Size = UDim2.fromScale(1, 1)
		plate.Parent = loading
		loading.Parent = pg

		-- no character yet: the server holds it until MenuPlay
		local oldChar = LocalPlayer.Character
		if oldChar then
			oldChar.Parent = nil
			LocalPlayer.Character = nil
		end
		local played = 0
		local conn = UiGate.Played:Connect(function()
			played = played + 1
		end)
		-- (quick wins, win 1) world cards in the workspace: two shown, one its owner had switched off, one other card
		local cardHost = Instance.new("Part")
		cardHost.Name = "P5MenuCardHost"
		cardHost.Anchored = true
		cardHost.Parent = workspace
		local function worldCard(name, on)
			local b = Instance.new("BillboardGui")
			b.Name = name
			b.Enabled = on
			b.Parent = cardHost
			return b
		end
		local cardGate = worldCard("GateTag", true)
		local cardPortal = worldCard("PortalBillboard", true)
		local cardGateOff = worldCard("GateTag", false)
		local cardName = worldCard("TitleTag", true) -- a player's title: not a world card
		-- (review round 1) one card of every name in Config.MainMenu.HideCards (the obby join board, the Sky Trove, ...)
		local hideNames = type(Config.MainMenu.HideCards) == "table" and Config.MainMenu.HideCards or {}
		local cardEach = {}
		for _, name in ipairs(hideNames) do
			cardEach[#cardEach + 1] = worldCard(name, true)
		end
		local cardAway = worldCard("PortalBillboard", true) -- taken out of the workspace during the menu, back after
		local cardGone = worldCard("GateTag", true) -- destroyed during the menu (PLAY must not trip over it)
		local cardLate = nil
		local NC = H.client("Controllers/NotifyController")
		local log0 = #Mock.RemoteLog
		Config.MainMenu.Enabled = true
		UiGate._ResetForTests()
		MMC._M.SentPlay = false
		MMC.Open()
		H.advance(0.2)
		T.check(cardGate.Enabled == false and cardPortal.Enabled == false, "p5menu: the world cards (GateTag / PortalBillboard) are hidden on the title screen",
			tostring(cardGate.Enabled) .. " / " .. tostring(cardPortal.Enabled))
		T.eq(cardGateOff.Enabled, false, "p5menu: a world card that was already off stays off on the title screen")
		T.eq(cardName.Enabled, true, "p5menu: other BillboardGuis (a player's TitleTag) are untouched by the title screen")
		local wantNames = { "GateTag", "PortalBillboard", "JoinBillboard", "TroveBillboard", "NameTag", "Nameplate", "RaidGateTag", "PortalName" }
		T.eq(table.concat(hideNames, ","), table.concat(wantNames, ","),
			"p5menu: Config.MainMenu.HideCards names the lobby's world cards (gate / portal cards, join board, Sky Trove, garden names, NPC / home nameplates, raid gate, home portals)")
		local stillOn = {}
		for _, b in ipairs(cardEach) do
			if b.Enabled then
				stillOn[#stillOn + 1] = b.Name
			end
		end
		T.check(#cardEach == #hideNames and #stillOn == 0, "p5menu: a card of every HideCards name is hidden on the title screen", table.concat(stillOn, ", "))
		cardLate = worldCard("GateTag", true)
		H.advance(0.1)
		T.eq(cardLate.Enabled, false, "p5menu: a GateTag that appears while the menu is up (a gate streaming in) is hidden too")
		cardGate.Enabled = true -- its owner switches it on during the menu
		H.advance(0.1)
		T.eq(cardGate.Enabled, false, "p5menu: a world card its owner switches on during the menu stays hidden until PLAY")
		T.eq(cardAway.Enabled, false, "p5menu: (setup) the card that will leave the workspace is hidden first")
		cardAway.Parent = nil
		cardGone:Destroy()
		H.advance(0.1)
		local later = Instance.new("ScreenGui")
		later.Name = "NimbusLater"
		later.Parent = pg
		H.advance(0.2)
		local wrong = {}
		for _, g in ipairs(pg:GetChildren()) do
			if g:IsA("ScreenGui") and g.Enabled and not UiGate.IsAllowed(g.Name) then
				wrong[#wrong + 1] = g.Name
			end
		end
		table.sort(wrong)
		T.check(#wrong == 0, "p5menu: before PLAY every ScreenGui outside UiGate.ALLOW is off", table.concat(wrong, ", "))
		for _, name in ipairs({ "NimbusDash", "NimbusRun", "NimbusIndex", "NimbusNpcDialog", "NimbusTutorialPointer", "NimbusTutorial", "NimbusLater" }) do
			local g = pg:FindFirstChild(name)
			T.check(g ~= nil and g.Enabled == false, "p5menu: " .. name .. " is off before PLAY")
		end
		local tut = pg:FindFirstChild("NimbusTutorial")
		if tut then
			tut.Enabled = true -- its owner tries to show the tutorial panel
			H.advance(0.1)
			T.eq(tut.Enabled, false, "p5menu: the tutorial gui stays off before PLAY even when its owner switches it on")
		end
		local menuGui = pg:FindFirstChild("NimbusMainMenu")
		T.check(menuGui ~= nil and menuGui.Enabled and H.find(menuGui, "PlayButton") ~= nil, "p5menu: the main menu (NimbusMainMenu) shows a PLAY button")
		local camera = workspace.CurrentCamera
		T.eq(camera.CameraType, Enum.CameraType.Scriptable, "p5menu: the camera is Scriptable (the orbit) before PLAY")
		local cf1 = camera.CFrame.Position
		H.advance(2)
		local cf2 = camera.CFrame.Position
		T.check((cf1 - cf2).Magnitude > 1, "p5menu: the camera orbits")
		local centre = MMC._M.Orbit.Centre
		if centre then
			local flat = Vector3.new(cf2.X - centre.X, 0, cf2.Z - centre.Z).Magnitude
			T.near(flat, Config.MainMenu.OrbitRadius, 0.5, "p5menu: orbit radius = Config.MainMenu.OrbitRadius")
			T.near(cf2.Y - centre.Y, Config.MainMenu.OrbitHeight, 0.5, "p5menu: orbit height = Config.MainMenu.OrbitHeight")
		end
		-- the loading hand-off
		loading:SetAttribute("Done", true)
		H.advance(0.6)
		T.check(loading.Parent == nil, "p5menu: the menu fades the loading screen (0.4 s) and destroys it once Done")
		-- the UPDATES badge
		local badge = H.find(menuGui, "NewBadge")
		local notes = sharedModule("UpdateNotes")
		local wantBadge = (notes and notes.Latest or 0) > (CS.Get("SeenNotes") or 0)
		T.check(badge ~= nil and badge.Visible == wantBadge, "p5menu: the NEW badge on UPDATES follows Latest > SeenNotes", tostring(wantBadge))
		-- (quick wins, win 7) the tag line is the game's tag line, the credits are the owner's two lines
		local tagline = H.find(menuGui, "Tagline")
		T.eq(tagline and tagline.Text, "Climb the storm. Together.", "p5menu: the menu's tag line reads 'Climb the storm. Together.'")
		T.eq(tagline and tagline.Text, Config.Tagline, "p5menu: the menu's tag line is Config.Tagline (not the feature list)")
		MMC.OpenCredits()
		H.advance(0.3)
		local credits = MMC.Window()
		if T.check(credits ~= nil and credits.Parent ~= nil, "p5menu: CREDITS opens its window") then
			-- (credits look B) the owner's texts, exactly
			local want = { CreatedBy = "CREATED BY", Signature = "St.Gavin", Caption = "the boss", Thanks = "Thanks for playing Nimbus Climb!" }
			for name, text in pairs(want) do
				local l = H.find(credits, name)
				T.eq(l and l.Text, text, "p5menu: the Credits window's " .. name .. " reads exactly '" .. text .. "'")
			end
			T.check(H.find(credits, "Credit1") == nil, "p5menu: the old typed 'A SaintsField game' line is gone (the wordmark picture replaces it)")
			local claude = {}
			for _, d in ipairs(H.texts(credits)) do
				if string.find(string.lower(d.Text), "claude", 1, true) then
					claude[#claude + 1] = d.Name
				end
			end
			T.check(#claude == 0, "p5menu: no text in the Credits window mentions Claude", table.concat(claude, ", "))
		end
		MMC.CloseWindows()
		H.advance(0.2)
		-- Shift / Q do nothing before PLAY
		local MC = H.client("Controllers/MovementController")
		local _ = MC
		local stamina0 = LocalPlayer:GetAttribute("Stamina")
		Mock.KeysDown.LeftShift = true
		pcall(Mock.TriggerAction, "NimbusRun", "Begin", Mock.NewInput("LeftShift", "Keyboard", "Begin"))
		pcall(Mock.TriggerAction, "NimbusDash", "Begin", Mock.NewInput("Q", "Keyboard", "Begin"))
		H.advance(0.8)
		Mock.KeysDown.LeftShift = false
		pcall(Mock.TriggerAction, "NimbusRun", "End", Mock.NewInput("LeftShift", "Keyboard", "End"))
		T.eq(#H.calls("Dash", log0), 0, "p5menu: Q (dash) does nothing before PLAY")
		local stamina1 = LocalPlayer:GetAttribute("Stamina")
		T.check(stamina0 == nil or stamina1 == nil or stamina1 >= stamina0 - 0.01, "p5menu: Shift (run) drains no stamina before PLAY")
		T.check(LocalPlayer.Character == nil, "p5menu: no character before PLAY")
		T.eq(#H.calls("MenuPlay", log0), 0, "p5menu: no MenuPlay before PLAY")
		T.eq(played, 0, "p5menu: UiGate.Played has not fired before PLAY")

		-- (quick wins, win 1) gameplay toasts wait for PLAY (at most 4, order kept); a "bad" toast shows at once
		local canHold = T.check(type(NC.SetHeld) == "function" and type(NC.IsHeld) == "function", "p5menu: NotifyController.SetHeld / IsHeld exist")
		if canHold then
			T.eq(NC.IsHeld(), true, "p5menu: toasts are held while the main menu is up")
		end
		NC.Toast("p5menu held 1", "info", 8)
		H.advance(0.1)
		T.eq(#H.toasts("p5menu held"), 0, "p5menu: an 'info' toast adds no toast to the NimbusNotify stack while the menu is up")
		NC.Toast("p5menu bad", "bad", 8)
		H.advance(0.1)
		T.eq(#H.toasts("p5menu bad"), 1, "p5menu: a 'bad' toast (an error) shows at once on the title screen")
		for i = 2, 6 do
			NC.Toast("p5menu held " .. i, "info", 8)
		end
		H.advance(0.1)
		T.eq(#H.toasts("p5menu held"), 0, "p5menu: six held toasts, none shown before PLAY")

		-- PLAY (Enter + a click: one MenuPlay)
		pcall(Mock.TriggerAction, "NimbusMenuPlay", "Begin", Mock.NewInput("Return", "Keyboard", "Begin"))
		Mock.Click(H.find(menuGui, "PlayButton"))
		H.advance(0.3)
		T.eq(#H.calls("MenuPlay", log0), 1, "p5menu: PLAY fires MenuPlay exactly once (Enter + click)")
		local args = H.calls("MenuPlay", log0)[1]
		T.check(args ~= nil and (args.args == nil or (args.args.n or #args.args) == 0), "p5menu: MenuPlay carries no arguments")
		T.eq(UiGate.HasPlayed(), false, "p5menu: not played until the character arrives (or 5 s)")
		-- the server spawns the character
		if oldChar then
			oldChar.Parent = workspace
			LocalPlayer.Character = oldChar
		else
			Mock.LoadCharacter(LocalPlayer)
		end
		H.advance(0.8)
		T.eq(UiGate.HasPlayed(), true, "p5menu: PLAY marks UiGate played after the character and the 0.35 s fade")
		T.eq(played, 1, "p5menu: UiGate.Played fires once")
		T.eq(camera.CameraType, Enum.CameraType.Custom, "p5menu: the camera is Custom again after PLAY")
		T.check(H.find(menuGui, "Menu") == nil, "p5menu: the menu screen is gone after PLAY")
		local back = {}
		for g, on in pairs(wasOn) do
			if g.Parent and g.Enabled ~= on then
				back[#back + 1] = g.Name
			end
		end
		table.sort(back)
		T.check(#back == 0, "p5menu: every gated gui is back as it was after PLAY", table.concat(back, ", "))
		T.check(tut == nil or tut.Enabled == true, "p5menu: the tutorial gui shows after PLAY (its owner switched it on meanwhile)")
		T.eq(later.Enabled, true, "p5menu: a gui created during the menu comes on after PLAY")
		-- (quick wins, win 1) the world cards are back as their owners left them
		T.check(cardGate.Enabled == true and cardPortal.Enabled == true, "p5menu: after PLAY the world cards (GateTag / PortalBillboard) show again",
			tostring(cardGate.Enabled) .. " / " .. tostring(cardPortal.Enabled))
		T.eq(cardLate.Enabled, true, "p5menu: the GateTag that appeared during the menu shows after PLAY")
		T.eq(cardGateOff.Enabled, false, "p5menu: the world card that was off before the menu is still off after PLAY")
		T.eq(cardName.Enabled, true, "p5menu: the player's TitleTag is still untouched after PLAY")
		local stillOff = {}
		for _, b in ipairs(cardEach) do
			if not b.Enabled then
				stillOff[#stillOff + 1] = b.Name
			end
		end
		T.check(#stillOff == 0, "p5menu: ...and every HideCards card shows again after PLAY", table.concat(stillOff, ", "))
		cardAway.Parent = cardHost
		H.advance(0.1)
		T.eq(cardAway.Enabled, true, "p5menu: a world card that left the workspace during the menu gets its wish back too (not left off for good)")
		-- the held toasts: (review round 1) ALL six, first seen in the order sent, one by one as the column has room (none
		-- cut: the first is never pushed out by the newest); nothing held any more
		local seenOrder, seenAt, firstHeld = {}, {}, nil
		for step = 1, 100 do -- 25 s on the mock clock
			for _, text in ipairs(H.toasts("p5menu held")) do
				if not seenAt[text] then
					seenAt[text] = step
					seenOrder[#seenOrder + 1] = text
				end
			end
			if step == 1 then
				firstHeld = H.toasts("p5menu held")
			end
			H.advance(0.25)
		end
		T.eq(table.concat(seenOrder, " | "), "p5menu held 1 | p5menu held 2 | p5menu held 3 | p5menu held 4 | p5menu held 5 | p5menu held 6",
			"p5menu: after PLAY all six held toasts show, first seen in the order sent (none dropped)")
		T.check(#firstHeld >= 1 and #firstHeld <= 3 and firstHeld[1] == "p5menu held 1",
			"p5menu: ...they come one by one from the oldest (at most 3 next to the live 'bad' toast just after PLAY)", table.concat(firstHeld, " | "))
		if canHold then
			T.eq(NC.IsHeld(), false, "p5menu: nothing is held after PLAY")
			NC.Toast("p5menu after play", "info", 8)
			H.advance(0.1)
			T.eq(#H.toasts("p5menu after play"), 1, "p5menu: after PLAY a new 'info' toast shows at once")
			-- owner-keyed: one owner letting go does not release another's hold
			NC.SetHeld("SmokeA", true)
			NC.SetHeld("SmokeB", true)
			NC.SetHeld("SmokeA", false)
			T.eq(NC.IsHeld(), true, "p5menu: SetHeld is owner-keyed (A on, B on, A off: still held)")
			NC.SetHeld("SmokeB", false)
			T.eq(NC.IsHeld(), false, "p5menu: ...and free once the last owner lets go")
		end

		-- /menu reopens it client-side (no second MenuPlay), PLAY closes it again
		local Dev = H.client("Controllers/DevController")
		local devFlag = pg:GetAttribute("NC_Dev")
		pg:SetAttribute("NC_Dev", true)
		H.advance(0.2)
		T.check(type(Dev.OnChat) == "function" and Dev.OnChat("/menu") == true, "p5menu: the owner's /menu opens the main menu")
		H.advance(0.3)
		T.eq(MMC.IsOpen(), true, "p5menu: the menu is open again")
		T.eq(pg:FindFirstChild("NimbusHud") and pg.NimbusHud.Enabled, false, "p5menu: /menu hides the HUD again")
		T.check(cardGate.Enabled == false and cardLate.Enabled == false, "p5menu: /menu hides the world cards again")
		MMC.Play()
		H.advance(1.0) -- (sign build) the release waits for the 0.8 s camera move to land
		T.eq(#H.calls("MenuPlay", log0), 1, "p5menu: PLAY after /menu sends no second MenuPlay")
		T.eq(MMC.IsOpen(), false, "p5menu: ...and closes the menu")
		T.check(cardGate.Enabled == true and cardLate.Enabled == true and cardGateOff.Enabled == false, "p5menu: ...and the world cards are back as they were")
		T.eq(played, 1, "p5menu: Played does not fire twice")

		-- (review round 1) the release after PLAY always runs to the end: with the orbit's stop and the gate's open
		-- both throwing, the toasts are let go, the world cards come back and the menu is closed
		T.check(Dev.OnChat("/menu") == true, "p5menu: (setup) /menu opens the menu for the failing-release case")
		H.advance(0.3)
		local MM = MMC._M
		local realOrbit, realGateAdd = MM.Orbit.Conn, MM.Gate.AddConn
		local function failing()
			return {
				Disconnect = function()
					error("smoke: a failing Disconnect", 0)
				end,
			}
		end
		local out0 = #Mock.Output
		T.check(realOrbit ~= nil and realGateAdd ~= nil and NC.IsHeld() == true and cardGate.Enabled == false,
			"p5menu: (setup) the reopened menu orbits, gates the guis, holds the toasts and hides the cards")
		MM.Orbit.Conn, MM.Gate.AddConn = failing(), failing()
		MMC.Play()
		H.advance(1.0) -- (sign build) the release waits for the 0.8 s camera move
		T.eq(NC.IsHeld(), false, "p5menu: Orbit.stop and Gate.open throwing during PLAY still let the toasts go (IsHeld false)")
		T.check(cardGate.Enabled == true and cardLate.Enabled == true, "p5menu: ...the world cards still come back")
		T.check(MMC.IsOpen() == false and MM.Playing == false and UiGate.HasPlayed() == true, "p5menu: ...and the menu is closed (Open / Playing false, played)")
		local warned = 0
		for i = #Mock.Output, out0 + 1, -1 do -- the two expected warnings are this case's own: taken out of the log
			local o = Mock.Output[i]
			if o.kind == "warn" and string.find(o.text, "smoke: a failing Disconnect", 1, true) then
				warned = warned + 1
				table.remove(Mock.Output, i)
			end
		end
		T.eq(warned, 2, "p5menu: ...each failing step is reported once (warn: orbit, gate)")
		-- put the real connections back where the test broke them
		if realOrbit then
			realOrbit:Disconnect()
		end
		if realGateAdd then
			realGateAdd:Disconnect()
		end
		MM.Orbit.Conn, MM.Gate.AddConn = nil, nil
		for g, c in pairs(MM.Gate.Conns) do
			c:Disconnect()
			if g.Parent and MM.Gate.Wanted[g] ~= nil then
				g.Enabled = MM.Gate.Wanted[g]
			end
			MM.Gate.Conns[g] = nil
			MM.Gate.Wanted[g] = nil
		end
		pg:SetAttribute("NC_Dev", devFlag)
		T.eq(Dev.OnChat("/menu"), devFlag == true, "p5menu: /menu does nothing without NC_Dev")
		if MMC.IsOpen() then
			MMC.Play()
			H.advance(0.8)
		end

		conn:Disconnect()
		Config.MainMenu.Enabled = false
		for _, g in ipairs(fakes) do
			g:Destroy()
		end
		later:Destroy()
		cardHost:Destroy()
		KC.flushErrors("client_p5menu")
	end)

	------------------------------------------------------------------------------------------------
	S.client_p5settings = guarded("client_p5settings", function()
		local pg = H.pg()
		local MMC = H.client("Controllers/MainMenuController")
		local CS = H.client("ClientSettings")
		local GQ = H.client("GraphicsQuality")
		local LS = H.client("LightingStack")
		if not T.check(type(MMC.OpenSettings) == "function" and type(CS.Set) == "function" and type(GQ.Apply) == "function",
			"p5settings: MainMenuController.OpenSettings, ClientSettings and GraphicsQuality load") then
			return
		end
		-- pure rules
		T.eq(CS.Clean("Music", 7.6), 8, "p5settings: Clean rounds Music to a whole number")
		T.eq(CS.Clean("Sfx", 99), 10, "p5settings: Clean clamps Sfx to 10")
		T.eq(CS.Clean("Music", 0 / 0), nil, "p5settings: NaN refused")
		T.eq(CS.Clean("Gfx", "Ultra"), nil, "p5settings: unknown Gfx refused")
		T.eq(CS.Clean("Shake", "yes"), nil, "p5settings: Shake must be a boolean")
		T.eq(GQ.Resolve("Auto", 2), "Low", "p5settings: Auto + Roblox graphics level 1..3 = Low")
		T.eq(GQ.Resolve("Auto", 0), "High", "p5settings: Auto + Automatic = High")
		T.eq(GQ.Resolve("Low", 10), "Low", "p5settings: Low stays Low")

		MMC.OpenSettings()
		H.advance(0.3)
		local holder = MMC.Window()
		if not T.check(holder ~= nil and holder.Parent ~= nil, "p5settings: the settings window opens (MainMenuController.OpenSettings)") then
			return
		end
		T.check(holder:GetAttribute("DockMode") ~= nil, "p5settings: the window is docked by NeonKit.Dock (window rule)")
		local music = H.find(holder, "Row_Music")
		local plus, minus = music and H.find(music, "Plus"), music and H.find(music, "Minus")
		if not T.check(plus ~= nil and minus ~= nil, "p5settings: Music has - / + buttons") then
			return
		end
		local start = CS.Get("Music")
		local log0 = #Mock.RemoteLog
		for _ = 1, 3 do
			Mock.Click(plus)
			H.advance(0.1)
		end
		T.eq(CS.Get("Music"), math.min(10, start + 3), "p5settings: the slider applies locally at once")
		T.eq(#H.calls("SettingsSet", log0), 0, "p5settings: nothing sent inside the 0.4 s debounce")
		H.advance(0.5)
		local sent = H.calls("SettingsSet", log0)
		T.eq(#sent, 1, "p5settings: ONE SettingsSet after the debounce")
		local a = sent[1] and sent[1].args or {}
		T.check(a[1] == "Music" and a[2] == math.min(10, start + 3) and a[2] == math.floor(a[2]), "p5settings: SettingsSet('Music', whole number)",
			tostring(a[1]) .. " " .. tostring(a[2]))
		local log1 = #Mock.RemoteLog
		for _ = 1, 14 do
			Mock.Click(minus)
		end
		H.advance(0.6)
		sent = H.calls("SettingsSet", log1)
		T.check(#sent == 1 and sent[1].args[2] == 0, "p5settings: pressing - past 0 clamps to 0, one send", #sent .. " sends")
		local value = H.find(music, "Value")
		T.check(value and value.Text == "OFF", "p5settings: Music 0 reads OFF", value and value.Text or "")

		-- Graphics Low / High
		local decor = Instance.new("Model")
		decor.Name = "P5MenuDecor"
		local part = Instance.new("Part")
		part.Parent = decor
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = true
		emitter.Parent = part
		decor.Parent = workspace
		CollectionService:AddTag(decor, "NC_Detail")
		local low = H.find(holder, "Chip_LOW")
		if T.check(low ~= nil, "p5settings: Graphics has a LOW chip") then
			Mock.Click(low)
			H.advance(0.3)
		end
		T.eq(CS.Get("Gfx"), "Low", "p5settings: Gfx = Low")
		T.eq(GQ.Effective(), "Low", "p5settings: GraphicsQuality goes Low")
		T.check(not decor:IsDescendantOf(workspace), "p5settings: Low hides NC_Detail decor (out of the workspace)")
		T.eq(emitter.Enabled, false, "p5settings: Low turns the decor's particle emitters off")
		T.eq(LS.Top(), "GfxLow", "p5settings: Low pushes the GfxLow lighting preset")
		local late = Instance.new("Model")
		late.Name = "P5MenuLateDecor"
		late.Parent = workspace
		CollectionService:AddTag(late, "NC_Detail")
		H.advance(0.2)
		T.check(not late:IsDescendantOf(workspace), "p5settings: decor that appears while Low is hidden too")
		local high = H.find(holder, "Chip_HIGH")
		if high then
			Mock.Click(high)
			H.advance(0.3)
		end
		T.eq(GQ.Effective(), "High", "p5settings: High restores")
		T.check(decor.Parent == workspace and late.Parent == workspace, "p5settings: High puts the decor back where it was")
		T.eq(emitter.Enabled, true, "p5settings: High turns the emitters back on")
		T.check(LS.Top() ~= "GfxLow", "p5settings: High pops GfxLow")
		local auto = H.find(holder, "Chip_AUTO")
		if auto then
			Mock.Click(auto)
			H.advance(0.6)
		end
		decor:Destroy()
		late:Destroy()

		-- Shake (its own row: Mouse lock has ON / OFF chips too)
		local shakeRow = H.find(holder, "Row_Shake")
		local off = H.find(shakeRow, "Chip_OFF")
		if T.check(off ~= nil, "p5settings: Camera shake has an OFF chip") then
			Mock.Click(off)
			H.advance(0.6)
		end
		T.eq(CS.Get("Shake"), false, "p5settings: Shake OFF (BattleController's shake amplitude x 0)")
		local on = H.find(shakeRow, "Chip_ON")
		if on then
			Mock.Click(on)
			H.advance(0.6)
		end
		T.eq(CS.Get("Shake"), true, "p5settings: Shake ON again")

		-- Mouse lock (dungeon-fixes 6; bug batch 2 #21: default ON, the row reads "Mouse lock (recommended)"): a boolean
		-- like Shake, ONE SettingsSet per change
		T.eq(CS.Clean("MouseLock", 1), nil, "p5settings: MouseLock must be a boolean")
		T.eq(CS.Get("MouseLock"), true, "p5settings: MouseLock starts ON (bug batch 2 #21: the default)")
		T.eq(CS.DEFAULTS.MouseLock, true, "p5settings: ClientSettings.DEFAULTS.MouseLock is true (matches State.lua and DataService)")
		local mouseRow = H.find(holder, "Row_MouseLock")
		if T.check(mouseRow ~= nil, "p5settings: a Mouse lock row on a keyboard + mouse device") then
			local title = mouseRow:FindFirstChild("Title")
			T.check(title and title.Text:find("Mouse lock (recommended)", 1, true) ~= nil, "p5settings: the row reads 'Mouse lock (recommended)'", title and title.Text or "")
			local mOn, mOff = H.find(mouseRow, "Chip_ON"), H.find(mouseRow, "Chip_OFF")
			T.check(mOn and mOn:GetAttribute("Selected") == true, "p5settings: Mouse lock starts ON (selected chip)")
			local logM = #Mock.RemoteLog
			if mOff then
				Mock.Click(mOff)
				H.advance(0.6)
			end
			T.eq(CS.Get("MouseLock"), false, "p5settings: Mouse lock OFF (still possible, not recommended)")
			local sentM = H.calls("SettingsSet", logM)
			T.check(#sentM == 1 and sentM[1].args[1] == "MouseLock" and sentM[1].args[2] == false, "p5settings: ONE SettingsSet('MouseLock', false)", #sentM .. " sends")
			mOn = H.find(mouseRow, "Chip_ON")
			if mOn then
				Mock.Click(mOn)
				H.advance(0.6)
			end
			T.eq(CS.Get("MouseLock"), true, "p5settings: Mouse lock ON again")
		end

		-- SeenNotes on UPDATES
		local log2 = #Mock.RemoteLog
		MMC.OpenUpdates()
		H.advance(0.6)
		local notes = sharedModule("UpdateNotes")
		local seen = H.calls("SettingsSet", log2)
		local found = false
		for _, e in ipairs(seen) do
			if e.args[1] == "SeenNotes" and e.args[2] == notes.Latest then
				found = true
			end
		end
		T.check(found or (CS.Get("SeenNotes") == notes.Latest and #seen == 0), "p5settings: opening UPDATES sends SettingsSet('SeenNotes', Latest)")
		T.eq(CS.Get("SeenNotes"), notes.Latest, "p5settings: SeenNotes = UpdateNotes.Latest")
		MMC.CloseWindows()
		H.advance(0.2)
		T.check(MMC.Window() == nil, "p5settings: CloseWindows leaves nothing open")
		local _ = pg
		KC.flushErrors("client_p5settings")
	end)

	------------------------------------------------------------------------------------------------
	-- phone (390x844 touch): the menu column fits, PLAY is a big thumb target, the settings sheet keeps the top clear
	S.client_p5menu_mobile = guarded("client_p5menu_mobile", function()
		-- isolation (W2.5): the phone world's earlier scenarios may leave a landscape viewport (client_p4ui_mobile ends
		-- on 844x390) or, in an --only run, no booted client at all (no Remotes -> PLAY sends nothing). Set the portrait
		-- phone and boot what is missing, then restore the viewport.
		local vp0 = Mock.Viewport
		Mock.SetViewport(390, 844)
		local RS = game:GetService("ReplicatedStorage")
		if not RS:FindFirstChild("Remotes") then
			local folder = Instance.new("Folder")
			folder.Name = "Remotes"
			for _, n in ipairs(Config.Remotes) do
				local r = Instance.new("RemoteEvent")
				r.Name = n
				r.Parent = folder
			end
			folder.Parent = RS
		end
		if not (H.pg() and H.pg():FindFirstChild("NimbusMenu")) then
			Mock.RunScript(Mock.GetPath(ROOTS["client"] .. "/Main"))
			H.advance(3)
		end
		local pg = H.pg()
		local UiGate = H.client("UiGate")
		local MMC = H.client("Controllers/MainMenuController")
		local vp = Mock.Viewport
		local W, Hh = vp.X, vp.Y
		local log0 = #Mock.RemoteLog
		Config.MainMenu.Enabled = true
		UiGate._ResetForTests()
		MMC._M.SentPlay = false
		MMC.Open()
		H.advance(1.8) -- (kit B U4) after the entrance: the board's 0.45 s drop, its 1.2 s settle and the buttons' pops
		local menuGui = pg:FindFirstChild("NimbusMainMenu")
		local play = H.find(menuGui, "PlayButton")
		if T.check(play ~= nil, "p5menu phone: the PLAY button exists") then
			local p, sz = play.AbsolutePosition, play.AbsoluteSize
			T.check(sz.Y >= 56, "p5menu phone: PLAY is a big thumb target (>= 56 px tall)", tostring(sz.Y))
			T.check(p.X >= 0 and p.X + sz.X <= W and p.Y >= 0 and p.Y + sz.Y <= Hh, "p5menu phone: PLAY is fully on screen")
		end
		local small, offscreen = {}, {}
		for _, d in ipairs(menuGui:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and KC.isShown(d) then
				local scale = 1
				local cur = d
				while cur and cur ~= menuGui do
					local us = cur:FindFirstChildOfClass("UIScale")
					if us then
						scale = scale * us.Scale
					end
					cur = cur.Parent
				end
				if d.TextSize * scale < 14 - 1e-6 then
					small[#small + 1] = d.Name .. " " .. string.format("%.1f", d.TextSize * scale)
				end
				local p, sz = d.AbsolutePosition, d.AbsoluteSize
				if p.X < -1 or p.X + sz.X > W + 1 then
					offscreen[#offscreen + 1] = d.Name
				end
			end
		end
		T.check(#small == 0, "p5menu phone: no menu text under 14 px", table.concat(small, ", "))
		T.check(#offscreen == 0, "p5menu phone: no menu text runs off the screen", table.concat(offscreen, ", "))
		MMC.OpenSettings()
		H.advance(0.4)
		local holder = MMC.Window()
		if T.check(holder ~= nil, "p5menu phone: SETTINGS opens over the menu") then
			T.eq(holder:GetAttribute("DockMode"), "Sheet", "p5menu phone: the settings window is a bottom sheet")
			-- (held-calls C26, the owner's pick B "Settings alone takes the height") Settings is the named exception to the 56%
			-- sheet: as tall as its list, up to the screen under Roblox's top bar, its margin kept (12 x the 0.8 screen factor)
			T.check(holder.AbsolutePosition.Y >= 58 + 12 * 0.8 - 2, "p5menu phone: the settings sheet starts under Roblox's top bar and its margin",
				string.format("y %.0f", holder.AbsolutePosition.Y))
		end
		MMC.CloseWindows()
		Mock.Click(play)
		H.advance(1)
		T.eq(#H.calls("MenuPlay", log0), 1, "p5menu phone: a tap on PLAY sends MenuPlay once")
		T.eq(UiGate.HasPlayed(), true, "p5menu phone: played after the tap")
		Config.MainMenu.Enabled = false
		if vp0 and (vp0.X ~= 390 or vp0.Y ~= 844) then
			Mock.SetViewport(vp0.X, vp0.Y)
		end
		KC.flushErrors("client_p5menu_mobile")
	end)

	------------------------------------------------------------------------------------------------
	-- (credits look B "Signed by the Maker") the Credits window, one size at a time
	local CR = {
		WORDMARK = "rbxassetid://105015128819853",
		EMBLEM = "rbxassetid://114032351365198",
		CREATOR_ID = 93742920, -- St.Gavin's account (Config.CreatorUserId)
	}
	function CR.rgb(c)
		return c and string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) or "nil"
	end
	function CR.hex(h)
		return string.format("%d,%d,%d", tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16))
	end
	function CR.colour(obj, hex, what, field)
		local c = obj and obj[field or "BackgroundColor3"]
		T.eq(CR.rgb(c), CR.hex(hex), "p5credits: " .. what .. " is #" .. hex)
	end
	-- the product of every UIScale from obj up to its ScreenGui (on-screen px per design px)
	function CR.scale(obj)
		local s, cur = 1, obj
		while cur and not cur:IsA("ScreenGui") do
			local us = cur:FindFirstChildOfClass("UIScale")
			if us then
				s = s * us.Scale
			end
			cur = cur.Parent
		end
		return s
	end
	-- obj's on-screen box with its own and its ancestors' Rotation applied (each about its own centre), up to `stop`:
	-- x0, y0, x1, y1 (the mock lays boxes out unrotated, as Roblox does)
	function CR.box(obj, stop, grow)
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		local g = grow or 0
		local pts = { { p.X - g, p.Y - g }, { p.X + s.X + g, p.Y - g }, { p.X - g, p.Y + s.Y + g }, { p.X + s.X + g, p.Y + s.Y + g } }
		local cur = obj
		while cur and cur ~= stop and cur:IsA("GuiObject") do
			local r = tonumber(cur.Rotation) or 0
			if math.abs(r) > 1e-3 then
				local cp, cs = cur.AbsolutePosition, cur.AbsoluteSize
				local cx, cy = cp.X + cs.X / 2, cp.Y + cs.Y / 2
				local a = math.rad(r)
				for _, q in ipairs(pts) do
					local dx, dy = q[1] - cx, q[2] - cy
					q[1], q[2] = cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)
				end
			end
			cur = cur.Parent
		end
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, q in ipairs(pts) do
			x0, y0, x1, y1 = math.min(x0, q[1]), math.min(y0, q[2]), math.max(x1, q[1]), math.max(y1, q[2])
		end
		return x0, y0, x1, y1
	end
	function CR.overlap(a, b)
		return a[1] < b[3] - 0.5 and b[1] < a[3] - 0.5 and a[2] < b[4] - 0.5 and b[2] < a[4] - 0.5
	end
	function CR.near(a, b, tol)
		return type(a) == "number" and math.abs(a - b) <= (tol or 0.5)
	end

	-- every check of one open Credits window at the current viewport; `stacked` = the polaroid above the text (true),
	-- beside it (false) or either (nil: a short portrait phone may fall back to side by side; the window says which)
	function CR.check(tag, stacked)
		local Theme = sharedModule("Theme")
		local notes = sharedModule("UpdateNotes")
		local MMC = H.client("Controllers/MainMenuController")
		local vp = Mock.Viewport
		local W, Hh = vp.X, vp.Y
		local holder, name = MMC.Window()
		if not T.check(holder ~= nil and name == "Credits", "p5credits " .. tag .. ": OpenCredits opens the Credits window") then
			return nil
		end
		local function part(n)
			return H.find(holder, n)
		end
		local missing = {}
		for _, n in ipairs({ "Roof", "SlopeL", "SlopeR", "Fascia", "Head", "Plate", "Title", "Close", "Wood", "Body", "Line", "Polaroid", "Pin",
			"Photo", "Avatar", "Caption", "Column", "Plank", "Wordmark", "CreatedBy", "Signature", "Swash", "Thanks", "Sticker" }) do
			if part(n) == nil then
				missing[#missing + 1] = n
			end
		end
		if not T.check(#missing == 0, "p5credits " .. tag .. ": every part of the Signboard window exists", table.concat(missing, ", ")) then
			return nil
		end
		local body = part("Body")

		-- the frame: roof, header, wood, cream body (Frames + UIStroke, no 9-sliced picture)
		CR.colour(part("SlopeL"), "e9849b", tag .. " the roof")
		CR.colour(part("SlopeR"), "e9849b", tag .. " the roof (right slope)")
		CR.colour(part("Fascia"), "b9566d", tag .. " the roof's shade board")
		CR.colour(part("Plate"), "1d2b55", tag .. " the header")
		CR.colour(part("Head"), "5e3a1d", tag .. " the header's dark wood rim")
		CR.colour(part("Wood"), "8a5a32", tag .. " the wood frame")
		CR.colour(body, "f6ecd6", tag .. " the cream body")
		local line = part("Line"):FindFirstChildOfClass("UIStroke")
		CR.colour(line, "eadbb8", tag .. " the body's inner line", "Color")
		local sliced = {}
		for _, d in ipairs(holder:GetDescendants()) do
			if d:IsA("ImageLabel") and d.ScaleType == Enum.ScaleType.Slice then
				sliced[#sliced + 1] = d.Name
			end
		end
		T.check(#sliced == 0, "p5credits " .. tag .. ": no 9-sliced images in the frame", table.concat(sliced, ", "))
		local title = part("Title")
		T.eq(title.Text, "CREDITS", "p5credits " .. tag .. ": the header reads CREDITS")
		T.check(Theme.Fonts.Sign ~= nil and title.Font == Theme.Fonts.Sign, "p5credits " .. tag .. ": CREDITS uses the Theme Sign font")
		T.check(part("TitleDrop") ~= nil, "p5credits " .. tag .. ": CREDITS has its dark drop line")
		T.check(part("Close"):IsA("GuiButton") and H.find(part("Close"), "CloseMark") ~= nil, "p5credits " .. tag .. ": the drawn close X (NeonKit.CloseMark)")

		-- the polaroid
		local pol = part("Polaroid")
		CR.colour(pol, "ffffff", tag .. " the polaroid")
		T.check(CR.near(pol.Rotation, -5, 1), "p5credits " .. tag .. ": the polaroid leans about -5 deg", tostring(pol.Rotation))
		local avatar = part("Avatar")
		T.eq(avatar.Image, "rbxthumb://type=AvatarHeadShot&id=" .. CR.CREATOR_ID .. "&w=420&h=420",
			"p5credits " .. tag .. ": the photo is the creator's headshot (Config.CreatorUserId for a game not owned by a user)")
		local grad = part("Photo"):FindFirstChildOfClass("UIGradient")
		local kp = grad and grad.Color.Keypoints
		T.check(kp ~= nil and CR.rgb(kp[1].Value) == CR.hex("7fc4f2") and CR.rgb(kp[#kp].Value) == CR.hex("cfeafc"),
			"p5credits " .. tag .. ": the photo sits on the sky gradient #7fc4f2 -> #cfeafc")
		local caption = part("Caption")
		T.eq(caption.Text, notes.Credits.Caption, "p5credits " .. tag .. ": the caption is UpdateNotes.Credits.Caption")
		T.check(Theme.Fonts.Signature ~= nil and caption.Font == Theme.Fonts.Signature, "p5credits " .. tag .. ": the caption is in the signature font")
		CR.colour(part("Pin"), "d6455b", tag .. " the red pin")

		-- the plank + the wordmark picture
		CR.colour(part("Plank"), "1d2b55", tag .. " the navy plank")
		local wm = part("Wordmark")
		T.check(wm:IsA("ImageLabel") and wm.Image == CR.WORDMARK, "p5credits " .. tag .. ": the plank holds the SAINTSFIELD wordmark picture", wm.Image)
		local ar = wm:FindFirstChildOfClass("UIAspectRatioConstraint")
		T.check(wm.ScaleType == Enum.ScaleType.Fit or (ar and CR.near(ar.AspectRatio, 1024 / 230, 0.02)), "p5credits " .. tag .. ": the wordmark keeps its 1024:230 aspect")
		local ws = wm.AbsoluteSize
		T.check(ws.Y > 0 and CR.near(ws.X / ws.Y, 1024 / 230, 0.08), "p5credits " .. tag .. ": the wordmark box is 1024:230", string.format("%.1f x %.1f", ws.X, ws.Y))

		-- the column texts (one place: UpdateNotes.Credits)
		local created, sig, thanks = part("CreatedBy"), part("Signature"), part("Thanks")
		T.eq(created.Text, notes.Credits.Role, "p5credits " .. tag .. ": CREATED BY is UpdateNotes.Credits.Role")
		-- (kit-b gate: P2 icons look fin1, 2c0254d, took CREATED BY's ink one step darker in the same brown, #7a6a4c -> #78684a,
		-- because #7a6a4c read 4.48:1 on the cream under stroke_walk's 4.5:1 rule for small text (now 4.61:1); the same exact
		-- colour check, the new approved value, as credits_unchanged_on_signkit's tree already holds)
		CR.colour(created, "78684a", tag .. " CREATED BY", "TextColor3")
		T.eq(sig.Text, notes.Credits.Creator, "p5credits " .. tag .. ": the signature is UpdateNotes.Credits.Creator")
		T.check(sig.Font == Theme.Fonts.Signature, "p5credits " .. tag .. ": the signature uses Theme.Fonts.Signature")
		CR.colour(sig, "1d2b55", tag .. " the signature ink", "TextColor3")
		T.check(CR.near(sig.Rotation, -3, 1), "p5credits " .. tag .. ": the signature leans about -3 deg", tostring(sig.Rotation))
		T.eq(thanks.Text, notes.Credits.Thanks, "p5credits " .. tag .. ": the thank-you line is UpdateNotes.Credits.Thanks")
		CR.colour(thanks, "8a6512", tag .. " the thank-you line", "TextColor3")
		local face = thanks.FontFace
		T.check(face ~= nil and tostring(face.Family):find("Nunito", 1, true) ~= nil and face.Style == Enum.FontStyle.Italic and face.Weight == Enum.FontWeight.Bold,
			"p5credits " .. tag .. ": the thank-you line is Nunito Bold Italic", face and tostring(face.Family) or "no FontFace")
		local cface = created.FontFace
		T.check(cface ~= nil and tostring(cface.Family):find("Nunito", 1, true) ~= nil, "p5credits " .. tag .. ": CREATED BY is Nunito")

		-- the sticker
		local sticker = part("Sticker")
		T.check(sticker:IsA("ImageLabel") and sticker.Image == CR.EMBLEM, "p5credits " .. tag .. ": the sticker is the SF emblem picture", sticker.Image)
		-- the gold ring is a round disc behind the emblem (2026-11-13: a UIStroke on the ImageLabel drew square in Studio)
		T.check(sticker:FindFirstChildOfClass("UIStroke") == nil, "p5credits " .. tag .. ": the sticker carries no UIStroke (it drew square in Studio)")
		local ring = sticker.Parent:FindFirstChild("StickerRing")
		T.check(ring ~= nil and ring:IsA("Frame") and ring.BackgroundTransparency == 0 and ring:FindFirstChildOfClass("UICorner") ~= nil
			and ring:FindFirstChildOfClass("UICorner").CornerRadius == UDim.new(1, 0) and ring.ZIndex < sticker.ZIndex,
			"p5credits " .. tag .. ": a round gold disc (StickerRing) sits behind the sticker")
		CR.colour(ring, "e3b341", tag .. " the sticker's gold ring", "BackgroundColor3")
		T.check(ring ~= nil and ring.Size.X.Offset > sticker.Size.X.Offset and ring.Position == sticker.Position,
			"p5credits " .. tag .. ": the ring is centred on the sticker and wider than it", ring and tostring(ring.Size) or "none")
		T.check(sticker:FindFirstChildOfClass("UICorner") ~= nil, "p5credits " .. tag .. ": the sticker is round")
		T.check(CR.near(sticker.Rotation, 12, 3), "p5credits " .. tag .. ": the sticker tilts about 12 deg", tostring(sticker.Rotation))

		-- fits: the whole window on screen, everything inside the body, no text under the floor, the sticker covers no text
		local hx0, hy0, hx1, hy1 = CR.box(holder)
		T.check(hx0 >= -1 and hy0 >= -1 and hx1 <= W + 1 and hy1 <= Hh + 1, "p5credits " .. tag .. ": the window (roof included) is on screen",
			string.format("%.0f,%.0f - %.0f,%.0f in %dx%d", hx0, hy0, hx1, hy1, W, Hh))
		local b = { CR.box(body) }
		local out, small, texts = {}, {}, {}
		-- the readable floor (ARCHITECTURE_V3): Theme.Readability.MinPx, one px more on a screen 1000+ px tall
		local floor = Theme.Readability.MinPx + (Hh >= 1000 and 1 or 0)
		for _, d in ipairs(body:GetDescendants()) do
			if d:IsA("GuiObject") and KC.isShown(d) then
				local stroke = d:FindFirstChildOfClass("UIStroke")
				local grow = (stroke and stroke.ApplyStrokeMode == Enum.ApplyStrokeMode.Border) and stroke.Thickness * CR.scale(d) or 0
				local r = { CR.box(d, nil, grow) }
				if r[1] < b[1] - 1 or r[2] < b[2] - 1 or r[3] > b[3] + 1 or r[4] > b[4] + 1 then
					out[#out + 1] = string.format("%s %.0f,%.0f-%.0f,%.0f", d.Name, r[1], r[2], r[3], r[4])
				end
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
					texts[#texts + 1] = { d, r }
					local px = d.TextSize * CR.scale(d)
					if px < floor - 1e-6 then
						small[#small + 1] = d.Name .. string.format(" %.1f", px)
					end
					local tw, th = Mock.TextExtent(d, d.TextWrapped and d.Size.X.Offset or nil)
					if tw > d.Size.X.Offset + 0.5 or th > d.Size.Y.Offset + 0.5 then
						out[#out + 1] = string.format("%s text %.0fx%.0f in %dx%d", d.Name, tw, th, d.Size.X.Offset, d.Size.Y.Offset)
					end
				end
			end
		end
		T.check(#out == 0, "p5credits " .. tag .. ": nothing overflows the body", table.concat(out, "; "))
		T.check(#small == 0, "p5credits " .. tag .. ": no text under the readable floor (" .. floor .. " px)", table.concat(small, ", "))
		local st = { CR.box(ring or sticker) }
		local covered = {}
		for _, e in ipairs(texts) do
			if CR.overlap(st, e[2]) then
				covered[#covered + 1] = e[1].Name
			end
		end
		if CR.overlap(st, { CR.box(wm) }) then
			covered[#covered + 1] = "Wordmark"
		end
		T.check(#covered == 0, "p5credits " .. tag .. ": the sticker covers no text", table.concat(covered, ", "))
		-- the thank-you line: every wrapped line fits its label (Roblox draws no line past the label's bottom) and no
		-- word is wider than the label (no mid-word wraps); the signature fits its box on one line
		local tw = thanks.Size.X.Offset
		local _, th = Mock.TextExtent(thanks, tw)
		T.check(th <= thanks.Size.Y.Offset + 0.5, "p5credits " .. tag .. ": the thank-you line's measured height fits its label",
			string.format("%.0f text in %d", th, thanks.Size.Y.Offset))
		local probe = Instance.new("TextLabel")
		probe.TextSize, probe.Font = thanks.TextSize, thanks.Font
		pcall(function()
			probe.FontFace = thanks.FontFace
		end)
		local split = {}
		for word in tostring(thanks.Text):gmatch("%S+") do
			probe.Text = word
			if (Mock.TextExtent(probe)) > tw + 0.5 then
				split[#split + 1] = word
			end
		end
		probe:Destroy()
		T.check(#split == 0, "p5credits " .. tag .. ": no word of the thank-you line is wider than its label (no mid-word wrap)", table.concat(split, ", "))
		local sw = Mock.TextExtent(sig)
		T.check(sw <= sig.Size.X.Offset + 0.5, "p5credits " .. tag .. ": the signature fits its box on one line", string.format("%.0f in %d", sw, sig.Size.X.Offset))
		local pr = { CR.box(pol) }
		local cr = { CR.box(part("Column")) }
		if stacked == nil then
			stacked = holder:GetAttribute("CreditsLayout") == "Stacked"
		end
		if stacked then
			T.check(pr[4] <= cr[2] + 2, "p5credits " .. tag .. ": portrait: the polaroid sits above the text", string.format("polaroid bottom %.0f, text top %.0f", pr[4], cr[2]))
		else
			T.check(pr[3] <= cr[1] + 2, "p5credits " .. tag .. ": landscape: the polaroid is left of the text", string.format("polaroid right %.0f, text left %.0f", pr[3], cr[1]))
		end
		local roof = part("Roof")
		T.check(roof.Size.X.Scale == 0 and roof.Size.Y.Scale == 0 and roof:FindFirstChildOfClass("UIScale") == nil,
			"p5credits " .. tag .. ": the roof is a fixed-size piece (offset only, no scale of its own)")
		return { Roof = roof.Size.X.Offset .. "x" .. roof.Size.Y.Offset, HolderW = holder.Size.X.Offset, HolderPx = holder.AbsoluteSize,
			PolPx = pol.AbsoluteSize.X, Layout = holder:GetAttribute("CreditsLayout") }
	end

	-- opens the window at w x h (touch: as a phone, no keyboard / mouse), checks it; returns CR.check's result
	function CR.at(w, h, stacked, touch)
		local MMC = H.client("Controllers/MainMenuController")
		local UIS = game:GetService("UserInputService")
		local old = { UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		if touch ~= nil then
			UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		end
		Mock.SetViewport(w, h)
		H.advance(0.2)
		MMC.CloseWindows()
		MMC.OpenCredits()
		H.advance(0.3)
		local r = CR.check(w .. "x" .. h .. (touch and " touch" or ""), stacked)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[1], old[2], old[3]
		return r
	end

	S.client_p5credits = guarded("client_p5credits", function()
		local vp0 = Mock.Viewport
		local MMC = H.client("Controllers/MainMenuController")
		local Theme = sharedModule("Theme")
		local notes = sharedModule("UpdateNotes")
		local cfg = sharedModule("Config")
		local ids = sharedModule("TextureIds") or {}
		T.eq(ids.saintsfield_wordmark, 105015128819853, "p5credits: TextureIds records the uploaded wordmark (saintsfield_wordmark)")
		T.eq(ids.saintsfield_emblem, 114032351365198, "p5credits: TextureIds records the uploaded emblem (saintsfield_emblem)")
		T.eq(cfg.CreatorUserId, CR.CREATOR_ID, "p5credits: Config.CreatorUserId is St.Gavin's account")
		T.check(type(notes.Credits) == "table" and notes.Credits.Creator == "St.Gavin" and notes.Credits.Role == "CREATED BY"
			and notes.Credits.Caption == "the boss" and notes.Credits.Thanks == "Thanks for playing Nimbus Climb!",
			"p5credits: UpdateNotes.Credits holds the owner's texts (one place)")
		local okMarker, marker = pcall(function()
			return Enum.Font.PermanentMarker
		end)
		T.check(okMarker and Theme.Fonts.Signature == marker, "p5credits: Theme.Fonts.Signature is PermanentMarker (the one constant to swap)")

		local first = CR.at(1920, 1080, false)
		local second = CR.at(1280, 720, false)
		if first and second then
			T.check(first.Roof == second.Roof, "p5credits: the roof keeps one design size at every screen", tostring(first.Roof) .. " / " .. tostring(second.Roof))
		end
		-- the live resize: the window follows the screen, the roof does not stretch with it
		CR.at(1920, 1080, false)
		local holder0 = MMC.Window()
		local roof0 = holder0 and H.find(holder0, "Roof")
		local roofSize0, holderPx0 = roof0 and roof0.Size, holder0 and holder0.AbsoluteSize
		Mock.SetViewport(1280, 720)
		H.advance(0.3)
		local holder1, name1 = MMC.Window()
		T.check(holder1 ~= nil and name1 == "Credits", "p5credits: the window stays open while the screen resizes")
		if holder1 and roofSize0 then
			local roof1 = H.find(holder1, "Roof")
			T.check(roof1 ~= nil and roof1.Size.X.Offset == roofSize0.X.Offset and roof1.Size.Y.Offset == roofSize0.Y.Offset and roof1.Size.X.Scale == 0, "p5credits: resizing the screen leaves the roof's design size alone")
			T.check(math.abs(holder1.AbsoluteSize.X - holderPx0.X) > 1, "p5credits: ...while the window itself resizes", tostring(holderPx0) .. " -> " .. tostring(holder1.AbsoluteSize))
			CR.check("1280x720 after a live resize", false)
		end

		-- one place: a changed name shows without a code change
		local was = notes.Credits.Creator
		notes.Credits.Creator = "Somebody"
		MMC.OpenCredits()
		H.advance(0.2)
		local sigX = MMC.Window() and H.find(MMC.Window(), "Signature")
		T.eq(sigX and sigX.Text, "Somebody", "p5credits: the signature reads UpdateNotes.Credits.Creator (no repeated literal)")
		notes.Credits.Creator = was
		-- a user-owned game shows its owner's headshot
		local okSet = pcall(function()
			game.CreatorType = Enum.CreatorType.User
			game.CreatorId = 4242
		end)
		if okSet then
			MMC.OpenCredits()
			H.advance(0.2)
			local av = MMC.Window() and H.find(MMC.Window(), "Avatar")
			T.eq(av and av.Image, "rbxthumb://type=AvatarHeadShot&id=4242&w=420&h=420", "p5credits: a user-owned game shows game.CreatorId's headshot")
			pcall(function()
				game.CreatorType = nil
				game.CreatorId = 1
			end)
		else
			T.info("*p5credits: the mock's game.CreatorType is read-only; the user-owned branch is not exercised")
		end

		-- every close path
		local UIS = game:GetService("UserInputService")
		MMC.OpenCredits()
		H.advance(0.2)
		local close = MMC.Window() and H.find(MMC.Window(), "Close")
		if close then
			Mock.Click(close)
		end
		H.advance(0.2)
		T.check(MMC.Window() == nil, "p5credits: the X closes the window")
		MMC.OpenCredits()
		H.advance(0.2)
		Mock.FireSignal(UIS, "InputBegan", Mock.NewInput("Escape", "Keyboard", "Begin"), false)
		H.advance(0.2)
		T.check(MMC.Window() == nil, "p5credits: Esc closes the window")
		MMC.OpenCredits()
		H.advance(0.2)
		pcall(Mock.TriggerAction, "NimbusMenuWinBack", "Begin", Mock.NewInput("ButtonB", "Gamepad1", "Begin"))
		H.advance(0.2)
		T.check(MMC.Window() == nil, "p5credits: gamepad B closes the window")
		MMC.OpenCredits()
		H.advance(0.2)
		MMC.CloseWindows()
		H.advance(0.2)
		T.check(MMC.Window() == nil, "p5credits: CloseWindows closes the window")

		-- (fix) what peeked out under the window: the DEV panel's Restart / Skip tutorial buttons; the other windows
		-- close on MenuController.WindowOpened
		local pg = H.pg()
		local Dev = H.client("Controllers/DevController")
		local MC = H.client("Controllers/MenuController")
		local opened = {}
		local conn = MC.WindowOpened:Connect(function(id)
			opened[#opened + 1] = tostring(id)
		end)
		pg:SetAttribute("NC_Dev", true)
		H.advance(1)
		Dev.Open()
		H.advance(0.5)
		if T.check(Dev.IsOpen() == true, "p5credits: (setup) the DEV panel is open") then
			MMC.OpenCredits()
			H.advance(0.3)
			T.check(Dev.IsOpen() == false, "p5credits: opening Credits hides the DEV panel that peeked out under it (Restart / Skip tutorial)")
		end
		T.check(table.concat(opened, ","):find("Credits", 1, true) ~= nil, "p5credits: opening Credits fires MenuController.WindowOpened('Credits')", table.concat(opened, ","))
		conn:Disconnect()
		MMC.CloseWindows()
		pg:SetAttribute("NC_Dev", nil)
		H.advance(0.5)
		Mock.SetViewport(vp0.X, vp0.Y)
		H.advance(0.2)
		KC.flushErrors("client_p5credits")
	end)

	S.client_p5credits_mobile = guarded("client_p5credits_mobile", function()
		local vp0 = Mock.Viewport
		local MMC = H.client("Controllers/MainMenuController")
		local wide = CR.at(844, 390, false)
		local tall = CR.at(390, 844, true)
		if wide and tall then
			T.check(wide.Roof == tall.Roof, "p5credits phone: the roof keeps one design size in landscape and portrait")
		end
		-- the project's usual phone list (smoke_evo_buttons / smoke_egg_stage / smoke_fixr_daily_ui), as touch devices:
		-- landscape side by side; a tall portrait stacks, a short one may fall back to side by side
		-- (hc-hud fix round, review minor 5) s[4]: the polaroid's floor in screen px. In the 66% dock of a short landscape
		-- screen (held-calls C11) the body at 812x375 and 844x390 took the wide layout, which fitted only at its floor (P_MIN:
		-- a ~67 px polaroid, a smaller signature). (fix round 2) Credits keeps the 44% dock there (Win.CREDITS), the small
		-- layout with a polaroid about twice that size, as approved; this pins it
		for _, s in ipairs({ { 844, 390, false, 96 }, { 812, 375, false, 96 }, { 740, 360, false }, { 667, 375, false }, { 640, 360, false },
			{ 390, 844, true }, { 360, 740, nil }, { 375, 667, nil }, { 360, 640, nil } }) do
			local r = CR.at(s[1], s[2], s[3], true)
			if r and wide then
				T.check(r.Roof == wide.Roof, "p5credits phone " .. s[1] .. "x" .. s[2] .. ": the roof keeps its one design size", tostring(r.Roof))
			end
			if r and s[4] then
				T.check(r.PolPx >= s[4], "p5credits phone " .. s[1] .. "x" .. s[2] .. ": the polaroid keeps its size (>= " .. s[4] .. " px), not the wide layout's floor",
					string.format("%.0f px, %s layout", r.PolPx, tostring(r.Layout)))
			end
		end
		MMC.CloseWindows()
		Mock.SetViewport(vp0.X, vp0.Y)
		H.advance(0.2)
		KC.flushErrors("client_p5credits_mobile")
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
