#!/usr/bin/env python3
"""the phone pictures of img/ drawn again from their dumps at twice the screen's pixels (sharp on a page). Run from nimbus-climb."""
import json, os, sys
sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import render_gui as rg
H = os.path.dirname(os.path.abspath(__file__)); fonts = rg.FontBook()
for line in open(os.path.join(H, "img_list.txt")):
    name, _, _, size, scene = line.split()
    if size in ("1280x720", "1920x1080") or (len(sys.argv) > 1 and not name.startswith(tuple(sys.argv[1:]))): continue
    b = name + "_" + size
    r = rg.GuiRenderer(json.load(open(os.path.join(H, "img", "dump", b + ".json"), encoding="utf-8")), fonts, ss=4)
    r.bg_image = None if scene == "-" else os.path.join(H, "scene", "home.png" if scene == "home" else "%s_%s.png" % (scene, size))
    r.render(2.0).save(os.path.join(H, "img", b + ".png"))
print("done")
