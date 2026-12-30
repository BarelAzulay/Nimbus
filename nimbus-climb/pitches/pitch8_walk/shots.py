#!/usr/bin/env python3
"""evidence/hud3: many tools/render_gui.py pictures in one slot, over a picture of the real map where asked.
   py -3.12 shots.py <list.txt> <outdir>     (cwd = the worktree's nimbus-climb)
List line: <name> <scenario> <WxH> <t|m> <bg: home|sky|lobby|dark|grey|scene name> [lua run after the scenario, _ for space]"""
import gc, json, os, subprocess, sys, time
if os.environ.get("SHOT_ROOT"):
    os.chdir(os.environ["SHOT_ROOT"])
sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import render_gui as rg  # noqa: E402
from PIL import Image  # noqa: E402
SCENE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "scene")
old = rg.GuiRenderer.backdrop


def backdrop(self):
    if self.bg == "white":
        return Image.new("RGBA", (self.W, self.H), (246, 249, 253, 255))
    if self.bg == "night":
        return Image.new("RGBA", (self.W, self.H), (22, 20, 44, 255))
    p = os.path.join(SCENE, self.bg + ".png" if self.bg in ("home", "obby") else "%s_%dx%d.png" % (self.bg, self.W, self.H))
    if self.bg in ("lobby", "grey", "sky", "dark") or not os.path.exists(p):
        if self.bg not in ("lobby", "grey", "sky", "dark"):
            self.bg = "dark"
        return old(self)
    im = Image.open(p).convert("RGBA")
    k = max(self.W / im.width, self.H / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - self.W) // 2, (im.height - self.H) // 2
    return im.crop((x, y, x + self.W, y + self.H))


rg.GuiRenderer.backdrop = backdrop
SRC = open(os.path.join("tools", "dump_gui.lua"), encoding="utf-8").read()
CUT = "\t\tfn(fields[2], fields[3], fields[4], fields[5])\n\t\tdata = walk()"
SRC = SRC.replace("\r\n", "\n")
assert SRC.count(CUT) == 1


def main():
    rows = [l.split() for l in open(sys.argv[1], encoding="utf-8") if l.strip() and not l.startswith("#")]
    out = sys.argv[2]
    os.makedirs(os.path.join(out, "dump"), exist_ok=True)
    fonts, bad = rg.FontBook(), 0
    ropen = open
    for r in rows:
        name, scen, size, inp, bg = r[:5]
        lua = " ".join(r[5:])
        w, h = map(int, size.split("x"))
        t0 = time.time()
        world = rg.LuaWorld(inp == "t", None, False, fonts.measure_em)
        src = SRC.replace(CUT, "\t\tfn(fields[2], fields[3], fields[4], fields[5])\n\t\t" + lua + "\n\t\tdata = walk()")
        import builtins

        def fake(path, *a, **k):
            if str(path).endswith("dump_gui.lua"):
                import io
                return io.StringIO(src)
            return ropen(path, *a, **k)
        builtins.open = fake
        try:
            data = world.dump(scen, w, h, inp == "t")
        except Exception as e:
            print("FAILED %s %s: %s" % (name, size, str(e)[:900]), flush=True)
            bad += 1
            continue
        finally:
            builtins.open = ropen
        errs = world.script_errors()
        k = 1
        rr = rg.GuiRenderer(data, fonts, ss=2 * k if k == 2 else 2, bg=bg, chrome=True, labels=True, boxes=False, mark_small=None)
        img = rr.render(k, None)
        img.save(os.path.join(out, "%s_%s.png" % (name, size)))
        json.dump(data, open(os.path.join(out, "dump", "%s_%s.json" % (name, size)), "w", encoding="utf-8"))
        small = [t for t in rr.texts if t["on_screen"] and t["size"] < 14.35]
        print("ok %s %s %.0fs errors=%d small=%s" % (name, size, time.time() - t0, len(errs), sorted({"%s %.1f" % (t.get("text", "?")[:20], t["size"]) for t in small})[:6]), flush=True)
        for e in errs[:3]:
            print("   SCRIPT ERROR " + e.splitlines()[0], flush=True)
        world = None
        gc.collect()
    print("pictures %d failed %d" % (len(rows) - bad, bad))
    return bad and 1 or 0


def close():
    """the buttons of every option at twice the screen's pixels, drawn again from the 1920x1080 dumps -> walk_part_*.png"""
    out, fonts = sys.argv[2], rg.FontBook()
    for name, src, crop in (("A_menu", "A_goal", (0, 430, 200, 290)), ("A_wallet", "A_home", (1700, 60, 220, 220)), ("A_goal", "A_goal", (0, 60, 480, 110)),
                            ("B_menu", "B_goal", (0, 445, 200, 335)), ("B_wallet", "B_home", (1700, 60, 220, 220)), ("B_goal", "B_goal", (790, 54, 340, 60)), ("B_card", "Bcard_goal", (0, 54, 470, 335)),
                        ("T_menu", "Btestsharp_goal", (0, 445, 200, 335)), ("T_wallet", "Btestsharp_goal", (1700, 60, 220, 120)), ("T_goal", "Btestsharp_goal", (790, 54, 340, 60)),
                        ("W_menu", "Btestwhite_goal", (0, 445, 200, 335)), ("W_wallet", "Btestwhite_goal", (1700, 60, 220, 120)), ("W_goal", "Btestwhite_goal", (790, 54, 340, 60)),
                            ("B_states", "Bstates_home", (500, 510, 920, 145)), ("BL_menu", "Bletters_goal", (0, 445, 200, 335)), ("BL_wallet", "Bletters_goal", (1700, 60, 220, 120)),
                            ("C_bar", "C_goal", (420, 930, 800, 150)), ("C_wallet", "C_home", (1700, 60, 220, 220)), ("C_goal", "C_goal", (790, 54, 340, 60)),
                            ("C_states", "Cstates_home", (500, 510, 920, 145))):
        d = json.load(open(os.path.join(out, "dump", "walk_%s_1920x1080.json" % src), encoding="utf-8"))
        r = rg.GuiRenderer(d, fonts, ss=4, bg="sharp" if name[0] == "T" else "white" if name[0] == "W" else "home", chrome=True, labels=True, boxes=False, mark_small=None)
        r.render(2, crop).save(os.path.join(out, "part_%s.png" % name))
    print("close-ups done", flush=True)


bad = main()
if len(sys.argv) > 3:
    close()
sys.exit(bad)
