# dungeon ready and leave are under 44 px on a touch tablet (open, filed 2026-12-17)

**Report:** found by the held-calls I6 build (PLAN_hc-cards_I6.md R18) and confirmed by the Opus stand-in gate for I6.
Screenshot `dungeon ready and leave are under 44 px on a touch tablet.png`: the Dungeon window at 1024x768, touch, on
`e0e040b0` (before I6).

**What is wrong:** on a touch tablet the Dungeon party box's Ready / Start and Leave (and SOLO / PARTY, the open
parties' Join rows) are 52 design px tall, 41.6 px at the 0.8 touch scale: under the 44 px thumb target.

**Cause:** `DungeonController.lua` `W.buttonH` (and `W.openRowH`) size the box's buttons by `H.isPhone()` (the
screen's short side under 500), not by touch. A 1024x768 tablet is touch but not a "phone", so it gets the PC height.

**Not I6's:** the same 41.6 px on pure `e0e040b0` and on the I6 head without the block
(`.superpowers/held-calls/evidence/cards/so_code_probe_r18_base_e0e040b0.log`, `so_code_probe_r18_headsrc_basemock.log`,
lines 157-158). *(History, stand-in fix round 1; replaced since round 4, see below:)* the I6 + Invite block itself
followed touch (44.8 px on the tablet) on the title row, so on the tablet the secondary Invite was taller than Ready /
Leave in the same box (the team faces and the countdown line sat between the title row and Ready / Leave). Since
round 4 the 44.0 px block sits on the Ready / Leave row itself.

**Also (stand-in fix round 2):** a touch window that is short but not a phone (700x800, touch) draws Ready / Start and
Leave 36.8 px tall (46 design px, the short PC height, at 0.8), on the base too
(`so_g2code_before_touch_dungeon_party_700x800.json`, `_leader_`, e0e040b0); the lane check prints it with the
tablets' (`so_fix2_*` logs, "FINDING ... PLAN R18").

**Every touch size measured (stand-in fix round 4, 2026-12-17).** All are touch screens that are not phones by
`H.isPhone()`; the base heights are from `e0e040b0` renders (no I6 code), the lane check prints the same heights on the
I6 head (`FINDING ... PLAN R18` lines in `.superpowers/held-calls/evidence/cards/so5_targeted_c7501b1b.log`, the
`hc_i6_invite_plank_phone` section):

| Size | Kind | Ready / Start and Leave | Base proof (`evidence/cards/`) |
|---|---|---|---|
| 1024x768 | landscape tablet | 41.6 px (52 design at 0.8) | `so_g4code_before_touch_dungeon_party_1024x768.json`, `so_code_probe_r18_base_e0e040b0.log` |
| 768x1024 | portrait tablet | 41.6 px | `so_g4look_before_touch_dungeon_party_768x1024.json`, `_leader_` |
| 1024x600 | 7-inch tablet | 41.6 px | `so_g4code_before_touch_dungeon_party_1024x600.json`, `_leader_` |
| 700x800 | touch window (short) | 36.8 px (46 design, the short PC height) | `so_g2code_before_touch_dungeon_party_700x800.json`, `_leader_` |
| 500x600 | touch window (short; added round 4) | 36.8 px | `so_g3code_before_dungeon_party_500x600.json`, `_leader_` |
| 1366x1024 | large tablet (added round 4; the dock is still 0.8 there) | 41.6 px | `so_g2look_tbefore_dungeon_party_1366x1024.json`, `_leader_` |

Since stand-in fix round 4 (the owner's Q6 = (c)) the I6 + Invite block on these screens sits on the same row as
Ready / Leave, at its free end, 44.0 px tall (the least design height that reaches 44 px at 0.8: 55); Ready / Leave
keep their 41.6 / 36.8 px, centred in the row, so the block is 1.2 px taller than them above and below (3.6 px on the
short touch windows). Fixing this bug (Ready / Leave at 44 px or more) makes the row one height again. Since stand-in
fix round 6 (the owner's Q5, 2026-12-17) the block draws the kit's full frame and lip like Ready / Leave (edge 5 /
lip 8), so its word is on their line; only the height step is left, and it is this bug's.

**The 500x600 touch window's empty band (for this lane; the owner accepted it for I6 on 2026-12-17).** At 500x600
touch the base (`e0e040b0`) party box is 142.4 px tall and shows the title, Ready / Leave and the team row (11.2 px
above the footer). With the I6 block on the Ready / Leave row (36.8 px there, so the 44 px block makes the row 9 design
px taller) the box is 80.8 px and shows the title and Ready / Leave only: the 64 px team row goes under the fold whole
and a **72.8 px empty cream band** sits above the footer (party and leader alike). The owner accepted it for I6 and
left it to this bug's lane: fixing Ready / Leave at 44 px makes the row the block's height, and the band is then
decided here. Pictures: `.superpowers/held-calls/evidence/cards/so6_pair_base_vs_after_dungeon_party_500x600_touch.png`
and `so6_pair_base_vs_after_dungeon_leader_500x600_touch.png` (the band outlined in red); measures
`so6_base_touch_dungeon_party_500x600.json` / `so6_after_touch_dungeon_party_500x600.json`.

**Suggested fix (a separate item):** size the box's buttons by touch (`TouchEnabled and not KeyboardEnabled`, the
test `W.invitePlan` uses) rather than `H.isPhone()`, then re-check the tablet's box rows (the taller rows may push a
row under the fold), the 500x600 band above, and the lane checks' tablet line, which today prints this as a FINDING
instead of checking it.
