#!/usr/bin/env python3
"""sheets (today + the options side by side, the covered share under each) and cards.json, from img/ and the measures."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
import measure_cover as mc
H = os.path.dirname(os.path.abspath(__file__)); I = os.path.join(H, "img")
F = os.path.join(sys.argv[1], "FredokaOne-Regular.ttf")
SIZES = ["640x360", "667x375", "780x360", "844x390", "1280x720", "1920x1080"]
C = {}
for line in open(os.path.join(H, "img_list.txt")):
    n, _, _, s, _ = line.split(); m = mc.measure(os.path.join(I, "dump", "%s_%s.json" % (n, s)))
    below = None
    C[(n, s)] = {"screen": round(m["total"]["screen"], 1), "middle": round(m["total"]["centre"], 1), "elements": {r["element"]: [r["px"], round(r["screen"], 1), round(r["centre"], 1)] for r in m["rows"]}}
TOPICS = [
 dict(id="bossbar", title="The boss bar in a raid", ask="Where should the boss's health go?", states=["raidfull", "raid"], pick="A", opts=[
  ("today", "Today", "A big card in the middle, over the boss."),
  ("A", "Top line", "One thin line at the very top, beside the Shop button. The middle is free."),
  ("B", "Corner card", "A small card in the top right corner. Leave is a button of its own at the top. On a phone the enemy list shows one enemy and '+3 more'."),
  ("C", "Slim bar", "The same place as today, but only two thin rows.")]),
 dict(id="mypets", title="My pet and my two helpers in a fight", ask="How small should my own pets' part be?", states=["raidfull", "raid"], pick="A", opts=[
  ("today", "Today", "A big card with two bars, and wide helper rows."),
  ("A", "Small card + keys", "Name, hearts and health only. Helpers, Swap, Cheer and Back are square buttons."),
  ("B", "Tiles", "No card: one small tile for my pet, two tiles for the helpers. Hold a helper to swap."),
  ("C", "Bar at the foot", "My pet's health is a thin bar at the bottom. The helpers are two tiles at the top left.")]),
 dict(id="walking", title="The screen when you walk around", ask="What should stay when nothing happens?", states=["goal", "lobby"], pick="A", opts=[
  ("today", "Today", "The health card is always there, and the goal is a wide strip."),
  ("A", "Hide when full", "The health card shows only when you are hurt or tired. The goal folds to a small Nimbus tile; tap it to read."),
  ("B", "Always thin", "One thin health line stays at the foot. The goal is one thin line."),
  ("C", "Clear walk", "As A, and the menu folds to a small tab and the money goes to the top.")]),
 dict(id="obby", title="The card in an obby match", ask="Where should the obby card go?", states=["match", "matchfull"], pick="A", opts=[
  ("today", "Today", "A big card in the middle. It is the biggest blocker in the game on a small phone."),
  ("A", "Top line", "One thin line at the very top: level, time, coins, checkpoints and the other racers' health. On a small phone a racer is a letter, not a name."),
  ("B", "Left side", "A narrow card at the left, in the menu's place. No menu in a match on a phone."),
  ("C", "Small chip", "A small chip with the time, checkpoints and coins. The other racers show after a tap.")]),
 dict(id="raidall", title="The raid with both picks together", ask=None, states=["raidfull", "raid"], pick="picks", opts=[
  ("today", "Today", "How it is now."),
  ("picks", "The designer's picks", "Boss bar A (top line) and pets A (small card + keys)."),
  ("bolder", "The bolder set", "Boss bar A (top line) and pets B (tiles).")]),
]
WORD = {"raidfull": "Raid, the busiest moment (the boss is angry, more enemies)", "raid": "Raid, at the start", "goal": "Walking with a goal", "lobby": "Walking", "match": "Obby, 3 players", "matchfull": "Obby, 4 players"}
def nm(t, o, st):
    if o == "today" and t in ("mypets", "raidall"): t = "bossbar"
    return "%s_%s_%s" % (t, o, st)
def sheet(t, st, s):
    ops = [o for o in t["opts"] if (nm(t["id"], o[0], st), s) in C]
    if len(ops) < 2: return None
    W, Hh = map(int, s.split("x")); w = 940 if W < 1000 else 960; h = round(w * Hh / W)
    cols = 2 if len(ops) != 3 else 3
    if cols == 3: w = 760; h = round(w * Hh / W)
    pad, top, bot = 16, 44, 40; rows = (len(ops) + cols - 1) // cols
    out = Image.new("RGB", (cols * (w + pad) + pad, rows * (h + top + bot + pad) + pad + 44), (35, 42, 110)); d = ImageDraw.Draw(out)
    f1, f2 = ImageFont.truetype(F, 28), ImageFont.truetype(F, 23)
    d.text((pad, 14), "%s.  %s.  Screen %s" % (t["title"], WORD[st], s.replace("x", " x ")), font=f2, fill=(255, 247, 230))
    for i, (o, name, _) in enumerate(ops):
        x, y = pad + i % cols * (w + pad), pad + 44 + i // cols * (h + top + bot + pad)
        c = C[(nm(t["id"], o, st), s)]
        d.text((x, y + 5), (name.upper() if o == "today" else ("%s  %s" % (o, name) if len(o) == 1 else name)) + ("   (designer's pick)" if o == t["pick"] and len(o) == 1 else ""), font=f1, fill=(255, 210, 74))
        out.paste(Image.open(os.path.join(I, "%s_%s.png" % (nm(t["id"], o, st), s))).convert("RGB").resize((w, h), Image.LANCZOS), (x, y + top))
        d.text((x, y + top + h + 7), "covers %.1f %% of the screen,  %.1f %% of the middle" % (c["screen"], c["middle"]), font=f2, fill=(255, 247, 230))
    f = "sheet_%s_%s_%s.png" % (t["id"], st, s); out.save(os.path.join(I, f)); return "img/" + f
cards = []
for t in TOPICS:
    e = {"id": t["id"], "title": t["title"], "question": t["ask"], "designer_pick": t["pick"], "sheets": [], "options": []}
    for st in t["states"]:
        for s in SIZES:
            f = sheet(t, st, s)
            if f: e["sheets"].append({"file": f, "state": st, "state_words": WORD[st], "size": s})
    for o, name, desc in t["opts"]:
        op = {"id": o, "name": name, "line": desc, "pictures": []}
        for st in t["states"] + (["dungeon", "duel"] if t["id"] == "bossbar" and o in ("today", "A") else []):
            for s in SIZES:
                k = (nm(t["id"], o, st), s)
                if k in C: op["pictures"].append({"file": "img/%s_%s.png" % k, "state": st, "size": s, "screen_percent": C[k]["screen"], "middle_percent": C[k]["middle"], "elements_px_screen_middle": C[k]["elements"]})
        e["options"].append(op)
    cards.append(e)
old = {}
try: old = json.load(open(os.path.join(H, "cards.json"), encoding="utf-8"))
except Exception: pass
json.dump({"about": "Pitch 6, HUD slim (owner words 84). Drawn from the real client code with one switch on (branch hc-hudslim, client/Controllers/HudSlimMock.lua). A mock-up, not the final build.",
 "numbers": "screen_percent = how much of the whole screen our HUD covers. middle_percent = how much of the middle (the centre 60 % by 70 %). Same way of measuring as DESIGN.md (measure_cover.py). Roblox's own buttons and the red glow are not counted.",
 "picture_notes": ["Phone pictures are drawn at twice the screen's pixels.", "The raid pictures stand on the game's own boss, pets and camera, drawn offline on a plain sand floor; not a Roblox recording.", "The home behind the walking pictures is a real Roblox shot from before the buy plates were taken away.", "Obby, dungeon and duel pictures have a drawn backdrop.", "A pet's face in a small tile is a blur here; in the game it is the pet."],
 "gemini_pick": None, "topics": cards}, open(os.path.join(H, "cards.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
rows = ["| picture | " + " | ".join(SIZES) + " |", "|---|" + "---|" * len(SIZES)]
for n in dict.fromkeys(k[0] for k in C):
    rows.append("| %s | " % n + " | ".join(("%.1f / %.1f" % (C[(n, s)]["screen"], C[(n, s)]["middle"])) if (n, s) in C else "" for s in SIZES) + " |")
open(os.path.join(H, "logs", "cover_img.md"), "w").write("screen % / middle %\n\n" + "\n".join(rows) + "\n"); print("\n".join(rows))
