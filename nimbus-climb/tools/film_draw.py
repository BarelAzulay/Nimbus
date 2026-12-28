"""film_draw.py: draws a dump of tools/film_dump.lua as a film (used by tools/film_melee.py, see there).

What is drawn: the shipped mesh triangles (tools/film_meshes.py checks they equal the game's), every other part by its
shape, particles / trails / beams / floor discs by Roblox's rules with the game's own sheets (blender/vfx/out), point
lights, hit flashes (Highlight), the billboards (level chip, HP blocks, damage numbers) at the pixel size of a 1080p
screen, all from the player's camera. Under it a strip shows the same moment from the side, and a line with the bites.
The pixel loops are LuaJIT (tools/film_raster.lua); four threads, about 500 MB.
"""
import concurrent.futures as cf
import gzip
import json
import math
import os
import re
import subprocess
import sys
import threading
import zlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import film_meshes  # noqa: E402
import film_scenes  # noqa: E402

W, H = 960, 540            # the game picture
SIDE_H, CAP_H, LINE_H = 150, 80, 40
TOTAL_H = H + CAP_H + SIDE_H + LINE_H
SS = 2
THREADS = 4
GUI = H / 1080.0           # billboards are laid out for a 1080p screen
LN2 = math.log(2.0)
SUN = np.array([0.30, 0.86, 0.42])
SUN = SUN / np.linalg.norm(SUN)
AMB, DIF = 0.62, 0.42      # the game's soft daylight (matched by eye to the Studio shots of 2026-10-27)
UP = np.array([0.0, 1.0, 0.0])

SAND = dict(cell=4.0, floor=(0.87, 0.77, 0.60), haze=(0.74, 0.88, 0.97), sky=(0.36, 0.66, 0.90))
STONE = dict(cell=4.0, floor=(0.62, 0.60, 0.62), haze=(0.46, 0.42, 0.46), sky=(0.30, 0.27, 0.33))
# the trainer: the mock's character is grey blocks; here a plain blocky avatar, so a child sees a person (not anybody's avatar)
SKIN, SHIRT, TROUSERS = (0.96, 0.80, 0.60), (0.20, 0.52, 0.86), (0.22, 0.26, 0.40)
TRAINER = {"Head": SKIN, "LeftHand": SKIN, "RightHand": SKIN, "UpperTorso": SHIRT, "LeftUpperArm": SHIRT, "RightUpperArm": SHIRT,
           "LowerTorso": TROUSERS, "LeftUpperLeg": TROUSERS, "RightUpperLeg": TROUSERS, "LeftFoot": (0.15, 0.15, 0.2), "RightFoot": (0.15, 0.15, 0.2)}
CLASSES = ("inside", "touching", "short", "through", "misses")


# ------------------------------------------------------------------------------------------------ geometry
def _tris_of(shape):
    import render_model as rm
    faces, _ = rm.MESHES.get(shape, rm.MESHES["Block"])
    out = []
    for kind, a, e1, e2 in faces:
        a, e1, e2 = (np.array(v, float) * 0.5 for v in (a, e1, e2))
        out.append([a, a + e1, a + e2])
        if kind == rm.PARA:
            out.append([a + e1, a + e1 + e2, a + e2])
    v = np.array(out)
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    flip = (n * v.mean(1)).sum(1) < 0
    v[flip] = v[flip][:, ::-1]
    return v.astype(np.float32)


class Shapes:
    """unit triangles of a part: (n, 3, 3) in a 1 x 1 x 1 box, outward, and a colour per triangle (or None)"""

    def __init__(self, out_dir):
        self.dir = out_dir
        self.cache = {}
        self.keys = {}
        self.missing = set()

    def get(self, shape, key, part):
        k = (key, part) if key else shape
        if k in self.cache:
            return self.cache[k]
        r = None
        if key:
            if key not in self.keys:
                try:
                    with gzip.open(os.path.join(self.dir, key + ".tris.json.gz")) as fh:
                        self.keys[key] = json.loads(fh.read())["parts"]
                except OSError:
                    self.keys[key] = {}
            e = self.keys[key].get(part)
            if e:
                size = np.maximum(np.asarray(e["size"], float), 1e-6)
                v = np.asarray(e["v"], float).reshape(-1, 3, 3) / size
                r = (v.astype(np.float32), (np.asarray(e["c"], float).reshape(-1, 3) / 255.0).astype(np.float32))
            else:
                self.missing.add("%s/%s" % (key, part))
        if r is None:
            r = (_tris_of("Block" if shape == "Mesh" else shape), None)
        n = np.cross(r[0][:, 1] - r[0][:, 0], r[0][:, 2] - r[0][:, 0])  # (turned to the world by size and rotation later)
        r = (r[0], r[1], n)
        self.cache[k] = r
        return r


# ------------------------------------------------------------------------------------------------ textures
class Textures:
    """the game's sheets with halved copies (premultiplied), so a small particle does not sparkle"""

    def __init__(self, folder, names):
        self.folder, self.names = folder, names
        self.list, self.index, self.missing = [], {}, set()
        self.keep = []
        self.lock = threading.Lock()

    def of(self, asset):
        name = self.names.get(str(asset).split("/")[-1])
        if name is None:
            return None
        with self.lock:
            if name not in self.index:
                self.index[name] = self.load(name)
            return self.index[name]

    def load(self, name):
        path = os.path.join(self.folder, name + ".png")
        if not os.path.isfile(path):
            self.missing.add(name)
            return None
        a = np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255.0
        a = np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)
        levels = []
        for _ in range(5):
            b = np.ascontiguousarray((a * 255 + 0.5).astype(np.uint8))
            self.keep.append(b)
            self.list.append((b.ctypes.data, b.shape[1], b.shape[0]))
            levels.append((len(self.list), b.shape[1], b.shape[0]))
            if min(a.shape[:2]) < 32:
                break
            a = (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4
        return levels


def seq(keys, x):
    k = np.asarray(keys, float)
    return np.interp(x, k[:, 0], k[:, 1])


def cseq(keys, x):
    k = np.asarray(keys, float)
    return np.stack([np.interp(x, k[:, 0], k[:, i]) for i in (1, 2, 3)], -1)


# ------------------------------------------------------------------------------------------------ particles
NORMALS = {"Top": (0, 1, 0), "Bottom": (0, -1, 0), "Front": (0, 0, -1), "Back": (0, 0, 1), "Right": (1, 0, 0), "Left": (-1, 0, 0)}


def turn(axis, ang, v):
    c, s = np.cos(ang)[:, None], np.sin(ang)[:, None]
    return v * c + np.cross(axis, v) * s + axis * (axis * v).sum(1, keepdims=True) * (1 - c)


def side_of(v):
    """a unit vector square to each row of v"""
    a = np.where(np.abs(v[:, [1]]) > 0.9, np.array([[1.0, 0, 0]]), np.array([[0, 1.0, 0]]))
    s = np.cross(a, v)
    return s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)


class Batch:
    """the particles of one Emit: born together, each with its own place, speed, life, roll and first sheet frame"""

    def __init__(self, rng, look, n, t):
        self.l, self.t = look, t
        L = look

        def u(r):
            return rng.uniform(r[0], r[1], n)
        self.life = np.maximum(u(L["life"]), 1e-3)
        speed = u(L["speed"])
        R = np.array(L["R"], float).reshape(3, 3)
        half = np.array(L["host"], float) / 2
        if L["shape"] == "Sphere":
            d = rng.normal(size=(n, 3))
            d /= np.linalg.norm(d, axis=1, keepdims=True)
            k = np.ones(n) if L["style"] == "Surface" else rng.uniform(0, 1, n) ** (1 / 3)
            p = d * k[:, None] * half
            base = -d if L["inout"] == "Inward" else d
        else:
            p = rng.uniform(-1, 1, (n, 3)) * half
            base = np.repeat(np.array([NORMALS.get(L["dir"], (0, 1, 0))], float), n, 0)
        sx, sy = (math.radians(v) for v in L["spread"])
        if sx or sy:
            a = side_of(base)
            b = np.cross(a, base)
            base = turn(b, rng.uniform(-sy, sy, n), turn(a, rng.uniform(-sx, sx, n), base))
        self.v = (base @ R.T) * speed[:, None]
        self.p = p @ R.T + np.array(L["at"], float)
        self.at = np.array(L["at"], float)
        self.rot, self.spin = np.radians(u(L["rot"])), np.radians(u(L["spin"]))
        self.f0 = rng.integers(0, 16, n) if L["rnd"] else np.zeros(n, int)
        self.fps = u(L["fps"])

    def at_time(self, now):
        L = self.l
        age = (now - self.t) * (L.get("ts") or 1)
        ok = (age >= 0) & (age < self.life)
        if not ok.any():
            return None
        q = age / self.life[ok]
        k = L["drag"] * LN2  # (Drag: the times a second a particle loses half its speed)
        a = np.array(L["acc"], float)
        v0 = self.v[ok]
        if k > 1e-6:
            e = 1 - math.exp(-k * age)
            pos = self.p[ok] + v0 * (e / k) + a / k * (age - e / k)
            vel = v0 * (1 - e) + a / k * e
        else:
            pos = self.p[ok] + v0 * age + 0.5 * a * age * age
            vel = v0 + a * age
        fr = None
        if L["flip"] == "Grid4x4":
            if L["mode"] == "OneShot":
                fr = np.minimum(15, (q * 16).astype(int))
            else:
                fr = (self.f0[ok] + (age * self.fps[ok]).astype(int)) % 16
        return dict(pos=pos, vel=vel, size=seq(L["size"], q), alpha=1 - seq(L["tr"], q), col=cseq(L["col"], q) * (L.get("bright") or 1),
                    rot=self.rot[ok] + self.spin[ok] * age, fr=fr, L=L)


# ------------------------------------------------------------------------------------------------ a frame's draw list
class View:
    def __init__(self, eye, fwd, w, h, fov=None, scale=None):
        self.eye = np.asarray(eye, float)
        f = np.asarray(fwd, float)
        self.f = f / np.linalg.norm(f)
        r = np.cross(self.f, UP)
        self.r = r / np.linalg.norm(r)
        self.u = np.cross(self.r, self.f)
        self.w, self.h = w, h
        self.k = scale or (h / 2) / math.tan(math.radians(fov / 2))
        self.M = np.stack([self.r, self.u, self.f], 1)

    def cam(self, p):
        return (np.asarray(p, float) - self.eye) @ self.M

    def px(self, p):
        v = self.cam(p)
        return self.w / 2 + v[0] / v[2] * self.k, self.h / 2 - v[1] / v[2] * self.k, v[2]


class Blend:
    """collects see-through quads of one view, then sorts them far to near"""

    def __init__(self, view):
        self.v, self.items = view, []

    def quad(self, c, uv, col, alpha, le, z, tex, depth):
        """c: (n, 4, 3) camera-space corners in order round the quad; uv the same (texels) or None"""
        self.items.append((c, uv, col, alpha, le, z, tex, depth))

    def flush(self, R, texs):
        if not self.items:
            return
        V, U, C, X, T, D = [], [], [], [], [], []
        order = [0, 1, 2, 0, 2, 3]
        for c, uv, col, alpha, le, z, tex, depth in self.items:
            n = len(c)
            V.append(c[:, order].reshape(-1, 9))
            U.append((uv[:, order] if uv is not None else np.zeros((n, 6, 2))).reshape(-1, 6))
            C.append(np.repeat(np.concatenate([np.broadcast_to(col, (n, 3)), np.broadcast_to(np.reshape(alpha, (-1, 1)), (n, 1))], 1), 2, 0))
            X.append(np.repeat(np.array([[le, z]] * n, float), 2, 0))
            T.append(np.full(n * 2, tex, np.int32))
            D.append(np.repeat(depth, 2))
        o = np.argsort(-np.concatenate(D), kind="stable")
        V, U, C, X = (np.ascontiguousarray(np.concatenate(a)[o], np.float32) for a in (V, U, C, X))
        T = np.ascontiguousarray(np.concatenate(T)[o], np.int32)
        R["blend"](V.ctypes.data, U.ctypes.data, C.ctypes.data, X.ctypes.data, T.ctypes.data, len(T), texs)


def pick_level(levels, px):
    """the halved copy whose sheet cell is about as many texels as the particle is pixels wide"""
    i = 0
    cell = levels[0][1] / 4
    while i + 1 < len(levels) and cell > px * 1.5:
        i, cell = i + 1, cell / 2
    return levels[i]


def add_particles(bl, view, got, tex):
    L = got["L"]
    levels = tex.of(L["tex"]) if L["tex"] else None
    c = view.cam(got["pos"])
    keep = (c[:, 2] > 0.6) & (got["alpha"] > 0.004) & (got["size"] > 0.01)
    if not keep.any():
        return
    n = int(keep.sum())
    c, half, rot, vel = c[keep], got["size"][keep] / 2, got["rot"][keep], got["vel"][keep]
    X, Y = np.repeat([[1.0, 0, 0]], n, 0), np.repeat([[0, 1.0, 0]], n, 0)
    if L["orient"] == "VelocityPerpendicular":
        w = vel / np.maximum(np.linalg.norm(vel, axis=1, keepdims=True), 1e-9)
        wx = side_of(w)
        X, Y = wx @ view.M, np.cross(w, wx) @ view.M
    elif L["orient"] == "FacingCameraWorldUp":
        Y = np.repeat([UP @ view.M], n, 0)
    elif L["orient"] == "VelocityParallel":
        vv = vel @ view.M
        vv[:, 2] = 0
        X = vv / np.maximum(np.linalg.norm(vv, axis=1, keepdims=True), 1e-9)
        Y = np.stack([-X[:, 1], X[:, 0], np.zeros(n)], 1)
    cs, sn = np.cos(rot)[:, None], np.sin(rot)[:, None]
    A, B = (X * cs + Y * sn) * half[:, None], (Y * cs - X * sn) * half[:, None]
    quad = np.stack([c - A + B, c + A + B, c + A - B, c - A - B], 1)
    uv, ti = None, 0
    if levels:
        px = float(np.max(half * 2 / c[:, 2]) * view.k)
        ti, tw, th = pick_level(levels, px)
        if got["fr"] is not None:
            f = got["fr"][keep]
            u0, v0, du, dv = (f % 4) * tw / 4, (f // 4) * th / 4, tw / 4, th / 4
        else:
            u0, v0, du, dv = np.zeros(n), np.zeros(n), tw, th
        uv = np.stack([np.stack([u0, v0], 1), np.stack([u0 + du, v0], 1), np.stack([u0 + du, v0 + dv], 1), np.stack([u0, v0 + dv], 1)], 1)
    bl.quad(quad, uv, got["col"][keep], got["alpha"][keep], L["le"], L["z"], ti, c[:, 2] - L["z"])


def ribbon(bl, view, pts, half, uv_u, col, alpha, le, z, levels):
    """a camera-facing band along pts (n, 3) with half widths, colours and alphas per point"""
    c = view.cam(pts)
    if (c[:, 2] < 0.6).any() or len(c) < 2:
        return
    d = np.gradient(c[:, :2] / c[:, 2:], axis=0)
    ln = np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    nrm = np.concatenate([np.stack([-d[:, 1], d[:, 0]], 1) / ln, np.zeros((len(c), 1))], 1) * np.reshape(half, (-1, 1))
    a, b = c + nrm, c - nrm
    quad = np.stack([a[:-1], a[1:], b[1:], b[:-1]], 1)
    ti, uv = 0, None
    if levels:
        ti, tw, th = levels[0]
        u = np.asarray(uv_u) * tw
        t0, t1 = np.zeros(len(u) - 1), np.full(len(u) - 1, float(th))
        uv = np.stack([np.stack([u[:-1], t0], 1), np.stack([u[1:], t0], 1), np.stack([u[1:], t1], 1), np.stack([u[:-1], t1], 1)], 1)
    bl.quad(quad, uv, (col[:-1] + col[1:]) / 2, (alpha[:-1] + alpha[1:]) / 2, le, z, ti, (c[:-1, 2] + c[1:, 2]) / 2 - z)


def add_beam(bl, view, b, tex, t):
    p0, p1 = np.array(b["p0"], float), np.array(b["p1"], float)
    n = max(2, int(b["seg"]) + 1)
    s = np.linspace(0, 1, n)[:, None]
    q0, q1 = p0 + np.array(b["a0"], float) * b["c0"], p1 - np.array(b["a1"], float) * b["c1"]
    pts = (1 - s) ** 3 * p0 + 3 * (1 - s) ** 2 * s * q0 + 3 * (1 - s) * s * s * q1 + s ** 3 * p1
    s = s[:, 0]
    levels = tex.of(b["tex"]) if b["tex"] else None
    length = float(np.linalg.norm(np.diff(pts, axis=0), axis=1).sum())
    rep = max(0.01, b["tl"]) if b.get("tm") == "Stretch" else length / max(0.01, b["tl"])
    for i in range(n - 1):  # (each piece keeps its texture inside the sheet: the strips tile along their length)
        u0 = (s[i] * rep - t * b["tsp"]) % 1.0
        u1 = min(1.0, u0 + (s[i + 1] - s[i]) * rep)
        e = s[i:i + 2]
        ribbon(bl, view, pts[i:i + 2], (b["w0"] + (b["w1"] - b["w0"]) * e) / 2, [u0, u1], cseq(b["col"], e) * b["bright"], 1 - seq(b["tr"], e), b["le"], b["z"], levels)


def add_trail(bl, view, tr, tex, now):
    look = tr["look"]
    pts = [q for q in tr["pts"] if now - q[0] <= look["life"]]
    if len(pts) < 2:
        return
    run, bands = [pts[0]], []
    for q in pts[1:]:  # (a trail switched off and on again starts a new band)
        if q[3]:
            bands.append(run)
            run = []
        run.append(q)
    bands.append(run)
    levels = tex.of(look["tex"]) if look["tex"] else None
    for run in bands:
        if len(run) < 2:
            continue
        run = run[::-1]
        age = np.array([(now - q[0]) / look["life"] for q in run])
        a, b = np.array([q[1] for q in run]), np.array([q[2] for q in run])
        half = np.linalg.norm(a - b, axis=1) / 2 * seq(look["ws"], age)
        mid = (a + b) / 2
        if np.linalg.norm(mid[0] - mid[-1]) < 0.05:
            continue
        ribbon(bl, view, mid, half, age / max(age[-1], 1e-6), cseq(look["col"], age) * look["bright"], 1 - seq(look["tr"], age), look["le"], 0, levels)


# ------------------------------------------------------------------------------------------------ the raster threads
def facing(v, eye):
    nr = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    return (nr * (eye - v[:, 0])).sum(1) > 0


class Painter:
    """one thread's own Lua state and buffers"""

    def __init__(self):
        import lupa.luajit21 as lj
        self.rt = lj.LuaRuntime(unpack_returned_tuples=True)
        with open(os.path.join(HERE, "film_raster.lua"), encoding="utf-8") as fh:
            self.R = self.rt.execute(fh.read())
        self.buf = {}
        self.texs, self.ntex = None, -1

    def tex_table(self, tex):
        n = len(tex.list)
        if self.ntex != n:
            self.ntex = n
            self.texs = self.rt.table_from([self.rt.table_from(list(e)) for e in tex.list[:n]])
        return self.texs

    def paint(self, view, scene, tex, style, only=None):
        w, h = view.w * SS, view.h * SS
        if (w, h) not in self.buf:
            self.buf[(w, h)] = (np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32), np.zeros((h, w), np.int32), np.zeros((h // SS, w // SS, 3), np.uint8))
        col, dep, ids, out = self.buf[(w, h)]
        R = self.R
        R["begin"](w, h, col.ctypes.data, dep.ctypes.data, ids.ctypes.data, view.k * SS, view.k * SS)
        la = np.array([list(l["at"]) + [c * l["b"] for c in l["col"]] + [l["r"]] for l in scene["lights"]], np.float32).reshape(-1, 7)
        st = np.array([style["cell"], *style["floor"], *style["haze"], *style["sky"]], np.float32)
        R["back"](*(float(v) for v in (*view.eye, *view.r, *view.u, *view.f)), st.ctypes.data, la.ctypes.data, len(la))
        V, C, I, sh, glass = [], [], [], [], []
        for q in scene["parts"]:
            if only is not None and (q["unit"] not in only or q["person"]):
                continue
            if q["a"] < 0.98:
                glass.append(q)
                continue
            V.append(q["v"])
            C.append(q["c"])
            I.append(np.full(len(q["v"]), q["unit"] + 10, np.int32))
            if q["shadow"]:
                sh.append(q["v"])
        if sh:  # (only parts the game lets cast a shadow: the trainer; pets and effects cast none)
            s = np.concatenate(sh)
            s = s - SUN * (s[..., 1:2] / SUN[1])
            s[..., 1] = 0.01
            s = np.ascontiguousarray(view.cam(s.reshape(-1, 3)).reshape(-1, 9), np.float32)
            R["shadow"](s.ctypes.data, len(s), 0.72)
        if V:
            v, c, i = np.concatenate(V), np.concatenate(C), np.concatenate(I)
            f = facing(v, view.eye)
            vv = np.ascontiguousarray(view.cam(v[f].reshape(-1, 3)).reshape(-1, 9), np.float32)
            c, i = np.ascontiguousarray(c[f], np.float32), np.ascontiguousarray(i[f], np.int32)
            R["tris"](vv.ctypes.data, c.ctypes.data, i.ctypes.data, len(i))
        for f in scene["flash"]:
            if only is None or f["unit"] in only:
                R["tint"](f["unit"] + 10, *(float(x) for x in f["fc"]), 1 - f["ft"])
        bl = Blend(view)
        for q in glass:
            f = facing(q["v"], view.eye)
            if f.any():
                vv = view.cam(q["v"][f].reshape(-1, 3)).reshape(-1, 3, 3)
                bl.quad(vv[:, [0, 1, 2, 2]], None, q["c"][f], np.full(int(f.sum()), q["a"]), 0, 0.02, 0, vv[:, :, 2].mean(1))
        for d in scene["discs"]:
            levels = tex.of(d["tex"])
            if not levels:
                continue
            M = np.array(d["R"], float).reshape(3, 3)
            c0 = np.array(d["at"], float) + M[:, 0] * (d["size"][0] / 2 + 0.01)
            y, z = M[:, 1] * d["size"][1] / 2, M[:, 2] * d["size"][2] / 2
            quad = view.cam(np.array([c0 - y + z, c0 + y + z, c0 + y - z, c0 - y - z])).reshape(1, 4, 3)
            if quad[..., 2].min() < 0.6:
                continue
            ti, tw, th = levels[0]
            k = tw / 1024.0
            u0, v0, du, dv = d["ro"][0] * k, d["ro"][1] * k, d["rs"][0] * k, d["rs"][1] * k
            uv = np.array([[[u0, v0], [u0 + du, v0], [u0 + du, v0 + dv], [u0, v0 + dv]]])
            bl.quad(quad, uv, np.array([d["col"]]), np.array([1 - d["tr"]]), 0, 0.03, ti, quad[:, :, 2].mean(1) + 0.5)
        for got in scene["dots"]:
            add_particles(bl, view, got, tex)
        for b in scene["beams"]:
            add_beam(bl, view, b, tex, scene["t"])
        for tr in scene["trails"]:
            add_trail(bl, view, tr, tex, scene["t"])
        bl.flush(R, self.tex_table(tex))
        R["down"](out.ctypes.data)
        return out.copy()


# ------------------------------------------------------------------------------------------------ words
class Fonts:
    def __init__(self):
        self.c = {}

    def __call__(self, size, face="FredokaOne-Regular.ttf"):
        size = max(6, int(round(size)))
        if (size, face) not in self.c:
            self.c[(size, face)] = ImageFont.truetype(os.path.join(HERE, "fixtures", "fonts", face), size)
        return self.c[(size, face)]


FONT = Fonts()
SMALL = "Nunito-Regular.ttf"


def rgb(c, a=1.0):
    return tuple(int(max(0, min(1, v)) * 255) for v in c) + (int(max(0, min(1, a)) * 255),)


def paint_gui(img, view, guis):
    """BillboardGuis (all AlwaysOnTop in this game): a box of screen pixels at a 3D point, StudsOffset in camera space"""
    dr = ImageDraw.Draw(img, "RGBA")
    todo = []
    for g in guis:
        at = np.array(g["at"], float) + view.r * g["so"][0] + view.u * g["so"][1] - view.f * g["so"][2]
        if view.cam(at)[2] > 0.5:
            x, y, z = view.px(at)
            todo.append((z, x, y, g))
    for z, x, y, g in sorted(todo, key=lambda e: -e[0]):
        gw = g["sz"][0] * GUI + g["sz"][2] * view.k / z
        gh = g["sz"][1] * GUI + g["sz"][3] * view.k / z
        ox, oy = x - gw / 2 + g["szo"][0] * gw, y - gh / 2 - g["szo"][1] * gh
        for n in sorted(g["nodes"], key=lambda n: n.get("z", 1)):
            x0, y0, x1, y1 = ox + n["x"] * GUI, oy + n["y"] * GUI, ox + (n["x"] + n["w"]) * GUI, oy + (n["y"] + n["h"]) * GUI
            text = n.get("text")
            if n.get("sc") and not text and n["bt"] < 1:
                s = max(1, round(n["sw"] * GUI))
                dr.rectangle((round(x0 - s), round(y0 - s), round(x1 + s) - 1, round(y1 + s) - 1), fill=rgb(n["sc"], 1 - n.get("st", 0)))
            if n["bt"] < 1 and x1 - x0 >= 0.4 and y1 - y0 >= 0.4:
                dr.rectangle((round(x0), round(y0), max(round(x0), round(x1) - 1), max(round(y0), round(y1) - 1)), fill=rgb(n["bg"], 1 - n["bt"]))
            if text:
                a = 1 - n.get("tt", 0)
                kw = {}
                if n.get("sc") and n["bt"] >= 1:
                    kw = dict(stroke_width=max(1, round(n["sw"] * GUI)), stroke_fill=rgb(n["sc"], a))
                dr.text(((x0 + x1) / 2, (y0 + y1) / 2), text, font=FONT(n["ts"] * GUI * 0.86), fill=rgb(n["tc"], a), anchor="mm", **kw)


# ------------------------------------------------------------------------------------------------ the film
class Film:
    def __init__(self, path, src, tag):
        self.path, self.src, self.tag = path, src, tag
        with gzip.open(path, "rt", encoding="utf-8") as fh:
            self.o = json.loads(fh.readline()[2:])
            names = json.loads(fh.readline()[2:])
        self.fps = self.o["fps"]
        self.raid = self.o["mode"] == "Raid"
        sheets = os.path.join(ROOT, "blender", "vfx", "out")
        if not os.path.isdir(sheets):  # (git-ignored: the rendered sheets live in the main checkout)
            common = subprocess.run(["git", "-C", ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True, text=True, encoding="utf-8").stdout.strip()
            sheets = os.path.join(os.path.dirname(common), "nimbus-climb", "blender", "vfx", "out")
        self.tex = Textures(sheets, names)
        self.shapes = Shapes(os.path.join(ROOT, "blender", "out"))
        self.staged = "; ".join(film_scenes.staged(self.o))
        self.note = self.o.get("note_now") if tag in ("now", "long") else None  # (it tells what TODAY's move does)
        self.style = STONE if self.o["mode"] == "Dungeon" else SAND
        self.scan()

    def model(self, unit):
        """the dump's name of a unit's model: a raid boss is -2 (its model has no unit number)"""
        return -2 if self.raid and unit == self.foe else unit

    def owner(self, piece, t):
        """whose effect a pooled piece shows at time t: the last one that took it (None: a dust puff, a streak, an arrow)"""
        got = None
        for t0, unit in self.took.get(piece, ()):
            if t0 > t + 1e-6:
                break
            got = unit
        return got

    def server_hit(self, land):
        """the server's hit behind my bite that lands at `land` -> (its time | None, whether a Double strike came with it)"""
        dsh = [x for x in self.dash if x["unit"] == self.mine and abs(x["land"] - land) < 0.02 and x["ok"]]
        before = dsh[-1]["t"] if dsh else land  # (the client was told before it planned the run)
        mine = [s for s in self.srv if s["kind"] == "Hit" and s["a"] == self.mine]
        hit = [s["t"] for s in mine if s["what"] == "-" and s["t"] < before]
        return (hit[-1], any(s["what"] == "double" and abs(s["t"] - hit[-1]) < 0.02 for s in mine)) if hit else (None, False)

    def scan(self):
        """first pass: the bites and the messages, so the line under the picture knows what comes"""
        self.bites, self.srv, self.dash, self.kits, self.nums, self.old = [], [], [], [], [], []
        self.hp, self.units, self.undrawn = {}, [], {}
        self.flashes, self.tinted, self.glows, self.falls, self.max = [], {}, 0, [], {}
        glows = 0
        t = 0.0
        self.n, self.mine = 0, 1
        num = float
        with gzip.open(self.path, "rt", encoding="utf-8") as fh:
            for line in fh:
                k = line[0]
                if k == "V":
                    f = line.rstrip("\n").split(",")
                    if f[1] == "bite":
                        self.bites.append(dict(t=num(f[2]), unit=int(num(f[3])), to=int(num(f[4])), gap=num(f[5]), run=num(f[6]), paws=num(f[7]), through=f[8] == "true",
                                               dir=(num(f[10]), num(f[11])), land=num(f[12]), pose=f[13]))
                    elif f[1] == "srv":
                        self.srv.append(dict(t=num(f[2]), kind=f[3], a=int(num(f[4])), b=int(num(f[5])), what=f[7]))
                    elif f[1] == "dash":
                        self.dash.append(dict(t=num(f[2]), unit=int(num(f[3])), ok=f[4] == "true", state=f[5], land=num(f[6]), reach=num(f[7]), start=num(f[8])))
                    elif f[1] == "kit":
                        self.kits.append(dict(t=num(f[2]), unit=int(num(f[3])), attack=f[4], due=num(f[5]), ids=[e.split(":") for e in f[6].split(";") if e]))
                    elif f[1] == "play" and f[4] == "Melee" and f[7] == "false":
                        self.old.append(dict(t=num(f[2]), unit=int(num(f[3])), land=num(f[6])))
                    elif f[1] == "num":
                        self.nums.append(dict(t=num(f[2]), unit=int(num(f[3]))))
                    elif f[1] == "flash":
                        self.flashes.append((num(f[2]), int(num(f[3]))))
                    elif f[1] == "ko":
                        self.falls.append((num(f[2]), int(num(f[3]))))
                    elif f[1] == "units":
                        self.units = json.loads(line.split(",", 2)[2])
                    elif f[1] == "undrawn":
                        self.undrawn = json.loads(line.split(",", 2)[2])
                elif k == "F":
                    t = num(line.split(",")[2])
                    self.n += 1
                    glows = 0
                elif k == "d":
                    glows += 1
                    self.glows = max(self.glows, glows)
                elif k == "h":
                    u = json.loads(line[2:])["unit"]
                    self.tinted.setdefault(u, set()).add(self.n)
                elif k == "u":
                    f = line.rstrip("\n").split(",")
                    self.hp.setdefault(int(f[1]), []).append((t, num(f[3])))
                    self.max[int(f[1])] = num(f[4])
                    if f[-1] == "1":
                        self.mine = int(f[1])
        self.secs = t
        self.took = {}
        for e in sorted(self.kits, key=lambda e: e["t"]):
            for _, pid in e["ids"]:
                self.took.setdefault(int(pid), []).append((e["t"], e["unit"]))
        # the probe's rule tells the tail of a bite once more when the next one is already planned: not a bite of its own
        self.bites = [b for b in self.bites if b["t"] >= b["land"] - 0.02]
        self.my = [b for b in self.bites if b["unit"] == self.mine]
        self.foe = self.my[0]["to"] if self.my else next((u[0] for u in self.units if u[1] == 2), 2)
        # a bite with no run: the dash was refused (no room), the client played the older move at the hit
        self.old = [e for e in self.old if e["unit"] == self.mine and e["land"] > 0]
        # the landings of my pet: what every "time to the bite" counts to
        lands = sorted({round(d["land"], 3) for d in self.dash if d["unit"] == self.mine and d["ok"]} | {round(b["land"], 3) for b in self.my} | {round(e["land"], 3) for e in self.old})
        self.lands = [v for v in lands if v <= self.secs + 0.4]

    def frames(self):
        """second pass: one draw list per frame, the particles played forward on the way"""
        rng = np.random.default_rng(int(self.o.get("seed", 13)))
        meta, batches, acc, trails, bar = {}, {}, {}, {}, None
        now, cur = 0.0, None
        with gzip.open(self.path, "rt", encoding="utf-8") as fh:
            for line in fh:
                k = line[0]
                if cur is not None and (k in "ECTF" or (k == "V" and not line.startswith("V,bite"))):
                    yield self.finish(cur, batches, trails)
                    cur = None
                if k == "p":
                    f = line.split(",")
                    cur["p"].append((meta[f[1]], np.array(f[2:], float)))
                elif k == "P":
                    f = line.rstrip("\n").split(",")
                    meta[f[1]] = dict(id=int(f[1]), unit=int(f[2]), shape=f[3], mat=f[4], name=f[5], key=f[6], part=f[7], group=f[8] == "1", shadow=f[9] == "1")
                elif k == "F":
                    f = line.split(",")
                    now = float(f[2])
                    cur = dict(i=int(f[1]), t=now, fov=float(f[3]), eye=np.array(f[4:7], float), look=np.array(f[7:10], float),
                               p=[], u={}, beams=[], discs=[], lights=[], flash=[], gui=[], bites=[], bar=bar)
                elif k == "B":
                    f = line.rstrip("\n").split(",", 3)
                    bar = cur["bar"] = (int(f[1]), int(f[2]), f[3])
                elif k == "u":
                    f = line.rstrip("\n").split(",")
                    cur["u"][int(f[1])] = dict(side=int(f[2]), hp=float(f[3]), max=float(f[4]), pose=f[6], dash=f[8], at=np.array(f[10:13], float))
                elif k == "V":
                    if cur is not None:
                        cur["bites"].append(int(float(line.split(",")[3])))
                elif k == "E":
                    f = line.split(",", 4)
                    batches.setdefault(f[2], []).append(Batch(rng, json.loads(f[4]), int(f[3]), float(f[1])))
                elif k == "R":
                    f = line.split(",", 2)
                    L = json.loads(f[2])
                    a = acc.get(f[1], rng.uniform()) + L["rate"] / self.fps
                    acc[f[1]] = a - int(a)
                    have = batches.setdefault(f[1], [])
                    if L["lock"]:
                        at = np.array(L["at"], float)
                        for b in have:
                            b.p, b.at = b.p + (at - b.at), at
                    if int(a):
                        have.append(Batch(rng, L, int(a), now))
                elif k == "C":
                    batches.pop(line.strip().split(",")[1], None)
                elif k == "T":
                    trails.pop(int(line.strip().split(",")[1]), None)
                elif k == "b":
                    cur["beams"].append(json.loads(line[2:]))
                elif k == "t":
                    q = json.loads(line[2:])
                    tr = trails.get(q["id"])
                    if q["on"]:
                        if tr is None:
                            tr = trails[q["id"]] = dict(look=q, pts=[], on=False)
                        tr["look"] = q
                        tr["pts"] = [e for e in tr["pts"] if now - e[0] <= q["life"] + 0.05]
                        tr["pts"].append((now, np.array(q["a"], float), np.array(q["b"], float), not tr["on"]))
                    if tr is not None:
                        tr["on"] = q["on"]
                elif k in "dlhg":
                    cur[{"d": "discs", "l": "lights", "h": "flash", "g": "gui"}[k]].append(json.loads(line[2:]))
        if cur is not None:
            yield self.finish(cur, batches, trails)

    def geometry(self, cur):
        """the frame's world triangles with their light (worked out once, by whoever needs it first)"""
        if "parts" in cur:
            return cur["parts"]
        parts, lit = [], []
        for m, a in cur["p"]:
            v, tc, un = self.shapes.get(m["shape"], m["key"], m["part"])
            size, R, col = a[0:3], a[6:15].reshape(3, 3), a[15:18]
            if m["shape"] == "Ball":
                size = np.full(3, size.min())
            person = m["shadow"] and not m["key"] and m["name"] in TRAINER
            if person:
                col = np.array(TRAINER[m["name"]])
            alpha = 1 - a[18]
            if m["mat"] == "Glass":
                alpha = min(alpha, 0.82)
            elif m["mat"] == "ForceField":
                alpha = alpha * 0.3
            q = dict(id=m["id"], v=(v * size) @ R.T + a[3:6], c=np.broadcast_to(col, (len(v), 3)) if tc is None else tc * col, a=alpha, unit=m["unit"], shadow=m["shadow"],
                     group=m["group"], name=m["name"], key=m["key"], person=person)
            parts.append(q)
            if m["mat"] != "Neon":  # (Neon glows by itself)
                n = un / np.maximum(size, 1e-6)
                lit.append((q, (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)) @ R.T))
        if lit:
            n = np.concatenate([e[1] for e in lit])
            k = np.repeat((AMB + 0.08 * n[:, 1] + DIF * np.maximum(0, n @ SUN))[:, None], 3, 1)
            if cur["lights"]:
                mid = np.concatenate([q["v"].mean(1) for q, _ in lit])
                for l in cur["lights"]:
                    d = np.array(l["at"], float) - mid
                    r = np.sqrt((d * d).sum(1))
                    near = r < l["r"]
                    d, r = d[near], r[near]
                    f = (1 - r / max(l["r"], 0.1)) ** 2 * (0.25 + 0.75 * np.maximum(0, (n[near] * d).sum(1) / np.maximum(r, 0.01)))
                    k[near] += f[:, None] * np.array(l["col"]) * l["b"]
            at = 0
            for q, e in lit:
                q["c"] = np.minimum(q["c"] * k[at:at + len(e)], 1.0)
                at += len(e)
        cur["parts"] = parts
        return parts

    def finish(self, cur, batches, trails):
        """the particles and trails alive now"""
        dots = []
        for eid in list(batches):
            alive = []
            for b in batches[eid]:
                got = b.at_time(cur["t"])
                if got is not None:
                    got["id"] = int(eid)
                    dots.append(got)
                    alive.append(b)
                elif cur["t"] < b.t:
                    alive.append(b)
            batches[eid] = alive
        cur["dots"] = dots
        cur["trails"] = [dict(look=tr["look"], pts=list(tr["pts"])) for tr in trails.values()]
        return cur


LIMB = re.compile(r"_(ArmL|ArmR|WingL|WingR|TierCrown)(_low)?$")


def body_of(cur, unit):
    """a unit's body triangles: no wings, tail, halo, aura (the studio probe's rule), no shield bubble; a boss's arms and wings are no body
    either (client/PetBody LIMBS: a pet dives past a hanging arm at the chest, the caption said "inside by 4 studs")"""
    return [q["v"] for q in cur["parts"] if q["unit"] == unit and not q["group"] and q["a"] > 0.5 and q["name"] != "ShieldCube" and not LIMB.search(q.get("key") or "")]


def mesh_gap(cur, me, foe, d):
    """the bite on the true triangles: from the front-most point of the biter's body along the attack line to the first
    surface of the enemy's body inside a 1.2-stud square round that point. minus = inside, None = nothing there.
    -> (that, how far the point is over the top of the enemy's body: a big pet can bite over a small one's head)"""
    mine, his = body_of(cur, me), body_of(cur, foe)
    if not mine or not his:
        return None, 0.0
    d = np.array([d[0], 0.0, d[1]])
    lat = np.cross(d, UP)
    v = np.concatenate(mine).reshape(-1, 3)
    nose = v[np.argmax(v @ d)]
    t = np.concatenate(his)
    q = np.stack([(t - nose) @ lat, (t - nose)[..., 1], (t - nose) @ d], -1)
    best = None
    for a in np.linspace(-0.6, 0.6, 5):
        for b in np.linspace(-0.6, 0.6, 5):
            x, y = q[..., 0] - a, q[..., 1] - b
            w0 = x[:, 1] * y[:, 2] - x[:, 2] * y[:, 1]
            w1 = x[:, 2] * y[:, 0] - x[:, 0] * y[:, 2]
            w2 = x[:, 0] * y[:, 1] - x[:, 1] * y[:, 0]
            s = w0 + w1 + w2
            hit = (np.abs(s) > 1e-9) & (w0 * s >= 0) & (w1 * s >= 0) & (w2 * s >= 0)
            if hit.any():
                z = float(((w0[hit] * q[hit, 0, 2] + w1[hit] * q[hit, 1, 2] + w2[hit] * q[hit, 2, 2]) / s[hit]).min())
                best = z if best is None else min(best, z)
    return best, float(nose[1] - t[..., 1].max())


def nearest(cur, me, foe, d):
    """(hc-melee-proto) how far apart the two bodies are along the attack line where they are nearest, at any height: level lines 0.25 stud
    apart, across a mouth's width. minus = one in the other, None = no height has both. The bite of a big pet on a small one is told by
    it: its crest is the front-most point and stands over the small one's head, its nose is on it"""
    mine, his = body_of(cur, me), body_of(cur, foe)
    if not mine or not his:
        return None
    d = np.array([d[0], 0.0, d[1]])
    lat = np.cross(d, UP)
    m, t = np.concatenate(mine), np.concatenate(his)
    v = m.reshape(-1, 3)
    nose = v[np.argmax(v @ d)]
    best = None

    def hits(tris, a, y):
        x, h = (tris - nose) @ lat - a, tris[..., 1] - y
        w0 = x[:, 1] * h[:, 2] - x[:, 2] * h[:, 1]
        w1 = x[:, 2] * h[:, 0] - x[:, 0] * h[:, 2]
        w2 = x[:, 0] * h[:, 1] - x[:, 1] * h[:, 0]
        s = w0 + w1 + w2
        k = (np.abs(s) > 1e-9) & (w0 * s >= 0) & (w1 * s >= 0) & (w2 * s >= 0)
        z = (tris[k] - nose) @ d
        return (w0[k] * z[:, 0] + w1[k] * z[:, 1] + w2[k] * z[:, 2]) / s[k]
    for y in np.arange(max(v[:, 1].min(), t[..., 1].min()) + 0.13, min(v[:, 1].max(), t[..., 1].max()), 0.25):
        for a in (-0.31, 0.01, 0.33):
            f, g = hits(m, a, y), hits(t, a, y)
            if len(f) and len(g):
                z = float(g.min() - f.max())
                best = z if best is None else min(best, z)
    return best


def klass(gap, through):
    """the plan's classes; "misses" = nothing of the enemy in front of the mouth at that height"""
    if through:
        return "through"
    if gap is None:
        return "misses"
    return "inside" if gap < -0.75 else ("short" if gap > 0.75 else "touching")


WORDS = {"through": "RAN RIGHT THROUGH", "misses": "BITES THE AIR", "inside": "INSIDE THE ENEMY", "short": "TOO SHORT", "touching": "TOUCHES"}
INK = {"through": (255, 120, 110), "misses": (255, 170, 90), "inside": (255, 120, 110), "short": (255, 200, 90), "touching": (130, 230, 130)}


def base_label(src, build):
    """the plan's name of the build when the game code is that build's (the film tool's own commits change no game code)"""
    def tree(ref):
        r = subprocess.run(["git", "-C", src, "rev-parse", ref + ":nimbus-climb/src"], capture_output=True, text=True)
        return r.stdout.strip() if r.returncode == 0 else None
    return "d069ab50" if "+" not in build and tree("HEAD") and tree("HEAD") == tree("d069ab50") else build


def panel(film, main, side, t, last, label):
    """the picture, the words, the side strip and the line of bites -> one image"""
    img = Image.new("RGB", (W, TOTAL_H), (18, 24, 38))
    img.paste(main, (0, 0))
    dr = ImageDraw.Draw(img, "RGBA")
    y = H
    nxt = next((v for v in film.lands if v > t - 0.004), None)
    dr.text((12, y + 4), film.o["title"], font=FONT(18), fill=(255, 247, 230))
    dr.text((12, y + 25), "real game code, drawn offline, not a Roblox recording   |   build %s   |   look: %s   |   %d fps, %d ms delay" % (label, film.tag, film.fps, round(film.o["delay"] * 1000)),
            font=FONT(13, SMALL), fill=(178, 190, 214))
    if film.note:
        dr.text((12, y + 43), film.note, font=FONT(13, SMALL), fill=(255, 214, 102))
    dr.text((12, y + (60 if film.note else 43)), "set up for this film: " + film.staged, font=FONT(13, SMALL), fill=(178, 190, 214))
    old = next((e for e in film.old if 0 <= t - e["land"] < 0.45), None)
    if old:
        dr.text((W - 12, y + 4), "BITE!  no run at all: the old move, on the spot", font=FONT(18), fill=INK["misses"], anchor="ra")
    elif last and t - last["t"] < 0.45:
        shout = "DOUBLE BITE!" if last["double"] else "BITE!"
        words = "%s  the mouth: %s" % (shout, WORDS[last["k"]])
        if last["k"] not in ("through", "misses"):
            words += "  (%.1f studs)" % abs(last["gap"])
        elif last["k"] == "misses" and last["over"] > 0.2:
            words = "%s  the mouth: %.1f STUDS OVER ITS HEAD" % (shout, last["over"])
        dr.text((W - 12, y + 4), words, font=FONT(18), fill=INK[last["k"]], anchor="ra")
    elif any(-0.004 <= t - v < 0.09 for v in film.lands):  # (the frame or two before the bite is measured)
        dr.text((W - 12, y + 4), "BITE!", font=FONT(18), fill=(255, 214, 102), anchor="ra")
    elif nxt is not None and nxt - t < 1.2:
        dr.text((W - 12, y + 4), "time to the bite  %.2f s" % max(0, nxt - t), font=FONT(18), fill=(255, 214, 102), anchor="ra")
    y += CAP_H
    img.paste(side, (0, y))
    dr.text((8, y + 3), "the same moment from the side" + (" (only my pet and its enemy)" if len(film.units) > 2 else ""), font=FONT(13, SMALL), fill=(20, 30, 50) if film.style is SAND else (235, 235, 245))
    y += SIDE_H

    def x(s):
        return 14 + (W - 28) * s / max(film.secs, 0.1)
    dr.rectangle((14, y + 15, W - 14, y + 18), fill=(70, 84, 112))
    for s in film.srv:
        if s["kind"] == "Hit" and s["a"] == film.mine and s["what"] == "-" and s["t"] > 0:
            dr.rectangle((x(s["t"]) - 1, y + 9, x(s["t"]) + 1, y + 24), fill=(110, 190, 255))
    for v in film.lands:
        if v <= film.secs:
            c = next((INK[b["k"]] for b in film.my if abs(b["land"] - v) < 0.02 and "k" in b), (255, 214, 102)) if v <= t else (255, 214, 102)
            dr.polygon([(x(v), y + 9), (x(v) - 6, y + 1), (x(v) + 6, y + 1)], fill=c)
            dr.rectangle((x(v) - 1, y + 9, x(v) + 1, y + 24), fill=(255, 214, 102))
    dr.rectangle((x(t) - 1, y + 2, x(t) + 1, y + 27), fill=(255, 255, 255))
    f = FONT(11, SMALL)
    dr.text((14, y + 25), "blue: the server's hit", font=f, fill=(110, 190, 255))
    dr.text((140, y + 25), "gold: the bite lands on the screen", font=f, fill=(255, 214, 102))
    dr.text((W - 14, y + 25), "%.2f s" % t, font=f, fill=(178, 190, 214), anchor="ra")
    return img


def boss_bar(img, cur, film):
    """a raid boss has no plate in the world: its bar is on the HUD. Here a plain frame round what the HUD shows: how many
    of its blocks are lit, and its words"""
    if not film.raid or not cur["bar"]:
        return
    lit, count, words = cur["bar"]
    dr = ImageDraw.Draw(img, "RGBA")
    w, h, x0, y0 = 300, 12, (W - 300) // 2, 12
    dr.rectangle((x0 - 3, y0 - 3, x0 + w + 2, y0 + h + 2), fill=(94, 58, 27))
    for i in range(count):
        a, b = x0 + round(i * w / count), x0 + round((i + 1) * w / count) - 2
        dr.rectangle((a, y0, b, y0 + h - 1), fill=(214, 74, 84) if i < lit else (48, 30, 22))
    dr.text((W // 2, y0 + h + 13), "%s   %s" % (str(film.o.get("boss", "boss")).replace("_", " ").upper(), words), font=FONT(13), fill=(255, 247, 230), anchor="mm", stroke_width=2, stroke_fill=(48, 30, 22))


def draw(dump_path, base, src=ROOT, tag="now", gif=True, stills=None, stills_dir=None):
    with open(dump_path + ".keys") as fh:
        keys = fh.read().split()
    bad = [k for k in keys if not film_meshes.ok(k)]
    if bad:
        print("film_draw: these meshes are not the game's, no film: %s" % bad)
        return 1
    film = Film(dump_path, src, tag)
    name = os.path.basename(base)
    label = base_label(src, film.o["build"])
    print("%s: %d frames, %.2f s, %d bites of my pet, %d meshes equal to the shipped ones" % (name, film.n, film.secs, len(film.my), len(keys)), flush=True)
    # the strip's camera: square on to my pet's attack line, my pet on the left
    d = np.array([film.my[0]["dir"][0], 0.0, film.my[0]["dir"][1]]) if film.my else np.array([0, 0, -1.0])
    across = np.cross(UP, d)
    side = {}
    tl = threading.local()
    feet, low = {}, []
    frames, shot, pend = [], [], []
    last = None
    want = {min(film.n, max(1, int(round(s * film.fps)))) for s in stills} if stills else None
    me, foe = film.mine, film.foe

    def job(cur, last):
        film.geometry(cur)
        if not hasattr(tl, "p"):
            tl.p = Painter()
        view = View(cur["eye"], cur["look"], W, H, fov=cur["fov"])
        main = Image.fromarray(tl.p.paint(view, cur, film.tex, film.style))
        paint_gui(main, view, cur["gui"])
        boss_bar(main, cur, film)
        far = 400.0
        c = np.array([side["mid"][0], side["tall"] / 2 - 0.9, side["mid"][2]])
        sv = View(c - across * far, across, W, SIDE_H, scale=SIDE_H / side["tall"] * far)
        near = cur
        if len(film.units) > 2:  # (a crowd: the strip shows only the effects of my pet and its enemy)
            def ours(q):
                return film.owner(q["id"], cur["t"]) in (None, me, foe)
            near = dict(cur, parts=[q for q in cur["parts"] if ours(q)], dots=[q for q in cur["dots"] if ours(q)], discs=[q for q in cur["discs"] if ours(q)])
        strip = tl.p.paint(sv, near, film.tex, film.style, only={me, film.model(foe), -1})
        strip = Image.fromarray(strip)
        # the floor seen square from the side is a line: the ground under it is filled in, so a floating pet shows
        ImageDraw.Draw(strip).rectangle((0, SIDE_H - round(0.9 / side["tall"] * SIDE_H), W, SIDE_H), fill=tuple(int(v * 205) for v in film.style["floor"]))
        return panel(film, main, strip, cur["t"], last, label)

    def take(f):
        img = f[1].result()
        if want is not None:
            p = os.path.join(stills_dir, "%s_%05.2f.png" % (name, f[2]))
            img.save(p)
            shot.append(p)
        else:
            frames.append(zlib.compress(img.tobytes(), 1))
            if len(frames) % 60 == 0:
                print("  %d / %d" % (len(frames), film.n), flush=True)

    pool = cf.ThreadPoolExecutor(THREADS)
    for cur in film.frames():
        if not side or cur["bites"] or cur["i"] % 6 == 0:
            film.geometry(cur)
        if not side:
            top = max(q["v"][..., 1].max() for q in cur["parts"] if q["unit"] == me)
            side["tall"] = float(max(8.0, min(16.0, top + 2.5)))
            half = side["tall"] / SIDE_H * W / 2
            at = cur["u"][foe]["at"] if foe in cur["u"] else np.zeros(3)
            side["mid"] = at - d * half * (0.45 if film.raid else 0.3)
        for uid in cur["bites"]:
            for b in film.bites:
                if b["unit"] == uid and abs(b["t"] - cur["t"]) < 0.002:
                    b["mesh"], b["over"] = mesh_gap(cur, uid, film.model(b["to"]), b["dir"])
                    b["k"], b["box"] = klass(b["mesh"], b["through"]), klass(b["gap"], b["through"])
                    b["near"] = nearest(cur, uid, film.model(b["to"]), b["dir"])
                    if b["k"] in ("short", "misses") and klass(b["near"], False) == "touching":
                        b["k"], b["mesh"] = "touching", b["near"]
                    if uid == me:
                        last = dict(t=cur["t"], k=b["k"], gap=b["mesh"] or 0, over=b["over"], double=film.server_hit(b["land"])[1])
        for uid, u in cur["u"].items():
            if cur["i"] % 6 == 0 and uid == me:
                low.append(float(min(v[..., 1].min() for v in body_of(cur, me))))
            if cur["i"] % 6 == 0 and u["dash"] == "out" and u["pose"] in ("IdleBattle", "nil"):
                lo = [v[..., 1].min() for v in body_of(cur, uid)]
                if lo:
                    feet.setdefault(uid, []).append(float(min(lo)))
        if want is not None and cur["i"] not in want:
            continue
        pend.append((cur["i"], pool.submit(job, cur, last), cur["t"]))
        while len(pend) > THREADS + 2:
            take(pend.pop(0))
    for f in pend:
        take(f)
    pool.shutdown()
    if film.shapes.missing or film.tex.missing:
        print("drawn as plain boxes: %s; sheets missing: %s" % (sorted(film.shapes.missing), sorted(film.tex.missing)))
    numbers = measure(film, feet, low, label)
    if want is not None:
        print("\n".join(shot))
        return 0
    with open(base + ".json", "w", encoding="utf-8", newline="\n") as fh:
        json.dump(numbers, fh, indent=1)
    encode(base, frames, film.fps, gif)
    sheet(base, film.lands, film.secs)
    print(json.dumps(numbers["summary"]))
    return 0


def tagged(raw, text, ink):
    img = Image.frombytes("RGB", (W, TOTAL_H), zlib.decompress(raw))
    dr = ImageDraw.Draw(img, "RGBA")
    f = FONT(20)
    dr.rectangle((10, 10, 26 + dr.textlength(text, font=f), 40), fill=(18, 24, 38, 215))
    dr.text((18, 25), text, font=f, fill=ink, anchor="lm")
    return img.tobytes()


def encode(base, frames, fps, gif):
    mp4 = base + ".mp4"
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, TOTAL_H), "-r", "60", "-i", "-", "-an",
           "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-threads", "4", mp4]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    rep = max(1, round(60 / fps))
    for text, ink, k in (("FULL SPEED", (255, 247, 230), 1), ("HALF SPEED", (130, 210, 255), 2)):
        for raw in frames:
            b = tagged(raw, text, ink)
            for _ in range(rep * k):
                p.stdin.write(b)
    p.stdin.close()
    if p.wait():
        raise SystemExit("ffmpeg failed")
    print("wrote %s (%.1f MB)" % (mp4, os.path.getsize(mp4) / 1e6))
    if gif:
        g = base + ".gif"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf",
                        "fps=20,scale=480:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle", g], check=True)
        print("wrote %s (%.1f MB)" % (g, os.path.getsize(g) / 1e6))


def sheet(base, lands, secs):
    """a contact sheet out of the finished mp4 (its full-speed part): two bites of the film, 0.3 s before to 0.3 s after"""
    pick = [v for v in lands if 0.35 < v < secs - 0.35] or [secs / 2]
    pick = [pick[len(pick) // 3], pick[-1]] if len(pick) > 1 else pick
    pics = []
    for v in pick:
        for d in (-0.3, -0.2, -0.1, 0.02, 0.1, 0.3):
            raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-ss", "%.4f" % (v + d), "-i", base + ".mp4", "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
            pics.append(Image.frombytes("RGB", (W, TOTAL_H), raw).resize((W * 2 // 3, TOTAL_H * 2 // 3), Image.LANCZOS))
    w, h = pics[0].size
    out = Image.new("RGB", (w * 3, h * ((len(pics) + 2) // 3)))
    for i, m in enumerate(pics):
        out.paste(m, ((i % 3) * w, (i // 3) * h))
    p = os.path.join(os.path.dirname(base), "sheets", os.path.basename(base) + ".png")
    os.makedirs(os.path.dirname(p), exist_ok=True)
    out.save(p)
    print("wrote %s" % p)


# ------------------------------------------------------------------------------------------------ the numbers
def pieces_shown(film):
    """effect piece id -> [(t, name)] of every frame (or Emit) it was seen"""
    show, meta, names, t = {}, {}, film.tex.names, 0.0
    with gzip.open(film.path, "rt", encoding="utf-8") as fh:
        for line in fh:
            k = line[0]
            if k == "F":
                t = float(line.split(",")[2])
            elif k == "P":
                f = line.split(",")
                if f[5].startswith("FxCore"):
                    meta[f[1]] = "mesh " + f[5][7:]
            elif k == "p":
                i = line.split(",", 2)[1]
                if i in meta:
                    show.setdefault(int(i), []).append((t, meta[i]))
            elif k == "E":
                f = line.split(",", 4)
                show.setdefault(int(f[2]), []).append((float(f[1]), names.get(json.loads(f[4])["tex"].split("/")[-1], "?") + " x" + f[3]))
            elif k in "bd":
                show.setdefault(json.loads(line[2:])["id"], []).append((t, "beam" if k == "b" else "floor glow"))
    return show


def measure(film, feet, low, label):
    """per bite of my pet: where the mouth is, the run, and when each effect piece shows, all counted from the bite"""
    show = pieces_shown(film)
    kits = sorted(film.kits, key=lambda k: k["t"])
    hp = film.hp.get(film.foe, [])
    rows = []
    for b in film.my:
        L = b["land"]
        fx, n = {}, 0
        kit = [k for k in kits if k["unit"] == film.mine and k["attack"] == "Melee" and abs(k["due"] - L) < 0.03]
        for kind, pid in (kit[-1]["ids"] if kit else []):
            k0 = kit[-1]
            end = min([k["t"] for k in kits if k["t"] > k0["t"] and any(p == pid for _, p in k["ids"])] or [1e9])
            seen = [e for e in show.get(int(pid), []) if k0["t"] - 1e-6 <= e[0] < min(end, L + 1.5)]
            for i in range(1, len(seen)):  # (given back and taken for a dust puff or a charge: no longer this bite's)
                if seen[i][0] - seen[i - 1][0] > 0.3:
                    seen = seen[:i]
                    break
            if seen:
                n += 1
                a, z = fx.get(seen[0][1], (9, -9))
                fx[seen[0][1]] = (min(a, seen[0][0] - L), max(z, seen[-1][0] - L))
        dsh = [x for x in film.dash if x["unit"] == film.mine and abs(x["land"] - L) < 0.02 and x["ok"]]
        srv, double = film.server_hit(L)
        nums = [x["t"] - L for x in film.nums if x["unit"] == b["to"] and abs(x["t"] - L) < 0.08]
        falls = [t1 - L for (_, h0), (t1, h1) in zip(hp, hp[1:]) if h1 < h0 - 0.5 and L - 0.45 < t1 < L + 0.1]
        if film.o.get("allies"):
            falls = []  # (in a crowd the bar falls for everybody's bites)
        fell = max([h0 - h1 for (_, h0), (t1, h1) in zip(hp, hp[1:]) if falls and abs(t1 - L - falls[0]) < 1e-6] or [0])
        rows.append(dict(
            bite=round(L, 3), mesh=None if b.get("mesh") is None else round(b["mesh"], 2), mesh_class=b.get("k"), over_its_head=round(b["over"], 2) if b.get("over", 0) > 0 else None, nearest=None if b.get("near") is None else round(b["near"], 2), box=round(b["gap"], 2), box_class=b.get("box"),
            run=round(b["run"], 2), paws=round(b["paws"], 2), pose=b["pose"], caught_on_way_home=bool(dsh and dsh[-1]["state"] == "back"),
            run_starts=round(dsh[-1]["start"] - L, 3) if dsh else None, server_hit=round(srv - L, 3) if srv is not None else None,
            number=round(nums[0], 3) if nums else None, enemy_hp_falls=round(falls[0], 3) if falls else None,
            enemy_hp_share=round(fell / film.max[film.foe], 4) if fell else None, double=double, pieces=n,
            effects={k: [round(v[0], 3), round(v[1], 3)] for k, v in sorted(fx.items(), key=lambda e: e[1][0])}))

    def count(key, rs):
        return {k: sum(1 for r in rs if r.get(key) == k) for k in CLASSES}
    name = {u[0]: u[2] for u in film.units}
    falls = [r["enemy_hp_falls"] for r in rows if r["enemy_hp_falls"] is not None]
    shares = [r["enemy_hp_share"] for r in rows if r["enemy_hp_share"]]
    foe = film.model(film.foe)
    summary = dict(
        scene=film.o["name"], look=film.tag, build=label, fps=film.fps, delay=film.o["delay"], my_bites=len(rows),
        mouth_true_mesh=count("mesh_class", rows), mouth_probe_boxes=count("box_class", rows), all_pets_true_mesh=count("k", film.bites),
        dashes_refused=sum(1 for x in film.dash if x["unit"] == film.mine and not x["ok"]),
        feet_over_floor_at_rest={"%s #%d" % (name.get(u, "?"), u): dict(mean=round(float(np.mean(v)), 2), lo=round(min(v), 2), hi=round(max(v), 2)) for u, v in feet.items()},
        my_lowest_body_point=dict(mean=round(float(np.mean(low)), 2), lo=round(min(low), 2), hi=round(max(low), 2)) if low else None,
        bites_with_the_old_move=len(film.old),
        enemy_hp_falls_from_bite=[min(falls), max(falls)] if falls else None,
        enemy_max_hp=film.max.get(film.foe), enemy_hp_share_per_bite=round(float(np.median(shares)), 4) if shares else None,
        hp_start_end={"%s #%d" % (name.get(u, "?"), u): [round(v[0][1]), round(v[-1][1])] for u, v in film.hp.items()},
        enemy_flashes_a_second=round(sum(1 for t, u in film.flashes if u == film.foe and 0 < t <= film.secs) / film.secs, 2),
        enemy_tinted_share=round(len(film.tinted.get(foe, ())) / max(1, film.n), 3), floor_glows_at_once=film.glows,
        falls=[[round(t, 2), "%s #%d" % (name.get(u, "?"), u)] for t, u in film.falls], set_up=film.staged, undrawn=film.undrawn)
    return dict(summary=summary, bites=rows)
