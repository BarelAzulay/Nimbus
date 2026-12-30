#!/usr/bin/env python3
"""pitch7_arc (pitch6_hudslim's tool with the new parts named): how much of the screen each HUD element covers, from the render dumps (render_gui.py --json).

For every drawn node (a fill with BackgroundTransparency <= 0.5, a stroke, an image / viewport, a text) the node's box
(plus an outer stroke) is painted into a 1 px mask of its element; the share is the mask's pixel count. So overlaps inside
one element count once, and the "all of ours" line is the union of every element (no double count).
  screen share  = mask px / (W * H)
  centre share  = mask px inside the middle play area / that area; the middle play area = the centre 60 % x 70 % of the
                  screen (x 0.2W..0.8W, y 0.15H..0.85H)
Text boxes are counted whole (a little more than their ink); soft shadows (transparency > 0.5) and the enrage glow
(NimbusBattleFx, a see-through red edge) are not counted as cover; the glow is listed on a line of its own.
Roblox's own controls (top bar buttons, stick, jump) come from render_gui's ghost geometry; they are listed apart.
Read-only.   py -3.12 measure_cover.py [folder] [--md FILE] [--json FILE]
"""
import glob
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))

# longest prefix wins
ELEMENTS = [
    # pitch 8 topic 3 (client/Controllers/PcWalkMock.lua, branch hc-pcwalk)
    ("NimbusPcWalk.Root.Menu", "menu tiles"),
    ("NimbusPcWalk.Root.Fold", "menu tiles"),
    ("NimbusPcWalk.Root.Wallet", "wallet"),
    ("NimbusPcWalk.Root.Gift", "Gift"),
    ("NimbusPcWalk.Root.Goal", "goal strip"),
    ("NimbusPcWalk.Root.States", "(states row)"),

    ("NimbusBattle.Root.TopCard", "top card"),
    ("NimbusBattle.Root.LeaveButton", "top card"),          # Leave lies inside the card on every size rendered
    ("NimbusBattle.Root.Team.Fighter", "my pet card"),
    ("NimbusBattle.Root.Team.Helpers", "helpers"),
    ("NimbusBattle.Root.Cheer", "CHEER / BACK"),
    ("NimbusBattle.Root.Retreat", "CHEER / BACK"),
    ("NimbusBattle.Root.Enemies", "enemy list"),
    ("NimbusBattle.Root.Commands", "action keys"),
    ("MobileControls", "action keys"),
    ("NimbusTopBar", "Shop pill"),
    ("NimbusHud.TopRight.Currency", "wallet"),
    ("NimbusHud.BottomLeft.Vitals", "name + health"),
    ("NimbusHud.TopLeft.MatchPanel", "obby card"),
    ("NimbusMenu", "menu tiles"),
    ("NimbusDaily", "Gift"),
    ("NimbusBoosts", "boost tags"),
    ("NimbusTutorial", "goal strip"),
    ("NimbusArenaSide", "side tag"),
    ("NimbusDungeonRun", "dungeon run card"),
    ("NimbusNotify", "toast"),
    ("NimbusBattleFx", "(enrage glow)"),
    # build_mock.py's sketch parts (an option's new parts), measured as the element they stand for
    ("PitchMock.TopLine", "top card"),
    ("PitchMock.TopLineLeave", "top card"),
    ("PitchMock.PetCard", "my pet card"),
    ("PitchMock.Helpers", "helpers"),
    ("PitchMock.Orders", "CHEER / BACK"),
    ("PitchMock.Foot", "name + health"),
    ("PitchMock.ObbyCard", "obby card"),
    ("PitchMock.ObbyLeave", "obby card"),
    ("PitchMock.ObbyRacers", "obby card"),
    ("PitchMock.GoalTile", "goal strip"),
    ("PitchMock.MenuTab", "menu tiles"),
    ("PitchMock.DashPips", "action keys"),
    # the builder's real-client mock-up (client/Controllers/HudSlimMock.lua, branch hc-hudslim)
    # pitch 7 (client/Controllers/HudArcMock.lua, branch hc-hudarc)
    ("NimbusHudArc.Key_ATTACK", "action keys"), ("NimbusHudArc.Key_DASH", "action keys"), ("NimbusHudArc.Key_RUN", "action keys"),
    ("NimbusHudArc.Key_JUMP", "action keys"), ("NimbusHudArc.Key_H1", "helpers"), ("NimbusHudArc.Key_H2", "helpers"),
    ("NimbusHudArc.Key_CHEER", "CHEER / BACK"), ("NimbusHudArc.Key_BACK", "CHEER / BACK"),
    ("NimbusHudArc.FootLine", "my pet card"), ("NimbusHudArc.Health", "name + health"), ("NimbusHudArc.Wallet", "wallet"),
    ("NimbusHudArc.Key_Gift", "Gift"), ("NimbusHudArc.Key_Goal", "goal strip"), ("NimbusHudArc.GoalLine", "goal strip"),
    ("NimbusHudArc.Key_Menu", "menu tiles"), ("NimbusHudArc.Key_Menu_Pets", "menu tiles"), ("NimbusHudArc.Key_Menu_Index", "menu tiles"),
    ("NimbusHudArc.Key_Menu_Home", "menu tiles"), ("NimbusHudArc.Key_Menu_Stats", "menu tiles"), ("NimbusHudArc.MenuWord", "menu tiles"),
    ("NimbusHudArcHeads", "(bars over the heads: in the world, not counted, as today's plates)"),
    ("NimbusHudSlim.TopLine", "top card"),
    ("NimbusHudSlim.PetCard", "my pet card"),
    ("NimbusHudSlim.Foot", "foot bar"),
    ("NimbusHudSlimTop.SwapFace", "helpers"),
    ("NimbusHudSlimTop.HoldMark", "helpers"),
    ("NimbusHudSlim.GoalTile", "goal strip"),
    ("NimbusHudSlimTop.GoalCount", "goal strip"),
    ("NimbusHudSlim.Wallet", "wallet"),
    ("NimbusHudSlimTop.DashPips", "action keys"),
    ("NimbusHudSlimLow.ObbyCard", "obby card"),
    ("NimbusHudSlimTop.MatchLeaveHit", "obby card"),
]
ORDER = ["top card", "obby card", "dungeon run card", "my pet card", "helpers", "CHEER / BACK", "enemy list", "action keys",
         "name + health", "foot bar", "wallet", "Gift", "boost tags", "menu tiles", "Shop pill", "goal strip", "side tag", "toast"]


def element_of(path):
    best = None
    for pre, name in ELEMENTS:
        if path == pre or path.startswith(pre + "."):
            if best is None or len(pre) > len(best[0]):
                best = (pre, name)
    if best:
        return best[1]
    parts = path.split(".")
    return "other: " + ".".join(parts[:2])


def walk(nodes, out):
    for n in nodes:
        out.append(n)
        walk(n.get("children", []), out)


def drawn_rect(n):
    """the node's own ink box, or None"""
    has_text = isinstance(n.get("text"), dict) and bool(n["text"].get("text"))
    fill = float(n.get("bgT", 1)) <= 0.5
    strokes = [s for s in (n.get("strokes") or []) if float(s.get("t", 0)) <= 0.5]
    img = bool(n.get("image")) or n.get("class") == "ViewportFrame"
    if not (fill or strokes or img or has_text):
        return None
    x0, y0 = float(n["x"]), float(n["y"])
    x1, y1 = x0 + float(n["w"]), y0 + float(n["h"])
    if x1 <= x0 or y1 <= y0:
        return None
    th = 0.0
    for s in strokes:
        if s.get("mode") == "Border" and s.get("position", "Outer") == "Outer":
            th = max(th, float(s.get("thickness", 0)) * float(n.get("s", 1) or 1))
    if not (fill or img or has_text) and strokes:
        pass  # a stroke-only frame: its border; counted as its box (a hollow box still blocks the view as a frame)
    return (x0 - th, y0 - th, x1 + th, y1 + th)


def chrome(d, W, H):
    out = {}
    inset = float(d.get("inset", 0) or 0)
    if inset > 0:
        b = 44.0
        y = (inset - b) / 2.0
        out["Roblox top bar buttons"] = [(12, y, 12 + b, y + b), (12 + b + 8, y, 12 + 2 * b + 8, y + b), (W - 12 - b, y, W - 12, y + b)]
    if d.get("touch") and d.get("touchControls", True) is not False:
        small = min(W, H) <= 500
        j = 70.0 if small else 120.0
        jx0 = W - (j * 1.5 + 10)
        jy1 = H - (20.0 if small else j * 0.75)
        tx0 = (j / 2.0 - 10) if small else j / 2.0
        out["Roblox stick + jump"] = ([] if d.get("noJump") else [(jx0, jy1 - j, jx0 + j, jy1)]) + [(tx0, jy1 - j, tx0 + j, jy1)]
    return out


def count(img):
    return img.histogram()[255]


def measure(path):
    d = json.load(open(path, encoding="utf-8"))
    vp = d["viewport"]
    W, H = (int(vp[0]), int(vp[1])) if isinstance(vp, list) else (int(vp["x"]), int(vp["y"]))
    cx0, cx1, cy0, cy1 = round(0.2 * W), round(0.8 * W), round(0.15 * H), round(0.85 * H)
    centre = Image.new("L", (W, H), 0)
    ImageDraw.Draw(centre).rectangle([cx0, cy0, cx1 - 1, cy1 - 1], fill=255)
    carea = (cx1 - cx0) * (cy1 - cy0)
    masks, boxes = {}, {}
    for g in d["guis"]:
        if not g.get("enabled", True):
            continue
        nodes = []
        walk(g["nodes"], nodes)
        for n in nodes:
            r = drawn_rect(n)
            if not r:
                continue
            el = element_of(n.get("path", g["name"]))
            if el not in masks:
                masks[el] = Image.new("L", (W, H), 0)
            x0, y0, x1, y1 = [int(round(v)) for v in r]
            if x1 <= x0 or y1 <= y0:
                continue
            ImageDraw.Draw(masks[el]).rectangle([x0, y0, x1 - 1, y1 - 1], fill=255)
    rows = []
    union = Image.new("L", (W, H), 0)

    def row(name, m, ours=True):
        bb = m.getbbox()
        if not bb:
            return None
        px = count(m)
        cpx = count(ImageChops.multiply(m, centre))
        return {"element": name, "box": [bb[0], bb[1], bb[2] - bb[0], bb[3] - bb[1]], "px": px,
                "screen": 100.0 * px / (W * H), "centre": 100.0 * cpx / carea, "ours": ours}

    names = [n for n in ORDER if n in masks] + sorted(n for n in masks if n not in ORDER and not n.startswith("("))
    for name in names:
        r = row(name, masks[name])
        if r:
            rows.append(r)
            union = ImageChops.lighter(union, masks[name])
    total = row("ALL OF OURS (union)", union)
    extra = []
    for name in sorted(n for n in masks if n.startswith("(")):
        r = row(name, masks[name], ours=False)
        if r:
            extra.append(r)
    for name, rects in chrome(d, W, H).items():
        m = Image.new("L", (W, H), 0)
        for (x0, y0, x1, y1) in rects:
            ImageDraw.Draw(m).rectangle([int(round(x0)), int(round(y0)), int(round(x1)) - 1, int(round(y1)) - 1], fill=255)
        r = row(name, m, ours=False)
        if r:
            extra.append(r)
    return {"file": os.path.basename(path)[:-5], "scenario": d.get("scenario"), "W": W, "H": H,
            "centre_box": [cx0, cy0, cx1 - cx0, cy1 - cy0], "rows": rows, "total": total, "extra": extra}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    folder = args[0] if args else os.path.join(HERE, "now")
    md = json_out = None
    for i, a in enumerate(sys.argv):
        if a == "--md":
            md = sys.argv[i + 1]
        if a == "--json":
            json_out = sys.argv[i + 1]
    args = [a for a in args if a not in (md, json_out)]
    folder = args[0] if args else os.path.join(HERE, "now")
    res = [measure(p) for p in sorted(glob.glob(os.path.join(folder, "*.json")))]
    lines = []
    for r in res:
        lines.append("### %s  (%dx%d, middle play area x %d..%d, y %d..%d)" % (
            r["file"], r["W"], r["H"], r["centre_box"][0], r["centre_box"][0] + r["centre_box"][2],
            r["centre_box"][1], r["centre_box"][1] + r["centre_box"][3]))
        lines.append("")
        lines.append("| element | box x,y  w x h (px) | px | screen | middle |")
        lines.append("|---|---|---:|---:|---:|")
        for x in r["rows"] + ([r["total"]] if r["total"] else []) + r["extra"]:
            b = x["box"]
            lines.append("| %s | %d,%d  %d x %d | %d | %.1f %% | %.1f %% |" % (
                ("**%s**" % x["element"]) if x["element"].startswith("ALL") else x["element"], b[0], b[1], b[2], b[3], x["px"], x["screen"], x["centre"]))
        lines.append("")
    text = "\n".join(lines)
    if md:
        open(md, "w", encoding="utf-8").write(text + "\n")
    if json_out:
        json.dump(res, open(json_out, "w", encoding="utf-8"), indent=1)
    sys.stdout.write(text + "\n")


if __name__ == "__main__":
    main()
