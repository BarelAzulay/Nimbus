-- smoke_hc_playbugs1.lua: the held-calls lane `hc-playbugs1`: the owner's playtest bugs of 2026-12-26 ("A LOT OF SIGNS IN HOME
-- ARE EMPTY", "SIGN IS INSIDE THE TROVE") and his pick after them (decision 64: no FREE GIFT board without a group). Both
-- worlds (ARGS.context picks the half); registered on its own hc(...) line in tools/smoke.py.
--   hc_pb1_gui_behaviour   (pure) every ScreenGui / BillboardGui / SurfaceGui a game script makes sets ZIndexBehavior = Sibling by
--                          name (an exception goes on the scan's own list, with its reason)
--                          (a gui made in code with nothing set is Global in the engine: a child whose ZIndex is under its
--                          parent's is painted BEHIND the parent, so a stone card covered its own words)
--   hc_pb1_home_signs      (server, booted) a real home (HomeBuilder) with a pad in every state (Build, Upgrade, Locked,
--                          Prestige), the station signs (farm, Food Bowl, Food Machine at every level), the closed bed sign and
--                          the FREE HOME board: no word and no pixel icon is painted behind something opaque, under the gui's
--                          own ZIndexBehavior; every pad sign shows its name, its icon and its second line
--   hc_pb1_world_signs     (server, booted) the same of every sign of the built world (lobby, gates, Storm Altar, arena with a
--                          raid / a countdown on its boards, dungeon, NPCs) and of the signs built on demand (the podium tag, the
--                          stand-in portal card and its countdown face, the altar's two PLAZA signs, the obby courses, DOWNED)
--   hc_pb1_trove_sign      (server, booted) the Sky Trove's FREE GIFT board is not built while Config.Trove has no group
--                          (GroupId 0 as shipped, or missing) and the rest of the chest stands without it; in a lobby built
--                          with GroupId 777 it is, and then, on the REAL mesh Bounds (shared/MeshManifests, High and Low) and
--                          on its Part stand-in, it is clear of the chest, of the lid's whole swing (18 to 70 degrees), of the
--                          prompt's part, of the west walk and of everything else in the lobby; it faces the walk
--   hc_pb1_trove_lid       (server, booted) the chest's lid does not float: the lid mesh turns on the hinge the published chest
--                          mesh has (manifest attachment LidHinge) at rest and through the whole swing; the Part lid still
--                          closes on the Part chest and never swings into it; the glow stays between the treasure and the lid,
--                          the name plate over the lid, the lid's collider at the lid that shows
--   hc_pb1_client_signs    (client) the client's own signs and pop-ups (pet tags with every row, the prompt card, the title and
--                          crown tags, the damage total, the fallback HP bar) and every other gui the run left in the PlayerGui and
--                          the workspace: nothing hidden
-- PB1_AUDIT=1 in the environment also prints, for every kind of gui, what each ZIndexBehavior hides and which overlapping
-- objects swap places between the two, and the dressed props whose mesh reaches into a neighbour (information, no checks).
-- Plain Lua 5.1 syntax only. Deterministic: mock clock only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local Contrast = SmokeCommon.Contrast
local fmt = string.format

local GLOBAL, SIBLING = Enum.ZIndexBehavior.Global, Enum.ZIndexBehavior.Sibling
local AUDIT = (os and os.getenv and os.getenv("PB1_AUDIT") == "1") or false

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
local function server(path)
	return req(ROOTS["server"] .. "/" .. path)
end
local function client(path)
	return req(ROOTS["client"] .. "/" .. path)
end

----------------------------------------------------------------------------------------------------------------------
-- the gui sweep
----------------------------------------------------------------------------------------------------------------------
local audited = {}

-- fn() with a PixelsPerStud face's canvas at its real size (the mock leaves CanvasSize at 800 x 600)
local function onCanvas(gui, fn)
	local part = gui:IsA("SurfaceGui") and (gui.Adornee or gui.Parent) or nil
	if not (part and part:IsA("BasePart") and gui.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud) then
		return fn()
	end
	local s, n, old = part.Size, gui.Face, gui.CanvasSize
	local w, h = s.X, s.Y
	if n == Enum.NormalId.Left or n == Enum.NormalId.Right then
		w = s.Z
	elseif n == Enum.NormalId.Top or n == Enum.NormalId.Bottom then
		h = s.Z
	end
	gui.CanvasSize = Vector2.new(w * gui.PixelsPerStud, h * gui.PixelsPerStud)
	local out = fn()
	gui.CanvasSize = old
	return out
end

-- what `gui` hides of its own words and icons -> list (under `behaviour`, default its own)
local function hidden(gui, behaviour)
	return onCanvas(gui, function()
		return Contrast.Hidden(Contrast.GuiList(gui, 0, behaviour))
	end)
end

-- the overlapping painted objects of `gui` that Global and Sibling draw in another order: { "A over B" as Sibling draws
-- it }, once per pair of names
local function swapped(gui)
	return onCanvas(gui, function()
		local list, rank, out, seen = Contrast.GuiList(gui, 0, SIBLING), {}, {}, {}
		for i, item in ipairs(Contrast.GuiList(gui, 0, GLOBAL)) do
			rank[item.obj] = i
		end
		local function paints(o)
			return o.BackgroundTransparency < 0.95 or ((o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "")
				or (o:IsA("ImageLabel") and o.Image ~= "") or o:FindFirstChildOfClass("UIStroke") ~= nil
		end
		for i = 1, #list do
			for j = i + 1, #list do
				local a, b = list[i], list[j]
				if rank[a.obj] > rank[b.obj] and paints(a.obj) and paints(b.obj) and math.min(a.box[3], b.box[3]) - math.max(a.box[1], b.box[1]) > 0.5
					and math.min(a.box[4], b.box[4]) - math.max(a.box[2], b.box[2]) > 0.5 then
					local key = b.obj.Name .. " over " .. a.obj.Name
					if not seen[key] then
						seen[key] = true
						out[#out + 1] = key
					end
				end
			end
		end
		return out
	end)
end

local function sweepOne(gui, label, bad)
	for _, hit in ipairs(hidden(gui)) do
		bad[#bad + 1] = label .. ": " .. hit
	end
	if AUDIT then
		local g, s, w = hidden(gui, GLOBAL), hidden(gui, SIBLING), swapped(gui)
		local key = table.concat({ gui.ClassName, gui.Name, #g, #s, table.concat(w, ",") }, "|")
		if not audited[key] then
			audited[key] = true
			T.info(fmt("*pb1 audit: %s %s (%s): Global hides %d {%s}; Sibling hides %d {%s}; order swaps {%s}", gui.ClassName, gui.Name, label, #g,
				table.concat(g, " ; "):sub(1, 700), #s, table.concat(s, " ; "):sub(1, 500), table.concat(w, " ; "):sub(1, 700)))
		end
	end
end

-- every gui under `root` -> { hits }, the guis read, { [gui name] = count }
local function sweep(root)
	local bad, n, names = {}, 0, {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LayerCollector") then
			n = n + 1
			names[d.Name] = (names[d.Name] or 0) + 1
			sweepOne(d, tostring(d.Parent and d.Parent.Name), bad)
		end
	end
	return bad, n, names
end

local function report(label, bad, n)
	T.check(#bad == 0, fmt("%s: no word and no icon is painted behind something opaque (%d guis)", label, n),
		fmt("%d hidden: %s", #bad, table.concat(bad, "; "):sub(1, 1600)))
end

local function missing(names, want)
	local out = {}
	for _, w in ipairs(want) do
		if not names[w] then
			out[#out + 1] = w
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------------------------
-- server world: the signs
----------------------------------------------------------------------------------------------------------------------
local serverPart = {}

-- a gui that means to be Global: ["ScriptName Kind"] = "why" (none today)
local GLOBAL_ON_PURPOSE = {}

-- the guis a source makes -> how many, { "name:line Kind" of each that does not say ZIndexBehavior = Sibling by name }
local function guiMakers(name, src)
	-- (comments out, their line breaks kept)
	src = src:gsub("%-%-%[(=*)%[(.-)%]%1%]", function(_, body)
		return (body:gsub("[^\n]", ""))
	end):gsub("%-%-[^\n]*", "")
	local made, bare = 0, {}
	for _, kind in ipairs({ "ScreenGui", "BillboardGui", "SurfaceGui" }) do
		local from = 1
		while true do
			local a, b, call = src:find('([%w_%.]+)%(%s*"' .. kind .. '"', from)
			if not a then
				break
			end
			from = b + 1
			if call == "Instance.new" or call:match("make$") or call:match("[cC]reate$") then
				made = made + 1
				-- make(kind, { ... }): the props in the call's own brackets; Instance.new(kind): the lines
				-- `x.ZIndexBehavior =` on the variable it went into, before the file's next gui. Global, or a value that is
				-- not written out there, counts as not set
				local set, sibling = 0, 0
				local function read(value)
					set = set + 1
					sibling = sibling + (value == "Enum.ZIndexBehavior.Sibling" and 1 or 0)
				end
				if call == "Instance.new" then
					local var = src:sub(1, a - 1):match("([%w_]+)%s*=%s*$")
					local stop = src:find('Instance%.new%(%s*"%w+Gui"', b) or #src
					for v, value in src:sub(b, stop):gmatch("([%w_]+)%.ZIndexBehavior%s*=%s*([%w_%.]+)") do
						if v == var then
							read(value)
						end
					end
				else
					for value in (src:match("%b()", a) or ""):gmatch("[^%w_%.]ZIndexBehavior%s*=%s*([%w_%.]+)") do
						read(value)
					end
				end
				if (set == 0 or sibling < set) and not GLOBAL_ON_PURPOSE[name .. " " .. kind] then
					local _, line = src:sub(1, a):gsub("\n", "")
					bare[#bare + 1] = fmt("%s:%d %s", name, line + 1, kind)
				end
			end
		end
	end
	return made, bare
end

function serverPart.behaviour(S, K)
	S.hc_pb1_gui_behaviour = guarded("hc_pb1_gui_behaviour", function()
		local made, bare = 0, {}
		for _, d in ipairs(game:GetDescendants()) do
			local ok, src = false, nil
			if d:IsA("LuaSourceContainer") then
				ok, src = pcall(function()
					return d.Source
				end)
			end
			if ok and type(src) == "string" then
				local n, list = guiMakers(d.Name, src)
				made = made + n
				for _, hit in ipairs(list) do
					bare[#bare + 1] = hit
				end
			end
		end
		T.check(made >= 45, "gui behaviour: (setup) the game's gui makers are read", tostring(made))
		T.check(#bare == 0, fmt("gui behaviour: every gui a script makes sets ZIndexBehavior = Sibling by name (%d makers; unset is Global in the engine)", made),
			fmt("%d do not: %s", #bare, table.concat(bare, ", ")))
		-- the scan itself: unset, Global by name and set late to Global are caught, Sibling by name passes, both ways of making
		local got = {}
		for _, src in ipairs({ 'local g = Instance.new("BillboardGui")\ng.Size = x', 'local g = Instance.new("BillboardGui")\ng.ZIndexBehavior = Enum.ZIndexBehavior.Global',
			'local g = Instance.new("SurfaceGui")\ng.ZIndexBehavior = Enum.ZIndexBehavior.Sibling\ng.ZIndexBehavior = Enum.ZIndexBehavior.Global', 'make("ScreenGui", { ZIndexBehavior = Enum.ZIndexBehavior.Global }, p)',
			'local g = Instance.new("BillboardGui")\ng.ZIndexBehavior = Enum.ZIndexBehavior.Sibling', 'make("ScreenGui", { Name = "A", ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, p)' }) do
			local _, list = guiMakers("Probe", src)
			got[#got + 1] = #list
		end
		T.eq(table.concat(got, " "), "1 1 1 1 0 0", "gui behaviour: the scan catches an unset gui and one set to Global by name, and passes Sibling")
		-- the mock says what the engine does, so an unset gui is caught here and not in the game
		local probe = Instance.new("BillboardGui")
		T.check(probe.ZIndexBehavior == GLOBAL, "gui behaviour: the mock's Instance.new gui is Global, as the engine's", tostring(probe.ZIndexBehavior))
		-- the check sees the owner's bug: a label (ZIndex 1) in a row (3) on an opaque card (2)
		probe.Size = UDim2.fromOffset(200, 60)
		local card = Instance.new("Frame")
		card.Name, card.ZIndex, card.Size = "Plate", 2, UDim2.fromOffset(200, 60)
		card.Parent = probe
		local row = Instance.new("Frame")
		row.ZIndex, row.BackgroundTransparency, row.Size = 3, 1, UDim2.fromScale(1, 1)
		row.Parent = card
		local word = Instance.new("TextLabel")
		word.Text, word.BackgroundTransparency, word.Size = "Fence", 1, UDim2.fromScale(1, 1)
		word.Parent = row
		T.check(#hidden(probe, GLOBAL) == 1 and #hidden(probe, SIBLING) == 0, "gui behaviour: the check reads that word as hidden under Global and shown under Sibling",
			fmt("Global %d, Sibling %d", #hidden(probe, GLOBAL), #hidden(probe, SIBLING)))
		probe:Destroy()
		K.flushErrors("hc_pb1_gui_behaviour")
	end)
end

function serverPart.home(S, K)
	-- a private plot far from the lobby (no service manages it) -> spot, home, root
	local function privatePlot(index, at)
		local TC, HB = shared("TycoonCatalog"), server("Services/HomeBuilder")
		local root = Instance.new("Folder")
		root.Name = "SmokeHcPb1_" .. index
		root.Parent = workspace
		local folder = Instance.new("Folder")
		folder.Name = "Spot_" .. index
		folder.Parent = root
		local spot = { Index = index, PlotCFrame = at, PlotSize = TC.PlotSize, Center = at.Position, Folder = folder }
		return spot, HB.PreparePlot(spot), root
	end

	S.hc_pb1_home_signs = guarded("hc_pb1_home_signs", function()
		local HB, TC = server("Services/HomeBuilder"), shared("TycoonCatalog")
		if not T.check(HB and TC and type(HB.SetPads) == "function" and type(TC.AvailablePads) == "function", "home signs: (setup) HomeBuilder and TycoonCatalog") then
			return
		end
		-- the free plot's board
		local _, _, freeRoot = privatePlot(93, CFrame.new(-5200, 300, -4000))
		local bad, n, names = sweep(freeRoot)
		T.check(names.ClaimGui ~= nil, "home signs: (setup) the FREE HOME board")
		report("home signs: a free plot", bad, n)
		freeRoot:Destroy()

		-- four yards: a new home (Build), every station at level 1 (Upgrade and Locked), a Villa with empty places (Build beside
		-- Upgrade, as the owner's yard), the top home (Prestige)
		local spot, home, root = privatePlot(94, CFrame.new(-5600, 300, -4000))
		local fresh, low, high = { Stations = {}, Prestige = 0 }, { Stations = {}, Prestige = 0 }, { Stations = {}, Prestige = 0 }
		local villa = { Stations = { House = 2, Press1 = 1, Collector = 1, Garden = 1 }, Prestige = 0 }
		for _, def in ipairs(TC.Stations or {}) do
			if def.Kind ~= "Prestige" and not def.ComingSoon then
				low.Stations[def.Id] = 1
				high.Stations[def.Id] = def.MaxLevel
			end
		end
		fresh.Stations.House = low.Stations.House
		local states, shown, blank = {}, 0, {}
		for _, yard in ipairs({ { "new", fresh }, { "level 1", low }, { "Villa", villa }, { "top", high } }) do
			HB.BuildHome(spot, yard[2])
			local pads = TC.AvailablePads(yard[2])
			HB.SetPads(spot, pads)
			K.advance(0.1)
			bad, n, names = sweep(root)
			report("home signs: the " .. yard[1] .. " home (pad signs, station signs, bed signs)", bad, n)
			local folder = home and home:FindFirstChild("Pads")
			for _, pad in ipairs(pads) do
				local locked = pad.Locked ~= nil and pad.Locked ~= ""
				local state = (pad.Prestige or pad.StationId == "Prestige") and "Prestige" or (locked and "Locked") or ((tonumber(pad.Level) or 0) <= 0 and "Build") or "Upgrade"
				states[state] = (states[state] or 0) + 1
				local m = folder and folder:FindFirstChild("Pad_" .. pad.StationId)
				local gui = m and m:FindFirstChild("PadSign", true)
				shown = shown + 1
				local hits = gui and hidden(gui) or {}
				local name = gui and gui:FindFirstChild("NameLabel", true)
				if not (name and name.Text ~= "") or #hits > 0 then
					blank[#blank + 1] = fmt("%s (%s): %s", pad.StationId, state, gui and #hits .. " of its words / icons hidden" or "no PadSign")
				end
			end
		end
		T.check((states.Build or 0) >= 3 and (states.Upgrade or 0) >= 3 and (states.Locked or 0) >= 1 and (states.Prestige or 0) >= 1,
			"home signs: (setup) pads in every state (Build, Upgrade, Locked, Prestige)",
			fmt("Build %d, Upgrade %d, Locked %d, Prestige %d", states.Build or 0, states.Upgrade or 0, states.Locked or 0, states.Prestige or 0))
		T.check(#blank == 0, fmt("home signs: every pad sign shows its name, icon and second line (%d signs)", shown), table.concat(blank, "; "):sub(1, 1600))
		root:Destroy()

		-- the station models' signs on their own (the farm, the bowl, the closed beds, the Food Machine at every level)
		local holder = Instance.new("Folder")
		holder.Name = "SmokeHcPb1_Stations"
		holder.Parent = workspace
		for _, def in ipairs(TC.Stations or {}) do
			for level = 1, (def.Id == "Kitchen" and def.MaxLevel or 1) do
				local ok, m = pcall(HB.BuildStationModel, def.Id, level)
				if ok and typeof(m) == "Instance" then
					m.Parent = holder
				end
			end
		end
		bad, n, names = sweep(holder)
		local gone = missing(names, { "FarmSign", "BowlSign", "ClosedGui", "MachineSign" })
		T.check(#gone == 0, "home signs: (setup) the station signs", "missing " .. table.concat(gone, ", "))
		report("home signs: the stations' own signs (Food Machine at every level)", bad, n)
		holder:Destroy()
		K.flushErrors("hc_pb1_home_signs")
	end)
end

function serverPart.world(S, K)
	S.hc_pb1_world_signs = guarded("hc_pb1_world_signs", function()
		local Config = K.config()
		local AB = K.mod("ArenaBuilder")
		-- the arena's boards with something on them: a raid with two fights, then a countdown to Double Rewards
		local leaders = {}
		for i = 1, 10 do
			leaders[i] = { UserId = 7300 + i, Name = "Player" .. i, Trophies = 2400 - i * 210 }
		end
		local arenaStates = {
			raid = { Leaderboard = leaders, Next = { Kind = "DoubleRewards", StartsIn = 1500 },
				Raid = { Active = true, BossId = "lava_golem", Name = "Lava Golem", BattleId = "R1", FloorTier = "High", FloorHiddenIn = 0, Closed = {}, NextBossIn = 600, NextBoss = "frost_wyrm",
					Fights = { High = { Tier = "High", Floor = true, Hp = 61000, MaxHp = 90000, Players = 3, EndsIn = 211 }, Mid = { Tier = "Mid", Floor = false, Hp = 20000, MaxHp = 30000, Players = 1, EndsIn = 120 } } } },
			countdown = { Leaderboard = leaders, Next = { Kind = "DoubleRewards", StartsIn = 95 },
				Raid = { Active = false, BossId = "storm_titan", Name = "Storm Titan", FloorHiddenIn = 0, Closed = {}, Fights = {}, NextBossIn = 600, NextBoss = "lava_golem" } },
		}
		local bad, n, names
		local arena = workspace:FindFirstChild("BattleArena")
		if T.check(arena ~= nil and AB ~= nil and type(AB.ApplyArenaState) == "function", "world signs: (setup) the BattleArena and ApplyArenaState") then
			for _, name in ipairs({ "raid", "countdown" }) do
				local ok, err = pcall(AB.ApplyArenaState, arenaStates[name])
				T.check(ok, "world signs: (setup) the arena boards take a " .. name .. " state", tostring(err))
				bad, n = sweep(arena)
				report("world signs: the arena, " .. name, bad, n)
			end
			-- the block the event board shows during Double Rewards, with a word on it
			local pill = arena:FindFirstChild("DoublePill", true)
			local label = pill and pill:FindFirstChildWhichIsA("TextLabel", true)
			if T.check(label ~= nil, "world signs: (setup) the event board's Double Rewards block") then
				local was, text = pill.Visible, label.Text
				pill.Visible, label.Text = true, "DOUBLE REWARDS 4:59"
				bad = {}
				sweepOne(pill:FindFirstAncestorWhichIsA("SurfaceGui"), "DoublePill", bad)
				report("world signs: the event board with Double Rewards on", bad, 1)
				pill.Visible, label.Text = was, text
			end
		end
		-- the NPCs' nameplates (built here when this run's boot has none yet)
		local CS, NS = game:GetService("CollectionService"), server("Services/NpcService")
		local madeNpcs = nil
		if #CS:GetTagged("NC_Npc") == 0 and NS and type(NS.Init) == "function" then
			pcall(NS.Init, K.W and K.W.lobbyInfo or {})
			madeNpcs = workspace:FindFirstChild("NimbusNpcs")
			K.advance(1.5)
		end
		local npcs = CS:GetTagged("NC_Npc")
		bad, n = {}, 0
		for _, m in ipairs(npcs) do
			local gui = m:FindFirstChild("Nameplate", true)
			if gui then
				n = n + 1
				sweepOne(gui, "NPC " .. m.Name, bad)
			end
		end
		T.check(n >= 6, "world signs: (setup) the NPCs' nameplates", tostring(n))
		report("world signs: the NPCs' nameplates", bad, n)
		if madeNpcs then
			madeNpcs:Destroy()
			K.advance(0.3)
		end
		-- the whole world as the server built it: lobby, gates, altar, dungeon gate, NPCs, homes, portals
		bad, n, names = sweep(workspace)
		local gone = missing(names, { "GateTag", "TitleTag", "PosterGui", "PlazaSign", "PriceBillboard", "TroveBillboard", "JoinBillboard", "RarityStrip", "BoardGui", "LeaderGui", "PadTag" })
		T.check(#gone == 0, "world signs: (setup) the world's signs are built", "missing " .. table.concat(gone, ", "))
		report("world signs: the whole server world", bad, n)

		-- the signs built on demand
		local holder = Instance.new("Folder")
		holder.Name = "SmokeHcPb1_Demand"
		holder.Parent = workspace
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = CFrame.new(9700, 900, 9700)
		anchor.Parent = holder
		local SS, SA, PS, CB = server("Services/SpotService"), server("Services/StormAltar"), K.mod("PortalService"), K.mod("CourseBuilder")
		if T.check(SS and SS._Tag and SA and SA._PlazaSign and PS and PS._BuildCards and CB, "world signs: (setup) the on-demand builders") then
			local tag = SS._Tag.Build({ Folder = holder, PodiumCFrame = anchor.CFrame })
			SS._Tag.Paint(tag, { DisplayName = "Stormfang", Rarity = "Secret" }, "stormfang")
			for _, dressed in ipairs({ true, false }) do
				pcall(SA._PlazaSign, holder, anchor, anchor.CFrame, dressed)
			end
			local model = Instance.new("Model")
			model.Parent = holder
			local zone = Instance.new("Part")
			zone.Name, zone.Anchored, zone.Size = "Zone", true, Vector3.new(12, 14, 12)
			zone.CFrame = CFrame.new(9900, 900, 9900)
			zone.Parent = model
			pcall(PS._BuildCards, { Model = model, Zone = zone }, 2, "Countdown")
			for i, diff in ipairs(Config.Difficulties) do
				local okL, layout = pcall(CB.GenerateLayout, diff.Id, 1)
				if okL and layout then
					pcall(CB.Build, layout, Vector3.new(96000 + i * 2500, 1200, 0), holder)
				end
			end
			bad, n, names = sweep(holder)
			gone = missing(names, { "ShowcaseTag", "PlazaSign", "PortalBillboard", "CountdownGui", "HintTag" })
			T.check(#gone == 0 and names.PlazaSign == 2, "world signs: (setup) the podium tag, both PLAZA signs, the portal's cards, the courses' tags",
				"missing " .. table.concat(gone, ", "))
			report("world signs: the signs built on demand", bad, n)
		end
		holder:Destroy()

		-- the DOWNED marker over a downed player
		local MS, DSv = K.mod("MatchService"), K.mod("DamageService")
		if MS and DSv and K.startMatch then
			local pair = K.freshPlayers(2, "Pb1Down")
			local m = K.startMatch(Config.Difficulties[1].Id, pair)
			if m and K.toPlaying(m) then
				if K.waitNotInvulnerable then
					K.waitNotInvulnerable(pair[2])
				end
				K.advance((Config.Damage and Config.Damage.IFrames or 1) + 0.2)
				DSv.Damage(pair[2], 10000, "Void", { IgnoreIFrames = true })
				K.advance(0.4)
				local marker = pair[2].Character and pair[2].Character:FindFirstChild("NimbusDownedMarker", true)
				if T.check(marker ~= nil, "world signs: (setup) the DOWNED marker") then
					bad = {}
					sweepOne(marker, "downed", bad)
					report("world signs: the DOWNED marker", bad, 1)
				end
			else
				T.fail("world signs: (setup) the match did not reach Playing")
			end
			K.endAllMatches(pair)
			K.removePlayers(pair)
		end
		K.flushErrors("hc_pb1_world_signs")
	end)
end

----------------------------------------------------------------------------------------------------------------------
-- server world: the trove's sign
----------------------------------------------------------------------------------------------------------------------
-- a box standing upright in a frame: { cf, x0, x1, z0, z1, y0, y1 }
local function flatBox(cf, lo, hi)
	return { cf = cf, x0 = lo[1], y0 = lo[2], z0 = lo[3], x1 = hi[1], y1 = hi[2], z1 = hi[3] }
end
local function cornersOf(b)
	local out = {}
	for _, c in ipairs({ { b.x0, b.z0 }, { b.x1, b.z0 }, { b.x1, b.z1 }, { b.x0, b.z1 } }) do
		local p = (b.cf * CFrame.new(c[1], 0, c[2])).Position
		out[#out + 1] = { p.X, p.Z }
	end
	return out
end
-- the flat gap between two such boxes (studs; negative: how deep they overlap)
local function gapOf(a, b)
	local ca, cb = cornersOf(a), cornersOf(b)
	local sep = -math.huge
	for _, set in ipairs({ ca, cb }) do
		for i = 1, 2 do
			local ex, ez = set[i + 1][1] - set[i][1], set[i + 1][2] - set[i][2]
			local len = math.max(math.sqrt(ex * ex + ez * ez), 1e-9)
			local nx, nz = -ez / len, ex / len
			local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in ipairs(ca) do
				local d = p[1] * nx + p[2] * nz
				a0, a1 = math.min(a0, d), math.max(a1, d)
			end
			for _, p in ipairs(cb) do
				local d = p[1] * nx + p[2] * nz
				b0, b1 = math.min(b0, d), math.max(b1, d)
			end
			sep = math.max(sep, a0 - b1, b0 - a1)
		end
	end
	if sep <= 0 then
		return sep
	end
	local best = math.huge
	for _, pair in ipairs({ { ca, cb }, { cb, ca } }) do
		for _, p in ipairs(pair[1]) do
			for i = 1, 4 do
				local s, e = pair[2][i], pair[2][i % 4 + 1]
				local dx, dz = e[1] - s[1], e[2] - s[2]
				local t = math.max(0, math.min(1, ((p[1] - s[1]) * dx + (p[2] - s[2]) * dz) / math.max(dx * dx + dz * dz, 1e-9)))
				local x, z = s[1] + t * dx - p[1], s[2] + t * dz - p[2]
				best = math.min(best, math.sqrt(x * x + z * z))
			end
		end
	end
	return best
end
-- the box, in the frame `cf`, round boxes { { CFrame, half size } } (each CFrame in the same space as cf)
local function boxRound(cf, boxes)
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, b in ipairs(boxes) do
		for _, x in ipairs({ -1, 1 }) do
			for _, y in ipairs({ -1, 1 }) do
				for _, z in ipairs({ -1, 1 }) do
					local q = cf:PointToObjectSpace((b[1] * CFrame.new(x * b[2].X, y * b[2].Y, z * b[2].Z)).Position)
					lo = { math.min(lo[1], q.X), math.min(lo[2], q.Y), math.min(lo[3], q.Z) }
					hi = { math.max(hi[1], q.X), math.max(hi[2], q.Y), math.max(hi[3], q.Z) }
				end
			end
		end
	end
	return flatBox(cf, lo, hi)
end
local function visibleBoxes(model)
	local out = {}
	for _, d in ipairs(model:IsA("BasePart") and { model } or model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Transparency < 1 or d.CanCollide) then
			out[#out + 1] = { d.CFrame, d.Size / 2 }
		end
	end
	return out
end
-- a mesh key's Bounds from its manifest (the real Blender model's box, origin at the pivot)
local function boundsOf(key)
	local folder = Mock.GetPath(ROOTS.shared .. "/MeshManifests")
	local inst = folder and folder:FindFirstChild(key)
	local ok, m = false, nil
	if inst then
		ok, m = pcall(require, inst)
	end
	return ok and type(m) == "table" and m.Bounds or nil
end
-- the frame a dressed target's mesh is placed at (MeshLibrary: ML_At, else the target's pivot times ML_Offset; 12 numbers)
local function meshFrame(target)
	local function read(name)
		local v = {}
		for n in tostring(target:GetAttribute(name) or ""):gmatch("[^,%s]+") do
			v[#v + 1] = tonumber(n)
		end
		return #v == 12 and CFrame.new((unpack or table.unpack)(v)) or nil
	end
	local at, off = read("ML_At"), read("ML_Offset")
	return at or (off and target:GetPivot() * off) or nil
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- (PB1_AUDIT) the dressed props whose mesh reaches well past its Part stand-in and into a neighbour of the same model
local function propScan()
	local targets, seen = {}, {}
	for _, d in ipairs(workspace:GetDescendants()) do
		local key = d:GetAttribute("ML_DressKey")
		local b = key and boundsOf(key)
		local cf = b and (d:IsA("Model") or d:IsA("BasePart")) and meshFrame(d)
		if cf and not key:find("^cloud_") and not key:find("^floor_") then -- (the ground everything stands on)
			targets[#targets + 1] = { d = d, key = key, box = flatBox(cf, b.Min, b.Max), cf = cf }
		end
	end
	for _, a in ipairs(targets) do
		local boxes = visibleBoxes(a.d)
		if #boxes > 0 then
			local pb = boxRound(a.cf, boxes)
			local grow = math.max(pb.x0 - a.box.x0, a.box.x1 - pb.x1, pb.z0 - a.box.z0, a.box.z1 - pb.z1)
			for _, c in ipairs(grow >= 0.75 and targets or {}) do
				if c ~= a and c.d.Parent == a.d.Parent then
					local lift = c.cf.Position.Y - a.cf.Position.Y
					local dy = math.min(a.box.y1, c.box.y1 + lift) - math.max(a.box.y0, c.box.y0 + lift)
					local g = dy > 0.1 and gapOf(a.box, c.box) or 1
					local name = a.key .. " into " .. c.key
					if g < -0.25 and not seen[name] then
						seen[name] = true
						T.info(fmt("*pb1 props: %s (%s): the mesh box reaches %.2f past its Parts and %.2f into the neighbour's mesh box (%.2f high)", name, a.d:GetFullName(), grow, -g, dy))
					end
				end
			end
		end
	end
	T.info(fmt("*pb1 props: %d dressed targets read", #targets))
end

function serverPart.trove(S, K)
	local NEED = { Chest = 0.75, Walk = 0.5, Prompt = 0.75, Other = 0.75, WalkHalf = 5, Reach = 12, Npc = 6 }
	local REST, OPEN = 18, 70 -- the lid's angles (LobbyBuilder's REST_DEG, TroveController's swing)

	-- LobbyBuilder.Build() again beside the booted lobby (set aside, put back) with Config.Trove.GroupId = gid -> inspect(info,
	-- the mesh requests of that build)
	local function rebuild(label, gid, inspect)
		local LB, Config = server("Services/LobbyBuilder"), K.config()
		local live = workspace:FindFirstChild("NimbusLobby")
		if not T.check(LB ~= nil and type(LB.Build) == "function" and live ~= nil, label .. ": (setup) LobbyBuilder and the booted lobby") then
			return
		end
		local MK = LB._Meadow and LB._Meadow.K
		local savedStats, savedLast, savedGid, savedKit = MK and MK.Stats, MK and MK.Last, Config.Trove.GroupId, LB._Kit
		local kit = { Targets = {}, Clouds = {} }
		live.Name = "NimbusLobby_HcPb1Keep"
		Config.Trove.GroupId, LB._Kit = gid, kit
		local okB, info = pcall(LB.Build)
		LB._Kit = savedKit
		local built = okB and type(info) == "table" and typeof(info.Folder) == "Instance"
		local okI, err = true, nil
		if built then
			okI, err = pcall(inspect, info, kit.Targets)
			info.Folder:Destroy()
		end
		Config.Trove.GroupId = savedGid
		if MK then
			MK.Stats, MK.Last = savedStats, savedLast
		end
		live.Name = "NimbusLobby"
		T.check(built, label .. ": LobbyBuilder.Build() ran", tostring(info))
		T.check(okI, label .. ": the checks ran", tostring(err))
	end

	-- no board: no Sign model, nothing that asks for its mesh; the rest of the chest is whole
	local function noBoard(label, info, requests)
		local stall = info and info.Shop and info.Shop.ItemShop
		local model = stall and stall.Model
		if not T.check(model ~= nil and model.Name == "SkyTrove", label .. ": (setup) the Sky Trove") then
			return
		end
		local asks = {}
		for _, d in ipairs(model:GetDescendants()) do
			if tostring(d:GetAttribute("ML_DressKey")):find("^prop_trove_sign") then
				asks[#asks + 1] = d:GetFullName()
			end
		end
		for _, r in ipairs(requests or {}) do
			if tostring(r.Key):find("^prop_trove_sign") then
				asks[#asks + 1] = "a request for " .. r.Key
			end
		end
		T.check(model:FindFirstChild("Sign") == nil and #asks == 0, label .. ": no FREE GIFT board, neither its Parts nor its mesh", tostring(model:FindFirstChild("Sign")) .. " " .. table.concat(asks, ", "))
		local soon = model:FindFirstChild("JoinSoon", true)
		T.check(model:FindFirstChild("Body") ~= nil and stall.Lid ~= nil and stall.Lid.Parent == model and stall.Lid.PrimaryPart ~= nil and stall.PromptPart ~= nil and stall.PromptPart.Parent == model
			and model.PrimaryPart ~= nil and model:FindFirstChild("TroveGlow") ~= nil and soon ~= nil and soon.Text == "Group rewards coming soon!",
			label .. ": ...the chest, its lid, light, prompt and \"coming soon\" sign stand without it")
	end

	-- the board of a lobby built with a group
	local function boardChecks(info)
		local Config = K.config()
		local stall = info.Shop and info.Shop.ItemShop
		local model = stall and stall.Model
		local body, lid, sign = model and model:FindFirstChild("Body"), model and model:FindFirstChild("Lid"), model and model:FindFirstChild("Sign")
		local hinge = lid and lid:FindFirstChild("Hinge")
		if not T.check(body and lid and sign and hinge and stall.PromptPart, "trove sign: (setup) the Sky Trove's Body, Lid, Sign and PromptPart") then
			return
		end
		local chestCF = body:FindFirstChild("Core").CFrame * CFrame.new(0, -2.6, 0)
		local signCF = sign:FindFirstChild("Footing").CFrame * CFrame.new(0, -0.15, 0)
		local dressed = meshFrame(sign)
		-- (smoke.py --mesh ships fixture keys only: the trove's are missing there and the Parts stand undressed)
		local fixtures = os and os.getenv and os.getenv("NC_MESH_FIXTURES") == "1"
		T.check(fixtures and dressed == nil or sign:GetAttribute("ML_DressKey") == "prop_trove_sign" and dressed ~= nil and (dressed.Position - signCF.Position).Magnitude < 0.01
			and dressed.LookVector:Dot(signCF.LookVector) > 0.9999, "trove sign: the board's mesh stands where its Part stand-in does", tostring(dressed))

		-- what the board must keep clear of: the chest and the lid's whole swing, Parts and meshes, High and Low
		local hingeAt = CFrame.new(chestCF:PointToObjectSpace(hinge.Position))
		local function swing(boxes) -- boxes in the hinge's frame -> one box in the chest's
			local all = {}
			for deg = REST, OPEN, 2 do
				for _, b in ipairs(boxes) do
					all[#all + 1] = { chestCF * hingeAt * CFrame.Angles(math.rad(deg), 0, 0) * b[1], b[2] }
				end
			end
			return boxRound(chestCF, all)
		end
		local slabs = {}
		for _, b in ipairs(visibleBoxes(lid)) do
			slabs[#slabs + 1] = { hinge.CFrame:Inverse() * b[1], b[2] }
		end
		local chest = { { "the chest's Parts", boxRound(chestCF, visibleBoxes(body)) }, { "the lid's Parts swung open", swing(slabs) } }
		local boards = { { "its Parts", boxRound(signCF, visibleBoxes(sign)) } }
		for _, key in ipairs({ "prop_trove_body", "prop_trove_body_low", "prop_trove_lid", "prop_trove_lid_low", "prop_trove_sign", "prop_trove_sign_low" }) do
			local b = boundsOf(key)
			if T.check(b ~= nil, "trove sign: (setup) the manifest of " .. key) then
				if key:find("_lid", 1, true) then
					local lo, hi = Vector3.new(b.Min[1], b.Min[2], b.Min[3]), Vector3.new(b.Max[1], b.Max[2], b.Max[3])
					chest[#chest + 1] = { key .. " swung open", swing({ { CFrame.new((lo + hi) / 2), (hi - lo) / 2 } }) }
				elseif key:find("_body", 1, true) then
					chest[#chest + 1] = { key, flatBox(chestCF, b.Min, b.Max) }
				else
					boards[#boards + 1] = { key, flatBox(signCF, b.Min, b.Max) }
				end
			end
		end

		-- the rest of the lobby: every part that rises out of the lawn within the board's height, and the path's cells
		local lobby = workspace:FindFirstChild("NimbusLobby")
		local ground = signCF.Position.Y
		local others, cells = {}, {}
		for _, p in ipairs(lobby and lobby:GetDescendants() or {}) do
			if p:IsA("BasePart") and not p:IsDescendantOf(model) and (p.Transparency < 1 or p.CanCollide) then
				local reach = p.Size.Magnitude / 2
				if flat(p.Position - signCF.Position).Magnitude < reach + 12 then
					local world = boxRound(CFrame.new(p.Position), { { p.CFrame, p.Size / 2 } })
					if p:FindFirstAncestor("Paths") or p:FindFirstAncestor("PathBorders") then
						cells[#cells + 1] = world
					elseif p.Position.Y + world.y1 > ground + 0.7 and p.Position.Y + world.y0 < ground + 5.25 then
						others[#others + 1] = { p, world }
					end
				end
			end
		end
		T.check(#cells > 0, "trove sign: (setup) the west walk's cells beside the board", fmt("%d cells, %d parts near", #cells, #others))

		local o = Config.Lobby.Origin
		local wa = math.rad(((Config.Lobby.GateFacing or 90) + 90) % 360) -- the west cross walk (as smoke_lobby_shop_world)
		local ux, uz = math.cos(wa), math.sin(wa)
		local pp = stall.PromptPart
		local prompt = boxRound(pp.CFrame, { { pp.CFrame, pp.Size / 2 } })
		for _, b in ipairs(boards) do
			local label = "trove sign: the board (" .. b[1] .. ")"
			local tight, least = {}, math.huge
			for _, c in ipairs(chest) do
				local g = gapOf(b[2], c[2])
				least = math.min(least, g)
				if g < NEED.Chest then
					tight[#tight + 1] = fmt("%s %.2f", c[1], g)
				end
			end
			T.check(#tight == 0, fmt("%s stands >= %.2f stud clear of the chest and of the lid's whole swing", label, NEED.Chest), table.concat(tight, "; "))
			local gp = gapOf(b[2], prompt)
			T.check(gp >= NEED.Prompt, fmt("%s stands >= %.2f stud clear of the prompt's part", label, NEED.Prompt), fmt("%.2f", gp))
			local walk, cell = math.huge, math.huge
			for _, c in ipairs(cornersOf(b[2])) do
				walk = math.min(walk, math.abs(-(c[1] - o.X) * uz + (c[2] - o.Z) * ux) - NEED.WalkHalf)
			end
			for _, w in ipairs(cells) do
				cell = math.min(cell, gapOf(b[2], w))
			end
			T.check(walk >= NEED.Walk and cell >= NEED.Walk, fmt("%s stands >= %.1f stud off the west walk and every path cell", label, NEED.Walk), fmt("%.2f / %.2f", walk, cell))
			local near, nearest = math.huge, nil
			for _, e in ipairs(others) do
				local g = gapOf(b[2], e[2])
				if g < near then
					near, nearest = g, e[1]
				end
			end
			T.check(near >= NEED.Other, fmt("%s stands >= %.2f stud off everything else in the lobby", label, NEED.Other), fmt("%.2f to %s", near, nearest and nearest:GetFullName() or "-"))
			T.info(fmt("*trove sign (%s): chest + lid %.2f, prompt part %.2f, walk %.2f, path cell %.2f, nearest other %.2f (%s)", b[1], least, gp, walk, cell, near, nearest and nearest:GetFullName() or "none within 12"))
		end
		for i, s in ipairs(info.NpcSpots or {}) do
			local d = flat(s.Position - signCF.Position).Magnitude
			T.check(d >= NEED.Npc, fmt("trove sign: NPC spot %d is >= %d studs off the board", i, NEED.Npc), fmt("%.1f", d))
		end
		-- it reads from the walk: its front looks at the walk's centre line (within 30 degrees) from reading distance, away
		-- from the chest
		local along = (signCF.Position.X - o.X) * ux + (signCF.Position.Z - o.Z) * uz
		local toWalk = flat(Vector3.new(o.X + ux * along, 0, o.Z + uz * along) - signCF.Position)
		local dot = signCF.LookVector:Dot(toWalk.Unit)
		T.check(dot >= math.cos(math.rad(30)) and toWalk.Magnitude <= NEED.Reach, "trove sign: its front faces the west walk, in reading distance",
			fmt("dot %.2f, %.1f studs", dot, toWalk.Magnitude))
		T.check(signCF.LookVector:Dot(flat(signCF.Position - chestCF.Position).Unit) > 0.3, "trove sign: its front looks away from the chest")
		local where = chestCF:PointToObjectSpace(signCF.Position)
		T.info(fmt("*trove sign: at chest-local (%.2f, %.2f), looking %s", where.X, where.Z, tostring(chestCF:VectorToObjectSpace(signCF.LookVector))))
		if AUDIT then
			propScan()
		end
	end

	S.hc_pb1_trove_sign = guarded("hc_pb1_trove_sign", function()
		local Config = K.config()
		if not T.check(Config.Trove ~= nil and Config.Trove.GroupId == 0, "trove sign: (setup) no group yet as shipped") then
			return
		end
		noBoard("trove sign, GroupId 0 (the booted lobby)", K.W and K.W.lobbyInfo, nil)
		rebuild("trove sign, GroupId missing", nil, function(info, requests)
			noBoard("trove sign, GroupId missing", info, requests)
		end)
		rebuild("trove sign, GroupId 777", 777, boardChecks)
		K.flushErrors("hc_pb1_trove_sign")
	end)

	S.hc_pb1_trove_lid = guarded("hc_pb1_trove_lid", function()
		local info = K.W and K.W.lobbyInfo
		local model = info and info.Shop and info.Shop.ItemShop and info.Shop.ItemShop.Model
		local body, lid = model and model:FindFirstChild("Body"), model and model:FindFirstChild("Lid")
		local hinge, core, glow = lid and lid.PrimaryPart, body and body:FindFirstChild("Core"), model and model:FindFirstChild("TroveGlow")
		local slab, plate, bed = lid and lid:FindFirstChild("Slab"), lid and lid:FindFirstChild("PlateAnchor"), body and body:FindFirstChild("Treasure")
		if not T.check(hinge and core and glow and slab and plate and bed, "trove lid: (setup) the chest's Core and Treasure, the lid's hinge, Slab and PlateAnchor, TroveGlow") then
			return
		end
		local chestCF = core.CFrame * CFrame.new(0, -2.6, 0)
		local shut = hinge.CFrame * CFrame.Angles(-math.rad(REST), 0, 0) -- (TroveController: LidBase, then base * Angles(deg))
		T.check(shut.UpVector:Dot(chestCF.UpVector) > 0.99999 and shut.LookVector:Dot(chestCF.LookVector) > 0.99999, "trove lid: it rests open 18 degrees (the client's swing starts there)")
		-- the mesh: what the client puts at the lid's pivot x the tag's offset, turned as TroveController turns it
		local dressed = meshFrame(lid)
		local fixtures = os and os.getenv and os.getenv("NC_MESH_FIXTURES") == "1"
		T.check(fixtures or (dressed ~= nil and lid:GetAttribute("ML_DressKey") == "prop_trove_lid"), "trove lid: (setup) the lid asks for its mesh", tostring(lid:GetAttribute("ML_DressKey")))
		local offset = hinge.CFrame:Inverse() * (dressed or hinge.CFrame)
		for _, low in ipairs({ "", "_low" }) do
			local okM, man = pcall(require, Mock.GetPath(ROOTS.shared .. "/MeshManifests/prop_trove_body" .. low))
			local at = okM and man.Attachments and man.Attachments.LidHinge and man.Attachments.LidHinge.Pos
			local lb = boundsOf("prop_trove_lid" .. low)
			if T.check(at ~= nil and lb ~= nil, "trove lid: (setup) the published manifests of prop_trove_body" .. low .. " (LidHinge) and prop_trove_lid" .. low) then
				local want, worst = Vector3.new(at[1], at[2], at[3]), 0
				for deg = 0, OPEN + 6, 2 do -- (76: the swing's overshoot)
					worst = math.max(worst, (chestCF:PointToObjectSpace((shut * CFrame.Angles(math.rad(deg), 0, 0) * offset).Position) - want).Magnitude)
				end
				T.check(worst <= 0.02, fmt("trove lid: the mesh lid%s turns on the mesh chest's own hinge (%.2f, %.2f, %.2f) at rest and all the way open: no gap", low, at[1], at[2], at[3]), fmt("%.2f studs off", worst))
				T.check(math.abs(lb.Min[2]) < 0.01 and math.abs(lb.Max[3]) < 0.01, "trove lid: ...(the lid mesh" .. low .. " is built shut, its back bottom edge on that hinge)")
				local rest = hinge.CFrame * offset
				-- the light and the sparkles: over the treasure, under the lid, on the mesh and on the Parts
				local g = rest:PointToObjectSpace(glow.Position)
				T.check(g.Y < -0.2 and g.Z < lb.Max[3] and g.Z > lb.Min[3] and chestCF:PointToObjectSpace(glow.Position).Y > want.Y, "trove lid: the glow sits in the mesh's gap" .. low .. " (over the chest's rim, under the lid)", fmt("%.2f under the lid", -g.Y))
				-- the name plate's anchor over the lid, not in it
				local p = rest:PointToObjectSpace(plate.Position)
				T.check(p.Y >= lb.Max[2] - 0.01 and p.Y <= lb.Max[2] + 0.6, "trove lid: the name plate's anchor rides on the mesh lid" .. low, fmt("%.2f over its top", p.Y - lb.Max[2]))
				-- the lid's only collider (the Slab) at the lid that shows
				local c = boxRound(rest, { { slab.CFrame, slab.Size / 2 } })
				local out = math.max(lb.Min[1] - c.x0, c.x1 - lb.Max[1], c.y1 - lb.Max[2], lb.Min[2] - c.y0, lb.Min[3] - c.z0, c.z1 - lb.Max[3])
				T.check(out <= 0.4, "trove lid: the lid's collider lies in the mesh lid" .. low .. " (<= 0.4 stud past it)", fmt("%.2f", out))
				T.info(fmt("*trove lid%s: hinge %.3f off, glow %.2f under the lid, plate %.2f over it, collider %.2f past it", low, worst, -g.Y, p.Y - lb.Max[2], out))
			end
		end
		-- the Parts: the Slab closes on the chest's top, and the swing never drives a lid part deeper into the chest than it rests
		local top = chestCF:PointToObjectSpace(core.Position).Y + core.Size.Y / 2
		local edge = chestCF:PointToObjectSpace((slab.CFrame * CFrame.new(0, -slab.Size.Y / 2, 3.05)).Position) -- the Slab's back bottom edge, on the old hinge line
		T.check(math.abs(edge.Y - top) <= 0.02 and math.abs(edge.Z - 3) <= 0.02, "trove lid: the Part lid's back edge rests on the Part chest's back top edge", fmt("y %.2f of %.2f, z %.2f", edge.Y, top, edge.Z))
		local solids, moving = {}, {}
		for _, b in ipairs(visibleBoxes(body)) do
			solids[#solids + 1] = { b[1]:Inverse(), b[2] }
		end
		for _, b in ipairs(visibleBoxes(lid)) do
			moving[#moving + 1] = { hinge.CFrame:Inverse() * b[1], b[2] }
		end
		local function deepest(deg)
			local deep = 0
			for _, m in ipairs(moving) do
				local cf = shut * CFrame.Angles(math.rad(deg), 0, 0) * m[1]
				for ix = -2, 2 do
					for iy = -1, 1 do
						for iz = -4, 4 do
							local w = (cf * CFrame.new(ix / 2 * m[2].X, iy * m[2].Y, iz / 4 * m[2].Z)).Position
							for _, b in ipairs(solids) do
								local q = b[1] * w
								deep = math.max(deep, math.min(b[2].X - math.abs(q.X), b[2].Y - math.abs(q.Y), b[2].Z - math.abs(q.Z)))
							end
						end
					end
				end
			end
			return deep
		end
		local rest, open = deepest(REST), 0
		for deg = REST, OPEN + 6, 4 do
			open = math.max(open, deepest(deg))
		end
		T.check(open <= math.max(rest, 0.05) + 0.02, "trove lid: the Part lid never swings into the Part chest", fmt("%.2f deep, %.2f at rest", open, rest))
		local over, under = glow.Position.Y - (bed.Position.Y + bed.Size.Y / 2), -(slab.CFrame:PointToObjectSpace(glow.Position).Y + slab.Size.Y / 2)
		T.check(over > 0.1 and under > 0.2, "trove lid: the glow sits in the Parts' gap too (over the Treasure, under the Slab)", fmt("%.2f over, %.2f under", over, under))
		T.info(fmt("*trove lid, Parts: deepest %.2f at rest, %.2f in the swing; the glow %.2f over the treasure, %.2f under the lid", rest, open, over, under))
		K.flushErrors("hc_pb1_trove_lid")
	end)
end

----------------------------------------------------------------------------------------------------------------------
-- client world
----------------------------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC

	S.hc_pb1_client_signs = guarded("hc_pb1_client_signs", function()
		local LocalPlayer = game:GetService("Players").LocalPlayer
		local pg = LocalPlayer.PlayerGui
		local Config = shared("Config")
		local PetCard, BC = client("UI/PetCard"), client("Controllers/BattleController")
		local PC, Vip = client("Controllers/PromptController"), client("Controllers/VipController")
		if not T.check(PetCard and BC and BC._Fx and BC._Units and PC and Vip, "client signs: (setup) PetCard, BattleController, PromptController, VipController") then
			return
		end
		local holder = Instance.new("Folder")
		holder.Name = "SmokeHcPb1_Client"
		holder.Parent = workspace
		local function anchor(name)
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.Size = name, true, Vector3.new(4, 4, 4)
			p.Parent = holder
			return p
		end
		local old = { Mock.Viewport.X, Mock.Viewport.Y }
		local title = LocalPlayer:GetAttribute(Config.Attr.Title)
		local cards, seenNames = {}, {}
		for _, size in ipairs({ { 1280, 720 }, { 844, 390 } }) do
			Mock.SetViewport(size[1], size[2])
			KC.advance(0.2)
			-- the pet tags: every mode, the stars, the bars, the lives and the EVOLVE! plank
			for _, mode in ipairs({ "Unit", "Follower" }) do
				for _, ready in ipairs({ false, true }) do
					local card = PetCard.New(anchor(mode), mode, 3, { Parent = holder, Name = "Pb1Card" .. mode })
					card:SetLevel(100, 2, ready)
					card:SetHp(0.75)
					card:SetSpecial(0.5, false)
					card:SetXp(0.35)
					if type(card.SetLives) == "function" then
						pcall(card.SetLives, card, 2, 3)
					end
					cards[#cards + 1] = card
				end
			end
			-- the prompt card
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText, prompt.ObjectText = "Upgrade", "Pet Garden $15K"
			prompt.Parent = anchor("Pb1Prompt")
			PC.Custom(prompt)
			Mock.ShowPrompt(prompt, Enum.ProximityPromptInputType.Keyboard)
			-- a hit's number and its running total, the fallback HP bar
			local target = anchor("Pb1Target")
			BC._Fx.Total({ root = target, height = 4, id = 9311 }, 176000)
			BC._Fx.Number(target, 3, "+20.6K", Color3.new(1, 1, 1))
			local unit = Instance.new("Model")
			unit.Name = "Pb1Unit"
			unit.Parent = holder
			BC._Units._AddBar({ model = unit, mine = true }, target, 4)
			-- the title tag over the player's head
			LocalPlayer:SetAttribute(Config.Attr.Title, "Creator")
			KC.advance(0.2)
			local card = PC.CardOf(prompt)
			T.check(card ~= nil, fmt("client signs: %dx%d (setup) the prompt card shows", size[1], size[2]))
			local bad, n, names = sweep(workspace)
			local bad2, n2, names2 = sweep(pg)
			for _, list in ipairs({ names, names2 }) do
				for k in pairs(list) do
					seenNames[k] = true
				end
			end
			for _, b in ipairs(bad2) do
				bad[#bad + 1] = "PlayerGui " .. b
			end
			report(fmt("client signs: %dx%d", size[1], size[2]), bad, n + n2)
			prompt:Destroy()
			KC.advance(0.2)
		end
		local gone = missing(seenNames, { "Pb1CardUnit", "Pb1CardFollower", "DamageTotal", "BattleNumber", "HpBar" })
		T.check(#gone == 0, "client signs: (setup) the client's signs are built", "missing " .. table.concat(gone, ", "))
		local list = {}
		for k in pairs(seenNames) do
			list[#list + 1] = k
		end
		table.sort(list)
		T.info("*client signs: read " .. table.concat(list, ", "))
		LocalPlayer:SetAttribute(Config.Attr.Title, title)
		for _, c in ipairs(cards) do
			c:Destroy()
		end
		holder:Destroy()
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.5)
		KC.flushErrors("hc_pb1_client_signs")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	local S = {}
	for _, name in ipairs({ "behaviour", "home", "world", "trove" }) do
		serverPart[name](S, _G.K)
	end
	return S
end
return clientScenarios()
