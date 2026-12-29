#!/usr/bin/env python3
"""pitch6_hudslim: a clean 3D picture to stand behind the HUD, at each screen size.

raid: one moment of the melee film s7_ice_titan / s4_crowd (the real BattleController / PetBuilder / BattleSim, the shipped
meshes, the game's camera; drawn offline by tools/film_draw.py on its plain sand floor), without the film's own boss bar.
The camera's field of view is the game's, so what the HUD hides here is what it hides in the game.
    cd <worktree>/nimbus-climb ; py -3.12 tools/hc_run.py --lane hc-hudslim --log L -- py -3.12 <this> <dump.txt.gz> <second> <name>
"""
import os
import sys

from PIL import Image

TOOLS = os.path.join(os.getcwd(), "tools")
sys.path.insert(0, TOOLS)
import film_draw as fd  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SIZES = [(640, 360), (667, 375), (780, 360), (844, 390), (1280, 720), (1920, 1080)]


def main():
    path, sec, name = sys.argv[1], float(sys.argv[2]), sys.argv[3]
    film = fd.Film(path, os.getcwd(), "now")
    want = max(1, int(round(sec * film.fps)))
    for cur in film.frames():
        if cur["i"] < want:
            continue
        film.geometry(cur)
        for w, h in SIZES:
            k = 2 if h < 700 else 1  # phones twice as fine (render_gui draws at 2x)
            fd.W, fd.H, fd.GUI = w * k, h * k, h * k / 1080.0
            view = fd.View(cur["eye"], cur["look"], w * k, h * k, fov=cur["fov"])
            img = Image.fromarray(fd.Painter().paint(view, cur, film.tex, film.style))
            fd.paint_gui(img, view, cur["gui"])
            out = os.path.join(HERE, "scene", "%s_%dx%d.png" % (name, w, h))
            img.convert("RGB").save(out)
            print("scene", out, img.size, "t=%.2f" % cur["t"], flush=True)
        return
    print("no frame", film.n, film.secs)


main()
