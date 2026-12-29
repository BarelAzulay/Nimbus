#!/usr/bin/env python3
"""pitch7_arc: the pictures of one list drawn again from their dumps, phones at twice the screen's pixels. Run from nimbus-climb."""
import json, os, sys
sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import render_gui as rg
H = os.path.dirname(os.path.abspath(__file__)); fonts = rg.FontBook()
for line in open(sys.argv[1], encoding="utf-8"):
    if not line.strip() or line.startswith("#"): continue
    name, _, arc, _, size, scene = line.split()
    pc = size in ("1280x720", "1920x1080")
    b = name + "_" + size
    r = rg.GuiRenderer(json.load(open(os.path.join(H, "img", "dump", b + ".json"), encoding="utf-8")), fonts, ss=2 if pc else 4, **({"bg": "sky"} if scene == "sky" else {}))
    r.bg_image = None if scene in ("-", "sky") else os.path.join(H, "scene", "home.png" if scene == "home" else "%s%s_%s.png" % (scene, "np" if "PB" in arc else "", size))
    r.render(1.0 if pc else 2.0).save(os.path.join(H, "img", b + ".png"))
print("2x done")
