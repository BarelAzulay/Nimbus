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
--                                              toward `yaw`, the picture's far side, is tried first). team.Tight (a tight place): only a
--                                              free place counts, also a second row (the studs = how much farther out); w.Wait = there is none
--   PetSpace.RunScale(size[, natural])        -> the Dungeon's build scale of a pet `size` studs big at scale 1 that would be
--                                              drawn at `natural` (1 a follower, 1.3 in a fight): never bigger than natural
--   PetSpace.InRun(player) -> bool            the player is in a dungeon run (the attribute InBattle = a run id "D12")
--   PetSpace.Rays                             -- rays sent so far (for the checks)
--   PetSpace.Tight(q, now, origin, vx, vz, params) -> bool   in a run: there is less than Dungeon.Tight.Width from wall to wall where
--                                              the player stands or is about to walk (q = the follower's own small table). It goes by the
--                                              walls alone, so turning the camera never changes it
--   PetSpace.Behind(origin, dx, dz, half, params) -> studs   how far a pet there, on its way to its place, may reach before it is in a wall
--   PetSpace.Fits(x, y, z, other) -> studs     how far a pet whose middle is there may reach: Tight.Eye short of my camera, and clear of
--                                              the camera's view of my character, another player's pet (other) also clear of my body (nil: no camera or character)
-- Per frame: numbers only (no tables, no instances). Rays: a wall look of a pet is two (a blocked one: more), WALL_HZ times a second.
-- Plain Lua 5.1-compatible syntax only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetBuilder = require(Shared:WaitForChild("PetBuilder"))

local Players = game:GetService("Players")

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
local TIGHT = RUN.Tight
local TIGHT_HZ = 8 -- looks a second for a tight place, and how long one counts
local TIGHT_HOLD = 1.2
local SQUEEZE = 41 -- the turns tried there (0.15 radians apart: all round), in each of two rows
local TIGHT_AHEAD = 12 -- studs before a walking player that are looked at too: the pets are small before they reach the mouth
local BALL = 0.7 -- a look is a ball this thick, so it does not slip between the bars of a door ...
local BACK = 0.5 -- ... and starts this far behind: a wall the player leans on is in front of it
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
	v.Go = abs(d) > (v.Go and 0.03 or VIEW_SLACK) -- (once they follow, they go all the way)
	if v.Go then
		v.Yaw = (v.Yaw + d * (1 - exp(-VIEW_RATE * dt))) % TAU
	end
end

----------------------------------------------------------------------
-- Walls
----------------------------------------------------------------------
-- the studs from `origin` along (dx, dz) to the nearest wall, at most `len`
local hitX, hitZ, hitNX, hitNZ -- the wall the last look met
local params_ -- the RaycastParams of the look that runs
local function clear(origin, dx, dz, len)
	hitX = nil
	PetSpace.Rays = PetSpace.Rays + 1
	local far = len + BACK - BALL
	local ok, hit = pcall(workspace.Spherecast, workspace, origin - Vector3.new(dx * BACK, 0, dz * BACK), BALL, Vector3.new(dx * far, 0, dz * far), params_)
	if not ok or not hit then
		return len
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return len -- somebody walks there: no wall
	end
	hitX, hitZ, hitNX, hitNZ = hit.Position.X, hit.Position.Z, hit.Normal.X, hit.Normal.Z
	return max(0, hit.Distance + BALL - BACK)
end

-- the free studs between a pet's middle (dx, dz from the player) and the wall behind it; < 0: a wall is between the two
function PetSpace.Behind(origin, dx, dz, half, params)
	params_ = params
	local d = sqrt(dx * dx + dz * dz)
	return d < 0.1 and half or clear(origin + Vector3.new(0, WALL_LIFT, 0), dx / d, dz / d, d + half) - d
end

-- how much room (studs, < 0 = that deep in the wall) a pet of half size `half` has at `reach` studs along (dx, dz)
local function room(origin, dx, dz, reach, half)
	local free = clear(origin, dx, dz, reach + half)
	return hitX and free - reach - half or 0
end

function PetSpace.Fits(x, y, z, other)
	local cam = workspace.CurrentCamera
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not cam or not root then
		return nil
	end
	local c, m = cam.CFrame.Position, root.Position
	local px, py, pz = x - c.X, y - c.Y, z - c.Z
	local fit = sqrt(px * px + py * py + pz * pz) - TIGHT.Eye
	if other then
		fit = min(fit, sqrt((x - m.X) * (x - m.X) + (z - m.Z) * (z - m.Z)) - 2)
	end
	local vx, vz = m.X - c.X, m.Z - c.Z
	local len = sqrt(vx * vx + vz * vz)
	if len > 1 then
		local t = (px * vx + pz * vz) / (len * len)
		if t > 0 and t < 1 then
			fit = min(fit, abs(px * vz - pz * vx) / len - 2.3 * t - 0.2) -- (the arms reach 2 studs from my middle)
		end
	end
	return fit
end

-- a tight place's own search: the first place that is free of walls and pets, not near my camera and not between it and my
-- character. -> found, all places were tried
local function squeeze(w, now, walks, origin, dirX, dirZ, reach, half, team, far)
	local lead = 0.2 -- (free also where the player walks to in this many seconds)
	local function try(turn, out)
		local c, s = cos(turn), sin(turn)
		local x, z = dirX * c - dirZ * s, dirX * s + dirZ * c
		local at = reach + out
		if (PetSpace.Fits(origin.X + x * at, origin.Y, origin.Z + z * at, team.Other) or half) < half * 0.7 then
			return false
		end
		for i = 1, #team do
			local o = team[i]
			if o ~= w and o.X then
				local ox, oz = o.X - x * at, o.Z - z * at
				if sqrt(ox * ox + oz * oz) < (o.Half + half) * 0.95 then
					return false
				end
			end
		end
		local on = max(0, x * (team.Vx or 0) + z * (team.Vz or 0)) * lead
		if room(origin, x, z, at, half + on) < -0.05 then
			return false
		end
		if turn ~= w.Want or out ~= w.Out then
			-- (a new place: also not along a wall that the look to it only skimmed)
			local there = origin + Vector3.new(x * at, 0, z * at)
			if room(there, z, -x, 0, half) < -0.3 or room(there, -z, x, 0, half) < -0.3 then
				return false
			end
		end
		w.Want, w.Out = turn, out
		return true
	end
	-- its own way out first, then turned more and more, to the far side and to the near one; then a second row (8 rays a look)
	local from = PetSpace.Rays
	local function seek(n, last)
		while n < last and PetSpace.Rays - from < 8 do
			local i = n % SQUEEZE
			if try(floor((i + 1) / 2) * 0.15 * (i % 2 == 1 and far or -far), n >= SQUEEZE and 2 * half + 0.2 or 0) then
				return true, n
			end
			n = n + 1
		end
		return false, n
	end
	local has = w.Want and not w.Wait
	if has and (w.Out or 0) > 0 and not walks and now >= (w.Better or 0) then
		-- the player stands: a pet of the second row comes nearer when it can
		w.Better = now + 1
		if seek(0, SQUEEZE) then
			return true
		end
	end
	if has and try(w.Want, w.Out or 0) then
		return true
	end
	from = PetSpace.Rays
	local free, n = seek(w.Next or 0, 2 * SQUEEZE)
	local all = n >= 2 * SQUEEZE
	w.Next = not free and not all and n or nil
	if free then
		return true
	end
	lead = 0.1
	return has and try(w.Want, w.Out or 0), all
end

function PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team, yaw)
	local tight = team.Tight == true
	if (w.Tight or false) ~= tight then
		w.Tight, w.At, w.Wait, w.Want, w.Out = tight, 0, nil, nil, 0
	end
	if now >= (w.At or 0) then
		local walks = tight and abs(team.Vx or 0) + abs(team.Vz or 0) > 2
		w.At = now + (walks and 0.5 or 1) / WALL_HZ
		params_ = params
		origin = origin + Vector3.new(0, WALL_LIFT, 0)
		-- (the sign that turns this place toward `yaw`, the picture's far side)
		local far = cos(yaw) * dirX - sin(yaw) * dirZ > 0 and -1 or 1
		if tight then
			local free, all = squeeze(w, now, walks, origin, dirX, dirZ, reach, half, team, far)
			if not free then
				w.X = nil
				if all then
					w.At = now + (walks and 0.4 or 1)
				end
			elseif w.Wait then
				w.T, w.O = w.Want, w.Out -- (nobody saw it wait: it comes back right there)
			end
			w.Wait = not free
		else
			local best = room(origin, dirX, dirZ, reach, half)
			if best == 0 then
				-- ... and beside it, on the camera's side: a wall at my back that the first look runs along
				best = room(origin + Vector3.new(dirX * reach, 0, dirZ * reach), dirZ * far, -dirX * far, 0, half)
			end
			local want = 0
			if best < 0 then
				local wx, wz, nx, nz = hitX, hitZ, hitNX, hitNZ
				-- a turned place: free itself and not alongside in the wall its own place met
				local function try(turn)
					local c, s = cos(turn), sin(turn)
					local x, z = dirX * c - dirZ * s, dirX * s + dirZ * c
					local r = room(origin, x, z, reach, half)
					r = min(r, (origin.X + x * reach - wx) * nx + (origin.Z + z * reach - wz) * nz - half)
					for i = 1, #team do
						local o = team[i]
						if o ~= w and o.X then
							-- (in a tight corner rather two wing tips together than one in the wall)
							local ox, oz = o.X - x * reach, o.Z - z * reach
							r = min(r, (sqrt(ox * ox + oz * oz) - o.Half - half) * 0.4)
						end
					end
					if r > best + 0.05 then
						best, want = r, turn
					end
					return r >= -0.05
				end
				-- where it already stands first, so it never swaps sides on the spot (but not a place toward the camera: it leaves
				-- that as soon as there is another)
				if not (w.Want and w.Want * far > 0 and try(w.Want)) then
					local free = false
					for i = 1, #TURNS, 2 do
						free = free or try(TURNS[i] * far)
					end
					for i = 2, #TURNS, 2 do
						free = free or try(TURNS[i] * far)
					end
				end
			end
			w.Want, w.Out = want, 0
		end
		if not w.Wait then
			local at = reach + w.Out
			local c, s = cos(w.Want) * at, sin(w.Want) * at
			w.X, w.Z, w.Half = dirX * c - dirZ * s, dirX * s + dirZ * c, half
		end
	end
	local e = 1 - exp(-(tight and TURN_RATE * 2 or TURN_RATE) * dt)
	local t, want = w.T or 0, w.Want or 0
	if t ~= want then
		t = t + (want - t) * e
		if abs(want - t) < 0.002 then
			t = want
		end
		w.T = t
	end
	local o, out = w.O or 0, w.Out or 0
	if o ~= out then
		o = o + (out - o) * e
		if abs(out - o) < 0.01 then
			o = out
		end
		w.O = o
	end
	return t, o
end

-- less than Tight.Width from wall to wall through `origin` along (dx, dz), the two facing each other (a room's corner is no tight place)
local function narrow(origin, dx, dz)
	local a = clear(origin, dx, dz, TIGHT.Width)
	local nx, nz = hitNX, hitNZ
	if not hitX then
		return false
	end
	clear(origin, -dx, -dz, TIGHT.Width - a)
	return hitX ~= nil and nx * hitNX + nz * hitNZ < -0.5
end

function PetSpace.Tight(q, now, origin, vx, vz, params)
	if now >= (q.At or 0) then
		local first = q.At == nil
		q.At = now + 1 / TIGHT_HZ
		q.I = (q.I or 0) % 8 + 1
		params_ = params
		origin = origin + Vector3.new(0, WALL_LIFT, 0)
		local v = sqrt(vx * vx + vz * vz)
		local is = false
		if v > 4 and q.I % 2 == 0 then
			local dx, dz = vx / v, vz / v
			local d = clear(origin, dx, dz, TIGHT_AHEAD) - 1
			is = d > 1 and narrow(origin + Vector3.new(dx * d, 0, dz * d), -dz, dx)
		else
			-- one of four ways across at a time (at first all four)
			for i = first and 1 or q.I, first and 4 or q.I do
				local a = (v > 4 and floor(i / 2) or i) * math.pi / 4
				is = is or narrow(origin, sin(a), cos(a))
			end
		end
		if is then
			q.Until = now + TIGHT_HOLD
		end
		q.On = now < (q.Until or 0)
	end
	return q.On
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
