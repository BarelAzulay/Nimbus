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
# each option: id, name, one line, what is good, what you lose, the risk
TOPICS = [
 dict(id="bossbar", title="The boss bar in a raid", ask="Where should the boss's health go?", states=["danger", "raidfull", "raid", "out"], pick="A", review="A", note="This choice gives the big win. The other raid choice (my pets) saves less.", opts=[
  ("today", "Today", "A big card in the middle, over the boss.",
   "Everything is written on it.", "You do not see the boss's body, your pets or your own player on a phone.", "None. It stays as it is."),
  ("A", "Top line", "One thin line at the very top, beside the Shop button. The middle is free.",
   "You see your pets, your player, the boss's body and the red circle. When the deadly attack comes, the line says DASH!",
   "On every phone size the line hides the boss's head and crown. On the two small phones (640 and 667) the wave, the number of players and 'Gold at 25%' are gone, 'Enraged' is only a skull, and your share steps away while DASH! shows. At 780 the number of players and 'Gold at 25%' are gone. At 844 only 'Gold at 25%' is gone. A dungeon on the smallest phone shows 'Wave 1/3' without the room. On a small PC screen (1280) the wave, the players and 'Gold at 25%' are gone too, 'Enraged' is only a skull, and the line touches the crown. On a big PC the number of players steps away while DASH! shows. On every size the 'RAID' and 'Starter' tags are gone, and your share is only a number, without its own bar.",
   "Wave, players and 'Enraged' should come as a short news line for 3 seconds. The picture shows it, but the game does not send it yet. 'Back to the fight!' becomes a small red sign under the line (see the picture); while it counts to 3 it lies on the boss's body (on a PC on its head). Leave is 18 px from Roblox's '...' button (two taps protect it). If Roblox puts more buttons there, the line must drop under them; that is not built yet. On the smallest phone the red sign and the news line stand only 2 to 5 px from the cards beside them; longer words were not tried. Not checked on a real phone with a notch."),
  ("B", "Corner card", "A small card in the top right corner. Leave is a button of its own at the top. On a phone the enemy list shows one enemy and '+3 more'.",
   "The only one that shows the whole boss on a phone, head too. The wave stays. DASH! shows on the card.",
   "On a phone: the number of players, 'Gold at 25%' and the second enemy row. There is room for the wave or the boss's element, not both, and the wave steps away while DASH! shows. On a big PC the players, 'Gold at 25%' and, while the boss is angry, the wave. The 'RAID' and 'Starter' tags are gone on every size.",
   "Leave stands alone, 12 px from Roblox's '...' button: easy to hit by mistake (two taps protect it). The health bar is short. The right side is full: card, enemy, DASH."),
  ("C", "Slim bar", "The same place as today, but only two thin rows.",
   "The boss's head is free on a phone. Nothing moves, so nothing to learn.",
   "It still covers the boss's body, and on a PC the boss's face. On the two small phones the element, your share, the wave, the players and the skull are gone, and DASH! takes the place of the boss's name for those 3 seconds. At 844 the wave and the players are gone. On a big PC the players and 'Gold at 25%' are gone. The 'RAID' and 'Starter' tags are gone on every size.",
   "It is still a bar in the middle. That is what you did not like. It is the weakest of the three.")]),
 dict(id="mypets", title="My pet and my two helpers in a fight", ask="How small should my own pets' part be?", states=["danger", "raidfull", "raid"], pick="A", review="A", note="This choice alone changes little: on the smallest phone it frees about 5 of 46 points of the screen, on a PC about 1. The big win comes from the boss bar.", opts=[
  ("today", "Today", "A big card with two bars, and wide helper rows.",
   "Everything is written on it.", "Room: about 15 % of a small phone's screen.", "None. It stays as it is."),
  ("A", "Small card + keys", "Name, hearts and health only. Helpers, Swap, Cheer and Back are square buttons.",
   "You still read your pet's name, hearts and health. Every button is big enough for a thumb (44 px) and far from the stick.",
   "On a phone: the levels, the element, the energy bar (your skill button fills with gold instead) and the names of the helpers' buffs, like STONE SKIN. On a PC: only the energy bar and the helpers' levels.",
   "A new player cannot read what a helper does before the tap. Two Swap buttons take room for something you do rarely. On the smallest phone the Cheer button still touches the pets on the far left a little."),
  ("B", "Tiles", "No card: one small tile for my pet, two tiles for the helpers. Hold a helper to swap.",
   "The smallest. The left side is almost free.",
   "All that A loses, and also your pet's name and the Swap buttons. Your pet's health is a thin bar.",
   "Many players will not find 'hold to swap'. The bar is hard to read in a fight. With boss bar C or today's boss card, the second helper is only 5 px from that card."),
  ("C", "Bar at the foot", "My pet's health is a thin bar at the bottom. The helpers are two tiles at the top left.",
   "Your pet's health is near your player.",
   "All that A loses, and also your pet's name, its face and the Swap buttons.",
   "The bar is under your player's feet, close to the skill button (9 px on the smallest phone). A thumb can hide it.")]),
 dict(id="walking", title="The screen when you walk around", ask="What should stay when nothing happens?", states=["goal", "lobby", "money"], pick="A", review="A", note="This is for phones. On a PC the goal strip stays as today in A, B and C, so the PC pictures look almost the same.", opts=[
  ("today", "Today", "The health card is always there, and the goal is a wide strip.",
   "Everything is always there.", "A third of the middle on a small phone, when nothing happens.", "None. It stays as it is."),
  ("A", "Hide when full", "The health card shows only when you are hurt or tired. The goal folds to a small Nimbus tile; tap it to read.",
   "The biggest calm for the smallest change. The menu stays where you put it. Dash dots move onto the DASH button.",
   "Your health and your name are not on the screen while you are full. The goal's words are hidden until you tap.",
   "A player may look for the health bar and not see it. It comes back at once when it matters. A new player may not tap the tile, so a new goal opens by itself for 5 seconds first (not in the picture)."),
  ("B", "Always thin", "One thin health line stays at the foot. The goal is one thin line.",
   "Health and goal words are always there.",
   "The goal's step bar and Nimbus' picture. Your name.",
   "It is a half step: still two bars that say nothing most of the time. The goal line grows with long goals (208 px wide here)."),
  ("C", "Clear walk", "As A, and the menu folds to a small tab and the money goes to the top.",
   "The emptiest screen of all.",
   "All that A loses, and the four menu buttons: now two taps to open one.",
   "New players may not find the menu. All three moneys fit at the top (see the picture), but very long numbers were not tried. The Gift then stands alone in the air.")]),
 dict(id="obby", title="The card in an obby match", ask="Where should the obby card go?", states=["match", "matchfull"], pick="A", review="A", note="Under 667 wide the reviewer was not happy with one-letter names. Now they are three letters (two with 4 players).", opts=[
  ("today", "Today", "A big card in the middle. It is the biggest blocker in the game on a small phone.",
   "Names, stars and all bars are there.", "Two thirds of the middle on a small phone: you do not see the next jump.", "None. It stays as it is."),
  ("A", "Top line", "One thin line at the very top: level, time, coins, checkpoints and the other racers' health.",
   "The way in front of you is free. The same place as the raid line.",
   "On a phone: the level's stars and your own row (your health is at the foot). On the smallest phone a racer is three letters ('Bud'), and two letters with 4 players. From 667 wide the short names are back.",
   "On the smallest phone two racers whose names start the same look the same. Leave is 18 px from Roblox's '...' button."),
  ("B", "Left side", "A narrow card at the left, in the menu's place. No menu in a match on a phone.",
   "Names stay, also your own.",
   "On a phone the menu buttons are gone in a match. The level's stars.",
   "The left side is near the stick. Leave stands alone beside Roblox's '...' button."),
  ("C", "Small chip", "A small chip with the time, checkpoints and coins. The other racers show after a tap.",
   "Small, and the menu stays.",
   "The other racers, until you tap. The level's stars.",
   "It still sits in the upper middle. The tap that opens it is not built in this picture.")]),
 dict(id="raidall", title="The raid with both picks together", ask=None, states=["danger", "raidfull", "raid", "out"], pick="picks", review="picks", note="In the busiest raid on a 640 phone the middle goes from two thirds covered to about a sixth. The whole screen goes to two thirds of today, not to half: the half we aimed for is not reached.", opts=[
  ("today", "Today", "How it is now.", "Everything is written.", "You barely see the fight.", "None."),
  ("picks", "The designer's picks", "Boss bar A (top line) and pets A (small card + keys).",
   "You see the fight, the red circle and DASH!, and you still read your pet's name and health.",
   "What boss bar A and my pets A lose, see there. The big one: the boss's head on a phone.",
   "What boss bar A and my pets A risk, see there."),
  ("bolder", "The bolder set", "Boss bar A (top line) and pets B (tiles).",
   "About 3 more points of the screen are free.",
   "Also your pet's name and the Swap buttons.",
   "'Hold to swap' is hidden and the bar is thin.")]),
]
WORD = {"danger": "Raid, the deadly attack is coming (red circle)", "raidfull": "Raid, the busiest moment (the boss is angry, more enemies)", "raid": "Raid, at the start",
        "out": "Raid, you walked out of the fight area (3 seconds)", "note": "Raid, a news line shows for 3 seconds",
        "goal": "Walking with a goal", "lobby": "Walking", "money": "Walking, a player with a home (three moneys)", "match": "Obby, 3 players", "matchfull": "Obby, 4 players", "dungeon": "Dungeon", "duel": "Duel"}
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
    for i, (o, name) in enumerate((q[0], q[1]) for q in ops):
        x, y = pad + i % cols * (w + pad), pad + 44 + i // cols * (h + top + bot + pad)
        c = C[(nm(t["id"], o, st), s)]
        d.text((x, y + 5), (name.upper() if o == "today" else ("%s  %s" % (o, name) if len(o) == 1 else name)) + ("   (designer's pick)" if o == t["pick"] and len(o) == 1 else ""), font=f1, fill=(255, 210, 74))
        out.paste(Image.open(os.path.join(I, "%s_%s.png" % (nm(t["id"], o, st), s))).convert("RGB").resize((w, h), Image.LANCZOS), (x, y + top))
        d.text((x, y + top + h + 7), "covers %.1f %% of the screen,  %.1f %% of the middle" % (c["screen"], c["middle"]), font=f2, fill=(255, 247, 230))
    f = "sheet_%s_%s_%s.png" % (t["id"], st, s); out.save(os.path.join(I, f)); return "img/" + f
cards = []
for t in TOPICS:
    e = {"id": t["id"], "title": t["title"], "question": t["ask"], "note": t["note"], "designer_pick": t["pick"], "reviewer_pick": t["review"], "gemini_pick": None, "sheets": [], "options": []}
    for st in t["states"]:
        for s in SIZES:
            f = sheet(t, st, s)
            if f: e["sheets"].append({"file": f, "state": st, "state_words": WORD[st], "size": s})
    for o, name, desc, good, lose, risk in t["opts"]:
        op = {"id": o, "name": name, "line": desc, "good": good, "you_lose": lose, "risk": risk, "pictures": []}
        for st in t["states"] + ["note"] + (["dungeon", "duel"] if t["id"] == "bossbar" and o in ("today", "A") else []):
            for s in SIZES:
                k = (nm(t["id"], o, st), s)
                if k in C: op["pictures"].append({"file": "img/%s_%s.png" % k, "state": st, "state_words": WORD[st], "size": s, "screen_percent": C[k]["screen"], "middle_percent": C[k]["middle"], "elements_px_screen_middle": C[k]["elements"]})
        e["options"].append(op)
    cards.append(e)
old = {}
try: old = json.load(open(os.path.join(H, "cards.json"), encoding="utf-8"))
except Exception: pass
json.dump({"about": "Pitch 6, HUD slim (owner words 84). Drawn from the real client code with one switch on (branch hc-hudslim, client/Controllers/HudSlimMock.lua). A mock-up, not the final build.",
 "numbers": "screen_percent = how much of the whole screen our HUD covers. middle_percent = how much of the middle (the centre 60 % by 70 %). Same way of measuring as DESIGN.md (measure_cover.py). Roblox's own buttons and the red glow are not counted.",
 "picture_notes": ["Phone pictures are drawn at twice the screen's pixels.", "The raid pictures stand on the game's own boss, pets and camera, drawn offline on a plain sand floor; not a Roblox recording.",
  "The red circle and the word DASH! over the pet are drawn from the game's own numbers (size, colours, place). Its deadly attack is 3.2 seconds long; this is about the middle of it.",
  "What the boss bar hides depends on the camera. A player can turn it. These pictures use the camera of the fight films, straight at the boss.",
  "The home behind the walking pictures is a real Roblox shot from before the buy plates were taken away: the small 'Prestige to open' signs in it are gone in the game now.", "Obby, dungeon and duel pictures have a drawn backdrop.", "A pet's face in a small tile is a blur here; in the game it is the pet."],
 "page_notes": ["Use only pictures from img/ on the page. The pictures in now/ have an older plain backdrop; they are the measuring record.", "Say plainly on the page: Gemini was not asked in this stage, so there is no Gemini pick yet. The picks shown are the designer's and the reviewer's."],
 "gemini_note": "Gemini was not asked in this stage (not allowed here). There is no Gemini pick.",
 "gemini_pick": None, "topics": cards}, open(os.path.join(H, "cards.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
rows = ["| picture | " + " | ".join(SIZES) + " |", "|---|" + "---|" * len(SIZES)]
for n in dict.fromkeys(k[0] for k in C):
    rows.append("| %s | " % n + " | ".join(("%.1f / %.1f" % (C[(n, s)]["screen"], C[(n, s)]["middle"])) if (n, s) in C else "" for s in SIZES) + " |")
open(os.path.join(H, "logs", "cover_img.md"), "w").write("screen % / middle %\n\n" + "\n".join(rows) + "\n"); print("\n".join(rows))
