# Pitch 6: a slimmer HUD (fewer bars, smaller bars, phone first, raid first)

Owner's words (84): "too many bars on the screen and they are too big, especially on the phone, the player can
barely see the game especially when fighting a raid boss (boss's bar is huge and in the middle)".

This file is the design. Nothing is built in the game yet. The owner picks from pictures first.

**Read section 7 first for the pictures the owner sees (`img/`, `cards.json`).** They come from the real client code with a
switch, not from the sketches of sections 1 to 6. Where a number differs, section 7 and `logs/cover_img.md` are right.

## 0. How to read the numbers

- "Screen %" = how much of the whole screen our HUD covers.
- "Middle %" = how much of the middle play area it covers. The middle is the centre 60 % by 70 % of the
  screen (on a 640x360 phone: x 128 to 512, y 54 to 306). This is where the fight is.
- "Today" pictures are drawn from the real client code by `tools/render_gui.py`.
- "Option" pictures are sketches: I took today's real dump, moved and cut parts, and drew it with the same
  tool. They show place and size truly. They are NOT built game code. Small things (a blurry pet face on a
  tile, exact icon spots) will differ in the build.
- The measure counts each drawn box. I checked it against a pixel compare on three screens: it reads 1 to 2
  points too high. So real cover is a little lower than shown, today and planned alike.
- Roblox's own buttons, the stick and the jump button are not ours and are not counted (2.5 % + 4.3 %).
- The red glow at the screen edge when a boss is enraged is see-through. It is not counted.

Files (all in `.superpowers/held-calls/pitch6_hudslim/`):
- `now/`, `now_extra/`: today's screens. `mock/`: the option sketches. `sheets/`: today beside the options.
- `logs/cover_now.md`, `logs/cover_now_extra.md`, `logs/cover_mock.md`: every measured table.
- `build_mock.py` (makes the sketches), `measure_cover.py` (measures), `make_sheets.py`, `render_now.sh`,
  `render_mock.sh`.

## 1. Today, measured

### 1.1 Raid, full team, 640x360 phone (the worst screen for the owner's complaint)

Picture: `now/battle-raid-full_640x360.png`. Our HUD covers 46.3 % of the screen and 66.4 % of the middle.

| Element | Size px | Area px | Screen % | Middle % | Who needs it, when |
|---|---|---|---|---|---|
| Boss card (name, head, HP, RAID tag, element, Enraged, players, my share, wave, clock, Leave) | 218x193 at 222,66 | 42,074 | 18.3 | 43.5 | HP and clock: always. Enraged: when it starts. Wave, players: when they change. RAID tag, head: never (I chose the raid, the boss is in view) |
| My pet card (name, level, element, HP bar + number, energy bar + "ENERGY 83/100", hearts, star) | 205x85 | 17,425 | 7.6 | 7.5 | HP and hearts: always. Energy: already on the skill key. Level, element, star: not in a fight |
| My two helpers (face, cooldown, level, buff name, Swap chip) | 122x108 | 11,920 | 5.2 | 0.2 | Face + cooldown: always (they are keys). Buff name, level: not in a fight |
| CHEER / BACK | 56x106 | 5,600 | 2.4 | 5.8 | Always (keys) |
| Enemy list (2 rows + "+2 more") | 171x104 | 13,671 | 5.9 | 3.7 | Who else is alive: useful, not urgent |
| Thumb keys (DASH, RUN, skill) | 140x148 | 10,664 | 4.6 | 5.6 | Always (keys) |
| Shop pill (in Roblox's top band) | 102x52 | 5,304 | 2.3 | 0.1 | Rarely in a fight |
| ALL OF OURS | | 106,658 | 46.3 | 66.4 | |

Bars on this screen today: 7 (boss HP, my HP, my energy, 2 helper cooldown rows, 2 enemy HP rows), plus hearts.

### 1.2 Every screen today

| Screen | 640x360 | 667x375 | 780x360 | 844x390 | 1280x720 | 1920x1080 |
|---|---|---|---|---|---|---|
| Raid, full team | 46.3 / 66.4 | 45.2 / 64.2 | 41.9 / 55.5 | 38.2 / 48.5 | 23.6 / 16.1 | 16.3 / 6.6 |
| Raid, 3 players | 36.5 / 55.0 | | | 31.0 / 41.8 | | 13.4 / 6.6 |
| Raid, solo | 31.8 / 49.2 | | | 26.6 / 38.4 | | |
| Dungeon | 39.4 / 50.7 | | | 34.1 / 39.3 | | 14.9 / 4.1 |
| Duel | 31.2 / 27.8 | | | 24.2 / 14.0 | | 10.5 / 0.4 |
| Lobby, walking | 23.0 / 13.1 | 21.4 / 10.8 | 19.1 / 8.2 | 15.6 / 5.6 | 8.5 / 8.7 | 5.5 / 4.5 |
| Lobby with the goal strip | 31.9 / 34.2 | | | 22.6 / 18.8 | | 10.8 / 3.6 |
| Obby match | 42.9 / 68.6 | 40.6 / 64.0 | 37.4 / 55.7 | 33.2 / 39.5 | 14.5 / 11.5 | 9.9 / 4.4 |

(each cell: screen % / middle %)

The biggest single blockers on a 640x360 phone:
1. Obby match card: 297x191 at 163,70 = 56,727 px = 24.6 % of the screen, 58.6 % of the middle.
2. Raid boss card: 218x193 = 42,074 px = 18.3 % / 43.5 %.
3. Goal strip in the lobby: 314x65 = 20,410 px = 8.9 % / 21.1 %.
4. Name + health card at the foot: 325x65 = 16,484 px = 7.2 % / 8.4 %.
5. Dungeon top card: 218x136 = 12.9 % / 30.6 %.

On a PC the HUD is not the problem: a full raid covers 16.3 % of a 1920x1080 screen, and 6.6 % of the middle.
The complaint is a phone problem. The plan fixes the phone and makes the PC match.

### 1.3 Other lobby parts today (640x360)

| Element | Size px | Screen % | Middle % | Who needs it, when |
|---|---|---|---|---|
| Name + health + dash card at the foot | 325x65 | 7.2 | 8.4 | Health: only when hurt. Dash: when used. Name: never (it is over my head) |
| Menu tiles (Pets, Index, Home, Stats) | 141x113 | 5.8 | 1.8 | When I stop to open one |
| Goal strip | 314x65 | 8.9 | 21.1 | When the goal changes |
| Shop pill | 148x52 | 3.3 | 0.1 | When I want the shop |
| Wallet | 138x29 | 1.7 | 0.8 | When it changes, and when I shop |
| Gift | 48x48 | 1.0 | 0.0 | When a gift is ready |
| Boost tags | 129x22 | 1.2 | | While a boost runs |
| Thumb keys | 144x148 | 4.0 | 1.9 | Always |

## 2. What stays, what shrinks, what hides

Five rules I used:
1. Nothing that stays on screen sits in the middle play area.
2. One fact, one place.
3. A bar is for a thing that changes. A thing that does not change gets no bar.
4. Text is already at the game's floor (14.4 px on phones). So I cut parts. I do not shrink text.
5. Every tap target on touch is 44 px or more.

**Must stay, always in view:** the boss's HP (bar + number), the clock, Leave, my pet's HP and hearts, danger
warnings (Enraged, "Back to the fight!"), the helper keys with their cooldown, CHEER / BACK, the thumb keys.

**Can shrink:** the boss card (to one strip), my pet card (to name + hearts + HP), the helper rows (to
square keys), the enemy list, the foot card, the goal strip, the obby match card.

**Can hide until needed** (and how the player still gets it):
- Wave number, players in the raid, "Enraged!": a line on the slim toast (built for decision 39) for 2 to 3
  seconds when it changes. Enraged also keeps a skull chip, a red lip on the strip and the red edge glow.
- My health card when walking: hidden while health and dash are full. It shows when I am hurt, and for 3
  seconds after any change. It always shows in an obby match.
- The goal strip: shows 5 seconds on a new goal, then folds to Nimbus' tile. Tap the tile to read it again
  (this is decision 38's fold, used every time).
- Buff names of my helpers: they already float over the fighter when used. Not on the phone HUD.

**Says the same thing twice today:**
- RAID tag and the tier word: I picked them at the gate.
- The boss's head picture: the boss is on screen.
- My pet's energy: shown 3 times (the blue bar, "ENERGY 83/100", and the gold fill of the skill key).
- A helper's cooldown: as a number on the face and as a row of blocks.
- The Swap chip and "hold the face 0.5 s to swap".
- My name at the foot and my name over my head.
- "100 / 100" when health is full.

## 3. The choices (4 topics)

Compare pictures: `sheets/T1_boss_bar_640x360.png`, `sheets/T2_my_pets_640x360.png`,
`sheets/T3_walking_640x360.png`, `sheets/T4_obby_card_640x360.png`, `sheets/T1_boss_bar_1920x1080.png`,
`sheets/RAID_today_vs_picks_640x360.png` (also `_844x390`, `_1920x1080`).

### Topic 1. The boss bar in a raid

The same strip is then used for the dungeon's wave line and the duel / ring line (not sketched yet).

**A. Top line (MY PICK).** One stone strip inside Roblox's top band, between our Shop pill and Roblox's "..."
button. It is placed from Roblox's own inset values, as the Shop pill is today.
- Phone: 48 px tall, y 5 to 53, from x 226 to W-64.
  640x360: 350 wide (x 226 to 576). 667x375: 377. 780x360: 490. 844x390: 554.
- Row 1 (y 8): name "Storm Titan", element icon chip 20x18, skull chip 20x18 when enraged, my share chip
  "18%" 56x18, clock "5:21".
- Row 2 (y 29): HP bar (231x18 at 640) and "154K".
- Right end: Leave key 56x38, hit box 56x48. Still two presses ("No reward! Tap again", 3 s), as today.
- From 780 wide up there is room for words: "Storm", "Enraged", "Wave 2/2", "154K / 558K"; my share then
  sits on row 2 beside the number. The players chip "3" fits from 844 wide up.
- PC: 44 px tall, y 7 to 51, centred. 1920x1080: x 640 to 1280 (640 wide), with the head, all word chips and
  "18% · Gold 25%". 1280x720: x 424 to 856 (432 wide), icon chips.
- Hidden on a 640 phone: RAID tag, head picture, wave, player count, chip words. Wave / players / Enraged
  show 2 to 3 s on the slim toast line when they change. Enraged also = skull chip + red lip + red edge glow.
- "Back to the fight! 3" becomes a red banner under the band (about 300x30 at y 62), only while it counts.
  (Not sketched.)
- Reaches (boss part alone, 640x360): 42,074 px -> 18,408 px. Middle 43.5 % -> 0.3 %.
  Whole screen with only this change: 46.3 -> 36.0 %. Middle 66.4 -> 23.2 %.
  844x390: 38.2 / 48.5 -> 30.3 / 8.9. 1280x720: 23.6 / 16.1 -> 17.9 / 2.8. 1920x1080: 16.3 / 6.6 -> 12.2 / 0.4.
- Why: it is the only option that takes the boss fully out of the view. It uses a band that already holds
  buttons. The boss's HP and Leave sit on one line the eye already knows.
- Risks: (1) Roblox can add buttons to its band. Rule: if the free room is under 300 px, fall back to
  option C under the band. (2) Leave is 18 px (its strip 12 px) from Roblox's "..." button; two presses protect it. (3) The boss
  bar is no longer centred on phones; it loses some drama. (4) Must be checked on a real notch phone.

**B. Corner plate.** A small plate at the top right, above the enemy list. Leave sits alone in the band.
- Phone: plate 170x70 at x W-178, y 62 (640: 462,62). Row 1 name + clock, row 2 HP bar 115x18 + "154K",
  row 3 icon chips + "2/2". Leave 56x40 in the band at x W-120 (hit 56x44).
- The enemy list drops under it and must fold to one row + "+3 more" (two rows would reach the DASH key).
- PC: plate 300x92 at 1608,112 (1920); 240x92 at 1030,106 (1280), above the enemy list.
- Reaches (640x360): boss part 15,516 px, middle 4.0 %. Whole 46.3 -> 32.2 %, middle 66.4 -> 25.1 %.
  844x390: 24.4 / 9.2. 1280: 18.1 / 2.8. 1920: 12.1 / 0.4.
- Risks: the HP bar is short (115 px). Leave is far from the boss. The right side gets crowded with the
  enemy list and the keys.

**C. Slim bar.** Stays where it is today, but only two thin rows.
- Phone: 214x62 at 224,68 (640); 242 wide (667); 354 (780); 400 (844). Row 1 name, clock, Leave 58x27
  (hit 58x44). Row 2 HP bar 157x15 + "154K". No head, no tag rows.
- PC: 640x72 at 640,70 (1920); 512x62 at 384,68 (1280), with the chips on row 1.
- Reaches (640x360): boss part 14,388 px, but middle 14.9 %. Whole 46.3 -> 34.3 %, middle 66.4 -> 37.7 %.
  844x390: 29.6 / 28.1. 1280: 19.3 / 6.0. 1920: 13.1 / 0.4.
- Risks: it is still a box in the middle of the view. The task said it may not be. Safest to build.

Add-on to any option (not sketched for A): fold the enemy list to one row + "+N more". Saves about 2.6
points of the screen on a 640 phone (estimate from option B's sketch).

### Topic 2. My pet's card and my two helpers in a fight

**A. Slim card + keys (MY PICK).**
- Phone (same on all four phone sizes, top left):
  card 168x44 at 8,62: name, 3 hearts, HP bar 112x15 + "2.63K".
  Under it a 3 by 2 grid of keys: helper faces 44x44 at x 8 (y 112 and 162), a Swap key 44x44 beside each at
  x 62, CHEER and BACK 52x46 at x 116 (y 111 and 161). The block ends at y 208, well above the stick (y 270).
- Gone: level, element, star, the energy bar and its text, the helper level tags, buff names, cooldown rows.
- Still there: energy = the gold fill of the skill key. Cooldown = the number on the face. Buff name = the
  float over the fighter when used. Level and element = the Pets screen.
- PC: the card loses the energy bar and line (352x90 at 1920, was 358x137). Helpers lose the level tag,
  keep the buff name and Swap.
- Reaches (640x360): left block 34,945 px -> 23,072 px. Alone: whole 46.3 -> 41.1 %, middle 66.4 -> 59.7 %.
  844x390: 33.6 / 42.8. 1280: 22.3 / 15.1. 1920: 15.4 / 6.2.
- Why: every key stays a clear 44 px button with the same job. Nothing new to learn. My pet's name and HP
  stay easy to find.
- Risks: a new player no longer reads the buff name before tapping (the tutorial must name the two buffs).

**B. Tiles.** No card. One row: my pet as a tile 110x52 at 8,62 (face, "2.63K", hearts, thin 8 px HP bar),
then two helper tiles 44x44 at x 124 and 174. Swap = hold the tile (as built), with a small mark on it.
CHEER / BACK 52x46 in a row under, at 8,120 and 66,120.
- Reaches (640x360): left block -> 16,592 px. Alone: 46.3 -> 38.3 %, middle 57.4 %. 844x390: 31.6 / 44.1.
- Risks: hold-to-swap is hidden; the HP bar is thin (8 px); no pet name.

**C. Foot bar.** My pet's HP as a bar 240x28 at the foot centre (640: 200,300; 844: 302,330), helper tiles
and orders at the top left as in B.
- Reaches (640x360): alone 46.3 -> 38.9 %, middle 54.9 %. 844x390: 32.1 / 43.1.
- Risks: only 7 px from the skill key on a 640 phone; my pet's HP is far from my helpers; easy to hide with
  the thumb.

### Topic 3. The HUD when walking (lobby)

**A. Hide when full (MY PICK).**
- The foot card (325x65) is hidden while health and dash are full. It shows when hurt, for 3 s after any
  change, and always in an obby match. No name plate on phones.
- Dash charges become 4 small pips on the DASH key (52x7).
- The goal strip (314x65) shows 5 s on a new goal, then folds to Nimbus' tile 52x52 (640: at 163,78;
  844: at 97,78) with the count "1/9". Tap to read. PC keeps today's strip.
- Menu tiles, wallet, Gift, Shop pill, boost tags: unchanged.
- Reaches, lobby: 640x360 23.0 / 13.1 -> 15.9 / 4.7. 667: 14.6 / 3.3. 780: 13.0 / 0.9. 844: 10.4 / 0.4.
  1280: 8.5 / 8.7 -> 4.9 / 3.8. 1920: 5.5 / 4.5 -> 3.0 / 2.5.
  With a goal: 640x360 31.9 / 34.2 -> 17.2 / 7.9. 844: 22.6 / 18.8 -> 11.3 / 0.4. 1920: 10.8 / 3.6 -> 8.3 / 1.7.
- Why: when walking, a full health bar tells nothing. Nothing the player taps moves.
- Risks: a player may look for the health bar and not find it (it comes back the moment it matters).

**B. Slim always.** The foot card becomes one row 240x28 (640: 200,300; 844: 302,330; 1280: 520,650;
1920: 360x36 at 780,990): heart, HP bar + number, dash blocks. The goal strip becomes one line 32 high,
  as long as its words (208 px for "Hi there, climber!"; tap area: the whole line x 44).
- Reaches, lobby: 640x360 19.3 / 6.7. 667: 17.8 / 4.7. 780: 15.8 / 2.6. 844: 12.8 / 1.1. 1280: 5.8 / 3.8.
  1920: 3.7 / 2.5. With a goal: 640 24.0 / 18.0; 844 16.1 / 7.0.
- Risks: still two always-on bars that say nothing most of the time.

**C. Clear walk.** As A, and also: the menu tiles fold to their edge tab (24x50 seen, tap area 44x50) while
walking, the wallet moves into the top band beside the Shop pill (134x26 at 272,15), Gift shows only when
a gift is ready.
- Reaches, lobby: 640x360 10.7 / 2.1. 667: 9.9 / 1.5. 780: 8.8 / 0.9. 844: 7.5 / 0.4.
  With a goal: 640 12.1 / 5.3; 844 8.4 / 0.4.
- Risks: the menu takes two taps; players may not find it. This moves navigation, which earlier owner
  decisions set with care.

### Topic 4. The obby match card (really needed: it is the biggest blocker in the game)

Today on a 640x360 phone: 297x191 in the middle = 24.6 % of the screen, 58.6 % of the middle.

**A. Top line (MY PICK).** The same strip as the raid: 350x48 at 226,5 (640); 377, 490, 554 wide on the
other phones. Row 1: world badge, "Easy", coins "7/24", clock "8:58". Row 2: checkpoint blocks 84x16 and one
track 180x18 with a pip for each racer. Leave 56x38 at the right end (hit 56x48).
- PC: 640x44 at 640,7 (1920); 432x44 at 424,7 (1280). A small racer list stays at the top left
  (514x102 at 1920).
- Reaches: 640x360 42.9 / 68.6 -> 26.3 / 10.3 (the card itself: 56,727 -> 18,408 px, middle 58.6 -> 0.3 %).
  667: 25.9 / 10.2. 780: 26.3 / 7.9. 844: 22.7 / 4.8. 1280: 14.5 / 11.5 -> 11.1 / 4.9. 1920: 9.9 / 4.4 -> 7.5 / 2.0.
- Why: an obby needs the whole view to see the next jump. One strip, same place as the raid's.
- Risks: racer names are not shown on phones (pips only; my pip is gold). Same band risks as Topic 1 A.

**B. Left rail.** A card 150 wide at the left edge (150x144 at 8,62; 164 tall with a full match), in place
of the menu tiles during a match. Leave 56x40 alone in the band.
- Reaches: 640x360 23.6 / 13.1 (25.0 / 13.9 full match). 667: 22.8 / 12.8. 780: 21.5 / 8.1. 844: 18.3 / 4.8.
- Risks: keeps racer names, but takes the menu away in a match and still covers 4.9 % of the middle.

**C. Fold chip.** A chip 150x44 (clock, blocks, coins, "Easy") and Leave 60x44 at today's corner (640:
163,70). Tap the chip to see the old card for 5 s.
- Reaches: 640x360 22.8 / 20.7. 667: 22.1 / 20.1. 780: 20.9 / 16.4. 844: 17.1 / 9.8.
- Risks: still in the middle of the view (10.8 %). Racers need a tap.

Note: A keeps the menu tiles in a match, so its whole-screen number is a little higher than B and C, but its
middle number is the lowest. If the tiles also fold during a match, A reaches about 21 % (estimate).

## 4. The honest result for the raid

Full raid on a 640x360 phone. Sketches: `mock/PICK_battle-raid-full_640x360.png`,
`mock/BOLD_battle-raid-full_640x360.png`.

| Measure | Today | My picks (T1 A + T2 A) | Bolder (T1 A + T2 B) |
|---|---|---|---|
| Middle play area covered | 66.4 % | 16.5 % (a quarter of today) | 14.2 % |
| Screen below Roblox's top band | 52.4 % | 24.5 % (under half) | 21.2 % |
| Whole screen | 46.3 % | 30.9 % (two thirds of today) | 28.1 % |
| Bars on screen | 7 | 4 | 4 |

Per element, my picks at 640x360:

| Element | Today px (screen / middle %) | Planned px (screen / middle %) |
|---|---|---|
| Boss | 42,074 (18.3 / 43.5) | 18,408 (8.0 / 0.3) |
| My pet card | 17,425 (7.6 / 7.5) | 8,256 (3.6 / 2.5) |
| Helpers | 11,920 (5.2 / 0.2) | 9,216 (4.0 / 0.0) |
| CHEER / BACK | 5,600 (2.4 / 5.8) | 5,600 (2.4 / 4.3) |
| Enemy list | 13,671 (5.9 / 3.7) | 13,671 (5.9 / 3.7) |
| Thumb keys | 10,664 (4.6 / 5.6) | 10,664 (4.6 / 5.6) |
| Shop pill | 5,304 (2.3 / 0.1) | 5,304 (2.3 / 0.1) |
| ALL | 106,658 (46.3 / 66.4) | 71,119 (30.9 / 16.5) |

Other sizes, my picks (screen / middle): 667x375 45.2 / 64.2 -> 29.4 / 14.0. 780x360 41.9 / 55.5 -> 29.0 / 7.9.
844x390 38.2 / 48.5 -> 25.7 / 3.2. 1280x720 23.6 / 16.1 -> 16.7 / 1.8. 1920x1080 16.3 / 6.6 -> 11.3 / 0.0.
Raid with 3 players, 640x360: 36.5 / 55.0 -> 24.9 / 12.8. Solo raid: 31.8 / 49.2 -> 20.9 / 8.5.

**The plain truth about the target.** The target was "clearly under half of today's" for a raid on a 640x360
phone.
- In the middle of the view, where the owner's complaint is, my picks reach a quarter of today's. Met.
- Below Roblox's top band, they reach under half. Met.
- On the whole-screen number they reach two thirds, not a half. Not met. The reason: the boss strip moves
  into Roblox's top band, it does not vanish (8.0 %), and the thumb keys (4.6 %), the enemy list (5.9 %) and
  the Shop pill (2.3 %) stay.
- The most I can reach without touching the thumb keys or the Shop pill is about 25.5 % (bolder set plus the
  one-row enemy list; estimate). Half of today would be 23.2 %. Getting there means hiding the Shop pill in a
  fight or shrinking thumb keys under 44 px. I do not advise either.

## 5. Not in this pitch (follow-ups I saw)

- Duel challenge card: 278x144 on a 640 phone = 17.4 % / 41.4 % of the middle. It is a short prompt.
- Dungeon top card (218x136, 12.9 % / 30.6 %) and the duel / ring line (218x49, 4.6 % / 11.0 %): they take
  Topic 1's strip. To be drawn in the pitch page or the build stage.
- "Back to the fight!" banner and the toast lines for wave / players / Enraged: described, not sketched.
- PC mouse-lock hint: 1.1 % / 2.5 % at 1920x1080.
- The build stage must re-check owner decisions 2 (wallet hidden in phone raid fights: kept), 38 and 39 (the
  fold and the slim toast: reused), and the dock / toast rules (8, 21-22, 31-36, 45-51) against the final layout.

## 6. Checks done

- Today: 21 + 24 renders, all ok. Looked at each raid, dungeon, duel, lobby and match screen at 640x360,
  and the raid, lobby and match at 844x390 and 1920x1080.
- Sketches: 86 renders, all ok. Looked at T1 A/B/C, T2 A/B/C, T3 A/B/C, T4 A/B/C, my picks and the bolder
  set at 640x360; my picks at 844x390, 1280x720, 1920x1080; T1 B and C and T4 A at 1920x1080.
- Also looked at my picks at 780x360 (this found a chip hitting the clock; fixed in the sketch).
- Not looked at one by one: the 667x375 sketches and the other 780x360 ones (measured only).
- Text in the sketches is 14.4 px (the phone floor). Tap targets are 44 px or more (hit boxes noted above).
- All sketches use the game's kit only: stone cards, wood edge, square bars. No new art.

## 7. Round 2: after the look review (the pictures the owner sees)

The review found no blocker and two majors. Both are fixed, and the cheap minors too.

**The danger is shown now.** New state "danger": the enraged boss's deadly attack is on its way.
- The HUD side is the real client: the battle is stopped while the lethal telegraph is up (`battle:raid:danger`).
- The circle is drawn into the backdrop from the game's own numbers: radius 9, red rim 1.1 wide in 16 pieces, blue
  fill, aimed at the pet with the most pets round it, and "DASH!" over my pet (`scene_backdrop.py`).
- At 640x360 for every option of the two raid topics. Boss bar and "both picks" also at 844x390 and 1920x1080;
  "today" and the picks at all six sizes.
- What it shows at 640x360: today almost all of the circle is under the boss card. With boss bar A, B or C the circle is free.

**The lost warning is back.** Today the red tag says "Enraged - DASH!" while the deadly attack is coming.
Now each option says it too:
- A: "DASH!" with the skull on the line. At 640 and 667 it takes the place of my share for those 3 seconds.
- B: "DASH!" on the card. On a phone it takes the wave's place.
- C: at 640 "DASH!" takes the place of the boss's name. Bigger screens have room for both.
- The build must read the battle's own flag (`lethalPending`), not the label's text: the hidden label is not refreshed.

**"Back to the fight! 3" has a place now** (state "out", 640x360). Today it is a red block over the whole top card.
A and B: a sign 48 px high under the top band, between my pet's card and the right side. C: over the slim bar.

**The news line** (state "note", picks at 640x360 and 844x390): "Wave 2 of 2!" as the game's own slim toast. The toast is
real; the server does not send this news yet. Same for the number of players and "Enraged".

**Every option in `cards.json` now has** `good`, `you_lose` and `risk`, every topic a `note`, `designer_pick`,
`reviewer_pick`, and `gemini_pick` = null with a plain note: Gemini was not asked in this stage.

**Small fixes**
- Obby A at 640: racers are three letters (two with 4 players), not one.
- Tags with an icon have 3 px more air.
- Boss bar B: the wave says "Wave 2/2" again (the card is 20 px wider on a phone: 192). Leave is 12 px from "...", was 8.
- My pets A: the keys stand 8 px closer to the edge (CHEER ends at x 162, was 170).
- My pets B: the health bar is 11 px, was 9. The swap mark is inside the tile.
- Walking B: the whole goal line is a 44 px tap area.
- Walking with three moneys (state "money"): they fit in the top band at 640 and 844 (option C).
- The snowflake is gone from the raid backdrops.

**Measured, 640x360 (screen % / middle %)**

| | Today | Boss A | Boss B | Boss C | Both picks | Bolder |
|---|---|---|---|---|---|---|
| Danger | 48.8 / 73.0 | 36.0 / 23.7 | 32.9 / 27.6 | 34.4 / 38.7 | 31.8 / 17.4 | 28.8 / 15.0 |
| Busy | 46.3 / 66.4 | 35.9 / 22.9 | 32.8 / 26.8 | 34.3 / 37.9 | 30.9 / 16.2 | 27.9 / 13.8 |
| "Back to the fight!" | 48.0 / 70.5 | 41.6 / 36.4 | 38.0 / 39.0 | 35.1 / 39.7 | 37.1 / 30.9 | |

**Still open (not built, said on the cards)**
- Boss bar A hides the boss's head on every phone size, in this camera.
- The rule for less than 300 px of free band. A real notch phone.
- The toast lines for wave, players and Enraged.
- Obby C's tap. Walking A's five seconds of open goal.
- At 1280x720 boss bar A drops the wave, the players and "Gold at 25%", though the band has free room on the right.
  The build should use it.

## 8. Round 3: after the second look review

- `cards.json` was older than `make_cards.py`. It is made again from the last words, and the words were read once more.
- Boss bar A now also says: on a big PC the number of players steps away while DASH! shows; the share is a number
  without its bar; at 1280 "Enraged" is only a skull; the red sign lies on the boss's head on a PC.
- The red "Back to the fight!" sign on a PC: the picture with words wider than the sign was an old test picture, drawn before
  the text size was fixed. No code change was needed. Drawn again at 1280x720 and 1920x1080: words 247 px in a 300 px sign.
  Both pictures are on the page now. Nine "Walking A" pictures were older too: drawn again, the same to the byte. The rest are newer than that fix.

**For the build (also not solved here)**
- Test long pet names, boss names and news lines at 640x360: the sign and the news line have only 2 to 5 px to spare.
- Boss bar A at 1280x720: use the free room on the right of the band.
- Obby A at 640x360 with 4 players: two-letter names and very small bars.
- The enemy rows are 168x32 px on phones, under 44 px to tap. The same as today; not part of this pitch.
