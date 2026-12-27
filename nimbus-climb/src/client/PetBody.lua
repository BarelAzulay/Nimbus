-- PetBody (client, hc-melee-fix; PLAN_melee1.md F2 and F3): the shape of a drawn body, read ONCE per model, so a bite is
-- measured from the biter's mouth to the target's body and a pet stands at the right height. Looks only: the server's
-- radius, reach and hit areas never hear of it.
--
-- "The body" = the drawn parts that are not a wing, tail, halo, aura or eyelid (PetBuilder's animated groups: PB_G), and for
-- a boss not its arms, wings or crown. All numbers are studs at scale 1 (a pet: / PB_Scale, PetPoses' studs; a boss: / Scale)
-- in the frame of the model's pivot (it faces -Z).
--
--   PetBody.Of(model) -> rec | nil          kept per model (weak keys):
--       Scale                  the model's drawn scale now (PB_Scale x a Rally's AuraScale / a boss's Scale)
--       Down, Front, Hind      the paw lines: the lowest body point under the pivot; the front / rear edge of what stands there
--       Hull = { y, z, ... }   the outline seen from the side (convex; every point is a real corner of the body)
--       Nose = { y, z }        the tip of its nose (a pet with none: the front-most point of its face)
--       Y0, DY, N              the heights of the surface table below
--       X, Top                 half the body's width; its highest point
--   PetBody.Mouth(rec, body) -> fwd, up     its nose with the body posed by `body` (a CFrame in the pet's frame, pose studs, no
--                                           yaw): studs ahead of the pivot's rest place and over it
--   PetBody.Face(rec, body, deep) -> { fwd, up, ... }   every outline point then within `deep` studs of the front-most one: what can
--                                           touch first (a big pet's brow passes over a small one, its nose meets it)
--   PetBody.Surface(rec, angle, y, half) -> r | nil   from the pivot's axis out toward `angle` (PetBody.Angle) at the heights y - half ..
--                                           y + half: studs to the first surface met from outside, a mouth's width around; nil = no
--                                           body there
--   PetBody.Near(rec, angle, y, half) -> r  the same at the nearest height that has a body
--   PetBody.Angle(yaw, dx, dz) -> angle     the world way (dx, dz) in the frame of a model turned to `yaw`
--
-- Where the shape comes from: a mesh pet and every boss from client/PetBodies.lua (baked from the voxel sculpts the meshes were
-- made of: tools/bake_bodies.py; a mesh part's own box holds the toes and the brow at once and tells neither). A pet built of
-- parts (a mesh still loading, a fused look) from its parts, which ARE its shape. Plain Lua 5.1-compatible syntax only.

local PetBody = {}

local abs, max, min, floor, sin, cos, huge = math.abs, math.max, math.min, math.floor, math.sin, math.cos, math.huge
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end
local TAU = 2 * math.pi

local DIRS = 16
PetBody.DIRS = DIRS
PetBody.BANDS, PetBody.BOSS_BANDS = 24, 32 -- heights of the surface table (0.2 to 0.3 world studs each)
PetBody.HALF = 9 -- a pet's row holds the directions of one side only: it is the same on both
PetBody.BOSS_TOP = 8 -- studs at scale 1: no pet bites a boss higher
local ROCK = math.tan(math.rad(20)) -- a body rocks about the edge of what it stands on: the line that touches it at this slope
local WINDOW, BOSS_WINDOW = 0.5, 0.6 -- half the width of the line a surface is looked for on (a mouth: 0.6 world studs)
-- a boss's groups that are not its body
local LIMBS = { ArmL = true, ArmR = true, WingL = true, WingR = true, TierCrown = true }

local DX, DZ = {}, {}
for i = 0, DIRS - 1 do
	-- the angle PetBody.Angle gives: 0 = +Z in the model's frame (its back), as PetSpace's outlines
	DX[i], DZ[i] = sin(i / DIRS * TAU), cos(i / DIRS * TAU)
end

local function scaleOf(model)
	local s = tonumber(model:GetAttribute("PB_Scale")) or tonumber(model:GetAttribute("Scale")) or 1
	s = s * (tonumber(model:GetAttribute("AuraScale")) or 1) -- (a Rally's bigger pet: AttackFx sets it with Model:ScaleTo)
	return (s == s and s > 0 and s < huge) and s or 1
end

----------------------------------------------------------------------
-- Reading a body from its parts
----------------------------------------------------------------------
-- { { cf (pivot frame), hx, hy, hz, y0, y1, z0, z1 }, ... } at scale 1
local function partsOf(model, scale)
	local pv = model:GetPivot()
	local inv = pv:Inverse()
	local boss = model:GetAttribute("BossId") ~= nil
	local out = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("PB_G") == nil and d.Name ~= "ShieldCube"
			and not (boss and d.Parent and LIMBS[d.Parent.Name]) then
			local cf = inv * d.CFrame
			local s = d.Size
			local hx, hy, hz = s.X / 2 / scale, s.Y / 2 / scale, s.Z / 2 / scale
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local p = cf.Position / scale
			local ex = abs(r.X) * hx + abs(u.X) * hy + abs(l.X) * hz
			local ey = abs(r.Y) * hx + abs(u.Y) * hy + abs(l.Y) * hz
			local ez = abs(r.Z) * hx + abs(u.Z) * hy + abs(l.Z) * hz
			out[#out + 1] = { r = r, u = u, l = l, p = p, hx = hx, hy = hy, hz = hz, nose = d.Name == "Nose", x = abs(p.X) + ex, y0 = p.Y - ey, y1 = p.Y + ey, z0 = p.Z - ez, z1 = p.Z + ez }
		end
	end
	return out
end

-- the convex outline of { y, z } points (Andrew's monotone chain); -> a flat { y, z, ... } list
local function hullOf(pts)
	table.sort(pts, function(a, b)
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	local function turn(o, a, b)
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local h = {}
	for pass = 1, 2 do
		local base = #h
		for i = 1, #pts do
			local p = pts[pass == 1 and i or #pts + 1 - i]
			while #h >= base + 2 and turn(h[#h - 1], h[#h], p) <= 1e-9 do
				h[#h] = nil
			end
			h[#h + 1] = p
		end
		h[#h] = nil -- (the other half starts with it)
	end
	local out = {}
	for _, p in ipairs(h) do
		out[#out + 1], out[#out + 2] = p[1], p[2]
	end
	return out
end

-- how far out along (dx, dz), `side` studs off the axis, the box `b` still is (nil: the line misses it)
local function exitOf(b, dx, dz, side)
	local ox, oz = -dz * side - b.p.X, dx * side - b.p.Z
	local t1 = huge
	local t0 = -huge
	for i = 1, 3 do
		local ax = (i == 1 and b.r) or (i == 2 and b.u) or b.l
		local h = (i == 1 and b.hx) or (i == 2 and b.hy) or b.hz
		local o, d = ox * ax.X + oz * ax.Z, dx * ax.X + dz * ax.Z
		if abs(d) < 1e-6 then
			if abs(o) > h then
				return nil
			end
		else
			local a, c = (-h - o) / d, (h - o) / d
			if a > c then
				a, c = c, a
			end
			t0, t1 = max(t0, a), min(t1, c)
		end
	end
	return (t1 >= t0 and t1 > 0) and t1 or nil
end

-- one cell of the surface table: band `k` (0 ..), direction `i` (0 .. DIRS - 1) -> studs, 0 = no body there
local function look(rec, k, i)
	local y = rec.Y0 + (k + 0.5) * rec.DY
	local dx, dz = DX[i], DZ[i]
	local win, half = rec.Window, 0.5 * rec.DY - 0.01
	local far = { 0, 0, 0, 0, 0 } -- five lines across the mouth
	for _, b in ipairs(rec.Parts) do
		if b.y0 < y + half and b.y1 > y - half then
			for s = 1, 5 do
				far[s] = max(far[s], exitOf(b, dx, dz, (s - 3) / 2 * win) or 0)
			end
		end
	end
	table.sort(far)
	-- (a boss: what only one of the five meets is the edge of a tail or a spike that sways out of the way)
	return (rec.Window == BOSS_WINDOW and far[5] - far[4] > 1) and far[4] or far[5]
end

-- the record of a model from its parts (every pet built of parts; the bake)
function PetBody.Measure(model)
	local s = scaleOf(model)
	local parts = partsOf(model, s)
	if #parts == 0 then
		return nil
	end
	local lo, hi, x = huge, -huge, 0
	for _, b in ipairs(parts) do
		lo, hi, x = min(lo, b.y0), max(hi, b.y1), max(x, b.x)
	end
	local pts = {}
	for _, b in ipairs(parts) do
		for q = 0, 7 do
			local c = b.p + b.r * (b.hx * ((q % 2) * 2 - 1)) + b.u * (b.hy * ((floor(q / 2) % 2) * 2 - 1)) + b.l * (b.hz * (floor(q / 4) * 2 - 1))
			pts[#pts + 1] = { c.Y, c.Z }
		end
	end
	-- the paw lines: the edge it rocks about on the floor and nothing of it goes under (a round slime's, not its widest)
	local ahead, behind = 0, 0
	for _, p in ipairs(pts) do
		local up = (p[1] - lo) / ROCK
		ahead, behind = max(ahead, -p[2] - up), max(behind, p[2] - up)
	end
	-- the nose: the part of that name, else the front-most box over the lower third (a frog's toes are ahead of its face)
	local nose, front = nil, huge
	for _, b in ipairs(parts) do
		local named = b.nose == true
		if (named or (b.p.Y > lo + 0.36 * (hi - lo) and b.p.Y < lo + 0.8 * (hi - lo))) and (b.z0 < front - 1e-6 or (named and not nose)) then
			if named or not (nose and nose.nose) then
				nose, front = b, b.z0
			end
		end
	end
	nose = nose or parts[1]
	local boss = model:GetAttribute("BossId") ~= nil
	local top = boss and min(hi, lo + PetBody.BOSS_TOP) or hi
	local n = boss and PetBody.BOSS_BANDS or PetBody.BANDS
	return { Scale = s, Down = max(0, -lo), Front = ahead, Hind = behind, Hull = hullOf(pts), Nose = { nose.p.Y, nose.z0 }, Y0 = lo, DY = (top - lo) / n,
		N = n, X = x, Top = hi, Window = boss and BOSS_WINDOW or WINDOW, Parts = parts, Cells = {} }
end

----------------------------------------------------------------------
-- The baked bodies
----------------------------------------------------------------------
local baked = nil
local function table_()
	if baked == nil then
		local inst = script.Parent:FindFirstChild("PetBodies")
		local ok, r = pcall(function()
			return inst and require(inst)
		end)
		baked = (ok and type(r) == "table") and r or {}
	end
	return baked
end

-- the baked row of a model: a boss's id, else the body mesh among its parts (MeshLibrary's ML_Key)
local function rowOf(model)
	local rows = table_()
	local boss = model:GetAttribute("BossId")
	if boss ~= nil then
		return rows["boss_" .. tostring(boss)]
	end
	if model:GetAttribute("ML_Mesh") ~= true then
		return nil
	end
	for _, d in ipairs(model:GetChildren()) do
		local key = d:GetAttribute("ML_Key")
		local row = type(key) == "string" and rows[key] or nil
		if row then
			return row
		end
	end
	return nil
end

local cache = setmetatable({}, { __mode = "k" })
function PetBody.Of(model)
	if typeof(model) ~= "Instance" then
		return nil
	end
	local rec = cache[model]
	if rec == nil then
		local ok, r = pcall(function()
			local row = rowOf(model)
			if not row then
				return PetBody.Measure(model)
			end
			return { Scale = scaleOf(model), Down = row.Down, Front = row.Front, Hind = row.Hind, Hull = row.Hull, Nose = row.Nose, Y0 = row.Y0, DY = row.DY, N = row.N,
				X = row.X, Top = row.Top, Row = row.Shell, Unit = row.Unit, Dirs = row.Dirs, Cells = row.Cells }
		end)
		rec = ok and r or false
		cache[model] = rec
	elseif rec then
		rec.Scale = scaleOf(model)
	end
	return rec or nil
end

local function cell(rec, k, i)
	local at = k * DIRS + i
	local v = rec.Cells[at]
	if v == nil then
		if rec.Row then
			local n = rec.Dirs
			local c = k * n + ((i >= n) and DIRS - i or i)
			v = (tonumber(string.sub(rec.Row, 2 * c + 1, 2 * c + 2), 16) or 0) * rec.Unit
		else
			v = look(rec, k, i)
		end
		rec.Cells[at] = v
	end
	return v
end
PetBody._Cell = cell -- (the bake reads it)

function PetBody.Angle(yaw, dx, dz)
	local s, c = sin(yaw), cos(yaw)
	return atan2(dx * c - dz * s, dx * s + dz * c)
end

function PetBody.Surface(rec, angle, y, half)
	-- (its own height, and those the window covers a third of)
	half = max(0, (half or 0) / rec.DY - 0.35)
	local at = (y - rec.Y0) / rec.DY
	local k0, k1 = floor(at - half), floor(at + half)
	if k1 < 0 or k0 > rec.N - 1 then
		return nil
	end
	local a = angle / TAU * DIRS
	local i = floor(a)
	local fx = a - i
	local best = 0
	for k = max(0, k0), min(rec.N - 1, k1) do
		-- (between two directions the distance goes evenly)
		local a0, a1 = cell(rec, k, i % DIRS), cell(rec, k, (i + 1) % DIRS)
		if a0 > 0 and a1 > 0 then
			best = max(best, a0 + (a1 - a0) * fx)
		else
			best = max(best, fx < 0.5 and a0 or a1)
		end
	end
	return best > 0 and best or nil
end

function PetBody.Near(rec, angle, y, half)
	local r = PetBody.Surface(rec, angle, y, half)
	for k = 1, rec.N do
		if r then
			break
		end
		r = PetBody.Surface(rec, angle, y - k * rec.DY, half) or PetBody.Surface(rec, angle, y + k * rec.DY, half)
	end
	return r or 0
end

function PetBody.Mouth(rec, body)
	local p = body * Vector3.new(0, rec.Nose[1], rec.Nose[2])
	return -p.Z, p.Y
end

function PetBody.Face(rec, body, deep)
	local h, pts, front = rec.Hull, {}, -huge
	for i = 1, #h, 2 do
		local p = body * Vector3.new(0, h[i], h[i + 1])
		-- (the face between two corners too: a forehead meets a muzzle half-way up)
		local prev = pts[#pts]
		local n = prev and floor((p - prev).Magnitude / 0.35) or 0
		for q = 1, n do
			pts[#pts + 1] = prev + (p - prev) * (q / (n + 1))
		end
		pts[#pts + 1] = p
		front = max(front, -p.Z)
	end
	pts[#pts + 1] = body * Vector3.new(0, rec.Nose[1], rec.Nose[2])
	local out = {}
	for _, p in ipairs(pts) do
		if -p.Z >= front - deep then
			out[#out + 1], out[#out + 2] = -p.Z, p.Y
		end
	end
	return out
end

return PetBody
