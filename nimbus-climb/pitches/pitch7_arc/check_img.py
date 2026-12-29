#!/usr/bin/env python3
"""pitch7_arc: every picture's dump checked: the new keys' tap squares (44 px or more, never on each other, on another button, on
Roblox's jump button / stick zone / top band), drawn parts of two elements that overlap, parts off the screen, words wider than
their box, script errors.   py -3.12 check_img.py [name filter]"""
import glob, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import measure_cover as mc
H = os.path.dirname(os.path.abspath(__file__)); n = files = taps = 0
hit = lambda a, b, e=0.5: min(a[2], b[2]) - max(a[0], b[0]) > e and min(a[3], b[3]) - max(a[1], b[1]) > e
for p in sorted(glob.glob(os.path.join(H, "img", "dump", (sys.argv[1] if len(sys.argv) > 1 else "*") + ".json"))):
    d = json.load(open(p, encoding="utf-8")); W, S = int(d["viewport"][0]), int(d["viewport"][1]); files += 1
    bad, T, other, boxes = [], [], [], {}
    for g in d["guis"]:
        if not g.get("enabled", True): continue
        ns = []; mc.walk(g["nodes"], ns)
        for x in ns:
            path = x.get("path", ""); b = (x["x"], x["y"], x["x"] + x["w"], x["y"] + x["h"])
            if x["class"] in ("TextButton", "ImageButton"):
                if g["name"] == "NimbusHudArc": T.append((path.split(".")[1], b))
                elif "HudSlim" not in path: other.append((path, b))
            r = mc.drawn_rect(x)
            if not r or g["name"] in ("NimbusBattleFx", "MovementFx", "NimbusHudArcHeads"): continue
            t = x.get("text")
            if isinstance(t, dict) and t.get("text") and "HudArc" in path and t["bounds"][0] > x["w"] + 0.5: bad.append("cut '%s' %.0f in %.0f" % (t["text"], t["bounds"][0], x["w"]))
            if isinstance(t, dict) and t.get("text") and "HudArc" in path and t.get("size", 99) < 14: bad.append("small text %s" % t)
            if r[0] < -3 or r[1] < -3 or r[2] > W + 3 or r[3] > S + 3: bad.append("off %s" % path)
            if float(x.get("bgT", 1)) <= 0.5: boxes.setdefault(mc.element_of(path), []).append((r, path))
    taps += len(T)
    if T:
        fixed = [("top band", (0, 0, W, 58)), ("stick zone", (0, S - 96, 110, S))]
        if not d.get("noJump"): fixed.append(("Roblox jump", (W - 115, S - 90, W - 45, S - 20)))
        for i, (a, ra) in enumerate(T):
            if min(ra[2] - ra[0], ra[3] - ra[1]) < 43.9: bad.append("tap %s small" % a)
            for b, rb in T[i + 1:] + fixed + other:
                if hit(ra, rb): bad.append("tap %s on %s" % (a, b[-50:]))
    for nm, rs in mc.chrome(d, W, S).items(): boxes["R " + nm] = [(q, nm) for q in rs]
    els = sorted(boxes); seen = set()
    for i, a in enumerate(els):
        for b in els[i + 1:]:
            if a.startswith("R ") and b.startswith("R "): continue
            for ra, pa in boxes[a]:
                for rb, pb in boxes[b]:
                    if (a, b) not in seen and hit(ra, rb): seen.add((a, b)); bad.append("overlap %s x %s (%s | %s)" % (a, b, pa[-36:], pb[-36:]))
    if d.get("errors"): bad.append("script errors %s" % d["errors"][:1])
    if bad: n += 1; print(os.path.basename(p)[:-5]); [print("   ", q) for q in dict.fromkeys(bad)]
print("files %d, with remarks %d, new tap squares checked %d" % (files, n, taps))
