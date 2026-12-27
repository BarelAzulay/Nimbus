-- PetSpace (client, hc-pets1; the owner's words 68 and 69): the room between a player and their pets, and the drawn size of
-- the pets in the Dungeon. LOOKS ONLY: PetController (the followers) and BattleController (the fighter and the two waiting
-- pets) ask it where to draw; the server's positions, reach, hit areas and numbers never hear of it.
--
-- The one rule: the clear gap between a pet's EDGE (its real outline, wings and tail included, on the side that faces the
-- player) and the player's body is Config.Pets.Space.Gap at rest, and never under Space.Min while anything moves.
--
--   PetSpace.Outline(model) -> outline        how far the drawn parts reach from the pivot in 16 directions on the floor
--                                              plane, the wings at Space.Wings x the widest of a beat
--   PetSpace.Look(id, model, scale) -> { Edge = its Outline, Half = its farthest reach, Big = its longest side }, all at scale 1,
--                                              measured once per id ("key|stage") on a model fresh from PetBuilder.Build
--   PetSpace.Known(id) -> look | nil
--   PetSpace.Edge(outline, yaw, dx, dz[, k])  -> studs from the pivot to the edge toward the world direction (dx, dz) (a unit
--                                              vector) of a pet turned to `yaw`, drawn at k x the measured size
--   PetSpace.Stand(outline, angle[, k])       -> studs from the player's centre where a pet that looks the way the player
--                                              looks rests; angle = radians from the player's front (+ = to the right)
--   PetSpace.Push(x, z, px, pz, need, fx, fz) -> x, z moved straight out to `need` studs from (px, pz) when nearer (exactly
--                                              on it: along fx, fz)
--   PetSpace.View(v, dt)                      -- once a frame: v.Yaw = the way my camera looks (eased), v.Side = 1 | -1: my pets'
--                                              places in a fight and in a run go by it, not by the way I face, so they stand left
--                                              and right in the picture and never between the camera and me. A place `angle` from
--                                              the front is at v.Yaw - angle * v.Side; a quick look back mirrors the places
--                                              (Side) instead of sending every pet half round me
--   PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team, yaw) -> radians, studs: to turn the pet's place about the
--                                              player so it is not inside a wall, nor (then) where another pet of the team
--                                              stands (w = the pet's own small state table, {}; team = the list of them; the way
--                                              toward `yaw`, the picture's far side, is tried first; in a corridor they line up there: the studs
--                                              are how much farther out)
--   PetSpace.RunScale(size[, natural])        -> the Dungeon's build scale of a pet `size` studs big at scale 1 that would be
--                                              drawn at `natural` (1 a follower, 1.3 in a fight): never bigger than natural
--   PetSpace.InRun(player) -> bool            the player is in a dungeon run (the attribute InBattle = a run id "D12")
--   PetSpace.Rays                             -- rays sent so far (for the checks)
-- Per frame: numbers only (no tables, no instances); a wall look is two rays (a blocked pet: up to 30), WALL_HZ times a second and pet.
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
local unpack = table.unpack or unpack
local TAU = math.pi * 2

local SPACE = Config.Pets.Space
local RUN = Config.Pets.Dungeon
PetSpace.BODY = SPACE.Body
PetSpace.Rays = 0

local DIRS = 16
local WALL_HZ = 5 -- wall looks a second and pet
local WALL_LIFT = 1 -- studs over the player's root: over benches and low steps
local TURN_RATE = 4 -- how fast a pet goes round to its free place (1/s)
local LINE, LINE_MAX = 0.8, 24 -- pets in a line: this share of their half sizes between two; no farther out than this
local ALONG = { 0, 0.06, -0.06, 0.12, -0.12 }
local VIEW_RATE = 7 -- how fast the places follow my camera (1/s)
local VIEW_SLACK = 0.17 -- radians the camera may look aside before they follow: small looks leave the pets where they are
local VIEW_FLIP = 1.75 -- radians the places may be behind the camera before they are mirrored
-- the places tried when a pet's own is in a wall: the nearest turn first
local TURNS = {}
for i = 1, 9 do
	TURNS[2 * i - 1], TURNS[2 * i] = 0.3 * i, -0.3 * i
end

local DX, DZ = {}, {}
for i = 1, DIRS do
	local a = (i - 1) / DIRS * TAU
	DX[i], DZ[i] = sin(a), cos(a)
end

----------------------------------------------------------------------
-- The edge
----------------------------------------------------------------------
-- a part (a MeshPart: its box, a little more than its rounded mesh) reaches out with its corners
local function reach(out, inv, part)
	local s = part.Size
	local x, _, z, r00, r01, r02, _, _, _, r20, r21, r22 = (inv * part.CFrame):GetComponents()
	for i = 1, DIRS do
		local dx, dz = DX[i], DZ[i]
		local a = abs(r00 * dx + r20 * dz) * s.X / 2
		local b = abs(r01 * dx + r21 * dz) * s.Y / 2
		local c = abs(r02 * dx + r22 * dz) * s.Z / 2
		out[i] = max(out[i], a + b + c + x * dx + z * dz)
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
		local wide = { unpack(out) }
		for i = 1, BEAT do
			PetBuilder.Animate(model, 1 + i / BEAT * 0.5)
			for _, part in ipairs(moving) do
				reach(wide, inv, part)
			end
		end
		for i = 1, DIRS do
			out[i] = out[i] + (wide[i] - out[i]) * SPACE.Wings
		end
	end
	return out
end

local looks = {}
function PetSpace.Look(id, model, scale)
	local look = looks[id]
	if not look then
		local size = model:GetExtentsSize() / scale
		look = { Edge = PetSpace.Outline(model), Half = 0, Big = max(size.X, size.Y, size.Z) }
		for i = 1, DIRS do
			look.Edge[i] = look.Edge[i] / scale
			look.Half = max(look.Half, look.Edge[i])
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

function PetSpace.View(v, dt)
	local cam = workspace.CurrentCamera
	local rv = cam and cam.CFrame.RightVector -- (level also when the camera looks straight down)
	local yaw = rv and atan2(-rv.Z, rv.X) or v.Yaw or 0
	if not v.Yaw then
		v.Yaw, v.Side = yaw, 1
		return
	end
	local d = (yaw - v.Yaw + math.pi) % TAU - math.pi
	if abs(d) > VIEW_FLIP then
		v.Yaw, v.Side = v.Yaw + math.pi, -v.Side
		d = d > 0 and d - math.pi or d + math.pi
	end
	d = d - max(-VIEW_SLACK, min(VIEW_SLACK, d))
	v.Yaw = (v.Yaw + d * (1 - exp(-VIEW_RATE * dt))) % TAU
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

function PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team, yaw)
	if now >= (w.At or 0) then
		w.At = now + 1 / WALL_HZ
		origin = origin + Vector3.new(0, WALL_LIFT, 0)
		-- (the sign that turns this place toward `yaw`, the picture's far side)
		local far = cos(yaw) * dirX - sin(yaw) * dirZ > 0 and -1 or 1
		local best = room(origin, dirX, dirZ, reach, half, params)
		if best == 0 then
			-- ... and beside it, on the camera's side: a wall at my back that the first look runs along
			best = room(origin + Vector3.new(dirX * reach, 0, dirZ * reach), dirZ * far, -dirX * far, 0, half, params)
		end
		local want, out, inLine = 0, 0, false
		if best < 0 then
			local wx, wz, nx, nz = hitX, hitZ, hitNX, hitNZ
			-- a turned place: free itself and not alongside in the wall its own place met
			-- (`line`: a corridor has no second place about the player: farther out, behind the pet that stands ahead)
			local function try(turn, line)
				local c, s = cos(turn), sin(turn)
				local x, z = dirX * c - dirZ * s, dirX * s + dirZ * c
				local at = reach
				if line then
					-- (the nearest place that nobody has: one with its own place there goes first, then the team's order)
					at = SPACE.Body + SPACE.Gap + half
					for _ = 1, #team do
						local before = true
						for i = 1, #team do
							local o = team[i]
							before = before and o ~= w
							if o ~= w and o.X and (before or not o.Line) then
								local there, need = o.X * x + o.Z * z, (o.Half + half) * LINE
								if there > 0 and abs(there - at) < need - 0.01 then
									at = there + need
								end
							end
						end
					end
					if at > LINE_MAX then
						return false
					end
				elseif reach > SPACE.Body + SPACE.Gap + half + 1 and -sin(yaw) * x - cos(yaw) * z > 0.9 then
					return false -- (a third pet, far out: straight ahead it takes its turn in the line)
				end
				local r = room(origin, x, z, at, half, params)
				local side = (origin.X + x * at - wx) * nx + (origin.Z + z * at - wz) * nz - half
				r = min(r, side)
				for i = 1, line and 0 or #team do
					local o = team[i]
					if o ~= w and o.X and not o.Line then
						local ox, oz = o.X - x * reach, o.Z - z * reach
						r = min(r, (sqrt(ox * ox + oz * oz) - o.Half - half) * 0.4) -- (in a tight corner rather two wing tips together than one in the wall)
					end
				end
				if r > best + 0.05 then
					best, want, out, inLine = r, turn, at - reach, line == true
				end
				return r >= -0.05
			end
			-- where it already stands first, so it never swaps sides on the spot (but not a place toward the camera: it leaves
			-- that as soon as there is another)
			if not (w.Want and (w.Line or w.Want * far > 0) and try(w.Want, w.Line)) then
				local free = false
				for i = 1, #TURNS do
					-- (toward the camera only when there is no line either: a pet there is the one in the way)
					free = free or i % 2 == 1 and try(TURNS[i] * far)
				end
				-- the line runs along the wall it met, toward the camera's far side
				local ahead = -nz * -sin(yaw) + nx * -cos(yaw) > 0 and 1 or -1
				local along = atan2(dirX * nx * ahead + dirZ * nz * ahead, -dirX * nz * ahead + dirZ * nx * ahead)
				for i = 1, #ALONG do
					free = free or try(along + ALONG[i], true)
				end
				for i = 2, #TURNS, 2 do
					free = free or try(TURNS[i] * far)
				end
			end
		end
		w.Want, w.Out, w.Line = want, out, inLine
		local c, s = cos(want) * (reach + out), sin(want) * (reach + out)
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
	local o = w.O or 0
	if o ~= w.Out then
		o = o + (w.Out - o) * (1 - exp(-TURN_RATE * dt))
		if abs(w.Out - o) < 0.01 then
			o = w.Out
		end
		w.O = o
	end
	return t, o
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
