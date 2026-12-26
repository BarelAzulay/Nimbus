-- smoke_hc_lagpad.lua: the held-calls lane `hc-lagpad` (owner decision 59, .superpowers/held-calls/WAVE_hc-lagpad.md): an
-- obby checkpoint pad crossed while the server sees nothing of the player (a short stall of the connection) still counts
-- on the player's own trail. Before it the finish answered "Checkpoint 2 first!" to an honest player. Server world,
-- booted; courses with fixed seeds (never os.time) and every other phase of the 4 Hz look, so no run is red by chance.
-- The first, third, fourth and sixth scenario call MatchService's own look at a player (processPlayerPlaying, found through the
-- upvalues of StartMatch) on courses built by CourseBuilder, the clock set by hand: thousands of cases in seconds. The
-- second and fifth play real matches in the worker loop.
--
--   hc_lag_pads          an honest walker (run + every dash, the course's own steps, cannons at their charge and flight
--                        time) on the centre line and cutting every corner, all five levels, 16 courses, every
--                        pad; the server sees them stand still for 0.5 / 1.0 / 1.25 / 1.5 / 2 / 3 s, the stall centred
--                        just before, on and just after the pad: the pad counts. Also: the same after standing still for
--                        5 s first, and when the server sees the catch-up as a quick slide or a burst, not as one jump
--   hc_lag_runs          a whole run on every level with a stall over a pad and one over the last pad and the finish:
--                        wins on arrival, no refusal in the log, no "Checkpoint n first!" toast
--   hc_lag_not_early     walkers who are seen all the time and pause (0.4 - 4 s) at their steps, cannon pads included: no pad
--                        counts before they are at it (a pause is not a stall; a cannon's flight is not a way over a pad)
--   hc_lag_attacks       what a teleporting client may try. Green before this lane and after it: the finish from the
--                        start; from a pad over the next one (one or several) after standing 0.3 / 1 / 3.5 / 30 s; quick
--                        hops around a pad; pads out of order; a standing jump farther than a real speed allows. And the
--                        best run the new rule allows (stand, jump over the pad, again) is slower than touching pad after
--                        pad, which was always possible
--   hc_lag_server_moves  the server's own moves over a pad (void rescue, revive, respawn, the park on the finish) give
--                        nothing but the team's checkpoint, and a stall right after one still counts; the TEAM's
--                        checkpoint does not move by a pad nobody was seen on
--   hc_lag_touch         a touch on the finish looks at the trail too, and a client can send as many touches as it likes: at
--                        most one between two looks of the server runs the whole test over the course's steps (counted, not
--                        timed). The touch that ends a stall gives the last pad at once, and touches that began up to 11
--                        frames too early for a real speed still have it by the next look; a look in the middle of
--                        the catch-up does not put the touch off, and a jump too fast is not given by the test left over. A pad whose part is gone is
--                        not given
-- Plain Lua 5.1 syntax only.

local K = _G.K
if not K or not K.startMatch then
	return {} -- the client half: nothing here
end
local T = K.T
local guarded = K.guarded
local fmt = string.format
local config, advance, waitFor = K.config, K.advance, K.waitFor
local hum, root = K.hum, K.root
local S = {}

local ALLOWED = { "finish refused", "fast finish" } -- the guard's own log lines
local DT = 1 / 30
local ROOT = 3 -- a standing root over the floor

-- fixed courses: the generator's own seeds, three a level; the fourth Medium one has a cannon whose flight passes close
-- under a later stage (a pad is given there to a rider who only waited 3.7 s on the cannon, if a pause is taken for a stall)
local SEEDS = {
	Easy = { 1767412041, 1767512078, 1767612115 },
	Medium = { 1767412041, 1767712152, 1767812189, 1769813001 },
	Hard = { 1767412041, 1767512078, 1767712152 },
	Extreme = { 1767412041, 1767612115, 1767812189 },
	Saint = { 1767412041, 1767512078, 1767712152 },
}

----------------------------------------------------------------------------------------------------
-- a course with a chosen seed
----------------------------------------------------------------------------------------------------
local function launch(id, seed, players)
	local CB = K.mod("CourseBuilder")
	local real = CB.GenerateLayout
	CB.GenerateLayout = function(level)
		return real(level, seed)
	end
	local ok, m = pcall(K.startMatch, id, players)
	CB.GenerateLayout = real
	return ok and m or nil
end

-- the course's hazards and token watchers are not what this file checks (and most of a run's real time): off
local function playing(m)
	if not m or not K.toPlaying(m) then
		return false
	end
	for _, name in ipairs({ "StopHazards", "StopTokens" }) do
		if type(m[name]) == "function" then
			pcall(m[name])
			m[name] = nil
		end
	end
	return true
end

local function trailOf(m, p)
	return m.Recs[p] and m.Recs[p].Checkpoint or -1
end

local function padTop(part)
	return part.Position + Vector3.new(0, part.Size.Y / 2 + 3.5, 0)
end

-- inside the trail's window of a pad (12 studs past its edge, 2 below, 20 above)?
local function atPad(m, k, pos)
	local part = m.Course.Checkpoints[k].Part
	local rel = part.CFrame:PointToObjectSpace(pos)
	local hs = part.Size / 2
	return math.abs(rel.X) <= hs.X + 12 and math.abs(rel.Z) <= hs.Z + 12 and rel.Y >= -(hs.Y + 2) and rel.Y <= hs.Y + 20
end

local function refusals(mark, player)
	local n = 0
	for i = mark + 1, #Mock.Output do
		local o = Mock.Output[i]
		if o.kind == "warn" and o.text:find("finish refused", 1, true) and o.text:find(player.Name, 1, true) then
			n = n + 1
		end
	end
	return n
end

----------------------------------------------------------------------------------------------------
-- the honest walker
----------------------------------------------------------------------------------------------------
-- one point a step: its middle, or (cut) the spot of its top nearest to the straight line between the points before and
-- after it, again and again: the inside of every corner
local function routeOf(layout, cut)
	local CL = K.mod("CourseLayout")
	local steps = layout.Steps
	local pts = {}
	for i, s in ipairs(steps) do
		pts[i] = { x = s.Pos.X, z = s.Pos.Z, y = s.Pos.Y + ROOT }
	end
	for i, s in ipairs(steps) do
		local h = s.Hazard
		if s.Kind == "CannonPad" and h and pts[i + 1] then
			pts[i].x, pts[i].z, pts[i].fixed = h.Pos.X, h.Pos.Z, true
			pts[i + 1].x, pts[i + 1].z, pts[i + 1].fixed, pts[i + 1].fly = h.Target.X, h.Target.Z, true, h.FlightTime
		end
	end
	if cut then
		for _ = 1, 30 do
			for i = 2, #pts - 1 do
				local p, s = pts[i], steps[i]
				if not p.fixed then
					local ax, az = CL.ToLocal(s, pts[i - 1].x, pts[i - 1].z)
					local bx, bz = CL.ToLocal(s, pts[i + 1].x, pts[i + 1].z)
					local dx, dz = bx - ax, bz - az
					local t = math.max(0, math.min(1, -(ax * dx + az * dz) / math.max(1e-6, dx * dx + dz * dz)))
					local hx, hz = s.Size.X / 2, s.Size.Z / 2
					p.x, p.z = CL.ToWorld(s, math.max(-hx, math.min(hx, ax + dx * t)), math.max(-hz, math.min(hz, az + dz * t)))
				end
			end
		end
	end
	return pts
end

-- the walk as positions DT apart (origin-relative): run, a dash of DashDuration every DashCooldown from the first moment,
-- stamina ignored (nobody is faster); a cannon: 0.35 s on its pad, then its arc in FlightTime. frame.leg = the step it goes to
local function walkOf(layout, cut)
	local ph = config().Physics
	local pts = routeOf(layout, cut)
	local out = {}
	local x, y, z = pts[1].x, pts[1].y, pts[1].z
	local sinceDash = 1e9
	local i = 2
	local function put(leg)
		out[#out + 1] = { pos = Vector3.new(x, y, z), leg = leg }
	end
	put(2)
	while i <= #pts do
		local p = pts[i]
		if p.fly then
			for _ = 1, 11 do
				put(i)
			end
			local x0, y0, z0 = x, y, z
			local n = math.max(1, math.floor(p.fly / DT + 0.5))
			local vy = (p.y - y0) / p.fly + ph.Gravity * p.fly / 2
			for k = 1, n do
				local t = p.fly * k / n
				x, y, z = x0 + (p.x - x0) * k / n, y0 + vy * t - 0.5 * ph.Gravity * t * t, z0 + (p.z - z0) * k / n
				put(i)
			end
			x, y, z = p.x, p.y, p.z
			sinceDash = sinceDash + p.fly
			i = i + 1
		else
			if sinceDash >= ph.DashCooldown then
				sinceDash = 0
			end
			local left = (sinceDash < ph.DashDuration - 1e-9 and ph.DashSpeed or ph.RunSpeed) * DT
			while left > 0 and i <= #pts and not pts[i].fly do
				local q = pts[i]
				local dx, dz = q.x - x, q.z - z
				local d = math.sqrt(dx * dx + dz * dz)
				if d <= left then
					x, y, z = q.x, q.y, q.z
					left = left - d
					i = i + 1
				else
					x, y, z = x + dx / d * left, y + (q.y - y) * left / d, z + dz / d * left
					left = 0
				end
			end
			sinceDash = sinceDash + DT
			put(math.min(i, #pts))
		end
	end
	return out
end

-- the frames of a walk inside pad k's window on the walk's way over that pad: first, last
local function crossing(m, walk, k)
	local idx = m.Layout.Checkpoints[k]
	local from, to, run = nil, nil, nil
	for f = 1, #walk + 1 do
		local w = walk[f]
		if w and w.leg >= idx - 1 and w.leg <= idx + 2 and atPad(m, k, m.Origin + w.pos) then
			run = run or f
			if not from or f - run > to - from then
				from, to = run, f
			end
		else
			run = nil
		end
	end
	return from, to
end

----------------------------------------------------------------------------------------------------
-- the server's own look, by hand
----------------------------------------------------------------------------------------------------
local EVERY = 8 -- frames between two looks: the worker's 0.25 s wait at 30 steps a second

-- a local of MatchService by its name (found through the upvalues of StartMatch)
local function insideOf(wanted)
	local seen = {}
	local function dig(fn, depth)
		if type(fn) ~= "function" or seen[fn] or depth > 6 then
			return nil
		end
		seen[fn] = true
		local inner = {}
		for i = 1, 80 do
			local name, v = debug.getupvalue(fn, i)
			if name == nil then
				break
			elseif name == wanted then
				return v
			end
			inner[#inner + 1] = v
		end
		for _, v in ipairs(inner) do
			local found = dig(v, depth + 1)
			if found then
				return found
			end
		end
		return nil
	end
	return dig(K.MS().StartMatch, 0)
end

-- fn(courses, watch) with every fixed course built, nothing else running; courses = { { id, seed, m }, ... }, m = a match
-- table with what a look needs (the clock floor 0: only the trail keeps a player from the finish; the team has every pad, so
-- only the player's own trail moves). watch(m, trail, phase) -> see(pos, frames), trail(): one player, a fresh trail
local function onCourses(name, fn)
	if not K.needBoot() then
		return
	end
	local look = insideOf("processPlayerPlaying")
	if not T.check(type(look) == "function", name .. ": the server's look at a player is found") then
		return
	end
	local CB = K.mod("CourseBuilder")
	local p = K.freshPlayers(1, "Look")[1]
	hum(p).FloorMaterial = Enum.Material.Plastic -- on their feet: no ground ray through every part of the world a look
	local folder = Instance.new("Folder")
	folder.Name = "LagCourses"
	folder.Parent = game:GetService("Workspace")
	local now = Mock.Clock.now
	local courses = {}
	for i, diff in ipairs(config().Difficulties) do
		for n, seed in ipairs(SEEDS[diff.Id]) do
			local layout = CB.GenerateLayout(diff.Id, seed)
			local origin = Vector3.new(20000 + i * 1000, 800, n * 1000)
			local info = CB.Build(layout, origin, folder)
			local pads = #layout.Checkpoints
			courses[#courses + 1] = {
				id = diff.Id,
				seed = seed,
				n = n,
				m = {
					Id = 0,
					DifficultyId = diff.Id,
					Difficulty = diff,
					State = "Playing",
					Players = { p },
					Alive = {},
					Tokens = {},
					Finished = {},
					Recs = {},
					Origin = origin,
					Layout = layout,
					Course = info,
					Checkpoint = pads,
					MaxCheckpoint = pads,
					TotalCheckpoints = pads,
					FinishCount = 0,
					LastStateAt = 0,
					MinSeconds = 0,
				},
			}
		end
	end
	local function watch(m, trail, phase)
		local w = { f = phase or 0, looks = 0 }
		m.Recs = { [p] = { Conns = {}, Checkpoint = trail } }
		m.Finished = {}
		m.StartedAt = now
		function w.trail()
			return m.Recs[p].Checkpoint
		end
		function w.see(pos, frames)
			for _ = 1, frames or 1 do
				w.f = w.f + 1
				if w.f % EVERY == 0 then
					Mock.Clock.now = now + 1000 + w.f * DT
					root(p).CFrame = CFrame.new(pos)
					look(m, p)
					w.looks = w.looks + 1
				end
			end
		end
		function w.finished()
			return m.Finished[p] == true
		end
		return w
	end
	local ok, err = pcall(fn, courses, watch)
	Mock.Clock.now = now
	folder:Destroy()
	K.removePlayers({ p })
	T.check(ok, name .. ": ran to its end", tostring(err))
	K.flushErrors(name)
	K.flushWarnings(name, ALLOWED)
end

-- a case: { walk, f0, f1 = the stall's first and last frame, catch = frames the server needs to show the rest of the way after
-- the stall ("slide": straight, else the way itself, sped up) } -> the place the server sees at frame f
local function placeOf(c, f)
	local walk = c.walk
	local at = walk[math.max(1, math.min(f, #walk))].pos
	if f < c.f0 then
		return at
	elseif f <= c.f1 then
		return walk[c.f0].pos
	elseif c.catch and f <= c.f1 + c.catch then
		local s = (f - c.f1) / c.catch
		if c.slide then
			return walk[c.f0].pos:Lerp(at, s)
		end
		return walk[math.min(#walk, math.floor(c.f0 + (f - c.f0) * s))].pos
	end
	return at
end

local function levels()
	return config().Difficulties
end

local function endAll(groups)
	for _, g in ipairs(groups) do
		K.endAllMatches(g.players)
		K.removePlayers(g.players)
	end
end

-- five matches at once (one a level) on each level's seed number `n`, `count` players each
local function openAll(n, count, name)
	local all, groups = {}, {}
	for _, diff in ipairs(levels()) do
		local players = K.freshPlayers(count, name)
		local seed = SEEDS[diff.Id][n]
		all[#all + 1] = { m = launch(diff.Id, seed, players), players = players, id = diff.Id, seed = seed }
	end
	for _, g in ipairs(all) do
		if T.check(playing(g.m) and g.m.Seed == g.seed, fmt("%s: %s seed %d reaches Playing", name, g.id, g.seed)) then
			groups[#groups + 1] = g
		else
			endAll({ g })
		end
	end
	return groups
end

local STALLS = { 0.5, 1.0, 1.25, 1.5, 2.0, 3.0 }
local PLACES = { "before", "on", "after" }

S.hc_lag_pads = guarded("hc_lag_pads", function()
	onCourses("hc_lag_pads", function(courses, watch)
		local tallies = {}
		for i, secs in ipairs(STALLS) do
			tallies[i] = T.tally(fmt("lag pads: a pad crossed during a stall of %.2f s counts (before, on and after it; centre line and cutting corners; every pad of 16 courses on five levels)", secs))
		end
		local stood = T.tally("lag pads: ... and when the player stood still for 5 s before the stall (1.5 and 2 s) began")
		local slid = T.tally("lag pads: ... and when the server sees the catch-up after 2 s as a slide or a burst of a quarter of a second")
		for _, course in ipairs(courses) do
			local m = course.m
			for _, line in ipairs({ "centre", "corner" }) do
				local walk = walkOf(m.Layout, line == "corner")
				for k = 1, m.MaxCheckpoint do
					local first, last = crossing(m, walk, k)
					local function case(tally, secs, place, opts)
						if not first then
							tally:case(false, fmt("%s %d pad %d: the walk never crosses it", course.id, course.seed, k))
							return
						end
						local mid = (place == "before" and first) or (place == "after" and last) or (first + last) / 2
						local c = { walk = walk, catch = opts and opts.catch, slide = opts and opts.slide }
						c.f0 = math.max(1, math.floor(mid - secs * 15 + 0.5))
						c.f1 = c.f0 + math.floor(secs * 30 + 0.5) - 1
						for phase = k % 2, 7, 2 do
							local w = watch(m, k - 1, phase)
							if opts and opts.stand then
								w.see(m.Origin + walk[c.f0].pos, 150)
							end
							for f = math.max(1, c.f0 - (opts and opts.stand and 0 or 20)), math.max(c.f1, last) + 28 do
								w.see(m.Origin + placeOf(c, f))
								if w.trail() >= k then
									break
								end
							end
							tally:case(w.trail() >= k, fmt("%s %d, %s line, pad %d, %s, look phase %d: trail %d", course.id, course.seed, line, k, place, phase, w.trail()))
						end
					end
					for i, secs in ipairs(STALLS) do
						for _, place in ipairs(PLACES) do
							case(tallies[i], secs, place)
						end
					end
					case(stood, 1.5, "on", { stand = true })
					case(stood, 2.0, "on", { stand = true })
					case(slid, 2.0, "on", { catch = 8, slide = true })
					case(slid, 2.0, "on", { catch = 8 })
				end
			end
		end
		for _, t in ipairs(tallies) do
			t:report(fmt("%d cases", t.n))
			T.info(fmt("%s: %d of %d lost (%.1f %%)", t.name:match("stall of [%d%.]+ s"), t.bad, t.n, 100 * t.bad / t.n))
		end
		stood:report(fmt("%d cases", stood.n))
		slid:report(fmt("%d cases", slid.n))
	end)
end)

----------------------------------------------------------------------------------------------------
S.hc_lag_runs = guarded("hc_lag_runs", function()
	if not K.needBoot() then
		return
	end
	local wins = T.tally("lag runs: a whole honest run with a 1.5 s stall over a pad, and one over the last pad and the finish, wins on arrival on every level")
	local quiet = T.tally("lag runs: ... with no refusal in the log and no 'Checkpoint n first!' toast")
	local groups = openAll(1, 1, "Run")
	local jobs = {}
	for _, group in ipairs(groups) do
		local m, p = group.m, group.players[1]
		local walk = walkOf(m.Layout, true)
		local a1, a2 = crossing(m, walk, 2)
		local b1 = crossing(m, walk, m.MaxCheckpoint)
		local mid = math.floor((a1 + a2) / 2)
		-- the second stall ends with them on the finish pad
		hum(p).FloorMaterial = Enum.Material.Plastic -- (as above: no ground ray a look)
		jobs[#jobs + 1] = { m = m, p = p, walk = walk, id = group.id, stalls = { { mid - 22, mid + 22 }, { b1 - 6, #walk } }, f = 1, out = #Mock.Output, mark = K.logSize() }
	end
	local left = #jobs
	while left > 0 do
		left = 0
		for _, j in ipairs(jobs) do
			if j.m.Finished[j.p] and not j.trail then
				j.trail, j.secs = trailOf(j.m, j.p), Mock.Clock.now - j.m.StartedAt -- (their match ends while the others walk on)
			end
			if j.f <= #j.walk + 18 and not j.trail then
				left = left + 1
				local f = math.min(j.f, #j.walk)
				for _, s in ipairs(j.stalls) do
					if j.f >= s[1] and j.f <= s[2] then
						f = s[1]
					end
				end
				Mock.Teleport(j.p, j.m.Origin + j.walk[f].pos)
				if j.f == j.stalls[2][2] + 1 then
					Mock.Touch(j.m.Course.Finish, root(j.p)) -- their feet on the finish, before the next look
				end
				j.f = j.f + 1
			end
		end
		advance(DT)
	end
	for _, j in ipairs(jobs) do
		wins:case(j.trail == j.m.MaxCheckpoint,
			fmt("%s: finished %s (the walk is %.1f s), trail %d of %d", j.id, j.secs and fmt("%.1f s after the start", j.secs) or "never", #j.walk * DT, j.trail or trailOf(j.m, j.p), j.m.MaxCheckpoint))
		local toasts = 0
		for _, e in ipairs(K.remotesFor("Notify", j.p.UserId, j.mark)) do
			if tostring(e.args[1]):find("first!", 1, true) then
				toasts = toasts + 1
			end
		end
		quiet:case(refusals(j.out, j.p) == 0 and toasts == 0, fmt("%s: %d refusal lines, %d toasts", j.id, refusals(j.out, j.p), toasts))
	end
	wins:report()
	quiet:report()
	endAll(groups)
	K.flushErrors("hc_lag_runs")
	K.flushWarnings("hc_lag_runs", ALLOWED)
end)

----------------------------------------------------------------------------------------------------
S.hc_lag_not_early = guarded("hc_lag_not_early", function()
	onCourses("hc_lag_not_early", function(courses, watch)
		local early = T.tally("lag pauses: a walker the server sees all the time, pausing 0.4 to 4 s at their steps, gets no pad before they are at it")
		local whole = T.tally("lag pauses: ... and has every pad at the end")
		local cannons = 0
		for _, course in ipairs(courses) do
			local m = course.m
			for _, line in ipairs({ "centre", "corner" }) do
				local walk = walkOf(m.Layout, line == "corner")
				for phase = 0, 7, 2 do
					local w = watch(m, 0, phase)
					local been, looks, said = 0, 0, false
					local function see(pos, frames)
						for _ = 1, frames do
							-- (the walker's own account, at the same moments as the server's looks)
							if (w.f + 1) % EVERY == 0 and been < m.MaxCheckpoint and atPad(m, been + 1, pos) then
								been = been + 1
							end
							w.see(pos)
							if w.looks ~= looks then
								looks = w.looks
								if w.trail() > been and not said then
									said = true
									early:case(false, fmt("%s %d, %s line: pad %d given after %.1f s", course.id, course.seed, line, w.trail(), w.f * DT))
								end
							end
						end
					end
					for f, at in ipairs(walk) do
						see(m.Origin + at.pos, 1)
						if f > 1 and at.leg ~= walk[f - 1].leg then
							local cannon = m.Layout.Steps[at.leg - 1].Kind == "CannonPad"
							cannons = cannons + (cannon and 1 or 0)
							-- (fixed, not random) at every third step, and at every cannon pad
							if cannon or (at.leg + phase / 2) % 3 == 0 then
								see(m.Origin + at.pos, 12 + (at.leg * 37 + phase * 11) % 108)
							end
						end
					end
					see(m.Origin + walk[#walk].pos, 9)
					early:case(not said, course.id)
					whole:case(w.trail() == m.MaxCheckpoint, fmt("%s %d: trail %d of %d", course.id, course.seed, w.trail(), m.MaxCheckpoint))
				end
			end
		end
		early:report(fmt("%d walks", whole.n))
		whole:report()
		T.check(cannons >= 40, "lag pauses: (the walks fly at least 40 cannons)", tostring(cannons))
	end)
end)

----------------------------------------------------------------------------------------------------
S.hc_lag_attacks = guarded("hc_lag_attacks", function()
	onCourses("hc_lag_attacks", function(courses, watch)
		local ph = config().Physics
		local pace = ((ph.DashCooldown - ph.DashDuration) * ph.RunSpeed + ph.DashDuration * ph.DashSpeed) / ph.DashCooldown
		local dash = (ph.DashSpeed - ph.RunSpeed) * ph.DashDuration
		local straight = T.tally("lag attacks: standing on the start for 0.3 / 1 / 3.5 / 30 s, then a teleport onto the finish: no pad, no finish, on every level")
		local over = T.tally("lag attacks: from a pad (standing 0.3 / 1 / 3.5 / 30 s) onto the pad after the next one: the pad between is still missing")
		local far = T.tally("lag attacks: ... and over two or three pads at once: the first of them is still missing")
		local quick = T.tally("lag attacks: standing 0.3 / 0.6 s, then a jump over a pad farther than a real speed allows: the pad does not count")
		local waited = T.tally("lag attacks: ... nor after standing 5 s where they landed (the time counts to the moment they are seen there)")
		local hops = T.tally("lag attacks: quick hops (25 studs a look, no standing) around a pad, 45 studs to its side: the pad does not count")
		local order = T.tally("lag attacks: pads 3, 4 ... taken with pad 2 missing, standing 3.5 s and jumping between them: the trail stays at 1")
		-- the best use of the rule: stand just before a pad's window for as long as a real run over it takes, jump just past it,
		-- and so on. Touching pad after pad (one look each, possible since C22) has the whole trail sooner on every course
		local slower = T.tally("lag attacks: the quickest stand-and-jump run over every pad has its trail later than a pad-by-pad teleport run, or never")
		local least = math.huge
		for _, course in ipairs(courses) do
			local m = course.m
			local steps, pads = m.Layout.Steps, m.Layout.Checkpoints
			local function spot(k)
				return k < 1 and m.Course.StartCFrame.Position or padTop(k > m.MaxCheckpoint and m.Course.Finish or m.Course.Checkpoints[k].Part)
			end
			local function stepSpot(i)
				return m.Origin + steps[math.max(1, math.min(#steps, i))].Pos + Vector3.new(0, ROOT, 0)
			end
			local function attack(tally, trail, stand, from, to, text, after)
				for phase = 0, 7, 2 do
					local w = watch(m, trail, phase)
					w.see(from, math.floor(stand * 30 + 0.5))
					w.see(to, 24)
					tally:case(w.trail() == trail and not w.finished(), fmt("%s %d %s, standing %.1f s: trail %d -> %d", course.id, course.seed, text, stand, trail, w.trail()))
					if after then
						w.see(to, 150)
						w.see(to + Vector3.new(0, 0, 2), 24)
						after:case(w.trail() == trail, fmt("%s %d %s: trail %d -> %d", course.id, course.seed, text, trail, w.trail()))
					end
				end
			end
			for _, stand in ipairs({ 0.3, 1.0, 3.5, 30 }) do
				attack(straight, 0, stand, spot(0), spot(m.MaxCheckpoint + 1), "start to finish")
				for k = 1, m.MaxCheckpoint - 1 do
					attack(over, k - 1, stand, spot(k - 1), spot(k + 1), fmt("pad %d to pad %d", k - 1, k + 1))
					for j = k + 2, math.min(k + 3, m.MaxCheckpoint) do
						attack(far, k - 1, stand, spot(k - 1), spot(j), fmt("pad %d to pad %d", k - 1, j))
					end
				end
			end
			-- the last pad, from the one before it straight onto the finish: a run over it takes longer than this
			for _, stand in ipairs({ 0.3, 1.0 }) do
				attack(over, m.MaxCheckpoint - 1, stand, spot(m.MaxCheckpoint - 1), spot(m.MaxCheckpoint + 1), "the pad before the last to the finish")
			end
			for k = 1, m.MaxCheckpoint do
				local a, b = stepSpot(pads[k] - 2), stepSpot(pads[k] + 2)
				if pads[k] + 2 <= #steps and not atPad(m, k, a) and not atPad(m, k, b) then
					-- farther than anybody runs in that time and the two looks around it
					for _, stand in ipairs({ 0.3, 0.6 }) do
						if K.planar(a, b) > pace * 1.2 * (stand + 0.55) + dash + 2 then
							attack(quick, k - 1, stand, a, b, fmt("over pad %d, %.0f studs", k, K.planar(a, b)), waited)
						end
					end
					local part = m.Course.Checkpoints[k].Part
					local side = part.CFrame.RightVector * (part.Size.X / 2 + 45) + Vector3.new(0, 4, 0)
					local corners = { a, a + side, b + side, b }
					local places, clear = { a }, true
					for c = 2, 4 do
						local parts = math.max(1, math.ceil((corners[c] - corners[c - 1]).Magnitude / 25))
						for i = 1, parts do
							local at = corners[c - 1]:Lerp(corners[c], i / parts)
							places[#places + 1] = at
							clear = clear and not atPad(m, k, at)
						end
					end
					if clear then -- (a way round that cuts the pad's own window is not a way round)
						local w = watch(m, k - 1, k % EVERY)
						for _, at in ipairs(places) do
							w.see(at, EVERY)
						end
						hops:case(w.trail() == k - 1, fmt("%s %d pad %d: trail %d", course.id, course.seed, k, w.trail()))
					end
				end
			end
			for k = 3, m.MaxCheckpoint - 1 do
				attack(order, 1, 3.5, spot(k), stepSpot(pads[k + 1] + 1), fmt("pad %d and over pad %d, pad 2 missing", k, k + 1))
			end
			local walk = walkOf(m.Layout, false)
			local function quickest(run)
				local w = watch(m, 0, 0)
				for k = 1, m.MaxCheckpoint do
					run(w, k)
				end
				return w.trail() == m.MaxCheckpoint and w.f * DT or nil
			end
			local jump = quickest(function(w, k)
				local first, last = crossing(m, walk, k)
				local before, after = m.Origin + walk[math.max(1, first - 1)].pos, m.Origin + walk[math.min(#walk, last + 1)].pos
				local tries = 0
				-- from the shortest stand up, one look more every time it did not count
				while w.trail() < k and tries < 14 do
					w.see(before, EVERY * (2 + tries))
					w.see(after, EVERY)
					tries = tries + 1
				end
			end)
			local touch = quickest(function(w, k)
				w.see(spot(k), EVERY)
			end)
			slower:case(touch ~= nil and (jump == nil or jump > touch), fmt("%s %d: stand and jump %s, pad by pad %s", course.id, course.seed, tostring(jump), tostring(touch)))
			if jump and touch then
				least = math.min(least, jump / touch)
			end
		end
		T.check(hops.n >= 50 and quick.n >= 200, "lag attacks: (enough pads to hop round and to jump over)", fmt("%d, %d", hops.n, quick.n))
		for _, t in ipairs({ straight, over, far, quick, waited, hops, order, slower }) do
			t:report(fmt("%d cases", t.n))
		end
		T.info(fmt("lag attacks: the quickest stand-and-jump run takes %s of the pad-by-pad run's time", least < math.huge and fmt("at least %.1f times", least) or "for ever (it never has the trail)"))
	end)
end)

----------------------------------------------------------------------------------------------------
S.hc_lag_server_moves = guarded("hc_lag_server_moves", function()
	if not K.needBoot() then
		return
	end
	local players = K.freshPlayers(3, "Moved")
	local a, b, c = players[1], players[2], players[3]
	local m = launch("Medium", SEEDS.Medium[2], players)
	if not T.check(playing(m) and m.MaxCheckpoint == 5, "lag moves: a Medium match with five pads plays") then
		K.endAllMatches(players)
		K.removePlayers(players)
		return
	end
	local walk = walkOf(m.Layout, false)
	local function hold() -- the clock never refuses and never runs out
		m.StartedAt = Mock.Clock.now - 200
	end
	local function look(secs)
		for _ = 1, math.floor(secs / DT + 0.5) do
			hold()
			advance(DT)
		end
	end
	local function on(k)
		return padTop(m.Course.Checkpoints[k].Part)
	end
	-- the walk over pad k with a stall of `secs` in its middle, from where the player stands now (a pad before it)
	local function stallOver(p, k, secs)
		local first, last = crossing(m, walk, k)
		local mid = math.floor((first + last) / 2)
		local half = math.floor(secs * 15)
		local idx = m.Layout.Checkpoints[k - 1]
		local f = 1
		while walk[f].leg <= idx do
			f = f + 1
		end
		for i = f, last + 12 do
			local at = (i >= mid - half and i <= mid + half) and mid - half or i
			hold()
			Mock.Teleport(p, m.Origin + walk[at].pos)
			advance(DT)
		end
		look(0.3)
	end
	local function void(p)
		Mock.Teleport(p, Vector3.new(root(p).Position.X, m.Course.KillY - 20, root(p).Position.Z))
		look(0.6)
	end
	local function near(p, k)
		return K.distance(root(p).Position, m.Course.Checkpoints[k].SpawnCFrame.Position)
	end
	-- nothing the server saw before its own move is kept as the start of a way (rec.Look.From, MatchService's TRAIL.look)
	local function forgotten(p)
		local seen = m.Recs[p].Look
		return seen == nil or seen.From == nil
	end
	look(0.6)
	-- 1. the void rescue forward: the team is at 2, b never left the start
	Mock.Teleport(a, on(1))
	look(0.6)
	Mock.Teleport(a, on(2))
	look(0.6)
	T.eq(m.Checkpoint, 2, "lag moves: a took pads 1 and 2 for the team")
	look(1.5)
	T.eq(trailOf(m, b), 0, "lag moves: b stood on the start all the time (trail 0)")
	void(b)
	T.check(near(b, 2) <= 14, "lag moves: the void rescue puts b on pad 2", fmt("%.1f studs", near(b, 2)))
	T.eq(trailOf(m, b), 2, "lag moves: ... b's trail is the team's checkpoint, no more")
	T.check(forgotten(b), "lag moves: ... and the rescue is not read as a way b went")
	-- 2. a stall right after the rescue
	stallOver(b, 3, 1.5)
	T.eq(trailOf(m, b), 3, "lag moves: the stall over pad 3 right after the rescue counts")
	T.eq(m.Checkpoint, 2, "lag moves: ... for b alone: the team's checkpoint stays at 2 (nobody was seen on pad 3)")
	-- 3. the void rescue back over a pad: c is past pad 3 without it (a teleport), the team is put back at 2
	m.Checkpoint = 2
	m.Recs[c].Checkpoint = 2
	Mock.Teleport(c, m.Origin + m.Layout.Steps[m.Layout.Checkpoints[3] + 2].Pos + Vector3.new(0, ROOT, 0))
	look(1.5)
	void(c)
	T.check(near(c, 2) <= 14, "lag moves: the void rescue takes c back over pad 3 to pad 2", fmt("%.1f studs", near(c, 2)))
	T.eq(trailOf(m, c), 2, "lag moves: ... and does not give pad 3")
	look(1.0)
	T.eq(trailOf(m, c), 2, "lag moves: ... nor later, standing there")
	-- 4. the revive over a pad: c goes down between pads 2 and 3, lies there for 2 s, a takes pad 3 for the team
	look(2.0) -- past the rescue's protection
	Mock.Teleport(c, m.Origin + m.Layout.Steps[m.Layout.Checkpoints[2] + 2].Pos + Vector3.new(0, ROOT, 0))
	look(0.5)
	K.DS().Damage(c, 999, "Other", { IgnoreIFrames = true })
	look(2.0)
	T.check(K.DS().IsDowned(c) and trailOf(m, c) == 2, "lag moves: c lies down between pads 2 and 3", tostring(trailOf(m, c)))
	Mock.Teleport(a, on(3))
	look(0.6)
	T.eq(m.Checkpoint, 3, "lag moves: a takes pad 3 for the team")
	T.check(not K.DS().IsDowned(c) and near(c, 3) <= 14, "lag moves: ... which lifts c up on pad 3", fmt("%.1f studs", near(c, 3)))
	T.eq(trailOf(m, c), 3, "lag moves: ... c's trail is 3, no more")
	T.check(forgotten(c), "lag moves: ... and the revive is not read as a way c went")
	stallOver(c, 4, 1.5)
	T.eq(trailOf(m, c), 4, "lag moves: the stall over pad 4 right after the revive counts")
	-- 5. the respawn over a pad: b resets between pads 3 and 4 after standing there, the team is at 4 by then
	Mock.Teleport(b, m.Origin + m.Layout.Steps[m.Layout.Checkpoints[3] + 2].Pos + Vector3.new(0, ROOT, 0))
	Mock.Teleport(a, on(4))
	look(1.5)
	T.check(m.Checkpoint == 4 and trailOf(m, b) == 3, "lag moves: a took pad 4 for the team, b stands between pads 3 and 4", fmt("team %d, b %d", m.Checkpoint, trailOf(m, b)))
	local old = b.Character
	Mock.Kill(b)
	T.check(waitFor(function()
		hold()
		return b.Character ~= nil and b.Character ~= old and hum(b) ~= nil and hum(b).Health > 0
	end, 12), "lag moves: b's character is replaced")
	look(1.2)
	T.check(near(b, 4) <= 14 and trailOf(m, b) == 4, "lag moves: b comes back on pad 4, b's trail is 4, no more", fmt("%.1f studs, trail %d", near(b, 4), trailOf(m, b)))
	stallOver(b, 5, 1.5)
	T.eq(trailOf(m, b), 5, "lag moves: the stall over pad 5 right after the respawn counts")
	-- 6. the park on the finish: nothing after it is looked at
	Mock.Teleport(a, on(5))
	look(1.0)
	Mock.Teleport(a, padTop(m.Course.Finish))
	look(0.6)
	T.check(m.Finished[a] == true and trailOf(m, a) == m.MaxCheckpoint and m.State == "Playing", "lag moves: a finishes and is parked on the finish; the match goes on for the others")
	K.endAllMatches(players)
	K.removePlayers(players)
	K.flushErrors("hc_lag_server_moves")
	K.flushWarnings("hc_lag_server_moves", ALLOWED)
end)

----------------------------------------------------------------------------------------------------
S.hc_lag_touch = guarded("hc_lag_touch", function()
	onCourses("hc_lag_touch", function(courses, watch)
		local onFinish, matchOf, trail = insideOf("onFinishTouched"), insideOf("playerMatch"), insideOf("TRAIL")
		if not T.check(type(onFinish) == "function" and type(matchOf) == "table" and type(trail) == "table" and type(trail.passed) == "function", "lag touch: the finish's touch and the whole test are found") then
			return
		end
		local one = T.tally("lag touch: after a stall, at most one touch on the finish between two looks of the server runs the whole test (44 touches a stall)")
		local first = T.tally("lag touch: ... and the first touch after every stall runs it")
		local atOnce = T.tally("lag touch: a stall over the last pad that ends on the finish: the touch itself gives the pad, before the next look")
		local early = T.tally("lag touch: ... and when the touches begin up to 11 frames too early for a real speed and the player then stands still, the pad counts by the next look")
		local slide = T.tally("lag touch: ... and when a look of the server fell in the middle of the catch-up, the touch still gives the pad at once")
		local fast = T.tally("lag touch: two touches 4 to 11 frames too early for a real speed: the test left for the next look does not give the pad")
		local gone = T.tally("lag touch: a stall over a pad whose part is gone does not give it")
		local back = T.tally("lag touch: ... and does when the part is there")
		local p = courses[1].m.Players[1]
		local whole, tests = trail.passed, 0
		trail.passed = function(...)
			tests = tests + 1
			return whole(...)
		end
		-- a touch on the finish in the frame w.see plays next (the touch comes before the look of that frame)
		local function touch(m, w, pos)
			Mock.Clock.now = m.StartedAt + 1000 + (w.f + 1) * DT
			root(p).CFrame = CFrame.new(pos)
			onFinish(m, root(p))
		end
		local most = 0
		local ok, err = pcall(function()
			for _, course in ipairs(courses) do
				local m = course.m
				local last = m.MaxCheckpoint
				local fin = m.Course.Finish
				local top = fin.Position + Vector3.new(0, fin.Size.Y / 2 + ROOT, 0)
				matchOf[p] = m
				m.MinSeconds = 1e9 -- (the clock floor refuses: only the trail is looked at, nobody is parked on the finish)

				-- 1. the cost: standing at one end of the finish, then touches from both ends in turn, three times over
				local axis = (fin.Size.X >= fin.Size.Z and fin.CFrame.RightVector or fin.CFrame.LookVector) * (math.max(fin.Size.X, fin.Size.Z) / 2 + 3.5)
				for _, at in ipairs({ 0, last - 1 }) do
					for phase = 0, 7, 2 do
						local w = watch(m, at, phase)
						for stall = 1, 3 do
							w.see(top + axis, 24)
							local worst, count, looks, began = 0, 0, w.looks, nil
							for f = 1, 11 do
								for i = 1, 4 do
									local before = tests
									touch(m, w, i % 2 == 1 and top - axis or top + axis)
									count = count + tests - before
									if began == nil then
										began = count > 0
									end
								end
								worst = math.max(worst, count)
								w.see(top + axis)
								if w.looks ~= looks then
									looks, count = w.looks, 0
								end
							end
							most = math.max(most, worst)
							local text = fmt("%s %d, trail %d, look phase %d, stall %d", course.id, course.seed, at, phase, stall)
							one:case(worst <= 1, fmt("%s: %d whole tests", text, worst))
							first:case(began == true, text)
						end
					end
				end

				-- 2. the honest touch: seen just before the last pad's window, then on the finish, past that window
				local walk = walkOf(m.Layout, true)
				local into = crossing(m, walk, last)
				local f0, f1 = math.max(1, into - 4), into
				while f1 < #walk do
					local rel = fin.CFrame:PointToObjectSpace(m.Origin + walk[f1].pos)
					if walk[f1].leg >= #m.Layout.Steps and math.abs(rel.X) <= fin.Size.X / 2 and math.abs(rel.Z) <= fin.Size.Z / 2 and not atPad(m, last, m.Origin + walk[f1].pos) then
						break
					end
					f1 = f1 + 1
				end
				local from, to = m.Origin + walk[f0].pos, m.Origin + walk[f1].pos
				local out = top - m.Course.Checkpoints[last].Part.Position
				local away = Vector3.new(out.X, 0, out.Z).Unit * 1.5
				local beside, stood = to + away, to + away * 2 -- (every one of the three is a move from the others)
				local clear = not (atPad(m, last, to) or atPad(m, last, beside) or atPad(m, last, stood))
				for phase = 0, clear and 7 or -1 do
					local w = watch(m, last - 1, phase)
					w.see(from, EVERY + f1 - f0)
					touch(m, w, to)
					atOnce:case(w.trail() == last, fmt("%s %d, look phase %d: %.1f s, trail %d of %d", course.id, course.seed, phase, (f1 - f0) * DT, w.trail(), last))
				end
				for behind = 0, 60, 20 do -- (seen last a little or a long way before the pad)
					local start = m.Origin + walk[math.max(1, f0 - behind)].pos
					-- the fewest frames after they were first seen there that are a real speed, to all three spots
					local need = 1
					while need < 200 and not (whole(m, last, start, to, need * DT) and whole(m, last, start, beside, need * DT) and whole(m, last, start, stood, need * DT)) do
						need = need + 1
					end
					if clear and need < 200 and K.planar(start, to) > 20 then
						-- a slide over two looks: the server's own look sees them on the way (its whole test says no), then the touch
						local mid = nil
						local at = math.max(2, math.ceil(need / EVERY)) * EVERY -- the frame of that look
						for i = math.max(1, f0 - behind), f0 do
							local pos = m.Origin + walk[i].pos
							if not mid and K.planar(start, pos) > 18 and not atPad(m, last, pos) and not whole(m, last, start, pos, at * DT) then
								mid = pos
							end
						end
						if mid then
							local w = watch(m, last - 1, EVERY - 1)
							w.see(start, at)
							w.see(mid)
							local before = w.trail()
							touch(m, w, to)
							slide:case(before == last - 1 and w.trail() == last, fmt("%s %d, seen %d frames before the pad: trail %d, then %d of %d", course.id, course.seed, behind, before, w.trail(), last))
						end
						-- too fast: both touches in the frame of a look, the second is the one left for it
						local soon = math.floor((need - 4) / EVERY) * EVERY
						if soon * DT > 0.4 and not whole(m, last, start, to, soon * DT) and not whole(m, last, start, beside, soon * DT) then
							local w = watch(m, last - 1, EVERY - 1)
							w.see(start, soon)
							touch(m, w, to)
							touch(m, w, beside)
							local looks = w.looks
							w.see(beside)
							fast:case(w.looks == looks + 1 and w.trail() == last - 1, fmt("%s %d, seen %d frames before the pad, %d frames too early: trail %d of %d", course.id, course.seed, behind, need - soon, w.trail(), last))
						end
						for before = 0, 11 do
							for lead = 0, EVERY do -- they are on the finish `lead` frames before the first touch: the server may look first
								local touches = need - before
								local came = touches - lead
								local seen = math.min(touches, math.ceil(came / EVERY) * EVERY) -- the first look or touch there
								if came * DT > 0.4 and (need - seen) * DT <= 0.375 then
									for _, stop in ipairs({ need, touches + 11 }) do -- from then on they stand still, no touch comes
										local w = watch(m, last - 1, EVERY - 1)
										w.see(start, came) -- frame 0 is the look that sees them there first
										for f = came, stop + EVERY do
											local pos = f >= stop and stood or (f % 2 == 0 and to or beside)
											if f >= touches and f <= stop then
												touch(m, w, pos)
											end
											w.see(pos)
										end
										early:case(w.trail() == last, fmt("%s %d, seen %d frames before the pad, touches from %d frames too early to %d after, there %d frames before: trail %d of %d", course.id, course.seed, behind, before, stop - need, lead, w.trail(), last))
									end
								end
							end
						end
					end
				end

				-- 3. a pad that is not there any more
				for k = 1, last do
					local a, b = crossing(m, walk, k)
					local mid = math.floor((a + b) / 2)
					local c = { walk = walk, f0 = math.max(1, mid - 22), f1 = mid + 22 }
					local part = m.Course.Checkpoints[k].Part
					local home = part.Parent
					for _, there in ipairs({ false, true }) do
						part.Parent = there and home or nil
						local w = watch(m, k - 1, k % EVERY)
						for f = math.max(1, c.f0 - 20), math.max(c.f1, b) + 28 do
							w.see(m.Origin + placeOf(c, f))
						end
						local text = fmt("%s %d pad %d: trail %d", course.id, course.seed, k, w.trail())
						if there then
							back:case(w.trail() >= k, text)
						else
							gone:case(w.trail() == k - 1, text)
						end
					end
				end
				m.MinSeconds = 0
			end
		end)
		trail.passed = whole
		matchOf[p] = nil
		T.check(ok, "lag touch: (the cases ran)", tostring(err))
		T.check(atOnce.n >= 64 and early.n >= 200, "lag touch: (enough touches past the last pad's window, enough early ones)", fmt("%d, %d", atOnce.n, early.n))
		T.check(slide.n >= 16 and fast.n >= 16, "lag touch: (enough slides over two looks, enough jumps too fast)", fmt("%d, %d", slide.n, fast.n))
		for _, t in ipairs({ one, first, atOnce, early, slide, fast, gone, back }) do
			t:report(fmt("%d cases", t.n))
		end
		T.info(fmt("lag touch: at most %d whole tests from the touches between two looks of the server", most))
	end)
end)

return S
