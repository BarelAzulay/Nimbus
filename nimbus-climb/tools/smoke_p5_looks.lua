-- smoke_p5_looks.lua: Phase 5 careui (ARCHITECTURE_V3.md "Phase 5 build contract" 3.7, 4.8, 6.6, m17; careui W3).
-- Loaded by tools/smoke.py in the server world and the client world:
--   p5looks_podium         (server) the Pet Podium draws the owner's best pet at its STORED stage: an EVOLVE rebuilds it
--                          evolved at Low (PB_Evolved == stage, PB_Detail Low) through PetCareService.Evolved / Refresh
--   client_p5looks         every careui site that draws an OWNED pet draws its stored stage, evolved at Low: the Pets grid
--                          slot (EvolvedView) and the detail card, the Index tile + detail (State.BestStage), the Team
--                          card + picker tiles, the Fusion tiles, the Food Machine / garden / Training rows and the roulette
--                          reveal of an evolved key (+ the "EVOLVED" tag, kit-b U9-2b). (Garden pets, followers, the Ring cards
--                          and battle units belong to homefx / pets / dungeonclient / battleclient and their own tests.)
--   client_p5support_power the Pets panel detail of an Economy (Support) pet shows "Battle power N" = BattleCatalog.UnitPower
--                          (its Support role), never the raw Power 2-4 (m17)
--   client_p5team3         the Pets window: 3 slots (no 4th), FIGHTER / HELPER / HELPER, "Make fighter" swaps that pet with
--                          slot 1 (BattleRequest TeamSet), only on the helpers
--   client_p5menu_tiles    the menu: a 2 x 3 grid of neon tiles (Pets, Items, Team / Index, Shop, Home) + a small row (Stats,
--                          Settings), names MenuButton_<Id> kept, every window docked by NeonKit.Dock (DockMode, right of
--                          the middle / a bottom sheet), no Backdrop anywhere
-- Deterministic: fixed pets / keys, no RNG, no reliance on other scenarios. Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"

-- every Model carrying PB_Evolved under `root` (pet viewports hold the PetBuilder clone)
local function petModels(root)
	local out = {}
	for _, d in ipairs(root and root:GetDescendants() or {}) do
		if d:IsA("Model") and d:GetAttribute("PB_Evolved") ~= nil then
			out[#out + 1] = d
		end
	end
	return out
end

local function evolvedModel(root, stage)
	for _, m in ipairs(petModels(root)) do
		if m:GetAttribute("PB_Evolved") == stage then
			return m
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local advance, mod = K.advance, K.mod

	S.p5looks_podium = guarded("p5looks_podium", function()
		local SS, DS, PC = mod("SpotService"), mod("DataService"), K.M["shared/PetCatalog"]
		if not T.check(SS and DS and type(DS.SetEvolution) == "function" and type(SS.Refresh) == "function",
			"p5looks podium: SpotService (Refresh) and DataService (SetEvolution) load") then
			return
		end
		local P = K.freshPlayers(1, "Looky")[1]
		local free = nil
		for i = 1, 16 do
			local taken = false
			for _, other in ipairs(game:GetService("Players"):GetPlayers()) do
				local sp = SS.GetSpot(other)
				if sp and sp.Index == i then
					taken = true
				end
			end
			if not taken and SS.GetSpotByIndex(i) then
				free = i
				break
			end
		end
		local ok = free and SS.Claim(P, free)
		local spot = SS.GetSpot(P)
		if not T.check(ok and spot ~= nil, "p5looks podium: the owner claims a home") then
			K.removePlayers({ P })
			return
		end
		-- one pet that can reach Evolved II (the podium shows the owner's best pet)
		local petId = nil
		for _, def in ipairs(PC.ListByRarity("Legendary")) do
			if not def.EventOnly and (PC.MaxEvolution(def) or 0) >= 2 then
				petId = def.Id
				break
			end
		end
		local entry = DS.GetEntry and DS.GetEntry(P)
		local profile = (entry and entry.Profile) or (DS.GetProfile and DS.GetProfile(P))
		if not T.check(petId and profile, "p5looks podium: a Legendary pet with two evolutions and a loaded profile") then
			K.removePlayers({ P })
			return
		end
		profile.Pets[petId] = 1
		profile.PetLevels = profile.PetLevels or {}
		profile.PetLevels[petId] = { Level = 100, Xp = 0 }
		DS.MarkDirty(P)
		SS.Refresh(P)
		advance(1.2)
		local show = spot.Folder:FindFirstChild("ShowcasePet", true)
		T.check(show and (show:GetAttribute("PB_Evolved") or 0) == 0, "p5looks podium: a plain pet stands on the podium (PB_Evolved 0)",
			show and tostring(show:GetAttribute("PB_Evolved")) or "no pet")
		for stage = 1, 2 do
			T.check(DS.SetEvolution(P, petId, stage), "p5looks podium: the stored stage rises to " .. stage)
			SS.Refresh(P)
			advance(1.2)
			show = spot.Folder:FindFirstChild("ShowcasePet", true)
			T.check(show and show:GetAttribute("PB_Evolved") == stage and show:GetAttribute("PB_Detail") == "Low",
				"p5looks podium: ...and the podium pet is rebuilt evolved (stage " .. stage .. ") at Low",
				show and (tostring(show:GetAttribute("PB_Evolved")) .. " " .. tostring(show:GetAttribute("PB_Detail"))) or "no pet")
		end
		K.removePlayers({ P })
		advance(0.5)
		K.flushErrors("p5looks_podium")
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
	local LocalPlayer = Players.LocalPlayer
	local function advance(seconds)
		if KC and KC.advance then
			KC.advance(seconds)
		else
			Mock.Advance(seconds)
		end
	end
	local function moduleAt(top, rest)
		local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
		if not inst then
			return nil
		end
		local ok, result = pcall(require, inst)
		return ok and type(result) == "table" and result or nil
	end
	local function pg()
		return LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end
	local function shown(obj)
		local cur = obj
		while cur and cur ~= game do
			if cur:IsA("LayerCollector") then
				if cur.Enabled == false then
					return false
				end
			elseif cur:IsA("GuiObject") and cur.Visible == false then
				return false
			end
			cur = cur.Parent
		end
		return true
	end
	local function toClient(name, ...)
		Mock.ToClient(ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild(name), ...)
	end
	local function calls(name, mark)
		local out = {}
		for i = (mark or 0) + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == name then
				out[#out + 1] = e
			end
		end
		return out
	end

	local PetCatalog = moduleAt("shared", "PetCatalog")
	local Config = moduleAt("shared", "Config")
	local BC = moduleAt("shared", "BattleCatalog")

	-- the cast (fixed ids): E1 an Epic at stage 1, L2 a Legendary at stage 2, C a plain Common, ECO an Economy pet
	local P = {}
	local function firstOf(rarity, skip, role)
		for _, def in ipairs(PetCatalog.Pets) do
			if def.Rarity == rarity and not def.EventOnly and def.Id ~= skip and (role == nil or def.Role == role) then
				return def.Id
			end
		end
		return nil
	end
	P.E1 = firstOf("Epic")
	P.L2 = nil
	for _, def in ipairs(PetCatalog.Pets) do
		if def.Rarity == "Legendary" and not def.EventOnly and (PetCatalog.MaxEvolution(def) or 0) >= 2 and not P.L2 then
			P.L2 = def.Id
		end
	end
	P.C = firstOf("Common")
	P.ECO = firstOf("Common", P.C, "Economy") or firstOf("Uncommon", nil, "Economy")

	local plot = nil
	local function sync(extra)
		local pets, levels = {}, {}
		for _, id in pairs(P) do
			pets[id] = 1
			levels[id] = { Level = 30, Xp = 10 }
		end
		levels[P.L2] = { Level = 100, Xp = 0 }
		local lobby = workspace:FindFirstChild("NimbusLobby") or Instance.new("Folder")
		lobby.Name = "NimbusLobby"
		lobby.Parent = workspace
		if not plot or not plot.Parent then
			plot = Instance.new("Folder")
			plot.Name = "Spot_11"
			plot:SetAttribute("SpotIndex", 11)
			plot.Parent = lobby
		end
		plot:SetAttribute("IncomePerSecond", 40)
		plot:SetAttribute("GardenSlots", 4)
		plot:SetAttribute("BerryCap", 3000)
		LocalPlayer:SetAttribute(Config.Attr.SpotIndex, 11)
		LocalPlayer:SetAttribute(Config.Attr.Berries or "Berries", 2000)
		LocalPlayer:SetAttribute(Config.Attr.InMatch, false)
		local snap = {
			Tokens = 900, Pets = pets, Equipped = { P.C }, Items = {}, Discovered = pets, IndexClaimed = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = { MaxHealth = 0, TokenBonus = 0, StaminaRegen = 0, CheckpointHeal = 0 },
			Tutorial = { Step = 99, Done = true, Gifted = true }, Cash = 500000, Gems = 50, Berries = 2000,
			Home = { Level = 25, Prestige = 1, Stations = { Garden = 3, Press1 = 13, Kitchen = 2, Gym = 2, Vault = 1, House = 2, FusionMachine = 1 },
				Garden = { P.E1, P.L2, "", "" }, Gym = {} },
			PetLevels = levels,
			PetGrowth = { [P.E1] = { Evo = 1 }, [P.L2] = { Evo = 2 } },
			Teams = { Presets = { { P.C, P.E1, P.L2 }, {}, {} }, Active = 1, Slots = 3 },
		}
		for k, v in pairs(extra or {}) do
			snap[k] = v
		end
		toClient("ProfileSync", snap)
		advance(0.5)
		return snap
	end

	local function mods()
		local M = KC and KC.M or {}
		return M.MenuController or moduleAt("client", "Controllers/MenuController"),
			M.CareController or moduleAt("client", "Controllers/CareController"),
			M.IndexController or moduleAt("client", "Controllers/IndexController"),
			M.FusionController or moduleAt("client", "Controllers/FusionController")
	end
	local function closeAll()
		local MC, CC, IC, FC = mods()
		for _, m in ipairs({ MC, CC, IC, FC }) do
			if m and type(m.Close) == "function" then
				pcall(m.Close)
			end
		end
		advance(0.4)
	end
	local function lowAt(m, stage)
		return m ~= nil and m:GetAttribute("PB_Evolved") == stage and m:GetAttribute("PB_Detail") == "Low"
	end

	------------------------------------------------------------------------------------------------
	S.client_p5looks = guarded("client_p5looks", function()
		local MC, CC, IC, FC = mods()
		if not T.check(MC and CC and P.E1 and P.L2 and P.C, "p5looks: MenuController, CareController and the cast load") then
			return
		end
		Mock.SetViewport(1920, 1080)
		closeAll()
		sync()
		local State = moduleAt("client", "State")
		T.check(State.PetStage(P.E1) == 1 and State.PetStage(P.L2) == 2 and State.PetStage(P.C) == 0 and State.BestStage(P.L2) == 2,
			"p5looks: State.PetStage / BestStage read the stored stages (1, 2, 0)")
		-- the Pets grid + detail
		MC.Open("Pets", { Key = P.L2 })
		advance(2.5)
		local inv = pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets")
		local s1, s2, s0 = find(inv, "Card_" .. P.E1), find(inv, "Card_" .. P.L2), find(inv, "Card_" .. P.C)
		T.check(lowAt(evolvedModel(s1 and find(s1, "EvolvedView"), 1), 1) and lowAt(evolvedModel(s2 and find(s2, "EvolvedView"), 2), 2),
			"p5looks pets: the cards of evolved keys draw the evolved form at Low (stage 1, stage 2)")
		T.check(s0 and find(s0, "EvolvedView") == nil and evolvedModel(s0, 1) == nil and evolvedModel(s0, 2) == nil, "p5looks pets: ...a plain key keeps its normal model")
		local cnt = s1 and find(s1, "Count")
		T.check(not (cnt and shown(cnt) and cnt.Text == "x1"), "p5looks pets: an evolved single copy shows no 'x1' (like a plain one)", cnt and cnt.Text or "")
		local holder = find(find(inv, "Detail"), "Picture")
		T.check(lowAt(evolvedModel(holder, 2), 2), "p5looks pets: the detail card draws the selected pet's stage (2, Low)")
		closeAll()
		-- the Index (BestStage)
		if IC and IC.Open then
			local def = PetCatalog.Get(P.L2)
			IC.Open(def.Rarity)
			advance(2.5)
			local ig = pg():FindFirstChild("NimbusIndex")
			T.check(lowAt(evolvedModel(ig, 2), 2), "p5looks index: the tile / detail of a pet draws its best owned stage (BestStage 2, Low)")
			closeAll()
		end
		-- the Team card + picker tiles
		MC.Open("Team", {})
		advance(2.5)
		local tw = pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets")
		local card3 = tw and find(tw, "Slot3")
		T.check(lowAt(evolvedModel(card3, 2), 2), "p5looks team: the slot card draws the evolved pet at Low")
		local tile = tw and find(tw, "Card_" .. P.E1)
		T.check(lowAt(evolvedModel(tile, 1), 1), "p5looks team: ...and its card")
		closeAll()
		-- the Fusion pet picker (gui-redo Task 11: the left grid is gone; the shared picker sheet lists the pets)
		if FC and FC.Open then
			FC.Open("Upgrade", {})
			advance(0.4)
			local fg = pg():FindFirstChild("NimbusFusion")
			local sheet = pg():FindFirstChild("NimbusPetPicker")
			local function sheetShown()
				local w = sheet and sheet:FindFirstChild("Window_PetPicker")
				return w ~= nil and shown(w)
			end
			if not sheetShown() and FC.Select then
				-- (a pet still picked from an earlier scene: empty the stack, then tap it)
				FC.Select(nil)
				Mock.Click(find(fg, "Stack"))
			end
			advance(2.5)
			sheet = pg():FindFirstChild("NimbusPetPicker")
			local c1, c2 = sheet and find(sheet, "Card_" .. P.E1), sheet and find(sheet, "Card_" .. P.L2)
			T.check(sheetShown() and evolvedModel(c1, 1) ~= nil and evolvedModel(c2, 2) ~= nil,
				"p5looks fusion: the pet picker's cards draw the copies' stages (1 and 2)")
			closeAll()
		end
		-- the care rows (Food Machine, garden picker)
		for _, mode in ipairs({ "Feed", "Garden" }) do
			CC.Open(mode, { Slot = 3 })
			advance(2.5)
			local cw = pg():FindFirstChild("NimbusCare")
			T.check(lowAt(evolvedModel(cw, 1), 1) and lowAt(evolvedModel(cw, 2), 2), "p5looks care: the " .. mode .. " rows draw the evolved pets at Low")
			closeAll()
		end
		-- the Training Place (gui-redo Task 7: TrainController's window): the big pet card draws the selected pet's stage
		local TCtl = (KC and KC.M and KC.M.TrainController) or moduleAt("client", "Controllers/TrainController")
		CC.Open("Train", { Key = P.L2 })
		advance(2.5)
		local tg = pg():FindFirstChild("NimbusTrain")
		local petCard = tg and find(tg, "PetCard")
		T.check(lowAt(evolvedModel(petCard, 2), 2), "p5looks train: the big pet card draws the selected stage-2 pet at Low")
		if TCtl and TCtl.Select then
			TCtl.Select(P.E1)
			advance(1.5)
		end
		T.check(lowAt(evolvedModel(petCard, 1), 1) and evolvedModel(petCard, 2) == nil, "p5looks train: ...and a stage-1 pet at stage 1 once selected (the other parked)")
		closeAll()
		-- the roulette reveal of an evolved key: its stage + the gold ribbon (lobby-shop Task 22: the old-shape result plays
		-- through EggStage, whose reveal lives in NimbusHatch)
		toClient("RouletteResult", { Ok = true, PetId = P.E1, IsNew = false, Count = 2 })
		local ribbon = nil
		for _ = 1, 30 do
			advance(0.5)
			ribbon = find(pg():FindFirstChild("NimbusHatch"), "EvolvedRibbon")
			if ribbon then
				break
			end
		end
		-- (kit-b U9-2b: a navy kit B tag in capitals)
		T.check(ribbon and shown(ribbon) and find(ribbon, "Text") and find(ribbon, "Text").Text:find("EVOLVED", 1, true),
			"p5looks reveal: rolling a copy of an evolved key shows the 'EVOLVED' tag")
		T.check(lowAt(evolvedModel(ribbon and ribbon.Parent, 1), 1), "p5looks reveal: ...and the evolved model (stage 1, Low)")
		closeAll()
		advance(1)
		KC.flushErrors("client_p5looks")
	end)

	------------------------------------------------------------------------------------------------
	S.client_p5support_power = guarded("client_p5support_power", function()
		local MC = mods()
		local def = P.ECO and PetCatalog.Get(P.ECO)
		if not T.check(MC and def and BC and type(BC.UnitPower) == "function", "p5support: an Economy pet and BattleCatalog.UnitPower") then
			return
		end
		closeAll()
		sync()
		MC.Open("Pets", { Key = P.ECO })
		advance(2)
		local inv = pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets")
		local row = find(inv, "Row_Power")
		local label = row and find(row, "Label").Text or ""
		local text = row and find(row, "Value").Text or ""
		local want = BC.UnitPower({ Def = def, Key = P.ECO, Level = 30, Tier = "Normal", Evo = 0 })
		T.check(label == "Battle power", "p5support: the detail shows 'Battle power' (not the raw Power)", label)
		local n = tonumber((text:gsub(",", "")))
		T.check(n == math.floor(want + 0.5) and n ~= def.Stats.Power, "p5support: ...= BattleCatalog.UnitPower with the Support role (" .. tostring(want) .. "), never the raw Power " .. tostring(def.Stats.Power), text)
		closeAll()
		KC.flushErrors("client_p5support_power")
	end)

	------------------------------------------------------------------------------------------------
	S.client_p5team3 = guarded("client_p5team3", function()
		local MC = mods()
		closeAll()
		sync()
		MC.Open("Team", {})
		advance(2)
		local tw = pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets")
		local cards = {}
		for i = 1, 4 do
			cards[i] = tw and find(tw, "Slot" .. i)
		end
		T.check(cards[1] and cards[2] and cards[3] and cards[4] == nil, "p5team3: three slot cards, no 4th slot")
		local function roleOf(card)
			local r = card and find(card, "Tag")
			return r and r.Text or "?"
		end
		T.eq(roleOf(cards[1]) .. "," .. roleOf(cards[2]) .. "," .. roleOf(cards[3]), "FIGHTER,HELPER,HELPER", "p5team3: slot 1 is the FIGHTER, slots 2-3 HELPERs")
		Mock.Click(find(tw, "Card_" .. P.C))
		advance(0.1)
		T.check(not find(tw, "ActFighter").Visible, "p5team3: 'Make fighter' is not offered on the fighter")
		Mock.Click(find(tw, "Card_" .. P.L2))
		advance(0.1)
		local btn = find(tw, "ActFighter")
		T.check(btn and shown(btn) and btn.Text == "Make fighter", "p5team3: ...it is on the helpers, labelled 'Make fighter'")
		local mark = #Mock.RemoteLog
		Mock.Click(btn)
		advance(1.2)
		local sent = calls("BattleRequest", mark)
		local last = sent[#sent]
		local keys = last and last.args[3] or {}
		T.check(last and last.args[1] == "TeamSet" and last.args[2] == 1 and keys[1] == P.L2 and keys[2] == P.E1 and keys[3] == P.C,
			"p5team3: 'Make fighter' on slot 3 swaps it with slot 1: {C, E1, L2} -> {L2, E1, C} (BattleRequest TeamSet)",
			table.concat(keys, ","))
		-- (L2 is gardening here: a busy pet keeps its slot and the next free pet fights)
		T.eq(roleOf(cards[1]) .. "," .. roleOf(cards[3]), "HELPER,FIGHTER", "p5team3: the first free pet wears FIGHTER")
		closeAll()
		KC.flushErrors("client_p5team3")
	end)

	------------------------------------------------------------------------------------------------
	S.client_p5menu_tiles = guarded("client_p5menu_tiles", function()
		local MC, CC, IC, FC = mods()
		closeAll()
		Mock.SetViewport(1920, 1080)
		advance(0.5)
		sync()
		local menu = pg():FindFirstChild("NimbusMenu")
		local column = menu and menu:FindFirstChild("MenuColumn")
		local function btn(id)
			local e = column and (column:FindFirstChild("Entry_" .. id) or column:FindFirstChild("Gear_" .. id))
			return e and e:FindFirstChild("MenuButton_" .. id, true)
		end
		local grid = { "Pets", "Index", "Spot" }
		local okNames = true
		for _, id in ipairs(grid) do
			local b = btn(id)
			okNames = okNames and b ~= nil and b:IsA("TextButton")
		end
		T.check(okNames and btn("Stats") and btn("Settings") == nil and btn("Shop") == nil, "p5tiles: MenuButton_<Id> tiles kept (Pets, Index, Home) + Stats; no gear / Shop tile (HUD cleanup: the top-left pill)")
		local function at(id)
			local b = btn(id)
			return b and b.AbsolutePosition or Vector2.new(-1, -1)
		end
		-- bug batch 2 #1 (option A; HUD cleanup): ONE slim column, top to bottom Pets, Index, Home, Stats
		local order = { "Pets", "Index", "Spot", "Stats" }
		local oneColumn = true
		for i = 2, #order do
			local p, q = at(order[i - 1]), at(order[i])
			oneColumn = oneColumn and math.abs(q.X - p.X) < 1 and q.Y > p.Y + 40
		end
		T.check(oneColumn, "p5tiles: one column (Pets, Index, Home, Stats) top to bottom")
		local pets = btn("Pets")
		-- (hc-pcmenu, owner decision 92: round keys, 36 u = 54 px at 1080p, with their letters; were 56 px stone tiles with labels)
		T.check(pets and pets.AbsoluteSize.X == 54 and btn("Stats") and btn("Stats").AbsoluteSize.X == 54,
			"p5tiles: the round keys are 54 px on a 1080p screen (Stats too)", pets and tostring(pets.AbsoluteSize) or "")
		local cap = pets and pets:FindFirstChild("KeyTag")
		T.check(cap and cap:GetAttribute("Text") == "P", "p5tiles: ...with their letters")
		-- every window docked by the window rule, no backdrop
		local Pets = moduleAt("client", "Controllers/PetsController")
		for _, size in ipairs({ { 1920, 1080 }, { 390, 844 } }) do
			Mock.SetViewport(size[1], size[2])
			advance(0.6)
			MC.Open("Pets", {})
			advance(0.8)
			local inv = pg():FindFirstChild("NimbusPets"):FindFirstChild("Window_Pets")
			local rect, area = inv.AbsolutePosition, inv.AbsoluteSize
			T.check(math.abs(rect.X + area.X / 2 - size[1] / 2) <= 1, "p5tiles: the Pets window sits in the middle at " .. size[1] .. "x" .. size[2], tostring(rect.X))
			if size[1] > size[2] then
				T.eq(Pets.Layout(), "PC", "p5tiles: ...the PC layout at " .. size[1] .. "x" .. size[2])
			else
				T.eq(Pets.Layout(), "Phone", "p5tiles: ...the phone layout at " .. size[1] .. "x" .. size[2])
			end
			closeAll()
		end
		Mock.SetViewport(1920, 1080)
		advance(0.6)
		local backdrops, others = {}, {}
		local mine = { NimbusMenu = true, NimbusCare = true, NimbusIndex = true, NimbusFusion = true }
		for _, d in ipairs(pg():GetDescendants()) do
			if d.Name == "Backdrop" then
				local g = d:FindFirstAncestorOfClass("ScreenGui")
				if g and mine[g.Name] then
					backdrops[#backdrops + 1] = d:GetFullName()
				else
					others[#others + 1] = d:GetFullName()
				end
			end
		end
		T.check(#backdrops == 0, "p5tiles: no full-screen Backdrop in the menu / care / Index / Fusion guis", table.concat(backdrops, ", "))
		if #others > 0 then
			T.info("p5tiles: other owners' guis still carry a Backdrop (their wave): " .. table.concat(others, ", "))
		end
		-- the gear (HUD cleanup: the top-left pill's PillButton_Settings): never an error (MainMenuController's settings,
		-- or a hint until it exists)
		local errors0 = #Mock.Errors
		local bar = pg():FindFirstChild("NimbusTopBar")
		local gear = bar and bar:FindFirstChild("PillButton_Settings", true)
		if gear then
			Mock.Click(gear)
		end
		advance(0.5)
		T.check(gear ~= nil and #Mock.Errors == errors0, "p5tiles: the Settings gear opens the settings (or says they are getting ready) without errors")
		-- (hc-pins T2, known red R1) the window the gear opens is MainMenuController's, which closeAll() never closed: it stayed
		-- shown with its MouseLock hold (Dock:Window_Settings, a right hold while a window shows) and failed client_dgfix_mouse's
		-- plain lobby when that ran next. Closed here through the game's own path (MainMenuController.CloseWindows), then read
		local MMC = moduleAt("client", "Controllers/MainMenuController")
		local ML = moduleAt("client", "MouseLock")
		local okW, holder, winName = false, nil, nil
		if MMC and type(MMC.Window) == "function" then
			okW, holder, winName = pcall(MMC.Window)
		end
		if MMC and type(MMC.CloseWindows) == "function" then
			pcall(MMC.CloseWindows)
		end
		advance(0.5)
		local held = {}
		for key, n in pairs((ML and type(ML.Holds) == "function") and ML.Holds() or {}) do
			if tostring(key):find("^Dock:Window_Settings") then
				held[#held + 1] = tostring(key) .. "=" .. tostring(n)
			end
		end
		local gone = okW and holder ~= nil and (holder.Parent == nil or not shown(holder))
		T.check(ML ~= nil and gone and #held == 0, "p5tiles: the Settings window the gear opened is closed again and holds no mouse lock",
			string.format("window %s %s; Settings holds: %s", tostring(winName), holder == nil and "(none opened)" or (gone and "closed" or "still shown"),
				#held > 0 and table.concat(held, ", ") or "none"))
		closeAll()
		local _ = holders
		KC.flushErrors("client_p5menu_tiles")
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
