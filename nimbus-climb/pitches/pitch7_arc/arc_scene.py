#!/usr/bin/env python3
"""pitch7_arc: the backdrops of pitch 6 again (same films, same seconds, same camera), each twice:
  scene/<name>_<WxH>.png      with today's plates over the pets
  scene/<name>np_<WxH>.png    without any plate (the option "over the head": HudArcMock.lua draws the new bars there)
  scene/<name>_<WxH>.json     where every pet's plate stands on the screen (its foot, screen px), its health, whose it is
and "face:<unit>:<name>": one pet alone from the front on nothing, scene/face_<name>.png (the helper keys' picture).
    ... py -3.12 arc_scene.py <dump.txt.gz> <second> <name | face:unit:name> [WxH]
"""
import json, math, os, sys
import numpy as np
from PIL import Image
sys.argv, ARGS = [sys.argv[0], "", "0", "x"], sys.argv[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
P6 = os.path.join(os.path.dirname(HERE), "pitch6_hudslim")
sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import film_draw as fd  # noqa: E402
src = open(os.path.join(P6, "scene_backdrop.py"), encoding="utf-8").read().rsplit("\nmain()", 1)[0]
old = {"__file__": os.path.join(P6, "scene_backdrop.py")}
exec(compile(src, "scene_backdrop", "exec"), old)  # (its danger(), callout() and sizes, unchanged)


def face(film, cur, unit, name):
    film.geometry(cur)
    v = np.concatenate([q["v"].reshape(-1, 3) for q in cur["parts"] if q["unit"] == unit and q["key"]])
    lo, hi = v.min(0), v.max(0)
    mid, r = (lo + hi) / 2, (hi - lo).max()
    foe = min((u for i, u in cur["u"].items() if u["side"] != cur["u"][unit]["side"]), key=lambda u: np.linalg.norm(u["at"] - cur["u"][unit]["at"]), default=None)
    d = foe["at"] - cur["u"][unit]["at"] if foe is not None else np.array([0, 0, -1.0])
    d[1] = 0
    d /= np.linalg.norm(d)
    side = np.array([d[2], 0, -d[0]])
    eye = mid + d * r * 1.75 + side * r * 0.45 + np.array([0, r * 0.3, 0])
    look = mid + np.array([0, r * 0.10, 0]) + d * r * 0.12 - eye
    fd.W = fd.H = 256
    view = fd.View(eye, look, 256, 256, fov=32)
    p = fd.Painter()
    cur = dict(cur, dots=[], beams=[], discs=[], trails=[], flash=[])
    img = p.paint(view, cur, film.tex, film.style, only={unit})
    ids = p.buf[(512, 512)][2]
    a = (ids == unit + 10).astype(np.float32).reshape(256, 2, 256, 2).mean((1, 3))
    out = np.dstack([img, (a * 255).astype(np.uint8)])
    im = Image.fromarray(out, "RGBA")
    im = im.crop(im.getbbox())
    s = max(im.size)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.alpha_composite(im, ((s - im.width) // 2, s - im.height))
    sq.save(os.path.join(HERE, "scene", "face_%s.png" % name))
    print("face", name, sq.size, flush=True)


def main():
    path, sec, name = ARGS[0], float(ARGS[1]), ARGS[2]
    film = fd.Film(path, os.getcwd(), "now")
    want = max(1, int(round(sec * film.fps)))
    sizes = [tuple(map(int, ARGS[3].split("x")))] if len(ARGS) > 3 else old["SIZES"]
    for cur in film.frames():
        if cur["i"] < want:
            continue
        if name.startswith("face:"):
            for one in name.split(","):
                _, u, n = one.split(":")
                face(film, cur, int(u), n)
            return
        film.geometry(cur)
        units = [u["at"] for u in cur["u"].values()]
        for got in cur["dots"]:
            far = np.min([np.linalg.norm(got["pos"] - a, axis=1) for a in units], axis=0) > 9
            got["alpha"] = np.where(far, 0.0, got["alpha"])
        me = old["danger"](cur, film.mine) if name.endswith("danger") else None
        words = cur["gui"]
        print([(g["name"], g.get("unit")) for g in words])
        for w, h in sizes:
            k = 2 if h < 700 else 1
            fd.W, fd.H, fd.GUI = w * k, h * k, h * k / 1080.0
            view = fd.View(cur["eye"], cur["look"], w * k, h * k, fov=cur["fov"])
            img = Image.fromarray(fd.Painter().paint(view, cur, film.tex, film.style))
            clean = img.copy()
            fd.paint_gui(img, view, words + ([old["callout"](me["at"], h, k)] if me else []))
            img.convert("RGB").save(os.path.join(HERE, "scene", "%s_%dx%d.png" % (name, w, h)))
            heads = []
            for g in words:
                if g["name"] != "HpBar":
                    continue
                at = np.array(g["at"], float) + view.r * g["so"][0] + view.u * g["so"][1] - view.f * g["so"][2]
                x, y, z = view.px(at)
                gh = g["sz"][1] * fd.GUI + g["sz"][3] * view.k / z
                u = cur["u"].get(g["unit"]) or {}
                heads.append(dict(unit=g["unit"], side=u.get("side", 0), mine=g["unit"] == film.mine, hp=u.get("hp", 1) / max(1, u.get("max", 1)),
                                  x=round(x / k, 1), y=round((y + gh / 2 - g["szo"][1] * gh) / k, 1), z=round(z, 1)))
            json.dump(heads, open(os.path.join(HERE, "scene", "%s_%dx%d.json" % (name, w, h)), "w"))
            free = []
            for g in words:
                if g["name"] == "DamageTotal" and g.get("unit") == film.mine:  # (the running total stands over my taller plate)
                    g = dict(g, at=list(np.array(g["at"], float) + view.u * (24 * k * view.px(g["at"])[2] / view.k)))
                if g["name"] != "HpBar":
                    free.append(g)
            fd.paint_gui(clean, view, free)
            if me:  # (the word DASH! stands over my new plate: its foot 38 px over today's plate foot)
                mine = next(q for q in heads if q["mine"])
                c = old["callout"](me["at"], h, k)
                at = np.array(c["at"], float) + view.r * c["so"][0] + view.u * c["so"][1] - view.f * c["so"][2]
                x, y, z = view.px(at)
                up = (y / k + 11) - (mine["y"] - (38 if h < 700 else 50))
                c["at"] = [c["at"][0] + 0, c["at"][1], c["at"][2]]
                c["at"] = list(np.array(c["at"]) + view.u * (max(0, up) * k * z / view.k))
                fd.paint_gui(clean, view, [c])
            clean.convert("RGB").save(os.path.join(HERE, "scene", "%snp_%dx%d.png" % (name, w, h)))
            print("scene", name, w, h, "t=%.2f" % cur["t"], json.dumps(heads), flush=True)
        return


main()
