#!/usr/bin/env python3
"""pitch6_hudslim: a clean 3D picture to stand behind the HUD, at each screen size.

raid: one moment of the melee film s7_ice_titan / s4_crowd (the real BattleController / PetBuilder / BattleSim, the shipped
meshes, the game's camera; drawn offline by tools/film_draw.py on its plain sand floor), without the film's own boss bar.
The camera's field of view is the game's, so what the HUD hides here is what it hides in the game.
Loose sparks far from the fight are left out (a snowflake in the lens looked like a HUD fault).
name ending in "danger": the same moment with the angry boss's deadly circle on the floor and "DASH!" over my pet, built with
the game's own numbers (BattleController Tele.Start / Tele.Update, BattleCatalog storm_titan.Lethal: radius 9, red rim 1.1
wide in 16 pieces, the blue fill three quarters grown), aimed as BattleSim aims it (the pet with the most pets round it).
    cd <worktree>/nimbus-climb ; py -3.12 tools/hc_run.py --lane hc-hudslim --log L -- py -3.12 <this> <dump.txt.gz> <second> <name>
"""
import math
import os
import sys

import numpy as np
from PIL import Image

TOOLS = os.path.join(os.getcwd(), "tools")
sys.path.insert(0, TOOLS)
import film_draw as fd  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SIZES = [(640, 360), (667, 375), (780, 360), (844, 390), (1280, 720), (1920, 1080)]
LATE, FILL, EDGE = np.array([255, 70, 60]) / 255, np.array([80, 190, 255]) / 255, np.array([255, 238, 140]) / 255
R, GROWN = 9.0, 0.75  # studs; how far the fill has grown toward the hit


def flat(v, col, alpha):
    v = np.asarray(v, float)
    return dict(id=0, v=v, c=np.broadcast_to(col, (len(v), 3)), a=alpha, unit=-9, shadow=False, group=False, name="Tele", key="", person=False)


def disc(x, z, r, y, col, alpha, n=48):
    a = [2 * math.pi * i / n for i in range(n + 1)]
    p = [(x + r * math.cos(t), y, z + r * math.sin(t)) for t in a]
    return flat([[(x, y, z), p[i + 1], p[i]] for i in range(n)], col, alpha)


def danger(cur, mine):
    pets = [u for u in cur["u"].values() if u["side"] == 1 and u["hp"] > 0]
    c = max(pets, key=lambda p: sum((p["at"][0] - q["at"][0]) ** 2 + (p["at"][2] - q["at"][2]) ** 2 <= R * R for q in pets))["at"]
    x, z = c[0], c[2]
    parts = [disc(x, z, R, 0.10, EDGE * 0.65 + FILL * 0.35, 0.4), disc(x, z, R * GROWN, 0.12, FILL, 1 - (0.45 - 0.25 * GROWN))]
    seg, w = 2 * R * math.tan(math.pi / 16) + 0.12, 1.1
    for j in range(16):  # the rim: 16 flat bars round the circle
        t = j * math.pi / 8
        ox, oz = math.sin(t), math.cos(t)
        mid = np.array([x + ox * (R - w / 2), 0.22, z + oz * (R - w / 2)])
        out, side = np.array([ox, 0, oz]) * w / 2, np.array([oz, 0, -ox]) * seg / 2
        a, b, d, e = mid - out - side, mid + out - side, mid + out + side, mid - out + side
        parts.append(flat([[a, b, d], [a, d, e]], LATE, 0.8))
    for q in parts:  # (seen from above whatever the order of the corners)
        n = np.cross(q["v"][:, 1] - q["v"][:, 0], q["v"][:, 2] - q["v"][:, 0])[:, 1] < 0
        q["v"][n] = q["v"][n][:, ::-1]
    cur["parts"] += parts
    me = cur["u"].get(mine)
    print("circle at %.1f, %.1f; %d of %d pets inside; my pet inside: %s" % (x, z, sum(math.hypot(p["at"][0] - x, p["at"][2] - z) <= R for p in pets), len(pets),
          me is not None and math.hypot(me["at"][0] - x, me["at"][2] - z) <= R))
    return me


def callout(at, h, k):
    """Fx.Number "DASH!": 32 design px, never under 22 screen px, over the pet"""
    px = max(22, 32 * h / 1080.0) * k / fd.GUI
    return {"at": [at[0], at[1] + 5.6, at[2]], "name": "Dash", "so": [0, 0, 0], "sz": [240, 64, 0, 0], "szo": [0, 0.5], "unit": 0,
            "nodes": [{"bt": 1, "bg": [0, 0, 0], "x": 0, "y": 0, "w": 240, "h": 64, "z": 9, "text": "DASH!", "ts": px, "tt": 0, "tc": list(LATE), "sc": [0.0627, 0.0863, 0.1961], "st": 0, "sw": 2.5}]}


def main():
    path, sec, name = sys.argv[1], float(sys.argv[2]), sys.argv[3]
    film = fd.Film(path, os.getcwd(), "now")
    want = max(1, int(round(sec * film.fps)))
    for cur in film.frames():
        if cur["i"] < want:
            continue
        film.geometry(cur)
        units = [u["at"] for u in cur["u"].values()]
        for got in cur["dots"]:
            far = np.min([np.linalg.norm(got["pos"] - a, axis=1) for a in units], axis=0) > 9
            got["alpha"] = np.where(far, 0.0, got["alpha"])
        me = danger(cur, film.mine) if name.endswith("danger") else None
        words = cur["gui"]
        for w, h in SIZES:
            k = 2 if h < 700 else 1  # phones twice as fine (render_gui draws at 2x)
            fd.W, fd.H, fd.GUI = w * k, h * k, h * k / 1080.0
            view = fd.View(cur["eye"], cur["look"], w * k, h * k, fov=cur["fov"])
            img = Image.fromarray(fd.Painter().paint(view, cur, film.tex, film.style))
            fd.paint_gui(img, view, words + ([callout(me["at"], h, k)] if me else []))
            out = os.path.join(HERE, "scene", "%s_%dx%d.png" % (name, w, h))
            img.convert("RGB").save(out)
            print("scene", out.encode("ascii", "replace").decode(), img.size, "t=%.2f" % cur["t"], flush=True)
        return
    print("no frame", film.n, film.secs)


main()
