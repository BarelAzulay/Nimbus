#!/usr/bin/env python3
"""pitch6_hudslim: checks the builder's pictures from their dumps (img/dump/*.json): parts of two elements that overlap,
parts on Roblox's own buttons / stick / jump, parts off the screen, cut words, tap targets under 44 px on touch."""
import glob, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import measure_cover as mc
H = os.path.dirname(os.path.abspath(__file__))
n = 0
for p in sorted(glob.glob(os.path.join(H, "img", "dump", (sys.argv[1] if len(sys.argv) > 1 else "*") + ".json"))):
    d = json.load(open(p, encoding="utf-8")); W, S = int(d["viewport"][0]), int(d["viewport"][1])
    boxes, bad = {}, []
    for g in d["guis"]:
        if not g.get("enabled", True): continue
        ns = []; mc.walk(g["nodes"], ns)
        for x in ns:
            path = x.get("path", ""); r = mc.drawn_rect(x)
            if x["class"] == "TextButton" and d.get("touch") and ("Leave" in path or "Helpers" in path or "Cheer" in path or "Retreat" in path or "HudSlim" in path):
                if min(x["w"], x["h"]) < 43.9: bad.append("tap %s %.0fx%.0f" % (path.split(".", 1)[1], x["w"], x["h"]))
            if not r or "NimbusBattleFx" in path or g["name"] == "MovementFx": continue
            t = x.get("text")
            if isinstance(t, dict) and t.get("text") and "HudSlim" in path and t["bounds"][0] > x["w"] + 0.5: bad.append("cut '%s'" % t["text"])
            el = mc.element_of(path)
            if r[0] < -3 or r[1] < -3 or r[2] > W + 3 or r[3] > S + 3: bad.append("off %s" % path)
            # only solid blocks (a face), so two elements' faces
            if float(x.get("bgT", 1)) <= 0.5: boxes.setdefault(el, []).append((r, path))
    for nm, rs in mc.chrome(d, W, S).items(): boxes["R " + nm] = [((a, b, c, e), nm) for a, b, c, e in rs]
    els = sorted(boxes); seen = set()
    for i, a in enumerate(els):
        for b in els[i + 1:]:
            if a.startswith("R ") and b.startswith("R "): continue
            for ra, pa in boxes[a]:
                for rb, pb in boxes[b]:
                    w = min(ra[2], rb[2]) - max(ra[0], rb[0]); h = min(ra[3], rb[3]) - max(ra[1], rb[1])
                    if w > 0.5 and h > 0.5 and (a, b) not in seen:
                        seen.add((a, b)); bad.append("overlap %s x %s %.0fx%.0f (%s | %s)" % (a, b, w, h, pa[-40:], pb[-40:]))
    if d.get("errors"): bad.append("script errors %s" % d["errors"][:1])
    if bad:
        n += 1; print(os.path.basename(p)[:-5]); [print("   ", q) for q in dict.fromkeys(bad)]
print("files with remarks:", n)
