#!/usr/bin/env python3
"""pitch7_arc: the side by side sheets (the covered share under each picture), the three-states close-up and cards.json, from
img/ and the measures.   cd nimbus-climb ; py -3.12 make_cards.py tools/fixtures/fonts"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
import measure_cover as mc
H = os.path.dirname(os.path.abspath(__file__)); I = os.path.join(H, "img")
F = os.path.join(sys.argv[1], "FredokaOne-Regular.ttf")
SIZES = ["640x360", "667x375", "780x360", "844x390", "1280x720", "1920x1080"]
C = {}
for line in open(os.path.join(H, "img_list.txt")):
    n, _, _, _, s, _ = line.split(); m = mc.measure(os.path.join(I, "dump", "%s_%s.json" % (n, s)))
    C[(n, s)] = {"screen": round(m["total"]["screen"], 1), "middle": round(m["total"]["centre"], 1), "elements": {r["element"]: [r["px"], round(r["screen"], 1), round(r["centre"], 1)] for r in m["rows"]}}
JUMP = "Roblox's own jump button may stand up to 20 px more to the right on a real phone. The keys hang on it, so they move with it. A real phone must confirm it."
# option: id, name, one line, good, you lose, risk
TOPICS = [
 dict(id="keys", title="The fight buttons on the phone", ask="How should the small round buttons stand?", states=["raidfull", "danger", "raid", "dungeon", "duel", "walk"], pick="A",
  note="In these pictures only the buttons change. The boss line on top and the small card of your pet are what you picked this morning, so the difference is fair. "
       "Every button is drawn small, but the place you can tap is 44 px or more, and no two touch. A button has no word, only a picture: a tiny word under it, as in your photo, would be too small to read (our smallest text is 14.4 px).", opts=[
  ("today", "Today's big buttons", "Nine square stone buttons with words, on the right and on the left.",
   "You can read what every button does.", "Room: the buttons alone cover about a ninth of a small phone's screen.", "None. It stays as it is."),
  ("A", "Ring round the jump", "One main attack button, DASH and RUN in a curve round Roblox's jump button. Your helpers and CHEER are a short row at the foot. BACK stands alone on the left.",
   "The closest to your photo that is safe to build. One hand does the whole fight. The top left is free. DASH and RUN stand in the same place in a fight and when you walk.",
   "The words on the buttons and the name of the attack. The two Swap buttons: hold a helper's face for half a second instead (the small arrows on it say so).",
   "Six buttons are near one thumb, so a wrong tap can happen; it costs only a wait. BACK is far away, so nobody leaves by mistake. " + JUMP),
  ("B", "Two thumbs", "Right thumb: attack, DASH, RUN. Left side: your two helpers, CHEER and BACK.",
   "Only three buttons near the jump button. The team stays on the left, where it is today.",
   "The words, the attack's name and the Swap buttons, as in A. You stop walking for a moment to use a helper, as today.",
   "A helper that is ready again is far from where you look. " + JUMP),
  ("C", "Attack in the corner", "In a fight the attack button takes the place of Roblox's jump button. A small jump button of our own stands beside it.",
   "The same shape as your photo. The button you use most has the easiest place.",
   "Roblox's own jump button in a fight. The jump moves and gets smaller when a fight starts, and moves back after it. When you walk it is the same as A.",
   "High. The jump button belongs to Roblox. If Roblox changes it, players may not be able to jump in a fight. Our picture tool cannot test this; it needs a real phone. I do not advise it."),
  ("tiny", "A, even smaller", "The same places as A, every button one step smaller (attack 44 px, DASH 36, the rest 28 to 32).",
   "The clearest screen. Every button is clearly smaller than in your photo.",
   "All that A loses.",
   "28 px is under 5 mm on a small phone: hard to see for a young player. The numbers fill the whole button. " + JUMP)]),
 dict(id="pets", title="My pet's health in a fight", ask="Where should your pet's health and hearts be?", states=["raidfull", "danger", "low", "raid", "dungeon", "duel"], pick="B",
  note="Every picture has the buttons of A. The pets in the backdrop already have bars over their heads today, but they all look the same. In a duel or a dungeon the enemies get the same thin bars, in red.", opts=[
  ("today", "Today's card", "The big card with two bars.",
   "Everything is written on it.", "The most room of the four.", "None. It stays as it is."),
  ("A", "Small card", "What you picked this morning: name, hearts, health and the number.",
   "Name and number stay in one steady place.",
   "The level, the element and the energy bar (the attack button fills with gold instead).",
   "It is a card in the corner. Your photo has none. The same health is also over the pet's head."),
  ("B", "Over the head", "No card. Your pet has a bigger bar with a gold edge, three hearts and a gold arrow. All other pets get a thin bar without 'Lv 60'.",
   "The way of your photo. Your eye stays on the fight, and you find your own pet at once, also in a crowd. When your pet is nearly down, a thin red line shows at the foot as well.",
   "In a fight: your pet's name, the exact number, and the level signs over the pets. They come back after the fight.",
   "The hearts are small (9 px). It changes the bars over every pet in a fight. On a PC the card stays, so there your health shows twice. The bars of pets that stand close still lie over each other."),
  ("C", "A line at the foot", "No card. One thin line at the very bottom: hearts, health, number.",
   "Your health is at the bottom edge when you walk and when you fight. The number stays.",
   "Your pet's name. You look away from the fight to read it.",
   "On a small phone it is right under the row of buttons, and a thumb can hide it.")]),
 dict(id="walk", title="The screen when you walk around", ask="Should the walking screen get lighter too?", states=["goal", "lobby", "money", "sky", "match", "first"], pick="B",
  note="This morning you picked 'as today' here, before you sent the photo. So this is only a question. The small health card at the bottom edge is already decided and is in A, B and C. On a PC nothing changes.", opts=[
  ("today", "Today", "The screen of the game now, with the old health card and the big DASH and RUN.",
   "Everything has a word.", "A lot of room when nothing happens.", "None. It stays as it is."),
  ("A", "As today, small card and buttons", "What you picked this morning, with the new small DASH and RUN.",
   "Nothing to learn. Every menu button keeps its word.",
   "Nothing, only the words on DASH and RUN.",
   "The walking screen stays the full one. After a clear fight screen you will see the difference."),
  ("B", "Same places, lighter", "The menu is four small round buttons. The money and the goal are thin see-through lines.",
   "About half the room, and everything stays on its own side. The whole game has one kind of button.",
   "The words on the menu and on Gift, the arrow that folds the menu, the goal's row of small blocks (now a thin gold line), and the little '+7' that shows what you just earned.",
   "A new player must learn four pictures. So the words show beside them on the first visits (see the picture)."),
  ("C", "Edges only", "One menu button. The goal is a small cloud with '1/9'. The money is at the top. Gift shows only when a gift waits.",
   "As empty as your photo.",
   "One tap more for Pets, Index, Home and Stats. The goal's words until you tap. Gift, until a gift is ready.",
   "New players may not find the menu. Very long money numbers were not tried.")]),
 dict(id="all", title="All together", ask=None, states=["raidfull", "danger", "raid", "dungeon", "duel", "goal"], pick="picks",
  note="From the game as it is now to my picks. What is still big after that: the enemy rows at the top right. They are not in this pitch; they are the next thing to make light.", opts=[
  ("today", "The game now", "How it is today.", "Everything is written.", "You barely see the fight.", "None."),
  ("decided", "Your picks of this morning", "The boss line and the small card, with today's buttons.", "The boss's body is free.", "See this morning's page.", "The buttons are still big."),
  ("picks", "My picks", "Buttons A, health over the head, lighter walking screen B.",
   "You see the fight. No card is left on the left side.", "What A, B and B lose, see there.", "What A, B and B risk, see there."),
  ("clearest", "The clearest", "Buttons 'even smaller', health over the head, walking screen C.",
   "The emptiest screen of all.", "Also the menu buttons and the goal's words when you walk.", "Very small buttons; a hidden menu.")]),
]
WORD = {"danger": "Raid, the deadly attack is coming", "raidfull": "Raid, the busiest moment", "raid": "Raid, at the start", "low": "Raid, my pet is nearly down",
        "dungeon": "Dungeon", "duel": "Duel", "walk": "Walking", "goal": "Walking with a goal", "lobby": "Walking", "money": "Walking, three moneys",
        "sky": "Walking, a bright sky behind", "match": "Obby match", "first": "A new player's first visits (the words show)"}
PC = ("1280x720", "1920x1080")
def nm(t, o, st, s):
    """the picture of an option (many options are the same screen)"""
    if t == "keys" and st == "walk": return "keys_%s_walk_lobby" % ({"today": "today", "tiny": "tiny"}.get(o, "A"))
    if t == "pets" and o == "A" and s not in PC: return "keys_A_%s" % st
    if t == "all":
        if st == "goal": return {"today": "walk_today_goal", "decided": "walk_A_goal", "picks": "walk_B_goal", "clearest": "all_clearest_goal"}[o]
        if o == "decided": return "pets_A_%s" % st if s in PC else "keys_today_%s" % st
        if o == "picks": return "pets_B_%s" % st
    return "%s_%s_%s" % (t, o, st)
def sheet(t, st, s):
    ops = [o for o in t["opts"] if (nm(t["id"], o[0], st, s), s) in C]
    if t["id"] == "keys" and st == "walk": ops = [o for o in ops if o[0] in ("today", "A", "tiny")]
    if t["id"] == "all" and st == "goal": ops = [o for o in ops if o[0] != "decided"]
    if len(ops) < 2: return None
    W, Hh = map(int, s.split("x")); cols = 3 if len(ops) in (3, 5, 6) else 2; w = 760 if cols == 3 else (940 if W < 1000 else 960); h = round(w * Hh / W)
    pad, top, bot = 16, 44, 40; rows = (len(ops) + cols - 1) // cols
    out = Image.new("RGB", (cols * (w + pad) + pad, rows * (h + top + bot + pad) + pad + 44), (35, 42, 110)); d = ImageDraw.Draw(out)
    f1, f2 = ImageFont.truetype(F, 28), ImageFont.truetype(F, 23)
    d.text((pad, 14), "%s.  %s.  Screen %s" % (t["title"], WORD[st], s.replace("x", " x ")), font=f2, fill=(255, 247, 230))
    for i, q in enumerate(ops):
        o, name = q[0], q[1]; x, y = pad + i % cols * (w + pad), pad + 44 + i // cols * (h + top + bot + pad); k = (nm(t["id"], o, st, s), s); c = C[k]
        if t["id"] == "keys" and st == "walk" and o == "A": name = "The same in A, B and C"
        d.text((x, y + 5), ("%s  %s" % (o, name) if len(o) == 1 and not name.startswith("The same") else name) + ("   (designer's pick)" if o == t["pick"] and len(o) == 1 else ""), font=f1, fill=(255, 210, 74))
        out.paste(Image.open(os.path.join(I, "%s_%s.png" % k)).convert("RGB").resize((w, h), Image.LANCZOS), (x, y + top))
        d.text((x, y + top + h + 7), "covers %.1f %% of the screen,  %.1f %% of the middle" % (c["screen"], c["middle"]), font=f2, fill=(255, 247, 230))
    f = "sheet_%s_%s_%s.png" % (t["id"], st, s); out.save(os.path.join(I, f)); return "img/" + f
def states():
    """the thumb corner of three moments, close: ready, waiting, wanted"""
    f1, f2 = ImageFont.truetype(F, 28), ImageFont.truetype(F, 23)
    W, h = 620, 390; out = Image.new("RGB", (3 * (W + 16) + 16, h + 130), (35, 42, 110)); d = ImageDraw.Draw(out)
    d.text((16, 14), "The new buttons close up (option A)", font=f2, fill=(255, 247, 230))
    for i, (n, a, b) in enumerate((("keys_A_dungeon", "Ready and waiting", "The number = seconds. The edge fills up again."), ("keys_A_danger", "Wanted", "DASH! now, and HOLD for the special."), ("keys_A_raidfull", "Knocked out", "KO on the helper. Gold in the attack = energy."))):
        im = Image.open(os.path.join(I, n + "_640x360.png")).convert("RGB").crop((640, 380, 1220, 380 + 340)).resize((W, round(340 * W / 580)), Image.LANCZOS).crop((0, 0, W, h - 27))
        x = 16 + i * (W + 16); d.text((x, 50), a, font=f1, fill=(255, 210, 74)); out.paste(im, (x, 88)); d.text((x, 88 + h - 20), b, font=f2, fill=(255, 247, 230))
    out.save(os.path.join(I, "sheet_keys_states_closeup.png")); return "img/sheet_keys_states_closeup.png"
cards = []
for t in TOPICS:
    e = {"id": t["id"], "title": t["title"], "question": t["ask"], "note": t["note"], "designer_pick": t["pick"], "reviewer_pick": None, "gemini_pick": None, "sheets": [], "options": []}
    for st in t["states"]:
        for s in SIZES:
            f = sheet(t, st, s)
            if f: e["sheets"].append({"file": f, "state": st, "state_words": WORD[st], "size": s})
    if t["id"] == "keys": e["sheets"].append({"file": states(), "state": "closeup", "state_words": "The buttons close up: ready, waiting, wanted, knocked out", "size": "640x360"})
    for o, name, desc, good, lose, risk in t["opts"]:
        op = {"id": o, "name": name, "line": desc, "good": good, "you_lose": lose, "risk": risk, "pictures": []}
        for st in t["states"]:
            for s in SIZES:
                k = (nm(t["id"], o, st, s), s)
                if k in C: op["pictures"].append({"file": "img/%s_%s.png" % k, "state": st, "state_words": WORD[st], "size": s, "screen_percent": C[k]["screen"], "middle_percent": C[k]["middle"], "elements_px_screen_middle": C[k]["elements"]})
        if t["id"] == "keys" and o in ("B", "C"):
            for s in SIZES:
                k = ("keys_%sheads_raidfull" % o, s)
                if k in C: op["pictures"].append({"file": "img/%s_%s.png" % k, "state": "raidfull_heads", "state_words": "The same buttons with the health over the head (question 2, B)", "size": s, "screen_percent": C[k]["screen"], "middle_percent": C[k]["middle"], "elements_px_screen_middle": C[k]["elements"]})
        e["options"].append(op)
    cards.append(e)
json.dump({"about": "Pitch 7, small round buttons in a curve and a clear screen (owner words 84, 86, 88). Drawn from the real client code with one switch on (branch hc-hudarc, client/Controllers/HudArcMock.lua). A mock-up, not the final build.",
 "numbers": "screen_percent = how much of the whole screen our HUD covers. middle_percent = how much of the middle (the centre 60 % by 70 %). Measured from the drawn parts (measure_cover.py, the tool of pitch 6); a see-through button counts in full. Roblox's own buttons, the red glow and the bars over the pets' heads (they stand in the world, today too) are not counted.",
 "picture_notes": ["Phone pictures are drawn at twice the screen's pixels.",
  "The fights stand on the game's own pets, boss and camera, drawn offline on a plain floor; not a Roblox recording. The pets in the backdrop are not the same pets as the names on the card.",
  "The bars over the heads stand at the real places of the backdrop's pets. Which two pets are 'my helpers' (gold edge) was chosen by hand: the two nearest to mine.",
  "'My pet is nearly down' was set by hand (18 % health, one heart).",
  "The pets' faces on the buttons are the game's own Aurora Fox and Maple Fox, drawn by our offline tool. In the game it is your own helper's face.",
  "In the pictures of today's big buttons a helper that is ready is a grey blur; in the game you see the pet.", "The buttons are pictures: nothing happens behind them yet. Waits, energy, KO and DASH! come from the real running fight.",
  "The small health card at the bottom edge is drawn from the numbers of the branch that builds it (hc-hud2, not finished at this moment), so it can still differ by a few px.",
  "The home behind the walking pictures is a real Roblox shot from before the buy plates were taken away. Obby pictures have a drawn backdrop."],
 "page_notes": ["Use only pictures from img/.", "Gemini was not asked yet (gemini_pick is null); the main session asks before the page goes out.", "No reviewer has looked yet (reviewer_pick is null)."],
 "gemini_note": "Gemini was not asked in this stage. There is no Gemini pick yet.", "gemini_pick": None, "topics": cards}, open(os.path.join(H, "cards.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
rows = ["| picture | " + " | ".join(SIZES) + " |", "|---|" + "---|" * len(SIZES)]
for n in dict.fromkeys(k[0] for k in C):
    rows.append("| %s | " % n + " | ".join(("%.1f / %.1f" % (C[(n, s)]["screen"], C[(n, s)]["middle"])) if (n, s) in C else "" for s in SIZES) + " |")
open(os.path.join(H, "logs", "cover_img.md"), "w").write("screen % / middle %\n\n" + "\n".join(rows) + "\n"); print("\n".join(rows))
missing = [p["file"] for t in cards for o in t["options"] for p in o["pictures"] if not os.path.isfile(os.path.join(H, p["file"]))]; print("missing files:", missing)
