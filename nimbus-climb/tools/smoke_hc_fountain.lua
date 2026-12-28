-- smoke_hc_fountain.lua: the held-calls lane `hc-fountain` (owner decisions 73 and 76, .superpowers/held-calls/WAVE_hc-fountain.md):
-- "the fountain in the home is too bright", the owner's pick A "Soft". Server world, booted.
--
--   hc_fountain_soft     every level (1-3) placed on a plot the way the game does it (HomeBuilder.SetStation):
--                          * lights: level 1 = Brightness 0.35, Range 8 on both lit lamps; levels 2 and 3 add up to
--                            the same light (sum of Brightness x the colour's luminance within 10%), and on the ground
--                            and on the stone no point gets more than 1.1 x level 1's brightest one (a simple falloff)
--                          * the opaque mesh part "Fixed" is drawn in 226, 226, 232 and the water "Glass" in white, High
--                            and _low, dressed by the real MeshLibrary with the shipped manifests, and still after every
--                            LOD swap (High, Low, Hide, High)
--                          * the Part build (no mesh yet, or none on this device) carries the same tint, its water,
--                            lamps and splash do not; the model the Blender kit bakes from stays untinted (no double tint)
--                          * every Neon part (lamps, the level 3 crystal) is no brighter than level 1's lamp, and
--                            keeps a colour (its weakest channel at most the lamp's own 140)
--                          * the living sky's lamp code does not know the parts that hold these lights
--   hc_fountain_only     nothing else moves: the other stations' lanterns stay at 1.2 / 12, no other station and nothing in
--                        the lobby carries the tint
-- Mock only: the numbers the engine is given, not how bright the screen gets. Plain Lua 5.1 syntax only.

local K = _G.K
if not K or not K.startMatch then
	return {} -- the client half: nothing here
end
local T = K.T
local guarded = K.guarded
local fmt = string.format
local RS = game:GetService("ReplicatedStorage")
local S = {}

local TINT = Color3.fromRGB(226, 226, 232)
local LAMP = Color3.fromRGB(255, 214, 140) -- level 1's lamp, as it is

local function requireAt(key)
	local inst = K.moduleInstance(key)
	if not inst then
		return nil
	end
	local ok, mod = pcall(require, inst)
	return ok and type(mod) == "table" and mod or nil
end

local function lum(c)
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

local function same(a, b)
	return math.abs(a.R - b.R) < 0.003 and math.abs(a.G - b.G) < 0.003 and math.abs(a.B - b.B) < 0.003
end

local function hex(c)
	return fmt("%d,%d,%d", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end

local function find(root, class)
	local out = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA(class) then
			out[#out + 1] = d
		end
	end
	return out
end

local function plot(name, at)
	local TC = requireAt("shared/TycoonCatalog")
	local HB = requireAt("server/Services/HomeBuilder")
	local root = Instance.new("Folder")
	root.Name = name
	root.Parent = workspace
	local folder = Instance.new("Folder")
	folder.Name = "Spot_91"
	folder.Parent = root
	local spot = { Index = 91, PlotCFrame = at, PlotSize = TC.PlotSize, Center = at.Position, Folder = folder }
	HB.PreparePlot(spot)
	return HB, TC, spot, root
end

-- a private MeshLibrary (smoke_p6_lod's pattern) with the six shipped fountain manifests, every key ready
local function privateLib()
	local box = Instance.new("Folder")
	box.Name = "HcFountainLib"
	local lib = K.moduleInstance("shared/MeshLibrary"):Clone()
	lib.Parent = box
	local mans = Instance.new("Folder")
	mans.Name = "MeshManifests"
	mans.Parent = box
	local lines, keys = { "return {" }, {}
	for level = 1, 3 do
		for _, tail in ipairs({ "", "_low" }) do
			local key = "home_fountain_" .. level .. tail
			keys[#keys + 1] = key
			lines[#lines + 1] = fmt("\t%s = %d,", key, 1000 + #keys)
			local m = Instance.new("ModuleScript")
			m.Name = key
			m.Source = K.moduleInstance("shared/MeshManifests/" .. key).Source
			m.Parent = mans
		end
	end
	lines[#lines + 1] = "}"
	local ids = Instance.new("ModuleScript")
	ids.Name = "MeshIds"
	ids.Source = table.concat(lines, "\n")
	ids.Parent = box
	local root = Instance.new("Folder")
	root.Name = "MeshLibrary"
	root.Parent = box
	box.Parent = RS
	local ML = require(lib)
	ML._Configure({ Root = root })
	for _, key in ipairs(keys) do
		local wrapper, inner = Instance.new("Model"), Instance.new("Model")
		inner.Parent = wrapper
		for _, p in ipairs(ML.Manifest(key).Parts) do
			local part = Instance.new("MeshPart")
			part.Name = p.name
			part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
			part.CFrame = CFrame.new(p.center[1], p.center[2], p.center[3])
			part.Parent = inner
		end
		local tpl = ML._Fit(key, wrapper)
		tpl:SetAttribute("ML_Status", "ready")
		tpl.Parent = root
	end
	return ML, box
end

-- the light at a point from every lamp (falls to 0 at Range)
local function lightAt(lights, pos)
	local sum = 0
	for _, l in ipairs(lights) do
		local k = math.max(0, 1 - (l.Parent.Position - pos).Magnitude / l.Range)
		sum = sum + l.Brightness * lum(l.Color) * k * k
	end
	return sum
end

S.hc_fountain_soft = guarded("hc_fountain_soft", function()
	local Config = K.config()
	local at = CFrame.new(-4700, 300, -4700)
	local HB, TC, spot, root = plot("SmokeHcFountain", at)
	local ML, box = privateLib()
	local def = TC.Get("DecorFountain")
	local centre = at * def.Slot.CFrame
	local ref = nil
	for level = 1, 3 do
		local tag = "home fountain level " .. level .. ": "
		local m = HB.SetStation(spot, "DecorFountain", level)
		if not T.check(m ~= nil and def.MaxLevel == 3, tag .. "(setup) placed") then
			return
		end
		-- the light
		local lights, total, shape = find(m, "PointLight"), 0, {}
		for _, l in ipairs(lights) do
			total = total + l.Brightness * lum(l.Color)
			shape[#shape + 1] = fmt("%.3f/%g", l.Brightness, l.Range)
		end
		local ground, stone = 0, 0
		for a = 0, 350, 10 do
			local dir = CFrame.Angles(0, math.rad(a), 0)
			for r = 1, 14 do
				ground = math.max(ground, lightAt(lights, (centre * dir * CFrame.new(0, 0, -r)).Position))
			end
			for y = 0.5, 7.5, 0.5 do
				stone = math.max(stone, lightAt(lights, (centre * dir * CFrame.new(0, y, y > 1.4 and -1.3 or -3.3)).Position))
			end
		end
		T.check(#lights == level + 1, tag .. "(setup) every other lamp is lit", tostring(#lights))
		if level == 1 then
			ref = { Total = total, Ground = ground, Stone = stone }
			local ok = #lights == 2
			for _, l in ipairs(lights) do
				ok = ok and math.abs(l.Brightness - 0.35) < 1e-4 and l.Range == 8 and same(l.Color, LAMP)
			end
			T.check(ok, tag .. "both lights Brightness 0.35, Range 8, warm as before", table.concat(shape, " "))
		else
			local ok = true
			for _, l in ipairs(lights) do
				ok = ok and l.Range == 8
			end
			T.check(ok and total <= 0.7 * lum(LAMP) * 1.1 and total >= 0.7 * lum(LAMP) * 0.9, tag .. "all lamps together give level 1's light in look A",
				fmt("%s, sum %.3f", table.concat(shape, " "), total))
			T.check(ground <= ref.Ground * 1.1 and stone <= ref.Stone * 1.1 and ground < 0.4, tag .. "no point on the ground or the stone is lit more than at level 1",
				fmt("ground %.3f (level 1 %.3f), stone %.3f (%.3f)", ground, ref.Ground, stone, ref.Stone))
		end
		local names = Config.Sky.Lamps.Names
		local known = false
		for _, l in ipairs(lights) do
			known = known or names[l.Parent.Name] ~= nil
		end
		T.check(not known, tag .. "the living sky's lamp code (Config.Sky.Lamps.Names) never rewrites these lights")

		-- the Part build: the tint on everything but the water and the lamps
		local plain = HB.BuildStationModel("DecorFountain", level)
		local pd, md = find(plain, "BasePart"), find(m, "BasePart")
		local bad, tinted, neon = {}, 0, {}
		for i, p in ipairs(pd) do
			local q = md[i]
			local glow = p.Material == Enum.Material.Neon
			local want = p.Color
			if not glow and p.Material ~= Enum.Material.Glass then
				want = Color3.new(want.R * TINT.R, want.G * TINT.G, want.B * TINT.B)
				tinted = tinted + 1
			end
			if not q or q.Name ~= p.Name or not same(q.Color, want) then
				bad[#bad + 1] = p.Name .. " " .. (q and hex(q.Color) or "gone")
			end
			if glow and (lum(q.Color) > lum(LAMP) + 0.003 or math.min(q.Color.R, q.Color.G, q.Color.B) > 140.5 / 255) then
				neon[#neon + 1] = p.Name .. " " .. hex(q.Color)
			end
		end
		T.check(#pd == #md and tinted > 0 and #bad == 0, tag .. "the Part build carries the stone tint 226,226,232; water and lamps do not",
			fmt("%d wrong: %s", #bad, table.concat(bad, "; "):sub(1, 300)))
		T.check(#neon == 0, tag .. "no lamp or crystal glows brighter or whiter than level 1's lamp", table.concat(neon, "; "))
		plain:Destroy()

		-- the mesh, High and _low, through every LOD swap
		local key = "home_fountain_" .. level
		local wrong, seen = {}, {}
		m:SetAttribute("ML_DressKey", key)
		ML.Dress(m, key)
		K.advance(0.2)
		for _, lod in ipairs({ "High", "Low", "Hide", "High", "Low" }) do
			ML.SetLod(m, lod)
			local mesh = m:FindFirstChild("ML_Mesh")
			local fixed, glass = mesh and mesh:FindFirstChild("Fixed"), mesh and mesh:FindFirstChild("Glass")
			if fixed then
				seen[tostring(fixed:GetAttribute("ML_Key"))] = true
			end
			if not (fixed and glass and same(fixed.Color, TINT) and same(glass.Color, Color3.new(1, 1, 1))) then
				wrong[#wrong + 1] = lod .. " " .. (fixed and hex(fixed.Color) or "no mesh")
			end
		end
		T.check(seen[key] and seen[key .. "_low"], tag .. "(setup) the High and the _low mesh were both shown")
		T.check(#wrong == 0, tag .. "the mesh stone is 226,226,232 and its water white, High and _low, after every LOD swap", table.concat(wrong, "; "))
		local after = 0
		for _, l in ipairs(find(m, "PointLight")) do
			after = after + l.Brightness * lum(l.Color)
		end
		T.check(math.abs(after - total) < 1e-6, tag .. "dressing and LOD swaps leave the lights alone")
	end
	ML._Reset()
	root:Destroy()
	box:Destroy()
	K.flushErrors("hc_fountain_soft")
end)

S.hc_fountain_only = guarded("hc_fountain_only", function()
	local HB, TC, spot, root = plot("SmokeHcFountainOnly", CFrame.new(-4700, 300, -4200))
	local lit, off, tints = 0, {}, {}
	for _, def in ipairs(TC.Stations) do
		if def.Id ~= "DecorFountain" then
			local m = HB.SetStation(spot, def.Id, def.MaxLevel)
			if m and m:GetAttribute("ML_Tint") ~= nil then
				tints[#tints + 1] = def.Id
			end
			for _, l in ipairs(m and find(m, "PointLight") or {}) do
				if l.Parent.Name == "Lantern" then
					lit = lit + 1
					if l.Brightness ~= 1.2 or l.Range ~= 12 then
						off[#off + 1] = def.Id
					end
				end
			end
		end
	end
	T.check(lit >= 6 and #off == 0, "home fountain only: every other station's lanterns keep Brightness 1.2, Range 12", fmt("%d lit; off: %s", lit, table.concat(off, ", ")))
	local lobby = workspace:FindFirstChild("NimbusLobby")
	for _, d in ipairs(lobby and lobby:GetDescendants() or {}) do
		if d:GetAttribute("ML_Tint") ~= nil and d.Name ~= "Station_DecorFountain" then
			tints[#tints + 1] = d:GetFullName()
		end
	end
	T.check(lobby ~= nil and #tints == 0, "home fountain only: no other station and nothing in the lobby (its fountain too) is tinted", table.concat(tints, ", "))
	root:Destroy()
	K.flushErrors("hc_fountain_only")
end)

return S
