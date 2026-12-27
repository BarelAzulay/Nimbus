-- film_dump.lua: plays one scripted fight on the REAL client code (BattleController, AttackFx, PetPoses, PetBuilder with
-- the mesh pets, BattleSim) inside tools/robloxmock.lua and writes everything that is on screen, frame by frame.
-- tools/film_melee.py boots the world, calls S.run(scene, write) and draws the dump. Nothing here moves a pet: the scene
-- only sets up the teams, the trainer, the camera and the network delay.
--
-- Lines (comma separated, "J" fields are JSON):
--   P,pid,unit,shape,material,name,ML_Key,ML_Part,groupFlag,castShadow            a part seen for the first time
--   F,frame,t,fov,camX,camY,camZ,lookX,lookY,lookZ                                 a new frame (world y = 0 at the arena floor)
--   p,pid,sx,sy,sz,x,y,z,r00..r22,r,g,b,transparency                               a visible part this frame
--   u,id,side,hp,maxHp,state,pose,poseP,dash,landAt,gx,gy,gz,mine                  a unit this frame
--   B,lit,count,text                                                                the HUD's boss bar, when it changed: the blocks lit, of how many, its words
--   E,t,emitter,n,J / R,emitter,J / C,emitter                                      ParticleEmitter:Emit / a running emitter / Clear
--   b,J  beam   t,J  trail   T,trail  trail cleared   d,J  floor disc   l,J  point light   h,J  highlight   g,J  billboard
--   V,kind,t,...                                                                   events: srv (server), net (message in), dash, play, bite, flash, num, special, shield, ko
-- No HP, damage, shield or chance is changed here (test_film_melee.py checks it): every number is what BattleSim gives these
-- pets at these levels. What IS set up (each scene says so in its film, film_scenes.staged): where the pets start, the special
-- meters, the boss's own attacks held back, and in s6_double which special my pet has.
local S = {}
local V3 = Vector3.new
local fmt, abs, min, max, huge = string.format, math.abs, math.min, math.max, math.huge
local RS = game:GetService("ReplicatedStorage")
local LP = game:GetService("Players").LocalPlayer
local ME = LP.UserId
local KC = _G.KC
local LEAD = 0.35 -- seconds before the film starts: the first snapshot has come, every pet stands where the server has it
local FLOOR = 200 -- the battle zone's height in the mock's world (taken off again in every line)

local function mod(root, name)
	return require(Mock.GetPath(ROOTS[root] .. "/" .. name))
end

---------------------------------------------------------------- JSON (numbers, strings, booleans, plain tables)
local function js(v)
	local k = type(v)
	if k == "number" then
		if v ~= v or v == huge or v == -huge then
			return "null"
		end
		return (fmt("%.4f", v):gsub("0+$", ""):gsub("%.$", ""))
	elseif k == "string" then
		return '"' .. v:gsub('[%c\\"]', function(c) return fmt("\\u%04x", c:byte()) end) .. '"'
	elseif k == "boolean" then
		return tostring(v)
	elseif k == "table" then
		local out = {}
		if #v > 0 or next(v) == nil then
			for i = 1, #v do
				out[i] = js(v[i])
			end
			return "[" .. table.concat(out, ",") .. "]"
		end
		for kk, vv in pairs(v) do
			out[#out + 1] = js(tostring(kk)) .. ":" .. js(vv)
		end
		table.sort(out) -- (the same frame is the same line in every run)
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end
local function col(c) return { c.R, c.G, c.B } end
local function vec(v) return { v.X, v.Y - FLOOR, v.Z } end
local function dirv(v) return { v.X, v.Y, v.Z } end
local function rot(c)
	local _, _, _, a, b, cc, d, e, f, g, h, i = c:GetComponents()
	return { a, b, cc, d, e, f, g, h, i }
end
local function ns(s)
	local out = {}
	for i, k in ipairs(s.Keypoints) do out[i] = { k.Time, k.Value, k.Envelope or 0 } end
	return out
end
local function cs(s)
	local out = {}
	for i, k in ipairs(s.Keypoints) do out[i] = { k.Time, k.Value.R, k.Value.G, k.Value.B } end
	return out
end
local function nr(r) return { r.Min, r.Max } end
local function en(e) return e and e.Name or nil end

---------------------------------------------------------------- the mesh templates (part sizes of the committed manifests)
function S.keysFor(key, evo, detail)
	local PB, PC = mod("shared", "PetBuilder"), mod("shared", "PetCatalog")
	local ok, k = pcall(PB.MeshKeys, PC.Get(key), { Detail = detail, Evolved = evo > 0 and evo or nil })
	return table.concat(ok and k or {}, ",")
end
function S.bossKeys(id)
	return table.concat(mod("shared", "BossBuilder").MeshKeys(id, "High"), ",")
end
function S.fxKeys() -- every small battle mesh the client may ask for (cores, shield, arrow, ice)
	local ids, out = mod("shared", "MeshIds"), {}
	for k in pairs(ids) do
		if k:match("^vfx_") or k == "fx_shield" or k == "fx_arrow" or k == "fx_ice" then
			out[#out + 1] = k
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end
function S.install(csv)
	local ML = mod("shared", "MeshLibrary")
	ML._Reset()
	mod("shared", "PetBuilder").ClearCache()
	local root = Instance.new("Folder")
	root.Name = "FilmMeshes"
	root.Parent = RS
	local ids, keys, bad = {}, {}, {}
	for k in csv:gmatch("[^,]+") do
		keys[#keys + 1] = k
		ids[k] = 7100000 + #keys
	end
	ML._Configure({ Root = root, Ids = ids, RetryDelays = { 0.05 } })
	local folder = Mock.GetPath(ROOTS.shared .. "/MeshManifests")
	for _, k in ipairs(keys) do
		local m = folder:FindFirstChild(k)
		local man = m and require(m)
		local tpl, why = nil, "no manifest"
		if man then
			local w = Instance.new("Model")
			for _, p in ipairs(man.Parts) do
				local part = Instance.new("MeshPart")
				part.Name = p.Name
				part.Size = V3(p.Size[1], p.Size[2], p.Size[3])
				part.CFrame = CFrame.new(p.Center[1], p.Center[2], p.Center[3])
				part.Parent = w
			end
			tpl, why = ML._Fit(k, w)
		end
		if tpl then
			tpl:SetAttribute("ML_Status", "ready")
			tpl.Parent = root
		else
			bad[#bad + 1] = k .. ": " .. tostring(why)
		end
	end
	ML.Start()
	Mock.Advance(3)
	local n = 0
	for _, k in ipairs(keys) do
		if ML.IsReady(k) then n = n + 1 end
	end
	return n, #keys, table.concat(bad, "; ")
end

-- the client knob the prototypes switch their look with (Config.Battle.Feel.Melee.<name>); film_melee.py --set
function S.set(path, value)
	local t = mod("shared", "Config")
	local keys = {}
	for k in path:gmatch("[^%.]+") do keys[#keys + 1] = k end
	for i = 1, #keys - 1 do
		t = assert(t[keys[i]], "no Config." .. path)
	end
	t[keys[#keys]] = value
end

function S.textures()
	local out = {}
	for k, v in pairs(mod("shared", "TextureIds")) do
		if type(v) == "number" then out[tostring(v)] = k end
	end
	return js(out)
end

---------------------------------------------------------------- Roblox's bounding box: turned with the PrimaryPart
local function turnedBox(model)
	local pp = model.PrimaryPart
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then parts[#parts + 1] = d end
	end
	if not pp or #parts == 0 then
		return nil
	end
	local base = pp.CFrame - pp.CFrame.Position
	local inv = base:Inverse()
	local lx, ly, lz, hx, hy, hz = huge, huge, huge, -huge, -huge, -huge
	for _, d in ipairs(parts) do
		local c, s = inv * d.CFrame, d.Size
		local r, u, l = c.RightVector, c.UpVector, c.LookVector
		local a = 0.5 * (abs(r.X) * s.X + abs(u.X) * s.Y + abs(l.X) * s.Z)
		local b = 0.5 * (abs(r.Y) * s.X + abs(u.Y) * s.Y + abs(l.Y) * s.Z)
		local e = 0.5 * (abs(r.Z) * s.X + abs(u.Z) * s.Y + abs(l.Z) * s.Z)
		local p = c.Position
		lx, ly, lz = min(lx, p.X - a), min(ly, p.Y - b), min(lz, p.Z - e)
		hx, hy, hz = max(hx, p.X + a), max(hy, p.Y + b), max(hz, p.Z + e)
	end
	return base * CFrame.new((lx + hx) / 2, (ly + hy) / 2, (lz + hz) / 2), V3(hx - lx, hy - ly, hz - lz)
end
Mock.FilmBox = turnedBox

---------------------------------------------------------------- the same measure as studio_probe.client.lua (a bite, box parts)
local function span(part, from, ax)
	local c, s = part.CFrame, part.Size
	local h = 0.5 * (abs(ax:Dot(c.RightVector)) * s.X + abs(ax:Dot(c.UpVector)) * s.Y + abs(ax:Dot(c.LookVector)) * s.Z)
	return (c.Position - from):Dot(ax), h
end
local function bodyParts(m)
	local out = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("PB_G") == nil and d.Name ~= "ShieldCube" then
			out[#out + 1] = d
		end
	end
	return out
end
local function measure(me, foe, origin)
	local pv = me:GetPivot()
	local d = foe:GetPivot().Position - (origin or pv.Position)
	local dir = V3(d.X, 0, d.Z).Unit
	local lat, up = V3(-dir.Z, 0, dir.X), V3(0, 1, 0)
	local best, y, low = -huge, 0, huge
	for _, p in ipairs(bodyParts(me)) do
		local c, h = span(p, pv.Position, dir)
		local cy, hy = span(p, pv.Position, up)
		low = min(low, pv.Position.Y + cy - hy)
		if c + h > best then best, y = c + h, cy end
	end
	local near = huge
	for _, p in ipairs(bodyParts(foe)) do
		local cl, hl = span(p, pv.Position, lat)
		local cy, hy = span(p, pv.Position, up)
		if abs(cl) - hl <= 1 and abs(cy - y) - hy <= 1 then
			local c, h = span(p, pv.Position, dir)
			near = min(near, c - h)
		end
	end
	return near - best, low, (foe:GetPivot().Position - pv.Position):Dot(dir) < 0, dir
end

---------------------------------------------------------------- one fight
-- o (tools/film_melee.py SCENES): mode, my, myEvo, level, speed, foe / foeEvo / boss, allies = { { key, evo } .. }, start (studs
-- from the enemy), foeZ (where the enemy starts in the zone, 0 = its middle), anyPose (a bite is told by its landing time, not by DashIn / DashBite), trainer = { dist, side }, zoom, yaw, pitch, delay, fps, secs, seed, twist, castAt (s6_double: my special
-- is pressed at this film second), foeStill, floor (a dungeon's), foes (how many enemies there)
function S.run(o, emit)
	local BC, AF, BS = mod("client", "Controllers/BattleController"), mod("client", "Controllers/AttackFx"), mod("shared", "BattleSim")
	math.randomseed(o.seed or 13)
	AF.SetQuality("High")
	local id = "film_" .. o.name
	local function pets(key, evo, train, slot)
		return { { Key = key, PetId = key, Level = o.level or 60, Evo = evo or 0, Tier = "Normal", Slot = slot or 1, Train = train } }
	end
	local train = o.speed and { Speed = o.speed, Physique = 0, Ability = 0, Defense = 0 } or nil
	local function build()
		local teams = { { Owner = ME, Side = 1, Pets = pets(o.my, o.myEvo, train), Auto = false } }
		for i, a in ipairs(o.allies or {}) do
			teams[#teams + 1] = { Owner = 100 + i, Side = 1, Name = "Friend " .. i, Auto = false, Pets = pets(a[1], a[2]) }
		end
		if o.mode == "Duel" then
			local fp = pets(o.foe, o.foeEvo)
			fp[1].Level = o.foeLevel or fp[1].Level
			local casts = o.twist == "Thorns" -- (the bear raises its own shield, as every computer pet with a full meter does)
			fp[1].NoSpecial = not casts
			teams[#teams + 1] = { Owner = "npc", Side = 2, Npc = true, Specials = casts, Pets = fp }
		end
		local sim, why = BS.new({ Mode = o.mode, Seed = o.seed or 13, Id = id, TimeLimit = 300, Teams = teams, Boss = o.boss, RaidTier = o.boss and "Mid" or nil })
		assert(sim, "no sim: " .. tostring(why))
		if o.mode == "Dungeon" then
			-- (the level is the one DungeonWave gives this pet on this floor)
			local spawn = {}
			for i = 1, o.foes or 1 do
				spawn[i] = { Key = o.foe, PetId = o.foe, Level = o.foeLevel or 20, Evo = o.foeEvo or 0, Wild = true, NoSpecial = true, Slot = i }
			end
			sim:SpawnEnemies(spawn, { Wave = 1, Anchor = { 0, 0 } })
		end
		for _, u in ipairs(sim.units) do
			if o.twist == "Double" and u.side == 1 then
				-- what a fused pet has: this body and bite, the other parent's special (hybrid field SpecialFrom)
				local special = mod("shared", "PetCatalog").Get(o.specialFrom).Special
				u.special, u.specialKind, u.formName = special, special.Kind, nil
				u.meter = 100
			elseif o.twist == "Thorns" and u.side == 2 then
				u.meter = 100
			end
		end
		return sim
	end
	local spread = o.spread or 0.5
	local foeZ = o.foeZ or 0 -- (a duel's zone is small: the enemy stands back, so there is room to walk in)
	local function place(sim)
		for i, tm in ipairs(sim.teams) do
			local f = tm.fighter
			if f and type(tm.owner) == "number" then
				-- my pet straight in front (+Z of the enemy), the others in an arc on both sides
				local k = (i == 1) and 0 or ((i % 2 == 0) and 1 or -1) * math.floor(i / 2)
				local a = k * spread
				f.x, f.z = math.sin(a) * o.start, foeZ + math.cos(a) * o.start
				f.px, f.pz = f.x, f.z
				tm.wantX, tm.wantZ = f.x, f.z
			end
		end
		local n = 0
		for _, u in ipairs(sim.units) do
			if u.side == 2 then
				n = n + 1
				local x = (o.foes or 1) > 1 and (n - ((o.foes or 1) + 1) / 2) * 7 or 0 -- (two and more: side by side, 7 studs apart)
				u.x, u.z, u.px, u.pz = x, foeZ, x, foeZ
			end
		end
	end
	local function hold(sim)
		for _, u in ipairs(sim.units) do
			local own = (o.twist == "Double" and u.side == 1) or (o.twist == "Thorns" and u.side == 2)
			if not own then u.meter = 0 end -- (no other special goes off: the bites are the subject)
			if u.side == 2 and u.attacks then
				for _, e in ipairs(u.attacks) do e.nextAt = huge end -- (no boss area attacks: the bites are the subject)
			end
			if u.wavesDone then
				for i = 1, 12 do u.wavesDone[i] = true end -- (no helpers of the boss either)
			end
			if o.foeStill and u.side == 2 then u.nextAttack = huge end
		end
		for _, t in ipairs(sim.teams) do t.elementReadyAt = huge end
	end
	local trainer = V3(o.trainer[2], 0, foeZ + o.trainer[1])
	local pressed = false
	local function stepSim(sim, filmT)
		hold(sim)
		if o.castAt and not pressed and filmT >= o.castAt then
			pressed = sim:Command(ME, "Special") == true -- (the player presses the special's button; asked again while the pet is busy)
		end
		sim:Command(ME, "Move", trainer.X, trainer.Z)
		return sim:Step(0.1)
	end
	local sim = build()
	place(sim)
	hold(sim)
	local p = sim:Describe()
	p.BattleId = id
	p.Zone = { CFrame = CFrame.new(0, FLOOR, 0), Size = V3(p.Zone.X, 30, p.Zone.Z), X = p.Zone.X, Z = p.Zone.Z }
	p.Names = { [tostring(ME)] = LP.Name }
	for i = 1, #(o.allies or {}) do p.Names[tostring(100 + i)] = "Friend " .. i end
	p.Side, p.Spectator, p.T = 1, false, sim:Time()
	if o.mode == "Raid" then p.Raid = { Tier = "Mid", Pocket = false, BossId = o.boss } end
	if o.mode == "Dungeon" then 
		local fl = mod("shared", "BattleCatalog").DungeonFloors[o.floor]
		p.Dungeon = { Floor = o.floor, Room = 1, Wave = 1, Waves = 2, Name = fl.Name, Element = fl.Element }
	 end
	local team = sim:TeamOf(ME)
	p.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed, Cooldowns = { Element = 0, Dash = 0, Swap = 0, Buff = {} } }

	-- the arena floor (AttackFx looks for it with a ray), the trainer, the camera (Roblox's own: focus 1.5 over the root)
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Size = "FilmFloor", true, V3(400, 2, 400)
	floor.CFrame = CFrame.new(0, FLOOR - 1, 0)
	floor.Parent = workspace
	local root, hum = Mock.GetRoot(LP), Mock.GetHumanoid(LP)
	local face = V3(0, 0, 0)
	local cam = workspace.CurrentCamera
	local yaw, pitch = math.rad(o.yaw or 0), math.rad(o.pitch or 18)
	local function seat()
		local at = V3(trainer.X, FLOOR + 3, trainer.Z)
		root.CFrame = CFrame.lookAt(at, V3(face.X, FLOOR + 3, face.Z))
		local back = V3(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
		local off = hum.CameraOffset or V3(0, 0, 0)
		local view = CFrame.lookAt(V3(0, 0, 0), -back)
		local focus = at + V3(0, 1.5, 0) + view:VectorToWorldSpace(off)
		cam.CFrame = CFrame.lookAt(focus + back * o.zoom, focus)
	end
	face = V3(0, 0, trainer.Z - 10) -- (facing down the attack line)
	face = V3(trainer.X, 0, trainer.Z - 10)
	local rest = hum.CameraOffset
	if o.mode == "Dungeon" then
		hum.CameraOffset = V3(1.4, 0.35, 0) -- (DungeonController's shoulder camera in a run)
	end
	seat()
	LP:SetAttribute("InBattle", id)
	KC.toClient("BattleState", "Start", p, id)

	---- spies (they only write down what the client does)
	local t0 = os.clock() + LEAD
	local function T() return os.clock() - t0 end
	local function ev(...)
		local a = { ... }
		for i = 1, #a do a[i] = type(a[i]) == "number" and fmt("%.4f", a[i]) or tostring(a[i]) end
		emit("V," .. table.concat(a, ","))
	end
	local ids, nids = setmetatable({}, { __mode = "k" }), 0
	local function idOf(x)
		if not ids[x] then
			nids = nids + 1
			ids[x] = nids
		end
		return ids[x]
	end
	local realDash, realPlay = AF.Dash, AF.Play
	AF.Dash = function(unit, src, tgt, landAt, now, opts)
		local st = AF.DashState(unit)
		local r = realDash(unit, src, tgt, landAt, now, opts)
		local _, d = AF.DashState(unit)
		ev("dash", T(), unit, r, st, landAt - t0, d and d.Reach and (d.Reach * (d.Scale or 1)) or -1, d and d.Bite and d.Bite.T0 and d.Bite.T0 - t0 or -1, opts and opts.Tempo or -1)
		return r
	end
	local turn = 0
	AF.Play = function(c)
		-- (o.looks: each bite of my pet wears the next look of the list, { element, rarity, stage }: every element in one film)
		if o.looks and c.Attack == "Melee" and not c.Twist and c.Mine then
			turn = turn + 1
			local L = o.looks[(turn - 1) % #o.looks + 1]
			c.Element, c.Rarity, c.Stage = L[1], L[2], L[3]
		end
		local r = realPlay(c)
		ev("play", T(), type(c.From) == "table" and c.From.Unit or -1, c.Attack, c.Twist or c.Kind or "-", (c.DueAt or 0) - t0, c.Dashed == true, r)
		if r and AF._Live then -- the pieces this effect took (pooled kits: the latest owner of a piece is the one that shows it)
			local L = AF._Live()
			local e = L[#L]
			local list = {}
			for i, it in ipairs(e and e.Items or {}) do
				local k = it.Kit
				if k then list[#list + 1] = it.Kind .. ":" .. idOf(k.Em or k.Beam or k.Trail or k.Root) end
			end
			ev("kit", T(), type(c.From) == "table" and c.From.Unit or -1, c.Attack, (c.DueAt or 0) - t0, table.concat(list, ";"))
		end
		return r
	end
	local Fx = BC._Fx
	local rFlash, rPop = Fx.Flash, Fx.Pop
	Fx.Flash = function(u, ...)
		ev("flash", T(), u and u.id or -1)
		return rFlash(u, ...)
	end
	Fx.Pop = function(u, ad, h, text, ...)
		ev("num", T(), u and u.id or -1, text)
		return rPop(u, ad, h, text, ...)
	end
	local function hostOf(e)
		local h = e.Parent
		if h and h:IsA("Attachment") then return h.WorldCFrame, V3(0, 0, 0) end
		if h and h:IsA("BasePart") then return h.CFrame, h.Size end
		return nil
	end
	local function look(e)
		local c, s = hostOf(e)
		if not c then return nil end
		return {
			tex = e.Texture, life = nr(e.Lifetime), speed = nr(e.Speed), size = ns(e.Size), tr = ns(e.Transparency), col = cs(e.Color),
			le = e.LightEmission, li = e.LightInfluence, acc = dirv(e.Acceleration), drag = e.Drag, dir = en(e.EmissionDirection), rot = nr(e.Rotation),
			spin = nr(e.RotSpeed), spread = { e.SpreadAngle.X, e.SpreadAngle.Y }, z = e.ZOffset, orient = en(e.Orientation), shape = en(e.Shape),
			style = en(e.ShapeStyle), inout = en(e.ShapeInOut), bright = e.Brightness, flip = en(e.FlipbookLayout), mode = en(e.FlipbookMode),
			fps = nr(e.FlipbookFramerate), rnd = e.FlipbookStartRandom, lock = e.LockedToPart, ts = e.TimeScale, rate = e.Rate,
			at = vec(c.Position), R = rot(c), host = dirv(s), unit = (function()
				local m = e:FindFirstAncestorWhichIsA("Model")
				while m and not m.Name:match("^Unit_") do m = m:FindFirstAncestorWhichIsA("Model") end
				return m and tonumber(m.Name:match("%d+")) or -1
			end)(),
		}
	end
	Mock.FilmEmit = function(e, count)
		local l = look(e)
		if l then emit(fmt("E,%.4f,%d,%d,%s", T(), idOf(e), count or 1, js(l))) end
	end
	Mock.FilmClear = function(e) emit((e:IsA("Trail") and "T," or "C,") .. idOf(e)) end

	---- one frame of the dump
	local seen = setmetatable({}, { __mode = "k" })
	local odd = {}
	local function unitOf(d)
		local m = d.Parent
		while m and m ~= workspace do
			local u = m.Name:match("^Unit_(%d+)$")
			if u then return tonumber(u) end
			if m.Name:match("^Boss_") then return -2 end
			m = m.Parent
		end
		return -1
	end
	local function part(d)
		local i = seen[d]
		if not i then
			i = idOf(d)
			seen[d] = i
			local shape = d:IsA("MeshPart") and "Mesh" or (d:IsA("WedgePart") and "Wedge") or (d:IsA("CornerWedgePart") and "CornerWedge") or (en(d.Shape) or "Block")
			emit(fmt("P,%d,%d,%s,%s,%s,%s,%s,%s,%s", i, unitOf(d), shape, en(d.Material) or "Plastic", d.Name, tostring(d:GetAttribute("ML_Key") or (d.Name:match("^FxCore_(.+)$")) or ""),
				tostring(d:GetAttribute("ML_Part") or ""), d:GetAttribute("PB_G") and "1" or "0", d.CastShadow and "1" or "0"))
		end
		local x, y, z, a, b, c, e, f, g, h, j, k = d.CFrame:GetComponents()
		local s, cl = d.Size, d.Color
		emit(fmt("p,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%.3f,%.3f", i, s.X, s.Y, s.Z, x, y - FLOOR, z, a, b, c, e, f, g, h, j, k, cl.R, cl.G, cl.B, d.Transparency))
	end
	local function gui(g)
		local ad = g.Adornee or g.Parent
		if not (g.Enabled and ad and ad:IsA("BasePart")) then return end
		local nodes = {}
		local base = g.AbsolutePosition
		local function walk(o2, scale, order)
			for _, c in ipairs(o2:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible then
					local us = c:FindFirstChildOfClass("UIScale")
					local k = scale * (us and us.Scale or 1)
					local ap, as = c.AbsolutePosition, c.AbsoluteSize
					local st = c:FindFirstChildOfClass("UIStroke")
					local node = { x = ap.X - base.X, y = ap.Y - base.Y, w = as.X, h = as.Y, z = c.ZIndex, bg = col(c.BackgroundColor3), bt = c.BackgroundTransparency }
					if c:IsA("TextLabel") or c:IsA("TextButton") then
						node.text, node.tc, node.ts, node.tt = c.Text, col(c.TextColor3), c.TextSize * k, c.TextTransparency
						node.ax, node.ay = en(c.TextXAlignment), en(c.TextYAlignment)
					end
					if st and st.Enabled ~= false then node.sc, node.sw, node.st = col(st.Color), st.Thickness, st.Transparency end
					nodes[#nodes + 1] = node
					walk(c, k)
				end
			end
		end
		walk(g, 1)
		local w = g.StudsOffsetWorldSpace
		emit("g," .. js({ name = g.Name, unit = unitOf(ad), at = vec(ad.Position + w), so = dirv(g.StudsOffset), sz = { g.Size.X.Offset, g.Size.Y.Offset, g.Size.X.Scale, g.Size.Y.Scale }, szo = { g.SizeOffset.X, g.SizeOffset.Y }, nodes = nodes }))
	end
	local fight = workspace
	local last, told, barWas = {}, {}, nil
	local function dump(frame)
		local cf = cam.CFrame
		emit(fmt("F,%d,%.4f,%.3f,%.4f,%.4f,%.4f,%.5f,%.5f,%.5f", frame, T(), cam.FieldOfView, cf.Position.X, cf.Position.Y - FLOOR, cf.Position.Z, cf.LookVector.X, cf.LookVector.Y, cf.LookVector.Z))
		local Hud = BC._Hud
		if Hud and Hud.bossBar and Hud.boss.Visible then
			local s = fmt("B,%d,%d,%s", Hud.bossBar.lit or -1, Hud.bossBar.count or 1, tostring(Hud.bossText.Text))
			if s ~= barWas then
				barWas = s
				emit(s)
			end
		end
		for _, w in ipairs(sim.units) do
			local u = BC._Unit(w.id)
			if u and u.model and u.root then
				local gu = BC.GetUnit(w.id)
				local st, d = AF.DashState(w.id)
				local pv = u.model:GetPivot().Position
				emit(fmt("u,%d,%d,%.1f,%.1f,%s,%s,%.4f,%s,%.4f,%.3f,%.3f,%.3f,%s", w.id, w.side, u.hp or 0, u.maxHp or 1, tostring(u.state), tostring(gu.Pose), gu.PoseP or -1, tostring(st), d and d.LandAt and d.LandAt - t0 or -1,
					pv.X, pv.Y - FLOOR, pv.Z, u.mine and "1" or "0"))
				-- a bite: the first drawn frame at or past the landing (studio_probe.client.lua's own rule and measure)
				local biting = (gu.Pose == "DashIn" or gu.Pose == "DashBite") and (gu.PoseP or 0) >= 5 / 7 - 1e-3
				local key = d and d.LandAt or 0
				if o.anyPose and not biting and d and key > 0 and os.clock() >= key + 1 / (o.fps or 60) and told[w.id] ~= key then
					biting = true -- (a prototype look with pose names of its own: the landing time alone)
					last[w.id] = nil
				end
				if biting and last[w.id] ~= gu.Pose then
					told[w.id] = key
					-- (the enemy this dash goes to; the server's target may be the next one already: a bite that knocked its pup out was told as
					-- one in the air)
					local to = d and d.Tgt and d.Tgt.Unit or w.target and w.target.id
					local v = to and BC._Unit(to)
					if v and v.model and v.model.Parent then
						local gap, _, through, dir = measure(u.model, v.model, d and d.Origin)
						local feet = AF.FeetOf(u.model)
						local s = u.model:GetAttribute("PB_Scale") or 1
						ev("bite", T(), w.id, to, gap, (d and d.Reach or 0) * s, pv.Y - FLOOR - ((feet and feet.Down or 0) * s), through, tostring(u.model:GetAttribute("ML_Mesh")), dir.X, dir.Z, key - t0, gu.Pose)
					end
				end
				last[w.id] = biting and gu.Pose or nil
			end
		end
		local function take(top)
			for _, d in ipairs(top:GetDescendants()) do
				local c = d.ClassName
				if d:IsA("BasePart") then
					if d.Transparency < 0.995 and d.Size.X > 0 then part(d) end
				elseif c == "ParticleEmitter" then
					if d.Enabled and d.Rate > 0 then
						local l = look(d)
						if l then emit("R," .. idOf(d) .. "," .. js(l)) end
					end
				elseif c == "Beam" then
					local a, b = d.Attachment0, d.Attachment1
					if d.Enabled and a and b then
						local ca, cb = a.WorldCFrame, b.WorldCFrame
						emit("b," .. js({ id = idOf(d), p0 = vec(ca.Position), p1 = vec(cb.Position), a0 = dirv(ca.RightVector), a1 = dirv(cb.RightVector), w0 = d.Width0, w1 = d.Width1, c0 = d.CurveSize0, c1 = d.CurveSize1, seg = d.Segments,
							tex = d.Texture, tl = d.TextureLength, tsp = d.TextureSpeed, tm = en(d.TextureMode), col = cs(d.Color), tr = ns(d.Transparency), le = d.LightEmission, z = d.ZOffset, bright = d.Brightness, face = d.FaceCamera }))
					end
				elseif c == "Trail" then
					local a, b = d.Attachment0, d.Attachment1
					if a and b then
						emit("t," .. js({ id = idOf(d), on = d.Enabled, a = vec(a.WorldPosition), b = vec(b.WorldPosition), life = d.Lifetime, tex = d.Texture, col = cs(d.Color), tr = ns(d.Transparency), ws = ns(d.WidthScale), le = d.LightEmission, face = d.FaceCamera, bright = d.Brightness, min = d.MinLength }))
					end
				elseif c == "SurfaceGui" then
					local host = d.Adornee or d.Parent
					local im = d:FindFirstChildOfClass("ImageLabel")
					if d.Enabled and host and host:IsA("BasePart") and im and im.ImageTransparency < 0.995 and im.Image ~= "" then
						emit("d," .. js({ id = idOf(host), at = vec(host.Position), R = rot(host.CFrame), size = dirv(host.Size), tex = im.Image, col = col(im.ImageColor3), tr = im.ImageTransparency, ro = { im.ImageRectOffset.X, im.ImageRectOffset.Y }, rs = { im.ImageRectSize.X, im.ImageRectSize.Y } }))
					end
				elseif c == "PointLight" then
					if d.Enabled and d.Brightness > 0.01 then
						local h = hostOf(d)
						if h then emit("l," .. js({ at = vec(h.Position), col = col(d.Color), b = d.Brightness, r = d.Range })) end
					end
				elseif c == "Highlight" then
					if d.Enabled and d.Adornee and (d.FillTransparency < 0.995 or d.OutlineTransparency < 0.995) then
						local m = d.Adornee.Name
						emit("h," .. js({ unit = tonumber(m:match("^Unit_(%d+)$")) or (m:match("^Boss_") and -2) or -1, fc = col(d.FillColor), ft = d.FillTransparency, oc = col(d.OutlineColor), ot = d.OutlineTransparency }))
					end
				elseif c == "BillboardGui" then
					gui(d)
				elseif c == "Decal" or c == "Texture" or c == "SpotLight" or c == "SpecialMesh" or c == "SelectionBox" then
					odd[c] = (odd[c] or 0) + 1
				end
			end
		end
		local cb = workspace:FindFirstChild("ClientBattle")
		if cb then take(cb) end
		take(LP.Character)
	end

	---- the fight: the server at 10 Hz, its messages `delay` later and in order, the client at `fps`
	local fps = o.fps or 60
	local queue, snapLast = {}, {}
	local nextStep, frame = 0, 0
	local foeId
	for _, u in ipairs(sim.units) do if u.side == 2 then foeId = u.id end end
	ev("units", js((function()
		local t = {}
		for i, u in ipairs(sim.units) do t[i] = { u.id, u.side, tostring(u.petId or u.key or "boss"), tostring(u.interval or 0), u.radius or 0, u.range or 0 } end
		return t
	end)()))
	for i = 1, math.floor((o.secs + LEAD) * fps + 0.5) do
		local el = (i - 1) / fps
		if el >= nextStep - 1e-6 then
			nextStep = nextStep + 0.1
			local evs = stepSim(sim, T())
			for _, e in ipairs(evs) do
				if e.type == "Special" or e.type == "KO" then
					ev(e.type == "KO" and "ko" or "special", T(), e.unit or -1, e.kind or "-")
				elseif e.type == "Twist" then
					ev("twist", T(), e.unit or -1, e.kind or "-", e.twist or "-")
				end
				if e.type == "Hit" or e.type == "Windup" then
					ev("srv", T(), e.type, e.from or e.unit or -1, e.to or e.target or -1, e.dmg or 0, e.double and "double" or (e.thorns and "thorns") or (e.special and "special") or "-", e.absorbed or 0)
				end
			end
			local snap = sim:SnapshotDelta(snapLast)
			snap.BattleId = id
			queue[#queue + 1] = { el + (o.delay or 0.08), evs, snap }
		end
		while queue[1] and queue[1][1] <= el + 1e-6 do
			local q = table.remove(queue, 1)
			for _, e in ipairs(q[2]) do
				if e.type == "Hit" then ev("net", T(), "Hit", e.from or -1, e.to or -1, e.double and "double" or (e.thorns and "thorns") or "-") end
			end
			if #q[2] > 0 then KC.toClient("BattleState", "Events", q[2], id) end
			KC.toClient("BattleState", "Snapshot", q[3], id)
		end
		seat()
		Mock.Step(1 / fps)
		seat() -- (the camera script runs after the shake's CameraOffset is written)
		if T() > 0.5 / fps then
			frame = frame + 1
			dump(frame)
		end
	end
	S.probeTo = #Mock.Output -- (what the probe prints after the film's last frame is not the film's)
	AF.Dash, AF.Play, Fx.Flash, Fx.Pop = realDash, realPlay, rFlash, rPop
	Mock.FilmEmit, Mock.FilmClear = nil, nil
	KC.toClient("BattleState", "End", { BattleId = id, Mode = o.mode, Outcome = "Left", Won = false, Spectator = false, Reason = "Left" }, id)
	LP:SetAttribute("InBattle", nil)
	Mock.Advance(6)
	floor:Destroy()
	hum.CameraOffset = rest
	local errs = {}
	for i = max(1, #Mock.Errors - 5), #Mock.Errors do errs[#errs + 1] = tostring(Mock.Errors[i] and Mock.Errors[i].msg) end
	ev("undrawn", js(odd))
	return table.concat(errs, " | "), foeId
end

-- the Studio probe's own script, run here on the same fight: proves the probe and the film measure the same thing
local probeFrom = 0
function S.probe(src)
	local load_ = loadstring or load
	-- (the one change: in the mock the client modules live where Rojo puts them, not in the player's PlayerScripts)
	src = src:gsub('lp:WaitForChild%("PlayerScripts"%)', "Mock.GetPath(ROOTS.client)"):gsub("lp%.PlayerScripts", "Mock.GetPath(ROOTS.client)")
	probeFrom = #Mock.Output
	task.spawn(assert(load_(src, "=film_probe.client.lua")))
	Mock.Advance(1.2)
end
function S.probeLines()
	local out = {}
	for i = probeFrom + 1, S.probeTo or #Mock.Output do
		local t = tostring(Mock.Output[i].text)
		if t:find("[melee]", 1, true) then out[#out + 1] = t .. "\n" end
	end
	if #out == 0 then -- (say why)
		for i = max(1, #Mock.Errors - 3), #Mock.Errors do out[#out + 1] = "# error: " .. tostring(Mock.Errors[i] and Mock.Errors[i].msg) .. "\n" end
		for i = max(probeFrom + 1, #Mock.Output - 5), #Mock.Output do out[#out + 1] = "# output: " .. tostring(Mock.Output[i].text) .. "\n" end
	end
	return table.concat(out)
end

function S.facts() -- which melee pets could have the Double strike on their own
	local BCat, PC = mod("shared", "BattleCatalog"), mod("shared", "PetCatalog")
	local out = {}
	for _, d in ipairs(PC.Pets) do
		local s = BCat.UnitStats(d, 100, "Normal", { Evo = 2 })
		if not s.Ranged then out[#out + 1] = d.Id .. ":" .. tostring(d.Special and d.Special.Kind) .. ":" .. fmt("%.2f", s.Interval) end
	end
	return table.concat(out, " ")
end
return S
