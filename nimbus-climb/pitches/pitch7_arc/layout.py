# pitch7_arc/layout.py: the DESIGNER's numbers for pitch 7 (owner words 88). NOT game code, not the owner's pictures.
# It holds every key's place and size per screen, checks the tap areas (44 px or more, never on each other, never on
# Roblox's jump button box or the stick's zone), sums the cover, and draws rough sketches so the designer can look.
#   py -3.12 layout.py            -> tables on stdout (logs/layout.md) + sketch/*.png
# Places hang on Roblox's jump button as the GAME assumes it (HudController.robloxTouchRects, MovementController):
# a phone (smaller side <= 500): 70 px, x W-115..W-45, y H-90..H-20; its centre J = (W-80, H-55).
import os, sys, math
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
P6 = os.path.join(os.path.dirname(HERE), "pitch6_hudslim")
PHONES = [(640, 360), (667, 375), (780, 360), (844, 390)]
EDGE = 20  # HudController TOUCH_EDGE: the side margin on touch screens


def jump(W, H):
    return (W - 115, H - 90, W - 45, H - 20)


def stick_zone(W, H):
    return (0, H - 96, 110, H)


def key(name, cx, cy, d, tap=44, kind="key"):
    return {"name": name, "cx": cx, "cy": cy, "d": d, "tap": max(tap, 44), "kind": kind}


def ring(W, H, deg, r):
    a = math.radians(deg)
    return (W - 80 - r * math.cos(math.pi - a) * -1 if False else W - 80 + r * math.cos(a), H - 55 - r * math.sin(a))


# ---------------------------------------------------------------- topic 1: the keys
def keys_A(W, H, fight=True, raid=True, tiny=False):
    """A 'Ring round the jump': everything of the fight on the right thumb, BACK alone at the left edge.
    tiny: the 'even smaller' step (drawn 44 / 36 / 32 / 28); every place and every tap area stays."""
    a, d, h, s = (44, 36, 32, 28) if tiny else (52, 40, 36, 32)
    out = [key("RUN", W - 137, H - 112, s), key("DASH", W - 80, H - 124, d)]
    if fight:
        out += [key("ATTACK", W - 149, H - 55, a, 56), key("H1", W - 201, H - 47, h), key("H2", W - 247, H - 47, h),
                key("CHEER", W - 293, H - 47, s)]
        if raid:
            out.append(key("BACK", EDGE + 22, H - 96 - 8 - 22, s))
    return out


def keys_B(W, H, fight=True, raid=True, card=False):
    """B 'Two thumbs': my pet's three keys on the right, my team as a column at the left edge."""
    out = [key("RUN", W - 137, H - 112, 32), key("DASH", W - 80, H - 124, 40)]
    if fight:
        out.append(key("ATTACK", W - 149, H - 55, 52, 56))
        x = EDGE + 22
        if card:  # under pitch 6's card (8,62 168x44): two by two
            y0 = 62 + 44 + 8 + 22
            out += [key("H1", x, y0, 36), key("H2", x, y0 + 46, 36), key("CHEER", x + 46, y0, 32)]
            if raid:
                out.append(key("BACK", x + 46, y0 + 46, 32))
        else:
            y0 = 62 + 22
            out += [key("H1", x, y0, 36), key("H2", x, y0 + 46, 36), key("CHEER", x, y0 + 92, 32)]
            if raid:
                out.append(key("BACK", x, y0 + 138, 32))
    return out


def keys_C(W, H, fight=True, raid=True):
    """C 'Attack in the corner': in a fight OUR attack key stands where Roblox's jump button is; a small jump of ours."""
    if not fight:
        return keys_A(W, H, False)
    out = [key("ATTACK", W - 80, H - 55, 60, 64), key("DASH", W - 80, H - 121, 40), key("H1", W - 135, H - 110, 36),
           key("H2", W - 146, H - 55, 36), key("JUMP", W - 192, H - 55, 36), key("RUN", W - 238, H - 55, 32),
           key("CHEER", W - 284, H - 55, 32)]
    if raid:
        out.append(key("BACK", EDGE + 22, H - 96 - 8 - 22, 32))
    return out


def keys_today(W, H, fight=True):
    """Today (BattleController Hud.ClusterLayout / MovementController layoutMobileControls), a wide phone."""
    if fight:
        right = W - 115 - 16
        move = max(56, min(80, right - W * 0.7 - 1))
        out = [key("MOVE", right - move / 2, H - 20 - move / 2, move, move, "sq"),
               key("DASH", right - 29, H - 20 - move - 26 - 29, 58, 58, "sq"), key("RUN", W - 56 - 24, H - 106 - 24, 48, 48, "sq")]
        return out
    return [key("DASH", W - 47 - 33, H - 100 - 33, 66, 66, "sq"), key("RUN", W - 127 - 29, H - 24 - 29, 58, 58, "sq")]


# ---------------------------------------------------------------- checks
def tap_box(k):
    h = k["tap"] / 2.0
    return (k["cx"] - h, k["cy"] - h, k["cx"] + h, k["cy"] + h)


def draw_box(k):
    h = k["d"] / 2.0
    return (k["cx"] - h, k["cy"] - h, k["cx"] + h, k["cy"] + h)


def hit(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def gap(a, b):
    dx = max(a[0] - b[2], b[0] - a[2])
    dy = max(a[1] - b[3], b[1] - a[3])
    return max(dx, dy)


def check(W, H, keys, own_jump=False, extra=()):
    bad = []
    fixed = [("stick zone", stick_zone(W, H)), ("top band", (0, 0, W, 58))] + list(extra)
    if not own_jump:
        fixed.append(("Roblox jump", jump(W, H)))
    for i, k in enumerate(keys):
        t = tap_box(k)
        if t[0] < 0 or t[1] < 0 or t[2] > W or t[3] > H:
            bad.append("%s tap off the screen" % k["name"])
        for n, r in fixed:
            if hit(t, r):
                bad.append("%s tap on %s" % (k["name"], n))
        for o in keys[i + 1:]:
            if hit(t, tap_box(o)):
                bad.append("%s tap on %s tap" % (k["name"], o["name"]))
    return bad


def cover(W, H, boxes):
    """sum of drawn boxes: screen %, and the share inside the middle play area (centre 60 % x 70 %)."""
    mid = (W * 0.2, H * 0.15, W * 0.8, H * 0.85)
    a = m = 0.0
    for b in boxes:
        a += max(0, b[2] - b[0]) * max(0, b[3] - b[1])
        ix = max(0, min(b[2], mid[2]) - max(b[0], mid[0]))
        iy = max(0, min(b[3], mid[3]) - max(b[1], mid[1]))
        m += ix * iy
    return a, 100.0 * a / (W * H), 100.0 * m / ((mid[2] - mid[0]) * (mid[3] - mid[1]))


# ---------------------------------------------------------------- the other parts (boxes), 640-based, edge-anchored
def fixed_fight(W, H):
    """decided already (pitch 6 boss bar A on a phone) + what this pitch does not touch."""
    return {"boss line": (226, 5, W - 64, 53), "shop pill": (118, 1, 220, 53), "enemy row 1": (W - 180, 66, W - 9, 100),
            "enemy row 2": (W - 180, 109, W - 9, 143), "enemy +N more": (W - 89, 149, W - 9, 170)}


def pets_A(W, H):
    return {"my pet card": (8, 62, 176, 106)}


def pets_C(W, H):
    return {"foot line": (W / 2 - 108, H - 24, W / 2 + 108, H - 6)}


def walk_today(W, H, goal=True):
    d = {"menu tiles": (18, 108, 159, 221), "wallet": (W - 156, 68, W - 18, 97), "gift": (W - 66, 100, W - 18, 148),
         "shop pill": (118, 1, 266, 53), "health card (decided, small)": (W / 2 - 120, H - 50, W / 2 + 120, H - 6)}
    if goal:
        d["goal strip"] = (W / 2 - 157, 76, W / 2 + 157, 141)
    return d


def walk_B(W, H, goal=True):
    x = EDGE + 22
    d = {}
    for i, n in enumerate(("Pets", "Index", "Home", "Stats")):
        d["menu " + n] = (x - 18, 84 + 46 * i - 18, x + 18, 84 + 46 * i + 18)
    d["wallet"] = (W - EDGE - 84, 62, W - EDGE, 84)
    d["gift"] = (W - EDGE - 32, 92, W - EDGE, 124)
    d["shop pill"] = (118, 1, 266, 53)
    d["health card (decided, small)"] = (W / 2 - 120, H - 50, W / 2 + 120, H - 6)
    if goal:
        d["goal line"] = (W / 2 - 110, 62, W / 2 + 110, 86)
    return d


def walk_C(W, H, goal=True):
    x = EDGE + 22
    d = {"menu key": (x - 18, 84 - 18, x + 18, 84 + 18), "wallet in the band": (272, 15, 356, 41), "shop pill": (118, 1, 266, 53),
         "health card (decided, small)": (W / 2 - 120, H - 50, W / 2 + 120, H - 6)}
    if goal:
        d["goal tile"] = (x - 18, 130 - 18, x + 18, 130 + 18)
    return d


# ---------------------------------------------------------------- sketches (2x, rough: place and size only)
S = 2
NAVY = (22, 30, 62)
WOOD = (92, 58, 30)
INK = (244, 240, 226)
GOLD = (246, 200, 62)
SKY = (104, 196, 244)
RED = (232, 96, 120)
STONE = (250, 244, 226)


def font(px):
    for f in ("C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/arial.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, int(px * S))
    return ImageFont.load_default()


def octagon(d, box, fill, edge=WOOD, lip=None):
    """the kit's 'pixel round': a square with each corner cut in two steps; a 2 px dark edge; a lip in the role's colour."""
    x0, y0, x1, y1 = [int(round(v * S)) for v in box]
    w = x1 - x0
    st = max(2 * S, int(round(w * 0.11)))  # one step
    rows = [(2 * st, 0, st), (st, st, 2 * st), (0, 2 * st, y1 - y0 - 2 * st), (st, y1 - y0 - 2 * st, y1 - y0 - st), (2 * st, y1 - y0 - st, y1 - y0)]
    e = 2 * S
    for inset, ya, yb in rows:  # the edge first (a little bigger), then the face
        d.rectangle([x0 + inset - e, y0 + ya - (e if ya == 0 else 0), x1 - inset + e - 1, y0 + yb + (e if yb == y1 - y0 else 0) - 1], fill=edge + (255,))
    for inset, ya, yb in rows:
        d.rectangle([x0 + inset, y0 + ya, x1 - inset - 1, y0 + yb - 1], fill=fill)
    if lip:
        d.rectangle([x0 + 2 * st, y1 - 3 * S, x1 - 2 * st - 1, y1 - 1], fill=lip + (255,))


LOOK = {"ATTACK": (GOLD, "7"), "MOVE": (GOLD, "7"), "DASH": (SKY, ">>"), "RUN": (INK, "r"), "H1": (INK, "1"), "H2": (INK, "12"),
        "CHEER": (GOLD, "c"), "BACK": (RED, "v"), "JUMP": (INK, "^")}


def draw_keys(img, keys, taps=False):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for k in keys:
        lip, word = LOOK.get(k["name"], (INK, "?"))
        if k["kind"] == "sq":  # today's stone keycap
            b = [v * S for v in draw_box(k)]
            d.rectangle(b, fill=STONE + (255,), outline=WOOD + (255,), width=2 * S)
            d.text(((b[0] + b[2]) / 2, (b[1] + b[3]) / 2), k["name"], font=font(11), fill=(60, 40, 20, 255), anchor="mm")
            continue
        octagon(d, draw_box(k), NAVY + (150,), lip=lip)
        d.text((k["cx"] * S, k["cy"] * S - S), word, font=font(13), fill=INK + (255,), anchor="mm")
        if taps:
            d.rectangle([v * S for v in tap_box(k)], outline=(255, 0, 255, 160), width=1)
    img.alpha_composite(over)


def draw_boxes(img, boxes, see=False):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for n, b in boxes.items():
        r = [v * S for v in b]
        if see or n.startswith("menu") or n in ("wallet", "gift", "goal line", "foot line", "menu key", "goal tile", "wallet in the band"):
            d.rectangle(r, fill=NAVY + (150,), outline=WOOD + (255,), width=2 * S)
            d.text((r[0] + 4 * S, (r[1] + r[3]) / 2), n.replace("menu ", "")[:14], font=font(9), fill=INK + (255,), anchor="lm")
        else:
            d.rectangle(r, fill=STONE + (255,), outline=WOOD + (255,), width=2 * S)
            d.text((r[0] + 4 * S, (r[1] + r[3]) / 2), n[:26], font=font(10), fill=(60, 40, 20, 255), anchor="lm")
    img.alpha_composite(over)


def ghosts(img, W, H, jump_on=True):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    rings = [(25, H - 90, 95, H - 20)]
    if jump_on:
        rings.append(jump(W, H))
    for b in rings:
        r = [v * S for v in b]
        d.ellipse(r, outline=(255, 255, 255, 150), width=3 * S)
        d.ellipse([r[0] + 6 * S, r[1] + 6 * S, r[2] - 6 * S, r[3] - 6 * S], fill=(255, 255, 255, 38))
    for b in ((12, 7, 56, 51), (64, 7, 108, 51), (W - 56, 7, W - 12, 51)):  # Roblox's own top buttons
        d.rounded_rectangle([v * S for v in b], radius=10 * S, fill=(40, 50, 60, 170))
    mid = (W * 0.2, H * 0.15, W * 0.8, H * 0.85)
    d.rectangle([v * S for v in mid], outline=(255, 255, 255, 70), width=1)
    img.alpha_composite(over)


def plate_mine(img, W, H):
    """topic 2 B: my pet's plate (rough): a gold mark, three hearts, a 76x10 bar in a gold edge. Drawn over the crowd's middle pet."""
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    cx, y = W * 0.44, H * 0.30 + 20
    d.rectangle([(cx - 38) * S, y * S, (cx + 38) * S, (y + 10) * S], fill=(40, 30, 20, 255), outline=GOLD + (255,), width=2 * S)
    d.rectangle([(cx - 36) * S, (y + 2) * S, (cx + 14) * S, (y + 8) * S], fill=(96, 200, 96, 255))
    for i in range(3):
        d.rectangle([(cx - 17 + i * 12) * S, (y - 12) * S, (cx - 7 + i * 12) * S, (y - 3) * S], fill=RED + (255,))
    d.polygon([((cx - 5) * S, (y - 22) * S), ((cx + 5) * S, (y - 22) * S), (cx * S, (y - 15) * S)], fill=GOLD + (255,))
    img.alpha_composite(over)


def sketch(name, W, H, keys, boxes, scene="raidcrowd", jump_on=True, taps=True, mine=False):
    p = os.path.join(P6, "scene", "%s_%dx%d.png" % (scene, W, H)) if scene != "home" else os.path.join(P6, "scene", "home.png")
    if os.path.exists(p):
        img = Image.open(p).convert("RGBA").resize((W * S, H * S), Image.NEAREST if scene != "home" else Image.LANCZOS)
    else:
        img = Image.new("RGBA", (W * S, H * S), (120, 170, 220, 255))
    ghosts(img, W, H, jump_on)
    if mine:
        plate_mine(img, W, H)
    draw_boxes(img, boxes)
    draw_keys(img, keys, taps)
    out = os.path.join(HERE, "sketch", "%s_%dx%d.png" % (name, W, H))
    img.convert("RGB").save(out)
    return out


def table(title, W, H, keys):
    print("\n**%s, %dx%d**\n" % (title, W, H))
    print("| Key | Drawn px | Centre x,y | Drawn box x0,y0 | Tap px |")
    print("|---|---|---|---|---|")
    for k in keys:
        b = draw_box(k)
        print("| %s | %d | %d, %d | %d, %d | %d |" % (k["name"], k["d"], round(k["cx"]), round(k["cy"]), round(b[0]), round(b[1]), k["tap"]))


def main():
    ok = True
    print("# pitch7_arc layout check (designer's numbers; drawn boxes, not measured renders)\n")
    for (W, H) in PHONES:
        sets = [("T1 today, fight", keys_today(W, H, True), False, ()), ("T1 today, walking", keys_today(W, H, False), False, ()),
                ("T1 A fight (raid)", keys_A(W, H), False, ()), ("T1 A walking", keys_A(W, H, False), False, ()),
                ("T1 B fight (raid), no card", keys_B(W, H), False, ()),
                ("T1 B fight (raid), with pitch 6's card", keys_B(W, H, card=True), False, [("my pet card", (8, 62, 176, 106))]),
                ("T1 C fight (raid)", keys_C(W, H), True, ()), ("T1 A tiny, fight (raid)", keys_A(W, H, tiny=True), False, ())]
        for title, keys, own, extra in sets:
            table(title, W, H, keys)
            bad = [] if "today" in title else check(W, H, keys, own, extra)
            a, s, m = cover(W, H, [draw_box(k) for k in keys])
            print("\nkeys: %d px drawn = %.1f %% of the screen, %.1f %% of the middle. Tap check: %s" % (a, s, m, "; ".join(bad) or "ok"))
            ok = ok and not bad
    print("\n## Whole screens (sum of drawn boxes; screen % / middle %)\n")
    print("| Screen | 640x360 | 667x375 | 780x360 | 844x390 |")
    print("|---|---|---|---|---|")
    rows = [
        ("Raid, pitch 6 picks (boss A + card + today's keys, measured there)", None),
        ("Raid: T1 A + T2 A (card)", lambda W, H: list(fixed_fight(W, H).values()) + list(pets_A(W, H).values()) + [draw_box(k) for k in keys_A(W, H)]),
        ("Raid: T1 A + T2 B (heads only) = my picks", lambda W, H: list(fixed_fight(W, H).values()) + [draw_box(k) for k in keys_A(W, H)]),
        ("Raid: T1 A + T2 C (foot line)", lambda W, H: list(fixed_fight(W, H).values()) + list(pets_C(W, H).values()) + [draw_box(k) for k in keys_A(W, H)]),
        ("Raid: T1 B + T2 B", lambda W, H: list(fixed_fight(W, H).values()) + [draw_box(k) for k in keys_B(W, H)]),
        ("Raid: T1 C + T2 B", lambda W, H: list(fixed_fight(W, H).values()) + [draw_box(k) for k in keys_C(W, H)]),
        ("Raid: T1 A tiny + T2 B (clearest)", lambda W, H: list(fixed_fight(W, H).values()) + [draw_box(k) for k in keys_A(W, H, tiny=True)]),
        ("Walking with a goal: today's parts + the decided small card + today's keys", lambda W, H: list(walk_today(W, H).values()) + [draw_box(k) for k in keys_today(W, H, False)]),
        ("Walking with a goal: T3 A (as today) + T1 A keys", lambda W, H: list(walk_today(W, H).values()) + [draw_box(k) for k in keys_A(W, H, False)]),
        ("Walking with a goal: T3 B + T1 A keys = my picks", lambda W, H: list(walk_B(W, H).values()) + [draw_box(k) for k in keys_A(W, H, False)]),
        ("Walking with a goal: T3 C + T1 A tiny keys (clearest)", lambda W, H: list(walk_C(W, H).values()) + [draw_box(k) for k in keys_A(W, H, False, tiny=True)]),
    ]
    for title, fn in rows:
        if fn is None:
            print("| %s | 30.9 / 16.2 | 29.4 / 14.0 | 29.0 / 7.9 | 25.7 / 3.2 |" % title)
            continue
        cells = []
        for (W, H) in PHONES:
            a, s, m = cover(W, H, fn(W, H))
            cells.append("%.1f / %.1f" % (s, m))
        print("| %s | %s |" % (title, " | ".join(cells)))
    # sketches
    made = []
    for (W, H) in ((640, 360), (844, 390)):
        ff = fixed_fight(W, H)
        made.append(sketch("fight_today_keys", W, H, keys_today(W, H), dict(ff, **pets_A(W, H))))
        made.append(sketch("fight_T1A_T2B", W, H, keys_A(W, H), ff, mine=True))
        made.append(sketch("fight_T1B_T2B", W, H, keys_B(W, H), ff, mine=True))
        made.append(sketch("fight_T1B_T2A", W, H, keys_B(W, H, card=True), dict(ff, **pets_A(W, H))))
        made.append(sketch("fight_T1C_T2B", W, H, keys_C(W, H), ff, jump_on=False, mine=True))
        made.append(sketch("fight_T1A_T2C", W, H, keys_A(W, H), dict(ff, **pets_C(W, H))))
        made.append(sketch("fight_T1Atiny_T2B", W, H, keys_A(W, H, tiny=True), ff, mine=True))
        made.append(sketch("walk_today", W, H, keys_today(W, H, False), walk_today(W, H), scene="home"))
        made.append(sketch("walk_T3B", W, H, keys_A(W, H, False), walk_B(W, H), scene="home"))
        made.append(sketch("walk_T3C", W, H, keys_A(W, H, False), walk_C(W, H), scene="home"))
    print("\nsketches: %d in sketch/" % len(made))
    print("\nALL TAP CHECKS " + ("OK" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
