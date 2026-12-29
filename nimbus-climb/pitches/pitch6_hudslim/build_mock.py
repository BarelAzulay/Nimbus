#!/usr/bin/env python3
"""pitch6_hudslim: the designer's layout sketches, as EDITED GUI DUMPS.

Each sketch starts from a real "now" dump (render_gui.py --json of the real client code), takes out the HUD parts an
option replaces and adds the option's parts as plain dump nodes (kit colours, kit fonts, the kit's own icons cloned from
the same dump). render_gui.py then draws the edited dump, and measure_cover.py measures it with the same rule as "now".

These are SKETCHES of a plan: no game code is built. Parts that an option keeps are the real render; parts it adds are
drawn from the numbers in DESIGN.md. Read-only on the game.

    py -3.12 build_mock.py <fonts dir> [out dir]      (fonts: <worktree>/nimbus-climb/tools/fixtures/fonts)
"""
import copy
import json
import os
import sys

from PIL import ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIR = sys.argv[1] if len(sys.argv) > 1 else "."
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "mock")

WOOD = (140, 90, 46)
INK = (59, 36, 18)
CREAM = (255, 253, 246)
STONE = (255, 247, 230)
STONE_LIP = (220, 201, 160)
SAND = (243, 230, 200)
SAND_LIP = (201, 168, 119)
GOLD = (255, 210, 74)
GOLD_LIP = (255, 212, 104)
RED = (238, 106, 127)
RED_LIP = (184, 54, 79)
GREEN = (111, 207, 106)
BLUE = (108, 196, 245)
NAVY = (35, 42, 110)
STORM = (120, 137, 255)
GREY = (163, 162, 165)
OFF = (255, 247, 230)

_fonts = {}


def tw(text, size, font="FredokaOne"):
    f = _fonts.get(font)
    if f is None:
        name = "FredokaOne-Regular.ttf" if font == "FredokaOne" else "Nunito-Regular.ttf"
        f = ImageFont.truetype(os.path.join(FONT_DIR, name), 1000, layout_engine=ImageFont.Layout.BASIC)
        _fonts[font] = f
    return f.getlength(text) / 1000.0 * size * (1.0 if font == "FredokaOne" else 1.07)


_n = [900000]


def node(name, x, y, w, h, bg=GREY, bgT=1.0, cls="Frame", strokes=None, text=None, children=None):
    _n[0] += 1
    d = {"name": name, "class": cls, "path": "", "x": float(x), "y": float(y), "w": float(w), "h": float(h),
         "bg": list(bg), "bgT": bgT, "clip": False, "rot": 0, "s": 1, "order": _n[0], "z": 1, "id": _n[0],
         "children": children or []}
    if strokes:
        d["strokes"] = strokes
    if text:
        d["text"] = text
    return d


def edge(color=WOOD, th=2):
    return [{"color": list(color), "join": "Miter", "mode": "Border", "position": "Outer", "t": 0, "thickness": th}]


def frame(name, x, y, w, h, fill, lip=None, lip_h=3, color=WOOD, th=2, children=None):
    kids = []
    if lip:
        kids.append(node("Lip", x, y + h - lip_h, w, lip_h, lip, 0))
    return node(name, x, y, w, h, fill, 0, strokes=edge(color, th) if th else None, children=kids + (children or []))


def label(name, x, y, w, h, s, size=14.4, font="FredokaOne", color=INK, xa="Left", ya="Center", wrapped=False,
          bg=None, lip=None, th=2):
    t = {"bounds": [tw(s, size, font), size], "color": list(color), "font": font, "lineHeight": 1, "maxGraphemes": -1,
         "maxSize": 80, "minSize": 0.8, "placeholder": False, "rich": False, "role": "Heading", "scaled": False,
         "size": size, "strokeColor": [26, 32, 64], "strokeT": 1, "t": 0, "text": s, "truncate": "AtEnd",
         "wrapped": wrapped, "xa": xa, "ya": ya}
    n = node(name, x, y, w, h, bg or GREY, 0 if bg else 1.0, cls="TextLabel", text=t,
             strokes=edge(WOOD, th) if bg and th else None)
    if lip:
        n["children"].append(node("Lip", x, y + h - 3, w, 3, lip, 0))
    return n


def blocks(name, x, y, w, h, n, lit, color, gap=2.0, inset=2.0):
    """the kit's crisp square bar: n wood blocks, each with a face (lit colour or pale)"""
    bw = (w - gap * (n - 1)) / n
    kids = []
    for i in range(n):
        bx = x + i * (bw + gap)
        face = node("Face", bx + inset, y + inset, bw - 2 * inset, h - 2 * inset, color if i < lit else OFF, 0)
        kids.append(node("Block%d" % (i + 1), bx, y, bw, h, WOOD, 0, children=[face]))
    return node(name, x, y, w, h, children=kids)


def track(name, x, y, w, h, n, lit, color):
    """the boss bar's form: a wood track, a sand face, the blocks inside"""
    face = node("Face", x + 1.6, y + 1.6, w - 3.2, h - 3.2, SAND, 0)
    return node(name, x, y, w, h, WOOD, 0, children=[face, blocks("Blocks", x + 4, y + 3.5, w - 8, h - 7, n, lit, color)])


def walk(nodes):
    for n in nodes:
        yield n
        for c in walk(n.get("children", [])):
            yield c


def find(d, path, need=True):
    for g in d["guis"]:
        for n in walk(g["nodes"]):
            if n.get("path") == path:
                return n
    if need:
        raise KeyError("no node %s in %s" % (path, d.get("scenario")))
    return None


def clone(d, path, need=True):
    n = find(d, path, need)
    return copy.deepcopy(n) if n else None


def shift(n, dx, dy):
    for m in walk([n]):
        m["x"] += dx
        m["y"] += dy
    return n


def put(n, x, y):
    return shift(n, x - n["x"], y - n["y"])


def scale(n, k):
    ox, oy = n["x"], n["y"]
    for m in walk([n]):
        m["x"] = ox + (m["x"] - ox) * k
        m["y"] = oy + (m["y"] - oy) * k
        m["w"] *= k
        m["h"] *= k
        if isinstance(m.get("text"), dict):
            m["text"]["size"] = float(m["text"].get("size", 14)) * k
        for s in m.get("strokes") or []:
            s["thickness"] = max(1.0, float(s.get("thickness", 0)))
    return n


def resize_button(n, x, y, w, h):
    """a kit button whose own node is the face (LeaveButton, Cheer, ...): new box, its lip along the new bottom"""
    put(n, x, y)
    n["w"], n["h"] = float(w), float(h)
    keep = []
    for c in n.get("children", []):
        if c.get("name") == "Lip":
            c["x"], c["w"] = float(x), float(w)
            c["y"] = y + h - c["h"]
            keep.append(c)
        elif c.get("name", "").startswith("Finish") or c.get("name", "").endswith("Hit"):
            continue
        else:
            keep.append(c)
    n["children"] = keep
    return n


def remove(d, *prefixes):
    def prune(nodes):
        out = []
        for n in nodes:
            p = n.get("path", "")
            if any(p == pre or p.startswith(pre + ".") for pre in prefixes):
                continue
            n["children"] = prune(n.get("children", []))
            out.append(n)
        return out
    for g in d["guis"]:
        g["nodes"] = prune(g["nodes"])


def add(d, nodes):
    def setpath(n, parent):
        n["path"] = parent + "." + n["name"]
        for c in n.get("children", []):
            setpath(c, n["path"])
    for g in d["guis"]:
        if g["name"] == "PitchMock":
            gui = g
            break
    else:
        gui = {"name": "PitchMock", "enabled": True, "displayOrder": 15, "order": 999, "ignoreInset": True,
               "zBehavior": "Sibling", "neon": [], "nodes": []}
        d["guis"].append(gui)
    for n in nodes:
        if n is None:
            continue
        setpath(n, "PitchMock")
        gui["nodes"].append(n)


class Ctx:
    def __init__(self, d):
        self.d = d
        self.src = copy.deepcopy(d)  # untouched: facts and cloned parts come from here
        self.W, self.H = d["viewport"][0], d["viewport"][1]
        self.phone = bool(d.get("touch"))
        self.s = 0.8 if self.H < 1000 else 1.0
        self.T = 14.4 if self.H < 1000 else 16.0  # label text; the floor is 14 px (15 px on screens 1000 px tall)
        pill = find(d, "NimbusTopBar.Pill")
        self.pill_r = pill["x"] + pill["w"]
        self.band_r = self.W - 64  # 8 px left of Roblox's own right button (GuiService.TopbarInset.Max in the game)

    def band(self):
        """the top-line rect in Roblox's top band: x0, y0, w, h"""
        x0, x1 = self.pill_r + 8, self.band_r
        if self.phone:
            return x0, 5.0, x1 - x0, 48.0
        w = min(640.0, x1 - x0)
        cx = self.W / 2.0
        if cx - w / 2 >= x0:
            x0 = cx - w / 2
        elif 2 * (cx - x0) >= 430:
            w = 2 * (cx - x0)
        return x0, 7.0, w, 44.0


def icon(c, path, x, y, size=None):
    n = clone(c.src, path, need=False)
    if n is None:
        return None
    if size:
        scale(n, size / n["w"])
    return put(n, x, y)


def chip(c, name, x, y, word, fill, icon_path=None, h=18.0):
    """a square tag: icon and / or word; returns (node, width)"""
    T = c.T
    iw = 18.0 if icon_path else 0.0
    ww = tw(word, T) if word else 0.0
    w = (iw + ww + (10 if word else 2) + (2 if (icon_path and word) else 0))
    kids = []
    if icon_path:
        ic = icon(c, icon_path, x + (4 if word else 1), y + (h - 18) / 2.0)
        if ic:
            kids.append(ic)
    n = frame(name, x, y, w, h, fill, th=2, children=kids)
    if word:
        n["children"].append(label("Word", x + (iw + 6 if icon_path else 5), y, ww + 2, h, word, T))
    return n, w


BOSS = "NimbusBattle.Root.TopCard"
PILLS = BOSS + ".Pills"


def boss_facts(c):
    d = c.src
    name = find(d, BOSS + ".BossBar.BossName")["text"]["text"]
    hp = find(d, BOSS + ".BossBar.Hp.Text")["text"]["text"]
    enraged = find(d, PILLS + ".Enraged", need=False) is not None
    wave = find(d, PILLS + ".Wave", need=False)
    timer = find(d, BOSS + ".ModeCard.Body.Timer")["text"]["text"]
    return {"name": name, "hp": hp if "/" in hp else hp + " / 558K", "short": hp.split(" /")[0], "enraged": enraged,
            "wave": wave["text"]["text"] if wave else None, "timer": timer, "frac": 154.0 / 558.0 if enraged else 555.0 / 558.0}


def leave_key(c, x, y, w, h):
    n = clone(c.src, "NimbusBattle.Root.LeaveButton")
    resize_button(n, x, y, w, h)
    n["text"]["size"] = c.T
    return n


# ------------------------------------------------------------------------------------------------ T1: the boss bar
def t1_remove(c):
    remove(c.d, BOSS, "NimbusBattle.Root.LeaveButton")


def t1_a(c):
    """TOP LINE: one strip in Roblox's top band, right of the Shop pill"""
    f = boss_facts(c)
    t1_remove(c)
    x0, y0, w, h = c.band()
    T = c.T
    wide = w >= 480
    lw, lh = (56.0, 38.0) if c.phone else (76.0, 34.0)
    strip = frame("TopLine", x0, y0, w, h, STONE, lip=RED_LIP if f["enraged"] else STONE_LIP)
    kids = strip["children"]
    r1 = y0 + 3 if c.phone else y0 + 2
    r2 = r1 + 21 if c.phone else r1 + 20
    lx = x0 + w - 6 - lw
    kids.append(leave_key(c, lx, y0 + (h - 3 - lh) / 2.0, lw, lh))
    right = lx - 8
    x = x0 + 8
    if not c.phone:
        head = clone(c.src, BOSS + ".BossBar.Portrait")
        scale(head, 36.0 / head["w"])
        put(head, x0 + 5, y0 + 2.5)
        kids.append(head)
        x = x0 + 48
    nsize = T if c.phone else T + 2
    nw = min(tw(f["name"], nsize) + 2, 124.0)
    kids.append(label("BossName", x, r1, nw, 18, f["name"], nsize))
    x += nw + 6
    ch, cw = chip(c, "Element", x, r1, "Storm" if wide else None, STORM, PILLS + ".Element.LeadIcon")
    kids.append(ch)
    x += cw + 6
    if f["enraged"]:
        ch, cw = chip(c, "Enraged", x, r1, "Enraged" if wide else None, RED, PILLS + ".Enraged.LeadIcon")
        kids.append(ch)
        x += cw + 6
    if wide and f["wave"]:
        ch, cw = chip(c, "Wave", x, r1, f["wave"], CREAM)
        kids.append(ch)
        x += cw + 6
    if wide:
        ch, cw = chip(c, "Players", x, r1, "3", BLUE, PILLS + ".Players.LeadIcon")
        if x + cw + 8 <= right - (tw(f["timer"], T) + 4):  # only where it clears the clock (not at 780 wide)
            kids.append(ch)
            x += cw + 6
    # right side of row 1: the clock, left of it my share
    cwid = tw(f["timer"], T) + 4
    kids.append(label("Timer", right - cwid, r1, cwid, 18, f["timer"], T, xa="Right"))
    share = "18% · Gold 25%" if (not c.phone and w >= 600) else "18%"
    sw = 18 + tw(share, T) + 12
    sx = right - cwid - 8 - sw
    row2_right = right
    if c.phone and not wide:
        if sx >= x:
            ch, _ = chip(c, "Share", sx, r1, share, CREAM, PILLS + ".SharePill.LeadIcon")
            kids.append(ch)
    else:  # a wide strip's row 1 is full of word chips: my share sits on row 2, right of the number
        ch, _ = chip(c, "Share", right - sw, r2, share, CREAM, PILLS + ".SharePill.LeadIcon")
        kids.append(ch)
        row2_right = right - sw - 8
    # row 2: the bar and the number
    num = f["hp"] if wide else f["short"]
    nwid = tw(num, T) + 4
    bx0 = x0 + (48 if not c.phone else 8)
    bw = row2_right - nwid - 6 - bx0
    n = 30 if bw > 380 else (20 if bw > 200 else 14)
    kids.append(track("Hp", bx0, r2, bw, 18, n, max(1, round(f["frac"] * n)), RED))
    kids.append(label("HpText", row2_right - nwid, r2, nwid, 18, num, T, xa="Right"))
    add(c.d, [strip])
    return {"box": [x0, y0, w, h], "bar_w": bw}


def t1_b(c):
    """CORNER PLATE: a small card in the top right corner; the wave list stacks under it; Leave in the top band"""
    f = boss_facts(c)
    T = c.T
    d = c.d
    en = find(d, "NimbusBattle.Root.Enemies", need=False)
    row1 = find(d, "NimbusBattle.Root.Enemies.Row1", need=False)
    t1_remove(c)
    out = []
    if c.phone:
        pw, ph = 170.0, 70.0
        px, py = c.W - 8 - pw, 62.0
        plate = frame("TopLine", px, py, pw, ph, STONE, lip=RED_LIP if f["enraged"] else STONE_LIP)
        k = plate["children"]
        cw = tw(f["timer"], T) + 4
        k.append(label("BossName", px + 8, py + 3, pw - 16 - cw - 4, 18, f["name"], T))
        k.append(label("Timer", px + pw - 8 - cw, py + 3, cw, 18, f["timer"], T, xa="Right"))
        nw = tw(f["short"], T) + 4
        k.append(track("Hp", px + 8, py + 24, pw - 16 - nw - 4, 18, 12, max(1, round(f["frac"] * 12)), RED))
        k.append(label("HpText", px + pw - 8 - nw, py + 24, nw, 18, f["short"], T, xa="Right"))
        x = px + 8
        for nm, word, fill, ic in (("Element", None, STORM, PILLS + ".Element.LeadIcon"),
                                   ("Enraged", None, RED, PILLS + ".Enraged.LeadIcon") if f["enraged"] else (None,) * 4,
                                   ("Share", "18%", CREAM, PILLS + ".SharePill.LeadIcon"),
                                   ("Wave", f["wave"].replace("Wave ", "") if f["wave"] else None, CREAM, None) if f["wave"] else (None,) * 4):
            if nm is None:
                continue
            ch, w2 = chip(c, nm, x, py + 46, word, fill, ic)
            k.append(ch)
            x += w2 + 6
        out.append(plate)
        out.append(node("TopLineLeave", 0, 0, 0, 0, children=[leave_key(c, c.band_r - 56, 9, 56, 40)]))
        # the wave list: one row and the count, under the plate
        if row1:
            top = py + ph + 8
            r = find(d, "NimbusBattle.Root.Enemies.Row1")
            shift(r, 0, top - r["y"])
            remove(d, "NimbusBattle.Root.Enemies.Row2", "NimbusBattle.Root.Enemies.Row3", "NimbusBattle.Root.Enemies.Row4")
            more = find(d, "NimbusBattle.Root.Enemies.More", need=False)
            if more:
                shift(more, 0, top + 36 - more["y"])
                more["text"]["text"] = "+3 more"
    else:
        s = c.s
        pw = (en["w"] if en else 300.0 * s)
        px = (en["x"] if en else c.W - 12 - pw)
        cur = find(d, "NimbusHud.TopRight.Currency", need=False)
        py = (cur["y"] + cur["h"] + 10) if cur else 70.0
        ph = 92.0
        plate = frame("TopLine", px, py, pw, ph, STONE, lip=RED_LIP if f["enraged"] else STONE_LIP)
        k = plate["children"]
        lw, lh = 76.0 * s + 10, 26.0
        k.append(leave_key(c, px + pw - 8 - lw, py + 5, lw, lh))
        cw = tw(f["timer"], T + 2) + 4
        k.append(label("Timer", px + pw - 16 - lw - cw, py + 5, cw, 24, f["timer"], T + 2, xa="Right"))
        k.append(label("BossName", px + 8, py + 5, pw - 32 - lw - cw, 24, f["name"], T + 2))
        nw = tw(f["hp"], T) + 4
        k.append(track("Hp", px + 8, py + 34, pw - 16 - nw - 6, 20, 16, max(1, round(f["frac"] * 16)), RED))
        k.append(label("HpText", px + pw - 8 - nw, py + 34, nw, 20, f["hp"], T, xa="Right"))
        x = px + 8
        for nm, word, fill, ic in (("Element", None, STORM, PILLS + ".Element.LeadIcon"),
                                   ("Enraged", "Enraged", RED, PILLS + ".Enraged.LeadIcon") if f["enraged"] else (None,) * 4,
                                   ("Wave", f["wave"], CREAM, None) if f["wave"] else (None,) * 4,
                                   ("Share", "18%", GOLD, PILLS + ".SharePill.LeadIcon")):
            if nm is None:
                continue
            ch, w2 = chip(c, nm, x, py + 60, word, fill, ic)
            if x + w2 <= px + pw - 6:
                k.append(ch)
                x += w2 + 6
        out.append(plate)
        if en:
            e = find(d, "NimbusBattle.Root.Enemies")
            shift(e, 0, py + ph + 10 - e["y"])
    add(d, out)


def t1_c(c):
    """SLIM BAR: today's place (top centre, under the top band), two thin rows, no picture, no tag rows"""
    f = boss_facts(c)
    d = c.d
    T = c.T
    top = find(d, BOSS)
    lv = clone(c.src, "NimbusBattle.Root.LeaveButton")
    x0, y0, w = top["x"], top["y"], top["w"]
    t1_remove(c)
    h = 62.0 if c.phone or c.s < 1 else 72.0
    card = frame("TopLine", x0, y0, w, h, STONE, lip=RED_LIP if f["enraged"] else STONE_LIP, lip_h=4)
    k = card["children"]
    lw, lh = lv["w"], lv["h"]
    k.append(leave_key(c, x0 + w - 8 - lw, y0 + 6, lw, lh))
    cw = tw(f["timer"], T) + 4
    right = x0 + w - 8 - lw - 6
    k.append(label("Timer", right - cw, y0 + 6, cw, lh, f["timer"], T, xa="Right"))
    x = x0 + 8
    nw = min(tw(f["name"], T) + 2, right - cw - 6 - x)
    k.append(label("BossName", x, y0 + 6, nw, lh, f["name"], T))
    x += nw + 6
    wide = w >= 380
    for nm, word, fill, ic in (("Enraged", "Enraged" if wide else None, RED, PILLS + ".Enraged.LeadIcon") if f["enraged"] else (None,) * 4,
                               ("Element", "Storm" if wide else None, STORM, PILLS + ".Element.LeadIcon"),
                               ("Wave", f["wave"], CREAM, None) if (wide and f["wave"]) else (None,) * 4,
                               ("Share", "18%", GOLD, PILLS + ".SharePill.LeadIcon")):
        if nm is None:
            continue
        ch, w2 = chip(c, nm, x, y0 + 6 + (lh - 18) / 2.0, word, fill, ic)
        if x + w2 <= right - cw - 6:
            k.append(ch)
            x += w2 + 6
    num = f["hp"] if wide else f["short"]
    nwid = tw(num, T) + 4
    by = y0 + 6 + lh + 5
    bh = h - 4 - 5 - (by - y0)
    k.append(track("Hp", x0 + 8, by, w - 16 - nwid - 6, bh, 20 if w < 380 else 30, max(1, round(f["frac"] * (20 if w < 380 else 30))), RED))
    k.append(label("HpText", x0 + w - 8 - nwid, by, nwid, bh, num, T, xa="Right"))
    add(d, [card])


# ------------------------------------------------------------------------------ T2: my pet's card and the two helpers
TEAM = "NimbusBattle.Root.Team"


def pet_facts(c):
    d = c.src
    name = find(d, TEAM + ".Fighter.Body.PetName")["text"]["text"]
    hp = find(d, TEAM + ".Fighter.Body.HpText")["text"]["text"].split(" /")[0]
    lit = 0
    for i in range(1, 11):
        b = find(d, TEAM + ".Fighter.Body.Hp.Blocks.Block%d" % i, need=False)
        if b and b.get("children") and tuple(b["children"][0].get("bg", [])) == GREEN:
            lit += 1
    return {"name": name, "hp": hp, "lit": lit or 8}


def hearts(c, x, y, size=14.4, gap=1.6):
    out = []
    for i in range(1, 4):
        hh = clone(c.src, TEAM + ".Fighter.Body.Lives.Heart%d" % i, need=False)
        if hh:
            scale(hh, size / hh["w"])
            out.append(put(hh, x + (i - 1) * (size + gap), y))
    return out


def portrait(c, i, x, y, size=44.0, keep_count=True):
    p = clone(c.src, TEAM + ".Helpers.Helper%d.Disc.Portrait" % i, need=False)
    if p is None:
        return None
    if not keep_count:
        p["children"] = [k for k in p["children"] if k.get("name") not in ("KO", "Count")]
    scale(p, size / p["w"])
    return put(p, x, y)


def order_key(c, which, x, y):
    n = clone(c.src, "NimbusBattle.Root." + which, need=False)
    return put(n, x, y) if n else None


def swap_key(c, i, x, y, w=44.0, h=44.0):
    ko = find(c.src, TEAM + ".Helpers.Helper%d.Disc.Portrait.KO" % i, need=False) is not None
    k = frame("Swap%d" % i, x, y, w, h, SAND if not ko else (235, 226, 208), lip=SAND_LIP, lip_h=4)
    ic = icon(c, TEAM + ".Helpers.Helper%d.Swap.LeadIcon" % i, x + (w - 18) / 2.0, y + 4)
    if ic:
        k["children"].append(ic)
    k["children"].append(label("Word", x, y + 22, w, 16, "Swap", 14.4, font="NunitoExtraBold", xa="Center",
                               color=INK if not ko else (150, 128, 104)))
    return k


def t2_remove(c):
    remove(c.d, TEAM, "NimbusBattle.Root.Cheer", "NimbusBattle.Root.Retreat")


def t2_a(c):
    """SLIM CARD + KEYS: name, hearts, HP bar and number; the helpers are two square keys, Swap and the orders beside"""
    d = c.d
    f = pet_facts(c)
    if not c.phone:
        return t2_a_pc(c, f)
    has_helpers = find(d, TEAM + ".Helpers.Helper1", need=False) is not None
    x0, y0, w, h = 8.0, 62.0, 168.0, 44.0
    card = frame("PetCard", x0, y0, w, h, CREAM, lip=GOLD_LIP)
    k = card["children"]
    hw = 3 * 14.4 + 2 * 1.6
    k.append(label("PetName", x0 + 6, y0 + 3, w - 12 - hw - 4, 17, f["name"], 14.4))
    k.extend(hearts(c, x0 + w - 6 - hw, y0 + 4))
    nw = tw(f["hp"], 14.4) + 2
    k.append(blocks("Hp", x0 + 6, y0 + 22, w - 12 - nw - 4, 15, 10, f["lit"], GREEN))
    k.append(label("HpText", x0 + w - 6 - nw, y0 + 21, nw, 17, f["hp"], 14.4, xa="Right"))
    helpers, orders = [], []
    if has_helpers:
        for i, yy in ((1, 112.0), (2, 162.0)):
            helpers.append(portrait(c, i, 8, yy))
            helpers.append(swap_key(c, i, 62, yy))
        orders = [order_key(c, "Cheer", 116, 111), order_key(c, "Retreat", 116, 161)]
    else:
        orders = [order_key(c, "Cheer", 8, 112), order_key(c, "Retreat", 66, 112)]
    t2_remove(c)
    add(d, [card, node("Helpers", 0, 0, 0, 0, children=[x for x in helpers if x]),
            node("Orders", 0, 0, 0, 0, children=[x for x in orders if x])])


def t2_a_pc(c, f):
    """PC: the same parts list at PC size: the card loses the energy bar and its line (the special's key shows it)"""
    d = c.d
    fig = find(d, TEAM + ".Fighter")
    body = TEAM + ".Fighter.Body"
    hp = find(d, body + ".Hp")
    hpt = find(d, body + ".HpText")
    new_h = (hp["y"] + hp["h"]) - fig["y"] + 12 * c.s + 6
    cut = fig["h"] - new_h
    card = frame("PetCard", fig["x"], fig["y"], fig["w"], new_h, CREAM, lip=GOLD_LIP, lip_h=6 if c.s >= 1 else 5)
    k = card["children"]
    for nm in ("PetName", "Level", "Element", "Hp", "HpText"):
        n = clone(c.src, body + "." + nm, need=False)
        if n:
            k.append(n)
    # the hearts move up beside the element badge (the stars' slot keeps its star)
    st = clone(c.src, body + ".Stars", need=False)
    if st:
        k.append(st)
    hs = hearts(c, hpt["x"] + hpt["w"] - 3 * 22 * c.s - 4, hp["y"] + (hp["h"] - 22 * c.s) / 2.0, size=22 * c.s, gap=2)
    # the short number (the bar shows the share), then the hearts
    for n in k:
        if n["name"] == "HpText":
            n["text"]["text"] = f["hp"]
            n["text"]["xa"] = "Left"
            n["w"] = n["w"] - 3 * 22 * c.s - 10
    k.extend(hs)
    helpers = clone(c.src, TEAM + ".Helpers", need=False)
    if helpers:
        shift(helpers, 0, -cut)

        def drop_level(n):
            n["children"] = [x for x in n.get("children", []) if x.get("name") != "Level"]
            for x in n["children"]:
                drop_level(x)
        drop_level(helpers)
        # the buff name and Swap move up into the level tag's room
        for hn in helpers["children"]:
            for x in hn.get("children", []):
                if x.get("name") in ("Buff", "Swap", "SwapHit"):
                    shift(x, 0, -26 * c.s)
        helpers["name"] = "Helpers"
    remove(d, TEAM)
    add(d, [card, helpers])


def t2_b(c):
    """TILES: no card. One row: my pet's tile with its HP bar, then the two helper tiles. Swap = hold (as built)"""
    d = c.d
    f = pet_facts(c)
    has_helpers = find(d, TEAM + ".Helpers.Helper1", need=False) is not None
    x0, y0 = 8.0, 62.0
    plate = frame("PetCard", x0, y0, 110, 52, CREAM)
    k = plate["children"]
    pic = portrait(c, 2, x0 + 2, y0 + 2, 38, keep_count=False) if has_helpers else None
    if pic:
        k.append(pic)
    tx = x0 + (46 if pic else 6)
    k.append(label("HpText", tx, y0 + 2, 110 - (tx - x0) - 4, 18, f["hp"], 16.0))
    k.extend(hearts(c, tx, y0 + 22))
    k.append(blocks("Hp", x0 + 2, y0 + 42, 106, 8, 10, f["lit"], GREEN))
    helpers = []
    if has_helpers:
        for i, xx in ((1, 124.0), (2, 174.0)):
            helpers.append(portrait(c, i, xx, y0, 44))
            b = frame("HoldMark%d" % i, xx + 24, y0 + 28, 20, 16, SAND, th=1)
            ic = icon(c, TEAM + ".Helpers.Helper%d.Swap.LeadIcon" % i, xx + 25, y0 + 27)
            if ic:
                b["children"].append(ic)
            helpers.append(b)
    orders = [order_key(c, "Cheer", 8, 120), order_key(c, "Retreat", 66, 120)]
    t2_remove(c)
    add(d, [plate, node("Helpers", 0, 0, 0, 0, children=[x for x in helpers if x]),
            node("Orders", 0, 0, 0, 0, children=[x for x in orders if x])])


def t2_c(c):
    """FOOT BAR: my pet's HP at the foot of the screen, where my own health bar is while walking; helper tiles top left"""
    d = c.d
    f = pet_facts(c)
    has_helpers = find(d, TEAM + ".Helpers.Helper1", need=False) is not None
    w, h = 240.0, 28.0
    x0, y0 = c.W / 2.0 - w / 2.0, c.H - 60.0
    foot = frame("Foot", x0, y0, w, h, STONE, lip=STONE_LIP)
    k = foot["children"]
    hw = 3 * 14.4 + 2 * 1.6
    nw = tw(f["hp"], 14.4) + 2
    k.append(blocks("Hp", x0 + 8, y0 + 5, w - 16 - nw - hw - 12, 15, 10, f["lit"], GREEN))
    k.append(label("HpText", x0 + w - 8 - hw - 6 - nw, y0 + 4, nw, 17, f["hp"], 14.4, xa="Right"))
    k.extend(hearts(c, x0 + w - 8 - hw, y0 + 5))
    helpers = []
    if has_helpers:
        for i, xx in ((1, 8.0), (2, 58.0)):
            helpers.append(portrait(c, i, xx, 62, 44))
            b = frame("HoldMark%d" % i, xx + 24, 62 + 28, 20, 16, SAND, th=1)
            ic = icon(c, TEAM + ".Helpers.Helper%d.Swap.LeadIcon" % i, xx + 25, 62 + 27)
            if ic:
                b["children"].append(ic)
            helpers.append(b)
    oy = 120 if has_helpers else 62
    orders = [order_key(c, "Cheer", 8, oy), order_key(c, "Retreat", 66, oy)]
    t2_remove(c)
    add(d, [foot, node("Helpers", 0, 0, 0, 0, children=[x for x in helpers if x]),
            node("Orders", 0, 0, 0, 0, children=[x for x in orders if x])])


# ------------------------------------------------------------------------------------------- T3: the walking HUD
VIT = "NimbusHud.BottomLeft.Vitals"
TUT = "NimbusTutorial.TutorialPanel"


def dash_pips(c):
    """the four dash charges as pips on the DASH key itself (touch)"""
    k = find(c.d, "MobileControls.DashButton", need=False)
    if not k:
        return None
    w = 4 * 10 + 3 * 4
    x = k["x"] + (k["w"] - w) / 2.0
    y = k["y"] + k["h"] - 5 - 9
    return node("DashPips", x, y, w, 7, children=[node("Pip%d" % i, x + i * 14, y, 10, 7, WOOD, 0,
                children=[node("Face", x + i * 14 + 1.5, y + 1.5, 7, 4, GOLD, 0)]) for i in range(4)])


def goal_tile(c):
    """the goal strip folded to Nimbus' tile (the strip's own portrait), with the step count"""
    d = c.d
    p = find(d, TUT + ".Slide.Portrait", need=False)
    strip = find(d, TUT + ".Slide.QuestStrip", need=False)
    if not p or not strip:
        return None
    x, y = strip["x"], strip["y"]
    pic = clone(c.src, TUT + ".Slide.Portrait")
    cnt = find(d, TUT + ".Slide.QuestStrip.QuestCount", need=False)
    tile = frame("GoalTile", x, y, 52, 52, STONE, lip=STONE_LIP)
    put(pic, x + (52 - pic["w"]) / 2.0, y + 2)
    tile["children"].append(pic)
    if cnt:
        t = cnt["text"]["text"]
        cl = label("Count", x + 52 - tw(t, 14.4) - 8, y + 32, tw(t, 14.4) + 8, 17, t, 14.4, bg=CREAM, xa="Center")
        cl["z"] = 50
        tile["children"].append(cl)
    remove(d, TUT)
    return tile


def foot_slim(c):
    d = c.d
    num = find(d, VIT + ".Body.HpTrack.HealthNumber")["text"]["text"].split(" /")[0]
    lit = 5 if num == "100" else 2
    if c.phone or c.s < 1:
        w, h = 240.0, 28.0
        x0, y0 = c.W / 2.0 - w / 2.0, c.H - (60.0 if c.phone else 70.0)
        foot = frame("Foot", x0, y0, w, h, STONE, lip=STONE_LIP)
        k = foot["children"]
        he = icon(c, VIT + ".Body.Heart", x0 + 5, y0 + 3)
        if he:
            k.append(he)
        k.append(blocks("Hp", x0 + 28, y0 + 5, 62, 15, 5, lit, RED))
        k.append(label("HpText", x0 + 94, y0 + 4, 34, 17, num, 14.4))
        bolt = icon(c, VIT + ".Body.StaminaGroup.StaminaBadge", x0 + 134, y0 + 3)
        if bolt:
            k.append(bolt)
        k.append(blocks("Stamina", x0 + 156, y0 + 5, 78, 15, 4, 4, GOLD))
    else:
        w, h = 360.0, 36.0
        x0, y0 = c.W / 2.0 - w / 2.0, c.H - 90.0
        foot = frame("Foot", x0, y0, w, h, STONE, lip=STONE_LIP, lip_h=4)
        k = foot["children"]
        he = icon(c, VIT + ".Body.Heart", x0 + 6, y0 + 5)
        if he:
            k.append(he)
        k.append(blocks("Hp", x0 + 36, y0 + 7, 110, 19, 5, lit, RED))
        k.append(label("HpText", x0 + 152, y0 + 6, 44, 21, num, 16.0))
        bolt = icon(c, VIT + ".Body.StaminaGroup.StaminaBadge", x0 + 204, y0 + 5)
        if bolt:
            k.append(bolt)
        k.append(blocks("Stamina", x0 + 232, y0 + 7, 120, 19, 4, 4, GOLD))
    remove(d, VIT)
    return foot


def t3_a(c):
    """HIDE WHEN FULL: no foot card while health and dash are full; the goal strip folds to Nimbus' tile"""
    out = [goal_tile(c)]
    remove(c.d, VIT)
    if c.phone:
        out.append(dash_pips(c))
    add(c.d, out)


def t3_b(c):
    """SLIM ALWAYS: one thin foot bar (no name plate), always there; the goal strip becomes one line"""
    d = c.d
    out = [foot_slim(c)]
    strip = find(d, TUT + ".Slide.QuestStrip", need=False)
    if strip:
        x, y, w = strip["x"], strip["y"], strip["w"]
        title = find(d, TUT + ".Slide.QuestStrip.QuestTitle")["text"]["text"]
        cnt = find(d, TUT + ".Slide.QuestStrip.QuestCount")["text"]["text"]
        line = frame("GoalTile", x, y, min(w, 300), 32, STONE, lip=STONE_LIP)
        line["children"].append(label("Title", x + 8, y + 5, tw(title, 16) + 4, 20, title, 16.0))
        line["children"].append(label("Count", x + 14 + tw(title, 16), y + 5, 40, 20, cnt, 14.4))
        plus = frame("Open", x + min(w, 300) - 34, y + 3, 28, 23, CREAM)
        plus["children"].append(label("Plus", x + min(w, 300) - 34, y + 3, 28, 23, "+", 18.0, xa="Center"))
        line["children"].append(plus)
        remove(d, TUT)
        out.append(line)
    add(d, out)


def t3_c(c):
    """CLEAR WALK: the menu tiles fold to their edge tab while you walk, the wallet joins the top band, no foot card"""
    d = c.d
    out = [goal_tile(c)]
    remove(d, VIT)
    if c.phone:
        col = find(d, "NimbusMenu.MenuColumn", need=False)
        tog = clone(c.src, "NimbusMenu.MenuColumn.Toggle", need=False)
        if col and tog:
            tab = frame("MenuTab", 0, tog["y"], 24, tog["h"], CREAM, lip=STONE_LIP, lip_h=5)
            arrow = clone(c.src, "NimbusMenu.MenuColumn.Toggle.Arrow.Icon", need=False)
            if arrow:
                put(arrow, 2, tog["y"] + (tog["h"] - arrow["h"]) / 2.0 - 2)
                tab["children"].append(arrow)
            remove(d, "NimbusMenu.MenuColumn")
            out.append(tab)
        cur = find(d, "NimbusHud.TopRight.Currency", need=False)
        if cur:
            gift = find(d, "NimbusDaily.GiftsButton", need=False)
            dy = cur["h"] + 6
            shift(cur, c.pill_r + 8 - cur["x"], 15 - cur["y"])
            if gift:
                shift(gift, 0, -dy)
            for g in d["guis"]:
                if g["name"] == "NimbusBoosts":
                    for n in g["nodes"]:
                        shift(n, 0, -dy)
        out.append(dash_pips(c))
    add(d, out)


# ----------------------------------------------------------------------------------------- T4: the obby match card
MP = "NimbusHud.TopLeft.MatchPanel"
IN = MP + ".Content.Inner"


def match_facts(c):
    d = c.src
    return {"diff": find(d, IN + ".Difficulty")["text"]["text"], "timer": find(d, IN + ".Timer")["text"]["text"],
            "coins": find(d, IN + ".Tokens")["text"]["text"]}


def match_leave(c, x, y, w, h):
    n = clone(c.src, IN + ".LeaveMatch")
    resize_button(n, x, y, w, h)
    n["text"]["size"] = c.T
    return n


def racers(c):
    """(name, share of the course, state) from the card's chips"""
    out = []
    for i in range(1, 5):
        ch = find(c.src, IN + ".Team.Chip%d" % i, need=False)
        if not ch:
            continue
        nm = None
        for m in walk([ch]):
            if isinstance(m.get("text"), dict) and m["text"].get("text"):
                nm = m["text"]["text"]
                break
        out.append((nm or "?", (0.45, 0.8, 0.1, 0.3)[i - 1], "me" if i == 1 else ("out" if (nm or "").startswith(("Fallen", "Quiet")) else "in")))
    return out


def race_track(c, x, y, w, rs):
    kids = [node("Line", x, y + 7, w, 4, WOOD, 0)]
    for nm, fr, st in sorted(rs, key=lambda r: r[2] == "me"):
        px = x + fr * (w - 12)
        fill = GOLD if st == "me" else (CREAM if st == "in" else (200, 190, 176))
        sz = 14 if st == "me" else 11
        kids.append(node("Pip", px, y + 9 - sz / 2.0, sz * 0.8, sz, WOOD, 0,
                         children=[node("Face", px + 2, y + 9 - sz / 2.0 + 2, sz * 0.8 - 4, sz - 4, fill, 0)]))
    return node("Track", x, y, w, 18, children=kids)


def t4_a(c):
    """TOP LINE: the match's facts in one strip in the top band; the racers are pips on one track"""
    d = c.d
    f = match_facts(c)
    rs = racers(c)
    T = c.T
    x0, y0, w, h = c.band()
    lw, lh = (56.0, 38.0) if c.phone else (76.0, 34.0)
    strip = frame("ObbyCard", x0, y0, w, h, STONE, lip=STONE_LIP)
    k = strip["children"]
    r1 = y0 + 3 if c.phone else y0 + 2
    r2 = r1 + 21 if c.phone else r1 + 20
    lx = x0 + w - 6 - lw
    k.append(match_leave(c, lx, y0 + (h - 3 - lh) / 2.0, lw, lh))
    right = lx - 8
    x = x0 + 8
    b = clone(c.src, IN + ".Badge")
    b["children"] = [m for m in b["children"] if not m["name"].startswith("Finish")]
    scale(b, 18.0 / b["w"])
    for m in walk([b]):
        if isinstance(m.get("text"), dict):
            m["text"]["size"] = 14.4
    k.append(put(b, x, r1))
    x += 24
    k.append(label("Difficulty", x, r1, tw(f["diff"], T) + 2, 18, f["diff"], T))
    x += tw(f["diff"], T) + 4
    star = icon(c, IN + ".Difficulty.TrailIcon", x, r1)
    if star:
        k.append(star)
    cw = tw(f["timer"], 16.0) + 4
    k.append(label("Timer", right - cw, r1, cw, 18, f["timer"], 16.0, xa="Right"))
    coin = "7/24" if w < 400 else f["coins"]
    ch, cw2 = chip(c, "Coins", 0, r1, coin, CREAM, IN + ".Tokens.LeadIcon")
    shift(ch, right - cw - 8 - cw2, 0)
    k.append(ch)
    cb = clone(c.src, IN + ".CheckpointBar.BlockRow", need=False)
    x = x0 + 8
    if cb:
        scale(cb, min(1.0, 16.0 / cb["h"]))
        k.append(put(cb, x, r2 + 1))
        x += cb["w"] + 8
    k.append(race_track(c, x, r2, right - x, rs))
    out = [strip]
    if not c.phone:
        team = clone(c.src, IN + ".Team", need=False)
        if team:
            put(team, 12, 70)
            team["name"] = "ObbyRacers"
            out.append(team)
    remove(d, MP)
    add(d, out)


def t4_b(c):
    """LEFT RAIL: a narrow card on the left edge in the menu tiles' place (the tiles hide in a match); Leave in the top band"""
    d = c.d
    f = match_facts(c)
    rs = racers(c)
    x0, y0, w = 8.0, 62.0, 150.0
    h = 78.0 + 20.0 * len(rs) + 6
    card = frame("ObbyCard", x0, y0, w, h, STONE, lip=STONE_LIP)
    k = card["children"]
    b = clone(c.src, IN + ".Badge")
    b["children"] = [m for m in b["children"] if not m["name"].startswith("Finish")]
    scale(b, 18.0 / b["w"])
    for m in walk([b]):
        if isinstance(m.get("text"), dict):
            m["text"]["size"] = 14.4
    k.append(put(b, x0 + 6, y0 + 5))
    k.append(label("Difficulty", x0 + 30, y0 + 5, tw(f["diff"], 14.4) + 2, 18, f["diff"], 14.4))
    star = icon(c, IN + ".Difficulty.TrailIcon", x0 + 34 + tw(f["diff"], 14.4), y0 + 5)
    if star:
        k.append(star)
    k.append(label("Timer", x0 + 6, y0 + 27, 60, 24, f["timer"], 20.0))
    ch, cw = chip(c, "Coins", 0, y0 + 30, "7/24", CREAM, IN + ".Tokens.LeadIcon")
    shift(ch, x0 + w - 6 - cw, 0)
    k.append(ch)
    cb = clone(c.src, IN + ".CheckpointBar.BlockRow", need=False)
    if cb:
        scale(cb, min(1.0, 16.0 / cb["h"]))
        k.append(put(cb, x0 + 6, y0 + 56))
    y = y0 + 78
    for nm, fr, st in rs:
        fill = GOLD if st == "me" else CREAM
        k.append(label("Racer", x0 + 6, y, w - 12, 14, nm, 14.4, font="NunitoExtraBold",
                       color=INK if st != "out" else (150, 128, 104)))
        k.append(node("RacerBar", x0 + 6, y + 15, w - 12, 3, SAND_LIP, 0,
                      children=[node("Fill", x0 + 6, y + 15, (w - 12) * fr, 3, RED if st != "out" else (200, 190, 176), 0)]))
        y += 20
    remove(d, MP, "NimbusMenu.MenuColumn")
    add(d, [card, node("ObbyLeave", 0, 0, 0, 0, children=[match_leave(c, c.band_r - 56, 9, 56, 40)])])


def t4_c(c):
    """FOLD: a small clock chip in today's corner; a tap opens today's card for 5 s"""
    d = c.d
    f = match_facts(c)
    p = find(d, MP)
    x0, y0 = p["x"], p["y"]
    w, h = 150.0, 44.0
    chipc = frame("ObbyCard", x0, y0, w, h, STONE, lip=STONE_LIP)
    k = chipc["children"]
    k.append(label("Timer", x0 + 6, y0 + 2, 50, 20, f["timer"], 18.0))
    cb = clone(c.src, IN + ".CheckpointBar.BlockRow", need=False)
    if cb:
        scale(cb, 14.0 / cb["h"])
        k.append(put(cb, x0 + 62, y0 + 5))
    ch, cw = chip(c, "Coins", x0 + 6, y0 + 22, "7/24", CREAM, IN + ".Tokens.LeadIcon")
    k.append(ch)
    k.append(label("Difficulty", x0 + 12 + cw, y0 + 22, 60, 18, f["diff"], 14.4))
    lv = match_leave(c, x0 + w + 8, y0, 60, 44)
    remove(d, MP)
    add(d, [chipc, node("ObbyLeave", 0, 0, 0, 0, children=[lv])])


# ------------------------------------------------------------------------------------------------------ the list
PHONES = ["640x360", "667x375", "780x360", "844x390"]
PCS = ["1280x720", "1920x1080"]


def src(scene, size):
    for sub in ("now", "now_extra"):
        p = os.path.join(HERE, sub, "%s_%s.json" % (scene, size))
        if os.path.isfile(p):
            return p
    return None


JOBS = []
for size in PHONES + PCS:
    for opt, fns in (("T1A", [t1_a]), ("T1B", [t1_b]), ("T1C", [t1_c]), ("T2A", [t2_a]), ("PICK", [t2_a, t1_a])):
        JOBS.append((opt, "battle-raid-full", size, fns))
    for opt, fns in (("T3A", [t3_a]), ("T3B", [t3_b])):
        JOBS.append((opt, "lobby", size, fns))
    JOBS.append(("T4A", "match", size, [t4_a]))
for size in PHONES:
    for opt, fns in (("T2B", [t2_b]), ("T2C", [t2_c]), ("BOLD", [t2_b, t1_a])):
        JOBS.append((opt, "battle-raid-full", size, fns))
    JOBS.append(("T3C", "lobby", size, [t3_c]))
    for opt, fns in (("T4B", [t4_b]), ("T4C", [t4_c])):
        JOBS.append((opt, "match", size, fns))
for scene in ("battle-raid", "battle-raid-solo"):
    for opt, fns in (("PICK", [t2_a, t1_a]), ("BOLD", [t2_b, t1_a])):
        JOBS.append((opt, scene, "640x360", fns))
for size in ("640x360", "844x390", "1920x1080"):
    for opt, fns in (("T3A", [t3_a]), ("T3B", [t3_b]), ("T3C", [t3_c])):
        if opt == "T3C" and size == "1920x1080":
            continue
        JOBS.append((opt, "tutorial", size, fns))
JOBS.append(("T4A", "match-full", "640x360", [t4_a]))
JOBS.append(("T4B", "match-full", "640x360", [t4_b]))


def main():
    os.makedirs(OUT, exist_ok=True)
    made, skipped = 0, []
    for opt, scene, size, fns in JOBS:
        p = src(scene, size)
        if not p:
            skipped.append("%s %s %s (no now dump)" % (opt, scene, size))
            continue
        d = json.load(open(p, encoding="utf-8"))
        c = Ctx(d)
        try:
            for fn in fns:
                fn(c)
        except KeyError as e:
            skipped.append("%s %s %s (%s)" % (opt, scene, size, e))
            continue
        d["scenario"] = "MOCK %s on %s" % (opt, d.get("scenario"))
        json.dump(d, open(os.path.join(OUT, "%s_%s_%s.json" % (opt, scene, size)), "w", encoding="utf-8"))
        made += 1
    print("mock dumps written: %d" % made)
    for s in skipped:
        print("skipped: " + s)


if __name__ == "__main__":
    main()
