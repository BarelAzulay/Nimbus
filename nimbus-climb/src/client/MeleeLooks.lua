-- MeleeLooks (client, lane hc-melee-proto; PLAN_melee1.md 3.2 to 3.6): PROTOTYPES of three looks of the melee attack, for the
-- owner to pick from. Config.Battle.Feel.Melee.Style = "Bounce" | "Swoop" | "Pounce" turns one on; with no Style nothing here is
-- loaded and the game is the lane hc-melee-fix as it was. After the pick the chosen look is built for good and this file goes.
--
-- A look = the shapes of one attack (PetPoses' frame of plain numbers, the same rig: one rigid body, wings, tail, halo) and a few
-- numbers AttackFx reads. The hit time, the reach and the places are AttackFx's and the server's: a look never moves them.
--
-- The beats, L = the bite (PLAN 3.1: at most 0.30 s out, about 0.17 s at the enemy, 0.40 s home):
--   Windup      L - 0.55 .. - 0.30   the load on the spot (my own pet: AttackFx foresees its next bite, PLAN 3.2)
--   DashIn      L - 0.30 .. L        the way in, then the chomp (p DASH_RUN .. 1)
--   DashBack    L + 0.17 .. + 0.57   the way home (half-way by L + 0.40, PLAN 3.1); a quick pet's takes all the time there is up to
--                                    0.05 s before its next run (0.28 s at least), so its landing at home IS the next load: no wait there
--   DashSettle  a slow pet comes to rest at home;  DashLoad  a quick pet's landing IS the load of its next go;  DashRelax  no bite came
--   DashBite / DashReady             the flurry (bites under Melee.FlurryBelow apart: the pet stays at the enemy)
--
-- `feet` (AttackFx): PetPoses' Down, Front, Hind, Dip and, for a look: Scale (world studs in a pose stud), Tall (the body's height,
-- world studs), Lift (pose studs: how high over its base the pet bites), Side (1 / -1, the other way each bite), Slam (deg: how far it
-- comes down nose first: BITE.Stance), Quick (1: its landing at home is the next load).

local MeleeLooks = {}

local PI, sin, cos, abs, min, max = math.pi, math.sin, math.cos, math.abs, math.min, math.max

local RUN = 5 / 7 -- PetPoses.DASH_RUN
local LOAD = 0.82 -- PetPoses.WINDUP_LOAD

local function clamp(x, a, b)
	return max(a, min(b, x))
end
local function seg(x, a, b)
	return clamp((x - a) / (b - a), 0, 1)
end
local function smooth(x)
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function outBack(x)
	x = clamp(x, 0, 1)
	if x == 0 then
		return 0
	end
	x = x - 1
	return 1 + 2.70158 * x * x * x + 1.70158 * x * x
end
-- a smoothstepped key track { t1, v1, t2, v2, ... }
local function keys(u, k)
	if u <= k[1] then
		return k[2]
	end
	for i = 1, #k - 3, 2 do
		if u < k[i + 2] then
			return k[i + 1] + (k[i + 3] - k[i + 1]) * smooth((u - k[i]) / (k[i + 2] - k[i]))
		end
	end
	return k[#k]
end

local function num(feet, key, default)
	local v = type(feet) == "table" and tonumber(feet[key]) or nil
	return (v and v == v and abs(v) < 1e4) and v or default
end
-- world studs -> pose studs
local function studs(v, feet)
	return v / max(0.05, num(feet, "Scale", 1))
end

-- the wings (back + = folded along the body, - = swung open; raise + = up), the tail and the halo while it is loaded
local function wound(f, a)
	f.back = 25 * a
	f.raise = -10 * a
	f.lift = 30 * a
	f.haloY = 0.05 * a
	f.still = max(f.still, 0.35 * a)
end
-- the wings snap open into the bite and stay open through the chomp
local function snap(f, p, open, from)
	local w = outBack(seg(p, from, RUN)) * (1 - smooth(seg(p, RUN + 0.55 * (1 - RUN), 1)))
	f.back = f.back - open * w
	f.raise = f.raise + 6 * w
	f.still = max(f.still, 0.6 * min(1, w))
end

----------------------------------------------------------------------
-- A, "Bounce in, repaired": what was approved, on the floor, with no stop between the hops
----------------------------------------------------------------------
local B = {}

-- a hop's height in world studs: with its length and with the body (a kitten about 1.0, an evolved pet about 1.5: at the plan's 0.7 and
-- 1.0 they hardly showed from behind)
local function hopH(len, feet)
	return clamp(0.5 + 0.06 * len + 0.08 * num(feet, "Tall", 3), 0.85, 1.7)
end
local function hops(reach, feet)
	local far = reach * num(feet, "Scale", 1)
	local n = far > 5 and 2 or 1
	return n, studs(hopH(far / n, feet), feet)
end

function B.DashIn(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local dip = num(feet, "Dip", 0)
	local u = seg(p, 0, RUN)
	if p < RUN then
		local n, h = hops(reach, feet)
		f.z = -reach * (0.9 * u + 0.1 * smooth(u))
		local q = (u * n) % 1
		f.y = 4 * h * q * (1 - q) * ((n == 2 and u >= 0.5) and 0.85 or 1)
		if n == 2 then -- (it rolls through the landing: front paws, hind paws, off again)
			f.pitch = keys(u, { 0, 15, 0.18, 12, 0.44, -9, 0.52, -10, 0.66, 9, 0.8, 1, 1, -16 - dip })
		else
			f.pitch = keys(u, { 0, 15, 0.5, 4, 1, -16 - dip })
		end
	else
		f.z = -reach
		f.pitch = keys(seg(p, RUN, 1), { 0, -16 - dip, 0.4, -2 - 0.6 * dip, 0.72, -11 - 0.6 * dip, 1, -2 })
	end
	wound(f, 1 - smooth(seg(u, 0, 0.35)))
	f.lift = f.lift - 20 * sin(PI * u)
	snap(f, p, 35, RUN * 0.72)
	f.paw, f.blend = true, studs(0.6, feet)
end

function B.DashBack(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local n, h = hops(reach, feet)
	f.z = -reach * (1 - (0.9 * p + 0.1 * smooth(p)))
	local q = (p * n) % 1
	f.y = (p < 1) and 4 * h * q * (1 - q) * ((n == 2 and p >= 0.5) and 0.6 or 0.75) or 0
	f.pitch = keys(p, { 0, -2, 0.14, 9, 0.42, 10, 0.52, 12, 0.64, 7, 1, 9 })
	local air = clamp(f.y / max(0.01, h), 0, 1)
	f.back = -22 * air
	f.raise = 4 * air
	f.lift = 15 * air
	f.still = 0.4 * air
	f.paw, f.blend = true, studs(0.6, feet)
end

function B.DashSettle(f, p)
	f.pitch = keys(p, { 0, 9, 0.3, -6, 0.62, 3, 1, 0 })
	f.paw = true
end

function B.DashLoad(f, p)
	f.pitch = 9 + 6 * smooth(p)
	wound(f, smooth(p))
	f.paw = true
end

function B.DashRelax(f, p)
	f.pitch = keys(p, { 0, 15, 0.6, -2, 1, 0 })
	wound(f, 1 - smooth(p))
	f.paw = true
end

----------------------------------------------------------------------
-- C, "Pounce": one big leap, a heavy landing, one leap home
----------------------------------------------------------------------
local C = {}

local SKID = 0.6 -- world studs slid backwards as it lands at home

-- the top of the leap over the straight line, world studs: a fifth of the way and a little for the body
local function leapH(reach, feet)
	return clamp(0.2 * reach * num(feet, "Scale", 1) + 0.05 * num(feet, "Tall", 3), 1.2, 3)
end

function C.Windup(f, p, _, _, secs)
	local t = min(1, p / LOAD)
	local r = seg(p, LOAD, 1)
	local a = 1 - r * r
	-- the rear sinks, two wiggles (one where the time is short: `secs` = the pose's length), the load
	local n = math.floor(LOAD * (secs or 0.3) / 0.16 + 0.5)
	f.pitch = keys(t, { 0, 0, 0.35, 15, 0.72, 14, 1, 24 }) * a
	local w = sin(2 * PI * clamp(n, 1, 2) * seg(t, 0.12, 0.88)) * a
	f.yaw = 10 * w
	f.roll = -5 * w
	wound(f, smooth(seg(t, 0, 0.5)) * a)
	f.sway = -26 * w
	f.paw = true
end

function C.DashIn(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local dip, lift, side = num(feet, "Dip", 0), num(feet, "Lift", 0), num(feet, "Side", 1)
	local slam = lift > 0 and -12 or -num(feet, "Slam", 23) - dip -- (up on a tall enemy its mouth leads, not its brow)
	local u = seg(p, 0, RUN)
	if p < RUN then
		f.z = -reach * (0.92 * u + 0.08 * smooth(u))
		-- (the top a little past the middle: it hangs, then it slams)
		f.y = lift * smooth(u) + studs(leapH(reach, feet), feet) * sin(PI * u ^ 1.15)
		f.pitch = keys(u, { 0, 24, 0.16, 26, 0.52, 6, 0.8, 0.45 * slam, 1, slam })
	else
		-- front paws and teeth first, its rump high in the air; the weight then drops onto the hind paws and tears the head up and aside
		local q = seg(p, RUN, 1)
		f.z = -reach
		f.y = lift
		f.pitch = keys(q, { 0, slam, 0.42, 9, 0.74, -9, 1, 2 })
		f.yaw = 13 * sin(2 * PI * q) * (1 - q) * side
		f.roll = 7 * sin(2 * PI * q) * (1 - q) * side
		f.sway = -20 * sin(2 * PI * q) * side
	end
	wound(f, 1 - smooth(seg(u, 0, 0.2)))
	local air = sin(PI * u)
	f.back = f.back + 38 * smooth(seg(u, 0.05, 0.3)) * (1 - smooth(seg(p, RUN * 0.82, RUN)))
	f.lift = f.lift - 28 * air + 34 * smooth(seg(u, 0.75, 1)) * (1 - smooth(seg(p, RUN, RUN + 0.5 * (1 - RUN))))
	f.haloTilt = 10 * air
	f.still = max(f.still, 0.8 * min(1, 2 * air))
	snap(f, p, 48, RUN * 0.84)
	f.paw, f.blend = true, studs(1.5, feet)
end

function C.DashBack(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local lift = num(feet, "Lift", 0)
	local skid = min(studs(SKID, feet), 0.4 * reach)
	f.z = -(skid + (reach - skid) * (1 - p))
	f.y = lift * (1 - smooth(p)) + 0.55 * studs(leapH(reach, feet), feet) * 4 * p * (1 - p)
	f.pitch = keys(p, { 0, 2, 0.16, 18, 0.6, 9, 1, 17 }) -- (it kicks off, and comes down on its hind paws)
	local air = sin(PI * p)
	f.back = -28 * air
	f.raise = 5 * air
	f.lift = 18 * air
	f.still = 0.5 * air
	f.paw, f.blend = true, studs(1.1, feet)
end

function C.DashSettle(f, p, _, _, _, feet)
	f.z = -studs(SKID, feet) * (1 - smooth(seg(p, 0, 0.45)))
	f.pitch = keys(p, { 0, 17, 0.2, 20, 0.5, -7, 0.76, 3, 1, 0 })
	f.lift = 14 * (1 - smooth(p))
	f.paw = true
end

function C.DashLoad(f, p, _, _, secs, feet)
	f.z = -studs(SKID, feet) * (1 - smooth(p))
	f.pitch = keys(p, { 0, 17, 0.5, 20, 1, 24 })
	-- (time for it: one wiggle of the rump)
	local w = sin(2 * PI * p) * seg(secs or 0, 0.08, 0.16)
	f.yaw, f.roll, f.sway = 9 * w, -4 * w, -24 * w
	wound(f, smooth(p))
	f.paw = true
end

function C.DashRelax(f, p)
	f.pitch = keys(p, { 0, 24, 0.6, -3, 1, 0 })
	wound(f, 1 - smooth(p))
	f.paw = true
end

-- the flurry: it stays and swipes, left, right, left, with a small rebound hop
function C.DashBite(f, p, _, _, off, feet)
	off = max(0, off or 0)
	local dip, lift, side = num(feet, "Dip", 0), num(feet, "Lift", 0), num(feet, "Side", 1)
	local slam = lift > 0 and -12 or -num(feet, "Slam", 23) - dip -- (DashIn's: the mouth is where the aim put it)
	local u = seg(p, 0, RUN)
	local rb = max(0, studs(1.1, feet) - off)
	if p < RUN then
		local q = seg(u, 0, 0.45)
		f.z = (u < 0.45) and rb * smooth(q) or rb - (rb + off) * seg(u, 0.45, 1) ^ 1.4
		f.y = lift + studs(0.45, feet) * abs(sin(2 * PI * min(1, u)))
		f.pitch = keys(u, { 0, 0, 0.3, 14, 0.5, 16, 1, slam })
		f.yaw = side * keys(u, { 0, 0, 0.45, -24, 1, 14 })
		f.roll = side * keys(u, { 0, 0, 0.45, 10, 1, -12 })
	else
		local q = seg(p, RUN, 1)
		f.z = -off
		f.y = lift
		f.pitch = keys(q, { 0, slam, 0.5, 4, 1, 0 })
		f.yaw = side * 14 * (1 - smooth(q))
		f.roll = -side * 12 * (1 - smooth(q))
	end
	snap(f, p, 35, RUN * 0.8)
	f.paw = true
end

----------------------------------------------------------------------
-- B, "Swoop": they are winged pets: fly it. Never on the floor, so its base is the hover
----------------------------------------------------------------------
local S = {}

local function rise(feet) -- world studs up over its hover before the dive (half a body: the dive is seen to come down)
	return studs(clamp(0.9 + 0.17 * num(feet, "Tall", 3), 1.3, 2.4), feet)
end
-- deg: how far it banks into its curve: a small pet darts, a big or a slow one leans
local function bank(feet)
	return clamp(27 - 2.4 * num(feet, "Tall", 3), 9, 20) * (num(feet, "Quick", 1) > 0 and 1 or 0.6)
end
local PULL = 0.6 -- world studs drawn back

local function perch(f, a, feet) -- risen, drawn back, wings high
	f.y = rise(feet) * a
	f.z = studs(PULL, feet) * a
	f.pitch = 15 * a
	f.back = -30 * a
	f.raise = 10 * a
	f.lift = -8 * a
end

-- how far it swings out to the side on its way, world studs (seen from behind this is what reads as a curve)
local function swing(reach, feet)
	return studs(clamp(0.11 * reach * num(feet, "Scale", 1), 0.5, 1.4), feet) * num(feet, "Side", 1)
end

function S.Windup(f, p, _, _, _, feet)
	local t = min(1, p / LOAD)
	perch(f, smooth(t) * (1 - smooth(seg(p, LOAD, 1))), feet)
end

function S.DashIn(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local dip, lift = num(feet, "Dip", 0), num(feet, "Lift", 0)
	local u = seg(p, 0, RUN)
	local top, back = rise(feet), studs(PULL, feet)
	local up = lift > top + studs(0.6, feet) -- (a tall enemy: down first, then up at its chest, as a swallow)
	local stoop = -11 - dip
	local side = num(feet, "Side", 1)
	if p < RUN then
		local e = 0.62 * u + 0.38 * u * u
		f.z = back - (back + reach) * e
		-- a bowl: down out of its height, low over the floor, up into the bite
		local mid = up and max(-studs(0.35, feet), top - studs(2.2, feet)) or min(lift, 0) - 0.62 * top
		f.y = max(-studs(0.5, feet), (1 - u) * (1 - u) * top + 2 * u * (1 - u) * mid + u * u * lift)
		f.x = swing(reach, feet) * sin(PI * u)
		f.pitch = keys(u, { 0, 15, 0.26, -26, 0.5, -14, 0.8, 15, 1, stoop })
		f.roll = -side * bank(feet) * keys(u, { 0, 0, 0.28, 1, 0.75, -0.65, 1, 0 })
	else
		local q = seg(p, RUN, 1)
		f.z = -reach
		f.y = lift + studs(0.12, feet) * sin(PI * q)
		f.pitch = keys(q, { 0, stoop, 0.4, stoop + 16, 0.72, stoop + 3, 1, 2 })
	end
	-- wings high -> folded for the dive -> snapped open to brake
	local dive = smooth(seg(u, 0.05, 0.3)) * (1 - smooth(seg(p, RUN * 0.8, RUN)))
	local high = 1 - smooth(seg(u, 0, 0.25))
	f.back = -30 * high + 42 * dive
	f.raise = 10 * high - 9 * dive
	f.lift = -8 * high - 14 * dive
	f.haloTilt = 9 * dive
	f.still = 0.9 * dive
	local open = outBack(seg(p, RUN * 0.8, RUN)) * (1 - 0.5 * smooth(seg(p, RUN, 1)))
	f.back = f.back - 42 * open
	f.raise = f.raise + 9 * open
	f.still = max(f.still, 0.7 * min(1, open))
end

function S.DashBack(f, p, _, _, reach, feet)
	reach = reach or 1.5
	local lift, side = num(feet, "Lift", 0), num(feet, "Side", 1)
	-- (a quick pet pulls up and turns at the top: it comes home into the height it dives from next)
	local quick = num(feet, "Quick", 0)
	f.z = -reach * (1 - (0.8 * p + 0.2 * smooth(p))) + quick * studs(PULL, feet) * smooth(p)
	f.y = lift * (1 - smooth(p)) + quick * rise(feet) * smooth(p) + (quick > 0 and studs(0.7, feet) or rise(feet) + studs(0.35, feet)) * sin(PI * p ^ 0.85)
	f.x = -swing(reach, feet) * sin(PI * p)
	f.pitch = keys(p, { 0, 2, 0.2, 18, 0.6, 9, 1, 2 + 6 * quick })
	f.roll = side * bank(feet) * keys(p, { 0, 0, 0.3, 0.75, 0.78, -0.45, 1, 0 })
	-- one long beat of the wings pushes it off, then it glides
	f.back = -21 - 10 * sin(PI * p)
	f.raise = 10 * cos(2 * PI * min(1, p * 1.6)) * (1 - 0.5 * p)
	f.back = f.back * (1 - smooth(seg(p, 0.75, 1)) * 0.6)
	f.lift = 10 * sin(PI * p)
	f.still = 0.6 * sin(PI * p)
end

function S.DashSettle(f, p, _, _, _, feet)
	local e = (1 - p) * (1 - p)
	f.y = -studs(0.32, feet) * sin(2 * PI * 1.5 * p) * e
	f.pitch = 2 * (1 - smooth(p)) + 5 * sin(2 * PI * 1.5 * p) * e
	f.back = -8 * (1 - smooth(p))
	f.raise = 5 * sin(2 * PI * 1.5 * p) * e
end

function S.DashLoad(f, p, _, _, _, feet)
	local a = smooth(p)
	perch(f, 1, feet)
	f.y = f.y + studs(0.18, feet) * sin(PI * p)
	f.pitch = 8 + 7 * a
	f.back = -8 - 22 * a
end

function S.DashRelax(f, p, _, _, _, feet)
	perch(f, 1 - smooth(p), feet)
end

-- the flurry: hovers at the face and pecks
function S.DashBite(f, p, _, _, off, feet)
	off = max(0, off or 0)
	local dip, lift, side = num(feet, "Dip", 0), num(feet, "Lift", 0), num(feet, "Side", 1)
	local u = seg(p, 0, RUN)
	local rb = max(0, studs(1.3, feet) - off)
	if p < RUN then
		f.z = (u < 0.5) and rb * smooth(u / 0.5) or rb - (rb + off) * seg(u, 0.5, 1) ^ 1.5
		f.y = lift + studs(0.55, feet) * sin(PI * u)
		f.x = side * studs(0.4, feet) * sin(PI * u)
		f.pitch = keys(u, { 0, 0, 0.45, 16, 1, -11 - dip })
		f.roll = -side * 12 * sin(PI * u)
	else
		local q = seg(p, RUN, 1)
		f.z = -off
		f.y = lift
		f.pitch = keys(q, { 0, -11 - dip, 0.5, 2, 1, 0 })
	end
	f.back = -18
	snap(f, p, 20, RUN * 0.8)
end

function S.DashReady(f, t, _, _, _, feet)
	f.y = num(feet, "Lift", 0) + studs(0.12, feet) * sin(2 * PI * t / 0.51)
	f.back = -14
	f.raise = 5 * sin(2 * PI * t / 0.255)
	f.still = 0.2
end

-- a twist's own pose (PetPoses' shapes) where the pet bites: up at the enemy if that is where it is
local function lifted(name)
	return function(f, p, ranged, amp, reach, feet, base)
		base(f, p, ranged, amp, reach, feet)
		f.y = f.y + num(feet, "Lift", 0)
		if name ~= "DashReady" then -- (from the pitch its bite landed with: their own shapes begin at 15 + Dip)
			local slam = num(feet, "Lift", 0) <= 0 and num(feet, "Slam", 0) or 0
			f.pitch = f.pitch - max(0, slam - 15) * (1 - smooth(seg(p, 0, 0.3)))
		end
	end, name
end
for _, look in ipairs({ C, S }) do
	look.DashDouble = lifted("DashDouble")
	look.DashThorns = lifted("DashThorns")
end
C.DashReady = lifted("DashReady")

----------------------------------------------------------------------
-- The looks
----------------------------------------------------------------------
-- how far along its way (0 .. 1) a pose of the dash is at p (AttackFx: the way aside to a target that is not straight ahead)
local function way(name, p)
	if name == "DashIn" then
		return smooth(seg(p, 0, RUN)) * 0.1 + 0.9 * seg(p, 0, RUN)
	elseif name == "DashBack" then
		return 1 - p
	end
	return 0
end

-- Heavy: a pet whose bites are at least this far apart stands at home between them (PLAN 3.2); LoadMin: a quick one's landing at
-- home lies this long before its next run (and its way there takes HOME_MIN at least); Wind: the load my own pet starts before its next
-- Hit is due, Wait: how long it holds it; FirstWind: a first bite's gather, that nothing foresaw
MeleeLooks.HEAVY, MeleeLooks.LOAD_MIN, MeleeLooks.HOME_MIN = 1.15, 0.05, 0.28
MeleeLooks.WIND, MeleeLooks.WAIT, MeleeLooks.FIRST_WIND = 0.25, 0.2, 0.05

-- the bite's effects in every look, in AttackFx K's names (BITE.K): "nothing plays on the enemy before the pet arrives" (PLAN 3.2; the owner:
-- ice on it with the fox still on its way). Claws: the last frame before the bite, across the enemy after it. Spikes and roots: out of the
-- floor ON the bite, never as tall as a small enemy, so it is not buried
MeleeLooks.FX = { CLAW_LEAD = 0.017, BITE_TRAVEL = 0.017, SPIKE_LEAD = 0, SPIKE_STEP = 0.03, SPIKE_TALL = 0.8, SPIKE_STAY = 0.42 }

-- the pieces a bite keeps, best first (AttackFx K.CROWD_RANK's, with the element's short streak before the floor mark)
local RANK = { Burst = 1, Sparks = 2, Flash = 3, Trail = 3.5, GroundGlow = 4, Slash = 5, DoubleArc = 9 }

MeleeLooks.Bounce = {
	Name = "Bounce", Rank = RANK, Poses = B, Way = way, Settle = 0.2,
	-- (where paws come down: { p, puffs x, ring? })
	Dust = { DashIn = { { RUN / 2, 1 } }, DashBack = { { 0.5, 1 } }, DashSettle = { { 0, 1 } }, DashLoad = { { 0, 1 } } },
}
MeleeLooks.Swoop = {
	Name = "Swoop", Rank = RANK, Poses = S, Way = way, Settle = 0.42, Hover = 0.55, In = 0.4, Close = -0.08, High = 0.35, LiftMax = 5,
	Dust = { DashIn = { { 0.03, 1.4, "gust" } } }, NoFloor = true,
}
MeleeLooks.Pounce = {
	Name = "Pounce", Rank = RANK, Poses = C, Way = way, Settle = 0.28, High = 0.25, LiftMax = 3,
	Close = -0.08, -- (world studs nearer to a pet it bites than the aim says: the big bear's teeth stopped 0.55 short of a small frog)
	Slam = { 31, 27, 23 }, -- (the first that leaves its mouth in front of its brow: BITE.Stance)
	Dust = { DashIn = { { RUN, 1.8, "ring" }, { RUN + 0.42 * (1 - RUN), 1 } }, DashSettle = { { 0, 1 }, { 0.2, 0.8 } }, DashLoad = { { 0, 1 }, { 0.6, 0.8 } } },
}

-- the look of a Style name | nil
function MeleeLooks.Of(style)
	local look = type(style) == "string" and MeleeLooks[style] or nil
	return (type(look) == "table" and look.Poses) and look or nil
end

return MeleeLooks
