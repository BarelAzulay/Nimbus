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
lines 157-158). The I6 + Invite block itself follows touch (44.8 px on the tablet), so on the tablet the secondary
Invite is now taller than Ready / Leave in the same box (on the tablet the team faces and the countdown line sit
between the title row and Ready / Leave).

**Also (stand-in fix round 2):** a touch window that is short but not a phone (700x800, touch) draws Ready / Start and
Leave 36.8 px tall (46 design px, the short PC height, at 0.8), on the base too
(`so_g2code_before_touch_dungeon_party_700x800.json`, `_leader_`, e0e040b0); the lane check prints it with the
tablets' (`so_fix2_*` logs, "FINDING ... PLAN R18").

**Suggested fix (a separate item):** size the box's buttons by touch (`TouchEnabled and not KeyboardEnabled`, the
test `W.invitePlan` uses) rather than `H.isPhone()`, then re-check the tablet's box rows (the taller rows may push a
row under the fold) and the lane checks' tablet line, which today prints this as a FINDING instead of checking it.
