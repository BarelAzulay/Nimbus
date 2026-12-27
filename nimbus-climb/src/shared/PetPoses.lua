-- PetPoses: how a pet's body moves with its attacks (docs/superpowers/specs/2026-10-23-pet-attack-vfx-design.md
-- "Pet body animation", plan docs/superpowers/plans/2026-10-23-pet-attack-vfx.md Task 5). Poses ride on PetBuilder's
-- existing weld-free rig: a pose is a body offset (the caller applies it to the root) plus a rotation per animated
-- group kind that PetBuilder.Animate multiplies onto its own idle motion (opts.Pose). Pure: no Instances, no
-- services, no yields (CFrame / Vector3 values only); safe on the server and the client. Plain Lua 5.1-compatible
-- syntax only.
--
-- API:
--   PetPoses.Names = { "Windup", "Strike", "Shoot", "Recoil", "Cast", "Hurt", "Ko", "Victory", "IdleBattle", "DashIn", "DashBack",
--                      "DashBite", "DashDouble", "DashThorns", "DashReady", "DashSettle", "DashLoad", "DashRelax" }
--   PetPoses.Loops = { IdleBattle = true, DashReady = true }   p is TIME in seconds (any value)
--   PetPoses.Holds = { Ko = true, DashIn = true, DashBite = true, DashThorns = true }  p = 1 is the pose's end state, held
--                                            (the KO'd pet lies on its side until the poof covers it and the model is
--                                            parked; a pet that bit hangs at its enemy until its DashBack);
--                                            every other one-shot pose is exactly at rest at p = 1 and at p = 0 too, but the
--                                            dive's: each starts where the one before it ends (Windup's load > DashIn >
--                                            DashBack > DashSettle, or > DashLoad > DashIn / DashRelax)
--   PetPoses.DASH_RUN = 5 / 7                DashIn's / DashBite's flight lands the bite at this p (AttackFx times it on the hit)
--   PetPoses.WINDUP_LOAD = 0.82              the melee Windup is fully loaded here (a dash's wind-up ends on it)
--   PetPoses.DOUBLE_DUR = 0.15, DOUBLE_BITE = 0.6, THORN_DUR = 0.34, THORN_BACK = 1.3, READY_BOUNCE = 0.17
--   PetPoses.FEET = { Down, Front, Hind }    a typical pet's paw lines (pose studs) when Sample gets no `feet`. The dive reads more of
--                                            it (AttackFx BITE.Feet): Scale, Heft, Calm, Round, Hover, Wide, Lift, Dip, Side, Turn, Quick;
--                                            the Hurt its Hop (an evolved form's 0.78: it is knocked about less)
--   PetPoses.Way(name, p) -> 0..1            how far along its way DashIn / DashBack is
--   PetPoses.Offset(name, p, ranged, amp, reach, feet) -> Vector3   the pose's own move without its turn
--   PetPoses.HURT_SECS = 0.62                a hit's reaction (Hurt) in seconds after its hit stop (AttackFx's K.HURT);
--                                            a re-hit's Sample reach lists every hit it plays (see Hurt below)
--   PetPoses.Sample(name, p, ranged, amp, reach, feet) -> {
--       Body   = CFrame   offset of the pet's root in its OWN frame (the pet faces -Z = LookVector, up +Y, right
--                        +X; PetBuilder header), studs as written below (battle units: BattleController writes
--                        root = frame * Body; PetBuilder.PoseBody(opts) returns it)
--       Groups = { [kind] = CFrame }   per PetBuilder group kind ("wing", "cloud", "tail", "bob", "orbit"): a turn
--                        (+ lift) in the PET's frame about the group's hinge point, written for the LEFT side (Side =
--                        1: the left wing reaches towards -X). Pet-frame axes keep "swept back 25 deg" the same on
--                        every form (hinges are swept back 0.5 .. 1.35 rad and tilted, differently per form). Animate
--                        mirrors it for Side = -1 and scales the "bob" lift by the model's PB_Scale. Wings: "open" /
--                        "spread" = swung forward towards broadside (a bigger silhouette); they are never raised by
--                        more than ~10 deg (evolved wings already rest near upright: more would fold them over the back)
--       Lids   = 0..1    eyelids closed (Animate shows the EyeLid parts at >= 0.5)
--       Still  = 0..1    how much of the idle wing flap / tail wag / halo bob to hold back (1 = frozen at rest:
--                        wings held open, a limp KO'd tail)
--   }   p is clamped to 0..1 (one-shot poses; nil / NaN = 0); `ranged` = the ranged variant (Strike: a kick back
--       instead of the lunge; Windup / Recoil: rear back). An unknown name = rest. `amp` (number, default 1, clamped
--       1 .. LEAP_AMP_MAX 1.25) scales the melee Strike's leap (length and height grow a little with rarity: AttackFx
--       passes 1 + 0.08 per band above Common); every other pose ignores it. `reach` (studs at scale 1, optional,
--       >= 0, a safety ceiling LEAP_REACH_MAX 240 (the real clamp is AttackFx's, in world studs); nil = the fixed 1.5 x
--       amp hop): the melee Strike's forward distance, so the leap
--       lands on the target (Task 9 player decision: AttackFx measures the gap between the two models' facing edges,
--       minus a contact margin, and divides it by the caster's PB_Scale); the hop gets higher with it.
--
-- The shapes (spec + plan values; the extra motion is the "feel": anticipation, overshoot, settle):
--   Windup     melee (hc-melee-swoop): it rises over its place, draws back, nose up, wings open: a flyer about to dive; loaded at
--              WINDUP_LOAD (a dash's wind-up ends there, DashIn starts from it), then let go. Ranged rears
--              back (crouch 0.25, weight back, chin up), unchanged.
--   Strike     melee (player note (a), fix round 3): a LEAP at the target: a hop arc 0.8 studs high (x amp) that carries
--              the body 1.5 studs (x amp) along the LookVector (with `reach`: exactly `reach` studs, the hop
--              min(LEAP_H_MAX, (0.8 + 0.12 x reach) x amp) high: Task 9), chin up on take-off, nose down coming in, landing at
--              p = 0.26 exactly when the hit lands (AttackFx times the pose so), a small squash on landing, then the
--              recoil: it settles back with a small overshoot behind the start. Wings snap open 35 deg (overshoot ~38).
--              ranged: a kick back 0.35 studs, chin up, wings snap open 35 deg, settle.
--   Shoot      the basic ranged attack's release (player note 1: a shot, never the melee lunge; it follows the ranged
--              Windup's rear-back): the head snaps forward and down 14 deg to loose the shot (a spit / a slap of the
--              air) while the body kicks back 0.45 studs and a little up, wings brace forward 20 deg with a downbeat,
--              tail flicks up; then settles. The body never moves forward of its spot.
--   Recoil     rear back: 0.5 studs back (ranged 0.35), up and nose high, wings flare forward to brace, tail down.
--   Cast       rise 0.6 studs, wings spread 50 deg and held, tail up, eyes shut gathering power, a hover bob, then the
--              release: a forward thrust + nod and a wing downbeat; soft landing.
--   Hurt       (Pitch 2 item 5 "Bounce in" A, the approved mock's bitten pet; it was a squash dip into the floor + a flinch
--              0.3 turned about the middle) one rigid body pivoted on its paw lines (`feet`): knocked back 0.38 in a 0.10
--              jolt off the floor (0.14 s), the head snapped back (~7 deg nose up), a springy rock (~4 deg nose down onto
--              the front paws, back) dying away, home over the mock's 0.30 .. 0.62 s with a low lift (0.025); nothing
--              under the floor, nothing slides; an evolved body (feet Hop 0.78) knocked back x 0.75, jolted and rocked
--              x 0.8 (the mock's); beats in seconds (p 1 = HURT_SECS
--              0.62, AttackFx's K.HURT). `amp` = the hit's power (nil = 1). `reach` = a re-hit's hits: { Secs, { Age,
--              Power }, ... }: each reacts on its own time and the reactions add (the mock's), so a re-hit starts where the
--              pet is, never pulled toward its biter, and stacks on top. Wings clamp down, tail tucks, halo knocked askew,
--              lids shut (0.02 .. 0.29 s).
--   Ko         knocked back 0.6 + a little hop, tumbles 90 deg onto its side (overshoot ~95, settle), drops 0.35,
--              wings fold back limp along the body, tail limp (Still -> 1), halo slides askew, eyes shut. Holds at p = 1.
--   Victory    a quick crouch, hop 1.2 studs with a full 360 deg spin (fastest mid-air), chin up, wings open, tail up,
--              halo spinning, then a squash landing that settles.
--   IdleBattle breathing 0.05 studs (1.8 s), and every 2-4 s a glance: a 10-13 deg look aside with a curious head tilt
--              and a tail flick (the rig has no ear / head groups: the glance turns the whole body).
--   THE DIVE (hc-melee-swoop, owner decision 79: "Swoop" is the one melee look; PLAN_melee1.md 3.4). ONE rule by body size, `feet` Heft
--   0 light .. 1 heavy: a light pet drops out of its height (1.6 studs) in a leaning curve, a heavy one comes in low, flat and straight.
--   DashIn     timed on Melee.In 0.30 s (p 0 .. DASH_RUN 5/7) then the chomp (DASH_RUN .. 1, 0.12 s): from the Windup's load down in a
--              bowl, low over the floor, up into the bite (`feet` Lift: how high), slow off and quicker and quicker (its end 1.9 x its
--              mean speed), wings folded, then snapped open to brake; the last beat whips the head down onto the enemy exactly when the
--              hit lands. The chomp: the teeth go in deeper, then it tears its head up and aside. Held (Holds) at (0, Lift, -reach).
--   DashBack   the way home (Melee.Back 0.40 s, a quick pet's as long as it has): it pushes off, pulls up in an arc and glides.
--   DashSettle a slow pet comes to rest (0.42 s): two soft bobs, a heavy one sinks once.   DashLoad / DashRelax  a quick pet's landing at
--              home is the load of its next dive / let go when no bite comes.
--   DashBite   a flurry's bite (bites closer than Melee.FlurryBelow: no trip home): `reach` = studs behind the face it starts; back 1.3
--              studs, a peck onto the face at DASH_RUN, the chomp; held there.
--   DashDouble a Double strike's second chomp (0.15 s): the second bite lands at DOUBLE_BITE 0.6.
--   DashThorns a bite on a Thorns shield: the prick snaps the head back, eyes shut, it flutters `reach` studs away (nil = 1.3); held.
--   DashReady  (loops: p = time) between a flurry's bites: it hangs at the face, a soft bob, level at every multiple of READY_BOUNCE.
--   A flying body turns about its middle; no corner of what it stands on goes into the floor (flyBody, `feet` Hover). The Hurt is pivoted
--   about the paw lines on the floor (f.paw, pawBody): nothing goes under the floor, nothing slides.

local PetPoses = {}

PetPoses.Names = { "Windup", "Strike", "Shoot", "Recoil", "Cast", "Hurt", "Ko", "Victory", "IdleBattle", "DashIn", "DashBack",
	"DashBite", "DashDouble", "DashThorns", "DashReady", "DashSettle", "DashLoad", "DashRelax" }
PetPoses.Loops = { IdleBattle = true, DashReady = true }
PetPoses.Holds = { Ko = true, DashIn = true, DashBite = true, DashThorns = true }

local PI = math.pi
local TAU = 2 * math.pi
local sin, cos, rad, floor = math.sin, math.cos, math.rad, math.floor

-- Strike / Recoil / Hurt / Victory values (studs, degrees)
local LUNGE = 1.5
local LEAP_H = 0.8 -- the melee Strike's hop height at amp 1 (studs)
local LEAP_LAND = 0.26 -- the leap lands (and the hit lands) at this p
PetPoses.LEAP_AMP_MAX = 1.25
-- studs (scale 1): a safety ceiling only (Task 9 review M5: the leap is clamped ONCE, by AttackFx.LeapReach, at LEAP_MAX
-- 12 WORLD studs, then divided by the caster's PB_Scale; a pose clamp of 12 bit first below scale 1 and landed short).
-- 240 = 12 / PetBuilder's smallest scale 0.05, so a reach AttackFx sends never meets it
PetPoses.LEAP_REACH_MAX = 240
local LEAP_H_PER = 0.12 -- extra hop height per stud of reach (a longer jump goes higher)
local LEAP_H_MAX = 2.4 -- studs: the highest hop
local RANGED_KICK = 0.35
local SHOOT_KICK = 0.45
local CROUCH = 0.25
local WINDUP_BACK = 25
local SNAP_OPEN = 35
local CAST_RISE = 0.6
local CAST_SPREAD = 50
-- (Pitch 2 item 5 "Bounce in" A) the bitten pet of the approved mock (Hurt, motion_pitch.enemy_new): one hit's reaction
-- in seconds of its own time (after the hit stop): AttackFx's K.HURT. (look review r2, major 2) home at 0.62 like the
-- mock (the hit + 0.67), not 0.50: at the fast tempo the bear stays knocked back and the bites stack
local HURT_SECS = 0.62
PetPoses.HURT_SECS = HURT_SECS
local KNOCK = 0.38 -- studs: knocked back
local JOLT = 0.10 -- studs: the small jolt off the floor the knock-back flies in
-- s: knocked back in that jolt (in the air: nothing slides). (look review r3 minor: "stacked knock-back runs 5-10 % over
-- the mock") the mock's out3(v / 0.14), was 0.12: the knock-back arrived early and the stacked hits ran over
local HURT_OUT = 0.14
-- (look review r3 minor) the mock's evolved Sunbeam Bear (motion_pitch.enemy_new, heavy) is knocked back x 0.75 and
-- jolted / rocked x 0.8: a body's Hop weight (EVO_HOP 0.78) maps onto those two, 1 stays 1
local HURT_HEAVY_Z, HURT_HEAVY_Y = 0.25 / 0.22, 0.20 / 0.22
local HURT_ROCK = 13 -- deg: the springy rock's first swing (the head snapped back)
local HURT_HOME0 = 0.30 -- s: the way home starts (the mock's), home at HURT_SECS
-- studs: (look review r2, minor 1: the 0.06 hop at 0.28 .. 0.50 read as a second bounce) the way home is one low, slow
-- lift over the mock's whole way home (nothing slides)
local HURT_HOME = 0.025
local HURT_WINGS = 0.5 -- s: the wings / tail / halo / lids keep their beats at the old length
local KO_ROLL = 90
local HOP = 1.2
local BREATH = 0.05
local GLANCE_CELL = 3 -- one glance per cell, starting 0..1 s into it: 2-4 s between two glances
local GLANCE_TIME = 1.1
-- (battle-feel T2; hc-melee-swoop) the dive: Melee.In 0.30 s of flight, then the 0.12 s chomp
PetPoses.DASH_RUN = 5 / 7 -- DashIn's / DashBite's flight ends (the bite lands) at this p
PetPoses.WINDUP_LOAD = 0.82 -- the melee Windup's fullest load (a dash's wind-up ends here; DashIn starts from it)
PetPoses.DOUBLE_DUR = 0.15 -- s: DashDouble (the Double strike's second chomp) ...
PetPoses.DOUBLE_BITE = 0.6 -- ... its bite lands at this p (0.09 s in)
PetPoses.THORN_DUR = 0.34 -- s: DashThorns (the prick 0.12, the hop away 0.16, the landing 0.06)
PetPoses.THORN_BACK = 1.3 -- studs: the hop away from a Thorns shield
PetPoses.READY_BOUNCE = 0.17 -- s: half a bob of DashReady (level at every multiple)
-- a typical pet's paw lines (pose studs from the root: AttackFx.FeetOf measures each model; this when none is given)
PetPoses.FEET = { Down = 1.3, Front = 0.5, Hind = 0.5 } -- (the Maple Fox, measured)
local BLEND_H = 0.25 -- studs: a jolt's pivot moves from the paw line to the middle over its first BLEND_H of height
-- (review minor: "evolved pets hop x0.78 heavier", the mock's heavy lanes) the body's weight from Sample's `feet`: its
-- Hop (AttackFx.FeetOf: EVO_HOP 0.78 for an evolved form), 1 when none is given (finite, 0.25 .. 1.5)
local function heavyOf(feet)
	local v = type(feet) == "table" and tonumber(feet.Hop) or nil
	if v == nil or v ~= v or v < 0.25 or v > 1.5 then
		return 1
	end
	return v
end

----------------------------------------------------------------------
-- Easing
----------------------------------------------------------------------
local function clamp01(x)
	if x ~= x or x < 0 then
		return 0
	elseif x > 1 then
		return 1
	end
	return x
end

-- 0..1 progress of p through [a, b]
local function seg(p, a, b)
	return clamp01((p - a) / (b - a))
end

local function smooth(x)
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

local function outCubic(x)
	x = 1 - clamp01(x)
	return 1 - x * x * x
end

-- ease out with an overshoot of the target (s = 1.70158: peaks at 1.1)
local function outBack(x, s)
	x = clamp01(x)
	if x == 0 then
		return 0 -- exactly (the formula leaves a rounding crumb)
	end
	x = x - 1
	return 1 + (s + 1) * x * x * x + s * x * x
end

-- 1 -> 0, ease in-out, dipping softly past 0 (by about os / 4) before coming to rest; still at both ends
local function settle(u, os)
	u = clamp01(u)
	local b = sin(PI * seg(u, 0.45, 1))
	return 1 - smooth(u) - os * b * b
end

-- 0 -> 1 -> 0 over [a, d]: up through [a, b], held, down through [c, d] (smooth)
local function plateau(p, a, b, c, d)
	return smooth(seg(p, a, b)) * (1 - smooth(seg(p, c, d)))
end

-- deterministic 0..1 per integer
local function hash(k)
	local x = sin(k * 12.9898 + 78.233) * 43758.5453
	return x - floor(x)
end

-- (Pitch 2 item 5) a smoothstepped key track { t1, v1, t2, v2, ... } at u (held before the first key and after the last)
local function keys(u, k)
	if u <= k[1] then
		return k[2]
	end
	for i = 1, #k - 3, 2 do
		local t0, v0, t1, v1 = k[i], k[i + 1], k[i + 2], k[i + 3]
		if u < t1 then
			return v0 + (v1 - v0) * smooth((u - t0) / (t1 - t0))
		end
	end
	return k[#k]
end

-- a number of `feet`
local function num(feet, key, default)
	local v = type(feet) == "table" and tonumber(feet[key]) or nil
	return (v and v == v and math.abs(v) < 1e4) and v or default
end
-- world studs -> pose studs
local function studs(v, feet)
	return v / math.max(0.05, num(feet, "Scale", 1))
end

----------------------------------------------------------------------
-- The poses: each fills a frame of plain numbers (studs, degrees)
----------------------------------------------------------------------
--   x, y, z          body offset (z + = back: the pet faces -Z)
--   pitch, yaw, roll body rotation (pitch + = nose up)
--   raise, back      wings, about the hinge in the pet's frame (left wing: raise + = tip up, back + = tip swept
--                    back, back - = swung forward / open)
--   lift, sway       tail (lift + = up)
--   haloY, haloTilt, haloSpin   the floating halo ("bob"); orbitSpin = the aura ("orbit")
--   lids, still
local POSES = {}

-- (hc-melee-swoop, owner decision 79) SWOOP, the shapes of the melee attack: they are winged pets, so they fly it. Never on the floor: the
-- base is the hover (`feet` Hover, pose studs over the floor). ONE rule by body size, `feet` Heft (AttackFx: 0 = a small light pet, 1 = a big
-- heavy one): a light one drops out of its height in a leaning curve, a heavy one comes in low, flat and straight. `feet` Calm (0 .. 1: it
-- would fill the picture, BattleController Atk.Room) takes the height and the sway out of either
local function clampTo(x, a, b)
	return math.max(a, math.min(b, x))
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function heftOf(feet)
	return clampTo(num(feet, "Heft", 0), 0, 1)
end
local function calmOf(feet)
	return clampTo(num(feet, "Calm", 0), 0, 1)
end
local function rise(feet) -- up over its hover before the dive
	return studs(lerp(1.6, 0.6, heftOf(feet)) * (1 - 0.65 * calmOf(feet)), feet)
end
local function bank(feet) -- deg: how far it leans into its curve (a slow pet comes home leaning less)
	return lerp(19, 5, heftOf(feet)) * (1 - 0.5 * calmOf(feet))
end
local function nods(feet) -- how much of the dive's pitching a body does: a long one's nose and rump would go into the floor
	return lerp(1, 0.5, heftOf(feet)) * (1 - 0.5 * calmOf(feet))
end
local function pull(feet) -- drawn back
	return studs(0.6 * (1 - 0.8 * calmOf(feet)), feet)
end
-- how far it swings out to the side on its way (seen from behind this is what reads as a curve); `feet` Round: that much more, round its trainer
local function swing(reach, feet)
	return studs(clampTo(0.11 * reach * num(feet, "Scale", 1), 0.5, 1.4) * lerp(1, 0.3, heftOf(feet)) * (1 - 0.75 * calmOf(feet)) + num(feet, "Round", 0), feet)
end

local function perch(f, a, feet) -- risen, drawn back, wings high
	f.y = rise(feet) * a
	f.z = pull(feet) * a
	f.pitch = 15 * nods(feet) * a
	f.back = -30 * a
	f.raise = 10 * a
	f.lift = -8 * a
	f.fly = true
end

POSES.Windup = function(f, p, ranged, _, _, feet)
	local load = PetPoses.WINDUP_LOAD
	local r = seg(p, load, 1) -- spring up (accelerating: the push-off)
	if not ranged then
		perch(f, smooth(p / load) * (1 - smooth(r)), feet)
		return
	end
	local a = smooth(seg(p, 0, 0.5)) * (1 - r * r) -- gather into the crouch
	f.y = -CROUCH * a
	f.z = 0.2 * a
	f.pitch = 8 * a
	f.back = WINDUP_BACK * a
	f.raise = -10 * a
	f.lift = 30 * a
	f.sway = 12 * sin(TAU * 2 * p) * a
	f.haloY = 0.05 * a -- the halo lags as the body drops
	f.still = 0.35 * a
end

POSES.Strike = function(f, p, ranged, amp, reachIn)
	-- the wings snap open early, hold, and fold back with the settle
	local wings = outBack(seg(p, 0, 0.14), 1.70158) * settle(seg(p, 0.4, 1), 0.15)
	f.back = -SNAP_OPEN * wings -- swung forward, broadside: the silhouette opens
	f.raise = 6 * wings
	f.still = 0.6 * math.min(1, wings)
	if ranged then
		local e = outCubic(seg(p, 0, 0.1)) * settle(seg(p, 0.22, 1), 0.12)
		f.z = RANGED_KICK * e
		f.y = 0.04 * e
		f.pitch = 10 * e
		f.lift = 10 * e
		f.haloTilt = -8 * e
	else
		-- the leap (player note (a)): take-off at p = 0, the hop arc, landing on the target at LEAP_LAND (the hit)
		amp = amp or 1
		local air = seg(p, 0, LEAP_LAND)
		local reach, hop = LUNGE * amp, LEAP_H * amp
		if reachIn then -- (Task 9: the measured gap: the leap lands on the target's near edge)
			reach = reachIn
			hop = math.min(LEAP_H_MAX, (LEAP_H + LEAP_H_PER * reach) * amp)
		end
		-- the recoil's overshoot behind the start stays small on a long leap (<= 0.27 studs)
		local lunge = reach * smooth(air) * settle(seg(p, 0.38, 1), 0.18 * math.min(1, LUNGE / math.max(reach, 1e-3)))
		local k = reach > 1e-3 and math.min(1, lunge / LUNGE) or 0
		f.z = -lunge
		f.y = hop * sin(PI * air) -- the hop: up, over, down onto the target
			- 0.08 * sin(PI * seg(p, LEAP_LAND, 0.36)) -- a little squash on landing
		-- chin up on take-off, then nose down onto the hit (eased back with the recoil)
		f.pitch = 12 * sin(PI * seg(air, 0, 0.5)) - 16 * smooth(seg(air, 0.4, 1)) * settle(seg(p, 0.38, 1), 0)
		f.lift = -20 * k -- the tail streams flat behind
		f.haloY = -0.06 * k
		f.haloTilt = 10 * k
	end
end

POSES.Shoot = function(f, p)
	local kick = outCubic(seg(p, 0, 0.12)) * settle(seg(p, 0.3, 1), 0) -- the body kicks back, then settles (no overshoot: never forward)
	local snap = sin(PI * seg(p, 0, 0.18)) -- the head snaps forward and back (0 -> 1 -> 0)
	f.z = SHOOT_KICK * kick -- (+ = back: never forward of its spot)
	f.y = 0.08 * kick
	f.pitch = -14 * snap + 8 * kick * seg(p, 0.1, 0.24) -- nose down to loose the shot, then the chin comes up
	f.back = -20 * kick -- wings brace forward
	f.raise = -10 * snap + 4 * kick -- a downbeat with the shot
	f.lift = 22 * kick
	f.sway = 8 * sin(TAU * 1.5 * p) * kick
	f.haloTilt = -8 * kick
	f.still = 0.45 * kick
end

POSES.Recoil = function(f, p, ranged)
	local e = outCubic(seg(p, 0, 0.2)) * settle(seg(p, 0.35, 1), 0.12)
	f.z = (ranged and RANGED_KICK or 0.5) * e
	f.y = 0.12 * e
	f.pitch = 16 * e
	f.back = -15 * e -- wings flare forward to brace
	f.raise = 6 * e
	f.lift = -20 * e
	f.haloTilt = -10 * e
	f.still = 0.3 * e
end

POSES.Cast = function(f, p)
	local r = smooth(seg(p, 0, 0.42)) -- rise
	local up = outCubic(seg(p, 0.66, 0.74)) -- the release
	local rb = up * (1 - smooth(seg(p, 0.74, 0.95)))
	local hover = 0.03 * sin(TAU * seg(p, 0.42, 0.66) * 2) * plateau(p, 0.42, 0.48, 0.6, 0.66)
	local down = seg(p, 0.78, 1)
	local held = 1 - smooth(down)
	f.y = CAST_RISE * r * settle(down, 0.15) + hover
	f.z = -0.2 * rb -- a forward thrust with the release
	f.pitch = 10 * r * (1 - up) - 10 * rb -- looking up while gathering, a nod at the target on release
	f.back = -CAST_SPREAD * r * held -- spread wide (broadside)
	f.raise = r * held * (8 - 22 * rb) -- a downbeat on release
	f.lift = 25 * r * held
	f.haloY = 0.25 * r * held
	f.haloSpin = TAU * smooth(p)
	f.orbitSpin = TAU * smooth(p)
	f.lids = (p >= 0.32 and p < 0.62) and 1 or 0 -- eyes shut, gathering power
	f.still = 0.6 * r * held
end

-- (Pitch 2 item 5) one hit's reaction at t seconds of its own time (t <= 0: still to land; >= HURT_SECS: home) ->
-- knock-back 0..1 of KNOCK, lift (studs), pitch (deg), the wings' envelope 0..1, lids 0..1. The mock's
-- motion_pitch.enemy_new: knocked back in a jolt over HURT_OUT, the head snapped back, a springy rock dying away (faded
-- out by HURT_SECS), home over HURT_HOME0 .. HURT_SECS with a low lift (HURT_HOME: nothing slides)
local function hurtHit(t)
	if not (t > 0 and t < HURT_SECS) then
		return 0, 0, 0, 0, 0
	end
	local out = seg(t, 0, HURT_OUT)
	local home = seg(t, HURT_HOME0, HURT_SECS)
	local knock = outCubic(out) * (1 - smooth(home))
	local lift = JOLT * sin(PI * out) + HURT_HOME * sin(PI * home)
	local pitch = HURT_ROCK * outCubic(seg(t, 0, 0.06)) * math.exp(-t / 0.13) * cos(TAU * t / 0.3) * (1 - smooth(seg(t, 0.36, HURT_SECS)))
	local q = t / HURT_WINGS
	local env = outCubic(seg(q, 0, 0.12)) * settle(seg(q, 0.22, 1), 0.14)
	local lids = clamp01(q / 0.04) * (1 - seg(q, 0.58, 0.64))
	return knock, lift, pitch, env, lids
end

-- a hit's power (nil = 1; 0 .. 2)
local function hurtPower(v)
	v = tonumber(v)
	if v == nil or v ~= v then
		return 1
	end
	return math.max(0, math.min(2, v))
end

-- (Pitch 2 item 5 "Bounce in" A: the bitten pet of the approved mock; the old Hurt turned about the body's middle, dipped
-- 0.1 into the floor and rolled a side paw under it) one rigid body like the melee motion, pivoted on its paw lines:
-- knocked back KNOCK in the air (a JOLT off the floor over HURT_OUT: nothing slides), the head snapped back (nose up), a
-- springy rock (nose down onto the front paws, up again) dying away, home over the mock's way home with a low lift
-- (HURT_HOME: nothing slides); an evolved body (feet Hop 0.78) is knocked back x 0.75, jolted and rocked x 0.8 (the
-- mock's heavy lanes: HURT_HEAVY_Z / _Y). Its beats run in seconds: p 1 =
-- HURT_SECS (AttackFx's K.HURT). `amp` = the hit's power (nil = 1; a Double strike's re-hit 0.5). `hits` (Sample's reach;
-- look review r2, major 2: the mock ADDS each hit's reaction) = a re-hit's list of every hit it plays, its own included:
-- { Secs = its length in seconds (p 1), { Age = the hit's own reaction time at p 0 (an earlier hit > 0; its own, landing
-- after its hit stop, < 0), Power }, ... }; amp is then unused. Each hit reacts on its own time and the reactions add,
-- so a re-hit starts exactly where the pet is (never pulled toward its biter) and stacks on top
POSES.Hurt = function(f, p, _, amp, hits, feet)
	local w = heavyOf(feet)
	local list = type(hits) == "table" and hits or nil
	local secs = list and tonumber(list.Secs) or HURT_SECS
	if not (secs and secs == secs and secs > 0 and secs < 10) then
		secs = HURT_SECS
	end
	local t = p * secs
	local z, y, pitch, env, lids = 0, 0, 0, 0, 0
	local function add(at, power)
		if power <= 0 then
			return
		end
		local k, l, r, e, s = hurtHit(at)
		z, y, pitch = z + power * k, y + power * l, pitch + power * r
		env, lids = math.max(env, e), math.max(lids, s)
	end
	if list then
		for _, h in ipairs(list) do
			if type(h) == "table" then
				local age = tonumber(h.Age) or 0
				add(t + ((age == age) and age or 0), hurtPower(h.Power))
			end
		end
	else
		add(t, hurtPower(amp))
	end
	local wz, wy = 1 - (1 - w) * HURT_HEAVY_Z, 1 - (1 - w) * HURT_HEAVY_Y
	f.z = KNOCK * wz * z
	f.y = wy * y
	f.pitch = wy * pitch
	f.paw = true
	f.raise = -22 * env -- wings clamp down
	f.back = 10 * env
	f.lift = -30 * env -- tail tucks
	f.haloY = 0.08 * env
	f.haloTilt = 18 * env -- knocked askew
	f.lids = lids
	f.still = 0.7 * env
end

POSES.Ko = function(f, p)
	f.z = 0.6 * outCubic(seg(p, 0, 0.45)) -- knocked back
	f.y = 0.3 * sin(PI * seg(p, 0, 0.32)) -- a little hop
		- 0.35 * smooth(seg(p, 0.2, 0.55)) -- down onto its side
		+ 0.05 * sin(PI * seg(p, 0.5, 0.64)) -- a small bounce
	f.roll = KO_ROLL * outBack(seg(p, 0.06, 0.5), 1.2) -- tumbles over (~95), settles at 90
	f.pitch = 10 * sin(PI * seg(p, 0, 0.4))
	local limp = smooth(seg(p, 0.25, 0.7))
	f.raise = -20 * limp
	f.back = 45 * limp -- folded back along the body (lying on its side, they stay out of the floor)
	f.lift = -25 * limp
	f.haloTilt = 35 * smooth(seg(p, 0.2, 0.7))
	f.haloY = -0.12 * smooth(seg(p, 0.2, 0.7))
	f.lids = seg(p, 0.2, 0.24)
	f.still = smooth(seg(p, 0.15, 0.6))
end

POSES.Victory = function(f, p)
	local crouch = smooth(seg(p, 0, 0.14)) * (1 - smooth(seg(p, 0.14, 0.2)))
	local u = seg(p, 0.16, 0.74) -- in the air
	local air = sin(PI * u)
	local land = outCubic(seg(p, 0.74, 0.8)) * settle(seg(p, 0.8, 1), 0.1)
	f.y = -0.15 * crouch + HOP * 4 * u * (1 - u) - 0.12 * land
	f.yaw = 360 * smooth(u)
	f.pitch = 12 * air
	f.back = -30 * air -- opened wide in the air
	f.raise = 10 * air - 10 * land
	f.lift = 30 * air
	f.haloY = 0.12 * air
	f.haloSpin = TAU * smooth(seg(p, 0.2, 0.85))
	f.orbitSpin = TAU * smooth(u)
end

POSES.IdleBattle = function(f, t)
	local breath = sin(TAU * t / 1.8)
	f.y = BREATH * breath
	f.pitch = 1.2 * sin(TAU * t / 1.8 - 0.7)
	f.raise = 3 * breath
	-- the glance of this cell (cells never overlap: it starts 0..1 s in and lasts GLANCE_TIME)
	local cell = floor(t / GLANCE_CELL)
	local start = cell * GLANCE_CELL + hash(cell)
	local u = (t - start) / GLANCE_TIME
	if u > 0 and u < 1 then
		local env = outCubic(seg(u, 0, 0.25)) * (1 - smooth(seg(u, 0.6, 1)))
		local dir = (hash(cell + 7919) < 0.5) and -1 or 1
		f.yaw = dir * (10 + 3 * hash(cell + 104729)) * env
		f.roll = -dir * 3 * env -- a curious head tilt
		f.sway = dir * 15 * env -- and a tail flick
	end
end

local R = PetPoses.DASH_RUN

-- the wings snap open into the bite and stay open through the chomp
local function snap(f, p, open, from)
	local w = outBack(seg(p, from, R), 1.70158) * (1 - smooth(seg(p, R + 0.55 * (1 - R), 1)))
	f.back = f.back - open * w
	f.raise = f.raise + 6 * w
	f.still = math.max(f.still, 0.6 * math.min(1, w))
end

-- the way in by its time: slow off, the end a snap (1.9 x its mean speed into the bite); PetPoses.Way
local function wayIn(u)
	return 0.56 * u + 0.44 * u * u * u
end

POSES.DashIn = function(f, p, _, _, reach, feet)
	reach = reach or LUNGE
	local lift, side, n = num(feet, "Lift", 0), num(feet, "Side", 1), nods(feet)
	local stoop = -11 - num(feet, "Dip", 0)
	local u = seg(p, 0, R)
	f.fly = true
	if p < R then
		local top, back = rise(feet), pull(feet)
		local up = lift > top + studs(0.6, feet) -- (a tall enemy: down first, then up at its chest, as a swallow)
		f.z = back - (back + reach) * wayIn(u)
		-- a bowl: down out of its height, low over the floor, up into the bite
		local mid = up and math.max(-studs(0.35, feet), top - studs(2.2, feet)) or math.min(lift, 0) - studs(0.97, feet)
		f.y = (1 - u) * (1 - u) * top + 2 * u * (1 - u) * mid + u * u * lift
		f.x = side * swing(reach, feet) * sin(PI * u)
		-- (nose down into the dive, up to brake; the last beat whips the head down onto the enemy)
		f.pitch = keys(u, { 0, 15 * n, 0.26, -26 * n, 0.5, -14 * n, 0.8, 15 * n, 1, stoop })
		f.roll = -side * bank(feet) * keys(u, { 0, 0, 0.28, 1, 0.75, -0.65, 1, 0 })
	else
		-- it hangs on: the teeth go in deeper, then it tears its head up and aside
		local q = seg(p, R, 1)
		f.z = -reach
		f.y = lift
		f.pitch = keys(q, { 0, stoop, 0.3, stoop - 7, 0.68, 9, 1, 1.5 })
		f.yaw = -side * 10 * sin(PI * seg(q, 0.25, 1))
		f.roll = side * 7 * sin(PI * seg(q, 0.25, 1))
		f.sway = 22 * side * sin(TAU * q)
	end
	-- wings high -> folded for the dive -> snapped open to brake
	local dive = smooth(seg(u, 0.05, 0.3)) * (1 - smooth(seg(p, R * 0.8, R)))
	local high = 1 - smooth(seg(u, 0, 0.25))
	f.back = -30 * high + 42 * dive
	f.raise = 10 * high - 9 * dive
	f.lift = -8 * high - 14 * dive
	f.haloTilt = 9 * dive
	f.still = 0.9 * dive
	local open = outBack(seg(p, R * 0.8, R), 1.70158) * (1 - 0.5 * smooth(seg(p, R, 1)))
	f.back = f.back - 42 * open
	f.raise = f.raise + 9 * open
	f.still = math.max(f.still, 0.7 * math.min(1, open))
end

-- the way home: it pushes off, pulls up in an arc and glides (`feet` Turn: the side it swings to, the other one if not said)
POSES.DashBack = function(f, p, _, _, reach, feet)
	reach = reach or LUNGE
	local lift, side = num(feet, "Lift", 0), num(feet, "Side", 1)
	local turn = num(feet, "Turn", -side)
	-- (a quick pet pulls up and turns at the top: it comes home into the height it dives from next)
	local quick = num(feet, "Quick", 0)
	local h = heftOf(feet)
	local arc = studs((quick > 0 and lerp(0.7, 0.5, h) or lerp(1.95, 0.6, h)) * (1 - 0.6 * calmOf(feet)), feet)
	f.z = -reach * (1 - (0.8 * p + 0.2 * smooth(p))) + quick * pull(feet) * smooth(p)
	f.y = lift * (1 - smooth(p)) + quick * rise(feet) * smooth(p) + arc * sin(PI * p ^ 0.85)
	f.x = turn * swing(reach, feet) * sin(PI * p)
	f.pitch = keys(p, { 0, 1.5, 0.2, 18 * nods(feet), 0.6, 9 * nods(feet), 1, 2 + (15 * nods(feet) - 9) * quick })
	f.roll = -turn * bank(feet) * (0.6 + 0.4 * quick) * keys(p, { 0, 0, 0.3, 0.75, 0.78, -0.45, 1, 0 })
	-- one long beat of the wings pushes it off, then it glides
	f.back = (-21 - 10 * sin(PI * p)) * (1 - smooth(seg(p, 0.75, 1)) * 0.6)
	f.raise = 10 * cos(2 * PI * math.min(1, p * 1.6)) * (1 - 0.5 * p)
	f.lift = 10 * sin(PI * p)
	f.still = 0.6 * sin(PI * p)
	f.fly = true
end

-- a slow pet at home: soft bobs into its hover (a heavy one sinks once, deeper)
POSES.DashSettle = function(f, p, _, _, _, feet)
	local h = heftOf(feet)
	local e = (1 - p) * (1 - p)
	local w = sin(TAU * lerp(1.5, 1, h) * p) * e
	f.y = -studs(lerp(0.32, 0.42, h), feet) * w
	f.pitch = 2 * (1 - smooth(p)) + 5 * nods(feet) * w
	f.back = -8 * (1 - smooth(p))
	f.raise = 5 * w
	f.fly = true
end

-- a quick pet's landing at home is the load of its next go
POSES.DashLoad = function(f, p, _, _, _, feet)
	local a = smooth(p)
	perch(f, 1, feet)
	f.y = f.y + studs(0.18, feet) * sin(PI * p)
	f.pitch = 15 * nods(feet) - 7 * (1 - a)
	f.back = -8 - 22 * a
end

-- ... and let go when no bite comes
POSES.DashRelax = function(f, p, _, _, _, feet)
	perch(f, 1 - smooth(p), feet)
end

-- the flurry: hovers at the face and pecks
POSES.DashBite = function(f, p, _, _, off, feet)
	off = math.max(0, off or 0)
	local dip, lift, side = num(feet, "Dip", 0), num(feet, "Lift", 0), num(feet, "Side", 1)
	local n = nods(feet)
	local u = seg(p, 0, R)
	local rb = math.max(0, studs(1.3, feet) - off)
	if p < R then
		f.z = (u < 0.5) and rb * smooth(u / 0.5) or rb - (rb + off) * seg(u, 0.5, 1) ^ 1.7
		f.y = lift + studs(0.55 * n, feet) * sin(PI * u)
		f.x = side * studs(0.4 * n, feet) * sin(PI * u)
		f.pitch = keys(u, { 0, 0, 0.45, 16 * n, 1, -11 - dip })
		f.roll = -side * 12 * n * sin(PI * u)
	else
		local q = seg(p, R, 1)
		f.z = -off
		f.y = lift
		f.pitch = keys(q, { 0, -11 - dip, 0.3, -17 - dip, 0.65, 4, 1, 0 })
	end
	f.back = -18
	snap(f, p, 20, R * 0.8)
	f.fly = true
end

-- a Double strike's second chomp where it hangs: up, the second bite down at DOUBLE_BITE, level
POSES.DashDouble = function(f, p, _, _, _, feet)
	local stoop = -11 - num(feet, "Dip", 0)
	f.fly = true
	f.y = num(feet, "Lift", 0)
	f.pitch = keys(p, { 0, stoop, 0.33, stoop + 14, PetPoses.DOUBLE_BITE, stoop - 3, 1, 0 })
	local w = (p < 1) and sin(PI * p) or 0 -- (exactly 0 at rest: sin(pi) leaves a crumb)
	f.back = -SNAP_OPEN * 0.5 * w
	f.raise = 4 * w
	f.still = 0.5 * w
end

-- a bite on a Thorns shield: the prick snaps the head back (eyes shut), it flutters away `back` studs (nil = THORN_BACK); held there
POSES.DashThorns = function(f, p, _, _, backIn, feet)
	local back = math.max(0, backIn or PetPoses.THORN_BACK)
	local t = p * PetPoses.THORN_DUR
	f.y = num(feet, "Lift", 0) + studs(0.35, feet) * sin(PI * seg(t, 0.06, PetPoses.THORN_DUR))
	f.z = back * smooth(seg(t, 0.06, 0.28))
	f.fly = true
	f.pitch = keys(t, { 0, -11 - num(feet, "Dip", 0), 0.05, 16, 0.2, 9, PetPoses.THORN_DUR, 0 })
	local env = (t < 0.24) and sin(PI * t / 0.24) or 0
	f.raise = -15 * env -- wings clamp down, the tail tucks (the sting)
	f.lift = -30 * env
	f.haloTilt = 12 * env
	f.lids = (t >= 0.02 and t < 0.14) and 1 or 0
	f.still = 0.6 * env
end

-- between a flurry's bites (t = seconds): it hangs at the face, a soft bob, level at every multiple of READY_BOUNCE
POSES.DashReady = function(f, t, _, _, _, feet)
	local b = PetPoses.READY_BOUNCE
	f.y = num(feet, "Lift", 0) + studs(0.12, feet) * sin(PI * t / b)
	f.back = -14
	f.raise = 5 * sin(TAU * t / (1.5 * b))
	f.still = 0.2
	f.fly = true
end

-- how far along its way (0 .. 1) a pose of the dash is at p (AttackFx: the way aside to a target that is not straight ahead)
function PetPoses.Way(name, p)
	if name == "DashIn" then
		local u = seg(p, 0, R)
		return wayIn(u)
	elseif name == "DashBack" then
		return 1 - (0.8 * p + 0.2 * smooth(p))
	end
	return 0
end

----------------------------------------------------------------------
-- Sample
----------------------------------------------------------------------
local function newFrame()
	return {
		x = 0, y = 0, z = 0, pitch = 0, yaw = 0, roll = 0,
		raise = 0, back = 0, lift = 0, sway = 0,
		haloY = 0, haloTilt = 0, haloSpin = 0, orbitSpin = 0,
		lids = 0, still = 0,
		fly = nil, -- (hc-melee-swoop) true = over the floor by `feet` Hover: no part of what it stands on goes into it (flyBody)
		paw = nil, -- (Pitch 2 item 5) nil = the old turn about the root; true = about the paw line on the floor (pawBody)
	}
end

-- (Pitch 2 item 5) a paw-line value from `feet` (finite, 0 .. 50 studs) or the typical pet's
local function footOf(feet, key)
	local v = type(feet) == "table" and tonumber(feet[key]) or nil
	if v == nil or v ~= v or v < 0 or v > 50 then
		return PetPoses.FEET[key]
	end
	return v
end

-- (Pitch 2 item 5) the body of a paw-pivoted frame: the turn about the paw line it rocks onto on the floor (hind paws for
-- nose up, front paws for nose down), about the root in the air, blended by its height; then lifted if a paw line would go
-- under the floor (the floor is Down under the root at rest)
local function pawBody(f, rot, feet)
	local down, front, hind = footOf(feet, "Down"), footOf(feet, "Front"), footOf(feet, "Hind")
	local paw = (f.pitch >= 0) and hind or front
	-- the blend height: at least BLEND_H, and never so low that the paw it left dips back under the floor while the body
	-- rises (a long body pitched far: its paw would stay on the floor and slide)
	local blend = math.max(BLEND_H, 1.25 * paw * math.abs(sin(rad(f.pitch))))
	local gw = 1 - clamp01(f.y / blend)
	local piv = Vector3.new(0, -down * gw, ((f.pitch >= 0) and hind or -front) * gw)
	local body = CFrame.new(f.x, f.y, f.z) * CFrame.new(piv) * rot * CFrame.new(-piv)
	local lo = math.min((body * Vector3.new(0, -down, hind)).Y, (body * Vector3.new(0, -down, -front)).Y) + down
	if lo < 0 then
		body = CFrame.new(0, -lo, 0) * body
	end
	return body
end

-- (hc-melee-swoop) a flying body: turned about its middle, and lifted when a corner of its underside would go into the floor (Hover under
-- the lowest point at rest; `feet` Wide = half its width)
local function flyBody(f, rot, feet)
	local body = CFrame.new(f.x, f.y, f.z) * rot
	local hover = num(feet, "Hover", nil)
	if hover then
		local down, front, hind, wide = footOf(feet, "Down"), footOf(feet, "Front"), footOf(feet, "Hind"), 0.7 * num(feet, "Wide", 0)
		local r, l = body.RightVector.Y, body.LookVector.Y
		local lo = body.Y - down * body.UpVector.Y - math.abs(r) * wide + math.min(front * l, -hind * l) + down
		local least = 0.05 * hover - hover
		if lo < least then
			body = CFrame.new(0, least - lo, 0) * body
		end
	end
	return body
end

-- the frame of plain numbers of `name` at p (Sample's arguments checked; `feet` handed on: the melee motion's weight)
local function frameOf(name, p, ranged, amp, reach, feet)
	local fn = POSES[name]
	local f = newFrame()
	p = tonumber(p) or 0
	if p ~= p or p == math.huge or p == -math.huge then
		p = 0
	end
	if fn then
		if not PetPoses.Loops[name] then
			p = clamp01(p)
		end
		if name == "Hurt" then
			-- (Pitch 2 item 5, look review r2) the Hurt reads its own power (amp, under 1 for a Double strike's re-hit) and
			-- its re-hit's hits (reach: a table); it checks both itself
			fn(f, p, ranged == true, amp, reach, feet)
			return f
		end
		amp = tonumber(amp) or 1
		if amp ~= amp then
			amp = 1
		end
		reach = tonumber(reach)
		if reach ~= nil and (reach ~= reach or reach == math.huge or reach == -math.huge) then
			reach = nil
		elseif reach ~= nil then
			reach = math.max(0, math.min(PetPoses.LEAP_REACH_MAX, reach))
		end
		fn(f, p, ranged == true, math.max(1, math.min(PetPoses.LEAP_AMP_MAX, amp)), reach, feet)
	end
	return f
end

-- (Pitch 2 item 5) PetPoses.Offset(name, p, ranged, amp, reach, feet) -> Vector3: the pose's own move (studs, the pet's
-- frame) without its turn: where a paw-pivoted pose's paw lines have got to (the Body's position also carries the turn
-- about them). AttackFx starts a run caught on the way home from it. `feet` (optional): its Hop weighs the hops
function PetPoses.Offset(name, p, ranged, amp, reach, feet)
	local f = frameOf(name, p, ranged, amp, reach, feet)
	return Vector3.new(f.x, f.y, f.z)
end

-- Sample(name, p, ranged, amp, reach, feet): `feet` (Pitch 2 item 5, optional) = { Down, Front, Hind } pose studs from
-- the root to the floor / the front paw line (forward) / the hind paw line (back), and Hop (the body's weight: its hops
-- x Hop, an evolved form's 0.78); only the melee motion and the Hurt read it
function PetPoses.Sample(name, p, ranged, amp, reach, feet)
	local f = frameOf(name, p, ranged, amp, reach, feet)
	local raise, back = rad(f.raise), rad(f.back)
	local rot = CFrame.fromEulerAnglesYXZ(rad(f.pitch), rad(f.yaw), rad(f.roll))
	return {
		Body = f.paw and pawBody(f, rot, feet) or (f.fly and flyBody(f, rot, feet)) or (CFrame.new(f.x, f.y, f.z) * rot),
		Groups = {
			wing = CFrame.Angles(0, back, -raise),
			cloud = CFrame.Angles(0, 0.3 * back, -0.3 * raise), -- Stormfang's cloud halves: a mild echo, they never spread
			tail = CFrame.Angles(-rad(f.lift), rad(f.sway), 0),
			bob = CFrame.new(0, f.haloY, 0) * CFrame.fromEulerAnglesYXZ(0, f.haloSpin, rad(f.haloTilt)),
			orbit = CFrame.Angles(0, f.orbitSpin, 0),
		},
		Lids = clamp01(f.lids),
		Still = clamp01(f.still),
	}
end

return PetPoses
