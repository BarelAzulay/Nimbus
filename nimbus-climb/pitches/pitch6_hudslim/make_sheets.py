# pitch6_hudslim: one picture per topic, today beside each option (640x360 phone; picks also at 844x390 and 1920x1080).
# Usage: py -3.12 make_sheets.py <fonts dir>
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = ImageFont.truetype(os.path.join(sys.argv[1], "FredokaOne-Regular.ttf"), 20)
def sheet(name, cells, cols, scale=1.0):
    ims = []
    for label, path in cells:
        im = Image.open(os.path.join(HERE, path)).convert("RGB")
        if scale != 1.0:
            im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
        ims.append((label, im))
    w, h = ims[0][1].size
    rows = (len(ims) + cols - 1) // cols
    pad, cap = 12, 34
    out = Image.new("RGB", (cols * (w + pad) + pad, rows * (h + cap + pad) + pad), (35, 42, 110))
    dr = ImageDraw.Draw(out)
    for i, (label, im) in enumerate(ims):
        x = pad + (i % cols) * (w + pad); y = pad + (i // cols) * (h + cap + pad)
        dr.text((x + 2, y + 4), label, font=FONT, fill=(255, 210, 74))
        out.paste(im, (x, y + cap))
    os.makedirs(os.path.join(HERE, "sheets"), exist_ok=True)
    out.save(os.path.join(HERE, "sheets", name + ".png"))
    print("sheet", name, out.size)
R = "battle-raid-full"
sheet("T1_boss_bar_640x360", [("TODAY", "now/%s_640x360.png" % R), ("A  Top line (pick)", "mock/T1A_%s_640x360.png" % R),
      ("B  Corner plate", "mock/T1B_%s_640x360.png" % R), ("C  Slim bar", "mock/T1C_%s_640x360.png" % R)], 2)
sheet("T2_my_pets_640x360", [("TODAY", "now/%s_640x360.png" % R), ("A  Slim card + keys (pick)", "mock/T2A_%s_640x360.png" % R),
      ("B  Tiles", "mock/T2B_%s_640x360.png" % R), ("C  Foot bar", "mock/T2C_%s_640x360.png" % R)], 2)
sheet("T3_walking_640x360", [("TODAY", "now_extra/tutorial_640x360.png"), ("A  Hide when full (pick)", "mock/T3A_tutorial_640x360.png"),
      ("B  Slim always", "mock/T3B_tutorial_640x360.png"), ("C  Clear walk", "mock/T3C_tutorial_640x360.png")], 2)
sheet("T4_obby_card_640x360", [("TODAY", "now/match_640x360.png"), ("A  Top line (pick)", "mock/T4A_match_640x360.png"),
      ("B  Left rail", "mock/T4B_match_640x360.png"), ("C  Fold chip", "mock/T4C_match_640x360.png")], 2)
sheet("RAID_today_vs_picks_640x360", [("TODAY  46 % of the screen", "now/%s_640x360.png" % R), ("MY PICKS  31 %", "mock/PICK_%s_640x360.png" % R),
      ("BOLDER  28 %", "mock/BOLD_%s_640x360.png" % R)], 3)
sheet("RAID_today_vs_picks_844x390", [("TODAY", "now/%s_844x390.png" % R), ("MY PICKS", "mock/PICK_%s_844x390.png" % R)], 2)
sheet("RAID_today_vs_picks_1920x1080", [("TODAY", "now/%s_1920x1080.png" % R), ("MY PICKS", "mock/PICK_%s_1920x1080.png" % R)], 2, 0.5)
sheet("T1_boss_bar_1920x1080", [("TODAY", "now/%s_1920x1080.png" % R), ("A  Top line (pick)", "mock/T1A_%s_1920x1080.png" % R),
      ("B  Corner plate", "mock/T1B_%s_1920x1080.png" % R), ("C  Slim bar", "mock/T1C_%s_1920x1080.png" % R)], 2, 0.5)
