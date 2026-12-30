-- smoke_hc_homepads.lua: the held-calls lane `hc-homepads` (owner decisions 74 and 75, .superpowers/held-calls/WAVE_hc-homepads.md):
-- no buy plates on any home plot; the Home window builds and upgrades everything; the tutorial teaches that window; the
-- Home button glows while something can be paid. Loaded by tools/smoke.py in the server world (booted), the client world
-- and the phone world:
--   hc_hp_no_plates     (server) own and other players' plots, from a fresh home to the top and back through a prestige, a
--                       release and a claim: no Pads folder, plate, pad sign, BuyPrompt or hologram; nothing stands on the
--                       spots the plates had but the paths; the stations, the paths and the garden beds' prompts are there
--   hc_hp_buy_all       (server) HomeAction from a fresh home to the top: EVERY station at EVERY level, each at the price of
--                       the list, one level a request; poor / locked / unknown / built-to-the-top / no home are refused
--                       with their reason and cost nothing; a forged BuyPrompt buys nothing; Prestige only through its own
--                       action; afterwards the free places and the kept decor
--   hc_hp_tutorial      (server) garden, farm, food machine and training place: the target is the Home button with the
--                       right station while the Cash is there, else the way to the Cash; built ones move on; no text of the
--                       steps, hints or welcome toast names a pad
--   hc_hp_tutorial_edges (server) saved in the middle of an old pad step, already built, no pet, an empty garden, no Cash,
--                       a home lost and claimed again, a skipped tutorial: always a target or a done step, never an error
--   hc_hp_rows          (client; _phone in the phone world) the Home window over EVERY station at EVERY level along the
--                       whole way up: the row's words, price, lock reason and plank are the catalog's; the plank sends
--                       HomeAction Upgrade <id> when it can be paid (gold), nothing when not; Prestige asks first
--   hc_hp_glow          (client; _phone) the Home button's glow: on with something to pay, off without (poor, locked, no
--                       home, a match, the window open, the tutorial's arrow on it), calm (it stands still after its few
--                       steps), on the folded column's tab too; Prestige only until it was looked at
--   hc_hp_pad           (client) a gamepad: the opened window picks the plank to pay (the tutorial's row, its way out), else Go
--                       home; pressing it builds; nothing stays picked after the window
--   hc_hp_guide         (client; _phone) the arrow: on the Home button, in the window at the right row's plank whole in view,
--                       back on the button when the window is closed halfway, at the way out once it is built
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"
local fmt = string.format

-- the whole way up a home can take: buys the cheapest open entry until nothing is left; calls each(home, entry) before
-- every purchase; -> the home at the top
local function climb(TC, home, each)
	for _ = 1, 400 do
		local best = nil
		for _, e in ipairs(TC.AvailablePads(home)) do
			if not e.Locked and not e.Prestige and (not best or e.Price < best.Price) then
				best = e
			end
		end
		if not best then
			return home
		end
		if each then
			each(home, best)
		end
		home.Stations[best.StationId] = best.NextLevel
		home.Level = TC.HomeLevelOf(home)
	end
	return home
end

----------------------------------------------------------------------------------------------------
-- server half
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K
	local advance, mod = K.advance, K.mod
	local seq = 0

	local function at(key)
		local inst = K.moduleInstance(key)
		local ok, m = pcall(function()
			return inst and require(inst)
		end)
		return ok and type(m) == "table" and m or nil
	end
	local function DS()
		return mod("DataService")
	end
	local function Ty()
		return at("server/Services/TycoonService")
	end
	local function TC()
		return at("shared/TycoonCatalog")
	end
	local function TSv()
		return mod("TutorialService")
	end
	local function spots()
		return (K.W.lobbyInfo and K.W.lobbyInfo.Spots) or {}
	end
	local function join(prefix)
		seq = seq + 1
		local p = Mock.AddPlayer(prefix .. seq, 987400 + seq)
		advance(1)
		return p
	end
	local function leave(p)
		if p and p.Parent then
			Mock.RemovePlayer(p)
		end
		advance(0.6)
	end
	local function promptIn(folder, name)
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == name then
				return d
			end
		end
		return nil
	end
	local function claim(p)
		local SS = mod("SpotService")
		for i = 1, #spots() do
			if SS.GetOwner(i) == nil then
				local gate = SS.GateCFrame(spots()[i])
				if gate and p.Character then
					Mock.Teleport(p, gate * CFrame.new(0, 3, -5))
				end
				local prompt = promptIn(spots()[i].Folder, "ClaimPrompt")
				if prompt then
					Mock.Trigger(prompt, p)
				end
				advance(0.8)
				return SS.GetSpot(p) and i or nil
			end
		end
		return nil
	end
	local function action(p, ...)
		Mock.FromClient(K.remoteFolder():FindFirstChild("HomeAction"), p, ...)
	end
	local function level(p, id)
		local home = Ty().GetHome(p)
		return home and home.Stations and home.Stations[id] or 0
	end
	local function cash(p)
		return DS().GetCash(p)
	end
	local function setCash(p, n)
		local have = cash(p)
		if have > n then
			DS().SpendCash(p, have - n)
		elseif have < n then
			DS().AddCash(p, n - have)
		end
	end
	local function toasts(p, from)
		local out = {}
		for i = from + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.remote == "Notify" and e.kind == "client" and e.userId == p.UserId then
				out[#out + 1] = tostring(e.args[1])
			end
		end
		return out
	end
	local function setHome(p, fn)
		DS().MutateHome(p, function(home)
			fn(home)
			home.Level = TC().HomeLevelOf(home)
			return true
		end)
		advance(1.3)
	end

	-- every trace of a plate on plot `index`, and anything that stands where a plate stood
	local PLATE = { "^Pads$", "^Pad_", "^PadSign$", "^BuyPrompt$", "^Ghost_", "^PadBase$" }
	local function plates(index)
		local out = {}
		for _, d in ipairs(spots()[index].Folder:GetDescendants()) do
			for _, pat in ipairs(PLATE) do
				if d.Name:find(pat) then
					out[#out + 1] = d.Name
				end
			end
		end
		return out
	end
	local function onOldSpots(index)
		local out = {}
		local info = spots()[index]
		local home = info.Folder:FindFirstChild("Home")
		local cat = TC()
		local list = {}
		for _, def in ipairs(cat.Stations) do
			list[#list + 1] = { def.Id, def.Slot.Pad }
		end
		list[#list + 1] = { "Prestige", cat.PrestigePad.Slot.Pad }
		for _, e in ipairs(list) do
			local at0 = (info.PlotCFrame * e[2]).Position
			for _, d in ipairs(home and home:GetDescendants() or {}) do
				if d:IsA("BasePart") and d.Transparency < 1 and not d:FindFirstAncestor("Paths") then
					local rel = d.CFrame:PointToObjectSpace(Vector3.new(at0.X, d.Position.Y, at0.Z))
					local top = d.Position.Y + d.Size.Y / 2 - at0.Y
					if math.abs(rel.X) < d.Size.X / 2 and math.abs(rel.Z) < d.Size.Z / 2 and top > 0.05 and d.Position.Y - d.Size.Y / 2 - at0.Y < 3 then
						local station = d
						while station and not station.Name:find("^Station_") and station ~= home do
							station = station.Parent
						end
						out[#out + 1] = e[1] .. ": " .. (station and station.Name or "?") .. "/" .. d.Name
					end
				end
			end
		end
		return out
	end

	S.hc_hp_no_plates = guarded("hc_hp_no_plates", function()
		if not K.needBoot() then
			return
		end
		local a, b = join("PlateA"), join("PlateB")
		local ia, ib = claim(a), claim(b)
		if not T.check(ia and ib and ia ~= ib, "no plates: (setup) two players own a home each") then
			return
		end
		local function look(when)
			for _, e in ipairs({ { ia, "the own plot" }, { ib, "the other player's plot" } }) do
				local left = plates(e[1])
				T.check(#left == 0, fmt("no plates: %s, %s: no plate, sign, prompt or hologram", when, e[2]), #left .. ": " .. table.concat(left, ", ", 1, math.min(6, #left)))
				local stand = onOldSpots(e[1])
				T.check(#stand == 0, fmt("no plates: %s, %s: only the lawn and the paths where the plates were", when, e[2]), table.concat(stand, "; ", 1, math.min(6, #stand)))
			end
		end
		look("a fresh home")
		setHome(a, function(h)
			for id, lv in pairs({ Garden = 1, Press1 = 6, Kitchen = 1, House = 1 }) do
				h.Stations[id] = lv
			end
		end)
		look("a small home")
		local folder = spots()[ia].Folder:FindFirstChild("Home")
		local beds = 0
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == "GardenSpotPrompt" and d.Enabled then
				beds = beds + 1
			end
		end
		T.check(folder:FindFirstChild("Station_Garden") and folder:FindFirstChild("Station_Press1") and folder:FindFirstChild("Station_Kitchen")
			and folder:FindFirstChild("Paths") and beds == 3, "no plates: the stations, the paths and the 3 open beds' prompts stay", tostring(beds))
		setHome(a, function(h)
			climb(TC(), h)
		end)
		setHome(b, function(h)
			climb(TC(), h)
		end)
		look("a finished home")
		T.check(Ty().Prestige(a) == true, "no plates: (setup) the finished home prestiges")
		advance(1.3)
		look("after a prestige")
		leave(b)
		T.eq(#plates(ib), 0, "no plates: a plot its owner left has none")
		local c = join("PlateC")
		local ic = claim(c)
		T.check(ic ~= nil and #plates(ic) == 0, "no plates: nor the next owner's")
		leave(c)
		leave(a)
	end)

	S.hc_hp_buy_all = guarded("hc_hp_buy_all", function()
		if not K.needBoot() then
			return
		end
		local cat = TC()
		local p = join("Buyer")
		local mark = #Mock.RemoteLog
		action(p, "Upgrade", "Garden")
		advance(0.6)
		T.check(level(p, "Garden") == 0 and table.concat(toasts(p, mark), "|"):find("Claim a home first", 1, true) ~= nil, "buy all: without a home nothing is built, and the player is told why",
			table.concat(toasts(p, mark), " | "))
		local index = claim(p)
		if not T.check(index ~= nil, "buy all: (setup) a home") then
			return
		end
		setCash(p, 0)
		-- the free garden first; what is not open yet is refused with a reason
		mark = #Mock.RemoteLog
		action(p, "Upgrade", "Kitchen")
		advance(0.6)
		T.check(level(p, "Kitchen") == 0 and #toasts(p, mark) >= 1, "buy all: the Food Machine before the farm is refused, with a reason", table.concat(toasts(p, mark), " | "))
		action(p, "Upgrade", "Garden")
		advance(0.6)
		T.eq(level(p, "Garden"), 1, "buy all: the free Pet Garden with no Cash at all")
		-- every level of every station, one request each, each at its price
		local seen, bad, poor = { ["Garden:1"] = true }, {}, 0
		climb(cat, { Stations = { Garden = 1 }, Prestige = 0 }, function(_, e)
			local id, want = e.StationId, e.NextLevel
			-- one short: refused, nothing taken
			if e.Price > 0 then
				setCash(p, e.Price - 1)
				local before = cash(p)
				action(p, "Upgrade", id)
				advance(0.55)
				if level(p, id) ~= want - 1 or cash(p) < before then
					bad[#bad + 1] = id .. " L" .. want .. " built for too little"
				end
				poor = poor + 1
			end
			setCash(p, e.Price)
			action(p, "Upgrade", id)
			advance(0.55)
			-- (Cash that pets make comes in only with pets in the garden: none here)
			if level(p, id) ~= want or cash(p) ~= 0 then
				bad[#bad + 1] = fmt("%s L%d: level %d, cash %s", id, want, level(p, id), tostring(cash(p)))
			end
			seen[id .. ":" .. want] = true
		end)
		T.check(#bad == 0, "buy all: every request built exactly one level at exactly its price, and one Cash short built nothing", #bad .. ": " .. table.concat(bad, "; ", 1, math.min(6, #bad)))
		local missing, total = {}, 0
		for _, def in ipairs(cat.Stations) do
			for lv = 1, def.MaxLevel do
				if not def.Requires.Prestige then
					total = total + 1
					if not seen[def.Id .. ":" .. lv] then
						missing[#missing + 1] = def.Id .. " L" .. lv
					end
				end
			end
		end
		T.check(#missing == 0, fmt("buy all: all %d levels of the stations open before a prestige were bought (%d refused one short)", total, poor), table.concat(missing, ", "))
		-- at the top, junk, a forged plate
		setCash(p, 9000000)
		local before = cash(p)
		for _, arg in ipairs({ "Garden", "Prestige", "Nope", "FusionMachine", "", 5 }) do
			action(p, "Upgrade", arg)
			advance(0.55)
		end
		T.check(cash(p) == before and level(p, "Garden") == 8 and level(p, "FusionMachine") == 0 and (Ty().GetHome(p).Prestige or 0) == 0,
			"buy all: a finished station, Prestige as a station, an unknown one, a locked one and junk cost nothing and change nothing")
		do
			setHome(p, function(h)
				h.Stations.DecorFence = 1
			end)
			local fake = Instance.new("Part")
			fake.Name = "Pad_DecorFence"
			fake.Anchored = true
			fake:SetAttribute("StationId", "DecorFence")
			fake:SetAttribute("OwnerUserId", p.UserId)
			fake.Parent = spots()[index].Folder
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "BuyPrompt"
			prompt:SetAttribute("StationId", "DecorFence")
			prompt.Parent = fake
			Mock.Trigger(prompt, p)
			advance(0.6)
			T.check(level(p, "DecorFence") == 1 and cash(p) == before, "buy all: a BuyPrompt from somewhere buys nothing any more", level(p, "DecorFence") .. ", " .. cash(p))
			fake:Destroy()
			setHome(p, function(h)
				h.Stations.DecorFence = 3
			end)
		end
		-- (hc-build3) the toasts and the Fusion Machine's refusal send the player to the Home window, not to the plot
		local said = table.concat(toasts(p, 0), "|")
		T.check(said:find("Prestige is ready! Tap Home.", 1, true) ~= nil, "buy all: 'Prestige is ready! Tap Home.' toast")
		mark = #Mock.RemoteLog
		action(p, "Prestige")
		advance(1.2)
		said = said .. "|" .. table.concat(toasts(p, mark), "|")
		T.check(said:find("Fusion Machine unlocked! Tap Home.", 1, true) ~= nil, "buy all: 'Fusion Machine unlocked! Tap Home.' toast", table.concat(toasts(p, mark), " | "))
		T.check(said:find("at your home", 1, true) == nil, "buy all: no toast says 'at your home'")
		local okF, whyF = at("server/Services/FusionService").Unlocked(p)
		T.check(okF == false and whyF == "Build the Fusion Machine in Home first", "buy all: the Fusion Machine not built yet: 'Build the Fusion Machine in Home first'", tostring(whyF))
		local after = Ty().GetHome(p)
		T.check(after.Prestige == 1 and after.Stations.Garden == 1 and after.Stations.DecorFence == 3 and (after.Stations.Press1 or 0) == 0, "buy all: the window's Prestige resets the home, keeps the garden and the decor")
		-- the station a prestige opens
		setHome(p, function(h)
			h.Stations.Press1, h.Stations.Kitchen, h.Stations.House = 37, 4, 4
		end)
		local fusion = {}
		for lv = 1, cat.Get("FusionMachine").MaxLevel do
			setCash(p, 90000000)
			action(p, "Upgrade", "FusionMachine")
			advance(0.6)
			fusion[lv] = level(p, "FusionMachine")
		end
		T.eq(table.concat(fusion, ","), "1,2,3", "buy all: the Fusion Machine at every level after a prestige")
		leave(p)
	end)

	local function state(p)
		return TSv().GetState(p)
	end
	local function stepId(p)
		local st = state(p)
		return st and (st.Done and "done!" or st.Id) or nil
	end
	local function resume(p, step, done)
		DS().SetTutorial(p, { Step = step, Done = done ~= false, Gifted = true })
		TSv().Reload(p)
		advance(0.8)
	end
	local function givePet(p, key)
		at("shared/PetKeys").Add(DS().GetProfile(p), key, 1)
		DS().MarkDirty(p)
		advance(0.7)
	end
	local function toHome(st, station)
		local t = st and st.Target
		return t ~= nil and t.Kind == "Menu" and t.Id == "Home" and t.Station == station
	end
	local function show(st)
		local t = st and st.Target
		return fmt("%s: %s %s %s '%s' | %s", tostring(st and st.Id), tostring(t and t.Kind), tostring(t and t.Id), tostring(t and t.Station), tostring(t and t.Label), tostring(st and st.Hint))
	end
	local function hint(st)
		return tostring(st and st.Hint)
	end
	local function noPadWord(text)
		text = " " .. tostring(text or ""):lower() .. " "
		return not (text:find("[^%w]pads?[^%w]") or text:find("[^%w]plates?[^%w]"))
	end

	S.hc_hp_tutorial = guarded("hc_hp_tutorial", function()
		if not K.needBoot() then
			return
		end
		local p = join("Learner")
		local mark = #Mock.RemoteLog
		resume(p, 10)
		claim(p)
		advance(0.6)
		local said = table.concat(toasts(p, mark), " | ")
		T.check(said:find("Welcome home", 1, true) ~= nil and noPadWord(said) and said:find("Home in the menu", 1, true) ~= nil, "tutorial: the welcome toast sends a new owner to the Home button", said)
		T.eq(stepId(p), "garden", "tutorial: (setup) on 'garden'")
		setCash(p, 0)
		givePet(p, "pebble_pup")
		local st = state(p)
		T.check(toHome(st, "Garden") and hint(st):find("Tap Home", 1, true) and hint(st):find("free", 1, true), "tutorial: 'garden' points at Home, the Pet Garden's row, with no Cash (it is free)", show(st))
		action(p, "Upgrade", "Garden")
		advance(0.8)
		st = state(p)
		T.check(st.Id == "garden" and st.Target and st.Target.Kind == "Spot" and st.Target.Position, "tutorial: once it is built the arrow stands at a pet bed", show(st))
		Ty().GardenSet(p, 1, "pebble_pup")
		advance(0.8)
		T.eq(stepId(p), "coins", "tutorial: a pet on the bed -> 'coins'")
		-- 'machine': the farm, the machine; without the Cash the way to it
		resume(p, 13)
		setCash(p, 0)
		advance(0.8)
		st = state(p)
		T.check(st.Id == "machine" and st.Target and st.Target.Kind == "Spot" and hint(st):find("Need $15", 1, true), "tutorial: 'machine' with no Cash: the price and the way to Cloud Cash", show(st))
		setCash(p, 15)
		advance(0.8)
		st = state(p)
		T.check(toHome(st, "Press1") and hint(st):find("Berry Farm", 1, true), "tutorial: 'machine' with $15 points at Home, the Berry Farm's row", show(st))
		action(p, "Upgrade", "Press1")
		advance(0.8)
		st = state(p)
		T.check(st.Id == "machine" and st.Target and st.Target.Kind == "Spot" and hint(st):find("Food Machine", 1, true), "tutorial: ...then what the Food Machine costs", show(st))
		setCash(p, 120)
		advance(0.8)
		T.check(toHome(state(p), "Kitchen"), "tutorial: ...with $120 the Food Machine's row", show(state(p)))
		action(p, "Upgrade", "Kitchen")
		advance(0.9)
		T.eq(stepId(p), "feed", "tutorial: the built Food Machine completes 'machine'")
		-- 'train'
		resume(p, 19)
		setCash(p, 5000)
		advance(0.8)
		T.check(stepId(p) == "train" and toHome(state(p), "Gym"), "tutorial: 'train' points at Home, the Training Place's row", show(state(p)))
		action(p, "Upgrade", "Gym")
		advance(0.9)
		st = state(p)
		T.check(st.Id == "train" and st.Target and st.Target.Kind == "Spot" and st.Hint == "Press E at the Training Place", "tutorial: once it is built the arrow stands at the Training Place", show(st))
		-- no words of a plate anywhere in the steps
		local Steps = at("shared/TutorialSteps")
		local bad = {}
		for _, step in ipairs(Steps.Steps) do
			if step.Id ~= "portal" then -- (chapter 1's Obby portal pad is a gate's pad and stays)
				for _, text in ipairs({ step.Title, step.Text, step.Hint or "", step.Target and step.Target.Label or "" }) do
					if not noPadWord(text) then
						bad[#bad + 1] = step.Id .. ": " .. text
					end
				end
			end
		end
		T.check(#bad == 0, "tutorial: no step speaks of a pad or a plate at home", table.concat(bad, "; "))
		for _, id in ipairs({ "garden", "machine", "train" }) do
			local text = Steps.Steps[Steps.IndexOf[id]].Text
			T.check(text:find("Home", 1, true) ~= nil and #text <= 125, "tutorial: '" .. id .. "' names Home in short words", #text .. ": " .. text)
		end
		leave(p)
	end)

	S.hc_hp_tutorial_edges = guarded("hc_hp_tutorial_edges", function()
		if not K.needBoot() then
			return
		end
		local errors0 = #Mock.Errors
		-- every home step x every home a player can come back with, rich and poor: a target that can be done right now
		local p = join("Edge")
		claim(p)
		givePet(p, "pebble_pup")
		local homes = {
			{ "nothing built", {}, false },
			{ "a garden, no pet in it", { Garden = 1 }, false },
			{ "a garden with a pet", { Garden = 1 }, true },
			{ "the farm", { Garden = 1, Press1 = 1 }, true },
			{ "farm and machine", { Garden = 1, Press1 = 2, Kitchen = 1 }, true },
			{ "all three", { Garden = 1, Press1 = 6, Kitchen = 1, Gym = 1 }, true },
		}
		local stuck, looked = {}, 0
		for _, h in ipairs(homes) do
			setHome(p, function(live)
				local ids = {}
				for id in pairs(live.Stations) do
					ids[#ids + 1] = id
				end
				for _, id in ipairs(ids) do
					live.Stations[id] = nil
				end
				for id, lv in pairs(h[2]) do
					live.Stations[id] = lv
				end
			end)
			Ty().GardenSet(p, 1, nil)
			if h[3] then
				Ty().GardenSet(p, 1, "pebble_pup")
			end
			for _, step in ipairs({ 11, 12, 13, 14, 19 }) do
				for _, money in ipairs({ 0, 200000 }) do
					setCash(p, money)
					resume(p, step)
					local st = state(p)
					looked = looked + 1
					local tag = fmt("%s, step %d, $%d", h[1], step, money)
					local home = st and not st.Done and ((st.Step >= 11 and st.Step <= 14) or st.Step == 19)
					if not st or (home and (not st.Target or (st.Target.Kind == "Spot" and not st.Target.Position))) then
						stuck[#stuck + 1] = tag .. " -> " .. show(st)
					elseif home and st.Target.Id == "Home" then
						-- the row it names can be paid right now
						local ok = false
						for _, e in ipairs(TC().AvailablePads(Ty().GetHome(p))) do
							ok = ok or (e.StationId == st.Target.Station and not e.Locked and e.Price <= cash(p))
						end
						if not ok then
							stuck[#stuck + 1] = tag .. " -> cannot be paid: " .. show(st)
						end
					end
					if st and not noPadWord(st.Hint) then
						stuck[#stuck + 1] = tag .. " names a pad: " .. st.Hint
					end
				end
			end
		end
		T.check(#stuck == 0, fmt("tutorial edges: every home step in every home, rich or poor (%d): a way on that can be done now", looked), #stuck .. ": " .. table.concat(stuck, " || ", 1, math.min(4, #stuck)))
		-- an empty garden and no Cash: a pet first
		setHome(p, function(live)
			live.Stations.Press1, live.Stations.Kitchen, live.Stations.Gym = 1, nil, nil
		end)
		Ty().GardenSet(p, 1, nil)
		setCash(p, 0)
		resume(p, 13)
		T.check(hint(state(p)):find("put a pet in your Garden", 1, true) ~= nil, "tutorial edges: no Cash and an empty garden: a pet in the garden first", show(state(p)))
		TSv().HandleEvent(p, "Skip")
		advance(0.6)
		T.check(state(p).Done == true and state(p).Target == nil, "tutorial edges: a skipped tutorial points at nothing")
		-- the last session ended in the middle of an old pad step: the same saved number, the new target
		local q = join("Midway")
		givePet(q, "pebble_pup")
		DS().SetTutorial(q, { Step = 11, Done = true, Gifted = true })
		TSv().Reload(q)
		advance(0.6)
		local st = state(q)
		T.check(stepId(q) == "garden" and st.Target and st.Target.Kind == "Spot" and st.Target.Label == "Free home", "tutorial edges: back in 'garden' without a home: a free gate first", show(st))
		claim(q)
		advance(0.8)
		T.check(toHome(state(q), "Garden"), "tutorial edges: ...then the Home button", show(state(q)))
		leave(q)
		leave(p)
		local n = 0
		for i = errors0 + 1, #Mock.Errors do
			n = n + (tostring(Mock.Errors[i].msg):find("Tutorial", 1, true) and 1 or 0)
		end
		T.eq(n, 0, "tutorial edges: no script errors from TutorialService")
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
	local function controller(name)
		local inst = Mock.GetPath(ROOTS.client .. "/Controllers/" .. name)
		local ok, m = pcall(require, inst)
		return ok and m or nil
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
	end
	local function find(root, name)
		return root and root:FindFirstChild(name, true) or nil
	end
	local function shown(inst)
		local cur = inst
		while cur do
			if cur:IsA("LayerCollector") then
				return cur.Enabled ~= false
			elseif cur:IsA("GuiObject") and not cur.Visible then
				return false
			end
			cur = cur.Parent
		end
		return false
	end
	local function off(button)
		return button == nil or button:GetAttribute("Disabled") == true
	end
	local function sent(mark)
		local out = {}
		for i = mark + 1, #Mock.RemoteLog do
			local e = Mock.RemoteLog[i]
			if e.kind == "server" and e.remote == "HomeAction" then
				out[#out + 1] = tostring(e.args[1]) .. ":" .. tostring(e.args[2])
			end
		end
		return table.concat(out, ",")
	end
	local plot = nil
	local function sync(home, cash, opts)
		opts = opts or {}
		local Config = shared("Config")
		local lobby = workspace:FindFirstChild("NimbusLobby")
		if not lobby then
			lobby = Instance.new("Folder")
			lobby.Name = "NimbusLobby"
			lobby.Parent = workspace
		end
		if not (plot and plot.Parent) then
			plot = Instance.new("Folder")
			plot.Name = "Spot_07"
			plot:SetAttribute("SpotIndex", 7)
			plot.Parent = lobby
		end
		me():SetAttribute(Config.Attr.InMatch, opts.Match == true)
		me():SetAttribute(Config.Attr.SpotIndex, (not opts.NoHome) and 7 or nil)
		me():SetAttribute(Config.Attr.Cash, cash)
		toClient("ProfileSync", {
			Tokens = 100, Pets = { pebble_pup = 1 }, Equipped = {}, Items = {},
			Stats = { Matches = 0, Wins = 0, TokensEarned = 0, Spins = 0, BestTimes = {} },
			Perks = {}, Discovered = { pebble_pup = true }, IndexClaimed = {},
			Tutorial = { Step = 22, Done = true, Gifted = true }, Cash = cash, Gems = 0, Berries = 0,
			Home = { Level = home.Level or 0, Prestige = home.Prestige or 0, Stations = home.Stations, Garden = {}, Gym = {}, CollectorCash = 0 },
			Food = {}, Tiers = {}, Hybrids = {}, PetLevels = {}, PetGrowth = {},
		})
		advance(0.1)
	end
	local function tutorial(step, target, hint)
		local Steps = shared("TutorialSteps").Steps
		local s = Steps[step]
		toClient("TutorialState", { Step = step, Total = #Steps, Id = s.Id, Title = s.Title, Text = s.Text, Target = target, CompleteOn = s.CompleteOn,
			Hint = hint or s.Hint, Chapter = s.Chapter, Done = false })
	end
	local function tutorialOff()
		local n = #shared("TutorialSteps").Steps
		toClient("TutorialState", { Step = n, Total = n, Id = "done", Text = "", Done = true, Completed = false, Skipped = true, Reward = 0 })
		advance(0.6)
	end
	local function atSizes(sizes, fn)
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local MC = controller("MenuController")
		local ok, err = pcall(function()
			for _, size in ipairs(sizes) do
				local touch = size[3] == true
				UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
				Mock.SetViewport(size[1], size[2])
				advance(1)
				fn(fmt("%dx%d%s", size[1], size[2], touch and " touch" or ""), size)
				MC.Close()
				tutorialOff()
				MC.SetColumnCollapsed(false)
				advance(0.4)
			end
		end)
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		me():SetAttribute(shared("Config").Attr.InMatch, false)
		advance(0.6)
		if not ok then
			error(err, 0)
		end
	end
	local PC = { { 1920, 1080 }, { 1280, 720 } }
	local PHONE = { { 844, 390, true }, { 390, 844, true }, { 568, 320, true }, { 320, 568, true } }

	----------------------------------------------------------------------------------------------
	local function rows(sizes, label)
		boot()
		local MC, TC, Theme = controller("MenuController"), shared("TycoonCatalog"), shared("Theme")
		if not T.check(MC and TC, label .. ": (setup) MenuController and TycoonCatalog") then
			return
		end
		atSizes(sizes, function(tag, size)
			tag = label .. " " .. tag
			sync({ Stations = {} }, 0)
			MC.Open("Home")
			advance(0.6)
			local win = find(pg(), "Window_Home")
			local bad, looks, covered, clicks, locks, dear = {}, {}, {}, 0, {}, 0
			local function rowOf(id)
				return find(win, "Station_" .. id)
			end
			-- every row of the window against the catalog's list for this home and Cash
			local function compare(home, cash)
				local list = {}
				for _, e in ipairs(TC.AvailablePads(home)) do
					list[e.StationId] = e
				end
				for _, def in ipairs(TC.Stations) do
					local row, e = rowOf(def.Id), list[def.Id]
					local have = home.Stations[def.Id] or 0
					local name = def.Id .. " L" .. have
					local button, lock, max, price = find(row, "Upgrade"), find(row, "Locked"), find(row, "Max"), find(row, "Price")
					local can = false
					if have >= def.MaxLevel then
						if not max.Visible or button.Visible then
							bad[#bad + 1] = name .. ": not MAX"
						end
					elseif not e or e.Locked then
						if button.Visible or not lock.Visible or lock.Text == "" or (e and lock.Text ~= e.Locked) then
							bad[#bad + 1] = name .. ": lock '" .. lock.Text .. "' want '" .. tostring(e and e.Locked) .. "'"
						end
						locks[lock.Text] = true
					else
						can = e.Price <= cash
						local wantPrice = e.Price > 0 and TC.FormatCash(e.Price) or "FREE"
						if not button.Visible or off(button) == can or button.Text ~= (have < 1 and "Build" or "Upgrade") or price.Text ~= wantPrice then
							bad[#bad + 1] = fmt("%s: %s '%s' %s (want %s, %s)", name, off(button) and "off" or "on", button.Text, price.Text, can and "on" or "off", wantPrice)
						end
						if button:GetAttribute("Style") ~= (can and "Gold" or "Blue") then
							looks[#looks + 1] = name .. ": plank " .. tostring(button:GetAttribute("Style"))
						end
						dear = dear + (can and 0 or 1)
					end
					if (row.BackgroundColor3 == Theme.Sign.Selected) ~= can then
						looks[#looks + 1] = name .. ": its face does not say " .. (can and "it can be paid" or "it cannot be paid yet")
					end
				end
			end
			local function run(home)
				return climb(TC, home, function(h, e)
					-- one short: the plank is off and sends nothing
					if e.Price > 0 then
						sync(h, e.Price - 1)
						compare(h, e.Price - 1)
						local mark = #Mock.RemoteLog
						Mock.Click(find(rowOf(e.StationId), "Upgrade"))
						if sent(mark) ~= "" then
							bad[#bad + 1] = e.StationId .. " sent while too dear"
						end
					end
					sync(h, e.Price)
					compare(h, e.Price)
					advance(0.35)
					local mark = #Mock.RemoteLog
					Mock.Click(find(rowOf(e.StationId), "Upgrade"))
					advance(0.05)
					if sent(mark) ~= "Upgrade:" .. e.StationId then
						bad[#bad + 1] = e.StationId .. " L" .. e.NextLevel .. " sent '" .. sent(mark) .. "'"
					end
					covered[e.StationId .. ":" .. e.NextLevel] = true
					clicks = clicks + 1
				end)
			end
			local top = run({ Stations = {}, Prestige = 0 })
			sync(top, 0)
			compare(top, 0)
			-- the rest: a home with a star (the Fusion Machine)
			run({ Stations = { Garden = 1 }, Prestige = 1 })
			local missing, total = {}, 0
			for _, def in ipairs(TC.Stations) do
				for lv = 1, def.MaxLevel do
					total = total + 1
					if not covered[def.Id .. ":" .. lv] and not (def.Id == "Garden" and lv == 1) then
						missing[#missing + 1] = def.Id .. ":" .. lv
					end
				end
			end
			T.check(#bad == 0, tag .. ": every row says what the catalog says and its plank does it", #bad .. ": " .. table.concat(bad, "; ", 1, math.min(5, #bad)))
			T.check(#looks == 0, tag .. ": the rows that can be paid now (and only they) wear the pale gold face and the gold plank", #looks .. ": " .. table.concat(looks, "; ", 1, math.min(5, #looks)))
			T.check(#missing == 0, fmt("%s: all %d station levels can be bought from the window (%d planks pressed)", tag, total, clicks), table.concat(missing, ", "))
			local reasons = {}
			for text in pairs(locks) do
				reasons[#reasons + 1] = text
			end
			table.sort(reasons)
			T.check(#reasons >= 5 and dear > 0, tag .. ": the locked rows say why", table.concat(reasons, " | "))
			-- a gamepad reaches every plank (a TextButton is Selectable by default in Roblox, not in the mock: here only that it
			-- is one and no window code gives it another class), a thumb hits it
			local small = {}
			sync({ Stations = {}, Prestige = 0 }, 0)
			for _, def in ipairs(TC.Stations) do
				local b = find(rowOf(def.Id), "Upgrade")
				if not b:IsA("TextButton") then
					small[#small + 1] = def.Id .. " is no button"
				end
			end
			local garden = find(rowOf("Garden"), "Upgrade")
			local need = size[3] and 31 or 30 -- (the plank's height as it was: 40 design px at a phone's 0.8)
			if garden.AbsoluteSize.Y < need or garden.AbsoluteSize.X < 80 then
				small[#small + 1] = fmt("%.0fx%.0f", garden.AbsoluteSize.X, garden.AbsoluteSize.Y)
			end
			T.check(#small == 0, tag .. ": the planks are buttons (a gamepad picks them) as large as a thumb needs", table.concat(small, ", "))
			-- prestige asks first
			sync(top, 0)
			advance(0.3)
			local prestige = find(find(win, "PrestigeCard"), "Prestige")
			T.check(prestige and not off(prestige) and prestige:GetAttribute("Style") == "Gold", tag .. ": a home at the top can prestige (a gold plank)", tostring(prestige and prestige:GetAttribute("Style")))
			local mark = #Mock.RemoteLog
			Mock.Click(prestige)
			advance(0.3)
			local confirm = find(win, "PrestigeConfirm")
			T.check(confirm.Visible and sent(mark) == "", tag .. ": ...and is asked first: nothing sent yet", sent(mark))
			local lines = confirm:FindFirstChildWhichIsA("ScrollingFrame", true)
			if lines then
				lines.CanvasPosition = Vector2.new(0, 9999)
				advance(0.2)
			end
			Mock.Click(find(confirm, "ConfirmPrestige"))
			advance(0.2)
			T.eq(sent(mark), "Prestige:nil", tag .. ": ...its own Prestige! button sends it")
			MC.Close()
			advance(0.4)
		end)
	end
	S.hc_hp_rows = guarded("hc_hp_rows", function()
		rows({ { 1920, 1080 } }, "rows")
	end)
	S.hc_hp_rows_phone = guarded("hc_hp_rows_phone", function()
		rows({ { 844, 390, true }, { 568, 320, true } }, "rows")
	end)

	----------------------------------------------------------------------------------------------
	local function glow(sizes, label)
		boot()
		local MC, TC, Theme = controller("MenuController"), shared("TycoonCatalog"), shared("Theme")
		local Sign = Theme.Sign
		if not T.check(MC and type(MC.HomePay) == "function", label .. ": MenuController.HomePay is there") then
			return
		end
		local OPEN = { Stations = { Garden = 1 }, Prestige = 0 } -- (the farm costs $15)
		atSizes(sizes, function(tag, size)
			tag = label .. " " .. tag
			local tile = MC.GetButton("Home")
			local tab = find(pg():FindFirstChild("NimbusMenu"), "Toggle")
			-- (hc-hud3 / hc-pcmenu, owner decisions 89 and 92: the round key's halo and its gold arrow block; were the tile's rim,
			-- its pale gold face and a corner block)
			local function haloOf(key)
				return key.Disc:FindFirstChild("Halo")
			end
			local function rim()
				return haloOf(tile)
			end
			local function chip()
				return tile:FindFirstChild("PayChip")
			end
			local function on()
				return tile:GetAttribute("Pay") == true and tile:GetAttribute("Look") == "ready" and rim() ~= nil and rim().Visible and chip().Visible
			end
			local function dark()
				return tile:GetAttribute("Pay") == nil and not (rim() and rim().Visible) and not (chip() and chip().Visible)
			end
			local function payable()
				local _, list = MC.HomePay()
				return table.concat(list, ",")
			end
			sync(OPEN, 0)
			T.check(dark(), tag .. ": no Cash: no glow", payable())
			sync(OPEN, 14)
			T.check(dark(), tag .. ": $14 for a $15 farm: no glow", payable())
			sync(OPEN, 15)
			T.check(on(), tag .. ": $15: the Home button glows", payable())
			T.eq(payable(), "Press1", tag .. ": ...for the farm")
			sync(OPEN, 3)
			T.check(dark(), tag .. ": the Cash is spent: it stops", payable())
			sync({ Stations = {}, Prestige = 0 }, 0)
			T.check(on(), tag .. ": the free Pet Garden glows with no Cash", payable())
			sync({ Stations = {}, Prestige = 0 }, 0, { NoHome = true })
			T.check(dark(), tag .. ": without a home: no glow", payable())
			sync(OPEN, 15, { Match = true })
			T.check(dark(), tag .. ": in a match: no glow", payable())
			-- locked is not payable: all that is left needs the next house
			local locked = { Stations = { Garden = 2, Press1 = 10, Kitchen = 1, Gym = 1, Vault = 1, House = 1, ArenaGate = 1, DecorFence = 1, DecorFountain = 1, DecorPodium = 1 }, Prestige = 0 }
			sync(locked, 23999)
			T.check(dark(), tag .. ": rich but everything left is locked or dearer: no glow", payable())
			sync(locked, 24000)
			T.check(on() and payable() == "House", tag .. ": ...the Villa can be paid: it glows", payable())
			-- calm: it stands still
			sync(OPEN, 15)
			advance(5)
			local edge = rim():FindFirstChild("Px")
			local changes = 0
			local conn = edge:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
				changes = changes + 1
			end)
			for i = 1, 20 do
				advance(0.5)
				if i % 4 == 0 then
					sync(OPEN, i % 8 == 0 and 15 or 0) -- Cash up and down round the price
				end
			end
			advance(3) -- (a set of steps that began late ends)
			conn:Disconnect()
			-- (its few slow steps come at most once a minute: P5.PAY.Gap)
			T.check(changes <= 6 and edge.BackgroundColor3 == Sign.Gold, tag .. ": the glow stands still, also while the Cash goes up and down (at most one set of steps)", changes .. " changes")
			-- the open window's tile and the tutorial's arrow keep their own gold look
			sync(OPEN, 15)
			MC.Open("Home")
			advance(0.4)
			T.check(tile:GetAttribute("Look") == "on" and not rim().Visible, tag .. ": the open window: the tile is the selected gold, no glow under it")
			MC.Close()
			advance(0.4)
			T.check(on(), tag .. ": closed again: it glows")
			tutorial(11, { Kind = "Menu", Id = "Home", Station = "Garden", Label = "Pet Garden" })
			advance(3)
			T.check(tile:GetAttribute("Look") == "on" and not rim().Visible, tag .. ": the tutorial's arrow on Home: its gold, not two looks at once")
			tutorial(5, { Kind = "Menu", Id = "Pets" })
			advance(3)
			T.check(MC.GetButton("Pets"):GetAttribute("Look") == "on" and dark(), tag .. ": the tutorial's arrow on Pets: only that tile is gold")
			-- (the first chapter claims a home at its second step and goes on at the obby, the shop, the pets)
			tutorial(4, { Kind = "Spot", Position = Vector3.new(40, 0, 40), Label = "Somewhere" })
			advance(1)
			T.check(dark(), tag .. ": chapter 1, the arrow out in the world: Home is quiet", payable())
			tutorial(12, { Kind = "Spot", Position = Vector3.new(40, 0, 40), Label = "Cloud Cash" })
			advance(1)
			T.check(on(), tag .. ": chapter 2, out in the world: it glows", payable())
			tutorial(11, { Kind = "Menu", Id = "Pets", Label = "Pets" }, "Open Pets and press Garden")
			advance(3)
			T.check(MC.GetButton("Pets"):GetAttribute("Look") == "on" and dark(), tag .. ": chapter 2, the arrow on Pets: Home does not glow beside it", payable())
			tutorialOff()
			advance(0.6)
			T.check(on(), tag .. ": the tutorial gone: the glow is back")
			-- folded away
			if not size[3] then -- (a touch screen's keys are never folded away)
				MC.SetColumnCollapsed(true)
				advance(0.6)
				T.check(tab:GetAttribute("Pay") == true and haloOf(tab).Visible and tab:FindFirstChild("PayChip").Visible, tag .. ": the folded column's tab glows")
				sync(OPEN, 0)
				advance(0.4)
				T.check(tab:GetAttribute("Pay") == nil and not haloOf(tab).Visible and not tab:FindFirstChild("PayChip").Visible, tag .. ": ...and stops")
				sync(OPEN, 15)
				advance(0.4)
				MC.SetColumnCollapsed(false)
				advance(0.6)
				T.check(on() and tab:GetAttribute("Pay") == nil and not haloOf(tab).Visible, tag .. ": unfolded: the tile glows, the tab is plain")
			end
			-- the rim and the corner block (both drawn outside their boxes) touch no other tile, nor its wood edge
			local hits = {}
			local function inkOf(frame, name)
				local line = frame:FindFirstChild(name) or frame:FindFirstChildOfClass("UIStroke")
				local w = (line and line.Thickness or 0) * tile.AbsoluteSize.X / 66 -- (strokes are drawn at the column's scale)
				local p, z = frame.AbsolutePosition, frame.AbsoluteSize
				return { p.X - w, p.Y - w, p.X + z.X + w, p.Y + z.Y + w }
			end
			for name, part in pairs({ rim = rim(), block = chip() }) do
				local q = inkOf(part, "SignEdge")
				for _, id in ipairs({ "Pets", "Index", "Stats" }) do
					local o = inkOf(MC.GetButton(id), "SignEdge")
					if q[1] < o[3] - 0.5 and o[1] + 0.5 < q[3] and q[2] < o[4] - 0.5 and o[2] + 0.5 < q[4] then
						hits[#hits + 1] = fmt("%s on %s (%.1f..%.1f, %.1f..%.1f)", name, id, q[1], q[3], o[1], o[3])
					end
				end
			end
			T.check(#hits == 0, tag .. ": the rim and the corner block keep off the other tiles", table.concat(hits, ", "))
			-- prestige: until it was looked at
			local top = climb(TC, { Stations = {}, Prestige = 10 + size[1] % 7 + (size[3] and 40 or 0) })
			sync(top, 0)
			T.check(on() and payable() == "Prestige", tag .. ": ready to prestige: it glows", payable())
			MC.Open("Home")
			advance(0.5)
			MC.Close()
			advance(0.4)
			T.check(dark(), tag .. ": ...until the window was opened once", payable())
			local star = {}
			for k, v in pairs(top) do
				star[k] = v
			end
			star.Prestige = top.Prestige + 100
			sync(OPEN, 0)
			MC.Open("Home")
			advance(0.4)
			sync(star, 0)
			advance(0.4)
			MC.Close()
			advance(0.4)
			T.check(dark(), tag .. ": ready while the window is open: seen, no glow after it", payable())
			-- the first row to pay is in view when the window opens
			sync(OPEN, 15)
			MC.Open("Home")
			advance(0.6)
			local win = find(pg(), "Window_Home")
			local row, list = find(win, "Station_Press1"), find(win, "Stations")
			local ry, rh, ly, lh = row.AbsolutePosition.Y, row.AbsoluteSize.Y, list.AbsolutePosition.Y, list.AbsoluteSize.Y
			T.check(ry >= ly - 1 and ry + rh <= ly + lh + 1, tag .. ": the window opens with the row to pay whole in view", fmt("row %.0f..%.0f, list %.0f..%.0f", ry, ry + rh, ly, ly + lh))
		end)
	end
	S.hc_hp_glow = guarded("hc_hp_glow", function()
		glow(PC, "glow")
	end)
	S.hc_hp_glow_phone = guarded("hc_hp_glow_phone", function()
		glow(PHONE, "glow")
	end)

	----------------------------------------------------------------------------------------------
	local function guide(sizes, label)
		boot()
		local MC = controller("MenuController")
		-- lit gold: a PC's stone tile by its face, a touch screen's round key by its look (hc-hud3, owner decision 89)
		local function lit(b)
			return b:GetAttribute("Look") == "on" or b.BackgroundColor3 == shared("Theme").Sign.Gold
		end
		me():SetAttribute(shared("Config").Attr.Gems, 0) -- (all three currency strips, as in the game)
		atSizes(sizes, function(tag, size)
			tag = label .. " " .. tag
			local function arrow()
				local g = pg():FindFirstChild("NimbusTutorialPointer")
				local a = g and g:FindFirstChild("Arrow")
				return a and shown(a) and a or nil
			end
			-- the arrow stands beside `b`'s box on one axis, at most its own length away
			local function pointsAt(b)
				local a = arrow()
				if not (a and b) then
					return false, a and "no such button" or "no arrow"
				end
				local cx, cy = a.AbsolutePosition.X + a.AbsoluteSize.X / 2, a.AbsolutePosition.Y + a.AbsoluteSize.Y / 2
				local x0, y0 = b.AbsolutePosition.X, b.AbsolutePosition.Y
				local x1, y1 = x0 + b.AbsoluteSize.X, y0 + b.AbsoluteSize.Y
				local dx = math.max(x0 - cx, 0, cx - x1)
				local dy = math.max(y0 - cy, 0, cy - y1)
				return dx + dy < 75 and dx + dy > 5 and (dx < 1 or dy < 1), fmt("arrow %.0f,%.0f box %.0f,%.0f..%.0f,%.0f rot %s", cx, cy, x0, y0, x1, y1, tostring(a.Rotation))
			end
			local tile = MC.GetButton("Home")
			local function win()
				return find(pg(), "Window_Home")
			end
			-- the drawn boxes meet (a quarter-turned arrow's box is its size turned)
			local function meets(a, b)
				local turned = a.Rotation % 180 ~= 0
				local w, h = a.AbsoluteSize.X, a.AbsoluteSize.Y
				local cx, cy = a.AbsolutePosition.X + w / 2, a.AbsolutePosition.Y + h / 2
				if turned then
					w, h = h, w
				end
				local p, z = b.AbsolutePosition, b.AbsoluteSize
				return cx - w / 2 < p.X + z.X and p.X < cx + w / 2 and cy - h / 2 < p.Y + z.Y and p.Y < cy + h / 2
			end
			-- the row's drawn level pips the arrow lies on
			local function onPips(row)
				local n = 0
				for _, face in ipairs(find(row, "Pips"):GetDescendants()) do
					if face.Name == "Face" and face:IsA("GuiObject") and face.AbsoluteSize.X > 0 and meets(arrow(), face) then
						n = n + 1
					end
				end
				return n
			end
			-- Nimbus' little tile beside the open window lies on no currency strip
			local function tileOnStrip()
				local hud = pg():FindFirstChild("NimbusHud")
				local right = hud and hud:FindFirstChild("TopRight")
				local face = find(pg():FindFirstChild("NimbusTutorial"), "Portrait")
				if not (right and face and shown(face)) then
					return nil
				end
				for _, c in ipairs(right:GetChildren()) do
					if c:IsA("GuiObject") and c.AbsoluteSize.X > 0 and shown(c) and meets(face, c) then
						return c.Name
					end
				end
				return nil
			end
			local function onTile()
				local ok, how = pointsAt(tile)
				return lit(tile) and ok, how
			end
			for _, c in ipairs({ { 11, "Garden", {}, 0 }, { 13, "Press1", { Garden = 1 }, 15 }, { 13, "Kitchen", { Garden = 1, Press1 = 1 }, 120 },
				{ 19, "Gym", { Garden = 1, Press1 = 2, Kitchen = 1 }, 3800 } }) do
				local step, id = c[1], c[2]
				local t = tag .. " " .. id
				sync({ Stations = c[3], Prestige = 0 }, c[4])
				tutorial(step, { Kind = "Menu", Id = "Home", Station = id, Label = id }, "Tap Home")
				advance(3)
				local ok, how = onTile()
				T.check(ok, t .. ": the arrow is on the Home button", how)
				Mock.Click(tile)
				advance(0.7)
				local row = find(win(), "Station_" .. id)
				local plank, list = find(row, "Upgrade"), find(win(), "Stations")
				local ly, lb = list.AbsolutePosition.Y - 1, list.AbsolutePosition.Y + list.AbsoluteSize.Y + 1
				local function whole()
					return plank.AbsolutePosition.Y >= ly and plank.AbsolutePosition.Y + plank.AbsoluteSize.Y <= lb
				end
				T.check(shown(plank) and whole(), t .. ": the open window shows its row", fmt("%.0f in %.0f..%.0f", plank.AbsolutePosition.Y, ly, lb))
				ok, how = pointsAt(plank)
				T.check(ok, t .. ": ...and the arrow is at its Build plank", how)
				-- (a farm's ten pips, and any row on a 320 px wide phone, reach over the plank: the last ones only)
				local pips = arrow() and onPips(row) or 99
				if size[2] >= 390 and size[1] > size[2] then
					-- (the pips end left of the plank there: the arrow stands at the plank's middle, off the Go home plank's own arrow)
					local a = arrow()
					T.check(a ~= nil and math.abs(a.AbsolutePosition.X + a.AbsoluteSize.X / 2 - plank.AbsolutePosition.X - plank.AbsoluteSize.X / 2) < 2, t .. ": ...over its middle", how)
				end
				T.check(pips <= ((size[1] == 320 or id == "Press1") and 4 or 0), t .. ": ...off the row's level pips", pips .. " covered, " .. how)
				T.check(row.AbsolutePosition.Y >= ly and row.AbsolutePosition.Y + row.AbsoluteSize.Y <= lb, t .. ": ...the whole row, its name too",
					fmt("row %.0f..%.0f, list %.0f..%.0f", row.AbsolutePosition.Y, row.AbsolutePosition.Y + row.AbsoluteSize.Y, ly, lb))
				advance(0.6) -- (the menu column folds away under a portrait window first; the tile finds its place on the guide's next half-second layout)
				T.check(tileOnStrip() == nil, t .. ": Nimbus' tile covers no currency strip", tostring(tileOnStrip()))
				-- closed halfway, opened again
				MC.Close()
				advance(1.4)
				ok, how = onTile()
				T.check(ok, t .. ": closed halfway: back on the Home button", how)
				Mock.Click(tile)
				advance(0.7)
				ok, how = pointsAt(plank)
				T.check(ok, t .. ": opened again: at the plank again", how)
				-- scrolled away: no arrow over a wrong row
				local at = list.CanvasPosition
				list.CanvasPosition = Vector2.new(0, at.Y + plank.AbsolutePosition.Y - list.AbsolutePosition.Y + 10)
				advance(0.3)
				T.check(shown(plank) and not whole() and arrow() == nil, t .. ": the list scrolled until its top cuts the plank by 10 px: no arrow",
					fmt("plank %.0f, list %.0f, arrow %s", plank.AbsolutePosition.Y, ly, tostring(arrow() ~= nil)))
				list.CanvasPosition = Vector2.new(0, 4000)
				advance(0.3)
				T.check(whole() or arrow() == nil, t .. ": scrolled away: no arrow at a wrong row")
				list.CanvasPosition = at
				advance(0.3)
				ok, how = pointsAt(plank)
				T.check(ok, t .. ": scrolled back: at the plank again", how)
				local mark = #Mock.RemoteLog
				advance(0.4)
				Mock.Click(plank)
				advance(0.1)
				T.eq(sent(mark), "Upgrade:" .. id, t .. ": the plank builds it")
				if c[4] > 0 then
					-- the Cash went elsewhere (a feed, the shop) with the window open: no arrow at a plank that cannot be pressed
					advance(4)
					ok, how = pointsAt(plank)
					T.check(ok, t .. ": (setup) nothing came of it: the arrow is back at the plank", how)
					sync({ Stations = c[3], Prestige = 0 }, 0)
					advance(0.3)
					T.check(plank:GetAttribute("Disabled") == true and arrow() == nil, t .. ": the Cash is gone: no arrow at the grey plank")
				end
				MC.Close()
				advance(0.5)
			end
			-- built: the next target is on the plot; the arrow shows the way out of the window
			sync({ Stations = {}, Prestige = 0 }, 0)
			tutorial(11, { Kind = "Menu", Id = "Home", Station = "Garden", Label = "Pet Garden" })
			advance(2)
			Mock.Click(tile)
			advance(0.7)
			local root = me().Character and me().Character:FindFirstChild("HumanoidRootPart")
			local okSet, howSet = pointsAt(find(find(win(), "Station_Garden"), "Upgrade"))
			if T.check(root ~= nil and okSet, tag .. ": (setup) a guided window", howSet) then
				sync({ Stations = { Garden = 1 }, Prestige = 0 }, 0)
				tutorial(11, { Kind = "Spot", Position = root.Position + Vector3.new(10, 0, 0), Label = "Pet Garden" })
				advance(0.6)
				local ok, how = pointsAt(find(find(win(), "HomePanel"), "Close"))
				T.check(ok, tag .. ": built, the pet bed is near: the arrow is at the window's X", how)
				T.check(arrow() ~= nil and not meets(arrow(), find(win(), "GoHome")), tag .. ": ...and lies on no part of the Go home plank", how)
				tutorial(11, { Kind = "Spot", Position = root.Position + Vector3.new(400, 0, 0), Label = "Pet Garden" })
				advance(0.6)
				ok, how = pointsAt(find(win(), "GoHome"))
				T.check(ok, tag .. ": ...far from home: at Go home", how)
				MC.Close()
				advance(0.8)
				Mock.Click(tile)
				advance(0.7)
				T.check(arrow() == nil, tag .. ": a window the player opened alone is left alone")
				MC.Close()
				advance(0.4)
			end
			-- a folded column comes back for the arrow
			MC.SetColumnCollapsed(true)
			advance(0.4)
			sync({ Stations = {}, Prestige = 0 }, 0)
			tutorial(11, { Kind = "Menu", Id = "Home", Station = "Garden", Label = "Pet Garden" })
			advance(2)
			T.check(not MC.IsColumnCollapsed() and lit(tile), tag .. ": a folded menu opens for the arrow")
		end)
	end
	-- (review round 2) on landscape phones 320 to 375 px high the menu is a 2 x 2 grid and no tile had room for the arrow: the
	-- grid makes room on the tile's open side while the tutorial points at it, and goes back after
	local function tileArrow()
		boot()
		local MC = controller("MenuController")
		-- lit gold: a PC's stone tile by its face, a touch screen's round key by its look (hc-hud3, owner decision 89)
		local function lit(b)
			return b:GetAttribute("Look") == "on" or b.BackgroundColor3 == shared("Theme").Sign.Gold
		end
		me():SetAttribute(shared("Config").Attr.Gems, 0)
		local LOW = { { 568, 320, true }, { 640, 360, true }, { 667, 375, true }, { 720, 360, true }, { 740, 360, true }, { 780, 360, true }, { 800, 360, true }, { 812, 375, true } }
		local ALL = { { 736, 414, true }, { 844, 390, true }, { 932, 430, true }, { 1024, 768, true } }
		for _, s in ipairs(LOW) do
			ALL[#ALL + 1] = s
		end
		atSizes(ALL, function(tag, size)
			tag = "arrow " .. tag
			local column = find(pg():FindFirstChild("NimbusMenu"), "MenuColumn")
			local function boxOf(o)
				local p, z = o.AbsolutePosition, o.AbsoluteSize
				local w, h = z.X, z.Y
				if (o.Rotation or 0) % 180 ~= 0 then
					w, h = h, w
				end
				local cx, cy = p.X + z.X / 2, p.Y + z.Y / 2
				return { cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2 }
			end
			local function meet(a, b)
				return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
			end
			local gui = pg():FindFirstChild("NimbusMenu")
			sync({ Stations = {}, Prestige = 0 }, 0)
			tutorial(12, { Kind = "Spot", Position = Vector3.new(40, 0, 40), Label = "Cloud Cash" })
			advance(2)
			local rest = column.Position
			for _, c in ipairs({ { 11, "Home", "Garden" }, { 13, "Home", "Press1" }, { 11, "Pets" }, { 6, "Index" }, { 21, "Home" } }) do
				local t = fmt("%s step %d, %s", tag, c[1], c[3] or c[2])
				tutorial(c[1], { Kind = "Menu", Id = c[2], Station = c[3], Label = c[2] }, "Tap " .. c[2])
				advance(3)
				local tile = MC.GetButton(c[2])
				local g = pg():FindFirstChild("NimbusTutorialPointer")
				local a = g and g:FindFirstChild("Arrow")
				local there = a ~= nil and shown(a)
				T.check(there and lit(tile), t .. ": an arrow at the gold tile", "no arrow")
				if there then
					-- through a whole bounce
					local bad = {}
					for _ = 1, 8 do
						advance(0.17)
						local b, r = boxOf(a), boxOf(tile)
						local cx, cy = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
						local dx, dy = math.max(r[1] - b[3], b[1] - r[3], 0), math.max(r[2] - b[4], b[2] - r[4], 0)
						local lined = (cx > r[1] and cx < r[3]) or (cy > r[2] and cy < r[4])
						if not lined or dx + dy < 1 or dx + dy > 24 then
							bad[#bad + 1] = fmt("off its tile (%.0f, %.0f)", dx, dy)
						end
						local top = gui.AbsolutePosition.Y
						if b[1] < 0 or b[2] < top or b[3] > size[1] or b[4] > top + gui.AbsoluteSize.Y then
							bad[#bad + 1] = "off the screen"
						end
						for _, id in ipairs({ "Pets", "Index", "Home", "Stats" }) do
							if id ~= c[2] and meet(b, boxOf(MC.GetButton(id))) then
								bad[#bad + 1] = "on the tile " .. id
							end
						end
						if meet(b, boxOf(find(column, "Toggle"))) then
							bad[#bad + 1] = "on the fold tab"
						end
						if size[2] <= 500 and meet(b, { 25, top + gui.AbsoluteSize.Y - 96, 104, top + gui.AbsoluteSize.Y - 20 }) then
							bad[#bad + 1] = "in the thumbstick's zone"
						end
						local hud, nimbus = pg():FindFirstChild("NimbusHud"), pg():FindFirstChild("NimbusTutorial")
						for _, o in ipairs({ find(hud, "Vitals") or false, nimbus and find(nimbus, "TutorialPanel") or false }) do
							if o and shown(o) and meet(b, boxOf(o)) then
								bad[#bad + 1] = "on " .. o.Name
							end
						end
					end
					T.check(#bad == 0, t .. ": ...beside it through its bounce, on nothing else", table.concat(bad, "; ", 1, math.min(3, #bad)))
					local cell = a.AbsoluteSize.X / 34
					T.check(math.abs(cell - math.floor(cell + 0.5)) < 0.01, t .. ": ...drawn on whole px", tostring(cell))
				end
				-- the grid stays over the thumbstick's ring and under the top bar
				local last = MC.GetButton("Stats")
				local foot = last.AbsolutePosition.Y + last.AbsoluteSize.Y - gui.AbsolutePosition.Y
				if size[2] <= 500 then
					T.check(foot <= gui.AbsoluteSize.Y - 96 and column.AbsolutePosition.Y >= gui.AbsolutePosition.Y + 4, t .. ": the menu stays between the top bar and the thumbstick",
						fmt("%.0f..%.0f of %.0f", column.AbsolutePosition.Y - gui.AbsolutePosition.Y, foot, gui.AbsoluteSize.Y))
				end
				MC.Open("Stats")
				advance(1.5)
				T.check(column.Position == rest, t .. ": a window open: the menu at its own place", tostring(column.Position))
				MC.Close()
				advance(2)
				T.check(there and shown(a), t .. ": closed: the arrow is back")
				-- (hc-hud3, owner decision 89: were four stone tiles, two by two on every low phone, which stepped up for the arrow. The
				-- small round keys leave it its room beside or under them: checked above through its bounce)
				-- (568 x 320 alone still has two by two: they step down for the arrow over them)
				T.check(column.Position == rest or size[1] == 568, t .. ": the menu did not move", tostring(column.Position))
			end
			tutorial(12, { Kind = "Spot", Position = Vector3.new(40, 0, 40), Label = "Cloud Cash" })
			advance(2)
			T.check(column.Position == rest, tag .. ": the arrow gone: the menu stands where it stood", tostring(column.Position))
		end)
	end
	S.hc_hp_tile_arrow = guarded("hc_hp_tile_arrow", tileArrow)

	-- a gamepad has no pointer: the window hands it the plank to press, follows the guide, and gives the stick back at the end
	local function pad()
		boot()
		local MC = controller("MenuController")
		local Gui = game:GetService("GuiService")
		local old = UIS.GamepadEnabled
		local function picked()
			local s = Gui.SelectedObject
			return s and (s.Name .. " in " .. (s:FindFirstAncestor("Station_Garden") and "Garden" or s:FindFirstAncestor("Station_Press1") and "Press1" or "the window")) or "nothing"
		end
		atSizes({ { 1280, 720 } }, function(tag)
			tag = "pad " .. tag
			sync({ Stations = { Garden = 1 }, Prestige = 0 }, 15)
			MC.Open("Home")
			advance(0.6)
			T.eq(picked(), "nothing", tag .. ": a mouse and a keyboard: nothing is picked")
			MC.Close()
			advance(0.4)
			UIS.KeyboardEnabled, UIS.MouseEnabled, UIS.GamepadEnabled = false, false, true
			MC.Open("Home")
			advance(0.6)
			T.eq(picked(), "Upgrade in Press1", tag .. ": a gamepad: the first plank that can be paid is picked")
			local mark = #Mock.RemoteLog
			if Gui.SelectedObject then
				Mock.Click(Gui.SelectedObject)
			end
			advance(0.1)
			T.eq(sent(mark), "Upgrade:Press1", tag .. ": ...and pressing it builds it")
			MC.Close()
			advance(0.4)
			T.eq(picked(), "nothing", tag .. ": closed: the stick walks again")
			MC.Open("Home")
			advance(0.6)
			local okB = pcall(Mock.TriggerAction, "NimbusMenuBack", "Begin", Mock.NewInput("ButtonB", "Gamepad1", "Begin"))
			advance(0.4)
			T.check(okB and not MC.IsOpen() and picked() == "nothing", tag .. ": B closes the window", picked())
			sync({ Stations = { Garden = 1 }, Prestige = 0 }, 0)
			MC.Open("Home")
			advance(0.6)
			T.eq(picked(), "GoHome in the window", tag .. ": nothing to pay: Go home is picked, so the stick can move from there")
			MC.Close()
			advance(0.4)
			sync({ Stations = {}, Prestige = 0 }, 0)
			tutorial(11, { Kind = "Menu", Id = "Home", Station = "Garden", Label = "Pet Garden" })
			advance(2)
			MC.Open("Home")
			advance(0.7)
			T.eq(picked(), "Upgrade in Garden", tag .. ": the tutorial's row is picked")
			local root = me().Character and me().Character:FindFirstChild("HumanoidRootPart")
			sync({ Stations = { Garden = 1 }, Prestige = 0 }, 0)
			tutorial(11, { Kind = "Spot", Position = (root and root.Position or Vector3.new()) + Vector3.new(10, 0, 0), Label = "Pet Garden" })
			advance(0.6)
			T.eq(picked(), "Close in the window", tag .. ": built: the way out is picked")
			Gui.SelectedObject = find(find(pg(), "Window_Home"), "GoHome")
			advance(1)
			T.eq(picked(), "GoHome in the window", tag .. ": the player moves on: the pick is not pulled back")
			MC.Close()
			advance(0.4)
			local top = climb(shared("TycoonCatalog"), { Stations = {}, Prestige = 3 })
			tutorialOff()
			sync(top, 0)
			MC.Open("Home")
			advance(0.6)
			T.check(picked():find("Prestige", 1, true) ~= nil, tag .. ": ready to prestige: its plank is picked", picked())
			Mock.Click(Gui.SelectedObject)
			advance(0.2)
			T.eq(picked(), "CancelPrestige in the window", tag .. ": ...its question opens on Not yet")
			Mock.Click(Gui.SelectedObject)
			advance(0.2)
			T.check(picked():find("Prestige", 1, true) ~= nil and picked():find("Cancel", 1, true) == nil, tag .. ": ...and Not yet goes back to it", picked())
			MC.Close()
			advance(0.4)
			Gui.SelectedObject = MC.GetButton("Pets")
			MC.Open("Home")
			MC.Close()
			advance(0.4)
			T.eq(picked(), "MenuButton_Pets in the window", tag .. ": opened and closed at once: a pick outside the window is left alone")
		end)
		UIS.GamepadEnabled = old
		Gui.SelectedObject = nil
	end
	S.hc_hp_pad = guarded("hc_hp_pad", pad)

	S.hc_hp_guide = guarded("hc_hp_guide", function()
		guide(PC, "guide")
	end)
	S.hc_hp_guide_phone = guarded("hc_hp_guide_phone", function()
		guide(PHONE, "guide")
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
