-- smoke_kitb_motion.lua: Pitch 2 item 5, the melee pet attack motion "Bounce in" A (branch kitb-p2-motion; spec
-- docs/superpowers/specs/2026-11-20-pitch2-build-design.md item 05_melee_motion, plan docs/superpowers/plans/
-- 2026-11-20-pitch2-build.md Task 11; the approved mock .superpowers/slop-audit/round3/build/PITCH2/E_motion_models/
-- 05_melee_motion_optA.gif and its timing strip on 05_melee_motion_sheet.png). The owner: "the dash back was ugly, the
-- wind-up looked wrong, it slid with no steps". Loaded by tools/smoke.py in BOTH worlds (ARGS.context picks the half).
-- Server world, pure (PetPoses only):
--   melee_swoop_timing       (hc-melee-swoop, owner decision 79: Swoop is the one melee look; it was melee_bounce_timing, the "Bounce in") the
--                            shapes at the shipped knobs: the Windup rises and draws back, the dive starts from exactly that body, comes down
--                            in a bowl and up into the bite at DASH_RUN, quicker and quicker; the chomp; the way home into its rest (slow) or
--                            its next load (quick), no pop between two poses; the flurry's pieces; one rule by body size; no corner of any
--                            body ever in the floor; the ranged Windup unchanged
--   hurt_never_under_floor   (r1) the bitten pet of the approved mock: the Hurt is one rigid body pivoted on the paw lines
--                            (no paw under the floor on six paw sets, nothing slides), knocked back ~0.38 with a small
--                            jolt, the head snapped back, a springy rock, settled; an evolved body moves 0.78 x as far;
--                            (look review r2) home on the mock's way home (0.30 .. 0.62 s after the stop) with a low late
--                            lift, and a re-hit's hits add like the mock's (the Double strike's half hit: a second jolt);
--                            (look review r3) one hit's knock-back and head snap are the mock's enemy_new curves, an
--                            evolved body knocked back x 0.75 and jolted / rocked x 0.8 (the mock's heavy lanes)
--   melee_windup_lands       (look review r3, major) a real BattleSim at the server's 0.1 s step: every NPC Windup's `at`
--                            is the step its Hit lands on (r1(t + 0.45) rounded down on ~half the steps: 0.10 s early)
-- Client world (AttackFx on a fake clock, real PetBuilder pets: base Maple Fox, evolved Aurora Fox):
--   client_feel_swoop_timing  AttackFx.FeetOf measures each model's paw lines; an NPC's bite (Windup 0.50 s before the hit, the server's
--                            step): it gathers 0.20 s, all of Melee.In is its dive; the mouth on the face on the hit's time, held through the
--                            hit stop, the 0.12 s chomp straight into the way home, home by Melee.Back, at rest on its spot; a fighter's (its
--                            Hit Melee.In before the landing) gathers FIRST_WIND, then dives; the fast tempo (3 bites 0.5 s apart, the 2nd a
--                            Double strike, the 3rd on a Thorns shield): no trip home, every bite on its time, home from the last + FlurryBelow;
--                            never in the floor, base and evolved; the bitten bear: its own paw lines, held through the hit stop, knocked back
--                            by the bite's power on the mock's curve, stacked at the fast tempo, back on its spot
--   client_feel_swoop_gust   one gust of air a dive, on its take-off, on the floor under the pet; none on Low; the kits pooled again after
--   client_feel_bounce_battle  BattleController + a real BattleSim: an NPC bear's 1st bite carries a Double strike, its 2nd a
--                            Thorns hit (the server's event shapes): AttackFx.DashTwist runs for both, the DoubleHit sparks
--                            are due on the second chomp, the Thorns bolt on the bite, the bear plays DashDouble and
--                            DashThorns, its drawn pose carries its model's Feet into PoseBody; (gate review r0) the biter
--                            flashes on the Thorns prick: the NPC bear on its event, my fighter with its bite (held Melee.In);
--                            (look review r2, major 1) the Double strike re-hits its victim (my frog) at half power on the
--                            second chomp: a second jolt, stacked on the bite's knock-back. (look review r3) the bear walks
--                            in held until 4.7 s, so its bites wind up on steps where r1(t + 0.45) rounded down: each dash
--                            lands on the frame its Hit flashes my frog; each bite's knock-back is drawn by BattleController
--                            in full after its hit stop (no 0.12 s source crossfade softening the snap)
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded
local CONTEXT = (ARGS and ARGS.context) or "server"

local abs, max, min, floor, huge = math.abs, math.max, math.min, math.floor, math.huge
local fmt = string.format

-- the shipped knobs the beats are read on (Config.Battle.Feel.Melee; the server's strike window)
local IN, BITE, HOLD, BACK, BELOW, STOP = 0.30, 0.08, 0.12, 0.40, 0.75, 0.05

-- the paw heights over the floor and the paw points of a posed body (pose studs; the floor is Down under the root)
local function paws(body, feet)
	local down, front, hind = feet.Down, feet.Front, feet.Hind
	local h = body * Vector3.new(0, -down, hind)
	local f = body * Vector3.new(0, -down, -front)
	return h, f, h.Y + down, f.Y + down
end

-- where the pet stands (the root moves with a paw-pivoted turn, so the paws are read): the lower paw line's height over
-- the floor and how far that paw line has moved along the look from its rest place (forward +)
local function stand(body, feet)
	local h, f, hh, fh = paws(body, feet)
	if hh <= fh then
		return hh, -(h.Z - feet.Hind)
	end
	return fh, -(f.Z + feet.Front)
end

-- a walk of bodies (in time order): -> worst sink (lowest paw height), worst slide (a paw on the floor in two
-- consecutive frames that moved along it), and where
local function walkFeet(bodies, feet)
	local worstSink, worstSlide, sinkAt, slideAt = 0, 0, "", ""
	local prevH, prevF, prevHh, prevFh = nil, nil, nil, nil
	for _, b in ipairs(bodies) do
		local h, f, hh, fh = paws(b.Body, feet)
		local lo = min(hh, fh)
		if lo < worstSink then
			worstSink = lo
			sinkAt = fmt("sink %.5f in %s at %s", lo, tostring(b.Tag), tostring(b.T))
		end
		if prevH then
			local eps = 1e-4
			if hh <= eps and prevHh <= eps then
				local d = Vector3.new(h.X - prevH.X, 0, h.Z - prevH.Z).Magnitude
				if d > worstSlide then
					worstSlide = d
					slideAt = fmt("hind paw slides %.5f in %s at %s", d, tostring(b.Tag), tostring(b.T))
				end
			end
			if fh <= eps and prevFh <= eps then
				local d = Vector3.new(f.X - prevF.X, 0, f.Z - prevF.Z).Magnitude
				if d > worstSlide then
					worstSlide = d
					slideAt = fmt("front paw slides %.5f in %s at %s", d, tostring(b.Tag), tostring(b.T))
				end
			end
		end
		prevH, prevF, prevHh, prevFh = h, f, hh, fh
	end
	return worstSink, worstSlide, sinkAt .. " / " .. slideAt
end

----------------------------------------------------------------------------------------------------------------------
-- the server world: PetPoses, pure
----------------------------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}

	local function shared(name)
		local ok, inst = pcall(Mock.GetPath, ROOTS.shared .. "/" .. name)
		if not ok or not inst then
			return nil
		end
		local ok2, mod = pcall(require, inst)
		return ok2 and type(mod) == "table" and mod or nil
	end

	S.melee_swoop_timing = guarded("melee_swoop_timing", function()
		local P = shared("PetPoses")
		if not T.check(P ~= nil and type(P.Sample) == "function", "melee swoop: shared/PetPoses loads") then
			return
		end
		local has = {}
		for _, n in ipairs(P.Names or {}) do
			has[n] = true
		end
		T.check(has.DashIn and has.DashBack and has.DashSettle and has.DashLoad and has.DashRelax and has.DashBite and has.DashDouble and has.DashThorns and has.DashReady
			and (P.Loops or {}).DashReady == true and (P.Holds or {}).DashBite == true and (P.Holds or {}).DashThorns == true,
			"melee swoop: PetPoses has the dive (DashIn), the way home (DashBack, DashSettle / DashLoad, DashRelax) and the flurry's (DashBite, DashDouble, DashThorns, DashReady)")
		local R, LOAD = P.DASH_RUN, P.WINDUP_LOAD
		if not T.check(type(R) == "number" and abs(R - 5 / 7) < 1e-9 and LOAD == 0.82 and P.DOUBLE_DUR == 0.15 and P.DOUBLE_BITE == 0.6 and P.THORN_DUR == 0.34
			and P.THORN_BACK == 1.3 and P.READY_BOUNCE == 0.17 and type(P.FEET) == "table" and P.Look == nil and P.Landings == nil and P.BACK_POSE == nil and P.DASH_NOD == nil,
			fmt("melee swoop: the beats are PetPoses' (DASH_RUN 5/7, WINDUP_LOAD 0.82, DOUBLE 0.15 / 0.6, THORN 0.34 / 1.3, READY_BOUNCE 0.17; DASH_RUN %s); one look, no knob, none of the old hops' beats", tostring(R))) then
			return
		end
		local reach = 9.7
		local function smp(name, p, r, feet, ranged)
			return P.Sample(name, p, ranged == true, 1, r, feet)
		end
		local function pos(s)
			return s.Body.Position
		end
		local function pitchOf(s)
			return math.deg(math.asin(math.max(-1, math.min(1, s.Body.LookVector.Y)))) -- (the pet faces -Z: + = nose up)
		end
		local function rollOf(s)
			return math.deg(math.asin(math.max(-1, math.min(1, s.Body.RightVector.Y))))
		end
		local function same(a, b, eps, deg)
			eps = eps or 1e-6
			local _, ang = (a:Inverse() * b):ToAxisAngle()
			return (a.Position - b.Position).Magnitude < eps and abs(ang) < (deg and math.rad(deg) or eps * 10)
		end
		-- the paw lines and what AttackFx adds to them, for a light (heft 0) and a heavy pet (1)
		local function made(o)
			local f = { Down = 1.3, Front = 0.5, Hind = 0.5, Wide = 0.9, Scale = 1.3, Tall = 3.9, Hover = 0.55 / 1.3, Heft = 0, Calm = 0, Side = 1, Dip = 0, Lift = 0, Quick = 0 }
			for k, v in pairs(o or {}) do
				f[k] = v
			end
			return f
		end
		local light, heavy = made(), made({ Down = 1.6, Front = 0.9, Hind = 1.0, Wide = 1.4, Heft = 1 })

		-- (a) the wind-up: it rises over its place and draws back, nose up; DashIn starts from that body; at rest at both its ends
		for _, f in ipairs({ light, heavy }) do
			local w = smp("Windup", LOAD, nil, f)
			T.check(pos(w).Y > 0.3 and pos(w).Z > 0.2 and pitchOf(w) > 5 and same(smp("Windup", 0, nil, f).Body, CFrame.new()) and same(smp("Windup", 1, nil, f).Body, CFrame.new()),
				fmt("melee swoop: heft %d: the Windup rises %.2f, draws %.2f back, nose up %.0f deg at its load, at rest at both ends", f.Heft, pos(w).Y, pos(w).Z, pitchOf(w)))
			T.check(same(smp("DashIn", 0, reach, f).Body, w.Body, 1e-5), fmt("melee swoop: heft %d: the dive starts from exactly the Windup's loaded body", f.Heft))
			local up, big, last = true, 0, nil
			for i = 0, 12 do -- (the computer pet's 0.20 s at 60 fps)
				local v = pitchOf(smp("Windup", LOAD * i / 12, nil, f))
				up, big = up and (last == nil or v >= last - 1e-6), last and max(big, abs(v - last)) or 0
				last = v
			end
			T.check(up and big <= 3, fmt("melee swoop: heft %d: ... one eased gather, never back down, %.1f deg a 60 fps frame at most", f.Heft, big))
		end

		-- (b) the dive: always toward the enemy, the bite exactly at DASH_RUN at (0, Lift, -reach), its end quicker than its mean; down out of
		-- its height, low, up into the bite; the head whips down in the last beat
		for _, f in ipairs({ light, heavy, made({ Lift = 2.5 }), made({ Heft = 1, Lift = 3 }) }) do
			local hit, held = smp("DashIn", R, reach, f), smp("DashIn", 1, reach, f)
			T.check((pos(hit) - Vector3.new(0, f.Lift, -reach)).Magnitude < 1e-6 and (pos(held) - Vector3.new(0, f.Lift, -reach)).Magnitude < 1e-6 and abs(pitchOf(held)) < 4,
				fmt("melee swoop: heft %d, lift %.1f: the mouth is on the enemy at DASH_RUN and stays there through the chomp (%s)", f.Heft, f.Lift, tostring(pos(hit))))
			local fwd, low, top, prev, lastS, all, late = true, huge, -huge, nil, 0, 0, 0
			for i = 0, 100 do
				local q = pos(smp("DashIn", R * i / 100, reach, f))
				fwd = fwd and (prev == nil or q.Z <= prev.Z + 1e-9)
				low, top = min(low, q.Y), max(top, q.Y)
				lastS = prev and (q - prev).Magnitude or 0
				all, late = all + lastS, late + (i > 80 and lastS or 0)
				prev = q
			end
			local k = (late / 20) / (all / 100)
			T.check(fwd and k >= 1.25, fmt("melee swoop: heft %d, lift %.1f: it only flies forward and its last fifth is %.2f x as quick as the whole (1.25)", f.Heft, f.Lift, k))
			T.check(low < min(pos(smp("DashIn", 0, reach, f)).Y, f.Lift) + 1e-6 and top <= max(pos(smp("DashIn", 0, reach, f)).Y, f.Lift) + 0.02,
				fmt("melee swoop: heft %d, lift %.1f: a bowl: from %.2f down to %.2f, up to the bite", f.Heft, f.Lift, pos(smp("DashIn", 0, reach, f)).Y, low))
			T.check(pitchOf(hit) < -10 and pitchOf(smp("DashIn", 0.8 * R, reach, f)) > 5, fmt("melee swoop: heft %d: the head whips down into the bite (%.0f to %.0f deg)", f.Heft, pitchOf(smp("DashIn", 0.8 * R, reach, f)), pitchOf(hit)))
			local lo, hi = huge, -huge
			for i = 0, 40 do
				local v = pitchOf(smp("DashIn", R + (1 - R) * i / 40, reach, f))
				lo = min(lo, v)
				hi = max(hi, v)
			end
			T.check(lo < pitchOf(hit) - 4 and hi > 6, fmt("melee swoop: heft %d: the chomp: the teeth go in deeper (%.0f deg), then it tears its head up (%.0f)", f.Heft, lo, hi))
		end
		T.check(abs(IN / R - IN - 0.12) < 1e-9, fmt("melee swoop: at Melee.In 0.30 the chomp lasts 0.12 s after the hit stop (%.3f)", IN / R - IN))

		-- (c) the way home, no pop where one pose takes over from the other: a slow pet comes to rest, a quick one's landing is its next load
		for _, f in ipairs({ light, heavy, made({ Lift = 2.5 }), made({ Calm = 1, Turn = 1 }) }) do
			local q = {}
			for k, v in pairs(f) do
				q[k] = v
			end
			q.Quick = 1
			T.check(same(smp("DashBack", 0, reach, f).Body, smp("DashIn", 1, reach, f).Body, 1e-6, 0.5), fmt("melee swoop: heft %d: the way home starts where the chomp ends", f.Heft))
			T.check(same(smp("DashSettle", 0, nil, f).Body, smp("DashBack", 1, reach, f).Body, 1e-6, 0.5) and same(smp("DashSettle", 1, nil, f).Body, CFrame.new(), 1e-6),
				fmt("melee swoop: heft %d: a slow pet settles from there, exactly at rest", f.Heft))
			T.check(same(smp("DashLoad", 0, nil, q).Body, smp("DashBack", 1, reach, q).Body, 1e-6, 0.5) and same(smp("DashIn", 0, reach, q).Body, smp("DashLoad", 1, nil, q).Body, 1e-5, 0.5),
				fmt("melee swoop: heft %d: a quick pet comes home into its load and dives from it", f.Heft))
			T.check(same(smp("DashRelax", 0, nil, q).Body, smp("DashLoad", 1, nil, q).Body, 1e-5, 0.5) and same(smp("DashRelax", 1, nil, q).Body, CFrame.new(), 1e-6),
				fmt("melee swoop: heft %d: ... and lets go when no bite comes", f.Heft))
		end

		-- (d) one rule by body size: the heavier, the lower, the straighter, the less it leans; a calm place takes height and sway from either
		local function looks(f)
			local rise, lean, out = pos(smp("DashIn", 0, reach, f)).Y, 0, 0
			for _, n in ipairs({ "DashIn", "DashBack" }) do
				for i = 0, 60 do
					local s = smp(n, i / 60, reach, f)
					rise = n == "DashBack" and max(rise, pos(s).Y) or rise
					if n == "DashBack" or i / 60 < R then
						lean = max(lean, abs(rollOf(s)))
					end
					out = max(out, abs(pos(s).X))
				end
			end
			return rise, lean, out
		end
		local mono, prevR, prevL, prevO, seq = true, huge, huge, huge, {}
		for i = 0, 10 do
			local r, l, o = looks(made({ Heft = i / 10 }))
			mono = mono and r <= prevR + 1e-9 and l <= prevL + 1e-9 and o <= prevO + 1e-9
			prevR, prevL, prevO = r, l, o
			seq[#seq + 1] = fmt("%.1f/%.0f/%.1f", r, l, o)
		end
		local r0, l0, o0 = looks(made())
		local rc, lc, oc = looks(made({ Calm = 1 }))
		T.check(mono and l0 >= 15 and prevL <= 7 and prevR <= 0.6 * r0 and prevO <= 0.4 * o0, "melee swoop: from light to heavy the dive rises, leans and swings out less and less (studs / deg / studs)", table.concat(seq, " "))
		T.check(rc <= 0.5 * r0 and lc <= 0.6 * l0 and oc <= 0.3 * o0, fmt("melee swoop: a calm place: %.2f of %.2f studs up, %.0f of %.0f deg, %.2f of %.2f out", rc, r0, lc, l0, oc, o0))

		-- (e) the flurry's pieces
		local bHit = smp("DashBite", R, 0, light)
		local far = 0
		for i = 0, 40 do
			far = max(far, pos(smp("DashBite", R * i / 40, 0, light)).Z)
		end
		T.check(abs(far * 1.3 - 1.3) < 0.02 and pos(bHit).Magnitude < 1e-6 and same(smp("DashBite", 1, 0, light).Body, CFrame.new(), 1e-6), fmt("melee swoop: a fast bite from the face: 1.3 studs back (%.2f), the peck on the face at DASH_RUN, level after", far * 1.3))
		T.check(same(smp("DashBite", 1, P.THORN_BACK, light).Body, CFrame.new(0, 0, -P.THORN_BACK), 1e-6), "melee swoop: ... from 1.3 behind the face (after a Thorns) it ends on the face")
		local dLo, dAt = huge, 0
		for i = 0, 60 do
			local pc = pitchOf(smp("DashDouble", i / 60, nil, light))
			if i / 60 > 0.4 and pc < dLo then
				dLo, dAt = pc, i / 60
			end
		end
		T.check(dLo < -12 and abs(dAt - P.DOUBLE_BITE) < 0.04 and same(smp("DashDouble", 0, nil, light).Body, bHit.Body, 1e-6, 0.5), fmt("melee swoop: DashDouble's second bite lands at DOUBLE_BITE (%.2f, %.1f deg)", dAt, dLo))
		local th = -huge
		for i = 0, 20 do
			th = max(th, pitchOf(smp("DashThorns", i / 20, nil, light)))
		end
		T.check(th > 10 and same(smp("DashThorns", 0, nil, light).Body, bHit.Body, 1e-6, 0.5) and same(smp("DashThorns", 1, nil, light).Body, CFrame.new(0, 0, P.THORN_BACK), 1e-6) and smp("DashThorns", 0.2, nil, light).Lids == 1,
			fmt("melee swoop: DashThorns: the prick snaps the head back (%.1f deg), eyes shut, it flutters 1.3 away and hangs there level", th))
		local level = true
		for k = 0, 6 do
			level = level and same(smp("DashReady", k * P.READY_BOUNCE, nil, light).Body, CFrame.new(), 1e-5)
		end
		T.check(level and abs(pos(smp("DashReady", P.READY_BOUNCE / 2, nil, light)).Y * 1.3 - 0.12) < 0.01, "melee swoop: DashReady bobs 0.12 studs, level at every READY_BOUNCE")

		-- (f) never in the floor, never a pop: every pose, paw sets, sizes, heights, near and far
		local under, underAt, pop, popAt = 0, "", 0, ""
		for _, set in ipairs({ {}, { Down = 1.0, Front = 0.55, Hind = 0.6 }, { Down = 1.6, Front = 0.9, Hind = 1.0, Wide = 1.4 }, { Down = 0.6, Front = 0.2, Hind = 0.25, Wide = 0.5 }, { Down = 1.2, Front = 1.4, Hind = 1.3, Wide = 1.2 } }) do
			for _, heft in ipairs({ 0, 0.5, 1 }) do
				for _, lift in ipairs({ -0.35, 0, 2 }) do
					for _, dip in ipairs({ 0, 20 }) do
						local f = made(set)
						f.Heft, f.Lift, f.Dip = heft, lift, dip
						for _, tr in ipairs({ { "Windup" }, { "DashIn", reach }, { "DashIn", 2 }, { "DashBack", reach }, { "DashBack", 2 }, { "DashSettle" }, { "DashLoad" }, { "DashRelax" }, { "DashBite", 0 }, { "DashBite", 1.3 }, { "DashDouble" }, { "DashThorns", 1.3 } }) do
							local prev = nil
							for i = 0, 240 do
								local b = smp(tr[1], i / 240, tr[2], f).Body
								local lo = huge
								for sx = -1, 1, 2 do
									lo = min(lo, (b * Vector3.new(sx * 0.7 * f.Wide, -f.Down, f.Hind)).Y, (b * Vector3.new(sx * 0.7 * f.Wide, -f.Down, -f.Front)).Y)
								end
								lo = lo + f.Down + f.Hover -- (over the floor)
								if -lo > under then
									under, underAt = -lo, fmt("%s heft %.1f lift %.1f dip %d at %.2f", tr[1], heft, lift, dip, i / 240)
								end
								local step = prev and (b.Position - prev.Position).Magnitude or 0
								if step > pop then
									pop, popAt = step, fmt("%s heft %.1f lift %.1f at %.2f", tr[1], heft, lift, i / 240)
								end
								prev = b
							end
						end
					end
				end
			end
		end
		T.check(under <= 1e-4, fmt("melee swoop: no corner of the body it stands on ever goes into the floor (every pose, 5 paw sets, 3 sizes, 3 heights; %.4f)", under), underAt)
		T.check(pop <= 1.9 * reach / R / 240, fmt("melee swoop: no pop: the largest move in 1/240 of a pose is %.3f studs", pop), popAt)

		-- (g) the ranged Windup is unchanged (crouch 0.25, chin up 8, weight back 0.2)
		local rw = P.Sample("Windup", 0.6, true)
		T.check(abs(rw.Body.Position.Y + 0.25) < 1e-6 and abs(rw.Body.Position.Z - 0.2) < 1e-6 and abs(pitchOf(rw) - 8) < 0.05,
			fmt("melee swoop: the ranged Windup is unchanged (crouch %.3f, back %.3f, chin %.1f)", rw.Body.Position.Y, rw.Body.Position.Z, pitchOf(rw)))
	end)

	-- (Pitch 2 item 5 "Bounce in" A: the bitten pet of the approved mock, spec item 05 option A: "a Sunbeam / Biscuit Bear
	-- that flashes, is knocked back and rocks"; the old Hurt pivoted on the body's middle and dipped 0.1 into the floor) the
	-- Hurt is one rigid body like the melee motion: knocked back ~0.38 with a small jolt off the floor (the knock-back in the
	-- air: nothing slides), the head snapped back (nose up, on the hind paws), a springy rock (nose down onto the front paws,
	-- back) that dies away, home by p 1 (a little hop: nothing slides); pivoted on the paw lines, so no paw ever goes under
	-- the floor on any paw set; an evolved body (feet Hop 0.78) is knocked about less
	S.hurt_never_under_floor = guarded("hurt_never_under_floor", function()
		local P = shared("PetPoses")
		if not T.check(P ~= nil and type(P.Sample) == "function" and type(P.Offset) == "function", "hurt: shared/PetPoses loads (Sample, Offset)") then
			return
		end
		local function pitchOf(s)
			local lv = s.Body.LookVector -- the pet faces -Z: + = nose up
			return math.deg(math.asin(math.max(-1, math.min(1, lv.Y))))
		end
		local function rest(cf)
			local _, ang = cf:ToAxisAngle()
			return cf.Position.Magnitude < 1e-5 and abs(ang) < 1e-4
		end
		local typical = P.FEET
		local feetSets = {
			{ nil, "default" }, { { Down = 1.0, Front = 0.55, Hind = 0.6 }, "typical" }, { { Down = 1.6, Front = 0.9, Hind = 1.0 }, "evolved-size" },
			{ { Down = 0.6, Front = 0.2, Hind = 0.25 }, "small" }, { { Down = 1.2, Front = 1.4, Hind = 1.3 }, "long" },
			{ { Down = 1.6, Front = 0.9, Hind = 1.0, Hop = 0.78 }, "evolved heavy" },
		}
		local N = 720
		-- (a) every paw set: never under the floor, never sliding, at rest at both ends
		local worstSink, worstSlide, worstAt, restOk = 0, 0, "", true
		for _, fs in ipairs(feetSets) do
			local feet = fs[1] or typical
			local bodies = {}
			for i = 0, N do
				bodies[#bodies + 1] = { Body = P.Sample("Hurt", i / N, false, 1, nil, fs[1]).Body, T = fmt("%.4f", i / N), Tag = "Hurt " .. fs[2] }
			end
			local sk, sl, at = walkFeet(bodies, feet)
			if sk < worstSink then
				worstSink, worstAt = sk, at
			end
			if sl > worstSlide then
				worstSlide, worstAt = sl, at
			end
			restOk = restOk and rest(bodies[1].Body) and rest(bodies[#bodies].Body)
		end
		T.check(worstSink > -1e-5, fmt("hurt: no paw ever under the floor (6 paw sets, p 0 .. 1: lowest %.5f)", worstSink), worstAt)
		T.check(worstSlide < 1e-4, fmt("hurt: nothing slides: the knock-back is in the air, the way home a hop (worst %.5f studs a frame)", worstSlide), worstAt)
		T.check(restOk, "hurt: exactly at rest at p 0 and p 1 on every paw set")
		-- (b) the shape on the typical paws (the pose's own move: Offset; its turn: the Body)
		local knock, jolt, joltAt, lowest, up, down, late, pivotOk, pivotN = 0, 0, 0, 0, -huge, huge, 0, true, 0
		for i = 0, N do
			local p = i / N
			local o = P.Offset("Hurt", p, false, 1, nil, typical)
			local s = P.Sample("Hurt", p, false, 1, nil, typical)
			local pc = pitchOf(s)
			knock, lowest = max(knock, o.Z), min(lowest, o.Y)
			if o.Y > jolt then
				jolt, joltAt = o.Y, p
			end
			if p <= 0.2 then
				up = max(up, pc)
			end
			down = min(down, pc)
			if p >= 0.8 then
				late = max(late, abs(pc))
			end
			-- on the floor the rock turns about the paw line it rocks onto: nose up -> the hind paws stay down, nose down -> the front
			if o.Y < 1e-6 and abs(pc) > 0.5 then
				local _, _, hh, fh = paws(s.Body, typical)
				pivotN = pivotN + 1
				pivotOk = pivotOk and ((pc > 0 and abs(hh) < 1e-5 and fh > 0) or (pc < 0 and abs(fh) < 1e-5 and hh > 0))
			end
		end
		T.check(knock > 0.36 and knock < 0.40, fmt("hurt: knocked back ~0.38 studs (%.3f)", knock))
		T.check(jolt > 0.08 and jolt < 0.12 and joltAt < 0.24 and lowest > -1e-6,
			fmt("hurt: a small jolt off the floor (%.3f up at p %.2f, in its first 0.14 s), the root never below rest (%.4f)", jolt, joltAt, lowest))
		T.check(up > 6 and up < 14 and down < -2 and late < 0.5,
			fmt("hurt: the head snaps back (%.1f deg nose up), a springy rock (%.1f nose down), settled by p 0.8 (%.2f)", up, down, late))
		T.check(pivotOk and pivotN > 20, fmt("hurt: on the floor it rocks about its paws: nose up on the hind paws, nose down on the front ones (%d frames)", pivotN))
		-- (c) an evolved body (feet Hop 0.78) is knocked back and jolted 0.78 x as far
		local hk, hj = 0, 0
		local heavy = { Down = typical.Down, Front = typical.Front, Hind = typical.Hind, Hop = 0.78 }
		for i = 0, N do
			local o = P.Offset("Hurt", i / N, false, 1, nil, heavy)
			hk, hj = max(hk, o.Z), max(hj, o.Y)
		end
		-- (look review r3 minor: "stacked knock-back runs 5-10 % over the mock in the fast lane ... the single-bite plateau
		-- 0.296 against 0.285": the mock's evolved Sunbeam Bear, motion_pitch.enemy_new, is knocked back x 0.75 and jolted /
		-- rocked x 0.8; was one 0.78 for all, the old check's number) the mock's two heavy weights
		T.check(knock > 0 and jolt > 0 and abs(hk / knock - 0.75) < 0.01 and abs(hj / jolt - 0.8) < 0.01,
			fmt("hurt: an evolved body (Hop 0.78) is knocked back 0.75 x as far and jolted 0.8 x as high, the mock's (back %.3f / %.3f, jolt %.3f / %.3f)", hk, knock, hj, jolt))
		-- (e) (look review r3 minor) one hit's knock-back and head snap ARE the mock's enemy_new curves, base and evolved:
		-- x = 0.38 w out3(v / 0.14) (1 - smooth((v - 0.30) / 0.32)), pitch = 13 k out3(v / 0.06) e^(-v / 0.13) cos(2 pi v / 0.3)
		-- (w 0.75, k 0.8 evolved) over the reaction (v: seconds after the hit stop; the pitch up to the build's fade at 0.36)
		local function out3(x)
			x = max(0, min(1, x))
			return 1 - (1 - x) ^ 3
		end
		local worstX, worstP, worstAtX = 0, 0, ""
		for _, fs in ipairs({ { typical, 1, 1, "base" }, { heavy, 0.75, 0.8, "evolved" } }) do
			for i = 0, N do
				local v = 0.62 * i / N
				local hm = max(0, min(1, (v - 0.30) / 0.32))
				local mx = 0.38 * fs[2] * out3(v / 0.14) * (1 - hm * hm * (3 - 2 * hm))
				local o = P.Offset("Hurt", v / 0.62, false, 1, nil, fs[1])
				if abs(o.Z - mx) > worstX then
					worstX, worstAtX = abs(o.Z - mx), fmt("%s v %.3f: %.4f vs the mock's %.4f", fs[4], v, o.Z, mx)
				end
				if v <= 0.36 then
					local mp = 13 * fs[3] * out3(v / 0.06) * math.exp(-v / 0.13) * math.cos(2 * math.pi * v / 0.3)
					worstP = max(worstP, abs(pitchOf(P.Sample("Hurt", v / 0.62, false, 1, nil, fs[1])) - mp))
				end
			end
		end
		T.check(worstX < 0.003 and worstP < 0.15,
			fmt("hurt: one hit's knock-back and head snap are the mock's enemy_new curves, base and evolved (worst %.4f studs: %s; pitch %.2f deg)", worstX, worstAtX, worstP))
		-- (d) (the approved mock's fast lane: "a Double strike adds a second jolt", its half-power 2nd hit 0.14 s after the
		-- bite; the r2 look sheet: a fresh Hurt from the spot pulled the knocked-back bear 0.12 .. 0.16 toward its biter at a
		-- re-hit) a re-hit while still knocked back. (look review r2, major 2: the mock ADDS each hit's knock-back,
		-- motion_pitch.enemy_new; the r1 carry was one number 0..1 of a knock, which capped the stack at one knock-back, so
		-- the mock's 0.29 -> 0.43 at the Double strike could never show) Sample's `reach` is now the hits themselves: a list
		-- of { Age = seconds of the hit's own reaction at p 0 (an earlier hit > 0; one still to land < 0: the re-hit's own,
		-- after its hit stop), Power }, Secs = the reaction's length (AttackFx: K.HURT + that delay). The bite 0.09 s into its
		-- reaction (just knocked back) + the Double strike's half hit after its 0.05 stop: it starts exactly where the bite's
		-- reaction is (no pull toward the biter), still on its way out, then the half hit stacks on top (0.38 -> ~0.57), a
		-- second jolt (~0.05) and a second snap of the head; on its paws and home at p 1 like any Hurt
		local secs = tonumber(P.HURT_SECS) or 0.5
		local carry = { Secs = secs + STOP, { Age = 0.09, Power = 1 }, { Age = -STOP, Power = 0.5 } }
		local function single(t)
			return P.Offset("Hurt", math.max(0, math.min(1, t / secs)), false, 1, nil, typical)
		end
		local o0 = P.Offset("Hurt", 0, false, 1, carry, typical)
		local s0 = P.Sample("Hurt", 0, false, 1, carry, typical)
		local c0 = single(0.09)
		local minZ, peakZ, jolt2, nose2 = huge, 0, 0, -huge
		for i = 0, N do
			local p = i / N
			local t = p * (secs + STOP)
			local o = P.Offset("Hurt", p, false, 1, carry, typical)
			local s = P.Sample("Hurt", p, false, 1, carry, typical)
			if t <= 0.2 then -- (before either way home)
				minZ = min(minZ, o.Z)
			end
			peakZ = max(peakZ, o.Z)
			if t > STOP + 0.01 and t < STOP + 0.12 then
				-- the half hit's own jolt / snap: over what the bite alone does then (its jolt is over by 0.03 s, its rock goes on)
				local alone = P.Sample("Hurt", math.min(1, (0.09 + t) / secs), false, 1, nil, typical)
				jolt2 = max(jolt2, o.Y - single(0.09 + t).Y)
				nose2 = max(nose2, pitchOf(s) - pitchOf(alone))
			end
		end
		T.check(abs(o0.Z - c0.Z) < 1e-4 and abs(o0.Y - c0.Y) < 1e-4 and minZ > o0.Z - 1e-4 and peakZ > 0.52 and peakZ < 0.60,
			fmt("hurt: a re-hit carries the earlier hit (Age 0.09): it starts exactly where that reaction is (%.3f back vs %.3f, %.4f up vs %.4f), never nearer its biter before the way home (%.3f), the half hit stacks on top (peak %.3f, 0.52 .. 0.60)",
				o0.Z, c0.Z, o0.Y, c0.Y, minZ, peakZ))
		T.check(jolt2 > 0.035 and jolt2 < 0.07 and nose2 > 2.5,
			fmt("hurt: the Double strike's half hit adds a second jolt (%.3f up over the bite's own, 0.035 .. 0.07) and a second snap of the head (%.1f deg nose up over it, > 2.5)", jolt2, nose2))
		local cSink, cSlide, cAt, cRest = 0, 0, "", true
		for _, fs in ipairs(feetSets) do
			local feet = fs[1] or typical
			local bodies = {}
			for i = 0, N do
				bodies[#bodies + 1] = { Body = P.Sample("Hurt", i / N, false, 1, carry, fs[1]).Body, T = fmt("%.4f", i / N), Tag = "re-hit Hurt " .. fs[2] }
			end
			local sk, sl, at = walkFeet(bodies, feet)
			if sk < cSink then
				cSink, cAt = sk, at
			end
			if sl > cSlide then
				cSlide, cAt = sl, at
			end
			cRest = cRest and rest(bodies[#bodies].Body)
		end
		T.check(cSink > -1e-5 and cSlide < 1e-4 and cRest,
			fmt("hurt: a re-hit's reaction never puts a paw under the floor (%.5f), never slides (%.5f), home at p 1 (%s), 6 paw sets", cSink, cSlide, tostring(cRest)), cAt)
		-- (e) (look review r2, major 2 + minor 1) the way home is the mock's (motion_pitch.enemy_new: home over 0.30 .. 0.62 s
		-- of its own time, after the hit stop: the hit + 0.35 .. 0.67), not 0.28 .. 0.50 (home 0.12 s early, so at the fast
		-- tempo the bear was back on its spot before every bite and the knock-backs never stacked); the hop home that keeps
		-- the paws from sliding is low and slow (the r2 0.06 hop at 0.28 .. 0.50 read as a second small bounce, 60 % of an
		-- evolved bear's jolt): at most 0.035 high, peaking in the middle of the mock's way home
		local function at(t)
			return P.Offset("Hurt", math.max(0, math.min(1, t / secs)), false, 1, nil, typical)
		end
		local zMid, zLate, zHome = at(0.45).Z, at(0.58).Z, at(0.62).Z
		local hopTop, hopAt = 0, 0
		for i = 0, N do
			local t = 0.15 + (0.62 - 0.15) * i / N -- (after the jolt)
			local y = at(t).Y
			if y > hopTop then
				hopTop, hopAt = y, t
			end
		end
		T.check(abs(secs - 0.62) < 1e-6 and abs(zMid - 0.38 * 0.546) < 0.012 and zLate > 0.008 and zLate < 0.03 and abs(zHome) < 1e-4,
			fmt("hurt: the mock's way home: the reaction lasts 0.62 s after the hit stop (PetPoses.HURT_SECS %.3f); still %.3f back at 0.45 s (the mock's %.3f), %.3f at 0.58, home at 0.62 (%.5f)",
				secs, zMid, 0.38 * 0.546, zLate, zHome))
		T.check(hopTop > 0.005 and hopTop <= 0.035 and hopAt >= 0.42 and hopAt <= 0.50,
			fmt("hurt: the hop home is low and late (%.3f studs high, <= 0.035, at %.2f s: the middle of the mock's way home 0.30 .. 0.62)", hopTop, hopAt))
	end)

	-- (look review r3, major: "about half of an NPC's bites land and chomp 0.10 s before their Hit plays": the Windup sent
	-- at = r1(windAt) = r1(t + 0.45), the hit lands on the 10 Hz step t + 0.5, and r1 of x.x5 rounds down on ~49 % of the
	-- steps, every one from 4.7 s to 7.9 s; the client lands the dash on `at`) a real BattleSim, an NPC bear biting my
	-- standing frog for 60 s at the server's 0.1 s step: every Windup's `at` is the step its Hit lands on, exactly
	S.melee_windup_lands = guarded("melee_windup_lands", function()
		local BS = shared("BattleSim")
		if not T.check(BS ~= nil and type(BS.new) == "function", "windup lands: shared/BattleSim loads") then
			return
		end
		local sim = BS.new({ Mode = "Duel", Seed = 21, Zone = { X = 60, Z = 60 }, TimeLimit = 600,
			Teams = { { Owner = 1, Side = 1, Pets = { { Key = "puddle_frog", PetId = "puddle_frog", Level = 20, Tier = "Normal", Slot = 1 } }, Auto = false },
				{ Owner = "npc", Side = 2, Npc = true, Specials = false, Pets = { { Key = "biscuit_bear", Level = 18, NoSpecial = true, Slot = 1 } } } } })
		if not T.check(sim ~= nil, "windup lands: (setup) a Duel: my standing frog vs an NPC bear") then
			return
		end
		local tm = sim.teams[1]
		local f = tm.fighter
		f.x, f.z, f.px, f.pz = 0, 0, 0, 0
		f.maxHp, f.hp = 1e9, 1e9
		tm.wantX, tm.wantZ = 0, 0
		tm.elementReadyAt = huge
		local foe = nil
		for _, u in ipairs(sim.units) do
			if u.side == 2 then
				foe = u
				u.x, u.z, u.px, u.pz = 0, 3, 0, 3
				u.maxHp, u.hp = 1e9, 1e9
			end
		end
		local winds, hits = {}, {}
		for _ = 1, 600 do
			f.nextAttack = huge
			f.meter = 0
			tm.wantX, tm.wantZ = 0, 0
			for _, ev in ipairs(sim:Step(0.1)) do
				if ev.type == "Windup" and ev.unit == foe.id then
					winds[#winds + 1] = { T = sim:Time(), At = ev.at }
				elseif ev.type == "Hit" and ev.from == foe.id and ev.to == f.id and not ev.double and not ev.thorns then
					hits[#hits + 1] = sim:Time()
				end
			end
		end
		local bad, worst, roundDown, n = 0, 0, 0, 0
		local firstBad = ""
		for i, w in ipairs(winds) do
			local h = nil
			for _, ht in ipairs(hits) do
				if ht > w.T + 1e-6 then
					h = ht
					break
				end
			end
			if h and (i == #winds or h < winds[i + 1].T + 1e-6) then
				n = n + 1
				local off = (type(w.At) == "number") and abs(w.At - h) or huge
				worst = max(worst, off)
				if off > 1e-6 then
					bad = bad + 1
					if firstBad == "" then
						firstBad = fmt(" (first: Windup at step %.3f, at %s, its Hit on step %.3f)", w.T, tostring(w.At), h)
					end
				end
				-- the steps where the old r1(windAt) rounded down: the case the review measured
				if abs(floor((w.T + 0.45) * 10 + 0.5) / 10 - h) > 1e-6 then
					roundDown = roundDown + 1
				end
			end
		end
		T.check(n >= 30 and roundDown >= 5 and bad == 0,
			fmt("windup lands: every NPC Windup's `at` is the step its Hit lands on (%d bites, %d off, worst %.3f s; %d on the steps where r1(t + 0.45) rounds down)%s",
				n, bad, worst, roundDown, firstBad))
	end)

	return S
end

----------------------------------------------------------------------------------------------------------------------
-- the client world: AttackFx on a fake clock; BattleController fed by a real BattleSim
----------------------------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local LocalPlayer = game:GetService("Players").LocalPlayer
	local V3 = Vector3.new
	local G = 3

	local function moduleAt(path)
		local ok, inst = pcall(Mock.GetPath, path)
		if not ok or not inst then
			return nil
		end
		local ok2, mod = pcall(require, inst)
		return ok2 and type(mod) == "table" and mod or nil
	end

	local function fakeMeshLibrary()
		return {
			IsReady = function(key)
				return type(key) == "string" and string.sub(key, 1, 4) == "vfx_"
			end,
			Assemble = function(spec)
				local m = Instance.new("Model")
				m.Name = type(spec) == "table" and tostring(spec.Key) or tostring(spec)
				local p = Instance.new("MeshPart")
				p.Name = "Core"
				p.Size = V3(2, 2, 2)
				p.Anchored = true
				p.Parent = m
				return m
			end,
		}
	end

	-- a real battle pet, built like BattleController builds one (PET_SCALE 1.3), standing at `pos` facing -Z
	local function petAt(PB, PC, id, evolved, parent, pos)
		local def = nil
		for _, d in ipairs(PC.Pets) do
			if d.Id == id then
				def = d
			end
		end
		if not def then
			return nil
		end
		local m = PB.Build(def, { Scale = 1.3, Detail = "Low", Evolved = evolved and 1 or nil })
		if not m then
			return nil
		end
		m:PivotTo(CFrame.new(pos))
		m.Parent = parent
		return m
	end

	-- one pose sample the way BattleController draws it: Forward along -Z, then the PetPoses body with the model's feet
	local function bodyOf(PP, ps)
		if type(ps) ~= "table" or type(ps.Name) ~= "string" then
			return nil
		end
		local s = PP.Sample(ps.Name, ps.P, ps.Ranged, ps.Amp, ps.Reach, ps.Feet)
		return CFrame.new(0, 0, -(tonumber(ps.Forward) or 0)) * s.Body
	end

	local function pitchOfBody(b)
		return math.deg(math.asin(math.max(-1, math.min(1, b.LookVector.Y))))
	end

	-- (review minor: "the fighter's chomp stays 0.12 s, no frozen 0.07 s": a 0.20 s run squeezed DashIn's chomp to 0.08 s
	-- and froze the pet upright until the way home) how long after the hit stop the bite's pose (`name`) reaches its
	-- upright hold (p 1): the chomp's length. (look review r2 minor: the chomp now goes straight into the hop back, so the
	-- bite's pose may never be drawn upright: the chomp is also over on the first DashBack frame, when the bite's pose was
	-- within a frame of its end, p >= 0.97, not cut mid-bite)
	local function chompOf(frames, landT, name)
		local lastP = nil
		for _, f in ipairs(frames) do
			if f.T > landT + STOP + 1e-6 then
				if f.Name == name and type(f.P) == "number" and f.P >= 1 - 1e-6 then
					return f.T - (landT + STOP)
				elseif f.Name == "DashBack" and lastP and lastP >= 0.97 then
					return f.T - (landT + STOP)
				end
			end
			if f.Name == name then
				lastP = f.P
			end
		end
		return nil
	end

	-- (gate review r0 minor) how far the posed model's front-most point is into the target's box along `dir` (world studs, +
	-- = in): the body in pose studs scaled by PB_Scale (the drawing), each part's box (the wings / tail / halo groups at rest)
	local function biteDepth(model, body, sc, foe, dir)
		local pv = model:GetPivot()
		local bw = CFrame.new(body.Position * sc) * CFrame.new(-body.Position) * body
		local m = pv * bw * pv:Inverse()
		local front = -huge
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local cf = m * d.CFrame
				local sz = d.Size
				local half = 0.5 * (abs(dir:Dot(cf.RightVector)) * sz.X + abs(dir:Dot(cf.UpVector)) * sz.Y + abs(dir:Dot(cf.LookVector)) * sz.Z)
				front = max(front, (cf.Position - pv.Position):Dot(dir) + half)
			end
		end
		local tcf, tsz = foe:GetBoundingBox()
		local th = 0.5 * (abs(dir:Dot(tcf.RightVector)) * tsz.X + abs(dir:Dot(tcf.UpVector)) * tsz.Y + abs(dir:Dot(tcf.LookVector)) * tsz.Z)
		return front - ((tcf.Position - pv.Position):Dot(dir) - th)
	end

	S.client_feel_swoop_timing = guarded("client_feel_swoop_timing", function()
		local AF = moduleAt(ROOTS.client .. "/Controllers/AttackFx")
		local PP = moduleAt(ROOTS.shared .. "/PetPoses")
		local PB = moduleAt(ROOTS.shared .. "/PetBuilder")
		local PC = moduleAt(ROOTS.shared .. "/PetCatalog")
		local Config = moduleAt(ROOTS.shared .. "/Config")
		local M = Config and Config.Battle and Config.Battle.Feel and Config.Battle.Feel.Melee
		if not T.check(AF ~= nil and PP ~= nil and PB ~= nil and PC ~= nil and type(M) == "table" and type(AF.Dash) == "function",
			"bounce timing: AttackFx, PetPoses, PetBuilder, PetCatalog, Config.Battle.Feel.Melee load") then
			return
		end
		T.check(M.In == IN and M.Bite == BITE and M.Hold == HOLD and M.Back == BACK and M.FlurryBelow == BELOW and AF.HIT_STOP == STOP,
			"bounce timing: (setup) the shipped knobs: In 0.30, Bite 0.08, Hold 0.12, Back 0.40, FlurryBelow 0.75, HIT_STOP 0.05")
		if not T.check(type(AF.FeetOf) == "function" and type(AF.DashTwist) == "function", "bounce timing: AttackFx.FeetOf and AttackFx.DashTwist exist") then
			return
		end
		AF.ClearAll()
		AF._Deps({ MeshLibrary = fakeMeshLibrary() })
		AF.SetQuality("High")
		local cb = workspace:FindFirstChild("ClientBattle")
		if not cb then
			cb = Instance.new("Folder")
			cb.Name = "ClientBattle"
			cb.Parent = workspace
		end
		local holder = Instance.new("Folder")
		holder.Name = "SmokeBounce"
		holder.Parent = cb
		local clock = 7000
		local DT = 1 / 120
		AF.Update(clock)
		local ok, err = pcall(function()
			for li, look in ipairs({ { "maple_fox", false, "base Maple Fox" }, { "aurora_fox", true, "evolved Aurora Fox" } }) do
				local x = 40 * li
				local me = petAt(PB, PC, look[1], look[2], holder, V3(x, G + 1.5, 0))
				local foe = petAt(PB, PC, "biscuit_bear", false, holder, V3(x, G + 1.5, -14))
				if not T.check(me ~= nil and foe ~= nil, fmt("bounce timing: (setup) the %s and a Biscuit Bear build", look[3])) then
					return
				end
				local feet = AF.FeetOf(me)
				local ext = me:GetExtentsSize()
				local sc = tonumber(me:GetAttribute("PB_Scale")) or 1
				T.check(type(feet) == "table" and feet.Down > 0.2 and feet.Down < ext.Y / sc and feet.Front > 0.05 and feet.Hind > 0.05
					and feet.Front + feet.Hind < ext.Z / sc + 1e-6,
					fmt("bounce timing: %s: FeetOf measures its paw lines (down %.2f, front %.2f, hind %.2f pose studs; the model %.2f x %.2f at scale %.2f)",
						look[3], feet and feet.Down or -1, feet and feet.Front or -1, feet and feet.Hind or -1, ext.Y, ext.Z, sc))
				if not feet then
					return
				end
				-- (review minor: "evolved pets hop x0.78 heavier", the mock's) FeetOf carries the model's hop weight: Hop =
				-- AttackFx.EVO_HOP 0.78 for an evolved form (PB_Evolved >= 1), 1 for a base one
				local wantHop = look[2] and 0.78 or 1
				T.check(type(AF.EVO_HOP) == "number" and abs(AF.EVO_HOP - 0.78) < 1e-9 and type(feet.Hop) == "number" and abs(feet.Hop - wantHop) < 1e-9,
					fmt("bounce timing: %s: FeetOf carries its hop weight (Hop %s, want %.2f; AttackFx.EVO_HOP %s)", look[3], tostring(feet.Hop), wantHop, tostring(AF.EVO_HOP)))
				local unit = 500 + li
				local src = { Unit = unit, Model = me, Pos = V3(x, G + 1.5, 0) }
				local tgt = { Unit = unit + 1000, Model = foe, Pos = V3(x, G + 1.5, -14) }
				local frames = {}
				local function step(to, each)
					while clock + DT <= to + 1e-9 do
						clock = clock + DT
						AF.Update(clock)
						local ps = AF.Pose(unit)
						local b = bodyOf(PP, ps)
						-- Fwd: how far its body is forward of its rest place (pose studs)
						local fr = { T = clock, Name = ps and ps.Name or nil, P = ps and ps.P or nil, Body = b, Fwd = b and -b.Position.Z or 0, Feet = ps and ps.Feet or nil }
						-- (the bitten pet) the bear's own pose too
						local fps = AF.Pose(tgt.Unit)
						fr.FoeName, fr.FoeP, fr.FoeFeet = fps and fps.Name or nil, fps and fps.P or nil, fps and fps.Feet or nil
						fr.FoeAmp, fr.FoeReach = fps and fps.Amp or nil, fps and fps.Reach or nil
						fr.FoeBody = bodyOf(PP, fps)
						frames[#frames + 1] = fr
						if each then
							each(clock)
						end
					end
				end
				local function frameAt(t)
					local best, bd = nil, huge
					for _, f in ipairs(frames) do
						if abs(f.T - t) < bd then
							best, bd = f, abs(f.T - t)
						end
					end
					return best
				end

				------------------------------------------------------------------ one bite (an NPC: its Windup 0.50 s ahead)
				-- (look review r3: the server's Windup comes on its 0.1 s step, 0.50 s before the hit, and its `at` is that
				-- hit's step; was 0.45 s here, a lead the real path never sends)
				local windAt = clock
				local land = clock + 0.5
				T.check(AF.Dash(unit, src, tgt, land, clock, { Tempo = 2 }) == true, fmt("bounce timing: %s: an NPC's dash is taken", look[3]))
				local _, info = AF.DashState(unit)
				local edge = type(info) == "table" and info.Reach or nil
				local first = AF.Pose(unit)
				T.check(first ~= nil and first.Name == "Windup" and type(first.Feet) == "table",
					fmt("bounce timing: %s: from the Windup the pose is the melee Windup, with the model's Feet (%s)", look[3], tostring(first and first.Name)))
				-- the bite's Hit plays on its time, Dashed (BattleController hitPlay: the dash is the attack): the bear flinches
				step(land)
				local hitPlayed = AF.Play({ Attack = "Melee", Element = "Flame", Rarity = "Common", Stage = 0, Mine = false, From = src, To = tgt,
					Ground = G, Now = clock, DueAt = land, Dashed = true })
				step(land + BITE + HOLD + BACK + 0.6)
				-- (hc-melee-swoop) all of Melee.In is the dive (the hops had 0.20 s of it: too short to read, PLAN_melee1.md C3), the gather what
				-- the server's lead leaves before it: 0.50 - 0.30 = 0.20 s
				local runAt = land - IN
				local preRun, atRun = frameAt(runAt - DT), frameAt(runAt + DT)
				T.check(preRun and preRun.Name == "Windup" and abs(preRun.P - PP.WINDUP_LOAD) < 0.06 and atRun and atRun.Name == "DashIn",
					fmt("bounce timing: %s: the wind-up loads until the dive starts Melee.In before the hit (%s p %.2f, then %s)", look[3],
						tostring(preRun and preRun.Name), preRun and preRun.P or -1, tostring(atRun and atRun.Name)))
				local firstIn = nil
				for _, f in ipairs(frames) do
					if not firstIn and f.Name == "DashIn" then
						firstIn = f.T
					end
				end
				-- (look review r3 minor: "an NPC's wind-up is never the owner's 0.25 s on the real path": AttackFx assumed its
				-- Windup 0.45 s ahead; the server's 0.50 s gave a 0.30 s wind-up, 0.40 s (`at` early) a 0.20 s one) the gather
				-- (the Windup's p above 0) lasts the owner's 0.25 s up to the run; before it the pet stands exactly at rest
				local gather, stillOk = nil, true
				for _, f in ipairs(frames) do
					if f.T > windAt and firstIn and f.T < firstIn and f.Name == "Windup" then
						if (f.P or 0) > 1e-6 then
							gather = gather or f.T
						elseif not gather and f.Body then
							local _, ang = f.Body:ToAxisAngle()
							stillOk = stillOk and f.Body.Position.Magnitude < 1e-5 and abs(ang) < 1e-4
						end
					end
				end
				T.check(firstIn ~= nil and gather ~= nil and abs((firstIn - gather) - (0.5 - IN)) <= 2 * DT + 1e-6 and stillOk and abs(firstIn - runAt) <= DT + 1e-6,
					fmt("bounce timing: %s: the NPC's wind-up gathers for 0.20 s on the client (%.3f s up to the run; at rest %.3f s before it; the run %.3f s before the hit)", look[3],
						(firstIn and gather) and firstIn - gather or -1, gather and gather - windAt or -1, firstIn and land - firstIn or -1))
				-- the hit frame: the face is reached exactly on the hit's time, held through the hit stop
				local reachAt = nil
				for _, f in ipairs(frames) do
					if not reachAt and edge and f.Name == "DashIn" and f.Fwd >= edge - 0.01 then
						reachAt = f.T
					end
				end
				local stopA, stopB = frameAt(land + 0.005), frameAt(land + STOP - 0.005)
				T.check(edge ~= nil and reachAt ~= nil and abs(reachAt - land) <= DT + 1e-6 and stopA and stopB and abs(stopA.P - stopB.P) < 1e-6,
					fmt("bounce timing: %s: the bite lands on the face on the server's hit time (%.4f s off), the pose held over the hit stop", look[3], reachAt and (reachAt - land) or 99))
				-- (look review r2 minor: "after the chomp the biter holds level at the face 1.175 .. 1.208, 2 frames at 60 fps,
				-- before DashBack; in the mock the chomp goes straight into the hop back") the way home leaves when the chomp
				-- ends (the hit + STOP + 0.12: the mock's 1.17), not at the hit + Bite + Hold (0.20) 0.03 s later: no level
				-- hold. (Was: "the way home starts at the hit + Bite + Hold".) A Bite + Hold that leaves the face longer still holds
				local bk = land + STOP + 0.12
				local hold1, back1 = frameAt(bk - 0.01), frameAt(bk + 0.02)
				T.check(hold1 and hold1.Name == "DashIn" and back1 and back1.Name == "DashBack",
					fmt("bounce timing: %s: the way home starts when the chomp ends, the hit + STOP + 0.12 (%s then %s)", look[3], tostring(hold1 and hold1.Name), tostring(back1 and back1.Name)))
				local nChomp = chompOf(frames, land, "DashIn")
				T.check(nChomp ~= nil and abs(nChomp - 0.12) <= DT + 1e-6,
					fmt("bounce timing: %s: the NPC's chomp lasts 0.12 s after the hit stop whatever its run (%s s)", look[3], nChomp and fmt("%.3f", nChomp) or "never upright"))
				local upAt, backAt = nil, nil
				for _, f in ipairs(frames) do
					if not upAt and f.T > land + STOP and f.Name == "DashIn" and (f.P or 0) >= 1 - 1e-6 then
						upAt = f.T
					end
					if not backAt and f.Name == "DashBack" then
						backAt = f.T
					end
				end
				-- (never drawn upright = no hold at all, the chomp whole: nChomp above)
				T.check(nChomp ~= nil and backAt ~= nil and (upAt == nil or backAt - upAt <= DT + 1e-6),
					fmt("bounce timing: %s: no level hold after the chomp: upright at %s, the hop back at %s (<= 1 frame at 120 Hz)", look[3],
						upAt and fmt("%+.3f", upAt - land) or "never", backAt and fmt("%+.3f", backAt - land) or "never"))
				local homeF = frameAt(bk + BACK - 0.01)
				T.check(homeF and homeF.Name == "DashBack" and abs(homeF.Fwd) < 0.12,
					fmt("bounce timing: %s: home by bk + Melee.Back (forward %.3f)", look[3], homeF and homeF.Fwd or -1))
				local last = nil
				for _, f in ipairs(frames) do
					if f.Body then
						last = f
					end
				end
				T.check(AF.Pose(unit) == nil and AF.DashState(unit) == "out" and last and last.T > bk + 0.5 and (last.Body.Position.Magnitude < 0.02),
					fmt("bounce timing: %s: the settle over 0.42 s after that, the pose over, the pet on its spot (last body %.4f studs off)", look[3], last and last.Body.Position.Magnitude or -1))
				local bodies = {}
				for _, f in ipairs(frames) do
					if f.Body then
						bodies[#bodies + 1] = { Body = f.Body, T = fmt("%.3f", f.T - land), Tag = f.Name }
					end
				end
				local sink, _, at = walkFeet(bodies, feet)
				-- (over the floor by its hover, 0.55 world studs: it flies, so it never slides on a paw either)
				local hover = 0.55 / sc
				T.check(sink > -hover, fmt("bounce timing: %s: one bite, every frame: no paw in the floor (%.3f under its hover of %.3f)", look[3], -sink, hover), at)
				-- (gate review r0, major 1) the real wind-up (0.15 s to the run): one eased rock back and load at 60 fps, never
				-- back down (no tremble at this length), no frame over 3 deg. (the owner, 2026-11-20: 0.25 s now, so at least 14
				-- frames at 60 fps and no frame over 2.5 deg: the longer gather is gentler, never a flinch)
				local wp, wRise, wStep = {}, true, 0
				for fi = 2, #frames, 2 do
					local f = frames[fi]
					if f.Body and f.T <= runAt + 1e-6 and (f.Name == "Windup" or #wp > 0) then
						wp[#wp + 1] = pitchOfBody(f.Body)
					end
				end
				for i = 2, #wp do
					wRise = wRise and wp[i] >= wp[i - 1] - 1e-6
					wStep = max(wStep, abs(wp[i] - wp[i - 1]))
				end
				T.check(#wp >= 11 and wRise and wStep <= 2.5,
					fmt("bounce timing: %s: the NPC's wind-up gathers smoothly at 60 fps (%d frames, never back down %s, largest step %.1f deg)", look[3], #wp, tostring(wRise), wStep))
				-- (gate review r0 minor: the evolved hop-bite sank 1.5 studs into the bear, its head reaching past its paws) the
				-- front-most point bites a little into the target's box at the hit (the strip aims about 0.25 in), not through it
				local sc0 = tonumber(me:GetAttribute("PB_Scale")) or 1
				local hitF, holdF = frameAt(land + 0.005), frameAt(bk - 0.01)
				local dHit = hitF and hitF.Body and biteDepth(me, hitF.Body, sc0, foe, V3(0, 0, -1)) or 99
				local dHold = holdF and holdF.Body and biteDepth(me, holdF.Body, sc0, foe, V3(0, 0, -1)) or 99
				T.check(dHit > -0.15 and dHit < 0.6 and dHold < 0.6,
					fmt("bounce timing: %s: the bite's front reaches %.2f studs into the bear's box at the hit (-0.15 .. 0.6), %.2f as it lets go (< 0.6)", look[3], dHit, dHold))
				-- (the approved mock's bitten pet, spec item 05 A: "flashes, is knocked back and rocks") the bear's Hurt pivots on
				-- ITS paw lines (AttackFx.FeetOf of the bear: the old Hurt turned about the middle and dipped into the floor), holds
				-- still through the hit stop with its biter, is knocked back ~0.38, never under the floor, never sliding, and is
				-- back on its spot when the Hurt ends
				local foeFeet = AF.FeetOf(foe)
				local hurt1, heldStop, hurtBodies, deepest, lastHurt = nil, true, {}, 0, nil
				for _, f in ipairs(frames) do
					if f.FoeName == "Hurt" and f.FoeBody then
						hurt1 = hurt1 or f
						if f.T < land + STOP - 2e-3 and (f.FoeP or 1) > 1e-6 then
							heldStop = false
						end
						hurtBodies[#hurtBodies + 1] = { Body = f.FoeBody, T = fmt("%.3f", f.T - land), Tag = "bear Hurt" }
						if foeFeet then
							deepest = max(deepest, -select(2, stand(f.FoeBody, foeFeet)))
						end
						lastHurt = f
					end
				end
				T.check(hitPlayed == true and hurt1 ~= nil and type(foeFeet) == "table" and hurt1.FoeFeet == foeFeet and abs(hurt1.T - land) <= 2 * DT,
					fmt("bounce timing: %s: the bite's Hit flinches the bear on the hit (Hurt from %s s), with the bear's own paw lines (%s)", look[3],
						hurt1 and fmt("%+.3f", hurt1.T - land) or "never", tostring(hurt1 and hurt1.FoeFeet ~= nil)))
				local hSink, hSlide, hAt = 0, 0, ""
				if foeFeet and #hurtBodies > 1 then
					hSink, hSlide, hAt = walkFeet(hurtBodies, foeFeet)
				end
				-- (hc-melee-swoop: by the bite's power, by who bites whom: 1 to 2)
				local power = hurt1 and tonumber(hurt1.FoeAmp) or 1
				T.check(power >= 1 and power <= 2 and heldStop and #hurtBodies > 20 and hSink > -1e-4 and hSlide < 1e-3 and deepest > 0.3 * power and deepest < 0.46 * power,
					fmt("bounce timing: %s: the bear holds through the hit stop (%s), is knocked back %.2f, never under the floor (%.5f), never sliding (%.5f)", look[3],
						tostring(heldStop), deepest, hSink, hSlide), hAt)
				-- (look review r2, major 2 + minor 1: the r2 Hurt was home by the hit + 0.55, about 0.12 s before the mock's; its
				-- end moved from STOP + 0.5 to the mock's STOP + 0.62) and still knocked back like the mock 0.45 s after the stop
				-- (0.38 x Hop x (1 - smooth(0.15 / 0.32)): the r2 bear was 0.05 back there, the mock's 0.21)
				local wHop = (type(foeFeet) == "table" and tonumber(foeFeet.Hop)) or 1
				local late = frameAt(land + STOP + 0.45)
				local lateK = (late and late.FoeName == "Hurt") and PP.Offset("Hurt", late.FoeP, false, late.FoeAmp, late.FoeReach, late.FoeFeet).Z or 0
				-- (look review r3: the mock's evolved victim is knocked back x 0.75 at Hop 0.78)
				local lateWant = 0.38 * power * (1 - (1 - wHop) * 0.25 / 0.22) * (1 - (0.15 / 0.32) ^ 2 * (3 - 2 * 0.15 / 0.32))
				T.check(abs(lateK - lateWant) < 0.03,
					fmt("bounce timing: %s: 0.45 s after the hit stop the bear is still %.3f back (the mock's %.3f +- 0.03)", look[3], lateK, lateWant))
				T.check(lastHurt ~= nil and lastHurt.FoeBody.Position.Magnitude < 0.02 and lastHurt.T >= land + STOP + 0.62 - 2 * DT and lastHurt.T <= land + STOP + 0.62 + 2 * DT,
					fmt("bounce timing: %s: the bear is back on its spot when its Hurt ends at the mock's hit + 0.67 (%.4f off at %s s)", look[3],
						lastHurt and lastHurt.FoeBody.Position.Magnitude or -1, lastHurt and fmt("%+.3f", lastHurt.T - land) or "?"))

				------------------------------------------------------------------ a fighter's bite (its Hit Melee.In before the landing)
				-- (gate review r0, major 2: a player's fighter has no Windup event, so it hopped in from a standstill) the dash
				-- leaves it a FIGHTER_WIND rock back and load first, the run in the rest of Melee.In, the hit still on its time
				frames = {}
				clock = clock + 0.5
				AF.Update(clock)
				local fLand = clock + IN
				T.check(AF.Dash(unit, src, tgt, fLand, clock, { Tempo = 2, Mine = true }) == true, fmt("bounce timing: %s: a fighter's dash is taken", look[3]))
				local fFirst = AF.Pose(unit)
				fFirst = fFirst and { Name = fFirst.Name } -- (AF.Pose's table is reused: read at once)
				local fWind = 0.05 -- (AttackFx FIRST_WIND: a first bite, that nothing foresaw)
				step(fLand + BITE + HOLD + BACK + 0.6)
				local fRun = type(fWind) == "number" and frameAt(fLand - IN + fWind + DT) or nil
				local fp, fRise, fStep = {}, true, 0
				for fi = 2, #frames, 2 do
					local f = frames[fi]
					if f.Body and f.Name == "Windup" then
						fp[#fp + 1] = pitchOfBody(f.Body)
					end
				end
				for i = 2, #fp do
					fRise = fRise and fp[i] >= fp[i - 1] - 1e-6
					fStep = max(fStep, abs(fp[i] - fp[i - 1]))
				end
				T.check(fFirst ~= nil and fFirst.Name == "Windup" and #fp >= 2 and fRise and fRun ~= nil and fRun.Name == "DashIn",
					fmt("bounce timing: %s: a fighter's first bite gathers (%s, %d frames at 60 fps, up to %.1f deg), then dives (%s)", look[3],
						tostring(fFirst and fFirst.Name), #fp, fp[#fp] or -1, tostring(fRun and fRun.Name)))
				local fReach = nil
				for _, f in ipairs(frames) do
					if not fReach and edge and f.Name == "DashIn" and f.Fwd >= edge - 0.01 then
						fReach = f.T
					end
				end
				local fLast = nil
				for _, f in ipairs(frames) do
					if f.Body then
						fLast = f
					end
				end
				T.check(fReach ~= nil and abs(fReach - fLand) <= DT + 1e-6 and AF.Pose(unit) == nil and fLast and fLast.Body.Position.Magnitude < 0.02,
					fmt("bounce timing: %s: the fighter's bite lands on its hit (%.4f s off) and it ends on its spot", look[3], fReach and (fReach - fLand) or 99))
				local fChomp = chompOf(frames, fLand, "DashIn")
				T.check(fChomp ~= nil and abs(fChomp - 0.12) <= DT + 1e-6,
					fmt("bounce timing: %s: the fighter's chomp stays 0.12 s after the hit stop (%s s), no frozen hold before the way home", look[3],
						fChomp and fmt("%.3f", fChomp) or "never upright"))
				-- (look review r2 minors, as for the NPC above) the fighter's nod lasts 2 frames at 60 fps; no level hold
				local fUp, fBack = nil, nil
				for _, f in ipairs(frames) do
					if not fUp and f.T > fLand + STOP and f.Name == "DashIn" and (f.P or 0) >= 1 - 1e-6 then
						fUp = f.T
					end
					if not fBack and f.Name == "DashBack" then
						fBack = f.T
					end
				end
				T.check(fChomp ~= nil and fBack ~= nil and (fUp == nil or fBack - fUp <= DT + 1e-6),
					fmt("bounce timing: %s: ... no level hold after its chomp (upright %s, back %s)", look[3],
						fUp and fmt("%+.3f", fUp - fLand) or "never", fBack and fmt("%+.3f", fBack - fLand) or "never"))
				bodies = {}
				for _, f in ipairs(frames) do
					if f.Body then
						bodies[#bodies + 1] = { Body = f.Body, T = fmt("%.3f", f.T - fLand), Tag = f.Name }
					end
				end
				sink, _, at = walkFeet(bodies, feet)
				T.check(sink > -hover, fmt("bounce timing: %s: the fighter's bite, every frame: no paw in the floor (%.3f under its hover of %.3f)", look[3], -sink, hover), at)

				------------------------------------------------------------------ the fast tempo: 3 bites 0.5 s apart
				frames = {}
				clock = clock + 0.5
				AF.Update(clock)
				local L = { clock + 0.45, clock + 0.95, clock + 1.45 }
				local twistAt, thornAt = nil, nil
				-- the server's order: each bite's Windup 0.45 s before its hit; bite 2's Double strike and bite 3's Thorns
				-- hit arrive with their bites (before the next Windup)
				for i = 1, 3 do
					step(L[i] - 0.45)
					local before = AF.DashState(unit)
					T.check(AF.Dash(unit, src, tgt, L[i], clock, { Tempo = 0.5 }) == true and (i == 1 or before == "in"),
						fmt("bounce timing: %s: fast bite %d taken%s", look[3], i, i > 1 and " (still in: no trip home)" or ""))
					step(L[i])
					if i == 2 then
						twistAt = AF.DashTwist(unit, "Double", clock)
					elseif i == 3 then
						thornAt = AF.DashTwist(unit, "Thorns", clock)
					end
				end
				local bkF = L[3] + BELOW
				step(bkF + BACK + 0.6)
				T.check(type(twistAt) == "number" and abs(twistAt - (L[2] + STOP + PP.DOUBLE_DUR * PP.DOUBLE_BITE)) < 1e-6,
					fmt("bounce timing: %s: DashTwist Double: the second chomp bites at the hit + 0.14 (%s)", look[3], tostring(twistAt and (twistAt - L[2]))))
				T.check(type(thornAt) == "number" and abs(thornAt - L[3]) < 1e-6, fmt("bounce timing: %s: DashTwist Thorns: the bolt lands on the bite", look[3]))
				local hitsOk, hitsAt = true, {}
				for i = 1, 3 do
					local onFace = frameAt(L[i] + 0.004)
					local before = frameAt(L[i] - 0.03)
					hitsAt[i] = fmt("%s %.2f/%.2f", tostring(onFace and onFace.Name), onFace and onFace.Fwd or -1, before and before.Fwd or -1)
					hitsOk = hitsOk and onFace ~= nil and edge ~= nil and abs(onFace.Fwd - edge) < 0.02 and before ~= nil and before.Fwd < edge - 0.05
				end
				T.check(hitsOk, fmt("bounce timing: %s: fast tempo: each bite lands on the face on its hit's time, coming in from behind it (%s)", look[3], table.concat(hitsAt, ", ")))
				local nearestIn = huge
				for _, f in ipairs(frames) do
					if f.T > L[1] + 0.2 and f.T < L[3] then
						nearestIn = min(nearestIn, f.Fwd)
					end
				end
				T.check(edge ~= nil and nearestIn > edge - 1.3 / sc - PP.THORN_BACK - 0.05, fmt("bounce timing: %s: no trip home between bites (closest to home %.2f of %.2f: it draws back 1.3 studs)", look[3], nearestIn, edge or -1))
				-- (review minor: "fast-tempo bite 1 rebounds at hit + 0.15", the approved mock's; it left at hit + 0.20, Melee.In
				-- before the next hit) the next bite's rebound leaves the face as soon as the mouth is done: bite 1's chomp
				-- (squeezed to 0.10 s after the hit stop: hit + 0.15), bite 2's Double strike second chomp (0.15 s: hit + 0.20);
				-- the chomp ends level where the rebound starts (no pop: under 2 deg between the two frames)
				local function rebound(after)
					for i, f in ipairs(frames) do
						if i > 1 and f.T > after + 1e-6 and f.Name == "DashBite" and frames[i - 1].Name ~= "DashBite" then
							local a, b = frames[i - 1].Body, f.Body
							return f.T, (a and b) and abs(pitchOfBody(b) - pitchOfBody(a)) or 99
						end
					end
					return nil, 99
				end
				local rb2, pop2 = rebound(L[1])
				local rb3, pop3 = rebound(L[2])
				T.check(rb2 ~= nil and abs(rb2 - (L[1] + 0.15)) <= DT + 1e-6 and pop2 < 2,
					fmt("bounce timing: %s: fast tempo: bite 2's rebound leaves at hit 1 + 0.15 (%s, a %.1f deg step)", look[3], rb2 and fmt("+%.3f", rb2 - L[1]) or "none", pop2))
				T.check(rb3 ~= nil and abs(rb3 - (L[2] + STOP + PP.DOUBLE_DUR)) <= DT + 1e-6 and pop3 < 2,
					fmt("bounce timing: %s: fast tempo: after the Double strike's second chomp, bite 3's rebound leaves at hit 2 + 0.20 (%s, a %.1f deg step)", look[3],
						rb3 and fmt("+%.3f", rb3 - L[2]) or "none", pop3))
				-- the second chomp's bite at DashTwist's time
				local dLo, dT = huge, nil
				for _, f in ipairs(frames) do
					if f.Name == "DashDouble" and f.Body then
						local pc = math.deg(math.asin(math.max(-1, math.min(1, f.Body.LookVector.Y))))
						if f.T > L[2] + STOP + 0.05 and pc < dLo then
							dLo, dT = pc, f.T
						end
					end
				end
				T.check(dT ~= nil and abs(dT - twistAt) <= 2 * DT + 1e-6, fmt("bounce timing: %s: the Double strike's second bite lands on DashTwist's time (%.3f s off)", look[3], dT and (dT - twistAt) or 99))
				local sawThorns, sawReady, away = false, false, 0
				for _, f in ipairs(frames) do
					if f.T > L[3] and f.T < bkF then
						sawThorns = sawThorns or f.Name == "DashThorns"
						sawReady = sawReady or f.Name == "DashReady"
						if edge then
							away = max(away, edge - f.Fwd)
						end
					end
				end
				T.check(sawThorns and sawReady and abs(away - min(PP.THORN_BACK, edge / 2)) < 0.1,
					fmt("bounce timing: %s: on Thorns it flutters away (%.2f studs) and hangs there until the last bite + FlurryBelow", look[3], away))
				local pre, post = frameAt(bkF - 0.01), frameAt(bkF + 0.02)
				T.check(pre and pre.Name ~= "DashBack" and post and post.Name == "DashBack",
					fmt("bounce timing: %s: home from the last bite + FlurryBelow (%s then %s)", look[3], tostring(pre and pre.Name), tostring(post and post.Name)))
				local lastF = nil
				for _, f in ipairs(frames) do
					if f.Body then
						lastF = f
					end
				end
				T.check(AF.Pose(unit) == nil and lastF and lastF.Body.Position.Magnitude < 0.02,
					fmt("bounce timing: %s: fast tempo: the pose over, the pet exactly on its spot (%.4f)", look[3], lastF and lastF.Body.Position.Magnitude or -1))
				bodies = {}
				for _, f in ipairs(frames) do
					if f.Body then
						bodies[#bodies + 1] = { Body = f.Body, T = fmt("%.3f", f.T - L[1]), Tag = f.Name }
					end
				end
				sink, _, at = walkFeet(bodies, feet)
				T.check(sink > -hover, fmt("bounce timing: %s: fast tempo, every frame: no paw in the floor (%.3f under its hover of %.3f)", look[3], -sink, hover), at)
				clock = clock + 1
				AF.Update(clock)
			end
			-------------------------------------------------------------------------- the bitten pet re-hit (fast tempo)
			-- (the approved mock's fast lane: bites 0.5 s apart, the Double strike's 2nd hit 0.14 s after the 1st; the r2 look
			-- sheet: each new Hurt crossfaded from the knocked-back bear to a fresh one on its spot, pulling it 0.12 (the
			-- Double) and 0.16 (the next bite) toward its biter, then knocking it back again) drawn as BattleController draws
			-- it (a replaced pose lerps from the old over AttackFx.CROSSFADE): at the Double's hit (its old reaction still
			-- flying back) the bear is not pulled toward its biter (<= 0.03), at the next bite's (its old reaction already on
			-- its way home) by no more than the mock's own dip there (0.078: <= 0.08); never under the floor; home after.
			-- Measured over the crossfade (AttackFx.CROSSFADE from the hit) on the knock-back itself, like the mock's x: each
			-- drawn pose's own move (PetPoses.Offset) lerped with BattleController's blend. The first red run read the
			-- paw-line midpoint and then the root: both also swing with the rock about the paws (Down x sin(pitch): 1.9 x
			-- sin 3 deg = 0.1 for an evolved bear rocking nose down onto its front paws), which the mock's drawing has too
			local CROSS = tonumber(AF.CROSSFADE) or 0.12
			local function knockOf(ps)
				if type(ps) ~= "table" or type(ps.Name) ~= "string" then
					return 0
				end
				local function own(q)
					return PP.Offset(q.Name, q.P, q.Ranged, q.Amp, q.Reach, q.Feet).Z - (tonumber(q.Forward) or 0)
				end
				local k = own(ps)
				local blend = tonumber(ps.Blend) or 1
				if type(ps.Prev) == "table" and type(ps.Prev.Name) == "string" and blend < 1 then
					k = own(ps.Prev) + (k - own(ps.Prev)) * max(0, blend)
				end
				return k
			end
			local function drawnOf(ps)
				local b = bodyOf(PP, ps)
				local blend = ps and tonumber(ps.Blend) or 1
				if b and type(ps.Prev) == "table" and blend < 1 then
					local pb = bodyOf(PP, ps.Prev)
					if pb then
						b = pb:Lerp(b, max(0, blend))
					end
				end
				return b
			end
			local me2 = petAt(PB, PC, "aurora_fox", true, holder, V3(300, G + 1.5, 0))
			local bear = petAt(PB, PC, "sunbeam_bear", true, holder, V3(300, G + 1.5, -14))
			if T.check(me2 ~= nil and bear ~= nil, "bounce timing: (setup) re-hit: an evolved Aurora Fox and an evolved Sunbeam Bear build") then
				local bf = AF.FeetOf(bear)
				local src2 = { Unit = 590, Model = me2, Pos = V3(300, G + 1.5, 0) }
				local tgt2 = { Unit = 1590, Model = bear, Pos = V3(300, G + 1.5, -14) }
				local h0 = clock + 0.2
				local hits = { h0, h0 + 0.14, h0 + 0.5 }
				local rows, joltOf = {}, nil
				local function stepTo(to)
					while clock + DT <= to + 1e-9 do
						clock = clock + DT
						AF.Update(clock)
						local ps = AF.Pose(tgt2.Unit)
						local b = drawnOf(ps)
						if b then
							rows[#rows + 1] = { T = clock, Body = b, Knock = knockOf(ps) }
							joltOf = joltOf or (ps.Name == "Hurt" and tonumber(ps.Amp)) or nil
						else
							rows[#rows + 1] = { T = clock, Body = nil, Knock = 0 }
						end
					end
				end
				for _, h in ipairs(hits) do
					stepTo(h)
					AF.Play({ Attack = "Melee", Element = "Flame", Rarity = "Common", Stage = 0, Mine = false, From = src2, To = tgt2,
						Ground = G, Now = clock, DueAt = h, Dashed = true })
				end
				stepTo(hits[3] + 0.9)
				local function dropAt(h)
					local k0, lo = nil, huge
					for _, r in ipairs(rows) do
						if r.T <= h + 1e-6 then
							k0 = r.Knock
						elseif r.T <= h + CROSS + 1e-6 then
							lo = min(lo, r.Knock)
						end
					end
					return k0 or 0, (k0 or 0) - lo
				end
				local kD, dD = dropAt(hits[2])
				-- (hc-melee-swoop: a bite's knock-back has the power of who bites whom, AttackFx K.JOLT: the mock's curve, that much larger)
				local power = joltOf or 1
				local kB, dB = dropAt(hits[3])
				-- (look review r2, major 1: the Double strike's own re-hit is no full bite: it is BattleController.HitTwist's
				-- half-power DoubleHit, checked through the real BattleController in client_feel_bounce_battle; this one is a
				-- second full bite 0.14 s on, e.g. a second biter.) (look review r2, major 2: the hits now ADD like the mock's,
				-- motion_pitch.enemy_new, and the earlier ones go on home through a new hit's stop; the old bound "<= 0.08, the
				-- mock's own 0.078" was the mock's dip for ITS fast lane, not for these three hits) the knock-back and the dip
				-- over the crossfade window at each re-hit are the mock's own for these same hits (its x at the build's
				-- evolved weight 0.78), within 0.015
				local function mockX(t)
					local s = 0
					for _, h in ipairs(hits) do
						local v = t - h - STOP
						if v > 0 and v < 0.62 then
							local o = 1 - math.min(1, v / 0.14)
							local hm = math.max(0, math.min(1, (v - 0.30) / 0.32))
							s = s + 0.38 * 0.75 * power * (1 - o * o * o) * (1 - hm * hm * (3 - 2 * hm)) -- (look review r3: the mock's x 0.75)
						end
					end
					return s
				end
				local function mockDip(h)
					local lo = huge
					for i = 1, 144 do
						lo = min(lo, mockX(h + i / 1200))
					end
					return mockX(h), mockX(h) - lo
				end
				local mkD, mdD = mockDip(hits[2])
				local mkB, mdB = mockDip(hits[3])
				T.check(power >= 1 and power <= 2 and abs(kD - mkD) < 0.03 and dD <= mdD + 0.015 and abs(kB - mkB) < 0.03 and dB <= mdB + 0.015,
					fmt("bounce timing: re-hit: the knocked-back bear is not pulled toward its biter: a 2nd bite 0.14 s on (%.3f back, the mock's %.3f) dips %.3f (the mock's %.3f), the next bite's (%.3f back, the mock's %.3f) %.3f (the mock's %.3f; +0.015)",
						kD, mkD, dD, mdD, kB, mkB, dB, mdB))
				local bodies = {}
				for _, r in ipairs(rows) do
					if r.Body then
						bodies[#bodies + 1] = { Body = r.Body, T = fmt("%.3f", r.T - h0), Tag = "re-hit Hurt" }
					end
				end
				local rs, rsl, rat = walkFeet(bodies, bf)
				local last = rows[#rows]
				T.check(#bodies > 60 and rs > -2e-3 and rsl < 1e-3 and (last.Body == nil or last.Body.Position.Magnitude < 1e-3),
					fmt("bounce timing: re-hit: no paw under the floor (%.5f; the 0.12 s crossfade lerps two paw-pivoted poses: within 0.002), no slide (%.5f), home on its spot after",
						rs, rsl), rat)
				-------------------------------------------------------------------- the fast tempo's bites stack (review r2)
				-- (look review r2, major 2: "at fast tempo the bitten pet never stays knocked back": the r2 Hurt was home by the
				-- hit + 0.55, so before bites 2 and 3 the bear stood 0.04 back (the mock's 0.16) and hopped home toward the fox's
				-- incoming hop-bite) bites 0.5 s apart on the evolved bear, each played as hitPlay plays a bite: just before bites
				-- 2 and 3 it is still knocked back like the mock (its x: 0.285 x (1 - smooth(0.15 / 0.32)) = 0.15 at 0.45 s after
				-- the stop, +- 0.03), the earlier reaction plays on through the new bite's hit stop (no freeze of the whole bear:
				-- the mock adds each hit), and after the last bite it is home by the hit + 0.67 (+ 2 frames), not before + 0.62
				local src3 = { Unit = 592, Model = me2, Pos = V3(300, G + 1.5, 0) }
				local tgt3 = { Unit = 1592, Model = bear, Pos = V3(300, G + 1.5, -14) }
				local f0 = clock + 0.2
				local fh = { f0, f0 + 0.5, f0 + 1.0 }
				local frows = {}
				local function fstep(to)
					while clock + DT <= to + 1e-9 do
						clock = clock + DT
						AF.Update(clock)
						local ps = AF.Pose(tgt3.Unit)
						frows[#frows + 1] = { T = clock, Knock = knockOf(ps), Body = drawnOf(ps) }
					end
				end
				for _, h in ipairs(fh) do
					fstep(h)
					AF.Play({ Attack = "Melee", Element = "Flame", Rarity = "Common", Stage = 1, Mine = false, From = src3, To = tgt3,
						Ground = G, Now = clock, DueAt = h, Dashed = true })
				end
				fstep(fh[3] + 0.9)
				local function knockAt(t)
					local best, bd = 0, huge
					for _, r in ipairs(frows) do
						if abs(r.T - t) < bd then
							best, bd = r.Knock, abs(r.T - t)
						end
					end
					return best
				end
				local want = 0.38 * 0.75 * power * (1 - (0.15 / 0.32) ^ 2 * (3 - 2 * 0.15 / 0.32)) -- (look review r3: the mock's x 0.75)
				local k2, k3 = knockAt(fh[2] - DT), knockAt(fh[3] - DT)
				-- through bite 3's hit stop the earlier reaction goes on home (the mock: 0.16 -> 0.09), never frozen
				local kS0, kS1 = knockAt(fh[3] + 1e-3), knockAt(fh[3] + STOP - 1e-3)
				local homeAt, outLate = nil, 0
				for _, r in ipairs(frows) do
					if r.T > fh[3] + 0.3 then
						if r.T >= fh[3] + 0.62 - 1e-6 and r.T <= fh[3] + 0.63 then
							outLate = max(outLate, r.Knock)
						end
						if not homeAt and abs(r.Knock) < 1e-4 then
							homeAt = r.T
						end
					end
				end
				T.check(abs(k2 - want) < 0.03 and abs(k3 - want) < 0.03 and kS0 - kS1 > 0.02,
					fmt("bounce timing: fast tempo: the bear is still knocked back before bites 2 and 3 (%.3f / %.3f, the mock's %.3f +- 0.03); through bite 3's hit stop the earlier reaction plays on home (%.3f -> %.3f)",
						k2, k3, want, kS0, kS1))
				T.check(homeAt ~= nil and homeAt >= fh[3] + 0.66 - 1e-6 and homeAt <= fh[3] + 0.67 + 2 * DT and outLate > 1e-3,
					fmt("bounce timing: fast tempo: home after the last bite at the mock's hit + 0.67 (at %s; %.4f back at + 0.62)",
						homeAt and fmt("%+.3f", homeAt - fh[3]) or "never", outLate))
				local fb = {}
				for _, r in ipairs(frows) do
					if r.Body then
						fb[#fb + 1] = { Body = r.Body, T = fmt("%.3f", r.T - f0), Tag = "fast Hurt" }
					end
				end
				local fs, fsl, fat = walkFeet(fb, bf)
				T.check(#fb > 100 and fs > -2e-3 and fsl < 1e-3,
					fmt("bounce timing: fast tempo: the stacked reaction never puts a paw under the floor (%.5f), never slides (%.5f)", fs, fsl), fat)
			end
		end)
		AF.ClearAll()
		AF._Deps({ MeshLibrary = false })
		AF.SetQuality(nil)
		pcall(holder.Destroy, holder)
		T.check(ok, "bounce timing: no error", tostring(err))
	end)

	----------------------------------------------------------------------------------------------
	-- (hc-melee-swoop; it was the hops' landing dust) the gust of a take-off: the air a dive pushes off, once a dive, on the floor under the
	-- pet; none in a flurry (it stays at the face), none on the way home; pooled kits; none on Low
	S.client_feel_swoop_gust = guarded("client_feel_swoop_gust", function()
		local AF = moduleAt(ROOTS.client .. "/Controllers/AttackFx")
		local PP = moduleAt(ROOTS.shared .. "/PetPoses")
		local PB = moduleAt(ROOTS.shared .. "/PetBuilder")
		local PC = moduleAt(ROOTS.shared .. "/PetCatalog")
		local TI = moduleAt(ROOTS.shared .. "/TextureIds")
		if not T.check(AF ~= nil and PP ~= nil and PB ~= nil and PC ~= nil and type(TI) == "table" and type(AF.Dash) == "function",
			"swoop gust: AttackFx, PetPoses, PetBuilder, PetCatalog, TextureIds load") then
			return
		end
		AF.ClearAll()
		AF._Deps({ MeshLibrary = fakeMeshLibrary() })
		AF.SetQuality("High")
		local cb = workspace:FindFirstChild("ClientBattle")
		if not cb then
			cb = Instance.new("Folder")
			cb.Name = "ClientBattle"
			cb.Parent = workspace
		end
		local holder = Instance.new("Folder")
		holder.Name = "SmokeBounceDust"
		holder.Parent = cb
		local clock = 9000
		local DT = 1 / 120
		AF.Update(clock)
		local dustTex = "rbxassetid://" .. tostring(TI.fx_dust)
		-- where every dust host is now (a pooled emitter kit with the fx_dust sheet)
		local function dustHosts()
			local folder = type(AF.Folder) == "function" and AF.Folder() or nil
			local out = {}
			if folder then
				for _, d in ipairs(folder:GetChildren()) do
					local em = d:IsA("BasePart") and d:FindFirstChildOfClass("ParticleEmitter") or nil
					if em and em.Texture == dustTex then
						out[#out + 1] = d.Position
					end
				end
			end
			return out
		end
		local function nearest(hosts, p)
			local best = huge
			for _, q in ipairs(hosts or {}) do
				best = min(best, (q - p).Magnitude)
			end
			return best
		end
		local function kicks()
			local s = AF.Stats()
			return tonumber(s.DustKicks) or 0, tonumber(s.Dusts) or 0
		end
		local ok, err = pcall(function()
			-- one run: an NPC's bites (hits at `hits`, Windup 0.45 s ahead), twists on their hits; -> every frame
			local function run(id, evolved, x, hits, tempo, twists, opts)
				local me = petAt(PB, PC, id, evolved, holder, V3(x, G + 1.5, 0))
				local foe = petAt(PB, PC, "biscuit_bear", false, holder, V3(x, G + 1.5, -14))
				local feet = me and AF.FeetOf(me)
				if not (me and foe and feet) then
					return nil
				end
				local sc = tonumber(me:GetAttribute("PB_Scale")) or 1
				local unit = 700 + x
				local src = { Unit = unit, Model = me, Pos = V3(x, G + 1.5, 0) }
				local tgt = { Unit = unit + 1, Model = foe, Pos = V3(x, G + 1.5, -14) }
				local t0 = clock
				local frames = {}
				local nextHit, twisted = 1, {}
				local k0 = kicks()
				local edge = nil
				while clock < t0 + hits[#hits] + 1.6 do
					clock = clock + DT
					local t = clock - t0
					local h = hits[nextHit]
					if h and t >= h - 0.45 - 1e-9 then
						local o = { Tempo = tempo }
						for kk, vv in pairs(opts or {}) do
							o[kk] = vv
						end
						AF.Dash(unit, src, tgt, t0 + h, clock, o)
						nextHit = nextHit + 1
						local _, d = AF.DashState(unit)
						edge = edge or (type(d) == "table" and d.Reach) or nil
					end
					for i, hh in ipairs(hits) do
						if not twisted[i] and t >= hh - 1e-9 then
							twisted[i] = true
							if twists and twists[i] then
								AF.DashTwist(unit, twists[i], clock)
							end
						end
					end
					AF.Update(clock)
					local ps = AF.Pose(unit)
					local b = bodyOf(PP, ps)
					local kNow = kicks()
					local hgt = b and stand(b, feet) or 0
					local prevK = (#frames > 0) and frames[#frames].Kick or 0
					frames[#frames + 1] = { T = t, H = hgt, Name = ps and ps.Name, Kick = kNow - k0, Hosts = (kNow - k0 > prevK) and dustHosts() or nil }
				end
				return frames, feet, sc, edge, me
			end
			-- the frames where the dust count went up
			local function kickFrames(frames)
				local out, last = {}, 0
				for i, f in ipairs(frames) do
					if f.Kick > last then
						for _ = 1, f.Kick - last do
							out[#out + 1] = i
						end
						last = f.Kick
					end
				end
				return out
			end
			local function list(frames, idx)
				local t = {}
				for _, i in ipairs(idx) do
					t[#t + 1] = fmt("%.3f %s", frames[i].T, tostring(frames[i].Name))
				end
				return table.concat(t, ", ")
			end

			-- one bite, base Maple Fox: one gust, as it sets off, on the floor under it
			local frames, feet, sc, edge = run("maple_fox", false, 40, { 0.6 }, 2, nil, nil)
			if not T.check(frames ~= nil and edge ~= nil, "swoop gust: (setup) a Maple Fox's bite runs") then
				return
			end
			local kf = kickFrames(frames)
			T.check(#kf == 1 and frames[kf[1]].Name == "DashIn" and abs(frames[kf[1]].T - (0.6 - IN)) <= 0.03, "swoop gust: one bite, one gust, as the dive sets off", list(frames, kf))
			local d = kf[1] and nearest(frames[kf[1]].Hosts, V3(40, G + 1.5 - feet.Down * sc, 0)) or huge
			T.check(d <= 0.05, fmt("swoop gust: ... on the floor under the pet's place (%.3f off)", d))
			local _, live = kicks()
			T.check(live == 0, fmt("swoop gust: ... its kit is back in the pool afterwards (%d live)", live))

			-- the fast tempo, evolved Aurora Fox: it dives once and stays
			local f2 = run("aurora_fox", true, 80, { 0.6, 1.1, 1.6 }, 0.5, { [2] = "Double", [3] = "Thorns" }, nil)
			T.check(f2 ~= nil and #kickFrames(f2) == 1, "swoop gust: fast tempo: one gust for the one dive", f2 and list(f2, kickFrames(f2)) or "no run")

			-- Low graphics (the battle's Low flag, or the quality): the motion runs, no dust
			local before = kicks()
			local f3 = run("maple_fox", false, 120, { 0.6 }, 2, nil, { Low = true })
			AF.SetQuality("Low")
			local f4 = run("maple_fox", false, 160, { 0.6 }, 2, nil, nil)
			AF.SetQuality("High")
			T.check(f3 ~= nil and f4 ~= nil and kicks() == before, fmt("swoop gust: Low: no puff (%d)", kicks() - before))
		end)
		AF.ClearAll()
		AF._Deps({ MeshLibrary = false })
		AF.SetQuality(nil)
		pcall(holder.Destroy, holder)
		T.check(ok, "swoop gust: no error", tostring(err))
	end)

	----------------------------------------------------------------------------------------------
	-- BattleController + a real BattleSim (smoke_feel_dash's driver): the bear's bite batch carries a Double strike and a
	-- Thorns hit
	----------------------------------------------------------------------------------------------
	S.client_feel_bounce_battle = guarded("client_feel_bounce_battle", function()
		local BC = moduleAt(ROOTS.client .. "/Controllers/BattleController")
		local AF = moduleAt(ROOTS.client .. "/Controllers/AttackFx")
		local BS = moduleAt(ROOTS.shared .. "/BattleSim")
		local BCat = moduleAt(ROOTS.shared .. "/BattleCatalog")
		if not T.check(BC ~= nil and AF ~= nil and BS ~= nil and BCat ~= nil and type(AF.DashTwist) == "function" and BC._St ~= nil,
			"bounce battle: BattleController, AttackFx (DashTwist), BattleSim, BattleCatalog load") then
			return
		end
		AF.SetQuality("High")
		local keepSo = BCat.Damage.Standoff
		BCat.Damage.Standoff = 8
		local me = LocalPlayer.UserId
		local id = "bounce_" .. tostring(math.random(100000, 999999))
		local sim = BS.new({ Mode = "Duel", Seed = 13, Id = id, Zone = { X = 60, Z = 60 }, TimeLimit = 120,
			Teams = { { Owner = me, Side = 1, Pets = { { Key = "puddle_frog", PetId = "puddle_frog", Level = 20, Tier = "Normal", Slot = 1 } }, Auto = false },
				{ Owner = "npc", Side = 2, Npc = true, Specials = false, Pets = { { Key = "biscuit_bear", Level = 18, NoSpecial = true, Slot = 1 } } } } })
		if not T.check(sim ~= nil, "bounce battle: (setup) a Duel: my standing frog vs an NPC bear") then
			BCat.Damage.Standoff = keepSo
			return
		end
		local tm = sim.teams[1]
		local f = tm.fighter
		f.x, f.z, f.px, f.pz = 0, -8, 0, -8
		f.maxHp, f.hp = 1e9, 1e9
		tm.wantX, tm.wantZ = 0, -8
		tm.elementReadyAt = huge
		tm.noEngage = true
		local foe = nil
		for _, u in ipairs(sim.units) do
			if u.side == 2 then
				foe = u
				u.x, u.z, u.px, u.pz = 0, 14, 0, 14
				u.maxHp, u.hp = 1e9, 1e9
			end
		end
		local p = sim:Describe()
		p.BattleId = id
		p.Zone = { CFrame = CFrame.new(0, 200, 0), Size = V3(p.Zone.X, 30, p.Zone.Z), X = p.Zone.X, Z = p.Zone.Z }
		p.Names = { [tostring(me)] = LocalPlayer.Name }
		p.Side, p.Spectator, p.T = 1, false, sim:Time()
		local team = sim:TeamOf(me)
		if team then
			p.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed,
				Cooldowns = { Element = team.Cooldowns.Element, Dash = team.Cooldowns.Dash, Swap = team.Cooldowns.Swap, Buff = {} } }
		end
		LocalPlayer:SetAttribute("InBattle", id)
		KC.toClient("BattleState", "Start", p, id)
		local last = {}
		local twists, plays, feetSeen, posesSeen = {}, {}, false, {}
		local realTwist, realPlay = AF.DashTwist, AF.Play
		-- (gate review r0 minor: "On Thorns it flashes") BattleController's hit flash on the Thorns hit's victim, the biter
		local Fx = BC._Fx
		local realFlash = Fx and Fx.Flash
		local flashes = {}
		if Fx and realFlash then
			Fx.Flash = function(u, color, dur)
				flashes[#flashes + 1] = { Id = type(u) == "table" and u.id or nil, At = os.clock() }
				return realFlash(u, color, dur)
			end
		end
		AF.DashTwist = function(unit, kind, now)
			local r = realTwist(unit, kind, now)
			twists[#twists + 1] = { Unit = unit, Kind = kind, Result = r, At = os.clock() }
			return r
		end
		AF.Play = function(ctx)
			local c = { Twist = ctx.Twist, DueAt = ctx.DueAt, Attack = ctx.Attack, At = os.clock() }
			c.Result = realPlay(ctx)
			plays[#plays + 1] = c
			return c.Result
		end
		local injected, bites = false, 0
		-- (look review r2, major 1) my frog, the Double strike's victim: its drawn knock-back / lift every sub-step
		local PPb = moduleAt(ROOTS.shared .. "/PetPoses")
		local PBb = moduleAt(ROOTS.shared .. "/PetBuilder")
		local frogRows = {}
		-- (look review r3, major) each of the bear's dashes: where it lands (its LandAt on the render clock)
		local lands, dashSeen = {}, {}
		local function frogSample()
			local ps = AF.Pose(f.id)
			local k, y, list = 0, 0, nil
			if PPb and type(ps) == "table" and type(ps.Name) == "string" then
				local o = PPb.Offset(ps.Name, ps.P, ps.Ranged, ps.Amp, ps.Reach, ps.Feet)
				k, y = o.Z - (tonumber(ps.Forward) or 0), o.Y
				local blend = tonumber(ps.Blend) or 1
				if type(ps.Prev) == "table" and type(ps.Prev.Name) == "string" and blend < 1 then
					local q = ps.Prev
					local o2 = PPb.Offset(q.Name, q.P, q.Ranged, q.Amp, q.Reach, q.Feet)
					k = o2.Z - (tonumber(q.Forward) or 0) + (k - (o2.Z - (tonumber(q.Forward) or 0))) * max(0, blend)
					y = o2.Y + (y - o2.Y) * max(0, blend)
				end
				list = (ps.Name == "Hurt" and type(ps.Reach) == "table") and ps.Reach or nil
			end
			-- (look review r3 minor) what BattleController draws (its crossfaded body) against AttackFx's own pose body
			local srcZ, drawnZ = nil, nil
			local Bf = BC._St.battle
			local fu = Bf and Bf.units and Bf.units[f.id]
			if fu and typeof(fu.poseBody) == "CFrame" then
				drawnZ = fu.poseBody.Position.Z
			end
			if PBb and type(ps) == "table" and type(ps.Name) == "string" and not (type(ps.Prev) == "table" and (tonumber(ps.Blend) or 1) < 1) then
				local okB, cf = pcall(PBb.PoseBody, { Pose = { Name = ps.Name, P = ps.P, Ranged = ps.Ranged, Amp = ps.Amp, Reach = ps.Reach, Feet = ps.Feet } })
				srcZ = (okB and typeof(cf) == "CFrame") and cf.Position.Z - (tonumber(ps.Forward) or 0) or nil
			end
			frogRows[#frogRows + 1] = { T = os.clock(), Name = ps and ps.Name or nil, Knock = k, Y = y, Hits = list, SrcZ = srcZ, DrawnZ = drawnZ,
				Src = fu and fu.poseSrc or nil }
		end
		-- (look review r3, major) the bear's first bite winds up on the step 4.8, where the old r1(t + 0.45) rounded down
		-- (the review: every step from 4.7 s to 7.9 s): it walks in held until then
		local released = false
		local ok, err = pcall(function()
			for _ = 1, 260 do
				f.nextAttack = huge
				tm.wantX, tm.wantZ = 0, -8
				f.meter = 0
				if not released then
					foe.nextAttack = huge
					if sim:Time() >= 4.7 - 1e-6 then
						foe.nextAttack, released = sim:Time(), true
					end
				end
				local evs = sim:Step(0.1)
				for i = #evs, 1, -1 do
					local ev = evs[i]
					if bites < 2 and ev.type == "Hit" and ev.from == foe.id and ev.to == f.id and not ev.double and not ev.thorns then
						-- the server's shapes right after the bite (BattleSim applyDamage: a Double strike's extra Hit; a Thorns
						-- Hit back from the shield wearer): the 1st bite rolls a Double strike, the 2nd lands on Thorns
						bites = bites + 1
						if bites == 1 then
							table.insert(evs, i + 1, { type = "Hit", from = foe.id, to = f.id, amount = 1, double = true })
						else
							table.insert(evs, i + 1, { type = "Hit", from = f.id, to = foe.id, amount = 1, thorns = true })
							injected = true
						end
						break
					end
				end
				if #evs > 0 then
					KC.toClient("BattleState", "Events", evs, id)
				end
				local snap = sim:SnapshotDelta(last)
				snap.BattleId = id
				KC.toClient("BattleState", "Snapshot", snap, id)
				for _ = 1, 3 do
					Mock.Step(0.1 / 3)
					frogSample()
					local _, dInfo = AF.DashState(foe.id)
					if type(dInfo) == "table" and type(dInfo.LandAt) == "number" and not dashSeen[dInfo] then
						dashSeen[dInfo] = true
						lands[#lands + 1] = dInfo.LandAt
					end
					local B = BC._St.battle
					local u = B and B.units and B.units[foe.id]
					local ps = AF.Pose(foe.id)
					if ps and ps.Name then
						posesSeen[ps.Name] = true
						if u and u.poseCur and type(u.poseCur.Feet) == "table" and (ps.Name == "DashIn" or ps.Name == "DashBack") then
							feetSeen = true
						end
					end
				end
				if injected and #twists >= 2 and posesSeen.DashThorns and AF.DashState(foe.id) == "out" then
					break
				end
			end
		end)
		AF.DashTwist, AF.Play = realTwist, realPlay
		KC.toClient("BattleState", "End", { BattleId = id, Mode = "Duel", Outcome = "Left", Won = false, Spectator = false, Reason = "Left" }, id)
		LocalPlayer:SetAttribute("InBattle", nil)
		KC.advance(15)
		Mock.Step(0.1)
		if not T.check(ok, "bounce battle: no error", tostring(err)) then
			if Fx and realFlash then
				Fx.Flash = realFlash
			end
			BCat.Damage.Standoff = keepSo
			return
		end

		-- my fighter's bite on a Thorns shield (gate review r0 minor): its Hit dashes it Melee.In before the landing, so the
		-- Thorns hit back (same batch) must wait for the prick: the biter's flash and the number land with the bite, not 0.3 s early
		local fFlash, fLand = nil, nil
		local npcFlashes = flashes
		local okF, errF = pcall(function()
			local id2 = "bounce_f_" .. tostring(math.random(100000, 999999))
			local sim2 = BS.new({ Mode = "Duel", Seed = 13, Id = id2, Zone = { X = 60, Z = 60 }, TimeLimit = 120,
				Teams = { { Owner = me, Side = 1, Pets = { { Key = "storm_tabby", PetId = "storm_tabby", Level = 20, Tier = "Normal", Slot = 1 } }, Auto = false },
					{ Owner = "npc", Side = 2, Npc = true, Specials = false, Pets = { { Key = "biscuit_bear", Level = 18, NoSpecial = true, Slot = 1 } } } } })
			local tm2 = sim2.teams[1]
			local f2 = tm2.fighter
			f2.x, f2.z, f2.px, f2.pz = 0, -8, 0, -8
			f2.maxHp, f2.hp = 1e9, 1e9
			tm2.wantX, tm2.wantZ = 0, -8
			tm2.elementReadyAt = huge
			local foe2 = nil
			for _, u in ipairs(sim2.units) do
				if u.side == 2 then
					foe2 = u
					u.x, u.z, u.px, u.pz = 0, 14, 0, 14
					u.maxHp, u.hp = 1e9, 1e9
				end
			end
			local p2 = sim2:Describe()
			p2.BattleId = id2
			p2.Zone = { CFrame = CFrame.new(0, 200, 0), Size = V3(p2.Zone.X, 30, p2.Zone.Z), X = p2.Zone.X, Z = p2.Zone.Z }
			p2.Names = { [tostring(me)] = LocalPlayer.Name }
			p2.Side, p2.Spectator, p2.T = 1, false, sim2:Time()
			local team2 = sim2:TeamOf(me)
			if team2 then
				p2.Team = { Fighter = team2.Fighter, Bench = team2.Bench, Lives = team2.Lives, Speed = team2.Speed,
					Cooldowns = { Element = team2.Cooldowns.Element, Dash = team2.Cooldowns.Dash, Swap = team2.Cooldowns.Swap, Buff = {} } }
			end
			LocalPlayer:SetAttribute("InBattle", id2)
			KC.toClient("BattleState", "Start", p2, id2)
			local last2, pricked, injAt = {}, false, nil
			flashes = {}
			for _ = 1, 120 do
				foe2.nextAttack = huge
				f2.meter = 0
				local evs = sim2:Step(0.1)
				for i = #evs, 1, -1 do
					local ev = evs[i]
					if not pricked and ev.type == "Hit" and ev.from == f2.id and ev.to == foe2.id and not ev.double and not ev.thorns then
						table.insert(evs, i + 1, { type = "Hit", from = foe2.id, to = f2.id, amount = 1, dmg = 1, thorns = true })
						pricked = true
						break
					end
				end
				if #evs > 0 then
					KC.toClient("BattleState", "Events", evs, id2)
				end
				if pricked and not injAt then
					injAt = os.clock()
					local _, info = AF.DashState(f2.id)
					fLand = type(info) == "table" and info.LandAt or nil
				end
				local snap = sim2:SnapshotDelta(last2)
				snap.BattleId = id2
				KC.toClient("BattleState", "Snapshot", snap, id2)
				for _ = 1, 3 do
					Mock.Step(0.1 / 3)
				end
				if pricked and os.clock() > injAt + 1 then
					break
				end
			end
			for _, fl in ipairs(flashes) do
				if fl.Id == f2.id and injAt and fl.At >= injAt - 1e-6 and not fFlash then
					fFlash = fl.At
				end
			end
			KC.toClient("BattleState", "End", { BattleId = id2, Mode = "Duel", Outcome = "Left", Won = false, Spectator = false, Reason = "Left" }, id2)
			LocalPlayer:SetAttribute("InBattle", nil)
			KC.advance(15)
			Mock.Step(0.1)
		end)
		if Fx and realFlash then
			Fx.Flash = realFlash
		end
		BCat.Damage.Standoff = keepSo
		T.check(okF, "bounce battle: (fighter on Thorns) no error", tostring(errF))
		T.check(fLand ~= nil and fFlash ~= nil and abs(fFlash - fLand) <= 0.06,
			fmt("bounce battle: my fighter's bite on a Thorns shield flashes it on the prick, with its bite (flash %s vs bite %s: %s s off)",
				tostring(fFlash), tostring(fLand), (fFlash and fLand) and fmt("%.3f", fFlash - fLand) or "?"))
		T.check(injected, "bounce battle: (setup) the bear bit my frog twice: a Double strike with the 1st bite, a Thorns hit with the 2nd")
		local dbl, thr = nil, nil
		for _, t in ipairs(twists) do
			if t.Unit == foe.id and t.Kind == "Double" then
				dbl = t
			elseif t.Unit == foe.id and t.Kind == "Thorns" then
				thr = t
			end
		end
		T.check(dbl ~= nil and type(dbl.Result) == "number" and thr ~= nil and type(thr.Result) == "number",
			fmt("bounce battle: the Hit twists reach AttackFx.DashTwist for the dashing bear (Double %s, Thorns %s)", tostring(dbl and dbl.Result), tostring(thr and thr.Result)))
		local dPlay, tPlay = nil, nil
		for _, c in ipairs(plays) do
			if c.Twist == "DoubleHit" then
				dPlay = c
			elseif c.Twist == "Thorns" then
				tPlay = c
			end
		end
		T.check(dPlay ~= nil and dbl ~= nil and type(dbl.Result) == "number" and abs(dPlay.DueAt - dbl.Result) < 1e-6,
			fmt("bounce battle: the DoubleHit sparks are due on the second chomp (due %s vs %s)", tostring(dPlay and dPlay.DueAt), tostring(dbl and dbl.Result)))
		-- (look review r2, major 1: "the Double strike's second jolt on the bitten pet never plays in the game": HitTwist
		-- played the DoubleHit with From = the victim and no To, so AttackFx scheduled no Hurt; the r2 evidence faked it with
		-- a full Melee hit) through the real BattleController: on the second chomp my frog, the victim, re-hit at half power
		-- (the mock's 1.64 hit, enemy_new power 0.5): its Hurt lists a 0.5 hit, it is not pulled toward the bear (its
		-- knock-back never drops at the re-hit), the half hit stacks on top (~0.38 -> ~0.57: + 0.10 at least) with a second
		-- jolt after its hit stop
		local dAt = dbl and type(dbl.Result) == "number" and dbl.Result or nil
		local k0, kTop, yTop, minK, half = nil, 0, 0, huge, false
		for _, r in ipairs(frogRows) do
			if dAt and r.T <= dAt + 1e-6 then
				k0 = r.Knock
			elseif dAt and r.T <= dAt + STOP + 0.3 then
				kTop = max(kTop, r.Knock)
				if r.T <= dAt + STOP + 0.12 then -- (the re-hit and its jolt: the bite's own way home starts later)
					minK = min(minK, r.Knock)
					if r.T > dAt + STOP then
						yTop = max(yTop, r.Y)
					end
				end
				for _, h in ipairs(r.Hits or {}) do
					half = half or (type(h) == "table" and abs((tonumber(h.Power) or 0) - 0.5) < 1e-6)
				end
			end
		end
		T.check(dAt ~= nil and k0 ~= nil and k0 > 0.2 and half and minK > k0 - 0.03 and kTop > k0 + 0.1 and yTop > 0.025,
			fmt("bounce battle: the Double strike re-hits my frog (its victim) at half power on the second chomp: a 0.5 hit listed (%s), %.3f back before, never pulled in (%.3f), stacks to %.3f (+%.3f >= 0.10), a second jolt %.3f (> 0.025)",
				tostring(half), k0 or -1, minK, kTop, kTop - (k0 or 0), yTop))
		-- (look review r3, major: "about half of an NPC's bites land and chomp 0.10 s before their Hit plays": the Windup's
		-- `at` was r1(t + 0.45), the hit lands on the step t + 0.5) through the real BattleSim and BattleController: each of
		-- the bear's dashes lands on the frame its bite's Hit plays on my frog (its hit flash), within a 30 fps frame
		local landOk, landTxt = #lands >= 2, {}
		for _, la in ipairs(lands) do
			local fl = nil
			for _, x in ipairs(npcFlashes) do
				if x.Id == f.id and x.At >= la - 0.15 and (not fl or x.At < fl) then
					fl = x.At
				end
			end
			local off = fl and (fl - la) or nil
			landTxt[#landTxt + 1] = off and fmt("%+.3f", off) or "no flash"
			if not off or abs(off) > 0.034 then
				landOk = false
			end
		end
		T.check(landOk, fmt("bounce battle: each of the NPC bear's dashes lands on the frame its bite's Hit plays (%d dashes; the hit flash vs the landing: %s s)",
			#lands, table.concat(landTxt, ", ")))
		-- (look review r3 minor: "the first bite's snap is drawn softer than the mock": BattleController crossfaded its pose
		-- source idle -> AttackFx over CROSSFADE 0.12 s from the hit, so the knock-back drawn at hit + 0.07 was 0.069 of
		-- AttackFx's 0.106; a re-hit played in full) each bite's knock-back on my frog is drawn at full strength once its
		-- hit stop is over: BattleController's body is AttackFx's within 8 % from the stop to hit + 0.12
		local snapOk, snapTxt = #lands >= 2, {}
		for bi, la in ipairs(lands) do
			local hf = nil
			for _, x in ipairs(npcFlashes) do
				if x.Id == f.id and x.At >= la - 0.15 and (not hf or x.At < hf) then
					hf = x.At
				end
			end
			-- (BattleController draws its units before its Atk.Update moves AttackFx's clock on: a frame's drawn body is
			-- AttackFx's pose of the frame before, so each drawn row is read against the row before it)
			local worst, n, from = huge, 0, "?"
			for ri = 2, #frogRows do
				local q, r = frogRows[ri - 1], frogRows[ri]
				if hf and r.T <= hf + 1e-6 then
					from = tostring(r.Src)
				elseif hf and q.T >= hf + STOP + 0.005 and q.T <= hf + 0.12 and q.SrcZ and r.DrawnZ and q.SrcZ > 0.03 then
					n = n + 1
					worst = min(worst, r.DrawnZ / q.SrcZ)
				end
			end
			snapTxt[#snapTxt + 1] = fmt("bite %d (from %s): %d frames, the least %.2f", bi, from, n, worst < huge and worst or -1)
			if not hf or n < 1 or worst < 0.92 then
				snapOk = false
			end
		end
		T.check(snapOk, fmt("bounce battle: each bite's knock-back on my frog is drawn in full after its hit stop (drawn / AttackFx's: %s; >= 0.92)", table.concat(snapTxt, "; ")))
		T.check(tPlay ~= nil and thr ~= nil and type(thr.Result) == "number" and abs(tPlay.DueAt - thr.Result) < 1e-6,
			fmt("bounce battle: the Thorns bolt is due on the bite (due %s vs %s)", tostring(tPlay and tPlay.DueAt), tostring(thr and thr.Result)))
		T.check(posesSeen.DashDouble == true and posesSeen.DashThorns == true, "bounce battle: the bear plays DashDouble and DashThorns")
		local bFlash = nil
		for _, fl in ipairs(npcFlashes) do
			if fl.Id == foe.id and thr and type(thr.Result) == "number" and (not bFlash or abs(fl.At - thr.Result) < abs(bFlash - thr.Result)) then
				bFlash = fl.At
			end
		end
		T.check(bFlash ~= nil and abs(bFlash - thr.Result) <= 0.06,
			fmt("bounce battle: the NPC bear flashes on its Thorns prick (the hit flash on the Thorns victim, %s s off the prick)", bFlash and fmt("%.3f", bFlash - thr.Result) or "none"))
		T.check(feetSeen, "bounce battle: the bear's drawn pose carries its model's Feet (PoseBody pivots about its paws)")
	end)

	return S
end

if CONTEXT == "server" then
	return serverScenarios()
end
return clientScenarios()
