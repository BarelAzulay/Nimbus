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
--   PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team, yaw) -> radians: to turn the pet's place about the
--                                              player so it is not inside a wall, nor (then) where another pet of the team
--                                              stands (w = the pet's own small state table, {}; team = the list of them; the way
--                                              toward `yaw`, the picture's far side, is tried first)
--   PetSpace.Round(w, now, dt, me, slot, goal, here, reach, half, paramsOf, team, yaw) -> radians: the same for a follower outside a
--                                              run. slot = the angle of its place now, goal = the one it comes to when my turn is
--                                              over, here = where it stands. Near a wall it does not swing round with my slots
--                                              (through the wall): it goes to its free place at goal the way round me that has no
--                                              wall. With none near it is Turn: nothing is turned. (paramsOf(team.Of) = the rays'
--                                              filter, asked for only when it looks)
--   PetSpace.Nook(w, now, dt, me, angle, r, gap, team) -> x, z      a tight place: where the pet stands from the player. There the room
--                                              decides, not the way I look: each pet takes the place about the player where it can
--                                              be drawn biggest (at most `r` studs from its middle) between the walls, the other pets
--                                              and my camera, keeps it until another is clearly better and glides there round the
--                                              player, never through the camera's side, and not past another pet once the two have kept each other
--                                              off. The less room, the smaller; none ever goes away
--   PetSpace.Leave(w, me, angle)               -- out of a tight place: Turn goes on from where the pet stood there
--   PetSpace.RunScale(size[, natural])        -> the Dungeon's build scale of a pet `size` studs big at scale 1 that would be
--                                              drawn at `natural` (1 a follower, 1.3 in a fight): never bigger than natural
--   PetSpace.InRun(player) -> bool            the player is in a dungeon run (the attribute InBattle = a run id "D12")
--   PetSpace.Rays                             -- rays sent so far (for the checks)
--   PetSpace.Tight(q, now, origin, vx, vz, params, fan) -> bool   in a run: there is less than Dungeon.Tight.Width from wall to wall where
--                                              the player stands or is about to walk (q = the follower's own small table), and it stays
--                                              so until there is an open circle close by (OPEN; a corridor's bend has none, though no
--                                              two walls face each other in its corner); a player who stands or goes slowly where there
--                                              is none (SHUT) is in one, too, however they came there. It goes by the walls alone, so turning the
--                                              camera never changes it
--   PetSpace.Fan(fan, now, origin, params)    -- a tight place's walls as the player sees them: FAN looks all round, again when it is
--                                              Old (they walked on, or FAN_HOLD s went by); the pets' places are worked out from it
--                                              without more rays
--   PetSpace.Free(fan, x, z) -> studs         how far a pet whose middle is there may reach before it is in a wall (< 0: in one)
--   PetSpace.Fits(x, y, z, other) -> studs     how far a pet whose middle is there may reach: Tight.Eye short of my camera, and clear of
--                                              the camera's view of my character, another player's pet (other) MATES more and also clear of my body (nil: no camera or character)
-- Per frame: numbers only (no tables, no instances). Rays: a wall look of a pet is two (a blocked one: more), WALL_HZ times a
-- second; in a tight place the fan is all, however many pets there are and wherever the camera looks.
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
local HOLD = 0.4 -- a pet that has turned away from a wall keeps that place until another (its own, too) is so many studs clearer: it breathes and
-- glances, so places that just fit do not stay so (without it an outer one ran 77 studs in 3 s round a player who stood in the hall). Only
-- the followers (team.Hold): the waiting pets of a fight are bigger and stand by the walls of tighter corners
local TURN_RATE = 4 -- how fast a pet goes round to its free place (1/s)
local TIGHT = RUN.Tight
local TIGHT_HZ = 8 -- looks a second for a tight place, and how long one counts
local TIGHT_HOLD = 1.2
local OPEN = 6 -- it goes on until there is an open circle this big (its radius) ...
local OPEN_FAR = 8 -- ... with its middle at most so many studs from the player
local SHUT = 5.3 -- a player who stands or goes slowly is in one, too, where no circle this big is (a bend's corner: 5.1 at most);
local REST = 2 -- in the open that is looked at again after FAN_STEP studs or FAN_HOLD and so many seconds more
local MATES = 1.5 -- studs more than Tight.Eye that another player's pets keep from my camera: a party's twelve fill no more of the picture
local FAN = 24 -- looks all round in a tight place ...
local FAN_LEN = 16 -- ... this far,
local FAN_STEP = 2.5 -- ... again after the player went so many studs, or so many seconds
local FAN_HOLD = 1
local SPOTS = 48 -- the ways tried for a pet's place there (numbers only, no rays)
local STAY = 0.15 -- a pet leaves its place when another gives it so much more of its size (a small one sooner)
local PAST = 0.3 -- a place past another pet of the team counts so much less for one that was kept from its place by it
local GLIDE = 5 -- radians a second round the player, at most
-- PetSpace.Round, a wall near a follower of a player who walks or turns about:
local WAY_MIN = 0.5 -- radians: the way to a place this far round the player is looked at ...
local WAY_STEP = 0.45 -- ... every so many
local WAY_DEEP = 0.35 -- ... and is no way when the pet would be so much of its half size in a wall
local NEAR = 0.8 -- s after the last wall it met before it follows the slots again
local ROUND_RATE = 7 -- how fast it goes round (1/s; at most GLIDE)
local LEASH = 1.3 -- radians its place goes ahead of the pet itself, at most (from farther it would come through the wall)
local SLIP_IN, SLIP_OUT = 8, 2 -- 1/s: how fast two pets that hold each other up give way (w.Slip, 0 .. 1), and stop doing so
local AHEAD = 0.35 -- s: a walking player's pets look for walls where they will be then
local LEAD = 0.2 -- (free also where the player walks to in this many seconds)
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
	local fit = sqrt(px * px + py * py + pz * pz) - TIGHT.Eye - (other and MATES or 0)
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

function PetSpace.Old(fan, now, origin)
	local gx, gz = origin.X - (fan.X or 1e9), origin.Z - (fan.Z or 1e9)
	return gx * gx + gz * gz >= FAN_STEP * FAN_STEP or now >= fan.At
end

-- the looks all round from `origin`
local function lookRound(fan, origin, again)
	local near, nx, nz = FAN_LEN, 0, 0
	for i = 1, FAN do
		local dx, dz = sin(i / FAN * TAU), cos(i / FAN * TAU)
		local d = clear(origin, dx, dz, FAN_LEN)
		if d < near or i == 1 then
			near, fan.Near, nx, nz = d, i / FAN * TAU, hitNX or 0, hitNZ or 0
		end
		local wall = hitX ~= nil
		fan[i] = wall and hitX or origin.X + dx * FAN_LEN
		fan[FAN + i] = wall and hitZ or origin.Z + dz * FAN_LEN
		fan[2 * FAN + i] = wall
	end
	if near < BALL and not again then
		-- (the player leans on a wall: a ball that starts in it does not see it, the looks along it went through; once more from off it)
		local off = BALL + 0.1 - near
		lookRound(fan, origin + Vector3.new(nx * off, 0, nz * off), true)
	end
end

function PetSpace.Fan(fan, now, origin, params)
	params_ = params
	fan.X, fan.Z, fan.At = origin.X, origin.Z, now + FAN_HOLD
	lookRound(fan, origin + Vector3.new(0, WALL_LIFT, 0))
end

function PetSpace.Free(fan, x, z)
	local best, inside = 1e9, false
	local ax, az, wall = fan[FAN], fan[2 * FAN], fan[3 * FAN]
	for i = 1, FAN do
		local bx, bz, next_ = fan[i], fan[FAN + i], fan[2 * FAN + i]
		local ex, ez = bx - ax, bz - az
		if (az > z) ~= (bz > z) and x < ax + ex * (z - az) / ez then
			inside = not inside
		end
		if wall and next_ then
			local t = min(1, max(0, ((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez + 1e-9)))
			local px, pz = x - ax - ex * t, z - az - ez * t
			best = min(best, px * px + pz * pz)
		end
		ax, az, wall = bx, bz, next_
	end
	return inside and sqrt(best) or -sqrt(best)
end

-- there is an open circle near where the fan was looked at
local function open(fan, size)
	for i = 0, 16 do
		local a = i / 8 * TAU
		local d = i == 0 and 0 or i > 8 and OPEN_FAR or OPEN_FAR / 2
		if PetSpace.Free(fan, fan.X + sin(a) * d, fan.Z + cos(a) * d) >= size then
			return true
		end
	end
	return false
end

-- the studs from the player (x, z) along (dx, dz) to the fan's edge
local function along(fan, x, z, dx, dz)
	local best = FAN_LEN
	local ax, az = fan[FAN] - x, fan[2 * FAN] - z
	for i = 1, FAN do
		local bx, bz = fan[i] - x, fan[FAN + i] - z
		local ca, cb = ax * dz - az * dx, bx * dz - bz * dx
		if (ca > 0) ~= (cb > 0) then
			local t = ca / (ca - cb)
			local d = (ax + (bx - ax) * t) * dx + (az + (bz - az) * t) * dz
			if d > 0 then
				best = min(best, d)
			end
		end
		ax, az = bx, bz
	end
	return best
end

-- how big (studs from its middle, at most r) a pet can be at (x, z) from the player; not over `need`: not looked at further
local function sizeAt(w, me, x, z, r, team, need)
	local fit = min(r, PetSpace.Fits(me.X + x, me.Y + WALL_LIFT, me.Z + z, team.Other) or r)
	for i = 1, #team do
		local o = team[i]
		if o ~= w and o.X then
			local ox, oz = o.X - x, o.Z - z
			fit = min(fit, sqrt(ox * ox + oz * oz) / 0.95 - o.Half)
		end
	end
	if fit > need then
		fit = min(fit, PetSpace.Free(team.Fan, me.X + x, me.Z + z))
		if fit > need and abs(team.Vx) + abs(team.Vz) > 2 then
			fit = min(fit, PetSpace.Free(team.Fan, me.X + x + team.Vx * LEAD, me.Z + z + team.Vz * LEAD))
		end
	end
	return fit
end

-- from the angle a to b, both counted from the camera's side: not through it, only out of it the short way
local function trip(a, b)
	local d = b - a
	return abs(d) > TAU - 0.7 and (d > 0 and d - TAU or d + TAU) or d
end

-- a place's worth by the share of its size a pet has there: under a half it counts double, rather a farther place than a tiny pet
local function worth(k)
	return min(k, 2 * k - 0.5)
end

-- pet w would have to go past another pet of its team to stand at the angle x (from the camera's side)
local function past(w, team, back, x)
	local a = ((w.Is or w.A) - back) % TAU
	for i = 1, #team do
		local o = team[i]
		local at = o ~= w and (o.Is or o.A)
		if at then
			local b = (at - back) % TAU
			local by = x - (o.Go and (o.Go - back) % TAU or b)
			if (a - b) * by < 0 and abs(a - b) > 0.2 and abs(by) > 0.2 then
				return true
			end
		end
	end
	return false
end

-- w and another pet of its team keep each other from their places: their glides are over, but each still stands (Is, its real angle) on the
-- other's side, pushed off by it. They stood so for seconds, then slipped by at 40 studs a second
local function held(w)
	return w.Go and w.Is and abs((w.Go - w.A + math.pi) % TAU - math.pi) < 0.5 and abs((w.Go - w.Is + math.pi) % TAU - math.pi) > 0.3
end
local function stuck(w, team, back)
	if held(w) then
		for i = 1, #team do
			local o = team[i]
			if o ~= w and held(o) and ((w.Is - back) % TAU - (o.Is - back) % TAU) * ((w.Go - back) % TAU - (o.Go - back) % TAU) < 0 then
				return true
			end
		end
	end
	return false
end

function PetSpace.Nook(w, now, dt, me, angle, r, gap, team)
	-- the camera's side, seen from the player: none of my pets glides through it, the angles count from there (0 .. TAU)
	local cam = workspace.CurrentCamera
	local c = cam and cam.CFrame.Position or me
	local back = team.Other and team.Fan.Near or atan2(c.X - me.X, c.Z - me.Z) -- (another player's: from their nearest wall)
	local look = cam and cam.CFrame.LookVector or me
	local lx, lz = c.X - me.X, c.Z - me.Z
	local near = SPACE.Body + gap
	local a = (w.A - back) % TAU
	if now >= (w.At or 0) then
		w.At = now + (w.Go and abs(team.Vx) + abs(team.Vz) < 2 and 2 or 1) / TIGHT_HZ
		local want = w.Go and (w.Go - back) % TAU or a
		local off = stuck(w, team, back)
		if off then
			a, w.Past = (w.Is - back) % TAU, back -- (its glide goes on from where it really stands)
		end
		-- (from then on it keeps to its side of the others, until my camera has turned on: with that rule always on a pet dipped a stud
		-- deeper into the near wall of a bend while the camera went round)
		local keeps = w.Past and abs((back - w.Past + math.pi) % TAU - math.pi) < 0.5
		local slot = (angle - back) % TAU
		local has = w.Go and w.Half and sizeAt(w, me, sin(w.Go) * w.R, cos(w.Go) * w.R, r, team, 0) or -9
		if off or has < r * 0.98 or w.R > near + r + 0.01 then
			local best, go, out, half = -1e9, want, w.R or near + r, max(has, 0)
			local function try(x, reach, size, less)
				-- (its own way, the short way there and to be in the picture count a little)
				local px, pz = sin(x + back) * reach, cos(x + back) * reach
				local vx, vz = px - lx, pz - lz
				less = less + 0.1 * (abs(trip(a, x)) + abs(trip(slot, x))) / TAU
				if vx * look.X + vz * look.Z < 0.64 * sqrt((vx * vx + vz * vz) * (look.X * look.X + look.Z * look.Z)) then
					less = less + 0.15
				end
				if size / r - less > best then
					local fit = min(size, sizeAt(w, me, px, pz, r, team, (best + less) * r))
					local value = worth(fit / r) - less
					if value > best then
						best, go, out, half = value, x, reach, fit
					end
				end
			end
			if w.Go then
				best = worth(has / r) + STAY * max(has, 0) / r - (w.R > near + r + 0.01 and 0.1 or 0) - 0.1 * (abs(trip(a, want)) + abs(trip(slot, want))) / TAU - (off and PAST or 0)
			end
			for i = 1, SPOTS do
				local x = (i - 0.5) / SPOTS * TAU
				local less = keeps and past(w, team, back, x) and PAST or 0
				for k = 0.55, 1, 0.15 do
					try(x, near + r * k, r * k, less)
				end
				for k = 2.2, 3.2, 0.5 do -- a second row
					try(x, near + r * k, r, 0.1 + less)
				end
			end
			want, w.R, w.Half = go, out, half
		else
			w.Half = has
		end
		w.Go = want + back
		w.X, w.Z = sin(w.Go) * w.R, cos(w.Go) * w.R
	end
	local want = (w.Go - back) % TAU
	local d = trip(a, want) * (1 - exp(-2 * TURN_RATE * dt))
	a = a + max(-GLIDE * dt, min(GLIDE * dt, d)) + back
	w.A = a
	-- on its way it comes nearer where a wall is close
	local dx, dz = sin(a), cos(a)
	local reach = w.R
	local d2 = along(team.Fan, me.X, me.Z, dx, dz)
	if d2 < reach + min(r, w.Half) then
		reach = max(near + r * 0.35, min(reach, (d2 + near) / 2))
	end
	w.Out = (w.Out or reach) + (reach - (w.Out or reach)) * (1 - exp(-2 * TURN_RATE * dt))
	w.Out = min(w.Out, max(near + r * 0.35, d2 - r * 0.4))
	return dx * w.Out, dz * w.Out
end

-- out of a tight place: the pet goes on from where it stood there to its own way out (`angle`), not through my camera's side
function PetSpace.Leave(w, me, angle)
	local cam = workspace.CurrentCamera
	local c = cam and cam.CFrame.Position or me
	local back = atan2(c.X - me.X, c.Z - me.Z)
	w.T = trip((w.A - back) % TAU, (angle - back) % TAU)
end

-- the look behind Turn and Round, WALL_HZ times a second: w.Want = the turn from the place (dirX, dirZ) to the nearest free one
-- (side = 1 | -1: the way tried first; nil: toward `yaw`)
local function seek(w, now, origin, dirX, dirZ, reach, half, params, team, yaw, side)
	if now >= (w.At or 0) then
		w.At = now + 1 / WALL_HZ
		params_ = params
		origin = origin + Vector3.new(0, WALL_LIFT, 0)
		-- (the sign that turns this place toward `yaw`, the picture's far side)
		local far = side or (cos(yaw) * dirX - sin(yaw) * dirZ > 0 and -1 or 1)
		local spare = team.Hold and (w.Want or 0) ~= 0 and HOLD or 0
		local best = room(origin, dirX, dirZ, reach, half + spare)
		if best == 0 then
			-- ... and beside it, on the camera's side: a wall at my back that the first look runs along
			best = room(origin + Vector3.new(dirX * reach, 0, dirZ * reach), dirZ * far, -dirX * far, 0, half + spare)
		end
		local want = 0
		w.Met = best < 0
		if best < 0 then
			local wx, wz, nx, nz = hitX, hitZ, hitNX, hitNZ
			-- a turned place: free itself and not alongside in the wall its own place met
			local function try(turn)
				local c, s = cos(turn), sin(turn)
				local x, z = dirX * c - dirZ * s, dirX * s + dirZ * c
				local r = room(origin, x, z, reach, half)
				r = min(r, (origin.X + x * reach - wx) * nx + (origin.Z + z * reach - wz) * nz - half)
				-- (nor by my camera, or before it: there it would be drawn tiny; rather a wing tip in the wall)
				local fit = team.Hold and PetSpace.Fits(origin.X + x * reach, origin.Y, origin.Z + z * reach)
				r = min(r, fit and (fit - 0.75 * half) * 0.4 or r)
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
			local function stay()
				local r, was, had = -1e9, best, want
				best = -1e9
				try(w.Want)
				r, best, want = best, was, had
				if r + HOLD > best then
					best, want = r + HOLD, w.Want
				end
				return r >= -HOLD
			end
			-- where it already stands first, so it never swaps sides on the spot (but not a place toward the camera: it leaves
			-- that as soon as there is another)
			if not (w.Want and w.Want * far > 0 and (team.Hold and stay() or not team.Hold and try(w.Want))) then
				local free = false
				for i = 1, #TURNS, 2 do
					free = free or try(TURNS[i] * far)
				end
				free = free or team.Hold and (w.Want or 0) * far < 0 and stay()
				for i = 2, #TURNS, 2 do
					free = free or try(TURNS[i] * far)
				end
			end
		end
		w.Want = want
		local c, s = cos(want), sin(want)
		w.X, w.Z, w.Half = (dirX * c - dirZ * s) * reach, (dirX * s + dirZ * c) * reach, half
		return true
	end
	return false
end

function PetSpace.Turn(w, now, dt, origin, dirX, dirZ, reach, half, params, team, yaw)
	seek(w, now, origin, dirX, dirZ, reach, half, params, team, yaw)
	local e = 1 - exp(-TURN_RATE * dt)
	local t, want = w.T or 0, w.Want or 0
	if t ~= want then
		t = t + (want - t) * e
		if abs(want - t) < 0.002 then
			t = want
		end
		w.T = t
	end
	return t
end

local function wrap(a)
	return (a + math.pi) % TAU - math.pi
end

-- how much a pet that goes from the angle a round the player by d comes into walls on its way (0: not at all)
local wayX, wayZ = {}, {} -- (the walls its looks met)
local function wayWall(origin, a, d, reach, half)
	local n = floor(abs(d) / WAY_STEP)
	for i = 1, n do
		local x = a + d * i / (n + 1)
		clear(origin, sin(x), cos(x), reach + half)
		wayX[i], wayZ[i] = hitX or 1e9, hitZ or 1e9
	end
	local sum = 0
	for i = 1, n do
		local x = a + d * i / (n + 1)
		local px, pz = origin.X + sin(x) * reach, origin.Z + cos(x) * reach
		-- (past the wall it met itself, or beside one a look next to it met)
		local gx, gz = wayX[i] - origin.X, wayZ[i] - origin.Z
		local free = sqrt(gx * gx + gz * gz) - reach
		for j = max(1, i - 2), min(n, i + 2) do
			local hx, hz = wayX[j] - px, wayZ[j] - pz
			free = min(free, sqrt(hx * hx + hz * hz))
		end
		sum = sum + min(1, max(0, 1 - free / half - WAY_DEEP))
	end
	return sum
end

function PetSpace.Round(w, now, dt, me, slot, goal, here, reach, half, paramsOf, team, yaw)
	if now - (w.Last or 0) > 0.3 then
		w.A, w.Near, w.Way, w.Slip, w.Goal = nil, nil, nil, nil, goal
	end
	w.Last = now
	local turned = wrap(goal - w.Goal)
	if abs(turned) > WAY_MIN then
		-- (I turned round: where will its place be, and is there a wall on the way? not only at the next look)
		w.Goal = goal
		if now >= (w.Quick or 0) then
			w.At, w.Quick = now, now + 1 / WALL_HZ
			if team.TurnAt ~= now then
				team.TurnAt = now
				for i = 1, #team do
					team[i].X = nil -- (all of them look now: where the others stood does not count)
				end
			end
		end
	end
	local at, params = me, nil
	if abs(team.Vx) + abs(team.Vz) > 4 then
		-- (I walk: the place as it will be in AHEAD seconds, else the wall is there before the pet has made way)
		if now >= (team.AheadAt or 0) then
			team.AheadAt = now + 1 / WALL_HZ
			params = paramsOf(team.Of)
			params_ = params
			local v = sqrt(team.Vx * team.Vx + team.Vz * team.Vz)
			team.Ahead = max(0, clear(me + Vector3.new(0, WALL_LIFT, 0), team.Vx / v, team.Vz / v, v * AHEAD + 1) - 1) / v
		end
		at = me + Vector3.new(team.Vx * team.Ahead, 0, team.Vz * team.Ahead)
	end
	-- (a free place on the side of me where it stands: my pets do not have to pass each other)
	local side = nil
	if abs(turned) > WAY_MIN then
		side = wrap(here - yaw) < 0 and 1 or -1
	elseif (w.Want or 0) ~= 0 then
		side = w.Want > 0 and 1 or -1
	end
	if now >= (w.At or 0) then
		params = params or paramsOf(team.Of)
	end
	local looked = seek(w, now, at, sin(goal), cos(goal), reach, half, params, team, yaw, side)
	local to = goal - w.Want
	if looked then
		w.Goal = goal
		local a = w.A or here
		local d = wrap(to - a)
		local origin = at + Vector3.new(0, WALL_LIFT, 0)
		if abs(d) <= WAY_MIN then
			w.Way = nil
		elseif w.A and w.Way and abs(wrap(to - w.WayTo)) < WAY_MIN then
			-- (on its way: it does not turn back)
			w.Met = true
			d = (d > 0) == (w.Way > 0) and d or d - TAU * (d > 0 and 1 or -1)
		elseif w.A or not w.Clear or abs(wrap(to - w.Clear)) > WAY_MIN then
			local swing = wrap(goal - slot)
			if not w.A and abs(swing) > WAY_MIN and swing * d < 0 then
				d = d > 0 and d - TAU or d + TAU -- (the way my slots swing round: that one it goes when it is free)
			end
			local short = wayWall(origin, a, d, reach, half)
			if short > 0 then
				w.Met = true
				local long = d > 0 and d - TAU or d + TAU
				if wayWall(origin, a, long, reach, half) < short then
					d = long
				end
			end
			w.Way, w.WayTo = d, to
			w.Clear = short == 0 and to or nil -- (once is enough: in the open a turn about costs one look at the way)
		end
		if w.Met then
			team.Near = now + NEAR -- (for all of them: one that waits for another must not come through the wall either)
		end
		if now < (team.Near or 0) then
			w.Near, w.A = team.Near, a
		end
		w.To, w.Goes = (w.A or a) + d, goal
	end
	if w.A and w.Near and now > w.Near and abs(wrap(goal - slot)) < 0.1 and abs(w.To - w.A) < 0.1 then
		-- (the wall is behind us: on with the slot itself, from where it stands)
		w.T, w.A, w.Slip = wrap(slot - w.A), nil, nil
	end
	if w.A then
		-- it goes round me by the free way, at its own speed, not with my slots as they swing round
		local want = w.To + wrap(goal - w.Goes)
		local d = (want - w.A) * (1 - exp(-ROUND_RATE * dt))
		local held = abs(d) > 0.02 and d * wrap(w.A - here) > 0 and abs(wrap(w.A - here)) >= LEASH
		if not held then
			w.A = w.A + max(-GLIDE * dt, min(GLIDE * dt, d))
		end
		-- (another pet holds it up: its place waits for it, and the two may brush past each other)
		w.Slip = (w.Slip or 0) + ((held and 1 or 0) - (w.Slip or 0)) * (1 - exp(-(held and SLIP_IN or SLIP_OUT) * dt))
		return slot - w.A
	end
	local t = w.T or 0
	if t ~= w.Want then
		t = t + (w.Want - t) * (1 - exp(-TURN_RATE * dt))
		w.T = abs(w.Want - t) < 0.002 and w.Want or t
	end
	return t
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

function PetSpace.Tight(q, now, origin, vx, vz, params, fan)
	if now >= (q.At or 0) then
		local first = q.At == nil
		q.At = now + 1 / TIGHT_HZ
		q.I = (q.I or 0) % 8 + 1
		params_ = params
		local me = origin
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
		local on = now < (q.Until or 0)
		if not on and (first or q.On or v <= 4) then
			-- (standing in a bend's corner no look across tells it, so it does not hang on the way or the moment they came)
			if PetSpace.Old(fan, q.On and now or now - REST, me) then
				PetSpace.Fan(fan, now, me, params)
			end
			on = not open(fan, (first or q.On) and OPEN or SHUT)
		end
		q.On = on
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
