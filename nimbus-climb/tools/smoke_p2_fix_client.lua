-- smoke_p2_fix_client.lua: regression checks for the Phase 2 review fixes on the client (HomeFx). Loaded by
-- tools/smoke.py in the client worlds (the desktop one and the touch phone one):
--   (hc-homepads, owner decisions 74 / 75: client_p2fix_signs and client_p2fix_signs_mobile, the on-screen layout of the buy
--   pads' signs, went with the pads and HomeFx's sign code)
--   client_p2fix_pets   garden / training pets are built under a per-frame budget (the review measured 13 PetBuilder
--                       builds in ONE frame, ~100 ms, when a full neighbour home came into range): a full Phase 4
--                       home (12 garden places, Training Place L5: 17 pets) fills in over several frames, never more
--                       than 3 models in a frame, a first-time build alone in its frame; with a simulated CPU clock
--                       (5 ms per PetBuilder.Build) only one build fits the 4 ms frame budget; pets of a home that
--                       goes out of range wait in a pool (<= 20 models, unparented) and come back from it without
--                       a single new build, on their own cushions / mats; nothing is left behind
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local floor, max = math.floor, math.max

local KC = _G.KC
local S = {}
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local function moduleAt(top, rest)
	local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
	if not inst then
		return nil
	end
	local ok, result = pcall(require, inst)
	return ok and type(result) == "table" and result or nil
end

local function step(n)
	for _ = 1, n or 1 do
		Mock.Step()
	end
end

----------------------------------------------------------------------------------------------------
-- client_p2fix_pets
----------------------------------------------------------------------------------------------------
S.client_p2fix_pets = guarded("client_p2fix_pets", function()
	local HF = (KC and KC.M and KC.M.HomeFx) or moduleAt("client", "Controllers/HomeFx")
	local HB = moduleAt("server", "Services/HomeBuilder")
	local TC = moduleAt("shared", "TycoonCatalog")
	local PC = moduleAt("shared", "PetCatalog")
	local PB = moduleAt("shared", "PetBuilder")
	if not T.check(type(HF) == "table" and type(HF.Stats) == "function", "HomeFx fix: client/Controllers/HomeFx.lua loads with Stats") then
		return
	end
	if not (HB and TC and PC and PB and type(PC.Pets) == "table") then
		T.warn("HomeFx fix: HomeBuilder / TycoonCatalog / PetCatalog / PetBuilder missing in the client world, pet budget skipped")
		return
	end
	HF.Init()
	local outputBefore, errorsBefore = #Mock.Output, #Mock.Errors
	local cam = workspace.CurrentCamera
	local savedCam = cam and cam.CFrame
	local root = Instance.new("Folder")
	root.Name = "SmokeFixPets"
	root.Parent = workspace
	local neighbour = Mock.AddPlayer("PetNeighbour", 7272, { character = false })
	local realClock, realBuild = os.clock, PB.Build
	local stats = HF.Stats
	local function n(st, key)
		return tonumber(st[key]) or 0
	end
	local function petsFolder()
		local cfx = workspace:FindFirstChild("ClientFx")
		return cfx and cfx:FindFirstChild("HomePets")
	end

	local ok, err = pcall(function()
		if not cam then
			T.warn("HomeFx fix: no camera in the client world, pet budget skipped")
			return
		end
		-- 17 different pets (from the end of the catalog: keys no other scenario showed in a home yet)
		local ids = {}
		for i = #PC.Pets, 1, -1 do
			local d = PC.Pets[i]
			if type(d) == "table" and type(d.Id) == "string" and #ids < 17 then
				ids[#ids + 1] = d.Id
			end
		end
		if #ids < 17 then
			T.warn("HomeFx fix: fewer than 17 catalog pets, pet budget skipped")
			return
		end
		local garden, gym, valid = {}, {}, {}
		for i = 1, 12 do
			garden[#garden + 1] = i .. "=" .. ids[i]
			valid[i] = ids[i]
		end
		local ends = math.floor(workspace:GetServerTimeNow()) + 600
		local skills = { "Speed", "Physique", "Ability", "Defense", "Speed" }
		for i = 1, 5 do
			gym[#gym + 1] = i .. "=" .. ids[12 + i] .. ":" .. skills[i] .. ":" .. ends
		end
		local base = CFrame.new(-5600, 300, -5600)
		local function makeHome(index, cf)
			local f = Instance.new("Folder")
			f.Name = string.format("Spot_%02d", index)
			f.Parent = root
			local spot = { Index = index, PlotCFrame = cf, PlotSize = TC.PlotSize, Center = cf.Position, Folder = f }
			HB.PreparePlot(spot)
			HB.SetOwner(spot, neighbour)
			-- an endgame neighbour: 12 open garden places and the Training Place L5 (5 mats), all taken
			HB.BuildHome(spot, { Stations = { Press1 = 10, Collector = 5, House = 4, Garden = 8, Gym = 5, Kitchen = 4, Vault = 4 }, Prestige = 9 })
			if type(HB.SetGarden) == "function" then
				HB.SetGarden(spot, valid, 12)
			end
			f:SetAttribute("GardenSlots", 12)
			f:SetAttribute("GardenPets", table.concat(garden, ";"))
			f:SetAttribute("TrainingPets", table.concat(gym, ";"))
			return spot
		end
		local far = base * CFrame.new(0, 60, -600)
		cam.CFrame = CFrame.lookAt(far.Position, far.Position + Vector3.new(0, 0, -1))
		local a = makeHome(73, base)
		local b = makeHome(74, base * CFrame.new(0, 0, 150))
		KC.advance(1.0)
		local st0 = stats()
		local onA = 0 -- pets standing in home A / B right now (models in HomePets near their cushions)
		local function countAt(spot)
			local pf = petsFolder()
			local c = 0
			if not pf then
				return 0
			end
			local center = spot.PlotCFrame.Position
			for _, m in ipairs(pf:GetChildren()) do
				local okPivot, pivot = pcall(function()
					return m:GetPivot()
				end)
				if okPivot and pivot and (pivot.Position - center).Magnitude < 60 then
					c = c + 1
				end
			end
			return c
		end
		T.check(countAt(a) == 0 and countAt(b) == 0, "HomeFx fix: a full home far from the camera shows no pets")

		-- watches frames until `want` pets stand at `spot` (or `limit` frames). Placements per frame are counted on the
		-- pets that newly stand there (so any HomeFx is judged); first-time builds come from Stats().PetColdBuilds
		local function watch(spot, want, limit)
			local before = stats()
			local frames, worst, coldAlone, coldBad = 0, 0, 0, 0
			local standing = countAt(spot)
			local coldPrev = n(before, "PetColdBuilds")
			local reached = standing >= want
			while not reached and frames < limit do
				step(1)
				frames = frames + 1
				local now = countAt(spot)
				local cold = n(stats(), "PetColdBuilds")
				local dp, dc = now - standing, cold - coldPrev
				standing, coldPrev = now, cold
				worst = max(worst, dp)
				if dc > 0 then
					if dc == 1 and dp == 1 then
						coldAlone = coldAlone + 1
					else
						coldBad = coldBad + 1
					end
				end
				reached = now >= want
			end
			local after = stats()
			return {
				Frames = frames,
				Worst = worst,
				ColdAlone = coldAlone,
				ColdBad = coldBad,
				Reached = reached,
				HasStats = before.PetColdBuilds ~= nil and before.PetBuilds ~= nil and before.PetPoolHits ~= nil,
				Builds = n(after, "PetBuilds") - n(before, "PetBuilds"),
				Hits = n(after, "PetPoolHits") - n(before, "PetPoolHits"),
				Cold = n(after, "PetColdBuilds") - n(before, "PetColdBuilds"),
			}
		end

		-- 1. the first approach to home A: 17 pets (first-time builds) fill in over frames, one cold build per frame
		cam.CFrame = CFrame.lookAt((base * CFrame.new(0, 40, -70)).Position, base.Position)
		local r1 = watch(a, 17, 160)
		onA = countAt(a)
		local function info(label, r)
			T.info(string.format("HomeFx fix: %s: %d frames, at most %d a frame, %d built (%d first-time), %d from the pool", label, r.Frames, r.Worst, r.Builds, r.Cold, r.Hits))
		end
		info("first approach to home A", r1)
		T.check(r1.Reached and onA == 17, "HomeFx fix: a full neighbour home (12 garden places + Training Place L5) shows all 17 of its pets", onA .. " pets after " .. r1.Frames .. " frames")
		T.check(r1.Worst <= 3 and r1.Frames >= 6, "HomeFx fix: ...built over several frames, never more than 3 in one (the review saw 13 in one frame)",
			"at most " .. r1.Worst .. " in a frame, " .. r1.Frames .. " frames")
		T.check(r1.HasStats and r1.ColdBad == 0 and (r1.Cold == 0 or r1.ColdAlone == r1.Cold), "HomeFx fix: ...a first-time build is alone in its frame (Stats().PetColdBuilds)",
			r1.Cold .. " first-time builds, " .. r1.ColdAlone .. " alone, " .. r1.ColdBad .. " shared a frame")
		local placedOk = true
		local gardenStation = a.Folder:FindFirstChild("Station_Garden", true)
		local pf = petsFolder()
		for slot = 1, 12 do
			local att = gardenStation and gardenStation:FindFirstChild("Spot" .. slot, true)
			local found = false
			for _, m in ipairs(pf and pf:GetChildren() or {}) do
				local okPivot, pivot = pcall(function()
					return m:GetPivot()
				end)
				if att and okPivot and pivot and (Vector3.new(pivot.X, 0, pivot.Z) - Vector3.new(att.WorldPosition.X, 0, att.WorldPosition.Z)).Magnitude < 0.6 then
					found = true
				end
			end
			if not found then
				placedOk = false
			end
		end
		T.check(placedOk, "HomeFx fix: ...each Garden pet on its own cushion")

		-- 2. home B with the same 17 pets while A still shows them: no pooled model to take, every one a build. A
		-- simulated CPU clock (5 ms per PetBuilder.Build, reset every frame) shows the time budget: one per frame
		local spent, frameAt = 0, -1
		os.clock = function()
			if Mock.Clock.frame ~= frameAt then
				frameAt = Mock.Clock.frame
				spent = 0
			end
			return Mock.Clock.now + spent
		end
		PB.Build = function(...)
			spent = spent + 0.005
			return realBuild(...)
		end
		local mid = base * CFrame.new(0, 0, 75)
		cam.CFrame = CFrame.lookAt((mid * CFrame.new(-30, 40, 0)).Position, mid.Position)
		local r2 = watch(b, 6, 120)
		local onB = countAt(b)
		info("home B with a 5 ms build", r2)
		T.check(r2.Reached and r2.Worst <= 1 and r2.Frames >= 6, "HomeFx fix: at 5 ms a build, the 4 ms frame budget lets only one build in per frame",
			"at most " .. r2.Worst .. " in a frame, " .. r2.Frames .. " frames, " .. onB .. " pets in home B")
		-- the same builds without the slow clock: the count cap (3 a frame) is the limit. (Put back between two
		-- frames: the next os.clock() read is a frame later, so the clock never runs backwards for anyone.)
		PB.Build = realBuild
		os.clock = realClock
		local r3 = watch(b, 17, 160)
		info("home B at normal speed", r3)
		onB = countAt(b)
		T.check(r3.Reached and onB == 17 and r3.Worst == 3, "HomeFx fix: ...and at a normal speed 3 a frame (no more) until all 17 stand", onB .. " pets, at most " .. r3.Worst .. " in a frame")
		T.check(countAt(a) == 17, "HomeFx fix: ...home A keeps its pets meanwhile", tostring(countAt(a)))

		-- 3. walking away: both homes put their pets away into the pool (<= 20 models, unparented)
		local away = base * CFrame.new(0, 60, -700)
		cam.CFrame = CFrame.lookAt(away.Position, away.Position + Vector3.new(0, 0, -1))
		KC.advance(1.5)
		local st3 = stats()
		pf = petsFolder()
		local left = 0
		for _, m in ipairs(pf and pf:GetChildren() or {}) do
			local key = m:GetAttribute("PetKey")
			for _, id in ipairs(ids) do
				if key == id then
					left = left + 1
				end
			end
		end
		T.check(left == 0 and countAt(a) == 0 and countAt(b) == 0, "HomeFx fix: homes out of range put their pets away", left .. " test pets still in HomePets")
		T.check(n(st3, "PetPool") >= 17 and n(st3, "PetPool") <= 20, "HomeFx fix: ...into a small pool (20 models at most, the oldest destroyed first)", "pool " .. n(st3, "PetPool"))

		-- 4. walking back to home A: its pets come back from the pool (no new build), on their cushions
		cam.CFrame = CFrame.lookAt((base * CFrame.new(0, 40, -70)).Position, base.Position)
		local r4 = watch(a, 17, 160)
		info("back to home A", r4)
		T.check(r4.Reached and countAt(a) == 17 and r4.Worst <= 3, "HomeFx fix: walking back, home A's 17 pets return (at most 3 a frame)", countAt(a) .. " pets, at most " .. r4.Worst .. " in a frame")
		-- (both homes show the same 17 pets: whichever 20 models the pool kept, every one home A needs is there)
		T.check(r4.HasStats and r4.Hits >= 17 and r4.Builds == 0, "HomeFx fix: ...re-parented from the pool instead of built again",
			r4.Hits .. " from the pool, " .. r4.Builds .. " built")
		local st4 = stats()
		T.check(n(st4, "PetFrameMost") <= 3 and n(st4, "PetFrameMost") >= 1, "HomeFx fix: Stats().PetFrameMost: never more than 3 pets placed in one frame", tostring(st4.PetFrameMost))
		T.check(n(st4, "PetBuilds") > n(st0, "PetBuilds") and n(st4, "PetColdBuilds") >= n(st0, "PetColdBuilds"), "HomeFx fix: Stats() counts the pet builds")
	end)
	-- put everything back (also when a check above raised)
	os.clock = realClock
	PB.Build = realBuild
	if cam and savedCam then
		cam.CFrame = savedCam
	end
	root:Destroy()
	Mock.RemovePlayer(neighbour)
	KC.advance(1.5)
	if not ok then
		T.fail("HomeFx fix: pet budget scenario raised an error", tostring(err))
	end
	local pf = petsFolder()
	local leftover = 0
	for _, m in ipairs(pf and pf:GetChildren() or {}) do
		local okPivot, pivot = pcall(function()
			return m:GetPivot()
		end)
		if okPivot and pivot and pivot.Position.X < -5000 then
			leftover = leftover + 1
		end
	end
	T.check(leftover == 0, "HomeFx fix: removed homes leave no pets behind", leftover .. " left")
	local warned = nil
	for i = outputBefore + 1, #Mock.Output do
		local o = Mock.Output[i]
		if o.kind == "warn" and o.text:find("HomeFx", 1, true) then
			warned = o.text
		end
	end
	T.check(warned == nil and #Mock.Errors == errorsBefore, "HomeFx fix: no errors or warnings from HomeFx (pets)", tostring(warned))
	KC.flushErrors("client_p2fix_pets")
end)

return S
