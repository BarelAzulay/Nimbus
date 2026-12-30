#!/usr/bin/env python3
"""pitch 8, topic 3: the side by side sheets, the close-ups and cards_walk.json, from img/ and tools_walk/dump.   py -3.12 make_cards.py <fonts folder>"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
import measure_cover as mc
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.dirname(H); I = os.path.join(R, "img")
F = os.path.join(sys.argv[1], "FredokaOne-Regular.ttf"); f1, f2 = ImageFont.truetype(F, 30), ImageFont.truetype(F, 24)
NAVY, GOLD, STONE = (35, 42, 110), (255, 210, 74), (255, 247, 230)
MINE = ("menu tiles", "wallet", "Gift", "goal strip")
C = {}
for line in open(os.path.join(H, "list.txt")):
    n, _, s = line.split()[:3]; m = mc.measure(os.path.join(H, "dump", "%s_%s.json" % (n, s)))
    C[(n, s)] = {"screen": round(m["total"]["screen"], 1), "middle": round(m["total"]["centre"], 1), "parts": round(sum(r["screen"] for r in m["rows"] if r["element"] in MINE), 2),
                 "elements": {r["element"]: [r["px"], round(r["screen"], 2), round(r["centre"], 2)] for r in m["rows"]}}
SIZES = ["1920x1080", "1280x720", "2560x1440"]
WORD = {"home": "Walking in the home", "goal": "Walking with a goal (a new player: the words show)", "obby": "In an obby match"}
OPTS = [
 ("A", "As today", "Four stone tiles with their words, the fold arrow, the stone money strip, the pink Gift tile and Nimbus' goal strip.",
  "Every button has its word, all the time.", "Nothing.",
  "Nothing breaks. But on a PC the walking screen keeps the old heavy stone tiles, while the phone and the fight have round see-through buttons: two looks in one game."),
 ("B", "The phone's family, same places", "Four small round buttons where the tiles are today, and a small arrow that folds them. The money, Gift and the goal are light and see-through.",
  "One look on the phone and on the PC. Every button stays on its side of the screen. These parts cover about a third to more than half less than today. How a new player learns: the word stands beside every button until the tutorial is done, in the first 12 seconds of every visit, and each time the mouse is free (L, or an open window).",
  "The words, most of the time. Nimbus' face on the goal strip (a small cloud instead), and its row of small blocks (one gold line instead). The \"+\" that opens Nimbus' goal card stays, only smaller: click it, or anywhere on the line, and the card opens in one click, as today.",
  "An old player sees four pictures without words until he frees the mouse. In a small window the buttons are smaller than today (36 px against 45). As today, you press L first to click them; the picture 'B with letters' solves that."),
 ("C", "One bar at the bottom, with key letters", "The four buttons stand in a row left of the health card, Gift right of it. Every button shows the key to press: P, B, H, M and G.",
  "You open these five windows with one key and never free the mouse (the goal card still needs a click). The left and the right edge are empty. How a new player learns: the letter is always there; the word stands over the button on the first visits.",
  "The places you know from the phone and from today. The free bottom edge. In a fight the bar goes away (today the tiles stay on a PC). On the goal: Nimbus' face and the small blocks, as in B; its \"+\" stays, smaller, and a click anywhere on the line opens the card.",
  "The five keys do not exist in the game yet: they are new code and need your yes. B for Index (book) and M for Stats are not easy to guess. In a small window the bottom gets full."),
]
VAR = {"Bcard": ("B", "After a click on the goal line: Nimbus' card opens, the same card as today"), "Bletters": ("B", "B with letters: C's keys on B's buttons"), "Bfold": ("B", "Folded: only the arrow stays"), "Cfold": ("C", "Folded: only the arrow and Gift stay")}


def cap(k):
    c = C[k]; return "these parts %.1f %%,  everything of ours %.1f %%" % (c["parts"], c["screen"])


def sheet(name, st, s, items, title):
    n = len(items); w = 960 if n == 2 else 900; h = round(w * 9 / 16); pad = 16
    out = Image.new("RGB", (n * (w + pad) + pad, h + 176), NAVY); d = ImageDraw.Draw(out)
    d.text((pad, 14), title + ".  Screen " + s.replace("x", " x "), font=f2, fill=STONE)
    for i, (label, pic) in enumerate(items):
        x = pad + i * (w + pad)
        d.text((x, 54), label, font=f1, fill=GOLD)
        out.paste(Image.open(os.path.join(I, "%s_%s.png" % (pic, s))).convert("RGB").resize((w, h), Image.LANCZOS), (x, 98))
        d.text((x, 98 + h + 10), cap((pic, s)), font=f2, fill=STONE)
    d.text((pad, h + 144), "Percent = how much of the screen is covered. 'These parts' = menu, money, Gift, goal.", font=ImageFont.truetype(F, 20), fill=(190, 196, 230))
    f = "walk_sheet_%s_%s_%s.png" % (name, st, s); out.save(os.path.join(I, f)); return "img/" + f


def stack(p):  # "a|words|b" = b under a, with its words
    ims = [q if i % 2 else Image.open(os.path.join(H, "parts", "part_%s.png" % q)).convert("RGB") for i, q in enumerate(p.split("|"))]
    if len(ims) == 1:
        return ims[0]
    a, words, b = ims; out = Image.new("RGB", (max(a.width, b.width), a.height + 58 + b.height), NAVY)
    out.paste(a, (0, 0)); ImageDraw.Draw(out).text((0, a.height + 24), words, font=f2, fill=STONE); out.paste(b, (0, a.height + 58)); return out


def close(o, title, rows):
    ims = [[(t, stack(p)) for t, p in r] for r in rows]
    W = max(sum(i.width + 24 for _, i in r) for r in ims) + 24; Hh = 64 + sum(max(i.height for _, i in r) + 58 for r in ims)
    W = max(W, 900); out = Image.new("RGB", (W, Hh), NAVY); d = ImageDraw.Draw(out); d.text((24, 16), title, font=f1, fill=GOLD); y = 64
    for r in ims:
        x = 24
        for t, i in r:
            d.text((x, y + 4), t, font=f2, fill=STONE); out.paste(i, (x, y + 38)); x += i.width + 24
        y += max(i.height for _, i in r) + 58
    f = "walk_close_%s.png" % o; out.save(os.path.join(I, f)); return "img/" + f


CL = {
 "A": close("A", "A  As today, close up", [[("Menu", "A_menu"), ("Money and Gift", "A_wallet"), ("Goal", "A_goal")]]),
 "B": close("B", "B  The phone's family, close up", [[("Menu, with words", "B_menu"), ("Money and Gift", "B_wallet"), ("Goal (the whole line is the button)", "B_goal|After a click: Nimbus' card, as today|B_card")], [("What a button can show", "B_states")]]),
 "Bletters": close("Bletters", "B with letters, close up", [[("Menu", "BL_menu"), ("Money and Gift", "BL_wallet")]]),
 "C": close("C", "C  One bar with key letters, close up", [[("The bar, with words", "C_bar")], [("Money", "C_wallet"), ("Goal (the whole line is the button)", "C_goal")], [("What a button can show", "C_states")]]),
}
READ = close("Bread", "B, can you read it on a sharp world?  (left the desert, right pure white)", [[("Menu", "T_menu"), ("Money and Gift", "T_wallet"), ("Menu", "W_menu"), ("Money and Gift", "W_wallet")], [("Goal", "T_goal"), ("Goal", "W_goal")]])
sheets = []
for st in WORD:
    for s in SIZES:
        items = [("%s  %s%s" % (o[0], o[1], "  (designer's pick)" if o[0] == "B" else ""), "walk_%s_%s" % (o[0], st)) for o in OPTS if ("walk_%s_%s" % (o[0], st), s) in C]
        sheets.append({"file": sheet("menu", st, s, items, "The walking screen on PC.  " + WORD[st]), "state": st, "state_words": WORD[st], "size": s})
for st, s in (("home", "1920x1080"), ("goal", "1920x1080"), ("goal", "1280x720")):
    sheets.append({"file": sheet("letters", st, s, [("B  as drawn", "walk_B_" + st), ("B with letters", "walk_Bletters_" + st)], "B, without and with key letters"), "state": st + "_letters", "state_words": "B without and with C's key letters", "size": s})

sheets.append({"file": READ, "state": "readable", "state_words": "B on a sharp backdrop and on pure white: a reading test, not a place in the game", "size": "close-up"})


def pic(k, st, words):
    c = C[k]; return {"file": "img/%s_%s.png" % k, "state": st, "state_words": words, "size": k[1], "screen_percent": c["screen"], "middle_percent": c["middle"], "topic_parts_percent": c["parts"], "elements_px_screen_middle": c["elements"]}


options = []
for o, name, line, good, lose, risk in OPTS:
    op = {"id": o, "name": name, "line": line, "good": good, "you_lose": lose, "risk": risk, "closeup": CL[o], "pictures": []}
    for st in WORD:
        op["pictures"] += [pic(("walk_%s_%s" % (o, st), s), st, WORD[st]) for s in SIZES if ("walk_%s_%s" % (o, st), s) in C]
    for v, (base, words) in VAR.items():
        if base == o:
            op["pictures"] += [pic(k, k[0].split("_", 1)[1], words) for k in C if k[0].startswith("walk_%s_" % v)]
    options.append(op)
    if o == "B":
        op["closeup_letters"] = CL["Bletters"]
topic = {"id": "walk", "title": "The menu buttons on a PC when you walk", "question": "Should the walking screen on a PC get the phone's round buttons too?",
 "note": "The health card at the bottom, the bare Shop / Travel / Settings on top and the obby card are the same in A, B and C. The mouse is locked for every new PC player, so clicking a menu button takes L first, today and in B. Key letters are the way round that: they can be put on B's buttons too (see 'B with letters').",
 "designer_pick": "B", "reviewer_pick": None, "gemini_pick": None, "sheets": sheets, "options": options}
json.dump({"about": "Pitch 8, topic 3 (owner words 90 and 91: 'then lets make them look good on pc too'). Drawn from the real client code with one switch on (branch hc-pcwalk, client/Controllers/PcWalkMock.lua). A mock-up, not the final build.",
 "numbers": "screen_percent = how much of the whole screen our HUD covers; middle_percent = how much of the middle (the centre 60 % by 70 %); topic_parts_percent = only the menu, the money, Gift and the goal. A see-through part counts in full. Roblox's own buttons are not counted.",
 "picture_notes": ["Every picture is drawn at the screen's own pixels; the close-ups at twice the pixels.",
  "The home is a real Roblox picture from before the buy plates on the ground were taken away.",
  "The obby is a real Roblox picture of an older version, enlarged, so it is soft, and its dark signs look different in the game now.",
  "Today's goal is drawn as the small strip. Until you fold it, Nimbus' big card is open there, which is bigger.",
  "The home picture is enlarged too, so the world behind is softer than in the game. That can make see-through buttons look a little better, so B is also drawn on a sharp world and on pure white (img/walk_close_Bread.png). The Studio check must still confirm it.",
  "On Nimbus' open card his picture is an empty bubble: this drawing tool cannot draw the 3D dragon. In the game he is there.",
  "2560 x 1440 of today is really drawn here, not computed.",
  "The new buttons are pictures: a click or a key does nothing yet. Numbers, words and grey buttons come from the running game code.",
  "The keys P, B, H, M and G do not exist in the game yet; they were not tested against Roblox's own keys."],
 "page_notes": ["Use only pictures from img/walk_*.", "Gemini was not asked yet (gemini_pick is null).", "No reviewer has looked yet (reviewer_pick is null)."],
 "gemini_pick": None, "topics": [topic]}, open(os.path.join(R, "cards_walk.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
rows = ["screen % / middle % / only menu + money + Gift + goal %", "", "| picture | " + " | ".join(SIZES) + " |", "|---|---|---|---|"]
for n in dict.fromkeys(k[0] for k in C):
    rows.append("| %s | " % n + " | ".join("%.1f / %.1f / %.2f" % (C[(n, s)]["screen"], C[(n, s)]["middle"], C[(n, s)]["parts"]) if (n, s) in C else "" for s in SIZES) + " |")
open(os.path.join(R, "logs", "walk_cover_short.md"), "w").write("\n".join(rows) + "\n"); print("\n".join(rows))
print("missing:", [p["file"] for o in options for p in o["pictures"] if not os.path.isfile(os.path.join(R, p["file"]))])
