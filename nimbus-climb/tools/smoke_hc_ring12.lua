-- smoke_hc_ring12.lua: the held-calls lane `hc-ring12` (owner decisions 77 and 80, .superpowers/held-calls/WAVE_hc-ring12.md): 12 homes on a
-- smaller ring (map B: radius 300, one home every 30 degrees). Loaded by tools/smoke.py in both worlds (server scenarios only):
--   hc_r12_meshes  (pure) the baked meshes: every place of one kind is the same build in its own frame (one bake dresses them all: 4
--                  spoke bridges, the junctions, both garden bridges), and every committed mesh fits its place (0 LayoutSig misses)
--   hc_r12_map     (server) the map: 12 homes at 30 x k - 15 degrees, 4 plaza bridges, gardens, Altar, shop, Arena bridge where the owner's
--                  picture shows them; the lobby zone ends at the street
--   hc_r12_gaps    (server) nothing touches: the clear room between every two islands that no bridge joins
--   hc_r12_walk    (server) a walking player gets everywhere from the spawn: every gate and yard, the whole street round, both gardens,
--                  the shop, the Altar, the Arena; no hole in a floor
--   hc_r12_saves   (server) a saved SpotIndex of 13 to 16 (and junk) loads through the real load: only the hint goes, the rest is equal,
--                  and stays equal in the save written afterwards
--   hc_r12_upload  (server) the ids of the 23 kinds baked for this ring: never the live game's old ids; until the upload none of them is
--                  dressed (the plain blocks stay), after it every place of them is
--   hc_r12_full    (server) 12 homes taken: a 13th player gets a clear message at every door, no error, and a home once one is free
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"
local fmt = string.format
if CONTEXT ~= "server" then
	return {}
end

local S = {}
local K = _G.K
local advance = K.advance

-- the 23 mesh kinds baked for this ring -> the id of the mesh the live game wears on the OLD ring. Those assets stay as they are: a new
-- mesh is a new asset (tools/upload_assets.py creates it, blender/upload_state.json keeps the old id under previousAssetIds)
local OLD_IDS = {
	arena_bridge = 121062021802328, cloud_garden_blossom = 100113711682749, cloud_garden_pond = 135794055027047, cloud_plaza = 114746028676411,
	floor_altar_bridge = 99073720893384, floor_garden_blossom_2 = 126191512332656, floor_garden_blossom_3 = 100283798912883,
	floor_garden_blossom_4 = 115828940234480, floor_garden_bridge = 78197829150708, floor_garden_pond_2 = 88821605329936,
	floor_garden_pond_3 = 120797400585571, floor_garden_pond_4 = 134591410639022, floor_junction_altar = 78039164478789,
	floor_junction_arena = 105306597194944, floor_junction_garden = 91035768622847, floor_junction_plain = 130785578565174,
	floor_junction_spoke = 120945248776590, floor_plaza_edges = 81628708403630, floor_plaza_lawnpatches = 97114761204192,
	floor_plaza_pathborders = 87170099442279, floor_plaza_paths = 121280972743461, floor_spoke = 95485479984979, prop_altar_sign = 99775863891501,
}

local function req(path)
	local inst = K.moduleInstance(path)
	local ok, m = pcall(function()
		return inst and require(inst)
	end)
	return ok and type(m) == "table" and m or nil
end
local function lobbyConfig()
	return K.config().Lobby
end
local function hdist(a, b)
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end
local function angleOf(p, o)
	return math.deg(math.atan2(p.Z - o.Z, p.X - o.X)) % 360
end
local function angleOff(a, b)
	return math.abs((a - b + 180) % 360 - 180)
end

----------------------------------------------------------------------------------------------------
-- hc_r12_meshes
----------------------------------------------------------------------------------------------------
S.hc_r12_meshes = guarded("hc_r12_meshes", function()
	local LB, SA, AB, ML = req("server/Services/LobbyBuilder"), req("server/Services/StormAltar"), req("server/Services/ArenaBuilder"), req("shared/MeshLibrary")
	if not T.check(LB and SA and AB and ML, "ring12 meshes: (setup) the builders load") then
		return
	end
	local list = {}
	local realStatus = ML.Status
	ML.Status = function()
		return "ready" -- every kind counts as uploaded: only the layout signature decides
	end
	local ok, err = pcall(function()
		LB._Kit = { Targets = {}, Clouds = {} }
		local info = LB.Build()
		SA._Kit = { Targets = {} }
		SA.Build(info)
		AB._Kit = { Targets = {}, Clouds = {} }
		AB.Build(info)
	end)
	ML.Status = realStatus
	for _, builder in ipairs({ LB, SA, AB }) do
		for _, rec in ipairs(builder._Kit and builder._Kit.Targets or {}) do
			list[#list + 1] = { Key = rec.Key, Target = rec.Target, Origin = rec.Origin, Scale = rec.Scale, Keep = rec.Keep, Mesh = builder._Mesh } -- each builder's own rule
		end
		builder._Kit = nil
	end
	T.check(ok, "ring12 meshes: the lobby, the Altar and the Arena build", tostring(err))

	-- the signature reads positions and sizes only: which way every part is turned in the place's own frame (a quarter turn of a box is no
	-- difference), so a part that keeps one world direction (the bridge puff, the rail posts) shows
	local function turned(target, origin)
		local inv, sum = origin:Inverse(), 0
		local parts = target:GetDescendants()
		parts[#parts + 1] = target
		for _, d in ipairs(parts) do
			if d:IsA("BasePart") and d.Transparency < 0.99 then
				local look = (inv * d.CFrame).LookVector
				if math.abs(look.Y) < 0.5 then
					local t = 4 * math.atan2(look.X, look.Z)
					sum = sum + math.cos(t) + 0.6 * math.sin(t)
				end
			end
		end
		return sum
	end

	-- one build per kind
	local kinds, order = {}, {}
	for _, rec in ipairs(list) do
		local man = ML.Manifest(rec.Key)
		local att = man and man.Attachments and man.Attachments.LayoutSig
		if att then
			local n, a, b = rec.Mesh.Signature(rec.Target, rec.Origin, rec.Scale, rec.Keep)
			local k = kinds[rec.Key]
			if not k then
				k = { n = n, a = a, b = b, count = 0, off = 0, miss = 0, pos = att.Pos or att.pos, turn = turned(rec.Target, rec.Origin) }
				kinds[rec.Key] = k
				order[#order + 1] = rec.Key
			end
			k.count = k.count + 1
			local tol = 0.05 + n * 1e-4
			if n ~= k.n or math.abs(a - k.a) > tol or math.abs(b - k.b) > tol then
				k.off = k.off + 1
			elseif math.abs(turned(rec.Target, rec.Origin) - k.turn) > 0.02 + n * 1e-3 then
				k.off = k.off + 1
			end
			if n ~= k.pos[1] or math.abs(a - k.pos[2]) > tol or math.abs(b - k.pos[3]) > tol then
				k.miss = k.miss + 1
			end
		end
	end
	table.sort(order)
	local same = T.tally("ring12 meshes: every place of a baked kind is the same build in its own frame")
	local missing, places = {}, 0
	for _, key in ipairs(order) do
		local k = kinds[key]
		same:case(k.off == 0, key .. ": " .. k.off .. " of " .. k.count .. " differ from the first")
		if k.miss > 0 then
			missing[#missing + 1] = key
			places = places + k.miss
			T.info(fmt("*ring12 bake: %-26s x%d  LayoutSig { %d, %.3f, %.3f }  (baked for { %s, %s, %s })", key, k.count, k.n, k.a, k.b, tostring(k.pos[1]), tostring(k.pos[2]), tostring(k.pos[3])))
		end
	end
	same:report()
	T.check(#order > 40, "ring12 meshes: (setup) the baked kinds were read", #order .. " kinds with a LayoutSig")
	T.eq(kinds.floor_spoke and kinds.floor_spoke.count, 4, "ring12 meshes: 4 spoke bridges")
	T.eq(table.concat(missing, " "), "", "ring12 meshes: every baked kind fits the build it dresses (" .. places .. " places miss their signature)")
	for _, name in ipairs({ "NimbusLobby", "BattleArena" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			f:Destroy()
		end
	end
	K.flushErrors("hc_r12_meshes")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_map
----------------------------------------------------------------------------------------------------
S.hc_r12_map = guarded("hc_r12_map", function()
	if not K.needBoot() then
		return
	end
	local L, info = lobbyConfig(), K.W.lobbyInfo
	local Config = K.config()
	local O = L.Origin
	T.eq(L.SpotCount, 12, "ring12 map: 12 homes")
	T.eq(L.SpotRingRadius, 300, "ring12 map: the ring's radius is 300")
	T.eq(L.ZoneRadius, L.SpotRingRadius - (L.PlotSize / 2 + 4 + 14), "ring12 map: the lobby zone ends at the street's inner edge")
	T.eq(#info.Spots, 12, "ring12 map: 12 homes are built")
	local at = T.tally("ring12 map: home k stands at 30 x k - 15 degrees on the ring, its number on its sign")
	for i, sp in ipairs(info.Spots) do
		local a, r = angleOf(sp.PlotCFrame.Position, O), hdist(sp.PlotCFrame.Position, O)
		at:case(angleOff(a, 30 * i - 15) < 0.1 and math.abs(r - 300) < 0.1, fmt("home %d at %.1f degrees, r %.1f", i, a, r))
		local said = false
		for _, d in ipairs(sp.Folder:GetDescendants()) do
			if d:IsA("TextLabel") and d.Text:match("%d+") == tostring(i) then
				said = true
			end
		end
		at:case(said, "home " .. i .. " says its number")
	end
	at:report()

	local roads = info.Folder:FindFirstChild("Roads")
	local spokes = {}
	for _, m in ipairs(roads and roads:GetChildren() or {}) do
		if m.Name == "Spoke" then
			local sum, n = Vector3.new(0, 0, 0), 0
			for _, d in ipairs(m:GetChildren()) do
				if d.Name == "Plank" then
					sum, n = sum + d.Position, n + 1
				end
			end
			spokes[#spokes + 1] = math.floor(angleOf(sum / math.max(n, 1), O) + 0.5)
		end
	end
	table.sort(spokes)
	T.eq(table.concat(spokes, " "), "30 150 210 330", "ring12 map: 4 plaza bridges, two beside the gates and two beside the shop")
	local gardens = info.Folder:FindFirstChild("Gardens")
	for name, angle in pairs({ Garden_BlossomGarden = 60, Garden_LilyPond = 120 }) do
		local g = gardens and gardens:FindFirstChild(name)
		local tag = g and g:FindFirstChild("NameTag")
		T.check(tag and angleOff(angleOf(tag.Position, O), angle) < 0.5, "ring12 map: " .. name .. " floats at " .. angle .. " degrees", tag and fmt("%.1f", angleOf(tag.Position, O)))
	end
	T.check(info.AltarSite and angleOff(angleOf(info.AltarSite.Position, O), 0) < 0.1, "ring12 map: the Storm Altar floats at 0 degrees", info.AltarSite and fmt("%.1f", angleOf(info.AltarSite.Position, O)))
	T.eq(info.ArenaAngle, 150, "ring12 map: the Arena bridge leaves at 150 degrees")
	T.check(angleOff(angleOf(info.Shop.Counter.Center, O), 270) < 12, "ring12 map: the shop stays behind the spawn")
	local AB = req("server/Services/ArenaBuilder")
	local arena = AB and AB.GetInfo()
	T.check(arena and arena.Link == "Bridge" and angleOff(angleOf(arena.Center.Position, O), 150) < 0.1, "ring12 map: the Arena stands on that ray, joined by its bridge", arena and tostring(arena.Link))

	-- the zone (stamina, music, Travel): the plaza, its bridges, the gardens and the shop; not a home, the street, the Altar
	local up = Vector3.new(0, 3, 0)
	local function polar(a, r)
		return O + Vector3.new(math.cos(math.rad(a)) * r, 3, math.sin(math.rad(a)) * r)
	end
	local zone = T.tally("ring12 map: Config.InLobbyZone follows the smaller ring")
	zone:case(Config.InLobbyZone(O + up), "the spawn is in it")
	zone:case(Config.InLobbyZone(O + L.ShopOffset + up), "the shop is in it")
	for _, a in ipairs({ 30, 150, 210, 330 }) do
		zone:case(Config.InLobbyZone(polar(a, 200)), "the middle of bridge " .. a .. " is in it")
	end
	for _, a in ipairs({ 60, 120 }) do
		zone:case(Config.InLobbyZone(polar(a, 201)), "garden " .. a .. " is in it")
	end
	for i, sp in ipairs(info.Spots) do
		zone:case(not Config.InLobbyZone(sp.PlotCFrame.Position + up), "home " .. i .. " is not in it")
		zone:case(not Config.InLobbyZone((sp.PlotCFrame * CFrame.new(0, 3, -47)).Position), "the street before home " .. i .. " is not in it")
	end
	zone:case(not Config.InLobbyZone(info.AltarSite.Position + up), "the Altar is not in it")
	zone:case(not Config.InLobbyZone(polar(0, 235)), "the Altar's bridge is not in it")
	zone:report()
	K.flushErrors("hc_r12_map")
end)

----------------------------------------------------------------------------------------------------
-- geometry helpers: the live world's visible parts seen from above
----------------------------------------------------------------------------------------------------
local function footprint(p)
	local h = p.Size * 0.5
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = p.CFrame:GetComponents()
	-- (almost every part stands upright: its two horizontal axes carry the outline; a tilted one widens it by Grow)
	local ex, ez = r01 * h.Y, r21 * h.Y
	local pts = {}
	for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
		pts[#pts + 1] = { x + s[1] * h.X * r00 + s[2] * h.Z * r02, z + s[1] * h.X * r20 + s[2] * h.Z * r22 }
	end
	local vy = math.abs(r10) * h.X + math.abs(r11) * h.Y + math.abs(r12) * h.Z
	return {
		P = pts, Lo = y - vy, Hi = y + vy, Grow = math.sqrt(ex * ex + ez * ez), X = x, Z = z,
		R = math.sqrt(h.X * h.X + h.Z * h.Z + h.Y * h.Y), Name = p.Name,
	}
end
local function segDist(px, pz, a, b)
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = dx * dx + dz * dz
	local t = l == 0 and 0 or math.max(0, math.min(1, ((px - a[1]) * dx + (pz - a[2]) * dz) / l))
	local ex, ez = px - a[1] - t * dx, pz - a[2] - t * dz
	return math.sqrt(ex * ex + ez * ez)
end
-- the clear distance of two outlines (<= 0: they overlap)
local function apart(A, B)
	local gap = -math.huge
	for _, P in ipairs({ A.P, B.P }) do
		for i = 1, 2 do
			local ex, ez = P[i + 1][1] - P[i][1], P[i + 1][2] - P[i][2]
			local l = math.sqrt(ex * ex + ez * ez)
			if l > 0 then
				local nx, nz = -ez / l, ex / l
				local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
				for _, q in ipairs(A.P) do
					local v = nx * q[1] + nz * q[2]
					a0, a1 = math.min(a0, v), math.max(a1, v)
				end
				for _, q in ipairs(B.P) do
					local v = nx * q[1] + nz * q[2]
					b0, b1 = math.min(b0, v), math.max(b1, v)
				end
				gap = math.max(gap, b0 - a1, a0 - b1)
			end
		end
	end
	if gap <= 0 then
		return gap - A.Grow - B.Grow
	end
	local best = math.huge
	for i = 1, 4 do
		local j = i % 4 + 1
		for k = 1, 4 do
			best = math.min(best, segDist(A.P[k][1], A.P[k][2], B.P[i], B.P[j]), segDist(B.P[k][1], B.P[k][2], A.P[i], A.P[j]))
		end
	end
	return best - A.Grow - B.Grow
end
local function footprints(root, skip)
	local out = {}
	for _, d in ipairs(root and root:GetDescendants() or {}) do
		if d:IsA("BasePart") and d.Transparency < 0.95 and not (skip and skip(d)) then
			out[#out + 1] = footprint(d)
		end
	end
	return out
end
local function nearest(A, B)
	local best, what = math.huge, ""
	for _, a in ipairs(A) do
		for _, b in ipairs(B) do
			local dx, dz = a.X - b.X, a.Z - b.Z
			if math.sqrt(dx * dx + dz * dz) - a.R - b.R < best then
				local d = apart(a, b)
				if d < best then
					best, what = d, a.Name .. " / " .. b.Name
				end
			end
		end
	end
	return best, what
end

----------------------------------------------------------------------------------------------------
-- hc_r12_gaps
----------------------------------------------------------------------------------------------------
S.hc_r12_gaps = guarded("hc_r12_gaps", function()
	if not K.needBoot() then
		return
	end
	local info = K.W.lobbyInfo
	local root = info.Folder
	local G = {}
	G.Plaza = footprints(root.Plaza)
	G.Shop = footprints(root.Shop, function(d)
		-- the neck that joins it to the plaza, and the Sky Trove, which stands on the plaza
		local m = d
		while m.Parent and m.Parent ~= root.Shop do
			m = m.Parent
		end
		return m.Name == "ShopNeck" or m.Name == "NeckPuff" or hdist(d.Position, lobbyConfig().Origin) < 150
	end)
	for _, g in ipairs(root.Gardens:GetChildren()) do
		G[g.Name] = footprints(g)
	end
	local altar = root:FindFirstChild("StormAltar", true) or workspace:FindFirstChild("StormAltar", true)
	G.Altar = footprints(altar and altar:FindFirstChild("Island"))
	G.AltarBridge = footprints(altar, function(d)
		return d:IsDescendantOf(altar.Island)
	end)
	for i, sp in ipairs(info.Spots) do
		G["Home" .. i] = footprints(sp.Folder)
	end
	G.Street = {}
	for _, m in ipairs(root.Roads:GetChildren()) do
		if m.Name ~= "Spoke" then
			for _, f in ipairs(footprints(m)) do
				G.Street[#G.Street + 1] = f
			end
		end
	end
	G.Arena = footprints(workspace.BattleArena:FindFirstChild("ArenaBridge", true))
	T.check(#G.Plaza > 500 and #G.Altar > 20 and #G.Street > 60 and #G.Arena > 20, "ring12 gaps: (setup) the islands were read", fmt("plaza %d, altar %d, street %d, arena bridge %d", #G.Plaza, #G.Altar, #G.Street, #G.Arena))
	-- { a, b, the least clear room in studs }: islands no bridge joins at that place
	local list = {
		{ "Garden_BlossomGarden", "Plaza", 8 }, { "Garden_LilyPond", "Plaza", 8 }, { "Altar", "Plaza", 8 }, { "AltarBridge", "Plaza", 8 },
		{ "Shop", "Street", 8 }, { "Shop", "Home9", 8 }, { "Shop", "Home10", 8 },
		{ "Garden_BlossomGarden", "Home2", 6 }, { "Garden_BlossomGarden", "Home3", 6 }, { "Garden_LilyPond", "Home4", 6 }, { "Garden_LilyPond", "Home5", 6 },
		{ "Altar", "Home1", 6 }, { "Altar", "Home12", 6 }, { "AltarBridge", "Home1", 4 }, { "AltarBridge", "Home12", 4 },
		{ "Arena", "Home5", 3 }, { "Arena", "Home6", 3 },
	}
	for i = 1, #info.Spots do
		list[#list + 1] = { "Home" .. i, "Home" .. (i % #info.Spots + 1), 8 }
	end
	local told = {}
	for _, p in ipairs(list) do
		if G[p[1]] and G[p[2]] then
			local d, what = nearest(G[p[1]], G[p[2]])
			T.check(d >= p[3], fmt("ring12 gaps: %s and %s stand clear (>= %d studs)", p[1], p[2], p[3]), fmt("%.1f (%s)", d, what))
			told[#told + 1] = fmt("%s - %s %s", p[1], p[2], d < 1e5 and fmt("%.1f", d) or "far")
		else
			T.fail("ring12 gaps: " .. p[1] .. " / " .. p[2] .. " exist")
		end
	end
	T.info("*ring12 gaps (studs): " .. table.concat(told, ", "))
	K.flushErrors("hc_r12_gaps")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_walk: a flood over 1-stud cells. Ground = the highest collidable top a player can stand on; a player (radius BODY) steps up or
-- down at most STEP between neighbouring cells, so rails, hedges and walls stop it and a hole ends it.
----------------------------------------------------------------------------------------------------
S.hc_r12_walk = guarded("hc_r12_walk", function()
	if not K.needBoot() then
		return
	end
	local L, info = lobbyConfig(), K.W.lobbyInfo
	local O = L.Origin
	local STEP, BODY = 1.3, 0.8
	local W = 4096
	local ground, wall = {}, {}
	local function key(ix, iz)
		return (ix + 2048) * W + iz + 2048
	end
	-- fn(key) for every cell centre inside the outline grown by `grow`
	local function raster(f, grow, fn)
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, q in ipairs(f.P) do
			x0, x1, z0, z1 = math.min(x0, q[1]), math.max(x1, q[1]), math.min(z0, q[2]), math.max(z1, q[2])
		end
		local e = {}
		for i = 1, 2 do
			local a, b, c = f.P[i], f.P[i + 1], f.P[(i + 1) % 4 + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local l = math.sqrt(dx * dx + dz * dz)
			if l < 1e-6 then
				return
			end
			local nx, nz = -dz / l, dx / l
			local v0, v1 = nx * a[1] + nz * a[2], nx * c[1] + nz * c[2]
			e[i] = { nx, nz, math.min(v0, v1) - grow, math.max(v0, v1) + grow }
		end
		for ix = math.floor(x0 - grow - O.X), math.ceil(x1 + grow - O.X) do
			for iz = math.floor(z0 - grow - O.Z), math.ceil(z1 + grow - O.Z) do
				local x, z = ix + O.X, iz + O.Z
				local v1, v2 = e[1][1] * x + e[1][2] * z, e[2][1] * x + e[2][2] * z
				if v1 >= e[1][3] and v1 <= e[1][4] and v2 >= e[2][3] and v2 <= e[2][4] then
					fn(key(ix, iz))
				end
			end
		end
	end
	local solid = {}
	for _, rootName in ipairs({ "NimbusLobby", "BattleArena" }) do
		for _, d in ipairs(workspace[rootName]:GetDescendants()) do
			if d:IsA("BasePart") and d.CanCollide then
				local f = footprint(d)
				if f.Hi > O.Y - 6 and f.Lo < O.Y + 7 then
					f.Part = d
					solid[#solid + 1] = f
				end
			end
		end
	end
	-- two passes: the floors (the highest top a player can stand on), then everything that stands over a floor in body height
	for _, f in ipairs(solid) do
		if f.Hi <= O.Y + 5 then -- (the Altar's deck lies 3 studs up)
			raster(f, 0.02, function(k)
				if not ground[k] or f.Hi > ground[k] then
					ground[k] = f.Hi
				end
			end)
		end
	end
	for _, f in ipairs(solid) do
		if f.Hi > O.Y - 0.5 then
			raster(f, BODY, function(k)
				local g = ground[k]
				if g and f.Hi > g + STEP and f.Lo < g + 4.5 then
					wall[k] = true
				end
			end)
		end
	end
	local function flood(from, allowed)
		local start = key(math.floor(from.X - O.X + 0.5), math.floor(from.Z - O.Z + 0.5))
		local seen, queue, head = {}, {}, 1
		if ground[start] and not wall[start] then
			seen[start], queue[1] = true, start
		end
		while queue[head] do
			local k = queue[head]
			head = head + 1
			for _, d in ipairs({ 1, -1, W, -W }) do
				local n = k + d
				if not seen[n] and ground[n] and not wall[n] and math.abs(ground[n] - ground[k]) <= STEP then
					if not allowed or allowed(math.floor(n / W) - 2048, n % W - 2048) then
						seen[n] = true
						queue[#queue + 1] = n
					end
				end
			end
		end
		return seen, #queue
	end
	local function reaches(seen, p, r)
		local ix, iz = math.floor(p.X - O.X + 0.5), math.floor(p.Z - O.Z + 0.5)
		r = r or 2
		for dx = -r, r do
			for dz = -r, r do
				if seen[key(ix + dx, iz + dz)] then
					return true
				end
			end
		end
		return false
	end
	local seen, n = flood(info.SpawnCFrame.Position)
	T.check(n > 40000, "ring12 walk: (setup) the flood leaves the spawn", n .. " cells")
	local homes = T.tally("ring12 walk: from the spawn on foot to every home's gate and into its yard")
	for i, sp in ipairs(info.Spots) do
		homes:case(reaches(seen, (sp.GateCFrame * CFrame.new(0, 0, -6)).Position), "home " .. i .. ": its gate")
		homes:case(reaches(seen, sp.PlotCFrame.Position, 4), "home " .. i .. ": its yard")
	end
	homes:report()
	local function polar(a, r)
		return O + Vector3.new(math.cos(math.rad(a)) * r, 0, math.sin(math.rad(a)) * r)
	end
	T.check(reaches(seen, polar(60, 211)), "ring12 walk: ...to the Blossom Garden")
	T.check(reaches(seen, polar(120, 211)), "ring12 walk: ...to the Lily Pond")
	T.check(reaches(seen, O + L.ShopOffset + Vector3.new(0, 0, 10), 3), "ring12 walk: ...to the shop")
	local SA, AB = req("server/Services/StormAltar"), req("server/Services/ArenaBuilder")
	local landing = SA and SA.GetLanding()
	T.check(landing and reaches(seen, landing.Position), "ring12 walk: ...to the Storm Altar's landing", tostring(landing and landing.Position))
	T.check(reaches(seen, AB.GetInfo().Spawn.Position, 3), "ring12 walk: ...over the bridge to the Battle Arena", tostring(AB.GetInfo().Spawn.Position))
	-- the street's corners: every rail runs along the deck's edge. Not over the open sky (a hole before it), not across the walkway
	local corners = T.tally("ring12 walk: every street corner: the rails follow the edge of the deck")
	for _, m in ipairs(info.Folder.Roads:GetChildren()) do
		if m.Name:match("^Junction") then
			local planks, ropes = {}, 0
			for _, d in ipairs(m:GetChildren()) do
				if d.Name == "Plank" then
					planks[#planks + 1] = d
				end
			end
			local function onDeck(at, slack)
				for _, plank in ipairs(planks) do
					local q = plank.CFrame:PointToObjectSpace(at)
					if math.abs(q.X) <= plank.Size.X / 2 + slack and math.abs(q.Z) <= plank.Size.Z / 2 + slack then
						return true
					end
				end
				return false
			end
			for _, d in ipairs(m:GetDescendants()) do
				if d.Name == "RailRope" then
					ropes = ropes + 1
					for i = 1, 9 do
						local at = (d.CFrame * CFrame.new(0, 0, (i / 10 - 0.5) * d.Size.Z)).Position
						local edge = false
						for k = 0, 15 do
							local w = k * math.pi / 8
							edge = edge or not onDeck(at + Vector3.new(math.cos(w) * 2.4, 0, math.sin(w) * 2.4), 0)
						end
						corners:case(onDeck(at, 0.4), fmt("%s: a rail over the open sky at %.0f, %.0f", m.Name, at.X, at.Z))
						corners:case(edge, fmt("%s: a rail across the walkway at %.0f, %.0f", m.Name, at.X, at.Z))
					end
				end
			end
			corners:case(ropes >= 3, m.Name .. ": (setup) its rails were read")
		end
	end
	corners:report()
	-- the Arena corner: from the end of the street's outer rail to the bridge's arch pillar no opening is left that a player fits through
	local dirA = polar(info.ArenaAngle, 1) - O
	local sideA = Vector3.new(-dirA.Z, 0, dirA.X)
	for _, s in ipairs({ -1, 1 }) do
		local close = {}
		for _, f in ipairs(solid) do
			local at = O + dirA * 268 + sideA * (s * 7)
			if f.Lo < O.Y + 3.5 and f.Hi > O.Y + 1.2 and hdist(f.Part.Position, at) < 30 then
				close[#close + 1] = f.Part
			end
		end
		local open, worst = 0, 0
		for r = 266, 270.6, 0.1 do
			local blocked = false
			for lat = 6.2, 8.4, 0.1 do
				local at = O + dirA * r + sideA * (s * lat)
				for _, d in ipairs(close) do
					local q = d.CFrame:PointToObjectSpace(Vector3.new(at.X, d.Position.Y, at.Z))
					blocked = blocked or (math.abs(q.X) <= d.Size.X / 2 and math.abs(q.Z) <= d.Size.Z / 2)
				end
			end
			open = blocked and 0 or open + 0.1
			worst = math.max(worst, open)
		end
		T.check(worst < 1, "ring12 walk: the Arena corner is closed between the street's rail and the arch pillar", fmt("side %d: %.1f studs open", s, worst))
	end
	-- the street all the way round: cut once, every gate is still reached the other way; two different cuts
	for _, cut in ipairs({ 45, 255 }) do
		local round = flood((info.Spots[8].GateCFrame * CFrame.new(0, 0, -11)).Position, function(ix, iz)
			local r = math.sqrt(ix * ix + iz * iz)
			return r > L.ZoneRadius - 3 and r < L.ZoneRadius + 40 and angleOff(math.deg(math.atan2(iz, ix)), cut) > 1
		end)
		local all = T.tally("ring12 walk: the street goes all the way round (cut at " .. cut .. " degrees, walked the other way)")
		for i, sp in ipairs(info.Spots) do
			local p = (sp.GateCFrame * CFrame.new(cut == 30 * i - 15 and 8 or 0, 0, -11)).Position
			all:case(reaches(round, p), "home " .. i)
		end
		all:report()
	end
	K.flushErrors("hc_r12_walk")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_saves
----------------------------------------------------------------------------------------------------
local function dump(v, skip)
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in pairs(v) do
		if not (skip and skip[k]) then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local out = {}
	for _, k in ipairs(keys) do
		out[#out + 1] = tostring(k) .. "=" .. dump(v[k], skip)
	end
	return "{" .. table.concat(out, ",") .. "}"
end
local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in pairs(v) do
		out[k] = copy(x)
	end
	return out
end

S.hc_r12_saves = guarded("hc_r12_saves", function()
	if not K.needBoot() then
		return
	end
	local Config = K.config()
	local DS, SS = req("server/Services/DataService"), req("server/Services/SpotService")
	local store = Mock.DataStore.Data
	local prefix = Config.Tokens.DataStoreName .. "/u_"
	local CLOCKS = { LastSeen = true } -- written with the time of the save
	local id = 977000
	-- a player whose stored record is `raw` joins this server and leaves again
	local function session(raw)
		id = id + 1
		store[prefix .. id] = copy(raw)
		local mark = K.logSize()
		local p = Mock.AddPlayer("Ring" .. id, id)
		advance(5)
		local prof = DS.GetProfile(p)
		local loaded = prof and copy(prof) or nil
		local suggested = SS.SuggestSpot(p)
		local welcome, pick = K.notified(p, "Welcome back", "info", mark), K.notified(p, "Pick a free home", "info", mark)
		Mock.RemovePlayer(p)
		advance(2.5)
		return { Loaded = loaded, Saved = copy(store[prefix .. id]), Welcome = welcome, Pick = pick, Suggested = suggested }
	end
	-- the new shape: a record this server's own save code wrote, with a rich home
	id = id + 1
	local P = Mock.AddPlayer("Ring" .. id, id)
	advance(1)
	local ok, why = pcall(function()
		local prof = DS.GetProfile(P)
		prof.Tokens = 4321
		prof.Home.Level, prof.Home.Prestige = 9, 2
		prof.Home.Stations = { Garden = 3, Kitchen = 2, Gym = 2, House = 2 }
		prof.Cash, prof.Gems = 98765, 77
		DS.MarkDirty(P)
	end)
	T.check(ok, "ring12 saves: (setup) a rich home", tostring(why))
	Mock.RemovePlayer(P)
	advance(2.5)
	local now = store[prefix .. id]
	T.check(type(now) == "table" and type(now.Home) == "table" and now.Home.Prestige == 2, "ring12 saves: (setup) the save this server wrote", dump(now):sub(1, 300))
	-- the old shape: a sparse phase 2 record (the live game's older players)
	local old = {
		Version = 2, Tokens = 777, Cash = 5000, Pets = { pebble_pup = 2 }, Equipped = { "pebble_pup" }, Items = {}, Stats = { Matches = 4, Wins = 2 },
		Home = { Level = 6, Prestige = 1, Stations = { Press1 = 3, Garden = 2, Kitchen = 2 }, Garden = { "pebble_pup" }, Gym = {}, CollectorCash = 4321, LastSeen = 1700000000 },
	}
	for _, shape in ipairs({ { "new shape", now }, { "old shape", old } }) do
		if type(shape[2]) == "table" then
			local function with(si)
				local raw = copy(shape[2])
				raw.SpotIndex = si
				return raw
			end
			local function money(p)
				return dump({ p.Cash, p.Gems, p.Tokens, p.Pets, p.Equipped, p.Stats })
			end
			local base = session(with(4))
			if T.check(base.Loaded ~= nil and base.Saved ~= nil, "ring12 saves, " .. shape[1] .. ": (setup) a save of home 4 loads") then
				T.check(base.Loaded.SpotIndex == 4 and base.Welcome and base.Suggested and base.Suggested.Index == 4, "ring12 saves, " .. shape[1] .. ": home 4 is remembered as before", tostring(base.Loaded.SpotIndex))
				local last = session(with(12))
				T.check(last.Loaded and last.Loaded.SpotIndex == 12 and last.Welcome, "ring12 saves, " .. shape[1] .. ": home 12 is still a home")
				for _, si in ipairs({ 13, 14, 15, 16, 17, 0, -3, 12.5, "14" }) do
					local s = session(with(si))
					local name = fmt("ring12 saves, %s, saved SpotIndex %s", shape[1], tostring(si))
					if T.check(s.Loaded ~= nil, name .. ": loads") then
						T.eq(s.Loaded.SpotIndex, nil, name .. ": no last-home hint")
						T.eq(dump(s.Loaded.Home, CLOCKS), dump(base.Loaded.Home, CLOCKS), name .. ": the home, its garden and Prestige are the same")
						T.eq(money(s.Loaded), money(base.Loaded), name .. ": Cash, gems, tokens, pets and stats are the same")
						T.check(s.Pick and not s.Welcome, name .. ": the player reads 'Pick a free home'")
						T.check(s.Suggested ~= nil and s.Suggested.Index >= 1 and s.Suggested.Index <= 12, name .. ": the guide offers a home that exists")
						T.eq(dump(s.Saved and s.Saved.Home, CLOCKS), dump(base.Saved.Home, CLOCKS), name .. ": the home in the save afterwards is the same")
					end
				end
			end
		end
	end
	K.flushErrors("hc_r12_saves")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_old_homes: a player of the old map whose home was number 13 to 16 (the live game's build wrote the save: no PlatesNote)
----------------------------------------------------------------------------------------------------
S.hc_r12_old_homes = guarded("hc_r12_old_homes", function()
	if not K.needBoot() then
		return
	end
	local Config = K.config()
	local DS, SS, TC = req("server/Services/DataService"), req("server/Services/SpotService"), req("shared/TycoonCatalog")
	local store = Mock.DataStore.Data
	local prefix = Config.Tokens.DataStoreName .. "/u_"
	local MARK = "PlatesNote"
	local seq = 978100
	local function save(spot, home)
		seq = seq + 1
		store[prefix .. seq] = {
			Version = 2, Tokens = 321, Cash = 5, Gems = 7, Pets = { pebble_pup = 2 }, Equipped = {}, Items = {},
			Stats = { Matches = 1, Wins = 1, TokensEarned = 9, Spins = 1, BestTimes = {} }, SpotIndex = spot,
			Discovered = { pebble_pup = true }, IndexClaimed = {}, Tutorial = { Step = 1000, Done = true, Gifted = true }, PetLevels = {},
			Migrations = { P4 = true, P5Dungeon = true, P5Home = true, P5MouseLock = true, B2GardenSolo = true, B3ItemsRefund = true, B4TeamFollow = true },
			Home = home or {},
		}
		return seq
	end
	local function flag(id)
		local rec = store[prefix .. id]
		return type(rec) == "table" and type(rec.Migrations) == "table" and rec.Migrations[MARK] or nil
	end
	local function join(id)
		local p = Mock.AddPlayer("Old" .. id, id)
		advance(1.5)
		return p
	end
	local function leave(p)
		Mock.RemovePlayer(p)
		advance(2)
	end
	local function owes(p)
		return p:GetAttribute(MARK) == true
	end
	local function report(p)
		Mock.FromClient(K.remoteFolder():FindFirstChild("TutorialEvent"), p, MARK)
		advance(0.4)
	end
	-- E at the gate the guide offers, as a player does
	local function claim(p)
		local offer = SS.SuggestSpot(p)
		if not offer then
			return nil
		end
		Mock.Teleport(p, SS.GateCFrame(offer) * CFrame.new(0, 3, -5))
		for _, d in ipairs(offer.Folder:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == "ClaimPrompt" then
				Mock.Trigger(d, p)
				break
			end
		end
		advance(2)
		return SS.GetSpot(p)
	end
	local RICH = { Level = 0, Prestige = 1, Stations = { Garden = 2, Press1 = 9, Kitchen = 2, Gym = 1, House = 1, Vault = 1, DecorFence = 2, DecorFountain = 3, DecorPodium = 1 }, Garden = { "pebble_pup" } }
	RICH.Level = TC.HomeLevelOf(RICH)
	-- (4 is the control: a home number both maps have)
	for _, spot in ipairs({ 4, 13, 14, 15, 16 }) do
		local name = "ring12 old homes, saved home " .. spot
		-- nothing built: the plates stood on the plot all the same. The first visit ends before the note could show
		local id = save(spot)
		local p = join(id)
		T.check(owes(p), name .. ", nothing built: the first visit owes the plates note")
		leave(p)
		T.check(flag(id) == nil, name .. ", nothing built: left before it showed: not settled", tostring(flag(id)))
		p = join(id)
		T.check(owes(p), name .. ", nothing built: the second visit still owes it")
		leave(p)
		p = join(id)
		local mine = claim(p)
		T.check(mine ~= nil and mine.Index >= 1 and mine.Index <= 12, name .. ", nothing built: gets a free home of the 12", tostring(mine and mine.Index))
		T.check(owes(p), name .. ", nothing built: ...and still owes it with the new home")
		leave(p)
		p = join(id)
		T.check(owes(p), name .. ", nothing built: the visit after that too")
		report(p)
		T.check(not owes(p), name .. ", nothing built: shown: done")
		leave(p)
		T.eq(flag(id), true, name .. ", nothing built: ...and the save says so")
		p = join(id)
		T.check(not owes(p), name .. ", nothing built: never again")
		leave(p)
		-- a built home stands again on the free plot, whole
		id = save(spot, copy(RICH))
		p = join(id)
		T.check(owes(p), name .. ", built: owes the note")
		mine = claim(p)
		if T.check(mine ~= nil and mine.Index >= 1 and mine.Index <= 12, name .. ", built: gets a free home of the 12", tostring(mine and mine.Index)) then
			local home, missing = mine.Folder:FindFirstChild("Home"), {}
			for station, level in pairs(RICH.Stations) do
				local m = home and home:FindFirstChild("Station_" .. station)
				if not m or m:GetAttribute("Level") ~= level then
					missing[#missing + 1] = station .. " " .. tostring(m and m:GetAttribute("Level"))
				end
			end
			T.eq(table.concat(missing, ", "), "", name .. ", built: every station stands there at its saved level")
		end
		report(p)
		leave(p)
		local rec = store[prefix .. id]
		T.check(flag(id) == true and rec.Home.Prestige == 1 and dump(rec.Home.Stations) == dump(RICH.Stations) and rec.Pets.pebble_pup == 2 and rec.Gems == 7 and rec.Tokens == 321,
			name .. ", built: the save keeps all of it", dump(rec.Home):sub(1, 300))
	end
	K.flushErrors("hc_r12_old_homes")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_upload
----------------------------------------------------------------------------------------------------
S.hc_r12_upload = guarded("hc_r12_upload", function()
	if not K.needBoot() then
		return
	end
	local ids, ML = req("shared/MeshIds"), req("shared/MeshLibrary")
	if not T.check(ids and ML, "ring12 upload: (setup) MeshIds and MeshLibrary load") then
		return
	end
	local old = {}
	for _, id in pairs(OLD_IDS) do
		old[id] = true
	end
	local reused = {}
	for key, id in pairs(ids) do
		if old[id] then
			reused[#reused + 1] = key
		end
	end
	T.eq(table.concat(reused, " "), "", "ring12 upload: no kind wears a mesh that was made for the old ring")
	local with, without = {}, {}
	for key in pairs(OLD_IDS) do
		local list = ids[key] and with or without
		list[#list + 1] = key
	end
	table.sort(without)
	T.check(#with == 0 or #without == 0, "ring12 upload: the 23 kinds get their ids together (none yet, or all)", "without an id: " .. table.concat(without, " "))
	-- the lobby's 33 places; the 34th (the Arena bridge) is p3arena_mesh's, which also takes its tag off while it tests
	local dressed, lobby = 0, workspace:FindFirstChild("NimbusLobby")
	T.check(lobby ~= nil, "ring12 upload: (setup) the booted lobby exists")
	for _, d in ipairs(game:GetService("CollectionService"):GetTagged("ML_Dress")) do
		if lobby and d:IsDescendantOf(lobby) and OLD_IDS[d:GetAttribute("ML_DressKey") or ""] then
			dressed = dressed + 1
		end
	end
	-- (what the builders ask: smoke.py --mesh runs with the pets' ids only, the lobby is on its blocks there)
	local live = #with > 0 and ML.Status("cloud_plaza") ~= "missing"
	T.eq(dressed, live and 33 or 0, "ring12 upload: " .. (not live and "until the upload none of their 33 places in the lobby is dressed: the plain blocks stay" or "all their 33 places in the lobby are dressed"))
	K.flushErrors("hc_r12_upload")
end)

----------------------------------------------------------------------------------------------------
-- hc_r12_full
----------------------------------------------------------------------------------------------------
S.hc_r12_full = guarded("hc_r12_full", function()
	if not K.needBoot() then
		return
	end
	local Config = K.config()
	local SS = req("server/Services/SpotService")
	local remotes = K.remoteFolder()
	local errs = #Mock.Errors
	local room = {}
	local function free()
		for i = 1, Config.Lobby.SpotCount do
			if SS.GetOwner(i) == nil then
				return i
			end
		end
		return nil
	end
	while free() and #room < 20 do
		local p = K.freshPlayers(1, "Full")[1]
		room[#room + 1] = p
		SS.Claim(p, free())
	end
	T.eq(free(), nil, "ring12 full: (setup) every home is taken")
	local FULL = "Every home is taken right now. One opens when a player leaves."
	local mark = K.logSize()
	local late = Mock.AddPlayer("Thirteenth", 978013)
	advance(6)
	local lateRoot = K.root(late)
	T.check(lateRoot ~= nil and hdist(lateRoot.Position, Config.Lobby.Origin) < 40, "ring12 full: the 13th player spawns on the plaza")
	T.check(K.notified(late, FULL, "info", mark), "ring12 full: ...and is told why there is no home, and what happens next")
	local was = lateRoot.Position
	mark = K.logSize()
	Mock.FromClient(remotes.GoToSpot, late)
	advance(1)
	T.check(K.notified(late, FULL, "bad", mark), "ring12 full: Claim a home says the same")
	advance(4)
	mark = K.logSize()
	Mock.FromClient(remotes.HomeAction, late, "GoHome")
	advance(1)
	T.check(K.notified(late, FULL, "bad", mark), "ring12 full: Go home says the same")
	T.check(late:GetAttribute(Config.Attr.HomePortal) == nil and hdist(K.root(late).Position, was) < 1, "ring12 full: ...no portal opens and nobody is moved")
	T.eq(SS.GetSpot(late), nil, "ring12 full: the 13th player has no home")
	-- a home is freed: the 13th player gets it
	local leaver = room[#room]
	local index = leaver and SS.GetSpot(leaver) and SS.GetSpot(leaver).Index
	Mock.RemovePlayer(leaver)
	room[#room] = nil
	advance(2)
	local offer = SS.SuggestSpot(late)
	T.check(offer and offer.Index == index, "ring12 full: the home that is freed is offered", tostring(offer and offer.Index))
	T.check(index and SS.Claim(late, index) == true and SS.GetSpot(late).Index == index, "ring12 full: ...and can be claimed")
	T.eq(#Mock.Errors, errs, "ring12 full: no script error")
	room[#room + 1] = late
	K.removePlayers(room)
	advance(2)
	K.flushErrors("hc_r12_full")
end)

return S
