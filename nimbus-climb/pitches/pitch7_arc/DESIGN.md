# Pitch 7: small round keys in a curve, a clear screen (phone first)

Owner's words:
- 84: "too many bars on the screen and they are too big, especially on the phone, the player can barely see the game
  especially when fighting a raid boss"
- 86: "i also want you to make the attacking buttons on phone smaller"
- 88, with a photo of a phone arena fight: "look at the attacking buttons on bottom right, we should make ours similar
  to this but make it even smaller because look how the game is clear in the photo, our game should be like that in
  the matter of ui. think about it."

This file is the design. Nothing is built. The owner picks from pictures first (the next step draws them).
Gemini was not asked in this step: `gemini_pick` is null on every topic until the main session asks.

Files here: `layout.py` (every place and size, the tap check, rough sketches), `logs/layout.md` (its full
tables for the four phones), `sketch/` (20 rough sketches for the designer's own look; NOT the owner's pictures).

## 0. Facts checked in the code (branch hc-hudarc, cut from 5dd29228)

**Touch keys in a fight today** (`BattleController.lua` `Hud.ClusterLayout`, K table line 505 on; the phone layout
is the owner's "three keys" pick of 2026-11-20):

| Key | What it does | Size today (640x360) | Wait |
|---|---|---|---|
| MOVE (the skill key; shows "7 HALO") | Tap = my pet's element attack. Gold with a HOLD tag when the energy is full: hold 0.4 s = the special | 60 px square at 449,280 (68 at 667 wide, 80 at 780 and 844) | 7 s |
| DASH | My PET dashes (dodges) | 58 px at 451,196 | 2.5 s |
| RUN | I run (on or off) | 48 px at 536,206 | none |
| Helper face 1 and 2 | Tap = that helper's buff. Hold 0.5 s = swap it with my fighter | 44 px each (pitch 6 "my pets A") | 12 to 15 s |
| Swap (one beside each face) | Swap that helper in | 44 px each | 10 s |
| CHEER (raid, dungeon) | +5 % for my fighter for 5 s | 52x46 | 20 s |
| BACK / FIGHT (raid only) | My pet steps out of the fight / goes back in | 52x46 | 10 s after going back in |
| Target | No key. Tap an enemy, or its row in the list | rows 168x32 | |
| Leave | On the boss line (decided, pitch 6 A). Two presses | 56x38, tap 56x48 | |

A fighter that is knocked out swaps by itself (`DownAutoSwap`). So Swap by hand is a tactic, not a rescue.
An older review moved CHEER / BACK 40 px away from the right thumb keys, because a thumb reaching up pulled the
team out by mistake (`TEAM_OFF_KEYS_PX`). I keep that rule for BACK.

**Touch keys when walking today** (`MovementController.lua` `layoutMobileControls`): DASH 66 px at 527,194 (above
the jump button), RUN 58 px at 455,278 (left of it). In a fight RUN and DASH stand in other places than when
walking: DASH has two homes today.

**Roblox's own controls (not ours).** The game assumes (`HudController.robloxTouchRects`, the same numbers in
`MovementController` and in the picture tool):

| Screen | Jump button | Its centre | Stick |
|---|---|---|---|
| 640x360 | 70 px, x 525 to 595, y 270 to 340 | 560, 305 | ring 70 px, centre 60,305; thumb zone x 0 to 110, y 264 to 360 |
| 667x375 | x 552 to 622, y 285 to 355 | 587, 320 | zone y 279 to 375 |
| 780x360 | x 665 to 735, y 270 to 340 | 700, 305 | zone y 264 to 360 |
| 844x390 | x 729 to 799, y 300 to 370 | 764, 335 | zone y 294 to 390 |
| Big touch screen (smaller side over 500) | 120 px, x W-190 to W-70, y H-210 to H-90 | | zone 190x210 |
| PC | none | | none |

Honest doubt: as I remember Roblox's own script, the small jump button stands 20 px more to the right (x W-95 to
W-25). I could not measure it here (no Studio in this step). So every key in this design hangs on the jump
button's centre. The build must read the real button (`DevController` already has that probe) and a real phone
must confirm it.

**Bars over heads exist already** (`UI/PetCard.lua`, `BattleController.lua` `Cards.Add`). Every pet in a fight
(mine, a teammate's, an enemy's) has a world plate: a wood chip with stars and "Lv 60" and the lives pips, and
under it a health row of 8 blocks. Seen up to 140 studs, always on top. The raid boss has none (its bar is the top
line). So today my pet's health and hearts are shown twice: over its head and on the card. But in a crowd all
plates look alike; nothing marks mine (see `pitch6_hudslim/scene/raidcrowd_640x360.png`).

**Text floor:** 14.4 px on phones (`MIN_TEXT_PX`). The photo's tiny word under each key would be 9 to 10 px
here. That breaks the floor. So: icons, no words on keys. Numbers on keys (a wait, "KO") are 14.4 px and fit a
32 px key.

**Tap areas:** a drawn key may be smaller than its tap area. In this design every tap area is a square of 44 px
or more, and no two overlap, and none lies on the jump button's box, the stick's zone or the top band.
`layout.py` checks this for every option on all four phones: all ok (`logs/layout.md`, last line).

## 1. What the photo does, and what we take

The photo on a 640x360 phone would be: main key about 66 to 72 px, skill keys 38 to 45, small keys about 31.

| The photo's way | Ours |
|---|---|
| Small round keys, one main key, a curve round the thumb | Yes. The curve goes round Roblox's jump button, which already is a big round key in that corner |
| Icon first, a tiny word under it | Icon only. A tiny word breaks our 14.4 px floor |
| A ring or number for the wait | A number in the key, and the key's eight sides light up one by one |
| No panel behind the keys, see-through | Yes |
| Health as a thin bar over each head, no health card | We have the bars. Mine must stand out (topic 2) |
| Small things at the edges, the middle free | Yes (topics 2 and 3) |

We do NOT take that game's art, icons or names.

**How a Nimbus key looks (all options):**
- Shape "pixel round": a square with each corner cut in two steps (4 px + 4 px on a 40 px key). Hard pixel
  steps, no smooth curve, no blur. Built from plain blocks: no new upload.
- Face: the kit's dark navy, 55 % solid, so the game shows through. Edge: 2 px dark wood, fully solid, so the key
  is still found on a bright sky. Lip: 3 px at the foot in the key's colour (ATTACK gold, DASH sky, BACK red, the
  rest stone).
- Icon: the kit's pixel icons in stone white, 18 px (24 px on ATTACK). Helper keys show the pet's face.
- Waiting: the icon dims, the seconds stand in the middle (14.4 px), and the eight sides of the edge light up
  one by one (the kit's 8-block bar, bent round the key).
- Ready and wanted (a "DASH!" warning, a full special): the key turns fully solid in its colour and pulses, as
  today. "HOLD" stays as today's small tag over ATTACK, only while the special is full.
- Energy: the gold fill that rises inside ATTACK (it exists today).
- A small swap mark (10 px, two arrows) sits on the corner of each helper face.

## 2. Topic 1. The attack keys on the phone

**Today:** three square stone keycaps with their names (60 / 58 / 48 px), plus six more at the top left (two
faces, two Swap, CHEER, BACK). Nine keys, all solid stone, 25,480 px together on a 640x360 phone (11.1 % of the
screen; the team keys counted at pitch 6 A's sizes). When walking: DASH 66 and RUN 58.

In all three options: same pixel size on all four phones (as today). RUN and DASH stand in the same two places
when walking, in an obby and in a fight. The Swap keys go: swap = hold the face 0.5 s (works today), the small
mark shows it.

### A. Ring round the jump (MY PICK)

Everything of the fight sits at the right thumb, like the photo: one main key, a curve, a short row at the foot.
Roblox's jump button stays where it is and is the middle of the curve. BACK stands alone at the left edge.

Places = the key's drawn box (left, top). Tap = its tap square, same centre.

| Key | Drawn | Tap | Rule (J = centre of the jump button) | 640x360 | 667x375 | 780x360 | 844x390 |
|---|---|---|---|---|---|---|---|
| ATTACK (was MOVE) | 52 | 56 | 69 px left of J | 465, 279 | 492, 294 | 605, 279 | 669, 309 |
| DASH | 40 | 44 | 69 px above J | 540, 216 | 567, 231 | 680, 216 | 744, 246 |
| RUN | 32 | 44 | up-left of J (57 left, 57 up) | 487, 232 | 514, 247 | 627, 232 | 691, 262 |
| Helper face 1 | 36 | 44 | foot row, left of ATTACK | 421, 295 | 448, 310 | 561, 295 | 625, 325 |
| Helper face 2 | 36 | 44 | foot row | 375, 295 | 402, 310 | 515, 295 | 579, 325 |
| CHEER | 32 | 44 | foot row, last | 331, 297 | 358, 312 | 471, 297 | 535, 327 |
| BACK (raid) | 32 | 44 | left edge, just above the stick's zone | 26, 218 | 26, 233 | 26, 218 | 26, 248 |

- When walking and in an obby: only DASH and RUN, in the same two places. Nothing else.
- All keys together: 9,968 px = 4.3 % of a 640x360 screen (today 11.1 %). 3.3 % of the middle (today's keys
  about 10 %).
- Good: one hand does the whole fight. The top left is empty. DASH has one home in every mode, right above the
  jump button (the thumb's short roll up). Every key is smaller than the photo's (main 52 against 66 to 72).
- You lose: the Swap keys (hold the face instead). The names on the keys. The move's name ("HALO") on the main
  key. DASH and RUN change place in a fight (DASH was up-left, RUN was above the jump button).
- Risk: seven things near one thumb; a wrong tap on CHEER or a face costs little (a wait starts). The foot row
  reaches the bottom middle on a 640 phone (CHEER ends 5 px right of the centre). In a fight the health card is
  hidden there today, so the room is free, but dungeon and tutorial screens must be checked. RUN sits a little
  further out than the other two (strict tap squares push it off the jump button's box corner).

### B. Two thumbs

Right thumb = my pet (ATTACK, DASH, RUN, the same ring as A). Left edge = my team: the two faces, CHEER and BACK
as one column of small keys. This is pitch 6 "my pets A" (the owner's earlier pick) made small and round.

| Key | Drawn | Tap | Every phone size |
|---|---|---|---|
| ATTACK, DASH, RUN | 52, 40, 32 | 56, 44, 44 | as in A |
| Helper face 1 | 36 | 44 | 24, 66 |
| Helper face 2 | 36 | 44 | 24, 112 |
| CHEER | 32 | 44 | 26, 160 |
| BACK (raid) | 32 | 44 | 26, 206 (ends 20 px above the stick's zone on a 360 high phone) |

With topic 2's card (option A there) the column becomes two by two under the card: faces at 24,118 and 24,164,
CHEER 72,120, BACK 72,166.

- Same 9,968 px. 2.1 % of the middle.
- Good: closest to what the owner picked two hours ago; team keys stay on the left where they are today. Only
  three keys round the jump button: the smallest right corner. BACK is far from the right thumb.
- You lose: a buff costs the left thumb: you stop walking for that tap (as today). The Swap keys, the names.
- Risk: the left column is in the corner of the eye, far from where the fight is watched; a ready buff is easy
  to miss.

### C. Attack in the corner (the photo's exact shape)

In a fight our ATTACK key takes the corner, where Roblox's jump button is. Roblox's jump button is hidden in a
fight and a small jump key of ours joins the foot row. Outside a fight nothing differs from A.

| Key | Drawn | Tap | Rule | 640x360 | 667x375 | 780x360 | 844x390 |
|---|---|---|---|---|---|---|---|
| ATTACK | 60 | 64 | on the jump button's place | 530, 275 | 557, 290 | 670, 275 | 734, 305 |
| DASH | 40 | 44 | above | 540, 219 | 567, 234 | 680, 219 | 744, 249 |
| Helper face 1 | 36 | 44 | up-left | 487, 232 | 514, 247 | 627, 232 | 691, 262 |
| Helper face 2 | 36 | 44 | left | 476, 287 | 503, 302 | 616, 287 | 680, 317 |
| JUMP (ours) | 36 | 44 | foot row | 430, 287 | 457, 302 | 570, 287 | 634, 317 |
| RUN | 32 | 44 | foot row | 386, 289 | 413, 304 | 526, 289 | 590, 319 |
| CHEER | 32 | 44 | foot row, last | 340, 289 | 367, 304 | 480, 289 | 544, 319 |
| BACK (raid) | 32 | 44 | left edge | 26, 218 | 26, 233 | 26, 218 | 26, 248 |

- 12,160 px = 5.3 % of the screen, but Roblox's own 70 px button (2.1 %, never counted) is gone in a fight.
- Good: the picture closest to the photo. The most used key is in the easiest place.
- You lose: Roblox's jump button in fights. Jump moves and shrinks when a fight starts and comes back when it
  ends.
- Risk (high): the jump button is Roblox's, not ours. Hiding it and jumping with our own key can break when
  Roblox changes its controls, and then nobody can jump in a fight. Thumbs learn two layouts; the first jump after
  a fight goes wrong. Our picture tool cannot prove it: it needs Studio and a real phone. This is the honest
  price of going round the jump button. I do not advise it.

**The "even smaller" step (works with A and B):** the same places and tap areas, drawn ATTACK 44, DASH 36, faces
32, RUN / CHEER / BACK 28. 7,632 px = 3.3 % of the screen. Every key is then clearly smaller than the photo's.
I do not pick it: a 28 px key is under 5 mm on a narrow phone and hard to see for a young player. It is in the
"clearest" set (section 5) so the owner can see it.

**PC (1280x720, 1920x1080):** no change. A PC has no touch keys; its four keys with their letters stay as they
are. A tablet (touch, smaller side over 500) gets the same shape round its 120 px jump button with every key
x 1.25, as today's keys do; not drawn in this step.

## 3. Topic 2. My pet and my helpers in a fight

**Today (pitch 6 "my pets A", the owner's pick before the photo, not built yet):** a card 168x44 at 8,62 with
the name, three hearts, a health bar and "2.63K"; under it the faces, Swap, CHEER and BACK. The same health and
hearts are also over my pet's head, on a plate that looks like every other plate.

Where things go in every option: **wait times** = on the keys. **Energy** = the gold fill of ATTACK.
**"KO"** = on the helper's face key.

### A. The small card (pitch 6 A)

- Card 168x44 at 8,62 on every phone: name, three hearts, health bar 112x15, "2.63K". The keys go where topic 1
  puts them. Plates over heads as today.
- 8,256 px = 3.6 % of the screen, 2.5 % of the middle.
- Good: the owner picked it. Name, exact number and hearts in one steady place.
- You lose: nothing against pitch 6.
- Risk: it is a card in a corner while the photo has none; with topic 1 A it stands alone at the top left.

### B. Over the head (MY PICK)

No card. The plate over my pet's head becomes clearly mine, and plates in a fight get lighter.

- My fighter's plate (screen px, the same on every phone, it follows the pet): a gold mark (a 10 px arrow
  pointing down), under it three hearts (10 px each), under them the health bar 76x10 with 10 blocks in a gold
  2 px edge. About 76x34 in all. No level, no stars, no number.
- My two helpers: a bar 48x8 in a thin gold edge. Teammates' and enemies' pets: a bar 48x8 (green / red), no
  chip. The "Lv 60" chips are hidden while a fight runs and come back after it.
- Safety net: when my pet's health is under 30 %, or its plate is out of the picture for more than a second, a
  thin red line shows at the bottom middle (hearts + bar, 216x18 at W/2-108, H-24: at 212,336 / 226,351 / 282,336
  / 314,366; it passes 1 px under the foot row's tap areas) and goes when all is well again.
- 0 px of HUD while all is well.
- Good: the photo's way. The eye stays on the fight: my health is where my pet is. The crowd of level chips is
  gone.
- You lose: my pet's name and the exact number ("2.63K") in a fight. The level chips over pets during a fight.
- Risk: in a full raid twelve pets stand close; my plate must win against the others (gold mark, bigger, drawn
  on top). This must be judged on the crowd picture, not on a calm one. It changes the plates over every pet in
  a fight, not only mine. Hearts at 10 px are small; losing a heart needs a clear flash.

### C. A line at the foot

No card. Always there: one thin line at the very bottom middle, the place the walking health card has (decision
85): three hearts (12 px), the health bar 120x10, "2.63K". 216x18 at W/2-108, H-24 (as B's safety net, but
always on and in the kit's normal colours). Plates as today.

- 3,888 px = 1.7 % of the screen, 0 % of the middle.
- Good: "my health is at the bottom edge" in every mode, walking and fighting. Keeps the exact number.
- You lose: the name. A look down, away from the fight, to read it.
- Risk: with topic 1 A it runs right under the foot row of keys: on a 640x360 phone only 1 px lies between the
  line and the keys' tap areas (no overlap, but tight). Close to the thumbs, so a thumb can hide it.

**PC:** keeps pitch 6 A's PC card in every option (there is room). With B the plates change on a PC too, so on
a PC my health is then shown twice.

## 4. Topic 3. The walking screen in the same spirit

**Today:** four stone tiles with words (Pets, Index, Home, Stats, 141x113 with the fold tab), the wallet plate
(138x29), the pink Gift tile (48x48), the goal strip in the upper middle (314x65), the Shop pill in Roblox's
band, DASH 66 and RUN 58. The health card moves to the very bottom edge and gets smaller (decision 85, being
built; I counted it as about 240x44).

### A. As today

This is what the owner picked an hour before the photo ("Walking = today", decision 85). Only the decided small
health card and topic 1's two small keys change.

- 640x360 with a goal: 27.6 % of the screen, 26.4 % of the middle (sum of my boxes).
- Good: nothing to learn. Words on every tile.
- You lose: nothing.
- Risk: the walking screen stays the heavy one; after the fight screen gets clear, the difference will show.

### B. Same places, lighter (MY PICK)

Every part stays on its side of the screen, but gets small, see-through and icon first.

| Part | Becomes | Place (every phone, from the edges) |
|---|---|---|
| Menu tiles | four pixel-round keys, 36 drawn, tap 44, icon only (paw, book, house, chart), one column | 24,66 / 24,112 / 24,158 / 24,204 |
| Wallet | a see-through chip: coin + number, 84x22, no plate | W-104, 62 (three moneys: three rows, 26 px apart) |
| Gift | a 32 px key, icon only, a gold dot when a gift waits, tap 44 | W-52, 92 |
| Goal strip | one see-through line 24 high, up to 220 long: Nimbus' face, the words, "1/9", a 3 px progress line. Tap (the whole line, 44 high) opens today's strip for 5 s | W/2-110, 62 |
| Shop pill, boost tags, the small health card | as decided / as today | |
| DASH, RUN | topic 1 | |

- 640x360 with a goal: 14.9 % / 6.3 % (today's parts with the small card: 29.8 / 27.2). 844x390: 10.4 / 3.8.
- Good: half the cover, the middle almost free, and nothing moved to a new side: the hand still finds it. One
  family of keys in the whole game.
- You lose: the words on the menu tiles, on Gift and the fold arrow. The goal's block bars (a thin line instead).
- Risk: a new player must learn four icons without words. The fix inside this option: the words show beside
  the keys on a player's first visits and in the tutorial, then go. The pictures must show it on a bright sky and
  on white clouds; a see-through chip can be hard to read there.

### C. Edges only (the clearest)

As B, and: the four menu keys fold into ONE menu key (36 px at 24,66; a tap opens today's four tiles until one
is picked). The goal is only Nimbus' face with "1/9" (36 px at 24,112; tap to read). The wallet moves into
Roblox's top band beside the Shop pill (84x26 at 272,15). Gift shows only when a gift waits.

- 640x360 with a goal: 11.1 % / 0.8 %. 844x390: 7.8 / 0.0.
- Good: the walking screen is as empty as the photo.
- You lose: one tap more for Pets, Index, Home, Stats. The goal's words until you tap. The wallet on a 640
  phone when the band is full.
- Risk: this moves the menu, which earlier owner decisions placed with care, and it is two steps away from
  what the owner picked an hour ago.

**PC:** as today in every option.

## 5. All together

640x360, a full raid. "Today" is measured (pitch 6). The others are the sum of my drawn boxes on top of pitch 6's
measured parts; the next step measures them from real pictures.

| | Today | Pitch 6 picks (decided so far) | My picks: keys A + pets B | The clearest: keys A "even smaller" + pets B |
|---|---|---|---|---|
| Whole screen | 46.3 % | 30.9 % | about 20 % | about 19 % |
| Middle of the screen | 66.4 % | 16.2 % | about 7 % | about 6 % |
| Keys on screen | 9, solid | 9, solid | 7, see-through | 7, see-through, smaller |
| Cards | 3 | 2 | 0 (boss line + enemy rows) | 0 |

- Pitch 6 said: half of today's whole-screen cover (23.2 %) cannot be reached without touching the thumb keys.
  With the keys and the card changed, the picks get under it.
- Other phones, my picks (screen / middle): 667x375 18.7 / 5.4. 780x360 18.6 / 2.7. 844x390 16.8 / 1.1.
- With pets A (the card) instead: 22.9 / 9.1 at 640x360. With pets C (the foot line): 21.4 / 6.9.

Walking with a goal, 640x360 (sum of boxes): as today with the decided small card 29.8 / 27.2; my picks (walk B +
the two small keys) 14.9 / 6.3; the clearest (walk C) about 11 / 1.

What is left on a fight screen after my picks: the boss line (8.0 %), the enemy rows at the top right (5.9 %, now
the biggest solid block; the photo has two see-through lines there), the Shop pill (2.3 %), the keys (4.3 %).
The enemy rows are not in this pitch; they are the next thing to make light.

## 6. For the next step (pictures)

- Switch names for the mock-up: keys `K-A` `K-B` `K-C` and the size step `K-tiny`; pets `P-A` `P-B` `P-C`;
  walking `W-A` `W-B` `W-C`. Decided parts are on in every picture: boss line (pitch 6 T1A), the small health
  card at the bottom edge, the obby card as today.
- Must be drawn: every option at 640x360; picks and "clearest" at all four phones; today, picks and clearest
  side by side. Raid crowd AND the danger moment ("DASH!" key lit) for the keys. Pets B on the crowd backdrop,
  with my plate drawn into the scene (`scene_backdrop.py` draws today's plates) and once with low health (the
  red line). Walking on a bright sky and on the home, with one and with three moneys.
- Keys must show three states: ready, waiting (number + lit sides), wanted (pulsing colour).
- Cannot be shown by the picture tool, so say it on the cards: where Roblox's jump button truly stands on a real
  phone; option K-C's hidden jump button; how a thumb covers the foot row.
- Check again in the build: the dungeon's and the tutorial's parts at the bottom middle in a fight (keys A's
  foot row), the 14.4 px numbers inside 32 px keys, long waits ("15") in a 28 px key in the tiny step.

## 7. Checks done in this step

- Code read for every fact in section 0 (files named there). Nothing in the game code was changed.
- `layout.py` run through the slot wrapper (lane hc-hudarc, logs `logs/layout_run1.log`, `layout_run2.log`): 32
  key sets (today, A, A tiny, B without and with the card, C; fight and walking; four phones), every tap check ok.
- Looked at these rough sketches myself: keys A + pets B at 640x360, keys C + pets B at 640x360, keys B + pets
  A at 844x390, walk B at 640x360. They show place and size only (letters for icons, plain boxes for the decided
  parts). Not looked at one by one: the other sketches, 667x375 and 780x360 (checked by numbers only).
- Not done here: no Studio, no real phone, no Gemini, no measured cover from real renders. All cover numbers
  for the new options are sums of boxes and read a little high or low; the enemy rows and the boss line use
  pitch 6's measured sizes.

## 8. The builder's pictures (the ones the owner sees)

`img/` (173 pictures, 64 sheets), `cards.json`, `logs/cover_img.md` (every measured number), `logs/check.txt`. Drawn from the real
client with one switch (`client/Controllers/HudArcMock.lua`, branch hc-hudarc). **Where a number differs from sections 1 to 5,
this section and `logs/cover_img.md` are right.**

**Measured, 640x360 (screen % / middle %)**

| | The game now | This morning's picks | Keys A + card | My picks (keys A + heads) | The clearest |
|---|---|---|---|---|---|
| Raid, busiest | 46.3 / 66.4 | 30.9 / 16.2 | 23.7 / 9.5 | 19.9 / 6.5 | 19.1 / 5.8 |
| Raid, the deadly attack | 48.8 / 73.0 | 31.8 / 17.4 | 24.7 / 10.7 | 20.9 / 7.7 | 20.1 / 7.0 |
| Dungeon | 39.4 / 50.7 | 30.3 / 14.7 | 23.7 / 9.9 | 19.9 / 6.9 | 19.2 / 6.2 |
| Walking with a goal | 31.9 / 34.2 | 26.7 / 24.9 (with the small keys) | | 14.3 / 5.9 | 10.9 / 1.1 |

My picks, raid busiest, other screens: 667x375 18.9 / 5.0, 780x360 18.9 / 2.5, 844x390 17.2 / 0.9, 1280x720 16.7 / 1.7,
1920x1080 11.4 / 0.0. The photo's "nine tenths is the game" is not reached: about eight tenths is.

**Where the pictures differ from the design**
- The key is a true pixel circle (2 px steps, the grain of the kit's icons), not a square with two cut steps. It looked clumsy in the sketch.
- A helper's face stands on the kit's light well when ready, so the pet reads. Icons on ATTACK are 27 px (18 on the small step).
- Topic 1 is drawn with the small card in every option, so only the keys differ. B and C also have pictures with the heads.
- My plate's bar is 76x12 (was 10), hearts 9 px with a dark ring (18 on a 1080 screen). DASH! and the damage total stand above it.
- The foot line is 216x20 at H-23. The small health card is 280 px wide (hc-hud2's numbers, not finished yet).
- Today's big RUN would overlap the small health card at 640 wide by about 7 px if the card stood in the middle: the card moves left there.

**Checked:** 173 of 173 pictures: no two tap squares overlap, none under 44 px, none on Roblox's jump button, stick or top band,
no cut words, no script errors (756 tap squares; the check was tried on a broken copy and found it). Every sheet looked at.

**For the build (open)**
- Where Roblox's jump button truly stands (Studio, a real phone). The keys hang on it.
- A key is made of many small blocks. For the build one small picture a key would be lighter; that needs an upload and the owner's yes.
- In a crowd the thin bars of close pets still lie over each other.
- The grey Home button during an obby match has no look yet in walking B.
- Tablets (the bigger jump button), portrait phones and "Back to the fight!" were not drawn with the new keys.
- Walking B: the live Nimbus face is replaced by the kit's cloud icon.
