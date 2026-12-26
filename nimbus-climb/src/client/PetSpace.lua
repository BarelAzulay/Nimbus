-- PetSpace (client, hc-pets1; the owner's words 68 and 69): the room between a player and their pets, and the drawn size of
-- the pets in the Dungeon. LOOKS ONLY: PetController (the followers) and BattleController (the fighter and the two waiting
-- pets) ask it where to draw; the server's positions, reach, hit areas and numbers never hear of it.
--
-- The one rule: the clear gap between a pet's EDGE (its real outline, wings and tail included, on the side that faces the
-- player) and the player's body is Config.Pets.Space.Gap at rest, and never under Space.Min while anything moves.
--
--   PetSpace.Outline(model) -> outline        how far the drawn parts reach from the pivot in 16 directions on the floor
--                                              plane, the wings halfway between rest and the widest of a beat
--   PetSpace.Look(id, model, scale) -> { Edge = its Outline, Half = half its width, Big = its longest side }, all at scale 1,
--                                              measured once per id ("key|stage") on a model fresh from PetBuilder.Build
--   PetSpace.Known(id) -> look | nil
--   PetSpace.Edge(outline, yaw, dx, dz[, k])  -> studs from the pivot to the edge toward the world direction (dx, dz) (a unit
--                                              vector) of a pet turned to `yaw`, drawn at k x the measured size
--   PetSpace.Stand(outline, angle[, k])       -> studs from the player's centre where a pet that looks the way the player
--                                              looks rests; angle = radians from the player's front (+ = to the right)
--   PetSpace.Push(x, z, px, pz, need, fx, fz) -> x, z moved straight out to `need` studs from (px, pz) when nearer (exactly
--                                              on it: along fx, fz)
--   PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team) -> radians to turn the pet's place about the
--                                              player so it is not inside a wall, nor (then) where another pet of the team
--                                              stands (w = the pet's own small state table, {}; team = the list of them)
--   PetSpace.RunScale(size[, natural])        -> the Dungeon's build scale of a pet `size` studs big at scale 1 that would be
--                                              drawn at `natural` (1 a follower, 1.3 in a fight): never bigger than natural
--   PetSpace.InRun(player) -> bool            the player is in a dungeon run (the attribute InBattle = a run id "D12")
--   PetSpace.Rays                             -- rays sent so far (for the checks)
-- Per frame: numbers only (no tables, no instances); a wall look is at most RAYS rays, WALL_HZ times a second and pet.
-- Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetBuilder = require(Shared:WaitForChild("PetBuilder"))

local PetSpace = {}

local sin, cos, exp, sqrt, abs, floor, max, min = math.sin, math.cos, math.exp, math.sqrt, math.abs, math.floor, math.max, math.min
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end
local TAU = math.pi * 2

local SPACE = Config.Pets.Space
local RUN = Config.Pets.Dungeon
PetSpace.BODY = SPACE.Body
PetSpace.Rays = 0

local DIRS = 16
local WALL_HZ = 5 -- wall looks a second and pet
local WALL_LIFT = 1 -- studs over the player's root: over benches and low steps
local TURN_RATE = 4 -- how fast a pet goes round to its free place (1/s)
-- the places tried when a pet's own is in a wall: the nearest turn first
local TURNS = { 0.45, -0.45, 0.9, -0.9, 1.35, -1.35, 1.8, -1.8, 2.3, -2.3 }
local RAYS = #TURNS + 1

local DX, DZ = {}, {}
for i = 1, DIRS do
	local a = (i - 1) / DIRS * TAU
	DX[i], DZ[i] = sin(a), cos(a)
end

----------------------------------------------------------------------
-- The edge
----------------------------------------------------------------------
-- A Part reaches out with its corners. A MeshPart's box is bigger than its (rounded) mesh, so it counts halfway between its
-- box and the ellipsoid in it.
local function reach(out, inv, part)
	local s = part.Size
	local x, _, z, r00, r01, r02, _, _, _, r20, r21, r22 = (inv * part.CFrame):GetComponents()
	local mesh = part:IsA("MeshPart")
	for i = 1, DIRS do
		local dx, dz = DX[i], DZ[i]
		local a = abs(r00 * dx + r20 * dz) * s.X / 2
		local b = abs(r01 * dx + r21 * dz) * s.Y / 2
		local c = abs(r02 * dx + r22 * dz) * s.Z / 2
		local h = a + b + c
		if mesh then
			h = (h + sqrt(a * a + b * b + c * c)) / 2
		end
		out[i] = max(out[i], h + x * dx + z * dz)
	end
end

local BEAT = 9 -- looks at the wings, spread over one beat (0.5 s: PetBuilder's FLAP_HZ 2)
function PetSpace.Outline(model)
	local out = {}
	for i = 1, DIRS do
		out[i] = 0
	end
	local inv = model:GetPivot():Inverse()
	local moving = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 0.98 then
			reach(out, inv, part)
			if part:GetAttribute("PB_Base") then
				moving[#moving + 1] = part
			end
		end
	end
	if #moving > 0 then
		local wide = table.clone(out)
		for i = 1, BEAT do
			PetBuilder.Animate(model, 1 + i / BEAT * 0.5)
			for _, part in ipairs(moving) do
				reach(wide, inv, part)
			end
		end
		for i = 1, DIRS do
			out[i] = (out[i] + wide[i]) / 2
		end
	end
	return out
end

local looks = {}
function PetSpace.Look(id, model, scale)
	local look = looks[id]
	if not look then
		local size = model:GetExtentsSize() / scale
		look = { Edge = PetSpace.Outline(model), Half = max(size.X, size.Z) / 2, Big = max(size.X, size.Y, size.Z) }
		for i = 1, DIRS do
			look.Edge[i] = look.Edge[i] / scale
		end
		looks[id] = look
	end
	return look
end

function PetSpace.Known(id)
	return looks[id]
end

function PetSpace.Edge(outline, yaw, dx, dz, k)
	-- the world direction in the pet's own frame (its front is -Z)
	local s, c = sin(yaw), cos(yaw)
	local a = atan2(dx * c - dz * s, dx * s + dz * c) / TAU * DIRS
	local i = floor(a)
	local f = a - i
	local e0, e1 = outline[i % DIRS + 1], outline[(i + 1) % DIRS + 1]
	return (e0 + (e1 - e0) * f) * (k or 1)
end

function PetSpace.Stand(outline, angle, k)
	-- the pet stands at (sin a, -cos a) in the player's frame and looks along -Z too: the player is the other way
	return SPACE.Body + SPACE.Gap + PetSpace.Edge(outline, 0, -sin(angle), cos(angle), k)
end

function PetSpace.Push(x, z, px, pz, need, fx, fz)
	local dx, dz = x - px, z - pz
	local d = sqrt(dx * dx + dz * dz)
	if d >= need then
		return x, z
	end
	if d < 1e-3 then
		return px + fx * need, pz + fz * need
	end
	local s = need / d
	return px + dx * s, pz + dz * s
end

----------------------------------------------------------------------
-- Walls
----------------------------------------------------------------------
-- how much room (studs, < 0 = that deep in the wall) a pet of half size `half` has at `reach` studs along (dx, dz)
local hitX, hitZ, hitNX, hitNZ -- the wall the last look met
local function room(origin, dx, dz, reach, half, params)
	local len = reach + half
	PetSpace.Rays = PetSpace.Rays + 1
	local ok, hit = pcall(workspace.Raycast, workspace, origin, Vector3.new(dx * len, 0, dz * len), params)
	hitX = nil
	if not ok or not hit then
		return 0
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return 0 -- somebody walks there: no wall
	end
	hitX, hitZ, hitNX, hitNZ = hit.Position.X, hit.Position.Z, hit.Normal.X, hit.Normal.Z
	return hit.Distance - len
end

function PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team)
	if now >= (w.At or 0) then
		w.At = now + 1 / WALL_HZ
		origin = origin + Vector3.new(0, WALL_LIFT, 0)
		local best = room(origin, dirX, dirZ, reach, half, params)
		local want = 0
		if best < 0 then
			local wx, wz, nx, nz = hitX, hitZ, hitNX, hitNZ
			-- a turned place: free itself and not alongside in the wall its own place met
			local function try(turn)
				local c, s = cos(turn), sin(turn)
				local x, z = dirX * c - dirZ * s, dirX * s + dirZ * c
				local r = room(origin, x, z, reach, half, params)
				local side = (origin.X + x * reach - wx) * nx + (origin.Z + z * reach - wz) * nz - half
				r = min(r, side)
				for i = 1, #team do
					local o = team[i]
					if o ~= w and o.X then
						local ox, oz = o.X - x * reach, o.Z - z * reach
						r = min(r, sqrt(ox * ox + oz * oz) - o.Half - half)
					end
				end
				if r > best + 0.05 then
					best, want = r, turn
				end
				return r >= -0.05
			end
			-- where it already stands first, so it never swaps sides on the spot
			if not (w.Want and w.Want ~= 0 and try(w.Want)) then
				for i = 1, #TURNS do
					if try(TURNS[i]) then
						break
					end
				end
			end
		end
		w.Want = want
		local c, s = cos(want) * reach, sin(want) * reach
		w.X, w.Z, w.Half = dirX * c - dirZ * s, dirX * s + dirZ * c, half
	end
	local t = w.T or 0
	local want = w.Want or 0
	if t ~= want then
		t = t + (want - t) * (1 - exp(-TURN_RATE * dt))
		if abs(want - t) < 0.002 then
			t = want
		end
		w.T = t
	end
	return t
end

----------------------------------------------------------------------
-- The Dungeon's size
----------------------------------------------------------------------
function PetSpace.RunScale(size, natural)
	natural = natural or 1
	local set = RUN.Sizes[RUN.Use]
	if not set then
		return natural -- "Now": as everywhere else
	end
	return min(natural, set.Scale, set.Biggest / max(0.5, size))
end

function PetSpace.InRun(player)
	local v = player:GetAttribute(Config.Attr.InBattle)
	return type(v) == "string" and v:sub(1, 1) == "D"
end

return PetSpace
