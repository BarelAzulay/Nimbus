-- film_raster.lua: the pixel loops of tools/film_draw.py (LuaJIT + ffi: near C speed, no compiler on the PC needed).
-- Buffers are numpy arrays given by address: col float[W*H*3], dep float[W*H] (1 / depth, 0 = nothing), id int32[W*H]
-- (0 sky, 1 floor, 2+ a unit). Vertices come in camera space: x right, y up, z forward (studs).
local ffi = require("ffi")
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local R = {}
local W, H, col, dep, id, FX, FY, CX, CY
local function ptr(t, a) return ffi.cast(t, ffi.cast("uintptr_t", a)) end

function R.begin(w, h, c, d, i, fx, fy)
	W, H = w, h
	col, dep, id = ptr("float*", c), ptr("float*", d), ptr("int32_t*", i)
	FX, FY, CX, CY = fx, fy, w / 2, h / 2
end

-- sky by the ray's height, floor (world y = 0) by ray, `cells` studs a tile; lights: float[n*7] x y z r g b range (camera-space maths done here)
function R.back(ex, ey, ez, rx, ry, rz, ux, uy, uz, fx, fy, fz, styleAddr, lightAddr, nl)
	local s, L = ptr("float*", styleAddr), ptr("float*", lightAddr)
	local cell = s[0]
	local p = 0
	for y = 0, H - 1 do
		local v = (CY - y - 0.5) / FY
		for x = 0, W - 1 do
			local u = (x + 0.5 - CX) / FX
			local dx, dy, dz = fx + rx * u + ux * v, fy + ry * u + uy * v, fz + rz * u + uz * v
			local r, g, b
			local t = dy < -1e-5 and -ey / dy or 1e9
			if t < 600 then
				local wx, wz = ex + dx * t, ez + dz * t
				local ix, iz = floor(wx / cell), floor(wz / cell)
				local h = (ix * 73 + iz * 151 + ix * iz * 7) % 5
				local k = 1 - 0.018 * h
				local gx, gz = wx / cell - ix, wz / cell - iz
				local e = 0.022 + t * 0.0004
				if gx < e or gz < e then k = k * 0.93 end
				r, g, b = s[1] * k, s[2] * k, s[3] * k
				for i = 0, nl - 1 do
					local q = i * 7
					local ax, ay, az, rg = L[q] - wx, L[q + 1], L[q + 2] - wz, L[q + 6]
					local d2 = ax * ax + ay * ay + az * az
					if d2 < rg * rg then
						local d = math.sqrt(d2)
						local a = (1 - d / rg)
						a = a * a * (0.35 + 0.65 * max(0, ay / max(d, 0.01)))
						r, g, b = r + s[1] * L[q + 3] * a, g + s[2] * L[q + 4] * a, b + s[3] * L[q + 5] * a
					end
				end
				local f = t / 420
				if f > 1 then f = 1 end
				f = f * f
				r, g, b = r + (s[4] - r) * f, g + (s[5] - g) * f, b + (s[6] - b) * f
				dep[p], id[p] = 1 / t, 1
			else
				local q = dy * 2.2
				if q < 0 then q = 0 elseif q > 1 then q = 1 end
				r, g, b = s[4] + (s[7] - s[4]) * q, s[5] + (s[8] - s[5]) * q, s[6] + (s[9] - s[6]) * q
				dep[p], id[p] = 0, 0
			end
			local c = p * 3
			col[c], col[c + 1], col[c + 2] = r, g, b
			p = p + 1
		end
	end
end

-- walks a triangle's pixels: f(p, w0, w1, w2) would cost a call per pixel, so each user has its own loop below
local function setup(v, o)
	local z0, z1, z2 = v[o + 2], v[o + 5], v[o + 8]
	if z0 < 0.4 or z1 < 0.4 or z2 < 0.4 then return nil end
	local i0, i1, i2 = 1 / z0, 1 / z1, 1 / z2
	local x0, y0 = CX + FX * v[o] * i0, CY - FY * v[o + 1] * i0
	local x1, y1 = CX + FX * v[o + 3] * i1, CY - FY * v[o + 4] * i1
	local x2, y2 = CX + FX * v[o + 6] * i2, CY - FY * v[o + 7] * i2
	return x0, y0, i0, x1, y1, i1, x2, y2, i2
end

-- opaque flat triangles: verts float[n*9], colours float[n*3], ids int32[n]
function R.tris(va, ca, ia, n)
	local V, C, I = ptr("float*", va), ptr("float*", ca), ptr("int32_t*", ia)
	for t = 0, n - 1 do
		local x0, y0, i0, x1, y1, i1, x2, y2, i2 = setup(V, t * 9)
		if x0 then
			local area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
			if abs(area) > 1e-9 then
				local xa, xb = max(0, floor(min(x0, x1, x2) + 0.5)), min(W - 1, floor(max(x0, x1, x2) - 0.5))
				local ya, yb = max(0, floor(min(y0, y1, y2) + 0.5)), min(H - 1, floor(max(y0, y1, y2) - 0.5))
				if xa <= xb and ya <= yb then
					local k = 1 / area
					local ax, ay = (y1 - y2) * k, (x2 - x1) * k -- d(w0)/dx, d(w0)/dy
					local bx, by = (y2 - y0) * k, (x0 - x2) * k
					local r, g, b, u = C[t * 3], C[t * 3 + 1], C[t * 3 + 2], I[t]
					for y = ya, yb do
						local py = y + 0.5
						local w0 = ax * (xa + 0.5 - x2) + ay * (py - y2)
						local w1 = bx * (xa + 0.5 - x2) + by * (py - y2)
						local p = y * W + xa
						for _ = xa, xb do
							local w2 = 1 - w0 - w1
							if w0 >= -1e-7 and w1 >= -1e-7 and w2 >= -1e-7 then
								local d = w0 * i0 + w1 * i1 + w2 * i2
								if d > dep[p] then
									dep[p], id[p] = d, u
									local c = p * 3
									col[c], col[c + 1], col[c + 2] = r, g, b
								end
							end
							w0, w1, p = w0 + ax, w1 + bx, p + 1
						end
					end
				end
			end
		end
	end
end

-- a shadow on the floor: triangles already flattened onto it; each floor pixel is darkened once (its id turns -1)
function R.shadow(va, n, k)
	local V = ptr("float*", va)
	for t = 0, n - 1 do
		local x0, y0, _, x1, y1, _, x2, y2 = setup(V, t * 9)
		if x0 then
			local area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
			if abs(area) > 1e-9 then
				local xa, xb = max(0, floor(min(x0, x1, x2) + 0.5)), min(W - 1, floor(max(x0, x1, x2) - 0.5))
				local ya, yb = max(0, floor(min(y0, y1, y2) + 0.5)), min(H - 1, floor(max(y0, y1, y2) - 0.5))
				local q = 1 / area
				for y = ya, yb do
					for x = xa, xb do
						local px, py = x + 0.5, y + 0.5
						local w0 = ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) * q
						local w1 = ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) * q
						if w0 >= 0 and w1 >= 0 and w0 + w1 <= 1 then
							local p = y * W + x
							if id[p] == 1 then
								id[p] = -1
								local c = p * 3
								col[c], col[c + 1], col[c + 2] = col[c] * k, col[c + 1] * k, col[c + 2] * k
							end
						end
					end
				end
			end
		end
	end
end

-- a Highlight's fill over a unit's visible pixels (DepthMode Occluded)
function R.tint(u, r, g, b, a)
	for p = 0, W * H - 1 do
		if id[p] == u then
			local c = p * 3
			col[c], col[c + 1], col[c + 2] = col[c] + (r - col[c]) * a, col[c + 1] + (g - col[c + 1]) * a, col[c + 2] + (b - col[c + 2]) * a
		end
	end
end

-- see-through triangles, in the order given: verts float[n*9], uv float[n*6] (texels), colour float[n*4] (rgb x brightness,
-- alpha), extra float[n*2] (LightEmission, studs toward the camera for the depth test), tex index int32[n] into
-- texs = { { addr (uint8 rgba, premultiplied), w, h } .. }, 0 = plain
function R.blend(va, ua, ca, xa_, ta, n, texs)
	local V, U, C, X, T = ptr("float*", va), ptr("float*", ua), ptr("float*", ca), ptr("float*", xa_), ptr("int32_t*", ta)
	local px = {}
	for i = 1, #texs do px[i] = ptr("uint8_t*", texs[i][1]) end
	local INV = 1 / 255
	for t = 0, n - 1 do
		local x0, y0, i0, x1, y1, i1, x2, y2, i2 = setup(V, t * 9)
		local A = C[t * 4 + 3]
		if x0 and A > 0.002 then
			local area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
			if abs(area) > 1e-9 then
				local xa, xb = max(0, floor(min(x0, x1, x2) + 0.5)), min(W - 1, floor(max(x0, x1, x2) - 0.5))
				local ya, yb = max(0, floor(min(y0, y1, y2) + 0.5)), min(H - 1, floor(max(y0, y1, y2) - 0.5))
				local k = 1 / area
				local ax, ay = (y1 - y2) * k, (x2 - x1) * k
				local bx, by = (y2 - y0) * k, (x0 - x2) * k
				local o = t * 6
				local s0, t0, s1, t1, s2, t2 = U[o] * i0, U[o + 1] * i0, U[o + 2] * i1, U[o + 3] * i1, U[o + 4] * i2, U[o + 5] * i2
				local cr, cg, cb = C[t * 4], C[t * 4 + 1], C[t * 4 + 2]
				local le, zo = X[t * 2], X[t * 2 + 1]
				local ti = T[t]
				local tex, tw, th
				if ti > 0 then tex, tw, th = px[ti], texs[ti][2], texs[ti][3] end
				-- a pixel exactly on an edge two triangles share is drawn once: each weight counts its own zero only when it
				-- grows to the right (or straight down): the other triangle's weight grows the other way
				local cx, cy = -(ax + bx), -(ay + by)
				local z0 = (ax > 0 or (ax == 0 and ay > 0)) and -1e-9 or 1e-9
				local z1 = (bx > 0 or (bx == 0 and by > 0)) and -1e-9 or 1e-9
				local z2 = (cx > 0 or (cx == 0 and cy > 0)) and -1e-9 or 1e-9
				for y = ya, yb do
					local py = y + 0.5
					local w0 = ax * (xa + 0.5 - x2) + ay * (py - y2)
					local w1 = bx * (xa + 0.5 - x2) + by * (py - y2)
					local p = y * W + xa
					for _ = xa, xb do
						local w2 = 1 - w0 - w1
						if w0 > z0 and w1 > z1 and w2 > z2 then
							local d = w0 * i0 + w1 * i1 + w2 * i2
							local z = 1 / d
							if dep[p] == 0 or z - zo < 1 / dep[p] then
								local r, g, b, a = cr, cg, cb, A
								if tex then
									local s, q = (w0 * s0 + w1 * s1 + w2 * s2) * z - 0.5, (w0 * t0 + w1 * t1 + w2 * t2) * z - 0.5
									local fs, fq = floor(s), floor(q)
									local ds, dq = s - fs, q - fq
									local sa, sb = fs < 0 and 0 or (fs >= tw and tw - 1 or fs), fs + 1 < 0 and 0 or (fs + 1 >= tw and tw - 1 or fs + 1)
									local qa, qb = fq < 0 and 0 or (fq >= th and th - 1 or fq), fq + 1 < 0 and 0 or (fq + 1 >= th and th - 1 or fq + 1)
									local p00, p10, p01, p11 = (qa * tw + sa) * 4, (qa * tw + sb) * 4, (qb * tw + sa) * 4, (qb * tw + sb) * 4
									local k00, k10, k01, k11 = (1 - ds) * (1 - dq), ds * (1 - dq), (1 - ds) * dq, ds * dq
									local m = A * INV
									r = cr * m * (tex[p00] * k00 + tex[p10] * k10 + tex[p01] * k01 + tex[p11] * k11)
									g = cg * m * (tex[p00 + 1] * k00 + tex[p10 + 1] * k10 + tex[p01 + 1] * k01 + tex[p11 + 1] * k11)
									b = cb * m * (tex[p00 + 2] * k00 + tex[p10 + 2] * k10 + tex[p01 + 2] * k01 + tex[p11 + 2] * k11)
									a = m * (tex[p00 + 3] * k00 + tex[p10 + 3] * k10 + tex[p01 + 3] * k01 + tex[p11 + 3] * k11)
								else
									r, g, b = cr * A, cg * A, cb * A
								end
								local keep = 1 - a * (1 - le)
								local c = p * 3
								local nr, ng, nb = r + col[c] * keep, g + col[c + 1] * keep, b + col[c + 2] * keep
								col[c], col[c + 1], col[c + 2] = nr > 1 and 1 or nr, ng > 1 and 1 or ng, nb > 1 and 1 or nb
							end
						end
						w0, w1, p = w0 + ax, w1 + bx, p + 1
					end
				end
			end
		end
	end
end

-- 2 x 2 supersampling down to bytes: out uint8[(W/2)*(H/2)*3]
function R.down(oa)
	local O = ptr("uint8_t*", oa)
	local w2, h2 = W / 2, H / 2
	for y = 0, h2 - 1 do
		for x = 0, w2 - 1 do
			local p, q = (y * 2 * W + x * 2) * 3, (y * w2 + x) * 3
			local d = W * 3
			for k = 0, 2 do
				local v = (col[p + k] + col[p + 3 + k] + col[p + d + k] + col[p + d + 3 + k]) * 63.75
				O[q + k] = v < 0 and 0 or (v > 255 and 255 or v)
			end
		end
	end
end
return R
