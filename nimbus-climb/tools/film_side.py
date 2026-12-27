#!/usr/bin/env python3
"""film_side.py: finished melee films of one scene side by side (tools/film_melee.py writes them), for a pick by eye.

    py -3.12 tools/hc_run.py --lane hc-melee-proto --log LOG -- py -3.12 tools/film_side.py OUT.mp4 --title "..." --crop X,Y,W,H
        --panel "NOW=path/s7_ice_duel_now.mp4" --panel "FIXED=..." --panel "A  BOUNCE=..." [--note "line" ...] [--side X,W]

Same scene = same seed, pets, camera and delay, so frame k is the same moment in every film. Two panels large side by side, or up to
five, three in a row and the last cell for what to look for. Each panel = the player's camera (--crop, in the film's 960 x 540 picture) over the same moment from
the side; the whole once at full speed, once at half. The bites come from each film's own .json.
"""
import argparse
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import film_draw as fd  # noqa: E402  (its fonts and sizes)

CW, CH, SH = 640, 360, 126   # a panel's camera picture and its side view
HEAD, GAP = 64, 8
INK, DIM, GOLD, GREEN = (255, 247, 230), (150, 166, 190), (255, 214, 92), (130, 230, 130)
BG = (18, 24, 38)


def reader(path):
    return subprocess.Popen(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out")
    ap.add_argument("--panel", action="append", required=True)
    ap.add_argument("--title", default="")
    ap.add_argument("--note", action="append", default=[])
    ap.add_argument("--crop", default="0,40,640,360")
    ap.add_argument("--side", default="160,640", help="x and width of the piece of the side strip")
    ap.add_argument("--crf", default="20")
    a = ap.parse_args()
    cx, cy, cw, ch = (int(v) for v in a.crop.split(","))
    sx, sw = (int(v) for v in a.side.split(","))
    panels = []
    for p in a.panel:
        label, path = p.split("=", 1)
        with open(os.path.splitext(path)[0] + ".json", encoding="utf-8") as fh:
            j = json.load(fh)
        panels.append(dict(label=label, path=path, bites=[r["bite"] for r in j["bites"]], build=j["summary"]["build"], fps=j["summary"]["fps"]))
    # two panels: side by side, larger, the notes under them; more: three in a row, the last cell for the notes
    two = len(panels) == 2
    k2 = 1.5 if two else 1
    CW, CH, SH = int(640 * k2), int(360 * k2), int(126 * k2)
    cols = 2 if two else 3
    W, H = CW * cols, HEAD + (1 if two else 2) * (CH + SH) + GAP + (111 if two else 36)
    lands = panels[0]["bites"]
    for p in panels:
        if [round(b, 1) for b in p["bites"]] != [round(b, 1) for b in lands]:
            print("NOTE: other bite times in %s: %s, not %s" % (p["label"], p["bites"], lands))
    # the film's full-speed part = the first third
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-count_packets", "-show_entries", "stream=nb_read_packets", "-of", "csv=p=0", panels[0]["path"]], capture_output=True, text=True)
    n = int(probe.stdout.strip().strip(",")) // 3
    big, mid, small = fd.FONT(26), fd.FONT(20), fd.FONT(16)
    size = fd.W * fd.TOTAL_H * 3
    raws = [reader(p["path"]) for p in panels]
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", "60", "-i", "-", "-an", "-c:v", "libx264",
                            "-preset", "medium", "-crf", a.crf, "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-threads", "4", a.out], stdin=subprocess.PIPE)
    import zlib
    kept = []
    for i in range(n):
        t = (i + 1) / 60.0
        img = Image.new("RGB", (W, H), BG)
        dr = ImageDraw.Draw(img)
        dr.text((16, 32), a.title, font=big, fill=INK, anchor="lm")
        nxt = min([b for b in lands if b >= t - 0.005] or [None], key=lambda b: 1e9 if b is None else b)
        since = [t - b for b in lands if 0 <= t - b < 0.2]
        for k, p in enumerate(panels):
            raw = raws[k].stdout.read(size)
            if len(raw) < size:
                sys.exit("film_side: %s ended at frame %d of %d" % (p["path"], i, n))
            f = Image.frombytes("RGB", (fd.W, fd.TOTAL_H), raw)
            x, y = (k % cols) * CW, HEAD + (k // cols) * (CH + SH + GAP)
            img.paste(f.crop((cx, cy, cx + cw, cy + ch)).resize((CW, CH), Image.LANCZOS) if (cw, ch) != (CW, CH) else f.crop((cx, cy, cx + cw, cy + ch)), (x, y))
            s = f.crop((sx, fd.H + fd.CAP_H + 22, sx + sw, fd.H + fd.CAP_H + fd.SIDE_H))
            img.paste(s.resize((CW, SH), Image.LANCZOS), (x, y + CH))
            w = dr.textlength(p["label"], font=big)
            dr.rectangle((x, y, x + 32 + w, y + 46), fill=BG)  # (over the source film's own FULL SPEED tag)
            dr.text((x + 16, y + 23), p["label"], font=big, fill=GOLD if k > (0 if two else 1) else INK, anchor="lm")
            dr.line((x, y, x, y + CH + SH), fill=BG, width=2)
            if since:
                dr.rectangle((x, y + 46, x + 92, y + 84), fill=BG)
                dr.text((x + 46, y + 64), "BITE!", font=mid, fill=GREEN, anchor="mm")
        x, y = (16, HEAD + CH + SH + GAP + 6) if two else (2 * CW + 24, HEAD + CH + SH + GAP + 16)
        for line in a.note:
            dr.text((x, y), line, font=mid if not line.startswith(" ") else small, fill=INK if not line.startswith(" ") else DIM, anchor="lt")
            y += 32 if not line.startswith(" ") else (26 if line.strip() else 14)
        word = "BITE!" if since else ("time to the bite  %.2f s" % (nxt - t) if nxt else "")
        dr.text((W - 330 if two else x, H - 72), word, font=big, fill=GREEN if since else GOLD, anchor="lm")
        dr.text((16, H - 17), "Real game code, drawn offline: not a Roblox recording. The same fight, camera and moment in every picture.  Under each: the same moment from the side.",
                font=small, fill=DIM, anchor="lm")
        kept.append(zlib.compress(img.tobytes(), 1))
        if (i + 1) % 60 == 0:
            print("  %d / %d" % (i + 1, n), flush=True)
    for r in raws:
        r.stdout.close()
        r.kill()
    for text, ink, rep in (("FULL SPEED", INK, 1), ("HALF SPEED", (130, 210, 255), 2)):
        for z in kept:
            img = Image.frombytes("RGB", (W, H), zlib.decompress(z))
            dr = ImageDraw.Draw(img)
            dr.text((W - 16, 32), text, font=big, fill=ink, anchor="rm")
            b = img.tobytes()
            for _ in range(rep):
                enc.stdin.write(b)
    enc.stdin.close()
    if enc.wait():
        sys.exit("ffmpeg failed")
    print("wrote %s (%.1f MB, %.1f s)" % (a.out, os.path.getsize(a.out) / 1e6, 3 * n / 60.0))


if __name__ == "__main__":
    main()
