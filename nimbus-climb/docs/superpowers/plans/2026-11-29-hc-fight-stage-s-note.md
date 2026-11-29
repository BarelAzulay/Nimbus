# hc-fight stage S: the lane note (server halves of C21 and I3)

Fable 5.2 xhigh, 2026-11-29. Route: **ULTRACODE** (`pick_model.py --build game-feature --money --many-systems`; PLAN.md
section 1). This note is written and committed **before the first `src` edit** of the lane, with the checks. It is the
contract the stage S build, its three adversarial reviewers (the exploiter, the unlucky player, the completeness critic)
and the stage C builder read. Plan: `.superpowers/held-calls/PLAN.md` revision 3, section 4 (hc-fight), 1, 2.2 to 2.4,
13, 14. The same text is kept at `.superpowers/held-calls/WAVE1B_hc-fight_note.md`.

State when written:
- Lane `hc-fight`, worktree `.worktrees\hc-fight`, cut from `held-calls` **`dab6f662`** (it holds hc-pets, hc-signs,
  hc-hud and wave 0b's `tools/hc_run.py`). So this is **not an early start**: the lane already holds hc-hud.
- `src` is untouched. The lane's first commit holds only `tools/smoke_hc_fight.lua` (three server scenarios), its
  `hc(...)` line, its `tools/README.md` row and this note.
- Line numbers below are `dab6f662`'s. None of stage S's five files was changed by wave 1a, so they equal the plan's.

## 1. What stage S is, in one paragraph

C21's server half makes the Ring and the Dungeon quiet: no level-up toast for their XP, no "Round N won!" toast, no
toast that repeats a card, no "Team N saved."; in exchange the run's last message carries which pets levelled and
which are ready to evolve. I3's server half sends each raid fighter its own damage share once a second and once more
at the end, and names the top raider in the win toast. **No payout changes.** Nothing in stage S adds, removes or
resizes a Cash, Token, Gem, XP or Trophy payment, a save field, or a client-to-server remote.

Files (the plan's list): `PetCareService`, `BattleService`, `DungeonService`, `EventService`, and `BattleSim` for one
read-only helper. **Not touched, and the diff must not list them:** `DataService`, `BattleCatalog`, `Multipliers`,
`PetService`, `TycoonService`, `Config`, `Remotes`, `tools/contract.json` (the contract only names functions that must
exist; new ones need no entry), every client file (stage C).

## 2. Every payer I touch: what may change, what must not

### 2.1 `PetCareService.GrantXp` (1650 to 1662)
- **May change:** it takes the source it already gets and sends **no toast when the source is "Ring" or "Dungeon"**.
  Three more return values: `name, newLevel, ready` (after `xpGiven, levelsGained, reason`). `name` is `petName(def,
  key)` (28 letters at most), `ready` is the very value the toast uses today.
- **Must not change:** the inner `grantXp` (776 to 814: the one Pet XP multiplier site, the cap, the room, the write,
  `LevelUp:Fire`, `Care.refreshInfo`). Its bytes are pinned (`KEPT_BYTES` 7). The first three return values and their
  meaning. Every other source keeps its toast, text and all: "Raid", "Duel", "Trial", "Other" and the Food Machine's
  own feed path (which does not go through `GrantXp`).
- **The source string is money:** `multipliers.PetXp(player, xp, source)` reads it. Stage S passes the same strings
  as today and compares them only to pick the toast.

### 2.2 BattleService's XP helper, `grantXp(player, keys, xp, source)` (1357 to 1378)
- **May change:** it returns the count **and** a list `{ { Key, Name, Level, Ready = true | nil }... }`, one entry for
  each pet that gained a level in this grant.
- **Must not change:** one `care.GrantXp` call a key; the `done` rule (`ok and not (given == 0 and why == "Pet care is
  not ready yet")`); the `DataService.AddPetXp` fallback only when not done (it has no names: no list entry). The
  first return value.
- Callers: `payDuel` (1567) and `payRaid` (1674) keep their line `rw.LevelUps = grantXp(...)`: an assignment takes the
  first value, so **both payers keep their bytes** (`KEPT_BYTES` 3 and 4) and their toast. `RingRun.pay` reads both.

### 2.3 `RingRun.pay` (3245 to 3315) and the run's last message
- **May change:** the round toast goes (3283 to 3290). The round's level-ups are kept on the run (`run.Ups`, a map by
  pet key: each pet once, at its last level) and sent in `RingRun.summary` as `Run.Ups`. The loss rows get `Ready`
  (`RingRun.addLossReport` hands `run.Ups` to `BattleService.LevelReport`, which takes it as an optional fourth
  argument). The run-over toast at 3313 follows the card rule (section 4).
- **Must not change:** the order and the arguments of `MutateRing`, `BattleCatalog.RingRewards`, `Multipliers.Cash`,
  `AddCash`, `grantTokens`, `grantXp`; `rw.Cash / Xp / Tokens / Record / Next / Won / Seconds / LevelUps / Final`;
  `run.Wins / Cash / Xp / Tokens / Record`; the loss gate (`BattleCatalog.LossXp`, never for a forfeit, a leave, a
  shutdown, an error).
- **New code inside a payer must not be able to throw.** `payOnce` runs the payer under `pcall` after marking
  `b.Paid`: an error after `AddCash` would leave a paid player with an End that carries no rewards. The new lines
  only read fields with type checks and write to `run.Ups`.
- `RingRun.endRun` (3505): the End between two rounds is sent as today; whether it went out is kept (`send`'s own
  return value) for the two toasts below it. `RingRun.finalRewards` and `payOnce`'s void branch call `summary`, so a
  run ended by a shutdown still names its level-ups. `payOnce` keeps its bytes (`KEPT_BYTES` 5).
- `BattleService.Forfeit` (5080): in a running ring round it marks the participant (`part.Pressed = true`) before
  `RingRun.dropOut`. That is the only new state a client action can set, and all it does is silence that player's
  own run-over toast.

### 2.4 `teamSet` (5337 to 5365)
- **May change:** the `notify` at 5361 goes. **Must not change:** the validation ladder, `DataService.SetTeam`, the
  refusal a failed set returns to `onRequest` (still toasted).

### 2.5 DungeonService: `Dg.payRoom` (1416), `Dg.payLoss` (1461), `Dg.clearFloor` (1497), `endPayload` (647)
- **May change:** the two `GrantXp` calls (1447, 1487) go through one small wrapper `Dg.grantXp(m, key, xp)` that
  calls `PetCareService.GrantXp(m.Player, key, xp, "Dungeon")` under `pcall` (the local `try` returns three values
  only), keeps a level-up in `m.Ups` and returns the levels gained. The first-clear toast at 1536 goes.
  `endPayload` adds `Ups` or, on a lost floor, `Ready` on the `Pets` rows.
- **Must not change:** `paid[uid] = true` before any payment; `BC.DungeonRewards`, `Multipliers.Cash`, `AddCash`,
  `AddTokens`; the `Loot` payload's five fields and their values (`LevelUps` stays the levels gained, and stays 0 on
  a loss Loot, as today); `MutateDungeon` and the first clear's `AddTokens` / `AddGems`; `m.FirstClear`; the chests;
  the order inside `Dg.endRun`. `try` itself is not edited.
- The lost floor's own toast ("Floor N: the X got you in room R...", 1588) is **not** in the plan's list and stays.

### 2.6 BattleService: the share messages (I3), and `BattleSim:LiveShares()`
- **New, read-only:** `BattleSim:LiveShares()` returns `{ [owner] = share }` for the player teams of side 1 by the
  result code's own expression (`team.damage / total`, the total over every player team of side 1, **a team that left
  included**; 0 when the total is 0). It draws no random number and writes nothing. **`finish()` (4302 to 4371) is not
  edited** (`KEPT_BYTES` 8); the check compares the two after a real fight, entry by entry.
- `Raid.shares(b)`, called at the end of `flush(b)` under `pcall`: at most once a second a fight (the wall clock, so
  a server that catches up never sends two), to each participant that is not `Left`, is a player, has had its
  `Start` and is not a spectator: `send(player, "Share", { Share = n }, b.Id)`, `n` rounded to 0.001, **only when it
  differs from the last one sent to that fighter** (the first is always sent, a 0 too).
- `Raid.lastShares(b, result)`, called in `finalizeBody` under `pcall`, after the rewards loop and before the End
  loop: `{ Share = floor(result.Shares[uid] * 1000 + 0.5) / 1000, Final = true }` to each participant still in. It is
  the expression `payRaid` writes into `rw.Share`, on the same number.
- **Must not change:** `payRaid`, `payOnce`, `BattleCatalog.RaidTier` / `scaledMedal` (their bytes are pinned); the
  order of `St.rng` draws (`payRaid` pays every raider in turn from one rng: a draw anywhere in the new code would
  move every later Gem and event-pet roll); the snapshot, the events and the End payload. A failure in either sender
  is swallowed: it can neither count as a tick error (five end a battle) nor break an end.

### 2.7 EventService: the win toast (827 to 830)
- **May change:** the text gains " Top damage: <name>, <N>%". **Must not change:** `payRaider` (`KEPT_BYTES` 6), the
  fallback payer's condition (800), the sort and the cut of `top` (the boards read `St.lastRaid.Top`), `notifyAll`.

## 3. The payloads stage C reads

| Message | Field | Meaning |
|---|---|---|
| `BattleState "End"`, a won ring round | `Rewards.LevelUps` | unchanged: the levels gained in the round |
| `BattleState "End"`, the run's last (forfeit, leave, shutdown, error) | `Rewards.Run.Ups = { { Name, Level, Ready = true \| nil }... }` | the pets that levelled in the run, team order, each once at its level when the run ended; absent when none did |
| `BattleState "End"`, a lost run (Wipe, Timeout, Fainted) | `Rewards.Pets[i].Ready = true` | on the row of a pet that levelled in the run and can evolve now; **no `Run.Ups` beside `Pets`** |
| `DungeonState "End"`, cleared / quit / left | `Ups = { { Name, Level, Ready }... }` | the same list for the member's run |
| `DungeonState "End"`, a lost floor (Wipe, Timeout) | `Pets[i].Ready = true` | as the ring's; **no `Ups` beside `Pets`** |
| `BattleState "Share"`, raids | `{ Share = 0 .. 1 at 0.001 }`, the last one `{ Share, Final = true }` | the receiver's own share; the last comes before the End |
| `Notify`, the raid win, to everyone | "Storm Titan (Mid) was defeated by 3 raiders! Top damage: Mia, 41%" | one raider: no "Top damage" part |

`Ready` means what the level-up toast meant: the pet gained a level **in this run** and `PetCatalog.CanEvolve` is true
at its new level and stored stage. A pet that was already waiting to evolve and did not level gets no flag
(it got no toast either). A pet cannot evolve during a run (`Evolve` refuses a pet in battle), so the flag cannot go
stale inside one.

Today's client ignores all of it: `BattleController.HandleState` has no branch for an unknown kind, the three other
`BattleState` listeners (ArenaController, RaidGateController, RingCrowdFx) act on named kinds only, and unknown fields
are not read. Stage S can be gated before stage C exists.

## 4. "Card shown": every toast that repeats a card, site by site

What the client does (read at `dab6f662`): every final ring End a participant's client can match to its battle draws
a card. `Net.End` calls `Hud.ShowEnd`, which opens the loss screen when `Rewards.Pets` has rows and the RUN OVER card
otherwise (BattleController 13525 to 13599, 12043 to 12104); a run that ended between two rounds is matched through
`St.ringLast` (13531) or `Ring.FinalAfterWin` (13540). The dungeon's End always fills the End card or the loss screen
(DungeonController 4432). **The server cannot see the client's screen**, so the rule is written on what the server
does know: did the final message go out, and did the server itself find the player away from the fight.

| # | Toast, where it is sent | When (reason) | Card shown | After C21 |
|---|---|---|---|---|
| 1 | run-over, `RingRun.pay` 3313 | Wipe or Timeout, the climber present | yes: the loss screen | quiet |
| 2 | same | LEAVE pressed in a round (`part.Pressed`) | yes: the RUN OVER card | quiet |
| 3 | same | the server's own forfeit: the presence check ("You left the ring"), the leash ("You ran off"), an obby match, a disconnect | the End is sent, but the server found the player away; a client that took another battle's Start has dropped the run (`St.ringLast = nil`, 13082) | **kept** |
| 4 | run-over, `RingRun.endRun` 3527 | Fainted | yes: the loss screen | quiet |
| 5 | same | Shutdown, Error | yes: the RUN OVER card | quiet |
| 6 | same | Left (ran off between two rounds, an obby match, dead at the next round's start, gone) | as 3 | **kept** |
| 7 | same | Forfeit (LEAVE between two rounds) | yes | quiet today already |
| 8 | "Your whole team fainted", 3422 and 3481 | after `endRun(run, nil, "Fainted")` | yes: the loss screen, titled "your whole team fainted after round N" | quiet |
| 9 | "First clear of floor N!", DungeonService 1536 | the boss room cleared for the first time | yes, **later**: the End card's "First clear!" note, when the run ends or the member leaves | quiet |
| 4, 5, 8 | | the End could not be sent (`send` returned false) | no | kept |

Rows 3 and 6 are the plan's "a player who left the ring keeps the toast". On today's client such a player usually
gets the card as well, so the toast repeats it there, as it does now; it never goes missing. Kept and not in the
plan's list: "You left the Champion Ring.", "You left the ring: the run is over.", "You ran off: the run is over.",
the dungeon's "Floor N: the X got you in room R...", every refusal.

## 5. "Payouts unchanged": `hc_pay_same`

Green on the base by design (PLAN section 1). Its numbers were recorded on `dab6f662` with `src` untouched, through
the slot wrapper, **three times** (alone; after the two other lane scenarios; after `p4ring_run`, `p4ring_rewards`,
`raid_rewards`, `p5dgn_loot`, `p3events_raid`, `hc_i3_live_share`): the three dumps are byte-identical
(`evidence\hc-fight\work_bootstrap_run1 / run2_alone / run3_order.record.txt`, 249 numbers and 12 byte pins each).
Fixed user ids, the mock clock, BattleService's `St.rng` pinned (`Random.new(20261129)` for the ring, `20261130` for
the raid, `20261131` for the duel), Double Rewards forced off, the raid's reward clock faked at 5000.

| Part | What runs | Recorded on the base |
|---|---|---|
| ring | ten rounds won (the real payer; the champion is knocked out white-box), then LEAVE between two rounds | Cash 66, 72, 78, 84, 90, 96, 102, 108, 114, 120 (every round a record, x3); XP 33, 56, 79, 102, 125, 148, 171, 194, 217, 240 a pet; level-ups 3, 1, 0, 2, 1, 1, 1, 1, 1, 1; round 10 +100 Tokens; the run 10 wins, +$930, 1,365 XP, 100 Tokens; the wallet +930 Cash, +100 Tokens, 0 Gems; pets Lv 7 / 20 / 8 with 370 / 1,335 / 100 XP; Best 10, Runs 1 |
| ringloss | round 1 won (+$22, no record), round 2 lost by a wipe after 21 s | the loss third 19 XP a pet, 0 level-ups; the run 1 win, +$22, 52 XP; pets 7 / 20 / 8 with 422 / 1,387 / 152 XP; Runs 2 |
| dgn | a solo floor 1, two waves a room, four rooms cleared, the first clear, chest 1 (the run's seed 4242), the End | Cash 30 a room; Tokens 10, 10, 10, 20; XP 70, 70, 70, 140; level-ups 2, 2, 2, 0; first clear 300 Tokens + 3 Gems; the chest $50; totals $170, 350 Tokens, 350 XP, 3 Gems = the wallet's change; pets 4 / 20 / 5; Best 1, Clears 1, Runs 1, floor 2 unlocked |
| dgnloss | a second run lost in room 1 (a real loss) | the loss third 23 XP a pet; the wallet unchanged; Runs 2 |
| raid | three raiders in one Mid fight, 8 s of the real seeded fight, then the boss falls | shares 0.708 / 0.234 / 0.058, damage 4,775 / 1,578 / 388; Gold 350 Tokens + 7 Gems (the roll won) + 280 XP; Silver 210 Tokens + 175 XP; Bronze 105 Tokens + 84 XP; 3 level-ups each; no event pet; Raids 1, RaidRewardAt 5000 |
| duel | two level-10 teams, the loser knocked out | winner +5 Trophies (the low-trophy prize), 40 Tokens, 60 XP, 3 level-ups; loser 0 Trophies, 10 Tokens, 25 XP, 3 level-ups |

The plan asks for six ring rounds; ten are run so the boss round's tokens are in the record, and a lost ring run, a
lost dungeon room and a duel are added because stage S edits their grant lines too.

- **The raid's fight is real** (the pets hit the boss for 8 seconds of sim time before it falls), so the record is
  sensitive to anything that moves the sim: one extra random draw or one write in the share sender changes the
  damage, the shares or the Gem roll, and the check goes red.
- **It proves it can fail:** inside the same scenario the record with one number changed (seven keys, one at a time:
  the ring wallet's Cash, round 10's Tokens, the first clear's Tokens, a raider's Tokens, a raider's pet XP, the
  duel's level-ups, the ring's loss XP) must make the same comparison report exactly one more difference.
- **`KEPT_BYTES`:** twelve blocks are byte-identical to the base (length and Adler-32 of the module's `Source`, so
  `--root` runs check the right tree): BattleService `grantTokens` + `grantGems`, `payDuelForfeit`, `payDuel`,
  `payRaid`, `payOnce`; EventService `payRaider`; PetCareService's inner `grantXp`; BattleSim `finish`; BattleCatalog
  `scaledMedal` + `RaidTier`, `RealLoss` + `LossXp`, `RingRewards`, `DungeonRewards` + `DungeonFirstClear`. One more
  byte in the raid payer fails its pin (checked in the scenario).
- A later lane that changes a payout or one of these functions **on purpose** records the changed lines again in the
  same commit and says so in its report. Nobody else edits the record.

## 6. Attack surface

- **No new client-to-server remote, action or argument.** Stage S adds one server-to-client kind (`BattleState
  "Share"`) and fields on two existing server-to-client payloads.
- Inbound handlers stage S edits:
  - `BattleRequest "TeamSet"`: any player, bucket 4 + 1/s, cooldown 0.4 s. Only the success toast goes.
  - `BattleCommand "Forfeit"`: any player, bucket 12 + 8/s. It now also sets `part.Pressed` in a running ring round.
    Worst a client can do with it: silence its own run-over toast.
  - `DungeonRequest "Quit"`: unchanged; its End payload carries `Ups`.
- A client cannot ask for a `Share`, change its rate (one a second a fight whatever anyone sends) or its content
  (the sim's damage, server side). A fighter gets its own share only; nothing about another player is sent during
  the fight (the public result at the End has carried every share since before this build).
- The win toast puts a player's display name in a server-wide toast. Display names are the platform's (filtered, 20
  letters at most) and the arena boards already show the same name. The text is built by concatenation, never used
  as a pattern or a format, and clipped to 90 letters (the longest form is 88). **For stage C:** the strip-form table
  matches patterns against toast text; a name is the subject there, never part of a pattern.
- `Ups` names come from the catalog (`petName`), go to the pet's owner only, and are 28 letters at most.
- Bandwidth: a `Share` is 18 B (27 with `Final`), at most one a second a fighter; the 16-raid budget is 6 KB/s a
  client (`p3fixsrv_net16`, in the targeted list). The check caps a `Share` payload at 40 B.
- Double pay: no new code calls a pay function; the helper still calls `GrantXp` once a key; `b.Paid`, `run.Paid`
  and `St.paid` are written exactly where they are today.

## 7. Disconnects, leaves, ties, zero damage, spectators

| Case | Ring / Dungeon (C21) | Raid (I3) |
|---|---|---|
| Disconnect in a fight | unchanged path (`dropOut`, the leave save); `run.Ups` goes with the run, the levels are saved, the Pets window still marks an evolve-ready pet. `notify` to a gone player is a no-op | out like a leaver (`leaveRaid`): no more `Share`; its damage **stays in the total**, exactly as in the paid shares. Checked with eight raiders |
| Leave in a fight | LEAVE: the card, no run-over toast. Ran off: the toast is kept (section 4). A dungeon member who quits or is leashed gets its End with `Ups` | `LeaveRaid` / LEAVE / the fight area's countdown: the End "Left" as today, no `Share` after it, no last `Share`, no reward. A leaver who stays and becomes a spectator of the same fight gets none either |
| Tie | n/a | two equal top raiders: equal shares; the toast names the boards' first row (`top[1]` among those still in; the sort is not touched) |
| Zero damage | a round or room that pays no XP adds nothing | the first `Share` is 0 and is sent (the row starts at "Bronze at 2%"); the last `Share` is 0 and the reward is tier None, as today. A fight with no damage at all: every share 0, no "Top damage" part |
| Spectator | gets no rewards payload today; no `Ups`, no `Ready` | no `Share`, live or last (`b.Spectators`); a spectator who walks in becomes a fighter and gets its first `Share` within a second of its `Start` |
| Late joiner | a late dungeon joiner's `Ups` holds only its own paid rooms | starts at its own share; the others' shares fall as its damage joins the total |
| The top raider left | n/a | the toast names the best raider **still in** (`result.Fighters`), never a leaver: "defeated by N raiders" counts those, and a leaver was paid nothing |
| One raider | n/a | last `Share` 1; no "Top damage" part |
| Shutdown | the void round's End still carries `Run.Ups` for the rounds already won | the fight pays like a loss (unchanged); the last `Share` is the result's entry |
| The end fails (`forceRelease`) | End with Reason "Error", no rewards, no `Ups` (as today: nothing new is lost that was shown before, the levels are saved) | no last `Share`; the row keeps its last live number, the End "Error" closes the HUD |
| A payer throws | `payOnce` catches it; the End has no rewards, so no `Ups`. New payer lines cannot throw (2.3) | `payRaid` is not edited |
| Pet care not ready (the `AddPetXp` fallback) | levels are counted, the list has no names: `LevelUps` 3, `Ups` empty (the plan's rule) | n/a |
| A pet at its level cap / a provisional save | `GrantXp` gives 0: no entry | n/a |
| `BattleService.PayRaidRewards = false` | n/a | the last `Share` is the result's `Shares` entry, the number EventService's payer reads (see 10.1) |

## 8. The checks (committed with this note, before any `src` edit)

`tools/smoke_hc_fight.lua`, server world; all runs through `tools/hc_run.py --lane hc-fight`.
- `hc_c21_quiet_rounds`: **red on the base**, 21 failing lines of 65 (`evidence\hc-fight\red_on_base.log`), each for the
  reason it names: the four toasts of round 1, "Round 3 won!", no `Run.Ups`, no `Ready`, the run-over toast after a
  wipe, after a faint and after LEAVE in a round, "Your whole team fainted", the dungeon's level-up toasts and
  first-clear toast, no `Ups`, "Team 2 saved.". Green on the base inside it, as the pins they are: the two "kept"
  run-over cases, a raid's, a duel's and a feed's level-up toast, a refused TeamSet's refusal.
- `hc_i3_live_share`: **red on the base**, 31 failing lines of 50: no `Share` at all, no `BattleSim:LiveShares`, the toast
  without "Top damage". Its "none for a spectator / a leaver" lines are green on a base that sends nothing; the same
  scenario holds their positive control (the fighters must get theirs).
- `hc_pay_same`: **green on the base** (35 lines), section 5.
- The red log's stamps check out (`hc_run.py --check-log`): exit 1, 300 passed, 52 failed, `p2final_docs` green in
  the same run.
- **Stage C's checks** (`hc_c21_cards`, `hc_toastfight_strip`, `hc_toastfight_forms`, `hc_i11_wallet_away`,
  `hc_i3_share_row`, `hc_i16_watching_strip`) are stage C's first commit, as the plan says, run red on the commit they
  land on (stage S's head, which already holds hc-hud).

Base, before any edit (`evidence\hc-fight\`):
- The targeted list (130 names, `targeted_list.txt`): 4,436 passed, **2 failed**, 337 s
  (`base_dab6f662_targeted.log`). Both are in `base_reds.txt`: the owner's call O1 (`pta_toast_clear`, the 640x360
  dock case) and `pta_toast_lines` "long server toast 1274x580: the 92-character ring toast", which is **green alone**
  (`base_dab6f662_pta_toast_lines_alone.log`: 899 passed, 1 failed = O1 only), an order artifact of this list.
- `battle_hud_no_overlap.py`: 16,080 passed, **11 failed**, all `battle:raid:full` (the ledger's lines).
- `look_pins.py --pin K1,K2,C1,C2,C5,Q1,E1`: 7 pins, 6 green, **C5 red**, 1 line (`battle:raid:full` 360x640, the
  ledger's); C5 at 320x568, the size I11 must turn green: 5 lines (the Tokens strip on the fighter card in
  `battle:raid`, `battle:raid:full`, `battle:raid:ready`, `battle:dungeon`, `dungeon:run`).
- `check.mjs` 0 errors, `syntax.py` 0, `count_locals.py`: BattleService 139, PetCareService 107, DungeonService 84,
  EventService 64, BattleSim 172 of 200. New functions go into the tables the files already keep (`RingRun`, `Raid`,
  `Dg`, `Care`), never into new locals.

## 9. Pins stage S flips (found by grep at `dab6f662`; each is read before it is touched)

| File, line | Pin today | After |
|---|---|---|
| `tools/smoke_p4_ring.lua` 958 | the run-over toast after a natural loss | no toast (the loss screen), the End's rows instead |
| `tools/smoke_p4_ring.lua` 1424 | the run-over toast after a Timeout | the same |
| `tools/smoke_p4_care.lua` 626 to 630 | `GrantXp(..., "Ring")` sends one toast "reached Lv 30: Ready to evolve!" | no toast; the three new return values. 634 and 638 use "Trial" and stay |
| `tools/smoke_p3_flow.lua` 1414 | "Team 1 saved" toast | no toast; the team is saved |
| `tools/smoke_ring_noheal.lua` 427 | the last toast is "whole team fainted" | no such toast; the End "Fainted" with its rows |
| `tools/smoke_p3_flow.lua` 2101, `smoke_p3_fix_server.lua` 647 | "<Boss> (<tier>) was defeated by N raiders" as a prefix | expected to stay green; a "Top damage" line is added beside them |
| `tools/smoke_p2_flow.lua` 1134, `smoke_p4_care.lua` 601, 619 | a feed's level-up toast | stay |

Any other pin that turns red in the targeted list after the build is read the same way: flipped only if it repeated
the old rule, never loosened. The client-world toast lists (`smoke_pt_a.lua`, `dump_gui.lua`'s `toasts:burst`) are
stage C's.

Words that change with the fact, in the same commit: BattleService's header (the Ring's toasts, "Messages": `Share`,
`End`), PetCareService's header (`GrantXp`), DungeonService's header, `ARCHITECTURE_V3.md` 987 and 1165, and
`README.md` 680 ("the level-up toast says so"): there the sentence is worded so it is true before and after stage C.

## 10. Decisions taken here (the reviewers and the owner may overrule), and what I found

Decisions:
1. **`Ready` is the toast's own rule** (levelled in this run and can evolve now), not "is evolve-ready".
2. **One list an End: `Pets` on a lost run, `Ups` on every other end, never both.** A lost ring run's End is already
   968 B on the base and a lost floor's 536 B; both lists together would pass `DungeonState`'s documented 1 KB with
   long pet keys. The loss screen never draws the "Level ups:" row, so nothing is lost. Measured on the base: the
   ring's LEAVE End 378 B, a cleared floor's End 227 B; `Ups` with the catalog's three longest names adds about
   145 B, with three 28-letter names that are all ready about 200 B.
3. **"Card shown" is decided on what the server knows** (section 4). The plan's wording assumed a player who ran off
   gets no card; today's client shows one whenever it can still match the run. The toast is kept for those players
   anyway, because the server cannot see the difference and a repeated toast costs less than a lost one.
4. **The first-clear toast goes for everyone who is paid a first clear**: each of them gets the End card with the
   note. The fact then arrives up to 45 s after the clear (the treasure alcove) instead of at once. See question 1.
5. **The top raider is the best one still in at the end.** The plan says "the first entry of `top`"; that list holds
   leavers too, and a leaver has no medal to quote a percent for. No "Top damage" part when one raider is left, when
   that raider's share is 0, or when its player is gone.
6. **`Share` cadence:** once a second a fight by the wall clock, only when the rounded value changed, the first one
   always, `Final = true` on the last.
7. **`BattleSim:LiveShares()` is added and `finish()` is left alone.** The plan allows the result code to use the
   helper; keeping its bytes is the stronger proof.
8. **`hc_pay_same` is wider than the plan's** (ten rounds, a lost run, a lost room, a duel) and carries the byte pins.
9. **Stage C's checks are not in this commit** (the plan's own rule for the stage).

Found on the way, outside the stage:
1. `BattleService.PayRaidRewards = false` **pays nobody in a real fight.** `finalizeBody` writes `RewardsPaid = true`
   whatever the flag says (2108), so EventService's fallback payer (`result.RewardsPaid ~= true`, 800) never runs;
   only a hand-made result reaches it (`smoke_p3_events.lua` 535). Nothing sets the flag outside tests, so no player
   is affected. The plan's "both cases are run" is therefore checked as: with the flag off, the last `Share` equals
   the result's `Shares` entry, the number that payer would read. Not fixed here: it would change who pays.
2. `pta_toast_lines` has an order-dependent red in this lane's list (section 8).
3. The lost floor's toast repeats the loss screen's own line (2.5).

## 11. Questions for the owner (none blocks stage S; asked at the end, with my pick first)

1. **First clear: say it at the clear, or on the End card only?** As decided in the plan the toast goes and the End
   card's note says it, up to 45 s later; on a phone the wallet is hidden in a dungeon fight (I11), so nothing shows
   the 300 tokens at the moment itself. My pick: keep the plan's rule (the End card says it). The other ways: keep
   this one toast; or say "First clear!" on the boss room's loot chip, which needs a small server addition (the
   room's Loot goes out before the first clear is decided) and a client line.
2. **"Floor N: the X got you in room R. Train your team and try again!"** repeats the loss screen's line. My pick:
   let it go quiet too, by the same rule. It is not in the approved list, so it stays until you say so.

## 12. Build order and gate (after this note is read)

1. PetCareService (`GrantXp`), with `smoke_p4_care.lua`'s one pin.
2. BattleService: the helper, `RingRun.pay / summary / addLossReport / endRun`, the LEAVE mark, `LevelReport`'s
   fourth argument, `teamSet`; then `Raid.shares`, `Raid.lastShares`, `BattleSim:LiveShares`.
3. DungeonService: `Dg.grantXp`, `endPayload`, the first-clear toast.
4. EventService: the win toast.
5. Headers, `ARCHITECTURE_V3.md`, `README.md`; the pins of section 9.

After every step: `check.mjs`, `syntax.py`, `count_locals.py`, and `--only hc_pay_same` through the slot: it must
stay green at every commit, not only at the end. Gate: the targeted list twice, `hc_c21_quiet_rounds` and
`hc_i3_live_share` green, `hc_pay_same` green, no failing line outside `base_reds.txt`, every log stamped. Stage S
draws nothing, so it has no look gate. "Then full" is whole-suite point W1 (PLAN 2.5). Then the Fable max adversarial review (exploiter, unlucky player), the
completeness critic against this note, and the fix loop until dry.
